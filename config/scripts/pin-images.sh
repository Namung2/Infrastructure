#!/usr/bin/env bash
# Docker Hub 의 :latest 다이제스트를 조회해 config/k8s/base/kustomization.yaml 의 images 를 갱신한다.
set -euo pipefail
cd "$(dirname "$0")/../k8s/base"
for i in employee-service approval-request-service approval-processing-service notification-service; do
  d=$(curl -s "https://hub.docker.com/v2/repositories/namung/$i/tags/latest" | python3 -c "import sys,json; print(json.load(sys.stdin)['digest'])")
  echo "$i -> $d"
  (cd .. && kubectl kustomize base >/dev/null) || true
  perl -0pi -e "s|(name: namung/$i\n    newName: namung/$i\n    digest: )sha256:[0-9a-f]+|\${1}$d|" kustomization.yaml
done
