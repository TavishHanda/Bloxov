class_name RaidTips
extends Control
## The raid's tips for new players (0.24.0; since 2026-12-29 the list is Tips.RAID): what to press, right when you need
## it, on a card under the raid timer. One at a time. Those that can't wait (low health, an empty gun, a closed extract)
## come up at once, over one that can; the rest wait until nobody has shot at you, and you haven't shot, for a moment.
## Doing what a tip says ends it for good; otherwise it may come back a few times (Tips). The clock on a tip only runs
## while you can see it. Looks only: nothing here is sent online or changes how the raid plays.

const SHOW_TIME := 8.0
## A tip that can't wait still leaves the one before it this long, if that one couldn't wait either.
const READ_TIME := 3.0
## Quiet between two tips that can wait, and how long since the last shot or hit counts as quiet.
const REST := 6.0
const CALM := 5.0
## Just been hit (the tip to take cover and heal).
const HIT_FRESH := 5.0
## When the movement tip comes up (seconds into the raid), and the ping's (only with a teammate).
const MOVES_AT := 60.0
const PING_AT := 25.0
## No map opened yet after this long: how to.
const MAP_AT := 80.0
const GRENADE_AT := 40.0
## Shots from the hip before the tip about aiming.
const HIP_SHOTS := 12
## When the tip about leaving early comes up, and the clock's (seconds left).
const LEAVE_AT := 240.0
const CLOCK_AT := 120.0
## Armor or a helmet with less than this left is as good as worn out.
const WORN := 0.25
## How far away a searched body or crate still counts as "in there" (m).
const NEAR_BOX := 4.0
const LOOK_EVERY := 0.4

var player: Player
var hud_extracts: ExtractHUD
## Set by the HUD: the bag (no room, what you last searched) and the map.
var loot_ui: LootUI
var map_hud: MapHUD
var _showing := ""
var _left := 0.0
var _up_for := 0.0
var _rest := 0.0
var _raid_time := 0.0
## Tip id -> _raid_time it last came up.
var _last_up := {}
var _since_hit := 999.0
var _was_since_shot := 0.0
var _hip := 0
var _aimed := 0
var _map_opened := false
var _full_at := -1000.0
var _box: LootContainer
var _look_wait := 0.0
## What there is better than yours close by: {"tip", "item"}.
var _find := {}
var _card: TipCard


func _init(owner_player: Player, extracts: ExtractHUD) -> void:
	player = owner_player
	hud_extracts = extracts
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE   # (the HUD runs while paused; tips wait with the game)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = TipCard.new()
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.position = Vector2(-TipCard.WIDTH * 0.5, 70)
	add_child(_card)
	player.health.damaged.connect(func(_amount: int, _from: Vector3) -> void: _since_hit = 0.0)
	player.interactor.opened.connect(func(box: LootContainer) -> void:
		_box = box
		Tips.retire("search")
		if not box.gear.is_empty():
			_learned("body"))
	if hud_extracts != null and hud_extracts.raid != null:
		hud_extracts.raid.ended.connect(func(result: String) -> void: HideoutTips.last_raid = result)


func showing() -> String:
	return _showing


## Where the card ends down the screen (0 = no card up), for what else goes under the timer.
func card_bottom() -> float:
	return _card.position.y + _card.size.y if visible and _card.visible else 0.0


func _process(delta: float) -> void:
	var raid: Raid = hud_extracts.raid if hud_extracts != null else null
	if not Tips.on() or RaidMap.training or (raid != null and raid.result != ""):   # (the practice raid has its own card)
		_drop()
		return
	_raid_time += delta
	_since_hit += delta
	_watch(delta)
	if _card.finished(delta):
		_drop()
	if _card.cheering():
		return
	if is_visible_in_tree():   # (not behind the bag or a scope)
		_left -= delta
		_up_for += delta
		_rest -= delta
	if _showing != "" and (_left <= 0.0 or (_up_for > 1.0 and not _its_time(_showing) and _passing(_showing))):
		_drop()
	var next := _next()
	if next != "":
		_put_up(next)


## The tip to put up now, or "".
func _next() -> String:
	var busy_now: bool = _showing != "" and Tips.entry(_showing).get("now", false)
	var quiet := minf(_since_hit, player.gun.since_shot()) > CALM and not player.out_of_fight()
	for id: String in Tips.RAID:
		if id == _showing:
			return ""
		var now: bool = Tips.RAID[id].get("now", false)
		if (busy_now and (not now or _up_for < READ_TIME)) or (not now and (_showing != "" or _rest > 0.0 or not quiet)):
			continue
		if Tips.seen(id) or _raid_time - float(_last_up.get(id, -9999.0)) < float(Tips.RAID[id].get("gap", 0.0)):
			continue
		if _its_time(id):
			return id
	return ""


func _put_up(id: String) -> void:
	_showing = id
	_left = SHOW_TIME
	_up_for = 0.0
	_rest = REST
	_last_up[id] = _raid_time
	Tips.note_shown(id)
	_card.show_tip(Tips.words(id, _names(id)), _caps(id), Tips.footer(id), HudStyle.BLOOD if id in ["low", "low_none", "downed"] else HudStyle.BRASS)


func _drop() -> void:
	_showing = ""
	_card._done = 0.0
	_card.visible = false


## You did what tip `id` says: it never comes back, and if it's up it goes with a green flash.
func _learned(id: String) -> void:
	Tips.retire(id)
	if _showing == id and not _card.cheering():
		_card.cheer()


## A tip that makes no sense any more once its moment is over.
func _passing(id: String) -> bool:
	return id in ["downed", "mate_down", "low", "low_none", "empty", "swap_gun", "no_rounds", "closed", "extract"]


## Watches what you do, to know what you've got the hang of.
func _watch(delta: float) -> void:
	var gun := player.gun
	if player.is_healing() and ItemDB.ITEMS.has(player._heal_item):
		if player.is_drinking():
			_learned("tired")
		else:
			_learned("low" if player.is_low() else "hurt")
			if _showing == "hurt":
				_learned("hurt")
	if gun.is_reloading:
		_learned("empty")
	if _showing == "swap_gun" and _up_for > 0.2 and gun.weapon != null and gun.in_mag > 0:
		_learned("swap_gun")
	var since := gun.since_shot()
	if since < _was_since_shot:
		if gun.is_aiming():
			_aimed += 1
		else:
			_hip += 1
	_was_since_shot = since
	if _aimed >= 3:
		_learned("aim")
	if player.is_throwing():
		_learned("grenade")
	if player.interactor.is_reviving():
		_learned("mate_down")
	if map_hud != null and map_hud.visible:
		_map_opened = true
		_learned("map")
	if loot_ui != null and loot_ui.no_room_msec > 0:
		loot_ui.no_room_msec = 0
		_full_at = _raid_time
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_EVERY
		_find = _better_nearby()


## Is it tip `id`'s moment?
func _its_time(id: String) -> bool:
	var gun := player.gun
	var status := hud_extracts.status()
	match id:
		"downed":
			return player.downed and not player.being_revived
		"mate_down":
			return not player.out_of_fight() and _mate_is_down()
		"low":
			return player.is_low() and _can_heal() and not player.out_of_fight() and not player.is_healing()
		"low_none":
			return player.is_low() and not _can_heal() and not player.out_of_fight() and not player.is_healing()
		"empty":
			return gun.weapon != null and gun.in_mag == 0 and not gun.is_reloading and gun.reserve > 0 and not player.out_of_fight()
		"swap_gun":
			return _dry() and _other_gun() != null
		"no_rounds":
			return _dry() and _other_gun() == null
		"clock":
			return hud_extracts.raid != null and hud_extracts.raid.time_left < CLOCK_AT
		"closed":
			return not status.is_empty() and not status["open"]
		"extract":
			return not status.is_empty() and status["open"]
		"hurt":
			return _since_hit < HIT_FRESH and not player.is_low() and _can_heal() and not player.out_of_fight()
		"start":
			return _raid_time > 2.0 and _raid_time < 60.0
		"search":
			return player.interactor.target != null and not player.interactor.target.searched
		"body":
			return player.kills > 0
		"full":
			return _raid_time - _full_at < 20.0
		"better", "better_in", "get_gun", "get_gun_in":
			return _find.get("tip", "") == id
		"key":
			return player.interactor.door != null and player.inventory.key_for(String(player.interactor.door.name)) == null
		"switch":
			return player.interactor.map_switch != null and not player.interactor.map_switch.used
		"swim":
			return player.is_swimming()
		"aim":
			return _hip >= HIP_SHOTS
		"tired":
			return player.stamina <= 0.0 and player.inventory.hotbar[Inventory.FLEX_KEY] == "energy_drink" and player.inventory.count_of("energy_drink") > 0
		"grenade":
			return _raid_time > GRENADE_AT and player.inventory.hotbar[1] != "" and ItemDB.kind(player.inventory.hotbar[1]) == "throwable" \
				and player.inventory.count_of(player.inventory.hotbar[1]) > 0
		"armor":
			return _worn_out() != null
		"map":
			return _raid_time > MAP_AT and not _map_opened
		"ladder":
			return player.near_ladder()
		"ping":
			return _raid_time > PING_AT and PingHUD.available()
		"moves":
			return _raid_time > MOVES_AT
		"leave":
			return _raid_time > LEAVE_AT
	return false


## The names a tip's words need.
func _names(id: String) -> Dictionary:
	match id:
		"low":
			var med := player.inventory.find_meds(player.health.max_health - player.health.current)
			return {"med": ItemDB.display_name((med[1] as ItemStack).id)}
		"swap_gun":
			return {"gun": ItemDB.display_name(_other_gun().id), "slot": Keybinds.name_of(_other_action())}
		"no_rounds":
			return {"ammo": ItemDB.display_name(str(ItemDB.item(player.gun.weapon.id)["ammo"]))}
		"key":
			return {"where": Tips.KEY_FROM.get(player.interactor.door.key if player.interactor.door != null else "", "Its key turns up in loot.")}
		"armor":
			return {"item": _worn_out().title()}
		"better", "better_in", "get_gun", "get_gun_in":
			return {"item": _find["item"]}
	return {}


func _caps(id: String) -> Array:
	return [_other_action()] if id == "swap_gun" else Tips.caps(id)


func _can_heal() -> bool:
	return player.inventory.heal_count() > 0


## The gun in your hands has nothing left, in it or for it.
func _dry() -> bool:
	return player.gun.weapon != null and player.gun.in_mag == 0 and player.gun.reserve == 0 and not player.out_of_fight()


func _other_action() -> String:
	return "weapon_2" if player.gun.active_slot == "primary" else "weapon_1"


## Your other gun, if it can still shoot (null if not).
func _other_gun() -> ItemStack:
	var other := player.inventory.equipped("secondary" if player.gun.active_slot == "primary" else "primary")
	if other == null or (other.loaded <= 0 and player.inventory.count_of(str(ItemDB.item(other.id)["ammo"])) <= 0):
		return null
	return other


static func _mate_is_down() -> bool:
	if not Network.main.in_online_raid():
		return false
	for peer in Network.main.teammates:
		var state: Array = Network.main.states.get(peer, [])
		if state.size() > 4 and int(state[4]) & Hitbox.FLAG_DOWNED and int(state[4]) & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED) == 0:
			return true
	return false


## The armor or helmet you wear that hardly stops anything any more (null if none).
func _worn_out() -> ItemStack:
	for slot: String in ["armor", "helmet"]:
		var worn := player.inventory.equipped(slot)
		if worn != null and worn.condition() < WORN:
			return worn
	return null


## Something better than what you wear, on the ground beside you or left in what you just searched. Never what's in
## something you haven't searched: a tip mustn't tell you more than you've seen.
func _better_nearby() -> Dictionary:
	if loot_ui == null or loot_ui.visible:
		return {}
	for node in RaidScope.nodes(self, GroundItem.GROUP):
		var item := node as GroundItem
		if item != null and item.stack != null and item.global_position.distance_to(player.global_position) < GroundList.REACH and _beats(item.stack):
			return {"tip": "get_gun" if ItemDB.equip_slot(item.stack.id) == "primary" else "better", "item": item.stack.title()}
	if is_instance_valid(_box) and not _box is GroundItem and _box.global_position.distance_to(player.global_position) < NEAR_BOX:
		var inside: Array[GridInventory] = [_box.grid]
		for slot: String in _box.gear:
			inside.append(_box.gear[slot])
		if _box.pack != null:
			inside.append(_box.pack)
		for grid in inside:
			for stack in grid.stacks if grid != null else []:
				if _beats(stack):
					return {"tip": "get_gun_in" if ItemDB.equip_slot(stack.id) == "primary" else "better_in", "item": (stack as ItemStack).title()}
	return {}


## Plainly better than what you wear: armor or a helmet that stops more, a bigger backpack, any big gun if you have none.
## (Which of two guns is better is up to you.)
func _beats(stack: ItemStack) -> bool:
	var slot := ItemDB.equip_slot(stack.id)
	if slot == "":
		return false
	var mine := player.inventory.equipped(slot)
	match slot:
		"armor", "helmet":
			return ItemDB.reduction(stack) > ItemDB.reduction(mine) + 0.05
		"backpack":
			return _room(stack) > _room(mine)
		"primary":
			return mine == null
	return false


static func _room(pack: ItemStack) -> int:
	if pack == null:
		return 0
	var size: Array = ItemDB.item(pack.id)["grid"]
	return int(size[0]) * int(size[1])
