class_name Spectator
extends Control
## Dead (owner, 0.9.5) or extracted (0.16.11) in an online raid while a teammate is still in it: watch them instead of
## going straight back.
## A camera follows them over the shoulder (pulled in so walls don't block it); at the top, a gunmetal plate says
## SPECTATING and their name, with a BACK TO HIDEOUT button under it. Once they're out (extracted, dead, left),
## `finished` brings the end-of-raid screen back. When the one you watch is out but another teammate is still in, it
## moves on to them by itself; NEXT TEAMMATE (key: the "spectate_next" action, a button on touch) cycles by hand.
## FIRST PERSON (key: the jump key, Space, or the button) looks out of their eyes instead: their body hidden, the gun
## they hold in front with their sleeves and gloves, raised when they aim. The choice is kept for the next raid.

signal finished

const PLATE_SIZE := Vector2(320, 40)
const PLATE_TOP := 62.0
## Over the shoulder: this far behind their head, this much above it.
const BACK := 2.6
const UP := 0.5
## Where the rifle and pistol sit in first person (the others are GunViewModels.REST; these two are player.tscn's).
const VIEW_REST := {"rifle": Vector3(0.22, -0.2, -0.42), "pistol": Vector3(0.17, -0.16, -0.36)}

const FOV := 80.0

## Through their eyes (true) or over their shoulder (kept while the game runs).
static var first_person := false

var watching: RemotePlayer = null
var camera: Camera3D
## The first-person gun on the camera (null over the shoulder or with nothing in their hands), and what it shows.
var view_gun: Node3D
var _gun_shows := ""
var _gun_flash: Node3D
var _raise := 0.0
var _aim := 0.0
var _pitch := 0.0
## Whose body is hidden while we look out of their eyes.
var _hidden: RemotePlayer = null
var _view_button: Button
var _dot: ColorRect
var _plate: Control
var _button: Button
var _next_button: Button


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_plate = Control.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.draw.connect(_draw_plate)
	add_child(_plate)
	_button = Button.new()
	_button.text = "BACK TO HIDEOUT"
	_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_button, 20)
	_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/hideout_world.tscn"))
	add_child(_button)
	_next_button = Button.new()
	_next_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_next_button, 20)
	_next_button.pressed.connect(next_teammate)
	_next_button.visible = false
	add_child(_next_button)
	_view_button = Button.new()
	_view_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_view_button, 20)
	_view_button.pressed.connect(toggle_view)
	add_child(_view_button)
	_dot = ColorRect.new()   # (where they're looking, in first person)
	_dot.color = Color(1, 1, 1, 0.8)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.visible = false
	add_child(_dot)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_plate.offset_left = -PLATE_SIZE.x * 0.5
	_plate.offset_right = PLATE_SIZE.x * 0.5
	_plate.offset_top = PLATE_TOP
	_plate.offset_bottom = PLATE_TOP + PLATE_SIZE.y
	_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_button.offset_left = -110
	_button.offset_right = 110
	_button.offset_top = PLATE_TOP + PLATE_SIZE.y + 10
	_button.offset_bottom = PLATE_TOP + PLATE_SIZE.y + 50
	_next_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_next_button.offset_left = -110
	_next_button.offset_right = 110
	_next_button.offset_top = PLATE_TOP + PLATE_SIZE.y + 58
	_next_button.offset_bottom = PLATE_TOP + PLATE_SIZE.y + 98
	_view_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_view_button.offset_left = -110
	_view_button.offset_right = 110
	_place_view_button()
	_dot.set_anchors_preset(Control.PRESET_CENTER)
	_dot.offset_left = -2
	_dot.offset_right = 2
	_dot.offset_top = -2
	_dot.offset_bottom = 2


## Where the plate and its buttons end down the screen (0 = not spectating), for what else goes under the timer.
func plate_bottom() -> float:
	if not visible:
		return 0.0
	return _view_button.offset_bottom


## A teammate we could watch (in the raid, not dead or extracted; downed is fine), or 0.
static func watchable_teammate() -> int:
	if not Network.main.in_online_raid():
		return 0
	for peer in Network.main.teammates:
		var state: Array = Network.main.states.get(peer, [])
		if not state.is_empty() and int(state[4]) & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED) == 0:
			return peer
	return 0


## The body we see for a peer (null if they aren't shown).
func body_of(peer: int) -> RemotePlayer:
	for node in RaidScope.nodes(self, RemotePlayer.GROUP):
		var body := node as RemotePlayer
		if body != null and body.peer_id == peer:
			return body
	return null


## Starts watching `peer`. False if they can't be watched.
func start(peer: int) -> bool:
	var body := body_of(peer)
	if body == null or not _can_watch(body):
		return false
	watching = body
	if camera == null:
		camera = Camera3D.new()
		camera.name = "SpectatorCamera"
		camera.fov = FOV
		body.get_parent().add_child(camera)
	update_camera()
	camera.make_current()
	visible = true
	_plate.queue_redraw()
	_refresh_next_button()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


func stop() -> void:
	if not visible:
		return
	visible = false
	_next_button.visible = false
	_leave_eyes()
	watching = null
	finished.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if watching == null or not is_instance_valid(watching) or not _can_watch(watching):
		# They're out: on to another teammate still in the raid, or back to the end screen when nobody is.
		if not _switch(watching.peer_id if watching != null and is_instance_valid(watching) else -1):
			stop()
		return
	update_camera(delta)
	_refresh_next_button()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("spectate_next"):
		next_teammate()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("jump") and not event.is_echo():
		toggle_view()
		get_viewport().set_input_as_handled()


## Over the shoulder <-> through their eyes.
func toggle_view() -> void:
	first_person = not first_person
	_refresh_view_button()
	update_camera()


## Everyone we could watch right now, by peer id.
func candidates() -> Array[RemotePlayer]:
	var list: Array[RemotePlayer] = []
	for node in RaidScope.nodes(self, RemotePlayer.GROUP):
		var body := node as RemotePlayer
		if body != null and _can_watch(body):
			list.append(body)
	list.sort_custom(func(a: RemotePlayer, b: RemotePlayer) -> bool: return a.peer_id < b.peer_id)
	return list


## Watches the next teammate along (wraps round). False if there's nobody else.
func next_teammate() -> bool:
	return _switch(watching.peer_id if watching != null and is_instance_valid(watching) else -1)


## Moves to the first watchable teammate after `after_peer` (wrapping), skipping `after_peer` itself.
func _switch(after_peer: int) -> bool:
	var list := candidates()
	var pick: RemotePlayer = null
	for body in list:
		if body.peer_id > after_peer:
			pick = body
			break
	if pick == null:
		for body in list:
			if body.peer_id != after_peer:
				pick = body
				break
	if pick == null:
		return false
	watching = pick
	update_camera()
	_plate.queue_redraw()
	_refresh_next_button()
	return true


func _refresh_next_button() -> void:
	var several := candidates().size() > 1
	_next_button.visible = several
	if several:
		var key := "" if TouchInput.active else "  [%s]" % Keybinds.cap("spectate_next")
		_next_button.text = "NEXT TEAMMATE" + key
	_refresh_view_button()


func _refresh_view_button() -> void:
	var key := "" if TouchInput.active else "  [%s]" % Keybinds.cap("jump")
	_view_button.text = ("OVER THE SHOULDER" if first_person else "FIRST PERSON") + key
	_place_view_button()


## Under NEXT TEAMMATE, or in its place when there's nobody else.
func _place_view_button() -> void:
	var top := PLATE_TOP + PLATE_SIZE.y + (106.0 if _next_button.visible else 58.0)
	_view_button.offset_top = top
	_view_button.offset_bottom = top + 40.0


func _can_watch(body: RemotePlayer) -> bool:
	return not body.shown.is_empty() and int(body.shown[4]) & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED) == 0


## Puts the camera where this view wants it: behind the watched player's head, looking where they look (pulled in
## front of walls), or in their eyes.
func update_camera(delta := 0.0) -> void:
	if camera == null or watching == null:
		return
	if first_person:
		_look_out(_eye_height(), delta)
		return
	var eye := _eye_height()
	_leave_eyes()
	var head := watching.global_position + Vector3(0, eye, 0)
	var pitch := clampf(float(watching.shown[2]), -0.6, 0.6)
	var forward := Basis(Vector3.UP, watching.rotation.y) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	var spot := head - forward * BACK + Vector3(0, UP, 0)
	var query := PhysicsRayQueryParameters3D.create(head, spot, 1)
	var hit := watching.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		spot = hit.position + (head - hit.position).normalized() * 0.25
	camera.global_transform = Transform3D(Basis.looking_at(head + forward * 3.0 - spot), spot)


func _eye_height() -> float:
	var flags: int = watching.shown[4]
	if flags & (Hitbox.FLAG_DOWNED | Hitbox.FLAG_PRONE):
		return 0.5
	return 1.1 if flags & Hitbox.FLAG_CROUCH else 1.6


## First person on a camera of somebody else's (the dev spectator, RaidCamera), whatever view was picked here.
func look_from(body: RemotePlayer, delta: float) -> void:
	watching = body
	_look_out(_eye_height(), delta)
	_dot.visible = false


## Out of their eyes again.
func look_away() -> void:
	_leave_eyes()
	watching = null


## Through their eyes: the camera at their head, tipped with their lean, their body hidden and their gun held up.
func _look_out(eye: float, delta: float) -> void:
	if _hidden != watching:
		_leave_eyes()
		_hidden = watching
		_hidden.hide_body(true)
		_pitch = float(watching.shown[2])
	var flags: int = watching.shown[4]
	var step := 1.0 if delta <= 0.0 else minf(delta * 15.0, 1.0)
	_pitch = lerpf(_pitch, float(watching.shown[2]), step)   # (their look arrives 20 times a second)
	var lean := Basis(Vector3.BACK, -float(watching.shown[3]) * Hitbox.LEAN_ANGLE)
	var turn := Basis(Vector3.UP, watching.rotation.y)
	var head := watching.global_position + turn * (lean * Vector3(0, eye, 0))
	camera.global_transform = Transform3D(turn * lean * Basis(Vector3.RIGHT, _pitch), head)
	_hold_gun(flags, delta)


## The gun in first person: the one they have out, with its parts, moved up to the eye as they aim.
func _hold_gun(flags: int, delta: float) -> void:
	var index := Hitbox.gun_of(flags)
	var id := ""
	if flags & Hitbox.FLAG_ARMED and not flags & Hitbox.FLAG_DOWNED and index < AILoadouts.NET_GUNS.size():
		# (the pistol is gun 0: FLAG_ARMED says they hold one)
		id = AILoadouts.NET_GUNS[index]
	var parts: Dictionary = watching.gun_parts[1] if watching.gun_parts.size() == 2 and watching.gun_parts[0] == id else {}
	var wanted := "" if id == "" else "%d %s %s" % [watching.peer_id, id, var_to_str(parts)]
	if wanted != _gun_shows:
		_drop_gun()
		_gun_shows = wanted
		if id != "":
			_make_gun(id, parts)
	var aim_to := 1.0 if flags & Hitbox.FLAG_AIM and view_gun != null else 0.0
	_aim = aim_to if delta <= 0.0 else move_toward(_aim, aim_to, delta * 5.0)
	var ads_fov := FOV
	var scoped := false
	if view_gun != null:
		ads_fov = float(ItemDB.weapon_stats(_stack(id, parts))["ads_fov"])
		for part: String in parts.values():
			scoped = scoped or ItemDB.item(part).get("reticle", "") == "scope"
		var key: String = view_gun.get_meta("key")
		var rest: Vector3 = view_gun.get_meta("rest")
		var ads: Vector3 = view_gun.get_meta("ads") - Vector3(0, _raise, 0)
		var held := rest.lerp(ads, _aim)
		if flags & Hitbox.FLAG_SPRINT:
			held += Vector3(-0.08, -0.1, 0.06)
		view_gun.position = held
		view_gun.rotation = (GunViewModels.REST_TURN.get(key, Vector3.ZERO) as Vector3) * (1.0 - _aim)
		view_gun.visible = not (scoped and _aim > 0.9)   # (a scope fills their view: out of the way)
		GunViewModels.pose_arms(view_gun, camera)
		_gun_flash.visible = watching.flashing()
	camera.fov = lerpf(FOV, ads_fov, _aim)
	_dot.visible = _aim < 0.5 or scoped


func _stack(id: String, parts: Dictionary) -> ItemStack:
	var stack := ItemStack.new(id)
	stack.attachments = parts.duplicate()
	return stack


## The first-person model of weapon `id` on the camera, as the player's own is built (GunViewModels), with the hands in
## the watched player's character's sleeves and gloves.
func _make_gun(id: String, parts: Dictionary) -> void:
	var key := str(ItemDB.item(id).get("model", id))
	view_gun = Node3D.new()
	view_gun.name = "ViewGun"
	var art := HeldGun.instance(id, str(watching.gun_skins.get(id, "")))
	art.name = "Art"
	view_gun.add_child(art)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = (art.get_node("Muzzle") as Node3D).position
	view_gun.add_child(muzzle)
	_gun_flash = _flash_mesh()
	muzzle.add_child(_gun_flash)
	for mesh: GeometryInstance3D in art.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(view_gun)
	_raise = GunViewModels.dress(view_gun, key, parts, muzzle.position)
	GunViewModels.add_hands(view_gun, HeldGun.MODELS[id])
	var who := Characters.character_of_look(String(Network.main.looks.get(watching.peer_id, "")), Operators.SLOTS.size())
	var tag := "%s-%s" % [who[0], who[1]]
	GunViewModels.wear(view_gun.get_node("Hands"), {"Top": tag, "Gloves": tag, "character": true})
	view_gun.set_meta("key", key)
	view_gun.set_meta("rest", VIEW_REST.get(key, GunViewModels.REST.get(key)))
	var ads: Vector3 = Gun.ADS_POSITIONS.get(key, GunViewModels.ADS.get(key))
	view_gun.set_meta("ads", GunViewModels.aim_place(view_gun, ads))


func _flash_mesh() -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.85, 0.35)
	var mesh := BoxMesh.new()
	mesh.material = material
	mesh.size = Vector3(0.08, 0.08, 0.02)
	var flash := MeshInstance3D.new()
	flash.mesh = mesh
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	return flash


func _drop_gun() -> void:
	_gun_shows = ""
	if view_gun != null:
		view_gun.get_parent().remove_child(view_gun)
		view_gun.queue_free()
		view_gun = null


## Back outside their head: body shown again, no gun on the camera, the normal view.
func _leave_eyes() -> void:
	_drop_gun()
	if _hidden != null and is_instance_valid(_hidden):
		_hidden.hide_body(false)
	_hidden = null
	_aim = 0.0
	_dot.visible = false
	if camera != null:
		camera.fov = FOV


func _draw_plate() -> void:
	if watching == null or not is_instance_valid(watching):
		return
	var rect := Rect2(Vector2.ZERO, _plate.size)
	HudStyle.draw_plate(_plate, rect)
	var title := "SPECTATING"
	var name_text := watching.player_name.to_upper()
	var gap := 12.0
	var title_w := HudStyle.text_width(title, 20) - 1.0
	var name_w := HudStyle.text_width(name_text, 30) - 1.0
	var x := roundf(rect.get_center().x - (title_w + gap + name_w) * 0.5)
	HudStyle.draw_text(_plate, title, Vector2(x, HudStyle.centered_baseline(rect.get_center().y, 20)), 20, HudStyle.INK_DIM)
	HudStyle.draw_text(_plate, name_text, Vector2(x + title_w + gap, HudStyle.centered_baseline(rect.get_center().y, 30)), 30, WorldLabelsHUD.TEAMMATE)
