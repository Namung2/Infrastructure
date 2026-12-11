# S4 보안 사고 — 시크릿 유출이 의심되고 비정상 외부 통신 가능성이 있다

> 안전 규칙: 모든 재현은 본인 환경에서, **더미 시크릿**과 실제 클러스터의 테스트 데이터로만 수행했다. 실제 공격 도구·타인 시스템·실제 개인정보는 쓰지 않았다.

## 1. 상황 설정과 대응 목표
- 상황: 2026-12-03 새벽, 개발자가 DB 비밀번호·토큰이 적힌 배포 메모(`docs/deploy-notes.md`)를 저장소에 올리려 한다. 공개 저장소이므로 올라가면 즉시 유출이다. 또한 원본 ERP 매니페스트는 NetworkPolicy 가 없어, 탈취된 자격증명이나 침해된 Pod 가 외부로 데이터를 내보낼 수 있다.
- 대응 목표: (1) 유출을 **커밋 전에 탐지·차단**, (2) 노출 의심 자격증명을 **10분 안에 전부 회전**하고 옛 값이 거부됨을 확인, (3) 침해된 Pod 의 **외부 통신·횡적 이동 차단**을 검증, (4) 누가 Secret 에 접근했는지 **감사 기록**으로 확인.

## 2. 타임라인 (2026-12-03, 근거: evidence/security/s4-timeline.txt, *-leak-detection.txt)
| 시각 | 관측·조치 |
|---|---|
| 00:07:35 | **탐지**: 더미 자격증명 4줄이 든 메모를 `git add`. `gitleaks protect --staged` 가 3건 검출(github-pat 1, generic-api-key 2) → 커밋 차단. 같은 검사가 CI `secrets` job 에서도 돈다 |
| 00:07:35 | **격리**: 스테이징 해제·파일 삭제. `gitleaks detect` 로 작업 트리와 커밋 이력에 유출 없음 확인 |
| 00:07:35 | **판단**: 메모에 적힌 종류의 자격증명(DB 비밀번호, 클러스터 토큰)은 모두 노출된 것으로 간주하고 회전 결정 |
| 00:32~00:34 | 1차 회전 시도 실패: 회전 스크립트가 비밀번호 생성 단계에서 SIGPIPE(141)로 종료. DB·Secret 은 변경 전 상태로 일관됨을 확인 후 스크립트 수정 (ai-log #10) |
| 00:34:14 | **회전 시작** (`config/scripts/rotate-secrets.sh all`): MySQL 앱·root 계정 `ALTER USER` |
| 00:34:16 | k8s Secret `mysql-secret` 갱신 |
| 00:34:17~00:34:53 | mysql-0 재생성(새 Secret 을 읽도록), Ready 까지 36초 |
| 00:34:53~00:35:31 | employee-service 롤링 재시작 |
| 00:35:33~00:36:14 | MongoDB `changeUserPassword` → Secret 갱신 → approval-request-service 롤링 재시작. **회전 완료 (2분 2초)** |
| 00:36:33 | **검증**: 옛 MySQL 비밀번호 `Access denied`, 옛 MongoDB 비밀번호 `Authentication failed` |
| 00:36:33 | 새 자격증명으로 사원 조회 200, 결재 생성 201 |
| 00:36:38 | 백업 Job 2종이 새 자격증명으로 성공 (8s, 5s) |
| 00:36:52 | **유출 경로 검증**: D2house Pod → 인터넷 차단, employee → mongodb(허용되지 않은 DB) 차단 |
| 00:36:56 | **감사 로그**: 최근 Secret 접근 주체 = kubelet(system:node:*) watch, system:admin get (회전 스크립트). 그 외 주체 없음 |
| 00:38:04 | 대조군: NetworkPolicy 없는 네임스페이스의 Pod 는 인터넷 도달 가능(= 원본 매니페스트 상태) |
| 00:40:35~00:44:35 | 회전 영향 재측정(부하 1개, 20 req/s): 회전 절차를 한 번 더 실행. MongoDB 단계가 Pod env 의 옛 비밀번호를 써서 실패 → Secret 에서 읽도록 수정 후 성공 (ai-log #11) |
| 01:01:50~01:04:10 | **Terraform apply** (`-var k3s_token_rotation=2026-12-03`, 사용자 실행): `random_password.k3s_token` 교체 + VM 5대 user_data 갱신. plan 은 "update in-place" 였지만 **CloudStack 이 user_data 반영을 위해 VM 5대를 차례로 재부팅**했다(각 VM `uptime -s` 로 확인). 재생성은 아니어서 디스크·PVC·노드 등록은 유지됐고, 약 2분 30초 만에 전 노드 Ready 로 복귀(부하 없이 관측한 값. 12-11 에 부하를 걸고 다시 재니 서비스 전면 중단은 약 7분 30초였다 — docs/measurements.md 14절) |
| 01:06:10 | 서버에서 `k3s token rotate` 로 새 토큰 적용 (`config/scripts/rotate-k3s-token.sh`) |
| 01:06:11~01:06:37 | 에이전트 4대의 토큰 교체 + k3s-agent 재시작 (27초, 컨테이너는 유지) |
| 01:06:48 | **검증**: 5개 노드 설정의 토큰 해시 = Terraform state 토큰 해시, 서버 재시작 후 /readyz ok, 전 노드 Ready, `terraform plan` = No changes |

## 3. 조치와 설계 변경
| 구분 | 내용 | 파일 |
|---|---|---|
| 탐지 | gitleaks 를 커밋 전(`gitleaks protect --staged`)과 CI(`.github/workflows/ci.yml` secrets job)에 배치. provider 캐시만 예외 | .gitleaks.toml, ci.yml |
| 시크릿 저장 | 원본의 평문 3곳(mysql-secret stringData `admin`, MongoDB env `root/admin`, URI 내 비밀번호) 제거. Secret 은 스크립트가 임의 생성해 클러스터에만 존재, 매니페스트에는 `secretKeyRef` 와 `$(VAR)` 조합만 | config/k8s/base, config/scripts/create-secrets.sh |
| 회전 | `rotate-secrets.sh`: DB 계정 변경 → Secret 갱신 → 롤링 재시작. 값은 출력하지 않음. 반복 실행 가능 | config/scripts/rotate-secrets.sh |
| **Terraform** | k3s 조인 토큰(`random_password.k3s_token`)에 `keepers = { rotation = var.k3s_token_rotation }` 추가. 변수 값을 바꿔 apply 하면 새 토큰이 생성되고(plan: 1 add / 5 change in-place / 1 destroy. VM 재생성은 없지만 user_data 갱신 때문에 VM 이 재부팅된다 — 계획된 점검 시간에 적용해야 함), `rotate-k3s-token.sh` 가 실행 중인 서버(`k3s token rotate`)와 에이전트에 적용 | terraform/main.tf, variables.tf, evidence/security/s4-terraform-plan.txt, config/scripts/rotate-k3s-token.sh |
| 네트워크 | default-deny(ingress+egress) + 호출 관계별 허용. 앱은 DNS 와 지정된 내부 서비스로만 나갈 수 있음 | config/k8s/base/networkpolicy.yaml |
| 저장 암호화·감사 | k3s `secrets-encryption: true`, kube-apiserver 감사 로그 365일 보존 (Terraform cloud-init) | terraform/templates/cloud-init-server.tftpl |
| 최소 권한 | 앱은 MySQL root 대신 `erp_app` 계정, Pod 에 ServiceAccount 토큰 미마운트, non-root·capabilities drop | config/k8s/base |

## 4. 대응 전후 수치
| 지표 | 대응 전 (원본 ERP 매니페스트 기준) | 대응 후 |
|---|---|---|
| 저장소 내 평문 자격증명 | 3곳 | 0 (gitleaks 이력 스캔 no leaks) |
| 유출 시도 탐지 | 검사 없음 | 커밋 전 3/3 검출, 커밋 이력 유출 0 |
| Pod → 인터넷 egress | 도달 가능 (대조군으로 확인) | 차단 |
| 허용되지 않은 DB 로의 횡적 이동 (employee → mongodb) | 가능 (정책 없음) | 차단 |
| 자격증명 회전 소요 | 절차 없음 (매니페스트 수정·전체 재배포) | 스크립트 1회 2분 2초 (MySQL 78s + MongoDB 41s) |
| 회전 후 옛 자격증명 | - | 거부됨 (Access denied / Authentication failed) |
| 회전 중 서비스 영향 (20 req/s, 4분) | - | 실패 282/4,770 (5.9%): 사원 API 57초 중단(mysql-0 재생성), 결재 API 502 8건 |
| k8s 매니페스트 trivy 실패 | 97건 | 20건 (사유 문서화) |
| Secret 접근 감사 | 기록 없음 | 감사 로그로 주체·동작 확인 가능 (365일 보존) |

## 5. 포스트모템
- **근본 원인**: (1) 자격증명을 코드·메모에 평문으로 두는 관행(원본 매니페스트가 그 예). (2) 유출되더라도 피해를 제한할 네트워크 통제가 없었다. (3) 회전 절차가 없어 "유출 = 장시간 노출" 이었다.
- **잘된 점**: 탐지가 커밋 전 단계에 있어 공개 저장소로 나가기 전에 막았다. 회전이 스크립트화되어 2분에 끝났고 옛 값 거부까지 자동 검증 가능했다. NetworkPolicy 가 사전에 적용돼 있어 "자격증명을 얻어도 클러스터 밖으로 못 나가고, 허용되지 않은 DB 에는 닿지 못한다"를 실측으로 보였다.
- **미흡했던 점 (실제로 겪음)**: 회전 스크립트를 사고 당일 처음 실행해 두 번 실패했다(SIGPIPE, 옛 env 참조). Terraform 의 "update in-place" 를 무중단으로 오해해, 토큰 회전 apply 가 VM 5대 재부팅을 일으킨다는 것을 사전에 알지 못했다(부하 측정 없이 진행되어 영향 수치는 없음. 자동 복구는 확인). 비상 절차는 평시에 리허설해야 한다. 회전 중 사원 API 가 57초 중단됐다(MySQL Pod 재생성 방식).
- **재발 방지·다음 개선**:
  1. 회전 무중단화: MySQL 8 의 이중 비밀번호(`ALTER USER ... RETAIN CURRENT PASSWORD`)로 앱 재시작이 끝난 뒤 옛 비밀번호를 폐기하고, probe 는 root 비밀번호 대신 전용 헬스체크 계정을 쓰게 해 DB Pod 재생성을 없앤다.
  2. 분기 1회 회전 리허설을 운영 절차에 넣고, Secret 생성 시각을 Prometheus 로 노출해 "90일 초과 자격증명" 알림을 만든다.
  3. git pre-commit hook 으로 gitleaks 를 강제(현재는 수동 실행 + CI). 
  4. 공격자가 이미 Pod 안에 있는 경우를 대비해 Falco 같은 런타임 탐지와 egress 시도 로그(거부된 연결 수 알림)를 추가한다.
  5. user_data 가 바뀌는 Terraform 변경은 재부팅을 동반하므로, 토큰처럼 런타임에 바꿀 수 있는 값은 user_data 에서 분리(예: 별도 프로비저닝 단계)하거나 점검 창에서만 apply 한다.
  6. 외부 Secret 저장소(Vault/External Secrets) 도입 시 회전을 자동화할 수 있다 — 현재 규모(노드 5대)에서는 과하므로 사용자 수 증가 시점에 검토.
