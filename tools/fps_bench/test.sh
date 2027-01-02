#!/bin/bash
# test.sh <log> <limit s> [section=..]
cd /c/Users/tavis/AppData/Local/Temp/claude/s/731312070168/scratchpad/bloxov; export APPDATA="$(cygpath -w ../appdata-$1)"; mkdir -p ../appdata-$1
timeout $2 "/c/Users/tavis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --fixed-fps 60 -s tests/smoke_test.gd ${3:+-- $3} > ../bench/$1.log 2>&1
grep -nE "SMOKE TEST|SCRIPT ERROR|Parse Error|FAIL |behind you poses|same place every|poses every frame again|never rest|scav's shots hit the player|hits a server scav|moving AI counts" ../bench/$1.log
