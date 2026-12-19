extends SceneTree
## Screenshots of the hideout's SHOP tabs with a made-up wallet (0.40.27), to check the look without an account:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1920x1080 -s tools/shop_view.gd -- [out=/tmp/shop_]
## Writes <out>pass.png, <out>skins.png, <out>gems.png, <out>stash.png, <out>stash_screen.png (the hideout's stash),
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
	Network.main.wallet = {"tokens": 640, "gems": 1250, "owned": ["skin:vega/storm"],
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
	# (0.40.31) the character and trader screens, in the same look.
	for screen: String in ["characters", "traders"]:
		hideout.show_screen(screen)
		for i in 8:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + screen + ".png")
		print("saved ", out + screen + ".png")
	quit()
