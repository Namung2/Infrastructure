#!/usr/bin/env bash
# S4 대응: DB 자격증명 회전. 새 비밀번호를 생성해 DB 계정을 바꾸고, k8s Secret 을 갱신하고, 앱을 롤링 재시작한다.
# 사용: config/scripts/rotate-secrets.sh [mysql|mongodb|all]   (값은 화면에 출력하지 않는다)
set -euo pipefail
trap 'echo "$(date +%H:%M:%S) ERROR: exit $? at line $LINENO" >&2' ERR
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
NS=d2house; WHAT="${1:-all}"; TS=$(date +%H:%M:%S)
rand() { local s; s=$(openssl rand -hex 32); printf '%s' "${s:0:${1:-24}}"; }  # 파이프 없이 생성 (tr|head 는 pipefail 에서 SIGPIPE 141 로 죽는다)
log() { echo "$(date +%H:%M:%S) $*"; }
get() { kubectl -n $NS get secret "$1" -o jsonpath="{.data.$2}" | base64 -d; }

rotate_mysql() {
  local user db newpw newroot
  user=$(get mysql-secret username); db=$(get mysql-secret database); newpw=$(rand 24); newroot=$(rand 32)
  log "mysql: ALTER USER (app + root)"
  kubectl -n $NS exec mysql-0 -- sh -c "mysql -uroot -p\"\$MYSQL_ROOT_PASSWORD\" -e \"ALTER USER '$user'@'%' IDENTIFIED BY '$newpw'; ALTER USER 'root'@'%' IDENTIFIED BY '$newroot'; ALTER USER 'root'@'localhost' IDENTIFIED BY '$newroot'; FLUSH PRIVILEGES;\"" 2>/dev/null
  log "mysql: update k8s Secret"
  kubectl -n $NS create secret generic mysql-secret --from-literal=root-password="$newroot" --from-literal=username="$user" --from-literal=password="$newpw" --from-literal=database="$db" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  # mysql-0 의 probe 가 Secret 의 root 비밀번호를 쓰므로 Pod 를 재생성해 새 env 를 읽게 한다 (수십 초 DB 중단 = 회전 비용, 타임라인에 기록)
  log "mysql: recreate mysql-0 so probes/env use the new password"
  kubectl -n $NS delete pod mysql-0 --wait=true >/dev/null
  kubectl -n $NS wait --for=condition=ready pod/mysql-0 --timeout=180s >/dev/null
  log "mysql: rollout restart employee-service"
  kubectl -n $NS rollout restart deploy/employee-service >/dev/null
  kubectl -n $NS rollout status deploy/employee-service --timeout=180s >/dev/null
  log "mysql: done"
}
rotate_mongodb() {
  local user db newpw
  local curpw
  user=$(get mongodb-secret username); db=$(get mongodb-secret database); curpw=$(get mongodb-secret password); newpw=$(rand 24)
  log "mongodb: changeUserPassword"
  # 현재 비밀번호는 Pod env(최초 값으로 고정됨)가 아니라 Secret 에서 읽는다 → 두 번째 회전부터도 동작(반복 가능)
  kubectl -n $NS exec mongodb-0 -- env CUR="$curpw" NEW="$newpw" U="$user" sh -c 'mongosh --quiet -u "$U" -p "$CUR" --authenticationDatabase admin admin --eval "db.changeUserPassword(process.env.U, process.env.NEW)"' >/dev/null 2>&1
  log "mongodb: update k8s Secret"
  kubectl -n $NS create secret generic mongodb-secret --from-literal=username="$user" --from-literal=password="$newpw" --from-literal=database="$db" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  log "mongodb: rollout restart approval-request-service"
  kubectl -n $NS rollout restart deploy/approval-request-service >/dev/null
  kubectl -n $NS rollout status deploy/approval-request-service --timeout=180s >/dev/null
  log "mongodb: done"
}
[[ "$WHAT" == all || "$WHAT" == mysql ]] && rotate_mysql
[[ "$WHAT" == all || "$WHAT" == mongodb ]] && rotate_mongodb
log "rotation complete (started $TS)"
