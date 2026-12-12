#!/usr/bin/env bash
# The Steam version (0.39.43): puts GodotSteam (the GDExtension plugin, https://codeberg.org/godotsteam/godotsteam) in
# addons/godotsteam/, for the desktop build only. CI's desktop job runs it before exporting; run it once yourself to
# try Steam from the editor (Steam must be running). It isn't committed: ~100 MB of libraries for every platform that
# the web game and the server never use. Without it the game is the plain desktop game (scripts/steam_build.gd).
# Usage: tools/get_godotsteam.sh [--keep-all] (default: keeps only the Windows 64-bit and Linux 64-bit libraries).
set -euo pipefail
VERSION="4.24"
SHA256="d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7"
URL="https://codeberg.org/godotsteam/godotsteam/releases/download/v${VERSION}-gde/godotsteam-${VERSION}-gdextension-plugin-4.4.zip"

cd "$(dirname "$0")/.."
if [ -f addons/godotsteam/.version ] && [ "$(cat addons/godotsteam/.version)" = "$VERSION" ]; then
  echo "GodotSteam $VERSION is already in addons/godotsteam"
  exit 0
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 5 --retry-delay 10 --retry-all-errors -o "$tmp/gs.zip" "$URL"
got="$( (sha256sum "$tmp/gs.zip" 2>/dev/null || shasum -a 256 "$tmp/gs.zip") | cut -d' ' -f1)"
if [ "$got" != "$SHA256" ]; then
  echo "GodotSteam download doesn't match its checksum ($got)" >&2
  exit 1
fi
rm -rf addons/godotsteam
# (the whole archive, then the folder moved over: Git Bash's unzip skipped the library folders when given a pattern)
if command -v unzip > /dev/null; then
  unzip -q "$tmp/gs.zip" -d "$tmp/out"
else   # (Windows CI's Git Bash has no unzip since 2026-12: 7-Zip instead)
  mkdir -p "$tmp/out" && (cd "$tmp/out" && 7z x -y ../gs.zip > /dev/null)
fi
mkdir -p addons
mv "$tmp/out/addons/godotsteam" addons/godotsteam
test -f addons/godotsteam/win64/steam_api64.dll && test -f addons/godotsteam/linux64/libsteam_api.so
if [ "${1:-}" != "--keep-all" ]; then
  rm -rf addons/godotsteam/{androidarm64,linux32,linuxarm64,osx,win32}
  # (the plugin's .gdextension lists every platform; the missing ones are only looked for when exporting to them)
fi
# The editor's "update GodotSteam" button isn't wanted: versions change here, pinned above.
rm -rf addons/godotsteam/editor addons/godotsteam/godotsteam_plugin.gd* addons/godotsteam/plugin.cfg
echo "$VERSION" > addons/godotsteam/.version
echo "GodotSteam $VERSION is in addons/godotsteam"
