class_name BoxCard
extends PanelContainer
## One of Ming's boxes on his screen (0.41.9, owner: "add an actual gear box, like a drawing of it"): its picture (the lid
## lifts while you point at it), a bar split by how likely each rarity is, everything that can be inside with its
## chance, and the price. All of it is on the card, not behind a hover: phones have none, and the odds must show
## before you pay (STORE_RULES.md section 5).

const PICTURE_HEIGHT := 148.0
const ROW_HEIGHT := 24.0

signal bought

var box := ""
var _picture: TextureRect
var _glow: TextureRect


func _init(which: String) -> void:
	box = which
	name = "BoxCard_" + box
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var plate := UiKit.box(UiKit.PANEL_DARK.darkened(0.25), Color(HudStyle.BRASS, 0.6), 2, 4, 10)
	add_theme_stylebox_override("panel", plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	var stand := Control.new()
	stand.custom_minimum_size.y = PICTURE_HEIGHT
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stand)
	_glow = UiKit.glow(HudStyle.BRASS, 0.3)
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.modulate.a = 0.5
	stand.add_child(_glow)
	_picture = UiKit.picture(Traders.box_picture(box), Vector2.ZERO)
	_picture.name = "Picture"
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	stand.add_child(_picture)

	var title := UiKit.heading(str(Traders.BOXES[box]["name"]).to_upper(), 30, HudStyle.BRASS)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var odds := Traders.box_odds(box)
	column.add_child(_rarity_bar(odds))
	for entry: Array in odds:
		column.add_child(_row(entry))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var button := UiKit.icon_button(ItemDB.money(int(Traders.BOXES[box]["price"])), "cash", HudStyle.FACE, 20, 2)
	button.name = "BuyButton"
	button.custom_minimum_size.y = 44
	button.pressed.connect(func() -> void: bought.emit())
	column.add_child(button)
	mouse_entered.connect(_lift.bind(true))
	mouse_exited.connect(_lift.bind(false))


## The lid lifts and something shines in there (pointing at the buy button counts as pointing at the card).
func _lift(up: bool) -> void:
	_picture.texture = Traders.box_picture(box, up)
	_glow.modulate.a = 1.0 if up else 0.5


static func percent(chance: float) -> String:
	return str(snappedf(chance, 0.1)).trim_suffix(".0") + "%"


static func rarity_of(key: String) -> String:
	return str(ItemDB.item(key)["rarity"]) if ItemDB.ITEMS.has(key) else key


## A strip split into the rarities' colours, each as wide as it is likely.
func _rarity_bar(odds: Array) -> Control:
	var chances := {}
	for entry: Array in odds:
		var rarity := rarity_of(entry[2])
		chances[rarity] = float(chances.get(rarity, 0.0)) + float(entry[1])
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	bar.custom_minimum_size.y = 10
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for rarity: String in ItemDB.RARITY_COLORS:
		if not chances.has(rarity):
			continue
		var part := ColorRect.new()
		part.color = ItemDB.RARITY_COLORS[rarity]
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_stretch_ratio = chances[rarity]
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(part)
	return bar


## One line of the odds: an item's picture, name and chance; for a whole rarity, the pictures of everything in it.
func _row(entry: Array) -> Control:
	var key: String = entry[2]
	var single := ItemDB.ITEMS.has(key)
	var color: Color = ItemDB.RARITY_COLORS[rarity_of(key)]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size.y = ROW_HEIGHT if single else ROW_HEIGHT * 1.4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if single:
		var picture := UiKit.item_picture(key, Vector2(44, ROW_HEIGHT))
		picture.add_child(RarityMark.node(rarity_of(key), CORNER_BOTTOM_LEFT, 0.0, 1.0))
		row.add_child(picture)
	var label := UiKit.note(str(entry[0]) if single else key.capitalize(), color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if not single:
		for id in Traders.box_items(box, key):
			row.add_child(UiKit.item_picture(id, Vector2(19, ROW_HEIGHT)))
	var chance := UiKit.note(percent(entry[1]), HudStyle.INK)
	chance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chance.custom_minimum_size.x = 46
	row.add_child(chance)
	return row
