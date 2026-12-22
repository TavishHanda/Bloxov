@tool
class_name LootContainer
extends StaticBody3D
## Anything you can search with E: crates, lockers, safes, bodies, dropped bags.
## Holds a GridInventory. Rolls its contents from `loot_table` when the raid starts.

## Indoors (a roof overhead), a container stops drawing this close (outside it's 100 m: 0.18.11).
const HIDE_INDOORS := 40.0

@export var display_name := "Crate"
## Table in ItemDB.LOOT_TABLES. Empty = starts empty (bags filled from code).
@export var loot_table := "crate"
@export var min_items := 1
@export var max_items := 3
@export var grid_size := Vector2i(4, 3)
## Seconds of holding F to search it the first time. You're exposed while searching.
@export var search_time := 1.5
## If > 0, finishing the search makes noise that alerts enemies in this radius.
@export var noise_radius := 0.0
## Bags disappear once emptied.
@export var remove_when_empty := false

## Bodies' gear slots, in the same order as the player's (Inventory.SLOTS; not referenced here so the server's
## loot code doesn't pull in player scripts).
const GEAR_SLOTS: Array[String] = ["primary", "secondary", "armor", "helmet", "backpack"]
## Bodies of AI that wear the small backpack (0.17.12, owner): the same body (loadout slots and all), shown as the
## backpack lying on the ground, with a flap that opens.
const BACKPACK_BODIES: Array[String] = ["Scav Body", "Sniper Body"]
## Everyone else's body is a body bag (owner: "proper dead body bags"), so you can tell from afar whose it is: black for
## PMCs (players and AI), olive for the fighters below, black with red straps and gold for bosses. Any other body: olive.
const BODY_BAGS := {
	"Bon": "body_bag_boss", "Raijin": "body_bag_boss", "Ace": "body_bag_boss", "Orbit": "body_bag_boss", "Volt": "body_bag_boss",
	"Raider Body": "body_bag_olive", "Deckhand Body": "body_bag_olive", "Trooper Body": "body_bag_olive", "Guard": "body_bag_olive",
	"Volt's Trooper Body": "body_bag_olive", "Volt's Guard": "body_bag_olive", "Volt's Spotter": "body_bag_olive",
	"PMC Body": "body_bag", "Bloxov": "body_bag",
}
## A player killed by another player (0.15.28, owner): their body has one more slot, the PMC dog tag's.
const TAG_SLOT := "tag"
## Container looks (World art 0.17, owner: containers should fit their place). The map gives a container a `look`
## (metadata): its name, its size (the collision box; it stands on the floor, front facing -z) and its model,
## assets/models/loot/<look>.glb (art_source/scripts/make_loot.py). What's inside still comes from `loot_table`.
const LOOKS := {
	"safe": ["Safe", Vector3(0.8, 0.9, 0.7)], "locker": ["Locker", Vector3(0.75, 2.0, 0.5)],
	"wardrobe": ["Wardrobe", Vector3(1.0, 2.0, 0.55)], "gun_cabinet": ["Gun Cabinet", Vector3(0.9, 1.9, 0.45)],
	"filing": ["Filing Cabinet", Vector3(0.5, 1.3, 0.6)], "med_cabinet": ["Medicine Cabinet", Vector3(0.8, 1.6, 0.4)],
	"toolbox": ["Tool Chest", Vector3(0.8, 1.2, 0.5)], "dresser": ["Dresser", Vector3(1.0, 0.9, 0.5)],
	"kitchen": ["Kitchen Cabinet", Vector3(1.0, 0.95, 0.6)], "chest": ["Old Chest", Vector3(0.9, 0.6, 0.55)],
	"hard_case": ["Hard Case", Vector3(1.0, 0.6, 0.6)], "weapon_case": ["Weapon Case", Vector3(1.2, 0.5, 0.55)],
	"duffel": ["Duffel Bag", Vector3(0.9, 0.4, 0.45)], "stock_boxes": ["Stock Boxes", Vector3(1.0, 0.8, 0.6)],
	"stock_meds": ["Medicine Boxes", Vector3(1.0, 0.8, 0.6)], "stock_tv": ["TV Boxes", Vector3(1.0, 0.65, 0.6)],
	"stock_shoes": ["Shoe Boxes", Vector3(1.0, 0.7, 0.6)], "laundry_cart": ["Laundry Cart", Vector3(1.0, 1.0, 0.6)],
	# Riptide's own (owner: containers that match the map): the port and the Leviathan, then Site Zero
	"cargo_crate": ["Cargo Crate", Vector3(1.12, 0.86, 0.74)], "deck_box": ["Deck Box", Vector3(1.24, 0.67, 0.62)],
	"arms_locker": ["Arms Locker", Vector3(0.94, 1.94, 0.48)], "lab_cabinet": ["Lab Cabinet", Vector3(0.9, 1.93, 0.45)],
	"sample_case": ["Sample Case", Vector3(0.96, 0.56, 0.58)],
}

## Pockets: the loose loot (for bodies, everything that isn't in a gear slot).
var grid: GridInventory
## Bodies only (owner, 0.11.13: loot a body's loadout): slot -> one-item GridInventory. Empty for other containers.
var gear := {}
## Bodies only (0.38.9, owner: see what's in a body's backpack, and swap backpacks with it): what's inside the backpack
## in its backpack slot. Sized from that backpack (0 x 0 with none; fit_pack). Null for other containers.
var pack: GridInventory = null
var searched := false


func _ready() -> void:
	if Engine.is_editor_hint():
		_editor_preview()
		return
	_apply_look()
	PixelModel.hide_beyond_roofed(self, 100.0, HIDE_INDOORS)
	add_to_group("loot_containers")
	if grid == null:
		grid = GridInventory.new(display_name, grid_size.x, grid_size.y)
	if loot_table != "":
		# Loot by place (0.14.0): the container's `place` (map metadata) adds that place's loot to its table.
		var place: String = get_meta("place", "")
		# One-off finds go in first, so there's always room for them.
		var special: Dictionary = ItemDB.SPECIAL_FINDS.get(String(name), {})
		for id in special:
			if randf() < special[id]:
				grid.add(id, 1)
		for id in ItemDB.TABLE_CHANCES.get(loot_table, {}):
			if randf() < ItemDB.TABLE_CHANCES[loot_table][id]:
				grid.add(id, 1)
		# Something rolled that's too big for this container (a large backpack in a safe) is rolled again, so a
		# container never comes up empty (0.15.21, owner: a vault safe was empty).
		for i in randi_range(min_items, max_items):
			for attempt in 10:
				var id := ItemDB.roll(loot_table, place)
				var count := ItemDB.roll_count(id)
				if grid.add(id, count) < count:
					break
		# (0.34.15, owner: crates and containers hold gear as new, 100%; a body's gear, spawn_bag, is worn 40-100%)
		for stack in grid.stacks:
			stack.durability = ItemDB.max_durability(stack.id)
			stack.found = true


## Swaps in the model, name and collision box of this container's `look` (if the map gave it one).
func _apply_look() -> void:
	if has_meta("prop"):
		_apply_prop(get_meta("prop"))
		return
	var look: String = get_meta("look", "")
	if not LOOKS.has(look):
		return
	display_name = LOOKS[look][0]
	var size: Vector3 = LOOKS[look][1]
	var back := maxf(0.0, (0.6 - size.z) / 2.0)   # thin ones stand back against the wall
	for child in get_children():
		if child is CollisionShape3D:
			var box := BoxShape3D.new()
			box.size = size
			child.shape = box
			child.position = Vector3(0, size.y / 2.0, back)
		else:
			remove_child(child)
			child.queue_free()
	if DisplayServer.get_name() != "headless":
		var model: Node3D = (load("res://assets/models/loot/%s.glb" % look) as PackedScene).instantiate()
		model.name = "Model"
		model.position.z = back
		add_child(model)
		PixelModel.make_crisp(model)


## Searchable props the building models leave out for the game to draw (0.40.27, owner: the built-in drawers, lockers
## and trunks should open too): their box kind (make_building.py LOOT_PROP_KINDS) -> the loot look drawn in their box.
## Wide ones get a row of them (a bank of lockers, a motel dresser as two).
const PROP_LOOKS := {
	"file_cabinet": "filing", "jo_filing": "filing", "record_cabinet": "dresser", "plan_chest": "dresser",
	"rx_drawers": "filing", "motel_nightstand": "dresser", "motel_dresser": "dresser", "fc_drawers": "dresser",
	"vanity": "dresser", "toy_chest": "chest", "trunk": "chest", "cabin_trunk": "chest", "tc_footlocker": "chest",
	"cabin_loft_crates": "cargo_crate", "supply_crates": "hard_case", "ammo_crates": "hard_case",
	"ammo_cans": "hard_case", "hall_lockers": "locker", "fc_wardrobe": "wardrobe", "tc_hutch": "wardrobe",
	"gr_toolchest": "toolbox", "small_safe": "safe",
}
## Which way a prop's front faces (`prop_front`, in its own frame) -> the turn that points a loot model's front (-z) there.
const FRONT_YAW := {"-z": 0.0, "+z": PI, "+x": -PI / 2.0, "-x": PI / 2.0}


## The loot look a prop is drawn with ("" when its building model draws it).
func prop_look() -> String:
	return String(PROP_LOOKS.get(String(get_meta("prop_kind", "")), "")) if has_meta("prop") else ""


## A prop of a building's model you can search (0.18.4, owner: anything that looks lootable is lootable): the model
## already draws it, so this is only its box (`prop`: its size; it stands on the floor), with no model of its own.
## It's on the interactable layer only: the map's own box for it (if any) is what you bump into.
## (0.40.27) Unless the building leaves it out (`prop_kind`): then a loot look fills its box, facing `prop_front`.
func _apply_prop(size: Vector3) -> void:
	collision_layer = 8
	for child in get_children():
		if child is CollisionShape3D:
			var box := BoxShape3D.new()
			box.size = size + Vector3(0.04, 0.02, 0.04)   # (a hair outside the model's own box, so your look ray finds it)
			child.shape = box
			child.position = Vector3(0, size.y / 2.0, 0)
		else:
			remove_child(child)
			child.queue_free()
	var look := prop_look()
	if look == "" or DisplayServer.get_name() == "headless":
		return
	var front := String(get_meta("prop_front", "-z"))
	var yaw: float = FRONT_YAW.get(front, 0.0)
	var across_x := front.ends_with("z")   # (its width runs along x when it faces along z)
	var width := size.x if across_x else size.z
	var depth := size.z if across_x else size.x
	var base: Vector3 = LOOKS[look][1]
	var count := maxi(1, roundi(width / base.x))
	var each := width / count
	var holder := Node3D.new()
	holder.name = "Model"
	holder.rotation.y = yaw
	add_child(holder)
	var scene := load("res://assets/models/loot/%s.glb" % look) as PackedScene
	for k in count:
		var model: Node3D = scene.instantiate()
		model.name = "Piece%d" % k
		_stretch(model, Vector3(each / base.x, size.y / base.y, depth / base.z))
		model.position = Vector3(-width / 2.0 + each * (k + 0.5), 0.0, 0.0)
		holder.add_child(model)
	PixelModel.make_crisp(holder)


## Stretches a loot model to `by` without its lids and doors going askew when they swing: each moving part becomes a
## piece of its own beside the body (they're built round their hinges, unturned) and every piece is stretched on its
## own, so a lid turns as a whole instead of shearing inside a stretched parent.
static func _stretch(model: Node3D, by: Vector3) -> void:
	for pattern: String in ["Lid*", "Drawer*"]:
		for node in model.find_children(pattern, "Node3D", true, false):
			var piece := node as Node3D
			var at := piece.global_transform if piece.is_inside_tree() else _local_to(model, piece)
			piece.get_parent().remove_child(piece)
			piece.owner = null
			model.add_child(piece)
			piece.transform = at
	for node in model.find_children("*", "Node3D", true, false):
		var piece := node as Node3D
		piece.position *= by
		if piece is MeshInstance3D:
			piece.scale = by


## `node`'s transform in `root`'s space (outside the tree, where there's no global transform yet).
static func _local_to(root: Node3D, node: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent() as Node3D
	while p != null and p != root:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t


## In the Godot editor (the script is @tool for this only): show the container's real model instead of the scene's
## default one, so the map looks in the editor the way it does in a raid. Nothing here is saved into the scene.
func _editor_preview() -> void:
	var look: String = get_meta("look", "")
	if not LOOKS.has(look) or not ResourceLoader.exists("res://assets/models/loot/%s.glb" % look):
		return
	var back := maxf(0.0, (0.6 - (LOOKS[look][1] as Vector3).z) / 2.0)
	for child in get_children():
		if child is Node3D and not child is CollisionShape3D:
			child.visible = false
	var model: Node3D = (load("res://assets/models/loot/%s.glb" % look) as PackedScene).instantiate()
	model.position.z = back
	add_child(model)


## Pockets and gear slots: gear first (so quick-moving gear into a body fills its slots before the pockets).
func all_grids() -> Array[GridInventory]:
	var list: Array[GridInventory] = []
	for slot in GEAR_SLOTS:
		if gear.has(slot):
			list.append(gear[slot])
	if gear.has(TAG_SLOT):
		list.append(gear[TAG_SLOT])
	if pack != null:
		list.append(pack)
	list.append(grid)
	return list


func is_empty() -> bool:
	return all_grids().all(func(g: GridInventory) -> bool: return g.is_empty())


## Gives it (empty) gear slots: it's a body.
func add_gear_slots(with_tag := false) -> void:
	if gear.is_empty():
		for slot in GEAR_SLOTS:
			var slot_grid := GridInventory.new(slot.capitalize(), 1, 1)
			slot_grid.slot = slot
			gear[slot] = slot_grid
		pack = GridInventory.new("Backpack", 0, 0)
	if with_tag and not gear.has(TAG_SLOT):
		var tag_grid := GridInventory.new("Dog Tag", 1, 1)
		tag_grid.slot = TAG_SLOT
		gear[TAG_SLOT] = tag_grid


## The backpack in a body's backpack slot, or null.
func worn_pack() -> ItemStack:
	if not gear.has("backpack") or gear["backpack"].is_empty():
		return null
	return gear["backpack"].stacks[0]


## Sizes `pack` to the backpack in the backpack slot (0 x 0 with none). Anything that no longer fits goes in the
## pockets, so nothing is lost (it only happens with bad data from the network).
func fit_pack() -> void:
	if pack == null:
		return
	var worn := worn_pack()
	var size: Array = ItemDB.item(worn.id)["grid"] if worn != null else [0, 0]
	pack.width = int(size[0])
	pack.height = int(size[1])
	pack.title = ItemDB.display_name(worn.id) if worn != null else "Backpack"
	var spill := []
	for stack: ItemStack in pack.stacks.duplicate():
		if not pack.fits(stack.id, stack.x, stack.y, stack.rotated, stack):
			pack.remove(stack)
			spill.append(stack)
	if not spill.is_empty():
		add_to_pile(spill)


## Everything in it, for the network: the pockets' GridInventory.to_data(), plus (bodies) each gear slot's, then the
## dog tag slot's (if it has one), then what's in its backpack (0.38.9).
func net_data() -> Array:
	return LootContainer.grids_data(all_grids())


## `grids` as from all_grids() (gear slots, then pockets).
static func grids_data(grids: Array[GridInventory]) -> Array:
	var data := grids[-1].to_data()
	if grids.size() > 1:
		var slots := []
		for i in grids.size() - 1:
			slots.append(grids[i].to_data())
		data.append(slots)
	return data


## Replaces the contents with net_data() from the other side. Ignores anything malformed.
func load_net_data(data: Array) -> void:
	var pack_data: Variant = null
	if data.size() == 4 and data[3] is Array and data[3].size() in [GEAR_SLOTS.size() + 1, GEAR_SLOTS.size() + 2]:
		var slots: Array[String] = GEAR_SLOTS.duplicate()
		if data[3].size() > GEAR_SLOTS.size() + 1:
			slots.append(TAG_SLOT)
		add_gear_slots(slots.has(TAG_SLOT))
		for i in slots.size():
			var slot_grid: GridInventory = gear[slots[i]]
			slot_grid.load_data(data[3][i] if data[3][i] is Array else [])
			slot_grid.width = 1
			slot_grid.height = 1
		pack_data = data[3][-1]
		data = data.slice(0, 3)
	grid.load_data(data)
	if pack != null:
		pack.load_data(pack_data if pack_data is Array else [])
		fit_pack()


func prompt() -> String:
	if not searched:
		return "Search " + display_name
	if is_empty():
		return display_name + " (empty)"
	return "Open " + display_name


## Hold time for the next interaction (0 = instant).
func interact_time() -> float:
	return 0.0 if searched else search_time


## Looks whose model has moving parts (0.30.4): lids, doors and drawers (art_source/scripts/make_loot.py). A headless
## server doesn't build the models, so it still knows from the look that there is a lid to tell the others about.
const LID_LOOKS: Array[String] = [
	"safe", "locker", "wardrobe", "gun_cabinet", "med_cabinet", "toolbox", "dresser", "kitchen", "chest",
	"hard_case", "weapon_case", "duffel", "cargo_crate", "deck_box", "arms_locker", "lab_cabinet", "sample_case",
	"filing", "stock_boxes", "stock_meds",
]


## Whether this container's model opens (a dropped backpack has a "Lid" node of its own, 0.17.12).
func has_lid() -> bool:
	if not find_children("Lid*", "Node3D", true, false).is_empty():
		return true
	return has_meta("body_bag") or String(get_meta("look", "")) in LID_LOOKS or prop_look() in LID_LOOKS


## The moving pieces of the model: "Lid" turns up and back round x, "LidF" (a carton's front flap) up and forward,
## "LidY"/"LidY2" round y (doors), "Drawer" slides out.
func moving_parts() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for pattern: String in ["Lid*", "Drawer*"]:
		for node in find_children(pattern, "Node3D", true, false):
			out.append(node as Node3D)
	return out


## Opens or shuts it: every lid, door and drawer of the model (0.17.10, owner; 0.30.4, every lootable thing). Others
## online see it too. (0.40.26, owner: opening and shutting should look right) Doors and lids swing open with a little
## bounce and shut with a firm stop; when there are two, the second follows a moment later, the way hands do it.
func set_open(open: bool) -> void:
	var k := 0
	for lid in moving_parts():
		if not lid.is_inside_tree():
			continue
		var delay := 0.07 * k if open else 0.0
		k += 1
		if lid.has_meta("lid_tween"):   # (opened and shut quickly: the newer move wins)
			var old: Tween = lid.get_meta("lid_tween")
			if old != null and old.is_valid():
				old.kill()
		var tween := lid.create_tween()
		lid.set_meta("lid_tween", tween)
		if delay > 0.0:
			tween.tween_interval(delay)
		if String(lid.name).begins_with("Drawer"):
			tween.tween_property(lid, "position:z", -0.28 if open else 0.0, 0.4 if open else 0.28) \
				.set_trans(Tween.TRANS_BACK if open else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			continue
		var axis := "x"
		var deg := 85.0   # (a lid stops just short of upright: most stand against a wall it would swing into)
		if String(lid.name).begins_with("LidY2"):
			axis = "y"
			deg = -100.0
		elif String(lid.name).begins_with("LidY"):
			axis = "y"
			deg = 100.0
		elif String(lid.name).begins_with("LidF"):
			deg = -110.0   # (a carton's front flap falls open forward, over the front)
		if has_meta("body_bag"):
			deg = 125.0 if deg > 0.0 else -125.0   # (cloth: the flaps fall open over the sides)
		var custom: Variant = lid.get("open_deg")   # (a dropped backpack's flap sets its own)
		if custom != null:
			deg = absf(float(custom)) * (1.0 if deg >= 0.0 else -1.0)
		var target := lid.rotation
		if axis == "y":
			target.y = deg_to_rad(deg) if open else 0.0
		else:
			target.x = deg_to_rad(deg) if open else 0.0
		tween.tween_property(lid, "rotation", target, 0.42 if open else 0.26) \
			.set_trans(Tween.TRANS_BACK if open else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)


func mark_searched() -> void:
	searched = true
	if noise_radius > 0.0:
		RaidScope.call_all(self, &"enemies", &"hear_noise", [global_position, noise_radius])


## The body bag (its model) a bag called `title` is shown as, "" for one that isn't a body, or a scav's (a backpack). By
## its name, the one thing about it every screen gets: a player's or an AI PMC's is "<name>'s Body".
static func body_bag_look(title: String) -> String:
	if title in BACKPACK_BODIES:
		return ""
	return String(BODY_BAGS.get(title, "body_bag" if title.ends_with("'s Body") else "body_bag_olive" if title.ends_with(" Body") else ""))


## Drops a bag in the world holding `contents` ([id, count] pairs, or ItemStacks). Bodies and dropped items.
## A body (`body`) gets gear slots: the first gun/armor/backpack for each slot goes there, the rest in its pockets.
## `pack_contents` (ItemStacks, bodies only, 0.38.9): what was in the backpack it wore; it stays in that backpack
## (where it was, if it still fits), and anything that doesn't fit goes in the pockets.
static func spawn_bag(world: Node, pos: Vector3, bag_name: String, contents: Array, search := 0.0, body := false, pack_contents := []) -> LootContainer:
	var body_bag := body_bag_look(bag_name)
	var scene := "res://scenes/backpack_bag.tscn" if bag_name in BACKPACK_BODIES \
		else "res://scenes/body_bag.tscn" if body_bag != "" else "res://scenes/loot_bag.tscn"
	var bag := (load(scene) as PackedScene).instantiate() as LootContainer
	if body_bag != "":
		bag.set_meta("body_bag", body_bag)
	bag.display_name = bag_name
	bag.loot_table = ""
	bag.search_time = search
	bag.searched = search <= 0.0
	bag.remove_when_empty = true
	# Rolled loot (a scav's body) is found gear: armor turns up worn.
	contents = contents.map(func(entry: Variant) -> Variant:
		if entry is ItemStack:
			return entry
		var stack := ItemStack.new(entry[0], entry[1])
		stack.durability = ItemDB.found_durability(stack.id)
		stack.mark_found()
		return stack)
	if body:
		bag.add_gear_slots(contents.any(func(entry: Variant) -> bool: return entry is ItemStack and entry.id in ItemDB.PMC_TAGS))
		var loose := []
		for entry in contents:
			var id: String = entry.id if entry is ItemStack else entry[0]
			var slot := TAG_SLOT if id in ItemDB.PMC_TAGS else ItemDB.equip_slot(id)
			if slot != "" and bag.gear[slot].is_empty():
				var slot_grid: GridInventory = bag.gear[slot]
				if entry is ItemStack:
					slot_grid.place(entry)
				else:
					slot_grid.add(id, entry[1])
			else:
				loose.append(entry)
		bag.fit_pack()
		for stack: ItemStack in pack_contents:
			if not bag._put_in_pack(stack):
				loose.append(stack)
		contents = loose
	# Big enough for whatever's going in: at least as big as the biggest item, plus rows until everything fits.
	var cells := Vector2i(4, 3)
	for entry in contents:
		var id: String = entry.id if entry is ItemStack else entry[0]
		cells = cells.max(ItemDB.size(id))
	var rows := cells.y + 1
	while not _fill_bag(bag, bag_name, cells.x, rows, contents) and rows < cells.y + 12:
		rows += 1
	world.add_child(bag)
	bag.global_position = pos
	bag.rotation.y = randf() * TAU
	return bag


## Puts `stack` in the body's backpack: where it says (x, y), or the first free spot. False if there's no room.
func _put_in_pack(stack: ItemStack) -> bool:
	if pack == null:
		return false
	if not pack.fits(stack.id, stack.x, stack.y, stack.rotated):
		var spot := pack.find_spot(stack.id)
		if spot.is_empty():
			return false
		stack.set_spot(Vector2i(spot[0], spot[1]), spot[2])
	pack.place(stack)
	return true


## Dropped items go on the pile already at your feet, not a new bag each time (owner, 0.15.16: "really
## cluttered"). The "Dropped Items" bag within 2.5 m of `pos` in this raid, or null.
static func pile_near(world: Node, pos: Vector3) -> LootContainer:
	for node in RaidScope.nodes(world, &"loot_containers"):
		var bag := node as LootContainer
		if (bag != null and bag.remove_when_empty and bag.gear.is_empty() and bag.display_name == "Dropped Items"
				and not bag.is_queued_for_deletion() and bag.global_position.distance_to(pos) < 2.5):
			return bag
	return null


## Adds stacks to this bag, with more rows when they don't fit.
func add_to_pile(contents: Array) -> void:
	for stack: ItemStack in contents:
		var spot := grid.find_spot(stack.id)
		while spot.is_empty() and grid.height < 40:
			grid.height += 1
			spot = grid.find_spot(stack.id)
		if spot.is_empty():
			continue
		stack.set_spot(Vector2i(spot[0], spot[1]), spot[2])
		grid.place(stack)


## Puts `contents` into a fresh w x h grid on the bag. False if something didn't fit.
static func _fill_bag(bag: LootContainer, bag_name: String, w: int, h: int, contents: Array) -> bool:
	bag.grid = GridInventory.new(bag_name, w, h)
	var all_fit := true
	for entry in contents:
		if entry is ItemStack:
			# Keep the stack itself (a gun keeps its loaded rounds).
			var stack := entry as ItemStack
			var spot := bag.grid.find_spot(stack.id)
			if spot.is_empty():
				all_fit = bag.grid.add(stack.id, stack.count, stack.marks()) == 0 and all_fit
			else:
				stack.set_spot(Vector2i(spot[0], spot[1]), spot[2])
				bag.grid.place(stack)
		else:
			all_fit = bag.grid.add(entry[0], entry[1]) == 0 and all_fit
	return all_fit
