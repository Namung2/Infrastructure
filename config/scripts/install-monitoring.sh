#!/usr/bin/env bash
# kube-prometheus-stack 을 서버 노드에 설치·업그레이드한다. 사전: create-secrets.sh (grafana-admin)
set -euo pipefail
cd "$(dirname "$0")/.."
CHART_VERSION="${CHART_VERSION:-94.4.0}"

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update >/dev/null
helm upgrade --install kps prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace --version "$CHART_VERSION" \
  -f helm/kube-prometheus-stack.values.yaml --wait --timeout 10m
kubectl apply -f k8s/monitoring/
kubectl -n monitoring get pods -o wide
echo "Grafana :30030 (admin / secret grafana-admin), Prometheus :30090"
