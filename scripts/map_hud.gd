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
## map shows the one you're in: everything else dims, that place lights up, and a teammate on another floor is dim.
## Each layer: name, rect (x0, z0, x1, z1 in map metres) and the heights you're in it between (y0 up to y1).
const HINT_DY := 3.5
const LAYERS := {
	"Bloxov Frontlines": [{"name": "BUNKER", "rect": [80.0, 147.0, 132.0, 163.0], "y0": -40.0, "y1": -1.2}],
	# Riptide's ship (x 210..246, z 76..290 here): the hold (floor -4), the engine room deck (-8) and Site Zero (-12, -18).
	"Riptide": [
		{"name": "CARGO HOLD", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -6.0, "y1": -1.5},
		{"name": "ENGINE ROOM DECK", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -10.0, "y1": -6.0},
		{"name": "SITE ZERO", "rect": [210.0, 76.0, 246.0, 290.0], "y0": -60.0, "y1": -10.0},
	],
	# The park's underground (0.40.92; hitbox sweep, 2026-12-23): x -75..12, z -160..-20 in the world.
	"The Park": [{"name": "THE WORKS", "rect": [105.0, 20.0, 192.0, 160.0], "y0": -12.0, "y1": -1.5}],
}
const LAYER_TINT := Color("c9b27a")
## Map metres shown when the raid has no map data (the test map).
const FALLBACK_SIZE := 140.0

var player: Player
var raid: Raid
## The map's drawing data (see the generator): size/offset (metres), buildings, yards, woods, roads, water, rail,
## labels, relief (ground heights on a grid, 0.11.17 hills).
var data := {}
## The hills, shaded (lit from the north-west, hilltops lighter), drawn under everything else. Null without relief.
var _relief: ImageTexture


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
	var scale := rect.size.x / _size()
	var to_screen := func(p: Vector2) -> Vector2: return rect.position + p * scale
	var world_to_screen := func(p: Vector2) -> Vector2: return rect.position + (p - Vector2(_offset(), _offset())) * scale
	# Frame: a plate with the title and the M key cap.
	var frame := rect.grow(10).grow_side(SIDE_TOP, 28)
	HudStyle.draw_plate(self, frame)
	var title: String = raid.get_parent().get_meta("map_name", "MAP").to_upper() if raid.get_parent() != null else "MAP"
	HudStyle.draw_label(self, title, frame.position + Vector2(12, HudStyle.centered_baseline(19, 8, HudStyle.label_font())), HudStyle.INK_DIM)
	var cap := Keybinds.cap("map")
	var cap_w := HudStyle.keycap_width(cap, 18)
	HudStyle.draw_keycap(self, Rect2(frame.position + Vector2(frame.size.x - 12 - cap_w, 10), Vector2(cap_w, 18)), cap)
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
	# Underground (the bunker, the ship's hold, the lab): dim the surface and light up the place you're in.
	var mine := {}
	var my_y := 0.0
	if is_instance_valid(player) and player.is_inside_tree():
		my_y = player.global_position.y
		mine = layer_at(player.global_position)
	if not mine.is_empty():
		var lr: Array = mine["rect"]
		var lrect := Rect2(to_screen.call(Vector2(lr[0], lr[1])), Vector2(lr[2] - lr[0], lr[3] - lr[1]) * scale)
		draw_rect(rect, Color(0.05, 0.06, 0.07, 0.62))
		draw_rect(lrect, Color(LAYER_TINT, 0.28))
		draw_rect(lrect, LAYER_TINT, false, 2.0)
		var tag := "BELOW: " + String(mine["name"])
		var tag_w := HudStyle.text_width(tag, 8, HudStyle.label_font())
		HudStyle.draw_label(self, tag, Vector2(frame.position.x + frame.size.x * 0.5 - tag_w * 0.5, frame.position.y + HudStyle.centered_baseline(19, 8, HudStyle.label_font())).round(), LAYER_TINT)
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
