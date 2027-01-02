class_name GridView
extends Control
## Draws one GridInventory as cells with ItemTiles on top, and the drop preview while dragging.

## Cell size in pixels, the same in every grid, so an item is as big in a backpack as in the stash (owner; big
## packs drew smaller cells until now). 40, not 48: a Raid Pack is 7 wide and the hideout screen has to fit 720p.
const CELL := 40
## Shared with EquipSlotView: cell background, and the drop highlight when an item can / can't go there.
const BG_COLOR := Color(0.07, 0.078, 0.09, 0.95)  # HudStyle.DEEP, a touch see-through
const DROP_OK := Color(0.3, 1.0, 0.4, 0.28)
const DROP_BAD := Color(1.0, 0.3, 0.25, 0.28)

var grid: GridInventory
var ui: LootUI


func _init(target: GridInventory, owner_ui: LootUI) -> void:
	grid = target
	ui = owner_ui
	custom_minimum_size = Vector2(grid.width, grid.height) * CELL
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	grid.changed.connect(rebuild)
	rebuild()


func _exit_tree() -> void:
	if grid.changed.is_connected(rebuild):
		grid.changed.disconnect(rebuild)


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for stack in grid.stacks:
		if stack == ui.drag_stack:
			continue
		var tile := ItemTile.new(stack, grid, ui)
		tile.position = Vector2(stack.x, stack.y) * CELL
		add_child(tile)
	queue_redraw()


func cell_at_global(pos: Vector2) -> Vector2i:
	var local := pos - global_position
	return Vector2i(floori(local.x / CELL), floori(local.y / CELL))


func _draw() -> void:
	InvLook.draw_cells(self, Vector2i(grid.width, grid.height), CELL)
	if ui.drag_stack != null and ui.hover_view == self:
		var at := ui.drop_cell(self)
		var color := DROP_OK if ui.can_drop_at(self, at) else DROP_BAD
		draw_rect(Rect2(Vector2(at) * CELL, Vector2(ui.drag_size()) * CELL), color)
