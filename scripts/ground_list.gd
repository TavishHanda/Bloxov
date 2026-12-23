class_name GroundList
extends RefCounted
## The dropped items near you, as one grid in the inventory (0.40.91, owner: "when you're walking past items on the
## ground and you're in your inventory, it'll show you the dropped items, and when you walk past them it'll stop showing
## them"). The grid holds the items' own stacks, so LootUI moves them like anything else; after each change `sync`
## works out what you took, used or put down and does it to the items in the world (online: asks the server, which can
## say no when someone else was quicker).

## Nearer than this they come on the list (if no wall is between); they go off it a little further out.
const REACH := 2.5
const LEAVE := 3.0
const WIDTH := 6
const HEIGHT := 6

## The grid's height changed: the view has to be built again.
signal resized

var player: Player
var grid := GridInventory.new("On the ground", WIDTH, HEIGHT)
## ItemStack -> its GroundItem.
var _items := {}
var _quiet := false
## What we took whole, for `undo`: the ground item's name -> the stack.
var _taken := {}
## Things put down in a cell of the list, waiting for their item to appear: [id, count, cell, rotated].
var _spots: Array = []


func _init(owner_player: Player) -> void:
	player = owner_player
	grid.changed.connect(sync)


## Looks round again. True if anything came or went.
func refresh() -> bool:
	var moved := false
	var at := player.global_position
	for stack: ItemStack in _items.keys():
		var item: GroundItem = _items[stack] if is_instance_valid(_items[stack]) else null
		if item == null or item.is_queued_for_deletion() or item.global_position.distance_to(at) > LEAVE:
			_items.erase(stack)
			grid.stacks.erase(stack)
			moved = true
	var fresh: Array[GroundItem] = []
	for node in RaidScope.nodes(player, GroundItem.GROUP):
		var item := node as GroundItem
		if not _items.has(item.stack) and not item.is_queued_for_deletion() \
				and item.global_position.distance_to(at) <= REACH and _in_sight(item):
			fresh.append(item)
	fresh.sort_custom(func(a: GroundItem, b: GroundItem) -> bool:
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for item in fresh:
		_place(item)
		moved = true
	if moved:
		_fit_height()
		_say_changed()
	return moved


## Forgets the list (the screen closed). Nothing happens to the items.
func clear() -> void:
	_items.clear()
	_spots.clear()
	grid.stacks.clear()
	grid.height = HEIGHT
	_shown_height = HEIGHT


## Draws it again: an item on it changed (someone took some of a stack).
func redraw() -> void:
	_say_changed()


func item_of(stack: ItemStack) -> GroundItem:
	return _items.get(stack)


func _say_changed() -> void:
	_quiet = true
	grid.changed.emit()
	_quiet = false


func _in_sight(item: GroundItem) -> bool:
	var query := PhysicsRayQueryParameters3D.create(player.camera.global_position, item.global_position + Vector3.UP * 0.12, GroundItem.LAYER_WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _place(item: GroundItem) -> void:
	var stack := item.stack
	var spot := []
	for i in _spots.size():
		if _spots[i][0] == stack.id and _spots[i][1] == stack.count:
			var cell: Vector2i = _spots[i][2]
			if grid.fits(stack.id, cell.x, cell.y, _spots[i][3]):
				spot = [cell.x, cell.y, _spots[i][3]]
			_spots.remove_at(i)
			break
	if spot.is_empty():
		spot = free_spot(grid, stack.id)
		grid.height = maxi(grid.height, spot[1] + ItemDB.rotated_size(stack.id, spot[2]).y)
	stack.set_spot(Vector2i(spot[0], spot[1]), spot[2])
	grid.stacks.append(stack)
	_items[stack] = item


## Where `id` goes on the list, as [x, y, rotated]: the spot GridInventory.find_spot would give after growing the list
## a row at a time until it gave one. Worked out in one go, because asking row by row stalled the game for a fifth of a
## second when the inventory opened on a big pile (0.41.6).
static func free_spot(list: GridInventory, id: String) -> Array:
	var full := PackedInt32Array()   # one bit per taken cell, one number per row
	for stack in list.stacks:
		var rect := stack.rect()
		while full.size() < rect.end.y:
			full.append(0)
		for y in range(rect.position.y, rect.end.y):
			full[y] |= ((1 << rect.size.x) - 1) << rect.position.x
	var best := []
	var best_end := 0
	for rotated: bool in [false, true]:
		var spot := _first_free(full, list.width, ItemDB.rotated_size(id, rotated))
		var end := spot.y + ItemDB.rotated_size(id, rotated).y
		if end <= list.height:   # (it fits as the list is: the way up it is in the inventory wins)
			return [spot.x, spot.y, rotated]
		if best.is_empty() or end < best_end:
			best = [spot.x, spot.y, rotated]
			best_end = end
	return best


## The highest, then leftmost, place for a `size` thing in `width` columns, the rows below the last one being empty.
static func _first_free(full: PackedInt32Array, width: int, size: Vector2i) -> Vector2i:
	for y in full.size():
		var taken := 0
		for row in range(y, mini(y + size.y, full.size())):
			taken |= full[row]
		for x in width - size.x + 1:
			if taken & (((1 << size.x) - 1) << x) == 0:
				return Vector2i(x, y)
	return Vector2i(0, full.size())


## Back down to its usual height once the extra rows are empty; the view is rebuilt when it changes.
var _shown_height := HEIGHT

func _fit_height() -> void:
	var need := HEIGHT
	for stack in grid.stacks:
		need = maxi(need, stack.rect().end.y)
	grid.height = need
	if need != _shown_height:
		_shown_height = need
		resized.emit()


## Does to the world what was done to the list since last time.
func sync() -> void:
	if _quiet:
		return
	# What was taken or used first, so that it's yours when the rest of it asks the server for something.
	for pass_puts in [false, true]:
		for stack: ItemStack in _items.keys():
			var item: GroundItem = _items[stack] if is_instance_valid(_items[stack]) else null
			if item == null:
				_items.erase(stack)
				continue
			var gone := not grid.stacks.has(stack)
			var now := [] if gone else GroundItem.data_of(stack)
			if now == item.synced:
				continue
			if pass_puts != (not gone and stack.count > int(item.synced[1])):
				continue
			if Network.main.in_online_raid():
				Network.main.change_ground(String(item.name), item.synced, now)
			if gone:
				_taken[String(item.name)] = stack
				_items.erase(stack)
				item.queue_free()
			else:
				var parts_before: Dictionary = item.synced[7]
				item.synced = now
				if parts_before != stack.attachments and item.has_node("Look"):
					item.show_look()
	var put_down: Array[ItemStack] = []
	for stack in grid.stacks:
		if not _items.has(stack):
			put_down.append(stack)
	if put_down.is_empty():
		return
	for stack in put_down:
		grid.stacks.erase(stack)
		_spots.append([stack.id, stack.count, Vector2i(stack.x, stack.y), stack.rotated])
		if _spots.size() > 8:
			_spots.pop_front()
		player.drop_on_ground(stack)
	refresh.call_deferred()


## The server refused a change of ours to item `id` (someone else was quicker): what we took goes away again, what we put
## on it comes back. `before` and `after` as we sent them.
func undo(id: String, before: Array, after: Array) -> void:
	var inventory := player.inventory
	if after.is_empty():
		_take_back(inventory, _taken.get(id), before[0], int(before[1]))
		_taken.erase(id)
		return
	var had := NetGuard.count_stacks([before], {})
	var left := NetGuard.count_stacks([after], {})
	for thing: String in had.keys() + left.keys():
		var over := int(had.get(thing, 0)) - int(left.get(thing, 0))
		if over > 0:
			_take_back(inventory, null, thing, over)
		elif over < 0 and had.has(thing) or not had.has(thing):
			inventory.add(thing, -over)


## Takes `count` of `id` off us: `stack` itself if we still have it as it was, else any.
func _take_back(inventory: Inventory, stack: ItemStack, id: String, count: int) -> void:
	for slot in Inventory.SLOTS:
		if stack != null and inventory.equipped(slot) == stack:
			if inventory.can_unequip(slot):
				inventory.unequip(slot)
			return
	for one in inventory.grids():
		if stack != null and one.stacks.has(stack) and stack.count == count:
			one.remove(stack)
			return
	inventory.take(id, count)
