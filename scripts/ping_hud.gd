class_name PingHUD
extends Control
## Pings for teammates (the owner, 2026-12-25: "pinging for your teammates, I think that's really, really good"). The
## "ping" key (middle mouse, PING on touch) marks what you're looking at, for you and your teammates only: a spot (blue
## diamond), loot (yellow square, with its name) or an enemy you can see (red triangle). Two quick presses always mean
## "enemy here". Pressing it on a mark of your own takes it away again. The marks show through walls with how far they
## are, wait at the edge of the screen when they're out of view, and are on the map (MapHUD).
##
## Fair play: an enemy's mark stays where they were (it never follows them) and goes after ENEMY_TIME. A press never finds
## anyone for you: an enemy behind leaves or a wall gives an ordinary spot, no different from an empty bush (in ARC
## Raiders players pinged every bush to find who was in it). Nothing typed is sent, only a kind, a place and which
## container, through the server to teammates (Network.send_mark).

enum Kind { SPOT, LOOT, ENEMY, CLEAR }

const SPOT_SOUND := preload("res://audio/ui/ping.wav")
const ENEMY_SOUND := preload("res://audio/ui/ping_enemy.wav")
const COLOURS := {Kind.SPOT: Color("7fd0ff"), Kind.LOOT: HudStyle.HAZARD, Kind.ENEMY: Color("ff5a47")}
const REACH := 300.0
## How long marks stay (seconds), and how many of a kind each player has at once (the oldest goes).
const STAY_TIME := 20.0
const ENEMY_TIME := 6.0
const MOST := {Kind.SPOT: 1, Kind.LOOT: 1, Kind.ENEMY: 3}
## A second press this soon (seconds) turns the first one into "enemy here".
const DOUBLE_TIME := 0.35
## A new mark this close (metres) to one of the same player's takes its place.
const SAME_SPOT := 1.0
## Loot this close (metres) to where you look counts as looked at: things on the ground are small.
const LOOT_NEAR := 0.8
## Your own mark this close to the middle of the screen (pixels) is the one a press takes away.
const PICK_PIXELS := 26.0
## Presses in a row, and how many come back a second (under the server's limit, NetGuard "mark").
const BURST := 6.0
const REFILL := 1.5
## Marks out of view wait this far in from the edges (left/right, top, bottom), clear of the rest of the HUD.
const EDGE := 56.0
const EDGE_TOP := 120.0
const EDGE_BOTTOM := 150.0

const WORLD_MASK := 1 | Door.LAYER | BoxMap.PROPS_LAYER
const LEAVES_MASK := BoxMap.LEAVES_LAYER | BoxMap.BUSH_LAYER

var player: Player
var raid: Raid
## Marks up now, oldest first: {peer (0 = ours), kind, pos, label, who, born (seconds)}.
var marks: Array[Dictionary] = []
var _tokens := BURST
var _last_press := -10.0
## Where the last press put a mark that a second press can turn into an enemy (INF = none).
var _last_pos := Vector3.INF


func _init(owner_player: Player, owner_raid: Raid) -> void:
	player = owner_player
	raid = owner_raid
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Network.main.marked.connect(_on_marked)


## There's someone to ping for.
static func available() -> bool:
	return Network.main.in_online_raid() and not Network.main.teammates.is_empty()


func _process(delta: float) -> void:
	_tokens = minf(_tokens + delta * REFILL, BURST)
	if marks.is_empty():
		return
	marks = marks.filter(func(mark: Dictionary) -> bool: return left(mark) > 0.0)
	queue_redraw()


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Seconds a mark still has.
static func left(mark: Dictionary) -> float:
	return float(mark["born"]) + (ENEMY_TIME if mark["kind"] == Kind.ENEMY else STAY_TIME) - now()


## The ping key was pressed.
func press() -> void:
	var again := now() - _last_press < DOUBLE_TIME
	_last_press = now()
	if again:
		if _last_pos != Vector3.INF:
			_put(Kind.ENEMY, _last_pos, "")
		_last_pos = Vector3.INF
		_last_press = -10.0   # (a third press starts over)
		return
	_last_pos = Vector3.INF
	var mine := _own_mark_looked_at()
	if not mine.is_empty():
		_put(Kind.CLEAR, mine["pos"], "")
		return
	var seen := look()
	if seen.is_empty():
		return
	if _put(seen["kind"], seen["pos"], seen["target"]) and seen["kind"] != Kind.ENEMY:
		_last_pos = seen["pos"]


## What you're looking at: {kind, pos, target (a container's id, or "")}, or {} (the sky).
func look() -> Dictionary:
	var camera := player.camera
	var from := camera.global_position
	var to := from - camera.global_basis.z * REACH
	var space := player.get_world_3d().direct_space_state
	var hit := _ray(space, from, to, WORLD_MASK | 2 | 4 | 8)
	if hit.is_empty():
		return {}
	var body := hit["collider"] as Node
	if _is_enemy(body) and _ray(space, from, hit["position"], LEAVES_MASK).is_empty():
		return {"kind": Kind.ENEMY, "pos": hit["position"], "target": ""}
	# (an enemy we can't make out must not change where the mark lands, or it would give them away)
	if body is Scav or body is RemotePlayer:
		hit = _ray(space, from, to, WORLD_MASK | 8)
		if hit.is_empty():
			return {}
		body = hit["collider"] as Node
	var box := body as LootContainer
	if box == null:
		box = _loot_near(space, from, hit["position"])
	if box != null and _ray(space, from, hit["position"], LEAVES_MASK).is_empty():
		return {"kind": Kind.LOOT, "pos": box.global_position + Vector3(0, 0.4, 0), "target": String(box.name)}
	return {"kind": Kind.SPOT, "pos": hit["position"], "target": ""}


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, [player.get_rid()]))


static func _is_enemy(body: Node) -> bool:
	if body is RemotePlayer:
		return not (body as RemotePlayer).teammate
	return body is Scav and not (body as Scav).health.is_dead


## The loot closest to `spot` that we can see from `from`, or null.
func _loot_near(space: PhysicsDirectSpaceState3D, from: Vector3, spot: Vector3) -> LootContainer:
	var best: LootContainer = null
	var nearest := LOOT_NEAR
	for group: StringName in [&"loot_containers", GroundItem.GROUP]:
		for node in RaidScope.nodes(raid, group):
			var box := node as LootContainer
			if box == null or box.global_position.distance_to(spot) >= nearest:
				continue
			if _ray(space, from, box.global_position + Vector3(0, 0.2, 0), WORLD_MASK).is_empty():
				best = box
				nearest = box.global_position.distance_to(spot)
	return best


## Our own mark in the middle of the screen, or {}.
func _own_mark_looked_at() -> Dictionary:
	for mark in marks:
		if mark["peer"] == 0:
			var spot := place(mark["pos"])
			if not spot["edge"] and (spot["at"] as Vector2).distance_to(size * 0.5) < PICK_PIXELS:
				return mark
	return {}


## Puts a mark up here and sends it to our teammates. False if we've pinged too much just now.
func _put(kind: Kind, pos: Vector3, target: String) -> bool:
	if _tokens < 1.0:
		return false
	_tokens -= 1.0
	Network.main.send_mark(kind, pos, target)
	add(0, kind, pos, target)
	return true


func _on_marked(peer: int, kind: int, pos: Vector3, target: String) -> void:
	add(peer, kind as Kind, pos, target)


## A mark by `peer` (0 = us) goes up, or with CLEAR their mark at `pos` goes.
func add(peer: int, kind: Kind, pos: Vector3, target := "") -> void:
	marks = marks.filter(func(mark: Dictionary) -> bool:
		return mark["peer"] != peer or (mark["pos"] as Vector3).distance_to(pos) > SAME_SPOT)
	queue_redraw()
	if kind == Kind.CLEAR:
		return
	var same := marks.filter(func(mark: Dictionary) -> bool: return mark["peer"] == peer and mark["kind"] == kind)
	if same.size() >= int(MOST[kind]):
		marks.erase(same[0])
	var label := "ENEMY" if kind == Kind.ENEMY else ""
	if kind == Kind.LOOT:
		# (each game looks the name up itself: no text comes from another player)
		# (NetRaid by name, not type: it loads every enemy, and naming it here goes round in a circle)
		var net_raid := raid.get_parent().get_node_or_null("NetRaid")
		var box: LootContainer = net_raid.call("find_container", target) if net_raid != null and target != "" else null
		label = box.display_name.to_upper() if box != null else "LOOT"
	var who := "" if peer == 0 else NameFilter.clean(String(Network.main.names.get(peer, "")), "Teammate").to_upper()
	marks.append({"peer": peer, "kind": kind, "pos": pos, "label": label, "who": who, "born": now()})
	UISounds.play(self, ENEMY_SOUND if kind == Kind.ENEMY else SPOT_SOUND, -13.0 if peer == 0 else -8.0)


# --- Drawing ----------------------------------------------------------------------------------------------------------

## Where a place in the world goes on screen: {at, edge (out of view, so at the edge), dir (which way it is)}.
func place(pos: Vector3) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	var middle := size * 0.5
	if camera == null:
		return {"at": middle, "edge": true, "dir": Vector2.UP}
	var inner := Rect2(EDGE, EDGE_TOP, size.x - EDGE * 2.0, size.y - EDGE_TOP - EDGE_BOTTOM)
	if not camera.is_position_behind(pos):
		var at := camera.unproject_position(pos)
		if inner.has_point(at):
			return {"at": at.round(), "edge": false, "dir": Vector2.ZERO}
	var local := camera.global_transform.affine_inverse() * pos
	var dir := Vector2(local.x, -local.y)
	if local.z > 0.0:
		dir.y = absf(dir.y) + local.z * 0.5   # (behind you: along the bottom edge)
	dir = dir.normalized() if dir.length() > 0.001 else Vector2.DOWN
	# From the middle out to the edge that way.
	var reach := INF
	if absf(dir.x) > 0.001:
		reach = minf(reach, ((inner.end.x if dir.x > 0.0 else inner.position.x) - middle.x) / dir.x)
	if absf(dir.y) > 0.001:
		reach = minf(reach, ((inner.end.y if dir.y > 0.0 else inner.position.y) - middle.y) / dir.y)
	return {"at": (middle + dir * reach).round(), "edge": true, "dir": dir}


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for mark in marks:
		_draw_mark(mark, camera)


func _draw_mark(mark: Dictionary, camera: Camera3D) -> void:
	var spot := place(mark["pos"])
	var at: Vector2 = spot["at"]
	var alpha := clampf(left(mark), 0.0, 1.0)
	# (see-through right where you aim, so it never hides who you're shooting at)
	if not spot["edge"] and at.distance_to(size * 0.5) < 70.0:
		alpha *= 0.45
	var colour := Color(COLOURS[mark["kind"]], alpha)
	var age := now() - float(mark["born"])
	var radius := 9.0 + 9.0 * maxf(0.0, 1.0 - age / 0.18)   # (pops in)
	draw_shape(self, mark["kind"], at, radius, colour)
	if spot["edge"]:
		var dir: Vector2 = spot["dir"]
		var side := Vector2(-dir.y, dir.x)
		var tip := at + dir * 26.0
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 9.0 + side * 7.0, tip - dir * 9.0 - side * 7.0]), colour)
	var away := "%d m" % roundi(camera.global_position.distance_to(mark["pos"]))
	# (both lines above it when its arrow points down)
	var below: bool = spot["edge"] and (spot["dir"] as Vector2).y > 0.4
	_text(" ".join([mark["label"], away]).strip_edges(), at + Vector2(0, -24 if below else 24), colour)
	if mark["who"] != "":
		_text(mark["who"], at + Vector2(0, -42 if below else -22), Color(WorldLabelsHUD.TEAMMATE, alpha))


## The mark's shape (a different one for each kind, so colour isn't the only sign), with a dark edge.
static func draw_shape(ci: CanvasItem, kind: Kind, at: Vector2, radius: float, colour: Color) -> void:
	for layer: Array in [[radius + 3.0, Color(0, 0, 0, colour.a * 0.85)], [radius, colour]]:
		var r: float = layer[0]
		var points := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
		if kind == Kind.LOOT:
			var h := r * 0.8
			points = PackedVector2Array([at + Vector2(-h, -h), at + Vector2(h, -h), at + Vector2(h, h), at + Vector2(-h, h)])
		elif kind == Kind.ENEMY:
			var w := r * 1.1
			points = PackedVector2Array([at + Vector2(0, -r * 1.1), at + Vector2(w, r * 0.8), at + Vector2(-w, r * 0.8)])
		ci.draw_colored_polygon(points, layer[1])
	if radius < 6.0:
		return
	var dark := Color(0, 0, 0, colour.a)
	if kind == Kind.ENEMY:
		ci.draw_rect(Rect2(at + Vector2(-1.5, -4), Vector2(3, 6)), dark)
		ci.draw_rect(Rect2(at + Vector2(-1.5, 3.5), Vector2(3, 3)), dark)
	else:
		ci.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), dark)


## A small line of text centred on `at`, with a dark edge.
func _text(text: String, at: Vector2, colour: Color) -> void:
	var box := Rect2(at - Vector2(150, 10), Vector2(300, 20))
	for offset: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(0, 2)]:
		HudStyle.draw_centered(self, text, Rect2(box.position + offset, box.size), 20, Color(0, 0, 0, colour.a * 0.85), null, false)
	HudStyle.draw_centered(self, text, box, 20, colour, null, false)
