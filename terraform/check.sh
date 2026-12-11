#!/usr/bin/env bash
# Terraform 정적 검사를 한 번에 실행하고 결과를 evidence/static-analysis/ 에 남긴다.
# 사용: check.sh          fmt · validate · tflint · trivy · conftest
#       check.sh --plan   위 + terraform plan 과 plan 정책 검사 (VPN·tfvars 필요)
set -uo pipefail
cd "$(dirname "$0")" || exit 1
mkdir -p ../evidence/static-analysis
log="../evidence/static-analysis/$(date +%Y%m%d-%H%M%S)-check.txt"
failed=0

run() {
  local label="$1"; shift
  echo "### $label: $*" | tee -a "$log"
  if "$@" 2>&1 | tee -a "$log"; then echo "### $label: PASS" | tee -a "$log"
  else echo "### $label: FAIL" | tee -a "$log"; failed=1; fi
  echo | tee -a "$log"
}

run "terraform fmt"      terraform fmt -check -recursive -diff
run "terraform init"     terraform init -backend=false -input=false -no-color
run "terraform validate" terraform validate -no-color
run "tflint"             tflint --recursive --format compact
run "trivy config"       trivy config --exit-code 1 --skip-version-check --tf-vars terraform.tfvars.example .
run "conftest verify plan-policies"      conftest verify -p policy/plan
run "conftest verify cloudinit-policies" conftest verify -p policy/cloudinit
run "conftest fixture good"              conftest test -p policy/plan policy/testdata/plan-good.json
run "conftest cloud-init templates"      conftest test --parser yaml -p policy/cloudinit templates/cloud-init-server.tftpl templates/cloud-init-agent.tftpl

echo "### (expected FAIL) bad fixture must be denied:" | tee -a "$log"
if conftest test -p policy/plan policy/testdata/plan-bad.json 2>&1 | tee -a "$log"; then
  echo "### bad fixture was NOT denied" | tee -a "$log"; failed=1
else
  echo "### bad fixture denied as expected: PASS" | tee -a "$log"
fi

if [[ "${1:-}" == "--plan" ]]; then
  run "terraform plan" terraform plan -input=false -no-color -out=tfplan
  # plan.json 에는 sensitive 값이 평문으로 들어가므로 커밋하지 않는다
  terraform show -json tfplan > plan.json
  run "conftest plan.json" conftest test -p policy/plan plan.json
fi

sed -i '' -E 's/10\.0\.[0-9]+\.[0-9]+/10.0.xx.xx/g; s/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/<uuid-masked>/g' "$log" 2>/dev/null || true
echo "==== RESULT: $([[ $failed -eq 0 ]] && echo ALL PASS || echo FAIL) — log: $log" | tee -a "$log"
exit $failed
