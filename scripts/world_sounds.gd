class_name WorldSounds
extends RefCounted
## Movement and world sounds (Sound update 0.20.2): jumping, landing, vaulting, ladders, going prone, doors, locks,
## searching, safes and bullet impacts by surface. Each plays on top of whatever played there before (the old step
## sounds on a landing or a vault stay).

## Your body, doors and searching are tools/make_movement.py (0.43); the lists are takes, `take` picks one.
const JUMP: Array[AudioStream] = [preload("res://audio/world/jump1.wav"), preload("res://audio/world/jump2.wav"),
	preload("res://audio/world/jump3.wav")]
const LAND: Array[AudioStream] = [preload("res://audio/world/land1.wav"), preload("res://audio/world/land2.wav"),
	preload("res://audio/world/land3.wav")]
const VAULT: Array[AudioStream] = [preload("res://audio/world/vault1.wav"), preload("res://audio/world/vault2.wav"),
	preload("res://audio/world/vault3.wav")]
const RUNG := preload("res://audio/world/rung.wav")
const PRONE := preload("res://audio/world/prone.wav")
const DOOR_OPEN := preload("res://audio/world/door_open.wav")
const DOOR_CLOSE := preload("res://audio/world/door_close.wav")
const LOCKED := preload("res://audio/world/locked.wav")
const UNLOCK := preload("res://audio/world/unlock.wav")
const HEAVY_DOOR := preload("res://audio/world/heavy_door.wav")
const RUMMAGE: Array[AudioStream] = [preload("res://audio/world/rummage1.wav"), preload("res://audio/world/rummage2.wav")]
const SAFE := preload("res://audio/world/safe.wav")
## Riptide's sub bay power (0.33.3): the switch, and the klaxon it sets off.
const POWER_ON := preload("res://audio/world/power_on.wav")
const ALARM := preload("res://audio/world/alarm.wav")
## Bullet impacts by what they hit (BoxMap surfaces: ground, wood, metal, concrete, water), a few takes of each (0.43,
## tools/make_gun_handling.py): `impact_sound` picks one.
const IMPACTS: Array[Array] = [
	[preload("res://audio/world/impact_dirt1.wav"), preload("res://audio/world/impact_dirt2.wav"), preload("res://audio/world/impact_dirt3.wav")],
	[preload("res://audio/world/impact_wood1.wav"), preload("res://audio/world/impact_wood2.wav"), preload("res://audio/world/impact_wood3.wav")],
	[preload("res://audio/world/impact_metal.wav")],
	[preload("res://audio/world/impact_concrete1.wav"), preload("res://audio/world/impact_concrete2.wav"), preload("res://audio/world/impact_concrete3.wav")],
	[preload("res://audio/world/impact_water.wav")],   # (sound polish: water has its own splash)
]
const IMPACT_RANGE := 40.0
## Someone else's bullets landing (0.22.8): this much quieter, so you hear the gun shooting at you over them.
const OTHERS_IMPACT_DB := -8.0
## Using an item (0.20.3), by item id; today's heal sound still plays with them.
const ITEMS := {
	"bandage": preload("res://audio/items/bandage.wav"),
	"medkit": preload("res://audio/items/medkit.wav"),
	"trauma_kit": preload("res://audio/items/trauma_kit.wav"),   # (sound polish: its own, longer)
	"painkillers": preload("res://audio/items/pills.wav"),     # (0.38.7)
	"energy_drink": preload("res://audio/items/drink.wav"),
	# (sound polish) Ready for when these become usable; today they are valuables, and these play nowhere yet.
	"water": preload("res://audio/items/drink_water.wav"),
	"beans": preload("res://audio/items/eat_can.wav"),
	"ration": preload("res://audio/items/eat_ration.wav"),
	"med_supplies": preload("res://audio/items/med_supplies.wav"),
}

## Sound polish (owner 2026-12): moving an item in the inventory sounds like what it is (`loot_sound`).
const LOOT := {
	"weapon": preload("res://audio/items/loot_weapon.wav"),
	"ammo": preload("res://audio/items/loot_ammo.wav"),
	"med": preload("res://audio/items/loot_med.wav"),
	"food": preload("res://audio/items/loot_food.wav"),
	"drink": preload("res://audio/items/loot_drink.wav"),
	"valuable": preload("res://audio/items/loot_valuable.wav"),
	"key": preload("res://audio/items/loot_key.wav"),
	"gear": preload("res://audio/items/loot_gear.wav"),
	"part": preload("res://audio/items/loot_part.wav"),
	"paper": preload("res://audio/items/loot_paper.wav"),
	"pouch": preload("res://audio/items/pouch.wav"),
	"generic": preload("res://audio/items/loot_generic.wav"),
}
## Valuables that sound like something other than precious metal.
const LOOT_VALUABLES := {
	"beans": "food", "ration": "food", "water": "drink", "fuel_can": "drink", "med_supplies": "med",
	"cash": "paper", "intel_novarra": "paper", "intel_exion": "paper", "formula": "paper",
	"nine_file_1": "paper", "nine_file_2": "paper", "nine_file_3": "paper",
	"duct_tape": "part", "scrap": "part", "bolts": "part", "wires": "part", "gunpowder": "part", "battery": "part",
	"phone": "part", "laptop": "part", "cpu": "part", "gpu": "part", "hard_drive": "part", "mil_chip": "part",
	"dog_tag": "key", "player_tag": "key", "bon_tag": "key", "bloxov_tag": "key",
}
## Dropping something on the ground, from the inventory.
const DROP := preload("res://audio/items/drop.wav")

## Sound polish: water (splash in, strokes, climbing out), ladders and bodies.
const SPLASH_BIG := preload("res://audio/world/splash_big.wav")
const SPLASH_SMALL := preload("res://audio/world/splash_small.wav")
const SWIM: Array[AudioStream] = [preload("res://audio/world/swim1.wav"), preload("res://audio/world/swim2.wav"),
	preload("res://audio/world/swim3.wav")]
const WATER_OUT := preload("res://audio/world/water_out.wav")
const RUNGS: Array[AudioStream] = [preload("res://audio/world/rung.wav"), preload("res://audio/world/rung2.wav"),
	preload("res://audio/world/rung3.wav")]
const LADDER_GRAB := preload("res://audio/world/ladder_grab.wav")
const LADDER_OFF := preload("res://audio/world/ladder_off.wav")
const BODY_FALL := preload("res://audio/world/body_fall.wav")
const SPLASH_DB := -6.0
const SWIM_DB := -12.0
const WATER_RANGE := 25.0
const PIN := preload("res://audio/items/pin.wav")
## World sounds others make (doors): heard this far.
const DOOR_RANGE := 30.0

## More sounds (0.31.14, owner 2026-11-07). All soft: players and the AI stay the loudest thing you hear.
const ARMOR_HIT := preload("res://audio/world/armor_hit.wav")
const GEAR_BREAK := preload("res://audio/world/gear_break.wav")
const KEY_BREAK := preload("res://audio/world/key_break.wav")
const GRENADE_BOUNCE := preload("res://audio/world/grenade_bounce.wav")
const DOWNED := preload("res://audio/world/downed.wav")
const REVIVING := preload("res://audio/world/reviving.wav")
const GET_UP := preload("res://audio/world/get_up.wav")
const CROWS: Array[AudioStream] = [preload("res://audio/world/crow1.wav"), preload("res://audio/world/crow2.wav")]
const FLAG := preload("res://audio/world/flag.wav")
const CAN := preload("res://audio/world/can.wav")
const BOTTLE := preload("res://audio/world/bottle.wav")
const LAMP_CREAK := preload("res://audio/world/lamp_creak.wav")
const CURTAIN := preload("res://audio/world/curtain.wav")
const CASINGS: Array[AudioStream] = [preload("res://audio/world/casing1.wav"), preload("res://audio/world/casing2.wav"),
	preload("res://audio/world/casing3.wav")]
const HEARTBEAT := preload("res://audio/world/heartbeat.wav")
const BREATH := preload("res://audio/world/breath.wav")
## How loud each is (dB), and how far the ones out in the world carry (m).
const ARMOR_DB := -9.0
const GEAR_BREAK_DB := -6.0
const KEY_BREAK_DB := -8.0
const BOUNCE_DB := -6.0
const BOUNCE_RANGE := 30.0
const DOWNED_DB := -6.0
const REVIVING_DB := -11.0
const GET_UP_DB := -9.0
const TEAMMATE_RANGE := 30.0
const CROW_DB := -16.0
const CROW_RANGE := 110.0
const FLAG_DB := -20.0
const FLAG_RANGE := 22.0
const CAN_DB := -14.0
const CAN_RANGE := 20.0
const LAMP_DB := -20.0
const LAMP_RANGE := 14.0
const CURTAIN_DB := -16.0
const CURTAIN_RANGE := 12.0
const CASING_DB := -22.0            # on wood, metal or concrete; on the ground it is softer still
const CASING_GROUND_DB := -30.0
const HEARTBEAT_DB := -16.0
const BREATH_DB := -20.0
## Their own dice for pitch (not the game's: the smoke test seeds that).
static var rng := RandomNumberGenerator.new()


## One of the newer sounds of your own (2D), on its own dice.
static func own_soft(node: Node, stream: AudioStream, volume_db: float, jitter := 0.06) -> void:
	if node == null or not node.is_inside_tree():
		return
	Effects.sound(node.get_tree().current_scene, stream, volume_db, jitter, 1.0, rng)


## One of the newer sounds out in the world at `pos` (in `world`), heard `range` m at most, on its own dice.
static func at_soft(world: Node, stream: AudioStream, pos: Vector3, volume_db: float, range: float, pitch := 1.0,
		jitter := 0.06) -> void:
	if world == null or not world.is_inside_tree():
		return
	Effects.sound_at(world, stream, pos, volume_db, jitter, pitch, 3.0, range, &"", true, 0.0, rng)


## Your own body's sound (2D: jump, landing, vault, ladder, prone, searching).
static func own(node: Node, stream: AudioStream, volume_db := 0.0) -> void:
	Effects.sound(node.get_tree().current_scene, stream, volume_db, 0.06)


## A sound out in the world at `pos`, heard `range` m at most.
static func at(node: Node, stream: AudioStream, pos: Vector3, volume_db := 0.0, range := DOOR_RANGE) -> void:
	Effects.sound_at(node.get_tree().current_scene, stream, pos, volume_db, 0.06, 1.0, 4.0, range)


## One of a sound's takes, on its own dice.
static func take(takes: Array) -> AudioStream:
	return takes[rng.randi() % takes.size()]


## One take of a hit on `surface`.
static func impact_sound(surface: int) -> AudioStream:
	return take(IMPACTS[surface])


## A bullet hitting the map at `pos` (surface facing `normal`): a sound for what it hit (`others`: not your shot).
static func impact(world: Node, pos: Vector3, normal: Vector3, others := false) -> void:
	if world == null:
		return
	var camera := Hearing.listener(world)
	if camera == null or camera.global_position.distance_to(pos) > IMPACT_RANGE:
		return
	var surface := BoxMap.SURFACE_GROUND
	for map in RaidScope.nodes(world, &"box_maps"):
		surface = (map as BoxMap).surface_hit(pos - normal * 0.05)
		if surface != BoxMap.SURFACE_GROUND:
			break
	Effects.sound_at(world, impact_sound(surface), pos, -8.0 + (OTHERS_IMPACT_DB if others else 0.0), 0.12, 1.0, 3.0, IMPACT_RANGE)
	if surface == BoxMap.SURFACE_WATER:
		Effects.water_splash(world, pos)   # (sound polish: a little spray where it went in)


## Going into the water at `pos` (the surface), heard by you or (`own` false) out in the world (sound polish).
static func splash(node: Node, pos: Vector3, fall_speed: float, own_sound := true) -> void:
	if node == null or not node.is_inside_tree():
		return
	var big := fall_speed > 4.0
	var db := clampf(SPLASH_DB - 6.0 + fall_speed * 0.8, SPLASH_DB - 6.0, SPLASH_DB + 4.0)
	if own_sound:
		own_soft(node, SPLASH_BIG if big else SPLASH_SMALL, db)
	else:
		at_soft(node.get_tree().current_scene, SPLASH_BIG if big else SPLASH_SMALL, pos, db, WATER_RANGE)
	Effects.water_splash(node.get_tree().current_scene, pos, big)


## Which `LOOT` sound moving item `id` makes (sound polish).
static func loot_kind(id: String) -> String:
	if not ItemDB.ITEMS.has(id):
		return "generic"
	match ItemDB.kind(id):
		"weapon":
			return "weapon"
		"ammo":
			return "ammo"
		"heal":
			return "med"
		"drink":
			return "drink"
		"key":
			return "key"
		"armor", "helmet":
			return "gear"
		"backpack":
			return "pouch"
		"attachment", "throwable":
			return "part"
		"valuable":
			return LOOT_VALUABLES.get(id, "valuable")
	return "generic"


static func loot_sound(id: String) -> AudioStream:
	return LOOT[loot_kind(id)]
