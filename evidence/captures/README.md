# 화면 캡처

| 파일 | 내용 | 촬영 |
|---|---|---|
| d2house-dashboard-https.png | HTTPS 로 접속한 D2house 대시보드 (사원 목록 13명, 테스트 데이터) | 2026-12-08, headless Chrome |
| prometheus-alerts-d2house.png | Prometheus 에 등록된 D2house 알림 규칙 5개 | 〃 |
| prometheus-targets.png | Traefik 메트릭 수집 타깃 | 〃 |
| github-actions.png | GitHub Actions infra-checks 성공 (커밋 ff091f9, job 3개 통과, 26초) | 2026-12-11, headless Chrome |

## 직접 추가할 캡처 (로그인·계정이 필요해 자동 촬영 불가)
캡처에서 주소 표시줄의 IP, 계정 이름, 키는 가린다.
- [ ] `grafana-sli.png` — Grafana(:30030) > Dashboards > "D2house SLI". 부하(k6)를 1~2분 건 뒤 촬영하면 요청률·p95 그래프가 채워진다.
- [ ] `grafana-namespace-pods.png` — "Kubernetes / Compute Resources / Namespace (Pods)" 에서 namespace = d2house.
- [ ] `cloudstack-instances.png` — Solid Cloud 콘솔 Instances 목록 (VM 5대, 이름에 학번 접미사). IP 열을 가린다.
- [ ] `terminal-nodes.png` — `kubectl get nodes` 와 `kubectl -n d2house get pods` (IP 는 `-o wide` 없이 실행하면 나오지 않는다).
