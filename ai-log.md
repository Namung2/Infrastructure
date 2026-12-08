# ai-log.md — AI 활용 기록

도구: Claude Code (모델 Claude Fable 5.1), 맥북 로컬 세션. 자동 승인·자동 실행 비활성화.
사전 지침: 저장소 루트의 `CLAUDE.md`에 설계 결정·실행 권한·시크릿 규칙·코드 인수 조건을 먼저 정해 두고 그 안에서 작업했다.

## 1. AI에게 맡긴 일
| 날짜 | 단계 | 맡긴 일 | 검증 방법 |
|---|---|---|---|
| 2026-12-02 | 1. 환경 점검 | 맥북 도구 설치 여부 확인·Homebrew 설치 (terraform, k6, tflint, trivy, conftest, gitleaks, helm) | 각 도구 `--version` 출력 확인. tflint는 brew 저장소에 없어 GitHub 릴리스 sha256 검증 후 설치 |
| 2026-12-02 | 2. 뼈대 | 저장소 구조, .gitignore, CLAUDE.md, tfvars.example, THIRD_PARTY.md 초안 | 사용자 검토 |
| 2026-12-03 | 재해 복구 리허설 | 백업 반출, k3s 버전 고정·sshd 강화 코드 반영, rebuild-all.sh(재배포·복구·검증) | destroy·apply 는 사용자가 실행. 복구 후 표식 행 존재, ID 카운터 연속성, 새 VM 의 sshd·버전·암호화 설정을 명령 출력으로 확인. 시각은 Terraform 로그·kubectl 노드 조건·스크립트 로그에서 가져옴 |
| 2026-12-03 | 8. 리포트 | 구성도·흐름도(Graphviz), k6 원본에서 차트 생성(tests/report/charts.py), REPORT.md 초안, PDF 변환 스크립트, README | 리포트의 수치를 docs/measurements.md 와 대조. 본문에 쓴 집계값(메모리 합계, 변수 수)을 실제 매니페스트·코드에서 다시 계산해 2건 정정. 차트의 자정 넘김 버그를 이미지로 확인해 수정. PDF 를 열어 표·그림 배치 확인 |
| 2026-12-03 | 7. S4 시나리오 | 더미 유출 재현, 회전 스크립트(DB·k3s 토큰), Terraform 토큰 keeper, 검증 절차, 타임라인·포스트모템 초안 | 옛 비밀번호 거부·새 비밀번호 동작·백업 성공·egress 차단·감사 로그를 각각 명령 출력으로 확인. 1차 가용성 측정이 오염된 것을 엔드포인트별 실패 시각으로 판별해 폐기하고 재측정 |
| 2026-12-03 | 7. S1 시나리오 | 가용성 k6·1초 감시·노드 차단·중단 구간 분석 스크립트, toleration/grace period 개선, Terraform 템플릿 변경, 타임라인·포스트모템 초안 | 차단은 사용자 승인 후 실행. 타임라인의 모든 시각은 watch.txt 와 k6 raw 에서 가져왔고, 전후 수치는 같은 노드·같은 부하로 2회 측정해 비교 |
| 2026-12-02 | 6-4. 앱 결함 수정 | approval-request-service 의 requestId 생성을 Mongo 원자 카운터+고유 인덱스로 교체(RequestIdGenerator.java), amd64 이미지 빌드·푸시(v2-atomic-id), 다이제스트 고정 배포 | 기동 로그에서 카운터 시드·고유 인덱스 생성 확인, 병렬 생성 3건이 서로 다른 ID 를 받는지 확인, 같은 k6 로 재측정해 오류 7.9%→0%, 생성 p95 2.48s→153ms, 중복 ID 0 건을 Mongo 집계로 확인 |
| 2026-12-02 | 6. 측정 | k6 스크립트 2종·실행기, 백업/복구 스크립트, 비용 문서. 캐시 on/off·결재 혼합 부하 5회, 백업·복구 RPO/RTO 측정 | k6 요약·raw 결과와 kubectl top 샘플(evidence/load/), 실패 요청을 상태코드별로 집계해 원인 추적. 복구는 표식 행 삽입→복구→사라짐으로 검증 |
| 2026-12-02 | 5. 캐시 계층 | employee-service 앞 nginx proxy_cache(employee-cache) Deployment, Ingress 경로 변경, NetworkPolicy | X-Cache-Status 헤더로 MISS→HIT, POST 우회, 200회 히트율을 curl 로 측정 (evidence/app/*-cache-verify.txt) |
| 2026-12-02 | 5. 앱 배포 | 기존 ERP 매니페스트 분석, Kustomize base(StatefulSet·Deployment replicas 2·PDB·anti-affinity·Traefik Ingress·NetworkPolicy·백업 CronJob)·ha/single overlay 작성, 대시보드 HTML 을 Ingress 경로로 패치, trivy 전/후 스캔, kube-prometheus-stack values | 배포 후 Ingress 로 사원 조회/등록, 결재 생성→gRPC→승인→상태 반영, WebSocket 101, NetworkPolicy 로 인터넷 egress 차단을 curl/exec 로 직접 확인 (evidence/app/). trivy 실패 97→20건 (docs/static-analysis.md) |
| 2026-12-02 | 4. apply·접속 확인 | fetch-kubeconfig 스크립트, 노드·taint·cloud-init·sshd·감사 로그·Secret 암호화 상태 점검 명령 | 사용자가 apply 실행(1분 31초). 노드 5대 Ready, 서버 taint·레이블, passwordauthentication no, audit.log 생성, secrets-encrypt Enabled 를 직접 출력으로 확인 (evidence/terraform/) |
| 2026-12-02 | 4. plan 검증 | 실제 plan 실행·검토 | plan.json 에서 VM 5대 이름(학번 접미사), 오퍼링이 data.small/medium 과 일치, 템플릿 Ubuntu_24.04·Zone DKU 조회 성공을 스크립트로 대조. Conftest 실제 plan 5/5 통과 |
| 2026-12-02 | 3. Terraform | lab1 w9-modules 구조를 k3s-server/k3s-agent 모듈로 변환, cloud-init(k3s 자동 설치·조인, 공개키 전용 SSH, audit log, secrets-encryption), Conftest 정책 4개(P1 학번 접미사, P2 오퍼링 Small/Medium, P3 VM 5대 상한, P4 SSH 비밀번호 금지)와 단위 테스트, check.sh, CI 워크플로 | `terraform/check.sh` 로 fmt·validate·tflint·trivy·conftest 전부 PASS 확인(evidence/static-analysis/). 일부러 어긴 plan 픽스처(plan-bad.json)가 4건 모두 거부되는지 확인. 템플릿을 더미 값으로 렌더링해 YAML 파싱 확인. 실제 plan 은 사용자가 tfvars 작성 후 실행 |

## 2. AI가 틀렸던 사례 (2건 이상 필수)
| # | 날짜 | 무엇을 틀렸나 | 어떻게 발견했나 | 조치 |
|---|---|---|---|---|
| 1 | 2026-12-02 | `check.sh --plan` 에서 trivy 가 `terraform.tfvars.example` 을 열지 못해 FATAL 로 실패하자, AI는 "trivy 가 .tfvars 확장자가 아닌 파일을 못 읽는다"고 원인을 단정하고 `--tf-vars` 옵션을 제거했다. 실제 원인은 사용자가 tfvars 를 채우면서 example 파일이 삭제(이름 변경)된 것이었고, 옵션 자체는 정상이었다 | 이후 `git status` 에 `D terraform/terraform.tfvars.example` 이 보여 파일이 없어진 것을 확인. 파일을 복구하고 같은 옵션을 다시 실행하니 통과 | 파일을 git 에서 복구하고 `--tf-vars` 옵션을 check.sh 와 CI 에 되돌림. 교훈: 도구 오류 메시지("no such file")를 그대로 믿고 파일 존재부터 확인했어야 함 |
| 2 | 2026-12-02 | Kustomize `single` overlay 의 패치 대상을 `labelSelector: "tier in (app, web)"` 로 썼으나 `tier` 라벨은 Pod 템플릿에만 있고 Deployment 메타데이터에는 없어 패치가 아무것도 바꾸지 못했다 | `kubectl kustomize overlays/single` 출력에서 replicas 를 세어 보니 앱 Deployment 가 여전히 2 였다 | Deployment 메타데이터에 있는 `app` 라벨 기준 선택자로 수정하고 다시 빌드해 5개 Deployment 가 replicas 1 이 되는 것을 확인 |
| 5 | 2026-12-02 | 백업 CronJob 을 hostPath 볼륨으로 설계하고 네임스페이스에 PodSecurity `enforce: baseline` 을 걸면서 "baseline 은 hostPath 를 허용한다"고 잘못 알았다. 15분마다 돌던 백업 Job 이 전부 Pod 생성 거부(FailedCreate)로 실패했고, 배포 직후 검증 때는 CronJob 이 아직 실행되지 않아 발견하지 못했다 | 6단계 백업 측정에서 `kubectl get jobs` 가 Failed, `describe job` 이벤트에 `violates PodSecurity "baseline:latest": hostPath volumes` | hostPath → 서버 노드에 바인딩되는 local-path PVC 로 교체. 교훈: CronJob 은 배포 직후 `create job --from=cronjob` 으로 한 번 강제 실행해 검증한다 |
| 6 | 2026-12-02 | approval-processing-service 를 다른 서비스와 똑같이 replicas 2 로 배포했으나, 결재 대기 큐를 프로세스 메모리에 두는 상태 저장 서비스라 복제본끼리 큐가 갈라졌다 | k6 혼합 부하에서 승인 요청 실패, 복제본별 대기 목록 크기가 92/97 로 다름, 양쪽 로그에 'Approval not found' | replicas 1 로 되돌리고 사유를 매니페스트에 주석. 근본 해결(큐의 Redis 외부화)은 리포트 개선 과제 |
| 7 | 2026-12-02 | 결재 승인 충돌을 없애려고 k6 결재자 ID 를 1000+VU 로 바꿨는데, 요청 서비스가 결재자 존재를 사원 DB 로 검증하므로 생성이 전부 400 으로 실패했다 | k6 결과 POST /api/approvals 400 1,609건 | 결재자를 실제 사원(1~8)으로 되돌리고, 충돌은 "각 VU 가 자기 결재만 승인" 방식으로 해결 |
| 8 | 2026-12-02 | 백업 Job 스크립트를 `set -e` 만으로 작성해 `mysqldump \| gzip` 파이프에서 mysqldump 실패가 묻혔다. 13:45~14:00 백업이 20바이트 빈 파일인데 Job 은 Complete 로 기록됐다 | 복구 테스트에서 표식 행이 사라지지 않음 → 덤프 파일 크기 확인 → Job 로그의 connection refused | `pipefail`, 빈 덤프 거부, DB 접속 대기 루프(NetworkPolicy 반영 지연 대응) 추가 후 재검증 통과 |
| 9 | 2026-12-02 | 백업 CronJob 에 `set -o pipefail` 을 넣으면서 `sh -c` 를 그대로 두었다. mongo 이미지의 sh 는 dash 라 `Illegal option -o pipefail` 로 MongoDB 백업이 전부 실패했다 (mysql 이미지는 sh=bash 라 통과해 눈치채기 어려웠다) | S1 준비 중 Pod 목록에 mongodb-backup 실패 Pod 가 쌓인 것을 보고 로그 확인 | 두 CronJob 과 복구 Job 을 `bash -c` 로 변경 후 수동 실행으로 재검증 |
| 10 | 2026-12-03 | 비밀번호 생성 함수를 `tr -dc ... </dev/urandom \| head -c N` 으로 썼다. `set -o pipefail` 아래에서 head 가 먼저 끝나면 tr 이 SIGPIPE(141)로 죽어, 회전 스크립트가 첫 대입문에서 아무 출력 없이 종료했다 (create-secrets.sh 는 같은 함수를 인자 안에서 써서 우연히 통과) | S4 회전 실행 시 출력이 전혀 없어 종료 코드를 확인하니 141. DB 는 변경 전 상태임을 확인 | 파이프 없는 `openssl rand -hex` 로 교체, ERR trap 으로 실패 줄 번호를 출력하게 함 |
| 11 | 2026-12-03 | MongoDB 회전 스크립트가 현재 비밀번호를 mongodb-0 Pod 의 환경변수에서 읽게 했다. 그 값은 Pod 생성 시점에 고정되므로 첫 회전은 성공했지만 두 번째 회전은 인증 실패로 중단됐다(반복 불가능한 절차) | 깨끗한 재측정을 위해 회전을 다시 실행하자 mongodb 단계에서 출력이 끊김 → Secret 값으로 인증은 되는 것을 확인해 "변경 전 상태로 일관"임을 검증 | 현재 비밀번호를 Secret 에서 읽도록 수정, 재실행 성공 |
| 12 | 2026-12-03 | Terraform plan 의 `updated in-place`(user_data 변경)를 보고 "VM 재생성 없음 = 무중단"이라고 사용자에게 안내했다. 실제로는 CloudStack provider 가 user_data 를 바꾸려고 VM 5대를 차례로 재부팅했다 | apply 후 Pod 재시작 횟수가 9로 늘어 있어 원인을 추적, 각 VM 의 `uptime -s` 가 apply 시각(16:01~16:04 UTC)임을 확인 | 시나리오 문서의 표현을 정정하고 "user_data 변경 apply 는 점검 창에서"를 운영 규칙·개선안에 추가. 교훈: plan 의 in-place 는 provider 구현에 따라 재부팅일 수 있으니 1대로 먼저 시험한다 |
| 4 | 2026-12-02 | nginx 캐시 프록시의 `/actuator/` location 에 `proxy_set_header Host` 를 빼먹어 upstream 이름(`employee_backend`, 밑줄 포함)이 Host 헤더로 전달됐고 Tomcat 이 400 을 반환해 readiness 가 계속 실패했다 | `kubectl logs` 의 nginx access log 에 readiness 400 이 반복됨 | Host 헤더 전달 추가, upstream 이름에서 밑줄 제거 후 롤아웃 성공 |
| 3 | 2026-12-02 | 결재 승인 smoke test 에서 AI 가 요청 본문 필드를 `steps[{approverId, order}]`, 승인 요청 ID 필드를 응답의 `id` 로 추측해 400 오류가 났다 | API 가 400 과 함께 `Step number is required`, `Approval not found: requestId=null` 을 반환 | 소스의 DTO(`StepDto.step`, `ProcessingRequest.requestId`)를 읽고 수정. 교훈: 문서화되지 않은 API 는 추측하지 말고 코드부터 확인 |

## 3. 검증 방법 요약
- Terraform: `fmt -check`, `validate`, `plan` 결과를 직접 읽고 자원 수·오퍼링·이름을 확인.
- 정적 분석: tflint, trivy config, conftest 결과 캡처.
- 수치: AI가 제안한 명령으로 직접 측정하고, 리포트의 숫자는 측정 로그와 대조.
