#!/usr/bin/env bash
# k3s 서버의 kubeconfig 를 가져와 저장한다 (VPN 필요).
# 사용: fetch-kubeconfig.sh <server_ip> [출력 파일]
set -euo pipefail
server="${1:?usage: $0 <server_ip> [out]}"
out="${2:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
ssh_opts=(-o StrictHostKeyChecking=accept-new -o ConnectTimeout=5)

echo "waiting for k3s on $server ..."
for _ in $(seq 60); do
  ssh "${ssh_opts[@]}" "ubuntu@$server" 'sudo test -f /etc/rancher/k3s/k3s.yaml' 2>/dev/null && break
  sleep 10
done
ssh "${ssh_opts[@]}" "ubuntu@$server" 'sudo cat /etc/rancher/k3s/k3s.yaml' | sed "s/127.0.0.1/$server/" > "$out"
chmod 600 "$out"
echo "saved: $out"
KUBECONFIG="$out" kubectl get nodes -o wide
