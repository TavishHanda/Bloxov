#!/usr/bin/env bash
# Installs the test build on a running Android emulator, opens it and takes pictures (CI: .github/workflows/phones.yml).
# Fails if the game stops running. The emulator draws without a graphics card, so it says nothing about speed.
set -u
apk="$1"; out="$2"; app=com.bloxov.game.test
mkdir -p "$out"
adb install -r "$apk" || exit 1
adb logcat -c
adb shell settings put secure immersive_mode_confirmations confirmed   # (Android's own "Viewing full screen" card)
# (Android restarted the game when it was opened seconds after the emulator started, while it was still setting itself up.)
sleep 60
adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1
shot() { adb exec-out screencap -p > "$out/$1.png"; }
alive() { adb shell pidof "$app" > /dev/null || { echo "::error::the game isn't running ($1)"; adb logcat -d > "$out/logcat.txt"; grep -iE "FATAL|godot|DEBUG  " "$out/logcat.txt" | tail -80; exit 1; }; }
sleep 90; shot 1-start; alive "after opening"
sleep 60; shot 2-title; alive "on the main screen"
# The PvE card, then PLAY (fractions of the screen on the main screen's layout).
read -r w h <<< "$(adb shell dumpsys window displays | grep -oE 'cur=[0-9]+x[0-9]+' | head -1 | sed 's/cur=//; s/x/ /')"
adb shell input tap $((w * 35 / 100)) $((h * 49 / 100)); sleep 5
adb shell input tap $((w / 2)) $((h * 78 / 100))
sleep 90; shot 3-play; alive "after PLAY"
adb shell input keyevent KEYCODE_BACK
sleep 15; shot 4-back; alive "after Back"
# Away and back again, like a phone call.
adb shell input keyevent KEYCODE_HOME; sleep 5
adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1
sleep 20; shot 5-returned; alive "after coming back"
adb logcat -d > "$out/logcat.txt"
grep -E " godot " "$out/logcat.txt" | tail -60
# (a shader that doesn't build = a black game)
if grep -E "SCRIPT ERROR|Program linking failed|shader failed to compile" "$out/logcat.txt" | head -5 | grep .; then
	echo "::error::errors in the game's log (above)"
	exit 1
fi
# (Google's age library, answering with its own stand-in for a player of 10 to 12: scripts/age_check.gd)
grep -q "AGE CHECK: under 13" "$out/logcat.txt" || { echo "::error::the age check didn't get its answer"; grep -iE "AGE CHECK|agesignals|JavaClass" "$out/logcat.txt" | head -20; exit 1; }
