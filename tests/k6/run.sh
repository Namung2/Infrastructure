#!/usr/bin/env bash
# k6 실행 + 실행 중 노드/Pod 자원 샘플링. 결과는 evidence/load/<tag>/ 에 저장한다.
# 사용: tests/k6/run.sh <script.js> <tag> [extra k6 -e flags...]
#   예: tests/k6/run.sh tests/k6/employees-read.js cache-on
#       tests/k6/run.sh tests/k6/employees-read.js cache-off -e NOCACHE=1
set -euo pipefail
SCRIPT="${1:?script}"; TAG="${2:?tag}"; shift 2
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$ROOT/kubeconfig}"
BASE_URL="${BASE_URL:-http://$(terraform -chdir="$ROOT/terraform" output -raw server_ip)}"
OUT="$ROOT/evidence/load/$TAG"; mkdir -p "$OUT"
TS=$(date +%Y%m%d-%H%M%S)
START_EPOCH=$(date +%s)
# 자원 샘플러 (10초 간격)
( while true; do echo "### $(date +%H:%M:%S)"; kubectl top nodes --no-headers 2>/dev/null; kubectl top pods -n d2house --no-headers 2>/dev/null | sort -k2 -h -r | head -8; sleep 10; done ) > "$OUT/$TS-top.txt" 2>&1 &
SAMPLER=$!
trap 'kill $SAMPLER 2>/dev/null || true' EXIT
k6 run -e BASE_URL="$BASE_URL" -e TAG="$TAG" "$@" \
  --summary-export "$OUT/$TS-summary.json" \
  --out json="$OUT/$TS-raw.json.gz" \
  "$SCRIPT" 2>&1 | tee "$OUT/$TS-k6.txt"
END_EPOCH=$(date +%s)
kill $SAMPLER 2>/dev/null || true
# IP 마스킹
sed -i '' -E 's/10\.0\.[0-9]+\.[0-9]+/10.0.xx.xx/g' "$OUT/$TS-k6.txt" "$OUT/$TS-top.txt" 2>/dev/null || true
echo "$START_EPOCH $END_EPOCH" > "$OUT/$TS-window.txt"
echo "saved: $OUT/$TS-*  (window ${START_EPOCH}..${END_EPOCH})"
