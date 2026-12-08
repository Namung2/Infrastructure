#!/usr/bin/env bash
# 장애 주입 중 1초 간격으로 노드 상태·Pod 상태·엔드포인트 수를 기록한다 (타임라인 근거).
# 사용: tests/chaos/watch.sh <out-file> [duration-sec]
set -uo pipefail
OUT="${1:?out}"; DUR="${2:-600}"
export KUBECONFIG="${KUBECONFIG:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
end=$(( $(date +%s) + DUR ))
prev=""
while [ "$(date +%s)" -lt "$end" ]; do
  nodes=$(kubectl get nodes --no-headers 2>/dev/null | awk '{printf "%s=%s ", $1, $2}')
  pods=$(kubectl -n d2house get pods --no-headers 2>/dev/null | awk '{split($2,r,"/"); st=$3; printf "%s:%s/%s:%s ", $1, r[1], r[2], st}')
  eps=$(for s in employee-service approval-request-service approval-processing-service notification-service dashboard employee-cache; do n=$(kubectl -n d2house get endpointslices -l kubernetes.io/service-name=$s -o json 2>/dev/null | python3 -c 'import sys,json; d=json.load(sys.stdin); print(sum(1 for s in d["items"] for e in s.get("endpoints",[]) if e.get("conditions",{}).get("ready")))'); printf "%s=%s " "$s" "$n"; done)
  cur="$nodes | $eps"
  if [ "$cur" != "$prev" ]; then echo "$(date +%H:%M:%S) NODES: $nodes"; echo "$(date +%H:%M:%S) READY-ENDPOINTS: $eps"; echo "$(date +%H:%M:%S) PODS: $pods"; prev="$cur"; fi
  sleep 1
done >> "$OUT" 2>&1
