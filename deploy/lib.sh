# Shared by the scripts here: `. "$(dirname "$0")/lib.sh" <pool>` goes to the pool's folder and reads its settings.
set -euo pipefail
ROOT="${BLOXOV_ROOT:-/opt/bloxov}"
POOL_NAME="${1:-pc}"
cd "$ROOT/pools/$POOL_NAME"
set -a; . ./.env; set +a
dc() { docker compose --project-directory "$PWD" -f "$ROOT/deploy/compose.yml" "$@"; }
admin() { dc exec -T api node /game/server/src/admin.js "$@"; }
say() { echo "$(date -u +%FT%TZ) $*"; }
