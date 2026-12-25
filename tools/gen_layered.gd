extends SceneTree
## Joins the many-material meshes of the raid's small models into one surface each (scripts/layered.gd says why):
##   assets/textures/model_layers.res   their little textures, one layer each (64 x 64; smaller ones are blown up, which
##                                      looks the same with nearest filtering)
##   assets/textures/model_decals.res   the loot decals' sheet (too big for a layer)
##   assets/materials/model_layers.tres, model_layers_two_sided.tres   what the joined meshes are drawn with
##   assets/models/layered.res          the joined meshes, and the model files' hashes (the smoke test checks they're fresh)
## Re-run after changing or adding a loot, gun, door or backpack model (with a real renderer: headless saves no textures):
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_layered.gd
## Left as they are: see-through and glowing surfaces, and anything with only one surface.

const FOLDERS := ["res://assets/models/loot/", "res://assets/models/guns/", "res://assets/models/guns/skins/"]
const MORE := ["res://assets/models/props/door_metal.glb", "res://assets/models/props/door_office.glb",
	"res://assets/models/props/door_plank.glb", "res://assets/models/props/door_school.glb",
	"res://assets/models/props/door_school_oak.glb", "res://assets/models/props/door_wood.glb",
	"res://assets/models/characters/scav_backpack.glb"]
const SIZE := 64
const DECALS := 255

var layers: Array[Image] = []
var numbers := {}   # a texture's pixels' hash -> its layer
var decals: Texture2D


func _initialize() -> void:
	var material := _material("model_layers")
	var two_sided := _material("model_layers_two_sided")
	_layer_of(null)   # (layer 0: plain white, for materials that are only a colour)
	var meshes := {}
	var hashes := {}
	var before := 0
	var after := 0
	for path: String in files():
		var scene: Node = (load(path) as PackedScene).instantiate()
		for node in [scene] + scene.find_children("*", "MeshInstance3D", true, false):
			var piece := node as MeshInstance3D
			if piece == null or piece.mesh.get_surface_count() < 2:
				continue
			var joined := _join(piece.mesh, material, two_sided)
			if joined.get_surface_count() < piece.mesh.get_surface_count():
				meshes[Layered.key(piece)] = joined
				hashes[path] = FileAccess.get_md5(path)
				before += piece.mesh.get_surface_count()
				after += joined.get_surface_count()
		scene.free()
	var array := Texture2DArray.new()
	array.create_from_images(layers)
	ResourceSaver.save(array, "res://assets/textures/model_layers.res", ResourceSaver.FLAG_COMPRESS)
	array.take_over_path("res://assets/textures/model_layers.res")
	ResourceSaver.save(decals, "res://assets/textures/model_decals.res", ResourceSaver.FLAG_COMPRESS)
	decals.take_over_path("res://assets/textures/model_decals.res")
	for m: ShaderMaterial in [material, two_sided]:
		m.set_shader_parameter(&"layers", array)
		m.set_shader_parameter(&"decals", decals)
		ResourceSaver.save(m, m.get_meta(&"path"))
		m.take_over_path(m.get_meta(&"path"))
	var out := Resource.new()
	out.set_meta(&"meshes", meshes)
	out.set_meta(&"hashes", hashes)
	ResourceSaver.save(out, Layered.MESHES, ResourceSaver.FLAG_COMPRESS)
	print("gen_layered: %d meshes, %d surfaces -> %d, %d layers" % [meshes.size(), before, after, layers.size()])
	quit()


static func files() -> Array:
	var out := MORE.duplicate()
	for folder: String in FOLDERS:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".glb"):
				out.append(folder + file)
	return out


func _material(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = name
	m.shader = load("res://assets/shaders/%s.gdshader" % name)
	m.set_meta(&"path", "res://assets/materials/%s.tres" % name)
	return m


## The layer `texture` is on (added if new), DECALS for the loot decals' sheet, -1 if it can't be one.
func _layer_of(texture: Texture2D) -> int:
	var image: Image
	if texture == null:
		image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		image.fill(Color.WHITE)
	else:
		image = texture.get_image().duplicate()   # (headless hands out the texture's own)
		if image.is_compressed():
			return -1
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGB8)
	var id := hash([image.get_size(), image.get_data()])
	if numbers.has(id):
		return numbers[id]
	if image.get_size() == Vector2i(256, 256) and decals == null:
		numbers[id] = DECALS
		decals = ImageTexture.create_from_image(_with_mipmaps(image))
		return DECALS
	if image.get_width() > SIZE or image.get_width() != image.get_height() or SIZE % image.get_width() != 0:
		return -1
	image.resize(SIZE, SIZE, Image.INTERPOLATE_NEAREST)
	numbers[id] = layers.size()
	layers.append(_with_mipmaps(image))
	return numbers[id]


func _with_mipmaps(image: Image) -> Image:
	image.generate_mipmaps()
	return image


## `mesh` with every plain matte surface in one (two if some are two-sided and some aren't), the others after them.
func _join(mesh: Mesh, material: ShaderMaterial, two_sided: ShaderMaterial) -> ArrayMesh:
	var joined := {}   # material -> [vertices, normals, uvs, colours, index]
	var rest: Array[int] = []
	for i in mesh.get_surface_count():
		var look := mesh.surface_get_material(i) as BaseMaterial3D
		var layer := -1
		if look != null and look.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not look.emission_enabled \
				and look.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and not look.vertex_color_use_as_albedo \
				and look.cull_mode != BaseMaterial3D.CULL_FRONT and look.uv1_scale == Vector3.ONE and look.uv1_offset == Vector3.ZERO \
				and maxf(look.albedo_color.r, maxf(look.albedo_color.g, look.albedo_color.b)) <= 1.0:
			layer = _layer_of(look.albedo_texture)
		if layer < 0:
			rest.append(i)
			continue
		var into: Array = joined.get_or_add(two_sided if look.cull_mode == BaseMaterial3D.CULL_DISABLED else material,
			[PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()])
		var arrays := mesh.surface_get_arrays(i)
		var base: int = into[0].size()
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		into[0].append_array(arrays[Mesh.ARRAY_VERTEX])
		into[1].append_array(arrays[Mesh.ARRAY_NORMAL])
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			into[2].append_array(arrays[Mesh.ARRAY_TEX_UV])
		else:
			into[2].resize(base + count)
		var tint := Color(look.albedo_color, layer / 255.0)
		for v in count:
			into[3].append(tint)
		for v: int in arrays[Mesh.ARRAY_INDEX]:
			into[4].append(base + v)
	var out := ArrayMesh.new()
	for m: Material in joined:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = joined[m][0]
		arrays[Mesh.ARRAY_NORMAL] = joined[m][1]
		arrays[Mesh.ARRAY_TEX_UV] = joined[m][2]
		arrays[Mesh.ARRAY_COLOR] = joined[m][3]
		arrays[Mesh.ARRAY_INDEX] = joined[m][4]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, m)
	for i in rest:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
	return out
