# Secrets (실제 값은 커밋하지 않는다)

Secret 은 `kubectl create secret` 으로 클러스터에만 만든다. 이 디렉터리에는 키 이름만 보여 주는 `*.example.yaml` 과 생성 스크립트만 둔다.
실제 매니페스트(`*.yaml`, `.example` 아님)는 `.gitignore` 로 제외된다.

```bash
# 임의 비밀번호로 Secret 3개 생성 (mysql-secret, mongodb-secret, grafana-admin)
../scripts/create-secrets.sh
# 생성된 값은 출력하지 않는다. 필요하면: kubectl -n d2house get secret mysql-secret -o jsonpath='{.data.password}' | base64 -d
```

| Secret | 키 | 사용처 |
|---|---|---|
| mysql-secret | root-password, username, password, database | mysql StatefulSet, employee-service, 백업 CronJob |
| mongodb-secret | username, password, database | mongodb StatefulSet, approval-request-service, 백업 CronJob |
| grafana-admin (monitoring ns) | admin-user, admin-password | kube-prometheus-stack |
| d2house-tls | tls.crt, tls.key (자체 서명, 365일) | Traefik TLSStore default → HTTPS :443 |
