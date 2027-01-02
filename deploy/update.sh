#!/usr/bin/env bash
# Brings a pool to the newest released server without ending anyone's raid: update.sh [pool] [--restart]
# A timer runs it every minute; it does nothing unless CI has moved the image's "live" tag. --restart (once a night)
# goes round even with nothing new: a fresh start a day, as Heroku did (the anti-cheat's "twice in a day" counts on it).
#
# One game server at a time, the emptiest first: after a new net version nobody with the new game can come online until
# one server has it, so that mustn't wait for a raid while another server stands empty. Each is asked to empty itself (its
# players in the hideout go to the others, its raids play out), then starts again on the new version. If the new one
# doesn't come up, the rest stay on the old version and this stops with an error.
pool=pc; restart=""
for a in "$@"; do case "$a" in --restart) restart=1;; *) pool="$a";; esac; done
. "$(dirname "$(readlink -f "$0")")/lib.sh" "$pool"
[ -e STOPPED ] && exit 0   # (its accounts went back to Heroku: move_from_heroku.sh back)
exec 9> .update.lock
flock -n 9 || { [ -n "$restart" ] && flock 9 || exit 0; }

[ -n "${IMAGE:-}" ] && { docker pull -q "$IMAGE" > /dev/null || { say "could not fetch $IMAGE"; exit 1; }; }
new=$(docker image inspect -f '{{.Id}}' "${IMAGE:-bloxov/game-$POOL}")
old=$(docker image inspect -f '{{.Id}}' "bloxov/game-$POOL" 2> /dev/null || true)
running=$(dc ps --status running --services 2> /dev/null || true)
stale=""   # seats to (re)start
for i in $(seq 1 "$GAMES"); do
  id=$(dc ps -q "game$i" 2> /dev/null || true)
  has=$([ -n "$id" ] && docker inspect -f '{{.Image}}' "$id" || true)
  if [ -n "$restart" ] || [ "$has" != "$new" ] || ! grep -qx "game$i" <<< "$running"; then stale="$stale $i"; fi
done
[ -z "$stale" ] && [ "$new" = "$old" ] && exit 0
say "updating servers:$stale"

docker tag "$new" "bloxov/game-$POOL"
door_file() { docker run --rm --entrypoint sha256sum "$1" /game/server/src/door.js 2> /dev/null | cut -d' ' -f1; }
if ! grep -qx door <<< "$running" || [ "$(door_file "$new")" != "$(door_file "bloxov/door-$POOL")" ]; then
  docker tag "$new" "bloxov/door-$POOL"
fi
dc up -d --no-build --wait db
dc up -d --no-build api door

seat_line() { admin servers 2> /dev/null | grep "^$1 " || true; }
field() { sed -n "s/.* $2=\([^ ]*\).*/\1/p" <<< "$1"; }
# The next one to do: one that isn't running, then the one with the fewest raids, then the fewest players (as of now: each
# restart moves people). One the API doesn't know counts as empty.
next_seat() {
  local all i line raids online
  all=$(admin servers 2> /dev/null || true)
  for i in $stale; do
    line=$(grep "^$i " <<< "$all" || true)
    raids=$(field "$line" raids); online=$(field "$line" online)
    grep -qx "game$i" <<< "$running" || { raids=-1; online=0; }
    echo "${raids%%/*} ${online:-0} $i" | sed 's/^ /0 /'
  done | sort -n -k1,1 -k2,2 -k3,3 | head -1 | cut -d' ' -f3
}
while [ -n "${stale// /}" ]; do
  i=$(next_seat)
  stale=" $stale "; stale="${stale/ $i / }"
  before=$(seat_line "$i")
  if [ -n "$before" ] && grep -qx "game$i" <<< "$running"; then
    admin drain "$i" > /dev/null
    # Raids are 15 minutes at most, plus the ones just starting. Alone, the hideout's players have nowhere to go.
    for _ in $(seq 1 "${DRAIN_TRIES:-300}"); do
      line=$(seat_line "$i")
      [ -z "$line" ] && break
      raids=$(field "$line" raids); [ "$GAMES" -gt 1 ] && left=$(field "$line" online) || left=${raids%%/*}
      [ "$left" = 0 ] && break
      sleep 5
    done
  fi
  boot=$(field "$before" boot)
  dc up -d --no-deps --no-build --force-recreate "game$i" 2> /dev/null
  ok=""
  for _ in $(seq 1 60); do
    line=$(seat_line "$i")
    if [ -n "$line" ] && [ "$(field "$line" boot)" != "$boot" ]; then ok=1; break; fi
    sleep 2
  done
  [ -n "$ok" ] || { say "server $i did not come up; stopping here"; dc logs --no-log-prefix --tail 15 "game$i"; exit 1; }
  say "server $i is up: $line"
done
# (fewer servers than before)
for i in $(seq $((GAMES + 1)) 8); do grep -qx "game$i" <<< "$running" && dc stop "game$i"; done
docker image prune -f > /dev/null
say "done"
