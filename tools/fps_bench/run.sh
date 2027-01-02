#!/bin/bash
# run.sh <log> <engine args...> -- <tool args>
cd /c/Users/tavis/AppData/Local/Temp/claude/s/731312070168/scratchpad
export APPDATA="$(cygpath -w $PWD/appdata)"
log=$1; shift
timeout 110 "/c/Users/tavis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --path bloxov --audio-driver Dummy --disable-vsync --resolution 1920x1080 -s tools/gfx_try.gd "$@" > bench/$log.log 2>&1
echo "exit $?"; grep -E "^(GPU|RESULT|occluders|shots)|SCRIPT ERROR|Parse Error" bench/$log.log | head -75
