class_name OnlineBadge
extends HBoxContainer
## Whether you're online or offline, as words with a light beside them (0.41.45, owner: the PvE / PvP button was "just
## weird", it should be "some indicator like text on your screen"). On the menu's top bar by the SIGN IN button, and in
## the walkable hideout's top left corner. In the queue it says that instead, with how long you've waited (0.43.7).
## Only says it: SIGN IN / ACCOUNT changes it (Hideout.switch_mode).

## Green: signed in, on the PvP stash. Yellow: on it but not signed in (nothing works yet). Grey: the PvE stash.
const LIGHTS := {"online": HudStyle.LIFE, "waiting": HudStyle.HAZARD, "offline": Color("8b929a"), "queue": HudStyle.HAZARD}
const WORDS := {"online": ["ONLINE", "PvP"], "waiting": ["NOT SIGNED IN", "PvP"], "offline": ["OFFLINE", "PvE solo"]}

var state := ""
var _light: Control
var _title: Label
var _under: Label
var _big := false


## `big` for the hideout's corner (over the 3D room), else sized for the top bar.
func _init(big := false) -> void:
	name = "OnlineBadge"
	_big = big
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10 if big else 7)
	_light = Control.new()
	_light.custom_minimum_size = Vector2.ONE * (16 if big else 12)
	_light.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, _light.size)
		_light.draw_rect(r, Color.BLACK)
		_light.draw_rect(r.grow(-2), LIGHTS.get(state, LIGHTS["offline"])))
	add_child(_light)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -4 if big else -5)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lines)
	_title = UiKit.heading("", 30 if big else 20)
	_under = UiKit.note("")
	lines.add_child(_title)
	lines.add_child(_under)
	refresh()


static func state_now() -> String:
	if Network.main.is_client() and Network.main.queued:
		return "queue"
	if Profile.mode != Profile.ONLINE:
		return "offline"
	return "online" if Network.main.signed_in() else "waiting"


## Both lines, as one string.
func text() -> String:
	return "%s · %s" % [_title.text, _under.text]


func refresh() -> void:
	var now := state_now()
	visible = GameSettings.pvp_stash_on() or now == "queue"
	if now == "queue":
		_say_queue()
	if now == state:
		return
	state = now
	if now != "queue":
		_title.text = WORDS[now][0]
		_under.text = WORDS[now][1]
	_title.add_theme_color_override("font_color", LIGHTS[now] if now != "offline" else HudStyle.INK)
	_light.queue_redraw()


## The queue: the time you've waited, and in the hideout's corner how many wait with you (or are ahead, with every raid full)
## and for which map.
func _say_queue() -> void:
	var net := Network.main
	_title.text = "IN QUEUE" if net.queue_ahead < 0 else "IN LINE"
	_under.text = net.queue_time()
	if _big:
		_title.text += " " + net.queue_time()
		_under.text = "%d/%d players" % [maxi(net.queue_waiting, 1), Matchmaker.MAX_PLAYERS] if net.queue_ahead < 0 else "%d ahead of you" % net.queue_ahead
		_under.text += " · " + String(RaidMap.MAPS[clampi(net.party_map, 0, RaidMap.MAPS.size() - 1)][0]).capitalize()


func _process(_delta: float) -> void:
	refresh()
