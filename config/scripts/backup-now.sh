#!/usr/bin/env bash
# 백업 CronJob 을 즉시 실행하고 소요 시간을 출력한다.
# 사용: backup-now.sh [mysql|mongodb|all]
set -euo pipefail
export KUBECONFIG="${KUBECONFIG:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
NS=d2house
target="${1:-all}"
stamp=$(date +%Y%m%d%H%M%S)

backup() {
  local cronjob=$1 job="$1-manual-$stamp" started
  started=$(date +%s)
  kubectl -n "$NS" create job "$job" --from="cronjob/$cronjob" >/dev/null
  kubectl -n "$NS" wait --for=condition=complete --timeout=300s "job/$job" >/dev/null
  echo "$cronjob: $(($(date +%s) - started))s"
  kubectl -n "$NS" logs "job/$job" | tail -2
}

[[ $target == all || $target == mysql ]] && backup mysql-backup
[[ $target == all || $target == mongodb ]] && backup mongodb-backup
exit 0
