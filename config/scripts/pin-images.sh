#!/usr/bin/env bash
# Docker Hub 태그의 다이제스트를 조회해 base/kustomization.yaml 의 images 를 고정한다.
# 사용: pin-images.sh                    (4개 서비스 모두 latest)
#       pin-images.sh <service> <tag>    (한 서비스만)
set -euo pipefail
cd "$(dirname "$0")/../k8s/base"
SERVICES=(employee-service approval-request-service approval-processing-service notification-service)

pin() {
  local service=$1 tag=$2 digest
  digest=$(curl -s "https://hub.docker.com/v2/repositories/namung/$service/tags/$tag" |
    python3 -c "import sys,json; print(json.load(sys.stdin)['digest'])")
  echo "$service:$tag -> $digest"
  perl -0pi -e "s|(name: namung/$service\n    newName: namung/$service\n    digest: )sha256:[0-9a-f]+(\n    # tag: )\S+|\${1}$digest\${2}$tag|" kustomization.yaml
}

if [[ $# -eq 2 ]]; then pin "$1" "$2"; else for service in "${SERVICES[@]}"; do pin "$service" latest; done; fi
kubectl kustomize . >/dev/null && echo "kustomize OK"
