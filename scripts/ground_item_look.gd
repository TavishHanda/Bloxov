class_name GroundItemLook
extends Node3D
## What a dropped item looks like (GroundItem): its own model, lying flat on whatever is under it. Looks only, every
## screen for itself, never on the server. Models: assets/models/loot/ground/<item id>.glb, made by
## art_source/scripts/make_ground_items.py; a gun is the raid's own gun model with its attachments on.

const MODELS := "res://assets/models/loot/ground/%s.glb"
const TEXTURES := "res://assets/textures/ground_items/%s.png"
## Items shown with another model the game has: [scene, turn in degrees, size].
const OTHER_MODELS := {"backpack_medium": ["res://assets/models/characters/scav_backpack.glb", Vector3(90, 0, 0), 1.0]}
## The smallest box the use key finds it by, and things smaller than this throw no shadow.
const MIN_BOX := Vector3(0.36, 0.26, 0.36)
const SHADOW_FROM := 0.3
const MAX_TILT := 0.7

## Colour name -> the one material every item with it shares.
static var _materials := {}

## Its size, lying at the origin (metres).
var bounds := AABB()


static func has_model(id: String) -> bool:
	return HeldGun.MODELS.has(id) or OTHER_MODELS.has(id) or ResourceLoader.exists(MODELS % id)


static func build(stack: ItemStack) -> GroundItemLook:
	var look := GroundItemLook.new()
	var model: Node3D
	if HeldGun.MODELS.has(stack.id):
		model = _gun(stack)
	elif OTHER_MODELS.has(stack.id):
		var other: Array = OTHER_MODELS[stack.id]
		model = (load(other[0]) as PackedScene).instantiate()
		PixelModel.make_crisp(model)
		model.rotation_degrees = other[1]
		model.scale = Vector3.ONE * float(other[2])
	elif not ResourceLoader.exists(MODELS % stack.id):
		# (0.41.68: dropped in the practice raid before the web build has downloaded the models: a plain box)
		var plain := MeshInstance3D.new()
		plain.mesh = BoxMesh.new()
		(plain.mesh as BoxMesh).size = Vector3(0.3, 0.2, 0.3)
		model = plain
	else:
		model = (load(MODELS % stack.id) as PackedScene).instantiate()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var made_of := mesh.mesh.surface_get_material(i)
				mesh.set_surface_override_material(i, material(made_of.resource_name if made_of != null else "speckle"))
	model.name = "Model"
	look.add_child(model)
	# On the ground, over its middle.
	var box := look._box()
	model.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	look.bounds = AABB(Vector3(-box.size.x / 2.0, 0, -box.size.z / 2.0), box.size)
	if maxf(box.size.x, box.size.z) < SHADOW_FROM:
		for mesh: GeometryInstance3D in look.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return look


## The colours are in the models' vertices; the picture is only their speckle (or the camouflage).
static func material(name: String) -> StandardMaterial3D:
	if not _materials.has(name):
		var path := TEXTURES % name
		var made := StandardMaterial3D.new()
		made.albedo_texture = load(path if ResourceLoader.exists(path) else TEXTURES % "speckle")
		made.vertex_color_use_as_albedo = true
		made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		made.roughness = 1.0
		_materials[name] = made
	return _materials[name]


## A gun on its side, with what's on it.
static func _gun(stack: ItemStack) -> Node3D:
	var gun := Node3D.new()
	var art := HeldGun.instance(stack.id)
	art.name = "Art"
	gun.add_child(art)
	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	HeldGun.dress(gun, stack.id, stack.attachments)
	gun.rotation_degrees = Vector3(0, 0, 90)
	return gun


## The box round everything showing, in this node's space.
func _box() -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var to_look := Transform3D.IDENTITY
		var node: Node = mesh
		var shown := true
		while node != self:
			if node is Node3D:
				to_look = (node as Node3D).transform * to_look
				shown = shown and (node as Node3D).visible
			node = node.get_parent()
		if not shown:
			continue
		var part := to_look * mesh.mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Lies it along the slope under it, and fits `shape` (what the use key finds) round it. Called once it's in the raid.
func settle(shape: CollisionShape3D) -> void:
	var box := BoxShape3D.new()
	box.size = (bounds.size + Vector3.ONE * 0.06).max(MIN_BOX)
	shape.shape = box
	shape.position.y = box.size.y / 2.0
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.4, global_position + Vector3.DOWN * 0.4,
		GroundItem.LAYER_WORLD | GroundItem.LAYER_PROPS)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y < MAX_TILT:
		return
	var up: Vector3 = ((get_parent() as Node3D).global_basis.inverse() * (hit.normal as Vector3)).normalized()
	if up.y < 0.9999:
		basis = Basis(Quaternion(Vector3.UP, up))
