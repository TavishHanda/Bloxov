class_name Traders
extends RefCounted
## The hideout's traders (0.16.0, Economy update, owner): one per kind of goods, each with levels that unlock
## better stock. A trader levels up by finishing their quests for that level (0.16.13, owner: quests, see Quests) and,
## for some levels, spending some money with them (Profile.trader_spent), so progress is access to gear, not power. Each trader buys back its own kinds of items; valuables go to the valuables trader.
## Names (owner): Ponta (guns, 0.25.4), Big Don (supplies, 0.25.4; "The Big Don" on his screen and in his lines since 0.29.7), Supreme (valuables), Ming (boxes), Mercy (meds, 0.40.10; was "Medic").

## 0.25.6 (owner): 1.56, was 1.2 (30% dearer, so a good kit takes 2-3 raids; tools/economy_sim.gd).
const BUY_MARKUP := 1.56
## What a trader pays for gear (guns, meds, supplies); valuables sell for full value.
const GEAR_SELL_RATE := 0.6

## id -> name, its tab label and blurb in the hideout, the kinds it buys, sell rate, and its levels. Each level: money spent to reach it, and the stock it
## adds ([item id, amount per purchase]). Level 1 is open from the start.
const LIST := {
	"guns": {"name": "Ponta", "tab": "GUNS", "about": "Guns, ammo, attachments, grenades.", "kinds": ["weapon", "attachment", "ammo", "throwable"], "rate": GEAR_SELL_RATE,
		"levels": [
			{"spent": 0, "stock": [["pistol", 1], ["mutt", 1], ["smg", 1], ["shotgun", 1], ["rifle_ammo", 60], ["pistol_ammo", 50], ["smg_ammo", 60],
				["shells", 12], ["red_dot", 1], ["choke", 1], ["taped_grip", 1], ["muzzle_brake", 1], ["fast_mag", 1]]},
			{"spent": 15000, "stock": [["ak", 1], ["viper", 1], ["hornet", 1], ["brawler", 1], ["foregrip", 1], ["ext_mag", 1], ["holo_sight", 1], ["grenade", 1],
				["sniper", 1], ["sniper_ammo", 10], ["scope_4x", 1]]},
			{"spent": 40000, "stock": [["talon", 1], ["jolt", 1], ["scope_8x", 1], ["suppressor", 1]]},
			# 0.39.28 (owner): the Best attachments (Tactical Grip, Heavy Suppressor, Full Choke, Drum Mag) are never sold: found only.
		]},
	"meds": {"name": "Mercy", "tab": "MEDS", "about": "Bandages and medkits.", "kinds": ["heal"], "rate": GEAR_SELL_RATE,
		"levels": [
			{"spent": 0, "stock": [["bandage", 1]]},
			{"spent": 0, "stock": [["medkit", 1]]},
		]},
	"supplies": {"name": "Big Don", "title": "The Big Don", "tab": "GEAR", "about": "Armor, helmets, backpacks, drinks, stash space.", "kinds": ["armor", "helmet", "backpack", "drink"], "rate": GEAR_SELL_RATE,
		"levels": [
			{"spent": 0, "stock": [["backpack_small", 1], ["energy_drink", 1]]},
			{"spent": 5000, "stock": [["backpack_medium", 1], ["armor_light", 1], ["helmet_basic", 1]]},
		]},
	"valuables": {"name": "Supreme", "tab": "LOOT", "about": "Buys valuables and keys at full value. Sells nothing.", "kinds": ["valuable", "key"], "rate": 1.0, "levels": [{"spent": 0, "stock": []}]},
	"ming": {"name": "Ming", "tab": "MING", "about": "Uncle Ming keeps the outpost entertained. Pick a box, pay, see what's inside. The odds are on every box.", "kinds": [], "rate": 1.0, "levels": [{"spent": 0, "stock": []}]},
}


## Ming's mystery boxes (0.16.2, owner): pay earned money, get one random item from the box, with every chance
## shown before you buy (STORE_RULES.md section 5; never the premium currency). 0.41.9 (owner picked the odds): a box
## rolls a rarity from "tiers" (percent), then any item of its "kinds" in that rarity, all equally likely, so a new item
## joins its box by itself. Boss gear stays out: guns and gear have no "epic" tier, and "special" items never come from
## a box. "by_tier": the odds are listed per rarity instead of per item (the Loot Box has too many).
## On average what comes out sells for about half of a Gun or Gear Box's price and three quarters of a Loot Box's, so
## they're a money sink (tools/economy_sim.gd prints the numbers).
const BOXES := {
	"gun_box": {"name": "Gun Box", "price": 12000, "kinds": ["weapon"],
		"tiers": {"common": 70, "uncommon": 25, "rare": 5}},
	"gear_box": {"name": "Gear Box", "price": 10000, "kinds": ["armor", "helmet", "backpack"],
		"tiers": {"uncommon": 75, "rare": 25}},
	"loot_box": {"name": "Loot Box", "price": 3500, "kinds": ["valuable"], "by_tier": true,
		"tiers": {"common": 15, "uncommon": 38, "rare": 35, "epic": 10, "legendary": 2}},
}


## Everything of this rarity that can come out of a box.
static func box_items(box: String, rarity: String) -> Array[String]:
	return ItemDB.of_rarity(BOXES[box]["kinds"], rarity)


## Rolls one of Ming's boxes: an item id.
static func open_box(box: String) -> String:
	var tiers: Dictionary = BOXES[box]["tiers"]
	var total := 0
	for weight: int in tiers.values():
		total += weight
	var pick := randi() % total
	for rarity: String in tiers:
		pick -= tiers[rarity]
		if pick < 0:
			return box_items(box, rarity).pick_random()
	return box_items(box, tiers.keys()[0])[0]


## [[label, percent, key], ...] for showing a box's odds (key: an item id, or a rarity).
static func box_odds(box: String) -> Array:
	var tiers: Dictionary = BOXES[box]["tiers"]
	var total := 0
	for weight: int in tiers.values():
		total += weight
	var out := []
	for rarity: String in tiers:
		var chance: float = 100.0 * tiers[rarity] / total
		if BOXES[box].get("by_tier", false):
			out.append(["%s valuable" % rarity.capitalize(), chance, rarity])
			continue
		var items := box_items(box, rarity)
		for id in items:
			out.append([ItemDB.display_name(id), chance / items.size(), id])
	return out


## A box's picture (tools/render_box_pictures.gd); `lifted`: with its lid up.
static func box_picture(box: String, lifted := false) -> Texture2D:
	return load("res://assets/icons/boxes/%s%s.png" % [box, "_open" if lifted else ""])


## The name a trader goes by on their own screen and in messages and quest lines (0.29.7, owner): "title" when it has
## one ("The Big Don"), else "name". Tabs, buttons and lists keep the short "name" so they fit on phones.
static func title(id: String) -> String:
	return String(LIST[id].get("title", LIST[id]["name"]))


static func buy_price(id: String, amount: int) -> int:
	return ceili(ItemDB.value(id) * amount * BUY_MARKUP)


## What the trader that buys this kind of item pays for it.
static func sell_price(stack: ItemStack) -> int:
	return roundi(stack.value() * float(LIST[buyer_for(stack.id)]["rate"]))


## Repairs (0.27.0, the Durability update; owner picked trader repairs, no kits): Ponta fixes guns, Big Don armor
## and helmets, back to new for 60% of the value the wear took off. That's exactly what fixing it adds to its sell
## price, so buying worn gear, repairing and selling never makes money. Keys can't be repaired. Earned money only.
const REPAIR_RATE := 0.6
const REPAIRERS := {"weapon": "guns", "armor": "supplies", "helmet": "supplies"}


## The trader that repairs this item ("" if nobody does).
static func repairer_for(id: String) -> String:
	return REPAIRERS.get(ItemDB.kind(id), "")


## What repairing this stack back to new costs (0 if it isn't worn or can't be repaired). Free kit gear is free to fix.
static func repair_price(stack: ItemStack) -> int:
	if repairer_for(stack.id) == "" or stack.condition() >= 1.0 or stack.free:
		return 0
	return maxi(ceili(ItemDB.value(stack.id) * 0.7 * (1.0 - stack.condition()) * REPAIR_RATE), 1)


## Whether this stack is worn and someone can repair it.
static func can_repair(stack: ItemStack) -> bool:
	return stack != null and repairer_for(stack.id) != "" and stack.condition() < 1.0


## The trader that buys this item back.
static func buyer_for(id: String) -> String:
	var kind := ItemDB.kind(id)
	for trader: String in LIST:
		if kind in LIST[trader]["kinds"]:
			return trader
	return "valuables"


## The trader that sells this item at some level, or "" if it's loot-only.
static func trader_for(id: String) -> String:
	for trader: String in LIST:
		for level: Dictionary in LIST[trader]["levels"]:
			for entry: Array in level["stock"]:
				if entry[0] == id:
					return trader
	return ""


## The trader's level (1-based) after spending `spent` with them.
## `done`: finished quest ids. Each level needs the one before it, its quests done and its money spent.
static func level(trader: String, spent: int, done: Array = []) -> int:
	var levels: Array = LIST[trader]["levels"]
	var reached := 1
	for i in range(1, levels.size()):
		if spent < int(levels[i]["spent"]) or not Quests.for_level(trader, i + 1).all(func(id: String) -> bool: return done.has(id)):
			break
		reached = i + 1
	return reached


static func max_level(trader: String) -> int:
	return LIST[trader]["levels"].size()


## Money still to spend for the level after `lv` (on top of its quests), or 0 at the top or when it's already spent.
static func next_level_cost(trader: String, lv: int, spent: int) -> int:
	if lv >= max_level(trader):
		return 0
	return maxi(int(LIST[trader]["levels"][lv]["spent"]) - spent, 0)


## [[item id, amount, level needed], ...]: everything this trader ever sells, in level order.
static func stock(trader: String) -> Array:
	var out := []
	var levels: Array = LIST[trader]["levels"]
	for i in levels.size():
		for entry: Array in levels[i]["stock"]:
			out.append([entry[0], entry[1], i + 1])
	return out
