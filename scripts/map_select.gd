class_name MapSelect
extends Control
## The war table (0.33.9, owner: "a huge map where they can select the map"; redone in 0.41.24, owner: "way nicer. It looks
## like a prototype version"). Left: a painted chart of the Bloxov border region (tools/make_war_chart.py) with a photo of
## each raid map (RaidMap.MAPS) pinned to its place. Right: the picked one's file: its picture, how hard it is, how long,
## who's in charge there, and the button that goes: START RAID solo, QUEUE online (0.41.24, owner: "queue straight from
## there"). Solo the pick sets the map straight away; online the party's leader picks (Hideout.pick_map sends it to the
## server) and everyone else sees the leader's choice.

signal picked(index: int)
## The big button: solo it starts a raid, online it queues or leaves the queue (Hideout.press_map_go).
signal go
signal closed

## What the file says about each map (the same order as RaidMap.MAPS). at: its pin on the chart (chart pixels), photo: where
## its photo hangs from there (screen pixels, the photo's middle), danger: 1-3.
const INFO := [
	{"at": Vector2(170, 268), "photo": Vector2(-190, 30), "danger": 1, "minutes": 10,
		"tag": "The border town and the hills round it. Soft haze, tight streets and a town hall somebody is guarding.",
		"bosses": [["BON", "bon"]]},
	{"at": Vector2(330, 214), "photo": Vector2(40, -210), "danger": 3, "minutes": 15,
		"tag": "The Landing, the drillship Leviathan, and Site Zero under the sea. The hardest raid there is.",
		"bosses": [["RAIJIN", "raijin"], ["ACE", "ace"], ["ORBIT", "orbit"]]},
	# (0.40.2, map 3) an abandoned amusement park inland, by the lake and the highway
	{"at": Vector2(176, 112), "photo": Vector2(-190, 10), "danger": 2, "minutes": 12,
		"tag": "An abandoned amusement park: tall rides, the hotel, the lake, and The Works underneath it all.",
		"bosses": [["VOLT", "volt"]]},
]
const DANGER := ["", "RISKY", "DANGEROUS", "DEADLY"]
const DANGER_COLORS := [Color.WHITE, Color("8fd14f"), Color("f4a030"), Color("e2503c")]
const CHART := "res://assets/textures/war_table/chart.png"
const PORTRAIT := "res://assets/textures/war_table/%s.png"
const CHART_SIZE := Vector2(432, 360)
const FILE_WIDTH := 400.0
const PHOTO := Vector2(236, 168)
const JOB_WIDTH := 350.0
const PAPER := Color("e9e0c8")

## The map picked now, and whether it can be changed here (false: a party member, or in the queue).
var selected := 0
var can_pick := true
var locked_note := ""
## What the big button says and whether it can be pressed (set by the hideout, which knows about the queue).
var go_text := "START RAID"
var go_note := ""
var go_enabled := true
var go_waiting := false

var _markers: Array[Button] = []
var _chart: TextureRect
var _pins: Control
var _note: Label
var _title: Label
var _tag: Label
var _picture: TextureRect
var _facts: HBoxContainer
var _danger: Label
var _danger_bar: Control
var _bosses: HBoxContainer
var _boss_title: Label
var _job_panel: PanelContainer
var _job: VBoxContainer
var _go: Button
var _go_note: Label
var _back: Button
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_chart = TextureRect.new()
	_chart.texture = load(CHART)
	_chart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chart)
	# The strings go under the photos, the pins on top.
	var strings := Control.new()
	strings.set_anchors_preset(Control.PRESET_FULL_RECT)
	strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strings.draw.connect(func() -> void: _draw_strings(strings))
	add_child(strings)
	for i in RaidMap.MAPS.size():
		_markers.append(_build_photo(i))
		add_child(_markers[i])
	_pins = Control.new()
	_pins.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pins.draw.connect(_draw_pins)
	add_child(_pins)
	var title := UiKit.tag("  WAR TABLE  ", HudStyle.BRASS)
	title.add_theme_font_size_override("font_size", 40)
	title.position = Vector2(20, 16)
	add_child(title)
	_note = UiKit.note("", HudStyle.INK)
	_note.add_theme_stylebox_override("normal", UiKit.box(Color(0.06, 0.07, 0.08, 0.82), Color.BLACK, 2, 2, 10))
	add_child(_note)
	_job_panel = PanelContainer.new()   # (on the chart: the file has no room left)
	_job_panel.name = "InsideJob"
	_job_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_job_panel.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.PANEL_DARK, 0.94), HudStyle.BRASS, 2, 3, 12))
	add_child(_job_panel)
	_job = VBoxContainer.new()
	_job.add_theme_constant_override("separation", 2)
	_job_panel.add_child(_job)
	_build_file()
	resized.connect(refresh)
	refresh()


## A photo of the map on a white card, slightly crooked, with its name under it.
func _build_photo(i: int) -> Button:
	var b := Button.new()
	b.name = "Map%d" % i
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = String(RaidMap.MAPS[i][0])
	b.custom_minimum_size = PHOTO
	b.size = PHOTO
	b.pivot_offset = PHOTO * 0.5
	b.rotation_degrees = [-2.0, 1.6, 1.4][i % 3]
	b.pressed.connect(_pick.bind(i))
	b.mouse_entered.connect(func() -> void: _pop(b, 1.05))
	b.mouse_exited.connect(func() -> void: _pop(b, 1.0))
	var picture := _photo_of(i)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.offset_left = 9
	picture.offset_top = 9
	picture.offset_right = -9
	picture.offset_bottom = -39
	b.add_child(picture)
	var words := UiKit.heading(String(RaidMap.MAPS[i][0]), 30, HudStyle.DEEP)
	words.name = "Words"
	words.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	words.offset_top = -38
	words.offset_bottom = -4
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(words)
	return b


func _photo_of(i: int) -> TextureRect:
	var r := TextureRect.new()
	var screen: Array = LoadingScreen.MAP_SCREENS.get(RaidMap.MAPS[i][1], [LoadingScreen.PICTURE])
	r.texture = load(LoadingScreen.card_of(screen[0]))
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _pop(b: Button, to: float) -> void:
	b.create_tween().tween_property(b, "scale", Vector2.ONE * to, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The right side: the picked map's file.
func _build_file() -> void:
	var panel := PanelContainer.new()
	panel.name = "File"
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -FILE_WIDTH
	LootUI.skin_panel(panel)
	add_child(panel)
	var box := UiKit.margin(panel, 16)
	box.add_theme_constant_override("separation", 10)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color.BLACK, Color.BLACK, 3, 3))
	frame.custom_minimum_size = Vector2(0, 190)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	box.add_child(frame)
	_picture = _photo_of(0)
	frame.add_child(_picture)
	# (the name over the picture's foot, on a shade so it reads on any of them)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0.03, 0.04, 0.05, 0.92))
	g.set_offset(0, 0.45)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(shade)
	_title = UiKit.heading("", 50, PAPER)
	_title.name = "Title"
	_title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_title.size_flags_vertical = Control.SIZE_FILL
	_title.add_theme_stylebox_override("normal", UiKit.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 12))
	frame.add_child(_title)
	_tag = UiKit.note("", HudStyle.INK, true)
	_tag.custom_minimum_size.y = 78   # (three lines, so nothing under it jumps between maps)
	box.add_child(_tag)
	var danger := HBoxContainer.new()
	danger.add_theme_constant_override("separation", 10)
	box.add_child(danger)
	danger.add_child(UiKit.note("DANGER", HudStyle.INK_DIM))
	_danger_bar = Control.new()
	_danger_bar.custom_minimum_size = Vector2(0, 16)
	_danger_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_danger_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_danger_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_bar.draw.connect(_draw_danger)
	danger.add_child(_danger_bar)
	_danger = UiKit.heading("", 20)
	danger.add_child(_danger)
	_facts = HBoxContainer.new()
	_facts.add_theme_constant_override("separation", 8)
	box.add_child(_facts)
	_boss_title = UiKit.note("", HudStyle.BRASS)
	box.add_child(_boss_title)
	_bosses = HBoxContainer.new()
	_bosses.add_theme_constant_override("separation", 8)
	box.add_child(_bosses)
	_go = UiKit.menu_button("", func() -> void: go.emit(), HudStyle.HAZARD, 40, 68)
	_go.name = "GoButton"
	box.add_child(_go)
	_go_note = UiKit.note("", HudStyle.INK_DIM, true)
	_go_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_go_note)
	_back = UiKit.menu_button("BACK", close, HudStyle.FACE_HI, 20, 44)
	_back.name = "Back"
	box.add_child(_back)


func open(index: int, pickable: bool, note := "") -> void:
	selected = clampi(index, 0, RaidMap.MAPS.size() - 1)
	can_pick = pickable
	locked_note = note
	if not visible:
		visible = true
		move_to_front()
	refresh()


## What the big button does now (the hideout sets it whenever the queue changes). `waiting` = in the queue: a quiet
## button, as it leaves it.
func set_go(text: String, note: String, enabled: bool, waiting := false) -> void:
	go_text = text
	go_note = note
	go_enabled = enabled
	go_waiting = waiting
	if _go != null:
		_go.text = text
		_go.disabled = not enabled
		LootUI.style_button(_go, 40, HudStyle.FACE_HI if waiting else HudStyle.HAZARD)
		_go_note.text = note


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		if _job_panel.position.y + _job_panel.size.y != size.y - 16.0:
			_place_job()
		_pins.queue_redraw()


func _pick(index: int) -> void:
	if not can_pick or index == selected:
		return
	selected = index
	UISounds.play(self, UISounds.CLICK, -10.0)
	picked.emit(index)
	refresh()


## Chart pixels -> the screen: the chart covers everything left of the file.
func _on_chart(at: Vector2) -> Vector2:
	return _chart.position + at * _chart.size / CHART_SIZE


## Lays the photos out on the chart and shows the picked map's file.
func refresh() -> void:
	if _markers.is_empty():
		return
	var area := Vector2(maxf(size.x - FILE_WIDTH, 100.0), size.y)
	var scale_up := maxf(area.x / CHART_SIZE.x, area.y / CHART_SIZE.y)
	_chart.size = CHART_SIZE * scale_up
	_chart.position = ((area - _chart.size) * 0.5).round()
	for i in _markers.size():
		var b := _markers[i]
		var on := i == selected
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var card := UiKit.box(PAPER if on or state == "hover" else PAPER.darkened(0.12), HudStyle.HAZARD if on else Color.BLACK, 4 if on else 2, 4 if on else 2)
			card.shadow_color = Color(0, 0, 0, 0.45)
			card.shadow_size = 1
			card.shadow_offset = Vector2(5, 7)
			b.add_theme_stylebox_override(state, card)
		b.disabled = not can_pick and not on
		b.modulate = Color.WHITE if on or can_pick else Color(0.6, 0.6, 0.6)
		var middle := _on_chart(INFO[i]["at"]) + (INFO[i]["photo"] as Vector2)
		b.position = (middle - PHOTO * 0.5).clamp(Vector2(16, 72), area - PHOTO - Vector2(16, 16)).round()
	var info: Dictionary = INFO[selected]
	_note.text = locked_note if not can_pick else "Pick where you raid."
	_note.reset_size()
	_note.position = Vector2(20, size.y - _note.size.y - 16)
	_title.text = String(RaidMap.MAPS[selected][0])
	_picture.texture = (_markers[selected].get_child(0) as TextureRect).texture
	_tag.text = info["tag"]
	_danger.text = DANGER[info["danger"]]
	_danger.add_theme_color_override("font_color", DANGER_COLORS[info["danger"]])
	_danger_bar.queue_redraw()
	UiKit.clear(_facts)
	_facts.add_child(_fact("%d MIN" % info["minutes"], "RAID TIME"))
	_facts.add_child(_fact("UP TO %d" % Matchmaker.MAX_PLAYERS, "PLAYERS"))
	var bosses: Array = info["bosses"]
	_boss_title.text = "BOSS" if bosses.size() == 1 else "BOSSES"
	UiKit.clear(_bosses)
	for boss: Array in bosses:
		_bosses.add_child(_boss_card(boss[0], boss[1], bosses.size() == 1))
	_fill_job()
	set_go(go_text, go_note, go_enabled, go_waiting)
	queue_redraw()
	for child in get_children():
		(child as CanvasItem).queue_redraw()


## The inside job on the picked map (0.43.21): what to look for, what it pays, and how many you've done there.
func _fill_job() -> void:
	UiKit.clear(_job)
	var all := Quests.inside_jobs_of(selected)
	var done := all.filter(func(id: String) -> bool: return Profile.quests_done.has(id)).size()
	var job := Quests.current_inside_job(selected)
	var head := HBoxContainer.new()
	_job.add_child(head)
	var title := UiKit.note("INSIDE JOB FROM %s" % Traders.title(Quests.LIST[job]["trader"]).to_upper() if job != "" else "INSIDE JOBS: ALL DONE", HudStyle.BRASS)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKit.note("%d/%d" % [done, all.size()], HudStyle.INK))
	if job != "":
		_job.add_child(UiKit.heading(Quests.LIST[job]["name"], 30))
		_job.add_child(UiKit.note(Quests.LIST[job]["text"], HudStyle.INK, true))
		_job.add_child(UiKit.note("PAYS " + Quests.reward_text(job), HudStyle.BRASS, true))
	_job_panel.custom_minimum_size.x = JOB_WIDTH
	_place_job.call_deferred()


## Its note sits in the chart's bottom right corner (once its words have wrapped and its height is known).
func _place_job() -> void:
	_job_panel.size = Vector2(JOB_WIDTH, 0)
	_job_panel.position = Vector2(size.x - FILE_WIDTH - JOB_WIDTH - 16.0, size.y - _job_panel.size.y - 16.0)


func _fact(value: String, what: String) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 12))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	card.add_child(lines)
	lines.add_child(UiKit.heading(value, 30))
	lines.add_child(UiKit.tiny(what))
	return card


## A boss: head and shoulders on a red glow, and the name.
func _boss_card(who: String, picture: String, wide: bool) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	card.custom_minimum_size = Vector2(0, 104)
	card.add_theme_stylebox_override("panel", UiKit.box(Color("1c1516"), Color("7c2f27"), 2, 4))
	card.add_child(UiKit.glow(Color("e2503c"), 0.5, Vector2(0.3 if wide else 0.5, 0.5)))
	var row: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	row.add_theme_constant_override("separation", 12 if wide else 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var bust := AtlasTexture.new()
	bust.atlas = load(PORTRAIT % picture)
	bust.region = Rect2(18, 0, 156, 118)
	var face := UiKit.picture(bust, Vector2(130 if wide else 0, 74))
	face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(face)
	var words := UiKit.heading(who, 40 if wide else 20)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(words)
	return card


func _draw_danger() -> void:
	var level: int = INFO[selected]["danger"]
	var w := (_danger_bar.size.x - 8.0) / 3.0
	for k in 3:
		var r := Rect2(k * (w + 4.0), 0, w, _danger_bar.size.y)
		_danger_bar.draw_rect(r, Color.BLACK)
		_danger_bar.draw_rect(r.grow(-2), DANGER_COLORS[level] if k < level else HudStyle.DEEP)


## A red string from each photo to its place.
func _draw_strings(on: Control) -> void:
	for i in _markers.size():
		var from := _markers[i].position + PHOTO * 0.5
		var to := _on_chart(INFO[i]["at"])
		on.draw_line(from + Vector2(2, 4), to + Vector2(2, 4), Color(0, 0, 0, 0.4), 3.0)
		on.draw_line(from, to, Color("c0392b"), 3.0)


## The places' pins (the picked one is yellow, with a ring that spreads), and the tacks that hold the photos.
func _draw_pins() -> void:
	for i in _markers.size():
		var at := _on_chart(INFO[i]["at"])
		var on := i == selected
		var color := HudStyle.HAZARD if on else Color("c0392b")
		if on:
			var t := fposmod(_time * 0.7, 1.0)
			_pins.draw_arc(at, 14.0 + 30.0 * t, 0.0, TAU, 40, Color(color, 0.9 * (1.0 - t)), 3.0)
		_pins.draw_circle(at + Vector2(2, 3), 10.0, Color(0, 0, 0, 0.45))
		_pins.draw_circle(at, 10.0, Color.BLACK)
		_pins.draw_circle(at, 8.0, color)
		_pins.draw_circle(at - Vector2(2.5, 2.5), 2.5, color.lightened(0.6))
		var tack := _markers[i].position + Vector2(PHOTO.x * 0.5, 5)
		_pins.draw_circle(tack + Vector2(1, 2), 6.0, Color(0, 0, 0, 0.4))
		_pins.draw_circle(tack, 6.0, Color.BLACK)
		_pins.draw_circle(tack, 4.5, color)
	# the file's edge throws a shadow on the chart
	for k in 10:
		_pins.draw_rect(Rect2(size.x - FILE_WIDTH - k * 2 - 2, 0, 2, size.y), Color(0, 0, 0, 0.3 * (1.0 - k / 10.0)))
