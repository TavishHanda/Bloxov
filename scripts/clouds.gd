extends Node3D
## Blocky clouds high over the map (World art 0.17): flat slabs of big cubes, like the world is built from, drifting
## slowly with the wind. One MultiMesh (one draw call). Lit by the sun, so their undersides are shaded.
## Looks only: the server and headless runs skip it.

## How high the cloud layer sits, how big a cloud cube is, and how far out the clouds go from the map's middle.
@export var height := 120.0
@export var cube := 10.0
@export var reach := 1200.0
@export var count := 70
## Wind (meters a second along x).
@export var drift := 0.6
@export var seed_value := 7
## Set by the raid's look (`Look.cloud_color`).
@export var color := Color(0.97, 0.98, 1.0)

## Off: a raid's thick haze doesn't cover them (they're far past where it's thickest).
@export var in_fog := true

var _mesh_instance: MeshInstance3D


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var clouds := []   # [middle, {block on the cloud's own grid: true}]
	for c in count:
		var centre := Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
		# A blob of cells: a few overlapping ellipses on the cube grid, a second layer over the thick middle.
		var blobs := rng.randi_range(2, 4)
		var taken := {}
		for b in blobs:
			var off := Vector2(rng.randf_range(-3, 3), rng.randf_range(-2, 2))
			var rx := rng.randf_range(2.0, 5.0)
			var rz := rng.randf_range(1.5, 3.5)
			for i in range(-6, 7):
				for j in range(-5, 6):
					var d := Vector2((i - off.x) / rx, (j - off.y) / rz).length()
					if d < 1.0 and not taken.has(Vector2i(i, j)):
						taken[Vector2i(i, j)] = d
		var blocks := {}
		for key: Vector2i in taken:
			blocks[Vector3i(key.x, 0, key.y)] = true
			if taken[key] < 0.45:
				blocks[Vector3i(key.x, 1, key.y)] = true
		clouds.append([Vector3(centre.x, height, centre.y), blocks])
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.disable_receive_shadows = true
	material.disable_fog = not in_fog
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _shell(clouds)
	_mesh_instance.material_override = material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)


func _process(delta: float) -> void:
	position.x += drift * delta


## The clouds' blocks as one mesh, without the faces nobody can see (between two blocks, and the tops: they're far overhead),
## each row of faces side by side as one.
func _shell(clouds: Array) -> ArrayMesh:
	var step := Vector3(cube, cube * 0.6, cube)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for cloud: Array in clouds:
		var middle: Vector3 = cloud[0]
		var taken: Dictionary = cloud[1]
		for face: Vector3i in [Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			var along := Vector3i(0, 0, 1) if face.x != 0 else Vector3i(1, 0, 0)
			var shows := func(at: Vector3i) -> bool: return taken.has(at) and not taken.has(at + face)
			for at: Vector3i in taken:
				if not shows.call(at) or shows.call(at - along):
					continue
				var last := at
				while shows.call(last + along):
					last += along
				var normal := Vector3(face)
				var from := middle + Vector3(at) * step
				var to := middle + Vector3(last) * step
				var u := Vector3(along)
				var v := normal.cross(u)
				var first := verts.size()
				for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					verts.append((from if corner.x < 0.0 else to) + (normal + u * corner.x + v * corner.y) * step * 0.5)
					normals.append(normal)
				index.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
