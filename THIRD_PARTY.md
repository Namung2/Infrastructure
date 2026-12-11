# THIRD_PARTY.md — 오픈소스 사용 목록

| 이름 | 버전 | 라이선스 | 출처 | 용도 |
|---|---|---|---|---|
| Terraform | 1.17.2 | BUSL-1.1 | https://github.com/hashicorp/terraform | 인프라 코드 실행 |
| terraform-provider-cloudstack | 0.5.0 | MPL-2.0 | https://github.com/cloudstack/terraform-provider-cloudstack | Solid Cloud(CloudStack) 자원 생성 |
| terraform-provider-random | 3.9.1 | MPL-2.0 | https://github.com/hashicorp/terraform-provider-random | k3s 조인 토큰 생성 |
| cloud-init | (Ubuntu 24.04 템플릿 내장) | Apache-2.0 / GPL-3.0 (듀얼) | https://github.com/canonical/cloud-init | VM 초기 설정 (수정 없이 사용) |
| GitHub Actions: setup-terraform, setup-tflint, trivy-action, gitleaks-action | v3 / v4 / 0.28.0 / v2 | MPL-2.0 / MIT / Apache-2.0 / MIT | github.com/hashicorp, terraform-linters, aquasecurity, gitleaks | CI 정적 검사 |
| dku-infra-course/lab1 (w9-modules) | main (2026-12) | 강의 자료 (수업 내 사용 허용) | https://github.com/dku-infra-course/lab1 | Terraform 모듈 구조·cloud-init 템플릿 참고 |
| k3s | v1.37.2+k3s1 (containerd 2.3.7) | Apache-2.0 | https://github.com/k3s-io/k3s | 경량 Kubernetes |
| Traefik (k3s 내장) | 3.7.15 | MIT | https://github.com/traefik/traefik | Ingress Controller |
| kube-prometheus-stack (Helm) | chart 94.4.0 (operator v0.95.2) | Apache-2.0 | https://github.com/prometheus-community/helm-charts | Prometheus·Grafana 모니터링 |
| CoreDNS / metrics-server / local-path-provisioner (k3s 내장) | 1.14.7 / 0.9.0 / 0.0.37 | Apache-2.0 | https://github.com/k3s-io/k3s | 클러스터 DNS·메트릭·스토리지 |
| cert-manager (Helm) | v1.21.3 | Apache-2.0 | https://github.com/cert-manager/cert-manager | 사내 CA, HTTPS 인증서 발급·자동 갱신 |
| WireGuard (리눅스 커널 모듈, wireguard-tools) | Ubuntu 24.04 패키지 | GPL-2.0 | https://www.wireguard.com | 노드 간 Pod 트래픽 암호화 (flannel wireguard-native, 수정 없이 사용) |
| Python (python:3.12-alpine) | 3.12 | PSF-2.0 | https://hub.docker.com/_/python | 알림 웹훅 수신기 |
| Prometheus | (차트 버전 따름) | Apache-2.0 | https://prometheus.io | 메트릭 수집 |
| Grafana | (차트 버전 따름) | AGPL-3.0 | https://grafana.com | 대시보드 (수정 없이 사용, 네트워크 서비스 제공 아님) |
| Redis | 7.2 (redis:7.2-alpine) | BSD-3-Clause | https://redis.io | 캐시 (7.4 이전 BSD 라이선스 버전 사용) |
| MySQL Community | 8.0.46 (mysql:8.0) | GPL-2.0 | https://www.mysql.com | employee-service DB (수정 없이 컨테이너로 실행) |
| MongoDB Community | 6.0 (mongo:6.0) | SSPL-1.0 | https://www.mongodb.com | approval-request-service DB (내부 서비스용, 서비스 제공 아님) |
| k6 | 2.4.0 | AGPL-3.0 | https://github.com/grafana/k6 | 부하 테스트 도구 |
| tflint | 0.66.0 | MPL-2.0 | https://github.com/terraform-linters/tflint | Terraform 린트 |
| Trivy | 0.76.2 | Apache-2.0 | https://github.com/aquasecurity/trivy | IaC 정적 분석 |
| Conftest / OPA | 0.71.1 | Apache-2.0 | https://github.com/open-policy-agent/conftest | Policy as Code |
| gitleaks | 8.30.1 | MIT | https://github.com/gitleaks/gitleaks | 시크릿 스캔 |
| Helm | 4.3.2 | Apache-2.0 | https://github.com/helm/helm | 차트 설치 |
| kubectl / Kustomize | 1.34.1 / 5.7.1 | Apache-2.0 | https://kubernetes.io | 클러스터 조작·매니페스트 관리 |
| nginx (unprivileged) | 1.27-alpine | BSD-2-Clause | https://github.com/nginx/docker-nginx-unprivileged | 대시보드 정적 파일 서빙 |
| Spring Boot (ERP 앱) | (app/erp 기준) | Apache-2.0 | https://spring.io | 애플리케이션 프레임워크 |
| Vue.js (ERP 대시보드) | (app/erp 기준) | MIT | https://vuejs.org | 프런트엔드 |
| Graphviz / pandoc / matplotlib | 16.1.2 / 3.14 / 3.11 | EPL-2.0 / GPL-2.0+ / PSF 기반 | graphviz.org, pandoc.org, matplotlib.org | 구성도·PDF·차트 생성 (도구로만 사용) |
| shellcheck | 0.12.0 | GPL-3.0 | https://github.com/koalaman/shellcheck | 셸 스크립트 린트 (도구로만 사용) |
| Namung2/ERP-projects | main | 본인 저작 | https://github.com/Namung2/ERP-projects | 애플리케이션 소스 (서브모듈) |

"(설치 시 기록)" 항목은 해당 단계에서 실제 설치 버전으로 갱신한다. GPL/AGPL/SSPL 항목은 소스 수정 없이 바이너리·컨테이너로 실행만 하며 재배포하지 않는다.
