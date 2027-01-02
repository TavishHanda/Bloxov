extends RefCounted
## The last step of the website's start (WebBoot): what the title screen does elsewhere before PLAY, then the hideout.
## A script of its own, so WebBoot can run before any of these classes are loaded.


static func go(tree: SceneTree, hideout: PackedScene) -> void:
	GameSettings.load_settings()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	StartupTimes.mark_started()
	Profile.load_profile()   # (asks which tab plays now, so the answer is in by the time you're in the hideout)
	tree.change_scene_to_packed(hideout)
