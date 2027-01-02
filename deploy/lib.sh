# Shared by the scripts here: `. "$(dirname "$0")/lib.sh" <pool>` goes to the pool's folder and reads its settings.
set -euo pipefail
ROOT="${BLOXOV_ROOT:-/opt/bloxov}"
POOL_NAME="${1:-pc}"
cd "$ROOT/pools/$POOL_NAME"
set -a; . ./.env; set +a
dc() { docker compose --project-directory "$PWD" -f "$ROOT/deploy/compose.yml" "$@"; }
admin() { dc exec -T api node /game/server/src/admin.js "$@"; }
# One at a time with update.sh, whose timer would start the game servers in the middle of a database swap.
lock() { [ -n "${BLOXOV_LOCKED:-}" ] || { exec 9> .update.lock; flock -n 9 || { say "waiting for an update to finish"; flock 9; }; export BLOXOV_LOCKED=1; }; }
say() { echo "$(date -u +%FT%TZ) $*"; }
