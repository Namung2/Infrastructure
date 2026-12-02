#!/usr/bin/env bash
# CronJob 에서 즉시 백업 Job 을 만들고 완료까지 기다린다. 소요 시간을 출력한다 (RPO 측정 근거).
# 사용: config/scripts/backup-now.sh [mysql|mongodb|all]
set -euo pipefail
export KUBECONFIG="${KUBECONFIG:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
NS=d2house; WHAT="${1:-all}"; TS=$(date +%Y%m%d%H%M%S)
run() { local cj=$1 job="$1-manual-$TS"; local t0=$(date +%s)
  kubectl -n $NS create job "$job" --from=cronjob/$cj >/dev/null
  kubectl -n $NS wait --for=condition=complete --timeout=300s job/"$job" >/dev/null
  echo "$cj: $(( $(date +%s) - t0 ))s"; kubectl -n $NS logs job/"$job" | tail -2; }
[[ "$WHAT" == "all" || "$WHAT" == "mysql" ]] && run mysql-backup
[[ "$WHAT" == "all" || "$WHAT" == "mongodb" ]] && run mongodb-backup
true
