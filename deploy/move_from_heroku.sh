#!/usr/bin/env bash
# Moves the live accounts between Heroku and a pool (docs/OVH_MOVE.md, "The switch-over"):
#   move_from_heroku.sh rehearse [pool]   copies Heroku's accounts into the pool; Heroku keeps running and stays the live one
#   move_from_heroku.sh go [pool]         turns Heroku's server OFF first, then copies: from here on the pool is the live one
#   move_from_heroku.sh back [pool]       the way back: stops the pool, copies its accounts into Heroku's database, turns Heroku ON
# Only one side may take players at a time: whatever happens on the other one is lost. What was in the database that gets
# replaced is saved in backups/ first, each time.
#
# Asks for the Heroku API key (Heroku > Account settings) and keeps it nowhere.
# Practice without Heroku: HEROKU_DB=postgres://... in place of the key.
what="${1:?usage: move_from_heroku.sh rehearse|go|back [pool]}"
. "$(dirname "$(readlink -f "$0")")/lib.sh" "${2:-pc}"
case "$what" in rehearse|go|back) ;; *) echo "rehearse, go or back?"; exit 1;; esac
umask 077; mkdir -p backups
# LIVE marks a pool that has the live accounts: Heroku's old ones must never be copied over them.
if [ "$what" != back ] && [ -e LIVE ]; then echo "$POOL_NAME is already the live one; copying Heroku's accounts over it would lose what players did since. Use: back"; exit 1; fi
APP="${HEROKU_APP:-bloxov-server}"
lock

if [ -z "${HEROKU_DB:-}" ]; then
  [ -n "${HEROKU_API_KEY:-}" ] || { read -rsp "Heroku API key: " HEROKU_API_KEY; echo; }
  # (the key goes in on standard input, so it doesn't show in the list of running programs)
  heroku() { curl -fsS -K - -H "Accept: application/vnd.heroku+json; version=3" -H "Content-Type: application/json" "$@" <<< "header = \"Authorization: Bearer $HEROKU_API_KEY\""; }
  vars=$(heroku "https://api.heroku.com/apps/$APP/config-vars")
  var() { python3 -c 'import json,sys; print(json.loads(sys.argv[2]).get(sys.argv[1], ""))' "$1" "$vars"; }
  HEROKU_DB=$(var DATABASE_URL)
  # The server's other settings come along (each only where the pool has none yet).
  # A rehearsal leaves out what acts outside: the player history and gem sales.
  outside="STEAM_GEMS STATS_URL"; [ "$what" = go ] || outside=""
  [ "$what" = back ] || for name in STEAM_WEB_API_KEY STEAM_APP_ID BLOXOV_TEST_WALLET $outside; do
    value=$(var "$name")
    [ -z "$value" ] || python3 - "$name" "$value" <<'PY'
import sys
lines = open(".env").read().splitlines()
open(".env", "w").write("\n".join(f"{sys.argv[1]}='{sys.argv[2]}'" if l == sys.argv[1] + "=" else l for l in lines) + "\n")
PY
  done
  HEROKU_DB="$HEROKU_DB?sslmode=require"
  dyno() {
    heroku -X PATCH "https://api.heroku.com/apps/$APP/formation/web" -d "{\"quantity\":$1}" > /dev/null
    for _ in $(seq 1 60); do
      [ "$(heroku "https://api.heroku.com/apps/$APP/dynos" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))')" = "$1" ] && return 0
      sleep 2
    done
    say "Heroku did not get to $1 running servers; stopping here"; exit 1
  }
else
  dyno() { say "(practice: Heroku would now have $1 servers)"; }
fi
export HEROKU_DB
pg() { docker run --rm -i --network host -e HEROKU_DB postgres:18 sh -c "$1"; }
stamp=$(date -u +%Y%m%dT%H%M%SZ)
counts='select (select count(*) from accounts), (select count(*) from profiles), (select count(*) from wallet_ledger)'
there() { pg "psql \"\$HEROKU_DB\" -Atc '$counts'"; }
here() { dc exec -T db psql -U bloxov -Atc "$counts"; }
# (Heroku keeps its own extension in a schema of its own: not ours to move)
save_heroku() { pg 'pg_dump "$HEROKU_DB" -Fc --no-owner --no-acl --exclude-schema=heroku_ext --exclude-extension="*"' > "$1"; }

if [ "$what" = back ]; then
  read -rp "This stops the $POOL_NAME servers and replaces Heroku's accounts with theirs. Type yes: " yes; [ "$yes" = yes ] || exit 1
  dyno 0
  touch STOPPED   # (or the update timer starts them again)
  dc stop $(seq -f 'game%g' 1 8) api
  save_heroku "backups/heroku-before-back-$stamp.dump"
  # All or nothing. (An older Postgres doesn't know the setting the newer one's copy starts with.)
  { dc exec -T db pg_dump -U bloxov --clean --if-exists --no-owner --no-acl bloxov | grep -v '^SET transaction_timeout'; } > "backups/back-$stamp.sql"
  pg 'psql "$HEROKU_DB" -q -v ON_ERROR_STOP=1 --single-transaction' < "backups/back-$stamp.sql" > /dev/null
  a=$(here); b=$(there)
  [ "$a" = "$b" ] || { say "the counts differ (here $a, Heroku $b): Heroku stays off"; exit 1; }
  rm -f LIVE
  dyno 1
  say "Heroku is live again with $b (accounts|profiles|ledger). Now point web/server.json at it."
  exit 0
fi

if [ "$what" = go ]; then
  read -rp "This turns Heroku's server OFF and makes $POOL_NAME the live one. Type yes: " yes; [ "$yes" = yes ] || exit 1
  dyno 0
fi
save_heroku "backups/heroku-$stamp.dump"
before=$(there)
bash "$ROOT/deploy/restore.sh" "$POOL_NAME" "backups/heroku-$stamp.dump"
after=$(here)
[ "$what" = go ] || rm -f "backups/heroku-$stamp.dump"   # (a rehearsal leaves no open copy of the accounts behind)
if [ "$what" = go ] && [ "$before" != "$after" ]; then
  say "the counts differ (Heroku $before, here $after). To undo: turn Heroku's server back on, nothing there has changed."; exit 1
fi
[ "$what" != go ] || touch LIVE
say "Heroku had $before, here now $after (accounts|profiles|ledger)"
[ "$what" = go ] && say "$POOL_NAME is the live one. Now point web/server.json at it." || say "a rehearsal: Heroku is still the live one"
