#!/usr/bin/env bash
# D2house Terraform 코드 인수 검사. 결과를 evidence/static-analysis/ 에 남긴다.
# 사용: ./check.sh            (fmt·validate·tflint·trivy·conftest 단위테스트·템플릿 검사)
#       ./check.sh --plan     (위 + terraform plan 생성 후 plan.json 정책 검사; VPN·tfvars 필요)
set -uo pipefail
cd "$(dirname "$0")"
EVID="../evidence/static-analysis"; mkdir -p "$EVID"
TS="$(date +%Y%m%d-%H%M%S)"; LOG="$EVID/${TS}-check.txt"
fail=0
run() { # run <label> <cmd...>
  local label="$1"; shift
  echo "### $label: $*" | tee -a "$LOG"
  if "$@" 2>&1 | tee -a "$LOG"; then echo "### $label: PASS" | tee -a "$LOG"
  else echo "### $label: FAIL" | tee -a "$LOG"; fail=1; fi
  echo | tee -a "$LOG"
}
run "terraform fmt"      terraform fmt -check -recursive -diff
run "terraform init"     terraform init -backend=false -input=false -no-color
run "terraform validate" terraform validate -no-color
run "tflint"             tflint --recursive --format compact
run "trivy config"       trivy config --exit-code 1 --skip-version-check --tf-vars terraform.tfvars.example .
run "conftest verify plan-policies"     conftest verify -p policy/plan
run "conftest verify cloudinit-policies" conftest verify -p policy/cloudinit
run "conftest fixture good" conftest test -p policy/plan policy/testdata/plan-good.json
run "conftest cloud-init templates" conftest test --parser yaml -p policy/cloudinit templates/cloud-init-server.tftpl templates/cloud-init-agent.tftpl
echo "### (expected FAIL) bad fixture must be denied:" | tee -a "$LOG"
if conftest test -p policy/plan policy/testdata/plan-bad.json 2>&1 | tee -a "$LOG"; then
  echo "### bad fixture was NOT denied -> policies broken" | tee -a "$LOG"; fail=1
else echo "### bad fixture denied as expected: PASS" | tee -a "$LOG"; fi
if [[ "${1:-}" == "--plan" ]]; then
  run "terraform plan" terraform plan -input=false -no-color -out=tfplan
  terraform show -json tfplan > plan.json
  run "conftest plan.json" conftest test -p policy/plan plan.json
  echo "plan.json 은 sensitive 값을 포함하므로 커밋하지 않는다 (.gitignore)." | tee -a "$LOG"
fi
echo "==== RESULT: $([[ $fail -eq 0 ]] && echo ALL PASS || echo FAIL) — log: $LOG" | tee -a "$LOG"
exit $fail
