#!/usr/bin/env bash
# Saves a pool's database: backup.sh [pool]. A timer runs it every 6 hours. Each copy is loaded into a scratch database to
# prove it can be, then encrypted for the owner's key (BACKUP_KEY, an age public key: the server itself can't read them)
# and sent off the machine (rclone remote "offsite", when set up). Kept 14 days here and there.
. "$(dirname "$(readlink -f "$0")")/lib.sh" "${1:-pc}"
umask 077; mkdir -p backups
name="bloxov-$POOL-$(date -u +%Y%m%dT%H%M%SZ).dump"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
dc exec -T db pg_dump -U bloxov -Fc bloxov > "$tmp/$name"
count() { dc exec -T db psql -U bloxov -d "$1" -Atc 'select (select count(*) from accounts), (select count(*) from profiles), (select count(*) from wallet_ledger)'; }
dc exec -T db dropdb -U bloxov --if-exists backup_check
dc exec -T db createdb -U bloxov backup_check
dc exec -T db pg_restore -U bloxov -d backup_check --exit-on-error < "$tmp/$name"
got=$(count backup_check)
dc exec -T db dropdb -U bloxov backup_check
if [ -n "${BACKUP_KEY:-}" ]; then
  age -r "$BACKUP_KEY" -o "backups/$name.age" "$tmp/$name"; name="$name.age"
else
  mv "$tmp/$name" "backups/$name"; say "WARNING: no BACKUP_KEY, this copy is not encrypted and stays on this machine"
fi
find backups -name 'bloxov-*' -mtime +14 -delete
if [ -n "${BACKUP_KEY:-}" ] && rclone listremotes 2> /dev/null | grep -qx 'offsite:'; then
  rclone copy "backups/$name" "offsite:${BACKUP_BUCKET:-bloxov-backups}/$POOL"
  rclone delete --min-age 14d "offsite:${BACKUP_BUCKET:-bloxov-backups}/$POOL"
  say "saved $name (accounts|profiles|ledger: $got), copied off the machine"
else
  say "saved $name (accounts|profiles|ledger: $got), only on this machine"
fi
