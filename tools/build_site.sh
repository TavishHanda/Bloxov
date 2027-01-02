#!/usr/bin/env bash
# Builds the website into build/web (.github/workflows/web.yml: the full check and the deploy). Needs Godot, its web export
# template and an imported project.
set -euo pipefail
mkdir -p build/web
godot --headless --export-release "Web" build/web/index.html
test -f build/web/index.html
cp -r web/brand build/web/  # link preview picture (og:image in the head include)
cp web/move_in.js build/web/  # brings saves over from the old site on bloxov.com (see the file)
cp -r web/privacy build/web/  # the privacy policy and account deletion page: bloxov.com/privacy/
cp web/server.json build/web/  # where the game server is: clients read it at startup (scripts/server_address.gd)
python3 tools/web_seo.py build/web  # search: tab title, intro on the loading screen, robots.txt, sitemap.xml
version=$(grep -oP 'config/version="\K[^"]+' project.godot)
echo "Building v${version}"
python3 tools/cache_bust.py build/web "${version}-$(git rev-parse HEAD | cut -c1-8)"
