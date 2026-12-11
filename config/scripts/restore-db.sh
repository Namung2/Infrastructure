#!/usr/bin/env bash
# 백업 PVC(db-backup)의 덤프로 MySQL 또는 MongoDB 를 복구한다.
# 사용: restore-db.sh <mysql|mongodb> [파일 경로|latest]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
NS=d2house
db="${1:?usage: $0 <mysql|mongodb> [file|latest]}"
file="${2:-latest}"
job="$db-restore-$(date +%Y%m%d%H%M%S)"

secret_env() { printf '{"name":"%s","valueFrom":{"secretKeyRef":{"name":"%s","key":"%s"}}}' "$1" "$2" "$3"; }

case "$db" in
  mysql)
    image=mysql:8.0
    ping='mysqladmin -h mysql -u root -p"$MYSQL_ROOT_PASSWORD" ping'
    newest='ls -t /backup/mysql/*.sql.gz | head -1'
    load='gunzip -c "$dump" | mysql -h mysql -u root -p"$MYSQL_ROOT_PASSWORD"'
    env="[$(secret_env MYSQL_ROOT_PASSWORD mysql-secret root-password)]" ;;
  mongodb)
    image=mongo:6.0
    auth='--host mongodb-0.mongodb -u "$MONGO_USERNAME" -p "$MONGO_PASSWORD" --authenticationDatabase admin'
    ping="mongosh --quiet $auth --eval 'db.adminCommand({ping:1})'"
    newest='ls -t /backup/mongodb/*.archive.gz | head -1'
    load="mongorestore $auth --gzip --archive=\"\$dump\" --drop"
    env="[$(secret_env MONGO_USERNAME mongodb-secret username),$(secret_env MONGO_PASSWORD mongodb-secret password)]" ;;
  *) echo "unknown db: $db" >&2; exit 1 ;;
esac

# 짧게 사는 Job 은 NetworkPolicy 허용 목록에 반영되기 전에 접속하면 거부되므로 먼저 기다린다
script="set -eo pipefail
for _ in \$(seq 12); do $ping >/dev/null 2>&1 && break; sleep 5; done
dump='$file'; [ \"\$dump\" = latest ] && dump=\$($newest)
echo \"restoring \$dump\"
$load
echo done"

started=$(date +%s)
kubectl -n "$NS" apply -f - <<YAML
apiVersion: batch/v1
kind: Job
metadata: { name: $job, namespace: $NS, labels: { app: db-backup } }
spec:
  backoffLimit: 0
  ttlSecondsAfterFinished: 3600
  template:
    metadata: { labels: { app: db-backup } }
    spec:
      restartPolicy: Never
      automountServiceAccountToken: false
      nodeSelector: { d2house.io/role: control-plane }
      tolerations: [{ key: node-role.kubernetes.io/control-plane, operator: Exists, effect: NoSchedule }]
      securityContext: { runAsNonRoot: true, runAsUser: 999, runAsGroup: 999, fsGroup: 999, seccompProfile: { type: RuntimeDefault } }
      containers:
        - name: restore
          image: $image
          command: ["bash", "-c"]
          args:
            - |
$(sed 's/^/              /' <<<"$script")
          env: $env
          securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: ["ALL"] } }
          volumeMounts: [{ name: backup, mountPath: /backup, readOnly: true }]
      volumes: [{ name: backup, persistentVolumeClaim: { claimName: db-backup } }]
YAML
kubectl -n "$NS" wait --for=condition=complete --timeout=600s "job/$job"
echo "restore $db: $(($(date +%s) - started))s"
kubectl -n "$NS" logs "job/$job" | tail -3
