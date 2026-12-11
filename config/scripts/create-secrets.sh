#!/usr/bin/env bash
# DB·Grafana Secret 을 임의 값으로 만든다. 값은 출력하지 않고, 이미 있으면 건너뛴다.
set -euo pipefail
NS="${NS:-d2house}"

# tr|head 파이프는 pipefail 에서 SIGPIPE 로 죽으므로 쓰지 않는다
new_password() { local hex; hex=$(openssl rand -hex 32); printf '%s' "${hex:0:${1:-24}}"; }
exists() { kubectl -n "$1" get secret "$2" >/dev/null 2>&1; }

for ns in "$NS" monitoring; do kubectl get ns "$ns" >/dev/null 2>&1 || kubectl create ns "$ns"; done

exists "$NS" mysql-secret || kubectl -n "$NS" create secret generic mysql-secret \
  --from-literal=root-password="$(new_password 32)" \
  --from-literal=username=erp_app \
  --from-literal=password="$(new_password)" \
  --from-literal=database=erp_db

exists "$NS" mongodb-secret || kubectl -n "$NS" create secret generic mongodb-secret \
  --from-literal=username=erp_app \
  --from-literal=password="$(new_password)" \
  --from-literal=database=erp

exists monitoring grafana-admin || kubectl -n monitoring create secret generic grafana-admin \
  --from-literal=admin-user=admin \
  --from-literal=admin-password="$(new_password 20)"

# HTTPS 인증서(d2house-tls)는 install-cert-manager.sh 가 사내 CA 로 발급한다.
