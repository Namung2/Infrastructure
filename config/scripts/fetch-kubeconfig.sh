#!/usr/bin/env bash
# k3s 서버에서 kubeconfig 를 가져와 로컬 파일로 저장한다 (VPN 연결 필요).
# 사용: config/scripts/fetch-kubeconfig.sh <server_ip> [out=./kubeconfig]
set -euo pipefail
SERVER_IP="${1:?usage: $0 <server_ip> [out]}"
OUT="${2:-$(cd "$(dirname "$0")/../.." && pwd)/kubeconfig}"
echo "waiting for k3s on ${SERVER_IP} ..."
for i in $(seq 1 60); do
  if ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 "ubuntu@${SERVER_IP}" 'sudo test -f /etc/rancher/k3s/k3s.yaml' 2>/dev/null; then break; fi
  sleep 10
done
ssh "ubuntu@${SERVER_IP}" 'sudo cat /etc/rancher/k3s/k3s.yaml' | sed "s/127.0.0.1/${SERVER_IP}/" > "${OUT}"
chmod 600 "${OUT}"
echo "saved: ${OUT}  (gitignored)"
echo "export KUBECONFIG=${OUT}"
KUBECONFIG="${OUT}" kubectl get nodes -o wide
