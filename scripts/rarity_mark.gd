class_name RarityMark
extends RefCounted
## A small mark that says an item's rarity without its colour, for colour-blind players: one little block for common,
## up to five for legendary (the shop's skins use the same ranks). In the rarity's colour with a black edge.

const RANKS := ["common", "uncommon", "rare", "epic", "legendary"]


static func color_of(rarity: String) -> Color:
	return ItemDB.RARITY_COLORS.get(rarity, Color.WHITE)


## How much room the mark takes at `scale`.
static func size(rarity: String, scale := 1.0) -> Vector2:
	return Vector2((RANKS.find(rarity) + 1) * 5 - 1, 4) * scale


## Draws the mark with its top-left corner at `at`.
static func draw(ci: CanvasItem, at: Vector2, rarity: String, scale := 1.0, alpha := 1.0) -> void:
	var color := Color(color_of(rarity), alpha)
	var edge := Color(0, 0, 0, 0.85 * alpha)
	at = at.round()
	for i in RANKS.find(rarity) + 1:
		var pip := Rect2(at + Vector2(i * 5, 0) * scale, Vector2(4, 4) * scale)
		ci.draw_rect(pip.grow(1), edge)
		ci.draw_rect(pip, color)


## The mark laid over a card or picture (add it as its child) in one of its corners, `inset` pixels in.
static func node(rarity: String, corner := CORNER_TOP_LEFT, inset := 4.0, scale := 1.5) -> Control:
	var mark := Control.new()
	mark.name = "RarityMark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_meta("rarity", rarity)
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.draw.connect(func() -> void:
		var room := size(rarity, scale)
		var right := corner in [CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT]
		var bottom := corner in [CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]
		draw(mark, Vector2(mark.size.x - inset - room.x if right else inset, mark.size.y - inset - room.y if bottom else inset), rarity, scale))
	return mark


static func of_item(id: String) -> String:
	return ItemDB.ITEMS[id]["rarity"]
