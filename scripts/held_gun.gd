class_name HeldGun
extends RefCounted
## The gun a character model holds in third person, kept apart from the model (0.15.0): character models come with
## a gun drawn in (a "Gun" node with a "Muzzle" empty, see art_source/scripts/make_character.py), and this swaps it
## for the model of the gun the character actually carries. The gun models (0.18.1) are separate .glb files made by
## art_source/scripts/make_gun.py; first person uses the same ones (GunViewModels).

## Weapon item id -> its model, assets/models/guns/<name>.glb.
const MODELS := {"ak": "hound", "reaper": "reaper", "pistol": "stinger", "smg": "wasp", "shotgun": "mauler", "sniper": "lancer",
	"viper": "viper", "hornet": "hornet", "brawler": "brawler", "talon": "talon", "arclight": "arclight", "mutt": "mutt", "jolt": "jolt"}


## Skin models loaded so far, kept: "<weapon>/<skin>" -> scene.
static var _skins := {}


## Weapon `id`'s model in gun skin `skin` (GunSkins; "" or one without a model: the plain gun).
static func scene(id: String, skin := "") -> PackedScene:
	if skin != "":
		var key := id + "/" + skin
		if not _skins.has(key):
			var path := "res://assets/models/guns/skins/%s_%s.glb" % [MODELS[id], skin]
			_skins[key] = load(path) if ResourceLoader.exists(path) else null
		if _skins[key] != null:
			return _skins[key]
	return load("res://assets/models/guns/%s.glb" % MODELS[id])


## A new instance of weapon `id`'s model (nodes Body, Mag, Muzzle, Grip, Sight, Optic, Fore: see make_gun.py), in gun
## skin `skin` if given: the same nodes in the same places, only the looks differ.
static func instance(id: String, skin := "") -> Node3D:
	var art: Node3D = scene(id, skin).instantiate()
	PixelModel.make_crisp(art)
	return art


## Replaces the "Gun" node of `model` with weapon `key`'s model in gun skin `skin` (same place, same name, held by its grip, with a
## "Muzzle" node at its muzzle, so `$Model/Gun/Muzzle` still works). Returns the new gun node, or the old one when
## there's nothing to swap.
static func show(model: Node3D, key: String, skin := "") -> Node3D:
	var old := model.get_node_or_null("Gun") as Node3D
	if old == null or not MODELS.has(key) or (old.get_meta("gun", "") == key and old.get_meta("skin", "") == skin):
		return old
	var gun := Node3D.new()
	gun.transform = old.transform
	gun.visible = old.visible
	gun.set_meta("gun", key)
	gun.set_meta("skin", skin)
	model.remove_child(old)
	old.free()
	gun.name = "Gun"
	model.add_child(gun)
	var art := instance(key, skin)
	Layered.apply(art)
	art.name = "Art"
	art.position = -(art.get_node("Grip") as Node3D).position
	gun.add_child(art)
	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = art.position + (art.get_node("Muzzle") as Node3D).position
	gun.add_child(muzzle)
	return gun


## Shows `attachments` (slot -> id, a weapon stack's) on held gun `gun` (from `show`, weapon `key`): the same part
## models as first person (GunViewModels.dress), its Muzzle moved out past a barrel part. Looks only (never on the
## server: it has no real meshes, so nothing is dressed headless unless a test sets `dress_headless`).
static var dress_headless := false


static func dress(gun: Node3D, key: String, attachments: Dictionary) -> void:
	var art := gun.get_node_or_null("Art") as Node3D
	if art == null or not ItemDB.ITEMS.has(key) or (DisplayServer.get_name() == "headless" and not dress_headless):
		return
	var muzzle_rest := art.position + (art.get_node("Muzzle") as Node3D).position
	GunViewModels.dress(gun, str(ItemDB.ITEMS[key].get("model", key)), attachments, muzzle_rest)
