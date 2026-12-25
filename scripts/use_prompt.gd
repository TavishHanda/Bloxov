class_name UsePrompt
extends Label
## What the use key does right now in the walkable hideout ("[F] Talk to Rook"), in the lower middle: the key as a yellow
## cap like the MENU hint's (0.41.45, owner: the USE box in the corner looked "out of date compared to everything else").
## On touch there's no key: the words alone, and the yellow USE button does it.

const HEIGHT := 32.0
const GAP := 12.0
const WIDTH := 600.0

var key := ""


func _init() -> void:
	name = "UsePrompt"
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH, 40)
	position = Vector2(-WIDTH * 0.5, -150)
	HudStyle.style_label(self, 30)


## `words` with `new_key`'s cap before them ("" = just the words); nothing shows without words.
func say(words: String, new_key: String) -> void:
	visible = words != ""
	if words == text and new_key == key:
		return
	text = words
	key = new_key
	var shift := 0.0 if key == "" else (HudStyle.yellow_cap_width(key) + GAP) * 0.5   # (cap and words centred together)
	offset_left = -WIDTH * 0.5 + shift
	offset_right = WIDTH * 0.5 + shift
	queue_redraw()


func _draw() -> void:
	if key == "":
		return
	var cap := HudStyle.yellow_cap_width(key)
	var lines := text.split("\n")   # (what the key does is the last line: the trophy case has a trophy's words above it)
	var words := HudStyle.text_width(lines[-1], 30)
	var middle := size.y * 0.5 + (lines.size() - 1) * 0.5 * (get_line_height() + get_theme_constant("line_spacing"))
	HudStyle.draw_yellow_cap(self, Rect2(roundf((size.x - words) * 0.5 - GAP - cap), roundf(middle - HEIGHT * 0.5), cap, HEIGHT), key)
