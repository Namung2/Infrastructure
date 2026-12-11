#!/usr/bin/env bash
# 장애 주입 중 1초마다 노드 상태와 서비스별 Ready 엔드포인트 수를 기록한다 (변할 때만 출력).
# 사용: watch.sh <출력 파일> [초=600]
set -uo pipefail
out="${1:?out}"; duration="${2:-600}"
export KUBECONFIG="${KUBECONFIG:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
NS=d2house
SERVICES=(employee-service approval-request-service approval-processing-service notification-service dashboard employee-cache)

ready_endpoints() {
  kubectl -n $NS get endpointslices -l "kubernetes.io/service-name=$1" -o json 2>/dev/null |
    python3 -c 'import sys,json; print(sum(1 for s in json.load(sys.stdin)["items"] for e in s.get("endpoints",[]) if e.get("conditions",{}).get("ready")))'
}

deadline=$(($(date +%s) + duration)); last=""
while [ "$(date +%s)" -lt "$deadline" ]; do
  nodes=$(kubectl get nodes --no-headers 2>/dev/null | awk '{printf "%s=%s ", $1, $2}')
  endpoints=$(for service in "${SERVICES[@]}"; do printf "%s=%s " "$service" "$(ready_endpoints "$service")"; done)
  if [ "$nodes | $endpoints" != "$last" ]; then
    now=$(date +%H:%M:%S)
    pods=$(kubectl -n $NS get pods --no-headers 2>/dev/null | awk '{printf "%s:%s:%s ", $1, $2, $3}')
    echo "$now NODES: $nodes"; echo "$now READY-ENDPOINTS: $endpoints"; echo "$now PODS: $pods"
    last="$nodes | $endpoints"
  fi
  sleep 1
done >> "$out" 2>&1
