class_name OnlineBadge
extends HBoxContainer
## Whether you're online or offline, as words with a light beside them (0.41.45, owner: the PvE / PvP button was "just
## weird", it should be "some indicator like text on your screen"). On the menu's top bar by the SIGN IN button, and in
## the walkable hideout's top left corner. Only says it: SIGN IN / ACCOUNT changes it (Hideout.switch_mode).

## Green: signed in, on the PvP stash. Yellow: on it but not signed in (nothing works yet). Grey: the PvE stash.
const LIGHTS := {"online": HudStyle.LIFE, "waiting": HudStyle.HAZARD, "offline": Color("8b929a")}
const WORDS := {"online": ["ONLINE", "PvP"], "waiting": ["NOT SIGNED IN", "PvP"], "offline": ["OFFLINE", "PvE solo"]}

var state := ""
var _light: Control
var _title: Label
var _under: Label


## `big` for the hideout's corner (over the 3D room), else sized for the top bar.
func _init(big := false) -> void:
	name = "OnlineBadge"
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
	if Profile.mode != Profile.ONLINE:
		return "offline"
	return "online" if Network.main.signed_in() else "waiting"


## Both lines, as one string.
func text() -> String:
	return "%s · %s" % [_title.text, _under.text]


func refresh() -> void:
	visible = GameSettings.pvp_stash_on()
	var now := state_now()
	if now == state:
		return
	state = now
	_title.text = WORDS[now][0]
	_title.add_theme_color_override("font_color", LIGHTS[now] if now != "offline" else HudStyle.INK)
	_under.text = WORDS[now][1]
	_light.queue_redraw()


func _process(_delta: float) -> void:
	refresh()
