"""Post-processes the web export so browsers never run a stale build.

GitHub Pages tells browsers to cache files for ~10 minutes, and the export always uses the same
file names, so players could keep getting an old game after an update. This script:
  1. renames index.pck (the game data) to index-<version>.pck and points the loader at it,
  2. names the engine files (script, wasm, audio worklets) engine-<content hash>.* and move_in.js move_in-<hash>.js,
     so a name always means the same bytes (0.41.51; see "Cloudflare" in docs/context/ONLINE.md),
  3. writes version.txt and injects a tiny check into index.html that reloads the page
     (with ?v=<version>, which bypasses the cached HTML) when a newer build is deployed,
  4. adds ?v=<version> to the tab icon links and writes favicon.ico, so browsers drop an old cached
     icon (browsers keep tab icons far longer than other files: players kept seeing Godot's icon).
  5. (0.29.6) splits the pack (tools/split_pck.py): the big art goes into content-named packs that the page
     downloads with the main pack and scripts/web_packs.gd mounts, and keeps every big file (engine, packs) in the
     browser's Cache Storage under its content hash, so an update only downloads what changed. GitHub Pages can't do
     that by itself: every deploy gives every file a new ETag, so the browser's own cache always downloads again.
  6. (0.36.30) the packs only raids need (the map models, split_pck.LATE) aren't waited for: the game starts
     without them and the page downloads them in the background, one at a time, copying each into the game's files
     as it arrives (window.BLOXOV_LATE_DONE); scripts/web_packs.gd mounts them and START RAID waits for any left.
  7. (owner: the background download "lags everything out of my browser") the late packs wait until the game says
     you're in the hideout (BLOXOV_LATE.mode "gentle", or 20 s after the start), then download at low priority,
     resting as long as each piece took (about half the connection), each straight into one buffer of its known size.
     START RAID switches to "fast" (no rests) if any are still to come.
  8. (0.41.51) writes the game server's address (server.json) into the page, so the game needn't ask for it.

Usage: python3 tools/cache_bust.py build/web <version>
"""
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import split_pck  # noqa: E402

# Keeps the files in BLOXOV_FILES (name -> content hash) in Cache Storage, fetched as name?h=<hash> (the query
# skips the browser's HTTP cache, which could still hold the previous build's file under the same name). A file is
# downloaded once per content: later visits and updates that didn't change it read it from the cache. Old builds'
# entries are dropped. Anything going wrong (no Cache Storage, private window, quota) falls back to a plain fetch.
FILE_CACHE = """<script>
window.BLOXOV_PACKS = %s;
window.BLOXOV_LATE_PACKS = %s;
window.BLOXOV_FILES = %s;
(function () {
  // (0.39.1) Ask the browser to keep the downloaded game (and the save) instead of clearing it when space runs low
  // or the site wasn't visited for a while. Chrome, Edge, Brave and Safari decide quietly; Firefox would show a
  // prompt, so not there.
  try {
    if (navigator.storage && navigator.storage.persist && !/firefox/i.test(navigator.userAgent)) {
      navigator.storage.persisted().then(function (kept) { if (!kept) return navigator.storage.persist(); }).catch(function () {});
    }
  } catch (e) {}
  var files = window.BLOXOV_FILES, NAME = "bloxov-files";
  if (!window.caches || !window.fetch || !window.URL) return;
  var plain = window.fetch.bind(window);
  function keyOf(name) { return new URL(name + "?h=" + files[name], location.href).toString(); }
  window.fetch = function (input, init) {
    var name;
    try {
      name = new URL(typeof input === "string" ? input : input.url, location.href).pathname.split("/").pop();
    } catch (e) { return plain(input, init); }
    if (!Object.prototype.hasOwnProperty.call(files, name) || (init && init.bloxovOwnCache)) return plain(input, init);
    var key = keyOf(name);
    return caches.open(NAME).then(function (cache) {
      return cache.match(key).then(function (hit) {
        if (hit) return hit;
        return plain(key, init).then(function (response) {
          // (0.41.51) Cloudflare keeps answers for these names for a long time: if a "not found" from the middle of
          // an update got kept, a url nobody has asked for goes past it to the real file.
          return response.ok ? response : plain(key + "&t=" + Date.now(), init);
        }).then(function (response) {
          if (response.ok) cache.put(key, response.clone()).catch(function () {});
          return response;
        });
      });
    }).catch(function () { return plain(input, init); });
  };
  caches.open(NAME).then(function (cache) {
    var want = {};
    for (var n in files) want[keyOf(n)] = true;
    return cache.keys().then(function (keys) {
      keys.forEach(function (k) { if (!want[k.url]) cache.delete(k); });
    });
  }).catch(function () {});
})();
</script>
"""

# Downloads the extra packs alongside the engine and the main pack, and starts the game once all are in. Then
# downloads the late packs (raids only; ones already in the file cache are read from there) in the background, one at a time, trying again whenever the connection drops,
# and copies each into the game's files: window.BLOXOV_LATE has the progress (bytes), BLOXOV_LATE_DONE the packs in.
START_HOOK = """
(function () {
  var packs = window.BLOXOV_PACKS || [], late = window.BLOXOV_LATE_PACKS || [];
  var st = window.BLOXOV_LATE = {loaded: 0, total: 0, retrying: false, mode: "wait", got: {}};
  var done = window.BLOXOV_LATE_DONE = [];
  var got = st.got;
  // A late pack already in the file cache (an earlier visit) costs no download, but it still waits its turn: reading all
  // of them (140 MB) before the start made every later visit slower (owner, 2027-01-02: "the second time was still long").
  function cachedLate(p) {
    if (!window.caches || !window.BLOXOV_FILES[p]) return Promise.resolve(null);
    return caches.open("bloxov-files").then(function (cache) { return cache.match(keyOf(p)); })
      .then(function (hit) { return hit ? hit.arrayBuffer() : null; }).catch(function () { return null; });
  }
  // (the next one or two are read ahead: each takes up to a second to come out of the cache)
  var ahead = {};
  function peek(i) { var p = late[i]; if (p && !ahead[p]) ahead[p] = cachedLate(p); }
  function count() { var n = 0; for (var k in got) n += got[k]; st.loaded = n; }
  // Kept in the file cache by hand, as a Blob once it's all in: the usual way (a copy of the download streamed into
  // the cache) is pumped by the page itself and starves while the game is busy loading, so it often never finished.
  function keyOf(p) { return new URL(p + "?h=" + window.BLOXOV_FILES[p], location.href).toString(); }
  function keep(p, buffer) {
    if (!window.caches || !window.BLOXOV_FILES[p]) return;
    caches.open("bloxov-files").then(function (cache) {
      return cache.put(keyOf(p), new Response(new Blob([buffer]), {headers: {"Content-Type": "application/octet-stream"}}));
    }).catch(function () {});
  }
  function download(p, tries) {
    got[p] = 0;
    var url = window.BLOXOV_FILES[p] ? keyOf(p) : p;
    if (tries) url += (url.indexOf("?") < 0 ? "?" : "&") + "t=" + Date.now();  // (past a kept "not found")
    var fast = st.mode === "fast";
    return fetch(url, fast ? {bloxovOwnCache: true} : {bloxovOwnCache: true, priority: "low"}).then(function (r) {
      if (!r.ok) throw new Error(p + ": " + r.status);
      if (!r.body || !r.body.getReader) {
        return r.arrayBuffer().then(function (b) { got[p] = b.byteLength; count(); return b; });
      }
      // (written straight into one buffer of the pack's known size: no list of pieces joined at the end)
      var reader = r.body.getReader(), parts = [], size = 0, filled = 0, want = GODOT_CONFIG.fileSizes[p] || 0;
      var whole = want > 0 ? new Uint8Array(want) : null;
      function rest(ms) { return new Promise(function (go) { setTimeout(go, ms); }); }
      function pump() {
        var asked = performance.now();
        return reader.read().then(function (x) {
          if (x.done) {
            if (whole && filled === size && size === want) return whole.buffer;
            var out = new Uint8Array(size), at = filled;
            if (whole) out.set(whole.subarray(0, filled), 0);
            parts.forEach(function (c) { out.set(c, at); at += c.length; });
            return out.buffer;
          }
          if (whole && !parts.length && filled + x.value.length <= want) { whole.set(x.value, filled); filled += x.value.length; }
          else parts.push(x.value);
          size += x.value.length;
          got[p] = size;
          count();
          // Gentle: rest as long as the piece took, so the download uses about half the connection.
          if (st.mode !== "fast") return rest(Math.min(500, performance.now() - asked)).then(pump);
          return pump();
        });
      }
      return pump();
    });
  }
  function fetchLate(i, tries) {
    if (i >= late.length) return;
    if (st.mode === "wait") { setTimeout(function () { fetchLate(i, tries); }, 250); return; }
    var p = late[i];
    var kept = false;
    for (var n = 0; n < (st.mode === "fast" ? 4 : 2); n++) peek(i + n);
    var reading = ahead[p];
    delete ahead[p];
    reading.then(function (buffer) {
      kept = !!buffer;
      if (kept) got[p] = buffer.byteLength;
      return buffer || download(p, tries);
    }).then(function (buffer) {
      st.retrying = false;
      if (!kept) keep(p, buffer);
      count();
      engine.copyToFS(p, buffer);
      done.push(p);
      // (a moment between kept ones, so the game draws in between)
      setTimeout(function () { fetchLate(i + 1, 0); }, kept && st.mode !== "fast" ? 300 : 0);
    }).catch(function (e) {
      console.warn("Bloxov: couldn't download " + p + ", trying again", e);
      got[p] = 0;
      count();
      st.retrying = true;
      setTimeout(function () { fetchLate(i, tries + 1); }, Math.min(10000, 1000 * (tries + 1)));
    });
  }
  // (0.41.89) A browser that can't run the game (Google's crawler is one: no WebGL) never starts it, so don't fetch its
  // packs: that was 20 MB of waiting on a page that only shows a message (web/seo/cant_run.js).
  if (Engine.getMissingFeatures({threads: GODOT_THREADS_ENABLED}).length) return;
  late.forEach(function (p) { st.total += GODOT_CONFIG.fileSizes[p] || 0; });
  var ready = Promise.all(packs.map(function (p) { return engine.preloadFile(p, p); }));
  var start = engine.start;
  engine.start = function (override) {
    var me = this;
    return ready.then(function () { window.BLOXOV_FILES_IN = performance.now(); return start.call(me, override); }).then(function (value) {
      fetchLate(0, 0);
      // (the game says when you're in the hideout; if it never does, start anyway after a while)
      setTimeout(function () { if (st.mode === "wait") st.mode = "gentle"; }, 20000);
      return value;
    });
  };
})();
"""

CHECK = """<script>
window.BLOXOV_VERSION = "%s";
fetch("version.txt", {cache: "no-store"}).then(function (r) { return r.ok ? r.text() : ""; }).then(function (v) {
  v = v.trim();
  if (!v || v === window.BLOXOV_VERSION) return;
  var url = new URL(location.href);
  if (url.searchParams.get("v") === v) return;  // already tried; avoid a reload loop
  // (0.41.92) No WebGL: nothing to update, only a message to show. Google's crawler, which may keep an old
  // version.txt for weeks, was being sent away from the page it was reading.
  if (!document.createElement("canvas").getContext("webgl2")) return;
  url.searchParams.set("v", v);
  location.replace(url.toString());
}).catch(function () {});
</script>
"""


def png_to_ico(png: bytes) -> bytes:
    """An .ico holding one PNG (allowed since Windows Vista; every browser reads it)."""
    width, height = struct.unpack(">II", png[16:24])
    entry = struct.pack("<BBBBHHII", width % 256, height % 256, 0, 0, 1, 32, len(png), 6 + 16)
    return struct.pack("<HHH", 0, 1, 1) + entry + png


def name_engine(web: Path, executable: str) -> str:
    """Renames the engine's files (<executable>.js, .wasm, .audio*.worklet.js) to engine-<hash of them all>.* and
    returns the new base name. One hash for the set: the script asks for the others by its own base name."""
    files = sorted(p for p in web.glob(f"{executable}.*") if p.suffix in (".js", ".wasm"))
    if not {f"{executable}.js", f"{executable}.wasm"} <= {p.name for p in files}:
        sys.exit("cache_bust: the engine files weren't found")
    digest = hashlib.sha256()
    for p in files:
        digest.update(p.name.encode() + b"\0" + hashlib.sha256(p.read_bytes()).digest())
    engine = f"engine-{digest.hexdigest()[:16]}"
    for p in files:
        p.rename(web / (engine + p.name[len(executable):]))
    return engine


def name_move_in(web: Path, html: str) -> str:
    """move_in.js under a content name too (the plain one stays for pages still open on an older build)."""
    script = web / "move_in.js"
    if not script.exists():
        return html
    if 'src="move_in.js"' not in html:
        sys.exit("cache_bust: move_in.js isn't in index.html")
    named = f"move_in-{hashlib.sha256(script.read_bytes()).hexdigest()[:16]}.js"
    (web / named).write_bytes(script.read_bytes())
    return html.replace('src="move_in.js"', f'src="{named}"')


def server_line(web: Path) -> str:
    """The page's copy of server.json (scripts/server_address.gd reads it; without it the game asks for the file)."""
    path = web / "server.json"
    if not path.exists():
        return ""
    address = json.dumps(json.loads(path.read_text())["address"]).replace("<", "\\u003c")
    return f"<script>window.BLOXOV_SERVER = {address};</script>\n"


def main(build_dir: str, version: str) -> None:
    web = Path(build_dir)
    html_path = web / "index.html"
    html = html_path.read_text()

    match = re.search(r"const GODOT_CONFIG = (\{.*?\});", html)
    if not match:
        sys.exit("GODOT_CONFIG not found in index.html")
    config = json.loads(match.group(1))
    executable = config.get("executable", "index")

    old_pck = web / f"{executable}.pck"
    packs = split_pck.split(old_pck, Path.cwd())
    new_pck_name = f"{executable}-{version}.pck"
    old_pck.rename(web / new_pck_name)
    config["mainPack"] = new_pck_name
    sizes = config.get("fileSizes", {})
    sizes.pop(f"{executable}.pck", None)
    sizes[new_pck_name] = (web / new_pck_name).stat().st_size
    for name, size, _late in packs:
        sizes[name] = size
    config["fileSizes"] = sizes
    engine = name_engine(web, executable)
    config["executable"] = engine  # (the loader finds the wasm and the worklets by this name)
    sizes[f"{engine}.wasm"] = sizes.pop(f"{executable}.wasm", (web / f"{engine}.wasm").stat().st_size)
    cached = {name: name.rsplit("-", 1)[1].split(".")[0] for name, _, _late in packs}
    for name in (new_pck_name, f"{engine}.wasm"):
        if (web / name).exists():
            cached[name] = hashlib.sha256((web / name).read_bytes()).hexdigest()[:16]

    html = html.replace(match.group(1), json.dumps(config))
    script = f'src="{executable}.js"'
    if script not in html:
        sys.exit("cache_bust: the engine script isn't in index.html")
    tag = re.search(r"<script[^>]*" + re.escape(script) + r"[^>]*></script>", html)
    if not tag:
        sys.exit("cache_bust: the engine script tag wasn't found")
    # (a second try under a fresh url, for the same reason as in FILE_CACHE)
    html = html.replace(tag.group(0), tag.group(0).replace(script, f'src="{engine}.js"') + (
        "<script>if (typeof Engine === 'undefined') document.write('<script src=\"%s.js?t=' + Date.now() + '\"><\\/script>');"
        "</script>" % engine))
    html = name_move_in(web, html)
    for icon in (f"{executable}.icon.png", f"{executable}.apple-touch-icon.png"):
        html = html.replace(f'href="{icon}"', f'href="{icon}?v={version}"')
    png = web / f"{executable}.icon.png"
    if png.exists() and not (web / "favicon.ico").exists():  # web_seo.py writes a proper multi-size one
        (web / "favicon.ico").write_bytes(png_to_ico(png.read_bytes()))
    html = html.replace("</head>", server_line(web) + CHECK % version + FILE_CACHE % (json.dumps([n for n, _, late in packs if not late]),
                        json.dumps([n for n, _, late in packs if late]), json.dumps(cached)) + "</head>", 1)
    engine_line = "const engine = new Engine(GODOT_CONFIG);"
    if engine_line not in html:
        sys.exit("cache_bust: the engine line wasn't found in index.html")
    html = html.replace(engine_line, engine_line + START_HOOK, 1)
    html_path.write_text(html)
    (web / "version.txt").write_text(version + "\n")
    print(f"cache-busted build {version}: {engine}.*, {new_pck_name} ({sizes[new_pck_name] / 1e6:.1f} MB) + "
          + ", ".join(f"{n} ({sz / 1e6:.1f} MB{', late' if late else ''})" for n, sz, late in packs))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
