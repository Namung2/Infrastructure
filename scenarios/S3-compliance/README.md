# S3 규제 — 금융 고객사 도입 검토로 규제 요건이 생긴다

## 1. 상황 설정과 대응 목표
- 상황: D2house 를 금융 계열 고객사가 도입하려 한다. 과제의 가상 요건 여섯 가지(접근 기록 12개월 보존, 저장·전송 구간 암호화, 운영·개발 접근 분리, 변경 승인 기록, RTO 4시간·RPO 15분)를 충족해야 한다.
- 2026-12-03 시점 점검 결과 여섯 중 **네 가지만 충족**했고, 전송 구간 암호화와 운영·개발 접근 분리가 빠져 있었다(리포트 초판에 "미구현"으로 기록).
- 대응 목표: 미충족 두 요건을 구현하고, 여섯 요건 모두를 **명령 출력으로 입증**한다. 서비스 중단 없이 적용한다.

## 2. 요건별 점검 (대응 전)
| # | 요건 | 대응 전 상태 | 판정 |
|---|---|---|---|
| 1 | 접근 기록 12개월 보존 | kube-apiserver 감사 로그 `audit-log-maxage=365` (Terraform cloud-init) | 충족 |
| 2 | 저장 구간 암호화 | k3s `secrets-encryption` Enabled | 충족 |
| 3 | 전송 구간 암호화 | Ingress 가 HTTP(80)만 제공 | **미충족** |
| 4 | 운영·개발 접근 분리 | 관리자 kubeconfig 하나를 모두가 사용 | **미충족** |
| 5 | 변경 승인 기록 | Git 이력, CI 정적 검사, apply 는 사람이 plan 확인 후 실행 | 충족 (CI 는 액션 버전 오류로 실패 중이던 것을 같은 날 수정) |
| 6 | RTO 4시간 / RPO 15분 | 전체 재생성+데이터 복구 실측 약 8분 / 백업 15분 주기 | 충족 |

## 3. 타임라인 (2026-12-08, 근거: evidence/security/*-rbac-verify.txt, *-tls-verify.txt)
| 시각 | 조치 |
|---|---|
| 15:17 | 요건 점검. 3번·4번 미충족 확인 |
| 15:19 | **접근 분리**: ServiceAccount `developer` + Role `developer-readonly`(조회 전용, Secret·exec 제외) + RoleBinding 을 매니페스트에 추가·배포. `make-kubeconfig.sh` 로 8시간 기한 토큰의 개발자용 kubeconfig 발급 |
| 15:20 | 개발자 kubeconfig 로 검증: Pod·로그·Deployment 조회 허용 / Secret 조회, exec, 삭제, 스케일 변경, 다른 네임스페이스, 노드 조회 모두 Forbidden. 감사 로그에 `system:serviceaccount:d2house:developer` 주체로 41건 기록 확인 |
| 15:20 | **전송 암호화**: `create-secrets.sh` 가 자체 서명 인증서(SAN: d2house.internal + 노드 IP 5개, 365일)로 Secret `d2house-tls` 생성. Traefik TLSStore default 지정, Ingress 3개를 443(websecure)에도 노출 |
| 15:21 | HTTPS 검증: TLSv1.3 / TLS_AES_128_GCM_SHA256, 인증서를 신뢰 저장소로 지정한 요청은 200·201, 신뢰하지 않는 클라이언트는 검증 실패(curl exit 60). 적용 중 Pod 재시작 없음 |
| 15:22 | **알림·가시성 보강**: PrometheusRule `d2house-slo`(성공률 SLI 기록 규칙 3개, 알림 4개: 5xx 비율, 노드 NotReady, 백업 30분 초과, 단일 복제본 다운)와 Grafana 대시보드 `D2house SLI` 추가. 규칙 7개 health ok |
| 15:23 | 여섯 요건 재점검 → 모두 충족. 단 한계 3가지(자체 서명 인증서, HTTP 병행, Pod 간 평문)와 알림 미시험이 남음 |
| 12-09 02:00~02:35 | **알림 발화 시험**(4.1절): 수신기(웹훅 로거)를 붙이고 실제 장애 4종을 만들어 전달 확인. 5xx 비율 알림이 울리지 않는 결함을 발견해 수정 |
| 12-09 02:27 | **인증서 자동화**: cert-manager 설치, 사내 CA(10년) → 서비스 인증서(90일, 30일 전 자동 갱신). 만료 14일 전 알림 추가 |
| 12-09 02:29 | **HTTP 폐쇄**: 80 으로 온 요청은 전부 HTTPS 로 리다이렉트(GET 301, POST 308), HSTS 헤더 추가 |
| 12-09 02:29 | 개선 전 캡처: MySQL 노드의 물리 인터페이스에서 **SQL 문과 사원 데이터가 평문으로 보임**(8초간 SQL 6패킷, 데이터 12패킷) |
| 12-09 02:36 | **MySQL TLS 필수**: `require_secure_transport=ON`, 앱 JDBC `sslMode=REQUIRED`. TLS 아닌 접속은 ERROR 3159 로 거부 |
| 12-09 02:38~02:42 | **노드 간 WireGuard 암호화**: k3s `flannel-backend: wireguard-native`(Terraform cloud-init 반영 + 실행 중 노드 적용), 워크로드 순차 재시작 |
| 12-09 02:42 | 개선 후 캡처: 내 노드 간 트래픽은 WireGuard(UDP 51820) 197패킷뿐, 평문 SQL·데이터·HTTP **0건** |

## 4. 조치와 설계 변경
| 구분 | 변경 | 파일 |
|---|---|---|
| 접근 분리 | 개발자 = 네임스페이스 조회 전용 Role, 기한부 토큰. 운영자 = 관리자 kubeconfig(VPN + 서버 SSH 키 보유자만) | config/k8s/base/rbac.yaml, config/scripts/make-kubeconfig.sh |
| 전송 암호화(1차, 12-08) | TLSStore default + 자체 서명 인증서, Ingress 443 노출 — 12-09 에 아래 cert-manager 방식으로 대체 | config/k8s/base/ingress.yaml |
| 알림 | SLO 기록 규칙·알림, SLI 대시보드 | config/k8s/monitoring/slo-rules.yaml, sli-dashboard.yaml |
| Terraform | 감사 로그 보존·저장 암호화·SSH 강화는 cloud-init 에 이미 코드화되어 있어 재생성 시 그대로 적용됨(재해 복구 리허설에서 확인). 이번 조치는 클러스터 내부 자원이라 Terraform 변경은 없음 | terraform/templates/cloud-init-server.tftpl |
| 인증서 | cert-manager(서버 노드 고정) + ClusterIssuer 2개 + 사내 CA. 서비스 인증서는 SAN 에 노드 IP 포함, 90일 주기 자동 갱신 | config/helm/cert-manager.values.yaml, config/k8s/platform/issuers.yaml, config/scripts/install-cert-manager.sh |
| HTTP 폐쇄 | Ingress 를 websecure 전용으로, web 은 `redirectScheme` 미들웨어로 리다이렉트 | config/k8s/base/ingress.yaml |
| **Terraform** | k3s 서버 cloud-init 에 `flannel-backend: wireguard-native`, 양쪽 템플릿에 `wireguard-tools` 추가. `terraform plan` = 5 to change(user_data) | terraform/templates/cloud-init-{server,agent}.tftpl |
| DB 전송 암호화 | MySQL `--require-secure-transport=ON`, employee-service `SPRING_DATASOURCE_URL ... sslMode=REQUIRED` | config/k8s/base/mysql.yaml, employee-service.yaml |
| 알림 전달 | Alertmanager → 웹훅 수신기(alert-logger). 운영에서는 Slack 등으로 교체 | config/k8s/monitoring/alert-logger.yaml, config/helm/kube-prometheus-stack.values.yaml |
| CI | 존재하지 않는 액션 버전으로 실패하던 정적 검사 파이프라인 수정 → 변경 승인 기록의 자동 검사가 실제로 동작 | .github/workflows/ci.yml |

## 5. 대응 전후 수치
| 지표 | 대응 전 | 대응 후 |
|---|---|---|
| 충족 요건 | 4 / 6 | **6 / 6** |
| 사용자 전송 구간 | HTTP 평문 | HTTPS TLSv1.3 전용 (HTTP 는 301/308 리다이렉트, HSTS) |
| 인증서 | 없음 | 사내 CA 발급, 90일·자동 갱신(다음 갱신 2027-02-06), 만료 알림 |
| 노드 간 Pod 트래픽 | VXLAN 평문 — 캡처에서 SQL 6패킷·사원 데이터 12패킷 노출 | WireGuard — 평문 SQL·데이터·HTTP 0패킷 |
| MySQL 접속 | 평문 허용 | TLS 필수(TLS_AES_256_GCM_SHA384), 비 TLS 접속 거부 |
| 알림 | 규칙만 로드, 수신처 없음 | 5종 등록, 4종을 실제 장애로 발화·전달·해제 확인 |
| 성능 비용 (사원 조회 p95, 50 VU) | 133ms(캐시) / 198ms(우회) | 199ms / 319ms — SLO 500ms 이내, 오류 0% |
| kubeconfig 권한 | 전원 cluster-admin | 개발자: 조회 10종 중 Secret·exec·삭제·스케일 등 **7종 거부, 3종 허용** / 운영자: admin |
| 개발자 자격증명 수명 | 무기한 | 8시간 (기한부 토큰) |
| 접근 주체 식별 | 모두 `system:admin` | 감사 로그에 개발자 주체가 구분되어 기록 |
| 적용 중 서비스 영향 | - | Pod 재시작 0, 요청 실패 관측 없음 |
| k8s 매니페스트 trivy 실패 | 20건 | 19건 |

### 4.1 알림 발화 시험 (2026-12-09, 근거: evidence/monitoring/alert-test-timeline.txt)
| 알림 | 만든 장애 | 결과 |
|---|---|---|
| D2houseSingleReplicaDown | 결재 처리 서비스 replicas 0 (02:02:26) | 02:03:51 수신(85초), 복구 후 RESOLVED |
| D2houseHighErrorRate | 같은 장애 + 20 req/s 부하 | **1차 미발화**. 서비스 단위 메트릭이 백엔드 0개일 때의 503 을 세지 않음(진입점 503 2,305건 vs 서비스 0건). 진입점 메트릭으로 수정 후 재시험 → 02:13:51 수신(오류율 14.4%) |
| D2houseNodeNotReady | agent-2 의 k3s-agent 중지 (02:25:02) | 02:26:51 수신(109초), 재시작 후 RESOLVED |
| D2houseBackupStale | mysql-backup CronJob 중지 (02:00:55) | 02:35:21 수신(마지막 성공 후 35분), 재개 후 백업 4초 |

## 6. 포스트모템
- **근본 원인**: 초기 설계가 "사내망·VPN 안"이라는 전제에 기대어 전송 암호화와 사람별 권한 분리를 뒤로 미뤘다. 규제 요건은 네트워크 경계가 아니라 **통제의 존재와 증거**를 요구한다.
- **잘된 점**: 감사 로그·저장 암호화·백업 복구는 처음부터 코드에 있어 재점검만으로 입증됐다. 두 미충족 요건은 매니페스트 3개와 스크립트 2개로 무중단 적용됐다.
- **한계 해소 결과**: 초판에 남겼던 한계 세 가지(자체 서명 인증서, HTTP 병행, Pod 간 평문)와 알림 미시험을 12-09 에 모두 처리했다. 그 과정에서 두 가지를 배웠다. (1) 알림은 규칙이 로드됐다고 동작하는 것이 아니다 — 가장 중요한 5xx 알림이 서비스 전체 중단에서 침묵했다. (2) Shared Network 는 L2 를 공유해, 캡처에 다른 사용자의 VXLAN 트래픽이 섞여 들어왔다(내용은 보지 않고 원본 삭제). 암호화 전에는 내 트래픽도 같은 방식으로 노출됐을 것이다.
- **미흡했던 점**: WireGuard 전환 스크립트가 에이전트 목록을 한 덩어리로 넘겨(zsh 는 변수를 자동 분리하지 않음) 서버만 먼저 전환됐고, 약 90초(02:38:45~02:40:17) 동안 서버↔워커 Pod 통신이 끊겼다. 워커 간 통신과 사용자 요청 경로는 유지됐지만, 운영이라면 노드별 순차 전환 절차서와 사전 리허설이 필요했다.
- **남은 위험과 다음 단계**:
  1. 같은 노드 안의 Pod 간 통신(예: 같은 노드의 approval-request → MongoDB)은 노드를 벗어나지 않지만 암호화되지 않는다. MongoDB TLS 또는 서비스 메시(mTLS)가 다음 단계다.
  2. 사내 CA 인증서를 사용자 단말에 배포해야 한다(현재는 `d2house-ca.crt` 를 수동 전달).
  3. 감사 로그와 백업이 서버 노드 디스크에만 있다. 12개월 보존을 보장하려면 외부 저장소로 내보내야 한다.
  4. 암호화 비용으로 p95 가 약 50~60% 늘었다. 사용자가 늘면 워커 CPU(Small 1 vCPU)가 먼저 한계에 닿는다.
  5. Terraform state 와 실행 중 VM 의 user_data 가 다르다(plan: 5 to change). 다음 점검 시간에 `terraform apply` 로 맞춘다(VM 재부팅 동반).
