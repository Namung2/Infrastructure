#!/usr/bin/env bash
# k6 를 실행하면서 10초마다 kubectl top 을 기록한다. 결과: evidence/load/<tag>/
# 사용: run.sh <script.js> <tag> [k6 옵션...]   예: run.sh tests/k6/employees-read.js cache-off -e NOCACHE=1
set -euo pipefail
script="${1:?script}"; tag="${2:?tag}"; shift 2
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
base_url="${BASE_URL:-https://$(terraform -chdir="$ROOT/terraform" output -raw server_ip)}"
out="$ROOT/evidence/load/$tag"; mkdir -p "$out"
prefix="$out/$(date +%Y%m%d-%H%M%S)"

sample_usage() {
  while true; do
    echo "### $(date +%H:%M:%S)"
    kubectl top nodes --no-headers 2>/dev/null
    kubectl top pods -n d2house --no-headers 2>/dev/null | sort -k2 -h -r | head -8
    sleep 10
  done
}
sample_usage > "$prefix-top.txt" 2>&1 &
sampler=$!
trap 'kill $sampler 2>/dev/null || true' EXIT

# k6(macOS)는 사내 CA 를 지정할 방법이 없어 부하 도구에 한해 인증서 검증을 끈다
K6_INSECURE_SKIP_TLS_VERIFY=true k6 run -e BASE_URL="$base_url" -e TAG="$tag" "$@" \
  --summary-export "$prefix-summary.json" --out json="$prefix-raw.json.gz" "$script" 2>&1 | tee "$prefix-k6.txt"

sed -i '' -E 's/10\.0\.[0-9]+\.[0-9]+/10.0.xx.xx/g' "$prefix-k6.txt" "$prefix-top.txt" 2>/dev/null || true
echo "saved: $prefix-*"
