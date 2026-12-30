class_name RaidWorld
extends SubViewport
## One online raid's copy of the map on the server, in its own physics world (so several raids never touch),
## plus a short history of where every player in it was. The server checks shots here: walls block bullets,
## and a shot is tested against where the targets were on the shooter's screen when they fired (lag
## compensation), so what looked like a hit counts.
## It also runs the raid's AI (0.7.8): the scav spawner and navigation, with a proxy body for every player (the
## player scene in proxy mode) so scavs can see, hear, shoot and bash them. What scavs do to a proxy is passed on to
## that player's game; what scavs look like and do is sent to everyone in the raid (Network).
## Loaded at runtime by path, and no Player/Scav types here: the server autoload mustn't depend on scripts that
## preload sounds (a fresh project import would fail).

const RAID_SCENE := "res://scenes/main.tscn"
## The map pieces the server needs (solid things). Everything else in the raid scene is for players' screens.
## (PlayerSpawns since 0.36.2: AI PMCs start at the player spawn points nobody took.)
const KEEP := ["Level", "Loot", "Navigation", "EnemySpawner", "KeyDoors", "Doors", "Extracts", "PlayerSpawns"]
const PLAYER_SCENE := "res://scenes/player.tscn"
## The AI PMC (0.36.2) and the raid script whose spawn_position the players' games use (loaded by path, see the top).
const BOT_SCENE := "res://scenes/pmc_ai.tscn"
const BLOXOV_SCENE := "res://scenes/bloxov_ai.tscn"
const RAID_SCRIPT := "res://scripts/raid.gd"
## Seconds of position history kept per player, and the furthest back a shot is checked.
const HISTORY := 1.0
const MAX_REWIND := 0.5

## peer -> Array of [server seconds, state], oldest first.
var history := {}
## Scav/Raider instance id -> Array of [server seconds, position, yaw], oldest first (0.15.28): where each AI was
## when the server sent it to the players, so shots at AI are checked where the shooter saw them (like players).
var enemy_history := {}
## peer -> that player's proxy body (player.tscn in proxy mode).
var proxies := {}
## The raid scene's root inside this world (scavs and loot bags are added under it).
var raid: Node

## A scav hurt or bashed a player: Network passes it on to their game.
signal player_hit(peer: int, amount: int, from: Vector3, head: bool, burst: int)
## An AI threw a grenade (Bloxov, 0.40.60): the players' games show it.
signal ai_grenade(from: Vector3, vel: Vector3)
signal player_bashed(peer: int, amount: int, from: Vector3, shove: float, aim_block: float)
## Something a scav did that everyone in the raid should see/hear: kind is "fired" (pos = where the shot ended),
## "bark:<callout>", "bash" or "died" (pos = where).
signal enemy_event(id: int, kind: String, pos: Vector3)
## An AI PMC was killed by another AI's hit (0.36.10, AI against AI): `bot` its name, `killer` the AI PMC that killed
## it, or what kind of AI did (KillNames, 0.40.51; "" if it is gone), `player` the real player who hurt it in the last BOT_CREDIT_WINDOW s
## (0 = none). Network gives the kill feed line and credit a player killed that way would give.
signal bot_killed_by_ai(bot: String, killer: String, player: int)
## Loot (0.7.9): a bag appeared (a body, dropped items) or went (emptied). Network tells everyone in the raid.
signal bag_spawned(id: String, pos: Vector3, yaw: float, title: String, search: float)
signal bag_removed(id: String)
## A dropped item (GroundItem) appeared, or someone took some of it (then `peer` is who, and knows): `data` is its stack.
signal ground_item(id: String, pos: Vector3, yaw: float, data: Array, peer: int)
## A key door was unlocked (0.14.0): Network tells everyone in the raid.
signal door_opened(id: String)
## A map switch was thrown (0.33.8, Riptide's sub bay power): its switch_id.
signal switch_thrown(id: String)
## A window pane broke (0.18.8; a player's or an AI's shot, or someone pushing through): its number in the map's BoxMap `window_panes`.
signal window_broken(pane: int)
## A door swung open (1, -1) or shut (0) (0.17): a player asked, or the AI walked up to it. Network tells the raid.
signal door_changed(id: String, state: int)
## A container with a lid (a dropped backpack, 0.17.10) was opened or shut: everyone sees the lid move.
signal lid_moved(id: String, open: bool)

## Loot containers are shared: their contents live here, and one player at a time has one open
## (container id -> peer). Ids are the container's node name: "Crate3" under Loot, or "Bag12" for bags.
var locks := {}
var _next_bag := 1
## AI PMCs in this raid (0.36.2): instance id -> its name (BotNames). Kept after one dies, for the kill feed.
var bots := {}
## Set on an AI PMC (0.36.7) that left the raid through an extract: no body, no kill feed line, no death sound.
const BOT_LEFT := &"left_raid"
## Set on a container an AI PMC opened (0.36.7): its lid stays open until a player opens and shuts it.
const BOT_LID := &"bot_lid"
## peer -> [the name of the AI that last hurt them, server seconds]: who the kill feed names if they die. An AI PMC has
## its own name, any other AI its kind's (KillNames, 0.40.51: the feed used to say "Bloxov" for all of those).
var _bot_hits := {}
## The AI whose grenade is hurting a player right now (`_note_ai_hit`), "" = nobody's.
var _grenade_by := ""
## AI PMC instance id -> [the real player who last hurt it, server seconds] (0.36.10): finished off by an AI within
## BOT_CREDIT_WINDOW s, that player gets the kill, as for a player another player hurt (Network's 10 s).
var _bot_player_hits := {}
const BOT_CREDIT_WINDOW := 10.0


func _init() -> void:
	own_world_3d = true
	# Nothing is drawn: it only exists for its physics.
	disable_3d = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	size = Vector2i(2, 2)


func _ready() -> void:
	raid = (load(RAID_SCENE) as PackedScene).instantiate()
	for child in raid.get_children():
		if not KEEP.has(String(child.name)):
			raid.remove_child(child)
			child.free()
	raid.child_entered_tree.connect(_on_raid_child)
	add_child(raid)
	# Extracts that wait for a switch start shut (0.33.8; on a player's game Raid does this, but it isn't kept here).
	var zones := raid.get_node_or_null("Extracts")
	if zones != null:
		for zone in zones.get_children():
			if String(zone.get("needs_power")) != "":
				zone.call("set_open", false)
	# Every pane broken here goes to the raid: a player's, and the AI's shots' (those broke only on the server, so the
	# players' games kept the glass whole, and a player breaking it later was never passed on to the others).
	var blocks := raid.get_node_or_null("Level/Blocks")   # untyped: no BoxMap type here (see the top)
	if blocks != null and blocks.has_signal("window_broken"):
		blocks.connect("window_broken", func(pane: int) -> void: window_broken.emit(pane))
	var doors := raid.get_node_or_null("Doors")
	if doors != null:
		for door in doors.get_children():
			if door.has_signal("changed"):
				var id := String(door.name)
				door.changed.connect(func(state: int) -> void: door_changed.emit(id, state))


## Every scav the spawner adds: pass its events on. Every bag (scav bodies): name it and announce it.
func _on_raid_child(node: Node) -> void:
	if node is LootContainer:
		_announce_bag.call_deferred(node)
		return
	if not node.has_signal("fired"):
		return
	var id := node.get_instance_id()
	node.fired.connect(func(end: Vector3) -> void: enemy_event.emit(id, "fired", end))
	node.barked.connect(func(kind: String) -> void: enemy_event.emit(id, "bark:" + kind, Vector3.ZERO))
	node.bash_started.connect(func() -> void: enemy_event.emit(id, "bash", Vector3.ZERO))
	node.tree_exiting.connect(func() -> void:
		# An AI PMC that left through an extract (0.36.7) goes quietly: "left" (no pop, no sound), not "died".
		if node.has_meta(BOT_LEFT):
			bots.erase(id)
			enemy_event.emit(id, "left", node.global_position)
		else:
			enemy_event.emit(id, "died", node.global_position)
			var killer := int(node.get("killer_ai_id"))
			if killer != 0 and bots.has(id):
				bot_killed_by_ai.emit(String(bots[id]), _ai_name(instance_from_id(killer) as Node), _bot_credit(id))
		_bot_player_hits.erase(id))


func _announce_bag(bag: LootContainer) -> void:
	if not is_instance_valid(bag):
		return
	bag.name = "Bag%d" % _next_bag
	_next_bag += 1
	if bag is GroundItem:
		ground_item.emit(String(bag.name), bag.global_position, bag.rotation.y, (bag as GroundItem).synced, 0)
		return
	bag_spawned.emit(String(bag.name), bag.global_position, bag.rotation.y, bag.display_name, bag.search_time)


# What a player who was still loading, or away, missed (Network._catch_up).

## Every bag lying about in the raid (the ones already announced: they have their "Bag12" name).
func bags() -> Array[LootContainer]:
	var list: Array[LootContainer] = []
	for i in range(1, _next_bag):
		var bag := raid.get_node_or_null("Bag%d" % i) as LootContainer
		if bag != null and not bag.is_queued_for_deletion():
			list.append(bag)
	return list


## The ids of the bags that have been emptied.
func gone_bags() -> Array[String]:
	var list: Array[String] = []
	for i in range(1, _next_bag):
		var bag := raid.get_node_or_null("Bag%d" % i)
		if bag == null or bag.is_queued_for_deletion():
			list.append("Bag%d" % i)
	return list


## The key doors that have been unlocked (their node names).
func open_key_doors() -> Array[String]:
	var list: Array[String] = []
	var doors := raid.get_node_or_null("KeyDoors")
	if doors != null:
		for door in doors.get_children():
			if door.get("is_open"):
				list.append(String(door.name))
	return list


## Every door's state (node name -> 1, -1 or 0).
func door_states() -> Dictionary:
	var states := {}
	var doors := raid.get_node_or_null("Doors")
	if doors != null:
		for door in doors.get_children():
			if door.has_signal("changed"):
				states[String(door.name)] = int(door.get("state"))
	return states


## The window panes that have been broken (numbers, as `window_broken`).
func broken_windows() -> Array[int]:
	var list: Array[int] = []
	var blocks := raid.get_node_or_null("Level/Blocks")   # untyped: no BoxMap type here (see the top)
	if blocks != null and blocks.has_method("pane_whole"):
		for i: int in blocks.call("panes"):
			if not blocks.call("pane_whole", i):
				list.append(i)
	return list


## A shared container by id, or null.
func container(id: String) -> LootContainer:
	if id.is_empty() or id.contains("/") or id.contains(".."):
		return null
	var node := raid.get_node_or_null("Loot/" + id)
	if node == null:
		node = raid.get_node_or_null(id)
	return node as LootContainer if not node is GroundItem else null   # (those aren't opened: change_ground)


## A dropped item by id, or null.
func item_on_ground(id: String) -> GroundItem:
	if id.is_empty() or id.contains("/") or id.contains(".."):
		return null
	var item := raid.get_node_or_null(id) as GroundItem
	return item if item != null and not item.is_queued_for_deletion() else null


## Things a player dropped (stack data): each lies on the ground in front of them as itself (0.40.91).
func drop_items(feet: Vector3, forward: Vector3, data: Array) -> void:
	for entry in data:
		var stack := GridInventory.data_stack(entry)
		if stack != null:
			GroundItem.lay(raid, GroundItem.spot_for(raid, feet, forward, stack.id), stack)


## A player took some or all of dropped item `item`, or changed it: from `before` to `after` (GroundItem.data_of; [] =
## all taken). `carried`: what they carry, updated. Returns "" if it's done, "late" if it isn't as they saw it any more
## (someone was quicker), or the id of a thing they put on it without having it.
func change_ground(peer: int, item: GroundItem, before: Array, after: Array, carried: Dictionary) -> String:
	if before != item.synced:
		return "late"
	var now := GridInventory.data_stack(after) if not after.is_empty() else null
	if not after.is_empty() and (now == null or now.id != item.stack.id):
		return "late"
	var next := GridInventory.data_stack(item.synced)
	if now != null:
		next.count = now.count
		GroundItem.copy_changes(now, next)
		next.found = next.found and now.found
	var next_data := GroundItem.data_of(next) if now != null else []
	var made_up := NetGuard.move_items(carried, NetGuard.count_stacks([item.synced], {}), NetGuard.count_stacks([next_data], {}))
	if made_up != "":
		return made_up
	var id := String(item.name)
	if now == null:
		item.queue_free()
		bag_removed.emit(id)
	else:
		item.update(next_data)
		ground_item.emit(id, item.global_position, item.rotation.y, item.synced, peer)
	return ""


## A player opens a container: its contents if they get it, or null if someone else has it open.
func open_container(peer: int, id: String) -> Variant:
	var box := container(id)
	if box == null or (locks.has(id) and locks[id] != peer):
		return null
	close_containers(peer)
	locks[id] = peer
	if box.has_method("has_lid") and box.has_lid():
		lid_moved.emit(id, true)
	return box.net_data()


## True if a player has container `id` open right now (an AI PMC doesn't take from it then, 0.36.7).
func is_open_by_player(id: String) -> bool:
	return locks.has(id)


## An AI PMC (0.36.7) opened `box`'s lid and left it open: everyone in the raid sees it.
func bot_opened_lid(box: LootContainer) -> void:
	box.set_meta(BOT_LID, true)
	if box.has_method("has_lid") and box.has_lid():
		lid_moved.emit(String(box.name), true)


## The player who has it open moved things around: store the new contents (an emptied bag goes away).
func update_container(peer: int, id: String, data: Array) -> void:
	var box := container(id)
	if box == null or locks.get(id) != peer:
		return
	box.load_net_data(data)
	if box.remove_when_empty and box.is_empty():
		locks.erase(id)
		box.queue_free()
		bag_removed.emit(id)


## Lets go of whatever this player has open (closed it, walked off, died, left).
func close_containers(peer: int) -> void:
	for id in locks.keys():
		if locks[id] == peer:
			locks.erase(id)
			var box := container(id)
			if box != null and box.has_method("has_lid") and box.has_lid() and not box.has_meta(BOT_LID):
				lid_moved.emit(id, false)


## A player unlocked key door `id` (a node under KeyDoors): open it here (shots and the AI's bodies pass) and
## tell the raid. Untyped: no KeyDoor type here (see the top).
func open_door(id: String) -> void:
	if id.is_empty() or id.contains("/") or id.contains(".."):
		return
	var door := raid.get_node_or_null("KeyDoors/" + id)
	if door == null or not door.has_method("open") or door.get("is_open"):
		return
	door.call("open")
	door_opened.emit(id)


## The extract a player standing at `pos` (feet) is in: [its node name, its extract_time], or [] for none
## (0.25.2: the server checks a player who says they extracted really stood in one long enough).
## The map switches (MapSwitch) of this raid.
func switches() -> Array:
	return raid.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.has_method(&"power_on"))


## A player threw switch `id` from `from` (0.33.8): if they're at it and it's still off, it goes on here (extracts
## open, the scavs hear the alarm) and for everyone in the raid.
func throw_switch(id: String, from: Vector3) -> void:
	for node: Node3D in switches():
		if String(node.get("switch_id")) == id and not node.get("used") and node.global_position.distance_to(from) < 6.0:
			node.call("power_on")
			switch_thrown.emit(id)


func extract_at(pos: Vector3) -> Array:
	var zones := raid.get_node_or_null("Extracts")
	if zones == null:
		return []
	for zone in zones.get_children():
		var shape := zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			continue
		if String(zone.get("needs_power")) != "" and not zone.get("is_open"):
			continue   # (0.33.8) still waiting for its switch: nobody extracts here yet
		var size := (shape.shape as BoxShape3D).size + Vector3(1.0, 2.0, 1.0)   # (a little slack for lag)
		var local := shape.global_transform.affine_inverse() * (pos + Vector3(0, 0.9, 0))
		if AABB(-size * 0.5, size).has_point(local):
			return [String(zone.name), float(zone.get("extract_time"))]
	return []


## The key key door `id` needs ("" if there's no such door, or it's open already).
func door_key(id: String) -> String:
	if id.is_empty() or id.contains("/") or id.contains(".."):
		return ""
	var door := raid.get_node_or_null("KeyDoors/" + id)
	if door == null or door.get("is_open") or not door.get("key") is String:
		return ""
	return door.get("key")


## A player broke window pane `pane` (0.18.8): break it in this raid's map too, and tell the raid.
func break_window(pane: int) -> void:
	var blocks := raid.get_node_or_null("Level/Blocks")   # untyped: no BoxMap type here (see the top)
	if blocks != null and blocks.has_method("break_pane"):
		blocks.call("break_pane", pane, true)   # (its signal tells the raid)


## A player opened or shut door `id` (a node under Doors). Untyped: no Door type here (see the top).
func set_door(id: String, state: int) -> void:
	if id.is_empty() or id.contains("/") or id.contains(".."):
		return
	var door := raid.get_node_or_null("Doors/" + id)
	if door != null and door.has_method("set_state"):
		var was: int = door.get("state")
		door.call("set_state", clampi(state, -1, 1))
		if int(door.get("state")) != was:
			quiet_noise((door as Node3D).global_position, Network.QUIET_NOISES[Network.NOISE_DOOR])


## A player's quieter noise (0.39.21: a reload, a heal, a door) that only this raid's AI PMCs hear, `reach` m at most.
func quiet_noise(pos: Vector3, reach: float) -> void:
	RaidScope.call_all(raid, &"pmc_bots", &"hear_player_noise", [pos, reach])


## A player threw a grenade: this raid's copy flies and does the damage (to the AI, and to players through their
## proxies). Loaded by path: no Grenade type here (see the top).
## `on_kill(target, ai)`: an AI it killed (by its scene name, and the AI), for the thrower's quests and the kill feed.
## `on_hurt(peer, ai)`: a player (else 0) or an AI (else null) it's about to hurt.
func throw_grenade(from: Vector3, vel: Vector3, on_kill := Callable(), on_hurt := Callable()) -> void:
	var grenade: Node = (load("res://scripts/grenade.gd") as GDScript).call("spawn", raid, from, vel, true)
	grenade.set("on_kill", on_kill)
	if on_hurt.is_valid():
		grenade.set("on_hurt", func(target: Node) -> void:
			var peer: Variant = proxies.find_key(target)
			on_hurt.call(int(peer) if peer != null else 0, target if peer == null else null))


## An AI threw a grenade (0.40.60): this copy does the damage, the players see it, and the kill feed names the thrower.
func ai_throws_grenade(thrower: Node3D, from: Vector3, vel: Vector3) -> void:
	var who := _ai_name(thrower)
	var grenade: Node = (load("res://scripts/grenade.gd") as GDScript).call("spawn", raid, from, vel, true)
	grenade.set("thrower", thrower)
	grenade.set("on_hurt", func(target: Node) -> void:
		if proxies.find_key(target) != null:
			_grenade_by = who)
	ai_grenade.emit(from, vel)


## A dead player's body at `pos`, with its gear slots.
## `pack`: the body's backpack contents (stack data, 0.38.9).
func drop_body(pos: Vector3, title: String, data: Array, pack := []) -> void:
	var contents := []
	for entry in data:
		var stack := GridInventory.data_stack(entry)
		if stack != null:
			contents.append(stack)
	var pack_contents := []
	for entry in pack:
		var stack := GridInventory.data_stack(entry)
		if stack != null:
			pack_contents.append(stack)
	if contents.is_empty() and pack_contents.is_empty():
		return
	LootContainer.spawn_bag(raid, pos, title, contents, 0.0, true, pack_contents)


## A bot's start point counts the AI spawn spots this close to it (0.36.5), and only points at most BOT_CALM_SLACK
## busier than the calmest free one are used.
const BOT_CALM_RANGE := 60.0
const BOT_CALM_SLACK := 2


## How close to the widest spread a pick may be (spread_points): 2 or 3 squads have room to spare, so more spreads will
## do and starts are harder to guess; with 4 or more the points are nearly all taken and only the widest are good enough.
const SPREAD_SHARE := 0.8
const SPREAD_SHARE_FULL := 0.9


## Real squads start well apart (owner, 2026-12-30: "make sure game picks them properly"): Matchmaker.spawn_slots deals
## the slots out blind, so two squads could get neighbouring points on an empty map. Swaps each squad's slot in `spawns`
## (peer -> [slot, place]) for one whose point is far from the others'. Only the server needs this: a slot still means
## the same point on every machine (Raid.spawn_position). `roll` is the server's own dice, not the raid's seed: players'
## games know the seed, and could work out where everyone starts from it.
func spread_spawns(spawns: Dictionary, seed_value: int, roll: int) -> Dictionary:
	var holder := raid.get_node_or_null("PlayerSpawns")
	var slots: Array[int] = []
	for spawn: Array in spawns.values():
		if not slots.has(int(spawn[0])):
			slots.append(int(spawn[0]))
	if holder == null or slots.size() < 2 or slots.size() > holder.get_child_count():
		return spawns   # (a lone squad gets any point; more squads than points share them, as before)
	var points := holder.get_children()
	var raid_script: Script = load(RAID_SCRIPT)
	var spots: Array[Vector2] = []
	for slot in points.size():
		var at: Vector3 = raid_script.call("spawn_position", points, slot, 0, seed_value)
		spots.append(Vector2(at.x, at.z))
	slots.sort()
	var picked := spread_points(spots, slots.size(), roll)
	var result := {}
	for peer: Variant in spawns:
		result[peer] = [picked[slots.find(int(spawns[peer][0]))], spawns[peer][1]]
	return result


## `count` of `spots` (their indexes), far from each other: the first is any of them, all as likely, so every point
## stays in use; the rest are a random one of the groups whose closest two are nearly as far apart as they can be
## with that first one (SPREAD_SHARE), at least two groups to choose from.
static func spread_points(spots: Array[Vector2], count: int, roll: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var groups: Array = [[rng.randi_range(0, spots.size() - 1)]]
	var gaps: Array[float] = [INF]   # (each group's closest two)
	for n in count - 1:
		var next: Array = []
		var next_gaps: Array[float] = []
		for g in groups.size():
			var group: Array = groups[g]
			# (in order after the first, so each group comes up once)
			for i in range(0 if group.size() == 1 else int(group[-1]) + 1, spots.size()):
				if i == group[0]:
					continue
				var gap := gaps[g]
				for j: int in group:
					gap = minf(gap, spots[i].distance_to(spots[j]))
				next.append(group + [i])
				next_gaps.append(gap)
		groups = next
		gaps = next_gaps
	var enough: float = gaps.max() * (SPREAD_SHARE if count <= 3 else SPREAD_SHARE_FULL)
	# (never only one group to choose from, or the same starts would come up raid after raid: the next best join in)
	var below := gaps.filter(func(gap: float) -> bool: return gap < enough)
	if gaps.size() - below.size() == 1 and not below.is_empty():
		enough = below.max()
	var good: Array = []
	for g in groups.size():
		if gaps[g] >= enough:
			good.append(groups[g])
	var result: Array[int] = []
	result.assign(good[rng.randi_range(0, good.size() - 1)])
	return result


## Where the raid's real squads will start (their Matchmaker spawn slots), told to the AI spawner before its AI comes
## in (0.38.10): the AI used to be placed before any player was in this world, so it never kept away from them.
func set_player_starts(slots: Array, seed_value: int) -> void:
	var spawns := raid.get_node_or_null("PlayerSpawns")
	var spawner := raid.get_node_or_null("EnemySpawner")
	if spawns == null or spawns.get_child_count() == 0 or spawner == null:
		return
	var raid_script: Script = load(RAID_SCRIPT)
	var starts: Array[Vector3] = []
	for slot: Variant in slots:
		starts.append(raid_script.call("spawn_position", spawns.get_children(), int(slot), 0, seed_value))
	spawner.set("player_starts", starts)


## AI PMCs for this raid (0.36.2, owner: always alone, far from players, never told where one is): `count` bots,
## each at the free player spawn point farthest from every real squad's (`real_slots`, Matchmaker.spawn_slots), the
## same points the players' games turn those slots into (Raid.spawn_position, the raid's `seed_value`). Each gets a
## name from BotNames that none of `taken` (the real players' names) has. Returns the bots.
## `raid_length` (0.36.7): the raid's full length in seconds, for each bot's leave time (0 = the 600 s default).
func spawn_bots(count: int, seed_value: int, real_slots: Array, taken: Array, raid_length := 0.0) -> Array[Node]:
	var made: Array[Node] = []
	var spawns := raid.get_node_or_null("PlayerSpawns")
	if count <= 0 or spawns == null or spawns.get_child_count() == 0:
		return made
	var points := spawns.get_children()
	var raid_script: Script = load(RAID_SCRIPT)
	var at := func(slot: int) -> Vector3: return raid_script.call("spawn_position", points, slot, 0, seed_value)
	var real: Array[Vector3] = []
	var used := {}
	for slot: Variant in real_slots:
		real.append(at.call(int(slot)))
		used[posmod(int(slot), points.size())] = true
	var names := BotNames.pick(count, seed_value, taken)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spawner := raid.get_node_or_null("EnemySpawner")
	var scene: PackedScene = load(BOT_SCENE)
	# How busy each point is: the AI's own spawn spots within BOT_CALM_RANGE m (0.36.5: a bot starting among a zone's
	# AI can't keep away from them). Only the calmest points (within BOT_CALM_SLACK of the calmest free one) are used.
	var busy := {}
	for slot in points.size():
		var spot: Vector3 = at.call(slot)
		var n := 0
		if spawner != null:
			for marker in spawner.get_children():
				if marker is Marker3D and (marker as Marker3D).global_position.distance_to(spot) < BOT_CALM_RANGE:
					n += 1
		busy[slot] = n
	var bloxov := BotNames.bloxov_in_raid(seed_value)   # (0.40.60: he takes the first bot's place, the farthest from the players)
	for i in count:
		# The free point farthest from the nearest real squad (with nobody real: any free one, by the seed).
		var best := -1
		var best_distance := -1.0
		var free: Array[int] = []
		for slot in points.size():
			if not used.has(slot):
				free.append(slot)
		var calmest := 1 << 30
		for slot in free:
			calmest = mini(calmest, busy[slot])
		free = free.filter(func(slot: int) -> bool: return busy[slot] <= calmest + BOT_CALM_SLACK)
		if real.is_empty() and not free.is_empty():
			best = free[rng.randi_range(0, free.size() - 1)]
		for slot in free:
			var spot: Vector3 = at.call(slot)
			var nearest := INF
			for pos in real:
				nearest = minf(nearest, Vector2(spot.x - pos.x, spot.z - pos.z).length())
			if nearest > best_distance:
				best_distance = nearest
				best = slot
		var pos: Vector3
		if best < 0:
			# (more squads than points: a used point, further along its row, as squads share one)
			pos = raid_script.call("spawn_position", points, points.size() + i, 0, seed_value)
		else:
			used[best] = true
			pos = at.call(best)
		var is_bloxov := bloxov and i == 0
		var bot := (load(BLOXOV_SCENE) as PackedScene).instantiate() if is_bloxov else scene.instantiate()
		bot.set("bot_name", BotNames.BLOXOV if is_bloxov else (names[i] if i < names.size() else "PMC"))
		bot.set("raid_length", raid_length)
		bot.set("leave_seed", seed_value * 31 + i + 1)   # (its own roll of when it leaves, seeded by the raid)
		bot.set("leave_slot", posmod(seed_value + i, count))   # (each in its own share of the time, PmcAI.STAY_MIN)
		bot.set("leave_slots", count)
		raid.add_child(bot)
		(bot as Node3D).global_position = spawner.call("on_floor", pos) if spawner != null else pos
		(bot as Node3D).rotation.y = rng.randf() * TAU
		bot.set("_wander_time", rng.randf_range(0.0, 8.0))
		bots[bot.get_instance_id()] = String(bot.get("bot_name"))
		made.append(bot)
	return made


## The AI PMC's name, or "" if `node` isn't one of this raid's.
func bot_name_of(node: Object) -> String:
	return String(bots.get(node.get_instance_id(), "")) if node != null else ""


## The AI that last hurt `peer`, if that was within `window` seconds: its name in the kill feed ("" = none).
func bot_killer(peer: int, window: float) -> String:
	var hit: Array = _bot_hits.get(peer, [])
	if hit.is_empty() or Time.get_ticks_msec() / 1000.0 - float(hit[1]) > window:
		return ""
	return String(hit[0])


## A real player hurt `node` (Network, 0.36.10): remembered if it's an AI PMC, for the kill if an AI finishes it off.
func note_player_hit(node: Object, peer: int) -> void:
	if node != null and bots.has(node.get_instance_id()):
		_bot_player_hits[node.get_instance_id()] = [peer, Time.get_ticks_msec() / 1000.0]


## The real player who hurt AI PMC `id` within BOT_CREDIT_WINDOW s (0 = none).
func _bot_credit(id: int) -> int:
	var hit: Array = _bot_player_hits.get(id, [])
	if hit.is_empty() or Time.get_ticks_msec() / 1000.0 - float(hit[1]) > BOT_CREDIT_WINDOW:
		return 0
	return int(hit[0])


## An AI's name in the kill feed: an AI PMC's own, or its kind ("Scav", "Raijin").
func _ai_name(ai: Node) -> String:
	if ai == null or not is_instance_valid(ai):
		return ""
	return String(bots[ai.get_instance_id()]) if bots.has(ai.get_instance_id()) else KillNames.of_ai(ai)


## An AI hurt or bashed `peer` from `from` (where it stood): remembers its name, or forgets the last one if no AI is there.
func _note_ai_hit(peer: int, from: Vector3) -> void:
	if _grenade_by != "":
		_bot_hits[peer] = [_grenade_by, Time.get_ticks_msec() / 1000.0]
		_grenade_by = ""
		return
	var closest: Node3D = null
	var best := 0.5
	for node in RaidScope.nodes(raid, &"enemies"):
		var ai := node as Node3D
		if ai != null and ai.global_position.distance_to(from) < best:
			best = ai.global_position.distance_to(from)
			closest = ai
	if closest != null:
		_bot_hits[peer] = [_ai_name(closest), Time.get_ticks_msec() / 1000.0]
	else:
		_bot_hits.erase(peer)


## Every living scav/Raider/sniper/bot: [id, kind (Scav.net_kind, NetRaid.ENEMY_SCENES), net_capture(), gun (AILoadouts.NET_GUNS)].
func enemy_states() -> Array:
	var list := []
	for enemy in RaidScope.nodes(raid, &"enemies"):
		if enemy.has_method("net_capture"):
			list.append([enemy.get_instance_id(), enemy.net_kind, enemy.net_capture(), AILoadouts.NET_GUNS.find(enemy.carried_gun)])
	return list


## Remembers a player's state at server time `now`.
func record(peer: int, state: Array, now: float) -> void:
	if not history.has(peer):
		history[peer] = []
	var list: Array = history[peer]
	if not list.is_empty() and now <= list[-1][0]:
		return   # (nothing new from them since)
	list.append([now, state])
	while list.size() > 2 and list[0][0] < now - HISTORY:
		list.pop_front()


## Remembers where every AI is at server time `now` (called when the states go out to the players).
func record_enemies(now: float) -> void:
	var seen := {}
	for enemy in RaidScope.nodes(raid, &"enemies"):
		if not enemy.has_method("net_capture"):
			continue
		var id := enemy.get_instance_id()
		seen[id] = true
		if not enemy_history.has(id):
			enemy_history[id] = []
		var list: Array = enemy_history[id]
		list.append([now, (enemy as Node3D).global_position, (enemy as Node3D).rotation.y])
		while list.size() > 2 and list[0][0] < now - HISTORY:
			list.pop_front()
	for id in enemy_history.keys():
		if not seen.has(id):
			enemy_history.erase(id)


## Where an AI was at server time `time`: [position, yaw], or [] if unknown.
func enemy_at(id: int, time: float) -> Array:
	var list: Array = enemy_history.get(id, [])
	if list.is_empty():
		return []
	if time <= list[0][0]:
		return [list[0][1], list[0][2]]
	for i in range(list.size() - 1, -1, -1):
		if list[i][0] <= time:
			if i == list.size() - 1:
				return [list[i][1], list[i][2]]
			var a: Array = list[i]
			var b: Array = list[i + 1]
			var t: float = (time - a[0]) / maxf(b[0] - a[0], 0.0001)
			return [(a[1] as Vector3).lerp(b[1], t), lerp_angle(a[2], b[2], t)]
	return [list[-1][1], list[-1][2]]


func forget(peer: int) -> void:
	history.erase(peer)
	_bot_hits.erase(peer)
	close_containers(peer)
	if proxies.has(peer):
		proxies[peer].queue_free()
		proxies.erase(peer)


## Moves a player's proxy (makes one the first time).
func update_proxy(peer: int, state: Array) -> void:
	var body: Node = proxies.get(peer)
	if body == null:
		body = (load(PLAYER_SCENE) as PackedScene).instantiate()
		body.proxy = true
		body.name = "Proxy%d" % peer
		raid.add_child(body)
		body.global_position = state[0]
		body.health.damaged.connect(func(amount: int, from: Vector3) -> void:
			# The player's own game owns their health (and armor): pass the hit on, keep the proxy alive.
			body.health.current = body.health.max_health
			_note_ai_hit(peer, from)
			player_hit.emit(peer, amount, from, body.health.last_hit_head, body.last_hit_burst))
		body.bashed.connect(func(amount: int, from: Vector3, shove: float, block: float) -> void:
			_note_ai_hit(peer, from)
			player_bashed.emit(peer, amount, from, shove, block))
		proxies[peer] = body
	body.apply_net_state(state)


## A player fired from `from` (noise radius `noise`): scavs in this raid hear it, notice the threat, and the ones the
## shot passed close to turn toward it.
func shot_noise(from: Vector3, end: Vector3, noise: float, shooter_pos: Vector3, gunshot := true) -> void:
	for enemy in RaidScope.nodes(raid, &"enemies"):
		enemy.hear_noise(shooter_pos, noise, gunshot)
		enemy.notice_threat()
		var chest: Vector3 = enemy.global_position + Vector3(0, 1.2, 0)
		if Geometry3D.get_closest_point_to_segment(chest, from, end).distance_to(chest) <= enemy.near_miss_radius:
			enemy.notice_near_miss(shooter_pos)


## Where the segment from..to first enters an AI's box shapes (its CollisionShape3D children) with its feet at
## `feet`: {} for a miss, else {distance, headshot (the HeadShape)}.
static func _box_trace(body: Node3D, feet: Transform3D, from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape == null or shape.disabled or not shape.shape is BoxShape3D:
			continue
		var xf := feet * shape.transform
		var inv := xf.affine_inverse()
		var size := (shape.shape as BoxShape3D).size
		var hit: Variant = AABB(-size * 0.5, size).intersects_segment(inv * from, inv * to)
		if hit != null:
			var distance := from.distance_to(xf * (hit as Vector3))
			if best.is_empty() or distance < best["distance"]:
				best = {"distance": distance, "headshot": shape.name == &"HeadShape"}
	return best


## True if solid map (layer 1) stands between two of a player's positions (feet) at knee, waist and head height:
## they walked through a wall (anti-cheat, NetGuard). A low wall (vaulting) or an overhang (crouching, prone)
## leaves one of the heights clear; doors, windows and props don't count.
func blocked(from: Vector3, to: Vector3) -> bool:
	var space := find_world_3d().direct_space_state
	for height in [0.4, 1.0, 1.6]:
		var lift := Vector3(0, height, 0)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from + lift, to + lift, 1)).is_empty():
			return false
	return true


## Can a player whose last known state is `state` be shooting from `from`? Not if solid map (layer 1) stands between
## them: a changed game could otherwise shoot from the far side of a wall.
func can_shoot_from(state: Array, from: Vector3) -> bool:
	var feet: Vector3 = state[0]
	var eyes := Vector3(feet.x, clampf(from.y, feet.y + 0.2, feet.y + 1.9), feet.z)
	if eyes.distance_to(from) < 0.05:
		return true
	return find_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, from, 1)).is_empty()


## A player's state at server time `time` (between the two recorded states around it), or [] if unknown.
func state_at(peer: int, time: float) -> Array:
	var list: Array = history.get(peer, [])
	if list.is_empty():
		return []
	if time <= list[0][0]:
		return list[0][1]
	for i in range(list.size() - 1, -1, -1):
		if list[i][0] <= time:
			if i == list.size() - 1:
				return list[i][1]
			var a: Array = list[i]
			var b: Array = list[i + 1]
			var t: float = (time - a[0]) / maxf(b[0] - a[0], 0.0001)
			var state: Array = b[1].duplicate()
			state[0] = (a[1][0] as Vector3).lerp(b[1][0], t)
			state[1] = lerp_angle(a[1][1], b[1][1], t)
			state[3] = lerpf(a[1][3], b[1][3], t)
			return state
	return list[-1][1]


## Checks a shot fired by `shooter` from `from` along `dir` (up to `max_range`), against the map, the scavs, and
## every other player as they were at server time `view_time`. Returns {end} (where the shot stopped) plus
## {peer, headshot} for a player hit or {enemy, headshot} for a scav hit.
func trace_shot(shooter: int, from: Vector3, dir: Vector3, max_range: float, view_time: float, now: float) -> Dictionary:
	var to := from + dir.normalized() * max_range
	var time := clampf(view_time, now - MAX_REWIND, now)
	# The map (layer 1) and shut doors (16, 0.21.19, owner: bullets don't go through doors); players and AI are checked below, where they were on the shooter's screen (0.15.28: AI
	# were checked where they are now, so shots at a moving AI missed online).
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 16)
	var wall := find_world_3d().direct_space_state.intersect_ray(query)
	var limit := from.distance_to(wall.position) if not wall.is_empty() else max_range
	var best := {}
	for peer in history:
		if peer == shooter:
			continue
		var state := state_at(peer, time)
		if state.is_empty():
			continue
		var hit := Hitbox.trace(state, from, to, Hitbox.ground_tilt(find_world_3d().direct_space_state, state))
		if not hit.is_empty() and hit["distance"] < limit and (best.is_empty() or hit["distance"] < best["distance"]):
			best = {"peer": peer, "headshot": hit["headshot"], "distance": hit["distance"]}
	for enemy in RaidScope.nodes(raid, &"enemies"):
		if not enemy.has_method("net_capture"):
			continue
		var body := enemy as Node3D
		var then := enemy_at(enemy.get_instance_id(), time)
		var at: Vector3 = then[0] if not then.is_empty() else body.global_position
		var chest := at + Vector3(0, 1.0, 0)
		if Geometry3D.get_closest_point_to_segment(chest, from, to).distance_to(chest) > 3.0:
			continue
		var feet := Transform3D(Basis(Vector3.UP, then[1] if not then.is_empty() else body.rotation.y)
			.scaled(body.global_basis.get_scale()), at)
		var hit := _box_trace(body, feet, from, to)
		if not hit.is_empty() and hit["distance"] < limit and (best.is_empty() or hit["distance"] < best["distance"]):
			best = {"enemy": enemy, "headshot": hit["headshot"], "distance": hit["distance"]}
	var end: Vector3 = from + dir.normalized() * (best["distance"] if best.has("distance") else limit)
	best["end"] = end
	return best
