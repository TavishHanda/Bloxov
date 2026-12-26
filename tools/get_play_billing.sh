#!/usr/bin/env bash
# Google Play purchases for the Android app: puts Godot's official plugin (GodotGooglePlayBilling, MIT, Google's Billing
# Library 9.1) in addons/GodotGooglePlayBilling/, built from its source at the commit pinned here. tools/build_phone.sh aab
# runs it only with PLAY_BILLING=1: nothing is sold on Google Play (docs/STORE_RULES.md). It isn't committed. Needs ANDROID_HOME (the Android SDK) and Java 17+; takes a minute or two.
set -euo pipefail
COMMIT="e494f370ee591fa11823ad2749a070ed1149de99" # 3.3.0
SHA256="f9fd5170923e0ed5a9c29c4b1f37e0b8d8394abb6ed81ab1bac8227729d5451b"

cd "$(dirname "$0")/.."
to="addons/GodotGooglePlayBilling"
if [ "$(cat "$to/.version" 2>/dev/null)" = "$COMMIT" ]; then
	echo "The Google Play plugin is already in $to"
	exit 0
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 5 --retry-delay 10 --retry-all-errors -o "$tmp/plugin.zip" \
	"https://codeload.github.com/godot-sdk-integrations/godot-google-play-billing/zip/$COMMIT"
echo "$SHA256  $tmp/plugin.zip" | sha256sum -c --quiet
unzip -q "$tmp/plugin.zip" -d "$tmp"
source="$tmp/godot-google-play-billing-$COMMIT"
echo "sdk.dir=${ANDROID_HOME:?}" > "$source/local.properties"
# (Maven's servers sometimes answer "too many requests": what was downloaded is kept, so a second try gets further)
for try in 1 2 3; do
	(cd "$source" && sh ./gradlew --no-daemon -q :godot-google-play-billing:assembleRelease) && break
	[ "$try" -lt 3 ] || exit 1
	sleep 20
done
rm -rf "$to"
mkdir -p "$to/bin/release"
cp "$source"/godot-google-play-billing/export_scripts/{plugin.cfg,export_plugin.gd} "$source/LICENSE" "$to/"
cp "$source"/godot-google-play-billing/build/outputs/aar/GodotGooglePlayBilling-release.aar "$to/bin/release/"
echo "$COMMIT" > "$to/.version"
