#!/usr/bin/env bash
# The game server's image for our own host (deploy/, docs/OVH_MOVE.md). Used by .github/workflows/web.yml and server_nightly.yml.
#   publish    builds it from this commit and makes it the "live" one (needs docker login)
#   deployed   prints the commit the "live" image was built from, or nothing if there is none (or it can't be read)
IMAGE="${SERVER_IMAGE:-ghcr.io/tavishhanda/bloxov-server}"
case "${1:-}" in
  publish)
    set -euo pipefail
    sha=$(git rev-parse HEAD)
    docker build --build-arg GODOT_TEMPLATE=linux_debug --label "org.opencontainers.image.revision=$sha" \
      --label "org.opencontainers.image.source=https://github.com/TavishHanda/Bloxov" -t "$IMAGE:$sha" -t "$IMAGE:live" .
    docker push "$IMAGE:$sha"   # (kept, to go back to: docs/OVH_MOVE.md)
    docker push "$IMAGE:live"
    ;;
  deployed)
    docker buildx imagetools inspect "$IMAGE:live" --format '{{json .Image}}' 2> /dev/null \
      | grep -oE '"org.opencontainers.image.revision": *"[0-9a-f]{40}"' | head -n1 | grep -oE '[0-9a-f]{40}'
    exit 0
    ;;
  *) echo "usage: server_image.sh publish|deployed" >&2; exit 1;;
esac
