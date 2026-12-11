# D2house — 중소기업 총무팀용 사내 결재·사원 관리 ERP 인프라

단국대학교 컴퓨터공학과 「인프라 설계 및 구축」 2026-2학기 최종 과제 · 32224332 조남웅
공개 저장소: https://github.com/Namung2/Infrastructure

Solid Cloud(Apache CloudStack) 위에 **Terraform 으로 k3s 클러스터(서버 1 + 워커 4)를 만들고**, Spring Boot 마이크로서비스 4개로 된 사내 ERP 를 올려 성능·가용성·보안·비용을 측정하고 장애·보안 사고 시나리오를 재현·대응했다. 우선순위는 1) 보안·규제 2) 가용성.

- 리포트: [docs/REPORT.md](docs/REPORT.md) · [docs/REPORT.pdf](docs/REPORT.pdf)
- 시나리오: [S1 장애](scenarios/S1-failure/README.md) · [S4 보안 사고](scenarios/S4-security-incident/README.md) · [S3 규제](scenarios/S3-compliance/README.md)
- 측정 원장: [docs/measurements.md](docs/measurements.md) · 정적 분석: [docs/static-analysis.md](docs/static-analysis.md) · 비용: [docs/cost.md](docs/cost.md) · 오픈소스: [THIRD_PARTY.md](THIRD_PARTY.md)

## 구성도
![architecture](docs/diagrams/architecture.png)

## 주요 수치 (모두 실측, 근거는 docs/measurements.md 와 evidence/)
| 항목 | 값 |
|---|---|
| 인프라 생성 | `terraform apply` 1분 31초, 노드 5대 Ready 까지 약 4분 |
| 사원 조회 (50 VU) | 127.5 req/s, p95 133ms, 오류 0% (캐시 on) / p95 198ms (캐시 off) |
| 결재 혼합 부하 (30 VU) | 앱 결함 수정 전 오류 7.9%·생성 p95 2.48s → 수정 후 0%·153ms |
| 노드 장애 페일오버 (S1) | 복구 375초 → 64초, 실패 요청 24.9% → 4.7% |
| 시크릿 유출 대응 (S4) | 커밋 전 탐지 3/3, DB 자격증명 회전 2분 2초, 옛 값 거부·egress 차단 확인 |
| 백업·복구 | RPO 15분(백업 주기), DB 복구 9초 |
| 재해 복구 리허설 | destroy 58초 → apply·재배포·데이터 복구까지 약 8분 (표식 데이터 복구 확인) |
| 규제 요건 (S3) | 가상 요건 6개 중 4 → 6개 충족: HTTPS 전용(사내 CA 자동 갱신), 노드 간 WireGuard, MySQL TLS, 운영·개발 RBAC 분리 |
| 전송 암호화 전후 | 노드 간 패킷에서 평문 SQL·데이터 18패킷 → 0패킷. p95 133 → 199ms (SLO 500ms 이내) |
| 알림 | 5종 등록, 4종을 실제 장애로 발화 확인 (85초~109초, 백업 지연 35분) |
| 정적 분석 | Terraform 지적 0건, k8s 매니페스트 trivy 실패 97 → 19건(사유 기록) |
| 비용 (AWS 서울 환산) | 약 $123.5/월, 100명 기준 사용자당 $1.24 |

## 실행 방법
사전 준비: terraform ≥ 1.5, kubectl, helm, k6, tflint, trivy, conftest, gitleaks. Solid Cloud VPN 연결.
```bash
git clone --recurse-submodules https://github.com/Namung2/Infrastructure && cd Infrastructure

# 1) 인프라 (VM 5대 + k3s)
cd terraform && cp terraform.tfvars.example terraform.tfvars     # api_key, secret_key, shared_network_id, ssh_public_key 입력
./check.sh --plan                                                # fmt·validate·tflint·trivy·conftest + plan + 정책 검사
terraform apply tfplan
../config/scripts/fetch-kubeconfig.sh $(terraform output -raw server_ip) && export KUBECONFIG=$(pwd)/../kubeconfig && cd ..

# 2) 애플리케이션과 모니터링
config/scripts/create-secrets.sh                                 # 임의 비밀번호로 Secret 생성 (값은 출력하지 않음)
config/scripts/install-cert-manager.sh                           # 사내 CA 와 HTTPS 인증서 발급 → d2house-ca.crt
kubectl apply -k config/k8s/overlays/ha
config/scripts/install-monitoring.sh

# 3) 확인: https://<server-ip>/ (대시보드), /api/employees, Grafana :30030
config/scripts/make-kubeconfig.sh                                # 개발자용 읽기 전용 kubeconfig (8시간)
# 4) 측정·시나리오
curl --cacert d2house-ca.crt https://<server-ip>/api/employees   # 사내 CA 로 검증
tests/k6/run.sh tests/k6/employees-read.js cache-on
tests/chaos/node-kill.sh <agent-ip> out.txt                      # S1 (본인 환경에서만)
config/scripts/rotate-secrets.sh all                             # S4 회전
# 5) 정리
cd terraform && terraform destroy
```

## 디렉터리
| 경로 | 내용 |
|---|---|
| `terraform/` | provider·variables·data·main·outputs, `modules/k3s-{server,agent}`, cloud-init 템플릿, `policy/`(Conftest), `check.sh` |
| `config/k8s/` | Kustomize `base` + `overlays/{ha,single}`, `monitoring/`, `secrets/*.example.yaml` |
| `config/helm/`, `config/scripts/` | kube-prometheus-stack values, kubeconfig·Secret·백업·복구·회전 스크립트 |
| `app/erp` | ERP 애플리케이션 소스 (서브모듈 Namung2/ERP-projects) |
| `tests/` | k6 부하 스크립트, 장애 주입·감시 스크립트, 리포트 차트 생성기 |
| `scenarios/` | S1, S4, S3 타임라인·조치·포스트모템 |
| `evidence/` | 검사 로그, k6 결과, 감시 로그, 캡처 (IP·ID 마스킹) |
| `docs/` | REPORT, measurements(측정 원장), static-analysis, cost, backlog, diagrams |
| `.github/workflows/ci.yml` | fmt·validate·tflint·trivy·conftest·gitleaks 자동 실행 |

## 주의
`terraform.tfvars`, `*.tfstate`, `kubeconfig`, `plan.json` 은 커밋하지 않는다(.gitignore). 커밋 전 `gitleaks protect --staged` 를 실행한다.
