class_name ModeCard
extends Button
## One of the two big cards on the main screen (0.41.53, owner: "give you an option to pick PvE or PvP" on Steam):
## who you're up against as a picture, what the mode is, and where its stash is kept. Pressing it picks it (a brass
## edge and a PICKED tag); PLAY under the cards starts the one that's picked (TitleScreen).

const SIZE := Vector2(452, 262)
const PICTURE_HEIGHT := 134.0
## Per mode: the name, what it is in two words, the picture's glow, who stands in it, and the lines under it.
const MODES := {
	Profile.SOLO: {"title": "PvE", "under": "SOLO · OFFLINE", "glow": Color("b8692f"),
		"figures": ["res://assets/textures/war_table/raijin.png", "res://assets/textures/war_table/bon.png", "res://assets/textures/war_table/volt.png"],
		"lines": ["You against Scavs, Raiders and bosses.", "No account. Stash saved on this device."]},
	Profile.ONLINE: {"title": "PvP", "under": "ONLINE", "glow": Color("2f8f86"),
		"figures": ["res://assets/textures/skins/voss_field.png", "res://assets/textures/skins/patch_field.png", "res://assets/textures/skins/sable_urban.png"],
		"lines": ["Raids against other players, solo or in a party.", "Its own stash, saved on the server."]},
}

var mode := ""
var _tag: Label
var _account: Label


func _init(which: String) -> void:
	mode = which
	var info: Dictionary = MODES[which]
	name = "Card_" + which
	toggle_mode = true
	custom_minimum_size = SIZE
	clip_contents = true
	UiKit.card_style(self, Color.BLACK, HudStyle.FACE_DK)
	var rows := VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	rows.add_theme_constant_override("separation", 0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	var picture := Control.new()
	picture.custom_minimum_size.y = PICTURE_HEIGHT
	picture.clip_contents = true
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(picture)
	var back := ColorRect.new()
	back.color = HudStyle.DEEP
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(back)
	var glow := UiKit.glow(info["glow"], 0.7)
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.add_child(glow)
	var figures: Array = info["figures"]
	for i: int in [0, 2, 1]:   # (the middle one stands in front)
		picture.add_child(_figure(load(figures[i]), 0.5 + (i - 1) * 0.27, 1.0 if i == 1 else 0.86))
	_tag = UiKit.tag("PICKED", HudStyle.BRASS)
	_tag.position = Vector2(8, 8)
	_tag.visible = false
	picture.add_child(_tag)
	var words := UiKit.margin(rows, 10)
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(head)
	head.add_child(UiKit.heading(info["title"], 40))
	var under := UiKit.note(info["under"], HudStyle.BRASS_HI)
	under.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(under)
	for line: String in info["lines"]:
		words.add_child(UiKit.note(line, HudStyle.INK))
	_account = UiKit.note("", HudStyle.HAZARD)
	_account.visible = false
	words.add_child(_account)
	toggled.connect(func(on: bool) -> void: _tag.visible = on)


## A line about signing in, under the others ("" = none).
func set_account_line(text: String) -> void:
	_account.text = text
	_account.visible = text != ""


## Head and shoulders of one figure, `along` the picture (0-1).
static func _figure(texture: Texture2D, along: float, scale: float) -> TextureRect:
	var used := texture.get_image().get_used_rect()   # (the pictures have empty space round them)
	var bust := AtlasTexture.new()
	bust.atlas = texture
	bust.region = Rect2(used.position, Vector2(used.size.x, used.size.y * 0.55))
	var r := TextureRect.new()
	r.texture = bust
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = along
	r.anchor_right = along
	r.anchor_top = 1.0
	r.anchor_bottom = 1.0
	var height := (PICTURE_HEIGHT - 6.0) * scale
	var width := height * bust.region.size.x / bust.region.size.y
	r.offset_left = -width / 2.0
	r.offset_right = width / 2.0
	r.offset_top = -height
	return r
