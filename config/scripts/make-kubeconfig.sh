#!/usr/bin/env bash
# 개발자용 읽기 전용 kubeconfig 를 만든다. 토큰은 기한부(기본 8시간)이며 관리자 kubeconfig 와 분리된다.
# 사용: make-kubeconfig.sh [기한=8h] [출력=kubeconfig-developer]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
NS=d2house
duration="${1:-8h}"
out="${2:-$ROOT/kubeconfig-developer}"

server=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
ca=$(kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
token=$(kubectl -n "$NS" create token developer --duration="$duration")

cat > "$out" <<YAML
apiVersion: v1
kind: Config
clusters:
  - name: d2house
    cluster: { server: $server, certificate-authority-data: $ca }
users:
  - name: developer
    user: { token: $token }
contexts:
  - name: developer@d2house
    context: { cluster: d2house, user: developer, namespace: $NS }
current-context: developer@d2house
YAML
chmod 600 "$out"
echo "saved: $out (read-only, expires in $duration)"
