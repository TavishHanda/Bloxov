extends SceneTree
## Screenshots of the main screen's PvE / PvP cards (0.41.58): nothing picked, each picked, and PLAY PvP's arrival in the
## hideout. SIZE is the --resolution:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/title_view.gd -- [out=/tmp/title_]

var _out := "/tmp/title_"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
	Profile.reset()
	Profile.tutorial["step"] = 999   # (no walk round over it)
	GameSettings.load_settings()
	GameSettings.play_mode = ""
	SessionStore.clear()
	TitleScreen.always_load = true   # (the Steam version's loading screen first)
	change_scene_to_file("res://scenes/title.tscn")
	for i in 3:
		await process_frame
	var title: TitleScreen = current_scene
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + "loading.png")
	while not title.ready_to_play:
		await process_frame
	await _shot("new")
	title.pick(Profile.SOLO)
	await _shot("pve")
	title.pick(Profile.ONLINE)
	await _shot("pvp")
	(title.cards[Profile.ONLINE] as ModeCard).set_account_line("Sign in with Steam: no password.")
	await _shot("pvp_steam")
	title._show_page("options")
	await _shot("options")
	title._show_page("")
	title.play_picked()
	for i in 120:
		await process_frame
	await _shot("arrive_pvp")
	quit()


func _shot(id: String) -> void:
	for i in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + id + ".png")
