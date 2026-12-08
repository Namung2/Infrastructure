#!/usr/bin/env bash
# 재해 복구 리허설: terraform apply 직후 실행한다. kubeconfig 수집 → Secret → 앱 → 모니터링 → 백업 복구 → 검증.
# 각 단계 시각을 기록해 전체 RTO 를 계산한다. 사용: config/scripts/rebuild-all.sh [backup-dir=dr-backups]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; cd "$ROOT"
BK="${1:-$ROOT/dr-backups}"; export KUBECONFIG="$ROOT/kubeconfig"
log() { echo "$(date +%H:%M:%S) $*"; }
S=$(terraform -chdir=terraform output -raw server_ip)
AGENTS=$(terraform -chdir=terraform output -json agent_ips | tr -d '[]"' | tr ',' ' ')
for h in $S $AGENTS; do ssh-keygen -R "$h" >/dev/null 2>&1 || true; done
log "STEP 1 wait for k3s server + kubeconfig"
config/scripts/fetch-kubeconfig.sh "$S" >/dev/null
log "STEP 2 wait for 5 nodes Ready"
until [ "$(kubectl get nodes --no-headers 2>/dev/null | awk '$2=="Ready"' | wc -l | tr -d ' ')" -ge 5 ]; do sleep 5; done
kubectl get nodes --no-headers | awk '{print "   " $1, $2, $5}'
log "STEP 3 secrets + app (kustomize overlays/ha)"
config/scripts/create-secrets.sh >/dev/null
kubectl apply -k config/k8s/overlays/ha >/dev/null 2>&1 || { sleep 15; kubectl apply -k config/k8s/overlays/ha >/dev/null; }   # Traefik CRD 가 늦게 뜨는 경우 재시도
for d in mysql mongodb; do kubectl -n d2house rollout status statefulset/$d --timeout=300s >/dev/null; done
for d in employee-service approval-request-service approval-processing-service notification-service employee-cache dashboard redis; do kubectl -n d2house rollout status deploy/$d --timeout=300s >/dev/null; done
log "STEP 4 app pods ready"
log "STEP 5 restore data from $BK"
M=$(ls -t "$BK"/mysql/*.sql.gz | head -1); G=$(ls -t "$BK"/mongodb/*.archive.gz | head -1)
gunzip -c "$M" | kubectl -n d2house exec -i mysql-0 -- sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" 2>/dev/null'
kubectl -n d2house exec -i mongodb-0 -- sh -c 'mongorestore --quiet -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --gzip --archive --drop' < "$G"
kubectl -n d2house rollout restart deploy/approval-request-service >/dev/null && kubectl -n d2house rollout status deploy/approval-request-service --timeout=180s >/dev/null
log "STEP 6 verify service + restored data"
curl -s -m 10 -o /dev/null -w "   GET / -> %{http_code}\n" "http://$S/"
curl -s -m 10 "http://$S/api/employees?nocache=$RANDOM" | python3 -c 'import sys,json; d=json.load(sys.stdin); print("   employees:", len(d), "| DR marker restored:", any(e["name"]=="DR-MARKER-BEFORE-DESTROY" for e in d))'
curl -s -m 10 "http://$S/api/approvals" | python3 -c 'import sys,json; print("   approvals:", len(json.load(sys.stdin)))'
curl -s -m 15 -X POST -H 'Content-Type: application/json' -d '{"requesterId":1,"title":"post-rebuild","content":"dr","steps":[{"step":1,"approverId":2}]}' -o /dev/null -w "   POST /api/approvals -> %{http_code}\n" "http://$S/api/approvals"
log "SERVICE RESTORED (monitoring install follows, not part of service RTO)"
log "STEP 7 monitoring"
config/scripts/install-monitoring.sh >/dev/null 2>&1
kubectl -n monitoring get pods --no-headers | awk '{print $3}' | sort | uniq -c | sed 's/^/   /'
log "DONE"
