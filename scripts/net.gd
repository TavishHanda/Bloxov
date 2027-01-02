class_name Network
extends Node
## Multiplayer connection (autoload "Net"; other scripts use it as `Network.main`, which also works in the
## headless test, where autoload names aren't known when scripts compile). Offline by default: solo raids never
## touch the network.
##
## Browsers can't host, so online raids run on a dedicated server: this same project started with
##   godot --headless -- --server [--port=9080]
## (or the PORT environment variable, which hosting services set).
##
## Going online (hideout): connect, and the server checks the game version. Then parties, the queue and
## "start now" (Matchmaker, on the server) decide who plays together; when a raid starts, every player in it
## loads the raid scene. One server runs several raids at once, each with its own copy of the map (RaidWorld).
## In a raid the server relays every player's state to the others in that raid, owns the raid clock and which
## extracts are open, and decides what every shot hit (walls block, lag compensated, damage from the weapon).
## Each player still applies hits to their own health (through their armor), and AI and loot still run on each
## player's own machine until the next steps (docs/MULTIPLAYER_PLAN.md).

## Connected and let in (the hideout shows the party/queue screen).
signal connected
## Couldn't connect, or the server turned us away (the reason says why).
signal connect_failed(reason: String)
## True when the last connect_failed was "an update is out" (the hideout offers RELOAD on the web).
var update_needed := false
## The connection dropped (the server stopped, or the internet went away).
signal connection_lost
## Back in the raid after a dropped connection (PvP, within RECONNECT_TIME).
signal rejoined
## What we lost while we were away from the raid: our health is at most this now (0.40.63).
signal health_left(hp: int)
## Party, queue, or a message from the server changed (the hideout redraws).
signal party_changed
signal queue_changed
signal notice(text: String)
## The server put us in a raid: load it.
signal raid_started
## In a raid: another player's shot hit us (damage before our armor); our shot hit someone; we killed someone.
## (`burst`: -1 for anything but an AI's shot, else its opening-burst number or 0; see Player.take_ai_hit.)
signal got_hit(amount: int, from: Vector3, headshot: bool, burst: int, head_part: int)
signal shot_confirmed(headshot: bool, amount: int, pos: Vector3)
## The damage your hit on another player really did, after their armor (0.17.1): for the damage number.
signal damage_shown(amount: int, headshot: bool, pos: Vector3)
signal kill_confirmed(target: String)
## The kill feed (0.18.9): a player in our raid died. `killer` is "" when nobody gets the credit (the AI, a fall);
## `mine` = we killed them, `ours` = we were the one who died.
signal kill_feed(killer: String, victim: String, mine: bool, ours: bool)
## A scav rifle-butted us; something a scav did that we should see/hear (RaidWorld.enemy_event kinds).
signal bashed(amount: int, from: Vector3, shove: float, aim_block: float)
signal enemy_event(id: int, kind: String, pos: Vector3)
## Loot: the server let us open a container (its contents), someone else has it open, a bag appeared or went.
signal container_opened(id: String, data: Array)
signal container_busy(id: String)
signal bag_spawned(id: String, pos: Vector3, yaw: float, title: String, search: float)
signal bag_removed(id: String)
## A dropped item (0.40.91) appeared, or there's less of it now (`data`: its stack, GroundItem.data_of); and the server
## refused our change to one: `before` and `after` as we sent them.
signal ground_item_seen(id: String, pos: Vector3, yaw: float, data: Array)
signal ground_refused(id: String, before: Array, after: Array)
## Key doors (0.14.0): someone in the raid unlocked one (its node name).
signal door_opened(id: String)
## A map switch came on in our raid (0.33.8): its switch_id.
signal switch_thrown(id: String)
## Someone in our raid broke a window pane (0.18.8): its number in the map's BoxMap `window_panes`.
signal window_broken(pane: int)
## Doors (0.17): one in the raid swung open (1, -1) or shut (0): its node name under Doors.
signal door_state(id: String, state: int)
## A dropped backpack's lid opened or shut (0.17.10).
signal lid_moved(id: String, open: bool)
## Someone else in the raid threw a grenade (0.14.5): show it (the server's copy does the damage).
signal grenade_seen(from: Vector3, vel: Vector3)
## A teammate pinged something (PingHUD.Kind; `target`: a container's id, or "").
signal marked(peer: int, kind: int, pos: Vector3, target: String)
## Someone else in the raid fired (0.15.28): play their shot and show the tracer (`end`: where it stopped).
signal player_fired(peer: int, from: Vector3, end: Vector3, weapon: String, suppressed: bool)
## Downed (0.9.2): a teammate started or stopped holding F on us; they finished (we're back up).
signal revive_changed(on: bool)
signal revived
## The server didn't take our last moves (0.25.0): we go back to `pos`, where it has us.
signal put_back(pos: Vector3)
## The server says we're dead (0.25.2: its count of our health hit 0 and we stayed up).
signal forced_dead
## PvP accounts (Stash update, 0.31): the server answered a sign-in screen action (`ok`, and what it sent back:
## the profile, the session token, a recovery code, or an "error"); the server's copy of our PvP profile changed.
signal account_result(action: String, ok: bool, data: Dictionary)
signal profile_synced
## One of Ming's boxes opened on the server (PvP): the item id that came out ("" = it couldn't: money or room).
signal box_opened(box: String, id: String)
## About to tell the server we dropped, threw or used something (0.38.13): the raid sends any change to the
## container we have open first, so the server knows we carry what we took out of it a moment ago.
signal items_leaving
## Expeditions (0.38.0, PvP): the server answered a leave (true = the PvP stash started over; profile_synced follows).
signal expedition_left(ok: bool)

enum Mode { OFFLINE, SERVER, CLIENT }

const DEFAULT_PORT := 9080
## The hosted server (see heroku.yml). A local test server is ws://localhost:9080. The address itself lives in
## ServerAddress (0.40.16): connect to `ServerAddress.current()`, which follows the site's server.json.
const DEFAULT_ADDRESS := ServerAddress.BUILT_IN
const RAID_TIME := 600.0
## Playtest switch (owner 2026-11-16, friends' playtest; 0.0 = off): Riptide raids last this long, online and solo
## (Frontlines stays 10 minutes). 0.0 keeps Riptide's normal 15.
const PLAYTEST_RAID_TIME := 0.0
## Playtest switch (owner 2026-11-16, same playtest; 1.0 = off): AI counts on Riptide are multiplied by this
## (RaidMap.load_map). The smoke test sets it to 1.0 so its map checks see the real numbers.
static var playtest_ai_scale := 1.0
## Player state updates per second, both ways.
const SEND_RATE := 20.0
## Queue status updates per second (to players in the hideout).
const QUEUE_RATE := 2.0
## Seconds between player-count lines in the server log (0.25.13, owner: "how can I inspect my player count").
const STATS_EVERY := 300.0
## Seconds a teammate holds F to revive a downed player (owner, 0.9.2).
const REVIVE_TIME := 5.0
## Players online at once (in the hideout or raids). Keeps a flood of fake players from swamping the server. A host can set
## its own (BLOXOV_MAX_ONLINE).
const MAX_ONLINE := 40
## With several servers (ServerRing): this many more get in, for players another server sent here.
const MOVE_ROOM := 20
## A player's health (Health.max_health) and what a revive stands them up with (PlayerBase.revive_health); kept here
## because this autoload can't load the player scripts (the smoke test checks they match).
## A signed-in player who drops out of a raid keeps their place this long (owner, 2026-11-04): their body stays (it
## can still be shot), and if they come back on a new connection they carry on where they were. Then it's lost.
const RECONNECT_TIME := 180.0
const MAX_HEALTH := 100
const REVIVE_HEALTH := 30
## How long a player may stay up on the server's count of 0 health before it calls them dead (their game's
## "I'm down" takes a moment to arrive; a heal they finished may still be on its way).
const GOD_GRACE := 1.5
## Quieter noises a player makes that only the AI PMCs listen for (0.39.21, owner approved; PmcAI.hear_player_noise):
## how far each carries, in meters. A shut door between halves less than that (PmcAI.THROUGH_WALL).
const NOISE_RELOAD := 0
const NOISE_HEAL := 1
const NOISE_DOOR := 2
const QUIET_NOISES: Array[float] = [10.0, 6.0, 15.0]
## A player with any of these flags can't shoot, stab or throw.
const OUT_OF_FIGHT := Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED | Hitbox.FLAG_DOWNED
## An `_enemy_event` kind only the thrower gets: the kill confirmed next was their grenade's (an older game ignores it).
const GRENADE_KILL := "grenade_kill"
## The furthest the server has a player from a container they open (reach is 2.6 m; the rest is for lag).
const LOOT_REACH := 10.0

var mode := Mode.OFFLINE

# Client: what the server last told us.
var party_code := ""
## The map our party plays (0.33.8, an index into RaidMap.MAPS; the leader picks), and the one our raid is on.
var party_map := 0
var raid_map := 0
## Names of the people in our party, leader first.
var party_names: PackedStringArray = []
var is_leader := true
var queued := false:
	set(on):
		if on and not queued:
			queued_msec = Time.get_ticks_msec()
		queued = on
## When we joined the queue (our clock): what the waiting time shown counts from.
var queued_msec := 0
## Players waiting in the queue, and seconds until their raid starts (-1 = waiting for more players).
var queue_waiting := 0
var queue_countdown := -1.0
## With every raid taken: how many players are ahead of us in the queue (-1 = raids are free).
var queue_ahead := -1
var in_raid := false
## Shared by everyone in the raid so they all get the same open extracts.
var raid_seed := 0
## Seconds left on the raid clock when it started for us (the raid counts down from there).
var raid_time_left := RAID_TIME
## Where we start: [slot, place] (Matchmaker.spawn_slots; squads spawn together). Empty = anywhere.
var raid_spawn: Array = []
## Peer id -> name, for everyone in our raid; and which of them are in our party.
var names := {}
## Their looks in our raid (Operators.to_text) by peer id (0.21.6), and ours as we send it.
var looks := {}
var my_look := ""
## PvP accounts (Stash update, 0.31). Client: the server keeps accounts (it has a database), who we're signed in as
## ("" = not), the PvP profile as the server last sent it, the kit it issued for the raid starting, and a sign-in
## action waiting for the connection.
var accounts_on := false
var account_name := ""
var online_profile := {}
## Client: the signed-in account's wallet (0.40.0, WalletRules.clean's shape; {} until the server sends it), and
## whether the server lets this account give itself test gems.
var wallet := {}
var wallet_tester := false
var issued_kit := {}
var _pending_account: Array = []
## Client, against button spam (0.40.84, owner): the server drops requests over its rate limit (NetGuard.RATES), so a
## PvP stash change could be lost for good by clicking fast. Changes go at once until SAVE_BURST in a row, then
## SAVE_RATE a second, the newest standing for all that waited ("save" allows 3 a second, 10 in a row).
const SAVE_BURST := 8.0
const SAVE_RATE := 2.5
## The server ignores a second reload or heal noise inside this long; not sending it keeps the "use" limit for heals.
const NOISE_GAP := 0.5
var _save_waiting := {}
var _save_tokens := SAVE_BURST
var _save_counted := 0.0
var _noise_sent := -NOISE_GAP
## Client: where and as whom we went online, and the session token, for coming back after a dropped connection.
var _address := ""
var _player_name := ""
var _token := ""
## Client (0.41.83): the server is sending us to another of its servers ("" = no): the ticket to hand in there. While
## `_moving`, the hideout keeps showing us online.
var _moving := false
var _moved := false
## Moved while queued: our party isn't back together on the other server yet, so it's not "out of the queue" until then.
var _keep_queue := 0.0
## The tests have no front door: seat -> that server's own address.
var seat_urls := {}
var _ticket := ""
## Client: the address the game was told to connect to (_address may have a server's "/s/2" after it).
var _base_address := ""
## Client: trying to get back into our raid until this time (0 = not trying), next try at _rejoin_next.
var _rejoin_until := 0.0
var _rejoin_next := 0.0
## Client, the dev spectator (NetWatch): the server lets this account watch raids (only for showing the button: it checks
## every request itself); the raid we're in is one we only watch (RaidCamera); and the server closed it.
signal spectate_list(raids: Array)
signal watch_ended
var can_spectate := false
var spectating := false
## Server: who watches which raid.
var watch := NetWatch.new(self)
## Server: accounts and the online stash (NetAccounts), or null without a database (online play as before).
var accounts: NetAccounts
var teammates: Array[int] = []
## The other players in our raid: their latest state (RemotePlayer.capture) by peer id, and when it arrived.
var states := {}
## Hideout visits (0.39.0, owner 2026-11-21: PvP only): party mates walking round the hideout with us, as the server
## relays them. Peer id -> [name, look text, state (RemotePlayer.capture's shape), seconds it arrived]. Looks only:
## the hideout never runs on the server, which just passes positions between party members (HideoutVisits).
var hideout_mates := {}
## Visiting (0.39.0): the party leader's hideout as their game sent it (HostView.of_profile): [name, data, seconds].
var hideout_host := []
## Visiting (0.39.0, part 3): what party mates did in the hideout, for HideoutVisits to show and empty:
## [peer, kind ("shot" at the range, "punch" on the bag), from, to, weapon id].
var hideout_acts := []
## How often our hideout position goes out while a party mate could see it (a walk round needs far fewer than a raid).
const HIDEOUT_SEND_RATE := 10.0
var states_msec := 0
## The moment of the raid (server clock) we're looking at: everyone is drawn there, and shots say it, so the server checks
## hits against what we saw.
var _clock := NetClock.new()
## The server time of the last update, and of each player's own state in it (peer -> seconds).
var states_time := 0.0
var state_times := {}
## Round trip to the server in ms (-1 = not measured yet), and when we ask next.
var ping_ms := -1
## How long one round of the server's own work takes just now (ms): shown on F3, to tell a busy server from a long way there.
var server_frame_ms := 0
var _ping_left := 0.0
## We're in the raid and moving, not loading it: what an answer takes before that says how busy our game and the server
## are with setting it up, and the first one stood on screen (and in the server's log) as a ping of a second or more.
var _playing := false
## `ping_ms` hasn't been told to the server yet (an old one told again counted twice in its log).
var _ping_new := false
const PING_EVERY := 2.0
## (Browser lag 2, a playtester's ping of 10,000) Our own game standing still isn't the connection: an answer that came in while
## a frame took longer than this (s) says nothing about the way there, so it's asked again instead of shown.
const FROZEN := 0.25
var _frame_at := -1.0
var _frozen_at := -1.0
## Server: how far behind (s) a player may be with the updates before they get fewer, and how far apart those are then (s).
## Sent regardless, updates a slow connection can't take in time queue up on the way, and everything after them (the ping
## too) is late by the whole queue, more and more. The same for a player who is still loading after LOADING_LONG: they see none of it yet.
const BEHIND := 0.6
const BEHIND_EVERY := 0.25
const LOADING_EVERY := 0.5
const LOADING_LONG := 5.0
## Room for what comes in while our game stands still (bytes). Godot's own 64 kB was full after a second or two of a raid's
## updates, and what came next was lost, things that are only said once too (a door, a dropped bag).
const INBOX := 1048576
## Server: peer -> the server time of the newest update they say they have, and when we last sent them one.
var _seen := {}
var _sent_at := {}
## Server: peer -> when they got their raid's first update (they may still be loading it).
var _first_sent := {}
## Teammates' pings (PingHUD, which this file can't name): how many kinds there are, and how far off one can be (m).
const MARK_KINDS := 4
const MARK_REACH := 330.0
## Shown as a weak connection: a ping over this (ms), updates this uneven (s), or none for this long (s).
const WEAK_PING := 200
const WEAK_LATE := 0.15
const WEAK_SILENCE := 1.0
## Server: when each player's state came in, and the pings they've told us in this raid (peer -> [how many, sum, worst,
## sum of their frames]).
var _state_times := {}
var _pings := {}
## In a raid: every living scav/Raider as the server last sent them (RaidWorld.enemy_states), and when.
## (Unpacked when they're asked for: after a freeze only the newest of all that came in is.)
var enemies: Array = []:
	get:
		if not _enemies_packed.is_empty():
			enemies = unpack_enemies(_enemies_packed)
			_enemies_packed = PackedByteArray()
		return enemies
	set(list):
		_enemies_packed = PackedByteArray()
		enemies = list
var _enemies_packed := PackedByteArray()
var enemies_msec := 0
## Client: the gun each other player in our raid holds and its fitted parts, as the server last relayed them (sent only
## when they change): peer -> [weapon id, {slot: part id}]. Their bodies show the parts (RemotePlayer). Looks only.
var remote_parts := {}
## Client: the held gun and parts we last told the server (send_gun_parts sends only a change).
var _sent_parts := ""
## Client: what each other player in our raid has on, as the server last relayed it (0.40.73, sent only when it changes): peer
## -> [armor, helmet, backpack] item ids, "" = none. Their bodies wear it (RemotePlayer.gear). Looks only.
var remote_gear := {}
## Client: the gear we last told the server (send_gear sends only a change).
var _sent_gear := []

## The game's own connection (the "Net" autoload). The test makes extra Network nodes; those aren't this.
static var main: Network

# Server only.
var matchmaker := Matchmaker.new()
var max_online := MAX_ONLINE
## The host's other servers (several game servers on one machine), or null when this is the only one.
var ring: ServerRing
## peer -> latest state, for players in a raid.
var _player_states := {}
## raid id -> RaidWorld (that raid's map on the server, for checking shots).
var _worlds := {}
## victim peer -> [attacker peer, server time]: who to credit when they die.
var _last_attacker := {}
## victim peer -> hits sent to them, oldest first: [attacker peer (0 = not a player), headshot, where] (0.17.1).
## Their game applies each through their armor and reports what it did, so the attacker's number shows that.
var _hits_out := {}
## Server: how long (s) a hit's damage number waits for the victim's own word on it (_late_numbers).
const NUMBER_WAIT := 0.4
## Server: peer -> [how long their connection last stood still (s), when it came back] (_spend_shot).
var _stalls := {}
const STALL := 0.2
const STALL_MOST := 1.0
const STALL_FRESH := 0.5
## Players killed by another player (0.15.28): their body gets their PMC dog tag.
var _player_kills := {}
## Players whose body has had its dog tag this raid (one each, however many bodies their game says they left).
var _tagged := {}
## Signed-in players whose game has sent its last word on what they came out with (`_final_kit`): what they carry is
## settled, so nothing goes in or out of it any more (or the same items could be kept and handed to a friend).
var _settled := {}
## Of those, the ones whose body hasn't come yet: peer -> what they said they keep (item id -> how many). A game sends
## that word just before the body when its player is killed, so the body is still taken, without those things (0.42.4).
var _body_due := {}
## Players who haven't said they're back from the raid they were last put in: a raid the server closed on its own
## (Matchmaker.RAID_GRACE) can still have them on its end screen, and their party can't start another until they are.
var _not_back := {}
## peer -> server time of their last shot (to ignore impossible fire rates).
var _last_shot := {}
## Server: when each peer last reported a reload or heal noise (0.39.21, `_made_noise`).
var _last_noise := {}
## peer -> [shots they can still fire right now, server time it was worked out] (0.15.28): shots can arrive
## bunched up over the internet, so the fire-rate check allows a short burst instead of a fixed gap.
var _shot_budget := {}
## Reviver peer -> [downed peer, server time they started holding F].
var _reviving := {}
## A revive only counts after holding this long (a little under REVIVE_TIME for lag; the test shortens it).
var revive_min_hold := REVIVE_TIME - 0.5
## Anti-cheat (0.25.0): rate limits, movement checks, strikes (NetGuard). Players caught over and over are kicked.
var guard := NetGuard.new()
var kick_cheaters := true
## Peers being kicked (their requests are ignored until they're gone) -> true.
var _kicked := {}
## Server: the slowest frame and how many frames took over 50 ms since the last stats line (0.39.1, logged with it).
var _frame_worst := 0.0
var _frames_slow := 0
var _frame_usual := 0.0
## Client: our slowest frame (s) of the last few seconds, as far back as NetClock looks, and when it was (connection_weak).
var _frame_slow := 0.0
var _frame_slow_at := -1.0
## What each player in a raid carries (NetGuard.count_stacks: item id -> how many), from their kit as the raid
## starts plus what they took, minus what they put down, fired and threw (0.25.1).
var _carried := {}
## Server: peer -> server time their reconnect window closes (dropped out of a raid, see RECONNECT_TIME).
var _away := {}
## Server: players whose character stands in the raid without them (0.40.63): away, or back but still loading in.
## peer -> {"hp": the health left, taking the hits meanwhile, "from": what it was when they dropped out, "fresh": their
## game started anew, so it has to hear all that changed in the raid}. Gone with their first state after coming back.
var _absent := {}
## Server: peer -> [loadout (Profile.capture_inventory), health], as their game last told us (_carrying): what a game
## that was closed gets back, and what's on the body of someone who dies while away.
var _live := {}
## Server: players who died before they had loaded back in: their game is told as soon as it's in.
var _died_loading := {}
## Client: our raid as the server kept it, when we come back to it from a game that was closed (Raid puts us there):
## "pos", "yaw", "pitch", "crouch", "health", "worth", "kills", "marks". {} otherwise.
var raid_return := {}
## The server's own count of each player's health (0.25.2): [health, when it reached 0 or -1]. Only other players'
## hits count, through the best armor and helmet they carry, and every heal they finish adds; so it's never below
## their real health. Their game still runs their health; this only catches one that won't go down (god mode).
var _health := {}
## Which extract each player is standing in and since when (0.25.2): [zone name, server time].
var _in_extract := {}
## Server: the gun each player holds and the parts fitted on it, as they last told us (checked against what they
## carry): peer -> [weapon id, {slot: part id}]. Their shots' noise comes from these parts, like solo's (Gun), and the
## others in the raid are told, to show them.
var _fitted := {}
## Server: what each player has on (`_gear`): peer -> [armor, helmet, backpack].
var _worn := {}
## When each player was last told to go back to where the server has them (put-backs are sent at most ~3 a second).
var _fix_sent := {}
var _send_left := 0.0
var _queue_send_left := 0.0
var _stats_left := STATS_EVERY
var _last_stats := ""
## Server: where to send the player count for the owner's history (0.30.7, owner: "history of people who have been
## online... just a number"). The STATS_URL setting on the host (Heroku config var), e.g. a Google Sheet's Apps Script
## web app; unset = nothing is sent. Only counts go out: never names or addresses.
var _stats_url := ""
## (0.39.45) The real server keeps every map loaded and its collision shape built (`warm_maps`), so starting a raid
## doesn't load and build them again whenever no raid on that map was running.
var _warm := []
var _stats_http: HTTPRequest
var _age_tries := 0   # (go_online waits for the phone store's age answer: AgeCheck)


func _enter_tree() -> void:
	if get_parent() == get_tree().root:
		main = self


func _ready() -> void:
	if main != self:
		return
	var args := OS.get_cmdline_user_args()
	if not args.has("--server"):
		var finder := ServerAddress.new()
		finder.name = "ServerAddress"
		add_child(finder)
		finder.fetch()   # (background; the cached address from last time is used until it answers)
	if args.has("--server"):
		var port := DEFAULT_PORT
		if OS.get_environment("PORT").is_valid_int():
			port = OS.get_environment("PORT").to_int()
		for arg in args:
			if arg.begins_with("--port="):
				port = arg.trim_prefix("--port=").to_int()
			elif arg.begins_with("--countdown="):  # shorter queue countdown, for testing
				matchmaker.queue_countdown = arg.trim_prefix("--countdown=").to_float()
			elif arg == "--bots":  # AI PMCs fill raids on every map (0.36.0; without it, the maps in Matchmaker.bot_maps)
				matchmaker.bots_on = true
			elif arg.begins_with("--bot-wait="):
				matchmaker.bot_wait = arg.trim_prefix("--bot-wait=").to_float()
		# The server has no screen and no hideout: drop the main scene and just run the matchmaking and raids.
		get_tree().unload_current_scene.call_deferred()
		if start_server(port) != OK:
			get_tree().quit(1)
		else:
			warm_maps.call_deferred()
			warm_walking.call_deferred()


func is_online() -> bool:
	return mode != Mode.OFFLINE


## Connected to a server (in the hideout or a raid).
func is_client() -> bool:
	return mode == Mode.CLIENT


## In an online raid right now (the raid scene asks this).
func in_online_raid() -> bool:
	return mode == Mode.CLIENT and in_raid


func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "?"))


## The net version (0.35.14): a whole number that goes up only when client and server must agree (docs/context/ONLINE.md,
## "The net version"). Different game versions with the same net version play together.
func net_version() -> int:
	return int(ProjectSettings.get_setting("application/config/net_version", 0))


## Players in our raid, us included.
func player_count() -> int:
	return names.size() if in_raid else 1


# --- Server --------------------------------------------------------------------------

func start_server(port: int) -> Error:
	var peer := WebSocketMultiplayerPeer.new()
	var err := peer.create_server(port)
	if err != OK:
		_log("could not listen on port %d (error %d)" % [port, err])
		return err
	# Players only ever talk to the server (no relaying between them, no "player joined/left" broadcasts).
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_peer_left)
	mode = Mode.SERVER
	matchmaker.raid_time = RAID_TIME
	if OS.get_environment("BLOXOV_MAX_RAIDS").is_valid_int():
		matchmaker.max_raids = clampi(OS.get_environment("BLOXOV_MAX_RAIDS").to_int(), 1, 20)
	if OS.get_environment("BLOXOV_MAX_ONLINE").is_valid_int():
		max_online = clampi(OS.get_environment("BLOXOV_MAX_ONLINE").to_int(), 1, 500)
	if PLAYTEST_RAID_TIME > 0.0:
		matchmaker.map_times[1] = PLAYTEST_RAID_TIME   # Riptide
	guard.log_func = _log
	_stats_url = OS.get_environment("STATS_URL").strip_edges()
	var api := StashClient.from_environment()
	if api != null:
		use_stash(api)
		use_ring(ServerRing.from_environment(self, api))
	_log("v%s (net %d) listening on port %d%s" % [version(), net_version(), port, " (player history on)" if _stats_url != "" else ""])
	return OK


## Server (0.39.45, owner: an online Frontlines raid sat on the loading screen 30+ s): load the raid scene and every
## map once, and build each map's collision shape (BoxMap.prebuild), and hold them for as long as the server runs.
## Before, the first raid on a map (and every one after the last raid on it closed) loaded the map and built its
## ~300k-triangle shape while everyone waited, and every raid on the server froze meanwhile. Costs memory only
## while idle: a running raid holds the same things. Not in start_server: the tests start many servers.
## (By path: this autoload mustn't name the map scripts, see the top.)
func warm_maps() -> void:
	var started := Time.get_ticks_msec()
	_warm.append(load("res://scenes/main.tscn"))
	var box_map_script: Script = load("res://scripts/box_map.gd")
	for entry: Array in load("res://scripts/raid_map.gd").get_script_constant_map()["MAPS"]:
		var scene: PackedScene = load(String(entry[1]))
		_warm.append(scene)
		_warm.append(box_map_script.call("prebuild", scene))
	_log("maps ready in %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))


## Server: makes one raid world on each map and lets go of it, so the map's navigation map (NavBaker.kept) is there before
## the first raid. (By path: this autoload mustn't name the raid's scripts, see the top.)
func warm_walking() -> void:
	var baker: Script = load("res://scripts/nav_baker.gd")
	var raid_map: Script = load("res://scripts/raid_map.gd")
	var was: String = raid_map.get("scene_path")
	baker.set("keep", true)
	for entry: Array in raid_map.get_script_constant_map()["MAPS"]:
		raid_map.set("scene_path", entry[1])
		var world := RaidWorld.new()
		add_child(world)
		for i in 120:
			if baker.get("kept").has(entry[1]):
				break
			await get_tree().process_frame
		world.queue_free()
	raid_map.set("scene_path", was)
	_log("walking maps ready: %d" % baker.get("kept").size())


## Server: keep PvP accounts and the online stash through `api` (the Stash API; the tests pass a FakeStash).
func use_stash(api: StashClient) -> void:
	add_child(api)
	accounts = NetAccounts.new(self, api)
	_log("PvP accounts on")


## Server (0.41.83): one of several on this host (needs the Stash API, through which they hear of each other).
func use_ring(new_ring: ServerRing) -> void:
	if new_ring == null:
		return
	ring = new_ring
	ring.api.server = accounts.boot
	matchmaker.code_letter = Matchmaker.CODE_LETTERS[ring.seat % Matchmaker.CODE_LETTERS.length()]
	add_child(ring)
	_log("server %d of several" % ring.seat)


## Server: sends `peer` on to the server on `seat`, to sign in there with `token` (their account is there).
func send_to_seat(peer: int, seat: int, token: String) -> void:
	if ring != null:
		ring.leaving[peer] = _now()
	if _peer_open(peer):
		_move.rpc_id(peer, seat, "", token)


## The server only relays states shaped like RemotePlayer.capture()'s: [position, yaw, pitch, lean, flags]
## (a broken or tampered game can't crash the others). Kept here, not in RemotePlayer: this autoload must not
## depend on the player scripts, or a fresh project import fails (they preload sounds not imported yet).
static func is_valid_state(state: Array) -> bool:
	return (state.size() == 5 and state[0] is Vector3 and state[1] is float and state[2] is float
		and state[3] is float and state[4] is int and (state[0] as Vector3).is_finite() and is_finite(state[1])
		and is_finite(state[2]) and is_finite(state[3]))


const WATCHING := "You're watching a raid: go back to the hideout first."
## Reserved `_rejected` reasons the client turns into text (it knows if it's the web page or a desktop game).
const REASON_UPDATE := "update"   # the client is older than the server
const REASON_SERVER_UPDATING := "server_updating"   # the client is newer: the server is still being updated


## Why a player can't come online ("" = they can). `client_net` is what _hello sent: the client's net version as text
## (an old game sends its game version, like "0.35.1", which isn't a whole number: it counts as older).
func join_problem(client_net: String) -> String:
	if not client_net.is_valid_int() or int(client_net) < net_version():
		return REASON_UPDATE
	if int(client_net) > net_version():
		return REASON_SERVER_UPDATING
	if matchmaker.players.size() >= max_online + (MOVE_ROOM if ring != null else 0):
		return "The server is full right now. PvE still works, and you can try PvP again in a few minutes."
	return ""


## The text for a `_rejected` reason (reserved reasons become the wording that suits this platform).
static func reason_text(reason: String) -> String:
	match reason:
		REASON_UPDATE:
			if OS.has_feature("web"):
				return "An update is out. Reload the page to get it."
			return "An update is out. Close the game and let it update."
		REASON_SERVER_UPDATING:
			return "The server is updating. Try again in a few minutes."
	return reason


@rpc("any_peer", "call_remote", "reliable")
func _hello(client_net: String, player_name: String, look := "") -> void:
	var peer := multiplayer.get_remote_sender_id()
	if mode != Mode.SERVER or _kicked.has(peer) or matchmaker.players.has(peer) or not guard.allow(peer, "lobby", _now()):
		return
	var reason := join_problem(client_net)
	if reason != "":
		_log("peer %d turned away: %s" % [peer, reason])
		_rejected.rpc_id(peer, reason)
		return
	matchmaker.add_player(peer, player_name)
	_set_look(peer, look)   # (only real parts get through; the character's tag, 0.37.0)
	_log("%s (peer %d) is online (%d players)" % [matchmaker.players[peer]["name"], peer, matchmaker.players.size()])
	_welcome.rpc_id(peer, accounts != null)
	_flush()


@rpc("any_peer", "call_remote", "reliable")
func _join_party(code: String) -> void:
	_server_call(func(peer: int) -> String:
		if watch.has(peer):
			return WATCHING
		if ring != null and ring.find_party(peer, code):
			return ""   # (it's on another server, and they're on the way there)
		return matchmaker.join_party(peer, code))


@rpc("any_peer", "call_remote", "reliable")
func _leave_party() -> void:
	_server_call(func(peer: int) -> String:
		matchmaker.leave_party(peer)
		return "")


@rpc("any_peer", "call_remote", "reliable")
func _set_queued(on: bool) -> void:
	_server_call(func(peer: int) -> String:
		var problem := _party_not_back(peer) if on else ""
		if on and watch.has(peer):
			problem = WATCHING
		if problem == "":
			problem = matchmaker.set_queued(peer, on)
		if problem == "" and on and ring != null:
			ring.place(peer)
		return problem)


## Why `peer`'s party can't raid yet ("" = it can): someone is still on the end screen of a raid the server has closed.
func _party_not_back(peer: int) -> String:
	for member: int in matchmaker.party_of(peer).get("members", []):
		if _not_back.has(member):
			return "Wait until everyone in your party is back from their raid."
	return ""


@rpc("any_peer", "call_remote", "reliable")
func _set_map(map: int) -> void:
	_server_call(func(peer: int) -> String: return matchmaker.set_map(peer, map))


@rpc("any_peer", "call_remote", "reliable")
func _start_now() -> void:
	_server_call(func(peer: int) -> String:
		if watch.has(peer):
			return WATCHING
		# PvP is played against other players: no raids alone (owner, 2026-11-06).
		if accounts != null and accounts.signed_in(peer):
			return "PvP raids start from the queue, with other players."
		var problem := _party_not_back(peer)
		if problem != "":
			return problem
		if ring != null and ring.start_elsewhere(peer):
			return ""
		var why := []
		var id := matchmaker.start_now(peer, why)
		if id != 0:
			_send_raid_start(id)
		return "" if why.is_empty() else why[0])


@rpc("any_peer", "call_remote", "reliable")
func _leave_raid() -> void:
	_server_call(func(peer: int) -> String:
		if accounts != null:
			accounts.raid_over(peer, "left")
		_player_states.erase(peer)
		_carried.erase(peer)
		_fitted.erase(peer)
		_worn.erase(peer)
		_in_extract.erase(peer)
		_health.erase(peer)
		guard.reset_moves(peer)
		_reviving.erase(peer)
		_forget_raid(peer)
		_not_back.erase(peer)
		matchmaker.leave_raid(peer)
		return "")


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(state: Array, seen := 0.0) -> void:
	var peer := _sender("state")
	if peer == 0 or matchmaker.players[peer]["raid"] == 0:
		return
	if is_finite(seen):
		_seen[peer] = seen
	if not is_valid_state(state):
		_caught(peer, "bad_data", "state")
		return
	var old_flags: int = _player_states[peer][4] if _player_states.has(peer) else 0
	var was_dead := old_flags & Hitbox.FLAG_DEAD != 0
	var world: RaidWorld = _worlds.get(matchmaker.players[peer]["raid"])
	state = _checked_state(peer, state, old_flags, world)
	if _absent.has(peer):
		_back_in(peer, world)
	elif not _player_states.has(peer):
		_catch_up(peer, world)
	if _died_loading.has(peer):   # (0.40.63: shot while they were loading back in)
		_died_loading.erase(peer)
		_forced_dead.rpc_id(peer)
	_player_states[peer] = state
	_note_stall(peer)
	_state_times[peer] = _now()
	if not state[4] & Hitbox.FLAG_DEAD:
		_player_kills.erase(peer)
	if accounts != null:
		if state[4] & Hitbox.FLAG_DEAD and not was_dead:
			accounts.raid_over(peer, "killed")
		elif state[4] & Hitbox.FLAG_EXTRACTED and not old_flags & Hitbox.FLAG_EXTRACTED:
			accounts.extracted(peer, String(_in_extract.get(peer, [""])[0]),
				int(matchmaker.raids.get(matchmaker.players[peer]["raid"], {}).get("map", -1)))
	if world != null:
		world.update_proxy(peer, state)
	if state[4] & Hitbox.FLAG_DEAD and not was_dead:
		# (downed first: they bleed out for up to 30 s)
		_player_died(peer, 40.0 if old_flags & Hitbox.FLAG_DOWNED else 10.0)


## Server: `peer` just died in their raid: credit whoever hit them within `window` seconds, and tell the kill feed. An
## AI PMC that got them (0.36.2) is named as a player is, any other AI by its kind (0.40.51); a fall or leaving names nobody.
func _player_died(peer: int, window: float) -> void:
	var raid: int = matchmaker.players[peer]["raid"]
	var world: RaidWorld = _worlds.get(raid)
	var killer := 0
	if _last_attacker.has(peer) and _now() - float(_last_attacker[peer][1]) < window:
		_player_kills[peer] = true
		killer = _last_attacker[peer][0]
		if matchmaker.players.has(killer) and int(matchmaker.players[killer]["raid"]) == raid:   # (not in their next raid)
			if _peer_open(killer):
				_kill_confirmed.rpc_id(killer, "player")
			if accounts != null:
				accounts.raid_kill(killer, "player", "")   # (0.36.2: counted the same as a bot kill)
	_last_attacker.erase(peer)
	_tell_kill_feed(raid, killer, peer, world.bot_killer(peer, window) if killer == 0 and world != null else "")


## Server: a state that passed the anti-cheat checks. Dead and extracted stay that way (until the next raid);
## a move the player couldn't have made isn't taken: they stay where the server has them and their game is told to
## put them back (NetGuard.check_move).
func _checked_state(peer: int, state: Array, old_flags: int, world: RaidWorld) -> Array:
	state = state.duplicate()
	# (as far as a head and a lean really go: the hitboxes follow them)
	state[2] = clampf(state[2], -PI / 2.0, PI / 2.0)
	state[3] = clampf(state[3], -1.0, 1.0)
	if state[4] & Hitbox.FLAG_EXTRACTED and not old_flags & Hitbox.FLAG_EXTRACTED and not _extract_ok(peer, world):
		state[4] = int(state[4]) & ~Hitbox.FLAG_EXTRACTED
	state[4] = int(state[4]) | (old_flags & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED))
	if not state[4] & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED):
		_check_health(peer, state, old_flags)
	if state[4] & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED):
		var kept: Variant = guard.position_of(peer)
		if kept != null:
			state[0] = kept
		return state
	var problem := guard.check_move(peer, state[0], _now(), world.blocked if world != null else Callable())
	if problem == "":
		_track_extract(peer, state[0], world)
		return state
	var kept_pos: Vector3 = guard.position_of(peer)
	if problem != "fixing":
		_caught(peer, problem, "%.1f m" % kept_pos.distance_to(state[0]))
	state[0] = kept_pos
	if _now() - float(_fix_sent.get(peer, -1.0)) > 0.3 and _peer_open(peer):
		_fix_sent[peer] = _now()
		_put_back.rpc_id(peer, kept_pos)
	return state


## Server: notes which extract a player is standing in (and since when), from their checked position.
func _track_extract(peer: int, pos: Vector3, world: RaidWorld) -> void:
	var zone: Array = world.extract_at(pos) if world != null else []
	if zone.is_empty():
		_in_extract.erase(peer)
	elif not _in_extract.has(peer) or _in_extract[peer][0] != zone[0]:
		_in_extract[peer] = [zone[0], _now(), zone[1]]


## Server: a player says they extracted. True if the server had them standing in an extract for about its
## extract time (a second and a half of slack for lag); else the claim isn't taken (they're still in the raid,
## where the others can see and shoot them) and it's a strike.
func _extract_ok(peer: int, world: RaidWorld) -> bool:
	var kept: Variant = guard.position_of(peer)
	var zone: Array = _in_extract.get(peer, [])
	var ok: bool = (world != null and kept != null and not zone.is_empty() and not world.extract_at(kept).is_empty()
		and _now() - float(zone[1]) >= float(zone[2]) - 1.5)
	if not ok:
		_caught(peer, "extract", "not in an extract long enough")
	return ok


## Server: a player whose game stays up after the server's count of their health hit 0 (GOD_GRACE ago) is dead
## here (sets FLAG_DEAD in `state`: their shots and loot stop counting, everyone sees them dead) and is told so.
## Going down (downed) counts as down: their health is 0 from there until a revive.
func _check_health(peer: int, state: Array, old_flags: int) -> void:
	var hp: Array = _health.get_or_add(peer, [float(MAX_HEALTH), -1.0])
	if state[4] & Hitbox.FLAG_DOWNED:
		if not old_flags & Hitbox.FLAG_DOWNED:
			hp[0] = minf(hp[0], 0.0)
		hp[1] = -1.0
	elif hp[0] > 0.0:
		hp[1] = -1.0
	elif hp[1] < 0.0:
		hp[1] = _now()
	elif _now() - hp[1] > GOD_GRACE:
		_caught(peer, "god", "%.0f health" % hp[0])
		state[4] = int(state[4]) | Hitbox.FLAG_DEAD
		if _peer_open(peer):
			_forced_dead.rpc_id(peer)


## Server: another player's hit on `victim` (before armor) comes off the server's count of their health, through the
## best armor (or on the head, helmet) they carry at full strength.
## Returns what that comes to, for the shooter's damage number if the victim's game doesn't say (`_late_numbers`).
func _hurt(victim: int, amount: int, head: bool, head_part := -1) -> int:
	if head and head_part >= 0 and head_part < amount:   # (a blast on head and body: each through its own gear)
		return (_hurt(victim, head_part, true) if head_part > 0 else 0) + _hurt(victim, amount - head_part, false)
	var best := 0.0
	for id: String in _carried.get(victim, {}):
		if int(_carried[victim][id]) > 0 and ItemDB.kind(id) == ("helmet" if head else "armor"):
			best = maxf(best, float(ItemDB.item(id).get("reduction", 0.0)))
	var hp: Array = _health.get_or_add(victim, [float(MAX_HEALTH), -1.0])
	hp[0] -= roundi(amount * (1.0 - best))
	if _absent.has(victim):
		_absent[victim]["hp"] -= maxf(roundf(amount * (1.0 - best)), 1.0)
	return maxi(roundi(amount * (1.0 - best)), 1)


## Server: the player who sent the request being handled, if it's within its rate limit (NetGuard.RATES);
## 0 = drop it (offline, not a known player, being kicked, or over the limit).
func _sender(kind: String) -> int:
	var peer := multiplayer.get_remote_sender_id()
	if mode != Mode.SERVER or not matchmaker.players.has(peer) or _kicked.has(peer) or (ring != null and ring.leaving.has(peer)):
		return 0
	if not guard.allow(peer, kind, _now()):
		_caught(peer, "flood", kind)
		return 0
	return peer


## Server: `peer` was caught cheating (a NetGuard.STRIKES kind): logged, and kicked once it adds up.
func _caught(peer: int, kind: String, detail: String) -> void:
	if guard.strike(peer, kind, detail, _now()) and kick_cheaters:
		if guard.is_clear_cheat(peer):
			kick(peer, "You were removed from the server for cheating. " + NetGuard.APPEAL_TEXT)
		else:
			kick(peer, NetGuard.LAG_KICK_TEXT, false)


## Server: tells a player why, then disconnects them (a moment later, so the message gets there first).
## `counts_toward_ban`: false for a lag-type kick (NetGuard.LAG_KINDS), which never adds to the auto-ban count.
func kick(peer: int, reason: String, counts_toward_ban := true) -> void:
	if _kicked.has(peer):
		return
	_kicked[peer] = true
	var who: String = matchmaker.players[peer]["name"] if matchmaker.players.has(peer) else "?"
	_log("KICKED %s (peer %d): %s" % [who, peer, reason])
	if accounts != null:
		accounts.kicked(peer, reason, counts_toward_ban)
	if _peer_open(peer):
		_rejected.rpc_id(peer, reason)
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		var ws := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
		if ws != null and matchmaker.players.has(peer):
			ws.disconnect_peer(peer))


## A player fired: the server decides what it hit (the map blocks shots; players are checked where they were on
## the shooter's screen at `view_time`). Damage comes from the weapon's stats, never from the shooter.
## The noise (how far AI hear it) and whether it counts as suppressed come from the parts fitted on the gun they told
## us about (`_fitted`, `_gun_parts`), exactly like solo's Gun (0.40.x: was a client flag plus any Heavy Suppressor
## they carried, and a Muzzle Brake's louder shot didn't count). `dirs`: one per bullet, or one per
## pellet for a shotgun (0.15.4; at most its "pellets"); pellets that hit the same target add up into one hit.
@rpc("any_peer", "call_remote", "reliable")
func _shot(from: Vector3, dirs: PackedVector3Array, weapon: String, view_time: float) -> void:
	var peer := _sender("shot")
	if peer == 0 or not _player_states.has(peer):
		return
	var world: RaidWorld = _worlds.get(matchmaker.players[peer]["raid"])
	var me: Array = _player_states[peer]
	var stats := ItemDB.item(weapon)
	if not from.is_finite() or not is_finite(view_time) or not Array(dirs).all(func(d: Vector3) -> bool: return d.is_finite()):
		_caught(peer, "bad_data", "shot")
		return
	if (world == null or me[4] & OUT_OF_FIGHT or stats.get("kind") != "weapon"
			or from.distance_to(me[0] + Vector3(0, 1.4, 0)) > 2.5 or dirs.is_empty() or dirs.size() > int(stats.get("pellets", 1))
			or not world.can_shoot_from(me, from) or not _spend_shot(peer, float(stats.get("rpm", 600)))):
		return
	# Only a gun they carry, and only with rounds they have (0.25.1).
	var carried: Dictionary = _carried.get(peer, {})
	if int(carried.get(weapon, 0)) < 1:
		_caught(peer, "item", "fired a %s they don't carry" % weapon)
		return
	if not NetGuard.use_item(carried, String(stats.get("ammo", ""))):
		_caught(peer, "item", "fired a %s with no rounds" % weapon)
		return
	_last_shot[peer] = _now()
	var targets := {}   # target key -> [hit, damage, the head's part of the damage]
	var noise_end := from
	for dir in dirs:
		if dir.length_squared() < 0.5:
			continue
		var hit := world.trace_shot(peer, from, dir, ItemDB.SHOT_RANGE, view_time, _now())
		noise_end = hit["end"]
		if not (hit.has("peer") or hit.has("enemy")):
			continue
		var key: Variant = hit["peer"] if hit.has("peer") else hit["enemy"].get_instance_id()
		var amount := float(stats["damage"]) * ItemDB.falloff_mult(stats.get("falloff", []), from.distance_to(hit["end"]))
		amount *= float(stats.get("head", 2.0)) if hit["headshot"] else 1.0
		if not targets.has(key):
			targets[key] = [hit, 0.0, 0.0]
		targets[key][1] += amount
		targets[key][2] += amount if hit["headshot"] else 0.0
		targets[key][0]["headshot"] = targets[key][0]["headshot"] or hit["headshot"]
	var gun := fitted_gun(peer, weapon)
	var noise := float(ItemDB.weapon_stats(gun).get("noise", 25.0))
	var quiet := ItemDB.has_suppressor(gun)
	world.shot_noise(from, noise_end, noise, me[0])
	# Everyone else in the raid hears it (0.15.28, owner: other players' shots were silent).
	for other in _raid_ears(matchmaker.players[peer]["raid"]):
		if other != peer and _peer_open(other):
			_player_fired.rpc_id(other, peer, from, noise_end, weapon, quiet)
	for key: Variant in targets:
		_damage(peer, targets[key][0], roundi(targets[key][1]), me[0], weapon, quiet, roundi(targets[key][2]))


## Server: weapon `weapon` as `peer` holds it: with the parts they last told us are fitted on it that they carry (none
## if they told us about another gun).
func fitted_gun(peer: int, weapon: String) -> ItemStack:
	var gun := ItemStack.new(weapon)
	var fitted: Array = _fitted.get(peer, [])
	var carried: Dictionary = _carried.get(peer, {})
	if fitted.size() == 2 and fitted[0] == weapon:
		for slot: String in fitted[1]:
			if int(carried.get(fitted[1][slot], 0)) >= 1:
				gun.attachments[slot] = fitted[1][slot]
	return gun


## A player's held gun and the parts fitted on it (sent when either changes, `send_gun_parts`). Only parts that fit
## that gun in that slot are kept (and a shot only counts the ones they carry, `fitted_gun`); the rest of the raid is
## told, to show them.
@rpc("any_peer", "call_remote", "reliable")
func _gun_parts(weapon: String, parts: Dictionary) -> void:
	var peer := _sender("parts")
	if peer == 0 or matchmaker.players[peer]["raid"] == 0:
		return
	if parts.size() > 5 or (weapon != "" and String(ItemDB.ITEMS.get(weapon, {}).get("kind", "")) != "weapon"):
		_caught(peer, "bad_data", "gun parts")
		return
	var clean := {}
	if weapon != "":
		var slots := ItemDB.attachment_slots(weapon)
		for slot: Variant in parts:
			var part: Variant = parts[slot]
			if not (slot is String and part is String) or not slots.has(slot):
				continue
			var data: Dictionary = ItemDB.ITEMS.get(part, {})
			if data.get("kind") == "attachment" and (data.get("slots", []) as Array).has(slot) \
					and (data.get("fits", [weapon]) as Array).has(weapon):   # (no "fits": it fits every gun, ItemDB)
				clean[slot] = part
	_fitted[peer] = [weapon, clean]
	for other in _raid_ears(matchmaker.players[peer]["raid"]):
		if other != peer and _peer_open(other):
			_player_parts.rpc_id(other, peer, weapon, clean)


## Client: another player's held gun and its parts (`_gun_parts`): kept for their body to show.
@rpc("authority", "call_remote", "reliable")
func _player_parts(peer: int, weapon: String, parts: Dictionary) -> void:
	if in_raid:
		remote_parts[peer] = [weapon, parts]


## What a player has on: [armor, helmet, backpack] item ids (0.40.73, sent when it changes, `send_gear`). Only real gear in its
## own slot goes on to the rest of the raid, to show on their body. Looks only: what a hit does never comes from this.
@rpc("any_peer", "call_remote", "reliable")
func _gear(worn: Array) -> void:
	var peer := _sender("gear")
	if peer == 0 or matchmaker.players[peer]["raid"] == 0:
		return
	if worn.size() != 3 or not worn.all(func(id: Variant) -> bool: return id is String):
		_caught(peer, "bad_data", "gear")
		return
	var clean := ["", "", ""]
	for i in 3:
		var id: String = worn[i]
		if ItemDB.ITEMS.has(id) and ItemDB.kind(id) == ["armor", "helmet", "backpack"][i]:
			clean[i] = id
	_worn[peer] = clean
	for other in _raid_ears(matchmaker.players[peer]["raid"]):
		if other != peer and _peer_open(other):
			_player_gear.rpc_id(other, peer, clean)


## Client: what another player has on (`_gear`): kept for their body to wear.
@rpc("authority", "call_remote", "reliable")
func _player_gear(peer: int, worn: Array) -> void:
	if in_raid and worn.size() == 3:
		remote_gear[peer] = worn


## Tells everyone in raid `raid_id` that `victim` died, and who killed them (0 = nobody got the credit).
## An AI PMC (0.36.2) is named instead: `bot_killer` killed them, or the victim was the bot `bot_victim` (victim 0).
func _tell_kill_feed(raid_id: int, killer: int, victim: int, bot_killer := "", bot_victim := "") -> void:
	var raid: Dictionary = matchmaker.raids.get(raid_id, {})
	for peer in _raid_ears(raid_id):
		var killer_name: String = _name_for(raid, peer, killer) if matchmaker.players.has(killer) else bot_killer
		var victim_name: String = bot_victim if bot_victim != "" else (_name_for(raid, peer, victim) if matchmaker.players.has(victim) else "PMC")
		_kill_feed_line.rpc_id(peer, killer_name, victim_name, peer == killer, peer == victim)


## What `viewer` sees `peer` called in their raid: the real name for themselves and their team, the raid's call sign for
## anyone else (names are written by players: showing them to strangers would need reports and blocks, docs/STORE_RULES.md).
func _name_for(raid: Dictionary, viewer: int, peer: int) -> String:
	var teams: Dictionary = raid.get("teams", {})
	if peer == viewer or watch.has(viewer) or (teams.has(peer) and teams.get(viewer) == teams[peer]):
		return matchmaker.players[peer]["name"]
	return String((raid.get("signs", {}) as Dictionary).get(peer, "PMC"))


## Everyone's name in `raid` as `viewer` sees them: peer -> name.
func _names_for(raid: Dictionary, viewer: int) -> Dictionary:
	var out := {}
	for peer in raid["players"]:
		out[peer] = _name_for(raid, viewer, peer)
	return out


## True if another player killed `peer` (the body can be sent before or after the state that says they died).
func _killed_by_player(peer: int) -> bool:
	if _player_kills.has(peer):
		_player_kills.erase(peer)
		return true
	if _last_attacker.has(peer):
		var attacker: Array = _last_attacker[peer]
		return _now() - attacker[1] < 40.0
	return false


## Fire-rate check: a gun's rate (a bit over, for timing) refills up to a few shots of slack, one used per shot.
## When nothing came from them for a while (STALL), what they fired meanwhile comes in all at once: up to STALL_MOST seconds of it
## counts (0.43.7: only four shots did; the rest hit on the shooter's screen and did nothing).
func _spend_shot(peer: int, rpm: float) -> bool:
	_note_stall(peer)
	var stall: Array = _stalls.get(peer, [0.0, -INF])
	var most := 4.0 + (float(stall[0]) * rpm / 60.0 if _now() - float(stall[1]) < STALL_FRESH else 0.0)
	var budget: Array = _shot_budget.get(peer, [4.0, _now()])
	var left: float = minf(budget[0] + (_now() - budget[1]) * rpm / 60.0 * 1.25, most)
	if left < 1.0:
		_shot_budget[peer] = [left, _now()]
		return false
	_shot_budget[peer] = [left - 1.0, _now()]
	return true


## Server: notes how long nothing had come from `peer` (their game sends its state 20 times a second), if that was long.
func _note_stall(peer: int) -> void:
	var gap := _now() - float(_state_times.get(peer, _now()))
	if gap > STALL:
		_stalls[peer] = [minf(gap, STALL_MOST), _now()]


## Melee: the server checks what the knife reached (the same small fan of rays as on the player's screen).
## 45 damage; from behind it always kills (armor or not). Like a shot, it's checked at the moment they were seeing.
@rpc("any_peer", "call_remote", "reliable")
func _knife(from: Vector3, dir: Vector3, view_time: float) -> void:
	var peer := _sender("knife")
	if peer == 0 or not _player_states.has(peer):
		return
	var world: RaidWorld = _worlds.get(matchmaker.players[peer]["raid"])
	var me: Array = _player_states[peer]
	if (world == null or me[4] & OUT_OF_FIGHT or not from.is_finite() or not dir.is_finite() or not is_finite(view_time)
			or from.distance_to(me[0] + Vector3(0, 1.4, 0)) > 2.5 or _now() - _last_shot.get(peer, -1.0) < 0.3):
		return
	_last_shot[peer] = _now()
	world.shot_noise(from, from, 4.0, me[0], false)
	for angle in [0.0, 0.25, -0.25]:
		var hit := world.trace_shot(peer, from, dir.normalized().rotated(Vector3.UP, angle), 2.2, view_time, _now())
		if not (hit.has("peer") or hit.has("enemy")):
			continue
		var facing := Vector3.ZERO
		var victim_pos := Vector3.ZERO
		if hit.has("peer"):
			var state: Array = _player_states.get(hit["peer"], [])
			if not state.is_empty():
				facing = Vector3(-sin(state[1]), 0, -cos(state[1]))
				victim_pos = state[0]
		else:
			facing = -(hit["enemy"] as Node3D).global_basis.z
			victim_pos = (hit["enemy"] as Node3D).global_position
		var to_attacker: Vector3 = me[0] - victim_pos
		to_attacker.y = 0.0
		facing.y = 0.0
		var backstab := facing.normalized().dot(to_attacker.normalized()) < -0.3
		var amount := 45
		if backstab:
			amount = 100   # (a set amount, 0.25.22, owner: as Knife.backstab_damage; armor applies as with any hit)
		hit["headshot"] = backstab
		_damage(peer, hit, amount, me[0])
		return


@rpc("any_peer", "call_remote", "reliable")
func _open_container(id: String) -> void:
	var peer := _sender("loot")
	var world := _world_of(peer)
	if world == null or not _up(peer):
		return
	var box := world.container(id)
	var data: Variant = world.open_container(peer, id) if box != null and _near(peer, box) else null
	if data == null:
		_container_busy.rpc_id(peer, id)
	else:
		_container_contents.rpc_id(peer, id, data)
		if accounts != null:
			accounts.raid_marks(peer, Quests.marks_of(world.container(id)))   # (visit quests, 0.31.15)


@rpc("any_peer", "call_remote", "reliable")
func _container_update(id: String, data: Array) -> void:
	var peer := _sender("loot")
	var world := _world_of(peer)
	var box := world.container(id) if world != null and _up(peer) else null
	if box == null or world.locks.get(id) != peer or _settled.has(peer):
		return
	# What they took is theirs now; what they put in has to be something they carry (0.25.1).
	var old_data := box.net_data()
	var before := NetGuard.count_container(old_data)
	world.update_container(peer, id, data)
	var after := NetGuard.count_container(box.net_data()) if is_instance_valid(box) and not box.is_queued_for_deletion() else {}
	var made_up := NetGuard.move_items(_carried.get_or_add(peer, {}), before, after)
	if made_up != "":
		box.load_net_data(old_data)
		_container_contents.rpc_id(peer, id, old_data)
		_caught(peer, "item", "put %s they don't carry in %s" % [made_up, id])


@rpc("any_peer", "call_remote", "reliable")
func _close_container() -> void:
	var peer := _sender("loot")
	var world := _world_of(peer)
	if world != null:
		world.close_containers(peer)


## A player unlocked a key door (their game checked and used up the key): open it here and for everyone else.
@rpc("any_peer", "call_remote", "reliable")
func _open_door(id: String) -> void:
	var peer := _sender("world")
	var world := _world_of(peer)
	if world == null or not _up(peer):
		return
	var key := world.door_key(id)
	if key != "" and int(_carried.get(peer, {}).get(key, 0)) < 1:
		_caught(peer, "item", "opened %s without its key" % id)
		return
	world.open_door(id)


## A player broke a window pane (0.18.8): break it here, and for everyone else in the raid.
@rpc("any_peer", "call_remote", "reliable")
func _break_window(pane: int) -> void:
	var peer := _sender("world")
	var world := _world_of(peer)
	if world != null and _up(peer):
		world.break_window(pane)


## A player opened or shut a door (0.17): swing it here, and for everyone else in the raid.
@rpc("any_peer", "call_remote", "reliable")
func _use_door(id: String, state: int) -> void:
	var peer := _sender("world")
	var world := _world_of(peer)
	if world != null and _up(peer):
		world.set_door(id, state)


## A player threw a map switch (0.33.8): the server checks they're standing at it, then it's on for the whole raid.
@rpc("any_peer", "call_remote", "reliable")
func _use_switch(id: String) -> void:
	var peer := _sender("world")
	var world := _world_of(peer)
	var at: Variant = guard.position_of(peer)
	if world != null and at != null and _up(peer):
		world.throw_switch(id, at)


@rpc("authority", "call_remote", "reliable")
func _switch_on(id: String) -> void:
	if in_online_raid():
		switch_thrown.emit(id)


func use_switch(id: String) -> void:
	if in_online_raid():
		_use_switch.rpc_id(1, id)


## A player threw a grenade: the server's copy flies and does the damage; everyone else in the raid sees it.
@rpc("any_peer", "call_remote", "reliable")
func _grenade(from: Vector3, vel: Vector3) -> void:
	var peer := _sender("grenade")
	var world := _world_of(peer)
	if world == null or not _player_states.has(peer) or not from.is_finite() or not vel.is_finite() or vel.length() > 30.0:
		return
	var me: Array = _player_states[peer]
	if me[4] & OUT_OF_FIGHT:
		return
	if (me[0] as Vector3).distance_to(from) > 4.0:
		return   # (not from where they are)
	if not NetGuard.use_item(_carried.get(peer, {}), "grenade"):
		_caught(peer, "item", "threw a grenade they don't have")
		return
	world.throw_grenade(from, vel, func(target: String, ai: Node) -> void:
		if not matchmaker.players.has(peer) or _world_of(peer) != world:
			return   # (they left before it went off)
		_ai_killed(peer, world, ai)
		target = _kill_target(world, ai, target)
		if _peer_open(peer):
			# (their game is told it was the grenade first, or it would count the kill for the gun in their hand)
			_enemy_event.rpc_id(peer, ai.get_instance_id(), GRENADE_KILL, (ai as Node3D).global_position)
			_kill_confirmed.rpc_id(peer, target)
		if accounts != null:
			accounts.raid_kill(peer, target, "grenade", ["grenade"] + _trophy_tags(world, ai)),
		func(victim: int, ai: Node) -> void:
			# (what it hurt: whoever it leaves dying is the thrower's kill, as with a shot)
			if not matchmaker.players.has(peer) or _world_of(peer) != world:
				return
			if ai != null:
				world.note_player_hit(ai, peer)
			elif victim != peer:
				_last_attacker[victim] = [peer, _now()])
	for other in _raid_ears(matchmaker.players[peer]["raid"]):
		if other != peer:
			_grenade_seen.rpc_id(other, from, vel)


## A player dropped items, or died (their body holds what they carried): a bag where they are.
@rpc("any_peer", "call_remote", "reliable")
func _drop_items(data: Array, is_body: bool, pack: Array) -> void:
	var peer := _sender("drop")
	var world := _world_of(peer)
	if world == null or not _player_states.has(peer) or data.size() + pack.size() > 200:
		return
	var me: Array = _player_states[peer]
	if me[4] & Hitbox.FLAG_EXTRACTED or (me[4] & Hitbox.FLAG_DEAD and not is_body):
		return   # (out, or dead: nothing more to drop but the body)
	if _settled.has(peer):
		# (0.42.4) Killed: their game says what they keep, then what's on the body. Once, and never the same things twice.
		if not is_body or not _body_due.has(peer):
			return
		var carried: Dictionary = _carried.get_or_add(peer, {})
		for id: String in _body_due[peer]:
			carried[id] = maxi(int(carried.get(id, 0)) - int(_body_due[peer][id]), 0)
		_body_due.erase(peer)
	_drop_from(peer, world, data, is_body, pack)


## Server: a bag where `peer` is, with what they really carry of `data` (and, a body's, of its backpack `pack`).
func _drop_from(peer: int, world: RaidWorld, data: Array, is_body: bool, pack: Array) -> void:
	var me: Array = _player_states[peer]
	# Only what they carry (0.25.1): anything else is left out.
	var taken := NetGuard.take_entries(_carried.get_or_add(peer, {}), data)
	data = taken[0]
	# (a body: what was in its backpack stays in it, 0.38.9)
	var pack_taken := NetGuard.take_entries(_carried.get_or_add(peer, {}), pack if is_body else [])
	pack = pack_taken[0]
	if taken[1] + pack_taken[1] > 0:
		_caught(peer, "item", "dropped %d things they don't carry" % (taken[1] + pack_taken[1]))
	# (dying: what's on the body isn't in the secure pocket their account keeps, NetAccounts.final_kit)
	var record: Dictionary = accounts.by_peer.get(peer, {}) if accounts != null else {}
	if record.get("carried") is Dictionary:
		record["carried"] = _carried[peer].duplicate()
	if not is_body:
		world.drop_items(me[0], Vector3(-sin(me[1]), 0, -cos(me[1])), data)
		return
	var title: String = "%s's Body" % matchmaker.players[peer]["name"]
	if _killed_by_player(peer) and not _tagged.has(peer):
		_tagged[peer] = true
		# Killed by another player (0.15.28, owner): "Name's Dog Tag" on the body, in its own slot.
		var tag := ItemStack.new("player_tag")
		tag.label = String(matchmaker.players[peer]["name"]).left(ItemStack.LABEL_MAX)
		tag.found = true
		data.append(GridInventory.stack_data(tag))
	world.drop_body(me[0], title, data, pack)


## A player took (some of) a dropped item, or put more on it: `before` and `after` are its stack as they saw it and as it
## should be now ([] = all taken). Refused if it isn't as they saw it: someone else was quicker.
@rpc("any_peer", "call_remote", "reliable")
func _change_ground(id: String, before: Array, after: Array) -> void:
	var peer := _sender("loot")
	var world := _world_of(peer)
	if world == null:
		return
	var item := world.item_on_ground(id)
	var why := "late"
	if item != null and _up(peer) and _near(peer, item) and not _settled.has(peer):
		why = world.change_ground(peer, item, before, after, _carried.get_or_add(peer, {}))
	if why == "":
		return
	if item != null:
		_ground_item.rpc_id(peer, id, item.global_position, item.rotation.y, item.synced)
	_ground_no.rpc_id(peer, id, before, after)
	if why != "late":
		_caught(peer, "item", "put %s they don't carry on %s" % [why, id])


## A player's kit as their raid starts (every stack they carry, GridInventory.stack_data): what the server counts as
## theirs (0.25.1). Once per raid. Still taken on trust: the stash lives in their browser until the Stash update.
@rpc("any_peer", "call_remote", "reliable")
func _kit(data: Array) -> void:
	var peer := _sender("kit")
	if peer == 0 or matchmaker.players[peer]["raid"] == 0:
		return
	if accounts != null and accounts.signed_in(peer):
		return   # (PvP: the server issued their kit as the raid started, plan §7.3)
	if _carried.has(peer) or data.size() > 300:
		_caught(peer, "bad_data", "kit")
		return
	_carried[peer] = NetGuard.count_stacks(data, {})


## A player finished using a heal item (0.25.2): it comes off what they carry and its health goes on the server's
## count (a heal they don't carry is refused).
@rpc("any_peer", "call_remote", "reliable")
func _healed(item: String) -> void:
	var peer := _sender("use")
	if peer == 0 or not _player_states.has(peer):
		return
	if not ItemDB.ITEMS.has(item) or ItemDB.kind(item) != "heal" or not NetGuard.use_item(_carried.get(peer, {}), item):
		_caught(peer, "item", "healed with %s they don't carry" % item)
		return
	var hp: Array = _health.get_or_add(peer, [float(MAX_HEALTH), -1.0])
	hp[0] = minf(hp[0] + float(ItemDB.item(item)["heal"]), float(MAX_HEALTH))


## A player started a reload or a heal (0.39.21): the AI PMCs close by hear it (`QUIET_NOISES`, from where the server
## has them, never where they say).
@rpc("any_peer", "call_remote", "reliable")
func _made_noise(kind: int) -> void:
	var peer := _sender("use")
	if peer == 0 or not _player_states.has(peer) or kind not in [NOISE_RELOAD, NOISE_HEAL] or not _up(peer):
		return
	var world := _world_of(peer)
	if world == null or _now() - float(_last_noise.get(peer, -1.0)) < 0.5:
		return
	_last_noise[peer] = _now()
	world.quiet_noise(_player_states[peer][0], QUIET_NOISES[kind])


## A player started (on) or stopped holding F on a downed teammate: tell the downed one (their screen shows it).
@rpc("any_peer", "call_remote", "reliable")
func _set_reviving(target: int, on: bool) -> void:
	var peer := _sender("revive")
	if peer == 0:
		return
	var started := on and can_revive(peer, target)
	if started:
		_reviving[peer] = [target, _now()]
	elif _reviving.has(peer) and _reviving[peer][0] == target:
		_reviving.erase(peer)
	else:
		return
	if _peer_open(target):
		_revive_state.rpc_id(target, started)


## A player held F long enough on a downed teammate: stand them back up (if it all checks out).
@rpc("any_peer", "call_remote", "reliable")
func _revive(target: int) -> void:
	var peer := _sender("revive")
	if peer == 0 or not _reviving.has(peer):
		return
	var started: Array = _reviving[peer]
	_reviving.erase(peer)
	if started[0] != target or _now() - started[1] < revive_min_hold or not can_revive(peer, target):
		if _peer_open(target):
			_revive_state.rpc_id(target, false)
		return
	_log("%s revived %s" % [matchmaker.players[peer]["name"], matchmaker.players[target]["name"]])
	_health[target] = [float(REVIVE_HEALTH), -1.0]
	if _peer_open(target):
		_revived.rpc_id(target)


## `peer` may revive `target`: same raid and squad, `peer` up and in the raid, `target` downed, and close.
func can_revive(peer: int, target: int) -> bool:
	if peer == target or not matchmaker.players.has(peer) or not matchmaker.players.has(target):
		return false
	var raid_id: int = matchmaker.players[peer]["raid"]
	if raid_id == 0 or matchmaker.players[target]["raid"] != raid_id or not matchmaker.raids.has(raid_id):
		return false
	var teams: Dictionary = matchmaker.raids[raid_id]["teams"]
	if teams.get(peer) != teams.get(target) or not _player_states.has(peer) or not _player_states.has(target):
		return false
	var me: Array = _player_states[peer]
	var them: Array = _player_states[target]
	return (me[4] & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED | Hitbox.FLAG_DOWNED) == 0
		and them[4] & Hitbox.FLAG_DOWNED != 0 and them[4] & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED) == 0
		and (me[0] as Vector3).distance_to(them[0]) < 3.5)


## True if the server has `peer` in the raid and neither dead nor extracted.
func _up(peer: int) -> bool:
	return _player_states.has(peer) and not _player_states[peer][4] & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED)


## True if the server has `peer` close enough to `thing` to have opened it (LOOT_REACH).
func _near(peer: int, thing: Node3D) -> bool:
	return not guard.check_moves or (_player_states[peer][0] as Vector3).distance_to(thing.global_position) < LOOT_REACH


## The raid world a player is in (null if they aren't in a raid).
func _world_of(peer: int) -> RaidWorld:
	if mode != Mode.SERVER or not matchmaker.players.has(peer):
		return null
	return _worlds.get(matchmaker.players[peer]["raid"])


## Applies a hit the server decided on: to a player (their game applies it, through their armor) or a scav.
## `head_part`: how much of `amount` hit the head (a shotgun blast can hit both), -1 = all of it (Health.take_damage).
func _damage(attacker: int, hit: Dictionary, amount: int, attacker_pos: Vector3, weapon := "", quiet := false, head_part := -1) -> void:
	var killed := false
	# What the attacker's damage number shows: a scav's real damage taken. A player's game applies the hit through
	# their armor and reports what it did (0.17.1, owner: numbers after armor), so for them the number comes later.
	var shown := 0
	if hit.has("peer"):
		var victim: int = hit["peer"]
		_last_attacker[victim] = [attacker, _now()]
		var about := _hurt(victim, amount, hit["headshot"], head_part)
		if _peer_open(victim) and not _absent.has(victim):
			_send_hit(victim, amount, attacker_pos, hit["headshot"], attacker, hit.get("end", attacker_pos), -1, head_part, about)
		else:
			shown = about   # (nobody there to say what it did)
	else:
		var hurt_world := _world_of(attacker)
		if hurt_world != null:
			hurt_world.note_player_hit(hit["enemy"], attacker)   # (an AI PMC an AI then finishes off is their kill, 0.36.10)
		var health: Node = hit["enemy"].health
		shown = health.take_damage(amount, attacker_pos, false, hit["headshot"], head_part)
		killed = health.is_dead
	if _peer_open(attacker):
		_hit_confirmed.rpc_id(attacker, hit["headshot"], shown, hit.get("end", attacker_pos))
	if killed:
		# (what it was, by its scene's name: scav, sniper, raider, boss; for quests, 0.16.13; an AI PMC is a "player")
		var world := _world_of(attacker)
		var target := _kill_target(world, hit["enemy"], String(hit["enemy"].scene_file_path).get_file().get_basename())
		_ai_killed(attacker, world, hit["enemy"])
		if _peer_open(attacker):
			_kill_confirmed.rpc_id(attacker, target)
		if accounts != null:
			# (PvP quests are counted here, 0.31.4; with what the server saw of the kill, 0.31.15)
			accounts.raid_kill(attacker, target, weapon, Quests.kill_tags(attacker_pos, hit["enemy"].global_position, quiet) + _trophy_tags(world, hit["enemy"]))


## Bloxov counts as a player like every AI PMC, so his trophy needs its own mark on the kill (0.41.47, TrophyList).
func _trophy_tags(world: RaidWorld, ai: Node) -> Array:
	return [TrophyList.BLOXOV_TAG] if world != null and world.bot_name_of(ai) == BotNames.BLOXOV else []


## What a kill counts as for quests and the player's record: `target` (the AI's scene name), or "player" for an AI PMC
## (owner, 0.36.2: bot kills count as PMC kills, so nothing marks them).
func _kill_target(world: RaidWorld, ai: Node, target: String) -> String:
	return "player" if world != null and world.bot_name_of(ai) != "" else target


## `attacker` killed AI `ai` in `world`: an AI PMC's death goes in the raid's kill feed, as a player's does.
func _ai_killed(attacker: int, world: RaidWorld, ai: Node) -> void:
	var bot := world.bot_name_of(ai) if world != null else ""
	if bot != "":
		_tell_kill_feed(matchmaker.players[attacker]["raid"] if matchmaker.players.has(attacker) else 0, attacker, 0, "", bot)


## An AI PMC died to another AI's hit (0.36.10): the feed and credit a player killed that way would give. A real
## player who hurt it in the last 10 s gets the kill (as _last_attacker does for a player); else the AI PMC that
## killed it is named, or what kind of AI did (0.40.51: "Scav", "Raijin").
func _bot_killed_by_ai(raid_id: int, bot: String, killer: String, by_player: int) -> void:
	if by_player != 0 and matchmaker.players.has(by_player) and int(matchmaker.players[by_player]["raid"]) == raid_id:
		if _peer_open(by_player):
			_kill_confirmed.rpc_id(by_player, "player")
		if accounts != null:
			accounts.raid_kill(by_player, "player", "")
		_tell_kill_feed(raid_id, by_player, 0, "", bot)
		return
	_tell_kill_feed(raid_id, 0, 0, killer, bot)


## Runs a request from a player who is online; a non-empty result is sent back to them as a message.
func _server_call(action: Callable) -> void:
	var peer := _sender("lobby")
	if peer == 0:
		return
	var problem: String = action.call(peer)
	if problem != "":
		_notice.rpc_id(peer, problem)
	_flush()


func _on_peer_left(peer: int) -> void:
	if not matchmaker.players.has(peer):
		guard.forget(peer)   # (turned away, or never said hello: its rate limits are all there is of it)
		return
	if _away.has(peer):
		return
	_log("%s (peer %d) went offline" % [matchmaker.players[peer]["name"], peer])
	if _can_come_back(peer):
		_away[peer] = _now() + RECONNECT_TIME
		if not _absent.has(peer):   # (dropped again while loading back in: the hits they took still count)
			var hp := minf(float(_live[peer][1]) if _live.has(peer) else float(MAX_HEALTH),
				float(_health[peer][0]) if _health.has(peer) else float(MAX_HEALTH))
			_absent[peer] = {"hp": hp, "from": hp, "fresh": false}
		var world := _world_of(peer)
		if _player_states.has(peer):   # (0.40.63: they stand there: no running on the spot)
			var still: Array = _player_states[peer].duplicate()
			still[4] = int(still[4]) & ~(Hitbox.FLAG_SPRINT | Hitbox.FLAG_AIM)
			_player_states[peer] = still
			if world != null:
				world.update_proxy(peer, still)
		if world != null:
			world.close_containers(peer)   # (or nobody else could loot it until they're back)
		_log("%s: keeping their place in the raid for %d s" % [matchmaker.players[peer]["name"], int(RECONNECT_TIME)])
		return
	_drop(peer)


## A signed-in player up and about in a raid (not down, dead or out) can come back (RECONNECT_TIME).
func _can_come_back(peer: int) -> bool:
	if accounts == null or _kicked.has(peer) or not accounts.in_raid(peer) or int(matchmaker.players[peer]["raid"]) == 0:
		return false
	var flags := int(_player_states[peer][4]) if _player_states.has(peer) else 0
	return not flags & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED | Hitbox.FLAG_DOWNED)


## Players whose character stands in a raid without them: shot dead, out of time (RECONNECT_TIME), or the raid's over:
## it's lost.
func _check_away() -> void:
	for peer: int in _absent.keys():
		if not matchmaker.players.has(peer):
			_absent.erase(peer)
			continue
		var dead: bool = _absent[peer]["hp"] <= 0.0 or (_health.has(peer) and float(_health[peer][0]) <= 0.0)
		if dead:
			lose_raid(peer, "killed")
		elif _away.has(peer) and (_now() >= float(_away[peer]) or not matchmaker.raids.has(int(matchmaker.players[peer]["raid"]))):
			lose_raid(peer, "left")


## Whether `peer`'s place in their raid can still be taken by the same account on another connection.
func can_rejoin(peer: int) -> bool:
	return matchmaker.players.has(peer) and matchmaker.raids.has(int(matchmaker.players[peer]["raid"])) \
		and (_away.has(peer) or _can_come_back(peer))


## Seconds `peer` still has to get back into their raid.
func rejoin_left(peer: int) -> float:
	return maxf(float(_away[peer]) - _now(), 0.0) if _away.has(peer) else RECONNECT_TIME


## `peer`'s raid is lost while they weren't there (0.40.63): killed, or never back ("left", as LEAVE RAID). Either way
## they drop dead where they stood, with what they carried on the body.
func lose_raid(peer: int, how: String) -> void:
	var loading := _absent.has(peer) and not _away.has(peer)
	var loadout := OnlineProfile.trim(_live[peer][0], _carried.get(peer, {})) if _live.has(peer) else {}
	var world := _world_of(peer)
	_log("%s didn't come back: %s" % [matchmaker.players[peer]["name"], "killed" if how == "killed" else "gear lost"])
	if world != null and _player_states.has(peer):
		var state: Array = _player_states[peer].duplicate()
		state[4] = int(state[4]) | Hitbox.FLAG_DEAD
		_player_states[peer] = state
		_player_died(peer, 10.0)
		if not loadout.is_empty():
			var body := OnlineProfile.body_of(loadout)
			_drop_from(peer, world, body[0], true, body[1])
	if accounts != null:
		accounts.lost_away(peer, how, loadout)
	_away.erase(peer)
	_absent.erase(peer)
	if loading:
		_settled[peer] = true
		_died_loading[peer] = true
	else:
		_drop(peer)


## Their game is in the raid again (its first state after they came back): what they missed, and the health the hits
## taken meanwhile left them.
func _back_in(peer: int, world: RaidWorld) -> void:
	var gone: Dictionary = _absent[peer]
	_absent.erase(peer)
	if gone["fresh"]:
		_catch_up(peer, world, true)
	if gone["hp"] < gone["from"]:
		_health_left.rpc_id(peer, maxi(roundi(gone["hp"]), 1))


## Back on a new connection (`new`, signed in as the account `old` was away from): `new` takes `old`'s place in the
## raid, with what the server counted them carrying, their health and their strikes. Their game carries on; or, `fresh`
## (0.40.63: it was closed), it loads the raid and gets everything back from the server.
func rejoin(old: int, new: int, fresh := false) -> void:
	_away.erase(old)
	var raid := int(matchmaker.players[old]["raid"])
	matchmaker.rebind(old, new)
	# (not _hits_out: hits sent to the old connection never get their report, so every later one would be matched to
	# the wrong hit)
	_late_numbers(old, true)
	_hits_out.erase(old)
	for table: Dictionary in [_player_states, _reviving, _fix_sent, _carried, _in_extract, _health,
			_player_kills, _last_shot, _shot_budget, _last_attacker, _fitted, _worn, _tagged, _settled, _body_due, _not_back,
			_absent, _live]:
		if table.has(old):
			table[new] = table[old]
			table.erase(old)
	for victim in _last_attacker:
		if _last_attacker[victim][0] == old:
			_last_attacker[victim][0] = new
	guard.rebind(old, new)
	if _worlds.has(raid):
		_worlds[raid].forget(old)
		if _player_states.has(new):   # (still standing there, to be seen and shot, until their game is in)
			_worlds[raid].update_proxy(new, _player_states[new])
			_state_times[new] = _now()
			_worlds[raid].record(new, _player_states[new], _state_times[new])
	if fresh and _absent.has(new):
		_absent[new]["fresh"] = true
	_log("%s came back to raid %d (peer %d)" % [matchmaker.players[new]["name"], raid, new])
	_send_roster(raid, new, fresh)


## The raid's names, looks and teams again (someone came back on a new connection); `back` gets the raid itself.
func _send_roster(id: int, back: int, fresh := false) -> void:
	var raid: Dictionary = matchmaker.raids[id]
	var raid_looks := {}
	for peer in raid["players"]:
		raid_looks[peer] = matchmaker.players[peer].get("look", "")
	for peer in raid["players"]:
		if not _peer_open(peer):
			continue
		var team: Array[int] = []
		for other in raid["players"]:
			if other != peer and raid["teams"].get(other) == raid["teams"].get(peer):
				team.append(other)
		var raid_names := _names_for(raid, peer)
		if peer == back and fresh:
			_send_return(peer)
			_raid_start.rpc_id(peer, raid["seed"], matchmaker.raid_time_left(id), raid_names, team, raid["spawns"].get(peer, []), raid_looks, int(raid.get("map", 0)))
		elif peer == back:
			_raid_rejoined.rpc_id(peer, matchmaker.raid_time_left(id), raid_names, team, raid_looks)
			_catch_up(peer, _worlds.get(id), true)   # (0.33.8 only the switches: also bags, doors and windows)
		else:
			_raid_roster.rpc_id(peer, raid_names, team, raid_looks)
		# Everyone's gun parts again (the one who came back has none of them, the others know them by the old id).
		for other in raid["players"]:
			if other != peer and _fitted.has(other) and (peer == back or other == back):
				_player_parts.rpc_id(peer, other, _fitted[other][0], _fitted[other][1])
			if other != peer and _worn.has(other) and (peer == back or other == back):
				_player_gear.rpc_id(peer, other, _worn[other])
	for peer: int in watch.peers_of(id):
		watch.roster(peer)


## Server: everything a game that was closed needs to carry on where it was (0.40.63), just before its raid starts.
func _send_return(peer: int) -> void:
	var notes: Dictionary = accounts.raid_notes(peer)
	var loadout: Dictionary = OnlineProfile.trim(_live[peer][0] if _live.has(peer) else notes["kit"], _carried.get(peer, {}))
	var back := {"health": maxi(roundi(_absent[peer]["hp"]) if _absent.has(peer) else MAX_HEALTH, 1),
		"worth": OnlineProfile.worth(notes["kit"]), "kills": notes["kills"], "marks": notes["marks"]}
	if _absent.has(peer):
		_absent[peer]["from"] = _absent[peer]["hp"]   # (they start with it: only what they take from here on is news)
	if _player_states.has(peer):   # (none: they never got as far as standing in the raid, so they start at their spawn)
		var state: Array = _player_states[peer]
		back.merge({"pos": state[0], "yaw": state[1], "pitch": state[2],
			"crouch": int(state[4]) & (Hitbox.FLAG_CROUCH | Hitbox.FLAG_PRONE) != 0})
	_kit_issued.rpc_id(peer, loadout)
	_raid_return.rpc_id(peer, back)


## Server: what has changed in `peer`'s raid so far, for a game that wasn't listening: it was still loading the raid (so
## its first state just came), or its connection had dropped (`rejoined`: bags may have gone meanwhile too).
func _catch_up(peer: int, world: RaidWorld, rejoined := false) -> void:
	if world == null or not _peer_open(peer):
		return
	if rejoined:
		for id: String in world.gone_bags():
			_bag_gone.rpc_id(peer, id)
	for bag: LootContainer in world.bags():
		if bag is GroundItem:
			_ground_item.rpc_id(peer, String(bag.name), bag.global_position, bag.rotation.y, (bag as GroundItem).synced)
			continue
		_bag.rpc_id(peer, String(bag.name), bag.global_position, bag.rotation.y, bag.display_name, bag.search_time)
	for id: String in world.open_key_doors():
		_door_open.rpc_id(peer, id)
	var doors := world.door_states()
	for id: String in doors:
		if rejoined or doors[id] != 0:
			_door_state.rpc_id(peer, id, doors[id])
	for pane: int in world.broken_windows():
		_window_broke.rpc_id(peer, pane)
	for node in world.switches():
		if node.get("used"):
			_switch_on.rpc_id(peer, String(node.get("switch_id")))


## Gone for good: everything about them goes.
func _drop(peer: int) -> void:
	_away.erase(peer)
	_absent.erase(peer)
	if accounts != null:
		accounts.sign_out(peer)
	_player_states.erase(peer)
	_forget_raid(peer)
	_not_back.erase(peer)
	_reviving.erase(peer)
	_kicked.erase(peer)
	watch.stop(peer, false)
	if ring != null:
		ring.leaving.erase(peer)
	_fix_sent.erase(peer)
	_carried.erase(peer)
	_fitted.erase(peer)
	_worn.erase(peer)
	_in_extract.erase(peer)
	_health.erase(peer)
	guard.forget(peer)
	matchmaker.remove_player(peer)
	_flush()


## What the server remembers of a player only for the raid they were in: a new raid (or going) starts it over.
func _forget_raid(peer: int) -> void:
	_log_ping(peer)
	_state_times.erase(peer)
	_seen.erase(peer)
	_sent_at.erase(peer)
	_first_sent.erase(peer)
	for table: Dictionary in [_last_attacker, _player_kills, _tagged, _settled, _body_due, _hits_out, _stalls, _last_shot, _last_noise, _shot_budget,
			_live, _absent, _died_loading]:
		table.erase(peer)


## Sends a fresh party update to everyone whose party changed.
func _flush() -> void:
	for code in matchmaker.changed_parties:
		if not matchmaker.parties.has(code):
			continue
		var party: Dictionary = matchmaker.parties[code]
		var member_names := PackedStringArray()
		for member in party["members"]:
			member_names.append(matchmaker.players[member]["name"])
		for member in party["members"]:
			if _peer_open(member):
				_party.rpc_id(member, code, member_names, member == party["members"][0], party["queued"], int(party.get("map", 0)))
	matchmaker.changed_parties.clear()


## Players in a raid who can be sent to right now.
func _raid_peers(id: int) -> Array:
	if not matchmaker.raids.has(id):
		return []
	return matchmaker.raids[id]["players"].filter(_peer_open)


## Everyone who hears what happens in a raid: its players, and whoever watches it (NetWatch).
func _raid_ears(id: int) -> Array:
	return _raid_peers(id) + watch.peers_of(id)


## False for a player who is disconnecting (sending to them would only log errors until they're gone).
func _peer_open(peer: int) -> bool:
	var ws := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	if ws == null:
		return true
	if _away.has(peer) or not multiplayer.get_peers().has(peer):
		return false   # (gone, or away from a raid: asking the socket would print an error)
	var socket := ws.get_peer(peer)
	return socket != null and socket.get_ready_state() == WebSocketPeer.STATE_OPEN


func _send_raid_start(id: int) -> void:
	var raid: Dictionary = matchmaker.raids[id]
	# (0.33.8) the raid's map: a raid scene reads RaidMap.scene_path as it is made, so it's set just before each one.
	# (Looked up by path: an autoload can't name RaidMap, see the top.)
	var raid_map_script: Script = load("res://scripts/raid_map.gd")
	var maps: Array = raid_map_script.get_script_constant_map()["MAPS"]
	# ("" = the built-in test map, which the smoke test's raids keep for map 0)
	if int(raid.get("map", 0)) != 0 or String(raid_map_script.get("scene_path")) != "":
		raid_map_script.set("scene_path", maps[clampi(int(raid.get("map", 0)), 0, maps.size() - 1)][1])
	var world_started := Time.get_ticks_msec()
	var world := RaidWorld.new()
	world.name = "Raid%d" % id
	add_child(world)
	var world_ms := Time.get_ticks_msec() - world_started
	_worlds[id] = world
	world.player_hit.connect(func(peer: int, amount: int, from: Vector3, head: bool, burst: int) -> void:
		if _absent.has(peer):   # (0.40.63: the AI gets no free pass on someone who dropped out either)
			_hurt(peer, amount, head)
		elif _peer_open(peer):
			_send_hit(peer, amount, from, head, 0, Vector3.ZERO, burst))
	world.player_bashed.connect(func(peer: int, amount: int, from: Vector3, shove: float, block: float) -> void:
		if _absent.has(peer):
			_hurt(peer, amount, false)
		elif _peer_open(peer):
			_bashed.rpc_id(peer, amount, from, shove, block))
	world.ai_grenade.connect(func(from: Vector3, vel: Vector3) -> void:
		for peer in _raid_ears(id):
			_grenade_seen.rpc_id(peer, from, vel))
	world.enemy_event.connect(func(enemy: int, kind: String, pos: Vector3) -> void:
		for peer in _raid_ears(id):
			_enemy_event.rpc_id(peer, enemy, kind, pos))
	world.bot_killed_by_ai.connect(func(bot: String, killer: String, by_player: int) -> void:
		_bot_killed_by_ai(id, bot, killer, by_player))
	world.bag_spawned.connect(func(bag: String, pos: Vector3, yaw: float, title: String, search: float) -> void:
		for peer in _raid_ears(id):
			_bag.rpc_id(peer, bag, pos, yaw, title, search))
	world.ground_item.connect(func(item: String, pos: Vector3, yaw: float, data: Array, by: int) -> void:
		for peer in _raid_ears(id):
			if peer != by:   # (they did it: their game shows it already)
				_ground_item.rpc_id(peer, item, pos, yaw, data))
	world.bag_removed.connect(func(bag: String) -> void:
		for peer in _raid_ears(id):
			_bag_gone.rpc_id(peer, bag))
	world.door_opened.connect(func(door: String) -> void:
		for peer in _raid_ears(id):
			_door_open.rpc_id(peer, door))
	world.switch_thrown.connect(func(switch: String) -> void:
		for peer in _raid_ears(id):
			_switch_on.rpc_id(peer, switch))
	world.window_broken.connect(func(pane: int) -> void:
		for peer in _raid_ears(id):
			_window_broke.rpc_id(peer, pane))
	world.door_changed.connect(func(door: String, state: int) -> void:
		for peer in _raid_ears(id):
			_door_state.rpc_id(peer, door, state))
	world.lid_moved.connect(func(box: String, open: bool) -> void:
		for peer in _raid_ears(id):
			_lid_moved.rpc_id(peer, box, open))
	var real_names := raid["players"].map(func(peer: int) -> String: return matchmaker.players[peer]["name"]) as Array
	# Strangers never see each other's names (_names_for): each player gets a call sign from the game's own list too.
	var signs := BotNames.pick(raid["players"].size(), int(raid["seed"]) + 1, real_names)
	raid["signs"] = {}
	for i in raid["players"].size():
		raid["signs"][raid["players"][i]] = signs[i] if i < signs.size() else "PMC"
	var raid_looks := {}
	for peer in raid["players"]:
		raid_looks[peer] = matchmaker.players[peer].get("look", "")
		_not_back[peer] = true
		_player_states.erase(peer)
		_forget_raid(peer)
		_carried.erase(peer)
		_fitted.erase(peer)
		_worn.erase(peer)
		_in_extract.erase(peer)
		_health.erase(peer)
		guard.reset_moves(peer)
	_log("raid %d started: %s (map ready in %.1f s)" % [id, ", ".join(real_names), world_ms / 1000.0])
	# The squads' starts, spread out over this map's points (before anyone, the AI too, is told where they are).
	raid["spawns"] = world.spread_spawns(raid["spawns"], int(raid["seed"]), randi())
	# (0.38.10) the AI keeps away from where the squads start: it comes in before any of them is in the raid world
	world.set_player_starts(raid["spawns"].values().map(func(spawn: Array) -> int: return int(spawn[0])), int(raid["seed"]))
	# AI PMCs (0.36.2; Matchmaker.bots is 0 unless the map has bots on): at the spawn points the real squads didn't take.
	if int(raid.get("bots", 0)) > 0:
		var slots: Array = raid["spawns"].values().map(func(spawn: Array) -> int: return int(spawn[0]))
		var made := world.spawn_bots(int(raid["bots"]), int(raid["seed"]), slots, real_names + Array(signs), float(raid.get("time", matchmaker.raid_time)))
		_log("raid %d: %d AI PMCs (%s)" % [id, made.size(), ", ".join(made.map(func(bot: Node) -> String: return String(bot.get("bot_name"))))])
	for peer in raid["players"]:
		var team: Array[int] = []
		for other in raid["players"]:
			if other != peer and raid["teams"][other] == raid["teams"][peer]:
				team.append(other)
		# PvP (0.31): the server issues the kit from the stash it keeps, before the raid loads.
		var kit: Dictionary = accounts.raid_starting(peer, id) if accounts != null else {}
		if not kit.is_empty():
			_carried[peer] = OnlineProfile.count(kit)
		if not _peer_open(peer):
			continue   # (closing as it starts)
		if not kit.is_empty():
			_kit_issued.rpc_id(peer, kit)
		_raid_start.rpc_id(peer, raid["seed"], matchmaker.raid_time_left(id), _names_for(raid, peer), team, raid["spawns"].get(peer, []), raid_looks, int(raid.get("map", 0)))


## Server: posts the player counts (Matchmaker.stats_data, plus the version) to STATS_URL, every STATS_EVERY even
## when nobody's on, so the history shows the quiet times too. Skipped while the last one is still on its way.
func _send_stats() -> void:
	if _stats_url == "":
		return
	if _stats_http == null:
		_stats_http = HTTPRequest.new()
		_stats_http.timeout = 20.0
		add_child(_stats_http)
	if _stats_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	if ring != null and ring.seat != 1:
		return   # (the first server sends everyone's)
	var body := ring.totals() if ring != null else matchmaker.stats_data()
	body["version"] = version()
	body["net_version"] = net_version()
	var err := _stats_http.request(_stats_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_log("could not send the player history (error %d)" % err)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Client: true when our game just stood still, or did since `since` (our clock, s). What came in meanwhile waited for us.
func _stood_still(since := INF) -> bool:
	return (_frame_at >= 0.0 and _now() - _frame_at > FROZEN) or _frozen_at >= since


## Server: whether `peer` gets this round of updates (BEHIND).
func _update_due(peer: int, now: float) -> bool:
	var every := 0.0
	if not _player_states.has(peer) and not watch.is_ready(peer):
		every = LOADING_EVERY if now - float(_first_sent.get_or_add(peer, now)) > LOADING_LONG else 0.0
	elif float(_seen.get(peer, 0.0)) > 0.0 and now - float(_seen[peer]) > BEHIND:
		every = BEHIND_EVERY
	if every > 0.0 and now - float(_sent_at.get(peer, -INF)) < every:
		return false
	_sent_at[peer] = now
	return true


## Server (Browser lag 2: "can we make ppls ping better"): what players sent is read here too, not only once a frame, so a ping
## or a shot waits less for its turn: with 4 raids 13 -> 10 ms in all, and 3% less work together with pack_enemies. (--max-fps 120 in
## server/start.sh takes off 2 ms more for 10% more work: not on Heroku's shared processor, maybe on our own server.)
func _physics_process(_delta: float) -> void:
	if mode == Mode.SERVER and multiplayer.has_multiplayer_peer():
		multiplayer.poll()


func _process(delta: float) -> void:
	var took := _now() - _frame_at if _frame_at >= 0.0 else delta   # (by the clock: `delta` is never over 0.15, however long it was)
	if _stood_still():
		_frozen_at = _now()
	_frame_at = _now()
	_frame_usual = lerpf(_frame_usual, delta, 0.05)
	if delta >= _frame_slow or _now() - _frame_slow_at > NetClock.WINDOW:
		_frame_slow = delta
		_frame_slow_at = _now()
	if mode == Mode.OFFLINE and _rejoin_until > 0.0 and _now() >= _rejoin_next:
		if _now() > _rejoin_until:
			_rejoin_until = 0.0
		else:
			_rejoin_next = _now() + 4.0
			go_online(_address, _player_name)
	if not _save_waiting.is_empty():
		_send_save()
	if in_online_raid() and _playing:
		_ping_left -= delta
		if _ping_left <= 0.0:
			_ping_left = PING_EVERY
			_ping.rpc_id(1, Time.get_ticks_msec(), ping_ms if _ping_new else -1, roundi(_frame_usual * 1000.0))
			_ping_new = false
	if mode != Mode.SERVER:
		return
	# (0.39.1) how the server keeps up: slow frames make everyone's raid stutter at once.
	_frame_worst = maxf(_frame_worst, took)
	if took > 0.05:
		_frames_slow += 1
	for id in matchmaker.tick(delta):
		_send_raid_start(id)
	if not _absent.is_empty():
		_check_away()
	for victim: int in _hits_out:
		_late_numbers(victim)
	if accounts != null:
		accounts.tick(_now())   # (a death or leave waiting for the game's last word on the secure pocket)
	_flush()
	# Raids that ended: drop their worlds; players who left a raid: drop their history.
	for id in _worlds.keys():
		if not matchmaker.raids.has(id):
			_worlds[id].queue_free()
			_worlds.erase(id)
		else:
			for peer in _worlds[id].history.keys():
				if not matchmaker.raids[id]["players"].has(peer):
					_worlds[id].forget(peer)
	watch.tick()
	_stats_left -= delta
	if _stats_left <= 0.0:
		_stats_left = STATS_EVERY
		# Quiet when nobody's been on since the last line (keeps the log short).
		var line := matchmaker.stats_line()
		if not matchmaker.players.is_empty() or line != _last_stats:
			_log(line)
			if not matchmaker.raids.is_empty():
				_log("server frames (last %d min): slowest %d ms, %d slower than 50 ms" % [int(STATS_EVERY / 60.0), roundi(_frame_worst * 1000.0), _frames_slow])
		_last_stats = line
		_frame_worst = 0.0
		_frames_slow = 0
		_send_stats()
	_queue_send_left -= delta
	if _queue_send_left <= 0.0:
		_queue_send_left = 1.0 / QUEUE_RATE
		var full := not matchmaker.has_room() and (ring == null or ring.all_full())
		for peer in matchmaker.players:
			if matchmaker.players[peer]["raid"] == 0 and _peer_open(peer):
				# (0.33.8) each map has its own queue: a player hears about their party's
				var map := int(matchmaker.party_of(peer).get("map", 0))
				_queue_status.rpc_id(peer, matchmaker.queued_count(map), matchmaker.countdown_for(map),
					matchmaker.ahead_of(peer) if full and matchmaker.party_of(peer).get("queued", false) else -1)
	_send_left -= delta
	if _send_left > 0.0:
		return
	_send_left = maxf(_send_left + 1.0 / SEND_RATE, 0.0)   # (0.41.28: keeps the leftover, or 60 FPS sends 15 a second, not 20)
	for id in matchmaker.raids:
		# Players who haven't sent a state yet (still loading the raid) aren't shown.
		var shown := {}
		var times := {}
		var now := _now()
		for peer in matchmaker.raids[id]["players"]:
			if _player_states.has(peer):
				shown[peer] = _player_states[peer]
				times[peer] = _state_times.get(peer, now)
				# (remembered as it goes out: shots are checked between the very states the shooter's screen moves between)
				if _worlds.has(id):
					_worlds[id].record(peer, shown[peer], times[peer])
		var enemy_list := pack_enemies(_worlds[id].enemy_states() if _worlds.has(id) else [])
		if _worlds.has(id):
			_worlds[id].record_enemies(now)
		for peer in matchmaker.raids[id]["players"] + watch.peers_of(id):
			if _peer_open(peer) and _update_due(peer, now):
				_states.rpc_id(peer, shown, times, now, enemy_list)


## The AI in one update (RaidWorld.enemy_states) in 28 bytes each, not 85: with it an update nearly always fits in one packet, so
## fewer get lost on the way, and a slow connection keeps up. Their places are sent exactly, facing to 0.01 degrees.
const ENEMY_BYTES := 28
static func pack_enemies(list: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(list.size() * ENEMY_BYTES)
	var at := 0
	for entry: Array in list:
		var state: Array = entry[2]
		var pos: Vector3 = state[0]
		bytes.encode_s64(at, entry[0])
		bytes.encode_u8(at + 8, entry[1])
		bytes.encode_float(at + 9, pos.x)
		bytes.encode_float(at + 13, pos.y)
		bytes.encode_float(at + 17, pos.z)
		bytes.encode_u16(at + 21, roundi(wrapf(state[1], 0.0, TAU) / TAU * 65536.0) & 0xFFFF)
		bytes.encode_u16(at + 23, state[2])
		bytes.encode_u16(at + 25, int(state[3]) & 0xFFFF)
		bytes.encode_s8(at + 27, entry[3])
		at += ENEMY_BYTES
	return bytes


static func unpack_enemies(bytes: PackedByteArray) -> Array:
	var list := []
	for at in range(0, bytes.size() - ENEMY_BYTES + 1, ENEMY_BYTES):
		list.append([bytes.decode_s64(at), bytes.decode_u8(at + 8),
			[Vector3(bytes.decode_float(at + 9), bytes.decode_float(at + 13), bytes.decode_float(at + 17)),
				bytes.decode_u16(at + 21) / 65536.0 * TAU, bytes.decode_u16(at + 23), bytes.decode_u16(at + 25)], bytes.decode_s8(at + 27)])
	return list


# --- Client --------------------------------------------------------------------------

## Connects to a server. Emits `connected` or `connect_failed`.
func go_online(address: String, player_name: String) -> void:
	_moving = false
	_age_tries += 1
	var this_try := _age_tries
	var no_entry: String = await AgeCheck.online_block()
	if this_try != _age_tries:
		return   # (cancelled, or asked again meanwhile)
	if no_entry != "":
		connect_failed.emit(no_entry)
		return
	_connect_to(address, player_name)


func _connect_to(address: String, player_name: String) -> void:
	update_needed = false
	_disconnect()
	_address = address
	_base_address = address.get_slice("/s/", 0)
	_player_name = player_name
	address = address.strip_edges()
	if not address.contains("://"):
		# Secure by default (the web page is https, so browsers refuse plain ws:// to other machines).
		var local := address.begins_with("localhost") or address.begins_with("127.") or address.begins_with("192.168.")
		address = ("ws://" if local else "wss://") + address
	var peer := WebSocketMultiplayerPeer.new()
	peer.inbound_buffer_size = INBOX
	# (the net version, so a front door with old and new servers side by side picks one we can play on: server/src/door.js)
	var err := peer.create_client(address.trim_suffix("/") + ("" if address.contains("/s/") else "/") + "?net=%d" % net_version())
	if err != OK:
		connect_failed.emit("Couldn't connect to %s." % address)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected.bind(player_name), CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(_on_connection_failed, CONNECT_ONE_SHOT)
	multiplayer.server_disconnected.connect(_on_server_disconnected, CONNECT_ONE_SHOT)


## Disconnects (going back to solo play, or cancelling a connection attempt).
func go_offline() -> void:
	_moving = false
	_age_tries += 1
	_disconnect()


func _disconnect() -> void:
	if mode == Mode.SERVER:
		return
	_send_save(true)
	_save_waiting = {}
	for sig: Signal in [multiplayer.connected_to_server, multiplayer.connection_failed, multiplayer.server_disconnected]:
		for c in sig.get_connections():
			if c.callable.get_object() == self:
				sig.disconnect(c.callable)
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = Mode.OFFLINE
	in_raid = false
	raid_return = {}
	if _moving:
		return   # (on the way to another server: we stay who we are)
	_ticket = ""
	account_name = ""
	can_spectate = false
	wallet = {}
	if _rejoin_until <= 0.0:
		issued_kit = {}   # (kept while getting back into the raid: it's still what we went in with)
	queued = false
	queue_ahead = -1
	party_code = ""
	hideout_mates = {}
	hideout_host = []
	hideout_acts = []
	party_names = []
	states.clear()
	states_time = 0.0
	ping_ms = -1
	_playing = false
	_ping_new = false
	_ping_left = 0.0


func join_party(code: String) -> void:
	if is_client():
		_join_party.rpc_id(1, code)


func leave_party() -> void:
	if is_client():
		_leave_party.rpc_id(1)


func set_queued(on: bool) -> void:
	if is_client():
		_send_save(true)   # (the raid's kit is issued from the server's copy)
		_keep_queue = 0.0
		_set_queued.rpc_id(1, on)


## The map our party plays (the leader, out of the queue).
func set_map(map: int) -> void:
	if is_client():
		_set_map.rpc_id(1, map)


## Starts a raid with just our party, no queue (testing, or playing online alone).
func start_now() -> void:
	if is_client():
		_send_save(true)
		_start_now.rpc_id(1)


## Back in the hideout after a raid: tell the server (we stay online, in the same party).
func leave_raid() -> void:
	_rejoin_until = 0.0
	if spectating and is_client():
		_spectate.rpc_id(1, "stop", 0, 0)
	elif in_online_raid():
		_leave_raid.rpc_id(1)
	spectating = false
	in_raid = false
	raid_return = {}
	states.clear()


## Sends our state (RemotePlayer.capture) to the server (the raid calls this SEND_RATE times a second).
func send_state(state: Array) -> void:
	if in_online_raid():
		_playing = true
		_state.rpc_id(1, state, states_time)


## Tells the server we fired (it decides what the shot hit; send_gun_parts first, so it knows the parts on the gun).
func send_shot(from: Vector3, dirs: PackedVector3Array, weapon: String) -> void:
	if in_online_raid():
		_shot.rpc_id(1, from, dirs, weapon, client_aim_time())


## Tells the server the gun we hold and the parts on it (slot -> id), only when they changed since we last did. Its
## noise online comes from them, and the others in the raid see them on our gun.
func send_gun_parts(weapon: String, parts: Dictionary) -> void:
	if not in_online_raid():
		return
	var said := weapon + var_to_str(parts)
	if said != _sent_parts:
		_sent_parts = said
		_gun_parts.rpc_id(1, weapon, parts)


## Tells the server what we have on ([armor, helmet, backpack] item ids), only when it changed since we last did.
func send_gear(worn: Array) -> void:
	if in_online_raid() and worn != _sent_gear:
		_sent_gear = worn
		_gear.rpc_id(1, worn)


func open_container(id: String) -> void:
	if in_online_raid():
		_open_container.rpc_id(1, id)


func update_container(id: String, data: Array) -> void:
	if in_online_raid():
		_container_update.rpc_id(1, id, data)


## We took some of dropped item `id`, or put something on it (GroundList.sync).
func change_ground(id: String, before: Array, after: Array) -> void:
	if in_online_raid():
		items_leaving.emit()
		_change_ground.rpc_id(1, id, before, after)


func close_container() -> void:
	if in_online_raid():
		_close_container.rpc_id(1)


## We threw a grenade.
func send_grenade(from: Vector3, vel: Vector3) -> void:
	if in_online_raid():
		items_leaving.emit()
		_grenade.rpc_id(1, from, vel)


## We unlocked a key door.
func open_door(id: String) -> void:
	if in_online_raid():
		_open_door.rpc_id(1, id)


## We broke a window pane (0.18.8).
func break_window(pane: int) -> void:
	if in_online_raid():
		_break_window.rpc_id(1, pane)


## We opened or shut a door (0.17).
func use_door(id: String, state: int) -> void:
	if in_online_raid():
		_use_door.rpc_id(1, id, state)


## We finished using a heal item (0.25.2).
func report_heal(item: String) -> void:
	if in_online_raid():
		items_leaving.emit()
		_healed.rpc_id(1, item)


## We started a reload or a heal (0.39.21): online the server tells the AI PMCs near us; offline they hear it here.
func report_noise(from: Node, kind: int, pos: Vector3) -> void:
	if in_online_raid():
		if _now() - _noise_sent >= NOISE_GAP:
			_noise_sent = _now()
			_made_noise.rpc_id(1, kind)
	elif not is_client():
		from.get_tree().call_group(&"pmc_bots", &"hear_player_noise", pos, QUIET_NOISES[kind])   # (offline: one raid)


## Everything we carry as the raid starts (0.25.1): the server counts it as ours.
func send_kit(data: Array) -> void:
	if in_online_raid():
		_kit.rpc_id(1, data)


## Items we dropped (`body` = we died: everything we carried).
func drop_items(data: Array, body := false, pack := []) -> void:
	if in_online_raid():
		items_leaving.emit()
		_drop_items.rpc_id(1, data, body, pack)


## We started/stopped holding F on a downed teammate (peer id).
func send_reviving(target: int, on: bool) -> void:
	if in_online_raid():
		_set_reviving.rpc_id(1, target, on)


## We held F long enough: the server checks it and stands them back up.
func send_revive(target: int) -> void:
	if in_online_raid():
		_revive.rpc_id(1, target)


## We pinged something for our teammates (PingHUD).
func send_mark(kind: int, pos: Vector3, target: String) -> void:
	if in_online_raid():
		_mark.rpc_id(1, kind, pos, target)


## A player's ping: passed on to their teammates in the raid, nobody else. `kind` is a PingHUD.Kind (0 to MARK_KINDS - 1).
@rpc("any_peer", "call_remote", "reliable")
func _mark(kind: int, pos: Vector3, target: String) -> void:
	var peer := _sender("mark")
	var world := _world_of(peer)
	if world == null or not _up(peer):
		return
	if kind < 0 or kind >= MARK_KINDS or not pos.is_finite() or target.length() > 64:
		_caught(peer, "bad_data", "a ping that can't be")
		return
	if (_player_states[peer][0] as Vector3).distance_to(pos) > MARK_REACH:
		return
	if target != "" and world.container(target) == null:
		target = ""
	var raid_id: int = matchmaker.players[peer]["raid"]
	var teams: Dictionary = matchmaker.raids[raid_id]["teams"]
	for other: int in _raid_peers(raid_id):
		if other != peer and teams.get(other) == teams.get(peer):
			_marked.rpc_id(other, peer, kind, pos, target)


@rpc("authority", "call_remote", "reliable")
func _marked(peer: int, kind: int, pos: Vector3, target: String) -> void:
	if in_online_raid() and teammates.has(peer):
		marked.emit(peer, kind, pos, target)


## Tells the server we swung the knife (it decides what it hit).
func send_knife(from: Vector3, dir: Vector3) -> void:
	if in_online_raid():
		_knife.rpc_id(1, from, dir, client_aim_time())


## The moment of the raid (server clock) we're seeing right now: other players and the AI are drawn there (NetClock).
func client_view_time() -> float:
	return _clock.view_time(_now())


## The moment a shot or a swing is aimed at. With updates late, everyone on our screen stands where the newest one had them, so
## it's never later than that (0.43.7: such shots hit on our screen and missed on the server, so no damage number came).
func client_aim_time() -> float:
	return minf(client_view_time(), states_time) if states_time > 0.0 else client_view_time()


## Our connection is bad enough to matter in a fight. Answers and updates are read once a frame, so at a low FPS they come in late
## however good the connection is: a frame's worth of it is ours (0.43.7: a slow game was told it had a weak connection).
func connection_weak() -> bool:
	return in_online_raid() and (ping_ms - _frame_slow * 1000.0 > WEAK_PING or _clock.lateness - _frame_slow > WEAK_LATE
		or (_clock.ready() and _now() - _clock.last_arrival > WEAK_SILENCE))


## Client: asks how long the way to the server and back takes, and says what it was last time (-1: nothing
## new) and how long our own frames take (ms), for the server's log: a slow game makes a high ping on a good connection.
@rpc("any_peer", "call_remote", "reliable")
func _ping(asked: int, last: int, frame: int) -> void:
	var peer := _sender("ping")
	if peer == 0:
		return
	if last >= 0 and _player_states.has(peer):
		var sums: Array = _pings.get_or_add(peer, [0, 0, 0, 0])
		sums[0] += 1
		sums[1] += mini(last, 5000)
		sums[2] = maxi(sums[2], mini(last, 5000))
		sums[3] += clampi(frame, 0, 5000)
	_pong.rpc_id(peer, asked, roundi(_frame_usual * 1000.0))


@rpc("authority", "call_remote", "reliable")
func _pong(asked: int, server_frame := 0) -> void:
	server_frame_ms = server_frame
	if _stood_still(asked / 1000.0):
		_ping_left = minf(_ping_left, 0.5)   # (asked again soon)
		return
	ping_ms = maxi(Time.get_ticks_msec() - asked, 0)
	_ping_new = true


## Server: how good the connections in a raid were, for tuning (numbers only, no names).
func _log_ping(peer: int) -> void:
	if _pings.has(peer):
		var count := maxi(_pings[peer][0], 1)
		_log("ping in a raid: %d ms on average, %d ms at worst (%d times); their game's frames: %d ms" % [_pings[peer][1] / count,
			_pings[peer][2], count, _pings[peer][3] / count])
		_pings.erase(peer)


func _on_connected(player_name: String) -> void:
	var ws := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	if ws != null and ws.get_peer(1) != null and not OS.has_feature("web"):   # (browsers do this by themselves)
		ws.get_peer(1).set_no_delay(true)   # (small messages leave at once; Godot misses this when the connection is made quickly)
	_hello.rpc_id(1, str(net_version()), player_name, my_look)


## Our look changed in the wardrobe (Operators.to_text): the server passes it on at the next raid.
func set_look(text: String) -> void:
	my_look = text
	if is_client():
		_look.rpc_id(1, text)


@rpc("any_peer", "call_remote", "reliable")
func _look(text: String) -> void:
	var peer := _sender("lobby")
	if peer != 0 and text.length() <= 40:
		_set_look(peer, text)


## Server: a player's look text, checked: real parts, a possible character tag, and a shop skin only if their account
## owns it (0.40.14; else that character's first skin; a gun skin they don't own comes off, 0.40.65). The text as sent is kept, to check again once the wallet loads.
func _set_look(peer: int, text: String) -> void:
	var tag := Characters.clean_tag(text.substr(Operators.SLOTS.size()))
	if tag.length() == 4:
		var id: String = Characters.ORDER[int(tag[0])]
		var skin: String = Characters.SKINS[id][int(tag[3])]
		var owned: Array = accounts.owned_skins(peer) if accounts != null else []
		if WalletRules.skin_locked(id, skin, owned):
			tag = tag.left(3) + "0"
		tag += GunSkins.to_tag(GunSkins.worn({"gun_skins": GunSkins.of_look(text, Operators.SLOTS.size())}, owned))
	matchmaker.players[peer]["look_sent"] = text
	matchmaker.players[peer]["look"] = Operators.to_text(Operators.from_text(text)) + tag


## Server: checks `peer`'s look again (their wallet loaded, they bought a skin or signed out).
func recheck_look(peer: int) -> void:
	if matchmaker.players.has(peer):
		_set_look(peer, str(matchmaker.players[peer].get("look_sent", matchmaker.players[peer].get("look", ""))))


func _on_connection_failed() -> void:
	if _moving:
		_move_failed()
		return
	# Not while the network is being polled (that's where this signal comes from).
	go_offline.call_deferred()
	connect_failed.emit("Couldn't reach the server.")


func _on_server_disconnected() -> void:
	if _moving:
		_move_failed()
		return
	var was_online := mode == Mode.CLIENT
	if in_online_raid() and signed_in() and _token != "" and not spectating:
		# PvP: the server keeps our place for RECONNECT_TIME; keep trying to get back in (a little less, to be safe).
		_rejoin_until = _now() + RECONNECT_TIME - 10.0
		_rejoin_next = _now() + 1.0
	go_offline.call_deferred()
	if was_online:
		connection_lost.emit.call_deferred()   # (once we're offline: the hideout signs back in from it straight away)
	else:
		connect_failed.emit("The server closed the connection.")


@rpc("authority", "call_remote", "reliable")
func _welcome(has_accounts := false) -> void:
	mode = Mode.CLIENT
	in_raid = false
	accounts_on = has_accounts
	var moved := _moving
	_moving = false
	_moved = moved and account_name != ""
	_keep_queue = _now() + 6.0 if moved and queued else 0.0
	if not moved:
		connected.emit()
	if _ticket != "":
		_arrive.rpc_id(1, _ticket)
		_ticket = ""
	if _rejoin_until > 0.0 and accounts_on and _token != "":
		_account.rpc_id(1, "resume", {"token": _token, "take_over": true, "rejoin": true})
		_pending_account = []
		return
	if _moved:
		_account.rpc_id(1, "resume", {"token": _token})
		return
	if not _pending_account.is_empty() and accounts_on:
		_account.rpc_id(1, _pending_account[0], _pending_account[1])
	elif not _pending_account.is_empty():
		account_result.emit(_pending_account[0], false, {"error": "no_accounts"})
	_pending_account = []


## Client (0.41.83): the host has several servers, and where we belong is another one: a friend's party, a raid that's
## free, or our own character in a raid. We go there by ourselves; `token` is for an account that's only signed in there.
@rpc("authority", "call_remote", "reliable")
func _move(seat: int, ticket: String, token: String) -> void:
	if in_raid or seat < 1:
		return
	if token != "":
		_token = token
		if _rejoin_until <= 0.0:
			_pending_account = ["resume", {"token": token}]
	_rejoin_next = _now() + 4.0
	_ticket = ticket
	_moving = true
	(func() -> void:
		if _moving:   # (not if they went offline themselves this very moment)
			_connect_to(seat_urls.get(seat, _base_address + "/s/%d" % seat), _player_name)).call_deferred()


## Client: the other server couldn't be reached. As with any lost connection, the hideout signs back in.
func _move_failed() -> void:
	_moving = false
	_pending_account = []
	go_offline.call_deferred()
	connection_lost.emit.call_deferred()


## Server: a player another server sent here hands in their ticket (ServerRing puts their party together again).
@rpc("any_peer", "call_remote", "reliable")
func _arrive(ticket: String) -> void:
	var peer := _sender("lobby")
	if peer != 0 and ring != null:
		ring.arrive(peer, ticket)


# --- PvP accounts (Stash update, 0.31) ------------------------------------------------

## Client: a sign-in screen action ("sign_up", "sign_in", "resume", "recover", "rename", "sign_out", "delete") with its
## fields. Not connected yet: it goes as soon as the server welcomes us (connect with go_online first).
func account(action: String, fields: Dictionary) -> void:
	if is_client():
		_send_save(true)   # (signing out and the rest come after what was changed)
		_account.rpc_id(1, action, fields)
	else:
		_pending_account = [action, fields]


## Client: trying to get back into our raid after a dropped connection.
func rejoining() -> bool:
	return _rejoin_until > 0.0


func signed_in() -> bool:
	return is_client() and account_name != ""


## Client: how long we've been in the queue, as "1:05".
func queue_time() -> String:
	var waited := (Time.get_ticks_msec() - queued_msec) / 1000
	return "%d:%02d" % [waited / 60, waited % 60]


## Client: the hideout's PvP profile, after a change (not during a raid: the server owns it then).
func save_online(data: Dictionary) -> void:
	if signed_in() and not in_raid:
		_save_waiting = data.duplicate(true)
		_send_save()


## Sends the waiting stash change if there's room for it (`now`: regardless, before a request that needs it there).
func _send_save(now := false) -> void:
	if _save_waiting.is_empty():
		return
	if not signed_in() or in_raid:
		_save_waiting = {}
		return
	var time := _now()
	_save_tokens = minf(_save_tokens + (time - _save_counted) * SAVE_RATE, SAVE_BURST)
	_save_counted = time
	if _save_tokens < 1.0 and not now:
		return
	_save_tokens = maxf(_save_tokens - 1.0, 0.0)
	_save_online.rpc_id(1, _save_waiting)
	_save_waiting = {}


## Client: what we came out of the raid with (extracted). The server checks it against what it counted.
func send_final_kit(loadout: Dictionary) -> void:
	if signed_in():
		items_leaving.emit()   # (something taken out of a crate a moment ago has to be counted as ours first)
		_final_kit.rpc_id(1, loadout)


## Client (PvP): open one of Ming's boxes; the server rolls it (box_opened says what came out).
func open_box(box: String) -> void:
	if signed_in() and not in_raid:
		_send_save(true)
		_open_box.rpc_id(1, box)


@rpc("any_peer", "call_remote", "reliable")
func _open_box(box: String) -> void:
	var peer := _sender("save")
	if peer != 0 and accounts != null and box.length() <= 20:
		accounts.open_box(peer, box)


@rpc("authority", "call_remote", "reliable")
func _box_result(box: String, id: String) -> void:
	box_opened.emit(box, id)


## Client (PvP): leave on an expedition; the server checks the truck and money and wipes the PvP stash
## (expedition_left says how it went).
func leave_expedition() -> void:
	if signed_in() and not in_raid:
		_send_save(true)
		_leave_expedition.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _leave_expedition() -> void:
	var peer := _sender("save")
	if peer != 0 and accounts != null:
		accounts.leave_expedition(peer)


@rpc("authority", "call_remote", "reliable")
func _expedition_result(ok: bool) -> void:
	expedition_left.emit(ok)


@rpc("any_peer", "call_remote", "reliable")
func _account(action: String, fields: Dictionary) -> void:
	var peer := _sender("account")
	if peer == 0 or accounts == null or fields.size() > 8:
		return
	accounts.handle(peer, action, fields)


@rpc("authority", "call_remote", "reliable")
func _account_result(action: String, ok: bool, data: Dictionary) -> void:
	if _moved and action == "resume":
		_moved = false
		data["moved"] = true
		if not ok:
			account_name = ""
	if data.get("wallet") is Dictionary:
		wallet = data["wallet"]
		wallet_tester = data.get("test") == true
		if wallet.get("owned") is Array:
			Characters.set_owned(wallet["owned"], WalletRules.clean(wallet)["locked"])
	if ok and data.get("username") is String and data.get("profile") is Dictionary:
		account_name = data["username"]
		VisitSteps.reach(VisitSteps.SIGNED_IN)
		online_profile = data["profile"]
		can_spectate = data.get("spectator") == true
		if data.get("token") is String:
			_token = data["token"]
		if action == "resume" and data.get("rejoin") != true:
			_rejoin_until = 0.0   # (the raid was over: we're back online in the hideout's state)
	elif _rejoin_until > 0.0 and action == "resume":
		_rejoin_until = 0.0
		go_offline()
	elif ok and action == "rename" and data.get("renamed") is String:
		account_name = data["renamed"]
	elif action in ["sign_out", "delete", "signed_out"]:
		account_name = ""
		can_spectate = false
		online_profile = {}
		wallet = {}
		wallet_tester = false
		_token = ""
	account_result.emit(action, ok, data)


@rpc("any_peer", "call_remote", "reliable")
func _save_online(data: Dictionary) -> void:
	var peer := _sender("save")
	if peer != 0 and accounts != null and not accounts.save(peer, data):
		_caught(peer, "bad_data", "online profile")


@rpc("authority", "call_remote", "reliable")
func _profile_sync(data: Dictionary) -> void:
	_save_waiting = {}   # (made before the server's copy changed: it would undo that)
	online_profile = data
	profile_synced.emit()


@rpc("authority", "call_remote", "reliable")
func _kit_issued(loadout: Dictionary) -> void:
	issued_kit = loadout


@rpc("any_peer", "call_remote", "reliable")
func _final_kit(loadout: Dictionary) -> void:
	var peer := _sender("kit")
	if peer == 0 or accounts == null:
		return
	var playing := accounts.in_raid(peer)
	if not accounts.final_kit(peer, loadout, _carried.get(peer, {})):
		_caught(peer, "bad_data", "final kit")
	elif accounts.signed_in(peer) and int(matchmaker.players[peer]["raid"]) != 0:
		if playing and not _settled.has(peer):
			_body_due[peer] = OnlineProfile.count(loadout)
		_settled[peer] = true


@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	var was_in_raid := in_online_raid()
	_moving = false
	go_offline.call_deferred()
	update_needed = reason == REASON_UPDATE
	connect_failed.emit(reason_text(reason))
	if was_in_raid:
		connection_lost.emit.call_deferred()


## The server counted our health at 0 and we didn't go down (0.25.2): we're dead.
@rpc("authority", "call_remote", "reliable")
func _forced_dead() -> void:
	if in_online_raid():
		forced_dead.emit()


## The server didn't take a move of ours (anti-cheat, 0.25.0; a bad lag spike can do it too): back to where it has us.
@rpc("authority", "call_remote", "reliable")
func _put_back(pos: Vector3) -> void:
	if in_online_raid():
		put_back.emit(pos)


@rpc("authority", "call_remote", "reliable")
func _notice(text: String) -> void:
	notice.emit(text)


## Hideout visits (0.39.0): our place in the hideout, for our party mates there to see.
func send_hideout_state(state: Array) -> void:
	if is_client() and not in_raid:
		_hideout_state.rpc_id(1, state)


## Server: a player's hideout state goes to their party mates who are in the hideout too (not in a raid). Only
## what's needed to draw them walking round goes on: no gun, no health, nothing that counts for anything.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _hideout_state(state: Array) -> void:
	var peer := _sender("hideout")
	if peer == 0 or matchmaker.players[peer]["raid"] != 0:
		return
	if not is_valid_state(state):
		_caught(peer, "bad_data", "hideout")
		return
	var party := matchmaker.party_of(peer)
	if party.is_empty() or party["members"].size() < 2:
		return
	var pos: Vector3 = state[0]
	if not pos.is_finite():
		return
	var shown := [pos, float(state[1]), clampf(float(state[2]), -1.6, 1.6), 0.0,
		int(state[4]) & (Hitbox.FLAG_CROUCH | Hitbox.FLAG_SPRINT | Hitbox.FLAG_PRONE | Hitbox.FLAG_AIM | Hitbox.FLAG_ARMED 
		| Hitbox.FLAG_AIR | (Hitbox.GUN_MASK << Hitbox.GUN_SHIFT) | (Hitbox.ACT_MASK << Hitbox.ACT_SHIFT))]
	var who: Dictionary = matchmaker.players[peer]
	for member: int in party["members"]:
		if member != peer and matchmaker.players.has(member) and matchmaker.players[member]["raid"] == 0 and _peer_open(member):
			_hideout_peer.rpc_id(member, peer, String(who["name"]), String(who.get("look", "")), shown)


## Hideout visits (0.39.0): the party leader's hideout look (HostView.of_profile), for the party to see.
func send_hideout_look(data: Dictionary) -> void:
	if is_client() and not in_raid:
		_hideout_look.rpc_id(1, data)


## Server: only a party's leader sends their hideout's look; it goes to the rest of the party in the hideout. It's
## looks only (the game cleans it, HostView.clean), so the server just keeps it small.
@rpc("any_peer", "call_remote", "reliable")
func _hideout_look(data: Dictionary) -> void:
	var peer := _sender("lobby")
	if peer == 0 or matchmaker.players[peer]["raid"] != 0 or not matchmaker.is_leader(peer):
		return
	if var_to_bytes(data).size() > 4096:
		_caught(peer, "bad_data", "hideout_look")
		return
	if data.has("pet"):   # (0.41.18: a shop pet they don't own shows as the free cat)
		data["pet"] = PetLooks.allowed(data["pet"], accounts.owned_skins(peer) if accounts != null else [])
	var party := matchmaker.party_of(peer)
	for member: int in party["members"]:
		if member != peer and matchmaker.players.has(member) and matchmaker.players[member]["raid"] == 0 and _peer_open(member):
			_hideout_host.rpc_id(member, String(matchmaker.players[peer]["name"]), data)


## Hideout visits (0.39.0, part 3): something we did that our party mates should see and hear (a range shot from
## `from` to `to` with `weapon`, a punch on the bag from `from`).
func send_hideout_act(kind: String, from: Vector3, to := Vector3.ZERO, weapon := "") -> void:
	if is_client() and not in_raid and party_names.size() > 1:
		_hideout_act.rpc_id(1, kind, from, to, weapon)


## Server: passes a hideout act on to the party mates in the hideout. Looks and sounds only.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _hideout_act(kind: String, from: Vector3, to: Vector3, weapon: String) -> void:
	var peer := _sender("hideout_act")
	if peer == 0 or matchmaker.players[peer]["raid"] != 0:
		return
	if not kind in ["shot", "punch"] or not from.is_finite() or not to.is_finite() \
			or (weapon != "" and not (ItemDB.ITEMS.has(weapon) and ItemDB.kind(weapon) == "weapon")):
		_caught(peer, "bad_data", "hideout_act")
		return
	var party := matchmaker.party_of(peer)
	if party.is_empty():
		return
	for member: int in party["members"]:
		if member != peer and matchmaker.players.has(member) and matchmaker.players[member]["raid"] == 0 and _peer_open(member):
			_hideout_mate_act.rpc_id(member, peer, kind, from, to, weapon)


@rpc("authority", "call_remote", "unreliable_ordered")
func _hideout_mate_act(peer: int, kind: String, from: Vector3, to: Vector3, weapon: String) -> void:
	if hideout_acts.size() < 64:
		hideout_acts.append([peer, kind, from, to, weapon])


@rpc("authority", "call_remote", "reliable")
func _hideout_host(who: String, data: Dictionary) -> void:
	hideout_host = [who, data, Time.get_ticks_msec() / 1000.0]


@rpc("authority", "call_remote", "unreliable_ordered")
func _hideout_peer(peer: int, who: String, look: String, state: Array) -> void:
	if is_valid_state(state):
		hideout_mates[peer] = [who, look, state, Time.get_ticks_msec() / 1000.0]


@rpc("authority", "call_remote", "reliable")
func _party(code: String, member_names: PackedStringArray, leader: bool, is_queued: bool, map := 0) -> void:
	party_map = map
	party_code = code
	party_names = member_names
	is_leader = leader
	if is_queued or _now() >= _keep_queue:
		queued = is_queued
	party_changed.emit()


@rpc("authority", "call_remote", "unreliable_ordered")
func _queue_status(waiting: int, countdown: float, ahead := -1) -> void:
	queue_ahead = ahead
	queue_waiting = waiting
	queue_countdown = countdown
	queue_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _raid_start(seed_value: int, time_left: float, raid_names: Dictionary, team: Array[int], spawn: Array,
		raid_looks := {}, map := 0) -> void:
	spectating = false
	raid_spawn = spawn
	teammates = team
	_enter_raid(seed_value, time_left, raid_names, raid_looks, map)


## Client: the raid we're about to load, ours or one we only watch.
func _enter_raid(seed_value: int, time_left: float, raid_names: Dictionary, raid_looks: Dictionary, map: int) -> void:
	in_raid = true
	raid_map = map
	looks = raid_looks
	queued = false
	raid_seed = seed_value
	raid_time_left = time_left
	names = raid_names
	states.clear()
	states_time = 0.0
	ping_ms = -1
	_playing = false
	_ping_new = false
	_ping_left = 0.0
	_clock = NetClock.new()
	enemies = []   # (the last raid's)
	remote_parts.clear()
	remote_gear.clear()
	_sent_gear = []
	_sent_parts = ""
	raid_started.emit()


# --- The dev spectator (NetWatch: only accounts the server knows as one) ---------------------

## Asks the server for the raids going on (`spectate_list`), or to watch one of them.
func ask_raids() -> void:
	if is_client() and can_spectate:
		_spectate.rpc_id(1, "list", 0, 0)


func watch_raid(seat: int, raid: int) -> void:
	if is_client() and can_spectate and not in_raid:
		_spectate.rpc_id(1, "watch", seat, raid)


## The raid we watch is loaded: the server sends what has happened in it, and everything from now on.
func watch_ready() -> void:
	if spectating and in_online_raid():
		_spectate.rpc_id(1, "ready", 0, 0)


## Which update we have, as players say with their state (BEHIND).
func send_watch_seen() -> void:
	if spectating and in_online_raid():
		_watch_seen.rpc_id(1, states_time)


@rpc("any_peer", "call_remote", "reliable")
func _spectate(what: String, seat: int, raid: int) -> void:
	var peer := _sender("spectate")
	if peer != 0:
		watch.handle(peer, what, seat, raid)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _watch_seen(seen: float) -> void:
	var peer := _sender("state")
	if peer != 0 and watch.has(peer) and is_finite(seen):
		_seen[peer] = seen


@rpc("authority", "call_remote", "reliable")
func _spectate_list(raids: Array) -> void:
	spectate_list.emit(raids)


## Client: the server lets us watch this raid: load it as any other, with no one of ours in it (RaidCamera).
@rpc("authority", "call_remote", "reliable")
func _watch_start(seed_value: int, time_left: float, raid_names: Dictionary, raid_looks: Dictionary, map: int) -> void:
	spectating = true
	raid_spawn = []
	teammates = []
	_enter_raid(seed_value, time_left, raid_names, raid_looks, map)


## Client: everyone has left the raid we watch. (`spectating` stays until we're in the hideout: a raid scene still loading
## must not turn into one we play.)
@rpc("authority", "call_remote", "reliable")
func _watch_over() -> void:
	in_raid = false
	states.clear()
	watch_ended.emit()


## Client: back in our raid after a dropped connection (the server kept our place): carry on where we are.
@rpc("authority", "call_remote", "reliable")
func _raid_rejoined(time_left: float, raid_names: Dictionary, team: Array[int], raid_looks: Dictionary) -> void:
	_rejoin_until = 0.0
	in_raid = true
	raid_time_left = time_left
	names = raid_names
	teammates = team
	looks = raid_looks
	states.clear()
	states_time = 0.0
	ping_ms = -1
	_playing = false
	_ping_new = false
	_ping_left = 0.0
	_clock = NetClock.new()
	remote_parts.clear()
	remote_gear.clear()
	_sent_gear = []
	_sent_parts = ""   # (the server knows us by a new id now: tell it our gun again)
	rejoined.emit()


## Client: the raid we're about to load is one we were in already (our game was closed, 0.40.63).
@rpc("authority", "call_remote", "reliable")
func _raid_return(back: Dictionary) -> void:
	raid_return = back


@rpc("authority", "call_remote", "reliable")
func _health_left(hp: int) -> void:
	if in_online_raid():
		health_left.emit(hp)


## Client (PvP raids): our health and, when it changed, everything we carry: what we'd get back if our game closed.
func send_carrying(health: int, loadout: Dictionary) -> void:
	if in_online_raid() and signed_in():
		_carrying.rpc_id(1, health, loadout)


@rpc("any_peer", "call_remote", "reliable")
func _carrying(health: int, loadout: Dictionary) -> void:
	var peer := _sender("carry")
	if peer == 0 or accounts == null or not accounts.in_raid(peer) or _settled.has(peer):
		return
	if not loadout.is_empty() and not OnlineProfile.loadout_ok(loadout):
		_caught(peer, "bad_data", "carrying")
		return
	if loadout.is_empty():
		if not _live.has(peer):
			return
		loadout = _live[peer][0]
	_live[peer] = [loadout, clampi(health, 0, MAX_HEALTH)]


## Client: someone in our raid came back on a new connection: their name, look and team under their new id.
@rpc("authority", "call_remote", "reliable")
func _raid_roster(raid_names: Dictionary, team: Array[int], raid_looks: Dictionary) -> void:
	if in_raid:
		names = raid_names
		teammates = team
		looks = raid_looks


## Server: sends a hit to a player and remembers who it was from, for their report of what it did.
## `about`: what we reckon it does (`_hurt`), shown to the shooter if that report is long in coming.
func _send_hit(victim: int, amount: int, from: Vector3, headshot: bool, attacker: int, pos: Vector3, burst := -1, head_part := -1, about := 0) -> void:
	var queue: Array = _hits_out.get(victim, [])
	queue.append([attacker, headshot, pos, about, _now()])
	if queue.size() > 32:
		queue.pop_front()
	_hits_out[victim] = queue
	_hit.rpc_id(victim, amount, from, headshot, burst, head_part)


@rpc("authority", "call_remote", "reliable")
func _hit(amount: int, from: Vector3, headshot: bool, burst: int, head_part: int) -> void:
	if in_online_raid():
		got_hit.emit(amount, from, headshot, burst, head_part)


## Client: what the last hit the server sent really did here (after armor; 0 if none). Every hit gets a report,
## in order, so the server can match them up.
func report_damage(dealt: int) -> void:
	if in_online_raid():
		_damage_taken.rpc_id(1, dealt)


## Server: a player says what a hit did to them; the player who shot gets it for their damage number.
@rpc("any_peer", "call_remote", "reliable")
func _damage_taken(dealt: int) -> void:
	var victim := _sender("report")
	var queue: Array = _hits_out.get(victim, [])
	if victim == 0 or queue.is_empty():
		return
	var sent: Array = queue.pop_front()
	var attacker: int = sent[0]
	if attacker != 0 and dealt > 0 and _peer_open(attacker):
		_damage_shown.rpc_id(attacker, clampi(dealt, 0, 999), sent[1], sent[2])


## Server: the damage numbers of hits whose victim hasn't said what they did after NUMBER_WAIT (a slow connection, or gone:
## `all` shows the rest at once): the shooter gets ours. The entry stays, so the reports still match up, but shows nothing more.
func _late_numbers(victim: int, all := false) -> void:
	for sent: Array in _hits_out.get(victim, []):
		if sent[0] != 0 and (all or _now() - float(sent[4]) > NUMBER_WAIT):
			if int(sent[3]) > 0 and _peer_open(sent[0]):
				_damage_shown.rpc_id(sent[0], clampi(sent[3], 0, 999), sent[1], sent[2])
			sent[0] = 0


@rpc("authority", "call_remote", "reliable")
func _damage_shown(amount: int, headshot: bool, pos: Vector3) -> void:
	if in_online_raid():
		damage_shown.emit(amount, headshot, pos)


@rpc("authority", "call_remote", "reliable")
func _hit_confirmed(headshot: bool, amount: int, pos: Vector3) -> void:
	if in_online_raid():
		shot_confirmed.emit(headshot, amount, pos)


@rpc("authority", "call_remote", "reliable")
func _kill_confirmed(target: String) -> void:
	if in_online_raid():
		kill_confirmed.emit(target)


@rpc("authority", "call_remote", "reliable")
func _bashed(amount: int, from: Vector3, shove: float, aim_block: float) -> void:
	if in_online_raid():
		bashed.emit(amount, from, shove, aim_block)


@rpc("authority", "call_remote", "reliable")
func _container_contents(id: String, data: Array) -> void:
	if in_online_raid():
		container_opened.emit(id, data)


@rpc("authority", "call_remote", "reliable")
func _container_busy(id: String) -> void:
	if in_online_raid():
		container_busy.emit(id)


@rpc("authority", "call_remote", "reliable")
func _bag(id: String, pos: Vector3, yaw: float, title: String, search: float) -> void:
	if in_online_raid():
		bag_spawned.emit(id, pos, yaw, title, search)


@rpc("authority", "call_remote", "reliable")
func _ground_item(id: String, pos: Vector3, yaw: float, data: Array) -> void:
	if in_online_raid():
		ground_item_seen.emit(id, pos, yaw, data)


@rpc("authority", "call_remote", "reliable")
func _ground_no(id: String, before: Array, after: Array) -> void:
	if in_online_raid():
		ground_refused.emit(id, before, after)


@rpc("authority", "call_remote", "reliable")
func _bag_gone(id: String) -> void:
	if in_online_raid():
		bag_removed.emit(id)


@rpc("authority", "call_remote", "unreliable")
func _player_fired(peer: int, from: Vector3, end: Vector3, weapon: String, suppressed: bool) -> void:
	if in_online_raid():
		player_fired.emit(peer, from, end, weapon, suppressed)


@rpc("authority", "call_remote", "reliable")
func _grenade_seen(from: Vector3, vel: Vector3) -> void:
	if in_online_raid():
		grenade_seen.emit(from, vel)


@rpc("authority", "call_remote", "reliable")
func _door_open(id: String) -> void:
	if in_online_raid():
		door_opened.emit(id)


@rpc("authority", "call_remote", "reliable")
func _kill_feed_line(killer: String, victim: String, mine: bool, ours: bool) -> void:
	if in_online_raid():
		kill_feed.emit(killer, victim, mine, ours)


@rpc("authority", "call_remote", "reliable")
func _window_broke(pane: int) -> void:
	if in_online_raid():
		window_broken.emit(pane)


@rpc("authority", "call_remote", "reliable")
func _door_state(id: String, state: int) -> void:
	if in_online_raid():
		door_state.emit(id, state)


@rpc("authority", "call_remote", "reliable")
func _lid_moved(id: String, open: bool) -> void:
	if in_online_raid():
		lid_moved.emit(id, open)


@rpc("authority", "call_remote", "reliable")
func _revive_state(on: bool) -> void:
	if in_online_raid():
		revive_changed.emit(on)


@rpc("authority", "call_remote", "reliable")
func _revived() -> void:
	if in_online_raid():
		revived.emit()


@rpc("authority", "call_remote", "reliable")
func _enemy_event(id: int, kind: String, pos: Vector3) -> void:
	if in_online_raid():
		enemy_event.emit(id, kind, pos)


@rpc("authority", "call_remote", "unreliable_ordered")
func _states(all: Dictionary, times: Dictionary, server_time: float, enemy_list: PackedByteArray) -> void:
	if not in_online_raid():
		return
	enemies = []
	_enemies_packed = enemy_list
	enemies_msec = Time.get_ticks_msec()
	_clock.got(server_time, _now(), _stood_still())
	states_time = server_time
	state_times = times
	states = all.duplicate()
	states.erase(multiplayer.get_unique_id())
	states_msec = Time.get_ticks_msec()


func _log(text: String) -> void:
	print("[server] ", text)
