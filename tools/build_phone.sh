#!/usr/bin/env bash
# Builds the phone apps (0.41.81). Run from the repo root after `godot --headless --import`:
#   tools/build_phone.sh apk   a test build for Android phones: installs next to a store version (its own app id)
#   tools/build_phone.sh aab   the file Google Play takes. Nothing is sold in it (the owner's rule: docs/STORE_RULES.md)
#   tools/build_phone.sh ios   the Xcode project (any computer); compiling it needs a Mac with Xcode
# The app's version number comes from project.godot, and its build number from that: 0.41.81 -> 41081.
#
# apk and aab need the Android SDK and Java 17+ set in Godot's editor settings, and a key to sign with:
#   ANDROID_KEYSTORE (file), ANDROID_KEYSTORE_USER, ANDROID_KEYSTORE_PASSWORD
# Never commit a key: the repo is public. (*.keystore is in .gitignore.) Phones only install an update signed with
# the same key as the version they have, so keep using the same one. (aab: sign with the upload key; Google signs the app itself.)
set -euo pipefail
what="${1:?apk, aab or ios}"
godot="${GODOT:-godot}"
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
IFS=. read -r major minor patch <<< "$version"
code=$((major * 1000000 + minor * 1000 + patch))
[ "$patch" -lt 1000 ] || { echo "The build number has room for 999 updates in a phase: change it here first." >&2; exit 1; }

# (ANDROID_ARCH=x86_64: for the emulator on a computer.)
arch="${ANDROID_ARCH:-arm64-v8a}"

# The presets and settings are changed for this build only.
keep="$(mktemp -d)"
cp export_presets.cfg project.godot "$keep"
trap 'rm -rf addons/BloxovAge; cp "$keep/export_presets.cfg" "$keep/project.godot" .; rm -rf "$keep"' EXIT
sed -i "s|^version/code=.*|version/code=$code|; s|^application/version=\"\"|application/version=\"$code\"|" export_presets.cfg

# Godot's Gradle build, with the libraries from Google: the age range one (scripts/age_check.gd) always.
plugins='"res://addons/BloxovAge/plugin.cfg"'
gradle_export() {
	rm -rf "$out" addons/BloxovAge
	mkdir -p addons
	cp -r tools/android_age addons/BloxovAge
	printf '\n[editor_plugins]\n\nenabled=PackedStringArray(%s)\n' "$plugins" >> project.godot
	# (Maven's servers sometimes answer "too many requests": what was downloaded is kept, so a second try gets further)
	for try in 1 2 3; do
		rm -rf android/build
		"$godot" --headless --install-android-build-template --export-release Android "$out" || true
		[ ! -s "$out" ] || return 0
		sleep 20
	done
	return 1
}

case "$what" in
apk|aab)
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${ANDROID_KEYSTORE:?}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${ANDROID_KEYSTORE_USER:?}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${ANDROID_KEYSTORE_PASSWORD:?}"
	mkdir -p build/android
	sed -i "s|^architectures/\(.*\)=true|architectures/\1=false|; s|^architectures/$arch=.*|architectures/$arch=true|" export_presets.cfg
	out="build/android/Bloxov-$version.aab"
	if [ "$what" = apk ]; then
		out="build/android/Bloxov-$version-test.apk"
		sed -i 's|^package/unique_name=.*|package/unique_name="com.bloxov.game.test"|; s|^package/name=.*|package/name="Bloxov Test"|' export_presets.cfg
		# (AGE_TEST=1: Google's age library is in it, answering with a made-up player of 10 to 12. For GitHub's emulator.)
		if [ "${AGE_TEST:-}" = 1 ]; then
			sed -i '/^name="Android"/,/^custom_features=/ s|^custom_features=.*|custom_features="age_test"|; s|^gradle_build/use_gradle_build=.*|gradle_build/use_gradle_build=true|' export_presets.cfg
			gradle_export
		else
			"$godot" --headless --export-release Android "$out"
		fi
	else
		sed -i 's|^gradle_build/use_gradle_build=.*|gradle_build/use_gradle_build=true|; s|^gradle_build/export_format=.*|gradle_build/export_format=1|' export_presets.cfg
		# (Google's purchases, tools/get_play_billing.sh, only once the owner has decided to sell on Google Play: that makes
		# their address public. Goes with PhoneStore.ANDROID_SALES.)
		if [ "${PLAY_BILLING:-}" = 1 ]; then
			tools/get_play_billing.sh
			plugins="$plugins, \"res://addons/GodotGooglePlayBilling/plugin.cfg\""
		fi
		gradle_export
	fi
	ls -l "$out"
	;;
ios)
	# (Apple's team id isn't known until there's a developer account; Godot only checks that one is filled in.)
	[ -z "${APPLE_TEAM_ID:-}" ] || sed -i "s|BLOXOVTEAM|$APPLE_TEAM_ID|" export_presets.cfg
	mkdir -p build/ios
	# (Gems are sold with tools/ios_store/build.sh's part in it, made on a Mac first. Without it the app only can't sell them.)
	if [ -d addons/BloxovStore ]; then
		"$godot" --headless --import > /dev/null 2>&1 || true
		grep -q BloxovStore .godot/extension_list.cfg
	fi
	# (Apple's age range question, scripts/age_check.gd: the App ID needs "Declared Age Range" switched on in the developer account)
	grep -q '^entitlements/additional=' export_presets.cfg && { echo "Add the age range entitlement to the preset's own." >&2; exit 1; }
	sed -i '/^application\/app_store_team_id=/a entitlements/additional="<key>com.apple.developer.declared-age-range</key><true/>"' export_presets.cfg
	grep -q declared-age-range export_presets.cfg
	"$godot" --headless --export-release iOS build/ios/Bloxov.xcodeproj
	ls build/ios
	;;
*) echo "apk, aab or ios" >&2; exit 1 ;;
esac
