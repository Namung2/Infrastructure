# Policy as Code (Conftest / OPA Rego)

| 디렉터리 | 입력 | 규칙 |
|---|---|---|
| `plan/` | `terraform show -json tfplan` 결과 | P1 VM 이름은 `-<학번>`으로 끝나야 한다 · P2 오퍼링은 Small/Medium만 허용(Large 이상 금지) · P3 VM 총 5대 이하(쿼터 6 vCPU/12GB) |
| `cloudinit/` | `templates/*.tftpl` (YAML 파서) | P4 SSH 비밀번호 로그인 금지(`ssh_pwauth: false`), root 로그인 금지, 계정 비밀번호 잠금 |

## 실행
```bash
# 정책 단위 테스트 (plan 없이 실행 가능)
conftest verify -p policy/plan policy/testdata/plan-good.json
# cloud-init 템플릿 검사
conftest test --parser yaml -p policy/cloudinit templates/
# 실제 plan 검사 (plan.json 은 토큰이 들어 있으므로 .gitignore 대상)
terraform plan -out=tfplan && terraform show -json tfplan > plan.json
conftest test -p policy/plan plan.json
# 일부러 규칙을 어긴 plan 이 걸러지는지 확인
conftest test -p policy/plan policy/testdata/plan-bad.json   # 실패해야 정상
```
