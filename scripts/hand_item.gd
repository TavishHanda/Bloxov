class_name HandItem
extends Node3D
## First-person animations for grenades, meds and drinks (0.40.15, replacing 0.14.17's placeholder boxes): your own
## gloved hands (assets/models/hands/hands.glb, make_hands.py) bring the thing up while the gun is lowered out of the way.
## A grenade: the left hand pulls the pin, then you hold it until the wind-up and throw. A drink goes up to your mouth;
## pills are tipped into the left palm; a bandage is wrapped round the left forearm; a medkit or trauma kit sits on the
## left palm while the right hand takes things out of it and presses them on (out of view, at the leg).
## Lives under the player's camera; looks only (nothing here is synced or run on the server).
## `show_item(id, time)` raises it, `wind_up()` and `throw()` for grenades, `put_away()` drops it.
## The knife (knife.gd) uses the same hands through `load_hands` and `place`.

## Where the elbows are, in the camera's frame: the forearms point at them.
const ELBOW_R := Vector3(0.24, -0.5, 0.1)
const ELBOW_L := Vector3(-0.24, -0.5, 0.1)
## Holding something ready, low on the right.
const HOLD := Vector3(0.14, -0.13, -0.34)
const HOLD_TURN := Vector3(0.4, 0.05, -0.1)
## Each item's model in hands.glb and how it's held: "grab" a fist round it, "small" a thin fist, "palm" lying on the
## open left palm.
const ITEMS := {"grenade": "item_grenade", "energy_drink": "item_can", "painkillers": "item_pills", "bandage": "item_bandage",
	"medkit": "item_medkit", "trauma_kit": "item_trauma_kit"}
const THROW_TIME := 0.32
## How far above the left forearm the right hand winds the bandage on.
const WIND_HEIGHT := 0.165
## ...with its elbow out to the right, so that arm comes in from the side and never lies across the left one.
const WIND_ELBOW := Vector3(0.52, -0.26, -0.2)
## Fists hold tall things low down, so more of them shows above the hand.
const RAISED := {"item_can": 0.04, "item_grenade": 0.02, "item_pills": 0.015}

enum Pose { HIDDEN, HELD, WIND_UP, THROWN }

var pose := Pose.HIDDEN
var item_id := ""
## What it's doing: "grenade" (pulling the pin, then holding), "drink", "pills", "bandage", "kit", and how long that
## takes (s) and how far in it is.
var _anim := ""
var _length := 1.0
var _time := 0.0
## How far up (1) or out of view below (0) the hands are.
var _up := 0.0
var _hands: Node3D
var _wrap: MeshInstance3D
var _pills: Node3D


func _ready() -> void:
	visible = false
	_hands = load_hands(["grab_R", "grab_L", "small_L", "small_R", "palm_L", "ArmR", "ArmL", "item_grenade", "item_pin",
		"item_can", "item_pills", "item_bandage", "item_syringe", "item_gauze"])
	if _hands == null:
		return
	add_child(_hands)
	_load_kit()
	# The bandage going round the left forearm, longer as you wrap it, and the pills tipped into the palm.
	var gauze := (_hands.get_node("item_bandage") as MeshInstance3D).mesh.surface_get_material(0)
	_wrap = MeshInstance3D.new()
	var band := BoxMesh.new()
	band.size = Vector3(0.088, 0.086, 1.0)
	band.material = gauze
	_wrap.mesh = band
	_hands.get_node("ArmL").add_child(_wrap)
	_pills = Node3D.new()
	_hands.add_child(_pills)
	for i in 3:
		var pill := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.014, 0.008, 0.01)
		box.material = gauze
		pill.mesh = box
		pill.position = Vector3(-0.012 + i * 0.012, 0.004, -0.006 + (i % 2) * 0.012)
		pill.rotation.y = i * 0.7
		_pills.add_child(pill)


## Your hands and the things they hold, from hands.glb: only the parts named in `keep`, dressed in your character's
## gloves and sleeves, all hidden until placed. Null if the model is missing.
static func load_hands(keep: Array) -> Node3D:
	var scene := load(GunViewModels.HANDS) as PackedScene
	if scene == null:
		return null
	var hands: Node3D = scene.instantiate()
	for child: Node in hands.get_children():
		if not child.name in keep:
			hands.remove_child(child)
			child.free()
	if hands.get_node_or_null(String(keep[0])) == null:
		hands.free()
		return null
	PixelModel.make_crisp(hands)
	for mesh: GeometryInstance3D in hands.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	GunViewModels.wear(hands, PlayableModels.hands_look(Profile.characters))
	for child: Node3D in hands.get_children():
		child.set_meta("wrist", child.position)
		child.visible = false
	return hands


## Puts part `name` of `hands` so that what it holds is at `grip` (in the hands' parent's frame: the camera's), and,
## for a hand, its forearm ("ArmR"/"ArmL") from the wrist to `elbow`.
static func place(hands: Node3D, name: String, grip: Transform3D, elbow := Vector3.INF) -> void:
	var part := hands.get_node(name) as Node3D
	part.transform = grip * Transform3D(Basis(), part.get_meta("wrist") + Vector3(0, RAISED.get(name, 0.0), 0))
	part.visible = true
	if elbow == Vector3.INF:
		return
	var arm := hands.get_node("ArmL" if name.ends_with("_L") else "ArmR") as Node3D
	arm.position = part.position
	arm.visible = true
	if not part.position.is_equal_approx(elbow):
		arm.basis = Basis.looking_at(elbow - part.position, Vector3.RIGHT)


## A grip at `at`, turned by `turn` (Euler angles, radians).
static func grip_at(at: Vector3, turn: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), at)


## Brings up the item (by ItemDB id) in the hand. `time`: how long using it takes (a heal, a drink, the pin pull).
func show_item(id: String, time := 1.0) -> void:
	item_id = id
	_time = 0.0
	_length = maxf(time, 0.1)
	match id:
		"grenade": _anim = "grenade"
		"energy_drink": _anim = "drink"
		"painkillers": _anim = "pills"
		"bandage": _anim = "bandage"
		"medkit", "trauma_kit": _anim = "kit"
		_:
			var kind: String = ItemDB.kind(id) if ItemDB.ITEMS.has(id) else ""
			_anim = {"throwable": "grenade", "drink": "drink"}.get(kind, "bandage")
	visible = _hands != null
	pose = Pose.HELD


## Pulls back to throw (the grenade's last moment in the hand).
func wind_up() -> void:
	pose = Pose.WIND_UP
	_time = 0.0


## The arm swings forward: the item leaves the hand (the real grenade flies from the camera).
func throw() -> void:
	pose = Pose.THROWN
	_time = 0.0


func put_away() -> void:
	if pose != Pose.THROWN:
		pose = Pose.HIDDEN


func is_up() -> bool:
	return visible and pose != Pose.HIDDEN


func _process(delta: float) -> void:
	if _hands == null:
		return
	_time += delta
	_up = move_toward(_up, 0.0 if pose == Pose.HIDDEN else 1.0, delta * (4.0 if pose == Pose.HIDDEN else 6.0))
	if pose == Pose.THROWN and _time >= THROW_TIME:
		pose = Pose.HIDDEN
		_up = 0.0
	if pose == Pose.HIDDEN and _up <= 0.0:
		visible = false
		return
	visible = true
	pose_at(_anim, clampf(_time / _length, 0.0, 1.0), _time)


## Poses the hands for animation `anim` at `t` (0..1 of using it; `secs`: seconds into this pose, for sways and the
## grenade's wind-up and throw). Public so tools/hand_anim_view.gd can render any frame.
func pose_at(anim: String, t: float, secs: float) -> void:
	for child: Node3D in _hands.get_children():
		child.visible = false
	_wrap.visible = false
	_kit_model.visible = anim == "kit"
	var low := Vector3(0, -0.45, 0.1) * (1.0 - _ease(_up))
	match anim:
		"grenade": _grenade(t, secs, low)
		"drink": _drink(t, low)
		"pills": _pills_anim(t, low)
		"bandage": _bandage(t, low)
		"kit": _kit(t, low)


func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, x)


## `keys` ([[t, value], ...], in order) at `t`, easing between them (Vector3 values).
static func track(keys: Array, t: float) -> Vector3:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]


func _sway(secs: float) -> Vector3:
	return Vector3(sin(secs * 2.0) * 0.004, sin(secs * 3.1) * 0.004, 0.0)


func _grenade(t: float, secs: float, low: Vector3) -> void:
	var at := HOLD + _sway(secs) + low
	var turn := HOLD_TURN
	if pose == Pose.WIND_UP:
		# Cocked back over the shoulder.
		var k := _ease(clampf(secs / 0.18, 0.0, 1.0))
		at = at.lerp(Vector3(0.22, 0.0, -0.3), k)
		turn = turn.lerp(Vector3(0.9, -0.2, -0.3), k)
	elif pose == Pose.THROWN:
		# Swung forward and down; it leaves the hand at once (the real one flies from the camera).
		var k := clampf(secs / THROW_TIME, 0.0, 1.0)
		at = track([[0.0, Vector3(0.22, 0.0, -0.3)], [0.35, Vector3(0.04, -0.02, -0.5)], [1.0, Vector3(-0.06, -0.55, -0.4)]], k)
		turn = track([[0.0, Vector3(0.9, -0.2, -0.3)], [0.35, Vector3(-0.7, 0.0, 0.1)], [1.0, Vector3(-1.2, -0.2, 0.3)]], k)
	elif t < 1.0:
		# Pulling the pin: the right hand turns it toward you, the left hooks the ring and pulls it off to the left.
		at += track([[0.3, Vector3.ZERO], [0.55, Vector3(-0.03, 0.02, 0.0)], [0.7, Vector3(0.01, 0.0, 0.0)], [1.0, Vector3.ZERO]], t)
		turn += track([[0.3, Vector3.ZERO], [0.55, Vector3(0.0, 0.25, 0.2)], [1.0, Vector3.ZERO]], t)
	var right := grip_at(at, turn)
	place(_hands, "grab_R", right, ELBOW_R)
	if pose != Pose.THROWN:
		place(_hands, "item_grenade", right)
	if pose == Pose.HELD and t < 1.0:
		var ring := right * Vector3(-0.012, 0.075, 0.0)
		var pulled := ring + Vector3(-0.16, 0.03, 0.04)
		var left_at := track([[0.0, Vector3(-0.3, -0.45, -0.25)], [0.35, ring], [0.55, ring], [0.75, pulled],
			[1.0, pulled + Vector3(-0.05, -0.35, 0.05)]], t)
		var left := grip_at(left_at, Vector3(0.2, -0.4, 0.3))
		place(_hands, "small_L", left, ELBOW_L)
		place(_hands, "item_pin", left if t > 0.55 else Transform3D(right.basis, ring))


func _drink(t: float, low: Vector3) -> void:
	# Up to your mouth and tipped back, a few gulps, then down.
	var gulp := sin(t * 40.0) * 0.008 if t > 0.35 and t < 0.85 else 0.0
	var at := track([[0.0, HOLD], [0.15, HOLD + Vector3(0, 0.02, 0)], [0.35, Vector3(0.04, -0.06, -0.24)],
		[0.85, Vector3(0.04, -0.05, -0.235)], [1.0, HOLD]], t) + Vector3(0, gulp, 0) + low
	var turn := track([[0.0, HOLD_TURN], [0.15, HOLD_TURN], [0.35, Vector3(2.3, 0.3, 0.15)], [0.85, Vector3(2.5, 0.3, 0.15)],
		[1.0, HOLD_TURN]], t)
	var right := grip_at(at, turn)
	place(_hands, "grab_R", right, ELBOW_R.lerp(Vector3(0.14, -0.4, 0.05), _ease(clampf((t - 0.15) * 5.0, 0.0, 1.0) * (1.0 if t < 0.85 else (1.0 - t) / 0.15))))
	place(_hands, "item_can", right)


func _pills_anim(t: float, low: Vector3) -> void:
	# The bottle tipped into the left palm, shaken, then the palm up to your mouth.
	var shake := sin(t * 70.0) * 0.012 if t > 0.25 and t < 0.45 else 0.0
	var at := track([[0.0, HOLD], [0.2, Vector3(0.0, -0.05, -0.34)], [0.45, Vector3(-0.01, -0.05, -0.34)],
		[0.6, HOLD + Vector3(0.05, -0.4, 0.1)]], t) + Vector3(0, shake, 0) + low
	var turn := track([[0.0, HOLD_TURN], [0.2, Vector3(0.1, 0.0, 1.9)], [0.45, Vector3(0.1, 0.0, 2.0)], [0.6, HOLD_TURN]], t)
	var right := grip_at(at, turn)
	if t < 0.62:
		place(_hands, "grab_R", right, ELBOW_R)
		place(_hands, "item_pills", right)
	var left_at := track([[0.0, Vector3(-0.2, -0.5, -0.3)], [0.2, Vector3(-0.06, -0.15, -0.36)], [0.5, Vector3(-0.06, -0.15, -0.36)],
		[0.75, Vector3(-0.01, -0.06, -0.15)], [1.0, Vector3(-0.05, -0.5, -0.2)]], t) + low
	var left_turn := track([[0.5, Vector3(0.6, 0.3, 0.1)], [0.75, Vector3(1.3, 0.2, 0.0)]], t)
	var left := grip_at(left_at, left_turn)
	place(_hands, "palm_L", left, ELBOW_L)
	if t > 0.32 and t < 0.8:
		_pills.transform = left
		_pills.visible = true


func _bandage(t: float, low: Vector3) -> void:
	# The left forearm across in front of you; the right hand takes the roll round it, the wrap growing.
	var left_at := track([[0.0, Vector3(0.0, -0.3, -0.4)], [0.12, Vector3(0.1, -0.13, -0.42)], [0.9, Vector3(0.1, -0.13, -0.42)],
		[1.0, Vector3(0.05, -0.45, -0.35)]], t) + low
	var left := grip_at(left_at, Vector3(0.0, 1.4, 0.0))
	var left_elbow := Vector3(-0.32, -0.25, -0.28) + low
	place(_hands, "small_L", left, left_elbow)
	var wraps := clampf((t - 0.15) / 0.7, 0.0, 1.0)
	var arm := _hands.get_node("ArmL") as Node3D
	if wraps > 0.0:
		var length := 0.03 + 0.12 * wraps
		_wrap.visible = true
		_wrap.scale = Vector3(1, 1, length)
		_wrap.position = Vector3(0, 0, -0.01 - length * 0.5)
	# The right hand winds it on in three turns, looping OVER the forearm: it stays above it the whole way, because
	# going right round took the hand and its arm through the left arm (0.43.15, playtest).
	var around := arm.transform * Vector3(0, 0, -0.03 - 0.12 * wraps)
	var spin := wraps * TAU * 3.0
	var along := -arm.basis.z   # (the left forearm, wrist to elbow; `up` and `side` are square to it)
	var up := Vector3.UP.slide(along).normalized()
	var side := along.cross(up)
	var roll_at := around + up * (WIND_HEIGHT + cos(spin) * 0.02) + side * sin(spin) * 0.04
	if t < 0.15:
		roll_at = (HOLD + low).lerp(around + up * (WIND_HEIGHT + 0.02), _ease(t / 0.15))
	elif t > 0.85:
		roll_at = roll_at.lerp(HOLD + Vector3(0.05, -0.4, 0.1), (t - 0.85) / 0.15)
	var right := grip_at(roll_at, Vector3(0.25 + sin(spin) * 0.25, 0.35, -0.15 + cos(spin) * 0.15))
	place(_hands, "grab_R", right, WIND_ELBOW + low)
	if t < 0.88:
		place(_hands, "item_bandage", right)


## The medkit and trauma kit, made and animated in Blender (art_source/scripts/make_fp_medkit.py): the kit comes up on the
## left palm, the right hand throws it open, presses a dressing on the forearm, jabs the injector into the leg and shuts
## it. The animation says where the hands and things are; the hands themselves are yours (hands.glb).
const KIT := "res://assets/models/hands/fp_medkit.glb"
var _kit_model: Node3D
var _kit_moves: Animation


func _load_kit() -> void:
	_kit_model = (load(KIT) as PackedScene).instantiate()
	var player := _kit_model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_kit_moves = player.get_animation(player.get_animation_list()[0])
	for mesh: MeshInstance3D in _kit_model.find_children("*", "MeshInstance3D", true, false):
		(mesh.mesh.surface_get_material(0) as BaseMaterial3D).vertex_color_use_as_albedo = true
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PixelModel.make_crisp(_kit_model)
	add_child(_kit_model)


## Where the kit's animation has `node` at `t` (0..1).
func _kit_place(node: String, t: float) -> Transform3D:
	var at := t * _kit_moves.length
	var place := Transform3D.IDENTITY
	for i in _kit_moves.get_track_count():
		if String(_kit_moves.track_get_path(i)).get_file() != node:
			continue
		if _kit_moves.track_get_type(i) == Animation.TYPE_POSITION_3D:
			place.origin = _kit_moves.position_track_interpolate(i, at)
		elif _kit_moves.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			place.basis = Basis(_kit_moves.rotation_track_interpolate(i, at))
	return place


func _kit(t: float, low: Vector3) -> void:
	var down := Transform3D(Basis(), low)
	place(_hands, "palm_L", down * _kit_place("HandL", t), ELBOW_L)
	# A finer grip on the injector, so it shows above and below the fist.
	place(_hands, "small_R" if t > 0.55 and t < 0.83 else "grab_R", down * _kit_place("HandR", t), ELBOW_R)
	if t < 0.5:
		place(_hands, "item_gauze", down * _kit_place("Gauze", t))
	else:   # (bound round the forearm: the bandage's own band)
		_wrap.visible = true
		_wrap.scale = Vector3(1, 1, 0.07)
		_wrap.position = Vector3(0, 0, -0.075)
	place(_hands, "item_syringe", down * _kit_place("Injector", t))
	var shown := "trauma" if item_id == "trauma_kit" else "med"
	for mesh: MeshInstance3D in _kit_model.find_children("*", "MeshInstance3D", true, false):
		mesh.visible = String(mesh.name).begins_with(shown)
		mesh.transform = down * _kit_place("Lid" if String(mesh.name).ends_with("lid") else "Kit", t)
