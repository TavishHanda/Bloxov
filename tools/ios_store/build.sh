#!/usr/bin/env bash
# Builds the iPhone app's App Store part into addons/BloxovStore/ (not committed). `tools/build_phone.sh ios` puts it in
# the app when it's there. Needs a Mac with Xcode (GitHub's "Phone builds" does it).
#   tools/ios_store/build.sh        the framework for iPhones and the simulator
#   tools/ios_store/build.sh test   on Linux: bridge.c with a stand-in for the store, loaded in Godot (GODOT=...)
set -euo pipefail
cd "$(dirname "$0")"
here="$PWD"
root="$(cd ../.. && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if [ "${1:-}" = test ]; then
	cc -std=gnu11 -Wall -Wextra -Wno-unused-parameter -Wno-cast-function-type -Werror -fsanitize=undefined -shared -fPIC -o "$tmp/store.so" bridge.c test_store.c
	sed 's|^ios = .*|linux.x86_64 = "res://store.so"|' bloxov_store.gdextension.txt > "$tmp/store.gdextension"
	printf 'config_version=5\n' > "$tmp/project.godot"
	cp test.gd.txt "$tmp/test.gd"
	mkdir "$tmp/.godot" && echo "res://store.gdextension" > "$tmp/.godot/extension_list.cfg"
	"${GODOT:-godot}" --headless --path "$tmp" -s res://test.gd 2>&1 | tee "$tmp/log"
	grep -q "STORE BRIDGE: OK" "$tmp/log" && ! grep -q "ERROR\|leaked" "$tmp/log"
	exit
fi

least=15.0
# (the same least iOS version as application/min_ios_version in export_presets.cfg)
one() { # sdk, target triple, output folder
	local sdk path
	sdk="$1"; path="$(xcrun --sdk "$sdk" --show-sdk-path)"
	mkdir -p "$tmp/$3"
	xcrun --sdk "$sdk" clang -c -O2 -std=c11 -target "$2" -isysroot "$path" -o "$tmp/$3/bridge.o" "$here/bridge.c"
	xcrun --sdk "$sdk" swiftc -emit-library -O -swift-version 5 -module-name BloxovStore -target "$2" -sdk "$path" \
		-Xlinker -install_name -Xlinker @rpath/BloxovStore.framework/BloxovStore \
		-o "$tmp/$3/BloxovStore" "$here/Store.swift" "$tmp/$3/bridge.o"
}
framework() { # folder with the finished binary
	local to="$tmp/$1/BloxovStore.framework"
	mkdir -p "$to"
	mv "$tmp/$1/BloxovStore" "$to/BloxovStore"
	sed "s|LEAST_IOS|$least|" "$here/Info.plist" > "$to/Info.plist"
}
one iphoneos "arm64-apple-ios$least" device
one iphonesimulator "arm64-apple-ios$least-simulator" sim_arm
one iphonesimulator "x86_64-apple-ios$least-simulator" sim_intel
mkdir "$tmp/sim"
lipo -create "$tmp/sim_arm/BloxovStore" "$tmp/sim_intel/BloxovStore" -output "$tmp/sim/BloxovStore"
framework device
framework sim
to="$root/addons/BloxovStore"
rm -rf "$to"
mkdir -p "$to"
xcodebuild -create-xcframework -framework "$tmp/device/BloxovStore.framework" -framework "$tmp/sim/BloxovStore.framework" \
	-output "$to/BloxovStore.xcframework"
cp "$here/bloxov_store.gdextension.txt" "$to/bloxov_store.gdextension"
nm -gU "$to"/BloxovStore.xcframework/ios-arm64/BloxovStore.framework/BloxovStore | grep bloxov_store_init
# (Apple's age range question only exists since iOS 26: linked strongly, the app wouldn't open on an older iPhone)
otool -l "$to"/BloxovStore.xcframework/ios-arm64/BloxovStore.framework/BloxovStore | grep -A 3 LC_LOAD_WEAK_DYLIB | grep DeclaredAgeRange
