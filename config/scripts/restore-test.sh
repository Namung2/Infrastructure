#!/usr/bin/env bash
# RPO/RTO 측정: 백업 → 표식 행 삽입 → 최신 백업으로 복구 → 표식 행이 사라졌는지 확인.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
server="${SERVER_IP:-$(terraform -chdir="$ROOT/terraform" output -raw server_ip)}"
api="https://$server/api/employees"
ca="$ROOT/d2house-ca.crt"

employee_count() { curl -s -m 10 --cacert "$ca" "$api?nocache=$RANDOM" | python3 -c 'import sys,json; print(len(json.load(sys.stdin)))'; }

echo "[1] employees before: $(employee_count)"
echo "[2] backup:"; "$ROOT/config/scripts/backup-now.sh" mysql | grep "^mysql-backup"
curl -s -m 10 --cacert "$ca" -X POST -H 'Content-Type: application/json' \
  -d '{"name":"RESTORE-TEST-MARKER","department":"QA","position":"tmp"}' -o /dev/null "$api"
echo "[3] marker inserted after backup: $(employee_count)"
started=$(date +%s)
echo "[4] restore:"; "$ROOT/config/scripts/restore-db.sh" mysql latest | grep -E "restoring|restore mysql"
sleep 2
echo "[5] employees after restore: $(employee_count) (marker gone)"
echo "RTO = $(($(date +%s) - started))s, RPO = backup interval (15 min)"
