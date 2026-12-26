class_name PetLooks
extends RefCounted
## What the hideout's pet can look like: the cat's coats and the other animals. Each look is put together out of boxes
## on the same joints (body, head, four legs, a tail in four pieces, open and shut eyes), so every pet walks, sits,
## naps and gets petted with HideoutCat's own moves. "ginger" is the cat everyone has; the rest are sold in the SHOP
## (owner 2026-12-23, WalletRules.SHOP ids "pet:<look>") and belong to the account for good. Which one you have out is
## "pet" in the characters' state (Profile.characters). The server uses the rules at the top, so no game scripts here.

const FREE := "ginger"

## Look id -> its kind of animal and its colours. `fur` is the coat, `mark` its stripes and patches, `pale` the chest,
## muzzle and paws, `inner` the nose and inside the ears, `eye` the eyes.
const LOOKS := {
	"ginger": {"kind": "cat", "fur": Color(0.86, 0.47, 0.18), "mark": Color(0.62, 0.29, 0.1),
		"pale": Color(0.95, 0.92, 0.86), "inner": Color(0.93, 0.56, 0.6), "eye": Color(0.55, 0.78, 0.25)},
	"smoke": {"kind": "cat", "fur": Color(0.46, 0.53, 0.62), "mark": Color(0.22, 0.26, 0.34),
		"pale": Color(0.88, 0.89, 0.9), "inner": Color(0.85, 0.55, 0.58), "eye": Color(0.92, 0.72, 0.2)},
	"midnight": {"kind": "cat", "fur": Color(0.085, 0.085, 0.1), "mark": Color(0.05, 0.05, 0.06),
		"pale": Color(0.13, 0.13, 0.15), "inner": Color(0.3, 0.2, 0.22), "eye": Color(0.98, 0.8, 0.15)},
	"snow": {"kind": "cat", "fur": Color(0.93, 0.93, 0.92), "mark": Color(0.82, 0.83, 0.85),
		"pale": Color(0.98, 0.98, 0.97), "inner": Color(0.96, 0.62, 0.66), "eye": Color(0.3, 0.62, 0.95)},
	"calico": {"kind": "cat", "coat": "calico", "fur": Color(0.94, 0.91, 0.85), "mark": Color(0.85, 0.45, 0.16),
		"pale": Color(0.97, 0.95, 0.91), "inner": Color(0.93, 0.56, 0.6), "eye": Color(0.55, 0.78, 0.25),
		"dark": Color(0.12, 0.1, 0.1)},
	"siamese": {"kind": "cat", "coat": "siamese", "fur": Color(0.87, 0.78, 0.64), "mark": Color(0.26, 0.17, 0.13),
		"pale": Color(0.93, 0.87, 0.76), "inner": Color(0.36, 0.24, 0.2), "eye": Color(0.25, 0.6, 0.98)},
	"starfall": {"kind": "cat", "coat": "starfall", "fur": Color(0.1, 0.08, 0.24), "mark": Color(0.2, 0.14, 0.42),
		"pale": Color(0.9, 0.68, 0.25), "inner": Color(0.9, 0.68, 0.25), "eye": Color(0.35, 0.95, 1.0)},
	"rat": {"kind": "rat", "fur": Color(0.42, 0.37, 0.34), "mark": Color(0.3, 0.26, 0.24),
		"pale": Color(0.7, 0.64, 0.58), "inner": Color(0.88, 0.58, 0.58), "eye": Color(0.06, 0.05, 0.05)},
	"shepherd": {"kind": "dog", "fur": Color(0.72, 0.48, 0.25), "mark": Color(0.13, 0.11, 0.1),
		"pale": Color(0.83, 0.64, 0.42), "inner": Color(0.1, 0.09, 0.09), "eye": Color(0.42, 0.24, 0.08)},
	"fox": {"kind": "fox", "fur": Color(0.85, 0.36, 0.1), "mark": Color(0.14, 0.1, 0.09),
		"pale": Color(0.96, 0.93, 0.88), "inner": Color(0.1, 0.08, 0.08), "eye": Color(0.95, 0.68, 0.15)},
	"raccoon": {"kind": "raccoon", "fur": Color(0.46, 0.45, 0.45), "mark": Color(0.12, 0.11, 0.12),
		"pale": Color(0.86, 0.85, 0.82), "inner": Color(0.08, 0.07, 0.07), "eye": Color(0.5, 0.3, 0.12)},
	"robot": {"kind": "robot", "fur": Color(0.4, 0.46, 0.53), "mark": Color(0.12, 0.14, 0.17),
		"pale": Color(0.93, 0.6, 0.12), "inner": Color(0.13, 0.14, 0.16), "eye": Color(0.25, 0.9, 1.0)},
}
## How big each kind is made: `leg` its legs' length, `half` half its body's height, `size` the whole
## model's scale, `sit` how far it leans back when it sits (radians), `animal` its name.
const BUILD := {
	"cat": {"leg": 0.17, "half": 0.09, "size": 1.15, "tail": 0.095, "sit": 0.5, "animal": "cat"},
	"rat": {"leg": 0.07, "half": 0.075, "size": 0.85, "tail": 0.11, "sit": 0.1, "animal": "rat"},
	"dog": {"leg": 0.24, "half": 0.115, "size": 1.45, "tail": 0.09, "sit": 0.5, "animal": "dog"},
	"fox": {"leg": 0.19, "half": 0.09, "size": 1.25, "tail": 0.11, "sit": 0.5, "animal": "fox"},
	"raccoon": {"leg": 0.13, "half": 0.115, "size": 1.25, "tail": 0.095, "sit": 0.3, "animal": "raccoon"},
	"robot": {"leg": 0.24, "half": 0.1, "size": 1.4, "tail": 0.07, "sit": 0.5, "animal": "robot dog"},
}
## (0.41.46: two boxes of different colours must never end in the same plane, or the two flicker: the smoke test checks.)
const PUPIL := Color(0.09, 0.08, 0.07)
const WHITE := Color(0.95, 0.92, 0.86)


## The joints and boxes of one look, for the pet to move.
class Model:
	var root: Node3D
	var body: Node3D
	var head: Node3D
	var eyes_open: Node3D
	var eyes_shut: Node3D
	var legs: Array[Node3D] = []   # front left, front right, back left, back right
	var tail: Array[Node3D] = []
	var _materials := {}

	func joint(parent: Node3D, at: Vector3, name_: String) -> Node3D:
		var j := Node3D.new()
		j.name = name_
		j.position = at
		parent.add_child(j)
		return j

	## A box; `glow` makes it shine by itself (eyes and lights in the dark).
	func box(parent: Node3D, size: Vector3, at: Vector3, colour: Color, glow := 0.0) -> MeshInstance3D:
		var mesh := BoxMesh.new()
		mesh.size = size
		var made := MeshInstance3D.new()
		made.mesh = mesh
		made.material_override = _material(colour, glow)
		made.position = at
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(made)
		return made

	## The same box on the left and the right.
	func pair(parent: Node3D, size: Vector3, at: Vector3, colour: Color, glow := 0.0) -> void:
		box(parent, size, at, colour, glow)
		box(parent, size, Vector3(-at.x, at.y, at.z), colour, glow)

	func _material(colour: Color, glow: float) -> StandardMaterial3D:
		var key := [colour, glow]
		if not _materials.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_color = colour
			m.roughness = 0.95
			if glow > 0.0:
				m.emission_enabled = true
				m.emission = colour
				m.emission_energy_multiplier = glow
			_materials[key] = m
		return _materials[key]


## The shop's id for a look.
static func id_of(look: String) -> String:
	return "pet:" + look


## The "pet" part of a characters state from anything (a save, the network): a real look or "ginger".
static func clean(data: Variant) -> String:
	return data if data is String and LOOKS.has(data) else FREE


## The look `data` stands for if an account owning `owned` may have it out, else the free one.
static func allowed(data: Variant, owned: Array) -> String:
	var look := clean(data)
	return look if look == FREE or owned.has(id_of(look)) else FREE


## What to call it ("Pet the fox").
static func animal(look: String) -> String:
	return str(BUILD[LOOKS[look]["kind"]]["animal"])


static func build_of(look: String) -> Dictionary:
	return BUILD[LOOKS[look]["kind"]]


## Builds `look` under `parent`.
static func make(parent: Node3D, look: String) -> Model:
	var c: Dictionary = LOOKS[look]
	var b: Dictionary = BUILD[c["kind"]]
	var m := Model.new()
	m.root = m.joint(parent, Vector3.ZERO, "Model")
	m.root.scale = Vector3.ONE * float(b["size"])
	m.body = m.joint(m.root, Vector3(0.0, float(b["leg"]) + float(b["half"]), 0.0), "Body")
	match c["kind"]:
		"cat": _cat(m, c)
		"rat": _rat(m, c)
		"dog": _dog(m, c)
		"fox": _fox(m, c)
		"raccoon": _raccoon(m, c)
		"robot": _robot(m, c)
	m.eyes_shut.visible = false
	return m


## Four legs hanging from the body at (±x, y, front) and (±x, y, back), each with a paw.
static func _legs(m: Model, length: float, x: float, y: float, front: float, back: float, width: float, colour: Color,
		paw: Color, paw_height := 0.04) -> void:
	for spot: Vector3 in [Vector3(-x, y, front), Vector3(x, y, front), Vector3(-x, y, back), Vector3(x, y, back)]:
		var leg := m.joint(m.body, spot, "Leg%d" % m.legs.size())
		m.box(leg, Vector3(width, length, width), Vector3(0.0, -length * 0.5 + 0.02, 0.0), colour)
		m.box(leg, Vector3(width + 0.006, paw_height, width + 0.015),
			Vector3(0.0, -length + 0.015 + paw_height * 0.5, -0.006), paw)
		m.legs.append(leg)


## The tail: four pieces from `at`, each on its own joint so it can curl. `widths` and `colours` run base to tip.
static func _tail(m: Model, at: Vector3, piece: float, widths: Array, colours: Array) -> void:
	var parent := m.body
	for k in 4:
		var joint := m.joint(parent, at, "Tail%d" % k)
		var w: float = widths[k]
		m.box(joint, Vector3(w, w, piece + 0.005), Vector3(0.0, 0.0, piece * 0.5), colours[k])
		m.tail.append(joint)
		parent = joint
		at = Vector3(0.0, 0.0, piece)


## Eyes on the front of the face at (±x, y, z): open with a pupil, and a shut line.
static func _eyes(m: Model, x: float, y: float, z: float, size: Vector2, eye: Color, lid: Color, pupil: Vector2, glow := 0.0) -> void:
	m.eyes_open = m.joint(m.head, Vector3.ZERO, "EyesOpen")
	m.eyes_shut = m.joint(m.head, Vector3.ZERO, "EyesShut")
	m.pair(m.eyes_open, Vector3(size.x, size.y, 0.01), Vector3(x, y, z), eye, glow)
	if pupil.x > 0.0:
		m.pair(m.eyes_open, Vector3(pupil.x, pupil.y, 0.012), Vector3(x, y, z - 0.001), PUPIL)
	m.pair(m.eyes_shut, Vector3(size.x, 0.008, 0.01), Vector3(x, y - 0.005, z), lid)


## The cat: a tabby by default; `coat` paints a calico, a siamese or the starfall instead of the stripes.
static func _cat(m: Model, c: Dictionary) -> void:
	var fur: Color = c["fur"]
	var mark: Color = c["mark"]
	var pale: Color = c["pale"]
	var coat: String = c.get("coat", "tabby")
	var points := coat == "siamese"   # (dark face, ears, legs and tail on a cream body)
	m.box(m.body, Vector3(0.19, 0.18, 0.46), Vector3.ZERO, fur)
	m.box(m.body, Vector3(0.15, 0.1, 0.05), Vector3(0.0, -0.035, -0.215), pale)
	m.box(m.body, Vector3(0.13, 0.03, 0.3), Vector3(0.0, -0.08, -0.03), pale)
	match coat:
		"tabby":
			for k in 4:
				m.box(m.body, Vector3(0.196, 0.05, 0.035), Vector3(0.0, 0.07, -0.12 + k * 0.09), mark)
			m.box(m.body, Vector3(0.05, 0.186, 0.05), Vector3(0.0, 0.0, 0.2), mark)
		"calico":
			var dark: Color = c["dark"]
			m.box(m.body, Vector3(0.12, 0.11, 0.15), Vector3(-0.039, 0.042, -0.1), mark)
			m.box(m.body, Vector3(0.12, 0.13, 0.13), Vector3(0.039, 0.03, 0.03), dark)
			m.box(m.body, Vector3(0.13, 0.12, 0.12), Vector3(-0.034, 0.034, 0.174), dark)
			m.box(m.body, Vector3(0.1, 0.09, 0.09), Vector3(0.049, 0.051, 0.16), mark)
		"siamese":
			m.box(m.body, Vector3(0.12, 0.012, 0.36), Vector3(0.0, 0.088, 0.04), fur.lerp(mark, 0.3))
		"starfall":
			for s: float in [-1.0, 1.0]:
				for star: Vector3 in [Vector3(0.0, 0.05, -0.15), Vector3(0.0, -0.01, -0.06), Vector3(0.0, 0.055, 0.02),
						Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.05, 0.17), Vector3(0.0, -0.045, 0.18)]:
					m.box(m.body, Vector3(0.004, 0.014, 0.014), star + Vector3(s * 0.096, 0.0, s * 0.02), c["eye"], 2.0)
			for k in 5:
				m.box(m.body, Vector3(0.014, 0.004, 0.014), Vector3(0.05 if k % 2 == 0 else -0.04, 0.091, -0.16 + k * 0.085), c["eye"], 2.0)
			m.box(m.body, Vector3(0.022, 0.006, 0.4), Vector3(0.0, 0.09, 0.0), mark)
	var leg := mark if points else fur
	_legs(m, 0.17, 0.06, -0.05, -0.17, 0.17, 0.06, leg, mark.darkened(0.2) if points else pale)
	m.head = m.joint(m.body, Vector3(0.0, 0.08, -0.23), "Head")
	m.box(m.head, Vector3(0.17, 0.14, 0.14), Vector3(0.0, 0.05, -0.05), fur)
	match coat:
		"tabby":
			m.box(m.head, Vector3(0.174, 0.035, 0.144), Vector3(0.0, 0.1, -0.05), mark)
		"calico":
			m.box(m.head, Vector3(0.08, 0.09, 0.143), Vector3(-0.047, 0.078, -0.05), mark)
			m.box(m.head, Vector3(0.075, 0.07, 0.143), Vector3(0.05, 0.088, -0.05), c["dark"])
		"siamese":
			m.box(m.head, Vector3(0.12, 0.1, 0.02), Vector3(0.0, 0.045, -0.112), mark)
		"starfall":
			m.box(m.head, Vector3(0.024, 0.024, 0.006), Vector3(0.0, 0.098, -0.121), pale, 0.8)   # (a gold star on its brow)
			m.box(m.head, Vector3(0.05, 0.008, 0.006), Vector3(0.0, 0.098, -0.121), pale, 0.8)
			m.box(m.head, Vector3(0.008, 0.05, 0.006), Vector3(0.0, 0.098, -0.121), pale, 0.8)
	var muzzle: Color = mark if points or coat == "starfall" else pale
	m.box(m.head, Vector3(0.09, 0.055, 0.05), Vector3(0.0, 0.0, -0.13), muzzle)
	m.box(m.head, Vector3(0.03, 0.022, 0.02), Vector3(0.0, 0.025, -0.155), c["inner"])
	for s: float in [-1.0, 1.0]:
		var ear := m.joint(m.head, Vector3(s * 0.055, 0.12, -0.04), "Ear")
		ear.rotation.z = s * -0.18
		var ear_colour := fur
		if points:
			ear_colour = mark
		elif coat == "calico":
			ear_colour = mark if s < 0.0 else c["dark"]
		m.box(ear, Vector3(0.06, 0.03, 0.03), Vector3(0.0, 0.015, 0.0), ear_colour)
		m.box(ear, Vector3(0.04, 0.022, 0.026), Vector3(s * -0.006, 0.04, 0.0), ear_colour)
		m.box(ear, Vector3(0.018, 0.016, 0.022), Vector3(s * -0.012, 0.058, 0.0), ear_colour)
		m.box(ear, Vector3(0.032, 0.03, 0.01), Vector3(s * -0.004, 0.022, -0.012), c["inner"])
		for w in 2:
			m.box(m.head, Vector3(0.09, 0.004, 0.004), Vector3(s * 0.08, 0.005 - w * 0.018, -0.14), WHITE)
	_eyes(m, 0.042, 0.06, -0.124 if points else -0.121, Vector2(0.04, 0.035), c["eye"], mark if not points else fur,
		Vector2(0.012, 0.03), 1.5 if coat == "starfall" else 0.0)
	var tip: Color = mark
	var tail: Array = [fur, fur, fur, tip]
	if points:
		tail = [mark, mark, mark, mark]
	elif coat == "calico":
		tail = [c["dark"], c["dark"], mark, mark]
	elif coat == "starfall":
		tail = [fur, fur, mark, pale]
	_tail(m, Vector3(0.0, 0.05, 0.23), 0.095, [0.045, 0.045, 0.045, 0.045], tail)


## A bunker rat: low and round, a pointed snout, big round ears and a long bare tail.
static func _rat(m: Model, c: Dictionary) -> void:
	var fur: Color = c["fur"]
	m.box(m.body, Vector3(0.17, 0.15, 0.3), Vector3(0.0, 0.0, 0.03), fur)
	m.box(m.body, Vector3(0.15, 0.13, 0.1), Vector3(0.0, -0.005, -0.15), fur)
	m.box(m.body, Vector3(0.13, 0.03, 0.34), Vector3(0.0, -0.066, 0.0), c["pale"])
	m.box(m.body, Vector3(0.09, 0.012, 0.304), Vector3(0.0, 0.076, 0.03), c["mark"])
	_legs(m, 0.07, 0.055, -0.03, -0.13, 0.13, 0.045, fur, c["inner"], 0.02)
	m.head = m.joint(m.body, Vector3(0.0, 0.01, -0.19), "Head")
	m.box(m.head, Vector3(0.13, 0.115, 0.11), Vector3(0.0, 0.03, -0.04), fur)
	m.box(m.head, Vector3(0.09, 0.075, 0.06), Vector3(0.0, 0.012, -0.12), fur)
	m.box(m.head, Vector3(0.055, 0.05, 0.045), Vector3(0.0, 0.004, -0.165), c["pale"])
	m.box(m.head, Vector3(0.026, 0.022, 0.016), Vector3(0.0, 0.02, -0.192), c["inner"])
	m.box(m.head, Vector3(0.02, 0.022, 0.008), Vector3(0.0, -0.024, -0.186), WHITE)
	for s: float in [-1.0, 1.0]:
		var ear := m.joint(m.head, Vector3(s * 0.065, 0.085, -0.02), "Ear")
		ear.rotation.z = s * -0.35
		m.box(ear, Vector3(0.07, 0.05, 0.018), Vector3(0.0, 0.025, 0.0), c["mark"])
		m.box(ear, Vector3(0.05, 0.07, 0.018), Vector3(0.0, 0.027, 0.0), c["mark"])
		m.box(ear, Vector3(0.046, 0.044, 0.01), Vector3(0.0, 0.026, -0.008), c["inner"])
		for w in 2:
			m.box(m.head, Vector3(0.08, 0.004, 0.004), Vector3(s * 0.06, 0.012 - w * 0.016, -0.165), WHITE)
	_eyes(m, 0.045, 0.055, -0.096, Vector2(0.026, 0.028), c["eye"], c["mark"], Vector2.ZERO)
	m.pair(m.eyes_open, Vector3(0.009, 0.009, 0.012), Vector3(0.05, 0.062, -0.097), WHITE)
	_tail(m, Vector3(0.0, -0.02, 0.17), 0.11, [0.032, 0.026, 0.02, 0.014], [c["inner"], c["inner"], c["inner"], c["inner"]])


## A shepherd dog: black saddle and mask on tan, tall ears, a red collar.
static func _dog(m: Model, c: Dictionary) -> void:
	var fur: Color = c["fur"]
	var mark: Color = c["mark"]
	m.box(m.body, Vector3(0.2, 0.22, 0.24), Vector3(0.0, 0.0, -0.13), fur)              # (deep chest, narrower behind)
	m.box(m.body, Vector3(0.18, 0.18, 0.28), Vector3(0.0, 0.015, 0.11), fur)
	m.box(m.body, Vector3(0.21, 0.12, 0.38), Vector3(0.0, 0.06, 0.0), mark)
	m.box(m.body, Vector3(0.13, 0.16, 0.03), Vector3(0.0, -0.02, -0.25), c["pale"])
	_legs(m, 0.24, 0.062, -0.05, -0.18, 0.19, 0.066, fur, c["pale"])
	m.pair(m.body, Vector3(0.04, 0.13, 0.12), Vector3(0.078, -0.035, 0.18), fur)
	m.head = m.joint(m.body, Vector3(0.0, 0.13, -0.24), "Head")
	m.box(m.head, Vector3(0.14, 0.15, 0.13), Vector3(0.0, -0.02, 0.03), fur)            # (neck)
	m.box(m.head, Vector3(0.156, 0.03, 0.146), Vector3(0.0, -0.035, 0.03), Color(0.72, 0.12, 0.1))
	m.box(m.head, Vector3(0.03, 0.035, 0.012), Vector3(0.0, -0.062, -0.046), Color(0.9, 0.72, 0.25))
	m.box(m.head, Vector3(0.17, 0.15, 0.15), Vector3(0.0, 0.09, -0.04), fur)
	m.box(m.head, Vector3(0.12, 0.04, 0.152), Vector3(0.0, 0.147, -0.04), mark)
	m.box(m.head, Vector3(0.095, 0.075, 0.14), Vector3(0.0, 0.05, -0.17), mark)         # (long dark snout)
	m.box(m.head, Vector3(0.08, 0.022, 0.12), Vector3(0.0, 0.01, -0.165), c["pale"])
	m.box(m.head, Vector3(0.042, 0.032, 0.02), Vector3(0.0, 0.078, -0.245), c["inner"])
	m.pair(m.head, Vector3(0.03, 0.012, 0.01), Vector3(0.047, 0.125, -0.116), c["pale"]) # (brows)
	for s: float in [-1.0, 1.0]:
		var ear := m.joint(m.head, Vector3(s * 0.056, 0.16, -0.02), "Ear")
		ear.rotation.z = s * -0.08
		m.box(ear, Vector3(0.062, 0.045, 0.034), Vector3(0.0, 0.02, 0.0), mark)
		m.box(ear, Vector3(0.044, 0.035, 0.03), Vector3(0.0, 0.058, 0.0), mark)
		m.box(ear, Vector3(0.022, 0.024, 0.026), Vector3(0.0, 0.085, 0.0), mark)
		m.box(ear, Vector3(0.034, 0.05, 0.01), Vector3(0.0, 0.032, -0.014), c["pale"].darkened(0.15))
	_eyes(m, 0.047, 0.1, -0.117, Vector2(0.032, 0.026), c["eye"], mark, Vector2(0.016, 0.02))
	_tail(m, Vector3(0.0, 0.05, 0.24), 0.09, [0.055, 0.07, 0.07, 0.05], [mark, mark, fur, mark])


## A fox: black socks, white cheeks and chest, big ears and a thick tail with a white tip.
static func _fox(m: Model, c: Dictionary) -> void:
	var fur: Color = c["fur"]
	var mark: Color = c["mark"]
	var pale: Color = c["pale"]
	m.box(m.body, Vector3(0.17, 0.17, 0.46), Vector3.ZERO, fur)
	m.box(m.body, Vector3(0.13, 0.12, 0.05), Vector3(0.0, -0.023, -0.215), pale)
	m.box(m.body, Vector3(0.11, 0.03, 0.34), Vector3(0.0, -0.075, -0.03), pale)
	_legs(m, 0.19, 0.055, -0.05, -0.17, 0.17, 0.05, mark, mark)
	m.pair(m.body, Vector3(0.05, 0.1, 0.1), Vector3(0.066, -0.045, 0.17), fur)
	m.head = m.joint(m.body, Vector3(0.0, 0.08, -0.23), "Head")
	m.box(m.head, Vector3(0.18, 0.13, 0.13), Vector3(0.0, 0.05, -0.05), fur)
	m.pair(m.head, Vector3(0.05, 0.05, 0.1), Vector3(0.075, 0.008, -0.068), pale)       # (white cheeks)
	m.box(m.head, Vector3(0.075, 0.045, 0.1), Vector3(0.0, 0.022, -0.155), fur)         # (thin snout)
	m.box(m.head, Vector3(0.07, 0.025, 0.09), Vector3(0.0, -0.01, -0.15), pale)
	m.box(m.head, Vector3(0.03, 0.026, 0.02), Vector3(0.0, 0.038, -0.208), c["inner"])
	for s: float in [-1.0, 1.0]:
		var ear := m.joint(m.head, Vector3(s * 0.06, 0.11, -0.03), "Ear")
		ear.rotation.z = s * -0.16
		m.box(ear, Vector3(0.07, 0.045, 0.034), Vector3(0.0, 0.02, 0.0), fur)
		m.box(ear, Vector3(0.05, 0.035, 0.03), Vector3(0.0, 0.056, 0.0), fur)
		m.box(ear, Vector3(0.026, 0.03, 0.028), Vector3(0.0, 0.085, 0.0), mark)
		m.box(ear, Vector3(0.04, 0.05, 0.01), Vector3(0.0, 0.032, -0.014), pale)
	_eyes(m, 0.047, 0.066, -0.117, Vector2(0.036, 0.026), c["eye"], mark, Vector2(0.012, 0.024))
	_tail(m, Vector3(0.0, 0.03, 0.23), 0.11, [0.07, 0.11, 0.12, 0.085], [fur, fur, fur, pale])


## A raccoon: round and grey, the black mask, and rings down its tail.
static func _raccoon(m: Model, c: Dictionary) -> void:
	var fur: Color = c["fur"]
	var mark: Color = c["mark"]
	var pale: Color = c["pale"]
	m.box(m.body, Vector3(0.23, 0.21, 0.36), Vector3(0.0, 0.0, 0.04), fur)
	m.box(m.body, Vector3(0.19, 0.17, 0.12), Vector3(0.0, -0.01, -0.18), fur)
	m.box(m.body, Vector3(0.1, 0.012, 0.34), Vector3(0.0, 0.106, 0.04), mark.lerp(fur, 0.4))
	m.box(m.body, Vector3(0.16, 0.03, 0.36), Vector3(0.0, -0.095, 0.0), pale.darkened(0.25))
	_legs(m, 0.13, 0.07, -0.07, -0.16, 0.16, 0.06, fur.darkened(0.3), mark)
	m.head = m.joint(m.body, Vector3(0.0, 0.06, -0.24), "Head")
	m.box(m.head, Vector3(0.2, 0.15, 0.13), Vector3(0.0, 0.05, -0.05), fur)
	m.box(m.head, Vector3(0.204, 0.022, 0.134), Vector3(0.0, 0.092, -0.051), pale)      # (white brows over the mask)
	m.box(m.head, Vector3(0.206, 0.048, 0.136), Vector3(0.0, 0.056, -0.052), mark)
	m.box(m.head, Vector3(0.202, 0.03, 0.136), Vector3(0.0, 0.016, -0.0515), pale)
	m.box(m.head, Vector3(0.024, 0.05, 0.142), Vector3(0.0, 0.102, -0.05), mark)          # (the stripe up its brow)
	m.box(m.head, Vector3(0.08, 0.055, 0.075), Vector3(0.0, 0.012, -0.145), pale)
	m.box(m.head, Vector3(0.036, 0.028, 0.02), Vector3(0.0, 0.034, -0.186), c["inner"])
	for s: float in [-1.0, 1.0]:
		var ear := m.joint(m.head, Vector3(s * 0.078, 0.12, -0.03), "Ear")
		ear.rotation.z = s * -0.25
		m.box(ear, Vector3(0.06, 0.04, 0.026), Vector3(0.0, 0.018, 0.0), mark)
		m.box(ear, Vector3(0.042, 0.054, 0.026), Vector3(0.0, 0.022, 0.0), mark)
		m.box(ear, Vector3(0.036, 0.032, 0.01), Vector3(0.0, 0.02, -0.011), pale)
	_eyes(m, 0.052, 0.058, -0.122, Vector2(0.03, 0.028), c["eye"], pale.darkened(0.4), Vector2(0.016, 0.018))
	m.pair(m.eyes_open, Vector3(0.008, 0.008, 0.012), Vector3(0.058, 0.065, -0.124), WHITE)
	_tail(m, Vector3(0.0, 0.03, 0.22), 0.095, [0.09, 0.1, 0.1, 0.08], [fur, mark, fur, mark])
	for k in 3:
		m.box(m.tail[k], Vector3(0.106, 0.106, 0.035), Vector3(0.0, 0.0, 0.06), fur if k == 1 else mark)


## A robot dog: gunmetal plates, orange guards, a glowing visor for eyes and a light on its aerial tail.
static func _robot(m: Model, c: Dictionary) -> void:
	var metal: Color = c["fur"]
	var dark: Color = c["mark"]
	var paint: Color = c["pale"]
	var light: Color = c["eye"]
	m.box(m.body, Vector3(0.17, 0.13, 0.5), Vector3.ZERO, dark)
	m.box(m.body, Vector3(0.2, 0.15, 0.2), Vector3(0.0, 0.015, -0.14), metal)
	m.box(m.body, Vector3(0.2, 0.15, 0.17), Vector3(0.0, 0.015, 0.15), metal)
	m.box(m.body, Vector3(0.12, 0.03, 0.4), Vector3(0.0, 0.1, 0.0), metal.lightened(0.15))
	m.pair(m.body, Vector3(0.006, 0.014, 0.42), Vector3(0.102, 0.05, 0.0), light, 2.0)
	m.box(m.body, Vector3(0.05, 0.006, 0.05), Vector3(0.0, 0.118, 0.05), light, 2.0)
	for spot: Vector3 in [Vector3(-0.095, -0.04, -0.17), Vector3(0.095, -0.04, -0.17),
			Vector3(-0.095, -0.04, 0.17), Vector3(0.095, -0.04, 0.17)]:
		var leg := m.joint(m.body, spot, "Leg%d" % m.legs.size())
		var side := signf(spot.x)
		m.box(leg, Vector3(0.06, 0.085, 0.09), Vector3(side * 0.012, -0.005, 0.0), paint)
		m.box(leg, Vector3(0.04, 0.12, 0.05), Vector3(0.0, -0.08, 0.0), dark)
		m.box(leg, Vector3(0.052, 0.035, 0.06), Vector3(0.0, -0.125, 0.0), metal)
		m.box(leg, Vector3(0.034, 0.09, 0.036), Vector3(0.0, -0.165, 0.0), metal)
		m.box(leg, Vector3(0.056, 0.03, 0.07), Vector3(0.0, -0.21, -0.006), dark)
		m.legs.append(leg)
	m.head = m.joint(m.body, Vector3(0.0, 0.1, -0.25), "Head")
	m.box(m.head, Vector3(0.08, 0.1, 0.09), Vector3(0.0, -0.01, 0.02), dark)
	m.box(m.head, Vector3(0.18, 0.13, 0.17), Vector3(0.0, 0.08, -0.05), metal)
	m.box(m.head, Vector3(0.184, 0.03, 0.12), Vector3(0.0, 0.142, -0.03), paint)
	m.box(m.head, Vector3(0.166, 0.05, 0.012), Vector3(0.0, 0.092, -0.136), dark)
	m.box(m.head, Vector3(0.11, 0.06, 0.09), Vector3(0.0, 0.035, -0.165), metal)
	m.box(m.head, Vector3(0.112, 0.012, 0.092), Vector3(0.0, 0.026, -0.165), dark)
	m.box(m.head, Vector3(0.036, 0.022, 0.012), Vector3(0.0, 0.052, -0.212), dark)
	m.pair(m.head, Vector3(0.022, 0.1, 0.05), Vector3(0.09, 0.175, 0.0), dark)          # (ears: two fins)
	m.pair(m.head, Vector3(0.024, 0.02, 0.052), Vector3(0.09, 0.219, 0.0), light, 2.0)   # (0.41.46: its top was level with the fin's, so they flickered)
	_eyes(m, 0.045, 0.092, -0.142, Vector2(0.056, 0.028), light, light, Vector2.ZERO, 2.5)
	_tail(m, Vector3(0.0, 0.07, 0.24), 0.07, [0.03, 0.024, 0.018, 0.028], [dark, metal, dark, light])
	m.box(m.tail[3], Vector3(0.034, 0.034, 0.034), Vector3(0.0, 0.0, 0.06), light, 2.5)
