class_name CharacterPreview
extends TextureRect
## The character, big and lit like a showroom, drawn by its own little camera in its own world (so it never shows up
## in a raid). Used by the CHARACTERS screen and (0.40.52, owner: "look similar") the inventory's equipment column.
## (0.40.33, owner: the model "seems like a placeholder") a warm key light with shadows, a cool rim light from behind
## to pick the outline out of the dark, a soft spot on the floor, smoothed edges, and the character breathes.
## (0.40.36, owner: the arms were "the wrong way", they faced sideways, and "people want to see one spot") they face
## the front, arms hanging as in a raid, and stay put; drag to turn them all the way round, and they stay where left.
## A picture of the little world rather than a SubViewportContainer, whose size would follow the world's and push
## the column wider.

const DRAG_TURN := 0.012       # radians per pixel dragged
## (Browser start) Frames it draws while nobody sees it, after something new stands there: that starts building its
## shaders, so it's ready when you open the screen. After that it only draws while it's on screen. It used to draw every
## frame, always (Godot counts the game's window as the "parent", not the hidden menu): four of them behind the hideout.
const HIDDEN_FRAMES := 3

var view: SubViewport
var camera: Camera3D
var turn := 0.0
## The character standing there, or null.
var model: Node3D
var _stance: BodyPose
var _time := 0.0
var _distance := 5.6
var _hidden_left := HIDDEN_FRAMES


## `distance`: how far the camera stands (nearer fills more of a small picture).
func _init(distance := 5.6) -> void:
	_distance = distance
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Drag to turn"
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = Vector2i(300, 400)
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(view)
	texture = view.get_texture()
	visibility_changed.connect(_draw_if_seen)
	resized.connect(func() -> void: view.size = Vector2i(maxi(int(size.x), 8), maxi(int(size.y), 8)))
	_build_scene()


## Stands this character there, in this skin.
func show_character(id: String, skin: String) -> void:
	if model != null and model.get_meta("who", "") == id + "/" + skin:
		return
	if model != null:
		view.remove_child(model)
		model.queue_free()
	model = PlayableModels.make(id, skin)
	model.name = "Character"
	model.set_meta("who", id + "/" + skin)
	model.rotation.y = PI + turn
	view.add_child(model)
	for m: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_stance = BodyPose.new(model)   # standing at ease, no gun (0.23 jointed model)
	_stance.armed = false
	_stance.update(0.0)
	_relax()
	draw_hidden()


func _build_scene() -> void:
	camera = Camera3D.new()
	camera.fov = 30.0
	var eye := Vector3(0, 1.15, _distance)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.93, 0) - eye), eye)
	view.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-50), 0)
	key.light_color = Color(1.0, 0.94, 0.84)
	key.light_energy = 0.95
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 8.0
	view.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-15), deg_to_rad(135), 0)
	rim.light_color = Color(0.62, 0.74, 1.0)
	rim.light_energy = 1.6
	view.add_child(rim)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.55, 0.57, 0.66)
	environment.environment.ambient_light_energy = 0.6
	view.add_child(environment)
	# The floor: a round dark spot that fades out, and a plain floor that only takes the shadow.
	var spot := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2)
	quad.orientation = PlaneMesh.FACE_Y
	spot.mesh = quad
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.75))
	g.set_color(1, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var spot_look := StandardMaterial3D.new()
	spot_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spot_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spot_look.albedo_texture = tex
	spot.material_override = spot_look
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.position.y = 0.005
	view.add_child(spot)
	var floor := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(6, 6)
	plane.orientation = PlaneMesh.FACE_Y
	floor.mesh = plane
	var floor_look := StandardMaterial3D.new()
	floor_look.shadow_to_opacity = true   # see-through, except where the character's shadow falls
	floor_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_look.albedo_color = Color(0, 0, 0, 1)
	floor.material_override = floor_look
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(floor)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		turn = wrapf(turn + (event as InputEventMouseMotion).relative.x * DRAG_TURN, -PI, PI)
	elif event is InputEventScreenDrag:
		turn = wrapf(turn + (event as InputEventScreenDrag).relative.x * DRAG_TURN, -PI, PI)


## Something new stands there: draw it a few frames even if it's hidden.
func draw_hidden() -> void:
	_hidden_left = HIDDEN_FRAMES
	_draw_if_seen()


func _draw_if_seen() -> void:
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE if is_visible_in_tree() or _hidden_left > 0 \
		else SubViewport.UPDATE_DISABLED


## Called every frame.
func _count_hidden() -> void:
	if _hidden_left > 0:
		_hidden_left -= 1
		if _hidden_left == 0:
			_draw_if_seen()


func _process(delta: float) -> void:
	_count_hidden()
	if model == null or not is_visible_in_tree():
		return
	_time += delta
	model.rotation.y = PI + turn
	_stance.update(delta)
	_relax()


## Breathing on top of the plain stand (the arms stay as BodyPose hangs them).
func _relax() -> void:
	var breath := sin(_time * 1.7)
	var nudge := {"Spine": Vector3(1.5 * breath, 0, 0), "Neck": Vector3(-1.5 * breath, 0, 0)}
	for joint: String in nudge:
		var node := model.find_child(joint, true, false) as Node3D
		if node != null:
			node.rotation += (nudge[joint] as Vector3) * (PI / 180.0)
