class_name NetRaid
extends Node
## The online side of a raid, on a player's machine (does nothing offline). Sends our state to the server,
## shows the other players (RemotePlayer bodies) and a small "online" line on screen.
## Scavs and Raiders run on the server (RaidWorld); here they're puppets that show what the server's do.

const REMOTE_SCENE := preload("res://scenes/remote_player.tscn")
## Puppet copies of the server's AI, by kind (Scav.net_kind): 0 scav, 1 Raider, 2 sniper, 3 Bon, 4 Deckhand and
## 5 Exion Trooper (Riptide's own, 0.35.34), 6 AI PMC (0.36.1), 7 Volt (the park's boss, 0.40.21). A boss with a scene of its own gets a kind of its own
## (Riptide's three from 10, their guards 14: a table by number, not by place in a list, so a new kind is one more line). An unknown
## kind shows a scav.
const ENEMY_SCENES := {
	0: preload("res://scenes/scav.tscn"),
	1: preload("res://scenes/raider.tscn"),
	2: preload("res://scenes/sniper.tscn"),
	3: preload("res://scenes/boss.tscn"),
	4: preload("res://scenes/deckhand.tscn"),
	5: preload("res://scenes/trooper.tscn"),
	6: preload("res://scenes/pmc_ai.tscn"),
	7: preload("res://scenes/boss_volt.tscn"),
	8: preload("res://scenes/troop_volt.tscn"),
	9: preload("res://scenes/guard_volt.tscn"),
	10: preload("res://scenes/boss_raijin.tscn"),
	11: preload("res://scenes/boss_ace.tscn"),
	12: preload("res://scenes/boss_orbit.tscn"),
	13: preload("res://scenes/bloxov_ai.tscn"),
	14: preload("res://scenes/guard_riptide.tscn"),
}

@export var player: Player
@export var enemy_spawner: Node

## Peer id -> RemotePlayer.
var remotes := {}
## Server enemy id -> puppet Scav.
var enemy_puppets := {}
var _last_enemies_msec := -1
var _last_hit_at := Vector3.ZERO   # where our last confirmed hit landed (for a kill's distance)
## Shared loot: the containers we asked to open and have no answer about yet (`_asks`), the one we have open (and its
## grids, kept in case the bag is freed when emptied), and whether its contents changed since we last told the server.
## `_asks`: [id, when asked (msec)], oldest first. The server answers in order, once each, so only the answer to the
## last one opens anything (0.40.69: a second answer about the same body, from pressing the key again on a slow
## connection, put the body back as it was before the backpack swap just made, and the backpack and its loot were gone).
var _asks: Array[Array] = []
const ASK_WAIT_MSEC := 10000   # no answer after this long: it was lost, so it can be asked again
var _open: LootContainer = null
var _open_id := ""
var _open_grids: Array[GridInventory] = []
var _dirty := false
var _message_left := 0.0
## Other people's and the AI's shots shown this frame (_shows_shot).
var _shots_shown := 0
var _shots_frame := -1
const SHOTS_A_FRAME := 6
var _send_left := 0.0
var _last_states_msec := -1
var _label: Label
var _lost := false
## Seconds left in which panes break without a sound: just in (or back in), the server sends all that are broken already.
var _quiet_left := 1.0
## The next confirmed kill is our grenade's (Network.GRENADE_KILL).
var _grenade_kill := false
## What the server last heard of our health and loadout (_send_carrying).
var _carrying_left := 0.0
var _carrying_check := 0.0
var _carrying_dirty := true
var _carrying_sent := {}
var _carrying_health := -1


func _ready() -> void:
	if not Network.main.in_online_raid():
		return
	if enemy_spawner != null:
		enemy_spawner.queue_free()
	Network.main.connection_lost.connect(_on_connection_lost)
	Network.main.rejoined.connect(_on_rejoined)
	Network.main.health_left.connect(func(hp: int) -> void:   # (hit while we were away)
		if not player.health.is_dead and not player.downed:
			player.health.current = mini(player.health.current, hp))
	player.inventory.changed.connect(func() -> void: _carrying_dirty = true)
	Network.main.got_hit.connect(apply_hit)
	Network.main.shot_confirmed.connect(_on_shot_confirmed)
	Network.main.kill_confirmed.connect(_on_kill_confirmed)
	Network.main.damage_shown.connect(func(amount: int, headshot: bool, pos: Vector3) -> void:
		if GameSettings.damage_numbers:
			Effects.damage_number(get_tree().current_scene, pos, amount, headshot))
	Network.main.bashed.connect(func(amount: int, from: Vector3, shove: float, block: float) -> void:
		if not player.controls_locked():
			player.take_bash(amount, from, shove, block))
	Network.main.enemy_event.connect(on_enemy_event)
	Network.main.container_opened.connect(on_container_opened)
	Network.main.items_leaving.connect(_send_container_change)
	Network.main.container_busy.connect(func(id: String) -> void:
		if not _answered(id):
			return
		Network.main.close_container()   # (the server may still hold one we asked for before this one)
		_show_message("Someone else is looting that."))
	Network.main.bag_spawned.connect(on_bag_spawned)
	Network.main.bag_removed.connect(on_bag_removed)
	Network.main.ground_item_seen.connect(on_ground_item)
	Network.main.ground_refused.connect(on_ground_refused)
	Network.main.door_opened.connect(on_door_opened)
	Network.main.switch_thrown.connect(on_switch_thrown)
	Network.main.window_broken.connect(on_window_broken)
	Network.main.door_state.connect(on_door_state)
	Network.main.lid_moved.connect(on_lid_moved)
	Network.main.player_fired.connect(on_player_fired)
	Network.main.grenade_seen.connect(func(from: Vector3, vel: Vector3) -> void:
		Grenade.spawn(get_parent(), from, vel, false))
	player.health.died.connect(_drop_body)
	Network.main.revive_changed.connect(player.set_being_revived)
	Network.main.revived.connect(player.revive)
	Network.main.forced_dead.connect(func() -> void:
		if not player.health.is_dead:
			player.health.kill())
	Network.main.put_back.connect(func(pos: Vector3) -> void:
		player.global_position = pos
		player.velocity = Vector3.ZERO)
	if Network.main.spectating:
		Network.main.watch_ready.call_deferred()
	else:
		_send_kit.call_deferred()
	# Containers' contents come from the server when opened (the rolls made on this machine don't count).
	for box in RaidScope.nodes(self, &"loot_containers"):
		(box as LootContainer).grid.clear()
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12, 40)
	_label.modulate = Color(1, 1, 1, 0.6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_label)


func _process(delta: float) -> void:
	if _label == null:
		return
	_quiet_left -= minf(delta, 0.05)   # (the first frame after loading can be seconds long)
	if Network.main.in_online_raid() and not Network.main.spectating:
		_send_left -= delta
		if _send_left <= 0.0:
			_send_left = maxf(_send_left + 1.0 / Network.SEND_RATE, 0.0)   # (0.41.28: keeps the leftover, or 60 FPS sends 15 a second, not 20)
			Network.main.send_state(RemotePlayer.capture(player))
			send_gun_parts()
			Network.main.send_gear(RemotePlayer.gear_of(player))   # (0.40.73: only when it changed)
		_send_carrying(delta)
	if Network.main.states_msec != _last_states_msec:
		_last_states_msec = Network.main.states_msec
		sync_remotes(Network.main.states)
	if Network.main.enemies_msec != _last_enemies_msec:
		_last_enemies_msec = Network.main.enemies_msec
		sync_enemies(Network.main.enemies)
	if Network.main.spectating:
		_label.visible = false
		return
	_update_open_container()
	var colour := Color(1, 1, 1, 0.6)
	_message_left -= delta
	if _message_left > 0.0:
		pass
	elif _lost and Network.main.rejoining():
		_label.text = "Connection lost: reconnecting... (your place in the raid is kept for 3 minutes)"
	elif _lost:
		_label.text = "Disconnected from the server: you're on your own now."
	else:
		var count := Network.main.player_count()
		_label.text = "Online · %d %s in this raid" % [count, "player" if count == 1 else "players"]
		if Network.main.ping_ms >= 0:
			_label.text += " · %d ms" % Network.main.ping_ms
		if Network.main.connection_weak():
			_label.text += " · weak connection"
			colour = Color(1.0, 0.75, 0.35, 0.9)
	_label.modulate = colour


## PvP (0.40.63): tells the server our health and what we carry, so we get it back if our game closes. What we carry only
## when it changed: right after a change in the inventory, and looked at every 2 s for the rest (rounds fired, wear).
func _send_carrying(delta: float) -> void:
	_carrying_left -= delta
	_carrying_check -= delta
	if _carrying_left > 0.0 or player.controls_locked() or player.extracted or not Network.main.signed_in():
		return
	_carrying_left = 0.25
	var loadout := {}
	if _carrying_dirty or _carrying_check <= 0.0:
		_carrying_dirty = false
		_carrying_check = 2.0
		_send_container_change()   # (what we just took out of a crate counts as ours first)
		loadout = Profile.capture_inventory(player.inventory)
		if loadout == _carrying_sent:
			loadout = {}
		else:
			_carrying_sent = loadout
	if not loadout.is_empty() or player.health.current != _carrying_health:
		_carrying_health = player.health.current
		Network.main.send_carrying(_carrying_health, loadout)


## Adds and removes RemotePlayer bodies to match `states` (peer id -> RemotePlayer state) and hands each its
## new state (call once per update from the server).
func sync_remotes(states: Dictionary) -> void:
	for peer in remotes.keys():
		if not states.has(peer):
			remotes[peer].queue_free()
			remotes.erase(peer)
	for peer in states:
		var remote: RemotePlayer = remotes.get(peer)
		if remote == null:
			remote = REMOTE_SCENE.instantiate()
			remote.peer_id = peer
			remote.name = "Remote%d" % peer
			remote.player_name = Network.main.names.get(peer, "")
			remote.teammate = Network.main.teammates.has(peer) or Network.main.spectating   # (a spectator sees everyone's name)
			# Their character in its skin (0.39: every PMC is one of the six), swapped in before it's ready.
			var who := Characters.character_of_look(String(Network.main.looks.get(peer, "")), Operators.SLOTS.size())
			PlayableModels.replace(remote, who[0], who[1])
			remote.gun_skins = GunSkins.of_look(String(Network.main.looks.get(peer, "")), Operators.SLOTS.size())
			remote.gear = Network.main.remote_gear.get(peer, ["", "", ""])
			get_parent().add_child(remote)
			remote.step_mult = Characters.steps_of_look(String(Network.main.looks.get(peer, "")), Operators.SLOTS.size())
			remotes[peer] = remote
		remote.gun_parts = Network.main.remote_parts.get(peer, [])
		remote.gear = Network.main.remote_gear.get(peer, ["", "", ""])
		# (0.41.31: stamped with the server's time, so uneven updates don't make them stutter; NetClock)
		remote.push_state(states[peer], float(Network.main.state_times.get(peer, -1.0)))
		remote.clocked = Network.main.state_times.has(peer)


## Someone in the raid threw a map switch (0.33.8): it's on here too.
func on_switch_thrown(id: String) -> void:
	for node in get_parent().find_children("*", "StaticBody3D", true, false):
		var switch := node as MapSwitch
		if switch != null and switch.switch_id == id:
			switch.power_on()


## Someone in the raid unlocked a key door: it's open here too.
func on_door_opened(id: String) -> void:
	var door := get_parent().get_node_or_null("KeyDoors/" + id) as KeyDoor
	if door != null:
		door.open()


## Someone in the raid broke a window pane (0.18.8): it's broken here too.
func on_window_broken(pane: int) -> void:
	var blocks := get_parent().get_node_or_null("Level/Blocks") as BoxMap
	if blocks != null:
		blocks.break_pane(pane, _quiet_left > 0.0)


## A door in the raid swung open or shut (someone else, the AI, or the server agreeing with us).
func on_door_state(id: String, state: int) -> void:
	var door := get_parent().get_node_or_null("Doors/" + id) as Door
	if door != null:
		door.set_state(state)


## Someone opened or shut a dropped backpack: its lid moves here too (ours already moved when we opened it).
func on_lid_moved(id: String, open: bool) -> void:
	var box := find_container(id)
	if box != null:
		box.set_open(open)


# --- Shared loot ---------------------------------------------------------------------

## Asks the server to open a container (it's shared: only one player at a time has it open).
func request_open(box: LootContainer) -> void:
	if not Network.main.in_online_raid():
		_show_message("Reconnecting: you can loot again in a moment.")
		return
	var now := Time.get_ticks_msec()
	_asks = _asks.filter(func(ask: Array) -> bool: return now - int(ask[1]) < ASK_WAIT_MSEC)
	if not _asks.is_empty() and _asks[-1][0] == String(box.name):
		return   # (already asked: the answer is on its way)
	_asks.append([String(box.name), now])
	Network.main.open_container(String(box.name))


## The server answered about container `id`. True if that's the last one we asked for (nothing newer is on its way).
func _answered(id: String) -> bool:
	for i in _asks.size():
		if _asks[i][0] == id:
			_asks = _asks.slice(i + 1)
			return _asks.is_empty()
	return false


## A container by its id (its node name: "Crate3" under Loot, or a bag's "Bag12").
func find_container(id: String) -> LootContainer:
	var node := get_parent().get_node_or_null("Loot/" + id)
	if node == null:
		node = get_parent().get_node_or_null(id)
	return node as LootContainer


func on_container_opened(id: String, data: Array) -> void:
	var box := find_container(id)
	if not _asks.any(func(ask: Array) -> bool: return ask[0] == id):
		# Not an answer: the server refused our last change to it, and this is what's really in there.
		if box != null:
			box.load_net_data(data)
			if box == _open:
				_dirty = false
		return
	if not _answered(id):
		return   # (a late answer about one we've left for another: closing it would let go of the new one)
	if box == null:
		Network.main.close_container()
		return
	for grid in _open_grids:
		if grid.changed.is_connected(_mark_dirty):
			grid.changed.disconnect(_mark_dirty)
	box.load_net_data(data)
	_open = box
	_open_id = id
	_open_grids = box.all_grids()
	_dirty = false
	for grid in _open_grids:
		grid.changed.connect(_mark_dirty)
	var hud := get_parent().get_node_or_null("HUD")
	if hud != null:
		hud.loot_ui.open_for(box)


func _mark_dirty() -> void:
	_dirty = true


## Sends what we changed in the open container, if anything. Also right before we drop, throw or use something
## (0.38.13): taking a gold bar out of a body and dropping it in the same frame used to reach the server as the drop
## first, which it refused (not carried yet), so the bar vanished.
func _send_container_change() -> void:
	if _dirty and not _open_grids.is_empty():
		_dirty = false
		Network.main.update_container(_open_id, LootContainer.grids_data(_open_grids))


## Sends our changes to the open container, and lets it go once the screen closes (or we walk off, or it's gone).
func _update_open_container() -> void:
	if _open_grids.is_empty():
		return
	var hud := get_parent().get_node_or_null("HUD")
	var still_open: bool = hud != null and is_instance_valid(_open) and hud.loot_ui.visible and hud.loot_ui.container == _open
	_send_container_change()
	if not still_open:
		for grid in _open_grids:
			grid.changed.disconnect(_mark_dirty)
		_open_grids = []
		_open = null
		Network.main.close_container()


func on_bag_spawned(id: String, pos: Vector3, yaw: float, title: String, search: float) -> void:
	if find_container(id) != null:
		return
	var bag := LootContainer.spawn_bag(get_parent(), pos, title, [], search)
	bag.name = id
	bag.rotation.y = yaw


func on_bag_removed(id: String) -> void:
	var bag := find_container(id)
	if bag != null:
		bag.queue_free()


## A dropped item lies there now (0.40.91), or there's less of it than there was.
func on_ground_item(id: String, pos: Vector3, yaw: float, data: Array) -> void:
	var item := get_parent().get_node_or_null(id) as GroundItem
	if item != null and not item.is_queued_for_deletion():
		item.update(data)
		var hud := get_parent().get_node_or_null("HUD")
		if hud != null and hud.loot_ui != null:
			hud.loot_ui.ground.redraw()
		return
	var stack := GridInventory.data_stack(data)
	if stack == null:
		return
	if item != null:
		item.name = id + "Gone"
	GroundItem.lay(get_parent(), pos, stack, yaw).name = id


## Someone else was quicker: what we thought we took wasn't there any more.
func on_ground_refused(id: String, before: Array, after: Array) -> void:
	var hud := get_parent().get_node_or_null("HUD")
	if hud != null and not before.is_empty():
		hud.loot_ui.ground.undo(id, before, after)
		_show_message("Someone else got there first.")


## Tells the server everything we carry as the raid starts (it counts what's ours from there, 0.25.1).
func _send_kit() -> void:
	var data := []
	for stack in player.inventory.all_stacks():
		data.append(GridInventory.stack_data(stack))
	Network.main.send_kit(data)


## We died: everything we carried (except the secure pocket) becomes a body others can loot.
func _drop_body() -> void:
	# (our dog tag: the server adds it if another player killed us, 0.15.28)
	var data := []
	for slot in Inventory.SLOTS:
		var stack := player.inventory.equipped(slot)
		if stack != null:
			data.append(GridInventory.stack_data(stack))
	for stack in player.inventory.pockets.stacks:
		data.append(GridInventory.stack_data(stack))
	# (what's in our backpack stays in it on the body, 0.38.9: whoever loots us can take it, contents and all)
	var pack := []
	if player.inventory.backpack != null:
		for stack in player.inventory.backpack.stacks:
			pack.append(GridInventory.stack_data(stack))
	Network.main.drop_items(data, true, pack)


func _show_message(text: String) -> void:
	if _label != null:
		_label.text = text
		_message_left = 2.0


## Adds, moves and removes the scav/Raider puppets to match the server's list ([id, kind, net_capture(), gun]).
func sync_enemies(list: Array) -> void:
	var seen := {}
	for entry in list:
		var id: int = entry[0]
		seen[id] = true
		var puppet: Scav = enemy_puppets.get(id)
		if puppet == null:
			puppet = (ENEMY_SCENES.get(int(entry[1]), ENEMY_SCENES[0]) as PackedScene).instantiate()
			puppet.puppet = true
			# The gun the server's AI carries (0.15.12): the puppet holds, sounds and shoots like it.
			var gun: int = entry[3] if entry.size() > 3 else -1
			puppet.loadout = AILoadouts.NET_GUNS[gun] if gun >= 0 and gun < AILoadouts.NET_GUNS.size() else ""
			puppet.name = "Enemy%d" % id
			if puppet is PmcAI:
				(puppet as PmcAI).dress_as_character(id)   # (one of the six characters, the same on every screen)
			get_parent().add_child(puppet)
			# Same outfit, and the same parts on its gun, on every player's screen.
			puppet.pick_look(id)
			puppet.fit_gun_parts(id)
			enemy_puppets[id] = puppet
		puppet.net_push(entry[2], Network.main.states_time)
		puppet.net_clocked = true
	for id in enemy_puppets.keys():
		if not seen.has(id):
			if is_instance_valid(enemy_puppets[id]):
				enemy_puppets[id].queue_free()
			enemy_puppets.erase(id)


## Something a server scav did: show it on its puppet.
func on_enemy_event(id: int, kind: String, pos: Vector3) -> void:
	if kind == Network.GRENADE_KILL:
		_grenade_kill = true
		return
	var puppet: Scav = enemy_puppets.get(id)
	if puppet == null or not is_instance_valid(puppet):
		return
	if kind.begins_with("bark:"):
		puppet.play_bark(kind.substr(5))
		return
	match kind:
		"fired":
			if _shows_shot():
				puppet.net_fired(pos)
		"bash":
			puppet.net_bash_started()
		"died":
			enemy_puppets.erase(id)
			puppet.global_position = pos
			puppet.net_died()
		"left":
			# An AI PMC walked out through an extract (0.36.7): it just isn't there any more.
			enemy_puppets.erase(id)
			puppet.queue_free()


## A hit the server sent (another player's shot, or online an AI's): our armor, or on the head our helmet, applies
## as for any other hit.
## What it did goes back to the server for the shooter's damage number (0.17.1).
## An AI's shot (`burst` >= 0) that left the server just as you got behind something solid here misses (0.21.18,
## playtesters: shot through walls): the server sees you a moment late, so without this you'd be hit round a corner.
func apply_hit(amount: int, from: Vector3, headshot: bool, burst := -1, head_part := -1) -> void:
	var dealt := 0
	if burst >= 0 and player.hidden_from(from):
		pass
	elif not player.controls_locked() and not player.spares_hit(amount, headshot, burst):
		dealt = player.health.take_damage(amount, from, false, headshot, head_part)
	Network.main.report_damage(dealt)


func _on_shot_confirmed(headshot: bool, amount: int, pos: Vector3) -> void:
	_last_hit_at = pos
	var world := get_tree().current_scene
	# The player we hit flinches right away (0.25.22), before their own state says so.
	var hit_body: RemotePlayer = null
	var nearest := 1.2
	for body: RemotePlayer in remotes.values():
		var off := body.global_position - pos if is_instance_valid(body) else Vector3.INF
		var flat := Vector2(off.x, off.z).length()
		if flat < nearest and absf(off.y) < 2.2:
			nearest = flat
			hit_body = body
	if hit_body != null:
		var travel := pos - player.global_position
		travel.y = 0.0
		hit_body.flinch(travel.normalized())
	if GameSettings.damage_numbers and amount > 0:
		Effects.damage_number(world, pos, amount, headshot)
	Effects.sound(world, Gun.HEADSHOT_SOUND if headshot else Gun.HIT_SOUND, -3.0, 0.03)
	player.gun.hit_confirmed.emit(false, headshot)


func _on_kill_confirmed(target: String) -> void:
	player.kills += 1
	var by_grenade := _grenade_kill
	_grenade_kill = false
	if target != "player":   # (a player kill is in the feed already: the server tells the whole raid)
		player.killed.emit(target)
	if by_grenade:   # (as offline, Player._on_grenade_kill: no hit marker, and not the gun in our hand)
		Quests.record_kill(target, "grenade", ["grenade"])
		return
	# (for the quest tracker only: the server counts the kills, and their tags, itself)
	# (the hit that killed it came just before: its point on the victim gives the distance, 0.35.5, so the tracker
	# shows far kills too)
	var weapon := player.gun.weapon
	var quiet := ItemDB.has_suppressor(weapon)
	Quests.record_kill(target, weapon.id if weapon != null else "", Quests.kill_tags(player.global_position, _last_hit_at, quiet))
	Effects.sound(get_tree().current_scene, Gun.KILL_SOUND, -2.0, 0.0)
	player.gun.hit_confirmed.emit(true, false)


func _on_connection_lost() -> void:
	_lost = true
	# The server has let go of what we had open: anything taken out of it from here on it would never count as ours.
	_asks.clear()
	if _open != null:
		var hud := get_parent().get_node_or_null("HUD")
		if hud != null and hud.loot_ui.visible and hud.loot_ui.container == _open:
			hud.loot_ui.close()
		_update_open_container()


## Back in after a dropped connection (PvP: the server kept our place for 3 minutes).
func _on_rejoined() -> void:
	_lost = false
	_quiet_left = 1.0
	_show_message("Reconnected: back in the raid.")


## Tells the server the gun we hold and its parts (Network sends only a change: its shots' noise, and the others see
## the parts on our gun).
func send_gun_parts() -> void:
	var weapon := player.gun.weapon if player != null and player.gun != null else null
	if weapon == null:
		Network.main.send_gun_parts("", {})
	else:
		Network.main.send_gun_parts(weapon.id, weapon.attachments)


## Whether one more shot is shown and heard this frame. After a hiccup in the connection a whole fight's worth comes in at once
## (0.43.7, owner: an FPS drop with "weak connection"): each is a tracer, a sound and a few rays, and they're over already.
func _shows_shot() -> bool:
	if _shots_frame != Engine.get_process_frames():
		_shots_frame = Engine.get_process_frames()
		_shots_shown = 0
	_shots_shown += 1
	return _shots_shown <= SHOTS_A_FRAME


## Another player fired (0.15.28): their gun's sound where they stand (a suppressor: quieter, carries less far)
## and the tracer.
func on_player_fired(peer: int, from: Vector3, end: Vector3, weapon: String, suppressed: bool) -> void:
	if not ItemDB.ITEMS.has(weapon) or ItemDB.kind(weapon) != "weapon" or not _shows_shot():
		return
	var stats := ItemDB.item(weapon)
	var world := get_tree().current_scene
	Effects.tracer(world, from, end)
	# The muzzle flash at their gun (like our own, Gun: its size from the gun with the parts they have on it).
	var body: RemotePlayer = remotes.get(peer)
	if body != null:
		var gun := ItemStack.new(weapon)
		var parts: Array = Network.main.remote_parts.get(peer, [])
		if parts.size() == 2 and parts[0] == weapon:
			gun.attachments = (parts[1] as Dictionary).duplicate()
		body.flash(float(ItemDB.weapon_stats(gun).get("flash", 1.0)))
	var unit_size := 3.0 if suppressed else 6.0
	var camera := Hearing.listener(world)
	var heard := camera.global_position.distance_to(from) if camera else 0.0
	var place := GunSounds.Place.ROOM if Hearing.indoors else GunSounds.Place.OUTDOOR
	var block := Hearing.block_of(camera, from)
	var stream := GunSounds.shot_for(weapon, heard, place, block, Hearing.behind(camera, from))
	if not Hearing.shot_heard(world, from, end, stream.get_length()):
		return   # (0.38.13: too far, or enough far shots sounding already)
	Effects.shot_at(world, stream, from,
		float(stats.get("shot_db", -4.0)) - (6.0 if suppressed else 0.0)
		+ Hearing.at_you_db(world, from, end, unit_size) + GunSounds.block_db(block),
		float(stats.get("shot_pitch", 1.0)), unit_size, GunSounds.block_delay(block))
	Hearing.gunshot(world, from, end, float(stats.get("shot_db", -4.0)) - (12.0 if suppressed else 0.0))
	Hearing.heard_shot(world, from)   # (0.30.3: a fight ducks the ambience)
