class_name WornGear
## The armor, helmet and backpack a character has on, shown on its model (0.40.69, owner 2026-12-22: "it's kind of important
## that we make it visible what equipment each person online" has: "what backpack, what armor, what gun they're holding,
## all that stuff needs to match"). Every piece is in one model, assets/models/characters/gear.glb
## (art_source/scripts/make_character.py, build_gear), on the same joints as the characters.
## Used for other players (RemotePlayer), AI PMCs (PmcAI) and your own character in the inventory. Looks only: never on
## the server, and the hitboxes don't change (BodyPose.measure counts only the character's own parts).

const MODEL := "res://assets/models/characters/gear.glb"
## Worn pieces are named this and a number: no "__", so they're never taken for an outfit's parts.
const PREFIX := "Worn"
## How far a pack moves back to sit on what's under it (m): each armor's back plate.
const BACK := {"armor_light": 0.04, "armor_heavy": 0.06, "armor_assault": 0.06}
## Half the head's width that fits in the helmets as they're made; a wider head (NINE's STARFALL) gets a wider helmet.
const HEAD_FITS := 0.232
## The armors with plates on the shoulders: an outfit's own shoulder pieces come off under them.
const PLATED := ["armor_heavy", "armor_assault"]

## Tests: dress models headless too.
static var dress_headless := false
## item id -> [[joint, mesh, place on the joint], ...].
static var _pieces := {}


## The pieces of gear.glb by item id (read once).
static func pieces() -> Dictionary:
	if not _pieces.is_empty():
		return _pieces
	var root := (load(MODEL) as PackedScene).instantiate()
	PixelModel.make_crisp(root)
	for node: MeshInstance3D in root.find_children("Gear__*", "MeshInstance3D", true, false):
		var id := String(node.name).split("__")[1]
		(_pieces.get_or_add(id, []) as Array).append([String(node.get_parent().name), node.mesh, node.transform])
	root.free()
	return _pieces


## Whether `id` shows on a body.
static func shows(id: String) -> bool:
	return pieces().has(id)


## Puts exactly this gear (item ids, "" = none) on `model`, in place of what it had on. The outfit's hat comes off
## under a helmet and its vest under an armor, and KORR's own frame pack always does: a pack on someone's back is one
## they really have.
## `dyed` colours all of it (Bloxov's black kit).
static func wear(model: PixelModel, armor: String, helmet: String, pack: String, dyed := Color.WHITE) -> void:
	if model == null or (DisplayServer.get_name() == "headless" and not dress_headless):
		return
	var worn := "%s|%s|%s" % [armor, helmet, pack]
	if model.get_meta(&"worn", "") == worn:
		return
	model.set_meta(&"worn", worn)
	var was_merged := model.is_merged()
	model.unmerge_parts()
	for old: Node in model.find_children(PREFIX + "*", "MeshInstance3D", true, false):
		old.get_parent().remove_child(old)
		old.free()
	var slots := model.outfit_slots()
	for slot: String in slots:
		for node: Node3D in (slots[slot] as Dictionary).get(model.outfit.get(slot, ""), []):
			node.visible = not _covered(slot, String(node.get_parent().name), armor, helmet)
	var count := 0
	for id: String in [armor, helmet, pack]:
		for piece: Array in pieces().get(id, []):
			var joint := model.find_child(piece[0], true, false) as Node3D
			if joint == null:
				continue
			var part := MeshInstance3D.new()
			part.name = "%s%d" % [PREFIX, count]
			count += 1
			part.mesh = piece[1] if dyed == Color.WHITE else _dye(piece[1], dyed)
			part.transform = piece[2]
			if id == helmet:
				part.scale = _helmet_scale(model)
			elif id == pack:
				part.position.z += float(BACK.get(armor, 0.0))
			joint.add_child(part)
	if was_merged:
		model.merge_parts()


static var _dyed := {}

static func _dye(mesh: Mesh, colour: Color) -> Mesh:
	var key := [mesh, colour]
	if not _dyed.has(key):
		var copy := mesh.duplicate() as Mesh
		for i in copy.get_surface_count():
			var material := copy.surface_get_material(i).duplicate() as BaseMaterial3D
			material.albedo_color = colour
			copy.surface_set_material(i, material)
		_dyed[key] = copy
	return _dyed[key]


## Whether the outfit's part in `slot` on `joint` comes off for this gear.
static func _covered(slot: String, joint: String, armor: String, helmet: String) -> bool:
	match slot:
		"Pack":
			return true
		"Hat":
			return helmet != ""
		"Eyes", "Mask":
			return helmet == "helmet_assault"   # (its face plate is in their place)
		"Vest":
			return armor != "" and (joint == "Spine" or (armor in PLATED and joint in ["ArmL", "ArmR", "Hips"]))
	return false


static func _helmet_scale(model: PixelModel) -> Vector3:
	var widest := HEAD_FITS
	for node: Node in model.find_children("Head__*", "MeshInstance3D", true, false):
		var head := node as MeshInstance3D
		if head.visible and head.mesh != null:
			widest = maxf(widest, head.mesh.get_aabb().end.x)
	var wide := widest / HEAD_FITS
	return Vector3(wide, 1.0, 1.0)
