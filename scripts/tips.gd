class_name Tips
extends RefCounted
## Tips for new players, all of them in one place (owner, 2026-12-29: new players "just don't know what to do"; the
## tutorial stays as it is, tips "help players figure out and navigate the UI and game"). RaidTips shows the raid's,
## HideoutTips the hideout's and the menus'; TipCard is what they look like.
## A tip comes up when its moment does. One that matters comes back ("times") until you've done what it says, then
## never again; the rest show once. "Show tips" in OPTIONS and in the pause menu turns every one of them off.
## What you've seen is saved with the profile on your own device (Profile.tutorial): nothing here is sent anywhere.

## The first few tips say where the switch is.
const FOOTERS := 4
const FOOTER_RAID := "Turn tips off: {pause}, then Show tips."
const FOOTER_HOME := "Turn tips off: MENU, OPTIONS, Show tips."

## id -> "text": {keys} as in Keybinds.words, {names} given by whoever shows it; "touch": the same for the on-screen
## buttons, where it differs; "caps": the keys drawn beside it; "times": how often it may come up (1 if left out);
## "gap": seconds before it may come up again; "now": it can't wait for a quiet moment, and is put over one that can.
## In order of importance: the first whose moment it is gets the card.
const RAID := {
	"downed": {"now": true, "times": 2, "gap": 60.0,
		"text": "You're down. Crawl behind something. A teammate can get you up by holding {use} on you.",
		"touch": "You're down. Crawl behind something. A teammate can get you up by holding USE on you."},
	"mate_down": {"now": true, "times": 3, "gap": 40.0, "caps": ["interact"],
		"text": "Your teammate is down. Get right next to them and hold {use}.",
		"touch": "Your teammate is down. Get right next to them and hold USE."},
	"low": {"now": true, "times": 5, "gap": 25.0, "caps": ["hotbar_3"],
		"text": "Low health! Press {meds} to use your {med}.",
		"touch": "Low health! Tap ITEM and pick your {med}."},
	"low_none": {"now": true, "times": 3, "gap": 90.0, "caps": ["map"],
		"text": "Low health and nothing to heal with. Search for bandages, or get out: {map} shows the extracts.",
		"touch": "Low health and nothing to heal with. Search for bandages, or get out: MAP shows the extracts."},
	"empty": {"now": true, "times": 3, "gap": 30.0, "caps": ["reload"],
		"text": "Your gun is empty. Get behind something and press {reload}.",
		"touch": "Your gun is empty. Get behind something and tap RELOAD."},
	"swap_gun": {"now": true, "times": 3, "gap": 45.0,
		"text": "No rounds left for this gun. Press {slot} for your {gun}.",
		"touch": "No rounds left for this gun. Tap your {gun} at the bottom of the screen."},
	"no_rounds": {"now": true, "times": 2, "gap": 120.0, "caps": ["melee"],
		"text": "Out of ammo. {melee} swings your knife. Search for {ammo}, or head for an extract.",
		"touch": "Out of ammo. The knife is under ITEM. Search for {ammo}, or head for an extract."},
	"clock": {"now": true, "caps": ["map"],
		"text": "Two minutes left. Get to an extract now, or you lose what you carry. {map} shows them.",
		"touch": "Two minutes left. Get to an extract now, or you lose what you carry. MAP shows them."},
	"closed": {"now": true, "times": 3, "gap": 45.0, "caps": ["map"],
		"text": "This extract is closed. Press {map}: the green flags are the ones open for you.",
		"touch": "This extract is closed. Tap MAP: the green flags are the ones open for you."},
	"extract": {"now": true, "times": 2, "gap": 60.0,
		"text": "Stay in here until the countdown ends and it's all yours."},
	"hurt": {"now": true, "times": 2, "gap": 60.0, "caps": ["hotbar_3"],
		"text": "You're hurt. Get behind something first, then press {meds} to heal.",
		"touch": "You're hurt. Get behind something first, then tap ITEM and pick a bandage."},
	"start": {"times": 2, "gap": 9999.0, "caps": ["map"],
		"text": "Find loot, then leave by an extract (green light) in time. {map} shows them.",
		"touch": "Find loot, then leave by an extract (green light) in time. MAP shows them."},
	"search": {"times": 3, "gap": 45.0, "caps": ["interact"],
		"text": "Hold {use} to search. Don't let go early.",
		"touch": "Hold USE to search. Don't let go early."},
	"body": {"times": 3, "gap": 60.0, "caps": ["interact"],
		"text": "Search who you beat: hold {use} on the bag. Their gun and gear are yours to take.",
		"touch": "Search who you beat: hold USE on the bag. Their gun and gear are yours to take."},
	"full": {"times": 2, "gap": 90.0, "caps": ["inventory"],
		"text": "Bag full? Press {tab}, right-click something cheap and Drop it. Or leave with what you have.",
		"touch": "Bag full? Tap BAG, hold something cheap, let go, then Drop. Or leave with what you have."},
	"better": {"times": 3, "gap": 60.0, "caps": ["inventory"],
		"text": "That {item} beats what you're wearing. Press {tab} next to it and drag it onto yours.",
		"touch": "That {item} beats what you're wearing. Tap BAG next to it and drag it onto yours."},
	"better_in": {"times": 3, "gap": 60.0, "caps": ["interact"],
		"text": "The {item} in there beats what you're wearing. Open it again and drag it onto yours."},
	"get_gun": {"times": 3, "gap": 60.0, "caps": ["inventory"],
		"text": "You have no big gun, and there's one here: {item}. Press {tab} and drag it onto you.",
		"touch": "You have no big gun, and there's one here: {item}. Tap BAG and drag it onto you."},
	"get_gun_in": {"times": 3, "gap": 60.0, "caps": ["interact"],
		"text": "You have no big gun, and there's one in there: {item}. Open it again and drag it onto you."},
	"key": {"text": "Locked. {where}"},
	"switch": {"text": "This switch opens an extract. It also sounds an alarm, and everyone near comes to look."},
	"swim": {"text": "You can't shoot in the water. Ladders are the way back out."},
	"aim": {"times": 3, "gap": 120.0, "caps": ["aim"],
		"text": "Hold {aim_low} to aim. Your shots go much straighter.",
		"touch": "Tap AIM before you shoot. Your shots go much straighter."},
	"tired": {"times": 2, "gap": 120.0, "caps": ["hotbar_5"],
		"text": "Out of breath? Press {drink} for your Energy Drink and you can run for a while without tiring.",
		"touch": "Out of breath? Tap ITEM and pick your Energy Drink. You can run for a while without tiring."},
	"grenade": {"times": 2, "gap": 180.0, "caps": ["hotbar_4", "shoot"],
		"text": "You carry a grenade. Press {nade} to take it out, then {fire} to throw it.",
		"touch": "You carry a grenade. Tap ITEM, pick it, then press FIRE to throw it."},
	"armor": {"times": 2, "gap": 600.0,
		"text": "Your {item} is nearly worn out and stops very little now. A trader can repair it at home."},
	"map": {"times": 3, "gap": 150.0, "caps": ["map"],
		"text": "Lost? Press {map}. You're the yellow arrow, the green flags are your ways out.",
		"touch": "Lost? Tap MAP. You're the yellow arrow, the green flags are your ways out."},
	"ladder": {"text": "Walk into a ladder to climb. {sprint} slides down, {jump} lets go.",
		"touch": "Walk into a ladder to climb. JUMP lets go."},
	"ping": {"caps": ["ping"],
		"text": "{ping} pings what you look at for your teammate. Press twice for 'enemy here'.",
		"touch": "PING marks what you look at for your teammate. Tap twice for 'enemy here'."},
	"moves": {"caps": ["jump", "crouch"],
		"text": "{jump} climbs low walls. {crouch} makes you quiet and harder to see.",
		"touch": "JUMP climbs low walls. CROUCH makes you quiet and harder to see."},
	"leave": {"text": "You can leave whenever you like. Getting out with a little beats dying with a lot."},
}

## Where a key turns up, for the tip at its door.
const KEY_FROM := {
	"bunker_key": "Bon carries the Bunker Key, up in the town hall.",
	"bank_vault_key": "Raiders and lockers sometimes hold the Bank Vault Key. Supreme's first inside job here pays one.",
	"impound_key": "The ship's bridge and the workshops sometimes hold the Impound Key. Supreme's lighthouse job pays one.",
	"count_room_key": "Safes in the park's offices sometimes hold the Count Room Key. Ponta's Drop Tower job pays one.",
	"armory_key": "Ace and Orbit sometimes carry the Lab Armory Key.",
}

## The hideout's: "at" is where it shows: "walk" (on foot) or one of the menu's screens (Hideout.current_screen, "map").
const HOME := {
	"loot_home": {"at": "walk", "times": 2, "gap": 9999.0, "caps": ["inventory"],
		"text": "You got out! Press {tab} and put your loot in the STASH. It's always safe there.",
		"touch": "You got out! Tap MENU and put your loot in the STASH. It's always safe there."},
	"died_home": {"at": "walk", "times": 2, "gap": 9999.0, "caps": ["inventory"],
		"text": "What you carried is gone, but your STASH is safe. Press {tab} to gear up again.",
		"touch": "What you carried is gone, but your STASH is safe. Tap MENU to gear up again."},
	"range": {"at": "walk", "caps": [],
		"text": "Want to practise? The shooting range in here is free, ammo too."},
	"free_kit": {"at": "gear", "times": 3, "gap": 120.0,
		"text": "No gun left? {free_kit} gives you a basic set of gear for nothing."},
	"no_gun": {"at": "gear", "times": 3, "gap": 120.0,
		"text": "Drag a gun from your STASH onto you, then rounds for it and something to heal with."},
	"to_stash": {"at": "gear", "times": 3, "gap": 120.0,
		"text": "Hold Shift and click your loot: it jumps to the STASH, where you can't lose it.",
		"touch": "Drag your loot into the STASH, where you can't lose it."},
	"sell": {"at": "gear", "times": 3, "gap": 120.0,
		"text": "Turn loot into money: right-click it, then Sell.",
		"touch": "Turn loot into money: hold it, let go, then Sell."},
	"repair": {"at": "gear", "times": 3, "gap": 180.0,
		"text": "Your {item} is worn down. Right-click it, then Repair.",
		"touch": "Your {item} is worn down. Hold it, let go, then Repair."},
	"hand_in": {"at": "gear", "times": 3, "gap": 180.0,
		"text": "You have something {trader} wants. Press TRADERS, then {trader}, then HAND IN."},
	"level_up": {"at": "gear", "times": 3, "gap": 180.0,
		"text": "{trader} can level up and sell you better things. Press TRADERS, then {trader}, then LEVEL UP."},
	"secure": {"at": "gear",
		"text": "Whatever is in the SECURE POCKET comes home even if you die. Keep something small and good in it."},
	"points": {"at": "gear", "times": 2, "gap": 600.0,
		"text": "You have a point to spend on {who}. Press {button}, then OPEN SKILL TREE."},
	"craft_ready": {"at": "gear", "times": 2, "gap": 600.0,
		"text": "You have the parts for this: {item}. Press MENU, then CRAFT.",
		"touch": "You have the parts for this: {item}. Open CRAFT."},
	"loadouts": {"at": "gear",
		"text": "Same gear every raid? MENU, then LOADOUTS, saves it as a set and puts it back on for you."},
	"at_traders": {"at": "traders",
		"text": "Buy in the middle, sell on the right. The quests on the left pay, and open better things to buy."},
	"at_craft": {"at": "craft",
		"text": "Pick something, look at what it NEEDS, then CRAFT. The parts turn up in raids."},
	"at_characters": {"at": "characters",
		"text": "Raids level up who you play as. Each level gives a point for the skill tree."},
	"at_record": {"at": "record",
		"text": "Today's quests change every day. Kills only count if you get out alive."},
	"at_map": {"at": "map",
		"text": "New here? FRONTLINES is the calmest map to start on."},
}


## The switch: "Show tips" in OPTIONS and the pause menu.
static func on() -> bool:
	return Profile.tutorial.get("tips", false) == true


## The player's own choice, which stands from now on. Turning tips back on starts them over, or someone who has seen
## them all would turn them on and get none.
static func set_on(yes: bool) -> void:
	if yes and not on():
		Profile.tutorial["seen"] = []
		Profile.tutorial["shown"] = {}
	Profile.tutorial["tips"] = yes
	Profile.tutorial.erase("unsettled")
	Profile.save_profile()


## Over for good: you've done what it says, or it has come up as often as it may.
static func seen(id: String) -> bool:
	return (Profile.tutorial.get("seen", []) as Array).has(id)


static func retire(id: String) -> void:
	if not seen(id):
		(Profile.tutorial["seen"] as Array).append(id)


static func entry(id: String) -> Dictionary:
	return RAID[id] if RAID.has(id) else HOME[id]


static func times_shown(id: String) -> int:
	return int((Profile.tutorial.get("shown", {}) as Dictionary).get(id, 0))


## Tip `id` just came up. (Saved with the profile the next time that is: at the end of the raid, leaving the menu.)
static func note_shown(id: String) -> void:
	if not Profile.tutorial.get("shown") is Dictionary:
		Profile.tutorial["shown"] = {}
	Profile.tutorial["shown"][id] = times_shown(id) + 1
	if times_shown(id) >= int(entry(id).get("times", 1)):
		retire(id)


## The words, with the keys and `names` ({med: "Bandage"}) filled in, for the controls in use now.
static func words(id: String, names := {}) -> String:
	var tip := entry(id)
	return Keybinds.words(String(tip.get("touch", tip["text"]) if TouchInput.active else tip["text"]).format(names))


static func caps(id: String) -> Array:
	return entry(id).get("caps", [])


## The line under the first few tips: how to turn them off. "" once you've had it a few times.
static func footer(id: String) -> String:
	var had := 0
	for other: String in Profile.tutorial.get("shown", {}):
		had += times_shown(other)
	if had > FOOTERS:
		return ""
	return FOOTER_RAID.format({"pause": "the pause button" if TouchInput.active else "Esc"}) if RAID.has(id) else FOOTER_HOME
