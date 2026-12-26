class_name Training
extends Node
## The practice raid (0.41.68, owner: "the tutorial is not enough for someone who doesn't play extraction shooters or
## games at all"). A real raid scene on a small yard (TrainingYard), one thing at a time, each done for real: look,
## walk, run, climb, crouch, search, take, shoot, aim, reload, fight, heal, search a body, read the map, get out. Every
## place is behind a gate that opens when the step before it is done.
## Nothing in here counts: you bring nothing, keep nothing, nothing is saved but "training done", and you can't die
## (FLOOR). It can't get stuck either: whatever a step needs is given back if it's gone (_keep_supplied).
## It runs while RaidMap.training is on (Hideout.start_training) and ends in the hideout, on the tutorial's next card.

const HIDEOUT_SCENE := "res://scenes/hideout_world.tscn"
const SCAV := preload("res://scenes/scav.tscn")
const DUMMY := preload("res://scenes/target_dummy.tscn")
const PARTS := ["MOVING", "LOOTING", "SHOOTING", "FIGHTING", "GETTING OUT"]
## Health never goes under this.
const FLOOR := 30
## What the healing step starts from at most.
const HURT := 55
const ENEMY_HEALTH := 60
const CRATE_LOOT := [["backpack_medium", 1], ["ak", 1], ["rifle_ammo", 60], ["bandage", 2]]

## "part": which of PARTS. "caps": what to press (CoachCard). "opens": the gate that opens once it's done.
## Words: {keys} as in Tutorial.keys. "touch"/"touch_hint": the same for the on-screen controls.
const STEPS: Array[Dictionary] = [
	{"id": "look", "part": 0, "title": "LOOK AROUND", "caps": ["look"],
		"text": "Move the mouse to turn your head. Look at the red board on each side until it goes green.",
		"touch": "Drag your thumb on the right side of the screen. Look at the red board on each side until it goes green.",
		"hint": "The boards are on the walls, one to your left and one to your right."},
	{"id": "walk", "part": 0, "title": "WALK", "caps": ["move_forward", "move_left", "move_back", "move_right"], "at": "WALK HERE",
		"text": "Walk through the gate. {forward} always goes where you're looking.",
		"touch": "Put your left thumb on the left side and push up. You go where you're looking.", "opens_first": "start",
		"hint": "Hold {forward} down and steer with the mouse.",
		"touch_hint": "Keep your left thumb down and steer with your right."},
	{"id": "sprint", "part": 0, "title": "RUN", "caps": ["sprint", "move_forward"], "at": "RUN HERE",
		"text": "Hold {sprint} while you walk to run. Running is loud, so enemies hear it.",
		"touch": "Push the stick all the way up to run. Running is loud, so enemies hear it.",
		"hint": "Hold both keys at once, for about a second. You can go back and take a run at it."},
	{"id": "jump", "part": 0, "title": "CLIMB OVER", "caps": ["jump"], "at": "OVER THE WALL",
		"text": "Walk up to the sandbags and press {jump}. You climb over anything low.",
		"touch": "Walk up to the sandbags and tap JUMP. You climb over anything low.",
		"hint": "Get close, look straight at the wall, and keep walking forward as you press {jump}.",
		"touch_hint": "Get close, look straight at the wall, and keep walking forward as you tap JUMP."},
	{"id": "crouch", "part": 0, "title": "DUCK UNDER", "caps": ["crouch"], "at": "UNDER THE BEAM",
		"text": "Press {crouch} to crouch, then walk under the striped beam. Crouching is quiet too.",
		"touch": "Tap CROUCH, then walk under the striped beam. Crouching is quiet too.",
		"hint": "Press {crouch} once and let go. The gap is in the middle of the wall.",
		"touch_hint": "Tap CROUCH once. The gap is in the middle of the wall."},
	{"id": "search", "part": 1, "title": "SEARCH THE CRATE", "caps": ["interact"], "at": "CRATE",
		"text": "Stand up with {crouch}. Go to the crate, look at it and hold {use} until it opens.",
		"touch": "Tap CROUCH to stand up. Go to the crate, look at it and hold USE until it opens.",
		"hint": "Get close and put the cross in the middle of your view on the crate. Don't let go of {use} early.",
		"touch_hint": "Get close and put the cross in the middle of your view on the crate. Don't let go early."},
	{"id": "take", "part": 1, "title": "TAKE IT ALL", "caps": ["drag"], "at": "CRATE",
		"text": "Drag everything from the crate over to you. Backpack first: it gives you room for the rest.",
		"hint": "Quicker: hold Shift and click a thing. It goes where it belongs.",
		"touch_hint": "Put your finger on a thing, slide it to an empty square and let go."},
	{"id": "close", "part": 1, "title": "CLOSE YOUR BAG", "caps": ["inventory"], "opens": "loot",
		"text": "That's what you carry. {tab} opens and closes it at any time.",
		"touch": "That's what you carry. Tap CLOSE. The BAG button opens it again."},
	{"id": "shoot", "part": 2, "title": "SHOOT", "caps": ["shoot"], "at": "TARGETS",
		"text": "Go to the counter. Put the cross in the middle of your view on a straw man and {fire}. Hit 3 times.",
		"touch": "Go to the counter. Put the cross in the middle of your view on a straw man and press FIRE. Hit 3 times.",
		"hint": "Stand still while you shoot. Your shots go wide when you move."},
	{"id": "aim", "part": 2, "title": "TAKE AIM", "caps": ["aim", "shoot"],
		"text": "Hold {aim_low} to aim, then {fire}. Much more accurate. Land 2 shots like that.",
		"touch": "Tap AIM, then press FIRE. Much more accurate. Land 2 shots like that.",
		"hint": "Keep aiming while you shoot: don't let go until you've hit.",
		"touch_hint": "Tap AIM once. The gun comes up to your eye and stays there."},
	{"id": "reload", "part": 2, "title": "RELOAD", "caps": ["reload"], "opens": "range",
		"text": "The number at the bottom right is what's left in the gun. Press {reload} to fill it up.",
		"touch": "The number at the bottom right is what's left in the gun. Tap RELOAD to fill it up.",
		"hint": "It only reloads after you've fired. Do it before a fight, never in the middle of one."},
	{"id": "fight", "part": 3, "title": "BEAT THE SCAV", "caps": ["aim", "shoot"], "at": "ENEMY",
		"text": "An enemy is in there, and he shoots back. Peek out from behind cover, aim, shoot, hide again.",
		"hint": "You can't die in here. Go a bit closer, stay behind the sandbags, and aim for the head."},
	{"id": "heal", "part": 3, "title": "PATCH YOURSELF UP", "caps": ["heal"],
		"text": "You're hurt: see the bar at the bottom left. Press {heal} and wait for the bandage.",
		"touch": "You're hurt: see the bar at the bottom left. Tap ITEM and pick the bandage, then wait.",
		"hint": "Healing takes a few seconds and you can't shoot meanwhile. In a raid, hide first."},
	{"id": "body", "part": 3, "title": "SEARCH HIM", "caps": ["interact"], "at": "HIS THINGS",
		"text": "Enemies drop what they carried. Hold {use} at his backpack, take what you like, then close it.",
		"touch": "Enemies drop what they carried. Hold USE at his backpack, take what you like, then close it.",
		"hint": "It's lying where he fell. Close the screen with {tab} when you're done.",
		"touch_hint": "It's lying where he fell. Tap CLOSE when you're done."},
	{"id": "map", "part": 4, "title": "FIND THE WAY OUT", "caps": ["map"], "opens": "fight",
		"text": "Press {map} for the map. You're the yellow arrow. Green is an extract: your way out.",
		"touch": "Tap MAP. You're the yellow arrow. Green is an extract: your way out."},
	{"id": "extract", "part": 4, "title": "GET OUT", "caps": [], "at": "EXTRACT",
		"text": "Now the clock is on. Stand in the green light until the countdown ends, and you keep your loot.",
		"hint": "Stay inside the green square. The countdown starts over if you step out."},
]
## The last card: what a raid comes down to.
const RECAP := [
	["crate", "LOOT", "Search crates and bodies. Take what's worth money."],
	["gun", "SURVIVE", "Listen, use cover, and heal before you move on."],
	["check", "GET OUT", "Reach a green extract before the clock runs out."],
	["lock", "WHAT YOU RISK", "Die and you lose what you carried. What's in your stash is always safe."],
]

var player: Player
var raid: Raid
var hud: Node
var card: CoachCard
var enemy: Scav
var _marker: Control
var _finish: Control
var _gates := {}
var _at := -1
var _touch := false
var _boards: Array[MeshInstance3D] = []
var _seen := [false, false]
var _hits := 0
var _run := 0.0
var _map_time := 0.0
var _body: LootContainer
var _saw := false      # (the step's thing has begun: healing, reloading, the body opened)
var _supply_wait := 0.0
## Health as the healing step began.
var _hurt_at := 0


func _ready() -> void:
	var root := get_parent()
	player = root.get_node("Player")
	raid = root.get_node("Raid")
	hud = root.get_node("HUD")
	raid.raid_time = 600.0
	player.health.damaged.connect(func(_amount: int, _from: Vector3) -> void:
		player.health.current = maxi(player.health.current, FLOOR))
	player.gun.hit_confirmed.connect(func(_killed: bool, _head: bool) -> void:
		if step_id() == "shoot" or (step_id() == "aim" and player.gun.is_aiming()):
			_hits += 1)
	var crate := _crate()
	for entry: Array in CRATE_LOOT:
		crate.grid.add(entry[0], entry[1])
	for stack in crate.grid.stacks:
		if stack.id == "ak":
			stack.loaded = 30   # (ready to shoot: reloading comes after)
	for gate: String in TrainingYard.GATES:
		_gates[gate] = TrainingYard.make_gate(TrainingYard.GATES[gate])
		root.get_node("Level").add_child(_gates[gate])
	for spot in TrainingYard.TARGETS:
		var dummy := DUMMY.instantiate() as Node3D
		root.get_node("Level").add_child(dummy)
		dummy.position = spot + Vector3(0, 0.12, 0)
		dummy.rotation.y = PI
	_make_boards(root.get_node("Level"))
	# The card and the marker go under the pause menu and the bag's windows' menus, over everything else.
	_marker = Control.new()
	_marker.name = "TrainingMarker"
	_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	hud.add_child(_marker)
	hud.move_child(_marker, 0)
	card = CoachCard.new()
	hud.add_child(card)
	hud.move_child(card, (hud.get("menu") as Node).get_index())
	hud.call("start_training")
	_next()


func _crate() -> LootContainer:
	return get_parent().get_node("Loot/TrainingCrate") as LootContainer


## The boards to look at first: a target each, red until you've looked at it.
func _make_boards(level: Node) -> void:
	for spot in TrainingYard.LOOK_AT:
		var board := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.3, 1.3, 0.12)
		board.mesh = mesh
		var paint := StandardMaterial3D.new()
		paint.albedo_color = HudStyle.BLOOD
		paint.roughness = 1.0
		mesh.material = paint
		level.add_child(board)
		board.position = spot
		board.look_at_from_position(spot, Vector3(0, spot.y, TrainingYard.START_Z))
		_boards.append(board)


func step_id() -> String:
	return String(STEPS[_at]["id"]) if _at >= 0 and _at < STEPS.size() else ""


func _next() -> void:
	if _at >= 0:
		_open(String(STEPS[_at].get("opens", "")))
		card.cheer()
	_at += 1
	while _at < STEPS.size() and _skips(step_id()):
		_at += 1
	_hits = 0
	_run = 0.0
	_saw = false
	if _at >= STEPS.size():
		return
	_open(String(STEPS[_at].get("opens_first", "")))
	_begin(step_id())
	_show()


func _open(gate: String) -> void:
	if gate != "":
		TrainingYard.open_gate(_gates[gate])


## With FIRE set to aim by itself (touch), there's nothing to teach about AIM.
func _skips(id: String) -> bool:
	return id == "aim" and TouchInput.active and TouchInput.auto_ads


func _begin(id: String) -> void:
	match id:
		"fight":
			enemy = SCAV.instantiate() as Scav
			get_parent().add_child(enemy)
			enemy.global_position = TrainingYard.ENEMY_AT
			enemy.home_center = TrainingYard.ENEMY_AT
			enemy.home_radius = 5.0
			enemy.health.current = ENEMY_HEALTH
		"heal":
			player.health.current = mini(player.health.current, HURT)
			_hurt_at = player.health.current
		"map":
			(hud.get("timer_hud") as CanvasItem).modulate.a = 1.0
			raid.time_left = raid.raid_time


func _show() -> void:
	_touch = TouchInput.active
	var step := STEPS[_at]
	card.show_step(PARTS[step["part"]], step["part"], PARTS.size(), step["title"], words("text"), step["caps"], words("hint"))


## The step's "text" or "hint", for the controls in use.
func words(what: String) -> String:
	var step := STEPS[_at]
	var touch_key := "touch" if what == "text" else "touch_hint"
	var text := String(step.get(touch_key, step.get(what, "")) if TouchInput.active else step.get(what, ""))
	return Tutorial.keys(text)


func _process(delta: float) -> void:
	if _finish != null or _at >= STEPS.size():
		return
	if raid.result == "extracted":
		_show_finish()
		return
	_supply_wait -= delta
	if _supply_wait <= 0.0:
		_supply_wait = 0.5
		_keep_supplied()
	if _is_done(step_id(), delta):
		_next()
	elif TouchInput.active != _touch:
		_show()
	var clock := hud.get("timer_hud") as CanvasItem
	if step_id() != "map" and step_id() != "extract":
		clock.modulate.a = 0.0
		raid.time_left = raid.raid_time
	else:
		raid.time_left = maxf(raid.time_left, 61.0)   # (the clock is only for show)
	var bag := hud.get("loot_ui") as LootUI
	card.position.y = 12.0 if clock.modulate.a == 0.0 or bag.visible else 60.0
	bag.set_top_margin(card.size.y + 20.0 if bag.visible else 0.0)
	if (hud.get("map_hud") as CanvasItem).visible:   # (the way out is at the top of the map)
		card.position.y = card.get_viewport_rect().size.y - card.size.y - 16.0
	_marker.visible = not bag.visible and not (hud.get("map_hud") as CanvasItem).visible
	_marker.queue_redraw()


func _is_done(id: String, delta: float) -> bool:
	var z := player.global_position.z
	var bag := hud.get("loot_ui") as LootUI
	match id:
		"look":
			for i in 2:
				if not _seen[i] and _looks_at(TrainingYard.LOOK_AT[i]):
					_seen[i] = true
					((_boards[i].mesh as BoxMesh).material as StandardMaterial3D).albedo_color = HudStyle.LIFE
					UISounds.play(self, UISounds.BEEP, -12.0)
			return _seen[0] and _seen[1]
		"walk":
			return z < TrainingYard.GATES["start"] - 2.0
		"sprint":
			if player.is_sprinting() and Vector2(player.velocity.x, player.velocity.z).length() > 1.0:
				_run += delta
			return _run >= 1.0
		"jump":
			return z < TrainingYard.LOW_WALL_Z - 0.6 and player.is_on_floor()
		"crouch":
			return z < TrainingYard.CRAWL_Z - 0.8
		"search":
			return bag.visible and bag.container == _crate()
		"take":
			return _crate().is_empty()
		"close":
			return not bag.visible
		"shoot":
			return _hits >= 3
		"aim":
			return _hits >= 2
		"reload":
			_saw = _saw or player.gun.is_reloading
			return _saw and not player.gun.is_reloading and player.gun.in_mag > 1
		"fight":
			return not is_instance_valid(enemy) or enemy.health.is_dead
		"heal":
			return player.health.current > _hurt_at and not player.is_healing()
		"body":
			if _body == null:
				_body = _find_body()
			elif not _saw:
				_saw = bag.visible and bag.container == _body
			return _saw and not bag.visible
		"map":
			if (hud.get("map_hud") as CanvasItem).visible:
				_map_time += delta
			return _map_time > 2.0
	return false


## Is `point` near the middle of the view?
func _looks_at(point: Vector3) -> bool:
	var camera := player.camera
	return (-camera.global_basis.z).angle_to(point - camera.global_position) < deg_to_rad(12.0)


func _find_body() -> LootContainer:
	for node in RaidScope.nodes(self, &"loot_containers"):
		if node != _crate() and not node is GroundItem:
			return node as LootContainer
	return null


## Whatever the steps ahead need is there, however it went missing (dropped, left behind, shot away).
func _keep_supplied() -> void:
	if step_id() in ["look", "walk", "sprint", "jump", "crouch", "search", "take"]:
		return
	var inventory := player.inventory
	if (hud.get("loot_ui") as LootUI).visible:
		return
	if inventory.equipped("primary") == null and inventory.equipped("secondary") == null:
		var found := inventory.find("ak")
		if not found.is_empty():
			(found[0] as GridInventory).remove(found[1])
			inventory.equip("primary", found[1])
		else:
			inventory.equip("primary", ItemStack.new("ak"))
	if player.gun.in_mag + inventory.count_of("rifle_ammo") < 15:
		if inventory.add("rifle_ammo", 60) > 0:
			_make_room()
	# (nobody's been told about reloading yet)
	if step_id() in ["shoot", "aim"] and player.gun.weapon != null and player.gun.in_mag == 0 and not player.gun.is_reloading:
		player.gun.start_reload()
	if step_id() == "heal" and inventory.count_of("bandage") == 0 and not player.is_healing():
		if inventory.add("bandage", 1) > 0:
			_make_room()


## A bag stuffed so full that the ammo or bandage didn't fit: the pockets are emptied (the next look puts it in).
func _make_room() -> void:
	player.inventory.pockets.clear()


## Where the marker points for this step (Vector3.INF: nowhere).
func target() -> Vector3:
	match step_id():
		"walk":
			return Vector3(0, 1.8, TrainingYard.GATES["start"] - 3.0)
		"sprint":
			return Vector3(0, 1.8, TrainingYard.LOW_WALL_Z + 2.0)
		"jump":
			return Vector3(0, 1.6, TrainingYard.LOW_WALL_Z)
		"crouch":
			return Vector3(0, 1.0, TrainingYard.CRAWL_Z)
		"search", "take":
			return _crate().global_position + Vector3(0, 1.1, 0)
		"shoot":
			return Vector3(0, 2.6, TrainingYard.TARGETS[1].z)
		"fight":
			return enemy.global_position + Vector3(0, 2.3, 0) if is_instance_valid(enemy) else Vector3.INF
		"body":
			return _body.global_position + Vector3(0, 1.0, 0) if is_instance_valid(_body) else Vector3.INF
		"extract":
			return TrainingYard.EXTRACT_AT + Vector3(0, 2.2, 0)
	return Vector3.INF


func _draw_marker() -> void:
	var point := target()
	if point != Vector3.INF:
		CoachCard.draw_marker(_marker, player.camera, point, String(STEPS[_at].get("at", "")), card.position.y + card.size.y + 40.0)


## Made it out: what to remember, and the way to the hideout.
func _show_finish() -> void:
	_at = STEPS.size()
	mark_done()
	card.visible = false
	_marker.visible = false
	(hud.get("map_hud") as CanvasItem).visible = false
	UISounds.play(self, UISounds.EXTRACTED, -4.0)
	_finish = ColorRect.new()
	_finish.name = "TrainingDone"
	(_finish as ColorRect).color = Color(HudStyle.DEEP, 0.72)
	_finish.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(_finish)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(HudStyle.FACE_DK, HudStyle.LIFE, 3, 3, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var heading := UiKit.heading("YOU MADE IT OUT", 50, HudStyle.LIFE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var line := UiKit.heading("That's a whole raid. Every one goes like this:", 20)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	for entry: Array in RECAP:
		grid.add_child(_recap_card(entry[0], entry[1], entry[2]))
	var button := Button.new()
	button.name = "ToHideout"
	button.text = "TO YOUR HIDEOUT"
	button.custom_minimum_size = Vector2(0, 58)
	button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(button, 30, HudStyle.HAZARD)
	button.pressed.connect(func() -> void: go_home(get_tree()))
	box.add_child(button)


func _recap_card(icon: String, heading: String, text: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(370, 104)
	panel.add_theme_stylebox_override("panel", UiKit.box(HudStyle.FACE, HudStyle.FACE_HI, 2, 2, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var picture := PixelIcons.rect(icon, 4)
	picture.custom_minimum_size.x = 52
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var words_box := VBoxContainer.new()
	words_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words_box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words_box)
	words_box.add_child(UiKit.heading(heading, 20, HudStyle.BRASS))
	var label := UiKit.heading(text, 20)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words_box.add_child(label)
	return panel


## The practice raid is behind you (finished or left): the hideout goes on with its own part of the tutorial.
static func mark_done() -> void:
	if int(Profile.tutorial["step"]) == 0:
		Profile.tutorial["step"] = 1
		Profile.save_profile()


static func go_home(tree: SceneTree) -> void:
	mark_done()
	tree.change_scene_to_file(HIDEOUT_SCENE)
