extends SceneTree
## Pictures of worn gear (WornGear, 0.40.69): characters in rows of gear sets, from the front, the side and behind.
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gear_sheet.gd -- [out=/tmp/gear] [who=vega/nova,korr/frost]
## Writes <out>-<character>-<skin>.png: a column per set, a row per side.
const SETS := [["", "", ""], ["armor_light", "helmet_basic", "backpack_small"], ["armor_light", "", "backpack_medium"],
	["armor_heavy", "helmet_good", "backpack_large"], ["armor_assault", "helmet_assault", "backpack_raid"]]
const CELL := Vector2i(300, 380)


func _initialize() -> void:
	var out := "/tmp/gear"
	var who := ["vega/nova"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("who="):
			who = Array(a.substr(4).split(","))
	var preview := CharacterPreview.new(4.6)
	preview.size = CELL
	root.add_child(preview)
	preview.view.size = CELL
	preview.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview.view.transparent_bg = false
	RenderingServer.set_default_clear_color(Color("5b6066"))
	for name: String in who:
		var sheet := Image.create(CELL.x * SETS.size(), CELL.y * 3, false, Image.FORMAT_RGB8)
		for i in SETS.size():
			preview.model = null
			for old in preview.view.find_children("Character*", "", false, false):
				preview.view.remove_child(old)
				old.free()
			preview.show_character(name.get_slice("/", 0), name.get_slice("/", 1))
			WornGear.wear(preview.model as PixelModel, SETS[i][0], SETS[i][1], SETS[i][2])
			for side in 3:
				preview.turn = [0.45, PI / 2.0, PI + 0.5][side]
				for f in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				var shot := preview.view.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, side * CELL.y))
		sheet.save_png("%s-%s.png" % [out, name.replace("/", "-")])
	quit()
