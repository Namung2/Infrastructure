#!/usr/bin/env bash
# 서버 노드 PVC(db-backup)의 백업본에서 MySQL 또는 MongoDB 를 복구한다. 복구 Job 은 백업 CronJob 과 같은 이미지·Secret·PVC(db-backup) 를 쓴다.
# 사용: config/scripts/restore-db.sh mysql   [파일명 | latest]
#       config/scripts/restore-db.sh mongodb [파일명 | latest]
set -euo pipefail
export KUBECONFIG="${KUBECONFIG:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
NS=d2house; DB="${1:?mysql|mongodb}"; FILE="${2:-latest}"; TS=$(date +%Y%m%d%H%M%S)
if [[ "$DB" == "mysql" ]]; then
  IMG=mysql:8.0; SEL='-name "*.sql.gz"'
  CMD='for i in $(seq 1 12); do mysqladmin -h mysql -u root -p"$MYSQL_ROOT_PASSWORD" ping >/dev/null 2>&1 && break; sleep 5; done; F=${FILE}; [ "$F" = latest ] && F=$(ls -t /backup/mysql/*.sql.gz | head -1); echo "restoring $F"; set -o pipefail; gunzip -c "$F" | mysql -h mysql -u root -p"$MYSQL_ROOT_PASSWORD"; echo done'
  ENV='[{"name":"MYSQL_ROOT_PASSWORD","valueFrom":{"secretKeyRef":{"name":"mysql-secret","key":"root-password"}}},{"name":"FILE","value":"'"$FILE"'"}]'
else
  IMG=mongo:6.0
  CMD='for i in $(seq 1 12); do mongosh --quiet --host mongodb-0.mongodb --username "$MONGO_USERNAME" --password "$MONGO_PASSWORD" --authenticationDatabase admin --eval "db.adminCommand(\"ping\")" >/dev/null 2>&1 && break; sleep 5; done; F=${FILE}; [ "$F" = latest ] && F=$(ls -t /backup/mongodb/*.archive.gz | head -1); echo "restoring $F"; mongorestore --host mongodb-0.mongodb --username "$MONGO_USERNAME" --password "$MONGO_PASSWORD" --authenticationDatabase admin --gzip --archive="$F" --drop; echo done'
  ENV='[{"name":"MONGO_USERNAME","valueFrom":{"secretKeyRef":{"name":"mongodb-secret","key":"username"}}},{"name":"MONGO_PASSWORD","valueFrom":{"secretKeyRef":{"name":"mongodb-secret","key":"password"}}},{"name":"FILE","value":"'"$FILE"'"}]'
fi
JOB="$DB-restore-$TS"; t0=$(date +%s)
kubectl -n $NS apply -f - <<YAML
apiVersion: batch/v1
kind: Job
metadata: { name: $JOB, namespace: $NS, labels: { app: db-backup } }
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
          image: $IMG
          command: ["bash", "-ec", '$CMD']
          env: $ENV
          securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: ["ALL"] } }
          volumeMounts: [{ name: backup, mountPath: /backup, readOnly: true }]
      volumes: [{ name: backup, persistentVolumeClaim: { claimName: db-backup } }]
YAML
kubectl -n $NS wait --for=condition=complete --timeout=600s job/$JOB
echo "restore $DB: $(( $(date +%s) - t0 ))s (Job 생성→완료)"; kubectl -n $NS logs job/$JOB | tail -3
