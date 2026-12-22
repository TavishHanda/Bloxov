class_name GunSkins
extends RefCounted
## Gun skins (0.40.63, owner 2026-12-22): looks only, sold in the SHOP (WalletRules.SHOP, ids "gun:<weapon>/<skin>").
## A skin is for one kind of gun and belongs to the account for good: it shows on every gun of that kind you hold, and
## losing a gun loses only the gun (whoever loots it sees their own skin on it, or the plain gun).
## Which one you wear is in the characters' state ("gun_skins": weapon -> skin, Profile.characters), and others hear of
## it in the look text, after the character's tag: a digit per gun of ORDER (0 = plain), checked by the server.
## Pure data and rules: the server uses it too, so no player, gun or hideout scripts here. The models are
## assets/models/guns/skins/<gun>_<skin>.glb (art_source/scripts/make_gun_skins.py), shown by HeldGun.instance.

## Weapon -> its skins. New ones go on the END of a list, new guns on the end of ORDER (the look text sends indexes).
const SKINS := {"ak": ["winter", "tiger", "commander", "wildwood"], "smg": ["dust", "toxic", "hazmat", "starfall"],
	"sniper": ["night", "autumn", "polar", "dragon"]}
const ORDER: Array[String] = ["ak", "smg", "sniper"]
## A character's tag in the look text (Characters.net_tag) is this long; the guns' digits come after it.
const CHARACTER_TAG := 4


## The shop's id for a gun skin.
static func id_of(weapon: String, skin: String) -> String:
	return "gun:%s/%s" % [weapon, skin]


## The "gun_skins" part of a characters state from anything (a save, the network): real guns and skins only.
static func clean(data: Variant) -> Dictionary:
	var out := {}
	if data is Dictionary:
		for weapon: String in ORDER:
			if data.get(weapon) is String and (SKINS[weapon] as Array).has(data[weapon]):
				out[weapon] = data[weapon]
	return out


## The skins worn: weapon -> skin, only ones in `owned`.
static func worn(state: Dictionary, owned: Array) -> Dictionary:
	var out := clean(state.get("gun_skins"))
	for weapon: String in out.keys():
		if not owned.has(id_of(weapon, out[weapon])):
			out.erase(weapon)
	return out


## Puts `skin` on `weapon` ("" = the plain gun).
static func wear(state: Dictionary, weapon: String, skin: String) -> void:
	var skins := clean(state.get("gun_skins"))
	skins[weapon] = skin
	state["gun_skins"] = clean(skins)


## Worn skins as look text digits ("" when all are plain).
static func to_tag(skins: Dictionary) -> String:
	var tag := ""
	for weapon: String in ORDER:
		tag += str((SKINS[weapon] as Array).find(skins.get(weapon, "")) + 1)
	return tag.rstrip("0")


static func from_tag(tag: String) -> Dictionary:
	var out := {}
	for i in mini(tag.length(), ORDER.size()):
		var index := tag.unicode_at(i) - 49   # ("1" is the first skin)
		if index >= 0 and index < (SKINS[ORDER[i]] as Array).size():
			out[ORDER[i]] = SKINS[ORDER[i]][index]
	return out


## Someone's gun skins from their look text (`look_length`: the digits before the character's tag).
static func of_look(text: String, look_length: int) -> Dictionary:
	return from_tag(text.substr(look_length + CHARACTER_TAG))
