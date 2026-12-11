#!/usr/bin/env bash
# 재해 복구: terraform apply 직후 실행. kubeconfig → Secret·인증서 → 앱 → 백업 복구 → 검증 → 모니터링.
# 사용: rebuild-all.sh [백업 디렉터리=dr-backups]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; cd "$ROOT"
export KUBECONFIG="$ROOT/kubeconfig"
NS=d2house
backups="${1:-$ROOT/dr-backups}"
STATEFUL=(mysql mongodb)
DEPLOYS=(employee-service approval-request-service approval-processing-service notification-service employee-cache dashboard redis)

log() { echo "$(date +%H:%M:%S) $*"; }
ready_nodes() { kubectl get nodes --no-headers 2>/dev/null | awk '$2=="Ready"' | wc -l | tr -d ' '; }
newest() { find "$backups/$1" -name "$2" | sort | tail -1; }

server=$(terraform -chdir=terraform output -raw server_ip)
agents=$(terraform -chdir=terraform output -json agent_ips | tr -d '[]"' | tr ',' ' ')
for host in $server $agents; do ssh-keygen -R "$host" >/dev/null 2>&1 || true; done

log "STEP 1 kubeconfig"
config/scripts/fetch-kubeconfig.sh "$server" >/dev/null
log "STEP 2 wait for 5 nodes Ready"
until [ "$(ready_nodes)" -ge 5 ]; do sleep 5; done
kubectl get nodes --no-headers | awk '{print "   " $1, $2, $5}'

log "STEP 3 secrets + cert-manager + app"
config/scripts/create-secrets.sh >/dev/null
config/scripts/install-cert-manager.sh >/dev/null
# Traefik CRD 가 늦게 등록되면 첫 apply 가 실패하므로 한 번 재시도한다
kubectl apply -k config/k8s/overlays/ha >/dev/null 2>&1 || { sleep 15; kubectl apply -k config/k8s/overlays/ha >/dev/null; }
for name in "${STATEFUL[@]}"; do kubectl -n $NS rollout status "statefulset/$name" --timeout=300s >/dev/null; done
for name in "${DEPLOYS[@]}"; do kubectl -n $NS rollout status "deploy/$name" --timeout=300s >/dev/null; done
log "STEP 4 app pods ready"

log "STEP 5 restore data from $backups"
gunzip -c "$(newest mysql '*.sql.gz')" | kubectl -n $NS exec -i mysql-0 -- sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" 2>/dev/null'
kubectl -n $NS exec -i mongodb-0 -- sh -c 'mongorestore --quiet -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --gzip --archive --drop' < "$(newest mongodb '*.archive.gz')"
kubectl -n $NS rollout restart deploy/approval-request-service >/dev/null
kubectl -n $NS rollout status deploy/approval-request-service --timeout=180s >/dev/null

log "STEP 6 verify"
curl -s -m 10 --cacert d2house-ca.crt -o /dev/null -w "   GET / -> %{http_code}\n" "https://$server/"
curl -s -m 10 --cacert d2house-ca.crt "https://$server/api/employees?nocache=$RANDOM" | python3 -c '
import sys, json
employees = json.load(sys.stdin)
restored = any(e["name"] == "DR-MARKER-BEFORE-DESTROY" for e in employees)
print("   employees:", len(employees), "| DR marker restored:", restored)'
curl -s -m 10 --cacert d2house-ca.crt "https://$server/api/approvals" | python3 -c 'import sys,json; print("   approvals:", len(json.load(sys.stdin)))'
log "SERVICE RESTORED"

log "STEP 7 monitoring"
config/scripts/install-monitoring.sh >/dev/null 2>&1
kubectl -n monitoring get pods --no-headers | awk '{print $3}' | sort | uniq -c | sed 's/^/   /'
log "DONE"
