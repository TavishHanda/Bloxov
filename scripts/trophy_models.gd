class_name TrophyModels
## The trophies' models (0.41.47, scripts/hideout_trophies.gd): each one drawn from boxes and prisms into a Pile, which
## becomes one mesh, so a full case is a handful of draw calls. Made at the size they stand in the case, their feet at y 0, their front at +z.
## Looks only.

const GOLD := Color(0.98, 0.74, 0.22)
const SILVER := Color(0.8, 0.83, 0.87)
const BRONZE := Color(0.76, 0.45, 0.22)
const BRASS := Color(0.8, 0.6, 0.27)
const WALNUT := Color(0.3, 0.17, 0.1)
const INK := Color(0.1, 0.11, 0.13)
const COAL := Color(0.2, 0.22, 0.25)
const WHITE := Color(0.95, 0.94, 0.9)
const RED := Color(0.78, 0.17, 0.14)
const BLUE := Color(0.23, 0.45, 0.78)
const GREEN := Color(0.27, 0.58, 0.32)
const OLIVE := Color(0.4, 0.45, 0.24)
const TAN := Color(0.77, 0.67, 0.46)
const YELLOW := Color(1.0, 0.8, 0.12)
const SKY := Color(0.42, 0.72, 0.98)

## The six characters as toy soldiers: hat, face cover (or skin), top, trousers.
const SOLDIERS := {
	"vega": [Color(0.55, 0.6, 0.68), Color(0.42, 0.72, 0.98), Color(0.68, 0.72, 0.78), Color(0.6, 0.64, 0.7)],
	"voss": [Color(0.18, 0.25, 0.42), Color(0.93, 0.75, 0.6), Color(0.25, 0.34, 0.55), Color(0.85, 0.86, 0.88)],
	"sable": [Color(0.28, 0.33, 0.18), Color(0.55, 0.38, 0.27), Color(0.36, 0.42, 0.24), Color(0.33, 0.27, 0.19)],
	"patch": [Color(0.32, 0.24, 0.17), Color(0.5, 0.33, 0.23), Color(0.5, 0.47, 0.33), Color(0.4, 0.33, 0.25)],
	"nine": [Color(0.75, 0.77, 0.8), Color(0.88, 0.8, 0.74), Color(0.62, 0.65, 0.7), Color(0.5, 0.53, 0.58)],
	"korr": [Color(0.13, 0.33, 0.33), Color(0.72, 0.38, 0.2), Color(0.16, 0.42, 0.42), Color(0.3, 0.24, 0.18)],
}

static var _grain: ImageTexture


## Collects boxes and prisms, then makes them one mesh: painted, metal and glowing faces each their own surface.
class Pile:
	var tools := {}
	var at := Transform3D.IDENTITY
	var force := ""              # everything drawn is this kind ("dark": a trophy not earned yet)

	func _tool(kind: String) -> SurfaceTool:
		if force != "":
			kind = force
		if not tools.has(kind):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[kind] = st
		return tools[kind]

	func _quad(st: SurfaceTool, corners: Array, normal: Vector3, colour: Color, size: Vector2) -> void:
		var uvs := [Vector2(0, size.y), Vector2(size.x, size.y), Vector2(size.x, 0), Vector2(0, 0)]
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal((at.basis * normal).normalized())
			st.set_color(colour)
			st.set_uv(uvs[i] * 6.0 + Vector2(corners[0].x, corners[0].y) * 3.0)
			st.add_vertex(at * (corners[i] as Vector3))

	## A box, `pos` its middle; `turn` in radians (x, y, z).
	func box(size: Vector3, pos: Vector3, colour: Color, kind := "matte", turn := Vector3.ZERO) -> void:
		var st := _tool(kind)
		var basis := Basis.from_euler(turn)
		var h := size * 0.5
		for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
			var u := Vector3.UP if absf(n.y) < 0.5 else Vector3.FORWARD * n.y
			var r := u.cross(n)
			var c := n * h
			var ur := u * h
			var rr := r * h
			var corners: Array = []
			for k: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				corners.append(basis * (c + rr * k[0] + ur * k[1]) + pos)
			_quad(st, corners, basis * n, colour, Vector2((r * size).length(), (u * size).length()))

	## An upright prism (`sides` round), narrower at the top if `top` is smaller than `bottom`; `lie` turns it.
	func prism(bottom: float, top: float, height: float, pos: Vector3, colour: Color, kind := "matte", sides := 10,
			turn := Vector3.ZERO) -> void:
		var st := _tool(kind)
		var basis := Basis.from_euler(turn)
		var up := Vector3.UP * height * 0.5
		for i in sides:
			var a := Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
			var b := Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
			var out := (a + b + Vector3.UP * (bottom - top) / height * 2.0).normalized()
			_quad(st, [basis * (b * bottom - up) + pos, basis * (a * bottom - up) + pos, basis * (a * top + up) + pos,
				basis * (b * top + up) + pos], basis * out, colour, Vector2(0.05, height))
			for cap: Array in [[top, up, Vector3.UP, [0, 1, 2]], [bottom, -up, Vector3.DOWN, [0, 2, 1]]]:
				var tri: Array = [cap[1], a * cap[0] + cap[1], b * cap[0] + cap[1]]
				for k: int in cap[3]:
					st.set_normal((at.basis * basis * (cap[2] as Vector3)).normalized())
					st.set_color(colour)
					st.set_uv(Vector2.ZERO)
					st.add_vertex(at * (basis * (tri[k] as Vector3) + pos))

	## A ring standing up, facing the front.
	func ring(radius: float, thick: float, deep: float, pos: Vector3, colour: Color, kind := "matte", sides := 16) -> void:
		for i in sides:
			var a := TAU * (i + 0.5) / sides
			box(Vector3(TAU * radius / sides * 1.12, thick, deep), pos + Vector3(-sin(a), cos(a), 0.0) * radius, colour, kind,
				Vector3(0.0, 0.0, a))

	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		for kind: String in tools:
			(tools[kind] as SurfaceTool).commit(out)
			out.surface_set_material(out.get_surface_count() - 1, TrophyModels.material(kind))
		return out


static var _mats := {}


## matte (painted, a little pixel grain), metal (shinier), glow (lit by itself), dark (a trophy you haven't got yet).
static func material(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if kind == "glow":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif kind == "dark":
		m.vertex_color_use_as_albedo = false
		m.albedo_color = Color(0.085, 0.075, 0.08)
		m.roughness = 1.0
		m.metallic_specular = 0.1
	else:
		if _grain == null:
			_grain = _make_grain()
		m.albedo_texture = _grain
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.3 if kind == "metal" else 0.85
		m.metallic = 0.35 if kind == "metal" else 0.0
		m.metallic_specular = 0.9 if kind == "metal" else 0.3
	_mats[kind] = m
	return m


## The soft pool of lamplight on the felt behind a trophy.
static func pool() -> StandardMaterial3D:
	if not _mats.has("pool"):
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color.BLACK)
		var round := GradientTexture2D.new()
		round.gradient = fade
		round.fill = GradientTexture2D.FILL_RADIAL
		round.fill_from = Vector2(0.5, 0.5)
		round.fill_to = Vector2(0.5, 0.0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(0.5, 0.36, 0.17)
		m.albedo_texture = round
		_mats["pool"] = m
	return _mats["pool"]


static func _make_grain() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var v := 1.0 - rng.randf() * 0.09 - (0.07 if rng.randf() < 0.12 else 0.0)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Draws the trophy `id` into `p`. `tier` is how far a trophy that grows has got (1 up).
static func draw(p: Pile, id: String, tier := 1) -> void:
	var kind := id.get_slice("_", 0)
	var which := id.trim_prefix(kind + "_")
	match kind:
		"boss": _boss(p, which)
		"soldier": _soldier(p, which, tier)
		"map": _map(p, which, tier)
		"medal": _medal(p, int(which))
		"token": _token(p, which, tier)
		_:
			match id:
				"truck": _truck(p, tier)
				"dailies": _calendar(p, tier)
				"cash": _cash(p, tier)
				"jar": _jar(p, tier)
				"wrench": _wrench(p)
				"folders": _folders(p, tier)


static func _plinth(p: Pile, w: float, d: float, colour := WALNUT, h := 0.04) -> void:
	p.box(Vector3(w, h, d), Vector3(0, h * 0.5, 0), colour)
	p.box(Vector3(w * 0.92, 0.008, d * 0.92), Vector3(0, h + 0.004, 0), BRASS, "metal")


## A boss's headgear on a stand (only the gear: no heads on a shelf, docs/STORE_RULES.md).
static func _boss(p: Pile, who: String) -> void:
	_plinth(p, 0.22, 0.18)
	p.prism(0.028, 0.028, 0.07, Vector3(0, 0.075, 0), BRASS, "metal", 8)
	var y := 0.215
	match who:
		"bon":       # his charcoal hood with the two blue lenses
			p.box(Vector3(0.21, 0.22, 0.2), Vector3(0, y, 0), COAL)
			p.box(Vector3(0.225, 0.05, 0.215), Vector3(0, y + 0.09, 0), COAL.lightened(0.12))
			p.box(Vector3(0.15, 0.06, 0.02), Vector3(0, y - 0.07, 0.105), COAL.darkened(0.35))
			for s: float in [-1.0, 1.0]:
				p.box(Vector3(0.066, 0.076, 0.012), Vector3(s * 0.05, y + 0.015, 0.1), INK)
				p.box(Vector3(0.046, 0.056, 0.012), Vector3(s * 0.05, y + 0.015, 0.105), SKY, "glow")
		"volt":      # his cap, the yellow lens and the aerial
			p.box(Vector3(0.21, 0.17, 0.2), Vector3(0, y - 0.025, 0), Color(0.16, 0.2, 0.27))
			p.box(Vector3(0.225, 0.07, 0.215), Vector3(0, y + 0.085, 0), INK)
			p.box(Vector3(0.21, 0.02, 0.08), Vector3(0, y + 0.055, 0.13), INK)
			p.box(Vector3(0.21, 0.05, 0.012), Vector3(0, y + 0.012, 0.1), INK)
			p.box(Vector3(0.075, 0.075, 0.03), Vector3(0.05, y + 0.012, 0.11), YELLOW, "glow")
			p.box(Vector3(0.05, 0.022, 0.012), Vector3(-0.05, y + 0.012, 0.107), YELLOW, "glow")
			for k in 4:
				p.box(Vector3(0.012, 0.03, 0.03), Vector3(-0.11, y - 0.06 + (k % 2) * 0.03, -0.04 + k * 0.03), YELLOW)
			p.box(Vector3(0.012, 0.16, 0.012), Vector3(-0.1, y + 0.16, -0.06), INK)
			p.box(Vector3(0.018, 0.018, 0.018), Vector3(-0.1, y + 0.245, -0.06), YELLOW, "glow")
		"raijin":    # the welded helmet with the steel slit
			p.box(Vector3(0.22, 0.24, 0.21), Vector3(0, y, 0), Color(0.17, 0.18, 0.21), "metal")
			p.box(Vector3(0.17, 0.09, 0.02), Vector3(0, y + 0.03, 0.108), SILVER, "metal")
			p.box(Vector3(0.13, 0.02, 0.02), Vector3(0, y + 0.03, 0.113), Color(0.6, 0.86, 1.0), "glow")
			p.box(Vector3(0.23, 0.02, 0.22), Vector3(0, y - 0.05, 0), COAL.lightened(0.15), "metal")
			for s: float in [-1.0, 1.0]:   # (lightning cut in the cheeks)
				p.box(Vector3(0.014, 0.05, 0.012), Vector3(s * 0.075, y - 0.075, 0.106), SKY, "glow", Vector3(0, 0, 0.5))
				p.box(Vector3(0.014, 0.05, 0.012), Vector3(s * 0.062, y - 0.098, 0.106), SKY, "glow", Vector3(0, 0, -0.2))
				p.box(Vector3(0.02, 0.06, 0.06), Vector3(s * 0.12, y + 0.02, 0), COAL.lightened(0.2), "metal")
		"ace":       # the desert cap, goggles and scarf
			p.box(Vector3(0.2, 0.12, 0.19), Vector3(0, y - 0.05, 0), TAN.darkened(0.12))
			for k in 6:
				p.box(Vector3(0.035, 0.025, 0.012), Vector3(-0.075 + k * 0.03, y - 0.03 - (k * 2 % 3) * 0.03, 0.093), TAN.darkened(0.35))
			p.box(Vector3(0.21, 0.05, 0.195), Vector3(0, y + 0.035, 0), INK)
			p.box(Vector3(0.18, 0.05, 0.02), Vector3(0, y + 0.035, 0.105), Color(0.42, 0.25, 0.14), "metal")
			p.box(Vector3(0.225, 0.075, 0.21), Vector3(0, y + 0.095, 0), TAN)
			p.box(Vector3(0.2, 0.016, 0.07), Vector3(0, y + 0.065, 0.135), TAN.darkened(0.1))
			p.box(Vector3(0.045, 0.045, 0.012), Vector3(0, y + 0.1, 0.108), COAL)
		"orbit":     # the black beret, badge and headset
			p.box(Vector3(0.18, 0.15, 0.17), Vector3(0, y - 0.03, 0), Color(0.72, 0.68, 0.58))
			p.box(Vector3(0.23, 0.06, 0.21), Vector3(0, y + 0.075, 0), INK.lightened(0.08))
			p.box(Vector3(0.17, 0.03, 0.17), Vector3(0.03, y + 0.115, -0.01), INK.lightened(0.08), "matte", Vector3(0, 0, -0.12))
			p.prism(0.022, 0.022, 0.012, Vector3(-0.045, y + 0.08, 0.108), SILVER, "metal", 8, Vector3(PI / 2, 0, 0))
			for s: float in [-1.0, 1.0]:
				p.box(Vector3(0.035, 0.08, 0.07), Vector3(s * 0.108, y - 0.02, 0), COAL)
				p.box(Vector3(0.01, 0.045, 0.04), Vector3(s * 0.13, y - 0.02, 0), GREEN, "glow")
			p.box(Vector3(0.012, 0.012, 0.13), Vector3(-0.1, y - 0.065, 0.075), INK)
			p.box(Vector3(0.06, 0.018, 0.018), Vector3(-0.075, y - 0.065, 0.135), INK)
		"bloxov":    # the rare one: his helmet in solid gold
			p.box(Vector3(0.21, 0.14, 0.2), Vector3(0, y - 0.045, 0), GOLD.darkened(0.12), "metal")
			p.box(Vector3(0.245, 0.09, 0.235), Vector3(0, y + 0.07, 0), GOLD, "metal")
			p.box(Vector3(0.2, 0.04, 0.19), Vector3(0, y + 0.13, 0), GOLD.lightened(0.15), "metal")
			p.box(Vector3(0.05, 0.05, 0.02), Vector3(0, y + 0.085, 0.125), INK)
			p.box(Vector3(0.17, 0.05, 0.02), Vector3(0, y, 0.105), INK)
			for s: float in [-1.0, 1.0]:
				p.box(Vector3(0.06, 0.03, 0.012), Vector3(s * 0.042, y, 0.115), SKY, "glow")
				p.box(Vector3(0.02, 0.12, 0.04), Vector3(s * 0.112, y - 0.04, 0.02), GOLD.lightened(0.1), "metal")


## A toy soldier of one of the six; on gold once at the top level.
static func _soldier(p: Pile, who: String, tier: int) -> void:
	var c: Array = SOLDIERS[who]
	p.box(Vector3(0.16, 0.03, 0.12), Vector3(0, 0.015, 0), GOLD if tier > 1 else WALNUT, "metal" if tier > 1 else "matte")
	p.box(Vector3(0.14, 0.008, 0.1), Vector3(0, 0.034, 0), GOLD if tier > 1 else OLIVE, "metal" if tier > 1 else "matte")
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(0.036, 0.075, 0.04), Vector3(s * 0.021, 0.085, s * 0.008), c[3])
		p.box(Vector3(0.038, 0.02, 0.05), Vector3(s * 0.021, 0.047, 0.005 + s * 0.008), WALNUT.darkened(0.3))
	p.box(Vector3(0.09, 0.085, 0.05), Vector3(0, 0.164, 0), c[2])
	p.box(Vector3(0.094, 0.04, 0.056), Vector3(0, 0.168, 0), (c[2] as Color).darkened(0.35))
	p.box(Vector3(0.03, 0.08, 0.034), Vector3(-0.06, 0.162, 0.01), c[2], "matte", Vector3(-0.5, 0, 0))
	p.box(Vector3(0.03, 0.08, 0.034), Vector3(0.06, 0.162, 0.015), c[2], "matte", Vector3(-0.9, 0, 0))
	p.box(Vector3(0.15, 0.018, 0.016), Vector3(0.0, 0.142, 0.055), INK, "matte", Vector3(0, 0, 0.35))
	p.box(Vector3(0.06, 0.055, 0.055), Vector3(0, 0.235, 0), Color(0.93, 0.75, 0.6) if who != "patch" and who != "sable" else c[1])
	p.box(Vector3(0.063, 0.025, 0.058), Vector3(0, 0.221, 0), c[1])
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(0.01, 0.01, 0.004), Vector3(s * 0.014, 0.243, 0.029), INK)
	p.box(Vector3(0.068, 0.026, 0.062), Vector3(0, 0.27, 0), c[0])
	p.box(Vector3(0.06, 0.008, 0.026), Vector3(0, 0.26, 0.036), (c[0] as Color).darkened(0.2))


## A little model of a map on a bronze, silver or gold base.
static func _map(p: Pile, which: String, tier: int) -> void:
	p.box(Vector3(0.4, 0.035, 0.24), Vector3(0, 0.0175, 0), WALNUT)
	p.box(Vector3(0.41, 0.014, 0.25), Vector3(0, 0.03, 0), [BRONZE, SILVER, GOLD][clampi(tier - 1, 0, 2)], "metal")
	var y := 0.037
	match which:
		"frontlines":   # the town hall and its clock, ruins either side
			p.box(Vector3(0.38, 0.01, 0.22), Vector3(0, y + 0.005, 0), Color(0.42, 0.4, 0.34))
			p.box(Vector3(0.17, 0.1, 0.11), Vector3(0, y + 0.06, -0.02), Color(0.74, 0.66, 0.52))
			p.box(Vector3(0.18, 0.02, 0.12), Vector3(0, y + 0.115, -0.02), Color(0.5, 0.27, 0.2))
			p.box(Vector3(0.06, 0.12, 0.06), Vector3(0, y + 0.17, -0.02), Color(0.8, 0.72, 0.57))
			p.prism(0.05, 0.004, 0.06, Vector3(0, y + 0.26, -0.02), Color(0.32, 0.46, 0.4), "matte", 4, Vector3(0, PI / 4, 0))
			p.prism(0.02, 0.02, 0.008, Vector3(0, y + 0.19, 0.012), WHITE, "glow", 10, Vector3(PI / 2, 0, 0))
			p.box(Vector3(0.004, 0.016, 0.004), Vector3(0, y + 0.196, 0.018), INK)
			for k in 4:
				p.box(Vector3(0.018, 0.03, 0.006), Vector3(-0.06 + k * 0.04, y + 0.07, 0.036), Color(1.0, 0.8, 0.4), "glow")
			for s: float in [-1.0, 1.0]:
				p.box(Vector3(0.07, 0.06, 0.08), Vector3(s * 0.145, y + 0.04, -0.03), Color(0.55, 0.36, 0.27))
				p.box(Vector3(0.03, 0.05, 0.08), Vector3(s * 0.165, y + 0.09, -0.03), Color(0.55, 0.36, 0.27))
				p.box(Vector3(0.04, 0.018, 0.03), Vector3(s * 0.12, y + 0.018, 0.06), Color(0.36, 0.34, 0.3), "matte", Vector3(0, s, 0))
		"riptide":      # the ship on the swell, the lighthouse behind
			p.box(Vector3(0.38, 0.02, 0.22), Vector3(0, y + 0.01, 0), Color(0.12, 0.32, 0.42))
			for k in 7:
				p.box(Vector3(0.05, 0.012, 0.02), Vector3(-0.16 + k * 0.053, y + 0.024, 0.09 - (k % 3) * 0.02), Color(0.75, 0.9, 0.93))
			p.box(Vector3(0.24, 0.045, 0.075), Vector3(-0.03, y + 0.045, 0.02), Color(0.55, 0.16, 0.13))
			p.box(Vector3(0.25, 0.012, 0.08), Vector3(-0.03, y + 0.072, 0.02), COAL)
			p.box(Vector3(0.045, 0.045, 0.053), Vector3(0.1, y + 0.055, 0.02), Color(0.55, 0.16, 0.13), "matte", Vector3(0, PI / 4, 0))
			p.box(Vector3(0.05, 0.075, 0.065), Vector3(-0.115, y + 0.115, 0.02), WHITE)
			p.box(Vector3(0.052, 0.014, 0.067), Vector3(-0.115, y + 0.135, 0.02), Color(0.35, 0.8, 0.95), "glow")
			for k in 5:
				p.box(Vector3(0.03, 0.028 + (k % 2) * 0.02, 0.06), Vector3(-0.06 + k * 0.033, y + 0.092 + (k % 2) * 0.01, 0.02), [RED, BLUE, YELLOW, GREEN, TAN][k])
			p.box(Vector3(0.08, 0.03, 0.07), Vector3(0.14, y + 0.03, -0.065), Color(0.35, 0.34, 0.33))
			for k in 4:
				p.prism(0.026 - k * 0.003, 0.024 - k * 0.003, 0.045, Vector3(0.14, y + 0.067 + k * 0.045, -0.065), WHITE if k % 2 == 0 else RED, "matte", 8)
			p.prism(0.018, 0.018, 0.03, Vector3(0.14, y + 0.24, -0.065), Color(1.0, 0.9, 0.5), "glow", 8)
			p.prism(0.026, 0.003, 0.025, Vector3(0.14, y + 0.267, -0.065), RED, "matte", 8)
		"park":         # the ferris wheel and a striped tent
			p.box(Vector3(0.38, 0.01, 0.22), Vector3(0, y + 0.005, 0), Color(0.36, 0.5, 0.27))
			var hub := Vector3(-0.05, y + 0.155, -0.02)
			p.ring(0.115, 0.01, 0.012, hub, Color(0.93, 0.35, 0.4), "matte")
			for k in 8:
				var a := TAU * k / 8.0
				p.box(Vector3(0.005, 0.115, 0.005), hub + Vector3(-sin(a), cos(a), 0) * 0.057, WHITE, "matte", Vector3(0, 0, a))
				p.box(Vector3(0.03, 0.026, 0.035), hub + Vector3(-sin(a), cos(a), 0) * 0.122 - Vector3(0, 0.012, 0), [YELLOW, SKY, GREEN, Color(0.95, 0.55, 0.2)][k % 4])
				p.box(Vector3(0.009, 0.009, 0.009), hub + Vector3(-sin(a + 0.39), cos(a + 0.39), 0.008) * 0.115, Color(1.0, 0.9, 0.6), "glow")
			for s: float in [-1.0, 1.0]:
				p.box(Vector3(0.012, 0.17, 0.012), Vector3(-0.05 + s * 0.035, y + 0.08, -0.045), SILVER, "metal", Vector3(0, 0, s * 0.4))
			for k in 8:
				p.box(Vector3(0.03, 0.07, 0.03), Vector3(0.125, y + 0.045, 0.02) + Vector3(cos(TAU * k / 8), 0, sin(TAU * k / 8)) * 0.036, RED if k % 2 else WHITE, "matte", Vector3(0, -TAU * k / 8, 0))
			p.prism(0.068, 0.004, 0.06, Vector3(0.125, y + 0.108, 0.02), RED, "matte", 8)
			p.box(Vector3(0.03, 0.014, 0.003), Vector3(0.14, y + 0.15, 0.02), YELLOW)


## The way out: the truck as a gold-trimmed toy, a star on its base for each trip.
static func _truck(p: Pile, tier: int) -> void:
	p.box(Vector3(0.4, 0.035, 0.2), Vector3(0, 0.0175, 0), WALNUT)
	p.box(Vector3(0.41, 0.014, 0.21), Vector3(0, 0.03, 0), GOLD, "metal")
	for k in mini(tier, 5):
		p.box(Vector3(0.02, 0.02, 0.008), Vector3((k - (mini(tier, 5) - 1) * 0.5) * 0.045, 0.016, 0.101), GOLD, "metal", Vector3(0, 0, PI / 4))
	for x: float in [-0.12, -0.02, 0.11]:
		for s: float in [-1.0, 1.0]:
			p.prism(0.032, 0.032, 0.03, Vector3(x, 0.069, s * 0.068), INK, "matte", 10, Vector3(PI / 2, 0, 0))
			p.prism(0.014, 0.014, 0.034, Vector3(x, 0.069, s * 0.068), SILVER, "metal", 8, Vector3(PI / 2, 0, 0))
	p.box(Vector3(0.32, 0.055, 0.12), Vector3(0, 0.105, 0), OLIVE)
	p.box(Vector3(0.19, 0.07, 0.115), Vector3(-0.055, 0.165, 0), OLIVE.lightened(0.08))
	p.box(Vector3(0.08, 0.06, 0.11), Vector3(0.085, 0.155, 0), OLIVE)
	p.box(Vector3(0.012, 0.03, 0.09), Vector3(0.125, 0.162, 0), SKY, "glow")
	p.box(Vector3(0.045, 0.028, 0.112), Vector3(0.088, 0.165, 0), INK)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(0.012, 0.02, 0.022), Vector3(0.162, 0.112, s * 0.042), Color(1.0, 0.93, 0.7), "glow")
		p.box(Vector3(0.17, 0.035, 0.008), Vector3(-0.055, 0.16, s * 0.061), COAL, "metal")
	for k in 3:
		p.box(Vector3(0.045, 0.03, 0.08), Vector3(-0.11 + k * 0.052, 0.214, 0), [TAN, RED, OLIVE.darkened(0.2)][k])
	p.box(Vector3(0.006, 0.12, 0.006), Vector3(-0.14, 0.25, 0.045), INK)
	p.box(Vector3(0.05, 0.028, 0.004), Vector3(-0.115, 0.29, 0.045), GOLD)


## Dailies: a day-by-day calendar, thicker the more you've done, framed in bronze, silver, gold.
static func _calendar(p: Pile, tier: int) -> void:
	var metal: Color = [BRONZE, SILVER, GOLD][clampi(tier - 1, 0, 2)]
	p.box(Vector3(0.24, 0.03, 0.14), Vector3(0, 0.015, 0), WALNUT)
	var lean := Vector3(-0.15, 0, 0)
	p.box(Vector3(0.23, 0.25, 0.018), Vector3(0, 0.15, -0.02), metal, "metal", lean)
	p.box(Vector3(0.2, 0.2, 0.03), Vector3(0, 0.14, 0.0), WHITE, "matte", lean)
	p.box(Vector3(0.2, 0.045, 0.034), Vector3(0, 0.225, -0.012), RED, "matte", lean)
	for k in 12:
		var done := k < tier * 4
		p.box(Vector3(0.03, 0.03, 0.006), Vector3(-0.066 + (k % 4) * 0.044, 0.18 - (k / 4) * 0.045, 0.011 + (k / 4) * 0.0068), GREEN if done else Color(0.75, 0.73, 0.68), "matte", lean)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(0.014, 0.04, 0.03), Vector3(s * 0.055, 0.25, -0.013), metal, "metal", lean)


static func _medal(p: Pile, rank: int) -> void:
	var metal: Color = [BRONZE, SILVER, GOLD, GOLD, GOLD][rank]
	var ribbon: Color = [RED, BLUE, GREEN, Color(0.5, 0.16, 0.4), RED][rank]
	p.box(Vector3(0.15, 0.03, 0.1), Vector3(0, 0.015, 0), WALNUT)
	var lean := Vector3(-0.2, 0, 0)
	p.box(Vector3(0.13, 0.24, 0.014), Vector3(0, 0.14, -0.012), Color(0.15, 0.17, 0.25), "matte", lean)
	p.box(Vector3(0.075, 0.1, 0.012), Vector3(0, 0.2, -0.01), ribbon, "matte", lean)
	p.box(Vector3(0.02, 0.1, 0.014), Vector3(0, 0.2, -0.0095), WHITE, "matte", lean)
	var at := Vector3(0, 0.105, 0.012)
	if rank < 3:
		p.prism(0.05, 0.05, 0.016, at, metal, "metal", 12, Vector3(PI / 2 - 0.2, 0, 0))
	else:       # (an eight-pointed star)
		for k in 2:
			p.box(Vector3(0.082, 0.082, 0.014), at, metal, "metal", Vector3(-0.2, 0, k * PI / 4))
	p.box(Vector3(0.034, 0.034, 0.014), at + Vector3(0, 0, 0.006), WHITE if rank < 4 else RED, "matte" if rank < 4 else "glow", Vector3(-0.2, 0, PI / 4))


static func _token(p: Pile, id: String, tier: int) -> void:
	p.box(Vector3(0.17, 0.045, 0.13), Vector3(0, 0.0225, 0), WALNUT)
	for s in tier:   # (a gold stud a level past the first)
		p.box(Vector3(0.018, 0.018, 0.008), Vector3((s - (tier - 1) * 0.5) * 0.035, 0.023, 0.066), GOLD, "metal", Vector3(0, 0, PI / 4))
	match id:
		"guns":        # Ponta: three gold rounds
			for k in 3:
				var h := 0.13 if k == 1 else 0.1
				p.prism(0.018, 0.018, h, Vector3((k - 1) * 0.045, 0.045 + h * 0.5, 0), GOLD, "metal", 8)
				p.prism(0.016, 0.004, 0.045, Vector3((k - 1) * 0.045, 0.067 + h, 0), BRONZE, "metal", 8)
		"supplies":    # Big Don: a crate
			p.box(Vector3(0.13, 0.11, 0.1), Vector3(0, 0.1, 0), OLIVE)
			for s: float in [-1.0, 1.0]:
				p.box(Vector3(0.014, 0.115, 0.106), Vector3(s * 0.045, 0.1, 0), TAN.darkened(0.3))
			p.box(Vector3(0.045, 0.045, 0.006), Vector3(0, 0.1, 0.052), RED)
		"meds":        # the Medic: a white case, green cross
			p.box(Vector3(0.14, 0.1, 0.07), Vector3(0, 0.095, 0), WHITE)
			p.box(Vector3(0.05, 0.015, 0.02), Vector3(0, 0.155, 0), COAL)
			p.box(Vector3(0.06, 0.02, 0.006), Vector3(0, 0.095, 0.036), GREEN)
			p.box(Vector3(0.02, 0.06, 0.006), Vector3(0, 0.095, 0.036), GREEN)


static func _cash(p: Pile, tier: int) -> void:
	p.box(Vector3(0.34, 0.03, 0.2), Vector3(0, 0.015, 0), WALNUT)
	for k in tier * 3:   # (three bundles a step, six to a layer)
		var row := k % 3
		var back := (k / 3) % 2
		var at := Vector3(-0.1 + row * 0.1, 0.052 + (k / 6) * 0.045, 0.042 - back * 0.085)
		var yaw := sin(k * 2.3) * 0.1
		p.box(Vector3(0.09, 0.042, 0.075), at, Color(0.45, 0.63, 0.4), "matte", Vector3(0, yaw, 0))
		p.box(Vector3(0.025, 0.044, 0.077), at, Color(0.93, 0.88, 0.72), "matte", Vector3(0, yaw, 0))


static func _jar(p: Pile, tier: int) -> void:   # tier 1-10: a tenth full a step
	p.prism(0.085, 0.085, 0.02, Vector3(0, 0.01, 0), WALNUT, "matte", 10)
	var fill := 0.022 * tier
	p.prism(0.07, 0.07, fill, Vector3(0, 0.02 + fill * 0.5, 0), BRASS.darkened(0.25), "metal", 10)
	for k in 9:
		var a := k * 2.4
		p.prism(0.008, 0.008, 0.04, Vector3(cos(a), 0, sin(a)) * (0.02 + (k % 3) * 0.018) + Vector3(0, 0.03 + fill, 0), BRASS, "metal", 6, Vector3(sin(a) * 1.1, 0, cos(a) * 1.1))
	for k in 5:   # (the jar's own edges: there's no see-through glass to draw)
		var a := TAU * (k + 0.5) / 5
		p.box(Vector3(0.007, 0.25, 0.007), Vector3(cos(a) * 0.078, 0.145, sin(a) * 0.078), Color(0.75, 0.88, 0.9), "metal")
	p.prism(0.084, 0.084, 0.012, Vector3(0, 0.262, 0), Color(0.75, 0.88, 0.9), "metal", 10)
	p.prism(0.08, 0.08, 0.025, Vector3(0, 0.28, 0), COAL, "metal", 10)


static func _wrench(p: Pile) -> void:
	p.box(Vector3(0.24, 0.03, 0.12), Vector3(0, 0.015, 0), WALNUT)
	p.box(Vector3(0.24, 0.24, 0.015), Vector3(0, 0.145, -0.03), Color(0.35, 0.12, 0.12), "matte", Vector3(-0.12, 0, 0))
	var turn := Vector3(-0.12, 0, -0.7)
	var b := Basis.from_euler(turn)
	var mid := Vector3(0, 0.145, -0.012)
	p.box(Vector3(0.035, 0.18, 0.018), mid, GOLD, "metal", turn)
	for e: float in [-1.0, 1.0]:
		p.box(Vector3(0.075, 0.03, 0.02), mid + b * Vector3(0, e * 0.095, 0), GOLD, "metal", turn)
		for s: float in [-1.0, 1.0]:
			p.box(Vector3(0.024, 0.04, 0.02), mid + b * Vector3(s * 0.026, e * 0.12, 0), GOLD, "metal", turn)


static func _folders(p: Pile, tier: int) -> void:
	p.box(Vector3(0.28, 0.03, 0.2), Vector3(0, 0.015, 0), WALNUT)
	for k in mini(tier, 9):
		var colour: Color = [TAN.lightened(0.15), OLIVE, TAN.lightened(0.15), RED.darkened(0.25)][k % 4]
		var turn := Vector3(0, sin(k * 1.9) * 0.12, 0)
		p.box(Vector3(0.23, 0.016, 0.16), Vector3(0, 0.04 + k * 0.023, 0), colour, "matte", turn)
		p.box(Vector3(0.22, 0.007, 0.155), Vector3(0, 0.051 + k * 0.023, 0.003), WHITE, "matte", turn)
	p.box(Vector3(0.06, 0.005, 0.06), Vector3(0.04, 0.034 + mini(tier, 9) * 0.023, 0.01), RED, "matte", Vector3(0, 0.4, 0))
