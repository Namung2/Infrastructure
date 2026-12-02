#!/usr/bin/env bash
# Docker Hub 태그의 다이제스트를 조회해 config/k8s/base/kustomization.yaml 의 images 를 갱신한다.
# 사용: config/scripts/pin-images.sh                       # 4개 서비스 모두 :latest 기준
#       config/scripts/pin-images.sh approval-request-service v2-atomic-id   # 특정 서비스를 특정 태그로
set -euo pipefail
cd "$(dirname "$0")/../k8s/base"
pin() { local svc=$1 tag=$2
  local d; d=$(curl -s "https://hub.docker.com/v2/repositories/namung/$svc/tags/$tag" | python3 -c "import sys,json; print(json.load(sys.stdin)['digest'])")
  echo "$svc:$tag -> $d"
  perl -0pi -e "s|(name: namung/$svc\n    newName: namung/$svc\n    digest: )sha256:[0-9a-f]+|\${1}$d|" kustomization.yaml
  perl -0pi -e "s|(name: namung/$svc\n    newName: namung/$svc\n)(    digest: sha256:[0-9a-f]+)\n(    # tag: )\S+|\${1}\${2}\n\${3}$tag|" kustomization.yaml
}
if [[ $# -eq 2 ]]; then pin "$1" "$2"; else
  for i in employee-service approval-request-service approval-processing-service notification-service; do pin "$i" latest; done
fi
(cd .. && kubectl kustomize base >/dev/null) && echo "kustomize OK"
