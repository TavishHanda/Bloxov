class_name HavenPeople
extends HideoutCrew
## Everyone in the expedition's ending (0.40.80, owner 2026-12-22: "show a bunch of NPCs there... like a market"): the
## hideout's crew waving you off at the shore, and the haven's people: stall keepers and their customers, dockers,
## the gate's watch, friends eating in the square, people walking through. They're HideoutCrew's people (the same
## models, hands and poses) each set to one thing for good, plus waving, serving and looking over a stall.
## Where they stand follows the layout numbers in art_source/scripts/make_haven.py. Looks only, like the crew.

const FOREVER := 1.0e9
const QUAY := 1.2          # make_haven.py QUAY_Y
const STALL_X := 5.6       # ... STALL_X
const STALL_Z := [28.0, 33.4, 38.8, 44.2, 49.6]
const TABLES := [Vector2(-5.2, 58.6), Vector2(5.2, 58.6), Vector2(-6.4, 63.4), Vector2(6.4, 63.4)]
const HEADS := ["pale", "tan", "dark", "old_pale", "old_tan", "pale_beard", "tan_beard", "dark_beard", "bald_dark"]
const HATS := ["none", "none", "cap", "beanie", "flatcap", "boonie", "bandana", "fedora"]
const TOPS := ["white", "white_rolled", "olive", "leather", "navy", "loud", "coat_dark", "track", "tee_olive", "tee_grey", "tee_tan"]
const VESTS := ["none", "none", "none", "waistcoat_maroon", "waistcoat_black"]
const PANTS := ["jeans", "tan", "navy", "black", "olive", "track"]
const BOOTS := ["brown", "black", "white", "tan"]


## The crew by the ramp, seeing you off (the shore's coordinates).
func wave_off() -> void:
	var y := 2.4
	person(Vector3(-4.7, y, -12.4), Vector3(1.0, 0.0, 0.1), "wave", TraderLooks.CREW["cook"])
	person(Vector3(-5.0, y, -14.2), Vector3(1.0, 0.0, 0.0), "stand", TraderLooks.CREW["mechanic"])
	person(Vector3(4.7, y, -13.2), Vector3(-1.0, 0.0, 0.7), "wave", TraderLooks.CREW["roam_a"])
	person(Vector3(4.9, y, -9.4), Vector3(-1.0, 0.0, 0.6), "coffee", TraderLooks.CREW["coffee"])


## The haven's people (the town's coordinates).
func fill_town() -> void:
	_dice.seed = 41
	# The stalls: a keeper in an apron behind each counter, most with someone looking the goods over.
	for side: float in [-1.0, 1.0]:
		for k in STALL_Z.size():
			var keeper := townsman()
			keeper["Vest"] = "apron" if (k + int(side)) % 2 == 0 else "apron_white"
			var soup := side < 0.0 and k == 4   # (the soup kitchen, make_haven.py `kinds`)
			person(Vector3(side * (STALL_X - (0.18 if soup else 0.05)), QUAY, STALL_Z[k] - (0.9 if soup else 0.3)),
				Vector3(-side, 0.0, 0.0), "cook" if soup else "serve", keeper)
			if k % 3 != 2 or side > 0.0:
				person(Vector3(side * 3.75, QUAY, STALL_Z[k] + _dice.randf_range(-0.6, 0.5)),
					Vector3(side, 0.0, _dice.randf_range(-0.25, 0.25)), "browse", townsman())
	# Friends talking at the stalls' ends and by the gate, one with a mug.
	for spot: Array in [[Vector2(3.1, 36.3), 0.4], [Vector2(-3.0, 47.2), 1.9], [Vector2(2.6, 53.2), 1.1]]:
		var mid: Vector2 = spot[0]
		var way := Vector2.from_angle(spot[1]) * 0.55
		person(Vector3(mid.x - way.x, QUAY, mid.y - way.y), Vector3(way.x, 0.0, way.y), "stand", townsman())
		person(Vector3(mid.x + way.x, QUAY, mid.y + way.y), Vector3(-way.x, 0.0, -way.y), "coffee", townsman())
	# Supper in the square.
	for k in TABLES.size():
		var t: Vector2 = TABLES[k]
		person(Vector3(t.x - 0.85, QUAY, t.y - 0.45), Vector3.RIGHT, "eat", townsman())
		person(Vector3(t.x + 0.85, QUAY, t.y + (0.45 if k % 2 == 0 else -0.45)), Vector3.LEFT, "bar" if k % 2 == 0 else "eat", townsman())
	# The gate's watch and the dockers who see you in.
	var watch := TraderLooks.look("guns", 2)
	person(Vector3(-3.1, QUAY, 20.6), Vector3(0.6, 0.0, -1.0), "guard", watch)
	person(Vector3(4.6, QUAY + 5.53, 20.9), Vector3(-0.2, 0.0, -1.0), "wave", TraderLooks.CREW["cards_a"])
	person(Vector3(-5.3, QUAY, 3.4), Vector3(0.5, 0.0, -1.0), "wave", TraderLooks.CREW["mechanic"])
	person(Vector3(5.7, QUAY, 8.4), Vector3(-0.8, 0.0, -1.0), "guard", TraderLooks.look("supplies", 1))
	person(Vector3(6.5, QUAY, 9.4), Vector3(-1.0, 0.0, -0.6), "coffee", townsman())
	# People on their way through, up and down the street (clear of the camera, which walks in at x 0.95).
	for row: Array in [[-2.1, 58.0, 12.0], [1.9, 24.5, 56.0], [2.2, 70.0, 30.0], [-2.3, 31.0, 62.0], [2.6, 47.0, 14.0]]:
		stroll(row[0], row[1], row[2], townsman())


## Someone from the haven, dressed at random from the traders' wardrobe.
func townsman() -> Dictionary:
	var head: String = _pick(HEADS)
	var skin := "pale" if head.contains("pale") else ("tan" if head.contains("tan") else "dark")
	return {"Head": head, "Tash": _pick(["none", "none", "none", "moustache_dark"]) if not head.contains("beard") else "none",
		"Hat": _pick(HATS), "Eyes": _pick(["none", "none", "none", "specs"]), "Mask": "none", "Top": _pick(TOPS), "Vest": _pick(VESTS),
		"Belly": "none", "Pants": _pick(PANTS), "Gloves": "none_" + skin, "Boots": _pick(BOOTS)}


func _pick(from: Array) -> String:
	return from[_dice.randi() % from.size()]


## One person at `at` facing `ahead`, doing `kind` for as long as the scene lasts.
func person(at: Vector3, ahead: Vector3, kind: String, look: Dictionary) -> Dictionary:
	_add("haven_%d" % members.size(), at, -ahead, look)
	var m: Dictionary = members[-1]
	var spot := {"name": m["id"], "kind": kind, "at": at, "turn": atan2(-ahead.x, -ahead.z), "time": Vector2(FOREVER, FOREVER),
		"seat": null, "by": m}
	m.merge({"act": spot, "path": PackedVector3Array(), "props": {}, "settle": 1.0, "wait": FOREVER, "likes": "",
		"chill": members.size() % 2, "stuck": 0.0, "best": INF, "tries": 0})
	(m["model"] as PixelModel).merge_parts()
	return m


## Someone walking along the street from z `from` to z `to`.
func stroll(x: float, from: float, to: float, look: Dictionary) -> void:
	var ahead := Vector3(0.0, 0.0, signf(to - from))
	var m := person(Vector3(x, QUAY, from), ahead, "stand", look)
	(m["act"] as Dictionary)["at"] = Vector3(x, QUAY, to)
	m["path"] = PackedVector3Array([Vector3(x, QUAY + 0.12, to)])   # (paths run a nav cell over the floor: _walk)


## What everyone holds: call once they're all in.
func ready_props() -> void:
	_props()


func _want(m: Dictionary, kind: String, t: float) -> Dictionary:
	var w := super(m, kind, t)
	var pose: BodyPose = m["pose"]
	var model: Node3D = m["model"]
	var sl := model.to_local(pose.joint("ArmL").global_position)
	var sr := model.to_local(pose.joint("ArmR").global_position)
	var chest := (sl + sr) / 2.0
	match kind:
		"wave":   # one arm up high, waving from the elbow
			w["r"] = sr + Vector3(0.16 + 0.13 * sin(t * 6.5), 0.5, -0.12)
			w["pole_r"] = Vector3(1.0, -0.1, 0.1)
			w["neck"] = Vector3(5.0, 0.0, 0.0)
		"guard":   # hands folded at the belt
			w["l"] = Vector3(-0.07, chest.y - 0.5, chest.z - 0.3)
			w["r"] = Vector3(0.07, chest.y - 0.48, chest.z - 0.34)
			w["pole_l"] = Vector3(-1.0, -0.3, 0.5)
			w["pole_r"] = Vector3(1.0, -0.3, 0.5)
		"serve":   # both hands on the counter, now and then holding something out over it
			var offer := smoothstep(0.45, 0.85, sin(t * 0.6))
			w["l"] = Vector3(-0.27, 1.02, chest.z - 0.42)
			w["r"] = Vector3(0.27, 1.02, chest.z - 0.42).lerp(Vector3(0.1, 1.2, chest.z - 0.52), offer)
			w["pole_l"] = Vector3(-1.0, -0.4, 0.6)
			w["pole_r"] = Vector3(1.0, -0.4, 0.6)
			w["spine"] = Vector3(-8.0 - 5.0 * offer, 0.0, 0.0)
			w["neck"] = Vector3(-2.0, 0.0, 0.0)
		"browse":   # leaning in over the goods, picking something up for a look
			var lift := smoothstep(0.1, 0.7, sin(t * 0.8))
			w["r"] = Vector3(0.18, 1.0, chest.z - 0.45).lerp(chest + Vector3(0.12, -0.12, -0.4), lift)
			w["pole_r"] = Vector3(1.0, -0.8, 0.3)
			w["spine"] = Vector3(-10.0 + 6.0 * lift, 0.0, 0.0)
			w["neck"] = Vector3(-16.0 + 6.0 * lift, 0.0, 0.0)
	return w
