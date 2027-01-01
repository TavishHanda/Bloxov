class_name MapSwitch
extends StaticBody3D
## A switch on a map (Riptide's sub bay power, 0.33.3, owner): USE throws it, once a raid. It opens the extracts
## that wait on it (ExtractZone.needs_power == switch_id) and sounds an alarm: a klaxon over the switch and the
## extract, and every AI in earshot comes to look (owner: "sub bay + alarm yes").
## Online the server throws it for everyone (0.33.8: NetRaid / RaidWorld); solo the raid does.

## Which extracts it powers.
@export var switch_id := "power"
@export var prompt_text := "Turn on the power"
## How far (m) the alarm's noise carries for the AI.
@export var alarm_radius := 70.0
## Klaxon blasts, ALARM_GAP s apart.
@export var alarm_blasts := 6
## How much quieter (dB) the klaxon is to a player near it (0.43.1, owner: Riptide's "like the noise of it for the actual
## user by 50%"). -10 is half as loud to the ear. All of it within ALARM_NEAR m of a klaxon, none past ALARM_FAR: across the
## map it is as loud as ever. The AI hear it as before.
@export var alarm_near_db := 0.0
## (0.38.7, owner: "maybe takes some time to open") seconds from throwing it until its extracts open: the lifeboat
## lowering (30 s), the pilot boat's engine warming up (20 s). 0 opens them at once. The alarm sounds the whole time.
@export var open_delay := 0.0

const ALARM_GAP := 2.4
const ALARM_DB := 4.0
const ALARM_RANGE := 120.0
## (far enough apart that it never gets louder as you walk away)
const ALARM_NEAR := 15.0
const ALARM_FAR := 70.0
## Its middle over the floor (m): the map generators put it there (tools/gen_riptide.py, gen_park.py `switches`).
const HEIGHT := 1.1

var used := false
## Seconds left until its extracts open (while open_delay runs).
var _wait_left := 0.0


func _ready() -> void:
	collision_layer = 8 | BoxMap.PROPS_LAYER   # interactables; solid to players, as furniture is
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.9, 0.7)
	shape.shape = box
	add_child(shape)
	_draw()


## The control box on its post (hitbox sweep, 2026-12-23: it was a plain yellow block hanging in the air). Its middle is
## HEIGHT over the floor; a lever on both sides, since it is reached from either.
func _draw() -> void:
	const STEEL := Color(0.33, 0.35, 0.37)
	const DARK := Color(0.16, 0.17, 0.18)
	const YELLOW := Color(0.75, 0.6, 0.15)
	const RED := Color(0.7, 0.16, 0.12)
	_part(Vector3(0.44, 0.05, 0.6), Vector3(0, 0.025 - HEIGHT, 0), STEEL)      # the foot
	_part(Vector3(0.16, HEIGHT - 0.4, 0.2), Vector3(0, (HEIGHT - 0.4) * 0.5 - HEIGHT, 0), STEEL)   # the post
	_part(Vector3(0.44, 0.84, 0.64), Vector3.ZERO, YELLOW)                     # the box
	_part(Vector3(0.5, 0.06, 0.7), Vector3(0, 0.42, 0), DARK)                  # its lid and bottom edge
	_part(Vector3(0.5, 0.06, 0.7), Vector3(0, -0.42, 0), DARK)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(0.02, 0.5, 0.4), Vector3(side * 0.225, 0.0, 0), DARK)    # the plate the lever turns on
		_part(Vector3(0.025, 0.3, 0.05), Vector3(side * 0.24, 0.06, 0), STEEL)
		_part(Vector3(0.03, 0.09, 0.14), Vector3(side * 0.237, 0.21, 0), RED)


func _part(size: Vector3, at: Vector3, colour: Color) -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.8
	mesh.material_override = mat
	mesh.position = at
	add_child(mesh)


func prompt() -> String:
	if _wait_left > 0.0:
		return "Wait... %d s" % ceili(_wait_left)
	if used and open_delay > 0.0:
		return "Ready"
	return "Power on" if used else prompt_text


func use(_from: Vector3) -> void:
	if used:
		return
	# Online (0.33.8): the server throws it, for everyone in the raid (and its scavs hear the alarm); it comes
	# back to us as power_on().
	if Network.main.in_online_raid():
		Network.main.use_switch(switch_id)
		return
	power_on()


## The switch goes over: the power comes on, what waited for it opens, the alarm sounds.
func power_on() -> void:
	if used:
		return
	used = true
	WorldSounds.at(self, WorldSounds.POWER_ON, global_position, 0.0, 40.0)
	var zones: Array[ExtractZone] = []
	var powered: Array[Vector3] = [global_position]
	for node in RaidScope.nodes(self, &"extracts"):
		var zone := node as ExtractZone
		if zone != null and zone.needs_power == switch_id:
			zones.append(zone)
			powered.append(zone.global_position)
	var blasts := alarm_blasts
	if open_delay > 0.0:
		blasts = maxi(blasts, ceili(open_delay / ALARM_GAP) + 1)   # it keeps blaring until the boat's ready
	_alarm(powered, blasts)
	if open_delay > 0.0:
		_wait_left = open_delay
		while _wait_left > 0.0:
			if not is_inside_tree():
				return
			await get_tree().process_frame
			if can_process():   # (a solo raid's menu pauses it: the boat waits too)
				_wait_left -= get_process_delta_time()
		_wait_left = 0.0
	for zone in zones:
		if is_instance_valid(zone):
			zone.set_open(true)


## Already thrown before we came back to this raid (SoloRaid): what it powers is open, with no alarm.
func restore() -> void:
	used = true
	for node in RaidScope.nodes(self, &"extracts"):
		var zone := node as ExtractZone
		if zone != null and zone.needs_power == switch_id:
			zone.set_open(true)


func _alarm(at: Array[Vector3], blasts: int) -> void:
	for blast in blasts:
		if not is_inside_tree():
			return
		var quieter := alarm_quieter(at)
		for pos in at:
			var klaxon := Effects.sound_at(get_tree().current_scene, WorldSounds.ALARM, pos, ALARM_DB + quieter, 0.06, 1.0, 4.0, ALARM_RANGE)
			if klaxon != null:
				klaxon.max_db += quieter   # (right beside it, this cap is what you hear)
			RaidScope.call_all(self, &"enemies", &"hear_noise", [pos, alarm_radius])
		await get_tree().create_timer(ALARM_GAP, false).timeout


## How much quieter (dB) this blast is for whoever is listening here, by how near they are to the nearest klaxon.
func alarm_quieter(at: Array[Vector3]) -> float:
	var ear := Hearing.listener(self)
	if ear == null or alarm_near_db == 0.0:
		return 0.0
	var near := INF
	for pos in at:
		near = minf(near, ear.global_position.distance_to(pos))
	return alarm_near_db * (1.0 - smoothstep(ALARM_NEAR, ALARM_FAR, near))
