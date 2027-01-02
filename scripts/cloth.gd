extends Node3D
## Curtains and washing that sway (0.22.0, World reacts): hung by their top edge, drifting a little. A curtain is two
## halves: they gather up to the sides as someone walks up to it, just far enough to let them by, and swing shut
## behind them; washing swings when someone pushes past. Each has its own springs here (so it eases instead of
## snapping), the shader draws them (assets/shaders/cloth.gdshader). Looks only: they never collided and still
## don't, and nothing is sent online. One mesh, one draw call. The generator (make_hideout.py) leaves them out of the
## model and lists them here.

const STRIDE := 7          # centre x, y, z, width, height, yaw (degrees), baked light
const SHADER := preload("res://assets/shaders/cloth.gdshader")
const MOST := 32           # sheets at most (the shader's array)
const CURTAIN_HEIGHT := 1.0   # metres: taller than this it's a curtain, two halves; shorter is washing, one piece
const QUAD := 0.034        # metres across a quad (six to a fold)
const DOWN := 6            # quads down it
const ROOM := 0.42         # metres a curtain leaves free each side of your middle
const OPEN_MOST := 0.86    # how far a half gathers up at most (the rest is the bunched cloth)
const NEAR := 0.55         # metres from a curtain it's open for you, whichever way you're going
const AHEAD := 0.26        # seconds ahead it starts opening when you walk at it
const AHEAD_MOST := 1.3    # metres, at most
const SMALL := 0.7         # metres: whoever's lower than this (the pet) only noses it aside
const OPENING := 15.0      # the springs: how quick it opens, how lazily it falls shut (and overshoots a little)
const CLOSING := 6.0
const CLOSING_DAMP := 0.5
const SWINGING := 6.5
const SWING_DAMP := 0.2
const SWING_PUSH := 0.05   # metres of swing for each m/s you go through at
const PEOPLE_REFRESH := 0.25   # seconds between looking up who lives here

@export var data := PackedFloat32Array()
@export var colors := PackedColorArray()

var _material: ShaderMaterial
## Each sheet: {"at", "basis", "w", "h", "curtain", "open" [left, right], "speed" [left, right], "swing", "swing_speed"}.
var _sheets: Array[Dictionary] = []
var _state := PackedVector4Array()
var _people: Array[Node] = []      # the hideout's crew and pet: they part curtains too
var _people_age := 0.0
var _last := {}                    # instance id -> where they were last frame


func _ready() -> void:
	if not Reacts.wanted(self) or data.is_empty():
		set_process(false)
		return
	_state.resize(MOST)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in mini(data.size() / STRIDE, MOST):
		_sheet(st, i)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"sheets", _state)
	mi.material_override = _material
	add_child(mi)


func _sheet(st: SurfaceTool, i: int) -> void:
	var from := i * STRIDE
	var centre := Vector3(data[from], data[from + 1], data[from + 2])
	var w := data[from + 3]
	var h := data[from + 4]
	var turn := Basis(Vector3.UP, deg_to_rad(data[from + 5]))
	var light := data[from + 6]
	var c: Color = colors[i] if i < colors.size() else Color.WHITE
	var curtain := h > CURTAIN_HEIGHT
	_sheets.append({"at": centre, "turn": turn.inverse(), "w": w, "h": h, "curtain": curtain,
		"open": [0.0, 0.0], "speed": [0.0, 0.0], "swing": 0.0, "swing_speed": 0.0})
	_state[i] = Vector4(0.0, 0.0, 0.0, w / 2.0 if curtain else -w / 2.0)
	var across := maxi(2, ceili(w / 2.0 / QUAD))      # (a half's)
	for half: float in [-1.0, 1.0]:
		for u in across:
			for v in DOWN:
				var corners: Array[Vector2] = [Vector2(u, v), Vector2(u + 1, v), Vector2(u + 1, v + 1), Vector2(u, v + 1)]
				for k: int in [0, 1, 2, 0, 2, 3]:
					var g: Vector2 = corners[k]
					var down := g.y / DOWN
					var x := half * maxf(g.x / across, 0.001)    # (never 0: that's in both halves)
					st.set_color(Color(c.r * light, c.g * light, c.b * light, down))
					st.set_uv(Vector2((x + 1.0) * w / 2.0, down * h))   # (metres: the fabric's weave, 0.28.8)
					st.set_uv2(Vector2(i, x))
					st.set_normal(turn.z)
					st.add_vertex(centre + turn * Vector3(x * w / 2.0, h / 2.0 - down * h, 0.0))


func _process(delta: float) -> void:
	var movers := Reacts.movers(self) + _crew(delta)
	_open(movers, minf(delta, 0.1))
	_swishes()


## The crew and the pet, like Reacts.movers' list (they aren't in it: they don't knock into things).
func _crew(delta: float) -> Array[Dictionary]:
	_people_age -= delta
	if _people_age <= 0.0:
		_people_age = PEOPLE_REFRESH
		_people = get_tree().get_nodes_in_group(HideoutDoors.PEOPLE)
	var out: Array[Dictionary] = []
	var seen := {}
	for n in _people:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var at := (n as Node3D).global_position
		var id := n.get_instance_id()
		var vel := (at - (_last.get(id, at) as Vector3)) / maxf(delta, 0.001)
		seen[id] = at
		if vel.length() > 8.0:
			vel = Vector3.ZERO      # (put somewhere, not walking)
		out.append({"pos": at, "vel": vel, "height": 0.4 if n is HideoutCat else 1.8})
	_last = seen
	return out


func _open(movers: Array[Dictionary], delta: float) -> void:
	var changed := false
	for i in _sheets.size():
		var s := _sheets[i]
		var want := [0.0, 0.0]
		var push := 0.0
		var hw: float = s.w / 2.0
		for m: Dictionary in movers:
			var away := (m.pos as Vector3) - global_position - (s.at as Vector3)
			if absf(away.x) > 2.5 or absf(away.z) > 2.5 or away.y > s.h / 2.0 or away.y + float(m.height) < -s.h / 2.0:
				continue
			var at: Vector3 = s.turn * away
			var vel: Vector3 = s.turn * (m.vel as Vector3)
			if absf(at.x) > hw + 0.3:
				continue
			var near := absf(at.z)
			if near < NEAR:
				push = clampf(vel.z, -6.0, 6.0) * SWING_PUSH
			elif at.z * vel.z > 0.0 or near > NEAR + minf(absf(vel.z) * AHEAD, AHEAD_MOST):
				continue      # (walking off, or not on the way to it yet)
			if not s.curtain:
				continue
			var much := 0.35 if float(m.height) < SMALL else 1.0
			want[0] = maxf(want[0], clampf(1.0 - (at.x - ROOM + hw) / hw, 0.0, OPEN_MOST) * much)
			want[1] = maxf(want[1], clampf(1.0 - (hw - at.x - ROOM) / hw, 0.0, OPEN_MOST) * much)
		if want[0] == 0.0 and want[1] == 0.0 and push == 0.0 and _still(s):
			continue
		changed = true
		var left := delta
		while left > 0.0:      # (small steps: the springs stay steady on a slow frame)
			var dt := minf(left, 1.0 / 60.0)
			left -= dt
			for k in 2:
				var stiff := OPENING if want[k] > s.open[k] else CLOSING
				var damp := 1.0 if want[k] > s.open[k] else CLOSING_DAMP
				if want[k] > 0.0:
					damp = 1.0
				s.speed[k] += ((want[k] - s.open[k]) * stiff * stiff - 2.0 * damp * stiff * s.speed[k]) * dt
				s.open[k] = clampf(s.open[k] + s.speed[k] * dt, 0.0, OPEN_MOST)
				if s.open[k] == 0.0 and s.speed[k] < 0.0:
					s.swing_speed += s.speed[k] * 0.1 * signf(s.swing_speed)   # (the halves meet: it goes into the swing)
					s.speed[k] = 0.0
			s.swing_speed += ((push - s.swing) * SWINGING * SWINGING - 2.0 * SWING_DAMP * SWINGING * s.swing_speed) * dt
			s.swing = clampf(s.swing + s.swing_speed * dt, -0.4, 0.4)
		if _still(s) and want[0] == 0.0 and want[1] == 0.0 and push == 0.0:
			s.open = [0.0, 0.0]
			s.speed = [0.0, 0.0]
			s.swing = 0.0
			s.swing_speed = 0.0
		_state[i] = Vector4(s.open[0], s.open[1], s.swing, _state[i].w)
	if changed:
		_material.set_shader_parameter(&"sheets", _state)


func _still(s: Dictionary) -> bool:
	return s.open[0] < 0.002 and s.open[1] < 0.002 and absf(s.speed[0]) < 0.01 and absf(s.speed[1]) < 0.01 \
		and absf(s.swing) < 0.002 and absf(s.swing_speed) < 0.01


## How far sheet `i`'s halves are open, 0 to 1 (the smoke test).
func open_of(i: int) -> Vector2:
	return Vector2(_sheets[i].open[0], _sheets[i].open[1])


## A soft swish when someone pushes past a sheet (0.31.14, owner): moving, and within its width and reach of it.
const SWISH_REACH := 0.45
const SWISH_GAP := 1200     # msec, per sheet
var _swished := {}

func _swishes() -> void:
	var now := Time.get_ticks_msec()
	for m: Dictionary in Reacts.movers(self):
		var v := m.vel as Vector3
		if Vector2(v.x, v.z).length() < 0.8:
			continue
		var p := m.pos as Vector3
		for i in range(0, data.size(), STRIDE):
			var centre := Vector3(data[i], data[i + 1], data[i + 2])
			var h := data[i + 4]
			if p.y > centre.y + h / 2.0 or p.y + float(m.height) < centre.y - h / 2.0:
				continue
			var local := Basis(Vector3.UP, deg_to_rad(data[i + 5])).inverse() * (p - centre)
			if absf(local.z) > SWISH_REACH or absf(local.x) > data[i + 3] / 2.0 + 0.1:
				continue
			if now - int(_swished.get(i, -100000)) < SWISH_GAP:
				continue
			_swished[i] = now
			WorldSounds.at_soft(self, WorldSounds.CURTAIN, Vector3(p.x, centre.y, p.z), WorldSounds.CURTAIN_DB,
				WorldSounds.CURTAIN_RANGE)
