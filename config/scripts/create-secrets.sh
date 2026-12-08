#!/usr/bin/env bash
# D2house Secret 생성. 값은 임의 생성하고 화면에 출력하지 않는다. 이미 있으면 건너뛴다.
# 사용: KUBECONFIG=... config/scripts/create-secrets.sh
set -euo pipefail
NS="${NS:-d2house}"
rand() { local s; s=$(openssl rand -hex 32); printf '%s' "${s:0:${1:-24}}"; }  # 파이프 없이 생성 (tr|head 는 pipefail 에서 SIGPIPE 141 로 죽는다)
kubectl get ns "$NS" >/dev/null 2>&1 || kubectl create ns "$NS"
kubectl get ns monitoring >/dev/null 2>&1 || kubectl create ns monitoring
if ! kubectl -n "$NS" get secret mysql-secret >/dev/null 2>&1; then
  kubectl -n "$NS" create secret generic mysql-secret \
    --from-literal=root-password="$(rand 32)" \
    --from-literal=username=erp_app \
    --from-literal=password="$(rand 24)" \
    --from-literal=database=erp_db
  echo "created mysql-secret"
else echo "mysql-secret exists, skip"; fi
if ! kubectl -n "$NS" get secret mongodb-secret >/dev/null 2>&1; then
  kubectl -n "$NS" create secret generic mongodb-secret \
    --from-literal=username=erp_app \
    --from-literal=password="$(rand 24)" \
    --from-literal=database=erp
  echo "created mongodb-secret"
else echo "mongodb-secret exists, skip"; fi
if ! kubectl -n monitoring get secret grafana-admin >/dev/null 2>&1; then
  kubectl -n monitoring create secret generic grafana-admin \
    --from-literal=admin-user=admin \
    --from-literal=admin-password="$(rand 20)"
  echo "created grafana-admin (monitoring)"
else echo "grafana-admin exists, skip"; fi
