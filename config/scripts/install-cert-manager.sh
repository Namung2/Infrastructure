#!/usr/bin/env bash
# cert-manager 설치 → 사내 CA 생성 → D2house 인증서 발급(90일, 30일 전 자동 갱신) → CA 인증서를 d2house-ca.crt 로 내보낸다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; cd "$ROOT/config"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
CHART_VERSION="${CHART_VERSION:-v1.21.3}"
NS=d2house

helm repo add jetstack https://charts.jetstack.io >/dev/null 2>&1 || true
helm repo update >/dev/null
helm upgrade --install cert-manager jetstack/cert-manager --namespace cert-manager --create-namespace \
  --version "$CHART_VERSION" -f helm/cert-manager.values.yaml --wait --timeout 5m
kubectl apply -f k8s/platform/issuers.yaml
kubectl -n cert-manager wait --for=condition=Ready certificate/d2house-ca --timeout=120s

# 인증서 SAN 에 노드 IP 를 넣는다 (IP 로 접속해도 검증되도록). IP 는 배포마다 달라 매니페스트에 고정하지 않는다.
node_ips=$(kubectl get nodes -o jsonpath='{range .items[*]}{.status.addresses[?(@.type=="InternalIP")].address}{"\n"}{end}' | sed 's/^/    - /')
kubectl get ns "$NS" >/dev/null 2>&1 || kubectl create ns "$NS"
kubectl apply -f - <<YAML
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: d2house-tls
  namespace: $NS
spec:
  secretName: d2house-tls
  duration: 2160h
  renewBefore: 720h
  commonName: d2house.internal
  dnsNames: [d2house.internal]
  ipAddresses:
$node_ips
  privateKey: { algorithm: ECDSA, size: 256, rotationPolicy: Always }
  issuerRef: { name: d2house-ca, kind: ClusterIssuer }
YAML
kubectl -n "$NS" wait --for=condition=Ready certificate/d2house-tls --timeout=120s
kubectl -n cert-manager get secret d2house-ca -o jsonpath='{.data.ca\.crt}' | base64 -d > "$ROOT/d2house-ca.crt"
echo "CA certificate: $ROOT/d2house-ca.crt (사용자 단말·curl --cacert 에 사용)"
