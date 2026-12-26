class_name WalletRules
extends RefCounted
## The wallet (0.40.0, docs/context/WALLET.md): an account's tokens, gems, owned cosmetics and battle pass. Account-wide
## and kept by the Stash API apart from the PvP stash, so an expedition's wipe never touches it.
##   Earned money: gear and traders, as before. Never buys tokens, gems or skins.
##   Tokens: the free cosmetic currency, from the battle pass (owner 2026-12-08). Buy the regular shop skins.
##   Gems: bought with real money (not on sale yet: Steam Wallet and the phone stores are built and switched off,
##   Xsolla on the web comes later). Buy the paid pass, gem-only skins tokens never buy, and stash upgrades (owner 2026-12-08).
## None of the three ever turns into another. Store rules (docs/STORE_RULES.md §5): prices shown before buying, no
## cash-out, no trading, nothing random sold (no paid skin boxes, owner 2026-12-08), the paid pass is looks only.
## The game server works every change out with these rules; players only ask. A shared rule file (the netlock test).
## The numbers were OK'd by the owner on 2026-12-08.

## The season. The pass starts over when the id changes. (The end date is a "for now": owner 2026-12-25, it moves with the
## Steam launch. Before season 2 goes in: give out reached rewards nobody collected, pass_of drops them.)
const SEASON := {"id": "s1", "name": "SEASON 1", "ends": "2027-04-18"}
const TIERS := 50
## (owner OK, 2026-12-08) pass XP per tier.
const XP_PER_TIER := 1000
## The paid pass (owner OK, 2026-12-08).
const PASS_GEMS := 950
## (owner OK, 2026-12-08) pass XP from a PvP raid, counted by the server: for playing it, for extracting, and per kill (a PMC,
## real or AI, counts as a player: owner 2026-11-20), up to KILLS_COUNTED kills.
const XP_RAID := 100
const XP_EXTRACT := 300
const XP_KILL := 50
const XP_PMC_KILL := 100
const XP_BOSS_KILL := 150
const KILLS_COUNTED := 10
## (owner OK, 2026-12-08) gems for each PvP stash upgrade (OnlineProfile.STASH_ROWS levels; level 1 is the start). The same
## upgrades earned money buys (Profile.STASH_UPGRADE_COST): gems only skip the grind (owner 2026-12-08).
const STASH_GEMS: Array[int] = [0, 150, 350, 700]
## Skin rarities (owner 2026-12-10): uncommon = a new colour, rare = a bolder colour, epic = a whole new outfit,
## legendary = a whole outfit with glow and extras. Each has one price; uncommon and rare for tokens, epic and
## legendary only for gems. Straight buys, rarity and price shown: nothing random.
const RARITY := {
	"uncommon": {"name": "UNCOMMON", "color": Color(0.45, 0.8, 0.45), "tokens": 300},
	"rare": {"name": "RARE", "color": Color(0.4, 0.62, 0.95), "tokens": 600},
	"epic": {"name": "EPIC", "color": Color(0.74, 0.45, 0.92), "gems": 900},
	"legendary": {"name": "LEGENDARY", "color": Color(0.95, 0.75, 0.3), "gems": 1500},
}
## A gun skin costs about a third less than a character skin of its rarity (owner OK, 2026-12-22); a pet costs the same
## as a gun skin (owner OK, 2026-12-23).
const GUN_PRICES := {"uncommon": {"tokens": 200}, "rare": {"tokens": 400}, "epic": {"gems": 600}, "legendary": {"gems": 1000}}
## The shop: skin id -> {name, char, skin, rarity}. The launch skins (0.40.14); every season adds some. Skins stay for
## good. The first three skins of each character are free for everyone (Characters.SKINS).
const SHOP := {
	"skin:vega/storm": {"name": "VEGA STORM", "char": "vega", "skin": "storm", "rarity": "uncommon"},
	"skin:vega/aurora": {"name": "VEGA AURORA", "char": "vega", "skin": "aurora", "rarity": "rare"},
	"skin:vega/polar": {"name": "VEGA POLAR", "char": "vega", "skin": "polar", "rarity": "epic"},
	"skin:voss/ash": {"name": "VOSS ASH", "char": "voss", "skin": "ash", "rarity": "uncommon"},
	"skin:voss/emerald": {"name": "VOSS EMERALD", "char": "voss", "skin": "emerald", "rarity": "rare"},
	"skin:voss/commander": {"name": "VOSS COMMANDER", "char": "voss", "skin": "commander", "rarity": "epic"},
	"skin:sable/urban": {"name": "SABLE URBAN", "char": "sable", "skin": "urban", "rarity": "uncommon"},
	"skin:sable/autumn": {"name": "SABLE AUTUMN", "char": "sable", "skin": "autumn", "rarity": "rare"},
	"skin:sable/wildwood": {"name": "SABLE WILDWOOD", "char": "sable", "skin": "wildwood", "rarity": "legendary"},
	"skin:patch/forest": {"name": "PATCH FOREST", "char": "patch", "skin": "forest", "rarity": "uncommon"},
	"skin:patch/hivis": {"name": "PATCH HI-VIS", "char": "patch", "skin": "hivis", "rarity": "rare"},
	"skin:patch/hazmat": {"name": "PATCH HAZMAT", "char": "patch", "skin": "hazmat", "rarity": "epic"},
	"skin:nine/rust": {"name": "NINE RUST", "char": "nine", "skin": "rust", "rarity": "uncommon"},
	"skin:nine/void": {"name": "NINE VOID", "char": "nine", "skin": "void", "rarity": "rare"},
	"skin:nine/starfall": {"name": "NINE STARFALL", "char": "nine", "skin": "starfall", "rarity": "legendary"},
	"skin:korr/navy": {"name": "KORR NAVY", "char": "korr", "skin": "navy", "rarity": "uncommon"},
	"skin:korr/plum": {"name": "KORR PLUM", "char": "korr", "skin": "plum", "rarity": "rare"},
	# Gun skins (0.40.65, GunSkins): one kind of gun each, priced by GUN_PRICES.
	"gun:ak/winter": {"name": "HOUND WINTER", "gun": "ak", "skin": "winter", "rarity": "uncommon"},
	"gun:ak/tiger": {"name": "HOUND TIGER", "gun": "ak", "skin": "tiger", "rarity": "rare"},
	"gun:ak/commander": {"name": "HOUND COMMANDER", "gun": "ak", "skin": "commander", "rarity": "epic"},
	"gun:ak/wildwood": {"name": "HOUND WILDWOOD", "gun": "ak", "skin": "wildwood", "rarity": "legendary"},
	"gun:smg/dust": {"name": "WASP DUST", "gun": "smg", "skin": "dust", "rarity": "uncommon"},
	"gun:smg/toxic": {"name": "WASP TOXIC", "gun": "smg", "skin": "toxic", "rarity": "rare"},
	"gun:smg/hazmat": {"name": "WASP HAZMAT", "gun": "smg", "skin": "hazmat", "rarity": "epic"},
	"gun:smg/starfall": {"name": "WASP STARFALL", "gun": "smg", "skin": "starfall", "rarity": "legendary"},
	"gun:sniper/night": {"name": "LANCER NIGHT", "gun": "sniper", "skin": "night", "rarity": "uncommon"},
	"gun:sniper/autumn": {"name": "LANCER AUTUMN", "gun": "sniper", "skin": "autumn", "rarity": "rare"},
	"gun:sniper/polar": {"name": "LANCER POLAR", "gun": "sniper", "skin": "polar", "rarity": "epic"},
	"gun:sniper/dragon": {"name": "LANCER DRAGON", "gun": "sniper", "skin": "dragon", "rarity": "legendary"},
	# The hideout's pet (0.41.18, PetLooks): cat colours and other animals. The ginger cat is free.
	"pet:smoke": {"name": "SMOKE", "pet": "smoke", "rarity": "uncommon"},
	"pet:midnight": {"name": "MIDNIGHT", "pet": "midnight", "rarity": "uncommon"},
	"pet:snow": {"name": "SNOW", "pet": "snow", "rarity": "uncommon"},
	"pet:calico": {"name": "CALICO", "pet": "calico", "rarity": "rare"},
	"pet:siamese": {"name": "SIAMESE", "pet": "siamese", "rarity": "rare"},
	"pet:rat": {"name": "BUNKER RAT", "pet": "rat", "rarity": "rare"},
	"pet:raccoon": {"name": "RACCOON", "pet": "raccoon", "rarity": "epic"},
	"pet:fox": {"name": "FOX", "pet": "fox", "rarity": "epic"},
	"pet:shepherd": {"name": "SHEPHERD", "pet": "shepherd", "rarity": "epic"},
	"pet:starfall": {"name": "STARFALL CAT", "pet": "starfall", "rarity": "legendary"},
	"pet:robot": {"name": "ROBOT DOG", "pet": "robot", "rarity": "legendary"},
}
## The paid pass's last tier also gives this legendary (owner: one legendary is the top pass reward).
const PASS_TOP_SKIN := "skin:nine/starfall"


## A shop item's price: {"tokens": n} or {"gems": n}.
static func price_of(id: String) -> Dictionary:
	var item: Dictionary = SHOP.get(id, {})
	var rarity: Dictionary = (GUN_PRICES if item.has("gun") or item.has("pet") else RARITY).get(item.get("rarity", ""), {})
	return {"tokens": int(rarity["tokens"])} if rarity.has("tokens") else {"gems": int(rarity.get("gems", 0))}
## Gem packs: [gems, price in US cents]. Shown, not sold yet (GemStore; Steam's prices are in server/src/purchases.js too). Same price on every platform (owner).
const GEM_PACKS := [[500, 499], [1100, 999], [2400, 1999], [6500, 4999]]
## Gems a test account may give itself (the server's BLOXOV_TEST_WALLET list): playtesting before real sales.
const TEST_GEMS := 1000
const TEST_TOKENS := 300


## A wallet as the API sent it, cleaned, with the pass started over if it's from another season.
static func clean(data: Variant) -> Dictionary:
	var d: Dictionary = data if data is Dictionary else {}
	var owned: Array = []
	if d.get("owned") is Array:
		for id: Variant in d["owned"]:
			if id is String and not owned.has(id):
				owned.append(id)
	# (a refund: gems still owed, and the owned things that locks until they're paid off, server/src/purchases.js)
	var locked: Array = []
	if d.get("locked") is Array:
		locked = owned.filter(func(id: String) -> bool: return d["locked"].has(id))
	return {"tokens": maxi(int(d.get("tokens", 0)), 0), "gems": maxi(int(d.get("gems", 0)), 0), "owned": owned,
		"pass": pass_of(d.get("pass")), "owed": maxi(int(d.get("owed", 0)), 0), "locked": locked}


## What a clean wallet's owner may use: all they own but what a refund locked.
static func usable(wallet: Dictionary) -> Array:
	return wallet["owned"].filter(func(id: String) -> bool: return not wallet["locked"].has(id))


## The pass: {season, xp, paid, free: [tiers claimed], paid_got: [tiers claimed]}. Another season's starts over.
static func pass_of(data: Variant) -> Dictionary:
	var d: Dictionary = data if data is Dictionary else {}
	if d.get("season") != SEASON["id"]:
		return {"season": SEASON["id"], "xp": 0, "paid": false, "free": [], "paid_got": []}
	var tiers := func(key: String) -> Array:
		var out: Array = []
		if d.get(key) is Array:
			for t: Variant in d[key]:
				if (t is int or t is float) and int(t) >= 1 and int(t) <= TIERS and not out.has(int(t)):
					out.append(int(t))
		return out
	return {"season": SEASON["id"], "xp": maxi(int(d.get("xp", 0)), 0), "paid": d.get("paid") == true,
		"free": tiers.call("free"), "paid_got": tiers.call("paid_got")}


## The tier reached with `xp` (0 = none yet).
@warning_ignore("integer_division")
static func tier_of(xp: int) -> int:
	return mini(xp / XP_PER_TIER, TIERS)


## (owner OK, 2026-12-08) what a tier gives on a track ("free" or "paid"): {"tokens": n}, {"gems": n} or {"money": n} (earned
## money, into the PvP stash). Free track: money on odd tiers, 40 tokens on even ones, 150 on every 10th (1,550
## tokens and $125,000 a season). Paid track: 70 gems every 5th tier (700, most of the next pass), 60 tokens on the
## rest (2,400); the gem-only skins go on it once they're made.
static func reward(track: String, tier: int) -> Dictionary:
	if tier < 1 or tier > TIERS:
		return {}
	if track == "free":
		if tier % 10 == 0:
			return {"tokens": 150}
		return {"tokens": 40} if tier % 2 == 0 else {"money": 5000}
	if track == "paid":
		if tier == TIERS:
			return {"gems": 70, "own": PASS_TOP_SKIN}
		return {"gems": 70} if tier % 5 == 0 else {"tokens": 60}
	return {}


## Why `tier` on `track` can't be claimed now ("" = it can). The paid track waits while they owe gems (`owed`) from a refund.
static func claim_problem(bp: Dictionary, track: String, tier: int, owed := 0) -> String:
	if reward(track, tier).is_empty():
		return "bad_tier"
	if tier > tier_of(int(bp["xp"])):
		return "not_reached"
	if track == "paid" and not bp["paid"]:
		return "no_pass"
	if (bp["free"] if track == "free" else bp["paid_got"]).has(tier):
		return "claimed"
	if track == "paid" and owed > 0:
		return "owed"
	return ""


## Pass XP for a finished PvP raid: `kills` as NetAccounts counts them ([target, weapon, tags]). A crash gives none.
static func raid_xp(result: String, kills: Array) -> int:
	if result == "crash":
		return 0
	var xp := XP_RAID + (XP_EXTRACT if result == "extracted" else 0)
	for i in mini(kills.size(), KILLS_COUNTED):
		var target := str(kills[i][0]) if kills[i] is Array and not kills[i].is_empty() else ""
		xp += XP_PMC_KILL if target == "player" else (XP_BOSS_KILL if target == "boss" else XP_KILL)
	return xp


## A shop item's id for a skin.
static func skin_id(character: String, skin: String) -> String:
	return "skin:%s/%s" % [character, skin]


## Whether `skin` of `character` is locked for a wallet that owns `owned` (only shop skins can be).
static func skin_locked(character: String, skin: String, owned: Array) -> bool:
	var id := skin_id(character, skin)
	return SHOP.has(id) and not owned.has(id)


## The gems for the next PvP stash upgrade from `rows` (0 = none left).
static func stash_gems(rows: int) -> int:
	for i in OnlineProfile.STASH_ROWS.size():
		if OnlineProfile.STASH_ROWS[i] > rows:
			return STASH_GEMS[i]
	return 0


## "$4.99" for a pack's price in cents.
@warning_ignore("integer_division")
static func price_text(cents: int) -> String:
	return "$%d.%02d" % [cents / 100, cents % 100]
