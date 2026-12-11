#!/usr/bin/env bash
# S1 장애 주입: 워커 VM 을 즉시 전원 차단하고 시각을 기록한다. 본인 환경에서만 사용.
# 사용: node-kill.sh <agent_ip> <출력 파일>   (복구는 콘솔에서 VM Start)
set -euo pipefail
agent="${1:?agent ip}"; out="${2:?out}"
echo "$(date +%H:%M:%S) KILL: poweroff -f on $agent" | tee -a "$out"
ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "ubuntu@$agent" 'sudo systemctl poweroff -f' || true
echo "$(date +%H:%M:%S) KILL: ssh returned (host down)" | tee -a "$out"
