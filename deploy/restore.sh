#!/usr/bin/env bash
# Puts a database copy in place of a pool's database: restore.sh <pool> <file.dump>. (A .age file first:
# age -d -i key.txt -o file.dump file.dump.age, on the owner's computer: the key is never on the server.)
# The game servers stop meanwhile, and what is there now is saved first.
file=$(readlink -f "${2:?usage: restore.sh <pool> <file.dump>}")
. "$(dirname "$(readlink -f "$0")")/lib.sh" "$1"
lock
games=$(seq -f 'game%g' 1 8)
dc stop $games api
mkdir -p backups
dc up -d --wait db
dc exec -T db pg_dump -U bloxov -Fc bloxov > "backups/before-restore-$(date -u +%Y%m%dT%H%M%SZ).dump"
dc exec -T db dropdb -U bloxov --if-exists incoming
dc exec -T db createdb -U bloxov incoming
dc exec -T db pg_restore -U bloxov -d incoming --no-owner --no-acl --exit-on-error < "$file"
dc exec -T db psql -U bloxov -d postgres -v ON_ERROR_STOP=1 -c 'drop database bloxov with (force)' -c 'alter database incoming rename to bloxov'
dc up -d api
dc up -d --no-deps $(seq -f 'game%g' 1 "$GAMES")
dc exec -T db psql -U bloxov -Atc "select 'accounts: ' || count(*) from accounts"
rm -f STOPPED
say "restored"
