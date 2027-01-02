class_name CrewTalk
extends RefCounted
## Everyone in the hideout's name and what they say (0.41.16, owner: "give all the people their names and like...
## you're able to talk to them"). Our own words (not player text). The crew say one when you USE them (the next one each
## time); the traders greet you as you come up to their counter. Keyed by the crew's ids (HideoutCrew.CREW) and
## "trader_<id>" for the traders, whose names are Traders.LIST's.

const NAMES := {"sleeper": "Dozer", "cook": "Gus", "cards_a": "Dutch", "cards_b": "Ollie", "mechanic": "Sparks",
	"coffee": "Hollis", "roam_a": "Rook", "roam_b": "Finch", "boxer": "Knuckles"}

const LINES := {
	"sleeper": ["Mmh... five more minutes.", "Zzz... not the boots... those are my good boots...",
		"Mm... wake me when the war's over.", "Zzz... no, the OTHER tunnel...", "Hnnh... shut the hatch... draught..."],
	"cook": ["Stew's on. Don't ask what's in it. It's mostly potato.", "The cat thinks this is its kitchen. The cat is right.",
		"Eat something before you head up.", "Somebody keeps taking my spoon. I have one spoon.",
		"You made it back. Good. More for the pot."],
	"cards_a": ["Pull up a bench. Ollie cheats, but slowly.", "I'm up three bolts and a button. Big night.",
		"If it goes quiet up there, don't trust it.", "Never open a door you can't back out of.",
		"We've been playing this hand since Tuesday."],
	"cards_b": ["Dutch says I cheat. Dutch can't count.", "I had a great hand, then a shell shook it off the table.",
		"Check your bag before you go. Then check it again.", "Come home with half a bag. Better than not coming home.",
		"Deal you in? No? Smart."],
	"mechanic": ["Hear that? No rattle. I'm a genius.", "This generator runs on hope and one good bolt.",
		"Use the workbench all you like. Just leave my wrench.", "That truck in the garage is our way out. One part at a time.",
		"If the lights flicker, that's the war. If they go out, that's me."],
	"coffee": ["First coffee of the day. Or the fifth. No windows down here.", "Try a gun on the range before you pay for it.",
		"Breathe out, then shoot.", "Quiet range, warm mug. This is the good part.",
		"Go on, show me a group at a hundred metres."],
	"roam_a": ["I keep looking at the map hoping it'll change.", "Know your way out before you go in.",
		"The better the loot, the longer the walk home.", "Not every fight is yours. Pick the ones that are.",
		"Good to see you back in one piece."],
	"roam_b": ["Best seat in the house is by the water.", "Put something on the jukebox, would you?",
		"Ever listened to those falls on Frontlines? Sounds hollow behind the water.", "It's not much, but it's ours.", "Some nights you almost forget there's a war on.", "The cat sat on me. I live here now."],
	"boxer": ["Guard up. Always guard up.", "One more round. I said that an hour ago.", "The bag's undefeated. So far.",
		"Want a go? It doesn't hit back.", "Legs win fights. Know when to use them."],
	"trader_guns": ["Point it at the floor till you've paid.", "Back again? Good. That means you aimed.",
		"A clean rifle never argued with me.", "Range is down the tunnel. Break it in there."],
	"trader_meds": ["Sit still. No? Fine. Take a bandage with you.", "Come back with all your fingers, please.",
		"Patch up before it's urgent.", "You look tired. Drink some water."],
	"trader_supplies": ["The Big Don sees you, my friend.", "Good armor, good bag, good day.",
		"Everything's a fair price. I decided it was.", "You carry it out, The Big Don finds it a shelf."],
	"trader_valuables": ["Show me something that shines.", "I pay full value. I have standards.",
		"Careful with the glass, please.", "Every trinket has a story. I pay for the metal."],
	"trader_ming": ["Uncle Ming is happy to see you!", "No hurry. Sit, look, enjoy.",
		"Every box shows its odds. Uncle Ming hides nothing.", "Save some coin for dinner, eh?"],
}


## What they say, in order. Rook starts with the map's open leads (0.43.21), the map you've picked first.
static func lines(id: String) -> Array:
	if id != "roam_a":
		return LINES[id]
	var out := []
	for k in RaidMap.MAPS.size():
		var lead := Quests.current_lead((maxi(RaidMap.map_index(), 0) + k) % RaidMap.MAPS.size())
		if lead != "":
			out.append(Quests.LIST[lead]["text"])
	if out.is_empty():
		out.append("You've been everywhere I know about. Draw me a new map sometime.")
	return out + LINES[id]


## The person's name.
static func name_of(id: String) -> String:
	if id.begins_with("trader_"):
		return String(Traders.LIST[id.trim_prefix("trader_")]["name"])
	return String(NAMES.get(id, ""))
