# CLAUDE.md — AI 작업 규칙 (D2house 인프라 최종 과제)

단국대 컴퓨터공학과 「인프라 설계 및 구축」(2026-2학기) 최종 과제. 학번 32224332 조남웅.
이 파일은 Claude Code가 이 저장소에서 작업할 때 따르는 규칙이다. 규칙은 사람이 바꾸며, AI는 임의로 완화하지 않는다.

## 1. 과제 핵심 제약 (채점 기준)
- 인프라 자원은 **전부 Terraform**으로 만든다. 콘솔 생성 자원은 인정되지 않는다. `destroy` 후 `apply`로 재생성 가능해야 한다.
- `terraform fmt -check`, `terraform validate` 통과. `variables.tf`·`outputs.tf` 분리. 실제 값은 `terraform.tfvars.example`에만 예시로 둔다.
- 정적 분석: tflint + trivy config. 결과 캡처를 `evidence/static-analysis/`에 남기고 조치 또는 미조치 사유를 기록한다.
- Policy as Code: `terraform/policy/`의 Conftest(Rego) 규칙 2개 이상을 `terraform show -json plan` 결과에 적용한다.
- 시크릿(API Key, Secret Key, 비밀번호, tfvars, tfstate, kubeconfig, .env)의 **실제 값은 어디에도 적지 않는다**. 제출 전 `gitleaks detect` 통과.
- 오픈소스는 `THIRD_PARTY.md`에 이름·버전·라이선스·출처를 기록한다.
- 시나리오: S1(장애) + S4(보안 사고) 필수, 여유 시 S3(규제). 각각 상황·목표, 분 단위 타임라인, Terraform 변경 포함 조치, 전후 수치, 포스트모템.
- `ai-log.md`: 맡긴 일, AI가 틀렸던 사례(2건 이상), 검증 방법. 사용자가 검증 중 AI 오류를 발견하면 **그 자리에서 즉시 기록**한다.
- 수치는 **실제 측정값만** 쓴다. 측정 전에 리포트에 숫자를 적지 않는다.

## 2. 확정된 설계 (다시 묻지 않는다)
| 항목 | 결정 |
|---|---|
| 클라우드 | Solid Cloud (Apache CloudStack), Zone `DKU`, API `https://dku.kloud.zone/client/api` |
| Provider | `cloudstack/cloudstack` `~> 0.5.0` 고정. 0.6 이상 금지 |
| 템플릿 | `data "cloudstack_template"` 정규식 `^Ubuntu_24.04$` |
| 오퍼링 | `Small`(1 vCPU/2GB), `Medium`(2 vCPU/4GB)을 이름으로 data 조회. Large 이상 금지(정책) |
| 네트워크 | 기본 Shared Network. data source 없음 → `var.shared_network_id`(UUID)로 입력 |
| VM 공통 | `cloudstack_instance`, `user_data = templatefile(...)`, `expunge = true`, `root_disk_size = 20` |
| 쿼터 | 학생 한도 6 vCPU / 12GB. 증설 요청 없음. **k3s 서버 Medium 1 + 에이전트 Small 4 = 정확히 한도** |
| 클러스터 | k3s. 서버(컨트롤 플레인)에 Prometheus·Grafana를 nodeSelector/toleration으로 고정 |
| 접속 | 맥북에서 OpenVPN 연결 후 Terraform·kubectl·k6 실행. VM 안에 Terraform 설치 안 함 |
| SSH | 공개키 전용(`ssh_pwauth: false`). 사용자의 기존 ed25519 공개키를 `var.ssh_public_key`로 전달 |
| k3s 토큰 | `random_password`로 생성, state에만 보관, output은 `sensitive = true` |
| 이름 규칙 | 모든 VM `name`은 `<역할>-<번호>-32224332` 형식 (학번 접미사 필수, 정책으로 검사) |
| 애플리케이션 | **D2house** — 중소기업 총무팀용 사내 결재·사원 관리 ERP. 소스는 `app/erp` 서브모듈(Namung2/ERP-projects) |
| 이미지 | Docker Hub `namung/{employee,approval-request,approval-processing,notification}-service:latest` (amd64) |
| 우선순위 | 1순위 보안·규제, 2순위 가용성 |
| 워커 메모리 | Small 가용 약 1.5GB. JVM 컨테이너 limit 384Mi, `-XX:MaxRAMPercentage` 맞춤 |

## 3. 실행 권한 규칙
- **AI가 직접 실행하지 않는 것**: `terraform apply`, `terraform destroy`, 콘솔 자원 삭제, `git push`, 클러스터에 대한 파괴적 명령(노드 중단, 삭제). 이것들은 사용자가 plan/diff를 확인한 뒤 직접 실행하거나 명시적으로 승인한다.
- AI가 실행해도 되는 것: `terraform fmt/validate/init/plan`, tflint, trivy, conftest, gitleaks, 읽기 전용 `kubectl get/describe/logs`, 로컬 파일 편집, `git add/commit`.
- 자동 승인 모드를 켜지 않는다.

## 4. 시크릿 취급
- API Key, Secret Key, Shared Network ID, 비밀번호는 채팅과 코드에 넣지 않는다. 사용자가 `terraform/terraform.tfvars`를 직접 채운다.
- k8s Secret은 `kubectl create secret` 방식 + `*.example.yaml`만 커밋. 실제 Secret 매니페스트는 `.gitignore`.
- 캡처·리포트의 IP, 키, 계정은 마스킹한다(예: `10.0.xx.xx`, `****`).

## 5. 코드 인수 조건
AI가 넘기는 Terraform 코드는 항상 아래를 통과한 상태여야 한다.
```bash
terraform fmt -check -recursive
terraform validate
tflint --recursive
trivy config terraform/
conftest test <plan.json> -p terraform/policy
```

## 6. 저장소 구조
```
README.md  CLAUDE.md  THIRD_PARTY.md  ai-log.md
docs/        REPORT.md, REPORT.pdf, diagrams/
terraform/   provider.tf variables.tf data.tf main.tf outputs.tf modules/ templates/ policy/ terraform.tfvars.example
app/erp      ERP-projects 서브모듈
config/      k8s/(Kustomize base·overlays), helm/(values), scripts/(k3s·백업)
tests/       k6/, chaos/
scenarios/   S1-failure, S4-security-incident, S3-compliance
evidence/    캡처 (마스킹)
.github/workflows/  fmt·validate·tflint·trivy·conftest·gitleaks
```

## 7. 진행 순서와 확인 지점
1. 환경 점검 ✅ → 2. 뼈대 → 3. Terraform 코드(fmt/validate/tflint/trivy/conftest 통과) → 4. plan 검증 → apply(사용자) → 접속 확인 → 5. 앱 배포 → 6. 측정 → 7. 시나리오 → 8. CI·리포트·패키징.
각 단계 끝에 사용자 확인을 받는다. 질문은 모아서 한 번에 한다.
