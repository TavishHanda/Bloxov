class_name HideoutTrophies
extends Node3D
## The trophy case (lively hideout, owner 2026-11-09; steps in front of a red curtain since 0.41.47, owner: "looks outdated
## ... make sure people get rewarded when looking at that"; "Build D I love that or make options for customization?").
## Its look is a Decor spot ("trophies"): the curtain in three colours, a walnut case or a steel locker (USE at it).
## At the armory's end, against its south wall.
## Every trophy has its place (TrophyList.SHELVES): one you haven't got stands there as a dark shape, and looking at it
## says how to earn it and how far you are. One you've just earned glows until you look at it, then lands with a sound.
## Looks only: nothing's sent online but the counts (HostView), and it is rebuilt when they change
## (HideoutWorld.fill_boards), so it's always your current profile (PvE or PvP), or the leader's on a visit.
## The models: trophy_models.gd. Everything standing still is one mesh, so a full case is a few draw calls.

const LOOK_REACH := 3.4         # metres: you see what a trophy is from this close
const LOOK_CONE := 0.985        # (the dot of your view and the way to it)
const SPOT := Vector3(26.8, 0.0, 4.43)   # (hideout coordinates: the armory's end, clear of the wall's rib and the duffels)
const BACK := -0.21             # the shelves' back (z)
## Each kind of look: the shelves' tops and middles (highest first), half a shelf's depth and the width for trophies.
const CASE := {"y": [1.86, 1.45, 1.03, 0.63, 0.2], "z": [0.0, 0.0, 0.0, 0.0, 0.0], "half": 0.21, "width": 2.7, "high": 2.8}
const STEPS := {"y": [1.55, 1.14, 0.75, 0.4, 0.1], "z": [-0.1, 0.1, 0.3, 0.5, 0.7], "half": 0.1, "width": 2.9, "high": 2.75}
const CURTAINS := {"red": Color(0.5, 0.08, 0.09), "blue": Color(0.1, 0.19, 0.42), "green": Color(0.08, 0.3, 0.18)}
const LIGHT_LAYER := 1 << 14    # only the case itself takes its lamps' light: the hideout's own is baked
const SEEN_PATH := "user://trophies_seen.json"

const WOOD := Color(0.34, 0.19, 0.11)
const WOOD_DARK := Color(0.22, 0.12, 0.07)
const FELT := Color(0.1, 0.25, 0.2)
const BRASS := Color(0.85, 0.62, 0.27)
const LAMP := Color(1.0, 0.85, 0.55)
const STEEL := Color(0.36, 0.4, 0.37)
const STONE := Color(0.6, 0.53, 0.43)

## Every trophy's place: [{"id", "node", "label", "tier"}] (for the prompt and the tests).
var trophies: Array[Dictionary] = []
var cabinet: Node3D
var look := ""                  # which of Decor's looks is up
var _on := false
var _shown := ""                # what the case was last built from
var _fresh := {}                # id -> its node, earned but not looked at yet
var _seen := {}                 # stash -> {id: the step last looked at}
var _time := 0.0


func setup(level: Node3D) -> void:
	if not Reacts.wanted(self) or level == null:
		return
	_on = true
	position = SPOT
	rotation.y = PI   # (its front, +z, faces across the room)
	_load_seen()
	refresh()


## Builds the case from the profile (call after anything that could change it: back from a raid, levelling up...).
func refresh() -> void:
	if not _on:
		return
	var now := HostView.trophies()
	look = HostView.decor_showing("trophies")
	var key := str([now, look, HostView.active(), Profile.mode])
	if key == _shown:
		return
	_shown = key
	trophies.clear()
	_fresh.clear()
	if cabinet != null:
		remove_child(cabinet)
		cabinet.queue_free()
	cabinet = Node3D.new()
	cabinet.name = "Case"
	add_child(cabinet)
	var pile := TrophyModels.Pile.new()
	var plan: Dictionary = STEPS if CURTAINS.has(look) else CASE
	var front: float = plan["half"]
	if CURTAINS.has(look):
		_build_steps(pile, CURTAINS[look])
	elif look == "steel":
		_build_locker(pile)
	else:
		_build_walnut(pile)
	_stand(plan)
	var glows: Array[Vector3] = []
	var seen: Dictionary = _seen.get(Profile.mode, {})
	for s in TrophyList.SHELVES.size():
		var ids: Array = TrophyList.SHELVES[s]
		for i in ids.size():
			var id: String = ids[i]
			var at := Vector3((i - (ids.size() - 1) * 0.5) * float(plan["width"]) / ids.size(), plan["y"][s], plan["z"][s])
			var count := int(now[id])
			var tier := TrophyList.tier(id, count)
			var node := Node3D.new()
			node.name = id
			node.position = at
			cabinet.add_child(node)
			trophies.append({"id": id, "node": node, "label": TrophyList.text(id, count), "tier": tier})
			if tier > 0 and plan == CASE:
				glows.append(at + Vector3(0.0, 0.16, BACK + 0.03))
			if tier > int(seen.get(id, 0)) and not HostView.active():
				_stand_out(id, node, tier, front)
			else:
				pile.force = "dark" if tier == 0 else ""
				pile.at = Transform3D(Basis.from_scale(Vector3.ONE * _scale(s)), at)
				TrophyModels.draw(pile, id, maxi(tier, 1))
				pile.force = ""
				pile.at = Transform3D.IDENTITY
			if TrophyList.LIST[id].has("plate"):
				pile.box(Vector3(0.3, 0.042, 0.008), at + Vector3(0.0, -0.045 if plan == STEPS else -0.024, front + 0.004), BRASS if tier > 0 else BRASS.darkened(0.6), "metal")
				_text(TrophyList.LIST[id]["plate"], at + Vector3(0.0, -0.045 if plan == STEPS else -0.024, front + 0.011), 24, 0.0016,
					Color(0.16, 0.09, 0.03) if tier > 0 else Color(0.75, 0.68, 0.55), 5.0)
	var got := TrophyList.earned(now)
	var sign: Vector3 = {"walnut": Vector3(0.0, 2.63, 0.222), "steel": Vector3(0.0, 2.52, 0.252)}.get(look, Vector3(0.0, 2.3, -0.093))
	_text("TROPHIES", sign + Vector3(-0.14, 0.0, 0.0), 40, 0.0042, Color(1.0, 0.86, 0.5))
	_text("%d / %d" % [got, TrophyList.LIST.size()], sign + Vector3(0.42, -0.005, 0.0), 40, 0.0026,
		Color(1.0, 0.95, 0.75) if got == TrophyList.LIST.size() else Color(0.95, 0.75, 0.4))
	_mesh(pile.mesh(), cabinet)
	_glow(glows)
	set_process(not _fresh.is_empty())


## What you're looking at (its label), or "" (from your eye at `eye`, looking along `ahead`). A new trophy lands as you
## look at it.
func looked_at(eye: Vector3, ahead: Vector3) -> String:
	var best := {}
	var best_dot := LOOK_CONE
	for t: Dictionary in trophies:
		var to: Vector3 = (t["node"] as Node3D).global_position + Vector3.UP * 0.14 - eye
		var d := to.length()
		if d > LOOK_REACH or d < 0.05:
			continue
		var dot := ahead.dot(to / d)
		if dot > best_dot:
			best_dot = dot
			best = t
	if best.is_empty():
		return ""
	if _fresh.has(best["id"]):
		_land(best)
	return best["label"]


## True if you're up close and looking at the case (USE changes its look).
func in_reach(eye: Vector3, ahead: Vector3) -> bool:
	if not _on:
		return false
	var from := global_transform.affine_inverse() * eye
	var way := global_transform.basis.inverse() * ahead
	if from.z < 0.0 or from.z > 2.9 or way.z > -0.2:
		return false
	var at := from + way * (from.z / -way.z)   # (where you look, on the plane it stands on)
	return absf(at.x) < 1.5 and at.y > 0.0 and at.y < 2.8


func _process(delta: float) -> void:
	_time += delta
	for id: String in _fresh:   # (floating and turning a little until you look)
		var model := (_fresh[id] as Node3D).get_node("Model") as Node3D
		model.position.y = 0.03 + sin(_time * 2.5 + model.get_index()) * 0.012
		model.rotation.y = sin(_time * 1.3) * 0.35


# --- New trophies ----------------------------------------------------------------------------------------------------

func _scale(shelf: int) -> float:
	return 1.12 if shelf in [0, 2] else 1.0


## A trophy you haven't looked at since you earned it: a node of its own, with a NEW tag.
func _stand_out(id: String, node: Node3D, tier: int, front: float) -> void:
	var pile := TrophyModels.Pile.new()
	TrophyModels.draw(pile, id, tier)
	var model := _mesh(pile.mesh(), node)
	model.name = "Model"
	for s in TrophyList.SHELVES.size():
		if (TrophyList.SHELVES[s] as Array).has(id):
			model.scale = Vector3.ONE * _scale(s)
	var tag := _text("NEW", node.position + Vector3(0.0, 0.035, front + 0.02), 24, 0.0024, Color(1.0, 0.9, 0.4), 9.0)
	tag.outline_size = 8
	tag.outline_modulate = Color(0.55, 0.1, 0.08)
	node.set_meta(&"tag", tag)
	_fresh[id] = node


## You looked at a new one: it jumps, turns once and settles, with one of the box wins' chimes.
func _land(t: Dictionary) -> void:
	var id: String = t["id"]
	var node: Node3D = _fresh[id]
	_fresh.erase(id)
	set_process(not _fresh.is_empty())
	(node.get_meta(&"tag") as Node).queue_free()
	var stash: Dictionary = _seen.get_or_add(Profile.mode, {})
	stash[id] = int(t["tier"])
	_save_seen()
	var model := node.get_node("Model") as Node3D
	var turn := create_tween().set_parallel()
	turn.tween_property(model, "rotation:y", TAU, 0.7).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	turn.tween_property(model, "position:y", 0.0, 0.7).from(0.09).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	turn.tween_property(model, "scale", model.scale, 0.5).from(model.scale * 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var grand := id in ["boss_raijin", "boss_bloxov", "truck", "medal_4"]
	UISounds.play(self, UISounds.BOX_WINS[2 if grand else 1 if int(t["tier"]) > 1 or id.begins_with("boss") else 0], -10.0)


## What this device has looked at, so a trophy is only new once (not worth a place in the profile).
func _load_seen() -> void:
	if not FileAccess.file_exists(SEEN_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SEEN_PATH))
	if data is Dictionary:
		for stash: Variant in data:
			if data[stash] is Dictionary:
				_seen[stash] = data[stash]


func _save_seen() -> void:
	var file := FileAccess.open(SEEN_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_seen))


# --- The case --------------------------------------------------------------------------------------------------------

## Steps of pale stone up to a heavy curtain on a brass rail, the sign hung on it.
func _build_steps(p: TrophyModels.Pile, cloth: Color) -> void:
	for i in 24:       # (the curtain's folds)
		p.prism(0.085, 0.075, 2.5, Vector3(-1.495 + i * 0.13, 1.37, -0.19), cloth if i % 2 else cloth.lightened(0.07), "matte", 8)
	for i in 6:        # (the swags across its top, with a gold fringe)
		var x := -1.25 + i * 0.5
		for k in 5:
			var drop := 0.12 + 0.11 * (1.0 - absf(k - 2.0) / 2.5)
			p.box(Vector3(0.1, drop, 0.04), Vector3(x + (k - 2) * 0.1, 2.66 - drop * 0.5, -0.09), cloth.darkened(0.12))
			p.box(Vector3(0.1, 0.025, 0.042), Vector3(x + (k - 2) * 0.1, 2.65 - drop, -0.089), BRASS)
	p.prism(0.028, 0.028, 3.2, Vector3(0.0, 2.68, -0.14), BRASS, "metal", 8, Vector3(0.0, 0.0, PI / 2))
	for s: float in [-1.0, 1.0]:
		p.prism(0.055, 0.055, 0.06, Vector3(s * 1.62, 2.68, -0.14), BRASS, "metal", 8, Vector3(0.0, 0.0, PI / 2))
	p.box(Vector3(1.25, 0.26, 0.03), Vector3(0.0, 2.3, -0.11), WOOD)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(1.31, 0.025, 0.04), Vector3(0.0, 2.3 + s * 0.14, -0.108), BRASS, "metal")
	for k in 5:
		var top: float = STEPS["y"][k]
		var z: float = STEPS["z"][k]
		p.box(Vector3(3.0, top, 0.2), Vector3(0.0, top * 0.5, z), STONE.darkened((k % 2) * 0.08))
		p.box(Vector3(3.02, 0.02, 0.02), Vector3(0.0, top - 0.01, z + 0.1), BRASS, "metal")
	for x: float in [-1.0, 0.0, 1.0]:
		_lamp(Vector3(x, 2.35, 1.0), Color(1.0, 0.82, 0.55), 0.65, 2.4)


## The walnut case: green felt behind the shelves, brass edges, a warm strip light under every shelf.
func _build_walnut(p: TrophyModels.Pile) -> void:
	p.box(Vector3(2.9, 0.14, 0.5), Vector3(0.0, 0.07, 0.0), WOOD_DARK)
	p.box(Vector3(2.7, 2.3, 0.03), Vector3(0.0, 1.25, BACK), FELT)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(0.09, 2.25, 0.44), Vector3(s * 1.395, 1.25, 0.0), WOOD)
		p.box(Vector3(0.03, 2.1, 0.02), Vector3(s * 1.395, 1.25, 0.228), BRASS, "metal")
	for y: float in CASE["y"]:
		p.box(Vector3(2.7, 0.045, 0.42), Vector3(0.0, y - 0.0225, 0.0), WOOD.lightened(0.08))
		p.box(Vector3(2.7, 0.012, 0.012), Vector3(0.0, y - 0.052, 0.2), LAMP, "glow")
	p.box(Vector3(2.7, 0.012, 0.02), Vector3(0.0, 2.362, 0.19), LAMP, "glow")
	p.box(Vector3(2.94, 0.1, 0.52), Vector3(0.0, 2.42, 0.0), WOOD)
	p.box(Vector3(3.02, 0.05, 0.58), Vector3(0.0, 2.49, 0.0), WOOD_DARK)
	p.box(Vector3(1.25, 0.26, 0.05), Vector3(0.0, 2.63, 0.19), WOOD)
	p.box(Vector3(1.31, 0.03, 0.07), Vector3(0.0, 2.775, 0.19), BRASS, "metal")
	for y: float in [2.2, 1.3, 0.5]:
		_lamp(Vector3(0.0, y, 0.75), Color(1.0, 0.8, 0.52), 0.55, 1.9)


## The steel locker: pegboard, hazard stripes and cold strip lights.
func _build_locker(p: TrophyModels.Pile) -> void:
	p.box(Vector3(2.8, 2.36, 0.03), Vector3(0.0, 1.2, BACK), STEEL.darkened(0.35))
	for i in 18:
		for j in 14:
			p.box(Vector3(0.016, 0.016, 0.008), Vector3(-1.275 + i * 0.15, 0.3 + j * 0.155, BACK + 0.016), Color(0.09, 0.1, 0.1))
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(0.07, 2.4, 0.42), Vector3(s * 1.385, 1.2, 0.0), STEEL)
		for k in 9:
			p.box(Vector3(0.072, 0.06, 0.012), Vector3(s * 1.385, 0.2 + k * 0.25, 0.214), Color(0.95, 0.7, 0.12) if k % 2 == 0 else Color(0.12, 0.12, 0.12))
	for y: float in CASE["y"]:
		p.box(Vector3(2.7, 0.04, 0.42), Vector3(0.0, y - 0.02, 0.0), STEEL.lightened(0.1), "metal")
		p.box(Vector3(2.7, 0.055, 0.012), Vector3(0.0, y - 0.026, 0.204), STEEL.darkened(0.2), "metal")
		p.box(Vector3(2.6, 0.014, 0.03), Vector3(0.0, y - 0.05, 0.16), Color(0.85, 0.95, 1.0), "glow")
	p.box(Vector3(2.86, 0.32, 0.48), Vector3(0.0, 2.52, 0.0), STEEL.darkened(0.15))
	p.box(Vector3(2.7, 0.014, 0.03), Vector3(0.0, 2.352, 0.16), Color(0.85, 0.95, 1.0), "glow")
	for y: float in [2.2, 1.3, 0.5]:
		_lamp(Vector3(0.0, y, 0.75), Color(0.82, 0.92, 1.0), 0.5, 1.9)


func _lamp(at: Vector3, colour: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	lamp.light_cull_mask = LIGHT_LAYER
	lamp.position = at
	cabinet.add_child(lamp)


## Its body: you can't walk through it.
func _stand(plan: Dictionary) -> void:
	var deep: float = float(plan["z"][4]) + float(plan["half"])
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, plan["high"], deep - BACK)
	shape.shape = box
	shape.position = Vector3(0.0, box.size.y * 0.5, (deep + BACK) * 0.5)
	body.add_child(shape)
	cabinet.add_child(body)


## The lamp's pool on the felt behind each trophy you have (one MultiMesh, the hideout's own glow shader).
func _glow(at: Array[Vector3]) -> void:
	if at.is_empty():
		return
	var quad := QuadMesh.new()
	quad.material = TrophyModels.pool()
	var pools := MultiMesh.new()
	pools.transform_format = MultiMesh.TRANSFORM_3D
	pools.mesh = quad
	pools.instance_count = at.size()
	for i in at.size():
		pools.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.56), at[i]))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = pools
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabinet.add_child(shown)


func _mesh(mesh: ArrayMesh, parent: Node3D) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.layers = 1 | LIGHT_LAYER
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shown)
	return shown


## `see`: how near you have to be to see it (0 = any distance).
func _text(words: String, at: Vector3, font_size: int, pixel: float, colour: Color, see := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = HudStyle.font(font_size)
	label.font_size = font_size
	label.pixel_size = pixel
	label.modulate = colour
	label.outline_size = 0
	label.position = at
	label.visibility_range_end = see
	cabinet.add_child(label)
	return label


## True if the case stands near the workbench, clear of the hideout's walls and props (the tests): rays from its middle
## out to each corner, at a few heights, hit nothing.
func board_near(level: Node3D) -> bool:
	var bench := level.get_node_or_null("Stations/workbench") as Node3D
	if bench == null or not is_inside_tree():
		return false
	var body := cabinet.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
	var shape := body.get_child(0) as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	for h: float in [0.3, 1.0, 1.7, 2.6]:
		for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
			var middle := Vector3(0.0, h, shape.position.z)
			var ray := PhysicsRayQueryParameters3D.create(global_transform * middle,
				global_transform * (middle + corner * size * 0.51), 1 | 512, [body.get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				return false
	return global_position.distance_to(bench.global_position) < 8.0
