extends SceneTree
## Takes the quests' pictures (2027-01-02, owner: "we should make better pictures for the quests"): photos of the real place,
## enemy, gun or things each quest is about, staged in the raid maps in their own light. RecordScreen.PICTURES says which
## quest shows which. One map per run (about a minute each; they can run side by side):
##   xvfb-run -a godot --fixed-fps 30 --audio-driver Dummy --rendering-driver opengl3 -s tools/gen_quest_pictures.gd -- map=old_bloxov|riptide|park [only=scav,bank] [out=/tmp/q]
## Writes assets/textures/quests/<id>.jpg (then run `godot --headless --import`). Frames are drawn only for the photos
## (render_loop_enabled), which needs --fixed-fps.

const OUT := "res://assets/textures/quests/"
const SIZE := Vector2i(384, 288)
## Drawn this much bigger, then shrunk, so thin rails and far edges stay clean.
const SHARPER := 3

## id: {cam: [from, to, fov], lamp: a light by the camera (rooms), people, things, boom}.
## people: [who, [x, y, z], look at, gun, parts]: an enemy's scene name, or "pc:<character>" for one of yours.
## things: item ids laid on a table at `table`; a [id, x, z, turn] puts one where it says.
const STREET := [-83.0, 1.0, -77.0]
## What the ordinary enemies and Bon wear when they're alone in the picture (Bon as on the war table).
const WEARS := {
	"boss": {"Head": "gasmask", "Hat": "none", "Top": "urban", "Vest": "heavy_black", "Pants": "urban", "Gloves": "black", "Boots": "brown"},
	"raider": {"Head": "skull", "Hat": "hood", "Top": "hoodie_black", "Vest": "heavy_olive", "Pants": "olive", "Gloves": "black"},
	"scav": {"Head": "balaclava_olive", "Hat": "ushanka", "Top": "tracksuit_blue", "Vest": "rig_sand"},
	"sniper": {"Head": "balaclava_black", "Hat": "cap_sand", "Top": "woodland", "Vest": "rig_olive"},
}
const SHOTS := {
	"old_bloxov": {
		"town_hall": {"cam": [[-60, 9, -56], [-60, 4.5, -25], 50]},
		"pharmacy": {"cam": [[-70, 4.5, -84], [-77, 3.5, -94], 62]},
		"bank": {"cam": [[-54, 4, -52], [-37, 4, -43], 62]},
		"bank_vault": {"cam": [[-35.6, 2.9, -40.6], [-33.4, 1.6, -36.0], 72], "lamp": 1.6},
		"bunker": {"cam": [[-71.5, -2.2, -23.0], [-73.6, -3.3, -27.0], 72], "lamp": 0.8},
		"school": {"cam": [[-131, 10, -91], [-152, 5, -112], 55]},
		"farm": {"cam": [[157, 6, -131], [143, 4.5, -146], 62]},
		"train": {"cam": [[44, 5, -1], [44, 3.5, 16], 62]},
		"motel": {"cam": [[62, 6, -113], [44, 3, -128], 60]},
		"highway": {"cam": [[178, 4, 141], [167, 2.5, 129], 65], "open": "Highway"},
		"extract": {"cam": [[174.5, 1.6, 136.5], [168, 0.4, 130], 60], "open": "Highway", "people": [["pc:vega", [171.2, -1, 133.0], [167, 0, 129], "ak", []]], "run": true},
		"scav": {"cam": [[-79.9, 2.6, -76.3], [-83, 2.35, -77.1], 42], "people": [["scav", STREET, [-78, 1.5, -76], "ak", []]]},
		"raider": {"cam": [[-79.9, 2.6, -77.8], [-83, 2.35, -76.9], 42], "people": [["raider", STREET, [-78, 1.5, -78], "ak", []]]},
		"bon": {"cam": [[-79.9, 2.6, -77.8], [-83, 2.35, -76.9], 42], "people": [["boss", STREET, [-78, 1.5, -78], "", []]]},
		"crowd": {"cam": [[-78.4, 2.9, -77], [-84, 2.1, -77], 52], "people": [["scav", [-82.4, 1, -78], [-78, 1, -77], "ak", []], ["raider", [-83.4, 1, -76.2], [-78, 1, -77], "ak", []],
			["scav", [-85.2, 1, -79.3], [-78, 1, -77], "shotgun", []], ["scav", [-86, 1, -77], [-78, 1, -77], "smg", []], ["raider", [-86.5, 1, -74.6], [-78, 1, -77], "ak", []]]},
		"pistol": {"cam": [[-80.3, 2.7, -75.6], [-83, 2.35, -77], 42], "people": [["pc:vega", STREET, [-76, 2.3, -79], "pistol", []]]},
		"rifle": {"cam": [[-80.3, 2.7, -79.4], [-82.8, 2.3, -77.2], 44], "people": [["pc:voss", STREET, [-76, 2.3, -75], "ak", ["holo_sight", "foregrip"]]]},
		"shotgun": {"cam": [[-80.3, 2.7, -75.4], [-82.8, 2.3, -77], 44], "people": [["pc:voss", STREET, [-76, 2.3, -79], "shotgun", []]]},
		"grenade": {"cam": [[-77, 2.9, -77], [-85, 2.2, -77], 46], "people": [["scav", [-82.6, 1, -78.6], [-88, 1, -76], "ak", []]], "boom": [-85.5, 1.6, -76]},
		"attachments": {"table": STREET, "things": [["red_dot", -0.22, -0.02, 30], ["scope_4x", 0.06, -0.1, 50], ["suppressor", 0.0, 0.16, 80], ["foregrip", 0.3, 0.04, 20]], "near": 0.95},
		"bandages": {"table": STREET, "things": [["bandage", -0.2, 0.02, 20], ["bandage", 0.02, -0.12, 70], ["bandage", 0.16, 0.08, -30]], "near": 0.85},
		"med_parts": {"table": STREET, "things": [["med_supplies", -0.24, -0.02, 15], ["med_supplies", 0.14, -0.12, -20], ["med_supplies", 0.02, 0.2, 40]], "near": 1.1},
		"armor": {"table": STREET, "things": [["armor_heavy", -0.25, 0.0, 15], ["helmet_good", 0.3, 0.05, -25]], "near": 1.35},
		"guns": {"table": STREET, "things": [["ak", 0.0, -0.26, 98], ["pistol", -0.1, 0.04, 75], ["shotgun", 0.0, 0.3, 93]], "near": 1.35},
		"powder": {"table": STREET, "things": [["gunpowder", -0.24, 0.0, 15], ["gunpowder", 0.04, -0.12, 50], ["gunpowder", 0.2, 0.12, -20]], "near": 0.95},
		"fuel": {"table": STREET, "things": [["fuel_can", -0.34, 0.0, 25], ["fuel_can", 0.04, -0.14, -10], ["fuel_can", 0.36, 0.06, 40]], "near": 1.45},
		"scrap": {"table": STREET, "things": [["scrap", -0.28, 0.0, 15], ["scrap", 0.05, -0.16, 70], ["scrap", 0.24, 0.1, -30], ["scrap", -0.04, 0.2, 110]], "near": 1.15},
		"batteries": {"table": STREET, "things": [["battery", -0.2, 0.02, 20], ["battery", 0.2, -0.06, -15]], "near": 1.1},
		"cash": {"table": STREET, "things": [["cash", -0.2, 0.02, 20], ["cash", 0.02, -0.12, 65], ["cash", 0.17, 0.08, -25]], "near": 0.85},
		"haul": {"table": STREET, "things": [["gold_bar", -0.3, 0.06, 20], ["cash", 0.0, 0.16, 65], ["gold_watch", 0.24, 0.14, 0], ["backpack_medium", 0.02, -0.25, 10], ["cash", -0.1, 0.02, -20]], "near": 1.25},
		"reports": {"table": STREET, "things": [["intel_novarra", -0.16, 0.0, 20], ["intel_novarra", 0.18, 0.02, -15]], "near": 0.9},
		"orders": {"table": STREET, "things": [["intel_exion", 0.0, 0.0, 12]], "near": 0.7},
		"dog_tags": {"table": STREET, "things": [["dog_tag", -0.13, 0.0, 20], ["dog_tag", 0.03, -0.07, 70], ["dog_tag", 0.13, 0.07, -25]], "near": 0.6},
	},
	"riptide": {
		"lighthouse": {"cam": [[-26, 9, -158], [-62, 13, -158], 60]},
		"impound": {"cam": [[-95.5, 7.9, -26.0], [-93.4, 6.7, -29.2], 72], "lamp": 1.2},
		"hold": {"cam": [[39.6, -2.1, -26.6], [36.2, -3.2, -23.8], 75], "lamp": 1.5},
		"lab": {"cam": [[40.4, -16.2, 60.0], [36.0, -16.9, 58.0], 78], "lamp": 1.8},
		"sick_bay": {"cam": [[45.6, 5.8, 77.2], [45.0, 5.0, 74.0], 72], "lamp": 1.2},
		"ship_bridge": {"cam": [[14, 20, 124], [38, 12, 100], 60]},
		"lab_armory": {"cam": [[62.0, -16.3, -51.0], [65.2, -17.0, -51.0], 75], "lamp": 0.8},
		"moon_pool": {"cam": [[39.5, 7, -7.5], [48, 1.5, 1], 68]},
		"pilot_boat": {"cam": [[64, 9, -134], [64, 5, -112], 60]},
		"raijin": {"cam": [[47.9, -15.9, -44.3], [44.6, -16.1, -43.4], 46], "lamp": 0.9, "people": [["boss_raijin", [44.6, -18, -43.4], [49, -16, -44.5], "", []]]},
		"ace": {"cam": [[51.4, 5.7, -43.0], [48.2, 5.4, -42], 46], "people": [["boss_ace", [48, 4, -42], [53, 5, -43.5], "", []]]},
		"smg": {"cam": [[51.0, 5.8, -44.0], [48.2, 5.35, -42], 44], "people": [["pc:vega", [48, 4, -42], [54, 5.3, -40], "smg", []]]},
		"quiet": {"cam": [[51.0, 5.8, -40.2], [48.3, 5.35, -42], 44], "people": [["pc:voss", [48, 4, -42], [54, 5.3, -44], "ak", ["suppressor", "red_dot"]]]},
	},
	"park": {
		"arcade": {"cam": [[-80, 2.8, 53], [-90, 2.5, 62], 50]},
		"sky_wheel": {"cam": [[82, 16, -35], [106, 17, -11], 66]},
		"haunted": {"cam": [[-149, 7, 17], [-131, 4.5, 36], 64]},
		"lift_hill": {"cam": [[-117, 14, -96], [-117, 14, -133], 58]},
		"works": {"cam": [[-18, -6.0, -60.5], [-30, -6.6, -65], 68], "lamp": 1.4},
		"count_room": {"cam": [[-8.4, -6.1, -76.0], [-5.0, -7.1, -76.0], 75], "lamp": 1.1},
		"drop_tower": {"cam": [[33, 13, -62], [0, 27, -97], 62]},
		"monorail": {"cam": [[-144, 9.5, -91], [-144, 8, -106], 60]},
		"flume": {"cam": [[174, 5, 127], [162, 0.5, 115], 58]},
		"volt": {"cam": [[1.6, 2.1, 12.0], [-1.6, 1.75, 10.6], 46], "people": [["boss_volt", [-1.6, 1, 10.6], [4, 1.5, 12.6], "", []]]},
		"sniper": {"cam": [[-2.3, 43.9, -90.6], [0, 43.45, -89.1], 50], "people": [["sniper", [0, 42, -89.1], [-6, 42.5, -87.8], "", []]]},
		"sniper_rifle": {"cam": [[2.3, 43.9, -90.6], [0, 43.4, -89.1], 50], "people": [["pc:vega", [0, 42, -89.1], [7, 42.5, -87.5], "sniper", ["scope_4x"]]]},
		"far": {"cam": [[-2.4, 44.1, -89.9], [1.0, 42.9, -87.4], 56], "people": [["pc:voss", [0, 42, -89.0], [5, 39, -70], "talon", ["scope_8x"]]]},
	},
}

var main: Node
var camera: Camera3D
var out := OUT
var _clock := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := "old_bloxov"
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="):
			map = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("out="):
			out = a.substr(4) + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = SIZE * SHARPER
	RenderingServer.render_loop_enabled = false
	RaidMap.scene_path = "res://scenes/maps/%s.tscn" % map
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30:
		await process_frame
	paused = false
	main.get_node("EnemySpawner").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	for layer in main.get_children():
		if layer is CanvasLayer:
			(layer as CanvasLayer).visible = false
	var player := main.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(0, -300, 0)
	GameSettings.graphics = GameSettings.HIGH
	GameSettings.apply_graphics()
	for zone in get_nodes_in_group("extracts"):
		zone.process_mode = Node.PROCESS_MODE_DISABLED
		(zone.get_node("Beam") as Node3D).visible = false
	camera = Camera3D.new()
	camera.far = 500.0
	main.add_child(camera)
	camera.make_current()
	for id: String in SHOTS[map]:
		if only.is_empty() or only.has(id):
			await _shoot(id, SHOTS[map][id])
	quit()


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## The floor under (or just over) a spot.
func _floor(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 4.0, 1)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit["position"] if not hit.is_empty() else at


func _shoot(id: String, shot: Dictionary) -> void:
	var made: Array[Node] = []
	var mates: Array = []
	if shot.has("table"):
		var top := _floor(_v(shot["table"])) + Vector3.UP * 0.9
		made.append(_table(top))
		for thing: Array in shot["things"]:
			made.append(GroundItem.lay(main, top + Vector3(thing[1], 0, thing[2]), ItemStack.new(thing[0]), deg_to_rad(thing[3])))
		var near: float = shot["near"]
		camera.fov = 40.0
		camera.look_at_from_position(top + Vector3(0.1, 0.62, 0.9) * near, top + Vector3(0, 0.07, 0))
	else:
		var cam: Array = shot["cam"]
		camera.fov = cam[2]
		camera.look_at_from_position(_v(cam[0]), _v(cam[1]))
	if shot.has("lamp"):
		var lamp := OmniLight3D.new()
		lamp.omni_range = 9.0
		lamp.light_energy = shot["lamp"]
		lamp.light_color = Color(1.0, 0.9, 0.75)
		camera.add_child(lamp)
		lamp.position = Vector3(0.8, 0.7, 0.2)
		made.append(lamp)
	for zone in get_nodes_in_group("extracts"):
		(zone.get_node("Beam") as Node3D).visible = String(zone.name) == shot.get("open", "")
	for person: Array in shot.get("people", []):
		var at := _floor(_v(person[1]))
		var to := _v(person[2]) - at
		var yaw := atan2(-to.x, -to.z)
		var who: String = person[0]
		if who.begins_with("pc:"):
			var mate := (load("res://scenes/remote_player.tscn") as PackedScene).instantiate()
			PlayableModels.replace(mate, who.substr(3), "")
			mate.teammate = true
			mate.gear = ["armor_heavy", "helmet_good", "backpack_medium"]
			main.add_child(mate)
			mate.set_process(false)
			if not (person[4] as Array).is_empty():
				var parts := {}
				for part: String in person[4]:
					parts[ItemDB.attachment_slot_for(person[3], part)] = part
				mate.gun_parts = [person[3], parts]
			var flags: int = Hitbox.FLAG_ARMED | AILoadouts.NET_GUNS.find(person[3]) << Hitbox.GUN_SHIFT
			flags |= Hitbox.FLAG_SPRINT if shot.get("run", false) else Hitbox.FLAG_AIM
			mates.append([mate, at, yaw, flags])
			made.append(mate)
			continue
		var enemy := (load("res://scenes/%s.tscn" % who) as PackedScene).instantiate() as Node3D
		if person[3] != "":
			enemy.set("loadout", person[3])
		main.add_child(enemy)
		enemy.global_position = at + Vector3.UP * 0.05
		enemy.rotation.y = yaw
		if enemy.get("fixed_outfit").is_empty():   # (the same clothes every run)
			(enemy.get("model") as PixelModel).pick_outfit_seeded(1 + roundi(at.x * 7.0 + at.z), WEARS.get(who if (shot["people"] as Array).size() == 1 else "", {}))
		made.append(enemy)
	for i in 20:   # (bodies settle into their pose; a runner gets going)
		_clock += 1.0 / 30.0
		for mate: Array in mates:
			var where: Vector3 = mate[1]
			if shot.get("run", false):
				where += Vector3(-sin(mate[2]), 0, -cos(mate[2])) * (i - 20) * 0.2
			mate[0].push_state([where, mate[2], 0.0, 0.0, mate[3]], _clock)
			mate[0].update_view(_clock - 0.0001, 1.0 / 30.0)
		for person in made:
			if person.is_in_group("enemies") and i >= 2:
				person.process_mode = Node.PROCESS_MODE_DISABLED
				if person.get("body_pose") != null:   # (gun up, as in a fight)
					person.body_pose.aim = 1.0
					person.body_pose.update(1.0 / 30.0)
					person.model.process_mode = Node.PROCESS_MODE_ALWAYS   # (its one skinned mesh follows the pose)
		if shot.has("boom") and i == 13:
			var grenade: Node3D = load("res://scripts/grenade.gd").call("spawn", main, _v(shot["boom"]), Vector3.ZERO, false)
			grenade.global_position = _v(shot["boom"])
			grenade.call("explode")
		RenderingServer.render_loop_enabled = i >= 17
		await process_frame
	var picture := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	picture.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	picture.save_jpg(out + id + ".jpg", 0.93)
	print("saved ", out, id)
	for node in made:
		node.queue_free()
	await process_frame


## A plank table with its top's middle at `top`.
func _table(top: Vector3) -> Node3D:
	var table := Node3D.new()
	main.add_child(table)
	table.global_position = top
	for i in 7:
		var plank := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.9, 0.05, 0.19)
		plank.mesh = box
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("7d5532").lerp(Color("5e3c22"), [0.1, 0.7, 0.35, 0.9, 0.2, 0.6, 0.0][i])
		paint.roughness = 0.95
		plank.material_override = paint
		plank.position = Vector3(0.03 * (i % 3), -0.025, (i - 3) * 0.2)
		table.add_child(plank)
	return table
