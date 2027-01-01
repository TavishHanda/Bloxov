class_name GunViewModels
extends RefCounted
## The first-person gun models (0.18.1): the same .glb models other players and the AI hold (HeldGun,
## art_source/scripts/make_gun.py), one per view model key. The rifle and pistol go into the Model and PistolModel nodes
## of player.tscn, the others into new nodes built here; each has a "Muzzle" marker with the muzzle flash (copied from
## the rifle's), moved onto the model's own muzzle.

## Turned a little at the hip so its side shows (the shotgun's pump; less since 0.20.15, owner: it faced too far left),
## straight when aimed.
const REST_TURN := {"shotgun": Vector3(0.0, 0.1, 0.1)}
## Where each model sits at rest, and when aimed (centred; the height comes from the model's iron sights, see
## aim_height()). The rifle's and pistol's rest places are their nodes' in player.tscn.
const REST := {"reaper": Vector3(0.22, -0.2, -0.42), "smg": Vector3(0.2, -0.19, -0.38), "shotgun": Vector3(0.22, -0.2, -0.42), "sniper": Vector3(0.22, -0.2, -0.44),
	"viper": Vector3(0.17, -0.16, -0.36), "hornet": Vector3(0.2, -0.19, -0.38), "brawler": Vector3(0.22, -0.2, -0.42), "talon": Vector3(0.22, -0.2, -0.44),
	"arclight": Vector3(0.22, -0.2, -0.44), "mutt": Vector3(0.22, -0.2, -0.42), "jolt": Vector3(0.17, -0.16, -0.38)}
const ADS := {"reaper": Vector3(0, -0.092, -0.26), "smg": Vector3(0, -0.086, -0.32), "shotgun": Vector3(0, -0.072, -0.38), "sniper": Vector3(0, -0.084, -0.4),
	"viper": Vector3(0, -0.036, -0.28), "hornet": Vector3(0, -0.086, -0.32), "brawler": Vector3(0, -0.072, -0.38), "talon": Vector3(0, -0.084, -0.38),
	"arclight": Vector3(0, -0.086, -0.4), "mutt": Vector3(0, -0.09, -0.36), "jolt": Vector3(0, -0.06, -0.3)}
## View model key -> the weapon whose model it shows (HeldGun.MODELS).
const WEAPONS := {"rifle": "ak", "reaper": "reaper", "pistol": "pistol", "smg": "smg", "shotgun": "shotgun", "sniper": "sniper",
	"viper": "viper", "hornet": "hornet", "brawler": "brawler", "talon": "talon", "arclight": "arclight", "mutt": "mutt", "jolt": "jolt"}
## Aimed, the sight line runs through the middle of the screen, where the shots go (0.21.16: it sat 3 mm under it,
## so the sights pointed a little low of the crosshair, owner).


## Puts the gun models into `gun` (the Gun node), in `skins` (weapon -> gun skin, GunSkins.worn). Returns {key: model}
## for the models it adds.
static func build_all(gun: Node3D, skins := {}) -> Dictionary:
	var flash := gun.get_node("Model/Muzzle/Flash") as Node3D
	var holders := {"rifle": gun.get_node("Model"), "pistol": gun.get_node("PistolModel")}
	var models := {}
	for key: String in REST:
		var holder := Node3D.new()
		holder.name = key.capitalize() + "Model"
		holder.position = REST[key]
		holder.visible = false
		var muzzle := Marker3D.new()
		muzzle.name = "Muzzle"
		holder.add_child(muzzle)
		muzzle.add_child(flash.duplicate())
		gun.add_child(holder)
		holders[key] = holder
		models[key] = holder
	for key: String in holders:
		var holder: Node3D = holders[key]
		var art := HeldGun.instance(WEAPONS[key], str(skins.get(WEAPONS[key], "")))
		art.name = "Art"
		holder.add_child(art)
		for mesh: GeometryInstance3D in art.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(holder.get_node("Muzzle") as Node3D).position = (art.get_node("Muzzle") as Node3D).position
		add_hands(holder, HeldGun.MODELS[WEAPONS[key]])
	return models


# --- Hands (0.20.15, owner: "add like a hand model holding the gun") ---------------------------------

## The hands model (art_source/scripts/make_hands.py): each gun's two hands, and the forearms.
const HANDS := "res://assets/models/hands/hands.glb"
## Where the elbows are, in the Gun node's frame (just under and behind the camera): the forearms point at them.
const ELBOW_R := Vector3(0.24, -0.46, 0.02)
const ELBOW_L := Vector3(-0.14, -0.44, -0.12)


## Puts gun `gun`'s hands (and both forearms) on first-person `holder`, as a "Hands" node lined up with its Art.
static func add_hands(holder: Node3D, gun: String, path := HANDS) -> void:
	var hands: Node3D = (load(path) as PackedScene).instantiate()
	hands.name = "Hands"
	PixelModel.make_crisp(hands)
	for child: Node in hands.get_children():
		if not child.name in [gun + "_R", gun + "_L", "ArmR", "ArmL", "grab_L", "small_L"]:
			hands.remove_child(child)
			child.free()
	for mesh: GeometryInstance3D in hands.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wear(hands, PlayableModels.hands_look(Profile.characters))
	for fist: String in ["grab_L", "small_L"]:   # (what the left hand reloads with)
		var hand := hands.get_node_or_null(fist) as Node3D
		if hand != null:
			hand.set_meta("wrist", hand.position)
			hand.visible = false
	holder.add_child(hands)
	hands.set_meta("gun", gun)


## The dressed sleeve and glove materials, shared and kept for good: one freed while its hands were being freed left
## the renderer pointing at it (an engine error on the server when a player left, 0.21.16).
static var _dressed := {}


## Dresses the hands in your character's jacket and gloves (0.21.11, owner: the hands should match the character you
## picked in the wardrobe): the sleeves and gloves get that option's texture (make_hands.py writes them).
## A character's look (PlayableModels.hands_look, "character" set) names its own textures, "<id>-<skin>".
static func wear(hands: Node3D, look: Dictionary) -> void:
	var outfit := look if look.has("character") else Operators.clean(look)
	var swap := {"gun_sleeve_black": "sleeve-" + String(outfit["Top"]), "gun_glove_black": "glove-" + String(outfit["Gloves"])}
	for mesh_instance: MeshInstance3D in hands.find_children("*", "MeshInstance3D", true, false):
		if mesh_instance.mesh == null:
			continue
		for i in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(i) as BaseMaterial3D
			if material == null or not swap.has(material.resource_name):
				continue
			var path := "res://assets/models/hands/outfit/%s.png" % swap[material.resource_name]
			if not ResourceLoader.exists(path):
				continue
			var key := "%s|%s" % [material.resource_path + material.resource_name, path]
			if not _dressed.has(key):
				var dressed := material.duplicate() as BaseMaterial3D
				dressed.albedo_texture = load(path)
				_dressed[key] = dressed
			mesh_instance.set_surface_override_material(i, _dressed[key])


## Points the forearms of `holder`'s hands from the wrists at the elbows (`frame`: the Gun node). Call after moving it.
static func pose_arms(holder: Node3D, frame: Node3D) -> void:
	var hands := holder.get_node_or_null("Hands") as Node3D
	if hands == null or not hands.is_visible_in_tree():
		return
	var gun: String = hands.get_meta("gun")
	for side: String in ["R", "L"]:
		var arm := hands.get_node("Arm" + side) as Node3D
		var hand: String = hands.get_meta("left") if side == "L" and hands.has_meta("left") else gun + "_" + side
		var wrist := (hands.get_node(hand) as Node3D).global_position
		var elbow := frame.to_global(ELBOW_R if side == "R" else ELBOW_L)
		arm.global_position = wrist
		if not wrist.is_equal_approx(elbow):
			arm.look_at(elbow, frame.global_basis.x)


## How high the model's iron sights are (aiming puts them level with the middle of the screen).
static func sight_height(model: Node3D) -> float:
	return (model.get_node("Art/Sight") as Node3D).position.y


## Where model `model` sits when aimed, from `ads` (its centred place) and its sights.
static func aim_place(model: Node3D, ads: Vector3) -> Vector3:
	return Vector3(ads.x, -sight_height(model), ads.z)


# --- Attachments on the gun (0.15.6; models 0.18.1) ----------------------------------

## Shows `attachments` (slot -> id) on first-person `model` (or a held gun, HeldGun.dress): their models (assets/models/guns/att_<id>.glb) under an
## "Attachments" node, the mag stretched for an extended mag, the muzzle moved out past a barrel part. `muzzle_rest` is
## where the muzzle sits bare. Returns how far the optic raises the sight line (aiming lowers the gun by that much).
## 0.35.28: the same attachments as last time are left on (switching guns used to take them off and build them again,
## and on the web building a part's look again froze the game: owner, a lag spike on every switch to the secondary).
static func dress(model: Node3D, key: String, attachments: Dictionary, muzzle_rest: Vector3) -> float:
	var dressed := var_to_str(attachments)
	if model.get_meta(&"dressed", "") == dressed and model.has_node("Attachments"):
		return float(model.get_meta(&"raise", 0.0))
	var old := model.get_node_or_null("Attachments")
	if old != null:
		model.remove_child(old)
		old.free()
	var holder := Node3D.new()
	holder.name = "Attachments"
	model.add_child(holder)
	var art := model.get_node("Art") as Node3D
	holder.position = art.position   # (a held gun's Art sits off its grip, HeldGun.show; first person's at 0)
	var muzzle := model.get_node("Muzzle") as Node3D
	muzzle.position = muzzle_rest
	var mag := art.get_node_or_null("Mag") as Node3D
	if mag != null:
		mag.scale = Vector3(1, 1.8 if attachments.values().has("drum_mag") else 1.5 if attachments.values().has("ext_mag") else 1.0, 1)
	var irons := art.get_node_or_null("Irons") as Node3D
	if irons != null:   # an optic replaces the iron sights (0.20.20): never both on the gun
		irons.visible = not (attachments.has("scope") or attachments.has("sight"))
	var raise := 0.0
	for slot: String in attachments:
		# (0.40.0: a tiered attachment uses another one's model, "look", in its own colour, "finish")
		var data: Dictionary = ItemDB.ITEMS.get(attachments[slot], {})
		var look: String = data.get("look", attachments[slot])
		var path := "res://assets/models/guns/att_%s.glb" % look
		var own := "res://assets/models/guns/att_%s_%s.glb" % [look, key]   # a gun's own look of it (0.35.18)
		if ResourceLoader.exists(own):
			path = own
		var mount := art.get_node_or_null({"scope": "Optic", "sight": "Optic", "grip": "Fore"}.get(slot, "Muzzle")) as Node3D
		if mount == null or not ResourceLoader.exists(path):
			continue
		if not _parts.has(path):
			_parts[path] = load(path)
		var part: Node3D = (_parts[path] as PackedScene).instantiate()
		PixelModel.make_crisp(part)
		if data.has("finish"):
			apply_finish(part, data["finish"])
		for mesh: GeometryInstance3D in part.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(part)
		part.position = mount.position
		match slot:
			"scope", "sight":
				raise = mount.position.y + (part.get_node("Line") as Node3D).position.y - sight_height(model)
			"barrel":
				part.position = muzzle_rest - art.position
				var end := part.get_node_or_null("End") as Node3D
				if end != null:
					muzzle.position = muzzle_rest + end.position
	model.set_meta(&"dressed", dressed)
	model.set_meta(&"raise", raise)
	return raise


## Each attachment tier's finish (0.40.0): basic = worn bare steel, good = olive, best = coyote tan. The models are
## near black with their colour in a texture, so a finish multiplies the colour (above 1 lightens).
const FINISHES := {"basic": Color(2.0, 2.05, 2.1), "good": Color(1.5, 1.7, 1.0), "best": Color(3.0, 2.4, 1.5)}
## Finished copies of materials, kept: material instance id + finish -> material (same shader, only the colour changes).
static var _finished := {}


## Gives every mesh under `root` attachment finish `finish` (FINISHES): its own colours pulled towards the finish's.
## Also used for the inventory icons (tools/item_models.gd).
static func apply_finish(root: Node, finish: String) -> void:
	var tint: Color = FINISHES.get(finish, Color.WHITE)
	for node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for i in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(i) as BaseMaterial3D
			if material == null:
				continue
			var cache_key := "%d:%s" % [material.get_instance_id(), finish]
			if not _finished.has(cache_key):
				var copy := material.duplicate() as BaseMaterial3D
				copy.albedo_color = material.albedo_color * tint
				_finished[cache_key] = copy
			mesh_instance.set_surface_override_material(i, _finished[cache_key])


## Attachment models loaded so far, kept (0.35.28): loading one again on every switch made new copies of its looks.
static var _parts := {}


# --- Animations (0.20.24, owner: reload animations and a visual kick per shot) ------------------------

## How hard each model jolts back and up when it fires. Only the model moves: aim, recoil and spread don't change.
const KICK := {"rifle": 1.0, "reaper": 0.9, "pistol": 0.8, "smg": 0.65, "shotgun": 1.7, "sniper": 1.9, "viper": 1.1, "hornet": 0.75, "brawler": 1.5,
	"talon": 1.9, "arclight": 1.9, "mutt": 1.2, "jolt": 1.6}

## Each view model's own reload (0.25.29, owner: the Lancer had the same reload as the pistol): "rock" (the Hound: the
## mag rocks out and back in, the handle on its right is racked), "slap" (the Wasp: the cocking handle is locked back,
## the mag swapped, the handle slapped home), "drop" (the Stinger: the mag drops out of the grip, a new one goes in from
## below, the slide is racked), "bolt" (the Lancer: the bolt turns up and back, rounds are pushed in from the top, the
## bolt goes home), "shells" (the Mauler: a shell at a time into the port underneath), "cylinder" (the Jolt, 0.40.81: the
## cylinder swings out to the left, rounds are pushed in from behind, it snaps shut).
const RELOAD_STYLE := {"rifle": "rock", "reaper": "rock", "smg": "slap", "pistol": "drop", "sniper": "bolt", "shotgun": "shells",
	"viper": "drop", "hornet": "slap", "brawler": "shells", "talon": "rock", "arclight": "rock", "mutt": "rock", "jolt": "cylinder"}


## The kick's offset to the model's place and turn, for kick amount `kick` (a spring, about 1 at its peak) and
## `side` (-1..1, a little sideways roll, new each shot). Smaller when aimed.
static func kick_offset(kick: float, side: float, aim: float) -> Array[Vector3]:
	var k := kick * lerpf(1.0, 0.45, aim)
	return [Vector3(0.004 * side, 0.006, 0.05) * k, Vector3(0.09, 0.02 * side, 0.05 * side) * k]


## When view model `key`'s reload sounds play, as [t, sound] in order (`t`: how far through, 0-1): "out" the mag
## released (or the Lancer's bolt drawn back), "in" the mag going in (the rounds, a shell), "click" a handle, slide or
## bolt being worked. `empty`: reloading from empty (the gun is racked at the end).
static func reload_sounds(key: String, empty: bool) -> Array:
	match RELOAD_STYLE.get(key, "rock"):
		"shells":
			return [[0.6, "in"]]
		"bolt":
			return [[0.17, "click"], [0.25, "out"], [0.54, "in"], [0.86, "click"]]
		"cylinder":
			return [[0.08, "click"], [0.2, "out"], [0.56, "in"], [0.8, "click"]]
		"slap":
			if empty:
				return [[0.16, "click"], [0.33, "out"], [0.62, "in"], [0.82, "click"]]
			return [[0.16, "out"], [0.62, "in"]]
		"drop":
			return [[0.04, "out"], [0.52, "in"]] + ([[0.82, "click"]] if empty else [])
	return [[0.16, "out"], [0.62, "in"]] + ([[0.84, "click"]] if empty else [])


## How much the whole gun bumps `t` through a reload: as the mag (or rounds) go in and the gun is worked.
static func reload_jolt(key: String, t: float, empty: bool) -> float:
	var jolt := 0.0
	for sound: Array in reload_sounds(key, empty):
		if sound[1] != "out":
			jolt += _bump(t, sound[0], 0.05)
	return jolt


## How the whole gun is held `t` through a reload of view model `key`, added to where it sits and how it's turned:
## brought in and rolled so the magazine (the Lancer's bolt, the Mauler's loading port) faces the hand working it.
static func reload_hold(key: String, t: float, empty: bool) -> Array[Vector3]:
	var jolt := reload_jolt(key, t, empty)
	match RELOAD_STYLE.get(key, "rock"):
		"cylinder":
			return [Vector3(-0.07, 0.05 + 0.01 * jolt, 0.02), Vector3(0.35 + 0.06 * jolt, 0.2, 0.25)]
		"bolt":
			return [Vector3(-0.07, 0.02 + 0.01 * jolt, 0.03), Vector3(0.12 + 0.06 * jolt, 0.12, -0.38)]
	return [Vector3(-0.07, 0.02 + 0.01 * jolt, 0.03), Vector3(0.12 + 0.06 * jolt, 0.12, -0.38)]


## Poses `holder`'s hands, magazine and bolt (handle, slide) `t` through a reload (0-1) of view model `key`; `t` < 0
## puts them all back where they are when holding the gun. `empty`: reloading from empty (the gun is racked).
static func reload_pose(holder: Node3D, key: String, t: float, empty: bool) -> void:
	var hands := holder.get_node_or_null("Hands") as Node3D
	if hands == null:
		return
	var gun := String(hands.get_meta("gun"))
	var left := hands.get_node(gun + "_L") as Node3D
	var right := hands.get_node(gun + "_R") as Node3D
	var mag := holder.get_node_or_null("Art/Mag") as Node3D
	var bolt := holder.get_node_or_null("Art/Bolt") as Node3D
	var irons := holder.get_node_or_null("Art/Irons") as Node3D
	for node: Node3D in [left, right, mag, bolt, irons]:
		if node == null:
			continue
		if not node.has_meta("rest"):
			node.set_meta("rest", node.position)
			node.set_meta("rest_turn", node.rotation)
		node.position = node.get_meta("rest")
		node.rotation = node.get_meta("rest_turn")
	left.visible = true
	for path: String in ["Hands/grab_L", "Hands/small_L", "Shell", "Art/Mag/PistolMag"]:
		var node := holder.get_node_or_null(path) as Node3D
		if node != null:
			node.visible = false
	var rounds := left.get_node_or_null("Rounds") as Node3D
	if rounds != null:
		rounds.visible = false
	if hands.has_meta("left"):
		hands.remove_meta("left")
	if t < 0.0:
		return
	if has_reload_clip(key):
		_reload_clip(holder, hands, key, t, empty)
	elif bolt != null and RELOAD_STYLE.get(key) == "cylinder":
		_reload_cylinder(left, bolt, t)
	elif bolt != null:
		_reload_bolt(left, right, bolt, t)


# The reloads made in Blender (0.40.94, owner: "remake them with blender if they are bad"; art_source/scripts/
# make_fp_reloads.py): the gun is turned so you see its magazine well or loading port, and what goes in and out of it.
const RELOADS := "res://assets/models/hands/fp_reloads.glb"
## The clips one after the other in its one animation, and how many frames each has (as in the script).
const RELOAD_CLIPS: Array[String] = ["rifle", "rifle_empty", "reaper", "reaper_empty", "talon", "talon_empty", "mutt", "mutt_empty",
	"smg", "smg_empty", "hornet", "hornet_empty", "pistol", "pistol_empty", "viper", "viper_empty", "shotgun", "brawler"]
const RELOAD_STEPS := 61
const RELOAD_FPS := 30.0
## From here on the gun goes back to how it's normally held.
const RELOAD_LOWER := 0.86
## A gun without clips of its own that reloads with another's (the Arclight, a DMR since 0.43.1, with the Talon's): how far
## its magazine, bolt and hand guard sit from that gun's, and its bolt's handle from that one's.
const BORROWED := {"arclight": {"clip": "talon", "mag": Vector3(0, 0.025, 0.03), "bolt": Vector3(-0.034, -0.008, 0.04),
	"handle": Vector3(0.022, -0.006, 0.04), "fore": Vector3(0, -0.017, 0.05)}}
static var _reload_meshes := {}
static var _reload_moves: Animation


static func has_reload_clip(key: String) -> bool:
	return key in RELOAD_CLIPS or BORROWED.has(key)


static func _load_reloads() -> void:
	if _reload_moves != null:
		return
	var scene := (load(RELOADS) as PackedScene).instantiate()
	var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_reload_moves = player.get_animation(player.get_animation_list()[0])
	PixelModel.make_crisp(scene)
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		(mesh.mesh.surface_get_material(0) as BaseMaterial3D).vertex_color_use_as_albedo = true
		_reload_meshes[String(mesh.name)] = mesh.mesh
	scene.free()


## Where `node` ("Gun", "HandL", "Mag", "Bolt", "Extra") is `t` (0-1) through view model `key`'s reload: the gun in front
## of the camera, the others on the gun.
static func reload_place(node: String, key: String, t: float, empty: bool) -> Transform3D:
	_load_reloads()
	if BORROWED.has(key):
		var from := reload_place(node, BORROWED[key]["clip"], t, empty)
		return Transform3D(from.basis, from.origin + _borrowed_shift(node, BORROWED[key], t, empty))
	var clip := RELOAD_CLIPS.find(key + "_empty") if empty and RELOAD_CLIPS.has(key + "_empty") else RELOAD_CLIPS.find(key)
	var at := (clip * RELOAD_STEPS + clampf(t, 0.0, 1.0) * (RELOAD_STEPS - 1)) / RELOAD_FPS
	var place := Transform3D.IDENTITY
	for i in _reload_moves.get_track_count():
		if String(_reload_moves.track_get_path(i)).get_file() != node:
			continue
		if _reload_moves.track_get_type(i) == Animation.TYPE_POSITION_3D:
			place.origin = _reload_moves.position_track_interpolate(i, at)
		elif _reload_moves.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			place.basis = Basis(_reload_moves.rotation_track_interpolate(i, at))
	return place


## How far `node` is moved on a gun that borrows another's reload: the hand goes from the hand guard to the magazine, then
## (from empty) to the bolt's handle, and back.
static func _borrowed_shift(node: String, by: Dictionary, t: float, empty: bool) -> Vector3:
	match node:
		"Mag":
			return by["mag"]
		"Bolt":
			return by["bolt"]
		"HandL":
			var last: Vector3 = by["handle"] if empty else by["mag"]
			return _track([[0.0, by["fore"]], [0.12, by["mag"]], [0.66, by["mag"]], [0.76, last], [0.86, last], [0.97, by["fore"]]], t)
	return Vector3.ZERO


## A mesh of the reloads' model (a pistol's whole magazine, a shotgun shell) on `parent`, hidden.
static func _reload_mesh(name: String, parent: Node3D) -> Node3D:
	var had := parent.get_node_or_null(name) as Node3D
	if had != null:
		return had
	_load_reloads()
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = _reload_meshes[name]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visible = false
	parent.add_child(mesh)
	return mesh


## Plays the clip on `holder`'s left hand, magazine and bolt. The holder's "shells" meta (Gun sets it), for guns loaded
## a shell at a time: [another shell went in just before this one, another goes in after it]; between shells the hand
## goes straight back for the next.
static func _reload_clip(holder: Node3D, hands: Node3D, key: String, t: float, empty: bool) -> void:
	var gun := String(hands.get_meta("gun"))
	var style := String(RELOAD_STYLE[key])
	var place := reload_place("HandL", key, t, empty)
	var fist := "small_L" if style == "shells" else "grab_L"
	var reaching := t > 0.04 and t < 0.95
	if style == "shells":
		var chain: Array = holder.get_meta("shells", [false, false])
		var fore := Transform3D(Basis(Vector3.RIGHT, PI * 0.4), (holder.get_node("Art/Fore") as Node3D).position + Vector3(-0.02, -0.012, 0.0))
		if not chain[0]:
			place = fore.interpolate_with(place, smoothstep(0.0, 0.2, t))
		if not chain[1]:
			place = place.interpolate_with(fore, smoothstep(0.7, 0.96, t))
		reaching = (t > 0.04 or chain[0]) and (t < 0.95 or chain[1])
		var shell := _reload_mesh("Shell", holder)
		shell.transform = reload_place("Extra", key, t, empty)
		shell.visible = t > 0.08 and t < 0.6
	if reaching:
		(hands.get_node(gun + "_L") as Node3D).visible = false
		HandItem.place(hands, fist, place)
		hands.set_meta("left", fist)
	var bolt := holder.get_node_or_null("Art/Bolt") as Node3D
	var mag := holder.get_node_or_null("Art/Mag") as Node3D
	if mag == null:
		return
	var mag_at := reload_place("Mag", key, t, empty)
	mag.position = mag_at.origin
	mag.rotation = mag_at.basis.get_euler()
	if bolt != null:
		var slid := reload_place("Bolt", key, t, empty).origin - (bolt.get_meta("rest") as Vector3)
		bolt.position += slid
		var irons := holder.get_node_or_null("Art/Irons") as Node3D
		if style == "drop" and irons != null:   # (a pistol's sights are on its slide)
			irons.position += slid
	if style == "drop":
		var whole := _reload_mesh("PistolMag", mag)
		whole.visible = mag.position.distance_to(mag.get_meta("rest")) > 0.004


## The Lancer: the right hand turns the bolt up and draws it back, the left pushes rounds down into the open action, the
## right runs the bolt home and goes back to the grip.
static func _reload_bolt(left: Node3D, right: Node3D, bolt: Node3D, t: float) -> void:
	var lift := _trackf([[0.1, 0.0], [0.17, 1.1], [0.8, 1.1], [0.86, 0.0]], t)
	bolt.rotation.z = lift
	bolt.position.z += _trackf([[0.17, 0.0], [0.25, 0.075], [0.72, 0.075], [0.8, 0.0]], t)
	var knob := bolt.position + Vector3(0.058, -0.008, 0.0).rotated(Vector3.BACK, lift)
	var on_knob := knob + Vector3(0.015, -0.015, 0.035)
	right.position = (right.get_meta("rest") as Vector3).lerp(on_knob,
		_trackf([[0.02, 0.0], [0.1, 1.0], [0.86, 1.0], [0.96, 0.0]], t))
	var hand_rest: Vector3 = left.get_meta("rest")
	var pouch := hand_rest + Vector3(-0.06, -0.25, 0.22)
	var top := Vector3(-0.04, 0.035, 0.09)   # over the open action
	var push := Vector3(0.0, -0.025, 0.0)
	left.position = _track([[0.0, hand_rest], [0.2, hand_rest], [0.3, pouch], [0.36, pouch], [0.44, top],
		[0.48, top + push], [0.51, top], [0.54, top + push], [0.6, top + Vector3(0, 0.02, 0)], [0.72, hand_rest]], t)
	var rounds := left.get_node_or_null("Rounds") as Node3D
	if rounds == null:
		rounds = _rounds()
		left.add_child(rounds)
	rounds.visible = t > 0.33 and t < 0.56


## The Jolt: the left hand pushes the cylinder out to the left, tips the empties out, pushes new rounds in from behind and
## snaps it shut.
static func _reload_cylinder(left: Node3D, cylinder: Node3D, t: float) -> void:
	var hand_rest: Vector3 = left.get_meta("rest")
	var rest: Vector3 = cylinder.get_meta("rest")
	var open := _trackf([[0.08, 0.0], [0.17, 1.0], [0.72, 1.0], [0.8, 0.0]], t)
	cylinder.position = rest + Vector3(-0.056, -0.022, 0.0) * open
	cylinder.rotation.z = open * 1.2 + _trackf([[0.17, 0.0], [0.3, TAU / 3.0], [0.72, TAU / 3.0], [0.8, 0.0]], t)
	var side := rest + Vector3(-0.05, -0.03, 0.0)          # the hand on the cylinder's side
	var behind := rest + Vector3(-0.085, -0.045, 0.095)    # behind the open cylinder
	var pouch := rest + Vector3(-0.12, -0.3, 0.16)
	left.position = _track([[0.0, hand_rest], [0.08, side], [0.17, side + Vector3(-0.045, -0.02, 0)],
		[0.22, side + Vector3(-0.04, -0.02, 0.03)], [0.34, pouch], [0.4, pouch], [0.5, behind], [0.56, behind + Vector3(0, 0, -0.03)],
		[0.62, behind], [0.7, side + Vector3(-0.06, -0.02, 0)], [0.8, side], [1.0, hand_rest]], t)
	var rounds := left.get_node_or_null("Rounds") as Node3D
	if rounds == null:
		rounds = _rounds()
		rounds.scale = Vector3(1, 1, 0.45)
		left.add_child(rounds)
	rounds.visible = t > 0.37 and t < 0.57


## Two rifle rounds lying along the barrel, for the left hand to push into the Lancer.
static func _rounds() -> Node3D:
	var rounds := Node3D.new()
	rounds.name = "Rounds"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.69, 0.54, 0.23)
	for k in 2:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.005
		mesh.bottom_radius = 0.0065
		mesh.height = 0.08
		mesh.radial_segments = 6
		mesh.rings = 1
		mesh.material = mat
		var round_mesh := MeshInstance3D.new()
		round_mesh.mesh = mesh
		round_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		round_mesh.rotation = Vector3(PI / 2.0, 0.0, 0.0)
		round_mesh.position = Vector3(0.006 * (k * 2 - 1), -0.01 * k, 0.0)
		rounds.add_child(round_mesh)
	rounds.position = Vector3(0.02, -0.015, 0.0)
	rounds.visible = false
	return rounds


## `keys` ([[t, value], ...], in order) at `t`, easing in and out between them (a number).
static func _trackf(keys: Array, t: float) -> float:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]


## `keys` ([[t, place], ...], in order) at `t`, easing in and out between them.
static func _track(keys: Array, t: float) -> Vector3:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]


## 1 at `at`, falling to 0 `width` either side.
static func _bump(t: float, at: float, width: float) -> float:
	return maxf(0.0, 1.0 - absf(t - at) / width)
