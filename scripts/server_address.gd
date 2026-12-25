class_name ServerAddress
extends Node
## Where the game server is (0.40.16): ONE place, with a remote override so a server move (new host, bloxov.com)
## doesn't break shipped builds. `ServerAddress.current()` is what every client connects to:
##   1. the address the site last told us (server.json next to the game page, cached in user://),
##   2. else BUILT_IN (what this build shipped with).
## At startup `fetch()` asks the site for server.json (short timeout, in the background: the title never waits for it,
## and the cached value from the last run is already in use). Web: the page carries it (window.BLOXOV_SERVER,
## 0.41.51, tools/cache_bust.py), else the file next to the page. Desktop
## (Steam): SITE_URLS in order. Anything that doesn't look like a wss:// address is ignored. Never runs on the
## dedicated server, in headless tests or from the editor. Format of server.json: {"address": "wss://host"}. See docs/context/ONLINE.md.
## Like net.gd this leans on no player/gun scripts.

const BUILT_IN := "wss://bloxov-server-0f9c9a343ceb.herokuapp.com"
const CACHE_PATH := "user://server_address.json"
## Tried in order on desktop builds (the web build uses the page's own folder).
const SITE_URLS: Array[String] = ["https://bloxov.com/server.json", "https://tavishhanda.github.io/Bloxov/server.json"]
const TIMEOUT := 4.0

static var _address := ""
static var _loaded := false


## The address to connect to now.
static func current() -> String:
	if not _loaded:
		_loaded = true
		_address = read_cache()
	return _address if _address != "" else BUILT_IN


## True for an address worth trusting from a remote file: wss://host[:port], no spaces or paths.
static func valid(address: Variant) -> bool:
	if not address is String:
		return false
	var text: String = address
	if text.length() < 12 or text.length() > 120 or not text.begins_with("wss://"):
		return false
	var rx := RegEx.create_from_string("^wss://[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)+(:[0-9]{1,5})?$")
	return rx.search(text) != null


## The address out of a server.json body, "" if it isn't one.
static func parse(body: String) -> String:
	var data: Variant = JSON.parse_string(body)
	if data is Dictionary and valid(data.get("address")):
		return String(data["address"]).trim_suffix("/")
	return ""


static func read_cache() -> String:
	if not FileAccess.file_exists(CACHE_PATH):
		return ""
	return parse(FileAccess.get_file_as_string(CACHE_PATH))


## Remembers a good address (now, and for next time).
static func accept(address: String) -> void:
	_loaded = true
	_address = address
	var file := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"address": address}))


## The urls to ask: on web the page's own folder, else SITE_URLS.
static func urls() -> Array[String]:
	if OS.has_feature("web"):
		var url: Variant = JavaScriptBridge.eval("new URL('server.json', location.href).href")
		return [String(url)] if url is String else ([] as Array[String])
	return SITE_URLS


## Asks the site for server.json in the background (a no-op in headless runs, the server and the tests, and when the
## project runs from the editor's Godot, which uses BUILT_IN: test runs were most of the requests for the file).
func fetch() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("editor"):
		return
	if OS.has_feature("web"):
		var given: Variant = JavaScriptBridge.eval("window.BLOXOV_SERVER || ''")
		if valid(given):
			if given != current():
				accept(given)
			return
	for url in urls():
		var http := HTTPRequest.new()
		http.timeout = TIMEOUT
		add_child(http)
		var err := http.request(url, ["Cache-Control: no-cache"])
		if err != OK:
			http.queue_free()
			continue
		var result: Array = await http.request_completed
		http.queue_free()
		if result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200:
			var address := parse((result[3] as PackedByteArray).get_string_from_utf8())
			if address != "":
				if address != current():
					accept(address)
				return
