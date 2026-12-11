#!/usr/bin/env bash
# k3s 조인 토큰 회전. terraform apply -var k3s_token_rotation=<값> 으로 새 토큰을 만든 뒤 실행하면
# 실행 중인 서버와 에이전트에 적용한다 (Pod 는 유지된다).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
tf() { terraform -chdir="$ROOT/terraform" output "$@"; }
log() { echo "$(date +%H:%M:%S) $*"; }
token=$(tf -raw k3s_token)
server=$(tf -raw server_ip)
agents=$(tf -json agent_ips | tr -d '[]"' | tr ',' ' ')
config=/etc/rancher/k3s/config.yaml

log "server: k3s token rotate"
ssh -o ConnectTimeout=10 "ubuntu@$server" \
  "old=\$(sudo awk '/^token:/{print \$2}' $config); sudo k3s token rotate --token \"\$old\" --new-token '$token' >/dev/null && sudo sed -i 's/^token: .*/token: $token/' $config && echo rotated"
for agent in $agents; do
  log "agent $agent: update token, restart k3s-agent"
  ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new "ubuntu@$agent" \
    "sudo sed -i 's/^token: .*/token: $token/' $config && sudo systemctl restart k3s-agent && echo ok" || log "agent $agent unreachable, skipped"
done
log "nodes:"
KUBECONFIG="$ROOT/kubeconfig" kubectl get nodes --no-headers | awk '{print $1, $2}'
