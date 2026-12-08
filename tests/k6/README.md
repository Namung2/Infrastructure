# k6 부하 테스트

| 스크립트 | 내용 | 변형 |
|---|---|---|
| `employees-read.js` | 사원 목록 GET, 5→50 VU 램프 2분 15초 | `-e NOCACHE=1` 로 캐시 우회(요청마다 다른 쿼리) |
| `approval-flow.js` | 조회 60% / 결재 생성 20% / 대기 조회 10% / 승인 10%, 5→30 VU | |

`run.sh` 가 k6 와 함께 10초 간격 `kubectl top` 을 기록한다. 결과: `evidence/load/<tag>/`.
실행 위치: VPN 연결된 맥북(부하 발생기 = 맥북, 네트워크 = VPN 터널). 측정값에는 VPN 왕복 지연이 포함된다.
