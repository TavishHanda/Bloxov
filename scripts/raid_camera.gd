class_name RaidCamera
extends CanvasLayer
## The dev spectator's camera (owner, 2027-01-02: filming the playtesters' raids from every angle). Only for a raid the
## server let us watch (Network.spectating, NetWatch): we're not in it, so there's no player, no HUD and nothing to save.
## The raid scene is the ordinary one; its Player is put away and this takes the screen.
##
## Views (the number keys): a player's own eyes (Spectator's first person, gun and all), behind them (following where they look),
## round them (the mouse turns the camera about them) and free (fly anywhere, through walls). Click / right-click = next /
## previous player. Wheel = how far behind, or how fast the free camera flies. The lean keys zoom, reload picks how
## smoothly it all moves, use (free) keeps whoever is in the middle of the picture there. The hide-HUD key leaves nothing on
## the screen. Somebody who dies stays in the picture a moment before it moves on. Time can't be slowed: the raid is live.
## Keys are the player's own (Keybinds). No touch controls: it's a recording tool for a computer.

enum View { EYES, BEHIND, ROUND, FREE }
const VIEW_KEYS: Array[String] = ["weapon_1", "weapon_2", "hotbar_3", "hotbar_4"]
const VIEW_NAMES: Array[String] = ["FIRST PERSON", "THIRD PERSON", "ORBIT", "FREE CAMERA"]
## How quickly moves and turns catch up (higher = snappier): [name, moving, turning].
const SMOOTH: Array = [["SNAPPY", 14.0, 30.0], ["SMOOTH", 5.0, 12.0], ["CINEMATIC", 1.8, 3.5]]
const FOV := 80.0
const FOV_RANGE := Vector2(15.0, 110.0)
const FOV_RATE := 35.0        # (degrees a second while a zoom key is held)
const DISTANCES: Array[float] = [1.4, 2.0, 2.8, 4.0, 6.0, 9.0, 14.0]
const SHOULDER := 0.5         # (how far over their head the camera behind them is)
## Someone who died is watched this long before the camera goes on to another player (s).
const DEATH_STAY := 5.0
const SEEN_EVERY := 0.1
const HIDEOUT := "res://scenes/hideout_world.tscn"

## Kept for the next raid.
static var smooth := 1
static var show_names := true

var raid: Raid
var camera: Camera3D
var view := View.FREE
## Who we watch (null in the first moments, or with everyone out).
var target: RemotePlayer
## What the free camera keeps in the middle (a player or one of the AI).
var locked_on: Node3D
var hud_hidden := false
var fov := FOV
var distance := 2
var speed_index := 2
var yaw := 0.0
var pitch := 0.0
var menu: PanelContainer
var _want_yaw := 0.0
var _want_pitch := 0.0
var _velocity := Vector3.ZERO
var _eyes: Spectator
var _mouse: MouseGrab
var _names: WorldLabelsHUD
var _feed: KillFeedHUD
var _timer: TimerHUD
var _status: Label
var _help: Label
var _help_left := 14.0
var _dead_for := 0.0
var _seen_left := 0.0
var _leaving := false
var _over := false


func _init(in_raid: Raid) -> void:
	raid = in_raid
	name = "RaidCamera"
	layer = 5
	process_priority = 10   # (after the players have moved this frame, so the camera never trails them)


func _ready() -> void:
	var player := raid.player
	player.camera_away = true
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.collision_layer = 0
	player.collision_mask = 0
	player.remove_from_group("player")
	camera = Camera3D.new()
	camera.name = "WatchCamera"
	camera.fov = FOV
	camera.near = player.camera.near
	camera.far = player.camera.far
	camera.cull_mask = player.camera.cull_mask
	raid.get_parent().add_child(camera)
	var start := Vector3.ZERO
	if raid.spawn_points != null and raid.spawn_points.get_child_count() > 0:
		start = (raid.spawn_points.get_child(0) as Node3D).global_position
	camera.global_position = start + Vector3.UP * 8.0
	_want_yaw = Vector3.FORWARD.signed_angle_to(Vector3(-start.x, 0, -start.z), Vector3.UP) if start.length() > 1.0 else 0.0
	yaw = _want_yaw
	camera.make_current()
	Ambience.start(camera)
	_build()
	_mouse = MouseGrab.new(wants_mouse)
	add_child(_mouse)
	Network.main.watch_ended.connect(_raid_over)
	Network.main.connection_lost.connect(leave)
	Network.main.kill_feed.connect(func(killer: String, victim: String, _mine: bool, _ours: bool) -> void:
		_feed.add_kill(KillFeedHUD.display_name(killer, true) if killer != "" else "", KillFeedHUD.display_name(victim, true)))
	if not Network.main.in_online_raid():   # (it closed, or the connection went, while the map was loading)
		leave.call_deferred()


func _build() -> void:
	_eyes = Spectator.new()
	_eyes.camera = camera
	add_child(_eyes)
	_eyes.set_process(false)   # (only its first-person view is used)
	_eyes.set_process_unhandled_input(false)
	_names = WorldLabelsHUD.new()
	add_child(_names)
	_feed = KillFeedHUD.new()
	add_child(_feed)
	_timer = TimerHUD.new(raid)
	add_child(_timer)
	_status = _label(Control.PRESET_CENTER_BOTTOM, -400, 400, -40, -12, HORIZONTAL_ALIGNMENT_CENTER)
	_help = _label(Control.PRESET_BOTTOM_LEFT, 14, 560, -300, -46, HORIZONTAL_ALIGNMENT_LEFT)
	_help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_help.text = help_text()
	menu = PanelContainer.new()
	menu.visible = false
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	LootUI.skin_panel(menu)
	add_child(menu)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	menu.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	for entry: Array in [["KEEP WATCHING", HudStyle.HAZARD, func() -> void: menu.visible = false],
			["BACK TO HIDEOUT", HudStyle.FACE, leave]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(300, 52)
		button.focus_mode = Control.FOCUS_NONE
		LootUI.style_button(button, 28, entry[1])
		button.pressed.connect(entry[2])
		column.add_child(button)


func _label(preset: Control.LayoutPreset, left: float, right: float, top: float, bottom: float, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	HudStyle.style_label(label, 18)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	label.set_anchors_and_offsets_preset(preset)
	label.offset_left = left
	label.offset_right = right
	label.offset_top = top
	label.offset_bottom = bottom
	return label


static func help_text() -> String:
	var k := func(action: String) -> String: return Keybinds.cap(action)
	return "\n".join([
		"%s first person   %s third person   %s orbit   %s free camera" % VIEW_KEYS.map(k),
		"%s next player   %s previous player (zoom in the free camera)" % [k.call("shoot"), k.call("aim")],
		"Wheel: distance, or the free camera's speed",
		"Free camera: %s%s%s%s fly   %s / %s up, down   %s faster   %s keep someone in the picture" % [k.call("move_forward"),
			k.call("move_left"), k.call("move_back"), k.call("move_right"), k.call("jump"), k.call("crouch"), k.call("sprint"), k.call("interact")],
		"%s / %s zoom out, in   %s smoothness   %s names" % [k.call("lean_left"), k.call("lean_right"), k.call("reload"), k.call("map")],
		"%s hide everything   %s this list   Esc menu" % [k.call("hide_hud"), k.call("inventory")]])


func wants_mouse() -> bool:
	return not menu.visible and not _leaving and raid.get_parent().get_node_or_null("LoadingCover") == null


# --- Who -----------------------------------------------------------------------------

static func _out(body: RemotePlayer, flags: int) -> bool:
	return body.shown.is_empty() or int(body.shown[4]) & flags != 0


## The players who are up (or down, but not dead or out), always in the same order.
func players() -> Array[RemotePlayer]:
	var list: Array[RemotePlayer] = []
	for node in RaidScope.nodes(self, RemotePlayer.GROUP):
		var body := node as RemotePlayer
		if body != null and not body.is_queued_for_deletion() and not _out(body, Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED):
			list.append(body)
	list.sort_custom(func(a: RemotePlayer, b: RemotePlayer) -> bool: return a.peer_id < b.peer_id)
	return list


## The next (1) or previous (-1) player along. False with nobody to watch.
func step_player(by: int) -> bool:
	var list := players()
	if list.is_empty():
		return false
	var at := list.find(target) if is_instance_valid(target) else -1
	watch(list[posmod(at + by, list.size())] if at >= 0 else list[0 if by > 0 else -1])
	return true


func watch(body: RemotePlayer) -> void:
	target = body
	_dead_for = 0.0
	if view == View.FREE:
		set_view(View.BEHIND)
	elif view == View.BEHIND:
		_face_their_way()
		yaw = _want_yaw
		pitch = _want_pitch


func set_view(to: View) -> void:
	if to != View.FREE and not is_instance_valid(target):
		if players().is_empty():
			return
		target = players()[0]
		_dead_for = 0.0
	if view == View.EYES and to != View.EYES:
		_eyes.look_away()
	# (the free camera and the orbit start from the picture as it is)
	var turn := camera.global_basis.get_euler(EULER_ORDER_YXZ)
	yaw = turn.y
	pitch = clampf(turn.x, -1.45, 1.45)
	_want_yaw = yaw
	_want_pitch = pitch
	_velocity = Vector3.ZERO
	locked_on = null
	view = to


func _face_their_way() -> void:
	_want_yaw = yaw + angle_difference(yaw, target.rotation.y)
	_want_pitch = clampf(float(target.shown[2]), -0.6, 0.6)


## Free camera: keeps whoever is nearest the middle of the picture there, or lets them go.
func toggle_lock() -> void:
	if is_instance_valid(locked_on):
		locked_on = null
		_want_yaw = yaw
		_want_pitch = pitch
		return
	var best := 0.5   # (radians off the middle, at most)
	var all: Array[Node] = []
	all.append_array(players())
	all.append_array(RaidScope.nodes(self, &"enemies"))
	for node in all:
		var body := node as Node3D
		if body == null:
			continue
		var off := (-camera.global_basis.z).angle_to(body.global_position + Vector3.UP * 1.2 - camera.global_position)
		if off < best:
			best = off
			locked_on = body


# --- Every frame ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _leaving:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		menu.visible = not menu.visible
		if menu.visible:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("hide_hud"):
		hud_hidden = not hud_hidden
	elif event.is_action_pressed("inventory") and not event.is_echo():
		_help_left = 0.0 if _help_left > 0.0 else INF
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map") and not event.is_echo():
		show_names = not show_names


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or menu.visible or not TouchInput.playing():
		return
	if event is InputEventMouseMotion:
		var sens := raid.player.mouse_sensitivity * GameSettings.sensitivity * camera.fov / FOV
		look_by(-event.screen_relative.y * sens, -event.screen_relative.x * sens)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
		if view == View.FREE:
			speed_index = clampi(speed_index + (1 if up else -1), 0, FreeCam.SPEEDS.size() - 1)
		else:
			distance = clampi(distance + (-1 if up else 1), 0, DISTANCES.size() - 1)
		return
	if event.is_echo():
		return
	for i in VIEW_KEYS.size():
		if event.is_action_pressed(VIEW_KEYS[i]):
			set_view(i as View)
			return
	if event.is_action_pressed("shoot") or event.is_action_pressed("spectate_next"):
		step_player(1)
	elif event.is_action_pressed("aim") and view != View.FREE:
		step_player(-1)
	elif event.is_action_pressed("reload"):
		smooth = (smooth + 1) % SMOOTH.size()
	elif event.is_action_pressed("interact") and view == View.FREE:
		toggle_lock()


func look_by(pitch_by: float, yaw_by: float) -> void:
	_want_yaw += yaw_by
	_want_pitch = clampf(_want_pitch + pitch_by, -1.45, 1.45)


func _process(delta: float) -> void:
	if _leaving:
		return
	_seen_left -= delta
	if _seen_left <= 0.0:
		_seen_left = SEEN_EVERY
		Network.main.send_watch_seen()
	_follow_who(delta)
	var playing := TouchInput.playing() and not menu.visible
	if playing and view != View.EYES:
		fov = clampf(fov + (Input.get_action_strength("lean_left") - Input.get_action_strength("lean_right")) * FOV_RATE * delta, FOV_RANGE.x, FOV_RANGE.y)
	var turn := 1.0 - exp(-float(SMOOTH[smooth][2]) * delta)
	match view:
		View.EYES:
			if is_instance_valid(target) and not target.shown.is_empty():
				_eyes.look_from(target, delta)
		View.FREE:
			_fly(delta, turn, playing)
		_:
			if is_instance_valid(target):
				_stay_with(turn)
	if view != View.EYES:
		var zoom := FreeCam.ZOOM_FOV if view == View.FREE and playing and Input.is_action_pressed("aim") else fov
		camera.fov = lerpf(camera.fov, minf(zoom, fov), 1.0 - exp(-8.0 * delta))
	Hearing.listen(camera, delta)
	_show_text(delta)


## Goes on to somebody else when the one we watch is out; someone who died stays in the picture a moment.
func _follow_who(delta: float) -> void:
	if view == View.FREE:
		# (just in: onto the first player there is, as soon as they're there)
		if target == null and _velocity == Vector3.ZERO and not players().is_empty():
			watch(players()[0])
		return
	if is_instance_valid(target) and not target.is_queued_for_deletion() and not _out(target, Hitbox.FLAG_EXTRACTED):
		if not _out(target, Hitbox.FLAG_DEAD):
			_dead_for = 0.0
			return
		if view == View.EYES:
			set_view(View.ROUND)
		_dead_for += delta
		if _dead_for < DEATH_STAY:
			return
	if not step_player(1):
		if view == View.EYES:
			_eyes.look_away()
		if not is_instance_valid(target) or not target.visible:
			target = null
			set_view(View.FREE)
			_velocity = Vector3.ONE * 0.001   # (nobody's left: stay free from here on)


## Behind the watched player, or round them: looking at their head from `distance`, pulled in front of walls.
func _stay_with(turn: float) -> void:
	var flags: int = target.shown[4] if not target.shown.is_empty() else 0
	if view == View.BEHIND and not flags & Hitbox.FLAG_DEAD:
		_face_their_way()
	yaw = lerpf(yaw, _want_yaw, turn)
	pitch = lerpf(pitch, _want_pitch, turn)
	var eye := 1.5
	if flags & (Hitbox.FLAG_DOWNED | Hitbox.FLAG_PRONE | Hitbox.FLAG_DEAD):
		eye = 0.5
	elif flags & Hitbox.FLAG_CROUCH:
		eye = 1.1
	var look := Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)
	var head := target.global_position + Vector3.UP * (eye + (SHOULDER if view == View.BEHIND else 0.0))
	var spot := head + look.z * DISTANCES[distance]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, spot, 1))
	if not hit.is_empty():
		spot = head + (hit.position - head) * maxf(1.0 - 0.25 / maxf(head.distance_to(hit.position), 0.3), 0.0)
	camera.global_transform = Transform3D(look, spot)


func _fly(delta: float, turn: float, playing: bool) -> void:
	var input := Vector2.ZERO
	var rise := 0.0
	var fast := 1.0
	if playing:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		rise = Input.get_action_strength("jump") - Input.get_action_strength("crouch")
		fast = FreeCam.FAST if Input.is_action_pressed("sprint") else 1.0
	var look := Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)
	var want := (look * Vector3(input.x, 0.0, input.y) + Vector3.UP * rise).limit_length(1.0) * FreeCam.SPEEDS[speed_index] * fast
	_velocity = _velocity.lerp(want, 1.0 - exp(-float(SMOOTH[smooth][1]) * delta))
	camera.global_position += _velocity * delta
	if is_instance_valid(locked_on) and not locked_on.is_queued_for_deletion():
		var to := locked_on.global_position + Vector3.UP * 1.2 - camera.global_position
		if to.length() > 0.5:
			_want_yaw = yaw + angle_difference(yaw, atan2(-to.x, -to.z))
			_want_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.45, 1.45)
	yaw = lerpf(yaw, _want_yaw, turn)
	pitch = lerpf(pitch, _want_pitch, turn)
	camera.global_basis = Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)


func _show_text(delta: float) -> void:
	_help_left -= delta
	_names.visible = show_names and not hud_hidden
	_feed.visible = not hud_hidden
	_timer.visible = not hud_hidden
	_help.visible = not hud_hidden and (_help_left > 0.0 or menu.visible)
	_status.visible = not hud_hidden or _over
	if _over:
		_status.text = "THE RAID IS OVER: BACK TO THE HIDEOUT..."
		return
	var parts := [VIEW_NAMES[view]]
	if _mouse.hint_due:
		parts = ["Click or press any key to look around"]
	elif view == View.FREE:
		parts.append("%s m/s" % str(FreeCam.SPEEDS[speed_index]))
		if is_instance_valid(locked_on):
			parts.append("LOCKED ON")
	elif is_instance_valid(target):
		parts.append(NameFilter.clean(target.player_name, "Player"))
	if view != View.EYES:
		parts.append("ZOOM %d" % roundi(fov))
		parts.append(SMOOTH[smooth][0])
	_status.text = "  ·  ".join(parts)


# --- Leaving -------------------------------------------------------------------------

## Everyone has left the raid: a moment to see the end, then home.
func _raid_over() -> void:
	_over = true
	get_tree().create_timer(3.0).timeout.connect(leave)


func leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(HIDEOUT)   # (the hideout tells the server: Network.leave_raid)
