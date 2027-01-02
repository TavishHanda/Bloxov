#!/bin/bash
# mkbench.sh <branch>: a throwaway copy with the browser measuring script, exported as one pack
cd /c/Users/tavis/AppData/Local/Temp/claude/s/731312070168/scratchpad; export APPDATA="$(cygpath -w $PWD/appdata)"
[ -d webb ] || { git clone -q bloxov webb; cp -r bloxov/.godot webb/.godot; }
git -C webb fetch -q origin; git -C webb checkout -qf "origin/$1" || exit 1
cp web_bench.gd webb/scripts/web_bench.gd
sed -i 's|^Net="\*res|WebBench="*res://scripts/web_bench.gd"\nNet="*res|' webb/project.godot
mkdir -p site; rm -f site/game.pck
timeout 110 "/c/Users/tavis/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path webb --export-pack Web "$(cygpath -m $PWD/site/game.pck)" > bench/export.log 2>&1
grep -E "SCRIPT ERROR|Parse Error|ERROR" bench/export.log | sort | uniq -c | head -5; ls -la site/game.pck
cp live/engine.js site/engine.js; cp live/engine.wasm site/engine.wasm
cat > site/index.html <<'H'
<!doctype html><body style="margin:0;overflow:hidden;background:#000"><canvas id="canvas" style="width:100vw;height:100vh"></canvas><script>const R=new URLSearchParams(location.search).get("ratio");if(R)Object.defineProperty(window,"devicePixelRatio",{get:()=>+R})</script><script src="engine.js"></script><script>
const gl=document.createElement('canvas').getContext('webgl2');console.log('GPU '+gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL));if(location.search==='?probe')console.log('BENCH DONE');else new Engine({args:['--'].concat(location.search.slice(1).split('&')),canvasResizePolicy:2,executable:'engine',mainPack:'game.pck',experimentalVK:false,focusCanvas:true,gdextensionLibs:[]}).startGame().catch(e=>console.log('EXC '+e));
</script>
H
