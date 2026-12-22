class_name KillNames
extends RefCounted
## What each kind of AI is called in the kill feed, by its scene's name (0.40.51, out of kill_feed_hud.gd so the server
## can name them too: it must not load a HUD script).

const LIST := {"scav": "Scav", "sniper": "Sniper", "raider": "Raider", "boss": "Bon", "player": "PMC", "pmc_ai": "PMC", "bloxov_ai": "Bloxov",
	# (Riptide, 0.35.34)
	"deckhand": "Deckhand", "trooper": "Exion Trooper", "guard_riptide": "Guard", "boss_raijin": "Raijin", "boss_ace": "Ace",
	"boss_orbit": "Orbit", "boss_volt": "Volt", "spotter_volt": "Spotter",
	"troop_volt": "Volt's Trooper", "guard_volt": "Volt's Guard"}


## The name for a kind ("scav" -> "Scav").
static func of_kind(kind: String) -> String:
	return LIST.get(kind, kind.capitalize())


## The name for an AI in the raid ("" if it's gone, or not made from a scene).
static func of_ai(ai: Node) -> String:
	if ai == null or not is_instance_valid(ai) or ai.scene_file_path == "":
		return ""
	return of_kind(ai.scene_file_path.get_file().get_basename())
