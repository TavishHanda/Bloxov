class_name MapHUD
extends Control
## The map (0.10.2, owner): M opens it over the raid (you keep moving; M again closes it). It shows the map from
## above with the names of places, the extracts open for you this raid, your teammates and you (an arrow pointing
## where you look). It's the only place extracts show now: no tags or list on screen (owner).
## The map's look comes from the map scene's `minimap` metadata (written by its generator, e.g.
## tools/gen_old_bloxov.py; RaidMap copies it onto the raid scene). Without it (the test map) only the extracts,
## teammates and you are drawn.

const GRASS := Color("3d5232")
const YARD := Color("57543c")
const TREES := Color("2c4224")
const ROAD := Color("8a8a84")
const WATER := Color("4f7fa6")
const RAIL := Color("6b4a2f")
const BUILDING := Color("b9b3a3")
const BUILDING_EDGE := Color("1e2125")
const YOU := Color("f4c430")
## Floors: the map is a flat picture, so places stacked on top of each other get help. A marker well above or below you
## (more than HINT_DY m) gets a little up or down arrow, and where a map has underground places (LAYERS, by map name) the
## map turns into the floor plan of the one you're in (0.41.24, owner: in The Works you only saw the map of outside), as big
## as fits; what's outside it (extracts, teammates) sits on the edge, on the side it's on. Each layer (map metres):
## name;
##   rect: x0, z0, x1, z1; y0/y1: the heights you're in it between; start/bottom: for its floor plan's tool (somewhere you
##   can stand, and how deep to look); labels: its rooms; ups: its stairs up, and what they come up in ("" = the next deck).
const HINT_DY := 3.5
const LAYERS := {
	"Bloxov Frontlines": [{"name": "BUNKER", "rect": [80.0, 147.0, 132.0, 163.0], "y0": -40.0, "y1": -1.2,
		"start": [[90.0, 160.0], [116.0, 160.5]],
		"labels": [["VAULTS", 115.5, 151.0], ["CORRIDOR", 115.5, 160.5]], "ups": [["TOWN HALL", 87.5, 153.2]]}],
	# Riptide's ship (x 210..246, z 76..290 here): the hold (floor -4), the engine room deck (-8) and Site Zero's two
	# decks (-12.25, -18.25). Room names as in tools/gen_riptide.py.
	"Riptide": [
		{"name": "CARGO HOLD", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -6.0, "y1": -1.5,
			"start": [[228.0, 120.0], [213.0, 150.0], [228.0, 220.0], [220.0, 266.0]],
			"labels": [["CARGO HOLD", 228.0, 150.0], ["WORKSHOPS", 232.0, 270.0]], "ups": [["DECK", 244.0, 243.0], ["DECK", 212.0, 131.0], ["", 229.0, 98.0], ["", 238.0, 264.0]]},
		{"name": "ENGINE ROOM DECK", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -10.0, "y1": -6.0,
			"start": [[236.0, 100.0], [228.0, 160.0], [228.0, 250.0]],
			"labels": [["PUMP ROOM", 228.0, 108.0], ["ENGINE ROOM", 228.0, 250.0], ["SUB BAY POWER", 236.0, 278.0]], "ups": [["", 229.0, 98.0], ["", 238.0, 264.0]]},
		{"name": "SITE ZERO UPPER DECK", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -15.5, "y1": -10.0,
			"start": [[228.0, 195.0], [228.0, 120.0], [242.0, 148.0], [242.0, 164.0], [225.0, 270.0]],
			"labels": [["SERVICE DECK", 228.0, 120.0], ["OFFICES", 242.0, 148.0], ["DIRECTOR", 242.0, 164.0],
				["DOCK", 228.0, 195.0], ["OBSERVATION", 228.0, 211.0], ["STORES", 225.0, 270.0]], "ups": [["", 238.0, 263.0]]},
		{"name": "SITE ZERO", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -60.0, "y1": -15.5, "bottom": -20.0,
			"start": [[227.0, 153.5], [234.0, 185.0], [213.0, 230.0], [227.0, 261.0]],
			"labels": [["INTAKE", 221.0, 113.0], ["DECON", 218.0, 129.0], ["MAIN LAB", 224.0, 160.0], ["CLEANROOM", 223.0, 146.0],
				["HUB", 228.0, 174.0], ["BREAK ROOM", 242.0, 180.0], ["HOLDING", 228.0, 201.0], ["MED BAY", 242.0, 201.0],
				["RECEIVING", 213.0, 210.0], ["INCUBATION HALL", 228.0, 230.0], ["CONTROL ROOM", 227.0, 256.0],
				["QUARTERS", 213.0, 264.0], ["POWER", 242.0, 252.0], ["SERVERS", 235.0, 276.0]], "ups": [["", 228.0, 99.0], ["", 236.0, 264.0]]},
	],
	# The park's underground (0.40.92): the rooms and stairs of tools/gen_park.py staff_tunnel().
	"The Park": [{"name": "THE WORKS", "rect": [98.0, 20.0, 200.0, 164.0], "y0": -12.0, "y1": -1.5,
		"start": [[140.0, 100.0], [145.0, 158.0]],
		"labels": [["EXIT HALL", 138.0, 33.0], ["CONTROL ROOM", 165.0, 58.0], ["PUMPS", 153.0, 70.0],
			["MACHINE HALL", 147.0, 101.0], ["WINCH ROOM", 184.0, 72.5], ["COSTUMES", 113.0, 124.0],
			["BREAK ROOM", 148.0, 138.0], ["LOCKERS", 144.0, 157.0]],
		"ups": [["THE HUB", 163.0, 153.0], ["COASTER", 107.5, 131.5], ["DROP TOWER", 178.0, 83.0]]}],
}
const EARTH := Color("23211c")
const LAYER_TINT := Color("c9b27a")
## Each layer's floor plan (tools/gen_floor_plans.gd draws them from the map's own collision).
const PLANS := "res://assets/textures/floor_plans/%s.png"
## Map metres shown when the raid has no map data (the test map).
const FALLBACK_SIZE := 140.0

var player: Player
var raid: Raid
## Your and your teammates' pings (set by the HUD).
var pings: PingHUD
## The map's drawing data (see the generator): size/offset (metres), buildings, yards, woods, roads, water, rail,
## labels, relief (ground heights on a grid, 0.11.17 hills).
var data := {}
## The hills, shaded (lit from the north-west, hilltops lighter), drawn under everything else. Null without relief.
var _relief: ImageTexture
## Layer name -> its floor plan, once it has been drawn.
var _plans := {}


func _init(owner_player: Player, owner_raid: Raid) -> void:
	player = owner_player
	raid = owner_raid
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := raid.get_parent()
	if root != null:
		data = root.get_meta("minimap", {})
	_relief = _shade_relief(data.get("relief", PackedFloat32Array()), int(data.get("relief_cells", 0)))


## A small picture of the hills from `heights` (cells x cells, row by row from the north-west corner).
static func _shade_relief(heights: PackedFloat32Array, cells: int) -> ImageTexture:
	if cells < 2 or heights.size() != cells * cells:
		return null
	var image := Image.create(cells, cells, false, Image.FORMAT_RGBA8)
	var light := Vector3(-1.0, 1.4, -1.0).normalized()
	var at := func(i: int, j: int) -> float: return heights[clampi(j, 0, cells - 1) * cells + clampi(i, 0, cells - 1)]
	for j in cells:
		for i in cells:
			var normal := Vector3(at.call(i - 1, j) - at.call(i + 1, j), 2.0, at.call(i, j - 1) - at.call(i, j + 1)).normalized()
			var lit := clampf((normal.dot(light) - light.y) * 1.6, -0.12, 0.12) + clampf(at.call(i, j) * 0.008, -0.03, 0.06)
			var shade := GRASS.lightened(lit) if lit > 0.0 else GRASS.darkened(-lit)
			image.set_pixel(i, j, shade)
	return ImageTexture.create_from_image(image)


## M: open the map, or close it.
func toggle() -> void:
	visible = not visible


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Map size and the world position of its top-left corner (metres).
func _size() -> float:
	return float(data.get("size", FALLBACK_SIZE))


func _offset() -> float:
	return float(data.get("offset", -FALLBACK_SIZE * 0.5))


## The part of the map on show (map metres): all of it, or the square round the underground place you're in.
func view_rect(layer: Dictionary) -> Rect2:
	if layer.is_empty():
		return Rect2(0, 0, _size(), _size())
	var r: Array = layer["rect"]
	var side := maxf(r[2] - r[0], r[3] - r[1]) + 8.0
	return Rect2((r[0] + r[2] - side) * 0.5, (r[1] + r[3] - side) * 0.5, side, side)


## The underground place you're in now, or {}.
func my_layer() -> Dictionary:
	return layer_at(player.global_position) if is_instance_valid(player) and player.is_inside_tree() else {}


## The open extracts, as the map shows them: [{name, at (world x, z)}].
func open_extracts() -> Array:
	var result := []
	for zone in raid.get_extracts():
		if zone.is_open:
			result.append({"name": zone.extract_name, "at": Vector2(zone.global_position.x, zone.global_position.z),
				"y": zone.global_position.y})
	return result


## The underground place (a LAYERS entry) a spot in the world is in, or {} on the surface. `world` is x, y, z.
func layer_at(world: Vector3) -> Dictionary:
	var map_name: String = raid.get_parent().get_meta("map_name", "") if raid.get_parent() != null else ""
	var layers: Array = data.get("layers", LAYERS.get(map_name, []))
	var at := Vector2(world.x - _offset(), world.z - _offset())
	for layer: Dictionary in layers:
		var r: Array = layer["rect"]
		if at.x >= r[0] and at.x <= r[2] and at.y >= r[1] and at.y <= r[3] and world.y >= layer["y0"] and world.y < layer["y1"]:
			return layer
	return {}


## A layer's name as a file name ("THE WORKS" -> "the_works").
static func plan_id(layer: Dictionary) -> String:
	return String(layer["name"]).to_lower().replace(" ", "_")


## 1 if something at height `y` is well above you, -1 well below, else 0.
static func vertical_hint(y: float, my_y: float) -> int:
	if y - my_y > HINT_DY:
		return 1
	return -1 if my_y - y > HINT_DY else 0


## A small up or down arrow beside a marker.
func _draw_hint(at: Vector2, hint: int, colour: Color) -> void:
	if hint == 0:
		return
	var tip := at + Vector2(0, -9.0 * hint)
	var tri := PackedVector2Array([tip, tip + Vector2(-4, 5.0 * hint), tip + Vector2(4, 5.0 * hint)])
	draw_colored_polygon(tri, colour)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color.BLACK, 1.0)


## Where the map is drawn on screen (a square, as big as fits).
func map_rect() -> Rect2:
	# (its frame clear of the raid timer at the top and the hotbar at the bottom, the held gun's raised slot too; the
	# hotbar is bigger on phones)
	var top := 60.0
	var bottom := size.y - 18.0 - (HotbarHUD.SLOT_SIZE.y + HotbarHUD.RISE) * TouchControls.size_boost() - 6.0
	var side := floorf(minf(size.x - 80.0, bottom - top - 48.0))
	return Rect2(Vector2((size.x - side) * 0.5, top + 38.0).round(), Vector2(side, side))


func _draw() -> void:
	var rect := map_rect()
	var mine := my_layer()
	var view := view_rect(mine)
	var scale := rect.size.x / view.size.x
	var to_screen := func(p: Vector2) -> Vector2: return rect.position + (p - view.position) * scale
	# (whatever is outside the part on show stays on its edge)
	var world_to_screen := func(p: Vector2) -> Vector2:
		var at: Vector2 = to_screen.call(p - Vector2(_offset(), _offset()))
		return at.clamp(rect.position + Vector2(8, 44), rect.end - Vector2(8, 8)) if not mine.is_empty() else at
	# Frame: a plate with the title and the M key cap.
	var frame := rect.grow(10).grow_side(SIDE_TOP, 28)
	HudStyle.draw_plate(self, frame)
	var title: String = raid.get_parent().get_meta("map_name", "MAP").to_upper() if raid.get_parent() != null else "MAP"
	HudStyle.draw_label(self, title, frame.position + Vector2(12, HudStyle.centered_baseline(19, 8, HudStyle.label_font())), HudStyle.INK_DIM)
	var cap := Keybinds.cap("map")
	var cap_w := HudStyle.keycap_width(cap, 18)
	HudStyle.draw_keycap(self, Rect2(frame.position + Vector2(frame.size.x - 12 - cap_w, 10), Vector2(cap_w, 18)), cap)
	if mine.is_empty():
		_draw_surface(rect, to_screen, scale)
		_draw_inside_jobs(rect, world_to_screen, scale)
	else:
		_draw_below(mine, rect, to_screen, scale)
	_draw_markers(rect, mine, world_to_screen)


## The map from above.
func _draw_surface(rect: Rect2, to_screen: Callable, scale: float) -> void:
	draw_rect(rect, GRASS)
	if _relief != null:
		draw_texture_rect(_relief, rect, false)
	var yards: PackedFloat32Array = data.get("yards", PackedFloat32Array())
	for i in range(0, yards.size() - 3, 4):
		draw_rect(Rect2(to_screen.call(Vector2(yards[i], yards[i + 1])), Vector2(yards[i + 2] - yards[i], yards[i + 3] - yards[i + 1]) * scale), YARD)
	var woods: PackedFloat32Array = data.get("woods", PackedFloat32Array())
	for i in range(0, woods.size() - 2, 3):
		draw_circle(to_screen.call(Vector2(woods[i], woods[i + 1])), (woods[i + 2] + 3.0) * scale, TREES)
	# Open water (0.35.2, Riptide's sea): flat rectangles, so it ends square at the map's edge. A wide water line's
	# round ends bulged out past the frame.
	var seas: PackedFloat32Array = data.get("seas", PackedFloat32Array())
	for i in range(0, seas.size() - 3, 4):
		draw_rect(Rect2(to_screen.call(Vector2(seas[i], seas[i + 1])), Vector2(seas[i + 2] - seas[i], seas[i + 3] - seas[i + 1]) * scale), WATER)
	_draw_lines(data.get("water", []), data.get("water_widths", PackedFloat32Array()), WATER, to_screen, scale)
	var rail: PackedVector2Array = data.get("rail", PackedVector2Array())
	if rail.size() >= 2:
		draw_line(to_screen.call(rail[0]), to_screen.call(rail[1]), RAIL, maxf(2.0, 2.0 * scale))
	_draw_lines(data.get("roads", []), data.get("road_widths", PackedFloat32Array()), ROAD, to_screen, scale)
	var buildings: PackedFloat32Array = data.get("buildings", PackedFloat32Array())
	for i in range(0, buildings.size() - 3, 4):
		var b := Rect2(to_screen.call(Vector2(buildings[i], buildings[i + 1])), Vector2(buildings[i + 2] - buildings[i], buildings[i + 3] - buildings[i + 1]) * scale)
		draw_rect(b, BUILDING)
		draw_rect(b, BUILDING_EDGE, false, 1.0)
	for label: Array in data.get("labels", []):
		var at: Vector2 = to_screen.call(Vector2(label[1], label[2]))
		if int(label[3]) == 1:
			var w := HudStyle.text_width(label[0], 20)
			HudStyle.draw_text(self, label[0], (at - Vector2(w * 0.5, -6)).round(), 20, HudStyle.INK_DIM)
		else:
			var w := HudStyle.text_width(label[0], 8, HudStyle.label_font())
			HudStyle.draw_label(self, label[0], (at - Vector2(w * 0.5, -3)).round(), HudStyle.INK)


## Inside jobs (0.43.21): a "?" ring round where the open one is, and the names of the places you've found.
func _draw_inside_jobs(rect: Rect2, world_to_screen: Callable, scale: float) -> void:
	for id in Quests.inside_jobs_of(Quests.raid_map):
		if not Profile.quests_done.has(id):
			continue
		for spot: Array in Quests.LIST[id]["spots"]:
			if spot[3] != "":
				_draw_name(spot[3], world_to_screen.call(Vector2(spot[0], spot[1])) + Vector2(0, 12), HudStyle.HAZARD, rect)
	var job := Quests.current_inside_job(Quests.raid_map)
	if job == "":
		return
	for spot: Array in Quests.LIST[job]["spots"]:
		var at: Vector2 = world_to_screen.call(Vector2(spot[0], spot[1]))
		var r := maxf(float(spot[2]) * scale, 14.0)
		draw_circle(at, r, Color(HudStyle.HAZARD, 0.16))
		draw_arc(at, r, 0.0, TAU, 40, Color.BLACK, 4.0)
		draw_arc(at, r, 0.0, TAU, 40, HudStyle.HAZARD, 2.0)
		var w := HudStyle.text_width("?", 30)
		HudStyle.draw_text(self, "?", (at + Vector2(-w * 0.5, 10)).round(), 30, HudStyle.HAZARD)
	_draw_name("INSIDE JOB: " + String(Quests.LIST[job]["name"]).to_upper(), Vector2(rect.get_center().x, rect.end.y - 12), HudStyle.HAZARD, rect)


## Underground: the floor plan of the place you're in, its rooms' names and its stairs up.
func _draw_below(layer: Dictionary, rect: Rect2, to_screen: Callable, scale: float) -> void:
	draw_rect(rect, EARTH)
	var step := 10.0 * scale   # (a grid line every 10 m)
	var line := rect.position + Vector2(step, step)
	while line.x < rect.end.x:
		draw_line(Vector2(line.x, rect.position.y), Vector2(line.x, rect.end.y), Color(LAYER_TINT, 0.06), 1.0)
		draw_line(Vector2(rect.position.x, line.y), Vector2(rect.end.x, line.y), Color(LAYER_TINT, 0.06), 1.0)
		line += Vector2(step, step)
	var r: Array = layer["rect"]
	var place := Rect2(to_screen.call(Vector2(r[0], r[1])), Vector2(r[2] - r[0], r[3] - r[1]) * scale)
	if not _plans.has(layer["name"]):   # (kept: a picture that's let go is gone before it's drawn)
		var path := PLANS % plan_id(layer)
		_plans[layer["name"]] = load(path) if ResourceLoader.exists(path) else null
	if _plans[layer["name"]] != null:
		draw_texture_rect(_plans[layer["name"]], place, false)
	else:
		draw_rect(place, Color(LAYER_TINT, 0.28))
	for stairs: Array in layer.get("ups", []):
		var at: Vector2 = to_screen.call(Vector2(stairs[1], stairs[2]))
		draw_rect(Rect2(at - Vector2(9, 8), Vector2(18, 16)), Color.BLACK)
		draw_rect(Rect2(at - Vector2(8, 7), Vector2(16, 14)), HudStyle.HAZARD)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(-5, 4), at + Vector2(5, 4)]), Color.BLACK)
		if stairs[0] != "":
			_draw_name("UP: " + String(stairs[0]), at + Vector2(0, 20), HudStyle.HAZARD, rect)
	if place.size.x > place.size.y * 0.4:
		for label: Array in layer.get("labels", []):
			_draw_name(label[0], to_screen.call(Vector2(label[1], label[2])), HudStyle.INK, rect)
	else:
		_draw_side_names(layer, place, rect, to_screen)
	var tag := "BELOW: " + String(layer["name"])
	var tag_w := HudStyle.text_width(tag, 8, HudStyle.label_font())
	HudStyle.draw_label(self, tag, Vector2(rect.get_center().x - tag_w * 0.5,
		rect.position.y - 38.0 + HudStyle.centered_baseline(19, 8, HudStyle.label_font())).round(), LAYER_TINT)


## A long thin place (the ship's decks) has no room for its names: they stand beside it, each with a line to its room.
func _draw_side_names(layer: Dictionary, place: Rect2, rect: Rect2, to_screen: Callable) -> void:
	var names: Array = layer.get("labels", []).duplicate()
	names.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	var last := [-INF, -INF]   # (the lowest name on each side so far)
	for label: Array in names:
		var room: Vector2 = to_screen.call(Vector2(label[1], label[2]))
		var side := 0 if room.x < place.get_center().x or (absf(room.x - place.get_center().x) < 2.0 and last[0] <= last[1]) else 1
		var y := maxf(room.y, last[side] + 16.0)
		last[side] = y
		var w := HudStyle.text_width(label[0], 8, HudStyle.label_font())
		var x := place.position.x - 24.0 if side == 0 else place.end.x + 24.0
		draw_line(room, Vector2(x, y), Color(HudStyle.INK, 0.5), 1.0)
		draw_rect(Rect2(room - Vector2(2, 2), Vector2(4, 4)), HudStyle.INK)
		_draw_name(label[0], Vector2(x + (-w * 0.5 - 4.0 if side == 0 else w * 0.5 + 4.0), y), HudStyle.INK, rect)


## A small name centred on `at`, on a dark plate, kept inside the map.
func _draw_name(text: String, at: Vector2, colour: Color, rect: Rect2) -> void:
	var w := HudStyle.text_width(text, 8, HudStyle.label_font())
	var plate := Rect2((at - Vector2(w * 0.5 + 4, 7)).round(), Vector2(w + 8, 13))
	plate.position = plate.position.clamp(rect.position, rect.end - plate.size)
	draw_rect(plate, Color(0.05, 0.05, 0.06, 0.8))
	HudStyle.draw_label(self, text, plate.position + Vector2(4, 10), colour)


## Extracts, teammates and you, over whichever map is showing.
func _draw_markers(rect: Rect2, mine: Dictionary, world_to_screen: Callable) -> void:
	var my_y := player.global_position.y if is_instance_valid(player) and player.is_inside_tree() else 0.0
	# Extracts open for you: a green flag and the name.
	var flag := HudStyle.icon_size(HudStyle.FLAG, 2)
	for extract: Dictionary in open_extracts():
		var at: Vector2 = world_to_screen.call(extract["at"])
		HudStyle.draw_icon(self, HudStyle.FLAG, (at - Vector2(1, flag.y)).round(), 2, HudStyle.EXTRACT)
		var name_w := HudStyle.text_width(extract["name"], 20)
		var x := clampf(at.x - name_w * 0.5, rect.position.x + 2, rect.end.x - name_w - 2)
		HudStyle.draw_text(self, extract["name"], Vector2(roundf(x), roundf(at.y - flag.y - 4)), 20, HudStyle.EXTRACT)
		_draw_hint(at + Vector2(10, -flag.y * 0.5 + 4), vertical_hint(extract["y"], my_y), HudStyle.EXTRACT)
	# Teammates (their name tags' spots): a green dot and the name.
	for node in RaidScope.nodes(self, Effects.WORLD_LABELS):
		var spot := node as Node3D
		if spot == null or not spot.is_inside_tree() or spot.get_meta("label_kind", "name") != "name":
			continue
		var at: Vector2 = world_to_screen.call(Vector2(spot.global_position.x, spot.global_position.z))
		# (the tag floats 2.25 m over their feet)
		var feet := spot.global_position - Vector3(0, 2.25, 0)
		var other_floor := not mine.is_empty() and layer_at(feet) != mine or mine.is_empty() and not layer_at(feet).is_empty()
		var colour := Color(WorldLabelsHUD.TEAMMATE, 0.45) if other_floor else WorldLabelsHUD.TEAMMATE
		draw_circle(at, 4.0, Color.BLACK)
		draw_circle(at, 3.0, colour)
		HudStyle.draw_label(self, String(spot.get_meta("label_text", "")), (at + Vector2(6, 3)).round(), colour)
		_draw_hint(at + Vector2(0, 0), vertical_hint(feet.y, my_y), colour)
	# Pings: the same shapes as in the raid, small.
	if pings != null:
		for mark in pings.marks:
			var pos: Vector3 = mark["pos"]
			var at: Vector2 = world_to_screen.call(Vector2(pos.x, pos.z))
			PingHUD.draw_shape(self, mark["kind"], at.clamp(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8)), 5.0, PingHUD.COLOURS[mark["kind"]])
	# You: an arrow pointing where you look.
	if is_instance_valid(player) and player.is_inside_tree():
		var at: Vector2 = world_to_screen.call(Vector2(player.global_position.x, player.global_position.z))
		var forward := -player.global_basis.z
		var dir := Vector2(forward.x, forward.z).normalized() if Vector2(forward.x, forward.z).length() > 0.01 else Vector2.UP
		var side := Vector2(-dir.y, dir.x)
		var arrow := PackedVector2Array([at + dir * 9.0, at - dir * 6.0 + side * 6.0, at - dir * 3.0, at - dir * 6.0 - side * 6.0])
		var outline := PackedVector2Array(arrow)
		outline.append(arrow[0])
		draw_colored_polygon(arrow, YOU)
		draw_polyline(outline, Color.BLACK, 1.5)


func _draw_lines(items: Array, widths: PackedFloat32Array, colour: Color, to_screen: Callable, scale: float) -> void:
	for i in items.size():
		var points: PackedVector2Array = items[i]
		var screen := PackedVector2Array()
		for p in points:
			screen.append(to_screen.call(p))
		var width := (widths[i] if i < widths.size() else 4.0) * scale
		draw_polyline(screen, colour, maxf(width, 2.0))
		for p in [screen[0], screen[screen.size() - 1]]:   # round the ends so joins don't show gaps
			draw_circle(p, maxf(width, 2.0) * 0.5, colour)
