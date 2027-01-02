class_name GunPartsCard
extends Control
## The little card beside a gun you point at in a grid (stash, bag, pockets, a body, the ground, a trader's sell
## list): each of its attachment slots with the picture and name of what's on it, so you don't have to equip a gun to
## see (0.43.16, playtest). An equipped gun needs none: its slots are already on it (EquipSlotView).
## LootUI and the trader screen each own one. Looks only: the mouse goes straight through it.

const WIDTH := 240.0
const ROW := 30.0
const PAD := 8.0
const HEAD := 22.0
const SLOT_WORDS := {"scope": "Scope", "sight": "Sight", "barrel": "Barrel", "grip": "Grip", "mag": "Magazine"}

var stack: ItemStack
## Set by its owner: true while the card should stay out of the way (a drag, a menu up).
var out_of_the_way := Callable()
## What it hangs beside (the gun's tile or row). Gone, hidden or freed: so is the card.
var _anchor: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 20


func _process(_delta: float) -> void:
	if _anchor != null:
		place()


func show_for(gun: ItemStack, anchor: Control) -> void:
	if ItemDB.kind(gun.id) != "weapon" or ItemDB.attachment_slots(gun.id).is_empty():
		return
	stack = gun
	_anchor = anchor
	size = Vector2(WIDTH, HEAD + ItemDB.attachment_slots(gun.id).size() * ROW + PAD)
	place()
	queue_redraw()


func dismiss(anchor: Control) -> void:
	if anchor == _anchor:
		_anchor = null
		visible = false


## [[slot, what's on it ("" = nothing), the words for its row], ...]
func rows() -> Array:
	var result := []
	for slot: String in ItemDB.attachment_slots(stack.id):
		var part: String = stack.attachments.get(slot, "")
		result.append([slot, part, ItemDB.display_name(part) if part != "" else "%s: empty" % SLOT_WORDS.get(slot, slot)])
	return result


## To the right of the gun, or its left where there's no room, and always on the screen.
func place() -> void:
	if _anchor == null or not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree():
		_anchor = null
		visible = false
		return
	if out_of_the_way.is_valid() and out_of_the_way.call():
		visible = false
		return
	var screen := get_viewport_rect().size
	var rect := _anchor.get_global_rect()
	var at := Vector2(rect.end.x + 6.0, rect.position.y)
	if at.x + size.x > screen.x:
		at.x = rect.position.x - size.x - 6.0
	global_position = at.clamp(Vector2.ZERO, (screen - size).max(Vector2.ZERO)).round()
	visible = true


func _draw() -> void:
	if stack == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect.grow(2), HudStyle.OUTLINE)
	draw_rect(rect, HudStyle.DEEP)
	draw_rect(rect, HudStyle.BRASS, false, 1.0)
	var font := HudStyle.spaced_font(20)
	draw_string(font, Vector2(PAD, HEAD - 5.0), "ATTACHMENTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, HudStyle.BRASS)
	var y := HEAD
	for row: Array in rows():
		var part: String = row[1]
		var box := Rect2(PAD, y + 2.0, EquipSlotView.PART_SIZE, EquipSlotView.PART_SIZE)
		var color := ItemDB.color(part) if part != "" else Color(1, 1, 1, 0.2)
		draw_rect(box, color.darkened(0.7) if part != "" else Color(0, 0, 0, 0.35))
		if part != "":
			EquipSlotView.draw_part_picture(self, part, box)
		draw_rect(box, color, false, 1.0)
		draw_string(font, Vector2(box.end.x + 8.0, y + 21.0), row[2], HORIZONTAL_ALIGNMENT_LEFT,
			size.x - box.end.x - 12.0, 20, color if part != "" else Color(1, 1, 1, 0.45))
		y += ROW
