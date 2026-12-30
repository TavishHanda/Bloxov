class_name Effects
extends RefCounted
## One-shot visual and sound effects: tracers, impact sparks, voxel bursts, damage numbers, sounds.

## Nodes the HUD draws a label for (damage numbers, teammate name tags): see WorldLabelsHUD.
const WORLD_LABELS := &"hud_world_labels"
const DAMAGE_NUMBER_LIFE := 0.75

static var _materials: Dictionary = {}


static func unshaded(color: Color) -> StandardMaterial3D:
	if _materials.has(color):
		return _materials[color]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[color] = mat
	return mat


## Draws a tracer and a puff of impact cubes once, too small to see, right in front of `camera` (0.17.8). A shader is
## built the first time something using it is drawn, and on the web that froze the game for a moment on the first
## shot of a raid (or the first hit, or a kill). This builds them at raid start instead.
static func warm_up(camera: Camera3D) -> void:
	var holder := Node3D.new()
	holder.name = "EffectsWarmUp"
	holder.process_mode = Node.PROCESS_MODE_ALWAYS   # (the raid opens paused, behind the menu)
	holder.scale = Vector3.ONE * 0.001
	camera.add_child(holder)
	holder.position = Vector3(0.0, 0.0, -0.5)
	var mesh := BoxMesh.new()
	mesh.material = unshaded(Color(1.0, 0.92, 0.55))
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(box)
	var particles := _cube_particles(Color(0.85, 0.8, 0.6), 0.06, 1)
	particles.local_coords = true
	particles.lifetime = 1.0
	holder.add_child(particles)
	particles.restart()
	if DisplayServer.get_name() != "headless":
		for look: String in LootContainer.KIT_BAGS.values():
			holder.add_child(KitBag.build(look))
		holder.add_child(GroundItemLook.build(ItemStack.new("medkit")))   # (every dropped item shares its material)
	_free_after(holder, 0.5)


static func tracer(world: Node, from: Vector3, to: Vector3) -> void:
	if world == null:
		return  # the game server has no scene to show it in
	Reacts.shot(world, from, to)   # (0.22.0: lamps and cans nearby jump; looks only)
	var dist := from.distance_to(to)
	if dist < 0.2:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.025, 0.025, dist)
	mesh.material = unshaded(Color(1.0, 0.92, 0.55))
	var tracer_mesh := MeshInstance3D.new()
	tracer_mesh.mesh = mesh
	tracer_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(tracer_mesh)
	tracer_mesh.global_position = (from + to) * 0.5
	var dir := (to - from).normalized()
	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	tracer_mesh.look_at(to, up)
	_free_after(tracer_mesh, 0.04)


static func impact(world: Node, pos: Vector3, normal: Vector3, color: Color, amount := 8) -> void:
	if world == null:
		return  # the game server has no scene to show it in
	var particles := _cube_particles(color, 0.06, amount)
	particles.lifetime = 0.45
	particles.direction = normal
	particles.spread = 50.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 5.0
	_emit(world, particles, pos, 1.0)


## A splash of water drops off the surface at `pos` (sound polish): `big` for jumping in, small for a bullet or a
## stroke. Looks only: the server has no scene for it.
static func water_splash(world: Node, pos: Vector3, big := false) -> void:
	if world == null:
		return  # the game server has no scene to show it in
	var particles := _cube_particles(Color(0.78, 0.88, 0.95), 0.08 if big else 0.05, 18 if big else 7)
	particles.lifetime = 0.7 if big else 0.45
	particles.direction = Vector3.UP
	particles.spread = 35.0 if big else 25.0
	particles.initial_velocity_min = 2.0 if big else 1.5
	particles.initial_velocity_max = 4.5 if big else 3.0
	particles.gravity = Vector3(0, -12.0, 0)
	if big:
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		particles.emission_ring_axis = Vector3.UP
		particles.emission_ring_radius = 0.45
		particles.emission_ring_inner_radius = 0.2
		particles.emission_ring_height = 0.0
	particles.scale_amount_min = 0.6
	_emit(world, particles, pos, 1.2)


## Explodes something into voxel chunks (enemy deaths).
static func burst(world: Node, pos: Vector3, color: Color) -> void:
	if world == null:
		return  # the game server has no scene to show it in
	var particles := _cube_particles(color, 0.16, 30)
	particles.lifetime = 1.2
	particles.direction = Vector3.UP
	particles.spread = 75.0
	particles.initial_velocity_min = 3.0
	particles.initial_velocity_max = 7.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(0.3, 0.7, 0.3)
	particles.angular_velocity_min = -360.0
	particles.angular_velocity_max = 360.0
	_emit(world, particles, pos, 1.5)


## A little dust, low over the ground (a body swapped for its gear, 0.40.94).
static func puff(world: Node, pos: Vector3) -> void:
	if world == null:
		return
	var particles := _cube_particles(Color(0.62, 0.58, 0.5), 0.09, 14)
	particles.lifetime = 0.6
	particles.direction = Vector3.UP
	particles.spread = 85.0
	particles.initial_velocity_min = 0.6
	particles.initial_velocity_max = 1.8
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(0.6, 0.05, 0.4)
	_emit(world, particles, pos, 0.9)


## A floating damage number (owner toggle). Just a marker in the world: the HUD draws it, crisp in the pixel font
## (WorldLabelsHUD, 0.8.16; it used to be a Label3D, which blurred). It lives for WORLD_LABEL_LIFE seconds.
static func damage_number(world: Node, pos: Vector3, amount: int, critical: bool) -> void:
	if world == null:
		return  # the game server has no scene to show it in
	var marker := Node3D.new()
	marker.name = "DamageNumber"
	marker.set_meta("label_kind", "damage")
	marker.set_meta("label_text", str(amount))   # (a headshot is told by its colour; no "!", 0.15.18 owner)
	marker.set_meta("label_critical", critical)
	marker.set_meta("label_born", Time.get_ticks_msec() / 1000.0)
	marker.add_to_group(WORLD_LABELS)
	world.add_child(marker)
	marker.global_position = pos + Vector3(randf_range(-0.25, 0.25), 0.2, randf_range(-0.25, 0.25))
	marker.get_tree().create_timer(DAMAGE_NUMBER_LIFE).timeout.connect(marker.queue_free)


## Sounds in the world playing now (sound_at), and how many before far ones are left out (0.20.7).
static var _playing := 0
const MAX_SOUNDS := 40
## How strongly a world sound pans to the side it's on (0.20.19, owner: easy to hear you're shot, not from where).
## Godot's default (1, times the project's 0.5) only pans halfway; 2 pans fully, so a shot on your left is in your
## left ear.
const PANNING := 2.0
const CROWDED_SKIP_BEYOND := 25.0


## `rng` (0.31.14): sounds added later roll their pitch on their own dice, so they don't shift the game's (the smoke
## test seeds it, and outfits and AI rolls come from it).
static func sound(world: Node, stream: AudioStream, volume_db := 0.0, pitch_jitter := 0.08, pitch := 1.0, rng: RandomNumberGenerator = null) -> void:
	if world == null:
		return  # the game server has no scene to show it in
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = volume_db
	audio.bus = Hearing.world_bus()
	audio.pitch_scale = pitch * (1.0 + (rng.randf_range(-pitch_jitter, pitch_jitter) if rng else randf_range(-pitch_jitter, pitch_jitter)))
	world.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


static func sound_at(world: Node, stream: AudioStream, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.08, pitch := 1.0, unit_size := 6.0, max_distance := 0.0, bus := &"", muffle := true, delay := 0.0, rng: RandomNumberGenerator = null) -> AudioStreamPlayer3D:
	if world == null:
		return null  # the game server has no scene to show it in
	var camera := Hearing.listener(world)
	# Too much at once (0.20.7, for the web and phones): past MAX_SOUNDS playing, far-off sounds are skipped.
	if _playing >= MAX_SOUNDS and camera and camera.global_position.distance_to(pos) > CROWDED_SKIP_BEYOND:
		return null
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = volume_db
	audio.unit_size = unit_size
	audio.max_distance = max_distance   # (0 = heard from anywhere, fading with distance: gunshots)
	audio.panning_strength = PANNING
	audio.pitch_scale = pitch + (rng.randf_range(-pitch_jitter, pitch_jitter) if rng else randf_range(-pitch_jitter, pitch_jitter))
	audio.bus = Hearing.bus(bus) if bus != &"" else Hearing.world_bus()
	# Behind a wall (Sound update 0.20.1): muffled and a bit quieter, so you can tell it's not in plain sight. Gunshots
	# pass `muffle = false` since 0.30.1: their variant file already carries the muffle (desktop and web match).
	if muffle and camera and (max_distance <= 0.0 or camera.global_position.distance_to(pos) < max_distance) and Hearing.blocked(camera, pos):
		audio.attenuation_filter_cutoff_hz = Hearing.MUFFLED_CUTOFF
		audio.attenuation_filter_db = -40.0
		audio.volume_db += Hearing.MUFFLED_DB
	world.add_child(audio)
	audio.global_position = pos
	audio.finished.connect(audio.queue_free)
	_playing += 1
	audio.tree_exiting.connect(func() -> void: _playing -= 1)
	if delay > 0.0:
		# A shot through an opening (0.30.1) starts a frame later, as if it came round the doorway.
		world.get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(audio):
				audio.play())
	else:
		audio.play()
	return audio


## A gunshot at `pos` (0.30.1): its distance, room, floor and wall colour are baked into `stream`, so the runtime muffle
## stays off (the web build cannot run bus filters, and desktop and web should sound the same).
## A far one (0.43.0) also comes from further round to its side, so left and right are plain, and without the engine's
## own dulling with distance: only the desktop build did that, and it took off the crack that says "gun" and "there".
static func shot_at(world: Node, stream: AudioStream, pos: Vector3, volume_db: float, pitch: float, unit_size: float, delay := 0.0) -> void:
	var camera := Hearing.listener(world)
	var far := camera.global_position.distance_to(pos) if camera else 0.0
	if far <= GunSounds.BAND_FAR:
		sound_at(world, stream, pos, volume_db, 0.06, pitch, unit_size, 0.0, &"", Hearing.RUNTIME_MUFFLE, delay)
		return
	var audio := sound_at(world, stream, Hearing.widened(camera, pos), volume_db + GunSounds.far_db(far), 0.04,
		lerpf(1.0, pitch, GunSounds.FAR_PITCH), unit_size, 0.0, &"", Hearing.RUNTIME_MUFFLE, delay)
	if audio != null:
		audio.attenuation_filter_db = 0.0


static func _cube_particles(color: Color, size: float, amount: int) -> CPUParticles3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	mesh.material = unshaded(color)
	var particles := CPUParticles3D.new()
	particles.mesh = mesh
	particles.amount = amount
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.local_coords = false
	# Not emitting until it's been moved into place (see _emit).
	particles.emitting = false
	return particles


## World-space particles spawn wherever the node is when emission starts, so place it first, then start it.
## (Starting before the move made every impact appear at the middle of the map.)
static func _emit(world: Node, particles: CPUParticles3D, pos: Vector3, free_after: float) -> void:
	world.add_child(particles)
	particles.global_position = pos
	particles.restart()
	_free_after(particles, free_after)


static func _free_after(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds).timeout.connect(node.queue_free)
