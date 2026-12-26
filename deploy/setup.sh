#!/usr/bin/env bash
# Turns a fresh Ubuntu or Debian server into a Bloxov host, or adds a pool to one (docs/OVH_MOVE.md). As root:
#   setup.sh <pool> <web address> <game servers> [image]      e.g. setup.sh pc play.bloxov.com 3
# Safe to run again: it keeps the passwords it made. Makes nothing public but 80 and 443 (Caddy) and SSH, keys only.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run it as root (sudo)"; exit 1; }
POOL="${1:?pool name}"; DOMAIN="${2:?web address}"; GAMES="${3:?how many game servers}"
IMAGE="${4:-ghcr.io/tavishhanda/bloxov-server:live}"
[[ "$POOL" =~ ^[a-z][a-z0-9]{0,15}$ && "$DOMAIN" =~ ^[a-z0-9.-]+$ && "$GAMES" =~ ^[1-8]$ ]] || { echo "bad pool, address or number (1-8)"; exit 1; }
ROOT="${BLOXOV_ROOT:-/opt/bloxov}"
HERE="$(dirname "$(readlink -f "$0")")"

if [ -z "${SKIP_SYSTEM:-}" ]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -q
  apt-get install -yq ca-certificates curl ufw unattended-upgrades age rclone
  command -v docker > /dev/null || {
    . /etc/os-release
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" > /etc/apt/sources.list.d/docker.list
    apt-get update -q
    apt-get install -yq docker-ce docker-ce-cli containerd.io docker-compose-plugin
  }
  # (restarting Docker for its own update must not end raids)
  mkdir -p /etc/docker; [ -f /etc/docker/daemon.json ] || { echo '{ "live-restore": true }' > /etc/docker/daemon.json; systemctl restart docker; }
  # SSH with keys only, but never before a key is in place: that would lock everyone out.
  if find /root /home -maxdepth 3 -path '*/.ssh/authorized_keys' -size +0 2> /dev/null | grep -q .; then
    printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin prohibit-password\n' > /etc/ssh/sshd_config.d/00-bloxov.conf
    systemctl reload ssh 2> /dev/null || systemctl reload sshd
  else
    echo "WARNING: no SSH key on this machine yet, so signing in with a password stays on. Add one and run this again."
  fi
  ufw allow OpenSSH > /dev/null; ufw allow 80/tcp > /dev/null; ufw allow 443/tcp > /dev/null; ufw --force enable > /dev/null
  # Some swap, so a memory peak slows things down instead of ending a server.
  [ -f /swapfile ] || { fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile > /dev/null && swapon /swapfile && echo '/swapfile none swap sw 0 0' >> /etc/fstab; }
fi

mkdir -p "$ROOT/deploy" "$ROOT/pools/$POOL"
[ "$HERE" = "$ROOT/deploy" ] || cp -r "$HERE/." "$ROOT/deploy/"
chmod +x "$ROOT"/deploy/*.sh
cd "$ROOT/pools/$POOL"
secret() { head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
if [ ! -f .env ]; then
  umask 077
  cat > .env <<ENV
POOL=$POOL
IMAGE=$IMAGE
GAMES=$GAMES
DB_PASSWORD=$(secret)
STASH_API_TOKEN=$(secret)
# Raids and players per game server (empty = the game's own numbers, docs/HOSTING_CAPACITY.md)
MAX_RAIDS=
MAX_ONLINE=
STEAM_WEB_API_KEY=
STEAM_APP_ID=
STEAM_GEMS=
PHONE_APP_ID=
GOOGLE_PLAY_SERVICE_ACCOUNT=
APPLE_IAP_KEY=
APPLE_IAP_KEY_ID=
APPLE_IAP_ISSUER=
STATS_URL=
BLOXOV_TEST_WALLET=
# age public key for backups, and the bucket of the rclone remote "offsite"
BACKUP_KEY=
BACKUP_BUCKET=bloxov-backups
ENV
  umask 022
fi
sed -i "s|^GAMES=.*|GAMES=$GAMES|; s|^IMAGE=.*|IMAGE=$IMAGE|" .env

mkdir -p "$ROOT/deploy/front/pools"
cat > "$ROOT/deploy/front/pools/$POOL.caddy" <<CADDY
$DOMAIN {
	reverse_proxy door-$POOL:9000 {
		stream_close_delay 30m
	}
}
CADDY
docker compose -f "$ROOT/deploy/front/compose.yml" up -d
docker compose -f "$ROOT/deploy/front/compose.yml" exec -T caddy caddy reload --config /etc/caddy/Caddyfile 2> /dev/null || true

if [ -z "${SKIP_SYSTEM:-}" ]; then
  cp "$ROOT"/deploy/systemd/* /etc/systemd/system/
  systemctl daemon-reload
  systemctl enable --now "bloxov-update@$POOL.timer" "bloxov-nightly@$POOL.timer" "bloxov-backup@$POOL.timer"
fi
"$ROOT/deploy/update.sh" "$POOL"
echo "Ready: https://$DOMAIN/health"
