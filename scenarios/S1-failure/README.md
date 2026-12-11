# S1 장애 — 새벽에 워커 노드 1대가 멈춘다

## 1. 상황 설정과 대응 목표
- 상황: 2026-12-02 밤, D2house 를 운영하는 k3s 워커 4대 중 1대(agent-4)의 VM 이 예고 없이 전원이 꺼진다. 이 노드에는 결재 처리 서비스(단일 복제본)와 다른 서비스들의 복제본이 올라가 있다.
- 재현 방법: 초당 20요청의 합성 트래픽(k6 `tests/k6/availability.js`, 사원 조회·결재 목록·대기 목록·알림 상태 4개 경로 순환)을 걸어 둔 상태에서 `tests/chaos/node-kill.sh` 로 agent-4 에 `systemctl poweroff -f` 를 실행. 1초 간격 감시(`tests/chaos/watch.sh`)로 노드 상태·Ready 엔드포인트를 기록.
- 대응 목표: 노드 1대 장애 시 **복제본 2개 서비스는 무중단**, 단일 복제본 서비스는 **2분 이내 자동 복구**, 사람 개입 없이.
- SLI/SLO: 성공률(HTTP 200 비율) 99.9%/월 → 30일 기준 허용 중단 43분. 장애 1회당 중단이 5분을 넘으면 월 예산의 12% 를 한 번에 소모한다.

## 2. 타임라인 (개선 전 — 원본 ERP 매니페스트와 같은 replicas 1, k8s 기본 축출 설정)
| 시각 | 관측·조치 | 근거 |
|---|---|---|
| 23:40:05 | 부하 시작 (20 req/s). 모든 노드 Ready, 결재 처리 엔드포인트 1 | evidence/failover/s1-before/watch.txt |
| 23:41:04 | **agent-4 전원 차단** (poweroff -f) | 〃 |
| 23:41:13 | 첫 실패 발생 (차단 +9s). 결재 대기 조회 503, 결재 목록 타임아웃 | k6 raw |
| 23:42:10 | 쿠버네티스가 agent-4 를 NotReady 로 판정 (차단 +66s). 엔드포인트에서 제거 | watch.txt |
| 23:42~23:47 | 결재 처리 Pod 는 agent-4 에 묶인 채 Terminating. 기본 축출 유예 300초 대기 | kubectl get pods |
| 23:47:19 | 마지막 실패. 결재 처리 Pod 가 agent-2 에 재생성되어 Ready (차단 +375s) | watch.txt, k6 raw |
| 23:48:05 | 부하 종료. 총 9,516 요청 중 2,369 실패 (24.9%) | k6-summary.txt |

## 3. 조치와 설계 변경
| 구분 | 변경 | 파일 |
|---|---|---|
| 매니페스트 | 앱 Deployment 7개에 `node.kubernetes.io/not-ready`·`unreachable` NoExecute toleration **30초** (기본 300초) | config/k8s/base/*.yaml |
| 매니페스트 | 스테이트리스 서비스 **replicas 2 + PodDisruptionBudget(minAvailable 1) + 노드 분산(anti-affinity, topologySpread)** — `overlays/single` → `overlays/ha` | config/k8s/overlays/ |
| **Terraform** | k3s 서버 cloud-init 에 `kube-controller-manager-arg: node-monitor-grace-period=20s`(기본 40s), `kube-apiserver-arg: default-not-ready/unreachable-toleration-seconds=30`(기본 300) 추가. `terraform plan` = 1 to change (user_data 갱신, VM 재생성 없음. 단 실제 apply 시 CloudStack 이 VM 을 재부팅함을 S4 에서 확인 — scenarios/S4 참조). 실행 중인 서버에는 같은 설정을 적용하고 k3s 재시작(API 15초 중단, 워크로드 무영향) | terraform/templates/cloud-init-server.tftpl, evidence/failover/s1-terraform-plan.txt |
| 유지된 제약 | 결재 처리 서비스는 인메모리 큐 때문에 복제본 1 (6단계 발견). 근본 해결은 큐의 Redis 외부화(앱 변경) | config/k8s/base/approval-processing-service.yaml 주석 |

## 4. 타임라인 (개선 후 — 같은 노드, 같은 방법)
| 시각 | 관측·조치 | 근거 |
|---|---|---|
| 23:55:28 | 부하 시작. agent-4 에 결재 처리(단일) + 각 서비스 복제본 1개 + Redis | evidence/failover/s1-after/watch.txt |
| 23:56:27 | **agent-4 전원 차단** | 〃 |
| 23:56:35 | 첫 실패 (차단 +8s). 죽은 노드의 엔드포인트로 가는 요청이 타임아웃 | k6 raw |
| 23:56:50 | NotReady 판정 (차단 **+23s**, 이전 66s). 죽은 엔드포인트 제거 → 복제본 2개 서비스는 남은 1개로 정상 응답 | watch.txt |
| 23:57:31 | 결재 처리 Pod 가 다른 노드에서 Ready (차단 **+64s**, 이전 375s) | watch.txt |
| 23:57:36 | 마지막 실패 (차단 +69s) | k6 raw |
| 23:57:42 | 축출된 복제본들이 다른 노드에 재생성되어 모든 서비스 엔드포인트 2개로 복귀 | watch.txt |
| 00:03:28 | 부하 종료. 총 9,504 요청 중 451 실패 (4.74%) | k6-summary.txt |

## 5. 전후 수치
| 지표 | 개선 전 | 개선 후 | 변화 |
|---|---|---|---|
| 차단 → NotReady 판정 | 66s | 23s | grace period 40→20s |
| 차단 → 단일 복제본 서비스 복구 | 375s | 64s | 축출 유예 300→30s |
| 중단 구간(첫 실패~마지막 실패) | 366s | 61s | 6배 단축 |
| 실패 요청 / 전체 | 2,369 / 9,516 (24.9%) | 451 / 9,504 (4.74%) | 5.2배 감소 |
| 복제본 2개 서비스 실패 | 사원 11, 알림 11 (노드와 무관) | 사원 49, 알림 36, 결재목록 102 (NotReady 판정 전 23초 동안만) | 판정 전 구간이 남은 과제 |
| 사람 개입 | 없음 | 없음 | |
| 월 오류 예산(43분) 대비 | 1회 장애가 14.5% 소모 | 2.4% 소모 | |

## 6. 포스트모템
- **근본 원인**: (1) 결재 처리 서비스가 상태를 메모리에 들고 있어 복제본을 늘릴 수 없는 단일 장애점. (2) 쿠버네티스 기본값(NotReady 40s + 축출 300s)은 "노드가 곧 돌아올 것"을 가정한 보수적 설정으로, 소규모 클러스터의 하드 장애에는 과도하게 길다. (3) 원본 매니페스트가 모든 서비스를 replicas 1 로 두어 노드 하나가 곧 서비스 중단이었다.
- **잘된 점**: 측정 도구(부하·감시)가 미리 준비돼 타임라인을 초 단위로 남겼다. 모니터링이 서버 노드에 고정돼 워커 장애에 영향받지 않았다. 복구에 사람 개입이 필요 없었다.
- **남은 위험과 재발 방지**:
  1. NotReady 판정 전 ~20초 동안 죽은 엔드포인트로 가는 요청이 실패한다 → Traefik `retry` 미들웨어(attempts 2)로 다른 복제본에 재시도하면 사용자 관점 실패를 더 줄일 수 있다(다음 개선).
  2. 결재 처리 서비스의 인메모리 큐: 노드 장애 시 큐 내용(대기 결재)이 유실된다. 재시작 후 큐가 비므로 요청 서비스의 DB(MongoDB) 기준으로 재적재하는 로직 또는 Redis 큐가 필요하다.
  3. MySQL·MongoDB 는 local-path 볼륨이라 해당 노드 장애 시 노드 복귀까지 중단된다(이번 실험은 DB 가 없는 노드를 선택). RTO 는 백업 복구 9초 + 새 노드 기동이며, 공유 스토리지/복제 DB 가 다음 단계다.
  4. 운영 절차: 노드 장애 알림 `D2houseNodeNotReady` 를 추가하고 실제 발화를 시험했다(k3s-agent 중지 후 109초에 수신, scenarios/S3-compliance 4.1절). 알림을 받으면 꺼진 VM 은 콘솔에서 Start 한 뒤 `kubectl get nodes` 로 복귀를 확인한다.
