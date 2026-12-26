#!/usr/bin/env bash
# Builds the phone apps (0.41.81). Run from the repo root after `godot --headless --import`:
#   tools/build_phone.sh apk   a test build for Android phones: installs next to a store version (its own app id)
#   tools/build_phone.sh ios   the Xcode project (any computer); compiling it needs a Mac with Xcode
# The app's version number comes from project.godot, and its build number from that: 0.41.81 -> 4181.
#
# apk needs the Android SDK and Java 17+ set in Godot's editor settings, and a key to sign with:
#   ANDROID_KEYSTORE (file), ANDROID_KEYSTORE_USER, ANDROID_KEYSTORE_PASSWORD
# Never commit a key: the repo is public. (*.keystore is in .gitignore.) Phones only install an update signed with
# the same key as the version they have, so keep using the same one.
set -euo pipefail
what="${1:?apk or ios}"
godot="${GODOT:-godot}"
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
IFS=. read -r major minor patch <<< "$version"
code=$((major * 1000000 + minor * 100 + patch))
[ "$patch" -lt 100 ] || { echo "The build number has room for 99 updates in a phase: change it here first." >&2; exit 1; }

# (ANDROID_ARCH=x86_64: for the emulator on a computer.)
arch="${ANDROID_ARCH:-arm64-v8a}"

# The presets are changed for this build only.
cp export_presets.cfg /tmp/export_presets.keep
trap 'cp /tmp/export_presets.keep export_presets.cfg' EXIT
sed -i "s|^version/code=.*|version/code=$code|; s|^application/version=\"\"|application/version=\"$code\"|" export_presets.cfg

case "$what" in
apk)
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${ANDROID_KEYSTORE:?}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${ANDROID_KEYSTORE_USER:?}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${ANDROID_KEYSTORE_PASSWORD:?}"
	sed -i 's|^package/unique_name=.*|package/unique_name="com.bloxov.game.test"|; s|^package/name=.*|package/name="Bloxov Test"|' export_presets.cfg
	mkdir -p build/android
	sed -i "s|^architectures/\(.*\)=true|architectures/\1=false|; s|^architectures/$arch=.*|architectures/$arch=true|" export_presets.cfg
	"$godot" --headless --export-release Android "build/android/Bloxov-$version-test.apk"
	ls -l "build/android/Bloxov-$version-test.apk"
	;;
ios)
	# (Apple's team id isn't known until there's a developer account; Godot only checks that one is filled in.)
	[ -z "${APPLE_TEAM_ID:-}" ] || sed -i "s|BLOXOVTEAM|$APPLE_TEAM_ID|" export_presets.cfg
	mkdir -p build/ios
	"$godot" --headless --export-release iOS build/ios/Bloxov.xcodeproj
	ls build/ios
	;;
*) echo "apk or ios" >&2; exit 1 ;;
esac
