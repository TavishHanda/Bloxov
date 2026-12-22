class_name GroundItem
extends LootContainer
## One dropped item lying on the ground as itself (0.40.91, owner: "is it gonna be the actual item?"), instead of a bag
## of dropped things. Look at it and press the use key and your inventory opens with everything near you listed together
## (GroundList). It holds one stack, `stack`, in its grid. Solo it's made by Player.drop_on_ground; online the server
## makes it and every game shows it (Network's _ground_item). Bodies are still bags (LootContainer.spawn_bag).
## The server uses this too: what it looks like is in GroundItemLook, loaded by path (no gun scripts here).

const GROUP := &"ground_items"
const LOOK_SCRIPT := "res://scripts/ground_item_look.gd"
const LAYER_WORLD := 1
const LAYER_PROPS := 512
## Small things: past this many metres you couldn't make them out (LootContainer.HIDE_INDOORS under a roof).
const SEEN_FROM := 60.0
## Where a drop goes: this far in front of you, else round that spot, ring by ring, clear of what's there already.
const AHEAD := 0.8
const RINGS := [[0.0, 1], [0.45, 6], [0.85, 10], [1.25, 14]]
const MAX_DROP := 40.0
## Room a thing takes (its radius, metres), by its size in the inventory.
const ROOM_SMALL := 0.16
const ROOM_CELL := 0.075

var stack: ItemStack
## Its stack as the server has it (`data_of`): what GroundList compares with to see what you changed.
var synced := []


## Lays `item` down at `pos` (a spot from `spot_for`, or where the server says), turned `yaw`.
static func lay(world: Node, pos: Vector3, item: ItemStack, yaw := randf() * TAU) -> GroundItem:
	var made := GroundItem.new()
	made.name = "GroundItem"
	made.collision_layer = 8
	made.collision_mask = 0
	made.loot_table = ""
	made.search_time = 0.0
	made.searched = true
	made.remove_when_empty = true
	made.hold(item)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.3, 0.4)
	shape.shape = box
	shape.position.y = 0.15
	made.add_child(shape)
	made.position = pos
	made.rotation.y = yaw
	world.add_child(made, true)
	return made


func _ready() -> void:   # (not LootContainer's: nothing to roll, and the AI doesn't patrol to it)
	add_to_group(GROUP)
	if DisplayServer.get_name() == "headless":
		return
	show_look()


## Puts `item` in it (its own grid, just big enough).
func hold(item: ItemStack) -> void:
	stack = item
	display_name = item.title()
	var size := ItemDB.size(item.id)
	grid = GridInventory.new(display_name, size.x, size.y)
	grid.stacks.append(item)
	synced = data_of(item)


## Builds (or rebuilds: a gun whose parts changed) its model.
func show_look() -> void:
	var old := get_node_or_null("Look")
	if old != null:
		remove_child(old)
		old.queue_free()
	var look: Node3D = load(LOOK_SCRIPT).call("build", stack)
	look.name = "Look"
	add_child(look)
	look.call("settle", get_node("CollisionShape3D"))
	PixelModel.hide_beyond_roofed(self, SEEN_FROM, HIDE_INDOORS)


## A stack for the network and for comparing: GridInventory.stack_data without where it sits in a grid.
static func data_of(item: ItemStack) -> Array:
	var data := GridInventory.stack_data(item).duplicate(true)
	data[2] = 0
	data[3] = 0
	data[4] = false
	return data


## The server says it's `data` now (someone took some of it).
func update(data: Array) -> void:
	var now := GridInventory.data_stack(data)
	if now == null or now.id != stack.id:
		return
	var other_parts: bool = now.attachments != stack.attachments
	stack.count = now.count
	copy_changes(now, stack)
	stack.set_marks(now.marks())
	synced = data_of(stack)
	if other_parts and has_node("Look"):
		show_look()


## The things about an item on the ground that a player can change (its count aside).
static func copy_changes(from: ItemStack, to: ItemStack) -> void:
	to.loaded = from.loaded
	to.attachments = from.attachments.duplicate()
	to.found_parts = from.found_parts.duplicate()


func prompt() -> String:
	return "Pick up %s%s" % [display_name, " x%d" % stack.count if stack.count > 1 else ""]


## How much room a thing needs on the ground (a radius, metres).
static func room_of(id: String) -> float:
	var size := ItemDB.size(id)
	return ROOM_SMALL + ROOM_CELL * (maxi(size.x, size.y) - 1)


## Where to lay item `id` dropped by someone whose feet are at `feet`, looking along `forward`: on the ground in front
## of them, not through a wall, clear of what already lies there, and not off the ledge they stand on if there's room on it.
static func spot_for(world: Node, feet: Vector3, forward: Vector3, id: String) -> Vector3:
	var viewport := world.get_viewport()
	if viewport == null or viewport.find_world_3d() == null:
		return feet
	var space := viewport.find_world_3d().direct_space_state
	var room := room_of(id)
	var lying: Array = []
	for node in RaidScope.nodes(world, GROUP):
		var other := node as GroundItem
		if not other.is_queued_for_deletion() and other.global_position.distance_to(feet) < 5.0:
			lying.append([other.global_position, room_of(other.stack.id)])
	var chest := feet + Vector3.UP * 0.9
	var ahead := Vector3(forward.x, 0, forward.z).normalized() * AHEAD
	var best := Vector3.INF
	var best_score := INF
	var order := 0
	for ring: Array in RINGS:
		for i: int in ring[1]:
			order += 1
			var angle := TAU * i / float(ring[1]) + float(ring[0])
			var over: Vector3 = chest + ahead + Vector3(cos(angle), 0, sin(angle)) * float(ring[0])
			if not _ray(space, chest, over + (over - chest).normalized() * 0.15).is_empty():
				continue
			var down := _ray(space, over, over + Vector3.DOWN * MAX_DROP)
			if down.is_empty():
				continue
			var at: Vector3 = down.position
			var score := order * 0.01
			score += clampf(absf(at.y - feet.y) - 0.5, 0.0, 3.0) * 4.0
			if (down.normal as Vector3).y < 0.7:
				score += 2.0
			for other: Array in lying:
				var gap := float(other[1]) + room - at.distance_to(other[0])
				if gap > 0.0:
					score += 1.0 + gap
			if score < best_score:
				best_score = score
				best = at
		if best_score < 1.0:
			break
	if best != Vector3.INF:
		return best
	var under := _ray(space, chest, chest + Vector3.DOWN * MAX_DROP)
	return under.position if not under.is_empty() else feet


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD | LAYER_PROPS))
