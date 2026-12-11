#!/usr/bin/env bash
# DB 자격증명 회전: DB 계정 변경 → Secret 갱신 → 앱 롤링 재시작. 값은 출력하지 않는다.
# 사용: rotate-secrets.sh [mysql|mongodb|all]
set -euo pipefail
trap 'echo "$(date +%H:%M:%S) ERROR: exit $? at line $LINENO" >&2' ERR
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
NS=d2house
target="${1:-all}"

new_password() { local hex; hex=$(openssl rand -hex 32); printf '%s' "${hex:0:${1:-24}}"; }
log() { echo "$(date +%H:%M:%S) $*"; }
secret_value() { kubectl -n "$NS" get secret "$1" -o jsonpath="{.data.$2}" | base64 -d; }
restart() { kubectl -n "$NS" rollout restart "deploy/$1" >/dev/null; kubectl -n "$NS" rollout status "deploy/$1" --timeout=180s >/dev/null; }

rotate_mysql() {
  local user database app_pw root_pw
  user=$(secret_value mysql-secret username); database=$(secret_value mysql-secret database)
  app_pw=$(new_password); root_pw=$(new_password 32)
  log "mysql: ALTER USER (app + root)"
  kubectl -n "$NS" exec mysql-0 -- sh -c "mysql -uroot -p\"\$MYSQL_ROOT_PASSWORD\" -e \"ALTER USER '$user'@'%' IDENTIFIED BY '$app_pw'; ALTER USER 'root'@'%' IDENTIFIED BY '$root_pw'; ALTER USER 'root'@'localhost' IDENTIFIED BY '$root_pw'; FLUSH PRIVILEGES;\"" 2>/dev/null
  log "mysql: update Secret"
  kubectl -n "$NS" create secret generic mysql-secret --from-literal=root-password="$root_pw" --from-literal=username="$user" \
    --from-literal=password="$app_pw" --from-literal=database="$database" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  # probe 가 root 비밀번호를 env 로 읽으므로 Pod 를 다시 만들어야 한다 (수십 초 DB 중단)
  log "mysql: recreate mysql-0"
  kubectl -n "$NS" delete pod mysql-0 --wait=true >/dev/null
  kubectl -n "$NS" wait --for=condition=ready pod/mysql-0 --timeout=180s >/dev/null
  log "mysql: restart employee-service"
  restart employee-service
  log "mysql: done"
}

rotate_mongodb() {
  local user database old_pw new_pw
  user=$(secret_value mongodb-secret username); database=$(secret_value mongodb-secret database)
  old_pw=$(secret_value mongodb-secret password); new_pw=$(new_password)
  log "mongodb: changeUserPassword"
  # 현재 비밀번호는 Pod env(생성 시점 값)가 아니라 Secret 에서 읽어야 두 번째 회전부터도 동작한다
  kubectl -n "$NS" exec mongodb-0 -- env OLD="$old_pw" NEW="$new_pw" U="$user" sh -c \
    'mongosh --quiet -u "$U" -p "$OLD" --authenticationDatabase admin admin --eval "db.changeUserPassword(process.env.U, process.env.NEW)"' >/dev/null 2>&1
  log "mongodb: update Secret"
  kubectl -n "$NS" create secret generic mongodb-secret --from-literal=username="$user" --from-literal=password="$new_pw" \
    --from-literal=database="$database" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  log "mongodb: restart approval-request-service"
  restart approval-request-service
  log "mongodb: done"
}

started=$(date +%H:%M:%S)
[[ $target == all || $target == mysql ]] && rotate_mysql
[[ $target == all || $target == mongodb ]] && rotate_mongodb
log "rotation complete (started $started)"
