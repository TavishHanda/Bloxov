extends SceneTree
## Screenshots of the purchase card's steps, the top bar offline / online, and the walkable hideout's corners (0.41.45):
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/purchase_view.gd -- [out=/tmp/buy_]

var _out := "/tmp/buy_"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
	Profile.reset()
	Profile.money = 65000
	Profile.tutorial["step"] = 999   # (no walk round over it)
	Profile.characters["picked"] = true
	var world = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	for i in 90:
		await process_frame
	await _shot("walk")
	world.open_menu("supplies")
	var hideout = world.menu
	await _shot("bar_offline")
	hideout.ask_stash_upgrade()
	await _shot("ask")
	hideout.purchase._shown_at -= 1000
	(hideout.purchase.find_child("Buy", true, false) as Button).pressed.emit()
	await _shot("done")
	hideout.purchase.close()
	hideout.buy("energy_drink", 1)
	await _shot("small")
	Network.main.wallet = {"tokens": 640, "gems": 1250, "owned": [], "pass": {"season": WalletRules.SEASON["id"], "xp": 3420, "paid": false, "free": [], "paid_got": []}}
	hideout.show_screen("shop")
	var shop: ShopScreen = hideout.shop_screen
	shop.show_tab("guns")
	shop._cover.visible = false
	shop._offered = shop._offer("gun:ak/wildwood")
	hideout.purchase.item = shop._offered
	hideout.purchase.waiting()
	await _shot("waiting")
	Network.main.wallet["gems"] = 250
	shop._on_result("shop_buy", true, {})
	shop._cover.visible = false
	await _shot("skin")
	hideout.purchase.failed("Not enough for that")
	await _shot("failed")
	hideout.purchase.close()
	SessionStore.clear()
	hideout.switch_mode(Profile.ONLINE)
	hideout.show_screen("gear")
	await _shot("sign_in")
	hideout.signin_panel.visible = false
	await _shot("cover")
	hideout._show_signin_page("account")
	hideout.signin_panel.visible = true
	await _shot("account")
	quit()


func _shot(id: String) -> void:
	for i in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + id + ".png")
