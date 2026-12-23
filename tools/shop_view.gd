extends SceneTree
## Screenshots of the hideout's SHOP tabs with a made-up wallet (0.40.27), to check the look without an account:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1920x1080 -s tools/shop_view.gd -- [out=/tmp/shop_]
## Writes <out>pass.png, <out>skins.png, <out>guns.png, <out>pets.png, <out>gems.png, <out>stash.png, <out>stash_screen.png (the hideout's stash),
## <out>characters.png and <out>traders.png.


func _initialize() -> void:
	var out := "/tmp/shop_"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	Profile.reset()
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	for i in 5:
		await process_frame
	hideout.screen.open_stash(Profile.stash)
	for i in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "stash_screen.png")
	if OS.get_cmdline_user_args().has("sizes"):
		print("FIT need ", hideout.screen.fit_need(), " factor ", hideout.screen._fit_factor)
		for c: Control in (hideout.screen._center.get_child(0) as Control).get_children():
			print("  col ", c.get_class(), " min ", c.get_combined_minimum_size())
	Characters.set_owned(["gun:ak/wildwood", "gun:smg/dust", "pet:fox", "pet:smoke"])
	Profile.characters["pet"] = "fox"
	GunSkins.wear(Profile.characters, "ak", "wildwood")
	Network.main.wallet = {"tokens": 640, "gems": 1250, "owned": ["skin:vega/storm", "gun:ak/wildwood", "gun:smg/dust", "pet:fox", "pet:smoke"],
		"pass": {"season": WalletRules.SEASON["id"], "xp": 3420, "paid": false, "free": [1, 2], "paid_got": []}}
	hideout.show_screen("shop")
	var shop: ShopScreen = hideout.shop_screen
	for id: String in ShopScreen.TABS:
		shop.show_tab(id)
		shop._cover.visible = false
		for i in 8:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + id + ".png")
		print("saved ", out + id + ".png")
	# (0.40.32) the character and trader screens, in the same look.
	for screen: String in ["characters", "traders"]:
		hideout.show_screen(screen)
		for i in 8:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + screen + ".png")
		print("saved ", out + screen + ".png")
	# (0.40.33) each character's showroom picture, after it has idled a moment.
	hideout.show_screen("characters")
	var chars := hideout.find_children("*", "CharacterScreen", true, false)
	if not chars.is_empty():
		var screen := chars[0] as CharacterScreen
		for id: String in Characters.LIST:
			screen.showing = id
			screen.refresh()
			for i in 40:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png(out + "char_" + id + ".png")
	quit()
