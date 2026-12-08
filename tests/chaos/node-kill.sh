#!/usr/bin/env bash
# S1 장애 주입: 워커 VM 을 OS 레벨에서 즉시 전원 차단(poweroff -f)한다. 실행 시각을 기록한다.
# 사용: tests/chaos/node-kill.sh <agent-ip> <out-file>
# 복구(재시작)는 Solid Cloud 콘솔에서 해당 VM 을 Start 한다 (Terraform 상태는 변하지 않음).
set -euo pipefail
IP="${1:?agent ip}"; OUT="${2:?out}"
echo "$(date +%H:%M:%S) KILL: poweroff -f on $IP" | tee -a "$OUT"
ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "ubuntu@$IP" 'sudo systemctl poweroff -f' || true
echo "$(date +%H:%M:%S) KILL: ssh returned (host down)" | tee -a "$OUT"
