#!/usr/bin/env bash
# 백업·복구 RPO/RTO 측정 절차 (테스트 데이터 기준).
#  1) 현재 사원 수 기록 → 2) 백업 실행(소요 시간) → 3) 표식 행 삽입(백업 이후 변경) → 4) 최신 백업으로 복구(소요 시간)
#  5) 표식 행이 사라지고 사원 수가 2) 시점으로 돌아왔는지 확인 → 복구 지점 = 마지막 백업 (RPO ≤ 백업 주기 15분)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
S="${SERVER_IP:-$(terraform -chdir="$ROOT/terraform" output -raw server_ip)}"
count() { curl -s -m 10 "http://$S/api/employees?nocache=$RANDOM" | python3 -c 'import sys,json; print(len(json.load(sys.stdin)))'; }
echo "[1] employees before: $(count)"
echo "[2] backup:"; "$ROOT/config/scripts/backup-now.sh" mysql | grep -E "^mysql-backup"
T_LOST=$(date +%s)
curl -s -m 10 -X POST -H 'Content-Type: application/json' -d '{"name":"RESTORE-TEST-MARKER","department":"QA","position":"tmp"}' -o /dev/null "http://$S/api/employees"
echo "[3] marker inserted after backup. employees now: $(count)"
echo "[4] simulate data loss → restore latest backup:"
T0=$(date +%s); "$ROOT/config/scripts/restore-db.sh" mysql latest | grep -E "restoring|restore mysql"; T1=$(date +%s)
sleep 2
echo "[5] employees after restore: $(count)  (marker should be gone)"
echo "RTO(restore job) = $((T1-T0))s ; data written after last backup is lost → RPO bound = backup interval (15 min)"
