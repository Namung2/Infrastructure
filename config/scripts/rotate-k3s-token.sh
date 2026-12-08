#!/usr/bin/env bash
# S4 대응(인프라 계층): k3s 클러스터 조인 토큰 회전. Terraform 의 random_password 가 keeper(var.k3s_token_rotation) 변경으로
# 새 토큰을 만들면, 이 스크립트가 실행 중인 서버·에이전트에 적용한다 (VM 재생성 없음, Pod 무중단: k3s-agent 재시작은 컨테이너를 유지).
# 사용: config/scripts/rotate-k3s-token.sh   (terraform apply 로 새 토큰이 state 에 있어야 한다)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
NEW=$(terraform -chdir="$ROOT/terraform" output -raw k3s_token)
SERVER=$(terraform -chdir="$ROOT/terraform" output -raw server_ip)
AGENTS=$(terraform -chdir="$ROOT/terraform" output -json agent_ips | tr -d '[]"' | tr ',' ' ')
log() { echo "$(date +%H:%M:%S) $*"; }
log "server: k3s token rotate"
ssh -o ConnectTimeout=10 "ubuntu@$SERVER" "OLD=\$(sudo awk '/^token:/{print \$2}' /etc/rancher/k3s/config.yaml); sudo k3s token rotate --token \"\$OLD\" --new-token '$NEW' >/dev/null && sudo sed -i \"s/^token: .*/token: $NEW/\" /etc/rancher/k3s/config.yaml && echo rotated"
for a in $AGENTS; do
  log "agent $a: update token + restart k3s-agent"
  ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new "ubuntu@$a" "sudo sed -i \"s/^token: .*/token: $NEW/\" /etc/rancher/k3s/config.yaml && sudo systemctl restart k3s-agent && echo ok" || log "agent $a unreachable (skip; apply when it returns)"
done
log "verify nodes"
KUBECONFIG="$ROOT/kubeconfig" kubectl get nodes --no-headers | awk '{print $1, $2}'
