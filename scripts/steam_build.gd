class_name SteamBuild
extends RefCounted
## The Steam version (0.39.43): GodotSteam, a GDExtension that only the desktop build carries (CI downloads it into
## addons/godotsteam/ with tools/get_godotsteam.sh; the web game, the server and the tests never have it). Everything
## here goes through Engine.get_singleton("Steam"), so without GodotSteam, or with Steam not running, every call is a
## harmless no: `running()` is false and the game is the plain desktop game.
## What it gives: the Steam overlay (Shift+Tab; GodotSteam runs Steam's callbacks every frame), SIGN IN WITH STEAM for
## the PvP account (a Web API ticket the server checks with Steam, NetAccounts), and Steam Cloud for the PvE save
## (Profile writes profile.json here too and loads whichever copy was saved last).
## Static, and it names no game scripts: Profile (which the Net autoload reaches) uses it.

## THE ONE NUMBER TO CHANGE when the Steam app exists: Bloxov's Steam app id. 480 is Valve's free test app
## ("Spacewar"), for building and testing before the $100 fee is paid. (The server's check reads STEAM_APP_ID.)
const APP_ID := 480
## Valve's test app: no gems are sold in it (SteamStore).
const TEST_APP := 480
## The name the server's ticket check expects (server/src/api.js STEAM_IDENTITY).
const TICKET_IDENTITY := "bloxov"
## The PvE save's name in Steam Cloud.
const CLOUD_SAVE := "profile.json"

static var _tried := false
static var _ready := false
## Why it isn't running (shown nowhere yet; for the log and the tests).
static var status := "not started"


## This is the Steam version (it carries GodotSteam), whether or not Steam is running.
static func in_build() -> bool:
	return Engine.has_singleton("Steam")


## Starts Steam once (the title screen calls it; anything that needs Steam calls it too). Never on a headless run.
static func start() -> bool:
	if _tried:
		return _ready
	_tried = true
	if not Engine.has_singleton("Steam"):
		status = "not the Steam build"
		return false
	if DisplayServer.get_name() == "headless":
		status = "headless"
		return false
	var steam := Engine.get_singleton("Steam")
	var result: Variant = steam.call("steamInitEx", APP_ID, true)   # (true: GodotSteam runs the callbacks each frame)
	var code := int(result.get("status", -1)) if result is Dictionary else -1
	_ready = code == 0
	status = "running" if _ready else "Steam isn't running (%s)" % (str(result.get("verbal", code)) if result is Dictionary else "?")
	if OS.is_debug_build():
		print("Steam: %s" % status)
	return _ready


## Steam is up: the overlay, Steam sign-in and Steam Cloud work.
static func running() -> bool:
	return start()


static func _steam() -> Object:
	return Engine.get_singleton("Steam") if running() else null


## The player's Steam name, or "" (a starting name for the ONLINE panel).
static func persona_name() -> String:
	var steam := _steam()
	return str(steam.call("getPersonaName")) if steam != null else ""


## A ticket proving who they are on Steam, as hex, for the server to check with Steam (SIGN IN WITH STEAM, LINK
## STEAM). A coroutine: `var ticket: String = await SteamBuild.web_ticket()`. "" when Steam isn't up or says no.
static func web_ticket() -> String:
	var steam := _steam()
	if steam == null:
		return ""
	var handle := int(steam.call("getAuthTicketForWebApi", TICKET_IDENTITY))
	if handle == 0:
		return ""
	var tree := Engine.get_main_loop() as SceneTree
	var reply := {}
	var on_ticket := func(ticket_handle: int, result: int, _size: int, buffer: Variant) -> void:
		if ticket_handle == handle:
			reply["result"] = result
			reply["buffer"] = buffer
	steam.connect("get_ticket_for_web_api", on_ticket)
	var waited := 0.0
	while reply.is_empty() and waited < 10.0:
		await tree.process_frame
		waited += tree.root.get_process_delta_time()
	steam.disconnect("get_ticket_for_web_api", on_ticket)
	if int(reply.get("result", 0)) != 1:   # (1 = k_EResultOK)
		return ""
	return ticket_hex(reply["buffer"])


## Steam can draw over the game (its overlay asks before a purchase; a player can switch it off).
static func overlay_on() -> bool:
	var steam := _steam()
	return steam != null and bool(steam.call("isOverlayEnabled"))


## Ticket bytes as the hex text Steam's Web API takes. (GodotSteam hands them over as bytes or as an int array.)
static func ticket_hex(buffer: Variant) -> String:
	if buffer is PackedByteArray:
		return (buffer as PackedByteArray).hex_encode()
	if buffer is Array:
		var bytes := PackedByteArray()
		for b: Variant in buffer:
			bytes.append(int(b) & 0xff)
		return bytes.hex_encode()
	return ""


## Steam Cloud is on for this game and this player.
static func cloud_on() -> bool:
	var steam := _steam()
	return steam != null and bool(steam.call("isCloudEnabledForAccount")) and bool(steam.call("isCloudEnabledForApp"))


## Puts the PvE save in Steam Cloud (Steam uploads it when the game closes). Nothing when there's no Steam.
static func cloud_write(text: String) -> void:
	if not cloud_on():
		return
	var data := text.to_utf8_buffer()
	Engine.get_singleton("Steam").call("fileWrite", CLOUD_SAVE, data, data.size())


## The PvE save from Steam Cloud ("" = none, or no Steam): the save made on another computer.
static func cloud_read() -> String:
	if not cloud_on():
		return ""
	var steam := Engine.get_singleton("Steam")
	if not bool(steam.call("fileExists", CLOUD_SAVE)):
		return ""
	var size := int(steam.call("getFileSize", CLOUD_SAVE))
	var got: Variant = steam.call("fileRead", CLOUD_SAVE, size)
	if not got is Dictionary or not bool(got.get("ret", false)) or not got.get("buf") is PackedByteArray:
		return ""
	return (got["buf"] as PackedByteArray).get_string_from_utf8()
