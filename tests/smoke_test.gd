extends SceneTree
## Headless gameplay test, run by CI:  godot --headless --fixed-fps 60 -s tests/smoke_test.gd
## (--fixed-fps 60 makes every frame exactly 1/60 s of game time, so the test is deterministic and runs
## much faster than real time; it also works without the flag, just slower.)
##
## Loads the raid scene and plays through it: shooting the dummy, reloading, aiming, accuracy and recoil,
## time-to-kill numbers, a scav shooting you, the knife, movement/crouch/stamina/jump, loot containers and
## models, the grid inventory, equipment, the inventory screen (incl. no empty "ghost" stack after using up a
## dragged item, and dropped guns keeping their rounds), healing, extracting, dying, the saved profile,
## the hideout (buy/sell/free kit) and settings.
##
## Each block of checks is a named section, run in order with the player reset in between (see _reset).
## Run only some of them (their dependencies come along, see NEEDS):
##   godot --headless --fixed-fps 60 -s tests/smoke_test.gd -- section=knife,heal
##   SECTION=knife godot --headless --fixed-fps 60 -s tests/smoke_test.gd
## Your saved profile (user://profile.json) is backed up at the start and put back before the test quits.

## Every section, in the order they run.
const SECTIONS: Array[String] = [
	"shoot", "reload", "ads", "arms", "accuracy", "recoil", "ttk", "scav_shoots", "knife", "scav_hit", "senses", "spotting", "close_range", "lost_close", "crest", "melee", "spawn_budget", "zones", "sniper", "boss", "volt", "shelter", "teamwork", "pathing", "ai_vault", "patrol", "ai_lod", "scav_looting", "cover", "ai_reload", "ai_grenades", "boss_styles", "ai_bodies", "lean", "hurt", "raiders", "pmc_ai", "pmc_plan", "pmc_apart", "pmc_leave", "pmc_fights_ai", "pmc_breakoff", "pmc_ears", "pmc_routes", "ai_cleanup", "hud", "touch", "free_cam", "comfort", "pings",
	"movement", "stealth", "jump", "reacts", "vault", "step_over", "window_vault", "bushes_bars", "fall", "stuck", "map_holes", "through_walls", "ladder", "prone", "stance", "containers", "items", "doors", "crate_model", "characters", "grid", "inventory",
	"equipment", "loot_ui", "dropped_gun", "heal", "meds", "downed", "extract", "death", "profile", "hideout", "hideout_world", "tutorial", "settings", "backup", "stash_modes", "keybinds", "crafting", "playables", "expedition",
	"ghost_stack", "owner_rules", "matchmaking", "net", "pvp", "online_ai", "online_bots", "bloxov", "online_loot", "anticheat", "pvp_accounts", "steam", "wallet", "pvp_hideout", "rejoin", "solo_rejoin", "old_bloxov", "riptide", "park", "leave_raid", "attachments", "leaves", "new_guns", "ai_loadouts", "mouse", "look",
	"sound", "sound_polish", "netlock", "mapmodels", "web_packs", "web_engine", "visit_steps", "draw_calls", "raid_prep",
]
## Sections that build on what an earlier one left behind. Running one also runs these (recursively).
const NEEDS := {
	"scav_hit": ["scav_shoots"],  # shoots and kills the scav spawned there
	"equipment": ["inventory"],  # counts the bandages picked up there (hotbar key 3)
	"loot_ui": ["equipment"],  # moves the watch/bandages from "inventory", swaps the heavy armor and pistol
	"heal": ["loot_ui"],  # uses one of the 7 bandages; adjusts the expected loot value
	"meds": ["heal"],  # puts the inventory and health back as "heal" left them
	"extract": ["heal"],  # checks the loot value carried out
	"death": ["extract"],
	"profile": ["death"],  # extracting saved the equipment
	"hideout": ["profile"],  # sells the gold watch put in the stash there
}
const PROFILE_PATH := "user://profile.json"
## Where the player stands for most tests: facing the dummy, open road behind.
const START_SPOT := Vector3(0, 0.1, -10)
const SCAV_SCENE := "res://scenes/scav.tscn"
const SNIPER_SCENE := "res://scenes/sniper.tscn"
const BOSS_SCENE := "res://scenes/boss.tscn"
const RAIDER_SCENE := "res://scenes/raider.tscn"
const PMC_AI_SCENE := "res://scenes/pmc_ai.tscn"

var _failures := 0
## Contents of the profile save before the test ran (null = there wasn't one).
var _profile_backup: Variant = null
var _started_msec := 0

# Shared between sections.
var main: Node
var player: Player
var raid: Raid
var gun: Gun
var dummy: Node3D
var dummy_health: Health
var inv: Inventory
var loot_ui: LootUI
## The scav from "scav_shoots" (shot and killed in "scav_hit").
var enemy: Scav = null
## Value the player should be carrying out at extraction (set in "inventory", kept up to date after).
var expected_value := 0


func _initialize() -> void:
	_backup_profile()
	Quests.daily_on = false   # (0.41.39: which are up depends on the date; "economy" checks them)
	SoloRaid.on = false   # (0.40.63: these raids leave no save behind; "solo_rejoin" turns it on)
	BotNames.bloxov_one_in = 0   # (0.40.60: his own section brings him in; elsewhere every bot is an ordinary one)
	# PvP is on for everyone since 0.31.4; the sections test the one-stash online flow unless they force it on.
	_pvp_default_was = GameSettings.pvp_stash_default
	GameSettings.pvp_stash_default = false
	# TEMP playtest AI cut (0.35.21): the map checks below expect the real numbers; one check turns it back on.
	_ai_scale_was = Network.playtest_ai_scale
	Network.playtest_ai_scale = 1.0
	# Watchdog: if a script error stops the test mid-way, fail instead of hanging CI. (Game time: with --fixed-fps
	# it runs faster than real time; the whole test is about 550 game seconds by 0.40.29, so the old 600 s limit
	# tripped on Windows CI part-way through with no error: 900 s leaves room.)
	create_timer(900.0, true).timeout.connect(func() -> void:
		print("SMOKE TEST: TIMED OUT (a script error probably stopped the test; see errors above)")
		_quit(1))
	_run.call_deferred()


func _run() -> void:
	_started_msec = Time.get_ticks_msec()
	var selected := _selected_sections()
	if selected.is_empty():
		_quit(1)
		return
	await _setup()
	for section in selected:
		print("[%s]" % section)
		await Callable(self, "_section_" + section).call()
		await _reset()
	print("SMOKE TEST: %s (%d sections, %.1fs)" % ["PASSED" if _failures == 0 else "%d FAILED" % _failures,
		selected.size(), (Time.get_ticks_msec() - _started_msec) / 1000.0])
	_quit(1 if _failures > 0 else 0)


## Sections to run, from `-- section=a,b` or the SECTION environment variable (default: all),
## plus what they need, in the normal order. Empty = a bad section name.
func _selected_sections() -> Array[String]:
	var wanted := OS.get_environment("SECTION")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("section="):
			wanted = arg.trim_prefix("section=")
	if wanted.strip_edges() == "":
		return SECTIONS.duplicate()
	var include := {}
	var todo: Array = Array(wanted.split(",", false)).map(func(s: String) -> String: return s.strip_edges())
	while not todo.is_empty():
		var name: String = todo.pop_back()
		if not SECTIONS.has(name):
			print("Unknown section '%s'. Sections: %s" % [name, ", ".join(SECTIONS)])
			return []
		if not include.has(name):
			include[name] = true
			todo.append_array(NEEDS.get(name, []))
	var result: Array[String] = []
	for name in SECTIONS:
		if include.has(name):
			result.append(name)
	print("Running sections: %s" % ", ".join(result))
	return result


func _setup() -> void:
	# Start from a fresh profile, so a save left over from an earlier run can't change the starting kit.
	Profile.reset()
	Profile.save_profile()
	# Seed before the scene exists, so the raid's spawn point and loot rolls are the same every run.
	seed(12345)
	# The checks below are built around the raid scene's small test map (real maps get their own section).
	RaidMap.scene_path = ""
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	# The HUD pauses the game while the mouse isn't captured (always, in headless). Turn that off.
	main.get_node("HUD").process_mode = Node.PROCESS_MODE_DISABLED
	paused = false
	await _frames(5)

	# A raid starts with exactly the spawner's initial_count enemies (owner: 3).
	var spawner := main.get_node("EnemySpawner")
	var at_start := get_nodes_in_group("enemies").size()
	_check(at_start == spawner.initial_count and spawner.initial_count == 3, "raid starts with 3 enemies (%d)" % at_start)
	# Clear out spawned enemies so the test is predictable.
	spawner.queue_free()
	for node in get_nodes_in_group("enemies"):
		node.queue_free()
	await _frames(5)

	player = main.get_node("Player") as Player
	raid = main.get_node("Raid") as Raid
	# The raid puts the player at a random spawn; use the one facing the dummy.
	player.teleport_to(START_SPOT)
	await physics_frame
	gun = player.gun
	inv = player.inventory
	loot_ui = main.get_node("HUD").loot_ui
	dummy = main.get_node("TargetDummy") as Node3D
	dummy_health = dummy.get_node("Health") as Health
	_check(player != null and gun != null and dummy_health != null, "scene has player, gun and dummy")


## Between sections: let go of every key and put the player back to a clean state at START_SPOT.
## Deliberately leaves the gun's magazine and stats alone (sections set those up themselves).
func _reset() -> void:
	for action in InputMap.get_actions():
		Input.action_release(action)
	if player != null and is_instance_valid(player) and not player.controls_locked():
		player.set_crouching(false)
		player.teleport_to(START_SPOT)  # also zeroes velocity
		player.rotation.y = PI
		player.head.rotation.x = 0.0
		player.recoil.rotation = Vector3.ZERO
		player._recoil_debt = Vector2.ZERO
		player.stamina = player.max_stamina
		player.is_exhausted = false
		player.health.heal(player.health.max_health)
		gun._bloom = 0.0
		gun._flinch_spread = 0.0
	for item in get_nodes_in_group(GroundItem.GROUP):   # (what the last section dropped)
		item.queue_free()
	await physics_frame
	await physics_frame


# --- Sections ------------------------------------------------------------------

func _section_shoot() -> void:
	# Aim straight at the dummy's chest and fire one perfectly accurate shot.
	gun.base_spread_deg = 0.0
	gun.hip_spread_deg = 0.0
	gun.moving_spread_deg = 0.0
	_aim(dummy.global_position + Vector3(0, 1.0, 0))
	await physics_frame
	await physics_frame
	# (the player may still be dropping onto the floor at the start: airborne spread would throw the shot off)
	for i in 120:
		if player.is_on_floor():
			break
		await physics_frame
	# (no leftover flinch or bloom: a scav may have shot at you by now)
	gun._flinch_spread = 0.0
	gun._bloom = 0.0
	player.add_kick(0.0, 0.0)
	_aim(dummy.global_position + Vector3(0, 1.0, 0))
	var before := dummy_health.current
	gun.shoot_once()
	_check(dummy_health.current == before - gun.damage, "body shot deals %d damage (got %d)" % [gun.damage, before - dummy_health.current])
	_check(gun.in_mag == gun.mag_size - 1, "shooting uses ammo")

	# Headshot.
	await create_timer(0.3).timeout
	_aim(dummy.global_position + Vector3(0, 1.65, 0))
	await physics_frame
	await physics_frame
	before = dummy_health.current
	gun.shoot_once()
	var expected := roundi(gun.damage * gun.headshot_multiplier)
	_check(before - dummy_health.current == expected, "headshot deals %d damage (got %d)" % [expected, before - dummy_health.current])
	# Gun wear (0.27.0): each shot wears the gun 1. A worn gun spreads more, up to 20% worn out, and never jams
	# (0.28.1, owner: jams didn't fit the arcade style).
	_check(gun.weapon.durability == ItemDB.max_durability(gun.weapon.id) - 2, "each shot wears the gun 1 point (%d left)" % gun.weapon.durability)
	gun.weapon.durability = ItemDB.max_durability(gun.weapon.id)
	var new_spread := gun.current_spread()
	gun.weapon.durability = 0
	_check(is_equal_approx(gun.current_spread(), new_spread * 1.2) and not gun.has_method("jam"),
		"a worn-out gun spreads 20%% more (%.5f vs %.5f) and never jams" % [gun.current_spread(), new_spread])
	gun.weapon.durability = ItemDB.max_durability(gun.weapon.id)


func _section_reload() -> void:
	# No spare ammo (polish): R says so under the crosshair; it doesn't reload.
	var spare := gun.reserve
	var mag_now := gun.in_mag
	inv.take(gun.ammo_id, spare)
	gun.in_mag = maxi(gun.mag_size - 1, 0)
	gun.start_reload()
	_check(not gun.is_reloading and gun.no_ammo_until > Time.get_ticks_msec(), "R with no spare ammo shows the no-ammo prompt")
	gun.no_ammo_until = 0
	inv.add(gun.ammo_id, spare)
	gun.in_mag = mag_now
	# RESET TO DEFAULTS (polish) and decor jobs only count real jobs.
	GameSettings.volume = 0.1
	GameSettings.sensitivity = 2.0
	GameSettings.reset_defaults()
	_check(is_equal_approx(GameSettings.volume, GameSettings.DEFAULT_VOLUME) and is_equal_approx(GameSettings.sensitivity, 1.0),
		"RESET TO DEFAULTS puts the settings back")
	# Full screen (0.41.12, computer builds): saved with the settings, on by default, F11 and Alt+Enter.
	var f11 := InputEventKey.new()
	f11.physical_keycode = KEY_F11
	f11.pressed = true
	var alt_enter := InputEventKey.new()
	alt_enter.physical_keycode = KEY_ENTER
	alt_enter.pressed = true
	var plain_enter := alt_enter.duplicate() as InputEventKey
	alt_enter.alt_pressed = true
	_check(GameSettings.is_fullscreen_key(f11) and GameSettings.is_fullscreen_key(alt_enter)
		and not GameSettings.is_fullscreen_key(plain_enter), "F11 and Alt+Enter switch full screen, Enter alone doesn't")
	GameSettings.set_fullscreen(false)
	var windowed := GameSettings.from_text(GameSettings.save_text())
	GameSettings.reset_defaults()
	_check(windowed.get_value("graphics", "fullscreen", true) == false and GameSettings.fullscreen,
		"the full screen choice is saved and RESET TO DEFAULTS turns it back on")
	var hand := gun.model.get_node("Hands/hound_L") as Node3D
	var mag := gun.model.get_node("Art/Mag") as Node3D
	var hand_rest := hand.position
	var mag_rest := mag.position
	gun.start_reload()
	# Reload animation (0.20.24): the left hand pulls the mag out partway through, both are back after.
	await create_timer(gun.reload_time * 0.33).timeout
	var fist := gun.model.get_node("Hands/grab_L") as Node3D
	_check(fist.visible and not hand.visible and fist.position.distance_to(hand_rest) > 0.05 and mag.position.distance_to(mag_rest) > 0.03,
		"the left hand takes the mag out while reloading")
	await create_timer(gun.reload_time * 0.67 + 0.3).timeout
	_check(gun.in_mag == gun.mag_size and not gun.is_reloading, "reload refills the magazine")
	# (0.40.56, owner) healing stops a reload, no rounds lost.
	gun.in_mag = mag_now - 1
	inv.add(gun.ammo_id, 1)
	var hp_now := player.health.current
	player.health.current -= 10
	var meds := inv.count_of("bandage")
	gun.start_reload()
	var was_on := gun.is_reloading
	player.try_heal()
	_check(was_on and player.is_healing() and not gun.is_reloading and gun.in_mag == mag_now - 1, "healing stops a reload")
	player.heal_time_left -= Player.HEAL_CANCEL_AFTER
	player.cancel_heal()
	player.health.current = hp_now
	_check(inv.count_of("bandage") == meds, "and the bandage comes back when that's cancelled")
	inv.take(gun.ammo_id, 1)
	gun.in_mag = mag_now
	# (0.40.56, owner) each gun waits out its own shot: the pistol doesn't wait for the rifle's bolt, and swapping back
	# doesn't skip it.
	var first := gun.weapon
	var other_gun := ItemStack.new("pistol")
	gun._cooldown = 1.4
	gun._apply_weapon(other_gun)
	var pistol_wait := gun._cooldown
	await create_timer(0.2).timeout
	gun._apply_weapon(first)
	_check(pistol_wait <= 0.0 and gun._cooldown > 0.9 and gun._cooldown < 1.3 and gun._resting.is_empty(),
		"a swapped-to gun doesn't wait out the other's bolt; back on it, the rest of it is still to go (%.2f)" % gun._cooldown)
	gun._cooldown = 0.0
	await create_timer(gun.switch_time + 0.1).timeout
	_check(hand.position.is_equal_approx(hand_rest) and mag.position.is_equal_approx(mag_rest)
		and hand.visible and not fist.visible, "the hand and mag are back on the gun")
	# Each gun its own reload (0.25.29): the Lancer's bolt turns up and back and the right hand works it, the Stinger's
	# mag drops out of the grip; everything is back in place after.
	var sniper := gun._models["sniper"] as Node3D
	var bolt := sniper.get_node("Art/Bolt") as Node3D
	var right := sniper.get_node("Hands/lancer_R") as Node3D
	var right_rest := right.position
	GunViewModels.reload_pose(sniper, "sniper", 0.4, false)
	_check(bolt.rotation.z > 1.0 and bolt.position.z > (bolt.get_meta("rest") as Vector3).z + 0.05
		and right.position.distance_to(right_rest) > 0.03, "the Lancer reloads by working its bolt")
	GunViewModels.reload_pose(sniper, "sniper", -1.0, false)
	_check(bolt.rotation.is_zero_approx() and right.position.is_equal_approx(right_rest), "the Lancer's bolt and hand go back")
	var pistol := gun._models["pistol"] as Node3D
	var pistol_mag := pistol.get_node("Art/Mag") as Node3D
	GunViewModels.reload_pose(pistol, "pistol", 0.15, true)
	_check(pistol_mag.position.y < (pistol_mag.get_meta("rest") as Vector3).y - 0.1, "the Stinger's mag drops out of the grip")
	GunViewModels.reload_pose(pistol, "pistol", -1.0, false)
	# The reloads made in Blender (0.40.94): a clip for each gun, the new mag in the hand on its way, everything back
	# where it was by the end, and the Mauler's shell in the fingers.
	for key: String in ["rifle", "reaper", "talon", "mutt", "smg", "hornet", "pistol", "viper"]:
		var model := gun._models[key] as Node3D
		for from_empty: bool in [false, true]:
			GunViewModels.reload_pose(model, key, 0.0, from_empty)
			var its_mag := model.get_node("Art/Mag") as Node3D
			var its_rest: Vector3 = its_mag.get_meta("rest")
			GunViewModels.reload_pose(model, key, 0.42, from_empty)
			_check(its_mag.position.distance_to(its_rest) > 0.05, "%s: a new mag is on its way" % key)
			GunViewModels.reload_pose(model, key, 0.999, from_empty)
			_check(its_mag.position.distance_to(its_rest) < 0.004
				and (model.get_node("Art/Bolt") as Node3D).position.distance_to(model.get_node("Art/Bolt").get_meta("rest")) < 0.004,
				"%s: mag and bolt are home at the end of a reload" % key)
			GunViewModels.reload_pose(model, key, -1.0, false)
	for key: String in ["shotgun", "brawler"]:
		var model := gun._models[key] as Node3D
		GunViewModels.reload_pose(model, key, 0.3, false)
		_check((model.get_node("Shell") as Node3D).visible and (model.get_node("Hands/small_L") as Node3D).visible, "%s: a shell in the fingers" % key)
		GunViewModels.reload_pose(model, key, -1.0, false)
		_check(not (model.get_node("Shell") as Node3D).visible, "%s: no shell after" % key)


func _section_ads() -> void:
	# Aim down sights: hold RMB -> zoom in, gun centered, crosshair off, tighter spread, slower walk, no sprint.
	var hip_fov := player.camera.fov
	Input.action_press("aim")
	await create_timer(gun.ads_time + 0.2).timeout
	_check(gun.aim == 1.0 and gun.is_aiming(), "holding aim fully aims in after %.2fs" % gun.ads_time)
	_check(absf(player.camera.fov - gun.ads_fov) < 0.5 and player.camera.fov < hip_fov, "aiming zooms the camera (%.0f -> %.0f)" % [hip_fov, player.camera.fov])
	# 0.21.16 (owner: aiming in moved your aim a little lower): the sights line up on the middle, where the shots go.
	var sight_at := player.camera.to_local((gun.model.get_node("Art/Sight") as Node3D).global_position)
	_check(absf(sight_at.x) < 0.001 and absf(sight_at.y) < 0.001, "aimed, the iron sights sit on the middle of the screen (%.4f, %.4f)" % [sight_at.x, sight_at.y])
	player.rotation.y = PI
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await create_timer(1.0).timeout
	_check(not player.is_sprinting() and absf(player.horizontal_speed() - player.walk_speed * player.ads_move_multiplier) < 0.3,
		"aiming blocks sprint and slows you (%.2f m/s)" % player.horizontal_speed())
	Input.action_release("sprint")
	Input.action_release("move_forward")
	Input.action_release("aim")
	await create_timer(gun.ads_time + 0.2).timeout
	_check(gun.aim == 0.0 and absf(player.camera.fov - hip_fov) < 0.5, "releasing aim goes back to hip")
	# First-person hands (0.20.15): both hands on the gun, each forearm from its wrist towards the camera's elbows.
	var hands := gun.model.get_node_or_null("Hands") as Node3D
	var wrist := hands.get_node("hound_R") as Node3D if hands != null else null
	var arm := hands.get_node("ArmR") as Node3D if hands != null else null
	_check(hands != null and hands.visible and hands.get_node_or_null("hound_L") != null and arm != null
		and arm.global_position.distance_to(wrist.global_position) < 0.001
		and gun.to_local(arm.global_position - arm.global_basis.z).y < gun.to_local(arm.global_position).y,
		"the gun is held in two hands, the forearms running down from the wrists")
	# 0.21.11: in your character's jacket and gloves.
	var sleeve_paths: Array[String] = []
	for mesh: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false) + ([arm] if arm is MeshInstance3D else []):
		for i in mesh.mesh.get_surface_count():
			var over := mesh.get_surface_override_material(i) as BaseMaterial3D
			if over != null and over.albedo_texture != null:
				sleeve_paths.append(over.albedo_texture.resource_path.get_file())
	var want_sleeve := "sleeve-%s.png" % PlayableModels.hands_look(Profile.characters)["Top"]   # (your character's, 0.39)
	var want_glove := "glove-%s.png" % PlayableModels.hands_look(Profile.characters)["Gloves"]
	_check(sleeve_paths.has(want_sleeve) and sleeve_paths.has(want_glove), "the hands wear your character's jacket and gloves %s" % str(sleeve_paths))
	# 0.38.14 (owner): every character and skin has its own sleeves and gloves (make_hand_skins.py).
	var missing: Array[String] = []
	for id: String in Characters.ORDER:
		for skin: String in Characters.SKINS[id]:
			for kind in ["sleeve", "glove"]:
				var path := "res://assets/models/hands/outfit/%s-%s-%s.png" % [kind, id, skin]
				if not ResourceLoader.exists(path):
					missing.append(path.get_file())
	_check(missing.is_empty() and want_sleeve.begins_with("sleeve-" + str(Profile.characters.get("selected", "vega")) + "-"),
		"every character's skins have their own first-person sleeves and gloves (missing %s)" % str(missing))
	var ak_data := ItemDB.item("ak")
	_check(ak_data["hip_spread"] >= ak_data["spread"] * 4.0, "hip fire is much looser than aimed fire")
	player.teleport_to(START_SPOT)
	await create_timer(0.5).timeout


func _section_arms() -> void:
	# Arm bob and bare fists (0.40.74): fists only with no gun; the arms swing when walking; OPTIONS turns it off.
	var fists := player.camera.get_node("FistHands") as FistHands
	await create_timer(0.3).timeout
	_check(not fists.wanted() and not fists.visible, "no fists while you hold a gun")
	var kept: Dictionary = player.inventory.equipment.duplicate()
	player.inventory.equipment["primary"] = null
	player.inventory.equipment["secondary"] = null
	player.inventory.equipment_changed.emit()
	await create_timer(0.4).timeout
	var right := fists.find_child("bare_R", true, false) as Node3D
	var left := fists.find_child("bare_L", true, false) as Node3D
	_check(fists.visible and right != null and left != null and right.visible and left.visible, "with no gun both fists are up")
	var still := right.position
	var moved := 0.0
	player.rotation.y = PI
	Input.action_press("move_forward")
	for i in 40:
		await process_frame
		moved = maxf(moved, right.position.distance_to(still))
	_check(player.arm_swing > 0.8 and moved > 0.022, "the fists bob as you walk (%.3f m)" % moved)
	GameSettings.arm_bob = false
	moved = 0.0
	for i in 40:
		await process_frame
		moved = maxf(moved, right.position.distance_to(still))
	_check(moved < 0.02, "with Arm bob off they barely move (%.3f m)" % moved)
	GameSettings.arm_bob = true
	Input.action_release("move_forward")
	player.inventory.equipment.merge(kept, true)
	player.inventory.equipment_changed.emit()
	await create_timer(0.6).timeout
	_check(not fists.visible, "the fists go once a gun is back in hand")
	player.global_position = START_SPOT
	player.rotation.y = 0.0


func _section_accuracy() -> void:
	# Accuracy targets (AK, scav chest 0.5 m wide at 20 m; shots land evenly inside the spread circle).
	gun._apply_weapon(gun.weapon)  # restore the real stats ("shoot" zeroed the spread)
	var target_deg := rad_to_deg(atan(0.25 / 20.0))
	var hit_rate := func(spread: float) -> float: return minf(1.0, pow(target_deg / spread, 2.0))
	var rates := {
		"hip standing": hit_rate.call(gun.spread_for(0.0, false, false, false)),
		"hip crouched": hit_rate.call(gun.spread_for(0.0, false, true, false)),
		"hip walking": hit_rate.call(gun.spread_for(0.0, true, false, false)),
		"aimed standing": hit_rate.call(gun.spread_for(1.0, false, false, false)),
		"aimed crouched": hit_rate.call(gun.spread_for(1.0, false, true, false)),
		"aimed walking": hit_rate.call(gun.spread_for(1.0, true, false, false)),
	}
	_check(rates["hip standing"] > 0.7 and rates["hip standing"] < 0.8, "hip fire standing hits ~75%% at 20 m (%.0f%%)" % (rates["hip standing"] * 100))
	_check(rates["hip crouched"] > 0.85 and rates["hip crouched"] < 0.95, "hip fire crouched hits ~90%% (%.0f%%)" % (rates["hip crouched"] * 100))
	_check(rates["hip walking"] < 0.3, "hip fire while walking is hard (%.0f%%)" % (rates["hip walking"] * 100))
	_check(rates["aimed standing"] > 0.99 and rates["aimed crouched"] > 0.99, "aimed shots standing/crouched hit 100%")
	# 0.38.13 (owner: "way more bullet spread" moving and jumping): moving spread doubled, so aimed walking is loose too.
	_check(rates["aimed walking"] > 0.2 and rates["aimed walking"] < 0.4, "aimed while walking hits ~30%% (%.0f%%)" % (rates["aimed walking"] * 100))
	_check(gun.spread_for(1.0, false, false, true) > 7.0, "shooting in the air spreads by over 7 degrees")


func _section_recoil() -> void:
	# Recoil: a burst climbs your view; it settles back after you stop. Getting shot flinches your aim.
	var pitch_before := player.head.rotation.x
	for i in 8:
		gun.in_mag = gun.mag_size
		gun.shoot_once()
		await create_timer(0.1).timeout
	var climb := rad_to_deg(player.head.rotation.x - pitch_before)
	_check(climb > 5.0, "an 8-round burst climbs the view (%.1f°)" % climb)
	await create_timer(1.2).timeout
	var left := rad_to_deg(player.head.rotation.x - pitch_before)
	_check(absf(left) < 0.2, "recoil settles back after the burst (%.2f° left)" % left)
	var spread_before := gun.current_spread()
	player.health.take_damage(25, player.global_position + Vector3(5, 0, 0))
	await process_frame
	_check(gun.current_spread() > spread_before + 0.5 and player.recoil.rotation.length() > 0.01, "getting shot flinches your aim")
	player.health.heal(player.health.max_health)
	await create_timer(1.5).timeout


func _section_ttk() -> void:
	# Time to kill ("lethal-leaning middle"): scavs die in 4 AK body shots or 3 headshots up close (0.39.22: full-auto
	# heads 1.6x); you die in ~7 scav hits.
	var ak_damage: int = ItemDB.item("ak")["damage"]
	var scav_probe := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	var raider_probe := (load(RAIDER_SCENE) as PackedScene).instantiate() as Scav
	var scav_hp: int = scav_probe.get_node("Health").max_health
	var raider_health := raider_probe.get_node("Health") as Health
	var hits_to_kill := func(hp: int, dmg: float) -> int: return ceili(hp / maxf(roundf(dmg), 1.0))
	_check(hits_to_kill.call(scav_hp, ak_damage) == 4 and hits_to_kill.call(scav_hp, ak_damage * gun.headshot_multiplier) == 3,
		"scav: 4 AK body shots or 3 headshots")
	# Damage drop-off (0.39.22, owner): every gun but the shotguns' own gets weaker with distance; full-auto heads 1.6x.
	var ak := ItemDB.item("ak")
	_check(ItemDB.falloff_mult(ak["falloff"], 20.0) == 1.0 and is_equal_approx(ItemDB.falloff_mult(ak["falloff"], 200.0), 0.65)
		and is_equal_approx(float(ak["head"]), 1.6), "Hound: full damage to 30 m, 65% from 80 m, heads 1.6x")
	for id: String in ["ak", "mutt", "reaper", "smg", "hornet", "pistol", "viper", "jolt", "talon", "sniper", "shotgun", "brawler"]:
		_check(ItemDB.item(id).get("falloff", []).size() == 3, "%s loses damage with distance" % id)
	var lancer := ItemDB.item("sniper")
	_check(lancer["damage"] * ItemDB.falloff_mult(lancer["falloff"], 600.0) * lancer["head"] >= 100.0
		and ceili(100.0 / (lancer["damage"] * ItemDB.falloff_mult(lancer["falloff"], 600.0))) == 2,
		"Lancer: one to the head or two to the body at any range")
	var talon := ItemDB.item("talon")
	_check(ceili(100.0 / (talon["damage"] * ItemDB.falloff_mult(talon["falloff"], 600.0))) == 2, "Talon: two to the body at any range")
	# Sniper heads (0.40.66, owner): damage through a new helmet, near and at the far end of the map.
	var head_hit := func(gun_id: String, helmet_id: String, metres: float) -> int:
		var g := ItemDB.item(gun_id)
		var keeps: float = 1.0 - (float(ItemDB.item(helmet_id)["reduction"]) if helmet_id != "" else 0.0)
		return roundi(roundi(g["damage"] * ItemDB.falloff_mult(g["falloff"], metres) * g["head"]) * keeps)
	_check(head_hit.call("sniper", "helmet_good", 10.0) == 60 and head_hit.call("talon", "helmet_good", 10.0) == 95,
		"through a Combat Helmet: Lancer head 60, Talon 95")
	for metres: float in [10.0, 600.0]:
		_check(head_hit.call("sniper", "", metres) >= 100 and head_hit.call("sniper", "helmet_basic", metres) < 100
			and head_hit.call("talon", "helmet_basic", metres) >= 100 and head_hit.call("talon", "helmet_good", metres) < 100
			and head_hit.call("arclight", "helmet_good", metres) >= 100 and head_hit.call("arclight", "helmet_assault", metres) < 100,
			"one-shot heads at %d m: Lancer no helmet, Talon Old Helmet, Arclight Combat Helmet" % int(metres))
	# The Mutt's headshots (0.41.13, owner): 3 to a bare head, 4 through an Old Helmet, 5 through a Combat Helmet (worn down as hit).
	for pair: Array in [["", 3], ["helmet_basic", 4], ["helmet_good", 5]]:
		var head_health := Health.new()
		head_health.max_health = 100
		head_health.current = 100
		var worn: ItemStack = ItemStack.new(pair[0]) if pair[0] != "" else null
		var shots := 0
		while not head_health.is_dead and shots < 20:
			head_health.head_multiplier = 1.0 - ItemDB.reduction(worn)
			head_health.take_damage(36, Vector3.ZERO, false, true)
			if worn != null:
				ItemDB.wear(worn, 36)
			shots += 1
		_check(shots == pair[1], "the Mutt: %d headshots with %s (got %d)" % [pair[1], pair[0] if pair[0] != "" else "no helmet", shots])
		head_health.free()
	_check(int(ItemDB.item("arclight")["damage"]) < 100, "no sniper kills a full-health player in one body shot")
	# SMGs (0.40.66, owner: their drop-off starts closer): faster than the Hound to 10 m, slower from 20 m.
	var kill_time := func(gun_id: String, metres: float) -> float:
		var g := ItemDB.item(gun_id)
		return (hits_to_kill.call(100, roundi(g["damage"] * ItemDB.falloff_mult(g["falloff"], metres))) - 1) * 60.0 / float(g["rpm"])
	_check(kill_time.call("smg", 10.0) < kill_time.call("ak", 10.0) and kill_time.call("smg", 20.0) > kill_time.call("ak", 20.0)
		and kill_time.call("hornet", 20.0) > kill_time.call("ak", 20.0), "the Wasp wins indoors, the Hound from 20 m")
	# The Mutt (0.40.78, owner): the cheap starter rifle. Loses to the Wasp in a room, beats it from about 30 m, never beats the Hound.
	_check(kill_time.call("mutt", 10.0) > kill_time.call("smg", 10.0) and kill_time.call("mutt", 30.0) < kill_time.call("smg", 30.0)
		and kill_time.call("mutt", 10.0) > kill_time.call("ak", 10.0) and kill_time.call("mutt", 30.0) > kill_time.call("ak", 30.0)
		and not ItemDB.item("mutt")["auto"] and roundi(ItemDB.item("mutt")["damage"] * ItemDB.item("mutt")["head"]) == 36,
		"the Mutt: one shot per click, 36 to the head, behind the Wasp indoors and ahead of it at 30 m")
	_check(raider_probe.armor == "armor_light" and raider_probe.helmet == "helmet_basic"
		and hits_to_kill.call(raider_health.max_health, ak_damage * (1.0 - ItemDB.item(raider_probe.armor)["reduction"])) == 5,
		"Raiders wear light armor and an old helmet: 5 AK body shots")
	_check(ItemDB.item("hornet")["damage"] == 22 and ItemDB.item("smg")["damage"] == 20, "the Hornet hits a little harder than the Wasp (22, 20)")
	var pistol_data := ItemDB.item("pistol")
	_check(hits_to_kill.call(scav_hp, pistol_data["damage"]) == 8 and hits_to_kill.call(scav_hp, pistol_data["damage"] * pistol_data["head"]) == 4,
		"pistol: 8 body shots or 4 headshots (0.39.22 nerf)")
	var viper_data := ItemDB.item("viper")
	_check(hits_to_kill.call(scav_hp, viper_data["damage"]) == 5 and hits_to_kill.call(scav_hp, viper_data["damage"] * viper_data["head"]) == 3,
		"Viper: 5 body shots or 3 headshots (0.39.22 nerf)")
	_check(4 * 60.0 / float(viper_data["rpm"]) < 7 * 0.2, "Viper: kills a little faster than a Stinger clicked 5 times a second (0.40.45)")
	# The Jolt (0.40.81, owner OK'd): the best pistol, still behind the Hound.
	_check(ItemDB.item("jolt")["damage"] == 34 and hits_to_kill.call(100, 34) == 3 and roundi(34 * float(ItemDB.item("jolt")["head"])) == 61
		and kill_time.call("jolt", 10.0) < kill_time.call("viper", 10.0) and kill_time.call("jolt", 10.0) > kill_time.call("ak", 10.0),
		"the Jolt: 3 body shots, 61 to the head, quicker than the Viper, slower than the Hound")
	var to_kill_player: int = hits_to_kill.call(player.health.max_health, scav_probe.shot_damage)
	_check(to_kill_player >= 6 and to_kill_player <= 7, "you die in %d scav hits" % to_kill_player)
	_check(hits_to_kill.call(player.health.max_health, scav_probe.shot_damage * (1.0 - ItemDB.item("armor_light")["reduction"])) > to_kill_player,
		"light armor makes you last longer")
	scav_probe.free()
	raider_probe.free()


func _section_scav_shoots() -> void:
	# A scav behind the player should spot them and shoot.
	enemy = _spawn(SCAV_SCENE, player.global_position + player.global_basis.z * 8.0) as Scav
	_face_player(enemy)
	var hp := player.health.current
	# Wait for the first hit (scavs are deadly now; waiting the full time could kill the player).
	for i in 40:
		await create_timer(0.1).timeout
		if player.health.current < hp:
			break
	_check(player.health.current < hp, "scav shoots the player (hp %d -> %d)" % [hp, player.health.current])


func _section_knife() -> void:
	# Knife (V): 45 from the front, one-hit kill from behind. Pause the shooting scav (if any) meanwhile.
	var shooter := enemy if is_instance_valid(enemy) else null
	if shooter != null:
		shooter.process_mode = Node.PROCESS_MODE_DISABLED
	var player_front := player.global_position - player.global_basis.z * 1.5
	var stab_target := _spawn(SCAV_SCENE, Vector3(player_front.x, player.global_position.y, player_front.z)) as Scav
	stab_target.set_physics_process(false)
	_face_player(stab_target)
	player.head.rotation.x = deg_to_rad(-10.0)
	await physics_frame
	_check(player.knife.swing() and player.knife.is_swinging(), "V swings the knife")
	await create_timer(0.1).timeout
	var knife_hands: Node3D = player.knife.get_child(0)
	_check(knife_hands.visible and knife_hands.get_node("small_R").visible and knife_hands.get_node("item_knife").visible,
		"the knife swings in your right hand (0.40.15 hands)")
	await create_timer(player.knife.swing_time + 0.1).timeout
	_check(stab_target.health.current == stab_target.health.max_health - player.knife.damage,
		"knife hit from the front: %d (hp %d)" % [player.knife.damage, stab_target.health.current])
	stab_target.queue_free()
	await create_timer(player.knife.swing_time).timeout
	# Backstabs with the AI running (the swing mustn't alert the victim before the blade lands),
	# on a scav and on an armored Raider.
	for scene in [SCAV_SCENE, RAIDER_SCENE]:
		# Stand still first: footsteps (e.g. sliding from a knockback) would alert the victim.
		player.velocity = Vector3.ZERO
		player.teleport_to(START_SPOT)
		player_front = player.global_position - player.global_basis.z * 1.4
		await create_timer(0.3).timeout
		var victim := _spawn(scene, Vector3(player_front.x, player.global_position.y, player_front.z)) as Scav
		_face_player(victim)
		victim.rotate_y(PI)
		# Hold still (no random wandering) so it stays facing away.
		victim._wander_time = 99.0
		victim._wander_dir = Vector3.ZERO
		await create_timer(0.2).timeout
		var was_idle := victim.state == Scav.State.IDLE
		var diag := "state %d, behind %s" % [victim.state, player.knife._is_behind(victim)]
		# A backstab is a set 100 (0.25.22, owner), through the victim's armor like any hit: it kills a bare scav, an
		# armored Raider is left standing.
		var want_hp := victim.health.current - maxi(roundi(player.knife.backstab_damage * victim.health.damage_multiplier), 1)
		player.knife.swing()
		await create_timer(player.knife.swing_time + 0.1).timeout
		var hp_left := victim.health.current if is_instance_valid(victim) else 0
		_check(was_idle and maxi(want_hp, 0) == maxi(hp_left, 0) and (want_hp > 0) != (not is_instance_valid(victim) or victim.health.is_dead),
			"a backstab does %d to an unaware %s (hp %d left, want %d; %s)" % [player.knife.backstab_damage, scene.get_file().get_basename(), hp_left, want_hp, diag])
		if want_hp <= 0:
			_check(Quests.raid_kills.any(func(k: Array) -> bool: return k[0] == scene.get_file().get_basename() and k[1] == "knife"), "the kill is noted for quests (%s with the knife)" % scene.get_file().get_basename())
		if is_instance_valid(victim):
			victim.queue_free()
	player.head.rotation.x = 0.0
	# A swing at a window smashes it (owner, 2026-12-25), but not one with a wall in the way.
	var eye: Camera3D = player.knife.camera
	var glass := BoxMap.new()
	glass.window_panes = PackedFloat32Array([0, 0, 0, 1, 1, 0])
	main.add_child(glass)
	glass.global_position = eye.global_position - eye.global_basis.z * 1.2
	glass.global_rotation.y = player.global_rotation.y
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	wall.add_child(wall_shape)
	main.add_child(wall)
	wall.global_position = eye.global_position - eye.global_basis.z * 0.7
	await physics_frame
	await physics_frame
	player.knife.swing()
	await create_timer(player.knife.swing_time + 0.1).timeout
	_check(glass.pane_whole(0), "the knife doesn't reach glass through a wall")
	wall.free()
	await physics_frame
	player.knife.swing()
	await create_timer(player.knife.swing_time + 0.1).timeout
	_check(not glass.pane_whole(0), "a swing at a window smashes it")
	glass.free()
	if shooter != null and is_instance_valid(shooter):
		shooter.process_mode = Node.PROCESS_MODE_INHERIT


func _section_scav_hit() -> void:
	# Shooting a scav flinches it: it holds fire for a moment and aims worse.
	enemy.health.take_damage(10, player.global_position)
	_check(enemy._flinch_left > 0.0 and enemy._fire_timer >= enemy.flinch_fire_delay - 0.001, "hit scav flinches (holds fire, aims worse)")
	# Only the first hit of a flinch holds its fire: a stream of hits can't keep it from ever shooting back (0.11.16).
	enemy._fire_timer = 0.0
	enemy.health.take_damage(1, player.global_position)
	_check(enemy._fire_timer == 0.0 and enemy._flinch_left > 0.0, "more hits while flinching don't keep holding its fire")

	# Killing the enemy removes it.
	enemy.health.take_damage(9999)
	await _frames(3)
	_check(not is_instance_valid(enemy), "dead enemy is removed")
	player.health.heal(player.health.max_health)


func _section_movement() -> void:
	# Movement: hold keys and measure. Face down the open road (+Z).
	player.teleport_to(START_SPOT)
	player.rotation.y = PI
	await create_timer(0.3).timeout
	Input.action_press("move_forward")
	await create_timer(1.0).timeout
	var walk := player.horizontal_speed()
	_check(absf(walk - player.walk_speed) < 0.3, "walk speed ~%.1f (got %.2f)" % [player.walk_speed, walk])
	# The view glides between physics steps (0.39.1): drawn at most one step behind the body, never further.
	await process_frame
	var lag := player.recoil.position.length()
	_check(lag > 0.0 and lag <= player.walk_speed / Engine.physics_ticks_per_second + 0.01,
		"view drawn between physics steps (%.3f m behind, at most one step)" % lag)
	player.teleport_to(player.global_position + Vector3(0, 0, 5))
	player._smooth_view()
	_check(player.recoil.position.length() < 0.001, "a teleport isn't smoothed (%.3f m)" % player.recoil.position.length())
	Input.action_press("sprint")
	await create_timer(1.0).timeout
	var sprint := player.horizontal_speed()
	_check(player.is_sprinting() and absf(sprint - player.sprint_speed) < 0.3, "sprint speed ~%.1f (got %.2f)" % [player.sprint_speed, sprint])
	_check(not gun.is_ready_to_fire(), "can't fire while sprinting")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await physics_frame
	await physics_frame
	_check(not gun.is_ready_to_fire(), "gun needs a moment to come up after sprinting")
	await create_timer(gun.raise_time + 0.15).timeout
	_check(gun.is_ready_to_fire(), "gun is ready %.2fs after sprinting" % gun.raise_time)
	await create_timer(0.8).timeout
	_check(player.horizontal_speed() < 0.1, "player comes to a stop")
	# Sprint only works forwards.
	Input.action_press("move_back")
	Input.action_press("sprint")
	await create_timer(0.8).timeout
	_check(not player.is_sprinting() and player.horizontal_speed() < player.walk_speed, "can't sprint backwards (%.2f)" % player.horizontal_speed())
	Input.action_release("move_back")
	Input.action_release("sprint")
	# Wading (0.11.20, owner): in water you're slower and can't sprint.
	player.set_meta(BoxMap.WADE_META, 1)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await create_timer(1.0).timeout
	_check(not player.is_sprinting() and absf(player.horizontal_speed() - player.walk_speed * player.wade_multiplier) < 0.3,
		"wading: no sprint, %.1f m/s (got %.2f)" % [player.walk_speed * player.wade_multiplier, player.horizontal_speed()])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	player.remove_meta(BoxMap.WADE_META)
	await create_timer(0.8).timeout
	await create_timer(0.8).timeout


func _section_stealth() -> void:
	# Crouch: slower, lower, nearly silent. Walking makes noise.
	var noises: Array[float] = []
	var on_noise := func(_pos: Vector3, radius: float) -> void: noises.append(radius)
	player.noise_made.connect(on_noise)
	player.rotation.y = PI
	Input.action_press("move_forward")
	await create_timer(1.5).timeout
	_check(not noises.is_empty() and noises.max() == player.walk_noise, "walking footsteps make noise (%d steps)" % noises.size())
	noises.clear()
	player.set_crouching(true)
	await create_timer(1.5).timeout
	var crouch_speed := player.horizontal_speed()
	_check(player.is_crouching and absf(crouch_speed - player.crouch_speed) < 0.3, "crouch speed ~%.1f (got %.2f)" % [player.crouch_speed, crouch_speed])
	_check(player.eye_height() < player.stand_eye_height - 0.4, "crouching lowers the camera (%.2f)" % player.eye_height())
	_check(noises.max() <= 2.0 if not noises.is_empty() else true, "crouch-walking is nearly silent (heard only right next to you)")
	# Prone is quieter still, and the order is what the AI's ears should say (0.30.4).
	noises.clear()
	player.set_prone(true)
	await create_timer(1.5).timeout
	_check(noises.is_empty() or noises.max() == player.prone_noise,
		"prone crawling is the quietest (%s)" % str(noises))
	_check(player.prone_noise < player.crouch_noise and player.crouch_noise < player.walk_noise
		and player.walk_noise < player.sprint_noise,
		"heard from: prone %.1f < crouch %.1f < walk %.1f < sprint %.1f m" % [
			player.prone_noise, player.crouch_noise, player.walk_noise, player.sprint_noise])
	player.set_prone(false)
	await create_timer(0.3).timeout
	# Sprinting stands you up, and drains stamina until you can't sprint.
	Input.action_press("sprint")
	await create_timer(0.5).timeout
	_check(not player.is_crouching and player.is_sprinting(), "sprinting stands you up")
	await create_timer(1.0).timeout
	_check(noises.max() == player.sprint_noise, "sprinting is loud")
	_check(player.stamina < player.max_stamina - 10.0, "sprinting drains stamina (%.0f)" % player.stamina)
	player.stamina = 1.0
	await create_timer(0.5).timeout
	_check(player.is_exhausted and not player.is_sprinting(), "out of stamina = no sprint")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await create_timer(player.stamina_regen_delay + 2.0).timeout
	_check(player.stamina > 20.0, "stamina regenerates (%.0f)" % player.stamina)
	player.noise_made.disconnect(on_noise)


func _section_through_walls() -> void:
	# 0.41.63 (owner: "make sure ... you don't get shot through walls", "I just saw a guy through the wall").
	var up := Vector3(0, 1000, 0)   # (Frontlines' blocks alone, far over the test map)
	var map := (load("res://scenes/maps/old_bloxov.tscn") as PackedScene).instantiate()
	var blocks := map.get_node("Level/Blocks") as BoxMap
	blocks.owner = null
	blocks.get_parent().remove_child(blocks)
	blocks.position += up
	main.add_child(blocks)
	await physics_frame
	await physics_frame
	var space := player.get_world_3d().direct_space_state
	var clear := func(from: Vector3, to: Vector3, mask: int) -> bool:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(from + up, to + up, mask)).is_empty()
	_check(not clear.call(Vector3(4, 2.2, -115), Vector3(4, 2.2, -121), 1), "the churchyard's stone wall stops shots")
	var lancet := [Vector3(-16.5, 4.9, -143), Vector3(-13.8, 4.9, -143)]
	_check(not clear.call(lancet[0], lancet[1], BoxMap.BUSH_LAYER) and clear.call(lancet[0], lancet[1], 1),
		"the AI can't see through the church's stained glass (shots still go through it)")
	blocks.free()
	map.free()
	# Every enemy bumps into doors (Raiders and AI PMCs used to walk through them), and a knife doesn't reach through one.
	var no_doors: Array[String] = []
	for file in DirAccess.get_files_at("res://scenes"):
		var path := "res://scenes/" + file.trim_suffix(".remap")
		if not path.ends_with(".tscn") or not FileAccess.get_file_as_string("res://scenes/" + file).contains("collision_mask"):
			continue
		var enemy := (load(path) as PackedScene).instantiate()
		if enemy is Scav and (enemy as Scav).collision_mask & Door.LAYER == 0:
			no_doors.append(file)
		enemy.free()
	_check(no_doors.is_empty(), "every enemy bumps into doors, not through them (%s)" % [no_doors])
	# A wall right in front of an enemy: its gun comes in to its chest instead of out the other side.
	player.teleport_to(Vector3(0, 0.1, -10))
	var raider := _spawn(RAIDER_SCENE, Vector3(0, 0.1, -16)) as Scav
	raider.set_physics_process(false)
	var reach := func() -> float: return -raider.to_local(raider.muzzle.global_position).z
	for i in 60:
		await physics_frame
	var held_out: float = reach.call()
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	(wall_shape.shape as BoxShape3D).size = Vector3(3, 3, 0.2)
	wall.add_child(wall_shape)
	main.add_child(wall)
	wall.global_position = raider.to_global(Vector3(0, 1.4, -0.52))
	for i in 60:
		await physics_frame
	_check(held_out > 0.6 and reach.call() < 0.45,
		"up against a wall an enemy pulls its gun in (%.2f m ahead, was %.2f)" % [reach.call(), held_out])
	wall.free()
	# Bent over a container, its head hitbox is where its head is.
	raider.state = Scav.State.IDLE
	raider._looting_left = 9.0
	for i in 40:
		await physics_frame
	var head: Vector3 = (raider.body_pose._joints["Neck"] as Node3D).global_transform * BodyPose.HEAD_MID
	var off := head.distance_to((raider.get_node("HeadShape") as Node3D).global_position)
	_check(off < 0.12, "a looting enemy's head hitbox leans in with its head (%.2f m off)" % off)
	raider._looting_left = 0.0
	for i in 40:
		await physics_frame
	_check(absf((raider.get_node("HeadShape") as Node3D).position.z) < 0.001, "...and goes back as it straightens up")
	raider.queue_free()
	await physics_frame


## The hitbox sweep of Riptide and the park (2026-12-23): the holes and see-through spots it found stay shut.
func _section_map_holes() -> void:
	var up := Vector3(0, 1000, 0)          # (each map's blocks alone, far over the test map)
	for which: String in ["riptide", "park"]:
		var map := (load("res://scenes/maps/%s.tscn" % which) as PackedScene).instantiate()
		var blocks := map.get_node("Level/Blocks") as BoxMap
		blocks.owner = null
		blocks.get_parent().remove_child(blocks)
		blocks.position += up
		main.add_child(blocks)
		await physics_frame
		await physics_frame
		var space := player.get_world_3d().direct_space_state
		var ray := func(from: Vector3, to: Vector3, mask: int) -> Dictionary:
			return space.intersect_ray(PhysicsRayQueryParameters3D.create(from + up, to + up, mask))
		var held := 0
		for y: float in [7.0, 20.0, 50.0]:
			for out: Vector3 in [Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)]:
				var from := Vector3(-150, y, 0) if out.x != 0.0 else Vector3(-100, y, 178.0 * out.z)
				held += 1 if not ray.call(from, from + out * 60.0, BoxMap.BARS_LAYER).is_empty() else 0
		_check(held == 9, "%s: nobody gets over its edge from up high (%d of 9 lines stopped)" % [which, held])
		if which == "park":
			_check(ray.call(Vector3(-150, 60, 0), Vector3(-250, 60, 0), 1).is_empty(), "...and a shot flies on out of the park")
			var solid := 0
			for x: float in [-19.0, -16.0, -13.0]:
				for z: float in [-33.0, -32.0, -31.2]:
					var hit: Dictionary = ray.call(Vector3(x, -3.0, z), Vector3(x, -9.0, z), 1)
					solid += 1 if not hit.is_empty() and absf(hit.position.y - 996.0) < 0.05 else 0
			_check(solid == 9, "the staff tunnel's stairs have a floor right under the top landing (%d of 9)" % solid)
		blocks.free()
		map.free()
	# A room of our own: floor, a wall 0.3 m thick, a roof, and a crate 0.7 m from a wall.
	var room := BoxMap.new()
	room.colors = PackedColorArray([Color.GRAY])
	room.boxes = PackedFloat32Array([
		0, 999.5, 0, 20, 1, 20, 0, 0, 0, 1, 0, 1001.5, -5, 20, 3, 0.3, 0, 0, 0, 1, 0, 1003.1, 0, 20, 0.2, 20, 0, 0, 0, 1,
		-5, 1000.4, 3, 1, 0.8, 1, 0, 0, 0, 1, -5, 1001.5, 4.35, 20, 3, 0.3, 0, 0, 0, 1])
	main.add_child(room)
	await physics_frame
	await physics_frame
	var out := BoxMap.free_spot(player, Vector3(-5, 1000.1, 3.85), 0.4, 1.8)
	_check(out.y < 1001.0 and out.z < 4.0, "wedged beside a crate you're put by it or on it, not on the roof (%s)" % out)
	var eyes := Vector3(0, 1001.6, -4.45)
	var hand := Grenade.hand_point(player, eyes, eyes + Vector3(0, 0, -0.5))
	_check(hand.z > -4.85 and Grenade.hand_point(player, eyes, eyes + Vector3(0, 0, 0.5)).z > -4.0,
		"a grenade thrown with your nose to a wall starts on your side of it (z %.2f)" % hand.z)
	player.teleport_to(Vector3(0, 1000.02, -4.42))
	player.rotation.y = PI * 0.5
	await physics_frame
	player.set_prone(true)
	await create_timer(0.5).timeout
	for i in 15:
		player.look_by(0.0, -PI / 30.0)
		await physics_frame
	await create_timer(0.6).timeout
	_check(player.is_prone and player.camera.global_position.z > -4.85,
		"lying down and turning to a wall, your eyes stay on your side of it (z %.2f)" % player.camera.global_position.z)
	player.set_prone(false)
	player.set_crouching(false)
	await create_timer(0.6).timeout
	room.free()
	player.teleport_to(START_SPOT)
	await physics_frame


## Stuck inside something (0.19.4, owner: a friend vaulted into a dirt bank and couldn't get out): map collision is
## solid from both sides, so the player checks twice a second and is put on the nearest free spot.
func _section_stuck() -> void:
	var spot := START_SPOT + Vector3(6, 0, 6)
	var floor_hit := player.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 20.0, spot + Vector3.DOWN * 20.0, 1, [player.get_rid()]))
	var inside := Vector3(spot.x, floor_hit.position.y + 0.05, spot.z)
	var lump := BoxMap.new()
	lump.colors = PackedColorArray([Color.GRAY])
	lump.boxes = PackedFloat32Array([spot.x, inside.y + 1.0, spot.z, 4, 2, 4, 0, 0, 0, 1])
	main.add_child(lump)
	await physics_frame
	await physics_frame
	_check(BoxMap.inside_solid(player, inside + Vector3.UP * 0.3) and not BoxMap.inside_solid(player, inside + Vector3(5, 0.3, 0)),
		"a spot inside a lump counts as inside it, one beside it doesn't")
	player.teleport_to(inside)
	await create_timer(1.6).timeout
	var at := player.global_position
	_check(not BoxMap.inside_solid(player, at + Vector3.UP * 0.3) and at.distance_to(inside) < 4.0 and at.y > inside.y + 1.9,
		"a player stuck inside it is put on a free spot nearby (on top: %s)" % at)
	lump.queue_free()
	# A gap narrower than the player (0.30.4, owner: vaulted onto the trapper's woodpile and landed between it and the
	# cabin): held up by two faces it can't fall or walk out of. The same check puts it on a free spot, and the speed
	# Jolt gives a body it has been squeezing isn't counted as a fall (the old fall maths turned it into instant death).
	var gap := START_SPOT + Vector3(12, 0, 6)
	var gap_hit := player.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(gap + Vector3.UP * 20.0, gap + Vector3.DOWN * 20.0, 1, [player.get_rid()]))
	var gy: float = gap_hit.position.y
	var walls: Array[StaticBody3D] = []
	for side: float in [-1.0, 1.0]:   # the two faces, 0.75 m apart
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(1.0, 3.0, 4.0)
		wall.add_child(shape)
		main.add_child(wall)
		wall.global_position = Vector3(gap.x + side * (0.375 + 0.5), gy + 1.5, gap.z)
		walls.append(wall)
	for side: float in [-1.0, 1.0]:   # and the ends, so it can't just walk out
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(0.75, 3.0, 1.0)
		wall.add_child(shape)
		main.add_child(wall)
		wall.global_position = Vector3(gap.x, gy + 1.5, gap.z + side * (2.0 + 0.5))
		walls.append(wall)
	await physics_frame
	await physics_frame
	player.health.heal(player.health.max_health)
	player.teleport_to(Vector3(gap.x, gy + 0.05, gap.z))
	Input.action_press("move_forward")
	# (2.6 s: the player looks every 0.5 s and moves you on the second look in a row, and where that 0.5 s clock
	# stands when this starts depends on the tests before; 1.6 s was sometimes one look short and failed 0.30.8 on CI)
	await create_timer(2.6).timeout
	Input.action_release("move_forward")
	_check(player.health.current == player.health.max_health,
		"a player wedged in a gap narrower than them isn't hurt (%d hp)" % player.health.current)
	_check(not BoxMap.wedged(player, player.global_position, 0.4, 1.8),
		"...and is put on a free spot (%s)" % player.global_position)
	for wall in walls:
		wall.queue_free()
	await physics_frame


func _section_jump() -> void:
	# Let the player settle on the ground first (the reset drops them in from just above it).
	await create_timer(0.5).timeout
	var ground_y := player.global_position.y
	var peak := ground_y
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	for i in 60:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	var jump_height := peak - ground_y
	# (0.40.31, owner: no jumping onto cars, whose bonnets are 0.86 m: about 0.8 m now, was 1 m)
	_check(jump_height > 0.7 and jump_height < 0.86, "jump height %.2fm (0.40.31: about 0.8 m)" % jump_height)


## Vaulting (0.13.0): Space while walking into waist-high cover goes over it, chest-high climbs onto it,
## head-high is a plain jump.
func _section_vault() -> void:
	var spot := Vector3(40, 0, -40)
	var cases := [
		# [height, thickness, what should happen]
		[0.9, 0.3, "over"],
		[1.1, 0.15, "over"],   # a fence (0.14.14: its top used to be missed)
		[1.5, 2.0, "onto"],
		[2.4, 0.3, "none"],
	]
	for case: Array in cases:
		var box := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var size := Vector3(3.0, case[0], case[1])
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = size
		box.add_child(shape)
		main.add_child(box)
		box.global_position = spot + Vector3(0, size.y * 0.5, 1.0 + size.z * 0.5)
		player.teleport_to(spot + Vector3(0, 0.1, 0))
		player.rotation.y = PI  # facing +z, at the box
		await create_timer(0.3).timeout
		var start := player.global_position
		var stamina := player.stamina
		Input.action_press("move_forward")
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		Input.action_release("jump")
		var vaulted := player.is_vaulting()
		_check(not player.hands_free() or not vaulted, "no shooting mid-vault (%.1fm)" % case[0])
		await create_timer(1.0).timeout
		Input.action_release("move_forward")
		var pos := player.global_position
		var far_side := box.global_position.z + size.z * 0.5
		match case[2]:
			"over":
				_check(vaulted and pos.z > far_side and pos.y < 0.3,
					"vaulted over %.1fm cover (z %.2f past %.2f, y %.2f)" % [case[0], pos.z, far_side, pos.y])
				_check(player.stamina < stamina, "vaulting costs stamina")
			"onto":
				_check(vaulted and pos.y > case[0] - 0.1, "climbed onto %.1fm ledge (y %.2f)" % [case[0], pos.y])
			"none":
				_check(not vaulted and pos.z < box.global_position.z, "no vault over %.1fm wall (z %.2f)" % [case[0], pos.z])
		_check(not player.is_vaulting() and player.hands_free(), "vault finished (%.1fm)" % case[0])
		box.queue_free()
		await physics_frame
		_check(start.distance_to(spot) < 0.5, "vault test spot is flat ground (%s)" % start)
	# A stair ramp ahead (34 degrees, 3 m up over 4.4 m, a thin plank like the map's) is walked up, not vaulted
	# (0.14.19: AI halfway up "vaulted" over the rising ramp and dropped through it to the floor below).
	var ramp := StaticBody3D.new()
	var plank := CollisionShape3D.new()
	var plank_mesh := BoxMesh.new()
	plank_mesh.size = Vector3(2.2, 0.2, 5.3)
	plank.shape = plank_mesh.create_trimesh_shape()   # (the map's collision is triangles, hit from both sides)
	(plank.shape as ConcavePolygonShape3D).backface_collision = true
	ramp.add_child(plank)
	main.add_child(ramp)
	ramp.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-34.3)), spot + Vector3(0, 1.4, 3.0))
	var landing := CollisionShape3D.new()   # the floor upstairs, past the top end
	landing.shape = BoxShape3D.new()
	(landing.shape as BoxShape3D).size = Vector3(2.2, 0.2, 3.0)
	landing.transform = ramp.global_transform.affine_inverse() * Transform3D(Basis(), spot + Vector3(0, 2.8, 6.7))
	ramp.add_child(landing)
	await physics_frame
	var on_ramp := []
	for along: float in [1.0, 1.5, 2.0, 2.5, 3.0, 3.5]:
		var at := spot + Vector3(0, 0, along)
		var hit := (main as Node3D).get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.5, at + Vector3.DOWN, 1, [player.get_rid()]))
		player.teleport_to(hit.position + Vector3.UP * 0.02)
		await physics_frame
		var move := Vault.plan(player, Vector3(0, 0, 1), 0.4, 2.05, 1.2, 0.5, Vault.VAULT_HEIGHT)
		if not move.is_empty():
			on_ramp.append("%.1f m in: %s" % [along, move["path"]])
	_check(on_ramp.is_empty(), "no vault up a stair ramp (%s)" % [on_ramp])
	ramp.queue_free()
	await physics_frame


## A box with the map's kind of collision (triangles, solid from both sides) at `pos` (its middle), turned `yaw`.
func _trimesh_box(size: Vector3, pos: Vector3, yaw := 0.0, pitch := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	shape.shape = mesh.create_trimesh_shape()
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(shape)
	main.add_child(body)
	body.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)), pos)
	return body


## Walks forward (W) for `secs`; true Space presses at `jump_at` (s) and holds it `hold` s. Returns the highest feet.
func _walk_for(secs: float, jump_at := -1.0, hold := 0.05) -> float:
	var top := player.global_position.y
	Input.action_press("move_forward")
	var t := 0.0
	while t < secs:
		if jump_at >= 0.0 and t >= jump_at and t < jump_at + 1.0 / 60.0 + 0.001:
			Input.action_press("jump")
		if jump_at >= 0.0 and t >= jump_at + hold:
			Input.action_release("jump")
		await physics_frame
		t += 1.0 / 60.0
		top = maxf(top, player.global_position.y)
	Input.action_release("move_forward")
	Input.action_release("jump")
	return top


## Walking over things (0.40.31, owner: rubble "if you hold W ... you should be able to walk over it", and stuck on the
## station's last stair): knee-high rubble is walked over, a stair ramp ending under a platform's lip is walked up,
## Space at a ledge mid-jump climbs it, and cars are climbed onto with Space but never jumped onto.
## A node that calls its "see" meta every frame (to look at things after everyone else's _process).
func _probe_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc _process(_delta: float) -> void:\n\t(get_meta(\"see\") as Callable).call()\n"
	script.reload()
	return script


func _section_step_over() -> void:
	var spot := Vector3(40, 0, -40)
	for case: Array in [[0.3, 30.0], [0.5, 30.0], [0.55, 0.0], [0.5, 75.0]]:
		var chunk := _trimesh_box(Vector3(1.0, case[0], 0.9), spot + Vector3(0, case[0] * 0.5, 1.6), case[1])
		player.teleport_to(spot + Vector3(0, 0.1, 0))
		player.rotation.y = PI   # facing +z
		await create_timer(0.3).timeout
		var top := await _walk_for(1.6)
		_check(player.global_position.z > spot.z + 2.6 and top > case[0] - 0.05 and not player.is_vaulting(),
			"walked over %.2f m rubble turned %d degrees, no jump (z %.2f, top %.2f)" % [case[0], case[1], player.global_position.z, top])
		chunk.queue_free()
		await physics_frame
	# Up and down a kerb and a stair-high step (0.40.82): the camera never jumps, and walking off isn't a "landing".
	for drop: float in [0.2, 0.4]:
		var slab := _trimesh_box(Vector3(3.0, drop, 1.6), spot + Vector3(0, drop * 0.5, 2.2))
		player.teleport_to(spot + Vector3(0, 0.1, 0))
		player.rotation.y = PI
		await create_timer(0.3).timeout
		# (read after the player's own _process, when the view for the frame is set)
		var seen: Array[float] = []
		var dips: Array[float] = [0.0]
		var probe := Node.new()
		probe.process_priority = 1000
		probe.set_script(_probe_script())
		probe.set_meta("see", func() -> void:
			seen.append(player.camera.global_position.y)
			dips[0] = maxf(dips[0], player._landing_dip))
		main.add_child(probe)
		var top := 0.0
		Input.action_press("move_forward")
		for i in 90:
			await physics_frame
			top = maxf(top, player.global_position.y)
		Input.action_release("move_forward")
		probe.queue_free()
		var worst := 0.0
		for i in range(1, seen.size()):
			worst = maxf(worst, absf(seen[i] - seen[i - 1]))
		_check(player.global_position.z > spot.z + 3.4 and top > drop - 0.05 and player.global_position.y < 0.1,
			"walked up and down off a %.1f m slab (z %.2f, top %.2f)" % [drop, player.global_position.z, top])
		_check(seen.size() > 60 and worst < 0.1 and dips[0] < 0.01,
			"no camera jump or landing dip on it (biggest step %.2f m, dip %.2f)" % [worst, dips[0]])
		slab.queue_free()
		await physics_frame
	# Too high to walk over (0.7 m): stops you, unless you vault it.
	var low_wall := _trimesh_box(Vector3(3.0, 0.75, 0.4), spot + Vector3(0, 0.375, 1.6))
	player.teleport_to(spot + Vector3(0, 0.1, 0))
	player.rotation.y = PI
	await create_timer(0.3).timeout
	await _walk_for(1.2)
	_check(player.global_position.z < spot.z + 1.4, "a 0.75 m wall isn't walked over (z %.2f)" % player.global_position.z)
	low_wall.queue_free()
	# The station's steps: a 33-degree ramp whose top end is 0.26 m under the platform's edge.
	var t := atan2(0.8, 1.25)
	var ramp := _trimesh_box(Vector3(2.2, 0.16, Vector2(1.25, 0.8).length()),
		spot + Vector3(0, 0.4 - 0.08 * cos(t) + 0.06, 1.5 + 0.625 + 0.08 * sin(t)), 0.0, -rad_to_deg(t))
	var platform := _trimesh_box(Vector3(4.0, 0.86, 3.0), spot + Vector3(0, 0.43, 1.5 + 1.25 + 1.5 - 0.4))
	await physics_frame
	player.teleport_to(spot + Vector3(0, 0.1, 0))
	player.rotation.y = PI
	await create_timer(0.3).timeout
	await _walk_for(1.5)
	_check(player.global_position.y > 0.75 and player.global_position.z > spot.z + 2.9,
		"walked up steps that end under a platform's lip (y %.2f, z %.2f)" % [player.global_position.y, player.global_position.z])
	ramp.queue_free()
	platform.queue_free()
	await physics_frame
	# A ledge 1.45 m up (over a jump, 0.8 m): jump at it holding Space and you climb on; a tap too late (falling past
	# the top) still catches it on the way down.
	var ledge := _trimesh_box(Vector3(4.0, 1.45, 3.0), spot + Vector3(0, 0.725, 3.2))
	player.teleport_to(spot + Vector3(0, 0.1, 0))
	player.rotation.y = PI
	await create_timer(0.3).timeout
	await _walk_for(1.6, 0.05, 1.0)
	_check(player.global_position.y > 1.4, "Space held through a jump climbs a 1.45 m ledge (y %.2f)" % player.global_position.y)
	ledge.queue_free()
	await physics_frame
	# A car's bonnet, 0.86 m high and 1.8 m across (owner: climbed onto with Space, "on top instead of over"); a
	# plain jump at its roof (1.44 m from the side) doesn't land you on it.
	var body := _trimesh_box(Vector3(4.2, 0.86, 1.8), spot + Vector3(0, 0.43, 2.2))
	await physics_frame
	player.teleport_to(spot + Vector3(0, 0.1, 0))
	player.rotation.y = PI
	await create_timer(0.3).timeout
	await _walk_for(0.5, 0.3, 0.05)
	await create_timer(0.8).timeout
	_check(player.global_position.y > 0.8,
		"Space at a car's bonnet climbs onto it (y %.2f)" % player.global_position.y)
	player.teleport_to(spot + Vector3(0, 0.1, 0))
	player.rotation.y = PI
	await create_timer(0.3).timeout
	# (a jump from further back, so it isn't a vault)
	body.queue_free()
	body = _trimesh_box(Vector3(4.2, 1.44, 1.6), spot + Vector3(0, 0.72, 3.6))
	await physics_frame
	Input.action_press("move_forward")
	await create_timer(0.35).timeout
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	await create_timer(1.0).timeout
	Input.action_release("move_forward")
	_check(player.global_position.y < 0.3,
		"a jump doesn't land you on a car roof (y %.2f)" % player.global_position.y)
	body.queue_free()
	await physics_frame


## Fall damage (0.13.3): a jump is free, a drop past 3.5 m hurts, armor or not.
## Windows (0.13.10): a wall with a window (sill 1 m, gap to 2.2 m, as on the map): vault in through it, and back out.
func _section_window_vault() -> void:
	var spot := Vector3(-30, 0, 30)
	var wall := StaticBody3D.new()
	for part: Array in [[Vector3(-2.2, 1.5, 0), Vector3(3.0, 3.0, 0.3)], [Vector3(2.2, 1.5, 0), Vector3(3.0, 3.0, 0.3)],
			[Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 0.3)], [Vector3(0, 2.6, 0), Vector3(1.4, 0.8, 0.3)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = part[1]
		shape.position = part[0]
		wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = spot
	for way: float in [1.0, -1.0]:
		player.teleport_to(spot + Vector3(0.15, 0.1, 1.2 * way))   # a little off centre
		player.rotation.y = 0.0 if way > 0.0 else PI   # facing the window
		await create_timer(0.3).timeout
		Input.action_press("move_forward")
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		Input.action_release("jump")
		var vaulted := player.is_vaulting()
		var lowest_head_room := INF
		for i in 50:
			await physics_frame
			if player.is_vaulting():
				lowest_head_room = minf(lowest_head_room, 2.2 - player.eye_position().y)
		Input.action_release("move_forward")
		var z := player.global_position.z - spot.z
		_check(vaulted and z * way < -0.3 and lowest_head_room > 0.0,
			"vaulted through a window (%s; ended %.2f m past, camera under the top: %s)" % [
			"in" if way > 0.0 else "out", -z * way, lowest_head_room > 0.0])
	# A crate under the window (0.14.22, owner): still vault through, from the crate's side (long way or side
	# on) or onto it from the other side.
	for case: Array in [[1.0, Vector3(1.1, 0.5, 0.6), 1.2], [1.0, Vector3(0.6, 0.5, 1.1), 1.7], [-1.0, Vector3(1.1, 0.5, 0.6), 1.2]]:
		var crate := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		(box.shape as BoxShape3D).size = case[1]
		box.position = Vector3(0, 0.25, 0.15 + case[1].z * 0.5)
		crate.add_child(box)
		main.add_child(crate)
		crate.global_position = spot
		var way: float = case[0]
		player.teleport_to(spot + Vector3(0.15, 0.1, case[2] * way))
		player.rotation.y = 0.0 if way > 0.0 else PI
		await create_timer(0.3).timeout
		Input.action_press("move_forward")
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		Input.action_release("jump")
		var vaulted := player.is_vaulting()
		for i in 60:
			await physics_frame
		Input.action_release("move_forward")
		var z := player.global_position.z - spot.z
		_check(vaulted and z * way < -0.3, "vaulted through a window with a crate %s it (%s; ended %.2f m past)" % [
			"in front of" if way > 0.0 else "behind", "side on" if case[1].z > 1.0 else "long way", -z * way])
		crate.queue_free()
		await physics_frame
	wall.queue_free()
	await physics_frame


func _section_fall() -> void:
	var spot := Vector3(30, 0.1, -30)
	var hurt := []
	for height: float in [3.0, 6.0, 9.0]:
		player.health.heal(player.health.max_health)
		player.teleport_to(spot + Vector3(0, height, 0))
		var before := player.health.current
		for i in 120:
			await physics_frame
			if player.is_on_floor():
				break
		await physics_frame
		hurt.append(before - player.health.current)
	_check(hurt[0] == 0 and hurt[1] > 15 and hurt[1] < 40 and hurt[2] > hurt[1] + 20,
		"fall damage from 3 / 6 / 9 m: %s" % str(hurt))
	player.health.heal(player.health.max_health)


## Ladders (0.13.5): W up onto a 4 m platform, then back off the edge, caught by the ladder, S down: no fall damage.
## 0.32.1: no grabbing by accident, interact grabs (also at the top), sprint slides, hands on the rungs.
func _section_ladder() -> void:
	var spot := Vector3(30, 0, 30)
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(3, 4, 3)
	block.add_child(shape)
	main.add_child(block)
	block.global_position = spot + Vector3(0, 2, -1.5)   # its +Z face at z = spot.z
	var ladder := (load("res://scenes/ladder.tscn") as PackedScene).instantiate() as Ladder
	ladder.height = 4.0
	main.add_child(ladder)
	ladder.global_position = spot
	# (0.41.14) One mesh to draw, not one for every rung, and shared by ladders of a size.
	_check(ladder._look().get_surface_count() == 1 and ladder._look() == ladder._look()
		and is_equal_approx(ladder._look().get_aabb().size.y, ladder.height + 0.6), "a ladder is drawn as one piece")
	player.teleport_to(spot + Vector3(0, 0.1, 1.2))
	player.rotation.y = 0.0   # facing -Z, at the ladder
	await create_timer(0.3).timeout
	Input.action_press("move_forward")
	var climbed := false
	var climb_hands := player.camera.find_children("*", "ClimbHands", true, false)[0] as ClimbHands
	var hand_back := false
	var lay_down := false
	var hand_top := 0
	for i in 60 * 4:
		await physics_frame
		climbed = climbed or player.is_climbing()
		if player.is_climbing():
			player.set_prone(true)
			lay_down = lay_down or player.is_prone
			player.set_prone(false)
			# (0.35.13) going up, neither hand ever goes back down a rung
			for side: String in ["R", "L"]:
				if climb_hands._rung[side] < hand_top - 2:
					hand_back = true
				hand_top = maxi(hand_top, climb_hands._rung[side])
		if climbed and not player.is_climbing():
			break
	Input.action_release("move_forward")
	await create_timer(0.3).timeout
	_check(climbed and not lay_down, "Z on a ladder doesn't lie you down")
	_check(climbed and not hand_back, "climbing up, the hands only ever reach up (top rung %d)" % hand_top)
	var top := player.global_position
	_check(climbed and top.y > 3.9 and top.y < 4.2 and top.z < spot.z and not player.is_climbing(),
		"W climbs the ladder onto the platform (at %s)" % str(top.snapped(Vector3.ONE * 0.1)))
	_check(player.hands_free() or player.is_climbing(), "hands free again off the ladder")
	# Back off the edge over the ladder: it catches you; hold S to climb down.
	var hp := player.health.current
	player.rotation.y = 0.0
	Input.action_press("move_back")
	for i in 60 * 5:
		await physics_frame
	Input.action_release("move_back")
	await create_timer(0.5).timeout
	_check(player.global_position.y < 0.3 and player.health.current == hp,
		"backing off the top, the ladder catches you and S climbs down (y %.2f, hp %d -> %d)" % [
		player.global_position.y, hp, player.health.current])
	# W climbs the way you look (0.20.13): up looking ahead, down looking down.
	player.teleport_to(spot + Vector3(0, 0.1, 1.2))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await create_timer(0.3).timeout
	Input.action_press("move_forward")
	for i in 60:
		await physics_frame
	var mid := player.global_position.y
	player.head.rotation.x = deg_to_rad(-50.0)
	for i in 30:
		await physics_frame
	var lower := player.global_position.y
	_check(mid > 1.0 and lower < mid - 0.3 and player.health.current == hp,
		"on a ladder, W goes up looking ahead and down looking down (y %.2f -> %.2f)" % [mid, lower])
	for i in 60 * 2:
		await physics_frame
		if not player.is_climbing():
			break
	Input.action_release("move_forward")
	await physics_frame
	_check(not player.is_climbing() and player.global_position.y < 0.3, "W looking down climbs off at the bottom")
	# 0.35.9: S always climbs down, even looking down (it used to climb up then).
	player.teleport_to(spot + Vector3(0, 0.1, 1.2))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await create_timer(0.3).timeout
	Input.action_press("move_forward")
	for i in 60:
		await physics_frame
	Input.action_release("move_forward")
	var s_mid := player.global_position.y
	player.head.rotation.x = deg_to_rad(-50.0)
	Input.action_press("move_back")
	for i in 30:
		await physics_frame
	Input.action_release("move_back")
	_check(s_mid > 1.0 and player.global_position.y < s_mid - 0.3,
		"on a ladder, S goes down even looking down (y %.2f -> %.2f)" % [s_mid, player.global_position.y])
	for i in 60 * 2:
		await physics_frame
		if not player.is_climbing():
			break
	player.head.rotation.x = deg_to_rad(-50.0)   # (the next check starts looking down)
	# From the platform: turn round, look down and walk over the edge onto the ladder, then down it.
	player.teleport_to(spot + Vector3(0, 4.1, -0.6))
	player.rotation.y = PI   # facing +Z, out over the ladder
	await create_timer(0.3).timeout
	Input.action_press("move_forward")
	var grabbed := false
	for i in 60 * 4:
		await physics_frame
		grabbed = grabbed or player.is_climbing()
		if grabbed and not player.is_climbing():
			break
	Input.action_release("move_forward")
	await create_timer(0.2).timeout
	_check(grabbed and player.global_position.y < 0.3 and player.health.current == hp,
		"looking down, W walks off the top onto the ladder and down it (y %.2f, hp %d -> %d)" % [
		player.global_position.y, hp, player.health.current])
	player.head.rotation.x = 0.0
	# 0.32.1 (owner: "ladder mechanics are ass"): walking past at an angle or falling past doesn't grab you.
	player.teleport_to(spot + Vector3(-1.5, 0.1, 0.5))
	player.rotation.y = -PI / 2.0   # facing +X, along the wall, through the ladder's reach
	await create_timer(0.2).timeout
	Input.action_press("move_forward")
	var grabbed_by := false
	for i in 60:
		await physics_frame
		grabbed_by = grabbed_by or player.is_climbing()
	Input.action_release("move_forward")
	player.teleport_to(spot + Vector3(0, 3.0, 0.45))
	player.rotation.y = 0.0
	for i in 60:
		await physics_frame
		grabbed_by = grabbed_by or player.is_climbing()
	_check(not grabbed_by, "walking past a ladder along the wall, or falling past it, doesn't grab you")
	# Interact grabs it, and the hands come up onto the rungs.
	player.teleport_to(spot + Vector3(0.2, 0.1, 1.0))
	player.rotation.y = 0.4
	await create_timer(0.3).timeout
	Input.action_press("interact")
	await physics_frame
	await physics_frame
	Input.action_release("interact")
	var on_it := player.is_climbing()
	# (0.40.56, owner) no reloading or healing on a ladder.
	gun.is_reloading = true
	gun._reload_left = 5.0
	player.heal_time_left = 5.0
	player._heal_item = "bandage"
	player._heal_grid = null
	var meds := inv.count_of("bandage")
	await process_frame
	await process_frame
	_check(on_it and not gun.is_reloading and not player.is_healing() and inv.count_of("bandage") == meds + 1,
		"grabbing a ladder stops a reload and a heal, and you keep the bandage")
	inv.take("bandage", 1)
	Input.action_press("move_forward")
	for i in 30:
		await physics_frame
	var hands := player.camera.find_children("*", "ClimbHands", false, false)
	var hands_up := not hands.is_empty() and (hands[0] as Node3D).visible
	_check(on_it and player.global_position.y > 0.5 and hands_up and not player.hands_free(),
		"interact grabs a ladder, hands on the rungs, gun away (y %.2f, hands %s)" % [player.global_position.y, hands_up])
	# Sprint slides down, much quicker than climbing.
	for i in 60 * 2:
		await physics_frame
		if player.global_position.y > 2.5:
			break
	Input.action_release("move_forward")
	var from_y := player.global_position.y
	Input.action_press("move_back")
	Input.action_press("sprint")
	for i in 30:
		await physics_frame
	var slid := from_y - player.global_position.y
	Input.action_release("sprint")
	Input.action_release("move_back")
	_check(slid > player.climb_down_speed * 0.5 * 1.2 and slid < 2.0 and player.health.current == hp,
		"sprint slides down a ladder (%.2f m in half a second)" % slid)
	# Space with A/D lets go off to the side.
	player.teleport_to(spot + Vector3(0, 0.1, 1.0))
	player.rotation.y = 0.0
	await create_timer(0.2).timeout
	Input.action_press("move_forward")
	for i in 40:
		await physics_frame
	Input.action_release("move_forward")
	Input.action_press("move_right")
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	for i in 20:
		await physics_frame
	Input.action_release("move_right")
	_check(not player.is_climbing() and player.global_position.x > spot.x + 0.3,
		"Space with D lets go off to the side (x %.2f)" % (player.global_position.x - spot.x))
	await create_timer(1.0).timeout
	# At the top, interact swings you round onto the ladder, facing it.
	player.teleport_to(spot + Vector3(0.1, 4.1, -0.5))
	player.rotation.y = 2.0
	await create_timer(0.3).timeout
	Input.action_press("interact")
	await physics_frame
	await physics_frame
	Input.action_release("interact")
	for i in 45:
		await physics_frame
	_check(player.is_climbing() and player.global_position.y < 3.2 and player.global_position.z > spot.z
		and absf(angle_difference(player.rotation.y, 0.0)) < 0.1,
		"at the top, interact swings you onto the ladder facing it (y %.2f, z %.2f, yaw %.2f)" % [
		player.global_position.y, player.global_position.z - spot.z, player.rotation.y])
	player.teleport_to(spot + Vector3(0, 0.1, 3.0))
	ladder.queue_free()
	block.queue_free()
	await physics_frame
	# 0.35.17: a ladder set 0.7 m out from the deck's edge still catches you walking off (it used to miss: you were on
	# the floor right up to the drop, never close enough to the ladder's line). Both ways: facing it, and turned round.
	var far := Vector3(30, 0, 40)
	var deck := StaticBody3D.new()
	var deck_shape := CollisionShape3D.new()
	deck_shape.shape = BoxShape3D.new()
	(deck_shape.shape as BoxShape3D).size = Vector3(6, 4, 6)
	deck.add_child(deck_shape)
	main.add_child(deck)
	deck.global_position = far + Vector3(0, 2, -3.7)   # its +Z face is 0.7 m behind the ladder's line
	var gap_ladder := (load("res://scenes/ladder.tscn") as PackedScene).instantiate() as Ladder
	gap_ladder.height = 4.0
	main.add_child(gap_ladder)
	gap_ladder.global_position = far
	for facing_out: bool in [false, true]:
		player.teleport_to(far + Vector3(0, 4.1, -1.7))
		player.rotation.y = PI if facing_out else 0.0   # (facing out over the edge, or facing in and backing off)
		player.head.rotation.x = 0.0
		await create_timer(0.3).timeout
		var edge_action := "move_forward" if facing_out else "move_back"
		Input.action_press(edge_action)
		var caught := false
		var fell := false
		for i in 60 * 3:
			await physics_frame
			if player.is_climbing() and not caught:
				caught = true
				Input.action_release(edge_action)   # (W would climb back up; S takes us down)
				edge_action = "move_back"
				Input.action_press(edge_action)
			if player.global_position.y < 3.0 and not player.is_climbing() and not caught:
				fell = true
				break
			if caught and not player.is_climbing():
				break
		Input.action_release(edge_action)
		await create_timer(0.3).timeout
		_check(caught and not fell and player.global_position.y < 0.3 and player.health.current == hp,
			"a ladder 0.7 m out from the deck's edge catches you walking off it, %s (y %.2f, hp %d -> %d)" % [
			"facing out" if facing_out else "backing off", player.global_position.y, hp, player.health.current])
	gap_ladder.queue_free()
	deck.queue_free()
	player.teleport_to(spot + Vector3(0, 0.1, 3.0))
	await physics_frame


## Prone (0.13.6): Z lies you down (low, slow, quiet), Z gets you up, not under a low roof; others' hits use the
## lying-down boxes.
func _section_stance() -> void:
	# Spamming stances (0.40.84, owner): each switch in a row waits longer. 60 physics frames a second.
	player.set_prone(false)
	player.set_crouching(false)
	await _physics_frames(120)
	var waits: Array[int] = []
	for i in 5:
		player.press_crouch()
		var frames := 0
		var before := player.stance()
		player.press_crouch()   # (pressed again at once: it waits)
		while player.stance() == before and frames < 200:
			await physics_frame
			frames += 1
		waits.append(frames)
		while player._stance_left > 0.0:
			await physics_frame
	# Each pass is two switches, so the row runs 1..10: the first wait is the plain 0.25 s, later ones up to 2.5x.
	_check(absi(waits[0] - 15) <= 2 and absi(waits[1] - 23) <= 2 and absi(waits[4] - 38) <= 2,
		"crouch spam: the wait grows from 0.25 s to 2.5x (%s frames)" % [waits])
	await _physics_frames(120)
	player.press_prone()
	_check(player.is_prone and absf(player._stance_left - 0.6) < 0.02, "after a rest, going prone waits the plain 0.6 s")
	player.press_prone()
	player.press_prone()   # (changed their mind while waiting)
	await _physics_frames(60)
	_check(player.is_prone, "a second press during the wait takes the first one back")
	player.press_prone()
	_check(not player.is_prone and absf(player._stance_left - 0.8) < 0.02, "getting up waits 0.8 s")
	await _physics_frames(120)


func _section_prone() -> void:
	player.rotation.y = PI
	player.set_prone(true)   # (what Z does; pressed actions don't reach _unhandled_input in the test)
	Input.action_press("move_forward")
	await create_timer(1.2).timeout
	var speed := player.horizontal_speed()
	Input.action_release("move_forward")
	_check(player.is_prone and absf(speed - player.prone_speed) < 0.2, "Z: prone, crawling at ~%.1f m/s (%.2f)" % [player.prone_speed, speed])
	await create_timer(0.3).timeout
	_check(player.eye_height() < 0.6, "prone lowers the camera (%.2f)" % player.eye_height())
	var state := RemotePlayer.capture(player)
	var at: Vector3 = state[0]
	var body := at + Basis(Vector3.UP, state[1]) * Vector3(0, 0.3, -0.7)   # the lying body, ahead of the feet
	_check(state[4] & Hitbox.FLAG_PRONE != 0 and Hitbox.trace(state, at + Vector3(-3, 1.2, 0), at + Vector3(3, 1.2, 0)).is_empty()
		and not Hitbox.trace(state, body + Vector3(-3, 0, 0), body + Vector3(3, 0, 0)).is_empty(),
		"online, a prone player is hit lying down (not at standing height)")
	# Leaning works prone too (0.13.7): the head moves over, and so does its hitbox online.
	Input.action_press("lean_right")
	await create_timer(0.6).timeout
	var leaned := RemotePlayer.capture(player)
	Input.action_release("lean_right")
	_check(player.head.position.x > 0.2 and Hitbox.parts(leaned[4], leaned[3], leaned[2])[0][0].x > 0.2,
		"prone, E leans the head over (%.2f m)" % player.head.position.x)
	# A low roof overhead: can't stand (or crouch) up.
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4, 0.2, 4)
	roof.add_child(shape)
	main.add_child(roof)
	roof.global_position = player.global_position + Vector3(0, 1.0, 0)
	await physics_frame
	player.set_prone(false)
	_check(player.is_prone, "can't get up under a low roof")
	roof.queue_free()
	await physics_frame
	player.set_prone(false)
	_check(not player.is_prone and not player.is_crouching, "Z again stands you up")
	# 0.25.26 (owner picked it): the lying body collides and the eyes are in its head, so a prone player's head never
	# lies through a wall. A wall 0.6 m ahead: no room to lie down facing it.
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	(wall_shape.shape as BoxShape3D).size = Vector3(4, 3, 0.3)
	wall.add_child(wall_shape)
	main.add_child(wall)
	var facing := -player.global_basis.z
	wall.global_position = player.global_position + facing * 0.75 + Vector3(0, 1.5, 0)
	wall.look_at(wall.global_position + facing)
	await physics_frame
	player.set_prone(true)
	_check(not player.is_prone, "no lying down with a wall right ahead (no room for the body)")
	# Further back there's room; crawling at the wall stops the head short of it, and the eyes are in the head.
	player.teleport_to(player.global_position - facing * 2.0)
	await physics_frame
	player.set_prone(true)
	Input.action_press("move_forward")
	await create_timer(2.5).timeout
	Input.action_release("move_forward")
	await create_timer(0.3).timeout
	var wall_face := wall.global_position - facing * 0.15
	var head_front: Vector3 = player.global_position + facing * -player.LYING_FRONT
	var gap := (wall_face - head_front).dot(facing)
	var eye_ahead := (player.head.global_position - player.global_position).dot(facing)
	_check(player.is_prone and gap > -0.02 and gap < 0.2, "crawling into a wall, the lying head stops at it (%.2f m off)" % gap)
	_check(absf(eye_ahead + Player.prone_eye_z()) < 0.05, "prone, your eyes are in your head, %.2f m ahead of your middle" % eye_ahead)
	# Turning sideways next to it: the body is pushed clear instead of swinging through.
	player.rotation.y += PI * 0.5
	await create_timer(0.4).timeout
	var clear := true
	for z: float in [player.LYING_FRONT, 0.0, player.LYING_BACK]:
		var point: Vector3 = player.global_position + player.global_basis.z * z
		if (point - wall_face).dot(facing) > 0.05:
			clear = false
	_check(clear, "turning prone beside a wall keeps the body out of it")
	wall.queue_free()
	player.set_prone(false)
	await physics_frame
	_check(not player.is_prone and (player.get_node("LyingShape") as CollisionShape3D).disabled, "standing up turns the lying body's collision off")


func _section_containers() -> void:
	# Loot containers rolled their contents.
	var rolled := 0
	for node in get_nodes_in_group("loot_containers"):
		var container := node as LootContainer
		if container.loot_table != "" and not container.grid.is_empty():
			rolled += 1
	_check(rolled >= 10, "containers have loot (%d)" % rolled)
	_check(ItemDB.money(1234567) == "$1,234,567", "money formatting")
	# Loot opens (0.30.4, owner: an opening animation): every look that should has a lid, door or drawer in its model,
	# and set_open moves them (a chest's lid up, a right-hand door the other way, a drawer out).
	var lid_looks := LootContainer.LID_LOOKS
	var no_part: Array[String] = []
	for look: String in lid_looks:
		var model: Node3D = (load("res://assets/models/loot/%s.glb" % look) as PackedScene).instantiate()
		if model.find_children("Lid*", "Node3D", true, false).is_empty() \
				and model.find_children("Drawer*", "Node3D", true, false).is_empty():
			no_part.append(look)
		model.free()
	_check(no_part.is_empty(), "every loot look that opens has a lid, door or drawer (missing: %s)" % [no_part])
	var box := LootContainer.new()
	box.set_meta("look", "chest")
	main.add_child(box)
	await physics_frame
	_check(box.has_lid(), "a chest knows it opens even where the model isn't built (the server)")
	var lid := Node3D.new()
	lid.name = "LidY2"
	box.add_child(lid)
	var drawer := Node3D.new()
	drawer.name = "Drawer"
	box.add_child(drawer)
	var flap := Node3D.new()   # (0.40.26: a carton's front flap folds forward)
	flap.name = "LidF"
	box.add_child(flap)
	box.set_open(true)
	await create_timer(0.7).timeout
	_check(lid.rotation.y < -1.0 and drawer.position.z < -0.2 and flap.rotation.x < -1.0,
		"opening swings a right-hand door the other way, slides a drawer out and folds a front flap forward (%.2f rad, %.2f m, %.2f rad)" % [
			lid.rotation.y, -drawer.position.z, flap.rotation.x])
	box.set_open(true)
	box.set_open(false)   # (shut straight after opening: the shutting wins)
	await create_timer(0.5).timeout
	_check(is_zero_approx(lid.rotation.y) and is_zero_approx(drawer.position.z) and is_zero_approx(flap.rotation.x),
		"closing shuts them again")
	box.queue_free()


func _section_items() -> void:
	# Items update (0.14.0): every item has a description; armor and keys wear.
	var bare := ItemDB.ITEMS.keys().filter(func(id: String) -> bool: return ItemDB.description(id) == "")
	_check(bare.is_empty(), "every item has a description (missing: %s)" % [bare])
	# Item pictures (0.19.4): every item has one, the item's grid size at ItemIcons.PX per cell
	# (xvfb-run -a godot --rendering-driver opengl3 -s tools/render_icons.gd after adding an item).
	var no_icon := ItemDB.ITEMS.keys().filter(func(id: String) -> bool:
		var icon := ItemIcons.get_icon(id)
		return icon == null or Vector2i(icon.get_size()) != Vector2i(ItemDB.item(id)["w"], ItemDB.item(id)["h"]) * ItemIcons.PX)
	_check(no_icon.is_empty(), "every item has an inventory picture of its grid size (missing or wrong: %s)" % [no_icon])
	# The Durability update (0.27.0): guns, armor and helmets wear, keys have uses (bunker 3, vault 5, owner).
	var wears := ItemDB.ITEMS.keys().filter(func(id: String) -> bool: return ItemDB.max_durability(id) > 0)
	var should_wear := ItemDB.ITEMS.keys().filter(func(id: String) -> bool: return ItemDB.kind(id) in ["weapon", "armor", "helmet", "key"])
	_check(wears.size() == should_wear.size() and wears.all(func(id: String) -> bool: return should_wear.has(id)),
		"every gun, armor, helmet and key wears, nothing else (%s)" % [wears])
	_check(ItemDB.max_durability("bunker_key") == 3 and ItemDB.max_durability("bank_vault_key") == 5, "bunker key 3 uses, vault key 5")
	# Armor protects the body, a helmet the head (0.14.2).
	var inv := player.inventory
	var old_armor := inv.unequip("armor") if inv.equipped("armor") != null else null
	var old_helmet := inv.unequip("helmet") if inv.equipped("helmet") != null else null
	var vest := ItemStack.new("armor_light")
	var helm := ItemStack.new("helmet_basic")
	inv.equip("armor", vest)
	inv.equip("helmet", helm)
	var hp := player.health.current
	player.health.take_damage(30)
	_check(player.health.current == hp - 24, "light armor takes 20%% off body hits (%d HP lost)" % (hp - player.health.current))
	_check(vest.durability == 54 and is_equal_approx(player.health.damage_multiplier, 1.0 - 0.2 * 54.0 / 60.0),
		"the hit wore it down (the part it stopped, 6 points) and now it stops a bit less (%d left)" % vest.durability)
	# Repairs (0.27.0, owner: trader repairs): Big Don fixes armor back to new for 60%% of the value the wear took.
	_check(Traders.repairer_for("armor_light") == "supplies" and Traders.repairer_for("ak") == "guns" and Traders.repairer_for("bunker_key") == "",
		"Big Don repairs armor and helmets, Ponta guns; keys can't be repaired")
	var lost_value := ItemDB.value("armor_light") - vest.value()
	_check(Traders.repair_price(vest) == ceili(lost_value * Traders.REPAIR_RATE) and Traders.repair_price(ItemStack.new("armor_light")) == 0,
		"a repair costs 60%% of the value lost (%s), a new one nothing" % ItemDB.money(Traders.repair_price(vest)))
	var worn_sells := Traders.sell_price(vest)
	var fixed_copy := ItemStack.new("armor_light")
	_check(Traders.sell_price(fixed_copy) - worn_sells <= Traders.repair_price(vest), "repairing then selling never makes money")
	hp = player.health.current
	player.health.take_damage(40, Vector3.ZERO, false, true)
	_check(player.health.current == hp - 30 and helm.durability == 30 and is_equal_approx(player.health.head_multiplier, 1.0 - 0.25 * 30.0 / 40.0),
		"the old helmet takes 25%% off head hits and wears from them (%d, %d left)" % [hp - player.health.current, helm.durability])
	# A shotgun blast on head and body (0.40.63, owner): each part through its own gear, and each piece wears from its own.
	hp = player.health.current
	var helm_left := helm.durability
	var vest_mult := player.health.damage_multiplier
	var helm_mult := player.health.head_multiplier
	player.health.take_damage(30, Vector3.ZERO, false, true, 10)
	_check(player.health.current == hp - roundi(10 * helm_mult + 20 * vest_mult) and helm.durability == helm_left - 3,
		"a blast on head and body: 10 through the helmet, 20 through the armor (%d)" % (hp - player.health.current))
	inv.unequip("helmet")
	hp = player.health.current
	vest_mult = player.health.damage_multiplier
	player.health.take_damage(20, Vector3.ZERO, false, true, 5)
	_check(vest_mult < 1.0 and player.health.current == hp - roundi(5 + 15 * vest_mult),
		"one pellet in a bare head doesn't take the rest of the blast past the armor")
	_check(player.health.head_multiplier == 1.0 and Scav.HEAD_HIT_CHANCE > 0.0, "no helmet: head hits get through (AI land some hits on the head)")
	inv.unequip("armor")
	if old_helmet != null:
		inv.equip("helmet", old_helmet)
	if old_armor != null:
		inv.equip("armor", old_armor)
	player.health.current = player.health.max_health
	# AI wear their gear: it protects them like a player, and ends up on their body.
	var gear_raider := _spawn(RAIDER_SCENE, player.global_position + Vector3(30, 0, 30)) as Scav
	await physics_frame
	_check(is_equal_approx(gear_raider.health.damage_multiplier, 0.8) and is_equal_approx(gear_raider.health.head_multiplier, 0.75),
		"a Raider's light armor and old helmet protect it")
	var raider_name := gear_raider.body_name
	# (0.41.24, owner) Its body always has rounds for its gun, even when the gun doesn't drop.
	var its_ammo := String(ItemDB.item(gear_raider.weapon_drop)["ammo"])
	gear_raider.weapon_drop_chance = 0.0
	gear_raider.health.take_damage(1000)
	await physics_frame
	await physics_frame
	var raider_body: LootContainer = null
	for bag in get_nodes_in_group("loot_containers"):
		if bag.display_name == raider_name:
			raider_body = bag
	_check(raider_body != null and raider_body.gear["armor"].count_of("armor_light") == 1 and raider_body.gear["helmet"].count_of("helmet_basic") == 1,
		"its body has the armor and helmet it wore")
	_check(raider_body != null and raider_body.grid.count_of(its_ammo) >= 3, "its body has rounds for its gun (%s)" % its_ammo)
	if raider_body != null:
		raider_body.queue_free()
	# Grenades (0.14.5): picked up onto key 4; the blast hurts what it can see, most up close; walls stop it.
	inv.unbind(inv.hotbar[1]) if inv.hotbar[1] != "" else null
	inv.add("grenade", 2)
	_check(inv.hotbar[1] == "grenade", "a grenade goes on key 4 by itself")
	inv.unbind(inv.hotbar[Inventory.FLEX_KEY]) if inv.hotbar[Inventory.FLEX_KEY] != "" else null
	inv.add("energy_drink", 1)
	_check(inv.hotbar[Inventory.FLEX_KEY] == "energy_drink" and inv.hotbar[1] == "grenade", "an energy drink goes on key 5 by itself (0.38.13)")
	inv.take("energy_drink", 1)
	inv.unbind("energy_drink")
	var probe := Grenade.new()
	_check(probe.damage == 80 and probe.damage_at(0.0) == 80 and probe.damage_at(3.5) == 40 and probe.damage_at(7.5) == 0,
		"blast damage (0.14.18): 80 on a direct hit, half at 3.5 m, none past 7 m")
	probe.free()
	var near_scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 25)) as Scav
	var far_scav := _spawn(SCAV_SCENE, player.global_position + Vector3(14, 0, 25)) as Scav
	await physics_frame
	var blast := Grenade.spawn(main, near_scav.global_position + Vector3(2, 0.2, 0), Vector3.ZERO)
	blast.fuse = 0.05
	_check(blast.get_child_count() > 3, "a thrown grenade is a little blocky model, not one box (polish)")
	await create_timer(0.2).timeout
	_check(not is_instance_valid(blast) and (not is_instance_valid(near_scav) or near_scav.health.current < near_scav.health.max_health)
		and far_scav.health.current == far_scav.health.max_health, "a grenade 2 m from a scav kills or hurts it, one 14 m off isn't touched")
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	(wall_shape.shape as BoxShape3D).size = Vector3(4, 3, 0.3)
	wall.add_child(wall_shape)
	main.add_child(wall)
	wall.global_position = far_scav.global_position + Vector3(0, 1.5, -1.0)
	await physics_frame
	var hp_before := far_scav.health.current
	blast = Grenade.spawn(main, far_scav.global_position + Vector3(0, 0.2, -2.0), Vector3.ZERO)
	blast.fuse = 0.05
	await create_timer(0.2).timeout
	_check(far_scav.health.current == hp_before, "a wall between it and the blast keeps it safe")
	wall.queue_free()
	# Yours that kills counts on the end screen and in the kill feed, like the gun's and the knife's.
	var kills_before := player.kills
	var fed: Array[String] = []
	var on_fed := func(what: String) -> void: fed.append(what)
	player.killed.connect(on_fed)
	far_scav.health.current = 1
	blast = Grenade.spawn(main, far_scav.global_position + Vector3(0, 0.2, 1.0), Vector3.ZERO)
	blast.on_kill = player._on_grenade_kill
	blast.fuse = 0.05
	await create_timer(0.2).timeout
	player.killed.disconnect(on_fed)
	_check(player.kills == kills_before + 1 and fed == ["scav"], "a grenade kill counts and shows in the kill feed (%s)" % str(fed))
	player.kills = kills_before
	for s2 in [near_scav, far_scav]:
		if is_instance_valid(s2):
			s2.queue_free()
	# From the hotbar (0.14.17): key 4 pulls it out (gun lowered), a click throws it, and it flies off where you look.
	var count_before := inv.count_of("grenade")
	player.use_hotbar(1)
	_check(player.is_throwing() and player.hand.is_up() and inv.count_of("grenade") == count_before, "key 4 pulls a grenade out")
	await create_timer(0.2).timeout
	var hands: Node3D = player.hand.get_child(0)
	_check(hands.get_node("grab_R").visible and hands.get_node("item_grenade").visible and hands.get_node("small_L").visible,
		"the grenade is in your right hand and the left pulls the pin (0.40.15 hands)")
	player.use_hotbar(1)
	await create_timer(0.1).timeout
	_check(not player.is_throwing() and inv.count_of("grenade") == count_before, "key 4 again puts it away")
	await create_timer(0.6).timeout
	player.use_hotbar(1)
	await create_timer(player.NADE_PULL_TIME + 0.1).timeout
	player.throw_held_grenade()
	await create_timer(player.NADE_WINDUP_TIME + 0.05).timeout
	var flying: Array = main.get_children().filter(func(n: Node) -> bool: return n is Grenade)
	_check(inv.count_of("grenade") == count_before - 1 and flying.size() == 1 and (flying[0] as Grenade).velocity.length() > 10.0,
		"a click throws it (%d left)" % inv.count_of("grenade"))
	_check(player.is_throwing() and not player.gun.is_ready_to_fire(), "you can't shoot while throwing")
	player.interactor.blocked = true
	Input.action_press("aim")
	_check(not player.gun.wants_aim(), "right-click with the inventory open doesn't aim")
	Input.action_release("aim")
	player.interactor.blocked = false
	for g in flying:
		g.queue_free()
	inv.take("grenade", 10)
	# Energy drink: fills stamina, then a boost.
	inv.add("energy_drink")
	player.stamina = 10.0
	var drink := inv.find("energy_drink")
	player.use_item(drink[0], drink[1])
	_check(player.is_drinking(), "drinking an energy drink takes a moment")
	await create_timer(ItemDB.item("energy_drink")["use_time"] + 0.2).timeout
	var full := player.stamina
	player._use_stamina(30.0)
	_check(full >= player.max_stamina - 1.0 and player.stamina == full and player.drink_boost_left > 8.0 and inv.count_of("energy_drink") == 0,
		"it fills your stamina, and sprinting costs none for 10 s")
	player.drink_boost_left = 0.0
	# Cancel (0.14.17, owner): the same key again, only after 1 s, and you get the item back.
	inv.add("energy_drink")
	drink = inv.find("energy_drink")
	player.use_item(drink[0], drink[1])
	player.cancel_heal()
	var early := player.is_drinking() and not player.can_cancel_heal()
	await create_timer(player.HEAL_CANCEL_AFTER + 0.1).timeout
	var right_click := InputEventAction.new()
	right_click.action = &"aim"
	right_click.pressed = true
	player._unhandled_input(right_click)
	var cancelled := not player.is_drinking()
	_check(early and cancelled and inv.count_of("energy_drink") == 1,
		"a drink can't be cancelled in its first second, then right-click cancels it, and you keep it")
	inv.take("energy_drink", 1)
	# Dog tags.
	var tag_raider := (load(RAIDER_SCENE) as PackedScene).instantiate() as Scav
	var tag_boss := (load("res://scenes/boss.tscn") as PackedScene).instantiate() as Scav
	_check(tag_raider.extra_drops.has("dog_tag") and tag_boss.extra_drops.has("bon_tag"), "Raiders carry dog tags, Bon his own")
	# Playtest fixes (0.14.14, owner): dog tags only come off bodies, the vault key from Raiders (10%) and crates (2%),
	# medkits are 2x1 and stack to 3.
	_check(not ItemDB.LOOT_TABLES.values().any(func(t: Dictionary) -> bool: return t.has("bank_vault_key"))
		and ItemDB.TABLE_CHANCES["raider"]["bank_vault_key"] == 0.02 and ItemDB.TABLE_CHANCES["locker"]["bank_vault_key"] == 0.02
		and not ItemDB.TABLE_CHANCES.has("crate") and ItemDB.max_stack("scrap") == 3
		and not ItemDB.PLACE_LOOT.values().any(func(t: Dictionary) -> bool: return t.has("bunker_key"))
		and ItemDB.item("dog_tag").get("special", false) and ItemDB.size("medkit") == Vector2i(2, 1) and ItemDB.item("medkit")["stack"] == 3,
		"tags only off bodies, the bank key from Raiders and lockers (2%), the bunker key only off Bon, medkits 2x1 stacking to 3, scrap to 3")
	# Sell items (0.14.8, owner's picks): valuables, found by place, and Bon carries the Exion Medal.
	var sellables := ["fuel_can", "med_supplies", "novarra_badge", "hard_drive", "exion_medal", "gpu", "diamond_ring", "bolts", "wires", "gunpowder", "cpu"]
	_check(sellables.all(func(id: String) -> bool: return ItemDB.kind(id) == "valuable" and ItemDB.description(id) != "")
		and tag_boss.extra_drops.has("exion_medal") and ItemDB.PLACE_LOOT["GasStation"].has("fuel_can")
		and ItemDB.PLACE_LOOT["Bank"].has("diamond_ring"), "the new sell items exist and are found by place")
	# 0.15.16 (owner): bolts stack to 10; a place's loot is most of what it has (a pharmacy crate is mostly meds).
	var heals := [0, 0]
	for i in 400:
		for j in 2:
			var rolled := ItemDB.roll("crate", "Pharmacy" if j == 0 else "")
			if ItemDB.kind(rolled) == "heal":
				heals[j] += 1
	_check(ItemDB.max_stack("bolts") == 10 and heals[0] > 160 and heals[0] > heals[1] * 2,
		"bolts stack to 10, pharmacy crates are mostly meds (%d vs %d of 400)" % heals)
	# The Holy Grail (0.14.12, owner): never from random rolls, only its one-off finds, in containers the map has.
	var map_text := FileAccess.get_file_as_string("res://scenes/maps/old_bloxov.tscn")
	var grail_rolled := false
	for i in 300:
		grail_rolled = grail_rolled or ItemDB._random_valuable("legendary") == "holy_grail"
	var grails := 0
	for i in 1500:
		var grail_box := LootContainer.new()
		grail_box.name = "Bunker_Safe1"
		root.add_child(grail_box)
		grails += grail_box.grid.count_of("holy_grail")
		grail_box.free()
	_check(not grail_rolled and grails >= 3 and grails < 40 and ItemDB.value("holy_grail") > ItemDB.value("golden_toilet")
		and ItemDB.SPECIAL_FINDS.keys().all(func(n: String) -> bool: return n.begins_with("Bank_Safe") or n.begins_with("Bunker_Safe") or n.begins_with("LabWing_"))
		and ItemDB.item("golden_toilet").get("special", false) and ItemDB.TABLE_CHANCES["safe"]["golden_toilet"] == 0.03
		and ItemDB.TABLE_CHANCES["scav"]["backpack_small"] == 0.07
		and ItemDB.SPECIAL_FINDS["Bank_Safe1"]["holy_grail"] == 0.03 and ItemDB.SPECIAL_FINDS["Bank_Safe2"]["golden_toilet"] == 0.03
		and ItemDB.SPECIAL_FINDS.keys().all(func(n: String) -> bool: return n.begins_with("LabWing_") or map_text.contains('name="%s"' % n)),
		"the Holy Grail: 1%% in bank vault and bunker safes (%d in 1500); golden toilet 3%% of safes; scav backpacks 7%%" % grails)
	tag_raider.free()
	tag_boss.free()
	# 0.15.21 (owner: a vault safe came up empty): a safe always has something, even when it rolls a large backpack.
	var empty_safes := 0
	var safe_scene := load("res://scenes/loot_safe.tscn") as PackedScene
	for i in 300:
		var safe_box := safe_scene.instantiate() as LootContainer
		safe_box.set_meta("place", "Bank")
		root.add_child(safe_box)
		if safe_box.grid.stacks.is_empty():
			empty_safes += 1
		safe_box.free()
	var large_safe := safe_scene.instantiate() as LootContainer
	root.add_child(large_safe)
	var large_fits := large_safe.grid.width >= 4 and large_safe.grid.height >= 4
	large_safe.free()
	_check(empty_safes == 0 and large_fits, "vault safes are never empty (%d of 300), and a large backpack (4x4) fits in a safe" % empty_safes)
	# Loot by place: a gun store locker is mostly guns, ammo and attachments, a pharmacy crate mostly meds.
	var guns := 0
	var meds := 0
	for i in 400:
		if ItemDB.kind(ItemDB.roll("locker", "GunStore")) in ["weapon", "ammo", "attachment"]:
			guns += 1
		if ItemDB.roll("crate", "Pharmacy") in ["bandage", "medkit", "med_supplies"]:
			meds += 1
	_check(guns > 160 and meds > 160, "loot by place: gun store lockers %d/400 guns or ammo, pharmacy crates %d/400 meds" % [guns, meds])
	var tagged: LootContainer = (load("res://scenes/loot_crate.tscn") as PackedScene).instantiate()
	tagged.set_meta("place", "Pharmacy")
	tagged.min_items = 30
	tagged.max_items = 30
	tagged.grid_size = Vector2i(12, 12)
	main.add_child(tagged)
	var tagged_meds := tagged.grid.count_of("bandage") + tagged.grid.count_of("medkit")
	_check(tagged_meds >= 8, "a crate tagged Pharmacy rolls from the pharmacy's loot (%d meds in 30 rolls)" % tagged_meds)
	tagged.queue_free()
	# Key doors: shut, a wall; with the key on you, F unlocks it and uses the key up.
	var door: KeyDoor = (load("res://scenes/key_door.tscn") as PackedScene).instantiate()
	door.name = "BankVaultDoor"
	door.key = "bank_vault_key"
	main.add_child(door)
	door.global_position = player.global_position + Vector3(0, 0, -1.6)
	await physics_frame
	await physics_frame
	var space := player.get_world_3d().direct_space_state
	var through := PhysicsRayQueryParameters3D.create(door.global_position + Vector3(0, 1, 1), door.global_position + Vector3(0, 1, -1), 1)
	_check(space.intersect_ray(through).get("collider") == door and door.is_in_group(&"nav_source"), "a shut key door is a wall (and the AI's paths go round it)")
	_check(door.prompt(inv) == "Locked: needs Bank Vault Key" and not door.unlock(inv) and not door.is_open, "no key: it stays locked")
	inv.add("bank_vault_key")
	var key := inv.key_for("BankVaultDoor")
	_check(key != null and door.prompt(inv) == "Unlock with Bank Vault Key", "with the key on you: [F] Unlock")
	_check(door.unlock(inv) and door.is_open and inv.key_for("BankVaultDoor") == key and key.durability == 4,
		"unlocking opens it and uses one of the key's 5 uses (%d left)" % key.durability)
	# Two of the same key (0.35.22, owner): only one wears, the most-used one first; the other stays full.
	inv.add("bank_vault_key")
	var spare: ItemStack = null
	for grid in inv.grids():
		for stack in grid.stacks:
			if stack.id == "bank_vault_key" and stack != key:
				spare = stack
	var spare_uses := spare.durability if spare != null else -1
	inv.use_key(inv.key_for("BankVaultDoor"))
	_check(spare != null and key.durability == 3 and spare.durability == spare_uses and inv.key_for("BankVaultDoor") == key,
		"two of the same key: only the most-used one loses a use (%d left), the other stays at %d" % [key.durability, spare_uses])
	if spare != null:
		for grid in inv.grids():
			if grid.stacks.has(spare):
				grid.remove(spare)
	# The secure pocket's key goes first (0.35.25, owner), even when the pocket one is more used.
	var safe := ItemStack.new("bank_vault_key", 1)
	safe.durability = ItemDB.max_durability("bank_vault_key")
	inv.secure.place(safe)
	_check(inv.key_for("BankVaultDoor") == safe and key.durability < safe.durability,
		"a key in the secure pocket is used before one in the pockets, even a more-used one")
	inv.secure.remove(safe)
	key.durability = 1
	inv.use_key(key)
	_check(inv.count_of("bank_vault_key") == 0 and inv.key_for("BankVaultDoor") == null, "the key's last use: it's gone")
	inv.add("bank_vault_key")
	await physics_frame
	await physics_frame
	_check(space.intersect_ray(through).is_empty(), "the open door lets you through")
	# (0.38.14, owner) swung open, the round door is solid where it stands; the doorway stays clear
	await create_timer(1.8).timeout
	await physics_frame
	var leaf_at := door.global_transform * door._open_leaf.transform.origin if door._open_leaf != null else Vector3.INF
	var into_leaf := PhysicsRayQueryParameters3D.create(leaf_at + door.global_basis.x * 1.5, leaf_at - door.global_basis.x * 1.5, 1)
	_check(door._open_leaf != null and space.intersect_ray(into_leaf).get("collider") == door and space.intersect_ray(through).is_empty()
		and door.collision_layer == 1, "the open vault door has its own hitbox, out of the doorway")
	inv.take("bank_vault_key", 1)
	door.queue_free()
	var boss := (load("res://scenes/boss.tscn") as PackedScene).instantiate()
	_check(boss.extra_drops.has("bunker_key"), "Bon always carries the bunker key")
	boss.free()


func _section_doors() -> void:
	# Doors (0.17): shut, they stop people, the AI's eyes and (0.21.19, owner) bullets; F swings one away from you; the AI
	# open a shut door when they walk up to it.
	var spot := Vector3(40, 0, 60)
	var door: Door = (load("res://scenes/door.tscn") as PackedScene).instantiate()
	door.name = "TestDoor"
	main.add_child(door)
	door.global_position = spot
	await physics_frame
	await physics_frame
	# 0.18.12 (fewer draw calls): no shadow, and it stops drawing far out (sooner with a roof over both sides).
	var leaves := door.find_children("*", "GeometryInstance3D", true, false)
	_check(not leaves.is_empty() and leaves.all(func(node: GeometryInstance3D) -> bool:
		return node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.visibility_range_end == Door.HIDE_BEYOND)
		and not PixelModel.roofed(door, spot + Vector3(0, 0, 1)),
		"a door casts no shadow and stops drawing past %d m (out here, no roof)" % Door.HIDE_BEYOND)
	var space := door.get_world_3d().direct_space_state
	var mid := spot + Vector3(-0.5, 1.2, 0)
	var walk := PhysicsRayQueryParameters3D.create(mid + Vector3(0, 0, 1), mid + Vector3(0, 0, -1), Door.LAYER)
	# (the gun's mask; the AI's shots and the server's shot check use Door.LAYER too)
	var shot := PhysicsRayQueryParameters3D.create(mid + Vector3(0, 0, 1), mid + Vector3(0, 0, -1), 1 | 4 | Door.LAYER)
	_check(space.intersect_ray(walk).get("collider") == door and space.intersect_ray(shot).get("collider") == door,
		"a shut door blocks people (layer %d) and bullets" % Door.LAYER)
	_check(player.collision_mask & Door.LAYER != 0 and not door.is_in_group(&"nav_source"),
		"players bump into doors; the AI's paths go through doorways")
	_check(door.prompt() == "Open door" and not door.is_open(), "shut: [F] Open door")
	door.use(spot + Vector3(0, 1, 2))
	_check(door.state == 1 and door.prompt() == "Close door", "F opens it, away from you")
	for i in 30:
		await physics_frame
	_check(space.intersect_ray(walk).is_empty() and space.intersect_ray(shot).is_empty(), "the open door lets you (and shots) through")
	var leaf: Node3D = door.get_child(0)
	_check(door.to_local(leaf.to_global(Vector3(0.5, 0, 0))).z < -0.3, "it swung to the far side")
	door.use(spot + Vector3(0, 1, 2))
	_check(door.state == 0, "F again shuts it")
	for i in 30:
		await physics_frame
	# 0.23.2 (owner: the AI still tried to shoot through doors): no suppressing fire at a shut door.
	var pinner := _spawn(SCAV_SCENE, spot + Vector3(-0.5, 0.1, -8.0)) as Scav
	await physics_frame
	var pin_shots := [0]
	pinner.fired.connect(func(_end: Vector3) -> void: pin_shots[0] += 1)
	pinner._target = player
	pinner._suppress_left = 3.0
	pinner._suppress_at = spot + Vector3(-0.5, 0, 3.0)
	pinner._fire_at_point(pinner._suppress_at + Vector3(0, 1.1, 0))
	_check(pin_shots[0] == 0 and pinner._suppress_left == 0.0, "the AI don't keep firing at a door you shut")
	pinner._suppress_left = 3.0
	pinner._fire_at_point(spot + Vector3(-6, 1.1, -4))
	_check(pin_shots[0] == 1, "...but still pin you down with no door in the way")
	pinner.queue_free()
	await physics_frame
	var scav := _spawn(SCAV_SCENE, spot + Vector3(0, 0.1, -1.0)) as Scav
	for i in 10:
		await physics_frame
	_check(door.state == -1, "a scav walking up to a shut door opens it (away from them)")
	scav.queue_free()
	# Shut in its face while it stands there, it opens it again; and it doesn't get stuck pushing on a leaf standing open.
	var here := Vector3(30, 0, 30)   # (on the AI's walkable ground)
	door.global_position = here
	door.set_state(0)
	for i in 40:
		await physics_frame
	var walker := _spawn(SCAV_SCENE, here + Vector3(-0.5, 0.1, -1.0)) as Scav
	walker.sight_range = 0.0
	walker._wander_time = 99.0   # (stands there)
	for i in 40:
		await physics_frame
	door.set_state(0)
	for i in 30:
		await physics_frame
	var walk_to := func(goal: Vector3, frames: int) -> void:
		for i in frames:
			walker._wander_dir = Vector3.BACK
			walker._wander_point = goal
			walker._patrol_time = 0.0
			await physics_frame
	await walk_to.call(here + Vector3(-0.5, 0, 6), 150)
	_check(door.is_open() and walker.global_position.z > here.z + 0.3, "a door shut in its face: it opens it and walks on")
	walker.global_position = here + Vector3(-1.9, 0.1, 0.6 * -door.state)
	walker._path = PackedVector3Array()
	await walk_to.call(Vector3(here.x + 6.0, 0.0, walker.global_position.z), 180)
	_check(walker.global_position.x > here.x + 1.5,
		"a leaf standing open across its way doesn't hold it up (%.1f m)" % (walker.global_position.x - here.x))
	walker.queue_free()
	door.queue_free()
	# Wrecked doors (World art round 3): only a picture, nothing to bump into or press F on.
	var wreck: Door = (load("res://scenes/door.tscn") as PackedScene).instantiate()
	wreck.broken = "hanging"
	main.add_child(wreck)
	wreck.global_position = spot + Vector3(6, 0, 0)
	await physics_frame
	await physics_frame
	var through := PhysicsRayQueryParameters3D.create(mid + Vector3(6, 0, 1), mid + Vector3(6, 0, -1), 0xFFFF)
	_check(wreck.collision_layer == 0 and not wreck.is_in_group(Door.GROUP) and space.intersect_ray(through).is_empty(),
		"a wrecked door blocks nothing and can't be opened")
	wreck.queue_free()


func _section_crate_model() -> void:
	# Imported crate model: right size, crisp pixel filtering.
	var crate := _spawn("res://scenes/loot_crate.tscn", Vector3(0, 0, 60))
	await process_frame
	var meshes := crate.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() > 0, "crate uses the imported model")
	if meshes.size() > 0:
		var crate_mesh := meshes[0] as MeshInstance3D
		# The model and its collision box must match, or bullets and players hit invisible walls.
		var box := crate_mesh.get_aabb().size
		var collision_size := ((crate.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
		_check(box.distance_to(collision_size) < 0.05, "crate model %s matches its collision %s" % [box, collision_size])
		var crate_material := crate_mesh.mesh.surface_get_material(0) as BaseMaterial3D
		_check(crate_material != null and crate_material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			and crate_material.albedo_texture != null, "crate texture is crisp (nearest filtering)")
	crate.queue_free()


func _section_characters() -> void:
	# Character models (scav and Raider): imported .glb, one outfit option per slot, facing forward.
	for path: String in [SCAV_SCENE, RAIDER_SCENE]:
		var character := _spawn(path, Vector3(10, 0.1, 60)) as Scav
		await process_frame
		var model := character.model as PixelModel
		_check(model != null, "%s uses an imported pixel model" % character.name)
		if model == null:
			continue
		var slots := model.outfit_slots()
		var one_each := slots.size() >= 6
		for slot: String in slots:
			var showing := 0
			for option: String in slots[slot]:
				if (slots[slot][option][0] as Node3D).visible:
					showing += 1
			one_each = one_each and showing == 1
		_check(one_each, "%s shows one outfit option per slot (%d slots)" % [character.name, slots.size()])
		var tops := {}
		for i in 12:
			model.pick_outfit()
			tops[model.outfit["Top"]] = true
		_check(tops.size() >= 2, "%s outfits vary (%d different tops in 12 spawns)" % [character.name, tops.size()])
		# 0.18.12 (fewer draw calls): the parts showing merge into a mesh per moving part; picking again re-merges.
		var showing_parts := func() -> Array:
			return model.find_children("*", "MeshInstance3D", true, false).filter(
				func(node: Node) -> bool: return (node as MeshInstance3D).is_visible_in_tree())
		var parts_before: int = showing_parts.call().size()
		var tris := func() -> int:
			var total := 0
			for node: MeshInstance3D in showing_parts.call():
				total += node.mesh.surface_get_array_index_len(0) if node.mesh.surface_get_array_index_len(0) > 0 \
					else node.mesh.surface_get_array_len(0)
			return total
		var tris_before: int = tris.call()
		model.merge_parts()
		var parts_merged: int = showing_parts.call().size()
		var tris_merged: int = tris.call()
		model.pick_outfit(model.outfit.duplicate())
		await process_frame
		var still_merged: int = showing_parts.call().size()
		model.unmerge_parts()
		await process_frame
		# (about half: an odd count rounds up, e.g. 9 parts -> 5 meshes for an outfit the 0.20.3 sounds' dice landed on)
		_check(parts_merged <= (parts_before + 1) / 2 and tris_merged == tris_before and still_merged <= (parts_before + 1) / 2
			and showing_parts.call().size() == parts_before and model.get_node("Gun").visible,
			"%s: its %d parts showing draw as %d meshes (same %d triangles), still after picking it again, and come apart again %s"
			% [character.name, parts_before, parts_merged, tris_before, [tris_merged, still_merged,
			showing_parts.call().size(), model.get_node("Gun").visible]])
		var muzzle_local := character.to_local(character.muzzle.global_position)
		_check(muzzle_local.z < -0.6 and absf(muzzle_local.y - 1.26) < 0.1,
			"%s faces forward, gun at shoulder height (muzzle at %s)" % [character.name, muzzle_local])
		_check(character.muzzle_flash.get_parent() == character.muzzle, "%s muzzle flash sits on the gun" % character.name)
		if path == SCAV_SCENE:
			# (0.17.5, owner) Every scav wears the small backpack, on its back.
			var pack := model.find_child("Backpack", true, false) as Node3D
			_check(pack != null and pack.visible and model.to_local(pack.global_position).z > 0.2 and pack.get_parent().name == &"Spine" and pack.find_children("*", "MeshInstance3D").size() > 0,
				"scavs wear the small backpack on their back (it bends with the chest)")
		var bags_before := get_nodes_in_group("loot_containers").size()
		character.health.take_damage(9999)
		await _frames(3)
		_check(not is_instance_valid(character), "%s dies" % path.get_file())
		_check(get_nodes_in_group("loot_containers").size() > bags_before, "%s drops a body bag" % path.get_file())
		if path == SCAV_SCENE:
			# 0.17.12 (owner): its body is the same body (loadout slots), shown as its backpack with a flap that opens.
			var dropped: LootContainer = null
			for node in get_nodes_in_group("loot_containers"):
				if (node as LootContainer).display_name == "Scav Body":
					dropped = node
			_check(dropped != null and dropped.gear.has("primary") and dropped.find_child("Lid", true, false) != null
				and dropped.find_child("Model", true, false) != null, "a dead scav's body (loadout slots and all) is its backpack on the ground")
			if dropped != null:
				loot_ui.open_for(dropped)
				await _frames(30)
				var lid := dropped.find_child("Lid", true, false) as Node3D
				var opened := lid.rotation.x
				loot_ui.close()
				await _frames(30)
				_check(opened > 1.5 and is_zero_approx(lid.rotation.x),
					"opening it swings the lid open, closing shuts it (%.2f rad open)" % opened)
				dropped.queue_free()


func _section_grid() -> void:
	# Grid inventory: sizes, rotation, stacking.
	var grid := GridInventory.new("Test", 2, 2)
	_check(grid.add("laptop") == 0 and grid.add("laptop") == 0 and grid.add("laptop") == 1, "two 2x1 laptops fill a 2x2 grid, a third doesn't fit")
	var tall := GridInventory.new("Tall", 1, 2)
	_check(tall.add("laptop") == 0 and tall.stacks[0].rotated, "a 2x1 laptop fits a 1x2 grid by rotating")
	_check(not grid.fits("vase", 0, 0, false) and GridInventory.new("Big", 2, 2).fits("vase", 0, 0, false), "2x2 vase needs a free 2x2 area")


func _section_inventory() -> void:
	inv.clear()
	_check(inv.add("rifle_ammo", 200) == 0 and inv.count_of("rifle_ammo") == 200, "200 rifle rounds fit")
	var ammo_stacks := 0
	for stack in inv.all_stacks():
		if stack.id == "rifle_ammo":
			ammo_stacks += 1
			_check(stack.count <= 120, "ammo stacks hold at most 120 (%d)" % stack.count)
	_check(ammo_stacks == 2, "200 rounds = 2 stacks (%d)" % ammo_stacks)
	gun.in_mag = 0
	gun.start_reload()
	await create_timer(gun.reload_time + 0.3).timeout
	_check(gun.in_mag == gun.mag_size and inv.count_of("rifle_ammo") == 200 - gun.mag_size, "reloading takes rounds from the inventory (%d left)" % inv.count_of("rifle_ammo"))
	_check(gun.reserve == inv.count_of("rifle_ammo"), "gun reserve = rounds carried")

	inv.clear()
	_check(inv.add("golden_toilet") == 0 and inv.backpack.count_of("golden_toilet") == 1, "golden toilet (2x3) goes in the backpack")
	_check(inv.add("bandage", 7) == 0 and inv.count_of("bandage") == 7, "bandages stack (7 = 5 + 2)")
	_check(inv.add("vase") == 0 and inv.add("laptop") == 0 and inv.add("gold_watch") == 0, "more loot fits")
	var gear_value := inv.equipped("primary").value() + inv.equipped("backpack").value()
	expected_value = (ItemDB.value("golden_toilet") + 7 * ItemDB.value("bandage") + ItemDB.value("vase")
		+ ItemDB.value("laptop") + ItemDB.value("gold_watch") + gear_value)
	_check(inv.total_value() == expected_value, "carried value is %s" % ItemDB.money(inv.total_value()))


func _section_equipment() -> void:
	# Equipment: starting kit, pistol + weapon switching, armor, backpack rules, secure pocket, hotbar.
	_check(inv.equipped("primary") != null and inv.equipped("primary").id == "ak" and gun.weapon == inv.equipped("primary"), "start with an AK equipped")
	_check(inv.secure.width == 2 and inv.secure.height == 2, "2x2 secure pocket")
	var pistol := ItemStack.new("pistol")
	pistol.loaded = 12
	_check(inv.equip("secondary", pistol) and gun.weapon != pistol, "equip a pistol (rifle stays out)")
	_check(not inv.equip("secondary", ItemStack.new("pistol")), "can't equip into a full slot")
	_check(not inv.equip("armor", ItemStack.new("pistol")), "a pistol doesn't go in the armor slot")
	await _press("weapon_2")
	_check(gun.weapon == pistol and not gun.auto and gun.mag_size == 12 and gun.ammo_id == "pistol_ammo", "key 2 switches to the semi-auto pistol")
	var pistol_parts: Node = gun.model.get_node("Attachments")
	await _press("weapon_1")
	await _press("weapon_2")
	_check(gun.model.get_node("Attachments") == pistol_parts, "switching back keeps the pistol's attachments (not built again: 0.35.28 lag fix)")
	await _press("weapon_1")
	_check(gun.weapon == inv.equipped("primary") and gun.auto and gun.mag_size == 30, "key 1 switches back to the AK")
	inv.equip("armor", ItemStack.new("armor_heavy"))
	var hp_before := player.health.current
	player.health.take_damage(10)
	_check(hp_before - player.health.current == 6, "heavy armor takes 40%% off (10 -> %d)" % (hp_before - player.health.current))
	_check(not inv.can_unequip("backpack") and inv.unequip("backpack") == null, "can't take off a backpack with stuff in it")
	_check(inv.heal_count() == inv.count_of("bandage") + inv.count_of("medkit") and inv.heal_count() > 0 and not inv.hotbar.has("bandage"),
		"picked-up heals count on hotbar key 3 (Meds) instead of binding one by one (owner, 0.8.1)")


func _section_loot_ui() -> void:
	# Inventory screen: open a container, move items around (same code the mouse uses).
	# A fully looted body bag disappears.
	var one_item_bag := LootContainer.spawn_bag(main, player.global_position, "Body", [["phone", 1]])
	loot_ui.open_for(one_item_bag)
	await process_frame
	loot_ui.quick_move(one_item_bag.grid, one_item_bag.grid.stacks[0])
	await process_frame
	await process_frame
	_check(not is_instance_valid(one_item_bag), "an emptied body bag despawns")
	loot_ui.close()
	# INVENTORY / QUESTS tabs in a raid (0.17.13, owner): the inventory key shows your quests too.
	loot_ui.open_for(null)
	_check(loot_ui._tabs.visible and loot_ui._columns.visible and not loot_ui.quests_shown(), "the inventory opens on its INVENTORY tab")
	loot_ui._quests_tab.pressed.emit()
	_check(loot_ui.quests_shown() and not loot_ui._columns.visible and loot_ui._quest_page._list.get_child_count() > 1,
		"the QUESTS tab lists your quests")
	loot_ui.close()
	loot_ui.open_for(null)
	_check(not loot_ui.quests_shown(), "it opens on the inventory again")
	loot_ui.close()
	# A 4×1 gun in a body's 4×2 gun slot keeps its shape (0.40.82, a Mauler drawn twice as tall).
	var mauler := ItemIcons.get_icon("shotgun")
	var drawn := ItemIcons.fit(mauler, Rect2(0, 0, 4 * 48, 2 * 48))
	_check(is_equal_approx(drawn.size.x / drawn.size.y, mauler.get_size().x / mauler.get_size().y), "a gun's picture isn't stretched to its slot")
	inv.take("phone", 1)
	var box := LootContainer.spawn_bag(main, player.global_position, "Test Bag", [["crystal", 1], ["rifle_ammo", 30]])
	loot_ui.open_for(box)
	await process_frame
	_check(loot_ui.visible, "loot screen opens")
	var crystal := _find_stack(box.grid.stacks, "crystal")
	loot_ui.quick_move(box.grid, crystal)
	_check(inv.count_of("crystal") == 1 and box.grid.count_of("crystal") == 0, "shift+click moves an item into your inventory")
	var found := inv.find("gold_watch")
	var watch: ItemStack = found[1] if found.size() == 2 else null
	var watch_grid: GridInventory = found[0] if found.size() == 2 else null
	_check(loot_ui.move_stack(watch, watch_grid, box.grid, Vector2i(3, 2), false), "drag an item into the container")
	_check(box.grid.count_of("gold_watch") == 1 and inv.count_of("gold_watch") == 0, "the item moved")
	_check(not loot_ui.move_stack(box.grid.stacks[0], box.grid, box.grid, Vector2i(9, 9), false), "can't drop outside the grid")
	# Drop one item onto another (0.14.16, owner): they swap places.
	var swap_grid := GridInventory.new("Swap", 4, 1)
	var duct := ItemStack.new("duct_tape", 1, 0, 0)
	var band := ItemStack.new("bandage", 2, 2, 0)
	swap_grid.place(duct)
	swap_grid.place(band)
	_check(loot_ui.move_stack(band, swap_grid, swap_grid, Vector2i(0, 0), false, Vector2i(0, 0))
		and band.x == 0 and duct.x == 2 and swap_grid.stacks.size() == 2, "dropping an item on another swaps them")
	var big := ItemStack.new("battery", 1, 0, 0)
	var swap_grid2 := GridInventory.new("Swap2", 3, 2)
	var tape2 := ItemStack.new("duct_tape", 1, 2, 0)
	swap_grid2.place(big)
	swap_grid2.place(tape2)
	_check(loot_ui.move_stack(tape2, swap_grid2, swap_grid2, Vector2i(0, 0), false, Vector2i(0, 0))
		and tape2.x == 0 and big.x == 1 and swap_grid2.stacks.size() == 2, "a big item that can't take the small one's spot moves to free space")
	# 0.15.21 (owner): every item swaps the same way, a grenade onto a medkit included, and a medkit over two
	# bandages moves both out of the way.
	var swap_grid3 := GridInventory.new("Swap3", 3, 1)
	var nade := ItemStack.new("grenade", 1, 0, 0)
	var kit := ItemStack.new("medkit", 1, 1, 0)
	swap_grid3.place(nade)
	swap_grid3.place(kit)
	var nade_ok := loot_ui.move_stack(nade, swap_grid3, swap_grid3, Vector2i(1, 0), false, Vector2i(1, 0))
	var swap_grid4 := GridInventory.new("Swap4", 3, 1)
	var kit2 := ItemStack.new("medkit", 1, 1, 0)
	swap_grid4.place(ItemStack.new("grenade", 1, 0, 0))
	swap_grid4.place(kit2)
	var pockets_test := GridInventory.new("Pockets", 2, 1)
	var band_a := ItemStack.new("bandage", 5, 0, 0)
	var band_b := ItemStack.new("bandage", 5, 1, 0)
	pockets_test.place(band_a)
	pockets_test.place(band_b)
	var over_two := loot_ui.move_stack(kit2, swap_grid4, pockets_test, Vector2i(0, 0), false, Vector2i(0, 0))
	_check(nade_ok and nade.x == 2 and kit.x == 0 and swap_grid3.stacks.size() == 2
		and over_two and pockets_test.stacks == [kit2] and swap_grid4.count_of("bandage") == 10,
		"a grenade swaps onto a medkit, and a medkit dropped on two bandages moves both out of the way (%s %d %d, %s %d %d)" % [nade_ok, nade.x, kit.x, over_two, pockets_test.stacks.size(), swap_grid4.count_of("bandage")])
	var full_grid := GridInventory.new("Full", 2, 1)
	var tiny := GridInventory.new("Tiny", 1, 1)
	var nade2 := ItemStack.new("grenade", 1, 0, 0)
	tiny.place(nade2)
	full_grid.place(ItemStack.new("medkit", 1, 0, 0))
	_check(not loot_ui.move_stack(nade2, tiny, full_grid, Vector2i(0, 0), false, Vector2i(0, 0))
		and tiny.stacks == [nade2] and full_grid.count_of("medkit") == 1, "a swap with no room anywhere leaves both where they were")
	var bandages := _find_stack(inv.all_stacks(), "bandage", 5)
	var bandage_grid := inv.pockets if inv.pockets.stacks.has(bandages) else inv.backpack
	_check(loot_ui.split_stack(bandage_grid, bandages) and inv.count_of("bandage") == 7 and bandages.count == 3, "split a stack of 5 into 3 + 2")
	# Equip from the container, swap, unequip.
	box.grid.add("armor_light")
	var light := _find_stack(box.grid.stacks, "armor_light")
	_check(light != null and loot_ui.equip_from_grid(box.grid, light, "armor"), "drag light armor from the crate onto the armor slot")
	_check(inv.equipped("armor") == light and box.grid.count_of("armor_heavy") == 1, "the heavy armor swapped into the crate")
	loot_ui.unequip_to_inventory("secondary")
	_check(inv.equipped("secondary") == null and inv.count_of("pistol") == 1, "unequip the pistol into the inventory")
	_check(gun.weapon == inv.equipped("primary"), "still holding the AK")
	loot_ui.close()
	expected_value = inv.total_value()
	# Bodies (owner, 0.11.13): their loadout shows as gear slots you can loot like your own.
	var corpse := LootContainer.spawn_bag(main, player.global_position, "Raider Body",
		[["ak", 1], ["armor_heavy", 1], ["pistol", 1], ["pistol", 1], ["bandage", 2]], 0.0, true)
	_check(corpse.gear["primary"].count_of("ak") == 1 and corpse.gear["armor"].count_of("armor_heavy") == 1
		and corpse.gear["secondary"].count_of("pistol") == 1 and corpse.grid.count_of("pistol") == 1 and corpse.grid.count_of("bandage") == 2,
		"a body's gear goes in its slots (one per slot), the rest in its pockets")
	_check(not corpse.gear["primary"].fits("pistol", 0, 0, false) and not corpse.gear["armor"].fits("armor_light", 0, 0, false),
		"a body's slot only takes its kind of item, one at a time")
	loot_ui.open_for(corpse)
	await process_frame
	var slot_views := loot_ui._views.filter(func(v: Control) -> bool: return v is SlotGridView)
	_check(slot_views.size() == 5, "the loot screen shows a body's 5 gear slots (%d)" % slot_views.size())
	var body_ak: ItemStack = corpse.gear["primary"].stacks[0]
	var my_ak := inv.equipped("primary")
	_check(loot_ui.equip_from_grid(corpse.gear["primary"], body_ak, "primary") and inv.equipped("primary") == body_ak
		and corpse.gear["primary"].stacks == [my_ak], "drag the body's AK onto your Primary: yours swaps into its slot")
	_check(loot_ui.equip_from_grid(corpse.gear["primary"], my_ak, "primary") and inv.equipped("primary") == my_ak, "and back")
	# A body's gun shows its attachments (0.38.13, owner): click one to take it off, the gun stays on the body.
	var sight_slot := ItemDB.attachment_slot_for(body_ak.id, "red_dot")
	body_ak.attachments[sight_slot] = "red_dot"
	body_ak.found_parts.append(sight_slot)
	corpse.gear["primary"].changed.emit()
	await process_frame
	var bars: Array = []
	for v: Control in loot_ui._views:
		if v is SlotGridView and (v as SlotGridView).grid == corpse.gear["primary"]:
			bars = v.get_children().filter(func(c: Node) -> bool: return c is GunPartsBar)
	var parts_seen := bars.size() == 1 and (bars[0] as GunPartsBar).part_rects().size() == ItemDB.attachment_slots(body_ak.id).size()
	_check(parts_seen, "a body's gun shows its attachment slots")
	if parts_seen:
		var bar := bars[0] as GunPartsBar
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		for entry: Array in bar.part_rects():
			if entry[0] == sight_slot:
				click.position = (entry[1] as Rect2).get_center()
		bar._gui_input(click)
		var got_sight := _find_stack(inv.all_stacks(), "red_dot")
		_check(body_ak.attachments.is_empty() and corpse.gear["primary"].stacks == [body_ak] and got_sight != null and got_sight.found,
			"click it: the attachment comes to you (still found in raid), the gun stays on the body")
		if got_sight != null:
			inv.take("red_dot", 1)
	var body_pistol: ItemStack = corpse.gear["secondary"].stacks[0]
	loot_ui.quick_move(corpse.gear["secondary"], body_pistol)
	_check(corpse.gear["secondary"].is_empty() and inv.equipped("secondary") == body_pistol, "shift+click a body's pistol: straight into your empty Secondary slot")
	var my_bandage := _find_stack(inv.all_stacks(), "bandage")
	var bandages_moved := my_bandage.count
	loot_ui.quick_move(inv.pockets if inv.pockets.stacks.has(my_bandage) else inv.backpack, my_bandage)
	_check(corpse.gear["secondary"].is_empty() and corpse.grid.count_of("bandage") == 2 + bandages_moved, "shift+clicking a bandage into a body skips its gear slots")
	corpse.grid.take("bandage", bandages_moved)
	inv.add("bandage", bandages_moved)
	loot_ui.unequip_to_inventory("secondary")
	var my_pistol := _find_stack(inv.all_stacks(), "pistol")
	var pistol_grid := inv.pockets if inv.pockets.stacks.has(my_pistol) else inv.backpack
	loot_ui.quick_move(pistol_grid, my_pistol)
	_check(corpse.gear["secondary"].stacks == [my_pistol], "shift+click a pistol into a body: it fills the empty Secondary slot first")
	loot_ui.close()
	corpse.queue_free()
	await _check_backpack_swap(main, player, loot_ui, inv)
	expected_value = inv.total_value()
	# The right-click menu goes with the screen: left up, Equip or Use could still take from a crate you'd left (online, a copy).
	var left_bag := LootContainer.spawn_bag(main, player.global_position + Vector3(0, 0, 1), "Dropped Items", [["bandage", 1]])
	loot_ui.open_for(left_bag)
	loot_ui.open_menu(left_bag.grid, left_bag.grid.stacks[0])
	loot_ui.close()
	player.health.current -= 20
	loot_ui._on_menu(LootUI.MenuAction.USE)
	_check(not player.is_healing() and left_bag.grid.count_of("bandage") == 1, "closing the loot screen closes its right-click menu")
	# Touch (0.40.56, owner): a finger held still on an item, then lifted, opens its menu; a quick tap doesn't, a drag moves it.
	loot_ui.open_for(left_bag)
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	var lift := InputEventMouseButton.new()
	lift.button_index = MOUSE_BUTTON_LEFT
	var menus: Array[bool] = []
	for held: Array in [[0.1, 0.0], [LootUI.HOLD_TIME + 0.1, 0.0], [LootUI.HOLD_TIME + 0.1, 60.0]]:
		loot_ui.start_drag(left_bag.grid, left_bag.grid.stacks[0], Vector2.ZERO, 0)
		loot_ui._input(finger)
		loot_ui._hold_at += Vector2(held[1], 0)
		loot_ui._update_hold(held[0])
		loot_ui._input(lift)
		menus.append(loot_ui._menu.visible)
		loot_ui._close_menu()
		loot_ui._touching = false
	_check(menus == [false, true, false] and left_bag.grid.count_of("bandage") == 1 and loot_ui.drag_stack == null,
		"touch: holding an item still opens its options, a tap or a drag doesn't (%s)" % [menus])
	loot_ui.close()
	# Using the last thing in a bag: the bag goes, as when you take it.
	loot_ui.open_for(left_bag)
	loot_ui.open_menu(left_bag.grid, left_bag.grid.stacks[0])
	loot_ui._on_menu(LootUI.MenuAction.USE)
	_check(player.is_healing() and left_bag.is_queued_for_deletion() and loot_ui.container == null, "using the last thing in a bag: the bag goes")
	player.heal_time_left = 0.0
	player.health.current += 20
	loot_ui.close()
	await physics_frame
	# Pressing F to close the loot screen doesn't reopen it (F has to be let go first).
	var it := player.interactor
	loot_ui.open_for(null)
	await physics_frame
	var f_down := InputEventAction.new()
	f_down.action = "interact"
	f_down.pressed = true
	Input.action_press("interact")
	main.get_node("HUD")._input(f_down)  # the HUD closes the screen on the F press
	await physics_frame
	await physics_frame
	_check(not loot_ui.visible and not it.blocked, "F closes the loot screen")
	_check(it._open_needs_release, "holding the F that closed it can't open a container again")
	Input.action_release("interact")
	await physics_frame
	_check(not it._open_needs_release, "after letting go of F, F opens containers again")


func _section_attachments() -> void:
	# Attachments (0.15.1): slots on the gun, stats added, on and off from the inventory screen, kept in saves.
	var ak := ItemStack.new("ak")
	ak.attachments = {"mag": "ext_mag", "grip": "foregrip"}
	var stats := ItemDB.weapon_stats(ak)
	_check(int(stats["mag"]) == 45 and is_equal_approx(float(stats["recoil"]), 1.35 * 0.82), "extended mag + foregrip: 45 rounds, 18%% less kick")
	# Gun tiers (0.40.63, owner): a gun's colour is its tier, and the tier is the Ponta level that sells it.
	var sold := {}
	for entry: Array in Traders.stock("guns"):
		sold[entry[0]] = entry[2]
	var off_tier: Array = ItemDB.ITEMS.keys().filter(func(id: String) -> bool:
		return ItemDB.kind(id) == "weapon" and int(ItemDB.GUN_TIERS[ItemDB.item(id)["rarity"]][0]) != int(sold.get(id, 4)))
	_check(off_tier.is_empty() and ItemDB.gun_tier("smg") == "Tier 1 · Starter", "gun colours match their tiers (off: %s)" % [off_tier])
	# Attachment tiers (0.40.0): basic < good < best kick on the same gun; attachments never touch damage or fire rate;
	# a fully kitted Hound kicks less than a bare Reaper, but the Reaper still hits harder and fires faster.
	var tiered := ItemStack.new("ak")
	var kicks: Array[float] = []
	for grip: String in ["taped_grip", "foregrip", "tactical_grip"]:
		tiered.attachments = {"grip": grip}
		kicks.append(float(ItemDB.weapon_stats(tiered)["recoil"]))
	_check(kicks[0] > kicks[1] and kicks[1] > kicks[2] and kicks[0] < 1.35, "grip tiers: each better than the last (%s)" % [kicks])
	tiered.attachments = {"grip": "tactical_grip", "barrel": "heavy_suppressor", "mag": "drum_mag", "scope": "holo_sight"}
	var kitted := ItemDB.weapon_stats(tiered)
	var reaper := ItemDB.weapon_stats(ItemStack.new("reaper"))
	_check(int(kitted["damage"]) == 25 and int(kitted["rpm"]) == 550 and int(kitted["mag"]) == 60
		and float(kitted["recoil"]) < float(reaper["recoil"]) and int(reaper["damage"]) == 28 and int(reaper["rpm"]) > 600,
		"a kitted Hound kicks less than a bare Reaper, the Reaper still hits harder and faster")
	_check(ItemDB.has_suppressor(tiered) and not ItemDB.has_suppressor(ItemStack.new("ak"))
		and ItemDB.attachment_slot_for("shotgun", "full_choke") == "barrel" and ItemDB.attachment_slot_for("shotgun", "muzzle_brake") == "",
		"any suppressor counts as quiet; chokes stay on shotguns, brakes off them")
	for part: String in ItemDB.ITEMS:
		if ItemDB.kind(part) == "attachment":
			_check(int(ItemDB.item(part).get("tier", 0)) > 0 or part.begins_with("scope_"), "every attachment but scopes has a tier (%s)" % part)
			for stat: String in ItemDB.item(part).get("mult", {}):
				_check(not stat in ["damage", "rpm", "head"], "attachments never change damage or fire rate (%s)" % part)
	# 0.39.28 (owner): Best attachments are never sold, only found (bodies, the Bunker, Site Zero, the ship armory).
	for trader: String in Traders.LIST:
		for level: Dictionary in Traders.LIST[trader]["levels"]:
			for entry: Array in level["stock"]:
				_check(int(ItemDB.item(entry[0]).get("tier", 0)) != 3, "Best attachments are never sold (%s)" % entry[0])
	for best: String in ["tactical_grip", "heavy_suppressor", "full_choke", "drum_mag"]:
		_check(ItemDB.LOOT_TABLES["raider"].has(best) and ItemDB.LOOT_TABLES["pmc"].has(best) and ItemDB.PLACE_LOOT["LabCore"].has(best)
			and ItemDB.PLACE_LOOT["Bunker"].has(best) and ItemDB.PLACE_LOOT["ShipArmory"].has(best), "%s is found on bodies and in the best places" % best)
	var wasp := ItemStack.new("smg")
	var wasp_plain := int(ItemDB.weapon_stats(wasp)["mag"])
	wasp.attachments = {"mag": "ext_mag"}
	_check(wasp_plain == 25 and int(ItemDB.weapon_stats(wasp)["mag"]) == 35, "the Wasp holds 25, 35 with an extended mag (0.15.27)")
	_check(ItemDB.attachment_slot_for("pistol", "red_dot") == "sight" and ItemDB.attachment_slot_for("ak", "red_dot") == "scope"
		and ItemDB.attachment_slot_for("pistol", "foregrip") == "" and ItemDB.attachment_slot_for("ak", "scope_8x") == "",
		"attachments only go on the guns they fit")
	_check(ak.value() == ItemDB.value("ak") + ItemDB.value("ext_mag") + ItemDB.value("foregrip"), "a gun is worth more with its attachments")
	# Saves and network data keep them, and drop anything that isn't a real attachment for that gun.
	var copy := GridInventory.data_stack(GridInventory.stack_data(ak))
	_check(copy.attachments == ak.attachments, "attachments survive the network format")
	_check(Profile._read_stack(Profile._write_stack(ak)).attachments == ak.attachments, "attachments survive a save")
	var junk := GridInventory.data_stack(["ak", 1, 0, 0, false, 0, 0, {"scope": "medkit", "barrel": "choke", "mag": "ext_mag"}])
	_check(junk.attachments == {"mag": "ext_mag"}, "bad attachment data is ignored (%s)" % junk.attachments)
	# On the gun in your hands, from the pockets.
	var rifle := inv.equipped("primary")
	_check(rifle != null and rifle.id == "ak" and gun.weapon == rifle, "holding the AK")
	var old_mag := gun.mag_size
	var old_ads := gun.ads_time
	var part := ItemStack.new("ext_mag")
	var grid := GridInventory.new("Parts", 4, 2)
	grid.place(part)
	loot_ui.attach_from_grid(grid, part, rifle, null)
	_check(rifle.attachments.get("mag") == "ext_mag" and grid.stacks.is_empty(), "attach an extended mag from a grid")
	_check(gun.mag_size == roundi(old_mag * 1.5), "the gun in your hands takes the bigger mag (%d)" % gun.mag_size)
	var dot := ItemStack.new("red_dot", 1, 0, 0)
	grid.place(dot)
	loot_ui.attach_from_grid(grid, dot, rifle, null)
	_check(gun.ads_time < old_ads, "a red dot aims faster")
	_check(not gun.model.get_node("Art/Irons").visible, "a red dot replaces the iron sights on the gun (0.20.20)")
	var scope := ItemStack.new("scope_4x", 1, 1, 0)
	grid.place(scope)
	loot_ui.attach_from_grid(grid, scope, rifle, null)
	_check(rifle.attachments.get("scope") == "scope_4x" and grid.count_of("red_dot") == 1 and gun.ads_fov == 30.0,
		"a 4x scope replaces the red dot, which comes back to the grid")
	# Taking the mag off with more rounds loaded than the normal mag holds unloads the extra.
	rifle.loaded = 45
	var ammo_before := inv.count_of("rifle_ammo") + grid.count_of("rifle_ammo")
	loot_ui.detach(rifle, "mag", grid)
	_check(rifle.loaded == old_mag and gun.mag_size == old_mag, "mag off: back to %d rounds" % old_mag)
	_check(inv.count_of("rifle_ammo") + grid.count_of("rifle_ammo") == ammo_before + 15 and grid.count_of("ext_mag") == 1,
		"the 15 extra rounds and the mag come back")
	loot_ui.detach(rifle, "scope", grid)
	_check(rifle.attachments.is_empty() and gun.ads_time == old_ads, "all off: the gun is back to normal")
	_check(gun.model.get_node("Art/Irons").visible, "optic off: the iron sights are back")
	rifle.loaded = old_mag
	# The equipped gun's slot shows its attachment slots; clicking one takes that attachment off (0.15.17, owner).
	var slot_view := EquipSlotView.new("primary", inv, loot_ui, Vector2i(4, 2))
	main.add_child(slot_view)
	var dot_again := ItemStack.new("red_dot")
	grid.place(dot_again)
	loot_ui.attach_from_grid(grid, dot_again, rifle, null)
	var rects := slot_view._part_rects()
	_check(rects.map(func(r: Array) -> String: return r[0]) == ["scope", "barrel", "grip", "mag"], "the Hound's slot shows scope, barrel, grip and mag")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (rects[0][1] as Rect2).get_center()
	slot_view._gui_input(click)
	_check(rifle.attachments.is_empty() and inv.count_of("red_dot") + grid.count_of("red_dot") >= 1, "clicking the red dot's slot takes it off")
	inv.take("red_dot", inv.count_of("red_dot"))
	slot_view.free()
	# A wear change (a hit on the armor, a repair) shows on the armor's slot right away, not after moving it (0.36.32).
	var vest_view := EquipSlotView.new("armor", inv, loot_ui, Vector2i(2, 2))
	main.add_child(vest_view)
	var old_vest := inv.equipped("armor")
	var test_vest := ItemStack.new("armor_light")
	inv.equipment["armor"] = test_vest
	inv.equipment_changed.emit()
	inv.wear_armor(20)
	_check(vest_view._detail.text == "%d/%d" % [test_vest.durability, ItemDB.max_durability("armor_light")]
		and test_vest.durability < ItemDB.max_durability("armor_light"), "the armor slot shows the wear from a hit at once")
	test_vest.durability = ItemDB.max_durability("armor_light")
	inv.changed.emit()
	_check(vest_view._detail.text == "%d/%d" % [test_vest.durability, test_vest.durability], "and shows a repair at once")
	inv.equipment["armor"] = old_vest
	inv.equipment_changed.emit()
	vest_view.free()
	# Attachments on an AI's gun are found in raid, and stay found when taken off (0.17.13, owner); a bought part put
	# on a found gun doesn't.
	var looted := AILoadouts.dropped_gun("ak", ["scope_4x", "foregrip"], 0.0)
	looted.mark_found()
	var bench := GridInventory.new("Bench", 6, 4)
	bench.place(looted)
	loot_ui.detach(looted, "scope", bench)
	var off := _find_stack(bench.stacks, "scope_4x")
	_check(off != null and off.found, "a scope off a looted gun is found in raid")
	var bought := ItemStack.new("red_dot", 1, 5, 3)
	bench.place(bought)
	loot_ui.attach_from_grid(bench, bought, looted, bench)
	loot_ui.detach(looted, "scope", bench)
	_check(not _find_stack(bench.stacks, "red_dot").found, "a bought part put on a found gun comes off unfound")
	_check(GridInventory.data_stack(GridInventory.stack_data(looted)).found_parts == looted.found_parts
		and Profile._read_stack(Profile._write_stack(looted)).found_parts == ["grip"], "found attachments survive saves and the network")


func _section_new_guns() -> void:
	# The Guns update's guns (0.15.2): Wasp (SMG), Mauler (shotgun), Lancer (sniper), each with its own ammo.
	for id in ["smg", "shotgun", "sniper"]:
		var data := ItemDB.item(id)
		_check(ItemDB.kind(id) == "weapon" and ItemDB.kind(data["ammo"]) == "ammo" and data["slot"] == "primary", "%s is a primary gun with its own ammo" % data["name"])
	_check(ItemDB.item("smg")["ammo"] != ItemDB.item("pistol")["ammo"], "the SMG has its own ammo (owner)")
	_check(ceili(100.0 / ItemDB.item("sniper")["damage"]) == 2 and ItemDB.item("sniper")["damage"] * ItemDB.item("sniper")["head"] >= 100,
		"sniper: 2 body shots or 1 headshot")
	_check(is_equal_approx(ItemDB.falloff_mult(ItemDB.item("smg")["falloff"], 10.0), 1.0)
		and is_equal_approx(ItemDB.falloff_mult(ItemDB.item("smg")["falloff"], 60.0), 0.5), "SMG damage drops off past 10 m")
	_check(ItemDB.attachment_slot_for("sniper", "scope_8x") == "scope" and ItemDB.attachment_slot_for("shotgun", "choke") == "barrel"
		and ItemDB.attachment_slot_for("shotgun", "scope_4x") == "", "the 8x scope and choke go on their guns")
	# The second gun of each type (0.36.42, owner): Viper, Hornet, Brawler, Talon. Each takes its type's ammo, is sold by
	# Ponta, has its own model (held and first person, with hands) and its type's sounds.
	for pair: Array in [["viper", "pistol"], ["hornet", "smg"], ["brawler", "shotgun"], ["talon", "sniper"], ["mutt", "ak"], ["jolt", "pistol"]]:
		var id: String = pair[0]
		var data := ItemDB.item(id)
		var base := ItemDB.item(pair[1])
		_check(ItemDB.kind(id) == "weapon" and data["ammo"] == base["ammo"] and data["slot"] == base["slot"] and Traders.trader_for(id) == "guns"
			and GunViewModels.WEAPONS.get(data["model"], "") == id and HeldGun.MODELS.has(id) and AILoadouts.NET_GUNS.has(id)
			and GunSounds.base_key(id) == GunSounds.base_key(pair[1]) and GunSounds.shot(id) == GunSounds.shot(pair[1]),
			"%s: a %s with its ammo, sold by Ponta, its own model and its type's sounds" % [data["name"], base["name"]])
	_check(not ItemDB.item("brawler").has("cycle") and ItemDB.item("brawler")["rpm"] > ItemDB.item("shotgun")["rpm"] * 1.5
		and ItemDB.item("talon")["cycle"] == "bolt" and ItemDB.item("talon")["damage"] > ItemDB.item("sniper")["damage"], "the Brawler is semi-auto; the Talon is a bolt-action that hits harder than the Lancer")
	_check(ItemDB.attachment_slot_for("brawler", "choke") == "barrel" and ItemDB.attachment_slot_for("talon", "scope_8x") == "scope"
		and ItemDB.attachment_slot_for("talon", "suppressor") == "barrel" and ItemDB.attachment_slot_for("viper", "red_dot") == "sight",
		"the new guns take their type's attachments (the 8x on the Talon too)")
	# Hold the shotgun (the AK goes back after).
	var rifle := inv.unequip("primary")
	var shotgun := ItemStack.new("shotgun")
	shotgun.loaded = 6
	inv.equip("primary", shotgun)
	gun.select_slot("primary")
	_check(gun.weapon == shotgun and gun.pellets == 8 and gun.model.visible and gun.model.name == "ShotgunModel", "holding the Mauler (its own model)")
	gun.base_spread_deg = 0.0
	gun.hip_spread_deg = 0.0
	gun.moving_spread_deg = 0.0
	gun._flinch_spread = 0.0
	gun._bloom = 0.0
	player.teleport_to(dummy.global_position + Vector3(0, 0, 5))
	await _frames(3)
	_aim(dummy.global_position + Vector3(0, 1.0, 0))
	await physics_frame
	var before := dummy_health.current
	gun.shoot_once()
	var close := before - dummy_health.current
	_check(close >= 60 and gun.in_mag == 5, "a shotgun blast at 5 m does %d (most of 8 x 14)" % close)
	await create_timer(1.0).timeout
	player.teleport_to(dummy.global_position + Vector3(0, 0, 35))
	await _frames(3)
	_aim(dummy.global_position + Vector3(0, 1.0, 0))
	await physics_frame
	before = dummy_health.current
	gun.shoot_once()
	_check(before - dummy_health.current < close * 0.5, "at 35 m it does much less (%d)" % (before - dummy_health.current))
	# Shells load one at a time, and firing stops the loading.
	inv.add("shells", 10)
	gun.in_mag = 2
	gun.start_reload()
	await create_timer(gun.reload_time * 2.5).timeout
	_check(gun.in_mag == 4 and gun.is_reloading, "two shells loaded one at a time (%d)" % gun.in_mag)
	await create_timer(1.0).timeout
	gun.shoot_once()
	_check(not gun.is_reloading, "firing stops the loading")
	inv.take("shells", inv.count_of("shells"))
	inv.unequip("primary")
	inv.equip("primary", rifle)
	gun.select_slot("primary")
	_check(gun.weapon == rifle and gun.pellets == 1 and gun.load_one == false, "back to the AK")
	# Every gun's shots land where you aim, body and head (owner asked to check the new guns' hits, 0.15.17).
	var spare := inv.unequip("secondary")
	var old_max := dummy_health.max_health
	dummy_health.max_health = 100000
	dummy_health.current = 100000
	player.teleport_to(dummy.global_position + Vector3(0, 0, 8))
	await _frames(3)
	for id: String in ["pistol", "ak", "smg", "shotgun", "sniper", "viper", "hornet", "brawler", "talon", "mutt", "jolt"]:
		var test_gun := ItemStack.new(id)
		test_gun.loaded = 5
		var slot := ItemDB.equip_slot(id)
		var held := inv.unequip(slot)
		if id == "sniper":
			test_gun.attachments = {"scope": "scope_8x"}
		elif id == "talon":
			test_gun.attachments = {"scope": "scope_4x"}
		inv.equip(slot, test_gun)
		gun.select_slot(slot)
		await create_timer(0.5).timeout
		gun.base_spread_deg = 0.0
		gun.hip_spread_deg = 0.0
		gun.moving_spread_deg = 0.0
		gun.pellet_spread_deg = 0.0
		var results: Array[int] = []
		for height: float in [1.0, 1.65]:
			gun._flinch_spread = 0.0
			gun._bloom = 0.0
			_aim(dummy.global_position + Vector3(0, height, 0))
			await physics_frame
			var hp := dummy_health.current
			gun.shoot_once()
			results.append(hp - dummy_health.current)
			await create_timer(60.0 / gun.rounds_per_minute + 0.05).timeout
		var body := roundi(gun.damage * gun.pellets)
		var head := roundi(gun.damage * gun.headshot_multiplier * gun.pellets)
		_check(results == [body, head], "%s: body %d, head %d at 8 m (got %s)" % [ItemDB.display_name(id), body, head, str(results)])
		inv.unequip(slot)
		if held != null:
			inv.equip(slot, held)
	dummy_health.max_health = old_max
	dummy_health.current = old_max
	if spare != null:
		inv.equip("secondary", spare)
	gun.select_slot("primary")


func _section_ai_loadouts() -> void:
	# AI loadouts (0.15.5, owner's plan): scavs and Raiders roll a gun; it changes how they shoot and is what they drop.
	var seen := {}
	for i in 600:
		seen[AILoadouts.pick("scav")] = true
	_check(seen.size() == 4 and seen.has("ak") and seen.has("smg") and seen.has("shotgun") and seen.has("pistol"),
		"scavs carry AKs, SMGs, shotguns and pistols")
	# The new guns by map (0.38.1, owner): never on Frontlines scavs or Raiders, rare on AI PMCs, Riptide's AI and its
	# armory and lab loot; the Talon is found only in the lab core.
	var riptide := {}
	for i in 3000:
		riptide[AILoadouts.pick("deckhand")] = true
		riptide[AILoadouts.pick("trooper")] = true
	var new_guns := ["viper", "hornet", "brawler", "talon"]
	var deckhand := (load("res://scenes/deckhand.tscn") as PackedScene).instantiate()
	var trooper := (load("res://scenes/trooper.tscn") as PackedScene).instantiate()
	_check(riptide.has("viper") and riptide.has("hornet") and riptide.has("brawler")
		and new_guns.all(func(g: String) -> bool: return not AILoadouts.TABLES["scav"].has(g) and not AILoadouts.TABLES["raider"].has(g))
		and deckhand.get("loadout") == "deckhand" and trooper.get("loadout") == "trooper"
		and ItemDB.PLACE_LOOT["LabCore"].has("talon") and ItemDB.PLACE_LOOT["ShipArmory"].has("hornet")
		and new_guns.all(func(g: String) -> bool: return ItemDB.LOOT_TABLES.values().all(func(t: Dictionary) -> bool: return not t.has(g))),
		"the new guns: Riptide's AI and loot only, never Frontlines scavs, Raiders or plain containers")
	deckhand.free()
	trooper.free()
	# The second gun of a type (0.36.42) fights like its type, only its shot sounds different.
	var smg_ai := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	var hornet_ai := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	AILoadouts.apply_style(smg_ai, "smg")
	AILoadouts.apply_style(hornet_ai, "hornet")
	_check(hornet_ai.shot_damage == smg_ai.shot_damage and hornet_ai.burst_size == smg_ai.burst_size and hornet_ai.chase_range == smg_ai.chase_range
		and hornet_ai.shot_pitch < smg_ai.shot_pitch, "a Hornet AI fights like a Wasp AI, its shots a little deeper")
	smg_ai.free()
	hornet_ai.free()
	_check(AILoadouts.pick("sniper") == "sniper" and not AILoadouts.TABLES["raider"].has("pistol"), "sniper scavs carry the Lancer; Raiders no pistols")
	var probe := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	var base_damage := probe.shot_damage
	var base_range := probe.shoot_range
	AILoadouts.apply_style(probe, "shotgun")
	_check(probe.shot_damage > base_damage * 2 and probe.burst_size == 1 and probe.shoot_range < 25.0, "a shotgun AI hits hard, one shot at a time, only up close")
	var base_chase := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	_check(probe.chase_range == probe.shoot_range and probe.chase_cover_chance < base_chase.chase_cover_chance
		and probe.push_speed > base_chase.push_speed, "a shotgun AI rushes: chases from as far as it can hit, faster, hardly stops for cover")
	probe.free()
	probe = (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	AILoadouts.apply_style(probe, "smg")
	_check(probe.shot_damage < base_damage and probe.burst_size > 3 and probe.shoot_range < base_range, "an SMG AI fires longer bursts that hurt less")
	_check(probe.chase_range > base_chase.chase_range and probe.chase_range <= probe.shoot_range
		and probe.suppress_chance > base_chase.suppress_chance, "an SMG AI chases from farther and pins you down more")
	probe.free()
	probe = (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	AILoadouts.apply_style(probe, "pistol")
	_check(probe.chase_range < base_chase.chase_range and probe.chase_cover_chance > base_chase.chase_cover_chance,
		"a pistol AI is careful: chases only up close, takes cover more")
	probe.free()
	probe = (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	AILoadouts.apply_style(probe, "ak")
	_check(probe.chase_range == base_chase.chase_range and probe.shoot_range == base_range, "an AK AI fights as before")
	probe.free()
	base_chase.free()
	# Enemy shotguns (0.40.45, owner): Raiders, Troopers and AI PMCs hit for 50; scavs and Raijin's weak guards as before.
	for spec: Array in [["raider", 50], ["trooper", 50], ["pmc_ai", 50], ["scav", 33], ["deckhand", 33], ["guard_riptide", 40]]:
		for gun_id: String in ["shotgun", "brawler"]:
			var gunner := (load("res://scenes/%s.tscn" % spec[0]) as PackedScene).instantiate() as Scav
			AILoadouts.apply_style(gunner, gun_id)
			_check(gunner.shot_damage == spec[1], "%s with a %s hits for %d (%d)" % [spec[0], gun_id, spec[1], gunner.shot_damage])
			gunner.free()
	# Each gun's sound (0.15.12) and the gun sent to puppets online.
	probe = (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	probe.loadout = "shotgun"
	main.add_child(probe)
	_check(probe.carried_gun == "shotgun" and probe.shot_sound == GunSounds.shot("shotgun") and probe.shot_sound != GunSounds.DEFAULT_SHOT,
		"a shotgun AI sounds like the Mauler")
	probe.free()
	var all_guns := ["sniper"]
	for table: Dictionary in AILoadouts.TABLES.values():
		all_guns.append_array(table.keys())
	_check(all_guns.all(func(g: String) -> bool: return AILoadouts.NET_GUNS.has(g)), "every AI gun can be sent to puppets")
	_check(GunSounds.shot("smg") != GunSounds.shot("sniper") and GunSounds.shot("ak") == GunSounds.DEFAULT_SHOT
		and GunSounds.shot("pistol") == GunSounds.PISTOL_SHOT and GunSounds.PISTOL_SHOT != GunSounds.DEFAULT_SHOT,
		"the Wasp, Mauler, Lancer and Stinger have their own shots; the Hound keeps the original (0.30.0)")
	# Stat bars in the inventory (0.15.12).
	var hound := ItemStack.new("ak")
	var bare := GunStatBars.scores(ItemDB.weapon_stats(hound))
	hound.attachments = {"grip": "foregrip", "barrel": "suppressor", "scope": "scope_4x"}
	var dressed := GunStatBars.scores(ItemDB.weapon_stats(hound))
	_check(dressed[3] > bare[3] and dressed[5] > bare[5] and dressed[4] < bare[4] and dressed[0] == bare[0],
		"stat bars: a grip adds control, a suppressor quiet, a scope costs handling")
	var mauler := GunStatBars.scores(ItemDB.item("shotgun"))
	var lancer := GunStatBars.scores(ItemDB.item("sniper"))
	var wasp := GunStatBars.scores(ItemDB.item("smg"))
	_check(mauler[0] > bare[0] and lancer[2] > bare[2] and mauler[2] < wasp[2] and wasp[1] > bare[1] and lancer[3] < bare[3],
		"stat bars compare guns: Mauler hits hardest, Lancer reaches farthest, Wasp fires fastest")
	var choked := ItemStack.new("shotgun")
	choked.attachments = {"barrel": "choke"}
	_check(GunStatBars.scores(ItemDB.weapon_stats(choked))[2] > mauler[2], "a choke gives the Mauler more range")
	# A spawned one: its gun is what it drops.
	var scav := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	main.add_child(scav)
	scav.global_position = Vector3(30, 0.1, 30)
	await physics_frame
	_check(AILoadouts.TABLES["scav"].has(scav.weapon_drop) and scav.muzzle != null and scav.muzzle.is_inside_tree(), "a spawned scav rolls a gun (%s)" % scav.weapon_drop)
	scav.queue_free()
	var boss_gun := AILoadouts.dropped_gun("ak", ["scope_4x", "foregrip"], 0.0)
	_check(boss_gun.attachments == {"scope": "scope_4x", "grip": "foregrip"}, "Bon's AK drops with a scope and grip")
	var with_part := 0
	for i in 100:
		if not AILoadouts.dropped_gun("shotgun", [], 0.25).attachments.is_empty():
			with_part += 1
	_check(with_part > 8 and with_part < 45, "a Raider's dropped gun sometimes has an attachment (%d/100)" % with_part)


func _section_dropped_gun() -> void:
	# A gun dropped into a bag (a body's weapon, or dropping it yourself) keeps the rounds loaded in it.
	var pistol := ItemStack.new("pistol")
	pistol.loaded = 12
	var bag := LootContainer.spawn_bag(main, player.global_position + Vector3(3, 0, 0), "Dropped", [pistol])
	var in_bag := _find_stack(bag.grid.stacks, "pistol")
	_check(in_bag != null and in_bag.loaded == 12, "a gun dropped in a bag keeps its 12 loaded rounds (%s)" % (str(in_bag.loaded) if in_bag != null else "missing"))
	bag.queue_free()
	await _check_ground_items()


## Dropped items lie there as themselves, and the inventory lists the ones near you (0.40.91, owner).
func _check_ground_items() -> void:
	for id: String in ItemDB.ITEMS:
		if not GroundItemLook.has_model(id):
			_check(false, "%s has a model for lying on the ground (art_source/scripts/make_ground_items.py)" % id)
	var lying := func() -> Array: return RaidScope.nodes(main, GroundItem.GROUP).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	for old: Node in lying.call():
		old.queue_free()
	await physics_frame
	loot_ui.open_for(null)
	_check(loot_ui._other_panel.visible and loot_ui.ground.grid.is_empty(), "in a raid the inventory has an empty list of what's on the ground")
	var watch := ItemStack.new("gold_watch")
	watch.found = true
	for stack: ItemStack in [ItemStack.new("phone"), ItemStack.new("golden_toilet"), ItemStack.new("bandage", 3), watch]:
		loot_ui._drop_or_overflow(stack)
	var items: Array = lying.call()
	_check(items.size() == 4 and (items[0] as GroundItem).stack.id == "phone", "each thing you drop lies there as itself (%d)" % items.size())
	var apart := true
	for a: GroundItem in items:
		for b: GroundItem in items:
			apart = apart and (a == b or a.global_position.distance_to(b.global_position) > 0.3)
		apart = apart and a.global_position.distance_to(player.global_position) < GroundList.REACH
	_check(apart, "dropped things lie beside each other, all in reach (%s)" % [items.map(func(i: GroundItem) -> Vector3: return i.global_position - player.global_position)])
	loot_ui._look_at_ground()
	var list := loot_ui.ground.grid
	_check(list.stacks.size() == 4, "the inventory lists everything lying near you together (%d)" % list.stacks.size())
	# Taking some of a stack, then the rest; taking things into slots of your choice.
	var bandages := _find_stack(list.stacks, "bandage")
	var on_ground := loot_ui.ground.item_of(bandages)
	bandages.count -= 1
	list.changed.emit()
	_check(is_instance_valid(on_ground) and int(on_ground.synced[1]) == 2 and not on_ground.is_queued_for_deletion(), "taking one of a stack leaves the rest lying there")
	var had := inv.count_of("gold_watch")
	loot_ui.quick_move(list, watch)
	_check(inv.count_of("gold_watch") == had + 1 and watch.found and lying.call().size() == 3, "shift+click takes it off the ground, still found in raid")
	# Dragged from the inventory onto the list: it's dropped, and shows in the cell you let go on.
	var watch_grid: GridInventory = inv.grids().filter(func(g: GridInventory) -> bool: return g.stacks.has(watch))[0]
	loot_ui.move_stack(watch, watch_grid, list, Vector2i(5, 5), false)
	await process_frame
	_check(lying.call().size() == 4 and inv.count_of("gold_watch") == had and list.stacks.has(watch) and watch.x == 5 and watch.y == 5,
		"dragged onto the list, it's on the ground (%d, %d)" % [watch.x, watch.y])
	# Walking off and back.
	var home := player.global_position
	player.global_position += Vector3(0, 0, 8)
	loot_ui._look_at_ground()
	var away := list.stacks.size()
	player.global_position = home
	loot_ui._look_at_ground()
	_check(away == 0 and list.stacks.size() == 4 and lying.call().size() == 4, "walk away and the list empties, come back and it fills (%d, %d)" % [away, list.stacks.size()])
	# Under a container, and never mixed up with it.
	var crate := LootContainer.spawn_bag(main, player.global_position, "Test Bag", [["cpu", 1]])
	loot_ui.open_for(crate)
	_check(loot_ui._views.any(func(v: Control) -> bool: return v is GridView and (v as GridView).grid == list), "while you loot something, the ground is listed under it")
	loot_ui.open_for(null)
	crate.queue_free()
	var before := {}
	for stack in list.stacks:
		before[stack.id] = inv.count_of(stack.id) + stack.count
	loot_ui.take_all_from_ground()
	var got_all := true
	for stack_id: String in before:
		var left := list.stacks.reduce(func(n: int, s: ItemStack) -> int: return n + (s.count if s.id == stack_id else 0), 0) as int
		got_all = got_all and inv.count_of(stack_id) + left == before[stack_id]
	_check(got_all and list.stacks.size() < 4 and lying.call().size() == list.stacks.size(), "TAKE ALL takes what you have room for (%d left)" % list.stacks.size())
	# Someone else was quicker (online): what you took goes away again.
	for stack_id: String in ["phone", "gold_watch", "bandage"]:
		var extra: int = before.get(stack_id, 0) - (had if stack_id == "gold_watch" else 0)
		if stack_id != "gold_watch" and inv.count_of(stack_id) > 0:
			extra = mini(inv.count_of(stack_id), {"phone": 1, "bandage": 2}[stack_id])
		var now := inv.count_of(stack_id)
		loot_ui.ground.undo("Bag0", GroundItem.data_of(ItemStack.new(stack_id, extra)), [])
		_check(inv.count_of(stack_id) == now - extra, "a refused %s isn't kept" % stack_id)
	loot_ui.close()
	for item: Node in lying.call():
		item.queue_free()
	await physics_frame
	# A big pile (0.41.6): every thing goes where growing the list a row at a time would have put it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var quick := GridInventory.new("quick", GroundList.WIDTH, GroundList.HEIGHT)
	var slow := GridInventory.new("slow", GroundList.WIDTH, GroundList.HEIGHT)
	var ids := ItemDB.ITEMS.keys()
	var same := true
	for i in 60:
		var id: String = ids[rng.randi() % ids.size()]
		var spot := GroundList.free_spot(quick, id)
		var wanted := slow.find_spot(id)
		while wanted.is_empty():
			slow.height += 1
			wanted = slow.find_spot(id)
		same = same and spot == wanted
		quick.height = maxi(quick.height, spot[1] + ItemDB.rotated_size(id, spot[2]).y)
		for pair: Array in [[quick, spot], [slow, wanted]]:
			var stack := ItemStack.new(id)
			stack.set_spot(Vector2i(pair[1][0], pair[1][1]), pair[1][2])
			(pair[0] as GridInventory).stacks.append(stack)
	_check(same and quick.height == slow.height, "a big pile is listed where it always was (%d rows)" % quick.height)


func _section_heal() -> void:
	# Healing: H uses one bandage from a stack.
	var bandage := ItemDB.item("bandage")
	player.health.take_damage(30)
	var hurt_hp := player.health.current
	player.try_heal()
	_check(player.is_healing() and inv.count_of("bandage") == 6, "H starts healing and uses one bandage")
	await create_timer(float(bandage["use_time"]) + 0.4).timeout
	var heal_amount: int = bandage["heal"]
	_check(player.health.current == mini(hurt_hp + heal_amount, player.health.max_health), "bandage heals %d (hp %d -> %d)" % [heal_amount, hurt_hp, player.health.current])
	expected_value -= ItemDB.value("bandage")


func _section_meds() -> void:
	# Key 3 / the meds slot (owner): tap uses the med shown, hold switches it (Auto = best fit, like H).
	var saved := Profile.capture_inventory(inv)
	var hp := player.health.current
	for id in ["bandage", "medkit"]:
		inv.take(id, inv.count_of(id))
	inv.add("bandage", 1)
	inv.add("medkit", 1)
	player.health.current = player.health.max_health - 10
	# Hold 3 to switch meds (owner): Auto -> bandage -> medkit -> Auto, smallest first; a tap uses the pick.
	var meds_bar := HotbarHUD.new(player)
	root.add_child(meds_bar)
	var hold := Player.MEDS_HOLD_TIME + 0.1
	_check(inv.meds_choice == "" and meds_bar.slot_info(2).get("auto", false), "meds start on Auto (the slot shows the A)")
	player.meds_press()
	await create_timer(hold).timeout
	player.meds_release()
	_check(inv.meds_choice == "bandage" and not player.is_healing() and meds_bar._switch_text == "BANDAGE x1",
		"holding 3 switches to the bandage without using it (tape: %s)" % meds_bar._switch_text)
	player.meds_press()
	await create_timer(hold).timeout
	player.meds_release()
	_check(inv.meds_choice == "medkit" and meds_bar.slot_info(2).get("item") == "medkit" and not meds_bar.slot_info(2)["auto"],
		"holding 3 again switches to the medkit, and the slot shows it")
	# A touch on the meds slot is a tap of key 3: it uses the picked medkit even for a scratch.
	var at := meds_bar.get_global_transform_with_canvas() * meds_bar.slot_rect(2).get_center()
	var touch_was := [TouchInput.active, TouchInput.paused, TouchInput.screen_free]
	TouchInput.active = true
	TouchInput.screen_free = true
	for paused in [true, false]:   # (a tap through the pause menu does nothing)
		TouchInput.paused = paused
		for down in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.position = at
			touch.pressed = down
			meds_bar._input(touch)
		if paused:
			_check(not player.is_healing(), "the meds slot ignores taps while the pause menu is open")
	TouchInput.active = touch_was[0]
	TouchInput.paused = touch_was[1]
	TouchInput.screen_free = touch_was[2]
	_check(player.is_healing() and inv.count_of("medkit") == 0 and inv.count_of("bandage") == 1, "tapping the meds slot uses the picked medkit")
	player.heal_time_left = 0.0
	# Key 3 let go while the raid is paused (or the free camera has the view): the player never hears the release, and
	# the med used to keep switching for good after.
	inv.meds_choice = ""
	Input.action_press("hotbar_3")
	player.meds_press()
	Input.action_release("hotbar_3")
	await create_timer(hold + Player.MEDS_REPEAT_TIME).timeout
	_check(player._meds_held < 0.0 and inv.meds_choice == "", "key 3 let go unheard (paused): the med stops switching")
	# A med used out of a crate and cancelled comes to you: the crate may be shut (or, online, someone else's) by then.
	var med_box := GridInventory.new("Crate", 4, 3)
	med_box.add("medkit", 1)
	player.use_item(med_box, med_box.stacks[0])
	await create_timer(Player.HEAL_CANCEL_AFTER + 0.1).timeout
	player.cancel_heal()
	_check(not player.is_healing() and med_box.is_empty() and inv.count_of("medkit") == 1,
		"cancelling a med used out of a crate: you keep it, it doesn't go back in the crate")
	inv.take("medkit", 1)
	_check(inv.find_meds(10)[1].id == "bandage" and meds_bar.slot_info(2)["auto"], "out of the picked med: back to Auto (bandage)")
	# 0.38.7 (owner): painkillers (a quick small heal) and the trauma kit (heals everything, slowly)
	var pills := ItemDB.item("painkillers")
	var trauma := ItemDB.item("trauma_kit")
	_check(pills["kind"] == "heal" and pills["heal"] == 15 and is_equal_approx(pills["use_time"], 1.0) and pills["stack"] == 6
		and pills["value"] == 900 and WorldSounds.ITEMS.has("painkillers"), "painkillers heal 15 in 1 s, six to a stack, $900")
	_check(trauma["kind"] == "heal" and trauma["heal"] == 100 and is_equal_approx(trauma["use_time"], 7.0)
		and ItemDB.size("trauma_kit") == Vector2i(2, 2) and trauma["value"] == 5500, "the trauma kit heals 100 in 7 s, 2x2, $5,500")
	inv.add("painkillers", 1)
	_check(inv.find_meds(14)[1].id == "painkillers" and inv.med_types()[0] == "painkillers", "a scratch takes the painkillers (Auto)")
	inv.take("painkillers", 1)
	inv.meds_choice = ""
	meds_bar.queue_free()
	Profile.apply_inventory(inv, saved)
	player.health.current = hp


func _section_downed() -> void:
	# Downed (0.9.2, owner): in a squad 0 HP knocks you down; a bar drains 100 -> 0 over 30 s, hits take from it,
	# and at 0 you die. Solo you just die.
	var h := Health.new()
	root.add_child(h)
	h.can_go_down = func() -> bool: return true
	h.take_damage(150)
	_check(h.is_downed and not h.is_dead and h.current == 0 and h.down_hp == Health.DOWN_HP, "0 HP with a teammate up: downed (bar at 100), not dead")
	h.bleed(15.0)
	_check(is_equal_approx(h.down_hp, 50.0), "the downed bar drains 100 -> 0 in 30 s (50 after 15 s: %.1f)" % h.down_hp)
	h.take_damage(20)
	h.heal(50)
	_check(is_equal_approx(h.down_hp, 30.0) and h.current == 0 and not h.is_dead, "hits take from the downed bar; healing doesn't work while down")
	h.revive(30)
	_check(not h.is_downed and h.current == 30, "revived: back up at 30 HP")
	h.take_damage(30)
	h.take_damage(100)
	_check(h.is_dead and not h.is_downed, "shot to 0 on the downed bar: dead")
	h.queue_free()
	var bleeder := Health.new()
	root.add_child(bleeder)
	bleeder.can_go_down = func() -> bool: return true
	bleeder.take_damage(100)
	bleeder.bleed(29.0)
	var alive_at_29 := not bleeder.is_dead
	bleeder.bleed(1.1)
	_check(alive_at_29 and bleeder.is_dead, "nobody comes: dead after 30 s")
	bleeder.queue_free()
	var solo := Health.new()
	root.add_child(solo)
	solo.take_damage(100)
	_check(solo.is_dead and not solo.is_downed, "solo (nobody to revive you): 0 HP is dead, as before")
	solo.queue_free()

	# The player, with a stand-in teammate: down, crawling, hands off everything, scavs leave you alone, revive.
	player.squad_check = func() -> bool: return true
	var heals := inv.count_of("bandage")
	var mag_full := gun.in_mag
	var mag_was := maxi(gun.mag_size - 5, 0)
	gun.in_mag = mag_was
	inv.add(gun.ammo_id, 5)
	gun.start_reload()
	gun._reload_left = 0.3
	inv.take("bandage", 1)   # (halfway through one: you keep it, 0.40.56, owner)
	player._heal_item = "bandage"
	player._heal_grid = null
	player.heal_time_left = 1.0
	player.health.take_damage(9999)
	await physics_frame
	_check(player.downed and not player.is_dead and not player.controls_locked() and player.out_of_fight(), "the player is downed, not dead")
	player.try_heal()
	_check(not player.hands_free() and not player.knife.swing() and not player.is_healing() and inv.count_of("bandage") == heals and not gun.visible,
		"downed: no shooting (gun put away), knife or healing")
	var scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 6)) as Scav
	scav.shot_damage = 0
	await physics_frame
	_check(scav._pick_target() == null, "scavs ignore a downed player (owner)")
	scav.queue_free()
	Input.action_press("move_forward")
	await create_timer(1.0).timeout
	var crawl := player.horizontal_speed()
	Input.action_release("move_forward")
	_check(absf(crawl - player.walk_speed * 0.25) < 0.15, "downed players crawl at 1/4 walk speed (%.2f)" % crawl)
	await create_timer(0.5).timeout
	_check(player.head.position.y < 0.6, "the view drops to the ground (eyes at %.2f)" % player.head.position.y)
	_check(not gun.is_reloading and gun.in_mag == mag_was, "going down stops a reload (%d rounds in)" % gun.in_mag)
	gun.in_mag = mag_full
	inv.take(gun.ammo_id, 5)
	var hud: Node = main.get_node("HUD")
	_check(hud.downed_hud.revive_fraction() < 0.0 and hud.prompt_hud.current().is_empty(), "the downed bar shows; no revive bar until someone revives you")
	player.set_being_revived(true)
	await create_timer(1.0).timeout
	var shown: float = hud.downed_hud.revive_fraction()
	_check(shown > 0.1 and shown < 0.4, "a teammate holding F: the REVIVING bar fills over 5 s (%.2f after 1 s)" % shown)
	var bar_before := player.health.down_hp
	player.revive()
	await physics_frame
	_check(not player.downed and player.health.current == player.revive_health and player.hands_free() and gun.visible and bar_before < 98.0,
		"revived: back up at %d HP, gun out" % player.revive_health)
	player.squad_check = player.teammate_can_revive
	_check(not player.teammate_can_revive(), "offline there's no teammate (solo still dies at 0)")


func _section_extract() -> void:
	# Extraction: walk into an open extract and wait.
	var open_zone: ExtractZone = null
	var open_count := 0
	for zone in raid.get_extracts():
		if zone.is_open:
			open_count += 1
			open_zone = zone
	_check(open_count == raid.open_extract_count, "%d of 3 extracts are open" % open_count)
	# Near your spawn = closed for you (0.10.3); a small map fills in with the farthest ones.
	var picked := Raid.pick_open(raid.get_extracts(), player.global_position, 2)
	_check(picked.size() == 2, "two extracts open even when they're all near the spawn (test map)")
	# (what you carry is worth what it is now: the hits earlier wore the armor down, 0.14.0)
	expected_value = player.inventory.total_value()
	player.teleport_to(open_zone.global_position + Vector3(0, 0.2, 0))
	# (halfway through a bandage as the timer runs out: it comes home with you)
	await create_timer(open_zone.extract_time - 1.0).timeout
	player.health.current -= 20
	player.try_heal()
	player.heal_time_left = 60.0
	_check(player.is_healing() and player.inventory.total_value() < expected_value, "still healing as the extract timer runs out")
	await create_timer(2.0).timeout
	_check(raid.result == "extracted" and raid.extract_used == open_zone.extract_name, "standing in an open extract extracts (%s)" % raid.result)
	_check(raid.loot_value == expected_value, "extracted loot is counted (%s, expected %s)" % [ItemDB.money(raid.loot_value), ItemDB.money(expected_value)])
	_check(not raid.loot_summary.is_empty(), "end screen lists the loot")
	# (0.40.56, owner) the "Extract with $X" quests count what you gained, not the gear you brought.
	var worth := OnlineProfile.worth(Profile.capture_inventory(player.inventory))
	raid._kit_worth = worth - 500
	var up := raid.gained()
	raid._kit_worth = worth + 500
	_check(up == 500 and raid.gained() == 0, "extract quests count what you gained in the raid (%d)" % up)
	_check(player.controls_locked(), "controls lock after extracting")
	# (out is out: a grenade or the end of a burst can't kill you on the end screen)
	var hp_out := player.health.current
	var late := Grenade.spawn(main, player.global_position + Vector3(0.5, 0.3, 0), Vector3.ZERO)
	late.explode()
	player.take_ai_hit(500, player.global_position + Vector3(0, 0, 5), false, 0)
	_check(player.health.current == hp_out and not player.is_dead, "nothing hurts you once you've extracted")
	var end_screen: RaidEndScreen = main.get_node("HUD").end_screen
	var shown := end_screen.summary()
	_check(end_screen.visible and shown["stamp"] == "EXTRACTED" and String(shown["value"]).begins_with("KEPT"),
		"the end screen stamps EXTRACTED and tags what you kept (%s, %s)" % [shown["stamp"], shown["value"]])
	# 0.40.7: the extract moment (fade, stamp drop, count-up), then it settles on the full value; loot as pictures.
	_check(end_screen.playing() and end_screen._value_shown < raid.loot_value, "the extract moment plays, the value counting up from 0")
	for i in 60:
		end_screen._process(0.1)
	_check(not end_screen.playing() and end_screen._value_shown == raid.loot_value and end_screen._panel.modulate.a == 1.0,
		"the moment ends on the full value (%d of %d)" % [end_screen._value_shown, raid.loot_value])
	_check(end_screen._loot_tiles.get_child_count() == mini(raid.loot_items.size(), RaidEndScreen.MOST_TILES) and raid.loot_items.size() > 0,
		"the loot shows as pictures (%d tiles, %d items)" % [end_screen._loot_tiles.get_child_count(), raid.loot_items.size()])
	# (0.40.39) the character card shows, and the panel fits a 720 px screen even online with a SPECTATE button.
	var spectate_was := end_screen._spectate.visible
	end_screen._spectate.visible = true
	var end_need := end_screen._panel.get_combined_minimum_size()
	end_screen._spectate.visible = spectate_was
	_check(end_screen._hero.visible and end_need.y <= 720.0 and end_need.x <= 1280.0,
		"the end screen shows who you raided as and fits 1280x720 (%s)" % end_need)


func _section_death() -> void:
	# In a squad: downed first; once nobody is left who could revive you (they went down too), you die.
	var teammate_up := [true]
	player.squad_check = func() -> bool: return teammate_up[0]
	player.inventory.secure.clear()
	player.inventory.secure.add("crystal")
	player.health.take_damage(9999)
	await _frames(3)
	_check(player.downed and not player.is_dead, "player goes down at 0 hp with a teammate up")
	teammate_up[0] = false
	await _frames(3)
	_check(player.is_dead and not player.downed, "player dies once nobody is left to revive them (both down)")
	# The death screen's lost loot leaves out the secure pocket, which comes home (owner, 0.14.19).
	var expected_lost := 0
	for stack in player.inventory.all_stacks():
		if not stack in player.inventory.secure.stacks:
			expected_lost += stack.value()
	var real_result := raid.result
	raid.result = "killed"
	raid._tally_loot()
	raid.result = real_result
	_check(raid.loot_value == expected_lost and raid.loot_summary.size() == player.inventory.all_stacks().size() - 1,
		"what you lost leaves out the secure pocket (%s)" % ItemDB.money(raid.loot_value))
	player.squad_check = player.teammate_can_revive


func _section_profile() -> void:
	# Profile: extracting saved what you carried; dying keeps only the secure pocket.
	var saved_equipment: Dictionary = Profile.loadout.get("equipment", {})
	_check(saved_equipment.has("primary"), "extracting keeps your equipment in the profile")
	var dead := Profile.death_loadout({"equipment": {"primary": {"id": "ak"}}, "pockets": [{"id": "beans"}],
		"secure": [{"id": "crystal", "count": 1, "x": 0, "y": 0}]})
	_check((dead["equipment"] as Dictionary).is_empty() and (dead["pockets"] as Array).is_empty() and (dead["secure"] as Array).size() == 1,
		"dying keeps only the secure pocket")

	# Save / load round trip.
	Profile.stash.add("gold_watch")
	var money_before := Profile.money
	Profile.save_profile()
	Profile.money = 0
	Profile.stash = GridInventory.new("Empty", 1, 1)
	Profile._loaded = false
	Profile.load_profile()
	_check(Profile.money == money_before and Profile.stash.count_of("gold_watch") == 1, "profile saves and loads (money + stash)")
	# (0.17.5, owner) New players start with $65,000 (0.25.6, was $50,000); a save from before keeps its own money and everything in it.
	_check(Profile.START_MONEY == 65000, "new players start with $65,000")
	var old_save := {"version": Profile.VERSION, "money": 1234, "stash_size": [8, 30], "saved_at": 50.0,
		"stash": [{"id": "gold_watch", "count": 1, "x": 0, "y": 0}],
		"loadout": {"equipment": {"primary": {"id": "ak", "count": 1, "loaded": 30}}, "pockets": [], "backpack": [], "secure": [], "hotbar": ["", "", ""]},
		"stats": {"raids": 7, "extracts": 3, "deaths": 4, "earned": 9000}, "trader_spent": {"guns": 500}}
	var current_file := FileAccess.get_file_as_string(Profile.PATH)
	var file := FileAccess.open(Profile.PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(old_save))
	file.close()
	Profile._loaded = false
	Profile.load_profile()
	_check(Profile.money == 1234 and Profile.stash.height == 30 and Profile.stash.count_of("gold_watch") == 1
		and Profile.loadout["equipment"].has("primary") and int(Profile.stats["raids"]) == 7,
		"an old save keeps its money, stash, loadout and stats (money %d)" % Profile.money)
	Profile.reset()
	_check(Profile.money == 65000, "a brand new profile gets $65,000")
	file = FileAccess.open(Profile.PATH, FileAccess.WRITE)
	file.store_string(current_file)
	file.close()
	Profile._loaded = false
	Profile.load_profile()
	_check(Profile.money == money_before, "back to the test's own save")
	# (0.17.5) One tab plays (TabLock); off the web nothing is shared, so the game always owns its saves.
	_check(TabLock.owns(), "off the web the game always plays and saves")
	# Web keeps a second copy in localStorage: loading takes whichever copy was saved last.
	var older := JSON.stringify({"version": Profile.VERSION, "saved_at": 100.0})
	var newer := JSON.stringify({"version": Profile.VERSION, "saved_at": 200.0})
	_check(Profile.newer_save(older, newer) == newer and Profile.newer_save(newer, older) == newer
		and Profile.newer_save("", older) == older and Profile.newer_save(older, "") == older
		and Profile.newer_save("{}", newer) == newer and Profile.newer_save(older, "{}") == older,
		"loading picks the newest of the file and web copies of the save")


## Loading guns in the stash, keeping the stash's scroll, and found-in-raid attachments (0.17.13, owner).
func _stash_tools(hideout: Node) -> void:
	var ui: LootUI = hideout.screen
	var stash: GridInventory = ui.stash
	var carried: Inventory = hideout.inventory
	# Load / unload a gun in the stash from the stash's rounds; dragging rounds onto a gun loads it too.
	var hound := ItemStack.new("ak")
	var spot := stash.find_spot("ak")
	hound.set_spot(Vector2i(spot[0], spot[1]), spot[2])
	stash.place(hound)
	stash.add("rifle_ammo", 50)
	var rounds_before := stash.count_of("rifle_ammo") + carried.count_of("rifle_ammo")
	var mag := int(ItemDB.weapon_stats(hound)["mag"])
	_check(ui.can_load(hound) and ui.load_gun(hound) == mag and hound.loaded == mag
		and stash.count_of("rifle_ammo") + carried.count_of("rifle_ammo") == rounds_before - mag, "load a gun in the stash (%d rounds)" % hound.loaded)
	_check(not ui.can_load(hound) and ui.unload_gun(hound, stash) and hound.loaded == 0
		and stash.count_of("rifle_ammo") + carried.count_of("rifle_ammo") == rounds_before, "unload it: the rounds come back")
	var loose := _find_stack(stash.stacks, "rifle_ammo")
	ui.load_gun(hound, loose, stash)
	_check(hound.loaded == mag, "rounds dropped onto a gun load it")
	ui.unload_gun(hound, stash)
	ui.open_menu(stash, hound)
	var entries: Array[String] = []
	for i in ui._menu.item_count:
		entries.append(ui._menu.get_item_text(i))
	ui._menu.hide()
	_check(entries.has("Load"), "a gun's menu in the stash offers Load (%s)" % ", ".join(entries))
	stash.remove(hound)
	_check(not loot_ui.can_load(ItemStack.new("ak")), "in a raid, loading is reloading (no Load in the menu)")
	# Re-laying the screen out (equipping, an attachment on your gun) keeps the stash where it was scrolled to.
	await process_frame
	var scroll := ui._stash_scroll
	scroll.scroll_vertical = 200
	await process_frame
	var scrolled := scroll.scroll_vertical
	ui._rebuild_layout()
	await process_frame
	await process_frame
	_check(scrolled > 0 and ui._stash_scroll.scroll_vertical == scrolled, "the stash stays scrolled after a rebuild (%d -> %d)" % [scrolled, ui._stash_scroll.scroll_vertical])


## Saved loadouts (0.21.2, owner): save what you carry; EQUIP takes it from the stash first and buys the rest, or
## buys everything new with BUY NEW.
func _saved_loadouts(hideout: Node) -> void:
	var carried: Inventory = hideout.inventory
	var stash := Profile.stash
	var bar := hideout.find_child("LoadoutsButton", true, false) as Button
	_check(bar != null and bar.get_parent().get_combined_minimum_size().x + 32.0 <= 1280.0,
		"the top bar with LOADOUTS fits the screen (%d px)" % (bar.get_parent().get_combined_minimum_size().x + 32.0))
	Profile.loadout_presets = []
	Profile.money = 1000000
	Loadouts.stow_all(stash, carried)
	stash.clear()
	_check(not hideout.save_loadout("Empty"), "nothing carried: nothing to save")
	var stinger := ItemStack.new("pistol")
	stinger.attachments = {"scope": "red_dot"} if ItemDB.attachment_slot_for("pistol", "red_dot") == "scope" else {}
	stinger.loaded = int(ItemDB.weapon_stats(stinger)["mag"])
	carried.equip("secondary", stinger)
	carried.equip("backpack", ItemStack.new("backpack_small"))
	carried.add("pistol_ammo", 30)
	carried.add("bandage", 1)
	_check(hideout.save_loadout("  Pistol run  ") and Profile.loadout_presets.size() == 1 and Profile.loadout_presets[0]["name"] == "Pistol run",
		"save what you carry as a loadout")
	var parts: int = stinger.attachments.size()
	# Everything back in the stash: EQUIP takes it all from there and costs nothing.
	Loadouts.stow_all(stash, carried)
	_check(carried.all_stacks().is_empty() and stash.count_of("pistol") == 1, "stowing puts what you carry in the stash")
	var plan: Dictionary = hideout.loadout_plan(0, false)
	_check(plan["cost"] == 0 and plan["bought"].is_empty() and plan["missing"].is_empty(), "the plan takes it all from the stash (%s)" % str(plan))
	var money: int = Profile.money
	_check(hideout.equip_loadout(0, false) and Profile.money == money and stash.stacks.is_empty(), "EQUIP from the stash costs nothing and empties it")
	var gun := carried.equipped("secondary")
	_check(gun != null and gun.attachments.size() == parts and gun.loaded == int(ItemDB.weapon_stats(gun)["mag"])
		and carried.equipped("backpack") != null and carried.count_of("pistol_ammo") == 30 and carried.count_of("bandage") == 1,
		"the loadout is back as saved: gun, parts, loaded rounds, backpack, ammo, bandage")
	# BUY NEW: everything new, what you carried goes to the stash.
	plan = hideout.loadout_plan(0, true)
	_check(plan["cost"] > 0 and plan["bought"].get("pistol", 0) == 1 and plan["bought"].get("pistol_ammo", 0) == 30 + gun.loaded,
		"BUY NEW prices every item, rounds in the gun too (%s)" % str(plan["bought"]))
	money = Profile.money
	_check(hideout.equip_loadout(0, true) and Profile.money == money - int(plan["cost"]) and stash.count_of("pistol") == 1
		and carried.equipped("secondary") != null and carried.equipped("secondary") != gun, "BUY NEW buys it all and the old kit goes to the stash")
	# Only what's missing is bought: lose the bandage from the stash.
	stash.take("bandage", 1)
	carried.take("bandage", 1)
	plan = hideout.loadout_plan(0, false)
	_check(plan["bought"].has("bandage") and not plan["bought"].has("pistol") and plan["bought"].get("pistol_ammo", 0) == 0,
		"only the missing bandage is bought; the gun, pack and rounds you carry are used again (%s)" % str(plan["bought"]))
	# Not enough money: nothing changes.
	Profile.money = 0
	var before := Profile.capture_inventory(carried)
	var stash_before := stash.stacks.size()
	_check(not hideout.equip_loadout(0, true) and Profile.capture_inventory(carried) == before and stash.stacks.size() == stash_before,
		"no money: EQUIP changes nothing")
	Profile.money = 1000000
	# Free kit items keep their mark when a loadout takes them from the stash.
	Loadouts.stow_all(stash, carried)
	stash.clear()
	stash.add("pistol_ammo", 60, ItemStack.FREE)
	hideout.equip_loadout(0, false)
	var ammo := carried.all_stacks().filter(func(st: ItemStack) -> bool: return st.id == "pistol_ammo")
	_check(not ammo.is_empty() and ammo.all(func(st: ItemStack) -> bool: return st.free), "free kit rounds stay free kit rounds in a loadout")
	# ...also the ones that were loaded in a free kit gun (they came out as plain rounds you could sell).
	Loadouts.stow_all(stash, carried)
	stash.clear()
	var free_gun := ItemStack.new("pistol")
	free_gun.free = true
	free_gun.loaded = 7
	stash.place(_spot_for(stash, free_gun))
	var full_mag: int = Profile.loadout_presets[0]["kit"]["equipment"]["secondary"]["loaded"]
	Profile.loadout_presets[0]["kit"]["equipment"]["secondary"]["loaded"] = 0
	hideout.equip_loadout(0, false)
	Profile.loadout_presets[0]["kit"]["equipment"]["secondary"]["loaded"] = full_mag
	var loose := (stash.stacks + carried.all_stacks()).filter(func(st: ItemStack) -> bool: return st.id == "pistol_ammo" and st.free)
	_check(not loose.is_empty(), "rounds out of a free kit gun stay free kit rounds in a loadout")
	# A job's reward that had no room goes into the stash as soon as there's some.
	Loadouts.stow_all(stash, carried)
	stash.clear()
	while not stash.find_spot("bandage").is_empty():
		stash.place(_spot_for(stash, ItemStack.new("bandage", ItemDB.max_stack("bandage"))))
	var jobs_done: Array = Profile.quests_done.duplicate()
	var taken_before: Array = Profile.rewards_taken.duplicate()
	Profile.quests_done.append("long_shot")
	hideout.save_now()
	var waited: bool = Quests.rewards_waiting().has("long_shot") and stash.count_of("scope_4x") == 0
	stash.clear()
	hideout.save_now()
	_check(waited and stash.count_of("scope_4x") == 1 and not Quests.rewards_waiting().has("long_shot"),
		"a reward that had no room arrives once you make some")
	Profile.quests_done.assign(jobs_done)
	Profile.rewards_taken.assign(taken_before)
	stash.clear()
	hideout.equip_loadout(0, true)
	# Loot-only items you don't have are left out, the rest is equipped.
	carried.add("gold_watch", 1)
	hideout.save_loadout("Watch")
	Loadouts.stow_all(stash, carried)
	stash.take("gold_watch", 1)
	plan = hideout.loadout_plan(1, false)
	_check(plan["missing"] == ["gold_watch"] and hideout.equip_loadout(1, false) and carried.equipped("secondary") != null
		and hideout._message_label.text.contains("left out"), "a loot-only item you don't have is left out (%s)" % hideout._message_label.text)
	# BUY NEW still takes from the stash what the traders don't sell you (0.21.3).
	Loadouts.stow_all(stash, carried)
	stash.add("gold_watch", 1)
	plan = hideout.loadout_plan(1, true)
	_check(plan["missing"].is_empty() and not plan["bought"].has("gold_watch") and plan["bought"].has("pistol"),
		"BUY NEW takes a loot-only item from the stash and buys the rest (%s)" % str(plan))
	# The panel: a row per loadout with EQUIP, the BUY NEW box, and the list is saved.
	hideout.open_loadouts()
	var equip := hideout._loadout_rows.find_child("Equip0", true, false) as Button
	_check(hideout._loadouts_panel.visible and equip != null and equip.text == "EQUIP" and hideout._buy_new_box != null, "the LOADOUTS panel lists saved loadouts with EQUIP")
	hideout._buy_new_box.button_pressed = true
	equip = hideout._loadout_rows.find_child("Equip0", true, false) as Button
	_check(Loadouts.buy_new and equip.text.begins_with("EQUIP $"), "ticking BUY NEW shows the price on EQUIP (%s)" % equip.text)
	hideout._buy_new_box.button_pressed = false
	hideout._loadouts_panel.visible = false
	Profile.save_profile()
	Profile.loadout_presets = []
	Profile._loaded = false
	Profile.load_profile()
	_check(Profile.loadout_presets.size() == 2 and Profile.loadout_presets[0]["name"] == "Pistol run", "saved loadouts are kept in the profile")
	hideout.delete_loadout(1)
	_check(Profile.loadout_presets.size() == 1, "delete a loadout")


func _section_hideout_world() -> void:
	# The walkable hideout (0.21.0): the game starts in it; walk to a station, E opens the hideout menu there.
	# The main screen (0.21.13): the game opens on it; PLAY goes to the walkable hideout.
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/title.tscn", "the game opens on the main screen")
	var title: TitleScreen = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	title.position = Vector3(0, -2000, 0)
	root.add_child(title)
	await process_frame
	var title_buttons: Array[String] = []
	for node: Node in title._main_box.find_children("*", "Button", true, false):
		if node is Button:
			title_buttons.append(String((node as Button).text))
	title_buttons.assign(title_buttons.filter(func(t: String) -> bool: return t != ""))   # (the cards' words are labels)
	_check(title_buttons.slice(1, 4) == ["OPTIONS", "PRIVACY", "CREDITS"] and title_buttons[0] == title._play_button.text,
		"main screen: PLAY, OPTIONS, PRIVACY, CREDITS %s" % str(title_buttons))
	# 0.40.11 (owner: load in instantly): no loading bar; PLAY is up straight away and the shaders build behind it
	# (headless: nothing to build). The load-times line knows the game is running and the raid is ready.
	_check(title.ready_to_play and title._play_button.visible and ShaderWarm.is_ready() and ShaderWarm.is_done()
		and ShaderWarm.progress() == 1.0 and StartupTimes.check() and StartupTimes.raid_progress() == 1.0
		and StartupTimes.line().contains("game files") and StartupTimes.line().contains("raid files"),
		"main screen: PLAY is up straight away, the load-times line has every part")
	ShaderWarm.skip_hideout()   # (nothing running headless: does nothing)
	# 0.41.58: PvE or PvP: a new player picks a card first; the pick is kept, and PvP ends at its sign-in in the hideout.
	_check(title._modes.visible == GameSettings.pvp_stash_on() and TitleScreen.account_wish == "",
		"main screen: the PvE and PvP cards show when PvP is on")
	var had_forced := GameSettings.pvp_stash_forced
	var had_mode := GameSettings.play_mode
	GameSettings.pvp_stash_forced = true
	GameSettings.play_mode = ""
	title._show_pick()
	_check(title._play_button.disabled and title._play_button.text == "PICK PvE OR PvP" and title.cards.size() == 2,
		"main screen: a new player picks PvE or PvP before PLAY")
	(title.cards[Profile.ONLINE] as ModeCard).pressed.emit()
	_check(not title._play_button.disabled and title._play_button.text == "PLAY PvP" and title.cards[Profile.ONLINE].button_pressed
		and not title.cards[Profile.SOLO].button_pressed, "main screen: the PvP card makes it PLAY PvP")
	(title.cards[Profile.SOLO] as ModeCard).pressed.emit()
	_check(title._play_button.text == "PLAY PvE" and title.cards[Profile.SOLO].button_pressed and not title.cards[Profile.ONLINE].button_pressed
		and GameSettings.from_text(GameSettings.save_text()).get_value("online", "play_mode", "") == Profile.SOLO,
		"main screen: the PvE card switches it, and the pick is saved")
	GameSettings.pvp_stash_forced = had_forced
	GameSettings.set_play_mode(had_mode)
	# 0.21.15: the dusk town behind it fills the screen and drifts (0.21.20: in a shader, so it's smooth).
	var title_bg := title._background
	var screen := title.get_viewport().get_visible_rect().size
	var bg_from := title.drift_offset
	title._time = TitleScreen.DRIFT_SECONDS * 0.5
	title._drift()
	var window: Vector2 = (title_bg.material as ShaderMaterial).get_shader_parameter("window")
	_check(title_bg.size.x >= screen.x - 1 and title_bg.size.y >= screen.y - 1 and title.drift_offset.x > bg_from.x + 0.01
		and title.drift_offset.x + window.x <= 1.0 + 0.001 and window.x < 1.0, "main screen: the picture covers the screen and drifts")
	title._show_page("options")
	await process_frame
	_check(title.page_open() == "options" and title._page_body.get_child_count() >= 7, "OPTIONS shows the settings")
	title._show_page("privacy")
	await process_frame
	_check(title.page_open() == "privacy" and (title._page_body.get_child(-1) as Label).text.contains("No ads") and (title._page_body.get_child(-1) as Label).text.contains("DELETE PvP ACCOUNT"), "PRIVACY says what's kept, the PvP account and how to delete it")
	title._show_page("")
	_check(title.page_open() == "", "and CLOSE closes it")
	title.queue_free()
	await process_frame
	var world: Node3D = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	world.position = Vector3(0, -1000, 0)   # (well away from the raid's test map: same physics world)
	root.add_child(world)
	for i in 30:
		await physics_frame
	var walker: HideoutWalker = world.walker
	var spawn: Vector3 = (world.get_node("Level/Spawn") as Node3D).global_position
	_check(walker.is_on_floor() and walker.global_position.distance_to(spawn) < 0.3 and not world.menu_open(), "you start on your feet at the war table, walking (menu closed)")
	# Touch (0.29.10): the stick walks you round the hideout, a drag on the right turns you, MENU opens the menu.
	TouchInput.set_active(true)
	var htouch: HideoutTouch = world.touch
	await _frames(2)
	_check(htouch.visible and not Input.emulate_mouse_from_touch and world._menu_button.text == "MENU", "touch: the hideout's stick and look show")
	var hstick := Vector2(htouch.size.x * 0.15, htouch.size.y * 0.7)
	var hfrom := walker.global_position
	var hyaw := walker.rotation.y
	_touch_event(0, hstick, true)
	await _frames(1)
	_drag_event(0, hstick + Vector2(0, -80), Vector2(0, -80))
	var hlook := Vector2(htouch.size.x * 0.6, htouch.size.y * 0.4)
	_touch_event(1, hlook, true)
	await _frames(1)
	_drag_event(1, hlook + Vector2(40, 0), Vector2(40, 0))
	for i in 30:
		await physics_frame
	_check(walker.global_position.distance_to(hfrom) > 0.4 and absf(angle_difference(walker.rotation.y, hyaw)) > 0.05,
		"touch: the stick walks you and a drag turns you (%.2f m)" % walker.global_position.distance_to(hfrom))
	_touch_event(0, hstick, false)
	_touch_event(1, hlook, false)
	await _frames(3)
	_check(not Input.is_action_pressed("move_forward"), "touch: letting go stops")
	TouchInput.set_active(false)
	await _frames(2)
	_check(Input.emulate_mouse_from_touch, "touch off: back to normal clicks")
	walker.global_position = spawn
	walker.velocity = Vector3.ZERO
	for i in 10:
		await physics_frame
	var stations: Array = world.get_node("Level/Stations").get_children()
	var names: Array[String] = []
	for marker: Node3D in stations:
		names.append(String(marker.name))
	for want: String in ["guns", "meds", "supplies", "valuables", "ming", "stash", "wardrobe", "workbench", "war_table", "range", "darts", "radio", "lights", "jukebox", "sink", "garage"]:
		_check(names.has(want), "the hideout has a %s station" % want)
	# The garage (0.38.2): the truck is parked there showing only what's built; using it opens THE TRUCK.
	var garage: HideoutGarage = world.garage
	var pieces := garage.get_child(0).get_child_count() if garage.get_child_count() > 0 else 0
	Profile.truck.assign(["engine", "radio"])
	garage.refresh()
	await process_frame
	_check(pieces > 0 and garage.get_child(garage.get_child_count() - 1).get_child_count() > pieces,
		"the garage's truck shows the parts you've built")
	Profile.truck.clear()
	garage.refresh()
	world.open_menu("garage")
	_check(world.menu.current_screen() == "truck", "using the truck in the garage opens THE TRUCK")
	world.close_menu()
	# Every station stands on open floor: you can stand there without being pushed out or falling through.
	var bad: Array[String] = []
	for marker: Node3D in stations:
		walker.global_position = marker.global_position + Vector3.UP * 0.1
		walker.velocity = Vector3.ZERO
		for i in 10:
			await physics_frame
		var moved := Vector2(walker.global_position.x - marker.global_position.x, walker.global_position.z - marker.global_position.z).length()
		if moved > 0.3 or absf(walker.global_position.y - marker.global_position.y) > 0.2:
			bad.append("%s (moved %.2f m, y %.2f)" % [marker.name, moved, walker.global_position.y - marker.global_position.y])
	_check(bad.is_empty(), "every station stands on open floor %s" % str(bad))
	# Crouch and prone in the hideout (0.28.3, owner): the raid's keys, lower and slower; jump stands you up.
	walker.global_position = spawn + Vector3.UP * 0.05
	walker.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
	Input.action_press("crouch")
	await physics_frame
	await physics_frame
	Input.action_release("crouch")
	var crouched := walker.is_crouching and not walker.is_prone
	Input.action_press("prone")
	await physics_frame
	await physics_frame
	Input.action_release("prone")
	for i in 30:
		await physics_frame
	var prone_eye := walker.camera.position.y
	_check(crouched and walker.is_prone and prone_eye < 0.6, "you can crouch and go prone in the hideout (eye %.2f m)" % prone_eye)
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await physics_frame
	_check(not walker.is_prone and not walker.is_crouching, "and jump stands you back up")
	# The lounge (0.41.26): its sofas face the low table, and a body (0.35 m round) can walk from the war table round it,
	# to each sofa and on into every tunnel without a piece of furniture in the way.
	var glow := world.get_node("Level/Glow")
	var low_table: Vector3 = glow.stay_lit[0]
	var turned_away: Array[String] = []
	for k in range(27, 33):
		var sofa_seat: Node3D = world.get_node("Level/Seats/Seat%d" % k)
		var to_table := (low_table - sofa_seat.position) * Vector3(1, 0, 1)
		if to_table.length() > 4.0 or (-sofa_seat.basis.z).dot(to_table.normalized()) < 0.8:
			turned_away.append(str(k))
	_check(turned_away.is_empty() and glow.get_child_count() == 0, "the six sofa seats look at the low table %s, nothing drawn on a headless run" % str(turned_away))
	var hall_map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(hall_map, HideoutCrew.NAV.cell_size)
	NavigationServer3D.map_set_cell_height(hall_map, HideoutCrew.NAV.cell_height)
	NavigationServer3D.map_set_active(hall_map, true)
	var hall_floor := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(hall_floor, hall_map)
	NavigationServer3D.region_set_navigation_mesh(hall_floor, HideoutCrew.NAV)
	NavigationServer3D.map_force_update(hall_map)
	var no_way: Array[String] = []
	var space := world.get_world_3d().direct_space_state
	var body_shape := SphereShape3D.new()
	body_shape.radius = 0.3
	var table_ring: Array[Vector3] = []
	for k in 8:
		table_ring.append(low_table * Vector3(1, 0, 1) + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 1.8)
	var ways: Array[Vector3] = [Vector3(-14, 0, 0), Vector3(14, 0, 0), Vector3(0, 0, 14.5), Vector3(9.2, 0, -9.2)]
	for to: Vector3 in table_ring + ways:
		var walk := NavigationServer3D.map_get_path(hall_map, spawn - world.global_position, to, true)
		var ends := Vector3.INF if walk.is_empty() else walk[-1] - to
		if Vector2(ends.x, ends.z).length() > 0.7:
			no_way.append("%s %.1f" % [to, Vector2(ends.x, ends.z).length()])
			continue
		for i in range(1, walk.size()):   # (a ball at knee height rolled along it: nothing solid the floor map missed)
			var roll := PhysicsShapeQueryParameters3D.new()
			roll.shape = body_shape
			roll.transform.origin = world.global_position + walk[i - 1] + Vector3.UP * 0.55
			roll.motion = walk[i] - walk[i - 1]
			roll.collision_mask = 1
			roll.exclude = [walker.get_rid()]
			if space.cast_motion(roll)[0] < 1.0:
				no_way.append("%s bumps at %s" % [to, walk[i - 1]])
				break
	NavigationServer3D.free_rid(hall_floor)
	NavigationServer3D.free_rid(hall_map)
	_check(no_way.is_empty(), "you can walk round the low table and on to every tunnel %s" % str(no_way))
	# (0.41.59) Nothing you can't see sticks out of the walls where a tunnel starts: a ball along each side, over the props.
	var unseen: Array[String] = []
	for row: Array in [["mess", Vector3(4.6, 2.7, 9.8), Vector3(0, 0, 6)], ["mess", Vector3(-4.6, 2.7, 9.8), Vector3(0, 0, 6)],
			["armory", Vector3(9.8, 2.7, 4.6), Vector3(4, 0, 0)], ["armory", Vector3(9.8, 2.7, -4.6), Vector3(4, 0, 0)],
			["market", Vector3(-9.8, 2.7, 4.6), Vector3(-4, 0, 0)], ["market", Vector3(-9.8, 2.7, -4.6), Vector3(-4, 0, 0)],
			["range", Vector3(2.6, 2.3, -11.3), Vector3(0, 0, -5)], ["range", Vector3(-2.6, 2.3, -11.3), Vector3(0, 0, -5)]]:
		var along := PhysicsShapeQueryParameters3D.new()
		along.shape = body_shape
		along.transform.origin = world.global_position + row[1]
		along.motion = row[2]
		along.collision_mask = 1
		if space.cast_motion(along)[0] < 1.0:
			unseen.append("%s from %s" % [row[0], row[1]])
	_check(unseen.is_empty(), "no invisible walls at the tunnels' mouths %s" % str(unseen))
	# The corner pillars (0.28.3, owner: "i wanna make sure we can get behind them"): open floor behind each.
	var behind_bad: Array[String] = []
	for p: Vector2 in [Vector2(7.4, 7.4), Vector2(-8.4, -9.4)]:
		var out := p + p.normalized() * 2.6
		walker.global_position = world.global_position + Vector3(out.x, 0.1, out.y)
		walker.velocity = Vector3.ZERO
		for i in 10:
			await physics_frame
		var at := Vector2(walker.global_position.x, walker.global_position.z) - Vector2(world.global_position.x, world.global_position.z)
		if at.distance_to(out) > 0.3:
			behind_bad.append(str(p))
	_check(behind_bad.is_empty(), "there's open floor behind the corner pillars %s" % str(behind_bad))
	# The top bunk (0.25.15, owner: "make sure we can jump on the top bunk"): walk at it from the aisle, jumping, up
	# the footlocker and the crates onto the mattress.
	walker.global_position = world.global_position + Vector3(0.9, 0.05, 29.6)
	walker.rotation = Vector3(0, -PI / 2, 0)   # (facing east, at the bunk with the steps)
	walker.velocity = Vector3.ZERO
	for i in 10:
		await physics_frame
	Input.action_press("move_forward")
	for i in 70:
		if walker.is_on_floor() and i % 10 == 0:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("jump")
	for i in 40:
		await physics_frame
	var on_bunk := walker.global_position - world.global_position
	_check(walker.is_on_floor() and absf(on_bunk.y - 1.71) < 0.05 and on_bunk.x > 2.5,
		"jump up the steps onto the top bunk (%s)" % on_bunk)
	# The hangout (0.25.17; 0.25.23: off the armory's end, down a sloping passage with stairs, 4.5 m below the hall):
	# walk from the stash's tunnel down into the den.
	var den: Vector3 = (world.get_node("Level/Hangout") as Node3D).global_position
	var stash_spot: Node3D = world.get_node("Level/Stations/stash")
	walker.global_position = Vector3(stash_spot.global_position.x + 3.0, world.global_position.y + 0.05, den.z)
	walker.rotation = Vector3(0.0, -PI / 2, 0.0)   # (facing east, along the armory to its end)
	walker.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
	Input.action_press("move_forward")
	for i in 900:
		await physics_frame
		if walker.global_position.x > den.x - 2.0:
			break
	Input.action_release("move_forward")
	for i in 20:
		await physics_frame
	_check(walker.global_position.x > den.x - 2.0 and walker.is_on_floor() and absf(walker.global_position.y - den.y) < 0.2,
		"walk from the armory down the passage into the hangout (%s, den at %s)" % [walker.global_position - world.global_position, den - world.global_position])
	# Its rooms (0.25.33): through the doorway north into the snack bar, and east into the booth room. (The den is
	# drawn turned: its north is the hideout's +x, its east +z.)
	for leg: Array in [[Vector3(den.x - 2.5, den.y + 0.05, den.z + 0.6), -PI / 2, Vector3(4.7, 0, 0), "the snack bar"],
			[Vector3(den.x, den.y + 0.05, den.z + 2.5), PI, Vector3(0, 0, 5.6), "the booth room"]]:
		walker.global_position = leg[0]
		walker.rotation = Vector3(0.0, leg[1], 0.0)
		walker.velocity = Vector3.ZERO
		for i in 5:
			await physics_frame
		Input.action_press("move_forward")
		var goal: Vector3 = den + leg[2]
		for i in 300:
			await physics_frame
			if (walker.global_position - goal).dot(leg[2].normalized()) > 0.0:
				break
		Input.action_release("move_forward")
		_check((walker.global_position - goal).dot(leg[2].normalized()) > 0.0, "walk through the hangout's doorway into %s (%s)"
			% [leg[3], walker.global_position - den])
	# Their sliding doors (0.25.34): open as you come up to them, shut again once you've gone.
	var doors := world.get_node("Level/Doors")
	_check(doors.data.size() == 27 and doors.is_open(1), "the booth room's sliding doors opened as you walked through")
	_check(doors._sounds.all(func(s: AudioStreamPlayer3D) -> bool: return s.bus == Hearing.world_bus()),
		"the hideout doors are on the World bus, not a missing SFX one (0.30.3)")
	walker.global_position = den + Vector3(-2.5, 0.05, 0.6)
	for i in 60:
		await physics_frame
	_check(doors.amount[0] == 0.0 and doors.amount[1] == 0.0, "and the hangout's doors slide shut behind you (%s)" % doors.amount)
	# The hidden door (0.25.35): the armory's end wall slides aside as you walk up, and back once you've gone.
	_check(doors.amount[2] == 0.0, "the hidden door at the armory's end is shut while you're down here")
	# The loft (0.25.35): up the stairs from the games room. (Plan south is the hideout's -x, its west -z.)
	walker.global_position = den + Vector3(-4.6, 0.05, -4.2)
	walker.rotation = Vector3(0.0, -PI / 2, 0.0)
	walker.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
	Input.action_press("move_forward")
	for i in 400:
		await physics_frame
		if walker.global_position.x > den.x + 3.4:
			break
	Input.action_release("move_forward")
	for i in 10:
		await physics_frame
	_check(walker.is_on_floor() and absf(walker.global_position.y - (den.y + 3.6)) < 0.1 and walker.global_position.x > den.x + 3.4,
		"walk up the stairs into the hangout's loft (%s)" % (walker.global_position - den))
	# (0.25.37, owner: "my head is going through walls and roofs"): a jump up there stops at the ceiling...
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	var jump_top := walker.global_position.y
	for i in 60:
		await physics_frame
		jump_top = maxf(jump_top, walker.global_position.y)
	_check(jump_top - den.y < 6.2 - 1.8 + 0.03, "a jump in the loft stops at its ceiling (feet up to %.2f)" % (jump_top - den.y))
	# ... and "i can sit on snack bar chairs from upstairs": nothing downstairs is in reach from up here.
	var toys_: HideoutToys = world.toys
	var tried := 0
	for node: Node in world.get_node("Level/Seats").get_children():
		var seat_at := (node as Node3D).global_position
		if seat_at.y > den.y + 1.5 or Vector2(seat_at.x - den.x, seat_at.z - den.z).length() > 12.0:
			continue
		walker.global_position = Vector3(seat_at.x, den.y + 3.65, seat_at.z)
		walker.velocity = Vector3.ZERO
		for i in 3:
			await physics_frame
		if walker.global_position.y < den.y + 3.0:
			continue                            # (over the stairwell)
		tried += 1
		_check(toys_.seat_in_reach() == null and world._station_in_reach() == null,
			"the seat under you downstairs (%s) is out of reach from the loft" % (seat_at - den))
	_check(tried >= 4, "checked the hangout's seats from the loft (%d)" % tried)
	# And back up the passage (owner, 0.25.34: "you get stuck on the stairs"): through the hidden door to the armory.
	walker.global_position = den + Vector3(-3.0, 0.05, 0.0)
	walker.rotation = Vector3(0.0, PI / 2, 0.0)
	walker.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
	var armory_end: float = stash_spot.global_position.x + 8.0
	Input.action_press("move_forward")
	var opened := false
	for i in 900:
		await physics_frame
		opened = opened or doors.is_open(2)
		if walker.global_position.x < armory_end:
			break
	Input.action_release("move_forward")
	_check(walker.global_position.x < armory_end and opened and absf(walker.global_position.y - world.global_position.y) < 0.1,
		"walk back up the passage stairs, the hidden door sliding open (%s, door %s, opened %s)" % [walker.global_position - world.global_position, doors.amount, opened])
	var guns: Node3D = world.get_node("Level/Stations/guns")
	walker.global_position = guns.global_position + Vector3.UP * 0.1
	walker.rotation = Vector3.ZERO   # (facing north, at the counter: the market's north side)
	for i in 3:
		await process_frame
	_check(world.station != null and world.station.name == "guns" and world._prompt.visible and world._prompt.key != "", "at Ponta's counter: USE shows (%s)" % (world.station.name if world.station else "nothing"))
	world.use_station()
	_check(world.menu_open() and walker.locked and world.menu._trader_tab == "guns", "USE opens the hideout menu on Ponta (guns)")
	# The trader's own screen (0.21.4, owner): stock as cards, buy and sell there, STASH & GEAR goes to the stash.
	var shop: TraderScreen = world.menu.trader_screen
	await process_frame
	_check(shop.visible and shop.trader == "guns" and shop._name.text == "PONTA" and shop._cards.get_child_count() >= 8,
		"walking up to a trader opens their own screen, stock as cards (%d)" % shop._cards.get_child_count())
	var money_before := Profile.money
	Profile.money = 1000000
	var stash_count: int = Profile.stash.stacks.size()
	((shop._cards.get_child(0) as Control).get_child(0).get_child(-1) as Button).pressed.emit()   # (the Stinger)
	await process_frame
	var bought := Profile.stash.stacks.size() == stash_count + 1 and shop.sellable().any(func(pair: Array) -> bool: return pair[1].id == "pistol")
	var sell_button: Button = null
	for row in shop._sell_rows.get_children():
		if row is HBoxContainer and ((row as HBoxContainer).get_child(1) as Label).text.begins_with(ItemDB.display_name("pistol")):
			sell_button = row.get_child(2) as Button
	var found_sell := sell_button != null
	if found_sell:
		sell_button.pressed.emit()
	await process_frame
	_check(bought and found_sell and Profile.stash.stacks.size() == stash_count and Profile.money < 1000000,
		"buy a card on the trader screen, then sell it back from the SELL list (%s)" % [[bought, found_sell, Profile.stash.stacks.size() - stash_count]])
	Profile.money = money_before
	(shop.find_child("StashButton", true, false) as Button).pressed.emit()
	_check(not shop.visible and world.menu_open(), "STASH & GEAR goes to the stash screen")
	_check(world.menu._top_row.get_child(0).name == "BackToHideout", "the way back to the hideout is first on the top bar")
	var top: HBoxContainer = world.menu._top_row
	_check((top.get_child(top.get_child_count() - 1) as Button).text == "START RAID", "START RAID is last on the top bar")
	var bar_order: Array[int] = []
	for part: Control in [world.menu._menu_button, world.menu._money_label, world.menu._shop_button, world.menu._traders_button,
			world.menu.character_button, world.menu._free_kit_button, world.menu._map_button, world.menu._raid_button]:
		bar_order.append(part.get_index())
	var in_order := bar_order.duplicate()
	in_order.sort()
	_check(bar_order == in_order, "the top bar: menu, money, shop, then traders and character, then the raid's buttons %s" % [bar_order])
	_check(world.menu.screen.find_child("Worth", true, false) != null, "the stash shows what it's worth")
	# Phones (0.21.10): every screen you'd walk to has a tab on the menu.
	var menu_node = world.menu
	_check(menu_node.phone_nav != null and menu_node.phone_nav.get_child_count() == 6, "the menu has phone tabs: gear, traders, characters, craft, shop, record")
	menu_node._show_phone_nav(true)
	var tabs_need: float = menu_node._top_row.get_combined_minimum_size().x + 32.0
	menu_node._show_phone_nav(false)
	_check(tabs_need <= 1280.0 and menu_node.character_button.visible, "the top bar fits with the phone tabs on it (%d px)" % tabs_need)
	menu_node.show_screen("wardrobe")
	_check(menu_node.current_screen() == "characters", "the wardrobe is the CHARACTERS screen (0.39)")
	menu_node.show_screen("record")
	await process_frame
	_check(menu_node.current_screen() == "record" and menu_node.record.find_child("Stats", true, false) != null and not menu_node.wardrobe.visible,
		"the RECORD tab shows your record")
	var no_picture := []   # (0.41.42: every quest's card has a picture that's really there)
	for id: String in Quests.LIST.keys() + Quests.DAILY.keys():
		var what := RecordScreen.picture_of(Quests.entry(id))
		var there: bool = {"map": ResourceLoader.exists(what[1]), "face": ResourceLoader.exists(RecordScreen.FACES % what[1]),
			"boss": ResourceLoader.exists(RecordScreen.BOSSES % what[1]), "item": ItemDB.ITEMS.has(what[1])}[what[0]]
		if not there:
			no_picture.append(id)
	_check(no_picture.is_empty() and menu_node.record.find_children("Job_*", "", true, false).size() == Quests.open_quests().size(),
		"every open quest has a card on it, and every quest a picture (%s)" % [no_picture])
	menu_node.show_screen("traders")
	_check(menu_node.current_screen() == "traders" and not menu_node.record.visible, "the TRADERS tab opens a trader's screen")
	# The characters (0.37.0): the first pick (VOSS, 0.38.3), then VEGA bought and played.
	menu_node.show_screen("characters")
	var chars: CharacterScreen = menu_node.character_screen
	Profile.characters = Characters.fresh()
	chars.look_at_character("voss")
	_check(chars._action.text.begins_with("CHOOSE"), "a new player chooses a starter on the CHARS tab")
	chars._on_action()
	_check(menu_node.current_screen() == "characters" and Profile.characters["selected"] == "voss" and Profile.characters["picked"]
		and Network.main.my_look.ends_with(Characters.net_tag(Profile.characters)), "the CHARS tab picks who you play (VOSS)")
	chars.look_at_character("sable")
	_check(chars._action.disabled and chars._status.text != "", "a locked character says what it needs (%s)" % chars._status.text)
	var money_chars := Profile.money
	Profile.money = Characters.STARTER_PRICE
	chars.look_at_character("vega")
	chars._on_action()
	_check(Profile.money == 0 and (Profile.characters["unlocked"] as Array).has("vega"), "the other starter is bought for $50,000")
	Profile.money = money_chars
	chars._on_action()
	# The skill tree (owner 2026-11-20: the points in their own menu): three branches from the bottom up.
	chars.open_tree()
	await process_frame
	var tree := chars.tree
	var tree_state := Profile.characters
	var tree_c := Characters.char_of(tree_state, "vega")
	tree_c["lvl_points"] = 5
	tree.refresh()
	var nodes_ok: bool = tree.visible and (tree._nodes["u0"] as Array).size() == Characters.UPSIDE_MAX \
		and not tree._nodes.has("d0") and (tree._nodes["p"] as Array).size() == 3 and tree._downsides.text.begins_with("DOWNSIDES")
	_check(nodes_ok and (tree._nodes["u0"][0] as Button).get_meta("state") == "next" and (tree._nodes["u0"][1] as Button).get_meta("state") == "locked"
		and (tree._nodes["p"][0] as Button).get_meta("state") == "owned", "the skill tree: 12 + 12 upside steps and the passive's 3 ranks; the downsides shown, not bought")
	tree.buy("u0", 2)
	_check(int(tree_c["spent"]["u0"]) == 0, "a branch is bought from the bottom up")
	tree.buy("u0", 0)
	tree.buy("u0", 1)
	tree.buy("p", 1)
	_check(int(tree_c["spent"]["u0"]) == 2 and int(tree_c["spent"]["p"]) == 1 and Characters.points_left(tree_state, "vega") == 0
		and (tree._nodes["u0"][1] as Button).get_meta("state") == "owned" and (tree._nodes["p"][2] as Button).get_meta("state") == "locked",
		"clicking the next node spends points (2 on the upside, 3 on a passive rank)")
	tree.close()
	_check(not tree.visible and chars.visible, "BACK goes back to the CHARACTERS screen")
	tree_c["lvl_points"] = 0
	Characters.reset_points(tree_state, "vega")
	menu_node.show_screen("gear")
	_check(menu_node.current_screen() == "gear" and Profile.characters["selected"] == "vega", "and GEAR goes back to the stash")
	# The mouse is never grabbed with the menu up (0.21.10).
	world.open_menu()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await process_frame
	_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and walker.locked, "the menu lets go of the mouse")
	world.close_menu()
	world.menu.screen.show_info(ItemStack.new("smg", 1))
	var stash_root: Control = world.menu.screen._center.get_child(0)
	_check(stash_root.get_combined_minimum_size().y <= 720.0 - world.menu.screen._center.offset_top,
		"the stash screen fits a 720 px tall screen with a gun's stat bars showing (%d px)" % stash_root.get_combined_minimum_size().y)
	# The wardrobe (0.21.6, owner: character select, operators plus customizing): every part matches the model, a
	# pick is worn and saved, and the look goes online as text.
	var look_before: Dictionary = Profile.look.duplicate()
	var pmc: Node3D = LootUI.CHARACTER_MODEL.instantiate()
	pmc.set_script(LootUI.PIXEL_MODEL_SCRIPT)
	var model_slots: Dictionary = (pmc as PixelModel).outfit_slots()
	var slots_match := model_slots.size() == Operators.SLOTS.size()
	for slot: String in Operators.SLOTS:
		var have: Array = model_slots.get(slot, {}).keys()
		var want: Array = (Operators.SLOTS[slot] as Array).duplicate()
		have.sort()
		want.sort()
		slots_match = slots_match and have == want
	pmc.free()
	_check(slots_match and Operators.LIST.all(func(o: Dictionary) -> bool: return Operators.clean(o["look"]) == o["look"]),
		"every wardrobe part and operator matches the PMC model's outfits")
	# 0.39 (owner): the wardrobe is the CHARACTERS screen: your character and its skins; the stash screen shows them.
	world.close_menu()
	walker.global_position = (world.get_node("Level/Stations/wardrobe") as Node3D).global_position + Vector3.UP * 0.1
	for i in 3:
		await process_frame
	world.use_station()
	var char_screen: CharacterScreen = world.menu.character_screen
	var playing := str(Profile.characters["selected"])
	char_screen.look_at_character(playing)
	var second_skin: String = Characters.SKINS[playing][1]
	char_screen.pick_skin(second_skin)
	var doll: Node = world.menu.screen._doll_view.model
	var preview: Node = char_screen.preview.model
	_check(world.menu.current_screen() == "characters" and Characters.skin_of(Profile.characters, playing) == second_skin
		and doll != null and doll.get_meta("who", "") == playing + "/" + second_skin and (doll as PixelModel).outfit.values().all(func(v) -> bool: return v == second_skin)
		and preview != null and preview.get_meta("who", "") == playing + "/" + second_skin
		and is_equal_approx((doll as Node3D).rotation.y, PI),
		"the wardrobe opens your character: a skin is worn, shown on the stash screen and in the preview")
	# (0.40.33) the showroom: the picture is the little world's, it idles (turns and breathes), and every character's
	# page fits the screen (the words beside the picture don't push the columns wider or the button off the bottom).
	# (0.40.36, owner) it faces the front and stays put until dragged, and a drag turns it all the way round.
	var turned_from := (preview as Node3D).rotation.y
	for i in 10:
		await process_frame
	var still := absf((preview as Node3D).rotation.y - turned_from) < 0.0001 and is_equal_approx(turned_from, PI)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(PI / CharacterPreview.DRAG_TURN, 0)
	char_screen.preview._gui_input(drag)
	await process_frame
	var round := absf(angle_difference((preview as Node3D).rotation.y, 0.0)) < 0.01
	char_screen.preview.turn = 0.0
	_check(char_screen.preview.view.get_parent() == char_screen.preview and still and round,
		"the character's showroom faces the front, stays put, and turns when dragged")
	var too_big := []
	for id: String in Characters.LIST:
		char_screen.look_at_character(id)
		await process_frame   # (the last character's rows go at the end of the frame)
		var need := char_screen.get_child(1) as Control
		if need.get_combined_minimum_size().x > char_screen.size.x + 1 or need.get_combined_minimum_size().y > char_screen.size.y + 1:
			too_big.append("%s %s" % [id, need.get_combined_minimum_size()])
	char_screen.look_at_character(playing)
	_check(too_big.is_empty(), "every character's page fits the screen %s" % [too_big])
	# (0.40.38) the stash screen with the trader column still fits 720p without shrinking.
	var stash_need: Vector2 = world.menu.screen.fit_need()
	_check(stash_need.y <= 720.0 and stash_need.x <= 1280.0, "the stash screen fits 1280x720 (%s)" % stash_need)
	# (0.40.44, owner: the screen "changes size and throws everything off") no trader tab, backpack or long line of
	# item text resizes it.
	var menu_ui: LootUI = world.menu.screen
	var carried: Inventory = world.menu.inventory
	var worn := carried.equipped("backpack")
	var tab_before: String = world.menu._trader_tab
	var sizes := {}
	for trader: String in Traders.LIST:
		world.menu.open_trader(trader)
		await process_frame
		sizes[trader] = menu_ui.fit_need()
	for pack: String in ["backpack_small", "backpack_medium", "backpack_large", "backpack_raid"]:
		carried.equipment["backpack"] = null
		carried.backpack = null
		carried.equip("backpack", ItemStack.new(pack))
		await process_frame
		await process_frame
		sizes[pack] = menu_ui.fit_need()
	menu_ui.show_info(ItemStack.new("nine_file_3"))
	await process_frame
	sizes["long text"] = menu_ui.fit_need()
	var steady := sizes.values().all(func(s: Vector2) -> bool: return s == sizes.values()[0] and s.x <= 1280.0 and s.y <= 720.0)
	_check(steady, "the stash screen stays one size whatever it shows (%s)" % [sizes])
	menu_ui._say("")
	carried.equipment["backpack"] = null
	carried.backpack = null
	if worn != null:
		carried.equip("backpack", worn)
	world.menu.open_trader(tab_before)
	var traders_button := world.menu._traders_button as Button
	traders_button.pressed.emit()
	var traders_open: bool = world.menu.current_screen() == "traders"
	traders_button.pressed.emit()
	_check(traders_button.get_parent() == top and traders_open and world.menu.current_screen() == "gear", "TRADERS on the top bar opens and closes the traders screen")
	# (the bar at its fullest: the way back, the free kit, the longest map name)
	var kit: Button = world.menu._free_kit_button
	var kit_was := [kit.visible, kit.text]
	var raid_text: String = world.menu._raid_button.text
	kit.visible = true
	kit.text = "RAID WITH FREE KIT"
	world.menu._raid_button.text = "START RAID: FRONTLINES"
	await process_frame
	var bar_need := top.get_combined_minimum_size().x + 32.0
	_check(bar_need <= 1280.0, "the top bar fits 1280 wide at its fullest (%d)" % bar_need)
	kit.text = "TAKE FREE KIT"
	if world.menu.online_badge != null:
		var account: Button = world.menu._account_button
		var account_was := [account.visible, account.text]
		world.menu.online_badge.set_process(false)
		(world.menu.online_badge._title as Label).text = "NOT SIGNED IN"   # (its longest words)
		account.visible = true
		account.text = "ACCOUNT"
		await process_frame
		bar_need = top.get_combined_minimum_size().x + 32.0
		_check(bar_need <= 1280.0, "and in PvP with the account button (%d)" % bar_need)
		world.menu.online_badge.state = ""
		world.menu.online_badge.set_process(true)
		account.visible = account_was[0]
		account.text = account_was[1]
	kit.visible = kit_was[0]
	kit.text = kit_was[1]
	world.menu._raid_button.text = raid_text
	var sent := Network.main.my_look
	var who := Characters.character_of_look(sent, Operators.SLOTS.size())
	_check(who == [playing, second_skin] and sent.ends_with(Characters.net_tag(Profile.characters)),
		"your character and skin go online in your look's tag (%s)" % sent)
	_check(not char_screen._offer.visible, "no BUY card on a skin you own")
	for option: String in Characters.SKINS[playing]:   # (0.41.24: a shop skin tried on has BUY, which opens the shop at it)
		if WalletRules.skin_locked(playing, option, Characters.owned_skins()):
			char_screen.pick_skin(option)
			_check(char_screen._offer.visible and Characters.skin_of(Profile.characters, playing) != option, "a locked skin is only tried on, with a BUY card")
			var shop_was: Node = char_screen.hideout
			(char_screen.find_child("BuySkin", true, false) as Button).pressed.emit()
			_check(shop_was.shop_screen.visible and shop_was.shop_screen.tab == "skins", "BUY goes to the SHOP's skins")
			shop_was.show_screen("characters")
			break
	char_screen.pick_skin(Characters.SKINS[playing][0])
	world.menu.change_look(look_before)
	world.close_menu()
	world.open_menu("workbench")
	_check(world.menu.current_screen() == "craft", "using the workbench opens crafting (0.32.0)")
	world.close_menu()
	world.open_menu("guns")
	# The quests and stats boards (0.21.4, owner): out in the hall on their own, written with your quests and record.
	var quests_text: String = (world.boards["quests"] as Label3D).text if world.boards.has("quests") else ""
	var stats_text: String = (world.boards["stats"] as Label3D).text if world.boards.has("stats") else ""
	_check(quests_text.contains(String(Traders.LIST[HideoutWorld.quest_trader()]["name"]).to_upper()) and stats_text.begins_with("RAIDS"),
		"the quests board lists your quests, the stats board your record")
	world.close_menu()
	_check(not world.menu_open() and not walker.locked, "closing the menu goes back to walking")
	var tab := InputEventAction.new()
	tab.action = "inventory"
	tab.pressed = true
	world._unhandled_input(tab)
	_check(world.menu_open(), "Tab opens the menu")
	world._unhandled_input(tab)
	_check(not world.menu_open(), "Tab again closes it")
	# (0.41.55) It fades and slides in and out, but counts as open or closed at once, and only the open one takes clicks.
	world._menu_shown = 0.0
	world._place_menu()
	world.open_menu()
	world._move_menu(0.016)
	var coming: float = world._menu_shown
	var clicks: bool = world.menu.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED
	for i in 24:
		world._move_menu(0.016)
	var there: bool = world._menu_shown == 1.0 and world.menu.position.y == 0.0
	world.close_menu()
	world._move_menu(0.016)
	var going: bool = world._menu_layer.visible and world._menu_shown < 1.0 and not walker.locked \
		and world.menu.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED
	for i in 24:
		world._move_menu(0.016)
	_check(coming > 0.0 and coming < 0.5 and clicks and there and going and not world._menu_layer.visible,
		"the menu slides and fades in (%.2f after a frame) and out, clickable and closed right away" % coming)
	# TEMP playtest (0.35.29): the free camera works in the hideout too (F2), and the menu ends it.
	if FreeCam.playtest_anywhere:
		var f2 := InputEventAction.new()
		f2.action = "free_cam"
		f2.pressed = true
		world._unhandled_input(f2)
		await _frames(2)
		_check(world.free_cam.active and walker.locked and walker.get_viewport().get_camera_3d() == world.free_cam.camera,
			"hideout: F2 starts the free camera (you stand still)")
		world._unhandled_input(tab)
		await _frames(2)
		_check(not world.free_cam.active and world.menu_open() and walker.get_viewport().get_camera_3d() == walker.camera,
			"hideout: opening the menu ends the free camera")
		world.close_menu()
		world._unhandled_input(f2)
		world._unhandled_input(f2)
		_check(not world.free_cam.active and not walker.locked, "hideout: F2 again comes back")
	# Walking: forward from the spawn for a second, and the war table stops you.
	walker.global_position = spawn + Vector3.UP * 0.05
	walker.rotation = Vector3.ZERO
	Input.action_press("move_forward")
	for i in 60:
		await physics_frame
	Input.action_release("move_forward")
	var table: Vector3 = world.get_node("Level/Stations/war_table").global_position
	_check(walker.global_position.z < spawn.z - 1.0 and walker.global_position.z > table.z + 1.5, "you walk forward and the war table stops you (z %.1f)" % (walker.global_position.z - spawn.z))
	# The shooting range (0.21.1): borrow a gun, free ammo, hits reported; nothing saved.
	var loadout_before := JSON.stringify(Profile.loadout)
	var stash_before: int = Profile.stash.stacks.size()
	world.enter_range()
	var picker_guns: Node = world._picker.find_child("Guns", true, false)
	_check(world.in_range() and picker_guns.has_node("pistol") and not (picker_guns.get_node("pistol") as Button).disabled, "the range offers the guns Ponta sells you")
	world.pick_gun("pistol")
	for i in 10:
		await physics_frame
	var shooter: Player = world.shooter
	var held := shooter.inventory.equipped("secondary")
	_check(held != null and held.id == "pistol" and shooter.inventory.count_of("pistol_ammo") >= 40 and shooter.at_range, "a borrowed Stinger with free ammo")
	shooter.inventory.take("pistol_ammo", 1000)
	await process_frame
	await process_frame
	_check(shooter.inventory.count_of("pistol_ammo") >= 40, "range ammo tops itself up")
	var dummy: Node3D = world.get_node("Dummy10")
	dummy.get_node("Health").take_damage(17, shooter.global_position)
	await process_frame
	_check(world._last_hit.text.begins_with("17 damage") and world._last_hit.text.ends_with("m"), "hits on a target show the damage and distance (%s)" % world._last_hit.text)
	world.leave_range()
	await process_frame
	_check(not world.in_range() and world.shooter == null and walker.camera.current, "leaving the range puts you back on your feet")
	# A Ponta level claimed with the hideout already open unlocks its guns at the range (0.25.22, owner: the Hound
	# and Lancer stayed locked).
	var levels_before: Dictionary = Profile.trader_levels.duplicate()
	Profile.trader_levels["guns"] = 1
	world.enter_range()
	_check((picker_guns.get_node("ak") as Button).disabled and (picker_guns.get_node("sniper") as Button).disabled, "at Ponta level 1 the Hound and Lancer are locked at the range")
	world.leave_range()
	Profile.trader_levels["guns"] = Traders.max_level("guns")
	var use_g := InputEventKey.new()
	use_g.physical_keycode = KEY_G
	Keybinds.bind("interact", use_g)
	world.enter_range()
	_check(world._range_info.text.contains("G: change gun"), "the range names the use key you've set (%s)" % world._range_info.text)
	Keybinds.reset_all()
	# The war table's map left open doesn't wait over the next station's screen.
	world.open_menu()
	world.menu.open_map_select()
	world.close_menu()
	_check(not world.menu.map_select.visible, "leaving the hideout menu closes the war table's map")
	world.enter_range()
	_check(not (picker_guns.get_node("ak") as Button).disabled and not (picker_guns.get_node("sniper") as Button).disabled, "levelling Ponta up opens the Hound and Lancer at the range")
	world.pick_gun("sniper")
	await physics_frame
	var lancer: ItemStack = (world.shooter as Player).inventory.equipped("primary")
	_check(lancer != null and lancer.id == "sniper", "a borrowed Lancer in your hands")
	# Blown up by your own grenade at the range: back at the bench picking a gun, not left lying there dead.
	world.shooter.health.take_damage(5000)
	for i in 150:
		await process_frame
	var picking: bool = world.in_range() and world._picker.visible and world.shooter == null
	world.pick_gun("pistol")
	await physics_frame
	_check(picking and world.shooter != null and not world.shooter.is_dead, "dying at the range takes you back to its bench for a new gun")
	world.leave_range()
	await process_frame
	Profile.trader_levels = levels_before
	# Sound (0.30.2, owner: the hideout sounded like the ocean and had random noises): a steady bunker room tone.
	var ambience := world.get_node_or_null("Ambience") as Ambience
	_check(ambience != null and ambience.bunker, "the hideout has its own ambience (a steady bunker room tone)")
	_check(ambience._beds.size() == 3 and not ambience._room.playing and ambience._beds.all(func(b: AudioStreamPlayer) -> bool: return b.playing),
		"the hideout's room tone is three layered beds, not the raid's one short loop")
	var lens: Array[float] = []
	for b: AudioStreamPlayer in ambience._beds:
		lens.append(snappedf(b.stream.get_length(), 0.1))
	_check(lens[0] != lens[1] and lens[1] != lens[2] and lens[0] != lens[2], "...each a different length, so they don't line up")
	var kids_before := ambience.get_child_count()
	ambience._bunker(0.016)
	_check(ambience.get_child_count() == kids_before, "...and no random one-off noises")
	_check(ambience._bed_target.all(func(t: float) -> bool: return t <= db_to_linear(-29.0)), "...all of it quiet")
	_check(world.toys._radio.max_distance == 0.0, "the radio is heard all over the hideout")
	var walk_from := walker.global_position
	var most_steps := 0
	for yaw: float in [0.0, PI / 2.0, PI, -PI / 2.0]:   # (from the war table, the clearest way out)
		walker.global_position = spawn + Vector3.UP * 0.05
		walker.rotation = Vector3(0.0, yaw, 0.0)
		walker.velocity = Vector3.ZERO
		for i in 5:
			await physics_frame
		var steps_before: int = walker.steps_taken
		Input.action_press("move_forward")
		for i in 90:
			await physics_frame
		Input.action_release("move_forward")
		most_steps = maxi(most_steps, walker.steps_taken - steps_before)
	_check(most_steps >= 2, "walking round the hideout makes footsteps (%d in 1.5 s)" % most_steps)
	walker.global_position = walk_from
	walker.velocity = Vector3.ZERO
	for i in 3:
		await physics_frame
	_check(JSON.stringify(Profile.loadout) == loadout_before and Profile.stash.stacks.size() == stash_before, "the range changes nothing in your loadout or stash")
	# The toys (0.21.7): sit on the couch, darts, the radio, the bunks' lights.
	var toys: HideoutToys = world.toys
	var couch: Node3D = world.get_node("Level/Seats/Seat12")   # (the TV couch: PetPaths.SEATS has the same names)
	var by_couch := couch.global_position + Vector3(0, -couch.global_position.y + world.global_position.y + 0.05, -1.1)
	walker.global_position = by_couch
	walker.rotation = Vector3(0, PI, 0)   # (facing +z, at the couch)
	for i in 3:
		await physics_frame
	await process_frame
	_check(world.seat == couch and world._prompt.text.ends_with("Sit down"), "next to the couch: F to sit down (%s)" % world._prompt.text)
	world.use_station()
	await physics_frame
	var eye := walker.camera.global_position.y - couch.global_position.y
	_check(toys.seat == couch and walker.pinned and absf(eye - HideoutToys.SEATED_EYE) < 0.05 and walker.facing().x < -0.9, "sitting on the couch, eyes %.2f m over the seat, facing the TV" % eye)
	var use := InputEventAction.new()
	use.action = "interact"
	use.pressed = true
	world._unhandled_input(use)
	_check(toys.seat == null and not walker.pinned and walker.global_position.distance_to(by_couch) < 0.3, "F gets you up where you stood")
	# The radio, darts and light switch are used by looking at them (0.21.16, owner: their reach felt off).
	var aimed := {}
	for id: String in ["radio", "darts", "lights"]:
		var marker: Node3D = world.get_node("Level/Stations/" + id)
		var thing: Vector3 = world.get_node("Level").to_global(marker.get_meta("aim"))
		var stand := Vector3(marker.global_position.x, world.global_position.y + 0.05, marker.global_position.z)
		walker.global_position = stand
		var to := thing - walker.camera.global_position
		walker.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
		walker.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		for f in 2:
			await process_frame
		var looking: bool = world.station == marker
		walker.rotation.y += 0.6   # (looking off to one side of it)
		for f in 2:
			await process_frame
		var aside: bool = world.station == marker
		walker.rotation.y -= 0.6
		var far := true   # (no clear spot counts as a fail)
		for turn in [0.0, 0.5, -0.5]:   # 4 m back; a little to the side if furniture's there (the mess tables, 0.36.37)
			var off := thing + (stand - thing).normalized().rotated(Vector3.UP, turn) * 4.0
			off.y = stand.y
			walker.global_position = off
			for f in 2:
				await process_frame
			if Vector2(walker.global_position.x - off.x, walker.global_position.z - off.z).length() < 0.1:
				far = world.station == marker
				break
		aimed[id] = [looking, aside, far]
	walker.camera.rotation.x = 0.0
	_check(aimed.values().all(func(r: Array) -> bool: return r == [true, false, false]),
		"radio, darts and lights: in reach looking at them, not looking away or 4 m off %s" % str(aimed))
	# The gym's punching bag (0.36.39): stand at it, look at it, USE hits it (the boxer's checked with the crew).
	var bag_marker: Node3D = world.get_node("Level/Stations/bag")
	var bag_mid: Vector3 = world.get_node("Level").to_global(bag_marker.get_meta("aim"))
	walker.global_position = Vector3(bag_marker.global_position.x, world.global_position.y + 0.05, bag_marker.global_position.z)
	walker.velocity = Vector3.ZERO
	var to_bag := bag_mid - walker.camera.global_position
	walker.rotation = Vector3(0, atan2(-to_bag.x, -to_bag.z), 0)
	walker.camera.rotation.x = atan2(to_bag.y, Vector2(to_bag.x, to_bag.z).length())
	for f in 3:
		await physics_frame
	await process_frame
	var bag_hits: int = toys.bag.hits
	_check(world.station == bag_marker and world.station_label("bag") == "Hit the bag", "looking at the gym's bag: F hits it")
	world.use_station()
	_check(toys.bag.hits == bag_hits + 1, "USE lands a punch on the bag")
	walker.camera.rotation.x = 0.0
	# The washroom sink (0.34.12, owner: "water comes out when u press use button"): USE runs the tap, USE stops it.
	var sink: Node3D = world.get_node("Level/Stations/sink")
	walker.global_position = sink.global_position + Vector3.UP * 0.05
	walker.velocity = Vector3.ZERO
	for f in 3:
		await physics_frame
	await process_frame
	_check(world.station == sink and world._prompt.text.ends_with("Run the tap"),
		"at the washroom sink: F runs the tap (%s)" % world._prompt.text)
	world.use_station()
	await process_frame
	_check(world._life.tap_on and world.station_label("sink") == "Turn the tap off", "the tap runs")
	world.use_station()
	await process_frame
	_check(not world._life.tap_on and world.station_label("sink") == "Run the tap", "and USE again turns it off")
	var rings: PackedFloat32Array = world.get_node("Level/Dartboard").get_meta("rings")
	var one := Vector2(sin(deg_to_rad(18.0)), cos(deg_to_rad(18.0)))
	_check(DartsGame.score_at(Vector2.ZERO, rings) == [50, "BULL"] and DartsGame.score_at(Vector2(0, 0.1), rings) == [60, "T20"]
		and DartsGame.score_at(Vector2(0, 0.16), rings) == [40, "D20"] and DartsGame.score_at(Vector2(0, 0.05), rings) == [20, "20"]
		and DartsGame.score_at(one * 0.05, rings) == [1, "1"] and DartsGame.score_at(-one * 0.05, rings) == [19, "19"]
		and DartsGame.score_at(Vector2(0, -0.05), rings) == [3, "3"]
		and DartsGame.score_at(Vector2(0, 0.2), rings)[0] == 0, "dartboard scoring (bull, treble, double, wedges, off the board)")
	toys.start_darts()
	var game: DartsGame = toys.darts_game
	_check(toys.darts and game.mode == "" and game._picker.visible and game._picker.find_child("ming", true, false) != null,
		"at the line you pick practice or a trader to play")
	game.play("practice")
	var board: Node3D = world.get_node("Level/Dartboard")
	var to_board := board.global_position - walker.camera.global_position
	walker._pitch = 0.0
	walker.look(0.0, -atan2(to_board.y, Vector2(to_board.x, to_board.z).length()))
	walker.camera.rotation = Vector3(walker._pitch, 0, 0)
	game._dice.seed = 7
	game.throw_dart(DartsGame.SWEET)
	var spot_on: Array = game.turn_darts[0]
	game.throw_dart(0.15)
	var soft: Array = game.turn_darts[1]
	game.throw_dart(DartsGame.SWEET)
	_check(int(spot_on[0]) > 0 and int(game.turn_darts[2][0]) > 0, "a throw let go in the green lands where you aim (%s)" % str(spot_on))
	_check(int(soft[0]) == 0 or str(soft[1]) in ["3", "D3", "17", "19"], "too soft and it drops low (%s)" % str(soft))
	_check(DartsGame.best_round == game.turn_total(), "practice keeps your best three darts")
	game._next_turn()
	_check(game.turn_darts.is_empty() and game._thrown.is_empty(), "the darts come out for the next throw")
	# Against a trader: you throw three, then they do, three rounds.
	game.play("guns")
	for k in 3:
		game.throw_dart(DartsGame.SWEET)
	game._next_turn()
	_check(game.turn == "them", "then the trader throws")
	for i in 200:
		await process_frame
		if game.turn != "them":
			break
	_check(game.turn == "you" and game.round_no == 2 and game.your_total > 0, "after their three darts it's round 2 (you %d, them %d)" % [game.your_total, game.their_total])
	world._unhandled_input(use)
	_check(not toys.darts and not walker.pinned and not game.active, "F stops playing darts")
	toys.use("radio")
	_check(HideoutToys.radio_on and toys.radio_playing() and world.station_label("radio").ends_with("off"), "the radio switches on")
	toys.use("radio")
	_check(not HideoutToys.radio_on and not toys.radio_playing(), "and off again")
	toys.use("jukebox")
	_check(HideoutToys.jukebox_on and toys.jukebox_playing() and world.station_label("jukebox").ends_with("off"), "the hangout's jukebox switches on")
	toys.use("jukebox")
	_check(not HideoutToys.jukebox_on and not toys.jukebox_playing(), "and off again")
	walker.global_position = Vector3(0, world.global_position.y + 0.05, 28.4)
	toys.use("lights")
	for i in 60:
		await process_frame
	var env: Environment = toys.environment
	_check(not HideoutToys.lights_on and env.ambient_light_energy < 0.2 and toys._glows.visible,
		"lights off: the bunker goes dark, the fairy lights stay on (%.2f)" % env.ambient_light_energy)
	walker.global_position = spawn + Vector3.UP * 0.05
	for i in 60:
		await process_frame
	# (0.22.1, owner) the switch is for the whole bunker: still dark out in the hall.
	_check(env.ambient_light_energy < 0.2 and toys._glows.visible, "walk out to the hall: still dark (%.2f)" % env.ambient_light_energy)
	toys.use("lights")
	for i in 60:
		await process_frame
	_check(HideoutToys.lights_on and env.ambient_light_energy > 0.85, "lights on again: lit (%.2f)" % env.ambient_light_energy)
	# The war upstairs (lively hideout): never on its own on a headless run; a shell shakes the lamps, dims the lights
	# and drops grit off the roof by you, and none of it collides.
	var war: HideoutWar = world.war
	_check(war != null and not war.is_processing() and war.shells == 0, "no shells land on their own on a headless run")
	var lamp_spin: PackedVector2Array = war.lamps.spin.duplicate()
	war.shell()
	war._update_flicker(0.05)
	_check(war.falls.size() >= 1 and war.lamps.spin != lamp_spin and toys.flicker < 0.9
		and not war.find_children("*", "CollisionObject3D", true, false),
		"a shell up top: grit falls off the roof (%d), the lamps sway, the lights dip (%.2f), nothing collides" % [war.falls.size(), toys.flicker])
	war._flicker = 0.0
	war._update_flicker(0.05)
	# The crew (lively hideout): nobody on a headless run; shown, six of them at their spots, none collide, and you
	# can't sit on a seat one of them is on.
	var hcrew: HideoutCrew = world.crew
	_check(hcrew != null and hcrew.members.is_empty(), "no crew in the hideout on a headless run")
	var crew_level: Node3D = world.get_node("Level")
	hcrew = HideoutCrew.new()
	hcrew.set_meta(&"force_reacts", true)
	world.add_child(hcrew)
	hcrew.setup(crew_level, walker)
	for i in 5:
		await process_frame
	var crew_ids := hcrew.members.map(func(m: Dictionary) -> String: return m["id"])
	var crew_seat := crew_level.get_node("Seats/Seat0") as Node3D
	walker.global_position = crew_seat.global_position + crew_seat.global_basis.z * 0.4 - Vector3.UP * 0.4
	walker.rotation.y = crew_seat.global_rotation.y
	_check(crew_ids.size() == 14 and crew_ids.has("boxer") and hcrew.act_named("gym")["kind"] == "punch" and crew_ids.has("roam_a") and crew_ids.has("sleeper") and crew_ids.has("trader_guns") and crew_ids.has("trader_ming") and crew_ids.has("cook") and crew_ids.has("mechanic")
		and crew_seat.has_meta(&"taken") and toys.seat_in_reach() != crew_seat
		and not hcrew.find_children("*", "CollisionObject3D", true, false),
		"the crew and the five traders (%s), none collide, and their seats aren't yours to take" % ", ".join(crew_ids))
	# They get up and do other things (0.34.3): everything there is to do can be walked to from the den, and over five
	# minutes of the clock most of them have moved, nobody shares a spot, and the bed's never got two in it.
	await physics_frame
	await physics_frame
	var den_act := hcrew.act_named("den")
	var unreachable := hcrew.acts.filter(func(a: Dictionary) -> bool:
		var r := hcrew.route(den_act["at"], a["at"])
		return r.size() < 2 or r[r.size() - 1].distance_to(a["at"]) > 1.6).map(func(a: Dictionary) -> String: return a["name"])
	var crew_only := hcrew.members.filter(func(m: Dictionary) -> bool: return m.has("act"))
	var crew_starts := crew_only.map(func(m: Dictionary) -> Vector3: return (m["model"] as Node3D).position)
	var crew_moved := {}
	var shared := 0
	var walked_fast := 0.0
	var crew_miss := 0.0
	var crew_neck := 0.0
	var crew_kinds := {}
	var crew_worst := ""
	var crew_moved_most := 0.0
	# The traders (0.36.40, TraderIdle): their hands get where they're put (no arm waving in mid-air), they do more
	# than one thing, and their job comes up most.
	var traders := hcrew.members.filter(func(m: Dictionary) -> bool: return m.has("idle"))
	var trader_beats := {}
	var trader_work := 0
	var trader_miss := 0.0
	var trader_moved := 0.0
	for i in 1500:
		hcrew._process(0.2)
		for m: Dictionary in traders:
			var idle: TraderIdle = m["idle"]
			trader_beats[idle.trader + "/" + idle.beat] = true
			trader_work += 1 if idle.beat == "work" else 0
			for side: String in ["L", "R"]:
				var hand := idle.pose.joint("Elbow" + side).global_transform * Vector3(0, -BodyPose.REACH, 0)
				var miss := hand.distance_to(idle._clear[side + "_at"])   # (0.40.25: where it went, kept out of the chest)
				var moved := idle.model.to_local(idle._clear[side + "_at"]).distance_to(idle._hand_l if side == "L" else idle._hand_r)
				trader_moved = maxf(trader_moved, moved)
				trader_miss = maxf(trader_miss, miss)
		var on_spot := {}
		for k in crew_only.size():
			var m: Dictionary = crew_only[k]
			if m.has("hands") and i > 20:   # (0.40.17: hands where they're put, necks never wrung round)
				var clear: Dictionary = m["clear"]   # (0.40.25: where each hand went, kept out of the chest)
				var model: Node3D = m["model"]
				var off_l := HideoutCrew.hand_at(m, "L").distance_to(model.to_local(clear["L_at"]))
				var off_r := HideoutCrew.hand_at(m, "R").distance_to(model.to_local(clear["R_at"]))
				if maxf(off_l, off_r) > crew_miss:
					crew_miss = maxf(off_l, off_r)
					crew_worst = "%s %s" % [hcrew.doing(m).get("kind", ""), "L" if off_l > off_r else "R"]
				var put: Dictionary = m["hands"]
				crew_moved_most = maxf(crew_moved_most, maxf(model.to_local(clear["L_at"]).distance_to(put["l"]), model.to_local(clear["R_at"]).distance_to(put["r"])))
				crew_kinds[String(hcrew.doing(m).get("kind", ""))] = true
			crew_neck = maxf(crew_neck, absf(rad_to_deg((m["pose"] as BodyPose).joint("Neck").rotation.y)))
			var act: Dictionary = m["act"]
			if on_spot.has(act["name"]) or act["by"] != m:
				shared += 1
			on_spot[act["name"]] = true
			if (m["model"] as Node3D).position.distance_to(crew_starts[k]) > 3.0:
				crew_moved[m["id"]] = true
			walked_fast = maxf(walked_fast, (m["pose"] as BodyPose).speed)
	_check(den_act.size() > 0 and unreachable.is_empty() and crew_moved.size() >= 6 and shared == 0 and walked_fast >= 2.0,
		"the crew get up and do other things: all %d spots (%s) reachable from the den (not %s), %d of %d moved (%s), none shared a spot (%d), they walk at %.1f m/s" % [hcrew.acts.size(), ", ".join(hcrew.acts.map(func(a: Dictionary) -> String: return a["name"])), unreachable, crew_moved.size(), crew_only.size(), ", ".join(crew_moved.keys()), shared, walked_fast])
	var dodge := hcrew._room(walker.global_position + Vector3(0, 0, 0.5), walker.global_position + Vector3(0, 0, -3.0))
	var no_dodge := hcrew._room(walker.global_position + Vector3(3.0, 0, 0.5), walker.global_position + Vector3(3.0, 0, -3.0))
	_check(crew_miss < 0.05 and crew_moved_most < 0.45 and crew_kinds.size() >= 6 and crew_neck <= HideoutCrew.NECK_MOST + 0.5 and dodge.length() > 0.3 and no_dodge == Vector3.ZERO,
		"the crew's hands get where they're put (within %.3f m, worst %s; kept out of the chest, moved at most %.2f m; %d things: %s), heads turn at most %.0f°, and they step %.2f m aside for you (none when you're out of the way)" % [crew_miss, crew_worst, crew_moved_most, crew_kinds.size(), ", ".join(crew_kinds.keys()), crew_neck, dodge.length()])
	_check(traders.size() == 5 and trader_beats.size() >= 20 and trader_work > 1500 * 5 / 3 and trader_miss < 0.04 and trader_moved < 0.4,
		"the traders idle at their counters: hands within %.3f m of where they're put (kept out of the chest: moved at most %.2f m), %d things done between them, on their job %d%% of the time" % [trader_miss, trader_moved, trader_beats.size(), trader_work * 100 / (1500 * 5)])
	# (0.41.16) Names and talking.
	var unnamed := hcrew.members.filter(func(m: Dictionary) -> bool:
		return CrewTalk.name_of(m["id"]) == "" or (CrewTalk.LINES.get(m["id"], []) as Array).size() < 3)
	_check(unnamed.is_empty(), "everyone in the hideout has a name and lines")
	var chatty: Dictionary = hcrew.members.filter(func(m: Dictionary) -> bool: return m.has("act") and m["id"] == "roam_a")[0]
	var war_act := hcrew.act_named("war")
	hcrew._leave(chatty)
	chatty["path"] = PackedVector3Array()
	hcrew._arrive(chatty, war_act)
	chatty["settle"] = 1.0
	var chat_model: Node3D = chatty["model"]
	for m: Dictionary in hcrew.members:   # (the others out of the way: wherever chance put them, one could be nearer)
		if m.has("act") and not is_same(m, chatty):
			(m["model"] as Node3D).position += Vector3.DOWN * 40.0
	chat_model.position = war_act["at"]
	chat_model.rotation.y = war_act["turn"]
	walker.global_position = chat_model.global_position + Vector3(1.6, 0.0, 0.0)
	walker.rotation.y = PI / 2.0   # (facing -x: at them)
	for i in 20:   # (0.41.56: up from wherever chance had them, lying down or sat, before you look at them)
		hcrew._pose(chatty, 0.1)
	var found := hcrew.in_reach()
	var wait_before := float(chatty["wait"])
	var said := hcrew.talk(chatty)
	for i in 15:
		hcrew._process(0.1)
	var faces: float = (-chat_model.global_basis.z).dot((walker.global_position - chat_model.global_position).normalized())
	_check(is_same(found, chatty) and said[0] == "Rook" and said[1] in CrewTalk.LINES["roam_a"] and faces > 0.9
		and float(chatty["wait"]) == wait_before and chat_model.position.distance_to(war_act["at"]) < 0.01,
		"talking to %s: they say a line (%s), stand still and turn to you (%.2f)" % [said[0], said[1], faces])
	_check(hcrew.talk(chatty)[1] != said[1], "talk again: their next line")
	walker.global_position += Vector3(5.0, 0.0, 0.0)
	hcrew._process(0.1)
	_check(hcrew.talking.is_empty() and hcrew.in_reach().is_empty(), "walk off and they get back to it")
	var talk_box: TalkBox = world.talk_box
	talk_box.say("Rook", "Hello.")
	_check(talk_box.visible and talk_box.who.text == "Rook" and talk_box.line.text == "Hello.", "what they say shows in a text box")
	talk_box._process(TalkBox.SHOWN + 0.1)
	_check(not talk_box.visible, "and goes away by itself")
	# (0.41.46) Their words show only while you look at them: a trader's hello waits for you to look, goes when you look
	# away and is the same one when you look back.
	var own_crew: HideoutCrew = world.crew
	world.crew = hcrew
	var ponta: Node3D = hcrew.members.filter(func(m: Dictionary) -> bool: return m["id"] == "trader_guns")[0]["model"]
	var ponta_counter := crew_level.get_node("Stations/guns") as Node3D
	walker.global_position = ponta_counter.global_position
	walker.velocity = Vector3.ZERO
	var at_ponta := ponta.global_position - walker.global_position
	var toward := atan2(-at_ponta.x, -at_ponta.z)
	walker.camera.rotation.x = 0.0
	world.station = ponta_counter
	world._greeted = ""
	var box_seen: Array = []
	for turn: float in [1.3, 0.0, 1.3, 0.0]:
		walker.rotation.y = toward + turn
		walker.force_update_transform()
		world._greet()
		box_seen.append(talk_box.line.text if talk_box.visible else "")
	_check(box_seen[0] == "" and box_seen[1] in CrewTalk.LINES["trader_guns"] and box_seen[2] == "" and box_seen[3] == box_seen[1],
		"a trader's words show only while you look at them (%s)" % [box_seen])
	world.station = null
	walker.global_position += Vector3(0.0, 0.0, 12.0)
	world._greet()
	_check(world._greeted == "" and not talk_box.visible, "leave the counter: next time they say something new")
	# (0.41.55) USE does what you look at: someone sat beside a free seat, looked at and then the seat. Sat down there, it
	# talks to them while you look at them and gets you up when you don't.
	var barfly: Dictionary = hcrew.members.filter(func(m: Dictionary) -> bool: return m["id"] == "roam_b")[0]
	var bar_act := hcrew.act_named("bar_a")
	hcrew._leave(barfly)
	barfly["path"] = PackedVector3Array()
	(barfly["model"] as Node3D).position = bar_act["at"]
	(barfly["model"] as Node3D).rotation.y = bar_act["turn"]
	hcrew._arrive(barfly, bar_act)
	barfly["settle"] = 1.0
	for i in 20:
		hcrew._pose(barfly, 0.1)
	for m: Dictionary in hcrew.members:   # (the others out of the way again: chance can put one by the bar, and they'd be picked)
		if m.has("act") and not is_same(m, barfly) and (m["model"] as Node3D).position.y > -20.0:
			(m["model"] as Node3D).position += Vector3.DOWN * 40.0
	var stool := crew_level.get_node("Seats/Seat16") as Node3D
	var look_from := func(at: Vector3) -> void:
		var to: Vector3 = at - walker.camera.global_position
		walker.rotation.y = atan2(-to.x, -to.z)
		walker._pitch = 0.0
		walker.look(0.0, -atan2(to.y, Vector2(to.x, to.z).length()))
		walker.force_update_transform()
		world._process(0.0)
	var barfly_line := hcrew.body(barfly)
	var between := ((bar_act["seat"] as Node3D).global_position + stool.global_position) * 0.5
	walker.global_position = between + stool.global_basis.z * 0.9 - Vector3.UP * 0.7
	walker.force_update_transform()
	look_from.call(barfly_line[1])
	var picks: Array = [world._prompt.text]
	look_from.call(stool.global_position)
	picks.append(world._prompt.text)
	_check(picks[0] == "Talk to " + CrewTalk.name_of("roam_b") and world.seat == stool and picks[1] == "Sit down",
		"USE does what you look at: the one on the next stool, or the free stool (%s)" % [picks])
	world.use_station()
	walker.force_update_transform()
	look_from.call(barfly_line[1])
	picks = [world._prompt.text, world._up_prompt.text]
	world._unhandled_input(use)
	var still_sat := toys.seat == stool and talk_box.visible and is_same(hcrew.talking, barfly)
	look_from.call(barfly_line[1] + Vector3(0.0, 9.0, 0.0))
	picks.append(world._prompt.text)
	world._unhandled_input(use)
	_check(still_sat and picks == ["Talk to " + CrewTalk.name_of("roam_b"), "Get up", "Get up"] and toys.seat == null,
		"sat down: F talks to the one you look at, the prompt says how to get up, and looking away F gets you up (%s)" % [picks])
	hcrew.stop_talking()
	talk_box.hush()
	world.crew = own_crew
	# (0.41.46) They wander: the same walk goes different routes, some of them with a stop or two, always ending there.
	var wander: Dictionary = crew_only[0]
	(wander["model"] as Node3D).position = den_act["at"]
	var straight := hcrew.route(den_act["at"], war_act["at"])
	var routes := {}
	var astray := 0
	for i in 20:
		wander["halts"] = []
		var way := hcrew._round_by(wander, straight)
		routes[snappedf(HideoutCrew._left(way[0], way), 0.1)] = true
		astray += 1 if way[way.size() - 1].distance_to(straight[straight.size() - 1]) > 0.3 or (way.size() != straight.size() and (wander["halts"] as Array).is_empty()) else 0
	_check(routes.size() >= 6 and astray == 0, "the crew take different ways to the same place (%d of 20 walks, %d astray)" % [routes.size(), astray])
	# ...and the hidden door opens for them (owner: "they just walk through it").
	var secret := world.get_node("Level/Doors") as HideoutDoors
	walker.global_position = Vector3(0.0, 0.05, 3.0)
	for m: Dictionary in hcrew.members:
		(m["model"] as Node3D).position = Vector3(0.0, -40.0, 0.0)
	hcrew.set_process(false)
	for i in 80:
		await physics_frame
	var was_shut := secret.amount[2] == 0.0
	var visitor: Node3D = wander["model"]
	visitor.position = Vector3(31.0 - HideoutDoors.OPEN_NEAR - 0.3, 0.0, 0.0)
	var reached := 0.0
	for i in 60:
		visitor.position.x += HideoutCrew.WALK_SPEED / 60.0
		await physics_frame
		if visitor.position.x < 30.6:
			reached = secret.amount[2]
	_check(was_shut and reached > 0.6, "the hidden door slides open for the crew before they walk into it (%.2f open)" % reached)
	hcrew.queue_free()
	# (0.41.46) A knocked lamp takes its glow along, and it comes back to rest with it.
	var rig := Node3D.new()
	world.add_child(rig)
	var rig_lamps := (load("res://scripts/swing_lamps.gd") as GDScript).new() as Node3D
	rig_lamps.name = "Swings"
	rig_lamps.set(&"data", PackedFloat32Array([0.0, 3.0, 0.0, 1.0, 0.0]))
	var rig_glow := (load("res://scripts/hideout_glow.gd") as GDScript).new() as Node3D
	rig_glow.set(&"data", PackedFloat32Array([5.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1.9, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0]))
	for n: Node3D in [rig_lamps, rig_glow]:
		n.set_meta(&"force_reacts", true)
		rig.add_child(n)
	rig_lamps.call(&"knock", 0, Vector3(1.6, 0.0, 0.0))
	for i in 20:
		await physics_frame
	var bulb_now: Vector3 = rig_lamps.call(&"bulb_at", 0)
	var glow_now: Vector3 = rig_glow.get(&"at_now").get(1, Vector3.INF)
	_check(absf(bulb_now.x) > 0.1 and glow_now.distance_to(bulb_now) < 0.1 and not (rig_glow.get(&"at_now") as Dictionary).has(0),
		"a swinging lamp's glow goes with its bulb (%s, bulb %s)" % [glow_now, bulb_now])
	rig.queue_free()
	_check(HideoutDecor.sign_text("") == "YOUR ROOM" and HideoutDecor.sign_text("Dana") == "DANA'S ROOM", "your name is over your door")
	# The cat (lively hideout): none on a headless run; shown, it starts by the stove, walks round without leaving the
	# floor or going through walls, comes to USE when you're by it and facing it, purrs when petted, and never collides.
	var hcat: HideoutCat = world.cat
	_check(hcat != null and hcat.body == null and not hcat.in_reach() and not world.cat_near, "no cat in the hideout on a headless run")
	hcat = HideoutCat.new()
	hcat.set_meta(&"force_reacts", true)
	world.add_child(hcat)
	hcat.setup(crew_level, walker)
	var cat_home := hcat.position
	var cat_ok := true
	var cat_walks := 0
	for i in 40:   # (a lot of strolls, quickly: each one checked as it goes)
		hcat._start("sit", 0.0)
		if not hcat._wander():   # (strolls; its rounds are checked below)
			continue
		cat_walks += 1
		for f in 400:
			hcat._physics_process(0.05)
			if hcat.state != "walk":
				break
		var floor_y := hcat._floor_at(hcat.position)
		# (on a floor, anywhere from the den's, 4.5 m down, to the hall's: its strolls may take it down the den's stairs)
		cat_ok = cat_ok and is_finite(floor_y) and absf(floor_y - hcat.position.y) < 0.05 and hcat.position.y > -4.6 and hcat.position.y < 0.6
	_check(cat_ok and cat_walks > 5 and hcat.walked > 5.0 and cat_home.distance_to(crew_level.get_node("Life").get_meta(&"fire")) < 2.5,
		"the cat starts by the stove and walks round on the floor (%d strolls, %.1f m)" % [cat_walks, hcat.walked])
	# (0.41.18) Every pet from the SHOP on the cat's moves: all its joints, and its paws and belly on the floor.
	var pets_ok: Array[String] = []
	for pet: String in PetLooks.LOOKS:
		hcat.wear(pet)
		var level_ok := hcat.legs.size() == 4 and hcat.tail.size() == 4 and hcat.eyes_open != null and hcat.purr.stream != null
		for pose: String in ["walk", "sit", "loaf"]:
			hcat.state = pose
			hcat._phase = 0.0
			hcat._time = 0.0
			for i in 60:
				hcat._pose(0.1)
			# (Two whole strides and a breath at 30 frames a second: the lowest point of each frame, never one random moment.)
			var deepest := INF
			var highest := -INF
			for i in 66:
				hcat._time += 1.0 / 30.0
				if pose == "walk":
					hcat._phase += TAU * 2.0 / 66.0
				hcat._pose(1.0 / 30.0)
				var low := INF
				for part: MeshInstance3D in hcat.find_children("*", "MeshInstance3D", true, false):
					low = minf(low, (hcat.global_transform.affine_inverse() * part.global_transform * part.mesh.get_aabb()).position.y)
				deepest = minf(deepest, low)
				highest = maxf(highest, low)
			if deepest < -0.025 or highest > 0.025:
				level_ok = false
				print("  %s %s: lowest %.3f to %.3f" % [pet, pose, deepest, highest])
		if level_ok:
			pets_ok.append(pet)
	var flickers: Array[String] = []   # (0.41.46, owner: "glitched textures on the top of its ears")
	for pet: String in PetLooks.LOOKS:
		flickers.append_array(_same_faces(pet))
	_check(flickers.is_empty(), "no two boxes of a pet have a face in the same place (%s)" % ", ".join(flickers))
	_check(pets_ok.size() == PetLooks.LOOKS.size(), "every pet stands, sits and lies on the floor (%s)" % [pets_ok])
	hcat.wear(PetLooks.FREE)
	hcat._start("sit", 30.0)
	# (Back by the stove for the petting check: a stroll could end beside the sink, whose own prompt then wins.)
	hcat.position = cat_home
	walker.global_position = hcat.global_position + Vector3(0.0, 0.0, 1.2)
	walker.rotation.y = 0.0   # (facing -z: at the cat)
	var reach_facing := hcat.in_reach()
	walker.rotation.y = PI
	var reach_away := hcat.in_reach()
	walker.rotation.y = 0.0
	var headless_cat: HideoutCat = world.cat
	world.cat = hcat
	world._process(0.0)
	var cat_prompt: String = world._prompt.text
	_check(reach_facing and not reach_away and world.cat_near and cat_prompt.ends_with("Pet the cat"),
		"the cat: in reach facing it, not with your back to it, the prompt says pet it (%s)" % cat_prompt)
	world.use_station()
	hcat._physics_process(0.05)
	_check(hcat.pets == 1 and hcat.state == "petted" and hcat.purr.playing and not hcat.find_children("*", "CollisionObject3D", true, false),
		"USE pets the cat: it purrs, and it doesn't collide")
	world.cat = headless_cat
	# (0.41.16) Its rounds: every one of them can be walked, it gets to the end, and the ones ending up on something
	# hop up, stay off a seat someone takes, and come down again.
	hcat._find_places()
	var missing: Array[String] = []
	var done := 0
	for node: Node in crew_level.get_node("Seats").get_children():   # (the crew's just gone: their seats are free)
		node.remove_meta(&"taken") if node.has_meta(&"taken") else null
	for id: String in PetPaths.ROUNDS:
		if not hcat.perch.is_empty():
			(hcat.perch["marker"] as Node3D).remove_meta(&"cat") if hcat.perch["marker"] != null else null
			hcat.perch = {}
		hcat.position = hcat.home
		if not hcat.set_out(id):
			missing.append(id)
			continue
		var steps := 0
		while (hcat.state == "walk" or hcat.state == "hop" or not hcat._then.is_empty()) and steps < 6000:
			hcat._physics_process(0.05)
			steps += 1
		var want: String = PetPaths.ROUNDS[id][1]
		var up := String(PetPaths.ROUNDS[id][0][-1]).begins_with("perch:")
		if hcat.state == want and (not up or not hcat.perch.is_empty()):
			done += 1
		else:
			missing.append("%s (%s at %v)" % [id, hcat.state, hcat.position.snapped(Vector3.ONE * 0.1)])
	_check(done == PetPaths.ROUNDS.size() and hcat.places.size() >= 12 and hcat.perches.size() >= 5,
		"the cat's rounds: %d of %d walked to the end over %d places and %d perches (not %s)" % [done, PetPaths.ROUNDS.size(), hcat.places.size(), hcat.perches.size(), missing])
	hcat.position = hcat.home
	hcat.set_out("couch nap")
	var climbing := 0
	while hcat.state != "sleep" and climbing < 6000:
		hcat._physics_process(0.05)
		climbing += 1
	var sofa: Node3D = hcat.perch.get("marker")
	var sofa_top := hcat.position.y
	if sofa != null:
		sofa.set_meta(&"taken", true)
	for i in 30:
		hcat._physics_process(0.05)
	_check(sofa != null and sofa_top > 0.25 and hcat.perch.is_empty() and hcat.position.y < sofa_top - 0.2 and not sofa.has_meta(&"cat"),
		"the cat hops up on the couch (%.2f m) and down again when someone sits there (%.2f m)" % [sofa_top, hcat.position.y])
	if sofa != null:
		sofa.remove_meta(&"taken")
	hcat.queue_free()
	# The trophy case (lively hideout, 0.41.42): none on a headless run; shown, a new profile has every place dark, and
	# they fill from what the profile keeps.
	_check(world.trophies != null and world.trophies.cabinet == null, "no trophy case on a headless run")
	var saved_trophy_state := [Profile.stats.duplicate(), Profile.trader_levels.duplicate(), Profile.quests_done.duplicate(),
		Profile.quest_progress.duplicate(), Profile.bench_level, Profile.characters, Profile.expeditions]
	Profile.stats = Profile.DEFAULT_STATS.duplicate()
	Profile.trader_levels = {}
	Profile.quests_done.clear()
	Profile.quest_progress = {}
	Profile.bench_level = 1
	Profile.characters = Characters.fresh()
	Profile.expeditions = 0
	var shelf := HideoutTrophies.new()
	shelf.set_meta(&"force_reacts", true)
	world.add_child(shelf)
	shelf.setup(crew_level)
	shelf._seen = {}   # (what an earlier run looked at)
	var got := func() -> Array: return shelf.trophies.filter(func(t: Dictionary) -> bool: return t["tier"] > 0).map(func(t: Dictionary) -> String: return t["id"])
	var empty_count: int = got.call().size()
	var locked_node: Node3D = shelf.get_node("Case/boss_volt")
	var locked_eye := locked_node.global_position + locked_node.global_basis.z * 1.5 + Vector3.UP * 0.2
	var locked := shelf.looked_at(locked_eye, (locked_node.global_position + Vector3.UP * 0.14 - locked_eye).normalized())
	Profile.stats["raids"] = 12
	Profile.stats["extracts"] = 10
	Profile.stats["earned"] = 30000
	Profile.trader_levels = {"guns": 3}
	Profile.quests_done.assign(["big_game", "a", "b"])
	TrophyList.count_raid(Profile.stats, [["boss_volt", "ak", []], ["player", "ak", ["bloxov"]], ["scav", "ak", []]], 1, 5)
	shelf.refresh()
	var have: Array = got.call()
	var mask_node: Node3D = shelf.get_node("Case/boss_bon")
	var trophy_eye := mask_node.global_position + mask_node.global_basis.z * 1.5 + Vector3.UP * 0.2
	var is_new: bool = shelf._fresh.has("boss_bon")
	var seen := shelf.looked_at(trophy_eye, (mask_node.global_position + Vector3.UP * 0.14 - trophy_eye).normalized())
	_check(empty_count == 0 and locked.begins_with("Volt's cap  (not yet)") and shelf.trophies.size() == TrophyList.LIST.size()
		and have == ["boss_volt", "boss_bloxov", "boss_bon", "map_riptide", "dailies", "medal_0", "medal_1", "token_guns", "jar", "folders", "cash"],
		"the trophy case: nothing earned at first and a missing one says how (%s), then what this profile has done (%s)" % [locked, have])
	_check(is_new and not shelf._fresh.has("boss_bon") and seen.begins_with("Bon's hood"), "a new trophy lands once you look at it (%s)" % seen)
	var clear := true
	for look: Array in Decor.SPOTS["trophies"]:   # (every look you can pick for it)
		Profile.decor["trophies"] = look[0]
		shelf.refresh()
		clear = clear and shelf.look == look[0] and shelf.board_near(crew_level) and shelf.trophies.size() == TrophyList.LIST.size()
	Profile.decor.erase("trophies")
	_check(clear, "the trophy case stands clear of the walls and props in all its looks")
	# An expedition wipes trader levels, jobs and the bench, not the trophies (0.41.42).
	Profile.bench_level = Crafting.max_level()
	var before_trip := HostView.trophies()
	Profile.stats = TrophyList.keep({"stats": Profile.stats, "trader_levels": Profile.trader_levels, "quests_done": Profile.quests_done,
		"characters": Profile.characters, "bench_level": Profile.bench_level})
	Profile.trader_levels = {}
	Profile.quests_done.clear()
	Profile.bench_level = 1
	_check(HostView.trophies() == before_trip and int(before_trip["wrench"]) == 1, "an expedition keeps every trophy")
	_check(TrophyList.clean({"jar": 7, "cash": -4, "made_up": 9, "truck": "x"}).size() == TrophyList.LIST.size()
		and TrophyList.clean({"jar": 7})["jar"] == 7 and TrophyList.clean({"cash": -4})["cash"] == 0, "trophy counts from the network are cleaned")
	Profile.stats = saved_trophy_state[0]
	Profile.trader_levels = saved_trophy_state[1]
	Profile.quests_done.assign(saved_trophy_state[2])
	Profile.quest_progress = saved_trophy_state[3]
	Profile.bench_level = saved_trophy_state[4]
	Profile.characters = saved_trophy_state[5]
	Profile.expeditions = saved_trophy_state[6]
	shelf.queue_free()
	# Your corner (lively hideout): none on a headless run; a saved corner keeps only real spots and options; a locked
	# option can't be picked and shows the spot's first one; an unlocked one goes in, is saved with the profile (and
	# kept across the PvE/PvP switch like your look); by your bunk USE opens the picker; nothing collides.
	_check(world.decor != null and not world.decor.is_on() and not world.decor_near, "no decorated corner on a headless run")
	var saved_decor: Dictionary = Profile.decor.duplicate()
	var saved_raids := int(Profile.stats.get("raids", 0))
	var cleaned := Decor.clean({"poster": "nova", "flag": "nope", "sofa": "red", "rug": 3})
	Profile.decor = {}
	Profile.stats["raids"] = 0
	var locked_refused := not Decor.pick("poster", "nova") and Decor.showing("poster") == "bloxov"
	Profile.decor["poster"] = "nova"
	var locked_shows_first := Decor.showing("poster") == "bloxov"
	Profile.stats["raids"] = 5
	var picked_ok := Decor.pick("poster", "nova") and Decor.showing("poster") == "nova"
	var saved_has: bool = (JSON.parse_string(Profile.save_text()) as Dictionary).get("decor", {}).get("poster", "") == "nova"
	var corner := HideoutDecor.new()
	corner.set_meta(&"force_reacts", true)
	world.add_child(corner)
	corner.setup(crew_level, walker)
	_check(cleaned == {"poster": "nova"} and locked_refused and locked_shows_first and picked_ok and saved_has
		and corner.spots.size() == Decor.SPOTS.size() - 1 and corner.spots["poster"].get_child_count() > 2
		and not corner.find_children("*", "CollisionObject3D", true, false),
		"your corner: saves clean, locked options stay locked, an unlocked one goes up and is saved, nothing collides")
	var headless_decor: HideoutDecor = world.decor
	world.decor = corner
	walker.global_position = corner.global_transform * Vector3(-1.9, 0.0, 28.9)
	walker.rotation.y = PI * 0.5   # (facing -x: at the bunk)
	world._process(0.0)
	var corner_prompt: String = world._prompt.text
	world.use_station()
	var picker_opened: bool = world.decorating() and walker.locked
	world.decor_picker.show_spot("rug")
	world.decor_picker.pick("persian")   # (still locked: Supreme's level 2)
	var rug_locked := Decor.showing("rug") == "none"
	world.decor_picker.pick("olive")
	world.decor_picker.close()
	_check(corner_prompt.ends_with("Decorate your corner") and picker_opened and rug_locked and Decor.showing("rug") == "olive"
		and corner.spots["rug"].get_child_count() > 0 and not world.decorating(),
		"by your bunk USE opens the picker (%s); picking a rug puts it down; DONE closes it" % corner_prompt)
	world.decor = headless_decor
	corner.queue_free()
	Profile.decor = saved_decor
	Profile.stats["raids"] = saved_raids
	Profile.save_profile()
	world.queue_free()
	for i in 5:
		await process_frame


func _section_hideout() -> void:
	# Hideout: loadout, buying, selling, free kit.
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await process_frame
	var hideout_inv: Inventory = hideout.inventory
	_check(hideout_inv.equipped("primary") != null and hideout.screen.visible, "hideout shows your loadout and stash")
	var version: String = ProjectSettings.get_setting("application/config/version")
	_check(hideout._version_label.text == "v" + version, "hideout shows the version (%s)" % hideout._version_label.text)
	# 0.40.72 (owner: the SHOP apart from the game buttons): money and SHOP, the gap, then everything about playing.
	var top: Node = hideout._traders_button.get_parent()
	var gap_at := 0
	for item: Node in top.get_children():   # (the first of its two gaps since 0.41.24)
		if gap_at == 0 and item is Control and (item as Control).size_flags_horizontal == Control.SIZE_EXPAND_FILL:
			gap_at = item.get_index()
	_check(hideout._shop_button.get_index() < gap_at and hideout._traders_button.get_index() > gap_at
		and hideout._raid_button.get_index() > gap_at, "SHOP sits with the money, the game buttons across the gap")
	# 0.19.6 (Glow look, bigger cells): the inventory screen with the trader column still fits the 1280 px wide screen,
	# and a long name on a 1-cell tile ("Bandage") fits its tile instead of being cut off.
	var columns_width: float = hideout.screen._columns.get_combined_minimum_size().x
	_check(columns_width <= 1280.0, "the hideout's inventory columns fit the screen (%d px)" % columns_width)
	# 0.36.26 (owner: F11 cut the trader column off): wider than the window (a Raid Pack), the UI shrinks to fit.
	var fit_need: Vector2 = hideout.screen.fit_need()
	var shrink := LootUI.fit_factor(Vector2(1280, 720), fit_need + Vector2(96, 0))
	_check(LootUI.fit_factor(Vector2(1280, 720), Vector2(1000, 600)) == 1.0 and shrink < 1.0 and (fit_need.x + 96) * shrink <= 1280.0 + 0.01
		and fit_need.y * shrink <= 720.0, "a screen wider than the window shrinks just enough to fit (x%.2f)" % shrink)
	var bandage_tile := ItemTile.new(ItemStack.new("bandage"), Profile.stash, hideout.screen)
	var name_label: Label = bandage_tile._name_label
	var name_width := name_label.get_theme_font("font").get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		name_label.get_theme_font_size("font_size")).x
	_check(name_label.text == "Bandage" and name_width <= name_label.size.x, "a 1-cell tile's name fits (%d of %d px)" % [name_width, name_label.size.x])
	bandage_tile.free()
	hideout.go_online("  ", "Tester")
	_check(hideout._online_status.text.contains("address") and not Network.main.is_online(), "going online needs a server address")
	_check(hideout._online_panel != null and not hideout._online_box.visible and hideout.online_status() == "ONLINE", "the online panel starts offline")
	hideout._message("Sold Antique Vase for $1,200,000 and some more words so the message is long")
	_check(not hideout._message_label.clip_text and hideout._message_label.autowrap_mode != TextServer.AUTOWRAP_OFF, "long hideout messages aren't cut off")
	var money := Profile.money
	_check(hideout.buy("bandage", 1) and Profile.money == money - hideout.buy_price("bandage", 1) and Profile.stash.count_of("bandage") >= 1,
		"buy a bandage into the stash")
	money = Profile.money
	hideout.sell(Profile.stash, _find_stack(Profile.stash.stacks, "gold_watch"))
	_check(Profile.money == money + ItemDB.value("gold_watch") and Profile.stash.count_of("gold_watch") == 0, "sell a gold watch for full value")
	# What a gun is, before you buy it (0.18.8, owner): hovering (or tapping) a stock row shows its details.
	hideout.open_trader("guns")
	var gun_row: Control = null
	for row: Node in hideout._trader_rows.get_children():
		var labels := row.find_children("*", "Label", false, false)   # (after the item's picture)
		var label := labels[0] as Label if not labels.is_empty() else null
		if row is HBoxContainer and label != null and label.text == ItemDB.display_name("ak"):
			gun_row = row
	if gun_row != null:
		gun_row.mouse_entered.emit()
	_check(gun_row != null and gun_row.mouse_filter == Control.MOUSE_FILTER_STOP
		and hideout.screen._info_label.text.contains(ItemDB.display_name("ak"))
		and hideout.screen._info_detail.text.contains("damage") and hideout.screen._info_detail.text.contains("rpm")
		and hideout.screen._info_desc.text == ItemDB.description("ak"),
		"hovering a gun at the trader shows what it is before you buy it (%s)" % hideout.screen._info_detail.text)
	money = Profile.money
	hideout.buy("pistol", 1)
	var bought_pistol := _find_stack(Profile.stash.stacks, "pistol")
	_check(bought_pistol != null and Profile.money == money - hideout.buy_price("pistol", 1), "buy a pistol")
	money = Profile.money
	hideout.sell(Profile.stash, bought_pistol)
	_check(Profile.money == money + roundi(ItemDB.value("pistol") * 0.6), "gear sells for 60%")
	# Auto sort (0.15.16, owner): part stacks merge, guns go first, valuables last.
	Profile.stash.add("bandage", 1)
	var loose := ItemStack.new("bandage", 1)
	var loose_spot := Profile.stash.find_spot("bandage")
	if not loose_spot.is_empty():
		loose.set_spot(Vector2i(loose_spot[0], loose_spot[1]), loose_spot[2])
		Profile.stash.place(loose)
	var stash_value := Profile.stash.total_value()
	var sort_button := hideout.screen.find_child("SortButton", true, false) as Button
	_check(sort_button != null and sort_button.custom_minimum_size.y >= 44, "the stash has a SORT button big enough to tap")
	if sort_button != null:
		sort_button.pressed.emit()
		_check(sort_button.text == "SURE?" and Profile.stash.total_value() == stash_value, "SORT asks first (\"SURE?\")")
		sort_button.pressed.emit()
	var first: ItemStack = null
	for stack in Profile.stash.stacks:
		if first == null or stack.y < first.y or (stack.y == first.y and stack.x < first.x):
			first = stack
	var best_kind := GridInventory.SORT_ORDER.size()
	for stack in Profile.stash.stacks:
		best_kind = mini(best_kind, GridInventory.SORT_ORDER.find(ItemDB.kind(stack.id)))
	var part_bandages := Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "bandage" and st.space_left() > 0).size()
	_check(Profile.stash.total_value() == stash_value and part_bandages <= 1 and first != null and GridInventory.SORT_ORDER.find(ItemDB.kind(first.id)) == best_kind,
		"sorting the stash keeps everything, merges part stacks and puts guns and gear first (%s)" % (first.id if first != null else "-"))
	# START RAID (0.18.10, owner: the game froze on the press): a loading plate goes up before the raid loads.
	hideout._show_loading()   # (what start_raid() puts up before it loads the raid scene)
	_check(hideout._loading is LoadingScreen and hideout._loading.visible and hideout._loading.get_child(0) is TextureRect,
		"START RAID puts the loading screen up before the raid loads")
	_check(not hideout.can_take_free_kit(), "no free kit while you carry anything")
	# (0.15.28, owner) Only with a completely empty loadout: nothing equipped, nothing in any pocket.
	for loadout_grid in hideout_inv.grids():
		for stack in loadout_grid.stacks.duplicate():
			loadout_grid.remove(stack)
	for slot in Inventory.SLOTS:
		if hideout_inv.equipped(slot) != null:
			hideout_inv.unequip(slot)
	_check(hideout_inv.all_stacks().is_empty() and hideout.can_take_free_kit() and hideout.take_free_kit()
		and hideout_inv.equipped("secondary") != null, "empty loadout: the free kit gives you a pistol")
	var kit_pack := hideout_inv.equipped("backpack")
	_check(kit_pack != null and kit_pack.id == "backpack_small" and kit_pack.free and hideout.sell_price(kit_pack) == 0,
		"the free kit includes a small backpack that sells for $0")
	_check(not hideout.can_take_free_kit(), "free kit is gone once you carry something")
	# (0.16.5, owner) The kit's pistol sells for nothing; a bought or found one still sells. The mark is saved.
	var kit_pistol := hideout_inv.equipped("secondary")
	_check(kit_pistol.free and hideout.sell_price(kit_pistol) == 0, "the free kit's pistol sells for $0")
	_check(hideout.sell_price(ItemStack.new("pistol")) > 0, "a normal Stinger still sells")
	var saved_kit := GridInventory.data_stack(GridInventory.stack_data(kit_pistol))
	_check(saved_kit.free and Profile._read_stack(Profile._write_stack(kit_pistol)).free, "the free kit mark survives saving and the network")
	# (0.16.6, owner: nothing in the kit sells) The rounds and bandage too, and they never mix into sellable stacks.
	var kit_extras := hideout_inv.all_stacks().filter(func(st: ItemStack) -> bool: return st.id in ["pistol_ammo", "bandage"])
	_check(kit_extras.size() == 2 and kit_extras.all(func(st: ItemStack) -> bool: return st.free and hideout.sell_price(st) == 0),
		"the free kit's rounds and bandage sell for nothing")
	# (0.16.7, owner) Selling one still works, for $0, so you can clear free kit items out.
	var kit_bandage: ItemStack = kit_extras.filter(func(st: ItemStack) -> bool: return st.id == "bandage")[0]
	var bandage_grid: GridInventory = null
	for g in hideout_inv.grids():
		if kit_bandage in g.stacks:
			bandage_grid = g
	var money_kit := Profile.money
	hideout.sell(bandage_grid, kit_bandage)
	_check(Profile.money == money_kit and not kit_bandage in bandage_grid.stacks, "a free kit item sells for $0 (it's gone, no money)")
	hideout_inv.add("pistol_ammo", 10)
	var ammo_stacks := hideout_inv.all_stacks().filter(func(st: ItemStack) -> bool: return st.id == "pistol_ammo")
	_check(ammo_stacks.size() == 2 and ammo_stacks.any(func(st: ItemStack) -> bool: return not st.free and st.count == 10)
		and ammo_stacks.any(func(st: ItemStack) -> bool: return st.free and st.count == 30), "bought rounds don't merge into free kit rounds")
	var free_ammo: ItemStack = ammo_stacks.filter(func(st: ItemStack) -> bool: return st.free)[0]
	var ammo_grid: GridInventory = null
	for g in hideout_inv.grids():
		if free_ammo in g.stacks:
			ammo_grid = g
	hideout.screen.quick_move(ammo_grid, free_ammo)
	var moved_free := Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "pistol_ammo" and st.free)
	_check(not moved_free.is_empty() and hideout_inv.count_of("pistol_ammo") == 10, "free kit rounds stay free kit rounds when moved to the stash")
	for st: ItemStack in moved_free:
		Profile.stash.remove(st)
	hideout_inv.take("pistol_ammo", 10)
	# Online (0.16.3, owner: you couldn't go online with the free kit): TAKE FREE KIT puts it on you and stays online.
	for loadout_grid in hideout_inv.grids():
		for stack in loadout_grid.stacks.duplicate():
			loadout_grid.remove(stack)
	for slot in Inventory.SLOTS:
		if hideout_inv.equipped(slot) != null:
			hideout_inv.unequip(slot)
	# (0.16.4, owner) Once per raid: emptied again right away, there's no second kit (no selling it for money forever).
	_check(hideout_inv.all_stacks().is_empty() and not hideout.can_take_free_kit() and not hideout.take_free_kit(),
		"no second free kit until you've been on a raid")
	# (0.21.16, owner) Going in with nothing on you: a warning first, GO ANYWAY still starts it.
	var started := [0]
	hideout.check_gear(func() -> void: started[0] += 1)
	var go_anyway := hideout.gear_warning.get_node("Margin/Column/Buttons/Go") as Button
	_check(hideout.gear_warning.visible and started[0] == 0, "starting a raid with nothing on you warns first")
	go_anyway.pressed.emit()
	_check(not hideout.gear_warning.visible and started[0] == 1, "GO ANYWAY starts it anyway")
	hideout.check_gear(func() -> void: started[0] += 1)
	(hideout.gear_warning.get_node("Margin/Column/Buttons/Back") as Button).pressed.emit()
	hideout_inv.add("bandage", 1)
	hideout.check_gear(func() -> void: started[0] += 10)
	_check(not hideout.gear_warning.visible and started[0] == 11, "BACK starts nothing; carrying anything at all, no warning")
	# (0.25.20, owner) START RAID asks "are you sure?" first; BACK starts nothing, START RAID starts it.
	var ask: Node = hideout.gear_warning.get_node("Margin/Column")
	hideout.confirm_raid(func() -> void: started[0] += 100)
	_check(hideout.gear_warning.visible and started[0] == 11 and (ask.get_node("Title") as Label).text == "START RAID?"
		and not ask.get_node("Buttons/FreeKit").visible, "START RAID asks first")
	(ask.get_node("Buttons/Back") as Button).pressed.emit()
	_check(not hideout.gear_warning.visible and started[0] == 11, "BACK on the START RAID ask starts nothing")
	# With OPTIONS left open the ask comes up over it, and Escape closes what's open (starting nothing).
	hideout.open_options()
	hideout.confirm_raid(func() -> void: started[0] += 100)
	_check(hideout.gear_warning.get_index() > hideout.options_window.get_index(), "the START RAID ask comes up over an open OPTIONS window")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	hideout._unhandled_input(esc)
	_check(not hideout.gear_warning.visible and not hideout.options_window.visible and started[0] == 11 and not hideout.close_windows(),
		"Escape closes the hideout menu's open windows")
	# A button styled again draws one label, not the old one under the new.
	var styled := Button.new()
	for face: Color in [HudStyle.FACE, HudStyle.HAZARD, HudStyle.FACE]:
		LootUI.style_button(styled, 20, face)
	_check(styled.draw.get_connections().size() == 1, "a button styled three times draws its label once")
	styled.free()
	hideout.confirm_raid(func() -> void: started[0] += 100)
	(ask.get_node("Buttons/Go") as Button).pressed.emit()
	_check(not hideout.gear_warning.visible and started[0] == 111, "pressing START RAID on the ask starts it")
	hideout_inv.take("bandage", 1)
	hideout.confirm_raid(func() -> void: started[0] += 1000)
	_check((ask.get_node("Title") as Label).text == "NO GEAR" and started[0] == 111, "with nothing on you, START RAID asks NO GEAR instead")
	hideout.close_gear_warning()
	# (0.25.30, owner) The secure pocket doesn't count: it survives death, so it'd keep the free kit away forever.
	hideout_inv.secure.add("bandage", 1)
	_check(hideout._no_gear() and hideout.can_take_free_kit() == (Profile.free_kit_raid != int(Profile.stats["raids"])),
		"something in the secure pocket alone doesn't hide the free kit")
	hideout_inv.secure.take("bandage", 1)
	# (0.20.12) Starting a raid is enough: closing the tab mid-raid loses the kit but never counts the raid.
	var kept_loadout := Profile.loadout
	Profile.raid_begun()
	Profile.loadout = kept_loadout
	_check(hideout.can_take_free_kit(), "after a raid you left by closing the tab, the free kit is back")
	var old_mode = Network.main.mode
	Network.main.mode = Network.Mode.CLIENT
	hideout._refresh()
	_check(hideout._free_kit_button.visible and hideout._free_kit_button.text == "TAKE FREE KIT", "online, the free kit button reads TAKE FREE KIT")
	_check(hideout._free_kit_button.get_parent() == hideout._top_row, "the free kit button is on the top bar, not in MENU")
	hideout.start_with_free_kit()
	_check(hideout_inv.equipped("secondary") != null and Network.main.is_client() and hideout.is_inside_tree(),
		"online, the free kit goes on you and you stay online in the hideout to queue")
	Network.main.mode = old_mode
	hideout._refresh()
	hideout.save_now()
	var saved_loadout: Dictionary = Profile.loadout.get("equipment", {})
	_check(saved_loadout.has("secondary"), "hideout changes are saved to the profile")
	# Traders (0.16.0, Economy update): levels from money spent unlock stock; each trader buys its own kind.
	var every_item_has_buyer := ItemDB.ITEMS.keys().all(func(id: String) -> bool: return Traders.buyer_for(id) in Traders.LIST)
	_check(every_item_has_buyer and Traders.buyer_for("gold_watch") == "valuables" and Traders.buyer_for("medkit") == "meds"
		and Traders.buyer_for("ak") == "guns" and Traders.buyer_for("armor_light") == "supplies", "every item has a trader that buys it")
	_check(Traders.trader_for("armor_heavy") == "" and Traders.trader_for("ak") == "guns", "heavy armor stays loot-only")
	Profile.trader_spent = {}
	Profile.quests_done = []
	Profile.quest_progress = {}
	Profile.trader_levels = {}
	Profile.money = 100000
	var money2 := Profile.money
	_check(Profile.trader_level("guns") == 1 and not hideout.buy("ak", 1) and Profile.money == money2, "a level 2 gun can't be bought at level 1")
	# Quests (0.16.13, owner): a level needs its quests done, plus (for some) money spent with the trader.
	Profile.trader_spent["guns"] = int(Traders.LIST["guns"]["levels"][1]["spent"])
	_check(Profile.trader_level("guns") == 1, "money alone doesn't level a trader any more")
	Quests.raid_started()
	for i in 5:
		Quests.record_kill("scav", "pistol")
	for i in 3:
		Quests.record_kill("scav", "shotgun")
	Quests.raid_ended(false, 0)
	_check(Quests.progress("zeroing_in") == 0 and Quests.raid_kills.is_empty(), "kills don't count if you don't get out")
	Quests.raid_started()
	for i in 5:
		Quests.record_kill("scav", "pistol")
	for i in 3:
		Quests.record_kill("scav", "shotgun")
	Quests.record_kill("sniper", "pistol")
	money2 = Profile.money
	Quests.raid_ended(true, 0)
	_check(Profile.quests_done.has("zeroing_in") and not Profile.quests_done.has("field_test") and Quests.progress("overwatch") == 0
		and Quests.progress("field_test") == 0 and Profile.money == money2 + 2000 and Quests.just_finished.size() == 1,
		"extracting counts the raid's kills: the scav quest is done and paid; level 3 quests (the Mauler one too, 0.20.17) not open yet")
	hideout._announce_quests()
	_check(hideout._message_label.text.begins_with("Quest done") and Quests.just_finished.is_empty(), "the hideout says which quests the raid finished")
	# Hand-ins take only items found in raid.
	Profile.stash.add("red_dot", 1)
	_check(hideout.hand_in("spare_parts") == 0 and Profile.trader_level("guns") == 1, "a bought attachment can't be handed in")
	Profile.stash.add("foregrip", 1, ItemStack.FOUND)
	Profile.stash.add("suppressor", 1, ItemStack.FOUND)
	var found_grip: ItemStack = Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "foregrip")[0]
	_check(Profile._read_stack(Profile._write_stack(found_grip)).found and GridInventory.data_stack(GridInventory.stack_data(found_grip)).found,
		"the found in raid mark survives saving and the network")
	# The hand-in window (0.16.14, owner): your found items on one side, the trader's box on the other; part of a
	# quest can be handed in now and the rest later.
	hideout.open_hand_in("spare_parts")
	var window: HandInWindow = hideout.hand_in_window
	_check(window.visible and window._yours.get_child_count() == 2 and window._box.get_child_count() == 0,
		"the hand-in window lists your 2 found attachments (not the bought red dot)")
	window.offer(found_grip)
	window.offer(found_grip)
	var plain := window._warning.visible
	var full_gun := ItemStack.new("ak")
	full_gun.loaded = 5
	window.offered[full_gun] = 1
	window.refresh()
	_check(not plain and window._warning.visible, "the hand-in window warns that a gun's rounds and attachments go with it")
	window.offered.erase(full_gun)
	window.refresh()
	_check(window.boxed() == 1 and window._box.get_child_count() == 1 and window._yours.get_child_count() == 1, "tap an item: one goes into the trader's box")
	window.confirm()
	_check(not window.visible and Quests.progress("spare_parts") == 1 and Profile.stash.count_of("foregrip") == 0
		and Profile.stash.count_of("suppressor") == 1 and Profile.trader_level("guns") == 1, "hand in part of a quest (1/2)")
	_check(hideout.hand_in("spare_parts") == 1 and Profile.stash.count_of("suppressor") == 0 and Profile.stash.count_of("red_dot") == 1
		and Profile.trader_level("guns") == 1 and Profile.can_level_up("guns"), "handing in the rest finishes the last quest: Ponta can level up")
	hideout.open_trader("guns")
	_check((hideout._view_tabs["quests"] as Button).text == "QUESTS !", "the QUESTS tab is marked when a level is waiting")
	(hideout._view_tabs["quests"] as Button).pressed.emit()
	var level_button := hideout._trader_rows.get_node_or_null("LevelUp") as Button
	_check(level_button != null and not level_button.disabled and level_button.text == "LEVEL UP TO 2", "the trader shows a LEVEL UP button (0.17.1)")
	level_button.pressed.emit()
	_check(Profile.trader_level("guns") == 2 and not Profile.can_level_up("guns") and hideout._message_label.text.contains("is now level 2")
		and hideout.buy("ak", 1), "LEVEL UP: level 2, the Hound unlocks")
	# The quest tracker in the pause menu (0.17.1): open quests with progress, and what this raid adds once out.
	var tracker := QuestTracker.new()
	root.add_child(tracker)
	Quests.raid_started()
	Quests.record_kill("sniper", "ak")
	var no_menu := Control.new()
	tracker.refresh(no_menu)
	no_menu.free()
	var tracker_text := ""
	for label in tracker.find_children("*", "Label", true, false):
		tracker_text += (label as Label).text + "\n"
	_check(tracker_text.contains("OVERWATCH") and tracker_text.contains("Kill 2 snipers, then extract. +1 when you extract.") and not tracker_text.contains("ZEROING IN"),
		"the quest tracker lists the open quests and this raid's kills (%s)" % tracker_text.replace("\n", " | "))
	Quests.raid_started()
	tracker.free()
	Profile.stash.add("bandage", 1)
	Profile.stash.add("bandage", 1, ItemStack.FOUND)
	var bandage_stacks := Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "bandage")
	_check(bandage_stacks.size() == 2, "found bandages don't stack with bought ones (a quest wants found bandages)")
	# 0.17.2 (owner): the found mark only matters for items an open quest wants; the rest stack with everything.
	Profile.stash.add("pistol_ammo", 5)
	Profile.stash.add("pistol_ammo", 5, ItemStack.FOUND)
	var round_stacks := Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "pistol_ammo")
	_check(not Quests.wants("pistol_ammo") and Quests.wants("bandage") and round_stacks.size() == 1 and round_stacks[0].count == 10
		and not round_stacks[0].found, "found and bought ammo stack together (no quest wants it)")
	var crate := LootContainer.new()
	crate.loot_table = "crate"
	crate.min_items = 2
	crate.max_items = 2
	crate._ready()
	_check(not crate.grid.stacks.is_empty() and crate.grid.stacks.all(func(st: ItemStack) -> bool: return st.found), "loot in containers is found in raid")
	crate.free()
	hideout.open_trader("meds")
	_check(hideout._trader_title.text == "MERCY" and hideout._trader_rows.get_child_count() == Traders.stock("meds").size(),
		"the trader tabs switch the stock shown, and a trader opens on what they sell (0.40.45)")
	hideout.show_trader_view("quests")
	_check(hideout._trader_rows.get_child_count() == Quests.for_level("meds", 2).size() + 4,
		"QUESTS lists the current job and the next level's quests")
	var trader_panel := hideout._trader_title.get_parent().get_parent().get_parent() as Control
	var widths := {}
	for trader: String in Traders.LIST:
		hideout.open_trader(trader)
		widths[trader_panel.get_combined_minimum_size().x] = true
	_check(widths.size() == 1, "the trader column is the same width for every trader (0.17.2: %s)" % str(widths.keys()))
	# Stash upgrades (0.16.0): more rows for money, up to the top size.
	Profile.stash.height = Profile.STASH_ROWS[0]
	money = Profile.money
	var cost := Profile.next_stash_cost()
	_check(Profile.stash_level() == 1 and hideout.upgrade_stash() and Profile.stash.height == Profile.STASH_ROWS[1]
		and Profile.money == money - cost, "buy a stash upgrade")
	Profile.money = 0
	_check(not hideout.upgrade_stash() and Profile.stash.height == Profile.STASH_ROWS[1], "no stash upgrade without the money")
	# 0.41.45 (owner: "i dont want people double purchasing"): the button asks, BUY buys one, and a double click no more than one.
	var receipt: PurchaseCard = hideout.purchase
	_check(receipt.step == PurchaseCard.Step.DONE, "a stash upgrade ends on PURCHASE COMPLETE")
	receipt.close()
	hideout.ask_stash_upgrade()
	_check(receipt.step == PurchaseCard.Step.ASK and receipt.find_child("Buy", true, false) == null, "short of the money there's no BUY on the card")
	receipt.close()
	var purse := Profile.money
	Profile.money = 10000000
	hideout.ask_stash_upgrade()
	var buy_it := receipt.find_child("Buy", true, false) as Button
	buy_it.pressed.emit()
	_check(receipt.step == PurchaseCard.Step.ASK and Profile.money == 10000000, "the second half of a double click can't answer the card")
	receipt._shown_at -= 1000
	buy_it.pressed.emit()
	buy_it.pressed.emit()
	_check(Profile.stash.height == Profile.STASH_ROWS[2] and Profile.money == 10000000 - Profile.STASH_UPGRADE_COST[2] and receipt.step == PurchaseCard.Step.DONE,
		"BUY twice buys one stash upgrade (%d rows)" % Profile.stash.height)
	receipt.close()
	Profile.stash.height = Profile.STASH_ROWS[1]
	Profile.money = purse
	Profile.money = 1000000
	while Profile.next_stash_cost() > 0:
		hideout.upgrade_stash()
	_check(Profile.stash.height == Profile.STASH_ROWS[-1] and not hideout.upgrade_stash(), "the stash stops at its top size")
	Profile.save_profile()
	Profile.trader_spent = {}
	Profile.quests_done = []
	Profile._loaded = false
	Profile.load_profile()
	_check(Profile.trader_level("guns") == 2 and Profile.stash.height == Profile.STASH_ROWS[-1], "trader levels and stash size are saved")
	# Jobs (0.31.15, owner OK'd the list): one-time side quests, one open per trader, none for Ming.
	var keep_done := Profile.quests_done.duplicate()
	var keep_progress := Profile.quest_progress.duplicate()
	var keep_money := Profile.money
	_test_daily_quests()
	Profile.quests_done = []
	Profile.quest_progress = {}
	Profile.rewards_taken = []
	var open_now := Quests.open_quests()
	_check(Quests.current_job("guns") == "quiet_work" and open_now.has("quiet_work") and open_now.has("restock")
		and open_now.has("fuel_run") and open_now.has("pocket_change") and not open_now.has("long_shot")
		and Quests.for_level("ming", 0).is_empty() and Quests.LIST.keys().all(func(id: String) -> bool:
			return Quests.LIST[id].get("items", []).all(func(e: Array) -> bool: return ItemDB.ITEMS.has(e[0]))),
		"every trader but Ming has its first job open (and job rewards are real items)")
	_check(Quests.kill_tags(Vector3.ZERO, Vector3(80, 0, 0), false) == ["far"] and Quests.kill_tags(Vector3.ZERO, Vector3(10, 0, 0), true) == ["quiet"],
		"a kill 75 m out is far, one with a suppressor quiet")
	Profile.money = 0
	Quests.raid_started()
	for i in 5:
		Quests.record_kill("scav", "ak", ["quiet"] if i < 4 else [])
	Quests.raid_ended(true, 0)
	_check(Quests.progress("quiet_work") == 4 and Profile.money == 0, "only suppressed kills count for Quiet Work")
	Quests.record_kill("scav", "ak", ["quiet"])
	Quests.raid_ended(true, 0)
	_check(Profile.quests_done.has("quiet_work") and Profile.money == 6000 and Quests.current_job("guns") == "long_shot",
		"a done job pays and the next one opens")
	var vault_safe := Node3D.new()
	vault_safe.set_meta("place", "Bank")
	vault_safe.set_meta("locked", true)
	Quests.raid_started()
	Quests.searched(vault_safe)
	vault_safe.free()
	_check(Quests.raid_marks.has("place:BankVault") and Quests.gain(Quests.LIST["bank_job"], [], Quests.raid_marks, 0, "") == 1
		and Quests.gain(Quests.LIST["pharmacy_run"], [], Quests.raid_marks, 0, "") == 0, "searching a vault safe counts for the Bank Job")
	_check(Quests.gain(Quests.LIST["long_haul"], [], [], 0, "Highway") == 1 and Quests.gain(Quests.LIST["long_haul"], [], [], 0, "FarmRoad") == 0
		and Quests.gain(Quests.LIST["close_quarters"], [["raider", "shotgun", []], ["scav", "shotgun"]], [], 0, "") == 1,
		"Long Haul only counts the Highway, Close Quarters only Raiders")
	# 0.35.23 (owner): Field Test counts any AI killed with a Mauler (scavs, Raiders, guards, bosses), never a player.
	_check(Quests.gain(Quests.LIST["field_test"], [["scav", "shotgun"], ["raider", "shotgun", []], ["boss", "shotgun"],
		["boss_raijin", "shotgun"], ["guard_raijin", "shotgun"], ["sniper", "shotgun"], ["player", "shotgun"], ["raider", "ak"]], [], 0, "") == 6,
		"Field Test counts every AI killed with a Mauler, but not players or other guns")
	Profile.quests_done.append_array(["restock", "pharmacy_run"])
	Profile.rewards_taken.append("restock")
	Quests.raid_started()
	Quests.raid_ended(true, 0)
	Quests.raid_ended(true, 0)
	var streak_two := Quests.progress("clean_record")
	Quests.raid_ended(false, 0)
	_check(streak_two == 2 and Quests.progress("clean_record") == 0, "Clean Record starts again when you die")
	Profile.quests_done.append("long_shot")
	var scopes := Profile.stash.count_of("scope_4x")
	var given: Array = Quests.give_rewards(Profile.stash)
	_check((given[0] as Array).has("long_shot") and Profile.stash.count_of("scope_4x") == scopes + 1 and Profile.rewards_taken.has("long_shot")
		and Quests.rewards_waiting().is_empty() and Quests.reward_text("long_shot") == "$4,000 + 4x Scope", "a job's reward items go in the stash once")
	# Online the server moves them, with the kills it saw, and the audit lets reward items in for free.
	var server := {"quest_progress": {}, "quests_done": ["quiet_work"], "money": 0, "trader_levels": {}}
	OnlineProfile.raid_quests(server, [["scav", "sniper", ["far"]], ["scav", "sniper", []]], 0, ["place:Bunker"], "Highway")
	_check(int(server["quest_progress"].get("long_shot", 0)) == 1 and int(server["quest_progress"].get("clean_record", 0)) == 0
		and int(server["quest_progress"].get("pocket_change", 0)) == 0, "the server moves the open jobs from what it saw")
	server["quest_progress"]["clean_record"] = 2
	OnlineProfile.raid_lost(server)
	_check(not server["quest_progress"].has("clean_record"), "the server starts a streak again when you die")
	var given_online: Variant = OnlineProfile.reward_items({"quests_done": ["long_shot"], "rewards_taken": []}, {"quests_done": ["long_shot"], "rewards_taken": ["long_shot"]})
	_check(given_online is Dictionary and int(given_online.get("scope_4x", 0)) == 1
		and OnlineProfile.reward_items({"rewards_taken": []}, {"quests_done": [], "rewards_taken": ["long_shot"]}) == null,
		"reward items are allowed only for finished quests")
	Profile.quests_done = keep_done
	Profile.quest_progress = keep_progress
	Profile.rewards_taken = []
	Profile.money = keep_money
	# Ming's mystery boxes (0.16.2, owner): earned money in, one random item from the box into the stash, odds shown.
	var odds_ok := Traders.BOXES.keys().all(func(box: String) -> bool:
		var sum := 0.0
		for entry: Array in Traders.box_odds(box):
			sum += entry[1]
		return absf(sum - 100.0) < 0.01)
	_check(odds_ok and Traders.BOXES.keys().all(func(box: String) -> bool:
		return Traders.BOXES[box]["tiers"].keys().all(func(rarity: String) -> bool: return not Traders.box_items(box, rarity).is_empty())),
		"every Ming box has something in each of its rarities and its odds add up to 100%")
	# 0.41.9 (owner): every gun Ponta sells is in the Gun Box, and nothing of a boss's is in any box.
	var in_guns: Array = Traders.box_odds("gun_box").map(func(entry: Array) -> String: return entry[2])
	_check(Traders.stock("guns").all(func(entry: Array) -> bool: return ItemDB.kind(entry[0]) != "weapon" or entry[0] in in_guns)
		and not "reaper" in in_guns and not "arclight" in in_guns, "the Gun Box holds every gun sold and no boss gun")
	var in_gear: Array = Traders.box_odds("gear_box").map(func(entry: Array) -> String: return entry[2])
	_check("armor_heavy" in in_gear and not "armor_assault" in in_gear and not "helmet_assault" in in_gear and not "backpack_raid" in in_gear,
		"no boss gear in the Gear Box")
	Profile.money = 50000
	money = Profile.money
	var stash_count := Profile.stash.stacks.size()
	var won: String = hideout.open_box("gun_box")
	_check(won in in_guns and Profile.money == money - int(Traders.BOXES["gun_box"]["price"])
		and Profile.stash.stacks.size() == stash_count + 1, "a Ming gun box takes its price and puts a gun in the stash (%s)" % won)
	var won_stack := _find_stack(Profile.stash.stacks, won)
	_check(won_stack != null and not won_stack.found, "a gambled gun isn't found in raid (0.17.13: no quest hand-ins)")
	# Opening it takes a moment, and no other box can be bought meanwhile (0.40.87, owner: no spam).
	money = Profile.money
	_check(hideout.box_opening.busy() and hideout.open_box("loot_box") == "" and Profile.money == money, "one box at a time")
	hideout.box_opening._process(BoxOpening.RATTLE + 0.01)
	_check(hideout.box_opening._charge_time >= 0.0 and hideout.box_opening._open_time < 0.0, "the box rattles, then its light climbs")
	hideout.box_opening._process(hideout.box_opening.charge_length() + 0.01)
	_check(hideout.box_opening._step == hideout.box_opening.tier() and hideout.box_opening._open_time >= 0.0
		and not hideout.box_opening._words.visible, "the light stops at the item's own rarity, then the lid goes")
	hideout.box_opening._process(BoxOpening.TAKE_AT)
	_check(hideout.box_opening._words.visible and hideout.box_opening._name.text == ItemDB.display_name(won), "then it shows what was inside")
	(hideout.box_opening.find_child("TakeButton", true, false) as Button).pressed.emit()
	_check(not hideout.box_opening.busy(), "TAKE IT closes the box")
	won = hideout.open_box("loot_box")
	_check(won != "" and ItemDB.kind(won) == "valuable" and not ItemDB.item(won).get("special", false), "a Ming loot box gives a valuable")
	_check(Profile.stash.stacks.all(func(s: ItemStack) -> bool: return s.id != won or not s.found), "a gambled valuable isn't found in raid")
	hideout.box_opening.close()
	# Online the box rattles until the server answers: an answer opens it, a refusal closes it, silence gives up.
	# (0.41.24) a press skips to the prize; not the second half of the double click that bought it
	hideout.box_opening.start("gun_box", "ak")
	hideout.box_opening.skip()
	_check(hideout.box_opening._open_time < 0.0, "a press right as the box comes up doesn't skip it")
	hideout.box_opening._process(BoxOpening.SKIP_FROM + 0.01)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	hideout.box_opening._gui_input(press)
	hideout.box_opening._process(BoxOpening.RISE_AT + 0.01)
	_check(hideout.box_opening._words.visible and hideout.box_opening._name.text == ItemDB.display_name("ak"), "a second press skips to what was inside")
	hideout.box_opening.close()
	hideout.box_opening.start("loot_box")
	hideout.box_opening._process(BoxOpening.SKIP_FROM + 0.01)
	hideout.box_opening.skip()
	hideout.box_opening._process(0.01)
	_check(hideout.box_opening._open_time < 0.0, "a PvP box can't be skipped open before the server answers")
	hideout.box_opening.reveal("scrap")
	hideout.box_opening._process(0.01)
	_check(hideout.box_opening._open_time >= 0.0, "...but then it opens at once")
	hideout.box_opening.close()
	hideout.box_opening.start("gun_box")
	hideout.box_opening._process(BoxOpening.RATTLE + 0.5)
	_check(hideout.box_opening._open_time < 0.0, "a PvP box stays shut until the server says what was in it")
	hideout._on_box_opened("gun_box", "pistol")
	hideout.box_opening._process(0.01)
	hideout.box_opening._process(hideout.box_opening.charge_length() + 0.01)
	_check(hideout.box_opening._open_time >= 0.0 and hideout.box_opening.item == "pistol", "the server's answer opens it")
	hideout.box_opening.start("gun_box")
	hideout._on_box_opened("gun_box", "")
	_check(not hideout.box_opening.busy(), "a refused box closes")
	hideout.box_opening.start("gun_box")
	hideout.box_opening._process(BoxOpening.ANSWER_WAIT + 0.01)
	_check(not hideout.box_opening.busy(), "no answer gives up instead of hanging")
	Profile.money = 10
	_check(hideout.open_box("gun_box") == "" and Profile.money == 10, "no Ming box without the money")
	hideout.open_trader("ming")
	_check(hideout._trader_title.text == "MING" and hideout._trader_rows.get_child_count() == Traders.BOXES.size() * 2,
		"Ming's tab shows each box with its odds")
	# His own screen (0.41.9): a card per box with its picture, a line per entry of its odds, and the price.
	hideout.open_trader_screen("ming")
	for box: String in Traders.BOXES:
		var card := hideout.find_child("BoxCard_" + box, true, false) as BoxCard
		var words := " ".join(card.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)) if card != null else ""
		_check(card != null and card._picture.texture != null and Traders.box_picture(box, true) != null
			and Traders.box_odds(box).all(func(entry: Array) -> bool: return BoxCard.percent(entry[1]) in words),
			"Ming's %s card has its picture and every chance on it" % box)
	await _saved_loadouts(hideout)
	await _stash_tools(hideout)
	hideout.queue_free()
	await process_frame


func _section_tutorial() -> void:
	# The new-player tutorial (0.24.0): a walk round the hideout, then one-time tips in the raid.
	var saved_tutorial: Dictionary = Profile.tutorial.duplicate(true)
	var saved_money := Profile.money
	_check(Profile.fresh_tutorial()["step"] == 0 and Profile.fresh_tutorial()["tips"] == true, "a new profile starts the tutorial, tips on")
	_check(Profile.clean_tutorial(null, false)["step"] == Tutorial.DONE and Profile.clean_tutorial(null, false)["tips"] == false
		and Profile.clean_tutorial(null, true)["step"] == 0, "a save from before it: only a new player gets it")
	Profile.money = Profile.START_MONEY + 1
	_check(Profile.has_played(), "someone with progress counts as having played (owner: they skip it)")
	Profile.money = saved_money
	Profile.tutorial = Profile.fresh_tutorial()
	var world: HideoutWorld = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	world.position = Vector3(0, -1000, 0)
	root.add_child(world)
	for i in 10:
		await physics_frame
	var guide := world.tutorial
	_check(guide != null and guide.step_id() == "walk" and guide._text.text.contains("WASD"), "a new player's hideout opens on step 1, keys filled in")
	# Touch screens (0.31.11): the same walk, worded for the on-screen buttons, switching as the controls do.
	var was_touch := TouchInput.active
	TouchInput.active = true
	guide._process(0.0)
	_check(guide._text.text.contains("left thumb") and not guide._text.text.contains("WASD") and world.touch.blockers.has(guide._skip),
		"touch controls: the card names the on-screen controls, SKIP isn't a look drag")
	var touch_wording := true
	for entry: Dictionary in Tutorial.STEPS:
		var words := guide.step_text(String(entry["id"]))
		touch_wording = touch_wording and not words.contains("{") and not words.to_lower().contains("press ")
	_check(touch_wording, "touch controls: every step has touch wording (no keys to press)")
	TouchInput.active = was_touch
	guide._process(0.0)
	_check(guide._text.text.contains("WASD"), "back on keys: the card names the keys again")
	var walk := func(steps: Callable) -> void:
		steps.call()
		for i in 3:
			await process_frame
	await walk.call(func() -> void: world.walker.global_position += Vector3(4, 0, 0))
	_check(guide.step_id() == "range" and guide.target() != null and guide.target().name == "range", "walking a few metres: next, the range (marker on it)")
	await walk.call(func() -> void: world.enter_range())
	await walk.call(func() -> void: world.pick_gun("loadout"))
	_check(guide.step_id() == "shoot", "at the range: shoot")
	await walk.call(func() -> void: world.leave_range())
	_check(guide.step_id() == "gear", "then open your gear")
	await walk.call(func() -> void: world.open_menu())
	_check(guide.step_id() == "gear_info" and guide._card.visible, "gear open: what the loadout and stash are (card over the menu)")
	await walk.call(func() -> void: world.close_menu())
	await walk.call(func() -> void: world.open_menu("guns"))
	_check(guide.step_id() == "trader", "a trader's screen open: the trader step stays up while you look")
	await walk.call(func() -> void: world.close_menu())
	_check(Tutorial.STEPS.size() == 7, "seven steps, no more")
	_check(guide.step_id() == "raid" and Profile.tutorial["step"] == Tutorial.DONE and not guide._skip.visible,
		"last step, the war table: the tutorial counts as done")
	world.queue_free()
	await process_frame
	world = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	world.position = Vector3(0, -1000, 0)
	root.add_child(world)
	await process_frame
	_check(world.tutorial == null, "done: the next visit has no tutorial")
	world.queue_free()
	await process_frame
	Tutorial.replay()
	world = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	world.position = Vector3(0, -1000, 0)
	root.add_child(world)
	await process_frame
	_check(world.tutorial != null and world.tutorial.step_id() == "walk", "REPLAY TUTORIAL starts it again")
	world.tutorial._skip.pressed.emit()
	_check(Profile.tutorial["step"] == Tutorial.DONE, "SKIP TUTORIAL ends it")
	# OPTIONS in the hideout menu (0.24.1): the main screen's settings; REPLAY TUTORIAL starts it there and then.
	await process_frame
	world.open_menu()
	var options_button: Button = world.menu.find_child("OptionsButton", true, false)
	options_button.pressed.emit()
	await process_frame
	var rows: Node = world.menu._options_scroll.get_child(0)
	_check(world.menu.options_window.visible and rows.get_child_count() >= 7, "OPTIONS in the hideout menu shows the settings (%d rows)" % rows.get_child_count())
	var replay_button: Button = rows.find_child("ReplayTutorial", true, false)
	replay_button.pressed.emit()
	await process_frame
	_check(not world.menu.options_window.visible and not world.menu_open() and world.tutorial != null
		and not world.tutorial.is_queued_for_deletion() and world.tutorial.step_id() == "walk",
		"REPLAY TUTORIAL from the hideout's OPTIONS: back to walking, on step 1")
	world.queue_free()
	await process_frame
	# Raid tips: once each, off with the switch.
	var tips: RaidTips = main.get_node("HUD").tips
	Profile.tutorial = Profile.fresh_tutorial()
	tips._raid_time = 3.0
	tips._showing = ""
	tips._queue.clear()
	tips._process(0.0)   # (the HUD's tips pause with the game, and the test's raid sits paused here)
	_check(tips.showing() == "start" and tips._card.visible and RaidTips.seen("start"), "the raid's first tip: find loot, get out")
	tips.want("start")
	_check(not tips._queue.has("start"), "a tip comes up only once")
	player.health.damaged.emit(5, Vector3.ZERO)
	tips._process(0.0)
	_check(tips.showing() == "hurt", "getting hit shows the healing tip at once, over whatever was up")
	# What killed you (0.41.33): who, with what, how far; a fall; nothing after a while.
	var cause := DeathCause.new(player)
	var shooter := _spawn(RAIDER_SCENE, player.global_position + Vector3(0, 0, -30)) as Scav
	shooter.carried_gun = "reaper"
	cause._on_hurt(10, shooter.global_position)
	var by_raider := cause.text()
	cause._on_hurt(10, player.global_position + Vector3(0, 0, 60))
	var by_blast := cause.text()
	cause._on_hurt(10, player.global_position)
	var by_fall := cause.text()
	cause._at -= DeathCause.MEMORY + 1.0
	_check(by_raider == "Killed by Raider, %s, 30 m away." % ItemDB.display_name(shooter.carried_gun) and by_blast == "Killed by an explosion."
		and by_fall == "Killed by a fall." and cause.text() == "", "the end screen can say what killed you (%s)" % by_raider)
	shooter.queue_free()
	Quests.just_finished = ["zeroing_in"]
	var done_line := RaidEndScreen.goals_text()
	Quests.just_finished = []
	_check(done_line == "DONE  Zeroing In, $2,000" and RaidEndScreen.goals_text().begins_with("NEXT  "),
		"and which quest you finished or are nearest to (%s, %s)" % [done_line, RaidEndScreen.goals_text()])
	Tutorial.set_tips(false)
	tips._process(0.0)
	_check(not tips._card.visible and tips._queue.is_empty(), "tips off: none show")
	Profile.tutorial = saved_tutorial
	Profile.save_profile()


func _section_settings() -> void:
	GameSettings.set_volume(0.0)
	_check(AudioServer.is_bus_mute(0), "volume 0 mutes audio")
	GameSettings.set_volume(0.5)
	_check(not AudioServer.is_bus_mute(0) and AudioServer.get_bus_volume_db(0) < 0.0, "volume 50% lowers audio")
	# The sound mix (0.20.7): a slider per bus under MIX, saved; 0 mutes just that bus.
	var vbox := main.get_node("HUD/Menu/Margin/VBox")
	_check(GameSettings.mix.keys().all(func(key: String) -> bool: return vbox.get_node_or_null("Mix_" + key) != null)
		and vbox.get_node_or_null("VolumeRow/MixButton") != null, "MIX opens a slider for effects, voices, ambience and menus")
	(vbox.get_node("Mix_ambience/Slider") as HSlider).value = 0.0
	var amb := AudioServer.get_bus_index(Ambience.BUS)
	_check(amb >= 0 and AudioServer.is_bus_mute(amb) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(Hearing.WORLD_BUS)),
		"ambience at 0 mutes only the ambience")
	(vbox.get_node("Mix_ambience/Slider") as HSlider).value = 100.0
	_check(not AudioServer.is_bus_mute(amb) and GameSettings.mix["ambience"] == 1.0, "...and back up")
	# Graphics (0.19): LOW drops the sun's shadows, draws 3D at a lower scale and switches buildings to their far mesh
	# sooner; HIGH puts it all back. Three buttons in the pause menu. (In browsers the render scale stays 1, 0.20.20.)
	var sun := main.get_node("Sun") as DirectionalLight3D
	var buttons := main.get_node("HUD/Menu/Margin/VBox/GraphicsRow/Buttons")
	_check(buttons.get_child_count() == 3, "the pause menu has LOW / MEDIUM / HIGH graphics buttons")
	GameSettings.set_graphics(GameSettings.LOW)
	_check(not sun.shadow_enabled and root.scaling_3d_scale < 1.0 and FarView.distance() < FarView.FROM,
		"LOW graphics: no sun shadows, lower render scale, far meshes sooner")
	GameSettings.set_graphics(GameSettings.HIGH)
	_check(sun.shadow_enabled and is_equal_approx(sun.directional_shadow_max_distance, 60.0) and
		is_equal_approx(root.scaling_3d_scale, 1.0) and is_equal_approx(FarView.distance(), FarView.FROM),
		"HIGH graphics: shadows to 60 m, full render scale, far meshes from %d m" % FarView.FROM)
	var map_was := RaidMap.scene_path
	RaidMap.scene_path = RaidMap.FRONTLINES
	GameSettings.shadows_on(sun)
	var frontlines_reach := sun.directional_shadow_max_distance
	RaidMap.scene_path = map_was
	GameSettings.shadows_on(sun)
	_check(is_equal_approx(frontlines_reach, GameSettings.FRONTLINES_SHADOW_MAX) and is_equal_approx(sun.directional_shadow_max_distance, 60.0),
		"on Frontlines HIGH's shadows stop at %d m (0.40.3), elsewhere 60 m" % GameSettings.FRONTLINES_SHADOW_MAX)
	# 0.39.37: each building's insides go NEAR metres past its sides (half its width added to the distance to its
	# middle), never further than FROM; LOW switches sooner.
	var probe := MeshInstance3D.new()
	probe.set_meta(&"far_half", 10.0)
	var big := MeshInstance3D.new()
	big.set_meta(&"far_half", 60.0)
	_check(is_equal_approx(FarView.distance(probe), FarView.NEAR + 10.0) and is_equal_approx(FarView.distance(big), FarView.FROM),
		"a building 20 m across drops its insides %d m from its middle (a huge one at %d m)" % [FarView.NEAR + 10.0, FarView.FROM])
	GameSettings.set_graphics(GameSettings.LOW)
	_check(FarView.distance(probe) < FarView.NEAR + 10.0, "...sooner on LOW graphics")
	GameSettings.set_graphics(GameSettings.HIGH)
	probe.free()
	big.free()
	# Shader warm-up (0.29.5): the stand-in lists tools/gen_shader_warm.gd makes load, each stand-in has a material,
	# and nothing starts on a headless run (or a server). 0.34.13: the hideout's are listed first (the title waits for
	# those), the raid's after.
	var counts := []
	for path in ShaderWarm.LISTS:
		var list: Node = (load(path) as PackedScene).instantiate() if ResourceLoader.exists(path) else null
		counts.append(list.get_children().filter(func(c: Node) -> bool:
			return c is GeometryInstance3D and (c as GeometryInstance3D).material_override != null).size() if list else 0)
		if list:
			list.free()
		ShaderWarm.start(self)
	_check(counts[0] >= 5 and counts[1] >= 20 and root.get_node_or_null("ShaderWarm") == null,
		"the hideout's shaders are listed for building first, then the raid's (%s), not on headless runs" % str(counts))
	# 0.30.8: the hideout's light is the same for the warm-up and the real hideout; the loading covers wait for smooth
	# frames, never longer than SETTLE_MAX.
	var hideout_env := Look.hideout_environment()
	_check(hideout_env.background_mode == Environment.BG_COLOR and hideout_env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,
		"the hideout's light comes from one place (Look.hideout_environment)")
	var settle_from := Time.get_ticks_msec()
	await LoadingScreen.settle(self)
	_check(Time.get_ticks_msec() - settle_from < LoadingScreen.SETTLE_MAX * 1000 + 500,
		"the loading covers lift once frames are smooth (%d ms)" % (Time.get_ticks_msec() - settle_from))


var _pvp_default_was := false
var _ai_scale_was := 1.0


func _section_stash_modes() -> void:
	# Stash update Phase 1 (0.31): PvE (the save on this device) and PvP (the online stash; a preview until 0.31.0)
	# are separate stashes. The solo save never takes PvP data, a backup is always the PvE stash, and the switch
	# is hidden until PvP accounts go live.
	Profile.load_profile()
	_check(_pvp_default_was, "the PvE/PvP switch is on for everyone (owner, 0.31.4)")
	_check(not GameSettings.pvp_stash_on(), "the PvE/PvP switch can still be turned off (tests)")
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await process_frame
	_check(hideout.online_badge == null and hideout.signin_panel == null and hideout.raid_allowed(false) and hideout.raid_allowed(true),
		"without the flag the hideout has no switch and both raids use today's one stash")
	hideout.queue_free()
	await process_frame
	Profile.stash.add("gold_watch")
	Profile.save_profile()
	var solo_money := Profile.money
	var solo_watches := Profile.stash.count_of("gold_watch")
	var solo_file := FileAccess.get_file_as_string(Profile.PATH)
	# The PvP starter stash (plan §4.6): $50k, 3 Hounds, 5 Stingers, attachments per Hound, ammo, meds, one ready kit.
	var start := Profile.pvp_start_data()
	var counts := {}
	for entry: Dictionary in start["stash"] + start["loadout"]["pockets"] + start["loadout"]["equipment"].values():
		counts[entry["id"]] = int(counts.get(entry["id"], 0)) + int(entry["count"])
	_check(int(start["money"]) == 50000 and counts.get("ak") == 3 and counts.get("pistol") == 3 and counts.get("red_dot") == 3
		and counts.get("foregrip") == 3 and counts.get("ext_mag") == 3 and counts.get("suppressor") == 1
		and counts.get("rifle_ammo") == 360 and counts.get("pistol_ammo") == 250 and counts.get("bandage") == 5
		and counts.get("medkit") == 2 and counts.get("energy_drink") == 3 and counts.get("backpack_small") == 1
		and counts.get("armor_light") == 1 and counts.get("helmet_basic") == 1 and counts.get("backpack_medium") == 1,
		"the PvP starter stash has the decided kit (%s)" % counts)
	_check(start["stash"].all(func(entry: Dictionary) -> bool: return not entry.has("free")), "the PvP starter kit is ordinary (sellable) stacks")
	Profile.look = Operators.clean({})
	var look_text := Operators.to_text(Profile.look)
	Profile.use_online(start)
	_check(Profile.mode == Profile.ONLINE and Profile.money == 50000 and Profile.stash.count_of("gold_watch") == 0
		and Profile.stash.count_of("ak") == 2, "PvP shows its own stash")
	Profile.money = 999999
	Profile.stash.add("gold_watch", 5)
	Profile.save_profile()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(Profile.PATH))
	_check(saved is Dictionary and int(saved["money"]) == solo_money and Operators.to_text(Operators.clean(saved.get("look"))) == look_text,
		"saving while in PvP never writes PvP money or items to the solo save")
	var backup := SaveBackup.read(SaveBackup.pack())
	_check(not backup.has("error") and String(backup["summary"]).contains(ItemDB.money(solo_money)),
		"a backup made in PvP is the PvE stash (%s)" % backup.get("summary", backup.get("error")))
	SaveBackup.apply(backup)
	_check(Profile.mode == Profile.ONLINE and Profile.money == 999999, "loading a backup in PvP leaves the PvP stash alone")
	Profile.use_solo()
	_check(Profile.mode == Profile.SOLO and Profile.money == solo_money and Profile.stash.count_of("gold_watch") == solo_watches,
		"back in PvE the solo stash is as it was")
	# The hideout with the preview flag: the switch, the raid guards, the sign-in shell.
	GameSettings.pvp_stash_forced = true
	hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await process_frame
	_check(hideout.online_badge.text() == "OFFLINE · PvE solo" and hideout._account_button.text == "SIGN IN" and hideout.raid_allowed(false),
		"PvE: the bar says OFFLINE beside SIGN IN, solo raids yes")
	SessionStore.clear()
	# ONLINE from PvE (owner, 2026-11-06): it goes to the PvP stash and asks to sign in.
	_check(not hideout.raid_allowed(true) and Profile.mode == Profile.ONLINE and hideout.signin_panel.visible,
		"ONLINE from PvE switches to PvP and asks to sign in")
	await process_frame
	_check(Profile.mode == Profile.ONLINE and hideout.online_badge.text() == "NOT SIGNED IN · PvP" and hideout.screen.stash == Profile.stash
		and hideout.inventory.equipped("armor") != null and not hideout.raid_allowed(false),
		"switching to PvP shows the PvP stash and loadout; no solo raids from it")
	_check(not hideout.raid_allowed(true) and hideout.signin_panel.visible, "PvP raids need signing in first (the sign-in panel opens)")
	_check(hideout.signin_panel.visible and (hideout.signin_panel.find_child("Password", true, false) as LineEdit).secret,
		"the PvP sign-in panel shows, password hidden")
	# One switch (owner, 2026-11-07): no ONLINE button; in PvP, START RAID opens the queue (after signing in).
	_check(not hideout._online_button.visible and hideout._raid_button.text == "START RAID",
		"with the PvE/PvP switch there's no separate ONLINE button")
	# The war table's map (0.33.9): pick a map on it, and START RAID says which one you're on
	hideout.warm_picked_map = false
	hideout.open_map_select()
	_check(hideout.map_select.visible and hideout.map_select.can_pick and hideout.map_select.get_node("Map1") != null,
		"the MAP button opens the war table's map, a marker for each map")
	(hideout.map_select.get_node("Map1") as Button).pressed.emit()
	_check(RaidMap.scene_path == RaidMap.MAPS[1][1] and hideout.map_index() == 1 and hideout._raid_button.text.ends_with(": RIPTIDE"),
		"picking Riptide on it sets the raid's map, and START RAID shows it (%s)" % hideout._raid_button.text)
	(hideout.map_select.get_node("Map0") as Button).pressed.emit()
	_check(hideout._raid_button.text.ends_with(": FRONTLINES"), "and back to Frontlines")
	# (0.41.24) the war table's own button: signed out in PvP it says so, solo it starts a raid (asking first)
	var war: MapSelect = hideout.map_select
	_check(war._go.text == "SIGN IN TO QUEUE" and war._go.pressed.get_connections().size() > 0, "the war table has a queue button, which needs signing in (%s)" % war._go.text)
	hideout.signin_panel.visible = false
	war._go.pressed.emit()
	_check(hideout.signin_panel.visible and not war.visible, "pressing it signed out opens the sign-in panel")
	hideout.open_map_select()
	Profile.mode = Profile.SOLO
	hideout._update_map_go()
	_check(war._go.text == "START RAID" and not war._go.disabled, "in PvE it says START RAID")
	war._go.pressed.emit()
	_check(hideout.gear_warning.visible and hideout.gear_warning.get_index() > war.get_index(), "and it asks before leaving, over the map")
	hideout.close_gear_warning()
	Profile.mode = Profile.ONLINE
	for info: Dictionary in MapSelect.INFO:
		for boss: Array in info["bosses"]:
			_check(ResourceLoader.exists(MapSelect.PORTRAIT % boss[1]), "%s has a picture on the war table" % boss[0])
	_check(MapSelect.INFO.size() == RaidMap.MAPS.size(), "every raid map has its file on the war table")
	hideout._signin_note.text = "Connecting..."
	hideout._on_connect_failed("Couldn't reach the server.")
	_check(hideout._signin_note.text == "Couldn't reach the server.", "signing in with the server away says so on the sign-in panel")
	hideout.map_select.close()
	RaidMap.scene_path = ""
	hideout._update_raid_button()
	_check(hideout._pvp_cover.visible and hideout._pvp_cover.mouse_filter == Control.MOUSE_FILTER_STOP,
		"PvP before signing in: the stash, loadout and traders are covered (nothing to move or sell)")
	_check(hideout._account_button.visible and hideout._account_button.text == "SIGN IN",
		"in PvP a SIGN IN / ACCOUNT button sits by the badge")
	hideout.signin_panel.visible = false
	hideout._account_button.pressed.emit()
	_check(hideout.signin_panel.visible, "...and opens the account panel")
	hideout.signin_panel.visible = false
	hideout.press_start_raid()
	_check(hideout.signin_panel.visible and not hideout._online_panel.visible, "START RAID in PvP asks to sign in first")
	# 0.40.62: SIGN IN on the main screen, arriving from a PvE stash.
	hideout.switch_mode(Profile.SOLO)
	hideout.sign_in_from_title("account")
	_check(Profile.mode == Profile.ONLINE and hideout.signin_panel.visible, "PLAY PvP on the main screen opens PvP's sign-in")
	_check(GameSettings.play_mode == Profile.ONLINE, "...and the main screen will open on PvP next time")
	# CREATE ACCOUNT has its own page with a confirm box (owner, 2026-11-07); passwords that differ aren't sent.
	(hideout.signin_panel.find_child("SignUp", true, false) as Button).pressed.emit()
	await process_frame
	(hideout._signin_fields["Username"] as LineEdit).text = "tester_1"
	(hideout._signin_fields["Password"] as LineEdit).text = "long password 1"
	(hideout._signin_fields["Confirm"] as LineEdit).text = "long password 2"
	hideout._press_sign_in("sign_up", false)
	_check(hideout._signin_page == "sign_up" and hideout._signin_note.text.contains("don't match") and Network.main.mode == Network.Mode.OFFLINE,
		"creating an account asks for the password twice; a mismatch is caught before anything is sent")
	(hideout.signin_panel.find_child("Back", true, false) as Button).pressed.emit()
	await process_frame
	# The signed-in page has CHANGE USERNAME (0.36.27); empty boxes are caught before anything is sent.
	hideout._show_signin_page("account")
	(hideout.signin_panel.find_child("ChangeName", true, false) as Button).pressed.emit()
	_check(hideout._signin_page == "rename" and hideout.signin_panel.find_child("Rename", true, false) is Button
		and hideout._signin_fields.has("NewName"), "the PvP ACCOUNT page's CHANGE USERNAME opens its own page")
	hideout._press_rename()
	_check(hideout._signin_note.text.contains("new username") and Network.main.mode == Network.Mode.OFFLINE,
		"CHANGE USERNAME with empty boxes is caught before anything is sent")
	hideout._show_signin_page("sign_in")
	await process_frame
	hideout.switch_mode(Profile.SOLO)
	await process_frame
	_check(Profile.mode == Profile.SOLO and Profile.money == solo_money and hideout.screen.stash == Profile.stash
		and Profile.stash.count_of("gold_watch") == solo_watches, "switching back shows the PvE stash")
	_check(hideout.online_badge.state == "offline" and not hideout._pvp_cover.visible, "back in PvE: OFFLINE, no cover")
	# 0.41.45: SIGN IN is the way online, PLAY OFFLINE the way back; a device that remembers you says GO ONLINE.
	hideout._account_button.pressed.emit()
	_check(Profile.mode == Profile.ONLINE and hideout.signin_panel.visible, "SIGN IN from PvE goes online and asks who you are")
	(hideout.signin_panel.find_child("Offline", true, false) as Button).pressed.emit()
	_check(Profile.mode == Profile.SOLO and not hideout.signin_panel.visible and Profile.money == solo_money, "PLAY OFFLINE on the sign-in panel goes back to PvE")
	SessionStore.save("test_token", "tester_1")
	hideout._update_account_button()
	_check(hideout._account_button.text == "GO ONLINE", "a remembered account: GO ONLINE")
	SessionStore.clear()
	hideout.queue_free()
	GameSettings.pvp_stash_forced = false
	await process_frame
	# The remember-me session (plan §5.3): kept, read back, cleared; never a password.
	SessionStore.save("abc123", "tester")
	var session := SessionStore.read()
	_check(session.get("token") == "abc123" and session.get("username") == "tester"
		and not FileAccess.get_file_as_string(SessionStore.PATH).contains("password"), "a session is kept and read back")
	SessionStore.clear()
	_check(SessionStore.read().is_empty(), "signing out clears the session")
	_check(SessionStore.wants_remember(), "remember me is on by default")
	SessionStore.save("abc123", "tester")
	SessionStore.set_remember(false)
	_check(not SessionStore.wants_remember() and SessionStore.read().is_empty(), "remember me off forgets the kept session")
	SessionStore.set_remember(true)
	_check(SessionStore.wants_remember(), "remember me back on")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SessionStore.PREF_PATH))
	var file := FileAccess.open(Profile.PATH, FileAccess.WRITE)
	file.store_string(solo_file)
	file.close()
	Profile._loaded = false
	Profile.load_profile()


func _section_backup() -> void:
	# Save backup (0.25.5, the move to bloxov.com): the whole save as one file, and loading it back.
	Profile.load_profile()
	var money_before := Profile.money
	var sens_before := GameSettings.sensitivity
	var file_text := SaveBackup.pack()
	var read := SaveBackup.read(file_text)
	_check(not read.has("error") and String(read["summary"]).contains(ItemDB.money(money_before)),
		"a backup file reads back and says what's in it (%s)" % read.get("summary", read.get("error")))
	Profile.money = 1
	Profile.save_profile()
	GameSettings.set_sensitivity(2.5)
	SaveBackup.apply(read)
	_check(Profile.money == money_before and is_equal_approx(GameSettings.sensitivity, sens_before),
		"loading a backup puts back the money and settings it had")
	_check(SaveBackup.read("hello").has("error") and SaveBackup.read(JSON.stringify({"format": "bloxov-save", "profile": "{}"})).has("error")
		and SaveBackup.read(JSON.stringify({"format": "bloxov-save", "profile": JSON.stringify({"version": 99})})).has("error"),
		"a file that isn't a save, a damaged one or one from another version is refused")
	# Settings in a file are JSON, and only known settings of the right type are taken.
	var cfg := GameSettings.from_text(JSON.stringify({"controls": {"sensitivity": "fast", "lean_toggle": true}, "audio": {"volume": 1}, "junk": {"x": 1}}))
	_check(not cfg.has_section_key("controls", "sensitivity") and cfg.get_value("controls", "lean_toggle") == true
		and cfg.get_value("audio", "volume") is float and not cfg.has_section("junk"), "a backup's settings are type-checked")
	# OPTIONS has SAVE TO FILE and LOAD FROM FILE.
	var body := VBoxContainer.new()
	root.add_child(body)
	OptionsPage.build(body)
	_check(body.get_node_or_null("BackupRow/SaveBackup") != null and body.get_node_or_null("BackupRow/LoadBackup") != null
		and body.get_node_or_null("BackupConfirm/Yes") != null, "OPTIONS has save backup buttons")
	# (0.41.25) PRIVACY and CREDITS are there too: web players skip the main screen.
	var privacy := body.get_node("PrivacyText") as Label
	var credits := body.get_node("CreditsText") as Label
	(body.get_node("AboutRow/Privacy") as Button).pressed.emit()
	_check(privacy.visible and not credits.visible and privacy.text.contains("DELETE PvP ACCOUNT"), "OPTIONS: PRIVACY opens")
	(body.get_node("AboutRow/Credits") as Button).pressed.emit()
	_check(credits.visible and not privacy.visible, "OPTIONS: CREDITS opens in its place")
	(body.get_node("AboutRow/Credits") as Button).pressed.emit()
	_check(not credits.visible, "OPTIONS: pressing it again closes it")
	body.queue_free()


func _section_keybinds() -> void:
	# Rebinding (0.26.0, Keybinds update): one key per action, saved with the settings, swaps on a clash.
	Keybinds.reset_all()
	_check(Keybinds.name_of("interact") == "F" and Keybinds.cap("inventory") == "TAB" and Keybinds.cap("jump") == "SPC"
		and Keybinds.name_of("aim") == "Right mouse", "default keys read off the input map (F, TAB, SPC, Right mouse)")
	var g := InputEventKey.new()
	g.physical_keycode = KEY_G
	_check(Keybinds.bind("interact", g)["ok"] and Keybinds.name_of("interact") == "G", "use can be put on G")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_G
	press.pressed = true
	press.shift_pressed = true
	_check(press.is_action_pressed("interact"), "G works as use, even with Shift held (sprinting)")
	_check("G search/loot" in (load("res://scripts/hud.gd") as Script).call("controls_text"),
		"the pause menu's controls list shows the rebound key (G search/loot, 0.40.4)")
	_check(LootUI.raid_hint().contains("Tab/G close"), "so does the inventory's hint line (%s)" % LootUI.raid_hint())
	var up_key := InputEventKey.new()
	up_key.physical_keycode = KEY_UP
	Keybinds.bind("move_forward", up_key)
	_check("Up/A/S/D move" in (load("res://scripts/hud.gd") as Script).call("controls_text"), "arrow keys aren't run together in that list")
	var aim_was := PromptHUD.cancel_key()
	var x_key := InputEventKey.new()
	x_key.physical_keycode = KEY_X
	Keybinds.bind("aim", x_key)
	_check(aim_was == "mouse" and PromptHUD.cancel_key() == "X", "the TO CANCEL hint shows the right mouse button, or Aim's key once it's moved")
	var r := InputEventKey.new()
	r.physical_keycode = KEY_R
	var swap := Keybinds.bind("interact", r)
	_check(Keybinds.name_of("interact") == "R" and Keybinds.name_of("reload") == "G" and String(swap["note"]).contains("Reload"),
		"taking reload's key swaps reload onto the old one (%s)" % swap["note"])
	var ctrl := InputEventKey.new()
	ctrl.physical_keycode = KEY_CTRL
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	var mouse4 := InputEventMouseButton.new()
	mouse4.button_index = MOUSE_BUTTON_XBUTTON1
	_check(Keybinds.refusal(ctrl, true) != "" and Keybinds.refusal(ctrl, false) == "" and Keybinds.refusal(esc, false) != ""
		and Keybinds.refusal(wheel, false) != "" and Keybinds.refusal(mouse4, true) == "",
		"Ctrl is refused in the browser only; Escape and the wheel never; mouse 4 is fine")
	wheel.pressed = true
	mouse4.pressed = true
	_check(not Keybinds.is_click(wheel) and Keybinds.is_click(mouse4), "scrolling a menu isn't a click to get back in (0.40.72)")
	mouse4.pressed = false
	_check(Keybinds.bind("crouch", mouse4)["ok"] and Keybinds.cap("crouch") == "M4", "crouch on mouse 4 (key cap M4)")
	# Saved with the settings, and a hand-made file can't double keys up or sneak in refused ones.
	var text := GameSettings.save_text()
	Keybinds.reset_all()
	GameSettings.replace_with(text)
	_check(Keybinds.name_of("interact") == "R" and Keybinds.name_of("reload") == "G" and Keybinds.cap("crouch") == "M4",
		"rebound keys come back from the saved settings")
	Keybinds.load_saved({"jump": "key:%d" % KEY_ESCAPE, "map": "key:%d" % KEY_R, "extracts": 5, "sprint": "junk"})
	_check(Keybinds.name_of("jump") == "Space" and Keybinds.name_of("map") == "M" and Keybinds.name_of("extracts") == "O"
		and Keybinds.name_of("sprint") == "Shift", "bad or doubled saved keys fall back to the defaults")
	# Key caps fit any key; the hotbar shows the keys its slots are on.
	_check(Hearing.SHOT_MAX_RANGE == 150.0 and Hearing.FAR_AT_ONCE == 4, "far shots: none past 150 m, 4 at once (0.38.13)")
	_check(HudStyle.keycap_width("F", 22) == 22.0 and HudStyle.keycap_width("TAB", 22) > 22.0, "key caps widen for longer names")
	_check(HotbarHUD.slot_action(0) == "weapon_1" and HotbarHUD.slot_action(2) == "hotbar_3"
		and HotbarHUD.slot_action(3) == "hotbar_4" and HotbarHUD.slot_action(4) == "hotbar_5" and HotbarHUD.slot_action(5) == "melee",
		"hotbar slots map to their actions: 1, 2, 3, 4, 5, V")
	# OPTIONS: a row per action; click its button, press a key.
	Keybinds.reset_all()
	var body := VBoxContainer.new()
	root.add_child(body)
	OptionsPage.build(body)
	var button := body.get_node_or_null("Key_heal/Bind") as Button
	_check(button != null and button.text == "H" and body.get_node_or_null("KeysHeading/ResetKeys") != null,
		"OPTIONS lists the controls with their keys and RESET KEYS")
	if button != null:
		button.pressed.emit()
		_check(button.text == "PRESS A KEY...", "clicking a control waits for a key")
		var j := InputEventKey.new()
		j.physical_keycode = KEY_J
		j.pressed = true
		root.push_input(j)
		_check(Keybinds.name_of("heal") == "J" and button.text == "J", "pressing J puts heal on J")
		button.pressed.emit()
		var cancel := InputEventKey.new()
		cancel.physical_keycode = KEY_ESCAPE
		cancel.pressed = true
		root.push_input(cancel)
		_check(Keybinds.name_of("heal") == "J" and button.text == "J", "Escape cancels without changing it")
		(body.get_node("KeysHeading/ResetKeys") as Button).pressed.emit()
		_check(Keybinds.name_of("heal") == "H" and button.text == "H", "RESET KEYS puts the defaults back")
	body.queue_free()
	Keybinds.reset_all()


func _section_mouse() -> void:
	# 0.17.7: a fast turn (big moves that build up and keep going) must not be dropped as a glitch;
	# a lone huge jump out of slow movement still is, but never twice in a row.
	var t := 100000
	var used := 0
	for move in [20.0, 60.0, 180.0, 450.0, 900.0, 1400.0, 1200.0, 800.0, 300.0]:
		t += 16
		if not player.is_mouse_spike(move, t):
			used += 1
	_check(used == 9, "a fast turn on a high-DPI mouse is used in full (%d of 9 moves)" % used)
	t += 16
	_check(not player.is_mouse_spike(5.0, t), "a slow move is used")
	t += 16
	_check(player.is_mouse_spike(1500.0, t), "a lone huge jump out of a slow move is dropped")
	t += 16
	_check(not player.is_mouse_spike(1500.0, t), "a second big move in a row is used (a real flick)")
	t += 500
	_check(player.is_mouse_spike(900.0, t) and not player.is_mouse_spike(950.0, t + 16), "a flick from rest loses at most one move")


func _section_ghost_stack() -> void:
	# Using up a stack while it's being dragged (e.g. a heal finishing mid-drag) mustn't leave an empty
	# "ghost" stack behind where it's dropped.
	inv.clear()
	inv.add("bandage", 1)
	var found := inv.find("bandage")
	var from: GridInventory = found[0]
	var stack: ItemStack = found[1]
	var to := inv.pockets if from != inv.pockets else inv.secure
	var bag := LootContainer.spawn_bag(main, player.global_position + Vector3(3, 0, 0), "Ghost Test", [["phone", 1]])
	loot_ui.open_for(bag)
	await _frames(2)  # let the containers lay out the grid views
	var target_view: GridView = null
	for view in loot_ui._views:
		if view is GridView and (view as GridView).grid == to:
			target_view = view
	var free_cell := Vector2i(to.width - 1, to.height - 1)
	loot_ui.start_drag(from, stack, Vector2(GridView.CELL, GridView.CELL) * 0.5)
	_check(loot_ui.drag_stack == stack, "drag a 1-count bandage stack")
	inv.take("bandage", 1)
	_check(stack.count == 0 and inv.count_of("bandage") == 0, "the dragged bandage gets used up mid-drag")
	# Point the mouse at a free cell of another grid, then let go there.
	if target_view != null:
		var motion := InputEventMouseMotion.new()
		# Input events are in window pixels; the UI may be scaled (stretch mode), so convert.
		var point := target_view.global_position + (Vector2(free_cell) + Vector2(0.5, 0.5)) * GridView.CELL
		motion.position = root.get_screen_transform() * point
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		loot_ui._update_drag()
	_check(loot_ui.hover_view == target_view and target_view != null, "the drag hovers the %s grid" % to.title)
	loot_ui._finish_drag()
	var ghosts := 0
	for any_stack in inv.all_stacks():
		if any_stack.count <= 0:
			ghosts += 1
	_check(ghosts == 0, "no empty ghost stack is left in the inventory (%d)" % ghosts)
	loot_ui.close()
	bag.queue_free()


func _section_matchmaking() -> void:
	# Owner rules (0.7.3): duo parties by code, solos and duos share the queue, 2-6 players per raid,
	# a countdown once 2 are waiting, parties never split, no late joining, "start now" for one party.
	var mm := Matchmaker.new()
	mm.queue_countdown = 30.0
	# Squads spawn together (owner, 0.9.5): one spawn slot per squad, places side by side.
	var slots := Matchmaker.spawn_slots([[11, 12], [13], [14, 15]], 42)
	_check(slots[11][0] == slots[12][0] and slots[11][1] == 0 and slots[12][1] == 1 and slots[13][0] != slots[11][0]
		and slots[14][0] != slots[11][0] and slots[14][0] != slots[13][0] and slots == Matchmaker.spawn_slots([[11, 12], [13], [14, 15]], 42),
		"each squad gets its own spawn, squadmates side by side (%s)" % str(slots))
	var points := main.get_node("PlayerSpawns").get_children()
	var first := Raid.spawn_position(points, 1, 0)
	var second := Raid.spawn_position(points, 1, 1)
	var wrapped := Raid.spawn_position(points, points.size() + 1, 0)
	_check(is_equal_approx(first.distance_to(second), Raid.SQUAD_SPACING) and first.distance_to(wrapped) > 3.0
		and Raid.spawn_position(points.duplicate(), 1, 0) == first, "spawn slots: the same point on every machine, squadmates next to each other")
	# Every point gets used (0.17.13, owner: online, a lone squad always started at the first point): slot 0 over
	# many raid seeds lands on each point about as often.
	var used := {}
	for seed_value in 400:
		var at := Raid.spawn_position(points, 0, 0, seed_value)
		used[at] = int(used.get(at, 0)) + 1
	var fair := used.size() == points.size() and used.values().all(func(n: int) -> bool: return n > 400 / points.size() / 2)
	_check(fair, "spawn points are used evenly over raids (%d points: %s)" % [points.size(), used.values()])
	for peer in [1, 2, 3, 4, 5, 6, 7]:
		mm.add_player(peer, "P%d" % peer)
	_check(mm.parties.size() == 7 and mm.party_of(1)["members"] == [1], "everyone starts in a party of their own (with a code)")
	var code1: String = mm.players[1]["party"]
	_check(mm.join_party(2, code1.to_lower()) == "" and mm.party_of(2)["members"] == [1, 2], "a friend joins your party with your code")
	_check(mm.join_party(3, code1).contains("full"), "parties are duos at most")
	_check(mm.join_party(3, "ZZZZ").begins_with("No party"), "a wrong code says so")
	_check(mm.set_queued(2, true).contains("leader"), "only the party leader queues")
	_check(mm.set_queued(1, true) == "" and mm.queued_count() == 2, "the duo is in the queue (2 players)")
	mm.tick(1.0)
	_check(mm.countdown_left > 28.0 and mm.raids.is_empty(), "2 waiting: the countdown starts, no raid yet")
	mm.set_queued(3, true)
	mm.tick(28.5)
	var started := mm.tick(1.0)
	_check(started.size() == 1 and mm.raids[started[0]]["players"].size() == 3, "when the countdown ends, everyone waiting gets one raid (3)")
	# AI PMC fill rule (0.36.0; 0.38.13 owner: a minute's wait, then bots fill the lobby to 6 PMCs).
	var bm := Matchmaker.new()
	_check(bm.bots_for_map(0) and bm.bots_for_map(1), "AI PMCs are on for Frontlines and Riptide (owner, 0.36.26 and 0.36.35)")
	var rm := Matchmaker.new()
	rm.add_player(31, "R31")
	rm.add_player(32, "R32")
	rm.set_map(31, 1)
	rm.set_queued(31, true)
	rm.set_queued(32, true)
	var rm_started := rm.tick(91.0)
	rm_started.append_array(rm.tick(1.0))
	var rm_maps := {}
	for id in rm_started:
		if int(rm.raids[id]["bots"]) > 0: rm_maps[int(rm.raids[id]["map"])] = rm.raids[id]["players"]
	_check(rm_started.size() == 2 and rm_maps.get(0, []) == [32] and rm_maps.get(1, []) == [31],
		"a lone player on either map gets bots after a minute (%s)" % rm_maps)
	rm.bot_maps = [0]
	rm.raids.clear()
	rm.add_player(33, "R33")
	rm.set_map(33, 1)
	rm.set_queued(33, true)
	var rm_wait := rm.tick(91.0)
	rm_wait.append_array(rm.tick(1.0))
	_check(rm_wait.is_empty(), "a map left out of bot_maps keeps a lone player waiting")
	bm.bot_maps = []
	for peer in [21, 22, 23, 24]:
		bm.add_player(peer, "B%d" % peer)
	bm.set_queued(21, true)
	bm.tick(100.0)
	_check(bm.raids.is_empty() and bm.countdown_left < 0.0, "bots off: a lone player waits for company, no raid")
	bm.bot_maps = [0]
	bm.tick(1.0)
	_check(bm.countdown_left > 58.0 and bm.countdown_left <= 60.0 and bm.raids.is_empty(), "bots on: a lone player's wait is 60 s (%.1f)" % bm.countdown_left)
	bm.tick(57.0)
	_check(bm.raids.is_empty(), "no raid before the minute is up")
	var lone_started := bm.tick(3.0)
	_check(lone_started.size() == 1 and bm.raids[lone_started[0]]["players"] == [21]
		and int(bm.raids[lone_started[0]]["bots"]) == 5, "after a minute the lone player gets a raid filled to 6 PMCs with 5 bots (0.38.13: %s)" % str(bm.raids.get(lone_started[0], {}).get("bots")))
	bm.leave_raid(21)
	bm.set_queued(22, true)
	bm.tick(5.0)
	bm.set_queued(23, true)
	bm.tick(1.0)
	_check(bm.countdown_left > 53.0 and bm.countdown_left <= 54.5, "a second player doesn't restart the minute that began with the first (%.1f)" % bm.countdown_left)
	var duo_started := bm.tick(55.0)
	_check(duo_started.size() == 1 and int(bm.raids[duo_started[0]]["bots"]) == 4, "2 real players: 4 bots fill the lobby to 6")
	_check(Matchmaker.bots_for(1, 7, 6) == 5 and Matchmaker.bots_for(5, 7, 6) == 1 and Matchmaker.bots_for(6, 7, 6) == 0, "filling to 6: bots make up whatever real players don't")
	var counts := {0: 0, 1: 0, 2: 0, 3: 0, 4: 0}
	var four := 0
	for seed_value in 2000:
		counts[Matchmaker.bots_for(1, seed_value)] += 1
		if Matchmaker.bots_for(0, seed_value) == 4:
			four += 1
	_check(Matchmaker.bots_for(3, 7) in [0, 1] and Matchmaker.bots_for(6, 7) == 0 and counts[3] > 350 and counts[3] < 650 and four > 400 and four < 600 and counts[2] > 1400,
		"bot counts: 3 PMCs in all, 4 in about 1 raid in 4, none once real players fill the raid (%s)" % str(counts))
	# Player-count line for the server log (0.25.13): counts only, no names.
	var stats := mm.stats_line()
	_check(stats.contains("7 online (4 in the hideout, 3 in 1 raids)") and stats.contains("peak 7, 7 joins, 1 raids")
		and not stats.contains("P1"), "the server log's player count adds up (%s)" % stats)
	_check(mm.stats_data() == {"online": 7, "hideout": 4, "in_raids": 3, "raids": 1}, "the player history gets the same counts, numbers only (%s)" % mm.stats_data())
	var raid: Dictionary = mm.raids[started[0]]
	_check(raid["teams"][1] == raid["teams"][2] and raid["teams"][1] != raid["teams"][3], "the duo are teammates, the solo isn't")
	_check(mm.join_party(4, code1).contains("full") and mm.set_queued(1, true).contains("back from"), "no joining or queueing a party that's in a raid")
	# A full raid starts at once; a duo isn't split to fill the last spot.
	mm.join_party(5, mm.players[4]["party"])
	for peer in [4, 6, 7]:
		mm.set_queued(peer, true)
	mm.leave_raid(3)
	mm.set_queued(3, true)
	_check(mm.queued_count() == 5, "5 waiting (a duo and three solos)")
	started = mm.tick(0.1)
	_check(started.is_empty(), "5 waiting: still counting down")
	mm.add_player(8, "P8")
	mm.add_player(9, "P9")
	mm.join_party(9, mm.players[8]["party"])
	mm.set_queued(8, true)
	started = mm.tick(0.1)
	_check(started.size() == 1 and mm.raids[started[0]]["players"].size() == 5 and mm.queued_count() == 2,
		"7 waiting: a raid starts at once with the first 5 (the last duo isn't split up; they wait)")
	mm.leave_raid(3)
	mm.set_queued(3, false)
	mm.leave_party(9)
	mm.tick(5.0)
	_check(mm.countdown_left < 0.0 and mm.queued_count() == 0, "a party that changes leaves the queue (no countdown)")
	# Start now, raids ending, people leaving.
	mm.leave_raid(1)
	mm.leave_raid(2)
	_check(not mm.raids.has(1), "a raid closes when everyone has left it")
	var why := []
	_check(mm.start_now(1, why) != 0 and mm.players[2]["raid"] == mm.players[1]["raid"], "start now: a raid with just your party")
	mm.remove_player(2)
	_check(mm.party_of(1)["members"] == [1], "a partner going offline leaves you in your party")
	mm.add_player(10, "  ")
	_check(mm.players[10]["name"] == "Player 10", "a blank name gets a default")
	mm.add_player(11, "  Big\tBoss  [x]  ")
	mm.add_player(12, "sh1t head")
	mm.add_player(13, "f u c k")
	_check(mm.players[11]["name"] == "BigBoss x" and mm.players[12]["name"] == "Player 12" and mm.players[13]["name"] == "Player 13",
		"names are cleaned for other players: odd characters dropped, rude words (even spelled with numbers or spaces) replaced (%s)"
		% [[mm.players[11]["name"], mm.players[12]["name"], mm.players[13]["name"]]])
	_check(NameFilter.clean("Torpedo Grape", "x") == "Torpedo Grape" and NameFilter.clean("abcdefghijklmnopqrstu", "x").length() == NameFilter.MAX_LENGTH,
		"ordinary names stay as they are (cut to 16 letters)")


func _section_net() -> void:
	# Multiplayer over a real WebSocket server with three players, all in this one process. Each gets its own
	# branch of the tree with its own multiplayer API, so they talk over localhost like separate machines.
	var server := _net_peer("NetServer")
	var c1 := _net_peer("NetClient1")
	var c2 := _net_peer("NetClient2")
	var c3 := _net_peer("NetClient3")
	_check(server.start_server(19081) == OK and server.mode == server.Mode.SERVER, "server starts")
	server.matchmaker.queue_countdown = 0.3
	var log := {}
	for c in [c1, c2, c3]:
		log[c] = []
		c.connected.connect(func() -> void: log[c].append("connected"))
		c.connect_failed.connect(func(reason: String) -> void: log[c].append(reason))
		c.raid_started.connect(func() -> void: log[c].append("raid"))
		c.notice.connect(func(text: String) -> void: log[c].append(text))
	var nv: int = server.net_version()
	_check(nv >= 1, "the net version is set in project.godot")
	_check(server.join_problem(str(nv)) == "", "the same net version can come online")
	_check(server.join_problem("0.35.1") == "update" and server.join_problem("") == "update", "an old game (it sends its game version) is told to update")
	_check(server.join_problem(str(nv - 1)) == "update", "a lower net version is told to update")
	_check(server.join_problem(str(nv + 1)) == "server_updating", "a higher net version is told the server is updating")
	_check(server.join_problem(str(nv)) == "" and server.version() != "0.0.1", "a different game version with the same net version still joins (it sends only the net version)")
	_check(Network.reason_text("update").contains("update is out") and Network.reason_text("server_updating").contains("The server is updating"), "the reserved reasons turn into text")
	c1.go_online("localhost:19081", "Alpha")
	c2.go_online("localhost:19081", "Bravo")
	c3.go_online("localhost:19081", "Charlie")
	await _until(func() -> bool: return [c1, c2, c3].all(func(c: Network) -> bool: return c.is_client() and c.party_code != ""))
	_check([c1, c2, c3].all(func(c: Network) -> bool: return log[c].has("connected") and c.party_code.length() == 4), "three players come online, each with a party code")

	c2.join_party(c1.party_code)
	await _until(func() -> bool: return c1.party_names.size() == 2 and c2.party_code == c1.party_code)
	_check(c1.party_names == PackedStringArray(["Alpha", "Bravo"]) and c1.is_leader and not c2.is_leader, "Bravo joins Alpha's party (Alpha leads)")
	c2.set_queued(true)
	await _until(func() -> bool: return not log[c2].is_empty() and log[c2][-1].contains("leader"))
	_check(log[c2][-1].contains("leader"), "the server tells a non-leader they can't queue")
	# Hideout visits (0.39.0): a party mate's hideout place goes to the rest of the party in the hideout, only the
	# looks part of it, and to nobody outside the party.
	var c1_peer: int = c1.multiplayer.get_unique_id()
	var hideout_walk := [Vector3(2, 0.1, 3), 0.5, 0.2, 0.7, Hitbox.FLAG_CROUCH | Hitbox.FLAG_DEAD | Hitbox.FLAG_HIT]
	await _until(func() -> bool:
		c1.send_hideout_state(hideout_walk)
		return c2.hideout_mates.has(c1_peer))
	var heard_mate: Array = c2.hideout_mates.get(c1_peer, ["", "", [], 0.0])
	_check(heard_mate[0] == "Alpha" and (heard_mate[2] as Array).size() == 5 and (heard_mate[2][0] as Vector3).is_equal_approx(Vector3(2, 0.1, 3))
		and int(heard_mate[2][4]) == Hitbox.FLAG_CROUCH and float(heard_mate[2][3]) == 0.0,
		"Bravo sees party mate Alpha walking round the hideout (crouched; no death, hits or lean passed on)")
	_check(c3.hideout_mates.is_empty() and not c1.hideout_mates.has(c1_peer), "nobody outside the party sees it, and you don't see yourself")
	var hv := HideoutVisits.new()
	root.add_child(hv)
	hv.sync({c1_peer: ["Alpha", "", hideout_walk, 10.0]}, 10.5)
	var mate_body: RemotePlayer = hv.mates.get(c1_peer)
	_check(mate_body != null and mate_body.player_name == "Alpha" and mate_body.teammate, "the hideout shows a party mate with their name tag")
	hv.sync({c1_peer: ["Alpha", "", hideout_walk, 10.0]}, 10.0 + HideoutVisits.GONE_AFTER + 0.5)
	_check(hv.mates.is_empty(), "a mate who stops sending (a raid, gone offline) leaves the hideout")
	hv.queue_free()
	# Part 2: the party leader's hideout look goes to the party; anyone else's is dropped.
	var host_look := HostView.of_profile()
	host_look["truck"] = ["frame"]
	host_look["pet"] = "robot"   # (one Alpha never bought)
	c2.send_hideout_look({"raids": 999})
	c1.send_hideout_look(host_look)
	await _until(func() -> bool: return c2.hideout_host.size() == 3)
	_check(c2.hideout_host.size() == 3 and c2.hideout_host[0] == "Alpha" and c1.hideout_host.is_empty()
		and HostView.clean(c2.hideout_host[1])["truck"] == ["frame"], "the leader's hideout look reaches the party (a non-leader's doesn't)")
	_check(c2.hideout_host[1]["pet"] == "ginger", "a shop pet the leader doesn't own shows as the ginger cat")
	var cleaned := HostView.clean({"decor": {"poster": "nova", "flag": "made_up"}, "raids": -5, "traders": {"guns": 99}, "truck": ["frame", "rocket"], "note": "hi"})
	_check(cleaned["decor"] == {"poster": "nova"} and cleaned["raids"] == 0 and cleaned["traders"]["guns"] == 9 and cleaned["truck"] == ["frame"]
		and not cleaned.has("note"), "a hideout look from the network is cleaned (known decor and parts, sane numbers, nothing else)")
	var hv2 := HideoutVisits.new()
	root.add_child(hv2)
	hv2.show_host("Alpha", cleaned)
	_check(HostView.active() and HostView.decor_showing("poster") == "nova" and HostView.decor_showing("flag") == String(Decor.SPOTS["flag"][0][0])
		and HostView.truck() == ["frame"] and HostView.stat("raids") == 0, "visiting shows the leader's corner, record and truck")
	hv2.show_host("", {})
	_check(not HostView.active() and HostView.stat("raids") == int(Profile.stats.get("raids", 0)), "back home shows your own")
	hv2.queue_free()
	# Part 3: a range shot or a bag punch reaches the party mate (not someone outside the party).
	c1.send_hideout_act("shot", Vector3(1, 1.5, 2), Vector3(1, 1.5, 40), "ak")
	await _until(func() -> bool: return not c2.hideout_acts.is_empty())
	_check(not c2.hideout_acts.is_empty() and c2.hideout_acts[0][1] == "shot" and c2.hideout_acts[0][4] == "ak" and c3.hideout_acts.is_empty(),
		"a range shot reaches the party mate in the hideout, nobody else")
	c2.hideout_acts.clear()
	var ghost_text := Operators.to_text(Operators.by_id("ghost")["look"])
	c1.set_look(ghost_text)   # (the wardrobe, 0.21.6)
	c1.set_queued(true)
	c3.set_queued(true)
	await _until(func() -> bool: return [c1, c2, c3].all(func(c: Network) -> bool: return c.in_raid))
	_check([c1, c2, c3].all(func(c: Network) -> bool: return c.in_online_raid() and log[c].has("raid")), "the queue puts all three in one raid")
	_check(c1.raid_seed == c3.raid_seed and absf(c1.raid_time_left - c1.RAID_TIME) < 5.0 and c1.player_count() == 3,
		"same raid: same extract seed, a fresh clock, 3 players")
	var c1_id: int = c1.multiplayer.get_unique_id()
	var c2_id: int = c2.multiplayer.get_unique_id()
	_check(server._party_not_back(c1_id) != "" and server._not_back.size() == 3,
		"nobody's party can start another raid until everyone's game says they're back (even after the server closes the raid)")
	_check(c1.teammates == [c2_id] and c3.teammates.is_empty() and c1.names.get(c2_id) == "Bravo"
		and BotNames.is_bot_name(c3.names.get(c1_id)) and c3.names.get(c1_id) != c3.names.get(c2_id) and not c3.names.values().has("Alpha"),
		"Alpha and Bravo are teammates and see each other's names; to Charlie, a stranger, they're %s" % [c3.names])
	_check(c3.looks.get(c1_id) == ghost_text and c3.looks.has(c2_id), "everyone in the raid gets Alpha's look from the wardrobe")
	_check(c1.raid_spawn.size() == 2 and c1.raid_spawn[0] == c2.raid_spawn[0] and c1.raid_spawn[1] != c2.raid_spawn[1]
		and c3.raid_spawn[0] != c1.raid_spawn[0], "squads spawn together, other squads elsewhere (%s %s %s)" % [c1.raid_spawn, c2.raid_spawn, c3.raid_spawn])

	# States are relayed within the raid: Charlie sees Alpha where Alpha is, and never sees himself.
	var sent := [Vector3(4, 0.1, -6), 1.2, 0.3, 1.0, RemotePlayer.FLAG_CROUCH]
	await _until(func() -> bool:
		c1.send_state(sent)
		return c3.states.has(c1_id) and c3.states[c1_id][0].is_equal_approx(Vector3(4, 0.1, -6)))
	_check(c3.states.has(c1_id) and c3.states[c1_id] == sent, "Charlie sees Alpha's position, facing, crouch and lean")
	_check(not c3.states.has(c3.multiplayer.get_unique_id()), "you don't see yourself as another player")
	_check(not Network.is_valid_state([Vector3.ZERO, "hi"]) and Network.is_valid_state(RemotePlayer.capture(player)),
		"the server only relays well-formed states")

	# Reviving goes through the server: only your squad, only close by, only after holding F long enough.
	server.revive_min_hold = 0.1
	var revive_log := []
	c2.revive_changed.connect(func(on: bool) -> void: revive_log.append(on))
	c2.revived.connect(func() -> void: revive_log.append("up"))
	await _until(func() -> bool:
		c2.send_state([Vector3(4, 0.1, -7), 0.0, 0.0, 0.0, Hitbox.FLAG_DOWNED])
		c1.send_state([Vector3(4, 0.1, -6), 0.0, 0.0, 0.0, 0])
		return server.can_revive(c1_id, c2_id))
	var c3_id: int = c3.multiplayer.get_unique_id()
	_check(server.can_revive(c1_id, c2_id) and not server.can_revive(c3_id, c2_id) and not server.can_revive(c2_id, c1_id),
		"only a teammate who is up can revive a downed player")
	c3.send_reviving(c2_id, true)
	c3.send_revive(c2_id)
	c1.send_reviving(c2_id, true)
	c1.send_revive(c2_id)
	await _until(func() -> bool: return revive_log.size() >= 2)
	_check(revive_log == [true, false], "a revive that wasn't held long enough doesn't count (%s)" % str(revive_log))
	revive_log.clear()
	c1.send_reviving(c2_id, true)
	await _until(func() -> bool: return revive_log.size() >= 1)
	OS.delay_msec(150)
	c1.send_revive(c2_id)
	await _until(func() -> bool: return revive_log.size() >= 2)
	_check(revive_log == [true, "up"], "the downed player sees the revive start, then gets back up (%s)" % str(revive_log))
	c1.send_state(sent)

	# Pings (PingHUD) go through the server to teammates only; one that can't be is dropped.
	var pinged := {c1: [], c2: [], c3: []}
	for c: Network in pinged:
		c.marked.connect(func(peer: int, kind: int, pos: Vector3, target: String) -> void: pinged[c].append([peer, kind, pos, target]))
	c1.send_mark(PingHUD.Kind.ENEMY, Vector3(10, 1, -20), "")
	c1.send_mark(PingHUD.Kind.LOOT, Vector3(5, 1, -9), "NoSuchCrate")
	c1.send_mark(PingHUD.Kind.SPOT, Vector3(5000, 1, 0), "")
	c1.send_mark(99, Vector3(1, 1, 1), "")
	c1.send_mark(PingHUD.Kind.SPOT, Vector3(NAN, 1, 1), "")
	c1.send_mark(PingHUD.Kind.CLEAR, Vector3(10, 1, -20), "")
	await _until(func() -> bool: return pinged[c2].size() >= 3)
	_check(pinged[c2] == [[c1_id, PingHUD.Kind.ENEMY, Vector3(10, 1, -20), ""], [c1_id, PingHUD.Kind.LOOT, Vector3(5, 1, -9), ""],
		[c1_id, PingHUD.Kind.CLEAR, Vector3(10, 1, -20), ""]],
		"Bravo gets Alpha's pings; ones too far off, of no kind or nowhere are dropped, and made-up loot has no name (%s)" % [pinged[c2]])
	_check(pinged[c3].is_empty() and pinged[c1].is_empty(), "a stranger in the raid never gets them, nor does Alpha get their own back")
	_check(PingHUD.Kind.size() == Network.MARK_KINDS and PingHUD.REACH < Network.MARK_REACH, "the server knows every kind of ping and how far they reach")

	# The raid shows other players as bodies, drawn smoothly between updates, and removes them when they leave.
	var net_raid := main.get_node("NetRaid") as NetRaid
	Network.main.looks[77] = ghost_text
	net_raid.sync_remotes({77: [Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, 0]})
	var body: RemotePlayer = net_raid.remotes.get(77)
	Network.main.looks.erase(77)
	_check(body != null and (body.model as PixelModel).outfit.values().all(func(v) -> bool: return v == "nova")
		and (body.model as PixelModel).outfit_slots().has("Hat"), "another player with no character tag is VEGA in her first skin (0.39)")
	Network.main.looks[78] = ghost_text + "1052"
	net_raid.sync_remotes({77: [Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, 0], 78: [Vector3(3, 0.1, -12), 0.0, 0.0, 0.0, 0]})
	var voss_body: RemotePlayer = net_raid.remotes.get(78)
	Network.main.looks.erase(78)
	_check(voss_body != null and (voss_body.model as PixelModel).outfit.values().all(func(v) -> bool: return v == "field"),
		"another player is the character they play, in their skin (VOSS, field)")
	_check(body != null and body.global_position.is_equal_approx(Vector3(2, 0.1, -12)) and body.collision_layer == 2, "another player appears as a body on the player layer")
	body.set_process(false)
	body._buffer.clear()
	body.push_state([Vector3(0, 0.1, -12), 0.0, 0.0, 0.0, 0], 10.0)
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 1.0, RemotePlayer.FLAG_CROUCH], 10.05)
	body.update_view(10.025, 0.016)
	_check(is_equal_approx(body.global_position.x, 1.0), "between two updates the body is drawn halfway (x %.2f)" % body.global_position.x)
	for i in 60:
		body.update_view(10.05, 0.016)
	_check(body.pose.joint("Hips").position.y < 0.4 and body.head_shape.position.y < 1.2 and body.head_shape.position.x > 0.2,
		"a crouching, leaning player looks it (and their head hitbox moves with it)")
	# 0.23: they kneel (not squashed), and the head box is right where the model's head is (owner: precise).
	var head_gap := (body.pose.joint("Neck").global_transform * BodyPose.HEAD_MID).distance_to(body.head_shape.global_position)
	_check(is_equal_approx(body.model.scale.y, 1.0) and head_gap < 0.03,
		"a crouching player kneels, its head box on its head (%.3f m off)" % head_gap)
	# 0.25.22 (owner: "my legs turned backwards"): legs bent to kneel keep their front to the front, and standing up
	# again leaves them that way.
	var shin_front := body.model.global_basis.inverse() * body.pose.joint("KneeL").global_basis.z
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, 0], 10.055)
	for i in 120:
		body.update_view(10.055, 0.016)
	var stood_front := body.model.global_basis.inverse() * body.pose.joint("KneeL").global_basis.z
	_check(shin_front.z > 0.5 and stood_front.z > 0.9,
		"kneeling and after standing up, their legs face forward (%.2f, %.2f)" % [shin_front.z, stood_front.z])
	# The fitted boxes (Hitbox) still match the model in each pose (after changing the model or a pose, re-run
	# tools/fit_hitboxes.gd and paste its numbers into hitbox.gd).
	# (Measured on the PMC model: every character has its body and the same hitboxes, 0.39.)
	var off := 0.0
	var fit_model: Node3D = LootUI.CHARACTER_MODEL.instantiate()
	fit_model.set_script(LootUI.PIXEL_MODEL_SCRIPT)
	main.add_child(fit_model)
	var fit_pose := BodyPose.new(fit_model)
	for fit: Array in [[{"crouch": 1.0}, Hitbox.CROUCH_PARTS], [{"prone": 1.0}, Hitbox.PRONE_PARTS], [{"downed": 1.0}, Hitbox.DOWNED_PARTS]]:
		var measured := fit_pose.measure(fit[0])
		for i in measured.size():
			var want: Array = fit[1][i]
			off = maxf(off, maxf((measured[i][0] as Vector3).distance_to(want[0]), (measured[i][1] as Vector3).distance_to(want[1])))
			off = maxf(off, absf(measured[i][3] - want[3]))
	fit_model.free()
	_check(off < 0.01, "the crouch, prone and downed hitboxes fit the model (%.3f m off)" % off)
	_check(absf(Hitbox.CROUCH_PARTS[0][0].y - Hitbox.CROUCH_HEAD) < 0.002,
		"a crouching player's head box keeps its old height (owner)")
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.5, 0.0, 0], 10.06)
	for i in 60:
		body.update_view(10.06, 0.016)
	_check(absf(body.head_pivot.rotation.x - 0.5) < 0.02 and body.head_pivot.get_child_count() >= 3 and body.gun_model.rotation.x == 0.0,
		"looking up tilts their head, not their gun (owner)")
	_check(not body.gun_model.visible, "an unarmed player shows no gun")
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, RemotePlayer.FLAG_ARMED], 10.07)
	body.update_view(10.07, 0.016)
	_check(body.gun_model.visible and RemotePlayer.capture(player)[4] & RemotePlayer.FLAG_ARMED, "a player holding a gun shows it")
	# 0.25.19 (owner: arms and gun stuck through a pillar): right up against a wall the gun is pulled in and raised,
	# nothing past the front of their body's collision; back out in the open it's held out again.
	var muzzle_z := func() -> float: return body.to_local(body.gun_model.get_node("Muzzle").global_position).z
	for i in 30:
		body.update_view(10.07, 0.016)
	var held_out: float = muzzle_z.call()
	var pillar := StaticBody3D.new()
	var pillar_shape := CollisionShape3D.new()
	pillar_shape.shape = BoxShape3D.new()
	(pillar_shape.shape as BoxShape3D).size = Vector3(0.3, 3, 0.3)
	pillar.add_child(pillar_shape)
	main.add_child(pillar)
	pillar.global_position = body.global_position + Vector3(0, 1.5, -0.55)   # its face 0.4 m ahead, where the body stops
	await physics_frame
	for i in 60:
		body.update_view(10.07, 0.016)
	var tucked: float = muzzle_z.call()
	pillar.free()
	await physics_frame
	for i in 60:
		body.update_view(10.07, 0.016)
	_check(held_out < -0.7 and tucked > -0.42 and muzzle_z.call() < -0.7,
		"against a wall another player's gun is tucked in, not through it (muzzle %.2f m ahead, %.2f in the open)" % [-tucked, -held_out])
	# They hold the model of the gun they have out (0.18.1): the gun goes in the flags' top bits.
	var held_index := AILoadouts.NET_GUNS.find(player.gun.weapon.id) if player.gun.weapon != null else -1
	_check(held_index <= 0 or RemotePlayer.capture(player)[4] >> Hitbox.GUN_SHIFT == held_index, "the gun a player holds is sent with their state")
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, RemotePlayer.FLAG_ARMED | AILoadouts.NET_GUNS.find("shotgun") << Hitbox.GUN_SHIFT], 10.075)
	body.update_view(10.075, 0.016)
	_check(body.gun_model == body.model.get_node("Gun") and body.gun_model.get_meta("gun", "") == "shotgun"
		and body.gun_model.has_node("Art/Body") and body.gun_model.has_node("Muzzle") and body.gun_model.visible,
		"another player holding a Mauler shows the Mauler model")
	# 0.25.22 (owner: "the heads are kinda too big"): smaller heads, and the standing head box shrank onto them.
	var stand_gap := (body.pose.joint("Neck").global_transform * BodyPose.HEAD_MID).distance_to(body.head_shape.global_position)
	_check(stand_gap < 0.08 and (body.head_shape.shape as BoxShape3D).size.is_equal_approx(Hitbox.HEAD_SIZE) and Hitbox.HEAD_SIZE.x < 0.6,
		"a standing player's head box sits on their (smaller) head (%.3f m off)" % stand_gap)
	# Shot (0.25.22, owner: "give the model like a flinch"): the chest jolts away from the shot and settles again.
	var chest_before := body.pose.joint("Spine").rotation
	body.flinch(Vector3(0, 0, 1))
	var jolted := 0.0
	for i in 8:
		body.update_view(10.075, 0.016)
		jolted = maxf(jolted, body.pose.joint("Spine").rotation.distance_to(chest_before))
	for i in 90:
		body.update_view(10.075, 0.016)
	var settled: float = body.pose._flinch.length()
	_check(jolted > 0.08 and settled < 0.01, "a player who's shot flinches, then settles (%.2f rad, then %.3f)" % [jolted, settled])
	player._hurt_at = Time.get_ticks_msec() / 1000.0
	_check(RemotePlayer.capture(player)[4] & Hitbox.FLAG_HIT != 0, "being hit is sent online, so everyone sees the flinch")
	player._hurt_at = -10.0
	for id: String in HeldGun.MODELS:
		var art := HeldGun.instance(id)
		_check(art.has_node("Body") and art.has_node("Irons") and art.has_node("Muzzle") and art.has_node("Grip") and art.has_node("Sight") and art.has_node("Optic"),
			"the %s model has its parts and markers" % id)
		art.free()
	var view_gun := player.get_node("Head/Recoil/Camera3D/Gun")
	for key in ["Model", "PistolModel", "SmgModel", "ShotgunModel", "SniperModel"]:
		_check(view_gun.has_node(key + "/Art/Body"), "first person shows the real model in %s" % key)
	# You hear other players walk (0.12.35, owner: teammates were silent online).
	var steps_before := main.get_tree().current_scene.find_children("*", "AudioStreamPlayer3D", false, false).size()
	# (near you wherever earlier sections left you: the extract test sends you to a random extract)
	var near := Vector3(player.global_position.x, 0.0, player.global_position.z)
	for k in 40:
		body.push_state([near + Vector3(2 + 0.08 * (k + 1), 0.1, 2), 0.0, 0.0, 0.0, RemotePlayer.FLAG_ARMED], 10.08 + 0.016 * k)
		body.update_view(10.08 + 0.016 * k, 0.016)
	var steps_after := main.get_tree().current_scene.find_children("*", "AudioStreamPlayer3D", false, false).size()
	_check(steps_after > steps_before, "another player walking makes footstep sounds (%d)" % (steps_after - steps_before))
	body._buffer.clear()
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, RemotePlayer.FLAG_DEAD], 10.1)
	for i in 60:
		body.update_view(10.1, 0.016)
	_check(body.pose.joint("Hips").rotation.x > 1.3 and body.body_shape.disabled, "a dead player lies down")
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, RemotePlayer.FLAG_DOWNED], 10.2)
	for i in 60:
		body.update_view(10.2, 0.016)
	_check(body.pose.joint("Hips").rotation.x < -1.3 and not body.body_shape.disabled and body.head_shape.position.z < -0.55 and body.head_shape.position.y < 0.5
		and not body.gun_model.visible, "a downed player lies face down without their gun (hitboxes too) and can still be shot")
	# Prone (0.23): lying on their elbows, head up inside the head box, the gun on the ground ahead in their hands.
	# 0.25.22 (owner): going down, the legs never sink into the ground.
	var sole_low := 1.0
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, RemotePlayer.FLAG_PRONE | RemotePlayer.FLAG_CROUCH | RemotePlayer.FLAG_ARMED], 10.3)
	for i in 60:
		body.update_view(10.3, 0.016)
		for side: String in ["L", "R"]:
			var sole := body.to_local(body.pose.joint("Knee" + side).global_transform * Vector3(0, -BodyPose.SHIN, 0))
			sole_low = minf(sole_low, sole.y)
	_check(sole_low > -0.03, "going prone, their feet stay above the ground (lowest %.2f m)" % sole_low)
	var head_at := body.to_local(body.pose.joint("Neck").global_position + body.model.global_basis.y * 0.0)
	var gun_at := body.to_local(body.gun_model.global_position)
	var hand_gap := body.pose.joint("ElbowR").global_position.distance_to(body.gun_model.global_position)
	_check(body.gun_model.visible and gun_at.z < -0.5 and gun_at.y < 0.4 and head_at.z < -0.3 and head_at.y < 0.5
		and body.head_shape.position.z < -0.5 and hand_gap < 0.45,
		"a prone player lies on their elbows, the gun ahead in their hands (gun %s, neck %s)" % [gun_at, head_at])
	# 0.25.22 (owner: turning while prone swung the body round "absolutely crazy"): the lying body is centred on the
	# player, so it turns about its middle.
	var ends := [body.head_shape.position.z, body.legs_shape.position.z]
	_check(ends[0] < -0.4 and ends[1] > 0.4 and absf(ends[0] + ends[1]) < 0.3,
		"a prone body is centred on the player, so it turns about its middle (head %.2f, legs %.2f)" % ends)
	# 0.25.31 (owner: prone legs "gone"): on a slope the lying body lies along the ground instead of sinking into it,
	# and its hitboxes tilt the same way here and on the server.
	var ramp := StaticBody3D.new()
	var ramp_shape := CollisionShape3D.new()
	ramp_shape.shape = BoxShape3D.new()
	(ramp_shape.shape as BoxShape3D).size = Vector3(6, 1, 6)
	ramp.add_child(ramp_shape)
	main.add_child(ramp)
	ramp.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15.0)), Vector3(300, -0.5, 300))
	await main.get_tree().physics_frame
	var on_ramp := [Vector3(300, 0, 300), 0.0, 0.0, 0.0, Hitbox.FLAG_PRONE | Hitbox.FLAG_CROUCH | Hitbox.FLAG_ARMED]
	body._buffer.clear()
	for k in 60:
		body.push_state(on_ramp, 11.0 + 0.016 * k)
		body.update_view(11.0 + 0.016 * k, 0.016)
	var tilt := Hitbox.ground_tilt(main.get_world_3d().direct_space_state, on_ramp)
	var tilt_deg := rad_to_deg(tilt.get_euler().x)
	var head_mid := body.head_shape.global_position
	var down_shot := Hitbox.trace(on_ramp, head_mid + Vector3.UP * 3.0, head_mid + Vector3.DOWN * 3.0, tilt)
	_check(absf(absf(tilt_deg) - 15.0) < 3.0 and body.model.global_basis.y.angle_to(Vector3.UP) > deg_to_rad(10.0)
		and down_shot.get("headshot") == true,
		"prone on a slope, the body and its hitboxes lie along the ground, the server's too (%.1f deg)" % tilt_deg)
	ramp.free()
	body._buffer.clear()
	body.push_state([Vector3(2, 0.1, -12), 0.0, 0.0, 0.0, RemotePlayer.FLAG_PRONE | RemotePlayer.FLAG_CROUCH | RemotePlayer.FLAG_ARMED], 10.3)
	body.update_view(10.3, 0.016)
	# Turning on the spot moves the knees (a crawl step), not a frozen body.
	var knees := func() -> Vector3: return body.pose.joint("LegL").rotation - body.pose.joint("LegR").rotation
	var knees_before: Vector3 = knees.call()
	for k in 20:
		body.push_state([Vector3(2, 0.1, -12), 0.15 * (k + 1), 0.0, 0.0, RemotePlayer.FLAG_PRONE | RemotePlayer.FLAG_CROUCH | RemotePlayer.FLAG_ARMED], 10.3 + 0.016 * (k + 1))
		body.update_view(10.3 + 0.016 * (k + 1), 0.016)
	_check(not (knees.call() as Vector3).is_equal_approx(knees_before), "turning while prone shuffles the legs")
	_check(not body.can_be_revived(), "only teammates can revive")
	var lying := [Vector3(0, 0, 0), 0.0, 0.0, 0.0, Hitbox.FLAG_DOWNED]
	_check(Hitbox.trace(lying, Vector3(-3, 1.5, -0.5), Vector3(3, 1.5, -0.5)).is_empty()
		and Hitbox.trace(lying, Vector3(0, 3, -0.75), Vector3(0, -1, -0.75)).get("headshot") == true,
		"the server's downed hitbox: low to the ground, head in front")
	net_raid.sync_remotes({})
	await _frames(1)
	_check(net_raid.remotes.is_empty() and not is_instance_valid(body), "a player who leaves disappears")

	# Reviving (0.9.2): stand next to a downed teammate and hold F for 5 s ([F] REVIVE), then let go before the next.
	Network.main.teammates = [78]
	net_raid.sync_remotes({78: [player.global_position + Vector3(0.5, 0, 0.5), 0.0, 0.0, 0.0, RemotePlayer.FLAG_DOWNED]})
	var mate: RemotePlayer = net_raid.remotes.get(78)
	var it := player.interactor
	it.revive_target = it.find_revive_target()
	_check(mate != null and mate.can_be_revived() and it.revive_target == mate, "a downed teammate next to you can be revived")
	var finished := []
	it.revive_finished.connect(func(peer: int) -> void: finished.append(peer))
	for i in 60 * 4:
		it.update_revive(1.0 / 60.0, true)
	var midway := it.is_reviving() and it.revive_progress > 0.75 and finished.is_empty()
	for i in 70:
		it.update_revive(1.0 / 60.0, true)
	_check(midway and finished == [78], "holding F for 5 s revives them")
	it.update_revive(1.0 / 60.0, true)
	_check(not it.is_reviving(), "a finished revive doesn't start over until F is let go")
	mate.global_position += Vector3(6, 0, 0)
	_check(it.find_revive_target() == null, "too far away: no revive")

	# Dead with a teammate still in the raid (0.9.5): watch them over the shoulder until they're out.
	var hud: Node = main.get_node("HUD")
	var spectator: Spectator = hud.spectator
	var ended := []
	spectator.finished.connect(func() -> void: ended.append(true), CONNECT_ONE_SHOT)
	mate.push_state([mate.global_position, 0.0, 0.0, 0.0, 0])
	mate.update_view(Time.get_ticks_msec() / 1000.0, 0.016)
	_check(spectator.start(78) and spectator.visible and spectator.camera.current, "spectating a teammate switches to a camera on them")
	var behind := spectator.camera.global_position - mate.global_position
	_check(behind.z > 1.5 and behind.y > 1.5 and absf(behind.x) < 0.5, "the camera is behind their head, looking where they look (%s)" % behind)
	# Polish: a second teammate is still in. The watched one dying moves the camera on instead of ending it.
	net_raid.sync_remotes({78: [mate.global_position, 0.0, 0.0, 0.0, 0],
		79: [mate.global_position + Vector3(4, 0, 0), 0.0, 0.0, 0.0, 0]})
	var mate2: RemotePlayer = net_raid.remotes.get(79)
	mate2.push_state([mate2.global_position, 0.0, 0.0, 0.0, 0])
	mate2.update_view(Time.get_ticks_msec() / 1000.0, 0.016)
	spectator._process(0.016)
	_check(spectator._next_button.visible and spectator._next_button.text.contains("NEXT TEAMMATE"),
		"two teammates in: a NEXT TEAMMATE button shows (%s)" % spectator._next_button.text)
	_check(spectator.next_teammate() and spectator.watching == mate2 and spectator.next_teammate() and spectator.watching == mate,
		"next teammate cycles 78 -> 79 -> 78")
	var spec_event := InputEventAction.new()
	spec_event.action = "spectate_next"
	spec_event.pressed = true
	spectator._unhandled_input(spec_event)
	_check(spectator.watching == mate2, "the spectate_next key cycles too (default N)")
	mate2.shown = [mate2.global_position, 0.0, 0.0, 0.0, Hitbox.FLAG_DEAD]
	spectator._process(0.016)
	_check(spectator.visible and ended.is_empty() and spectator.watching == mate and not spectator._next_button.visible,
		"the watched teammate dies with another still in: on to the other, no end screen")
	# First person: out of their eyes, their body hidden, the gun they hold on the camera.
	var rifle: int = RemotePlayer.FLAG_ARMED | (AILoadouts.NET_GUNS.find("ak") << Hitbox.GUN_SHIFT)
	mate.shown = [mate.global_position, 0.0, 0.0, 0.0, rifle]
	var view_event := InputEventAction.new()
	view_event.action = "jump"
	view_event.pressed = true
	spectator._unhandled_input(view_event)
	var eyes := spectator.camera.global_position - mate.global_position
	_check(Spectator.first_person and absf(eyes.y - 1.6) < 0.01 and absf(eyes.z) < 0.01 and not mate.model.visible
		and spectator.view_gun != null and spectator.view_gun.has_node("Hands") and spectator._view_button.text.contains("OVER THE SHOULDER"),
		"jump looks out of their eyes: body hidden, their gun in front (%s)" % eyes)
	mate.shown = [mate.global_position, 0.0, 0.0, 0.0, rifle | RemotePlayer.FLAG_AIM]
	for i in 30:
		spectator._process(0.016)
	_check(absf(spectator.view_gun.position.x) < 0.01 and spectator.camera.fov < 60.0, "they aim: the gun comes up and the view narrows")
	mate.shown = [mate.global_position, 0.0, 0.0, 0.0, 0]
	spectator._process(0.016)
	_check(spectator.view_gun == null and is_equal_approx(spectator.camera.fov, 80.0), "nothing in their hands: no gun")
	spectator.toggle_view()
	_check(not Spectator.first_person and mate.model.visible and (spectator.camera.global_position - mate.global_position).z > 1.5,
		"back over the shoulder, body shown")
	spectator.toggle_view()
	mate.shown = [mate.global_position, 0.0, 0.0, 0.0, RemotePlayer.FLAG_EXTRACTED]
	spectator._process(0.016)
	_check(not spectator.visible and ended == [true] and mate.model.visible, "once they're out, back to the end-of-raid screen")
	Spectator.first_person = false
	net_raid.sync_remotes({78: [mate.global_position, 0.0, 0.0, 0.0, 0]})
	await _frames(1)
	_check(not spectator.start(999), "nobody to watch: no spectating")
	_check(hud.end_screen.summary().get("spectate", "x") == "" and Spectator.watchable_teammate() == 0, "offline there's nobody to spectate")
	# 0.16.11 (owner): extracted online with a teammate still in, you can spectate them too.
	var was := [Network.main.mode, Network.main.in_raid, raid.result, Network.main.states.get(78)]
	Network.main.mode = Network.Mode.CLIENT
	Network.main.in_raid = true
	Network.main.states[78] = [mate.global_position, 0.0, 0.0, 0.0, 0]
	raid.result = "extracted"
	hud.end_screen.show_result(0)
	_check(String(hud.end_screen.summary().get("spectate", "")).begins_with("SPECTATE"), "extracted online: SPECTATE your teammate still in the raid")
	# 0.40.7: the squad line and the teammate-down alert.
	var had_mate: bool = 78 in Network.main.teammates
	if not had_mate:
		Network.main.teammates.append(78)
	_check(RaidEndScreen.squad_line().contains("STILL IN"), "the end screen's squad line: a teammate still in (%s)" % RaidEndScreen.squad_line())
	hud.teammate_alert._process(0.016)
	_check(hud.teammate_alert.text == "", "no alert while the teammate is up")
	Network.main.states[78] = [mate.global_position, 0.0, 0.0, 0.0, Hitbox.FLAG_DOWNED]
	hud.teammate_alert._process(0.016)
	_check(hud.teammate_alert.text.ends_with("IS DOWN") and RaidEndScreen.squad_line().contains(": DOWN"),
		"a teammate going down: alert '%s', squad line '%s'" % [hud.teammate_alert.text, RaidEndScreen.squad_line()])
	# The end screen left open keeps up: the last teammate dies, so the line says so and there's nobody to SPECTATE.
	Network.main.states[78] = [mate.global_position, 0.0, 0.0, 0.0, Hitbox.FLAG_DEAD]
	hud.end_screen._process(1.0)
	_check(hud.end_screen._squad.text.contains("KILLED") and hud.end_screen.summary()["spectate"] == "",
		"the end screen follows a teammate dying while it's up ('%s', button '%s')" % [hud.end_screen._squad.text, hud.end_screen.summary()["spectate"]])
	if not had_mate:
		Network.main.teammates.erase(78)
	hud.end_screen.visible = false
	Network.main.mode = was[0]
	Network.main.in_raid = was[1]
	raid.result = was[2]
	if was[3] == null:
		Network.main.states.erase(78)
	else:
		Network.main.states[78] = was[3]
	player.camera.make_current()
	net_raid.sync_remotes({})
	Network.main.teammates = []
	await _frames(1)

	# Same seed = same open extracts on every machine.
	var a := raid.get_extracts()
	var b := raid.get_extracts()
	b.reverse()
	Raid.shuffle_seeded(a, 99)
	Raid.shuffle_seeded(b, 99)
	_check(a == b, "everyone in a room gets the same open extracts")

	# Back to the hideout: still online, same party; "start now" gives a raid of just your party.
	c3.leave_raid()
	await _until(func() -> bool: return server.matchmaker.players[c3.multiplayer.get_unique_id()]["raid"] == 0)
	c3.start_now()
	await _until(func() -> bool: return c3.in_raid)
	_check(c3.in_online_raid() and c3.player_count() == 1, "start now: Charlie gets a raid of his own")
	# Going offline: gone for the others, and the raid closes once everyone has left.
	c1.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.size() == 2 and c2.party_names.size() == 1)
	_check(c2.party_names.size() == 1, "Bravo is left in his own party when Alpha goes offline")
	c2.go_offline()
	c3.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	_check(server.matchmaker.raids.is_empty() and server.matchmaker.parties.is_empty(), "everything closes when everyone has gone")
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1, c2, c3]:
		n.get_parent().queue_free()
	_check(not Network.main.is_online(), "solo raids stay offline")


func _section_steam() -> void:
	# The Steam version (0.39.43). Without GodotSteam, or on a headless run, SteamBuild is a harmless no everywhere.
	_check(not SteamBuild.start() and not SteamBuild.running() and SteamBuild.status in ["not the Steam build", "headless"],
		"no Steam on a headless run (%s): the plain desktop and web game" % SteamBuild.status)
	_check(await SteamBuild.web_ticket() == "" and SteamBuild.cloud_read() == "" and SteamBuild.persona_name() == "",
		"without Steam: no ticket, no cloud save, no Steam name")
	SteamBuild.cloud_write("{}")   # (does nothing, and doesn't fail)
	_check(SteamBuild.ticket_hex(PackedByteArray([0, 15, 255])) == "000fff" and SteamBuild.ticket_hex([1, 171]) == "01ab",
		"a Steam ticket goes to the server as hex")
	_check(SteamBuild.APP_ID == 480 or SteamBuild.APP_ID > 1000, "the Steam app id is set (480 = Valve's test app until Bloxov's exists)")
	_check(Profile.newer_save(Profile.newer_save('{"saved_at": 5}', ""), '{"saved_at": 9}') == '{"saved_at": 9}'
		and Profile.newer_save(Profile.newer_save('{"saved_at": 9}', ""), '{"saved_at": 5}') == '{"saved_at": 9}',
		"the PvE save loads whichever of this computer's and Steam Cloud's copies was saved last")
	# SIGN IN WITH STEAM: the Stash API (FakeStash here) checks the ticket with Steam and finds the linked account.
	var server := _net_peer("SteamServer")
	var a := _net_peer("SteamA")
	var fake := FakeStash.new()
	server.start_server(19094)
	server.use_stash(fake)
	var said := []
	a.account_result.connect(func(action: String, ok: bool, data: Dictionary) -> void: said.append([action, ok, data]))
	var ask := func(action: String, fields: Dictionary) -> Array:
		var before := said.size()
		server.guard.forget(a.multiplayer.get_unique_id())   # (faster than anyone would)
		a.account(action, fields)
		await _until(func() -> bool: return said.size() > before)
		return said[-1] if said.size() > before else ["", false, {}]
	var ticket := func(n: String) -> String: return "aa".repeat(20) + n
	a.go_online("localhost:19094", "Steamy")
	await _until(func() -> bool: return a.is_client())
	_check((await ask.call("steam_sign_in", {"ticket": ticket.call("0001")}))[2].get("error") == "steam_not_linked"
		and (await ask.call("steam_sign_in", {"ticket": "ff".repeat(20) + "0001"}))[2].get("error") == "bad_steam" and not a.signed_in(),
		"SIGN IN WITH STEAM with no linked account says so; a ticket Steam refuses is refused")
	_check((await ask.call("steam_sign_up", {"ticket": ticket.call("0001"), "username": BotNames.LIST[0]}))[2].get("error") == "bad_username",
		"a Steam account's username follows the same rules (no bot names, NameFilter)")
	var made: Array = await ask.call("steam_sign_up", {"ticket": ticket.call("0001"), "username": "steam_pal"})
	_check(made[1] and a.signed_in() and a.account_name == "steam_pal" and made[2].get("steam_linked") == true
		and str(made[2].get("recovery_code", "")) != "", "CREATE ACCOUNT WITH STEAM makes a PvP account linked to Steam, with a recovery code")
	await ask.call("sign_out", {})
	var back: Array = await ask.call("steam_sign_in", {"ticket": ticket.call("0001")})
	_check(back[1] and a.account_name == "steam_pal" and back[2].get("steam_linked") == true, "SIGN IN WITH STEAM opens it again")
	# A password account links its Steam on the account page.
	await ask.call("sign_out", {})
	await ask.call("sign_up", {"username": "pw_pal", "password": "long password 9"})
	_check(a.account_name == "pw_pal" and said[-1][2].get("steam_linked") == false, "a password account starts with no Steam linked")
	_check((await ask.call("steam_link", {"ticket": ticket.call("0001")}))[2].get("error") == "steam_taken",
		"a Steam account linked to another PvP account can't be linked again")
	_check((await ask.call("steam_link", {"ticket": ticket.call("0002")}))[2].get("steam_linked") == true, "LINK STEAM links it")
	await ask.call("sign_out", {})
	_check((await ask.call("steam_sign_in", {"ticket": ticket.call("0002")}))[1] and a.account_name == "pw_pal",
		"then SIGN IN WITH STEAM opens the password account")
	_check((await ask.call("steam_unlink", {}))[2].get("steam_linked") == false and fake.steam_ids.size() == 1, "UNLINK STEAM unlinks it")
	a.go_offline()
	server.multiplayer.multiplayer_peer.close()
	for n in [server, a]:
		n.get_parent().queue_free()


func _section_rejoin() -> void:
	# Back into a PvP raid after the game closed (0.40.63): a new game signs in, is asked, and gets everything back from
	# the server; hits taken meanwhile count, dying or giving up drops the body and loses the gear.
	var server := _net_peer("BackServer")
	var fake := FakeStash.new()
	server.start_server(19097)
	server.use_stash(fake)
	server.guard.check_moves = false
	server.matchmaker.queue_countdown = 0.3
	server.matchmaker.bot_maps = []
	var peers := [server]
	var said := []
	var join := func(who: String, action: String) -> Network:
		var c: Network = _net_peer(who + str(peers.size()))
		peers.append(c)
		c.account_result.connect(func(act: String, ok: bool, data: Dictionary) -> void: said.append([c, act, ok, data]))
		c.go_online("localhost:19097", who)
		c.account(action, {"username": who.to_lower() + "_back", "password": "long password 1"})
		var before := said.size()
		await _until(func() -> bool: return said.size() > before)
		return c
	var closes := func(c: Network) -> void:   # (the game's gone: nothing in it tries to reconnect)
		c._token = ""
		var id := c.multiplayer.get_unique_id()
		c.go_offline()
		await _until(func() -> bool: return server._away.has(id) or not server.matchmaker.players.has(id))
	var a: Network = await join.call("Anna", "sign_up")
	var b: Network = await join.call("Bert", "sign_up")
	a.set_queued(true)
	b.set_queued(true)
	await _until(func() -> bool: return a.in_raid and b.in_raid)
	var b_id: int = b.multiplayer.get_unique_id()
	var world: RaidWorld = server._worlds.values()[0]
	b.send_state([Vector3(3, 0.1, -10), 1.0, 0.2, 0.0, Hitbox.FLAG_SPRINT])
	server._carried[b_id]["gold_watch"] = 1
	var kit: Dictionary = b.issued_kit.duplicate(true)
	kit["pockets"].append({"id": "gold_watch", "count": 1, "x": 3, "y": 0, "found": true})
	kit["pockets"].append({"id": "medkit", "count": 1, "x": 0, "y": 1})   # (never carried: it must not come back)
	b.send_carrying(70, kit)
	await _until(func() -> bool: return server._live.has(b_id) and server._player_states.has(b_id))
	server.accounts.raid_kill(b_id, "scav", "ak")
	await closes.call(b)
	_check(server._away.has(b_id) and server._absent[b_id]["hp"] == 70.0 and int(server._player_states[b_id][4]) & Hitbox.FLAG_SPRINT == 0
		and absf(server.rejoin_left(b_id) - 180.0) < 2.0, "a closed game leaves the character standing in the raid for 3 minutes, with the health it had")
	world.player_hit.emit(b_id, 10, Vector3.ZERO, false, -1)
	_check(server._absent[b_id]["hp"] < 70.0 and server._absent[b_id]["hp"] >= 60.0, "enemies hurt someone who is away (%s)" % server._absent[b_id]["hp"])
	var hp: float = server._absent[b_id]["hp"]
	var b2: Network = await join.call("Bert", "sign_in")
	_check(said[-1][3].get("error") == "raid_waiting" and float(said[-1][3]["left"]) > 100.0 and not b2.signed_in() and server._away.has(b_id),
		"signing in again says the raid is waiting, and changes nothing yet")
	b2.account("resume", {"token": said[-1][3]["token"], "rejoin": true, "fresh": true, "take_over": true})
	await _until(func() -> bool: return b2.in_raid and b2.signed_in())
	var b2_id: int = b2.multiplayer.get_unique_id()
	var back: Dictionary = b2.raid_return
	_check(b2.in_raid and (back.get("pos") as Vector3).is_equal_approx(Vector3(3, 0.1, -10)) and int(back["health"]) == roundi(hp)
		and back["kills"].size() == 1, "REJOIN RAID gives back the spot, the health and the kills (%s)" % back)
	_check(OnlineProfile.count(b2.issued_kit).get("gold_watch", 0) == 1 and OnlineProfile.count(b2.issued_kit).get("medkit", 0) == 0
		and b2.issued_kit["equipment"].size() == kit["equipment"].size(), "and everything they carried, loot too, but nothing the server never counted")
	_check(server.matchmaker.raids.values()[0]["players"].has(b2_id) and server._absent.has(b2_id) and world.proxies.has(b2_id),
		"their character still stands there while the raid loads")
	world.player_hit.emit(b2_id, 10, Vector3.ZERO, false, -1)
	var left := []
	b2.health_left.connect(func(n: int) -> void: left.append(n))
	b2.send_state([Vector3(3, 0.1, -10), 1.0, 0.2, 0.0, 0])
	await _until(func() -> bool: return not left.is_empty())
	_check(not server._absent.has(b2_id) and left.size() == 1 and left[0] < roundi(hp), "a hit while loading counts too (%s)" % [left])
	# Killed while away: the body holds their gear, and signing in afterwards finds the raid lost.
	b2.send_carrying(40, kit)
	await _frames(10)
	await closes.call(b2)
	var bags := world.bags().size()
	world.player_hit.emit(b2_id, 500, Vector3.ZERO, false, -1)
	await _until(func() -> bool: return not server.matchmaker.players.has(b2_id))
	var body: LootContainer = world.bags()[-1] if world.bags().size() > bags else null
	_check(body != null and body.display_name == "Bert's Body" and NetGuard.count_container(body.net_data()).get("gold_watch", 0) == 1
		and fake.results[-1]["result"] == "killed", "killed while away: the raid is lost and the body can be looted")
	var b3: Network = await join.call("Bert", "sign_in")
	_check(b3.signed_in() and not b3.in_raid and int(b3.online_profile["stats"]["deaths"]) == 1
		and b3.online_profile["loadout"]["equipment"].is_empty(), "signing in after that finds the gear lost")
	# Giving up: lost at once, once, and the account carries on in the new game.
	var a_id: int = a.multiplayer.get_unique_id()
	a.send_state([Vector3(-3, 0.1, -10), 0.0, 0.0, 0.0, 0])
	a.send_carrying(100, a.issued_kit)
	await _until(func() -> bool: return server._live.has(a_id) and server._player_states.has(a_id))
	await closes.call(a)
	var a2: Network = await join.call("Anna", "sign_in")
	bags = world.bags().size()
	a2.account("resume", {"token": said[-1][3]["token"], "take_over": true})
	await _until(func() -> bool: return a2.signed_in())
	await _frames(10)
	_check(a2.signed_in() and not a2.in_raid and int(a2.online_profile["stats"]["deaths"]) == 1 and int(a2.online_profile["stats"]["raids"]) == 1
		and a2.online_profile["loadout"]["equipment"].is_empty() and not server.matchmaker.players.has(a_id)
		and fake.results.filter(func(r: Dictionary) -> bool: return r["result"] == "left").size() == 1,
		"giving up loses the gear once, as leaving does, and signs in (%s)" % a2.online_profile["stats"])
	# The kit cut down to what the server counted.
	var cut := OnlineProfile.trim({"equipment": {"primary": {"id": "ak", "count": 1, "loaded": 30}}, "pockets": [{"id": "rifle_ammo", "count": 60}],
		"backpack": [{"id": "bandage", "count": 2}], "secure": []}, {"ak": 1, "rifle_ammo": 70, "bandage": 1})
	_check(cut["equipment"]["primary"]["loaded"] == 10 and cut["pockets"][0]["count"] == 60 and cut["backpack"][0]["count"] == 1,
		"a gun keeps the rounds the server counted, never more")
	server.multiplayer.multiplayer_peer.close()
	for n in peers:
		n.get_parent().queue_free()


func _section_solo_rejoin() -> void:
	# Back into a solo raid after the game closed (0.40.63): saved as it goes, put back as it was, gone once it's over.
	SoloRaid.on = true
	SoloRaid.clear()
	Profile.reset()
	# The test map's own extracts sit this one out: they have the same names as this raid's, and a tie between two
	# extracts of one name could fall either way (it failed now and then, 0.40.66).
	var others := get_nodes_in_group("extracts")
	for zone in others:
		zone.remove_from_group("extracts")
	var make := func() -> Node:
		var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		scene.get_node("HUD").process_mode = Node.PROCESS_MODE_DISABLED
		var sp := scene.get_node("EnemySpawner") as EnemySpawner
		sp.zones = [{"name": "Home", "center": Vector3.ZERO, "radius": 30.0}]
		sp.boss = {"zone": "Home", "guards": 0}
		for marker in sp.get_children():
			marker.set_meta("zone", "Home")
		root.add_child(scene)
		await _frames(5)
		return scene
	var one: Node = await make.call()
	var r1: Raid = one.get_node("Raid")
	var p1: Player = r1.player
	_check((one.get_node("EnemySpawner") as EnemySpawner).bosses_spawned.size() == 1, "the test raid has a boss")
	(one.get_node("EnemySpawner") as EnemySpawner).boss_spawned.health.kill()
	p1.teleport_to(Vector3(2, 0.1, -9))
	p1.rotation.y = 1.25
	p1.health.current = 37
	r1.time_left = 321.0
	p1.inventory.pockets.add("gold_watch", 1)
	Quests.raid_kills = [["boss", "ak", []]]
	var crates := RaidScope.nodes(r1, &"loot_containers").filter(func(n: Node) -> bool: return not (n as LootContainer).remove_when_empty)
	var crate := crates[0] as LootContainer
	var crate_path := one.get_path_to(crate)
	crate.grid.clear()
	crate.grid.add("medkit", 1)
	crate.searched = true
	LootContainer.spawn_bag(one, Vector3(1, 0, -8), "Raider Body", [["bandage", 2]], 0.0, true)
	GroundItem.lay(one, Vector3(2, 0, -8), ItemStack.new("energy_drink", 1), 0.5)
	r1.save_solo()
	var open := r1.open_names()
	var saved := SoloRaid.read()
	_check(not saved.is_empty() and saved["health"] == 37 and saved["bosses_gone"] == [0], "a solo raid is saved as it goes (%s)" % saved.get("bosses_gone"))
	one.free()   # (the game's gone, with no end to the raid)
	_check(Profile.loadout["equipment"].is_empty(), "the profile itself counts the gear as lost until then")
	# The hideout asks, over everything.
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await _frames(5)
	_check(hideout.rejoin_panel.visible, "the hideout asks about the raid the game closed in")
	hideout.rejoin_panel.press_give_up()
	_check(hideout.rejoin_panel.visible and not SoloRaid.read().is_empty(), "GIVE UP asks once more")
	hideout.queue_free()
	SoloRaid.returning = saved
	Profile.loadout = saved["loadout"]
	var two: Node = await make.call()
	var r2: Raid = two.get_node("Raid")
	var p2: Player = r2.player
	_check(p2.global_position.distance_to(Vector3(2, 0.1, -9)) < 0.5 and absf(p2.rotation.y - 1.25) < 0.01 and p2.health.current == 37
		and absf(r2.time_left - 321.0) < 1.0, "back where you were, with the health and time you had (%s, %d HP, %.0f s)" % [p2.global_position, p2.health.current, r2.time_left])
	_check(p2.inventory.all_stacks().any(func(st: ItemStack) -> bool: return st.id == "gold_watch") and p2.inventory.equipped("primary") != null and Quests.raid_kills.size() == 1
		and r2.kit_worth() == saved["worth"], "with everything you carried, and the raid's kills")
	var again := two.get_node(crate_path) as LootContainer
	_check(again.searched and again.grid.stacks.size() == 1 and again.grid.stacks[0].id == "medkit", "a searched crate stays searched, with what you left in it")
	var dropped := RaidScope.nodes(r2, &"loot_containers").filter(func(n: Node) -> bool: return two.is_ancestor_of(n) and (n as Node3D).global_position.distance_to(Vector3(1, 0, -8)) < 0.1)
	_check(dropped.size() == 1 and (dropped[0] as LootContainer).grid.stacks.size() == 1, "a body you left is still there")
	var on_ground := RaidScope.nodes(r2, GroundItem.GROUP).filter(func(n: Node) -> bool: return two.is_ancestor_of(n))
	_check(on_ground.size() == 1 and (on_ground[0] as GroundItem).stack.id == "energy_drink" and (on_ground[0] as Node3D).global_position.distance_to(Vector3(2, 0, -8)) < 0.1,
		"and so is a thing you dropped (%s)" % [on_ground.map(func(n: GroundItem) -> Array: return n.synced)])
	_check((two.get_node("EnemySpawner") as EnemySpawner).bosses_spawned.is_empty(), "a boss you killed stays dead")
	var open_now := r2.open_names()
	open.sort()
	open_now.sort()
	_check(open == open_now and SoloRaid.returning.is_empty(), "the same extracts are open (%s)" % [open_now])
	r2.leave()
	_check(SoloRaid.read().is_empty(), "once the raid is over there's nothing to go back to")
	two.free()
	for zone in others:
		zone.add_to_group("extracts")
	SoloRaid.on = false
	Profile.reset()
	Profile.save_profile()


func _section_pvp_accounts() -> void:
	# PvP accounts and the online stash (Stash update, 0.31): a server with the Stash API in memory (FakeStash), two
	# players. Sign up, sign in, one session per account, the stash saved on the server, the kit issued by the server,
	# results saved by the server, a raid from before a restart put back, no raids alone, sign out, delete.
	var server := _net_peer("AcctServer")
	var a := _net_peer("AcctA")
	var b := _net_peer("AcctB")
	var fake := FakeStash.new()
	server.start_server(19086)
	server.use_stash(fake)
	server.matchmaker.queue_countdown = 0.3
	var said := {a: [], b: []}
	for c: Network in [a, b]:
		c.account_result.connect(func(action: String, ok: bool, data: Dictionary) -> void: said[c].append([action, ok, data]))
		c.notice.connect(func(text: String) -> void: said[c].append(["notice", false, {"text": text}]))
	var last := func(c: Network) -> Array: return said[c][-1] if not said[c].is_empty() else ["", false, {}]
	a.go_online("localhost:19086", "Alpha")
	a.account("sign_up", {"username": "alpha_1", "password": "long password 1"})
	await _until(func() -> bool: return a.signed_in())
	_check(a.accounts_on and a.account_name == "alpha_1" and str(last.call(a)[2].get("recovery_code", "")) != ""
		and int(a.online_profile["money"]) == 50000 and fake.accounts.has("alpha_1"),
		"signing up makes a PvP account with the starter stash and a recovery code")
	b.go_online("localhost:19086", "Bravo")
	b.account("sign_in", {"username": "alpha_1", "password": "wrong password"})
	await _until(func() -> bool: return not said[b].is_empty())
	_check(last.call(b)[2].get("error") == "bad_login" and not b.signed_in(), "a wrong password is refused")
	b.account("sign_in", {"username": "ALPHA_1", "password": "long password 1"})
	await _until(func() -> bool: return said[b].size() >= 2)
	_check(last.call(b)[2].get("error") == "in_use", "signing in while it's playing elsewhere is refused")
	b.account("sign_in", {"username": "alpha_1", "password": "long password 1", "take_over": true})
	await _until(func() -> bool: return b.signed_in() and not a.signed_in())
	_check(b.signed_in() and not a.signed_in() and last.call(a)[2].get("error") == "taken_over",
		"TAKE OVER HERE moves the account; the other one is signed out")
	a.account("sign_up", {"username": "alpha_2", "password": "long password 2"})
	await _until(func() -> bool: return a.signed_in())
	var a_id: int = a.multiplayer.get_unique_id()
	var b_id: int = b.multiplayer.get_unique_id()
	# The hideout's changes go to the server; the server keeps its own stats and refuses made-up items.
	var changed: Dictionary = b.online_profile.duplicate(true)
	changed["money"] = 12345
	changed["stats"] = {"raids": 99, "extracts": 99, "deaths": 0, "earned": 0}
	b.save_online(changed)
	await _until(func() -> bool: return int(fake.profiles[server.accounts.by_peer[b_id]["account_id"]]["data"]["money"]) == 12345)
	_check(int(fake.profiles[server.accounts.by_peer[b_id]["account_id"]]["data"]["money"]) == 12345 and int(fake.profiles[server.accounts.by_peer[b_id]["account_id"]]["data"]["stats"]["raids"]) == 0,
		"a PvP stash change is saved on the server (its stats stay the server's)")
	var faked: Dictionary = changed.duplicate(true)
	faked["stash"] = [{"id": "made_up_item", "count": 1, "x": 0, "y": 0}]
	b.save_online(faked)
	await _until(func() -> bool: return server.guard.strike_points(b_id, server._now()) > 0.0)
	_check(server.guard.strike_points(b_id, server._now()) > 0.0 and int(server.accounts.by_peer[b_id]["profile"]["money"]) == 12345,
		"a PvP stash with made-up items is refused")
	# A hideout change the hideout couldn't have made (money from nowhere) is refused, and the game gets the server's copy.
	var rich: Dictionary = b.online_profile.duplicate(true)
	rich["money"] = 99999999
	b.online_profile = {}
	b.save_online(rich)
	await _until(func() -> bool: return not b.online_profile.is_empty())
	_check(int(b.online_profile.get("money", 0)) == 12345 and int(server.accounts.by_peer[b_id]["profile"]["money"]) == 12345
		and str(last.call(b)[2].get("text", "")).contains("didn't accept"), "money from nowhere is refused and the stash put back")
	# "Download my PvP data" (privacy): what the database keeps, sent back read-only.
	b.account("export", {})
	await _until(func() -> bool: return last.call(b)[0] == "export")
	_check(last.call(b)[1] and last.call(b)[2].get("format") == "bloxov-pvp-data" and last.call(b)[2]["account"]["username"] == "alpha_1",
		"DOWNLOAD MY PvP DATA gets the account's data from the server")
	# CHANGE USERNAME (0.36.27): their password, the sign-up rules, not taken, no bot names, once every 30 days.
	var renames := func(fields: Dictionary) -> Dictionary:
		var answers := func() -> int: return said[b].filter(func(e: Array) -> bool: return e[0] == "rename").size()
		var before: int = answers.call()
		server.guard.forget(b_id)   # (faster than anyone would: start the rate limit over)
		b.account("rename", fields)
		await _until(func() -> bool: return answers.call() > before)
		return said[b].filter(func(e: Array) -> bool: return e[0] == "rename")[-1][2]
	_check((await renames.call({"username": "bravo_new", "password": "wrong password"})).get("error") == "bad_password"
		and (await renames.call({"username": "ALPHA_2", "password": "long password 1"})).get("error") == "username_taken"
		and (await renames.call({"username": BotNames.LIST[0], "password": "long password 1"})).get("error") == "bad_username"
		and (await renames.call({"username": "no way!", "password": "long password 1"})).get("error") == "bad_username"
		and b.account_name == "alpha_1", "CHANGE USERNAME refuses a wrong password, a taken name, a bot's name and bad letters")
	var renamed: Dictionary = await renames.call({"username": "bravo_new", "password": "long password 1"})
	_check(renamed.get("renamed") == "bravo_new" and b.account_name == "bravo_new" and b.signed_in()
		and server.accounts.by_peer[b_id]["username"] == "bravo_new" and fake.accounts.has("bravo_new") and not fake.accounts.has("alpha_1"),
		"CHANGE USERNAME renames the account and stays signed in")
	_check((await renames.call({"username": "bravo_again", "password": "long password 1"})).get("error") == "rename_wait",
		"the username can't change again straight away")
	# Ming's boxes are rolled by the server.
	var opened := []
	b.box_opened.connect(func(box: String, id: String) -> void: opened.append(id))
	b.open_box("loot_box")
	await _until(func() -> bool: return not opened.is_empty())
	_check(opened.size() == 1 and opened[0] != "" and int(server.accounts.by_peer[b_id]["profile"]["money"]) == 12345 - 3500
		and server.accounts.by_peer[b_id]["profile"]["stash"].any(func(e: Dictionary) -> bool: return e["id"] == opened[0]),
		"a PvP Ming box is paid and rolled on the server (%s)" % [opened])
	# Button spam (0.40.84): many changes in a row still end up on the server, without tripping its flood limit.
	server.guard.forget(b_id)
	var spam: Dictionary = b.online_profile.duplicate(true)
	spam["money"] = int(server.accounts.by_peer[b_id]["profile"]["money"])
	for i in 40:
		spam["money"] = int(spam["money"]) - 1
		b.save_online(spam)
	var spam_money := int(spam["money"])
	await _until(func() -> bool: return int(server.accounts.by_peer[b_id]["profile"]["money"]) == spam_money, 3.0)
	_check(int(server.accounts.by_peer[b_id]["profile"]["money"]) == spam_money and server.guard.strike_points(b_id, server._now()) == 0.0,
		"40 fast stash changes all arrive as the last one, with no flood strikes")
	# No raids alone in PvP (owner): START NOW is refused.
	b.start_now()
	await _until(func() -> bool: return str(last.call(b)[2].get("text", "")).contains("queue"))
	_check(last.call(b)[0] == "notice" and str(last.call(b)[2]["text"]).contains("queue") and not b.in_raid,
		"PvP raids only come from the queue, never alone")
	# The raid: the server issues the kit from the saved loadout and puts it at risk.
	var b_kit: Dictionary = server.accounts.by_peer[b_id]["profile"]["loadout"].duplicate(true)
	a.set_queued(true)
	b.set_queued(true)
	await _until(func() -> bool: return a.in_raid and b.in_raid)
	_check(a.in_raid and b.in_raid and OnlineProfile.count(b.issued_kit) == OnlineProfile.count(b_kit),
		"the queue starts a raid and the server issues each kit from the saved loadout")
	_check(fake.profiles[server.accounts.by_peer[b_id]["account_id"]]["raid"]["state"] == "in_raid" and server.accounts.by_peer[b_id]["profile"]["loadout"]["equipment"].is_empty(),
		"the server saves the raid as started, gear at risk")
	# A dropped connection mid-raid (owner, 2026-11-04: 2 minutes to come back): the server keeps the place, the game
	# reconnects by itself and carries on, with what the server counted it carrying.
	var b_carried: Dictionary = server._carried[b_id].duplicate()
	var b_world: RaidWorld = server._worlds.values()[0]
	b_world.locks["Crate0"] = b_id   # (looting as it happens)
	server._hits_out[b_id] = [[0, false, Vector3.ZERO]]
	var offline_then := []
	b.connection_lost.connect(func() -> void: offline_then.append(not b.is_online()), CONNECT_ONE_SHOT)
	server.multiplayer.multiplayer_peer.disconnect_peer(b_id)
	await _until(func() -> bool: return server._away.has(b_id) and b.rejoining())
	_check(not b_world.locks.has("Crate0"), "someone who drops out lets go of what they were looting")
	await _until(func() -> bool: return not offline_then.is_empty())
	_check(offline_then == [true], "the game is offline by the time it hears the connection is lost (so the hideout can sign back in from it)")
	b._rejoin_next = 0.0   # (try straight away: the game waits a second, which is a lot of frames here)
	_check(server._away.has(b_id) and server.matchmaker.players.has(b_id) and server.accounts.in_raid(b_id) and b.rejoining(),
		"a PvP player who drops out of a raid keeps their place, and their game tries to get back in")
	var b_old := b_id
	await _until(func() -> bool: return b.in_raid and b.signed_in() and not b.rejoining(), 8.0)
	b_id = b.multiplayer.get_unique_id()
	_check(b.in_raid and b.signed_in() and b_id != b_old and not server._away.has(b_old) and server.accounts.in_raid(b_id)
		and server._carried.get(b_id) == b_carried and server.matchmaker.raids[server.matchmaker.players[b_id]["raid"]]["players"].has(b_id)
		and not server.matchmaker.players.has(b_old),
		"coming back on a new connection carries on in the same raid, with the same kit counted")
	await _until(func() -> bool: return a.names.has(b_id))
	_check(not server._hits_out.has(b_id), "hits sent to the old connection don't wait for a report that never comes")
	_check(BotNames.is_bot_name(a.names.get(b_id, "")) and not a.names.has(b_old), "the others see them under their new connection, by their call sign")
	b.send_kit([GridInventory.stack_data(ItemStack.new("gold_watch", 9))])
	await _frames(5)
	_check(not server._carried[b_id].has("gold_watch"), "a PvP player's own kit list doesn't count (the server's does)")
	# Bravo extracts with one gold watch too many; Alpha dies.
	var out: Dictionary = b.issued_kit.duplicate(true)
	out["pockets"].append({"id": "gold_watch", "count": 1, "x": 3, "y": 0})
	var strikes_before: float = server.guard.strike_points(b_id, server._now())
	server.accounts.raid_kill(b_id, "scav", "ak")   # (as net.gd's _damage reports a kill)
	server.accounts.raid_kill(b_id, "scav", "")
	server.accounts.raid_kill(b_id, "boss_volt", "ak")
	server.accounts.raid_kill(b_id, "player", "ak", [TrophyList.BLOXOV_TAG])
	var flushed := [0]
	b.items_leaving.connect(func() -> void: flushed[0] += 1)
	b.send_final_kit(out)
	_check(flushed[0] == 1, "a loot move made as you extract goes to the server before what you came out with")
	await _until(func() -> bool: return server.accounts.by_peer[b_id]["final"] != null)
	server._player_states[b_id] = [Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, 0]
	server._carried[b_id]["bandage"] = 1
	var settled_bags := b_world.bags().size()
	b.drop_items([GridInventory.stack_data(ItemStack.new("bandage"))])
	await _frames(5)
	_check(server._settled.has(b_id) and b_world.bags().size() == settled_bags,
		"once their game has said what they came out with, it can't also be dropped for a friend")
	server.accounts.extracted(b_id, "", 2)
	await _until(func() -> bool: return b.online_profile.get("stats", {}).get("extracts", 0) == 1)
	_check(int(b.online_profile["stats"]["extracts"]) == 1 and fake.profiles[server.accounts.by_peer[b_id]["account_id"]]["raid"]["state"] == "idle"
		and OnlineProfile.count(b.online_profile["loadout"]).get("gold_watch", 0) == 1 and fake.results[-1]["result"] == "extracted",
		"extracting saves what came out and sends the result back")
	_check(int(b.online_profile["stats"].get("k_volt", 0)) == 1 and int(b.online_profile["stats"].get("k_bloxov", 0)) == 1
		and int(b.online_profile["stats"].get("x_park", 0)) == 1, "the server counts PvP trophies: bosses, Bloxov and the map")
	_check(int(b.online_profile.get("quest_progress", {}).get("zeroing_in", 0)) == 2,
		"the server moves PvP kill quests from the kills it counted (%s)" % b.online_profile.get("quest_progress"))
	_check(server.guard.strike_points(b_id, server._now()) > strikes_before + 2.0, "coming out with more than the server counted is a strike")
	# Alpha drops out and is shot dead while away: lost, and their game finds the raid over when it gets back.
	server.multiplayer.multiplayer_peer.disconnect_peer(a_id)
	await _until(func() -> bool: return server._away.has(a_id))
	server._health[a_id] = [0.0, -1.0]
	await _until(func() -> bool: return not server._away.has(a_id) and not server.matchmaker.players.has(a_id))
	await _until(func() -> bool: return a.rejoining())
	a._rejoin_next = 0.0
	_check(fake.results.any(func(r: Dictionary) -> bool: return r["result"] == "killed"), "shot dead while away: the raid is lost")
	await _until(func() -> bool: return a.signed_in() and not a.rejoining(), 8.0)
	a_id = a.multiplayer.get_unique_id()
	_check(a.signed_in() and not a.in_raid and int(a.online_profile["stats"]["deaths"]) == 1
		and a.online_profile["loadout"]["equipment"].is_empty(), "dying saves the lost gear on the server; coming back finds it so")
	a.leave_raid()
	b.leave_raid()
	await _until(func() -> bool: return int(server.matchmaker.players[a_id]["raid"]) == 0)
	# A raid from before a server restart: the gear comes back (owner, 2026-11-04).
	var snapshot := {"equipment": {"primary": {"id": "ak", "count": 1}}, "pockets": [], "backpack": [], "secure": [], "hotbar": ["", "", ""]}
	var a_account: String = server.accounts.by_peer[a_id]["account_id"]
	fake.profiles[a_account]["raid"] = {"state": "in_raid", "id": "oldboot-4", "snapshot": snapshot}
	a.account("sign_out", {})
	await _until(func() -> bool: return not a.signed_in())
	a.account("sign_in", {"username": "alpha_2", "password": "long password 2"})
	await _until(func() -> bool: return a.signed_in())
	_check(a.online_profile["loadout"]["equipment"].has("primary") and fake.results.any(func(r: Dictionary) -> bool: return r["result"] == "crash"),
		"a raid lost to a server restart gives the gear back")
	server.guard.forget(a_id)   # (this test signs in and out faster than anyone would: start the rate limit over)
	var remembered: String = last.call(a)[2]["token"]
	a.account("sign_out", {})
	await _until(func() -> bool: return not a.signed_in())
	a.account("resume", {"token": remembered})
	await _until(func() -> bool: return said[a][-1][0] == "resume")
	_check(not a.signed_in() and last.call(a)[2].get("error") == "bad_session", "signing out ends the remembered session")
	a.account("sign_in", {"username": "alpha_2", "password": "long password 2"})
	await _until(func() -> bool: return a.signed_in())
	a.account("resume", {"token": last.call(a)[2]["token"]})
	await _until(func() -> bool: return said[a][-1][0] == "resume")
	_check(a.signed_in() and last.call(a)[1], "remember me signs back in with the session")
	server.guard.forget(a_id)
	# Kicked by the anti-cheat twice in a day: banned (24 hours, then 7 days, then for good; the API counts).
	server.accounts.kicked(a_id, "test")
	_check(fake.accounts["alpha_2"]["banned"] == "", "one kick isn't a ban")
	server.accounts.kicked(a_id, "test")
	await _until(func() -> bool: return fake.accounts["alpha_2"]["banned"] != "")
	_check(fake.accounts["alpha_2"]["banned"] != "", "kicked twice in a day: the account is banned")
	fake.accounts["alpha_2"]["banned"] = ""
	server.accounts.kicked(a_id, "lag", false)
	server.accounts.kicked(a_id, "lag", false)
	server.accounts.kicked(a_id, "lag", false)
	await _frames(10)
	_check(fake.accounts["alpha_2"]["banned"] == "", "connection-problem kicks never count toward a ban")
	a.account("delete", {})
	await _until(func() -> bool: return said[a][-1][0] == "delete")
	a.account("sign_in", {"username": "alpha_2", "password": "long password 2"})
	await _until(func() -> bool: return said[a][-1][0] == "sign_in")
	_check(not a.signed_in() and last.call(a)[2].get("error") == "deleted", "a deleted account can't play (until it's cancelled)")
	# The secure pocket comes home as it was at the end of the raid, not as it came in (0.39.33, owner's play
	# tester: 2 energy drinks swapped for 2 diamond rings came back as the drinks).
	var b_record: Dictionary = server.accounts.by_peer[b_id]
	b_record["profile"]["loadout"]["secure"] = [{"id": "energy_drink", "count": 1, "x": 0, "y": 0},
		{"id": "energy_drink", "count": 1, "x": 1, "y": 0}]
	var kit: Dictionary = server.accounts.raid_starting(b_id, 9901)
	server._carried[b_id] = OnlineProfile.count(kit)
	# (in the raid the drinks went and two diamond rings came in; the server counted the rings as carried)
	server._carried[b_id].erase("energy_drink")
	server._carried[b_id]["diamond_ring"] = 2
	server.accounts.raid_over(b_id, "killed")
	b.send_final_kit({"equipment": {}, "pockets": [], "backpack": [], "hotbar": ["", "", "", ""],
		"secure": [{"id": "diamond_ring", "count": 1, "x": 0, "y": 0}, {"id": "diamond_ring", "count": 1, "x": 1, "y": 0}]})
	await _until(func() -> bool: return OnlineProfile.count(b_record["profile"]["loadout"]).get("diamond_ring", 0) == 2)
	var kept: Dictionary = OnlineProfile.count(b_record["profile"]["loadout"])
	_check(kept.get("diamond_ring", 0) == 2 and kept.get("energy_drink", 0) == 0 and b_record["raid"]["state"] == "idle",
		"dying online keeps the secure pocket as it was at the end (%s)" % kept)
	# No last word (a crash, a lost connection): the pocket they came in with comes home.
	b_record["profile"]["loadout"]["secure"] = [{"id": "bandage", "count": 1, "x": 0, "y": 0}]
	var kit2: Dictionary = server.accounts.raid_starting(b_id, 9902)
	server._carried[b_id] = OnlineProfile.count(kit2)
	server.accounts.raid_over(b_id, "killed")
	server.accounts.tick(server._now() + 10.0)
	var fallback: Dictionary = OnlineProfile.count(b_record["profile"]["loadout"])
	_check(fallback.get("bandage", 0) == 1 and b_record["raid"]["state"] == "idle",
		"a death with no last word keeps the secure pocket they came in with")
	fake.down = true
	a.account("sign_in", {"username": "alpha_1", "password": "long password 1"})
	await _until(func() -> bool: return said[a].size() >= 2 and said[a][-1][2].get("error") == "unavailable")
	_check(last.call(a)[2].get("error") == "unavailable", "with the database down, PvP says so")
	for c: Network in [a, b]:
		c.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	_check(server.accounts.by_peer.is_empty(), "everyone gone: no one left signed in")
	server.multiplayer.multiplayer_peer.close()
	for n in [server, a, b]:
		n.get_parent().queue_free()


func _section_wallet() -> void:
	# The wallet (0.40.0, WalletRules): tokens, gems and the battle pass, kept by the Stash API (FakeStash here) and
	# changed only by the server. Pass XP from PvP raids, CLAIM, the paid pass, the gem stash upgrade, test gems.
	var free_tokens := 0
	var free_money := 0
	var paid_gems := 0
	for tier in range(1, WalletRules.TIERS + 1):
		free_tokens += int(WalletRules.reward("free", tier).get("tokens", 0))
		free_money += int(WalletRules.reward("free", tier).get("money", 0))
		paid_gems += int(WalletRules.reward("paid", tier).get("gems", 0))
	_check(free_tokens == 1550 and free_money == 125000 and paid_gems == 700 and paid_gems < WalletRules.PASS_GEMS,
		"a season's free track gives 1,550 tokens and $125,000; the paid track gives back 700 gems, less than a pass")
	_check(WalletRules.pass_of({"season": "s0", "xp": 9000, "paid": true})["xp"] == 0
		and not WalletRules.pass_of({"season": "s0", "paid": true})["paid"], "last season's pass starts over")
	_check(WalletRules.raid_xp("extracted", [["scav", "", []], ["player", "", []], ["boss", "", []]]) == 100 + 300 + 50 + 100 + 150
		and WalletRules.raid_xp("killed", []) == 100 and WalletRules.raid_xp("crash", [["scav", "", []]]) == 0,
		"pass XP: playing, extracting and kills (a PMC and the boss count more); a server crash gives none")
	var all_free := true
	for id: String in Characters.SKINS:
		for skin: String in (Characters.SKINS[id] as Array).slice(0, 3):
			all_free = all_free and not WalletRules.skin_locked(id, skin, [])
	_check(all_free, "the 18 skins from before the shop stay free")
	var server := _net_peer("WalletServer")
	var a := _net_peer("WalletA")
	var fake := FakeStash.new()
	server.start_server(19095)
	server.use_stash(fake)
	var said: Array = []
	a.account_result.connect(func(action: String, ok: bool, data: Dictionary) -> void: said.append([action, ok, data]))
	var answer := func(action: String, fields := {}) -> Dictionary:
		var before := said.size()
		server.guard.forget(a.multiplayer.get_unique_id())
		a.account(action, fields)
		await _until(func() -> bool: return said.slice(before).any(func(e: Array) -> bool: return e[0] == action))
		var mine := said.slice(before).filter(func(e: Array) -> bool: return e[0] == action)
		return mine[-1][2] if not mine.is_empty() else {"error": "no answer"}
	a.go_online("localhost:19095", "Wally")
	a.account("sign_up", {"username": "walleta", "password": "long password 1"})
	await _until(func() -> bool: return a.signed_in() and not a.wallet.is_empty())
	_check(a.wallet.get("gems") == 0 and a.wallet.get("tokens") == 0 and a.wallet["pass"]["season"] == WalletRules.SEASON["id"]
		and not a.wallet_tester, "signing in sends the account's wallet: no tokens, no gems, this season's pass")
	_check((await answer.call("test_gems")).get("error") == "not_tester", "test gems are refused for a normal account")
	server.accounts.test_wallet.append("walleta")
	var got: Dictionary = await answer.call("test_gems")
	_check(int(got.get("wallet", {}).get("gems", 0)) == WalletRules.TEST_GEMS and a.wallet_tester,
		"a test account can give itself test gems")
	_check((await answer.call("pass_claim")).get("error") == "nothing", "nothing to claim before any pass XP")
	var a_id: int = a.multiplayer.get_unique_id()
	var record: Dictionary = server.accounts.by_peer[a_id]
	var account: String = record["account_id"]
	for kills: Array in [[["scav", "", []], ["player", "", []]], [["scav", "", []], ["player", "", []]]]:
		record["kills"] = kills
		server.accounts._finish(record, "extracted", 0)
		await _until(func() -> bool: return not record["wallet_busy"] and int(record["pass_xp_due"]) == 0)
	await _until(func() -> bool: return int(a.wallet["pass"]["xp"]) == 1100)
	_check(int(fake.wallets[account]["pass"]["xp"]) == 1100 and int(a.wallet["pass"]["xp"]) == 1100,
		"two extracts with a scav and a PMC each: 1,100 pass XP, saved and sent to the game")
	var money_before := int(record["profile"]["money"])
	got = await answer.call("pass_claim")
	await _until(func() -> bool: return int(a.online_profile.get("money", 0)) == money_before + 5000)
	_check(got.get("wallet", {}).get("pass", {}).get("free") == [1] and int(a.online_profile["money"]) == money_before + 5000
		and int(got["wallet"]["tokens"]) == WalletRules.TEST_TOKENS, "CLAIM takes tier 1's free reward: $5,000 to the PvP stash")
	got = await answer.call("pass_buy")
	_check(got.get("wallet", {}).get("pass", {}).get("paid") == true
		and int(got["wallet"]["gems"]) == WalletRules.TEST_GEMS - WalletRules.PASS_GEMS, "the paid pass costs 950 gems")
	_check((await answer.call("pass_buy")).get("error") == "owned", "the pass can't be bought twice")
	got = await answer.call("pass_claim")
	_check(int(got.get("wallet", {}).get("tokens", 0)) == WalletRules.TEST_TOKENS + 60, "then tier 1's paid reward: 60 tokens")
	_check((await answer.call("stash_gems")).get("error") == "not_enough", "the stash upgrade needs its gems")
	await answer.call("test_gems")
	got = await answer.call("stash_gems")
	await _until(func() -> bool: return int(a.online_profile.get("stash_size", [0, 0])[1]) == 30)
	_check(int(a.online_profile["stash_size"][1]) == 30 and int(record["profile"]["stash_size"][1]) == 30
		and int(got.get("wallet", {}).get("gems", 0)) == 2 * WalletRules.TEST_GEMS - WalletRules.PASS_GEMS - WalletRules.STASH_GEMS[1],
		"the next PvP stash upgrade for 150 gems: 30 rows")
	_check((await answer.call("shop_buy", {"id": "skin:nobody/none"})).get("error") == "bad_item", "the shop sells only what it lists")
	# Shop skins (0.40.14): locked until owned; the server only lets an owner wear one; AI PMCs wear free skins.
	_check(WalletRules.SHOP.size() == 40 and WalletRules.price_of("skin:vega/storm") == {"tokens": 300}
		and WalletRules.price_of("skin:vega/polar") == {"gems": 900} and WalletRules.price_of("skin:nine/starfall") == {"gems": 1500},
		"17 launch skins (and 12 gun skins): uncommon 300 and rare 600 tokens, epic 900 and legendary 1,500 gems")
	var ai_free := true
	for n in 60:
		var pick := Characters.ai_pick(n)
		ai_free = ai_free and not WalletRules.SHOP.has(WalletRules.skin_id(pick["id"], pick["skin"]))
	_check(ai_free, "AI PMCs only wear free skins")
	var tag_polar := "0505"   # VEGA, steps, skin 5 (polar)
	a.set_look(Operators.to_text(Profile.look) + tag_polar)
	await _until(func() -> bool: return str(server.matchmaker.players[a_id]["look_sent"]).ends_with(tag_polar))
	_check(str(server.matchmaker.players[a_id]["look"]).ends_with("0"), "wearing a shop skin you don't own shows the free one to others")
	var tokens_before := int(a.wallet["tokens"])
	got = await answer.call("shop_buy", {"id": "skin:vega/storm"})
	_check(got.get("wallet", {}).get("owned", []).has("skin:vega/storm") and int(got["wallet"]["tokens"]) == tokens_before - 300
		and Characters.owned.has("skin:vega/storm"), "buying an uncommon skin for 300 tokens; the game remembers it")
	_check((await answer.call("shop_buy", {"id": "skin:vega/storm"})).get("error") == "owned", "a skin can't be bought twice")
	got = await answer.call("shop_buy", {"id": "skin:vega/polar"})
	await _until(func() -> bool: return str(server.matchmaker.players[a_id]["look"]).ends_with("5"))
	_check(got.get("wallet", {}).get("owned", []).has("skin:vega/polar") and str(server.matchmaker.players[a_id]["look"]).ends_with("5"),
		"buying the epic for gems: now others see it")
	_check(Characters.skin_of({"skins": {"voss": "commander"}}, "voss") == "officer" and Characters.skin_of({"skins": {"vega": "polar"}}, "vega") == "polar",
		"a skin not owned falls back to the first one; an owned one is worn")
	# Gun skins (0.40.65): one kind of gun each, cheaper than character skins, kept for good, shown to others if owned.
	_check(WalletRules.price_of("gun:ak/winter") == {"tokens": 200} and WalletRules.price_of("gun:smg/toxic") == {"tokens": 400}
		and WalletRules.price_of("gun:sniper/polar") == {"gems": 600} and WalletRules.price_of("gun:ak/wildwood") == {"gems": 1000},
		"gun skins: 200 / 400 tokens, 600 / 1,000 gems")
	var all_there := true
	for weapon: String in GunSkins.ORDER:
		var plain := HeldGun.instance(weapon)
		for skin: String in GunSkins.SKINS[weapon]:
			var art := HeldGun.instance(weapon, skin)
			all_there = all_there and WalletRules.SHOP.has(GunSkins.id_of(weapon, skin)) and HeldGun._skins[weapon + "/" + skin] != null
			for part: Node3D in plain.get_children():
				all_there = all_there and art.has_node(NodePath(part.name)) and (art.get_node(NodePath(part.name)) as Node3D).position.is_equal_approx(part.position)
			art.free()
		plain.free()
	_check(all_there, "every gun skin is sold and has its model, with the plain gun's parts and markers in the same places")
	_check(GunSkins.from_tag(GunSkins.to_tag({"smg": "hazmat"})) == {"smg": "hazmat"} and GunSkins.from_tag("9x") == {}
		and GunSkins.clean({"ak": "nope", "pistol": "winter", "smg": 3}) == {}, "gun skins survive the look text; nonsense doesn't")
	a.set_look(Operators.to_text(Profile.look) + tag_polar + GunSkins.to_tag({"ak": "wildwood", "sniper": "night"}))
	await _until(func() -> bool: return str(server.matchmaker.players[a_id]["look_sent"]).ends_with(tag_polar + "401"))
	_check(GunSkins.of_look(str(server.matchmaker.players[a_id]["look"]), Operators.SLOTS.size()) == {}, "gun skins you don't own don't reach others")
	await answer.call("test_gems")
	got = await answer.call("shop_buy", {"id": "gun:ak/wildwood"})
	await _until(func() -> bool: return GunSkins.of_look(str(server.matchmaker.players[a_id]["look"]), Operators.SLOTS.size()).size() == 1)
	_check(got.get("wallet", {}).get("owned", []).has("gun:ak/wildwood")
		and GunSkins.of_look(str(server.matchmaker.players[a_id]["look"]), Operators.SLOTS.size()) == {"ak": "wildwood"}
		and Characters.character_of_look(str(server.matchmaker.players[a_id]["look"]), Operators.SLOTS.size()) == ["vega", "polar"],
		"a bought gun skin reaches others, next to the character's own skin")
	_check(GunSkins.worn({"gun_skins": {"ak": "wildwood", "sniper": "night"}}, Characters.owned_skins()) == {"ak": "wildwood"},
		"only owned gun skins are worn")
	# Pets (0.41.18): priced like gun skins, bought once, and one you don't own is the ginger cat, for you and for visitors.
	_check(WalletRules.price_of("pet:smoke") == {"tokens": 200} and WalletRules.price_of("pet:rat") == {"tokens": 400}
		and WalletRules.price_of("pet:fox") == {"gems": 600} and WalletRules.price_of("pet:robot") == {"gems": 1000}
		and PetLooks.LOOKS.keys().all(func(k: String) -> bool: return WalletRules.SHOP.has(PetLooks.id_of(k)) != (k == PetLooks.FREE)),
		"pets: every one but the ginger cat is sold, for 200 / 400 tokens or 600 / 1,000 gems")
	_check(PetLooks.clean("dragon") == "ginger" and PetLooks.clean(7) == "ginger" and Characters.clean({"pet": "fox"})["pet"] == "fox"
		and PetLooks.allowed("fox", []) == "ginger" and PetLooks.allowed("fox", ["pet:fox"]) == "fox", "a pet you don't own is the ginger cat")
	await answer.call("test_gems")
	got = await answer.call("shop_buy", {"id": "pet:fox"})
	_check(got.get("wallet", {}).get("owned", []).has("pet:fox") and Characters.owned.has("pet:fox"), "buying the fox for gems")
	Profile.characters["pet"] = "fox"
	_check(HostView.pet() == "fox" and HostView.of_profile()["pet"] == "fox" and HostView.clean({"pet": "nope"})["pet"] == "ginger",
		"the pet you picked lives in your hideout, and visitors hear of it")
	Profile.characters["pet"] = PetLooks.FREE
	_check(WalletRules.reward("paid", WalletRules.TIERS).get("own") == "skin:nine/starfall", "the paid pass's last tier gives NINE STARFALL")
	var rich := a.online_profile.duplicate(true)
	rich["stash_size"] = [8, 50]
	a.save_online(rich)
	await _until(func() -> bool: return said.any(func(e: Array) -> bool: return e[0] == "notice") or int(record["profile"]["stash_size"][1]) != 30, 1.0)
	_check(int(record["profile"]["stash_size"][1]) == 30, "the game can't grow the stash on its own")
	# The SHOP screen: covered until signed in.
	var stand_in := ShopStandIn.new()
	root.add_child(stand_in.purchase)
	var shop := ShopScreen.new(stand_in)
	root.add_child(shop)
	shop.open()
	_check(shop._cover.visible and shop._cover_text.text.contains("Sign in"), "the SHOP asks you to sign in to your PvP account")
	# (0.40.27, look B) Tabs: the pass as reward tiles, skins as cards with pictures, gem packs shown but not on sale.
	_check(ShopScreen.TABS.all(func(t: String) -> bool: return shop.find_child("Tab_" + t, true, false) != null), "the SHOP has its tabs")
	_check(shop._track.get_child_count() == 2 * (ShopScreen.PAGE + 1), "the pass shows a page of free and paid reward tiles")
	var cards := shop._shop.find_children("Card_*", "", true, false) + shop._gun_shop.find_children("Card_*", "", true, false) \
		+ shop._pet_shop.find_children("Card_*", "", true, false)
	_check(cards.size() == WalletRules.SHOP.size() and cards.all(func(c: Node) -> bool:
		return (c.find_children("*", "TextureRect", true, false) as Array).any(func(r: TextureRect) -> bool: return r.texture is CompressedTexture2D)),
		"every shop skin has a card with its picture (%d)" % cards.size())
	var packs := shop.find_child("Packs", true, false)
	_check(packs != null and packs.get_child_count() == WalletRules.GEM_PACKS.size()
		and packs.find_children("Pack*", "Button", true, false).all(func(b: Button) -> bool: return b.disabled == not ShopScreen.GEM_PACKS_ON),
		"GET GEMS shows the gem packs, not for sale until real purchases exist")
	shop.show_tab("gems")
	_check(shop.find_child("GemsPage", true, false).visible and not shop.find_child("PassPage", true, false).visible, "a tab shows only its page")
	# 0.41.45: a buy the server confirms ends on PURCHASE COMPLETE, a refused one on NOT BOUGHT.
	var receipt: PurchaseCard = stand_in.purchase
	var offer := shop._offer("gun:smg/dust")
	shop._offered = offer
	shop._buying = "shop_buy"
	receipt.item = offer
	receipt.waiting()
	_check(receipt.find_child("Close", true, false) == null and receipt.find_child("Buy", true, false) == null and receipt.escape() and receipt.visible,
		"while the server answers there's nothing to press")
	shop._on_result("shop_buy", true, {})
	_check(receipt.step == PurchaseCard.Step.DONE and shop._buying == "" and receipt.find_child("Use", true, false) != null, "a bought skin says PURCHASE COMPLETE and can be put on")
	shop._on_result("shop_buy", false, {"error": "not_enough"})
	_check(receipt.step == PurchaseCard.Step.FAILED, "a refused one says NOT BOUGHT")
	receipt.queue_free()
	shop.queue_free()
	stand_in.free()
	a.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	_check(a.wallet.is_empty(), "going offline forgets the wallet")
	Characters.owned.clear()
	DirAccess.remove_absolute(Characters.OWNED_PATH)
	server.multiplayer.multiplayer_peer.close()
	for n in [server, a]:
		n.get_parent().queue_free()


func _section_playables() -> void:
	# The playable characters (0.37.0, owner 2026-11-20): traits grow with level, points are the player's choice,
	# unlocks cost money and a trader level, the server checks it all.
	var state := Characters.fresh()
	_check(not state["picked"] and Characters.unlock_problem(state, "voss", 9999999, {}) != "",
		"a new profile hasn't picked yet: nothing can be bought before the first pick")
	_check(Characters.pick_starter(state, "voss") and state["selected"] == "voss" and (state["unlocked"] as Array) == ["voss"]
		and not Characters.pick_starter(state, "vega"), "the first pick (VOSS) is free and only happens once")
	_check(Characters.unlock_problem(state, "vega", Characters.STARTER_PRICE - 1, {}) != ""
		and Characters.unlock_problem(state, "vega", Characters.STARTER_PRICE, {}) == "", "the other starter unlocks for $50,000, no trader level")
	var legacy := Characters.clean({"selected": "voss", "unlocked": ["vega", "voss"]})
	_check(legacy["picked"] and (legacy["unlocked"] as Array).has("vega") and (legacy["unlocked"] as Array).has("voss"),
		"a save from before the first pick keeps both starters")
	var first_old := {"characters": Characters.fresh()}
	var first_new := {"characters": Characters.fresh()}
	Characters.pick_starter(first_new["characters"], "voss")
	var first_check := Characters.changes(first_old, first_new)
	_check(first_check["error"] == "" and int(first_check["money"]) == 0, "online, the first pick is free (%s)" % first_check["error"])
	var both := {"characters": first_new["characters"].duplicate(true)}
	(both["characters"]["unlocked"] as Array).append("vega")
	_check(Characters.changes(first_old, both)["error"] == "" and int(Characters.changes(first_new, both)["money"]) == Characters.STARTER_PRICE,
		"and the second starter costs $50,000")
	_check(int(Characters.changes(first_old, both)["money"]) == Characters.STARTER_PRICE, "even when both come in one change")
	state = Characters.clean({"unlocked": ["vega", "voss"]})
	var c := Characters.char_of(state, "vega")
	_check(is_equal_approx(Characters.trait_value("vega", c, 0), 0.02) and is_equal_approx(Characters.trait_value("vega", c, 2), 0.0625),
		"at level 1 a trait is a quarter of its size, good and bad (+2% speed, +6.25% stamina use)")
	var total := 0
	for lv in range(1, Characters.MAX_LEVEL):
		total += Characters.xp_to_next(lv)
	Characters.add_xp(state, "vega", total)
	_check(Characters.level(state, "vega") == 20 and is_equal_approx(Characters.trait_value("vega", c, 0), 0.08)
		and int(c["lvl_points"]) == 20 and Characters.char_earned(c) == 20, "at level 20 traits are full size and 20 level points are earned")
	Characters.add_expedition_points(state, "vega")
	_check(Characters.points_left(state, "vega") == 22, "an expedition (a prestige) adds 2 points (22 to spend)")
	for i in Characters.UPSIDE_MAX:
		Characters.spend(state, "vega", "u0")
	_check(not Characters.spend(state, "vega", "u0") and is_equal_approx(Characters.trait_value("vega", c, 0), 0.20),
		"12 points at most on an upside at +1% each: +20% speed")
	_check(not Characters.spend(state, "vega", "d0") and not Characters.spend(state, "sable", "u0") and Characters.points_left(state, "vega") == 10,
		"points never go on a downside (it grows with level) or on a character you don't own (owner 2026-11-22)")
	for i in 8:
		Characters.spend(state, "vega", "u1")
	_check(not Characters.spend(state, "vega", "p") and Characters.points_left(state, "vega") == 2, "a passive rank costs 3 points")
	Characters.reset_points(state, "vega")
	_check(Characters.points_left(state, "vega") == 22 and Characters.points_left(state, "voss") == 1 and not Characters.spend(state, "voss", "p"),
		"each character's points are its own (0.39.21): VEGA's can't buy VOSS a passive rank")
	# Saves from before 0.39.21: level points from the highest level reached, every spent point back.
	var refunded := Characters.clean({"unlocked": ["vega"], "chars": {"vega": {"xp": 0, "lvl_points": 2, "exp_points": 4, "spent": {"u0": 5, "d0": 2}}}})
	var rc := Characters.char_of(refunded, "vega")
	_check(Characters.char_spent(rc) == 0 and Characters.points_left(refunded, "vega") == 14 and int(refunded["points_v"]) == Characters.POINTS_VERSION,
		"an old save that reached level 10 gets 10 level points + its 4 expedition points, all free to place")
	var lvl7_xp := 0
	for lv in range(1, 7):
		lvl7_xp += Characters.xp_to_next(lv)
	var old20 := Characters.clean({"unlocked": ["vega"], "chars": {"vega": {"xp": 0, "lvl_points": 5, "exp_points": 0, "spent": {}},
		"voss": {"xp": lvl7_xp, "lvl_points": 0, "exp_points": 0, "spent": {}}}})
	_check(Characters.points_left(old20, "vega") == 20 and Characters.points_left(old20, "voss") == 7,
		"an old level-20 character gets 20, a level-7 one gets 7")
	var again := Characters.clean(refunded)
	_check(Characters.char_earned(Characters.char_of(again, "vega")) == 14, "a moved-over save isn't moved again")
	Characters.reset_level(state, "vega")
	_check(Characters.points_left(state, "vega") == 22, "an expedition resets the level but keeps the level points")
	Characters.add_xp(state, "vega", total)
	_check(int(c["lvl_points"]) == 20 and Characters.points_left(state, "vega") == 22, "level points only come once")
	for i in 4:
		Characters.add_expedition_points(state, "vega")
	_check(int(c["exp_points"]) == Characters.MAX_EXPEDITION_POINTS and Characters.char_earned(c) == Characters.MAX_POINTS,
		"expedition points stop at 10 per character: 30 points at most (owner 2026-11-22)")
	for key in ["u0", "u0", "u0", "u0", "u0", "u0", "u0", "u0", "u0", "u0", "u0", "u0", "p", "p"]:
		Characters.spend(state, "vega", key)
	for i in Characters.UPSIDE_MAX:
		Characters.spend(state, "vega", "u1")
	_check(Characters.points_left(state, "vega") == 0 and Characters.passive_rank(c) == 3 and int(c["spent"]["u1"]) == Characters.UPSIDE_MAX,
		"30 points is exactly a full tree")
	var over := {"characters": state.duplicate(true)}
	var over_b := {"characters": state.duplicate(true)}
	Characters.char_of(over_b["characters"], "voss")["spent"]["u0"] = 3
	_check(Characters.changes(over, over_b)["error"] != "", "the server refuses points a character didn't earn")
	Characters.reset_points(state, "vega")
	Characters.add_expedition_points(state, "voss")
	_check(int(Characters.char_of(state, "voss")["exp_points"]) == 2, "another character still earns its own 10")
	var old_save := Characters.clean({"selected": "voss", "unlocked": ["vega", "voss"], "exp_points": 6})
	_check(int(Characters.char_of(old_save, "voss")["exp_points"]) == 6, "an older save's account-wide points go to the picked character")
	# Unlocks: money and a trader level.
	_check(Characters.unlock_problem(state, "sable", 1000000, {}) != "" and Characters.unlock_problem(state, "sable", 1000, {"guns": 3}) != ""
		and Characters.unlock_problem(state, "sable", 400000, {"guns": 3}) == "", "SABLE needs Ponta level 3 and $400,000")
	_check(Characters.unlock_problem(state, "nine", 9999999, {"guns": 3, "meds": 2, "supplies": 2}) != "",
		"NINE can't be bought: the Subject 09 files unlock him")
	# NINE's files (owner 2026-11-21): one each in its Site Zero spot every raid; all three unlock NINE and are used up.
	var files_placed := true
	var riptide_text := FileAccess.get_file_as_string("res://scenes/maps/riptide.tscn")
	for f: String in Characters.FILES:
		var spots := 0
		for spot: String in ItemDB.SPECIAL_FINDS:
			if float(ItemDB.SPECIAL_FINDS[spot].get(f, 0.0)) >= 1.0 and riptide_text.contains('[node name="%s"' % spot):
				spots += 1
		files_placed = files_placed and spots == 1 and ItemDB.ITEMS[f].get("special", false) and ItemDB.ITEMS[f].get("quest", false)
	_check(files_placed, "the three Subject 09 files are each in one Site Zero spot every raid")
	var pocket := Inventory.new()
	root.add_child(pocket)
	var dead := OnlineProfile.death_loadout({"secure": [{"id": "nine_file_1", "count": 1}, {"id": "bandage", "count": 1}]})
	_check(pocket.secure.add("nine_file_1") == 1 and pocket.secure.add("bandage") == 0 and pocket.pockets.add("nine_file_1") == 0
		and dead["secure"].size() == 1 and dead["secure"][0]["id"] == "bandage",
		"the secure pocket won't take NINE's files, and online a death never keeps one (owner 2026-11-21)")
	pocket.queue_free()
	var two := {"nine_file_1": 1, "nine_file_2": 1}
	var three := {"nine_file_1": 1, "nine_file_2": 1, "nine_file_3": 1}
	var file_needs := Characters.requirements(state, "nine", 0, {}, two)
	_check(Characters.unlock_problem(state, "nine", 0, {}, two).contains("2 of 3") and Characters.unlock_problem(state, "nine", 0, {}, three) == ""
		and file_needs.size() == 3 and file_needs[0][1] and not file_needs[2][1], "NINE shows each file found or needed, and unlocks with all three")
	var nine_old := OnlineProfile.fresh()
	nine_old["characters"] = {"picked": true, "selected": "voss", "unlocked": ["voss"]}
	var nine_grid := GridInventory.new("Stash", OnlineProfile.STASH_WIDTH, OnlineProfile.STASH_ROWS[0])
	for f: String in Characters.FILES:
		nine_grid.add(f, 1)
	nine_old["stash"] = Profile._write_grid(nine_grid)
	nine_old = OnlineProfile.clean(JSON.parse_string(JSON.stringify(nine_old)))
	var nine_new: Dictionary = JSON.parse_string(JSON.stringify(nine_old))
	var no_files: Dictionary = JSON.parse_string(JSON.stringify(nine_old))
	for f: String in Characters.FILES:
		nine_grid.take(f, 1)
	nine_new["stash"] = Profile._write_grid(nine_grid)
	nine_new["characters"]["unlocked"] = ["voss", "nine"]
	nine_new = OnlineProfile.clean(nine_new)
	var nine_why := OnlineProfile.audit(nine_old, nine_new)
	var bare := OnlineProfile.clean(JSON.parse_string(JSON.stringify(no_files)))
	bare["stash"] = Profile._write_grid(nine_grid)
	var bare_new: Dictionary = JSON.parse_string(JSON.stringify(bare))
	bare_new["characters"]["unlocked"] = ["voss", "nine"]
	_check(nine_why == "" and OnlineProfile.audit(OnlineProfile.clean(bare), OnlineProfile.clean(bare_new)) != "",
		"online, NINE unlocks with the three files (used up), never without them (%s)" % nine_why)
	# Raids: XP, and Bounty by kind (an AI PMC is a PMC, like a player).
	var hunter := Characters.fresh()
	(hunter["unlocked"] as Array).append("sable")
	hunter["selected"] = "sable"
	var kills := [["scav", "ak", []], ["raider", "ak", []], ["pmc_ai", "ak", []], ["player", "ak", []], ["boss", "ak", []]]
	var out := Characters.raid_ended(hunter, true, kills)
	_check(int(out["bounty"]) == 1000 + 2500 + 5000 + 5000 + 10000, "SABLE's Bounty pays per kill on extract (%d)" % int(out["bounty"]))
	_check(int(out["xp"]) == Characters.XP_EXTRACT + 10 + 25 + 50 + 50 + 100, "kills and the extract give XP (%d)" % int(out["xp"]))
	_check(int(Characters.raid_ended(hunter, false, kills)["bounty"]) == 0, "die and the bounty is lost")
	# The server's check of a hideout change.
	var old_profile := {"characters": Characters.clean({}), "trader_levels": {"guns": 3}}
	var new_profile := {"characters": Characters.clean({}), "trader_levels": {"guns": 3}}
	(new_profile["characters"]["unlocked"] as Array).append("sable")
	var check := Characters.changes(old_profile, new_profile)
	_check(check["error"] == "" and int(check["money"]) == 400000, "online, unlocking SABLE costs $400,000")
	new_profile["trader_levels"] = {"guns": 2}
	_check(Characters.changes(old_profile, new_profile)["error"] != "", "and is refused below Ponta level 3")
	var cheat := {"characters": Characters.clean({})}
	Characters.char_of(cheat["characters"], "vega")["xp"] = 5000
	_check(Characters.changes(old_profile, cheat)["error"] != "", "XP can't be changed from the hideout")
	var greedy := {"characters": Characters.clean({})}
	Characters.char_of(greedy["characters"], "vega")["spent"]["u0"] = 3
	_check(Characters.changes(old_profile, greedy)["error"] != "", "nor points spent that weren't earned")
	var shared := {"characters": Characters.clean({})}
	Characters.char_of(shared["characters"], "vega")["exp_points"] = 4
	var shared_after := {"characters": shared["characters"].duplicate(true)}
	Characters.char_of(shared_after["characters"], "voss")["spent"]["u0"] = 3
	_check(Characters.changes(shared, shared_after)["error"] != "", "online, VEGA's points can't go on VOSS (each character's own, 0.39.21)")
	var own_after := {"characters": shared["characters"].duplicate(true)}
	Characters.char_of(own_after["characters"], "vega")["spent"]["u0"] = 5
	_check(Characters.changes(shared, own_after)["error"] == "", "but VEGA can spend its own")
	Characters.char_of(shared_after["characters"], "sable")["spent"]["u0"] = 1
	_check(Characters.changes(shared, shared_after)["error"] != "", "but not on a locked one")
	# Online tags: steps can't be made quieter than VEGA's quietest.
	_check(Characters.clean_tag("000") == "0050" and Characters.clean_tag("1209") == "1200" and Characters.clean_tag("1202") == "1202" and Characters.clean_tag("x") == "" and Characters.clean_tag("975") == "",
		"a made-up character tag is cleaned or dropped")
	var tagged := Operators.to_text(Profile.look) + Characters.net_tag(Characters.fresh())
	_check(Characters.steps_of_look(tagged, Operators.SLOTS.size()) < 1.0, "VEGA's footsteps carry less far online")
	# KORR's Pack Rat: wider pockets.
	var rat := Characters.fresh()
	(rat["unlocked"] as Array).append("korr")
	rat["selected"] = "korr"
	_check(Characters.pocket_width(rat) == 5 and Characters.pocket_width(Characters.fresh()) == 4, "KORR has a 5th pocket slot")
	# In the raid: the player wears the picked character (VEGA, level 1: +2%% speed).
	_check(is_equal_approx(player.walk_speed, 3.1 * 1.02) and is_equal_approx(player.gun.recoil_pitch_deg / maxf(ItemDB.weapon_stats(player.gun.weapon)["recoil"], 0.001), 1.025)
		if player.gun.weapon != null else is_equal_approx(player.walk_speed, 3.1 * 1.02),
		"the raid's player moves 2%% faster as a level 1 VEGA (%.3f m/s)" % player.walk_speed)


func _section_crafting() -> void:
	# Crafting (0.32.0, owner): instant, any number at once, parts from the stash, bench levels open recipes.
	var stash := GridInventory.new("Stash", 8, 20)
	stash.add("gunpowder", 3)
	stash.add("scrap", 2)
	_check(Crafting.times_possible(stash, "rifle_ammo") == 2, "two powder tins and two scrap make Rifle Rounds twice")
	_check(Crafting.craft(stash, "rifle_ammo", 2, 1) == "" and stash.count_of("rifle_ammo") == 180
		and stash.count_of("gunpowder") == 1 and stash.count_of("scrap") == 0,
		"crafting twice takes both sets of parts and gives 180 rounds (%d)" % stash.count_of("rifle_ammo"))
	_check(Crafting.craft(stash, "rifle_ammo", 1, 1) != "" and stash.count_of("gunpowder") == 1,
		"crafting without the parts is refused and takes nothing")
	stash.add("scrap", 1)
	stash.add("duct_tape", 1)
	stash.add("gunpowder", 1)
	_check(Crafting.craft(stash, "grenade", 1, 1) != "" and stash.count_of("grenade") == 0,
		"a recipe above the workbench's level is refused")
	_check(Crafting.craft(stash, "grenade", 1, 2) == "" and stash.count_of("grenade") == 1
		and stash.count_of("duct_tape") == 0, "at workbench level 2 the grenade can be made")
	var kit_tape := ItemStack.new("duct_tape", 1, 7, 19)
	kit_tape.free = true
	stash.place(kit_tape)
	_check(Crafting.have(stash, "duct_tape") == 0, "free-kit stacks don't count as parts")
	var found_scrap := ItemStack.new("scrap", 1, 6, 19)
	found_scrap.found = true
	stash.place(found_scrap)
	stash.add("scrap", 1)
	stash.add("gunpowder", 1)
	Crafting.craft(stash, "shells", 1, 1)
	_check(stash.stacks.has(found_scrap), "crafting uses plain parts before found-in-raid ones (kept for jobs)")
	var packed_two := GridInventory.new("Stash", 3, 1)
	packed_two.place(ItemStack.new("phone", 1, 0, 0))
	packed_two.add("bolts", 10)  # (7 stay behind in the middle)
	packed_two.add("duct_tape", 1)
	_check(Crafting.craft(packed_two, "scope_4x", 1, 2) == "No room in your stash" and packed_two.count_of("phone") == 1,
		"a craft that doesn't fit in the stash changes nothing")
	# The hideout's workbench screen: CRAFT and UPGRADE go through the menu.
	Profile.load_profile()
	var money := Profile.money
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await process_frame
	Profile.bench_level = 1
	Profile.money = 20000
	for entry in [["med_supplies", 1], ["duct_tape", 1], ["bolts", 10], ["wires", 3], ["scrap", 3]]:
		Profile.stash.add(entry[0], entry[1])
	var bandages := Profile.stash.count_of("bandage")
	var craft_menu := hideout.find_child("CraftMenuButton", true, false) as Button
	_check(craft_menu != null and craft_menu.visible == not GameSettings.is_phone(), "the menu's top bar has a CRAFT button (0.38.8)")
	craft_menu.pressed.emit()
	_check(hideout.current_screen() == "craft", "the CRAFT button opens crafting")
	craft_menu.pressed.emit()
	_check(hideout.current_screen() == "gear", "pressing CRAFT again goes back to the stash")
	hideout.open_craft()
	_check(hideout.current_screen() == "craft", "the workbench opens the crafting screen")
	hideout.craft_screen.pick("bandage")
	(hideout.craft_screen.find_child("CraftButton", true, false) as Button).pressed.emit()
	_check(Profile.stash.count_of("bandage") == bandages + 2 and int(Profile.crafted.get("bandage", 0)) >= 1,
		"CRAFT makes two bandages and counts the craft")
	(hideout.craft_screen.find_child("UpgradeButton", true, false) as Button).pressed.emit()
	_confirm_buy(hideout.purchase)
	_check(Profile.bench_level == 2 and Profile.money == 10000, "UPGRADE takes the money and parts to level 2")
	_check(not (hideout.craft_screen.find_child("UpgradeButton", true, false) as Button).visible, "level 2 is the top for now")
	hideout.craft_screen.set_times(5)
	_check(hideout.craft_screen.times == 5, "the selector picks how many to make")
	# The materials locker (0.38.7, owner 2026-11-21): $150,000, up to 50 of each material, crafting uses it.
	var held_bolts := Profile.stash.count_of("bolts")
	Profile.money = MaterialLocker.PRICE - 1
	hideout.open_craft()
	(hideout.craft_screen.find_child("LockerButton", true, false) as Button).pressed.emit()
	_check(hideout.current_screen() == "locker", "the workbench's MATERIALS LOCKER button opens the locker")
	_check(not hideout.buy_locker() and not Profile.locker.owned, "it can't be bought short of the money")
	# (0.41.29, owner's pick) 10 of each for free, stored from the workbench itself
	Profile.stash.add("bolts", 30)
	hideout.open_craft()
	(hideout.craft_screen.find_child("StoreButton", true, false) as Button).pressed.emit()
	_check(Profile.locker.count("bolts") == MaterialLocker.FREE_EACH and Profile.stash.count_of("bolts") == held_bolts + 30 - MaterialLocker.FREE_EACH,
		"the workbench stores %d of each for free (%d)" % [MaterialLocker.FREE_EACH, Profile.locker.count("bolts")])
	_check(MaterialLocker.from_data(Profile.locker.to_data()).count("bolts") == MaterialLocker.FREE_EACH, "and they're saved without the locker")
	for id: String in MaterialLocker.ITEMS:
		hideout.take_material(id, MaterialLocker.MAX_EACH)
	Profile.stash.take("bolts", 30)
	hideout.open_locker()
	Profile.money = MaterialLocker.PRICE + 5
	(hideout.locker_screen.find_child("BuyButton", true, false) as Button).pressed.emit()
	_confirm_buy(hideout.purchase)
	_check(Profile.locker.owned and Profile.money == 5, "BUY takes $150,000")
	Profile.stash.add("bolts", 60)
	var watches := Profile.stash.count_of("gold_watch")
	Profile.stash.add("gold_watch", 1)
	var locker_tape := ItemStack.new("duct_tape")
	locker_tape.free = true
	Profile.stash.place(_spot_for(Profile.stash, locker_tape))
	(hideout.locker_screen.find_child("StoreAllButton", true, false) as Button).pressed.emit()
	_check(Profile.locker.count("bolts") == MaterialLocker.MAX_EACH and Profile.stash.count_of("bolts") == held_bolts + 60 - MaterialLocker.MAX_EACH,
		"STORE ALL fills the locker to %d of each and leaves the rest in the stash" % MaterialLocker.MAX_EACH)
	_check(Profile.stash.count_of("gold_watch") == watches + 1 and Profile.stash.stacks.has(locker_tape) and Profile.locker.count("duct_tape") == 0,
		"only crafting materials go in, never free-kit stacks")
	_check(Crafting.have(Profile.stash, "bolts", Profile.locker) == held_bolts + 60, "the workbench counts the locker's parts too")
	var bolt_stacks: Array = Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "bolts")
	for st: ItemStack in bolt_stacks:
		Profile.stash.remove(st)
	Profile.stash.add("gunpowder", 1)
	_check(hideout.craft("smg_ammo", 1) and Profile.locker.count("bolts") == MaterialLocker.MAX_EACH - 2,
		"crafting takes parts from the locker when the stash has none")
	var saved = JSON.parse_string(Profile.save_text())
	var again := MaterialLocker.from_data(saved.get("locker"))
	_check(again.owned and again.count("bolts") == MaterialLocker.MAX_EACH - 2, "the locker is saved")
	_check(MaterialLocker.from_data({"owned": true, "items": [{"id": "bolts", "count": 999}, {"id": "gold_bar", "count": 1}]}).count("bolts") == MaterialLocker.MAX_EACH
		and MaterialLocker.from_data({"owned": false, "items": [{"id": "bolts", "count": 25}]}).total() == MaterialLocker.FREE_EACH,
		"a saved locker is cleaned: %d of each at most, materials only, 10 of each until bought" % MaterialLocker.MAX_EACH)
	hideout.take_material("bolts", MaterialLocker.MAX_EACH)
	_check(Profile.locker.count("bolts") == 0 and Profile.stash.count_of("bolts") == MaterialLocker.MAX_EACH - 2, "TAKE ALL puts them back in the stash")
	var found_locker := MaterialLocker.new()
	found_locker.owned = true
	var found_stash := GridInventory.new("Stash", 8, 20)
	found_stash.add("scrap", 2, ItemStack.FOUND)
	found_locker.store(found_stash)
	found_locker.items["scrap"][0] += 1
	found_locker.take(found_stash, "scrap", 2)
	_check(found_stash.count_of("scrap") == 2 and found_stash.stacks.all(func(st: ItemStack) -> bool: return st.found),
		"found-in-raid marks stay in the locker and come out first (for jobs)")
	Profile.stash.remove(locker_tape)
	for st: ItemStack in Profile.stash.stacks.filter(func(x: ItemStack) -> bool: return x.id in ["bolts", "gold_watch"]):
		Profile.stash.remove(st)
	Profile.stash.add("bolts", held_bolts)
	Profile.stash.add("gold_watch", watches)
	Profile.locker = MaterialLocker.new()
	Profile.money = money
	Profile.bench_level = 1
	Profile.crafted = {}
	hideout.queue_free()
	await process_frame


func _section_expedition() -> void:
	# Expeditions (0.38.0, owner 2026-11-20): five truck parts from loot and money, the haven's $500k, then leaving
	# wipes the stash but keeps the record, looks and settings. PvP: the server checks part builds and does the wipe.
	var stash := GridInventory.new("Stash", 8, 30)
	var truck: Array[String] = []
	_check(Expedition.build(stash, 1000000, truck, "frame") != "" and truck.is_empty(), "a part without its loot is refused")
	for id in Expedition.PARTS["frame"]["needs"]:
		stash.add(id, int(Expedition.PARTS["frame"]["needs"][id]))
	_check(Expedition.build(stash, 1000, truck, "frame") != "" and stash.count_of("scrap") == 20, "a part without its money is refused and takes nothing")
	_check(Expedition.build(stash, 1000000, truck, "frame") == "" and truck == ["frame"] and stash.count_of("scrap") == 0
		and stash.count_of("bolts") == 0, "the frame takes its loot and goes on the truck")
	_check(Expedition.build(stash, 1000000, truck, "frame") != "", "a part is built once")
	_check(not Expedition.can_leave(truck, 10000000), "you can't leave before the truck is finished")
	var full: Array[String] = []
	full.assign(Expedition.PARTS.keys())
	_check(not Expedition.can_leave(full, Expedition.HAVEN_PRICE - 1) and Expedition.can_leave(full, Expedition.HAVEN_PRICE),
		"a finished truck leaves once the haven's entry is there")
	# Solo: leaving starts the PvE stash over.
	Profile.load_profile()
	var saved := Profile.save_text()
	Profile.truck.assign(full)
	Profile.money = 700000
	Profile.stats["raids"] = 7
	Profile.bench_level = 2
	Profile.trader_levels["guns"] = 2
	Profile.stash.add("gold_bar", 1)
	var look := Profile.look.duplicate(true)
	var who := str(Profile.characters["selected"])
	Characters.add_xp(Profile.characters, who, 999999)
	var pool := int(Characters.char_of(Profile.characters, who)["exp_points"])
	_check(Profile.leave_solo(), "a ready truck leaves (solo)")
	var went := Characters.char_of(Profile.characters, who)
	_check(int(went["xp"]) == 0 and int(went["lvl_points"]) > 0
		and int(went["exp_points"]) == mini(pool + Expedition.POINTS, Characters.MAX_EXPEDITION_POINTS),
		"the character who went is back to level 1, keeps its level points, and earns %d points" % Expedition.POINTS)
	_check(Profile.money == Profile.START_MONEY and Profile.truck.is_empty() and Profile.expeditions == 1
		and Profile.bench_level == 1 and Profile.trader_level("guns") == 1 and Profile.stash.count_of("gold_bar") == 0,
		"leaving wipes the stash, money, truck, workbench and traders and counts the trip")
	_check(int(Profile.stats["raids"]) == 7 and Profile.look == look, "leaving keeps the record and your looks")
	_check(not Profile.leave_solo(), "and the new stash can't leave again straight away")
	var reloaded = JSON.parse_string(Profile.save_text())
	_check(Expedition.trips_of(reloaded) == 1, "the trip count is saved")
	# PvP: a part built from loot and money passes the server's check; made-up ones don't.
	var before := OnlineProfile.fresh()
	before["money"] = 200000
	var grid := GridInventory.new("Stash", OnlineProfile.STASH_WIDTH, OnlineProfile.STASH_ROWS[0])
	Profile._read_grid(before["stash"], grid)
	for id in Expedition.PARTS["supplies"]["needs"]:
		grid.add(id, int(Expedition.PARTS["supplies"]["needs"][id]))
	before["stash"] = Profile._write_grid(grid)
	before = OnlineProfile.clean(JSON.parse_string(JSON.stringify(before)))
	var after: Dictionary = JSON.parse_string(JSON.stringify(before))
	var built: Array[String] = []
	Expedition.build(grid, int(after["money"]), built, "supplies")
	after["stash"] = Profile._write_grid(grid)
	after["truck"] = built
	after["money"] = int(after["money"]) - int(Expedition.PARTS["supplies"]["money"])
	after = OnlineProfile.clean(JSON.parse_string(JSON.stringify(after)))
	var why := OnlineProfile.audit(before, after)
	_check(why == "", "the PvP check passes a truck part built from the stash (%s)" % why)
	var fake: Dictionary = JSON.parse_string(JSON.stringify(before))
	fake["truck"] = ["engine"]
	_check(OnlineProfile.audit(before, OnlineProfile.clean(fake)) != "", "the PvP check refuses a part without its loot and money")
	fake = JSON.parse_string(JSON.stringify(after))
	fake["truck"] = []
	_check(OnlineProfile.audit(after, OnlineProfile.clean(fake)) != "", "the PvP check refuses taking a part off")
	fake = JSON.parse_string(JSON.stringify(before))
	fake["expeditions"] = 3
	_check(OnlineProfile.audit(before, OnlineProfile.clean(fake)) != "", "the PvP check refuses a trip that didn't go through the server")
	_check(OnlineProfile.leave_expedition(after).is_empty(), "the server won't wipe a stash whose truck isn't ready")
	var ready: Dictionary = JSON.parse_string(JSON.stringify(after))
	ready["truck"] = Expedition.PARTS.keys()
	ready["money"] = 600000
	ready["stats"] = {"raids": 9, "extracts": 4, "deaths": 5, "earned": 1}
	var pvp_chars := Characters.fresh()
	Characters.char_of(pvp_chars, "vega")["exp_points"] = 9
	ready["characters"] = pvp_chars
	var gone := OnlineProfile.leave_expedition(ready)
	_check(int(Characters.char_of(Characters.clean(gone["characters"]), "vega")["exp_points"]) == Characters.MAX_EXPEDITION_POINTS,
		"PvP escapes earn points too, up to the character's cap")
	_check(int(gone.get("money", 0)) == OnlineProfile.START_MONEY and Expedition.trips_of(gone) == 1
		and int(gone["stats"]["raids"]) == 9 and Expedition.truck_of(gone).is_empty() and not OnlineProfile.clean(gone).is_empty(),
		"the server's PvP wipe gives a new PvP stash, the record and one trip")
	# The hideout's screen: THE TRUCK from the workbench, BUILD goes through the menu.
	Profile._apply(JSON.parse_string(saved))
	var money := Profile.money
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await process_frame
	Profile.money = 100000
	for id in Expedition.PARTS["radio"]["needs"]:
		Profile.stash.add(id, int(Expedition.PARTS["radio"]["needs"][id]))
	hideout.open_craft()
	(hideout.craft_screen.find_child("TruckButton", true, false) as Button).pressed.emit()
	_check(hideout.current_screen() == "truck", "THE TRUCK on the workbench opens the truck's screen")
	var row: Control = hideout.expedition_screen.find_child("radio", true, false)
	(row.find_child("BuildButton", true, false) as Button).pressed.emit()
	_check(Profile.truck == ["radio"] and Profile.money == 60000, "BUILD puts the radio on the truck for its money")
	_check((hideout.expedition_screen.find_child("LeaveButton", true, false) as Button).disabled, "LEAVE waits for a finished truck")
	hideout.queue_free()
	await process_frame
	# The leaving cutscene builds (looks only) and the truck shows only what's built.
	var scene = (load(ExpeditionCutscene.SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	_check(scene.find_child("Truck", true, false) != null, "the leaving cutscene shows the truck")
	scene.set_process(false)
	# The film (0.40.80): every shot plays through, the haven has its people, and a key skips to the end card.
	_check(scene._sets.size() == 2 and scene._halos.multimesh.instance_count > 20, "the ending has its shore and its lit-up haven")
	for t in range(0, int(ExpeditionCutscene.LENGTH), 2):
		scene._time = float(t)
		scene._place(float(t))
	scene._place(ExpeditionCutscene.CARD + 5.0)
	_check(scene._fade.color.a > 0.99 and scene._lines[0].modulate.a > 0.99, "the ending goes to black with its words up")
	scene._warm = 0
	scene._time = 5.0
	var any_key := InputEventKey.new()
	any_key.keycode = KEY_SPACE
	any_key.pressed = true
	scene._unhandled_input(any_key)
	_check(scene._time == ExpeditionCutscene.CARD and not scene._done, "a key skips the film to its end card, which still shows")
	scene.queue_free()
	var haven := HavenPeople.new()
	haven.set_meta(&"force_reacts", true)
	root.add_child(haven)
	haven.fill_town()
	haven.ready_props()
	_check(haven.members.size() >= 30, "the haven's market is full of people (%d)" % haven.members.size())
	await process_frame
	haven.queue_free()
	var bare := ExpeditionCutscene.build_truck(["frame"])
	var whole := ExpeditionCutscene.build_truck()
	_check(bare.get_child_count() < whole.get_child_count(), "a truck with only its frame has fewer pieces")
	bare.free()
	whole.free()
	Profile._apply(JSON.parse_string(saved))
	Profile.money = money
	Profile.save_profile()
	await process_frame


func _section_pvp_hideout() -> void:
	# The PvP hideout check (Stash update Phase 3, 0.31.3): the server only takes a profile the last one could have
	# become in the hideout. First the real hideout's own actions must all pass; then made-up changes must not.
	Profile.load_profile()
	var solo_file := FileAccess.get_file_as_string(Profile.PATH)
	GameSettings.pvp_stash_forced = true
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	await process_frame
	var start := OnlineProfile.fresh()
	start["money"] = 500000
	Profile.use_online(start)
	hideout._reload_stash()
	var snap := func() -> Dictionary: return JSON.parse_string(JSON.stringify(Profile.online_data()))
	var step := func(what: String, act: Callable) -> void:
		hideout.save_now()
		var before: Dictionary = snap.call()
		act.call()
		hideout.save_now()
		var after := OnlineProfile.clean(snap.call())
		after["stats"] = before["stats"]
		var why := OnlineProfile.audit(OnlineProfile.clean(before), after)
		_check(why == "", "the PvP hideout check passes: %s%s" % [what, "" if why == "" else " (refused: %s)" % why])
	step.call("buying", func() -> void: hideout.buy("bandage", 1); hideout.buy("pistol_ammo", 50); hideout.buy("pistol", 1))
	step.call("selling", func() -> void: hideout.sell(Profile.stash, _find_stack(Profile.stash.stacks, "ak")))
	step.call("moving and sorting", func() -> void: Profile.stash.sort())
	step.call("a stash upgrade", func() -> void: hideout.upgrade_stash())
	# (what a raid brings home is the server's own result, not a hideout change: put it straight in)
	var raid_gain := func(act: Callable) -> void:
		act.call()
		hideout.save_now()
	raid_gain.call(func() -> void:
		for id in ["red_dot", "foregrip", "bandage", "bandage", "bandage"]:
			Profile.stash.add(id, 1, ItemStack.FOUND)
		var worn_gun := ItemStack.new("ak")
		worn_gun.durability = 300
		Profile.stash.place(_spot_for(Profile.stash, worn_gun)))
	# Kill and extract quests move on the server as a raid ends (0.31.4), from the kills it counted.
	var quest_test := OnlineProfile.fresh()
	var quest_money := int(quest_test["money"])
	OnlineProfile.raid_quests(quest_test, [["scav", "ak"], ["scav", "shotgun"], ["scav", ""], ["sniper", "ak"]], 12000)
	_check(int(quest_test["quest_progress"].get("zeroing_in", 0)) == 3 and int(quest_test["quest_progress"].get("overwatch", 0)) == 0
		and int(quest_test["quest_progress"].get("house_call", 0)) == 1 and quest_test["quests_done"].has("packing_up")
		and int(quest_test["money"]) == quest_money + int(Quests.LIST["packing_up"]["reward"]),
		"an extract moves the open kill and extract quests the server counted, not the next level's (%s)" % quest_test["quest_progress"])
	quest_money = int(quest_test["money"])
	OnlineProfile.raid_quests(quest_test, [["scav", ""], ["scav", ""], ["scav", ""]], 50000)
	_check(int(quest_test["quest_progress"]["zeroing_in"]) == 5 and quest_test["quests_done"].count("zeroing_in") == 1
		and quest_test["quests_done"].count("packing_up") == 1
		and int(quest_test["money"]) == quest_money + int(Quests.LIST["zeroing_in"]["reward"]),
		"a kill quest finishes at its count and pays once; a finished quest doesn't pay again")
	raid_gain.call(func() -> void:
		Profile.quest_progress["zeroing_in"] = 5
		Profile.quests_done.append("zeroing_in")
		Profile.money += int(Quests.LIST["zeroing_in"]["reward"]))
	step.call("handing in found attachments", func() -> void: hideout.hand_in("spare_parts"))
	step.call("handing in found bandages", func() -> void: hideout.hand_in("first_aid"))
	step.call("spending up to a trader level and levelling up", func() -> void:
		for i in 3:
			hideout.buy("shotgun", 1)
		hideout.level_up("guns"))
	_check(Profile.trader_level("guns") == 2, "(the test reached Ponta level 2)")
	var worn: ItemStack = Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "ak" and st.durability < 1000)[0]
	step.call("repairing", func() -> void: hideout.repair(Profile.stash, worn))
	step.call("buying what the new level unlocked", func() -> void: hideout.buy("ak", 1))
	step.call("loading a gun and taking it out of the stash", func() -> void:
		var gun: ItemStack = Profile.stash.stacks.filter(func(st: ItemStack) -> bool: return st.id == "ak")[0]
		gun.loaded = 30
		var ammo: ItemStack = _find_stack(Profile.stash.stacks, "rifle_ammo")
		ammo.count -= 30
		Profile.stash.changed.emit())
	# Crafting (0.32.0): parts brought home from a raid, then crafted and a bench upgrade.
	raid_gain.call(func() -> void:
		for entry in [["gunpowder", 3], ["scrap", 4], ["bolts", 12], ["wires", 3], ["duct_tape", 1]]:
			Profile.stash.add(entry[0], entry[1], ItemStack.FOUND))
	step.call("crafting rounds", func() -> void: hideout.craft("rifle_ammo", 1))
	step.call("upgrading the workbench", func() -> void: hideout.upgrade_bench())
	_check(Profile.bench_level == 2, "(the test reached workbench level 2)")
	step.call("crafting at the new level", func() -> void: hideout.craft("grenade", 1))
	# The materials locker (0.38.7): bought once; moving materials in and out and crafting from it all pass.
	step.call("buying the materials locker", func() -> void: hideout.buy_locker())
	raid_gain.call(func() -> void:
		for entry in [["gunpowder", 2], ["scrap", 3], ["bolts", 6]]:
			Profile.stash.add(entry[0], entry[1], ItemStack.FOUND))
	step.call("storing materials in the locker", func() -> void: hideout.store_materials())
	_check(Profile.locker.count("bolts") >= 6 and Crafting.have(Profile.stash, "bolts") == 0, "(the test's bolts are in the locker)")
	step.call("crafting from the locker", func() -> void: hideout.craft("rifle_ammo", 1))
	step.call("taking materials out of the locker", func() -> void: hideout.take_material("bolts", 2))
	hideout.save_loadout("PvP test")
	step.call("equipping a saved loadout, buying it new", func() -> void: hideout.equip_loadout(0, true))
	raid_gain.call(func() -> void:   # (dying in a raid: the server keeps only the secure pocket)
		Profile.apply_inventory(hideout.inventory, Profile.death_loadout(Profile.capture_inventory(hideout.inventory))))
	step.call("taking the free kit with nothing on", func() -> void: hideout.take_free_kit())
	step.call("unloading the free kit's gun", func() -> void:
		var free_gun: ItemStack = hideout.inventory.equipped("secondary")
		_check(free_gun != null and free_gun.free and free_gun.loaded > 0, "(the test has the free kit's loaded gun)")
		hideout.screen.unload_gun(free_gun, null))
	# A full PvP stash never grows by itself: the server only keeps the sizes you can buy, so it refused every save after.
	var rows: int = Profile.stash.height
	var full_before: Array = Profile.stash.stacks.duplicate()
	for grid: GridInventory in hideout.inventory.grids() + [Profile.stash]:
		while not grid.find_spot("bandage").is_empty():
			grid.place(_spot_for(grid, ItemStack.new("bandage", ItemDB.max_stack("bandage"))))
	hideout.screen.unequip_to_inventory("secondary")
	var full_gun: ItemStack = hideout.inventory.equipped("secondary")
	full_gun.attachments = {"scope": "red_dot"}
	hideout.screen.detach(full_gun, "scope", null)
	_check(hideout.inventory.equipped("secondary") == full_gun and full_gun.attachments.has("scope") and Profile.stash.height == rows
		and not OnlineProfile.clean(snap.call()).is_empty(), "a full PvP stash refuses what has no room instead of growing (%d rows)" % Profile.stash.height)
	full_gun.attachments = {}
	for grid: GridInventory in hideout.inventory.grids():
		for st: ItemStack in grid.stacks.filter(func(b: ItemStack) -> bool: return b.id == "bandage" and not b.free):
			grid.remove(st)
	Profile.stash.stacks.assign(full_before)
	# SORT without growing puts everything back if it can't fit (here: more than the grid holds).
	var tight := GridInventory.new("Tight", 2, 2)
	for i in 4:
		tight.place(ItemStack.new("bandage", ItemDB.max_stack("bandage"), i % 2, i / 2))
	tight.stacks.append(ItemStack.new("bandage", ItemDB.max_stack("bandage"), 1, 1))
	_check(not tight.sort(false) and tight.height == 2 and tight.stacks.size() == 5 and tight.sort() and tight.height > 2,
		"SORT leaves things alone when they don't fit and it can't add rows")
	hideout.save_now()
	# Made-up changes are refused.
	var base := OnlineProfile.clean(snap.call())
	var refused := func(what: String, change: Callable) -> void:
		var faked: Dictionary = JSON.parse_string(JSON.stringify(base))
		change.call(faked)
		faked = OnlineProfile.clean(faked)
		faked["stats"] = base["stats"]
		var why := OnlineProfile.audit(base, faked)
		_check(why != "", "the PvP hideout check refuses %s (%s)" % [what, why])
	refused.call("money from nowhere", func(p: Dictionary) -> void: p["money"] = int(p["money"]) + 1000)
	refused.call("an item from nowhere (loot)", func(p: Dictionary) -> void: p["stash"].append({"id": "gold_watch", "count": 1, "x": 7, "y": 19}))
	refused.call("an item that isn't paid for", func(p: Dictionary) -> void: p["stash"].append({"id": "bandage", "count": 1, "x": 7, "y": 19}))
	refused.call("gear above the trader's level", func(p: Dictionary) -> void:
		p["stash"].append({"id": "armor_heavy", "count": 1, "x": 0, "y": 18})
		p["money"] = int(p["money"]) - 100000)
	refused.call("selling for more than the trader pays", func(p: Dictionary) -> void:
		var gun: Dictionary = p["stash"].filter(func(e: Dictionary) -> bool: return e["id"] == "pistol")[0]
		p["stash"].erase(gun)
		p["money"] = int(p["money"]) + ItemDB.value("pistol"))
	refused.call("a craft without its parts", func(p: Dictionary) -> void:
		p["crafted"] = {"grenade": int(p.get("crafted", {}).get("grenade", 0)) + 1}
		p["stash"].append({"id": "grenade", "count": 1, "x": 7, "y": 19}))
	refused.call("a craft above the workbench's level", func(p: Dictionary) -> void:
		p["bench_level"] = 1
		p["crafted"]["suppressor"] = 1)
	refused.call("a free workbench level", func(p: Dictionary) -> void: p["bench_level"] = 3)
	refused.call("materials from nowhere in the locker", func(p: Dictionary) -> void: p["locker"]["items"].append({"id": "gunpowder", "count": 5}))
	refused.call("selling the locker back", func(p: Dictionary) -> void: p["locker"] = {"owned": false, "items": []})
	var no_locker: Dictionary = JSON.parse_string(JSON.stringify(base))
	no_locker["locker"] = {"owned": false, "items": []}
	no_locker["money"] = int(base["money"]) + MaterialLocker.PRICE - 1
	no_locker = OnlineProfile.clean(no_locker)
	var locked: Dictionary = JSON.parse_string(JSON.stringify(no_locker))
	locked["locker"] = {"owned": true, "items": []}
	locked["money"] = int(no_locker["money"])
	_check(OnlineProfile.audit(no_locker, OnlineProfile.clean(locked)) != "", "the PvP hideout check refuses a free materials locker")
	locked["money"] = int(no_locker["money"]) - MaterialLocker.PRICE
	_check(OnlineProfile.audit(no_locker, OnlineProfile.clean(locked)) == "", "and takes one paid for")
	# A part found in raid, taken off its gun in the hideout (0.38.13): it was found on the gun ("fatt"), so it's still
	# found off it. This used to be refused ("found mark on red_dot"), sending the PvP stash back as it was.
	var on_gun: Dictionary = JSON.parse_string(JSON.stringify(base))
	on_gun["stash"].append({"id": "ak", "count": 1, "x": 0, "y": 0, "att": {"scope": "red_dot"}, "fatt": ["scope"]})
	on_gun = OnlineProfile.clean(on_gun)
	var part_off: Dictionary = JSON.parse_string(JSON.stringify(on_gun))
	part_off["stash"][-1] = {"id": "ak", "count": 1, "x": 0, "y": 0}
	part_off["stash"].append({"id": "red_dot", "count": 1, "x": 4, "y": 0, "found": true})
	part_off = OnlineProfile.clean(part_off)
	var off_why := OnlineProfile.audit(on_gun, part_off.duplicate(true))
	var on_why := OnlineProfile.audit(part_off, on_gun.duplicate(true))
	_check(off_why == "" and on_why == "", "a found-in-raid attachment comes off its gun and goes back on in the PvP hideout (%s, %s)" % [off_why, on_why])
	var plain_gun: Dictionary = JSON.parse_string(JSON.stringify(on_gun))
	plain_gun["stash"][-1].erase("fatt")
	_check(OnlineProfile.audit(OnlineProfile.clean(plain_gun), on_gun.duplicate(true)) != "", "but a found mark made up on a gun's attachment is refused")
	refused.call("a craft count going down", func(p: Dictionary) -> void: p["crafted"] = {})
	refused.call("a found-in-raid mark", func(p: Dictionary) -> void: p["stash"][0]["found"] = true)
	var worn_base: Dictionary = JSON.parse_string(JSON.stringify(base))
	worn_base["stash"][0]["d"] = 100
	worn_base = OnlineProfile.clean(worn_base)
	_check(OnlineProfile.audit(worn_base, base.duplicate(true)) != "", "the PvP hideout check refuses a free repair")
	refused.call("a free stash upgrade", func(p: Dictionary) -> void: p["stash_size"] = [8, 50])
	refused.call("a trader level not reached", func(p: Dictionary) -> void: p["trader_levels"] = {"guns": 3})
	refused.call("quest progress outside a raid", func(p: Dictionary) -> void: p["quest_progress"] = {"overwatch": 1})
	refused.call("kill quest progress from the game (only the server counts kills)", func(p: Dictionary) -> void:
		p["quest_progress"]["field_test"] = 1)
	refused.call("a quest done twice / undone", func(p: Dictionary) -> void: p["quests_done"] = [])
	refused.call("the free kit while carrying gear", func(p: Dictionary) -> void:
		p["free_kit_raid"] = int(p["stats"]["raids"])
		p["stash"].append({"id": "pistol", "count": 1, "x": 7, "y": 19, "free": true}))
	hideout.queue_free()
	await process_frame
	Profile.use_solo()
	GameSettings.pvp_stash_forced = false
	var file := FileAccess.open(Profile.PATH, FileAccess.WRITE)
	file.store_string(solo_file)
	file.close()
	Profile._loaded = false
	Profile.load_profile()


func _spot_for(grid: GridInventory, stack: ItemStack) -> ItemStack:
	var spot := grid.find_spot(stack.id)
	stack.set_spot(Vector2i(spot[0], spot[1]), spot[2])
	return stack


## A Net node in its own branch of the tree, with its own multiplayer API (like a separate game).
func _net_peer(branch_name: String) -> Network:
	var branch := Node.new()
	branch.name = branch_name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var net := Network.new()
	net.name = "Net"
	branch.add_child(net)
	return net


## Online tests (0.25.1): the server only takes shots, drops and loot moves for what a player carries, so each test
## player says it brought plenty (every gun, rounds, grenades and the items the tests drop).
func _send_test_kit(c: Network) -> void:
	var kit := []
	for id in ["ak", "pistol", "smg", "shotgun", "sniper", "phone", "gold_watch", "bunker_key", "backpack_medium"]:
		kit.append([id, 1, 0, 0, false, 0])
	for id in ["rifle_ammo", "pistol_ammo", "smg_ammo", "shells", "sniper_ammo", "grenade", "bandage"]:
		for i in 4:
			kit.append([id, ItemDB.max_stack(id), 0, 0, false, 0])
	c.send_kit(kit)


## Waits until `condition` is true (checked every frame, up to ~5 s).
func _physics_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _until(condition: Callable, seconds := 0.0) -> void:
	# (seconds > 0: wait up to that much real time instead of 300 frames, for things on a real clock)
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	var i := 0
	while (i < 300 if seconds <= 0.0 else Time.get_ticks_msec() < until):
		if condition.call():
			return
		i += 1
		await process_frame


## Daily quests (0.41.39): three a day from the pool, no repeats until it's been round, counted at an extract, paid once.
func _test_daily_quests() -> void:
	Quests.daily_on = true
	var good := true
	for id: String in Quests.DAILY:
		var quest: Dictionary = Quests.DAILY[id]
		good = good and quest["kind"] in ["kill", "extract", "visit"] and int(quest["reward"]) > 0 and quest["text"].ends_with(".")
		if quest.has("place"):
			good = good and [RaidMap.FRONTLINES, "res://scenes/maps/riptide.tscn", "res://scenes/maps/park.tscn"].any(func(map: String) -> bool:
				return FileAccess.get_file_as_string(map).contains("metadata/place = \"%s\"" % quest["place"]))
	_check(good and Quests.DAILY.size() >= 30 and not Quests.DAILY.keys().any(func(id: String) -> bool: return Quests.LIST.has(id)),
		"%d daily quests in the pool, every place in them is on a map" % Quests.DAILY.size())
	var soon := []
	for day in range(20000, 20400):
		var three := Quests.daily_of(day)
		var last := Quests.daily_of(day - 1)
		for tier in 3:
			if three[tier] == last[tier]:
				soon.append(day)
	_check(Quests.daily_of(20001) == Quests.daily_of(20001) and Quests.daily_of(20001).size() == 3 and soon.is_empty(),
		"three a day, the same for everyone, never yesterday's again (%s)" % [soon])
	var state := Quests.daily_state(null, 20001)
	var easy: String = Quests.daily_of(20001)[0]
	var plenty: Array = []
	for i in 30:
		plenty.append(["boss_volt", "ak", ["far", "quiet"]])
	var places := Quests.DAILY.values().filter(func(q: Dictionary) -> bool: return q.has("place")).map(func(q: Dictionary) -> String: return "place:" + q["place"])
	var paid := 0
	for i in 5:
		paid += int(Quests.daily_extracted(state, plenty, places, 90000, "")[0])
	var due := 0
	for id: String in state["done"]:
		due += int(Quests.DAILY[id]["reward"])
	_check(paid == due and paid > 0, "extracting moves them and each pays once ($%d, %s)" % [paid, state["done"]])
	_check(Quests.daily_state(state, 20002)["done"].is_empty() and Quests.daily_state({"day": 20001.0, "progress": {easy: 999, "nope": 4}, "done": ["nope"]}, 20001) == {"day": 20001, "done": [],
			"progress": {easy: int(Quests.DAILY[easy]["count"]), Quests.daily_of(20001)[1]: 0, Quests.daily_of(20001)[2]: 0}},
		"the next day starts over, and a made-up save is cleaned")
	_check(Quests.kill_counts(Quests.DAILY["d_boss"], ["boss_ace", "", []]) and not Quests.kill_counts(Quests.DAILY["d_boss"], ["raider", "", []])
		and Quests.kill_counts(Quests.DAILY["d_shotgun"], ["scav", "brawler", []]) and not Quests.kill_counts(Quests.DAILY["d_shotgun"], ["scav", "grenade", ["grenade"]])
		and Quests.kill_counts(Quests.LIST["hard_targets"], ["troop_volt", "ak", []]) and not Quests.kill_counts(Quests.DAILY["d_shotgun"], ["scav", "ak", []]),
		"any boss, any shotgun, and Volt's troopers count as Raiders")
	# The server moves PvP's: a game can't send its own.
	var server_side := {}
	server_side["money"] = 100
	OnlineProfile.raid_quests(server_side, plenty, 90000, places, "", 20001)
	_check(int(server_side["money"]) > 100 and int(server_side["daily"]["day"]) == 20001, "online the server counts them for the day the raid started")
	Quests.daily_on = false


## The online view's clock (NetClock, 0.41.31): steady updates keep the short delay, uneven ones get a longer one, time
## never runs backwards, and the view always has a newer update to move toward.
func _test_net_clock() -> void:
	var worst := {}
	for uneven: float in [0.0, 0.12]:
		var clock := NetClock.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var coming := []   # [arrival, server time]
		var last_in := 0.0
		for i in 400:
			# (in order: a late one holds up those behind it, like a web connection)
			last_in = maxf(last_in, i * 0.05 + 0.04 + (rng.randf() * uneven))
			coming.append([last_in, 100.0 + i * 0.05])
		var newest := 0.0
		var before := 0.0
		var back := false
		var dry := 0
		for frame in 60 * 19:
			var t := frame / 60.0
			while not coming.is_empty() and coming[0][0] <= t:
				newest = coming[0][1]
				clock.got(newest, t)
				coming.pop_front()
			if not clock.ready():
				continue
			var view := clock.view_time(t)
			back = back or view < before
			before = view
			if t > 5.0 and view > newest:
				dry += 1
		worst[uneven] = 19.0 + 100.0 - before
		_check(not back and dry < 12, "online view, updates up to %d ms late: time never runs backwards, %d frames of 840 without a newer update" % [roundi(uneven * 1000), dry])
	_check(worst[0.0] < 0.17 and worst[0.12] > worst[0.0] + 0.04 and worst[0.12] < 0.32,
		"a steady connection sees others %d ms ago, an uneven one %d ms" % [roundi(worst[0.0] * 1000), roundi(worst[0.12] * 1000)])


func _section_pvp() -> void:
	# Shooting each other (0.7.7): the server checks every shot against its own copy of the map and the other
	# players where the shooter saw them (lag compensation); damage comes from the weapon, armor on the victim.
	var server := _net_peer("PvpServer")
	var c1 := _net_peer("PvpClient1")
	var c2 := _net_peer("PvpClient2")
	server.start_server(19082)
	server.guard.check_moves = false   # (this section puts players wherever it needs them; "anticheat" checks moves)
	server.matchmaker.queue_countdown = 0.2
	server.matchmaker.bot_maps = []   # (0.39.4: raids now fill to 6 PMCs; this section checks player-vs-player only, so no AI PMCs)
	var got := {"hits": [], "confirmed": [], "kills": 0, "heard": [], "feed": []}
	c2.player_fired.connect(func(_peer: int, _from: Vector3, _end: Vector3, weapon: String, _quiet: bool) -> void: got["heard"].append(weapon))
	# (The target's game reports what each hit did after its armor; here, armor that takes 25% off.)
	c2.got_hit.connect(func(amount: int, _from: Vector3, headshot: bool, _burst: int, head_part: int) -> void:
		got["head_part"] = head_part
		got["hits"].append([amount, headshot])
		c2.report_damage(roundi(amount * 0.75)))
	c1.shot_confirmed.connect(func(headshot: bool, amount: int, _pos: Vector3) -> void:
		got["confirmed"].append(headshot)
		got["shown"] = got.get("shown", []) + [amount])
	c1.damage_shown.connect(func(amount: int, _headshot: bool, _pos: Vector3) -> void:
		got["after_armor"] = got.get("after_armor", []) + [amount])
	for client in [c1, c2]:
		client.kill_feed.connect(func(killer: String, victim: String, mine: bool, ours: bool) -> void:
			got["feed"].append(["%s>%s" % [killer, victim], mine, ours]))
	c1.kill_confirmed.connect(func(target: String) -> void:
		got["kills"] += 1
		got["target"] = target)
	c1.go_online("localhost:19082", "Shooter")
	c2.go_online("localhost:19082", "Target")
	await _until(func() -> bool: return c1.is_client() and c2.is_client() and c1.party_code != "" and c2.party_code != "")
	c1.set_queued(true)
	c2.set_queued(true)
	await _until(func() -> bool: return c1.in_raid and c2.in_raid)
	for c in [c1, c2]:
		_send_test_kit(c)
	var world: RaidWorld = server._worlds.values()[0] if not server._worlds.is_empty() else null
	_check(world != null and world.get_node_or_null("Main/Level") != null and world.get_node_or_null("Main/Player") == null,
		"each online raid gets its own copy of the map on the server (map only)")
	# (Only the players' shots here: the raid's AI hitting the target made the hit list flaky.)
	if world != null:
		for connection in world.player_hit.get_connections():
			world.player_hit.disconnect(connection["callable"])
	await _frames(5)
	var c1_id: int = c1.multiplayer.get_unique_id()
	var c2_id: int = c2.multiplayer.get_unique_id()

	# Target stands still facing the shooter; the shooter fires at the body, then the head.
	# (Shots are checked where targets were ~0.1 s ago in real time, and the test runs faster than real time,
	# so each move is held for a moment of real time.)
	var stand := func(c: Network, pos: Vector3) -> void:
		for i in 4:
			c.send_state([pos, 0.0, 0.0, 0.0, 0])
			await _frames(2)
			OS.delay_msec(40)
	await stand.call(c2, Vector3(0, 0.1, -10))
	await stand.call(c1, Vector3(0, 0.1, -4))
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, -4), PackedVector3Array([(Vector3(0, 0.8, -10) - Vector3(0, 1.5, -4)).normalized()]), "ak")
	await _until(func() -> bool: return not got["hits"].is_empty())
	_check(got["hits"] == [[25, false]] and got["confirmed"] == [false], "an AK body shot hits the other player for 25 (%s)" % str(got["hits"]))
	await _until(func() -> bool: return got.has("after_armor"))
	_check(got.get("shown", []) == [0] and got.get("after_armor", []) == [19],
		"online, the shooter's damage number is what the hit did after the target's armor (0.17.1: %s)" % str(got.get("after_armor", [])))
	await _until(func() -> bool: return not got["heard"].is_empty())
	_check(got["heard"] == ["ak"], "the other player hears the shot (0.15.28: %s)" % str(got["heard"]))
	await _frames(4)
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, -4), PackedVector3Array([(Vector3(0, 1.75, -10) - Vector3(0, 1.5, -4)).normalized()]), "ak")
	await _until(func() -> bool: return got["hits"].size() >= 2)
	_check(got["hits"].size() == 2 and got["hits"][1] == [40, true], "a headshot does 1.6x (0.39.22: %s)" % str(got["hits"]))
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, -4), PackedVector3Array([Vector3(1, 0, 0)]), "ak")
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, -4), PackedVector3Array([(Vector3(0, 0.8, -10) - Vector3(0, 1.5, -4)).normalized()]), "gold_watch")
	OS.delay_msec(60)
	c1.send_shot(Vector3(30, 1.5, -4), PackedVector3Array([Vector3(0, 0, -1)]), "ak")
	await _frames(20)
	_check(got["hits"].size() == 2, "misses, non-weapons and shots from somewhere else don't count")

	# Walls block shots (the north wall at z = 40.5).
	await stand.call(c2, Vector3(0, 0.1, 43))
	await stand.call(c1, Vector3(0, 0.1, 38))
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, 38), PackedVector3Array([Vector3(0, -0.05, 1).normalized()]), "ak")
	await _frames(20)
	_check(got["hits"].size() == 2, "a wall stops the shot")

	# Lag compensation: a shot counts where the target was on the shooter's screen.
	var now: float = server._now()
	_test_net_clock()
	# A shot can't start on the far side of a wall (0.41.31).
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	(wall_shape.shape as BoxShape3D).size = Vector3(4, 4, 0.3)
	wall.add_child(wall_shape)
	world.add_child(wall)
	wall.global_position = Vector3(10, 302, 0)
	await _frames(2)
	var beside := [Vector3(10, 300, 1), 0.0, 0.0, 0.0, 0]
	_check(world.can_shoot_from(beside, Vector3(10.4, 301.6, 0.8)) and not world.can_shoot_from(beside, Vector3(10, 301.6, -0.8)),
		"a shot has to start on your side of a wall")
	wall.queue_free()
	world.record(901, [Vector3(10, 0.1, 0), 0.0, 0.0, 0.0, 0], now - 0.3)
	world.record(901, [Vector3(14, 0.1, 0), 0.0, 0.0, 0.0, 0], now)
	var at_then := world.trace_shot(c1_id, Vector3(10, 1.0, 6), Vector3(0, 0, -1), 50.0, now - 0.3, now)
	var at_now := world.trace_shot(c1_id, Vector3(10, 1.0, 6), Vector3(0, 0, -1), 50.0, now, now)
	_check(at_then.get("peer") == 901 and not at_now.has("peer"), "shots are checked against where the target was when you fired")
	world.forget(901)

	# What you see is what the server checks (0.41.31): a player running past is drawn on the shooter's screen where the
	# server looks for them when that shot comes in.
	var seen_body := (load("res://scenes/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	seen_body.clocked = true
	main.add_child(seen_body)
	seen_body.set_process(false)
	var off := 0.0
	var ran := 0.0
	for k in 40:
		c2.send_state([Vector3(-4 + 0.2 * k, 0.1, -10), 0.0, 0.0, 0.0, 0])
		for f in 2:
			OS.delay_msec(12)
			await process_frame
			if c1.states.has(c2_id):
				seen_body.push_state(c1.states[c2_id], c1.state_times[c2_id])
				var moment := c1.client_view_time()
				seen_body.update_view(moment, 0.012)
				if k > 15:
					off = maxf(off, seen_body.global_position.distance_to(world.state_at(c2_id, moment)[0]))
					ran = maxf(ran, seen_body.global_position.x)
	seen_body.queue_free()
	_check(off < 0.02 and ran > 0.0, "a running player is on your screen exactly where the server checks your shot (%.3f m off)" % off)

	# Dying credits the last attacker; the victim's own armor applies to hits.
	await stand.call(c2, Vector3(0, 0.1, -10))
	await stand.call(c1, Vector3(0, 0.1, -4))
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, -4), PackedVector3Array([(Vector3(0, 0.8, -10) - Vector3(0, 1.5, -4)).normalized()]), "pistol")
	await _until(func() -> bool: return got["hits"].size() >= 3)
	_check(got["hits"].size() == 3 and got["hits"][2] == [14, false], "pistol body shot: 14")
	# The new guns online (0.15.17): Wasp and Lancer body shots, a Lancer headshot.
	var head_dir := (Vector3(0, 1.75, -10) - Vector3(0, 1.5, -4)).normalized()
	var body_dir := (Vector3(0, 0.8, -10) - Vector3(0, 1.5, -4)).normalized()
	for shot: Array in [["smg", body_dir], ["sniper", body_dir], ["sniper", head_dir]]:
		OS.delay_msec(60)
		var n: int = got["hits"].size()
		c1.send_shot(Vector3(0, 1.5, -4), PackedVector3Array([shot[1]]), shot[0])
		await _until(func() -> bool: return got["hits"].size() > n)
	_check(got["hits"].slice(3, 6) == [[20, false], [70, false], [109, true]],
		"online: Wasp body 20, Lancer body 70, Lancer headshot 109 (%s)" % str(got["hits"].slice(3, 6)))
	# A shotgun's pellets (0.15.2): all of them that hit add up into one hit; more pellets than it fires don't count.
	var chest := (Vector3(0, 0.8, -10) - Vector3(0, 1.5, -4)).normalized()
	var too_many := PackedVector3Array()
	too_many.resize(9)
	too_many.fill(chest)
	OS.delay_msec(60)
	c1.send_shot(Vector3(0, 1.5, -4), too_many, "shotgun")
	OS.delay_msec(60)
	too_many.resize(8)
	c1.send_shot(Vector3(0, 1.5, -4), too_many, "shotgun")
	await _until(func() -> bool: return got["hits"].size() >= 7)
	_check(got["hits"].size() == 7 and got["hits"][6] == [8 * 15, false], "8 shotgun pellets up close: one hit of 120 (%s)" % str(got["hits"]))
	# (0.40.63) two of the pellets in the head: still one hit, and it says how much of it the head took.
	too_many[0] = head_dir
	too_many[1] = head_dir
	OS.delay_msec(900)   # (the Mauler's pump: the shots above used up the slack)
	c1.send_shot(Vector3(0, 1.5, -4), too_many, "shotgun")
	await _until(func() -> bool: return got["hits"].size() >= 8)
	_check(got["hits"].size() == 8 and got["hits"][7] == [6 * 15 + 45, true] and got["head_part"] == 45,
		"6 pellets on the body, 2 on the head: 90 for the armor, 45 for the helmet (%s, %s)" % [str(got["hits"].slice(7)), str(got["head_part"])])
	# The parts on a player's gun (0.40.x): the server keeps them, tells the rest of the raid, and a shot's noise comes
	# from them exactly like solo's (a Muzzle Brake is louder; a Heavy Suppressor counts only when it's fitted).
	var bare_noise := float(ItemDB.weapon_stats(ItemStack.new("ak"))["noise"])
	c1.send_gun_parts("ak", {"barrel": "muzzle_brake", "scope": "not_a_part", "grip": "drum_mag"})
	await _until(func() -> bool: return c2.remote_parts.has(c1_id))
	_check(c2.remote_parts.get(c1_id) == ["ak", {"barrel": "muzzle_brake"}] and server._fitted.get(c1_id) == ["ak", {"barrel": "muzzle_brake"}],
		"a player's gun parts reach the others in the raid (only real parts that fit) (%s)" % [c2.remote_parts.get(c1_id)])
	var c1_carried: Dictionary = server._carried.get_or_add(c1_id, {})
	c1_carried["muzzle_brake"] = 1
	_check(is_equal_approx(float(ItemDB.weapon_stats(server.fitted_gun(c1_id, "ak"))["noise"]), bare_noise * 1.15)
		and not ItemDB.has_suppressor(server.fitted_gun(c1_id, "ak")), "online a Muzzle Brake makes shots louder, like solo")
	_check(server.fitted_gun(c1_id, "pistol").attachments.is_empty(), "another gun than the one they said: no parts")
	c1_carried.erase("muzzle_brake")
	_check(server.fitted_gun(c1_id, "ak").attachments.is_empty(), "parts they don't carry don't count")
	c1_carried["heavy_suppressor"] = 1
	_check(not ItemDB.has_suppressor(server.fitted_gun(c1_id, "ak")), "a Heavy Suppressor only carried (not fitted) doesn't quiet the gun")
	c1.send_gun_parts("ak", {"barrel": "heavy_suppressor"})
	await _until(func() -> bool: return server._fitted.get(c1_id, ["", {}])[1].get("barrel", "") == "heavy_suppressor")
	_check(is_equal_approx(float(ItemDB.weapon_stats(server.fitted_gun(c1_id, "ak"))["noise"]), bare_noise * 0.4)
		and ItemDB.has_suppressor(server.fitted_gun(c1_id, "ak")), "fitted, the Heavy Suppressor quiets it like solo")
	var said_parts: String = c1._sent_parts
	c1.send_gun_parts("ak", {"barrel": "heavy_suppressor"})
	_check(c1._sent_parts == said_parts, "the same parts aren't sent again")
	c1_carried.erase("heavy_suppressor")
	c1.send_gun_parts("", {})
	# What a player wears (0.40.73): the others hear it, only real gear in its own place.
	c1.send_gear(["armor_heavy", "helmet_good", "backpack_large"])
	await _until(func() -> bool: return c2.remote_gear.has(c1_id))
	_check(c2.remote_gear.get(c1_id) == ["armor_heavy", "helmet_good", "backpack_large"], "a player's armor, helmet and backpack reach the others (%s)" % [c2.remote_gear.get(c1_id)])
	c1.send_gear(["helmet_good", "not_a_helmet", ""])
	await _until(func() -> bool: return c2.remote_gear.get(c1_id) == ["", "", ""])
	_check(c2.remote_gear.get(c1_id) == ["", "", ""], "gear in the wrong place, or that isn't gear, isn't passed on (%s)" % [c2.remote_gear.get(c1_id)])
	c2.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, RemotePlayer.FLAG_DEAD])
	await _until(func() -> bool: return got["kills"] == 1)
	_check(got["kills"] == 1 and got.get("target") == "player", "the killer is told about the kill (and that it was a player)")
	# The kill feed (0.18.9): everyone in the raid is told who killed whom, each from their own side.
	await _until(func() -> bool: return got["feed"].size() >= 2)
	var feed_lines: Array = got["feed"]
	# (0.41.31: strangers are named by the raid's call signs, never the name they typed)
	var signs: Dictionary = server.matchmaker.raids[server.matchmaker.players[c1_id]["raid"]]["signs"]
	_check(feed_lines.size() == 2 and feed_lines.any(func(l: Array) -> bool: return l[0] == "Shooter>" + signs[c2_id])
		and feed_lines.any(func(l: Array) -> bool: return l[0] == signs[c1_id] + ">Target") and feed_lines[0][1] != feed_lines[1][1]
		and feed_lines[0][2] != feed_lines[1][2],
		"the kill feed goes to the whole raid, marked for the killer and the one who died (%s)" % [feed_lines])
	# Grenades online: a kill counts for the thrower, player or AI, and their game knows it was the grenade.
	server._player_states[c2_id][4] = 0   # (back up, for this)
	for table: Dictionary in [server._last_attacker, server._player_kills]:
		table.clear()
	got["feed"].clear()
	var events := []
	c1.enemy_event.connect(func(_id: int, kind: String, _pos: Vector3) -> void: events.append(kind))
	c1.kill_confirmed.connect(func(target: String) -> void: events.append("kill " + target))
	await stand.call(c2, Vector3(0, 0.1, -10))
	await stand.call(c1, Vector3(0, 0.1, -4))
	var prey := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	prey.process_mode = Node.PROCESS_MODE_DISABLED
	world.raid.add_child(prey)
	prey.global_position = Vector3(1.5, 0.1, -7)
	prey.health.current = 1
	c1.send_grenade(Vector3(0, 1.5, -4), Vector3.ZERO)
	var nades: Array = []
	await _until(func() -> bool:
		nades.assign(world.raid.get_children().filter(func(n: Node) -> bool: return n is Grenade))
		return not nades.is_empty())
	(nades[0] as Grenade).global_position = Vector3(0, 0.4, -8.5)
	(nades[0] as Grenade).explode()
	await _until(func() -> bool: return events.has("kill scav"))
	_check(events.find(Network.GRENADE_KILL) >= 0 and events.find("kill scav") > events.find(Network.GRENADE_KILL),
		"an AI your grenade kills online is confirmed to you, as the grenade's (%s)" % [events])
	_check(server._last_attacker.get(c2_id, [0])[0] == c1_id and not server._last_attacker.has(c1_id),
		"a player your grenade hurts is your kill if they die of it (you're never your own)")
	c2.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, RemotePlayer.FLAG_DEAD])
	await _until(func() -> bool: return got["feed"].size() >= 2)
	_check(got["feed"].has(["Shooter>" + signs[c2_id], true, false]), "and the feed says so (%s)" % [got["feed"]])
	# Nobody to credit (a scav, a fall): the raid still hears of the death.
	server._player_states[c2_id][4] = 0
	got["feed"].clear()
	await stand.call(c2, Vector3(0, 0.1, -10))
	c2.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, RemotePlayer.FLAG_DEAD])
	await _until(func() -> bool: return got["feed"].size() >= 2)
	_check(got["feed"].size() == 2 and got["feed"].any(func(l: Array) -> bool: return l[0] == ">Target"), "a death nobody gets the credit for is in the feed too (%s)" % [got["feed"]])
	var net_raid := main.get_node("NetRaid") as NetRaid
	var raid_kills_were: Array = Quests.raid_kills.duplicate()
	var kills_were := player.kills
	net_raid.on_enemy_event(1, Network.GRENADE_KILL, Vector3.ZERO)
	net_raid._on_kill_confirmed("scav")
	_check(player.kills == kills_were + 1 and Quests.raid_kills[-1] == ["scav", "grenade", ["grenade"]] and not net_raid._grenade_kill,
		"online, your grenade's kill counts as the grenade's, not the gun's in your hand")
	Quests.raid_kills = raid_kills_were
	player.kills = kills_were
	var before := player.health.current
	net_raid.apply_hit(28, Vector3(0, 0, -20), false)
	# (In a full run the player died in an earlier section, and a dead player takes no more hits.)
	var expected := 0 if player.controls_locked() else roundi(28 * player.health.damage_multiplier)
	_check(before - player.health.current == expected, "the victim takes the hit through their own armor (%d)" % expected)
	player.health.heal(100)

	for c in [c1, c2]:
		c.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	await _frames(2)
	_check(server._worlds.is_empty(), "the raid's map copy is removed when the raid ends")
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1, c2]:
		n.get_parent().queue_free()


func _section_online_ai() -> void:
	# Everyone sees the same AI (0.7.8): scavs and Raiders run on the server (one raid world each); players see
	# puppets. Scavs see/hear/shoot/bash players through proxy bodies; players' shots and knives hit server scavs.
	var server := _net_peer("AiServer")
	var c1 := _net_peer("AiClient1")
	var c2 := _net_peer("AiClient2")
	server.start_server(19083)
	server.guard.check_moves = false   # (this section puts players wherever it needs them; "anticheat" checks moves)
	var got := {"hits": [], "bashes": 0, "confirmed": 0, "kills": 0, "events": []}
	c1.got_hit.connect(func(amount: int, _from: Vector3, _h: bool, _b: int, _p: int) -> void: got["hits"].append(amount))
	c1.bashed.connect(func(_a: int, _f: Vector3, _s: float, _b: float) -> void: got["bashes"] += 1)
	c1.shot_confirmed.connect(func(_h: bool, _amount: int, _pos: Vector3) -> void: got["confirmed"] += 1)
	c1.kill_confirmed.connect(func(_target: String) -> void: got["kills"] += 1)
	c1.enemy_event.connect(func(id: int, kind: String, pos: Vector3) -> void: got["events"].append([id, kind, pos]))
	for c in [c1, c2]:
		c.go_online("localhost:19083", "AiTester")
	await _until(func() -> bool: return c1.is_client() and c2.is_client() and c1.party_code != "" and c2.party_code != "")
	c1.start_now()
	c2.start_now()
	await _until(func() -> bool: return c1.in_raid and c2.in_raid and server._worlds.size() == 2)
	for c in [c1, c2]:
		_send_test_kit(c)
	var c1_id: int = c1.multiplayer.get_unique_id()
	var c2_id: int = c2.multiplayer.get_unique_id()
	var w1: RaidWorld = server._worlds[server.matchmaker.players[c1_id]["raid"]]
	var w2: RaidWorld = server._worlds[server.matchmaker.players[c2_id]["raid"]]
	for i in 6:
		c1.send_state([Vector3(0, 0.1, -30), 0.0, 0.0, 0.0, 0])
		c2.send_state([Vector3(0, 0.1, -30), 0.0, 0.0, 0.0, 0])
		await _frames(3)
	var scavs1 := RaidScope.nodes(w1.raid, &"enemies")
	_check(scavs1.size() == 3 and RaidScope.nodes(w2.raid, &"enemies").size() == 3, "each online raid spawns its own 3 scavs on the server")
	var w1_spawner := w1.raid.get_node("EnemySpawner") as EnemySpawner
	_check(w1_spawner.player_starts.size() == 1 and w1_spawner.player_starts[0].distance_to(Raid.spawn_position(
		w1.raid.get_node("PlayerSpawns").get_children(), int(server.matchmaker.raids[server.matchmaker.players[c1_id]["raid"]]["spawns"][c1_id][0]), 0,
		int(server.matchmaker.raids[server.matchmaker.players[c1_id]["raid"]]["seed"]))) < 0.1,
		"the server's AI is told where the raid's players will start (0.38.10)")
	_check(scavs1.all(func(e: Node) -> bool: return RaidScope.nodes(e, &"player") == [w1.proxies.get(c1_id)]),
		"a raid's scavs only see that raid's players (one proxy each)")
	await _until(func() -> bool: return c1.enemies.size() == 3)
	_check(c1.enemies.size() == 3 and c1.enemies[0][2].size() == 4, "players get the raid's scavs (position, facing, pose, hits)")

	# Puppets: copies that only follow the server.
	var net_raid := main.get_node("NetRaid") as NetRaid
	var sounds_before := main.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D).size()
	var near_you := Vector3(player.global_position.x, 0.0, player.global_position.z)   # (wherever the extract test left you)
	net_raid.on_player_fired(5, near_you + Vector3(0, 1.5, 4), near_you + Vector3(0, 1.5, 20), "smg", true)
	net_raid.on_player_fired(5, near_you + Vector3(0, 1.5, 4), near_you + Vector3(0, 1.5, 20), "not_a_gun", false)
	_check(main.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D).size() == sounds_before + 1,
		"another player's shot plays where they stand (0.15.28)")
	# Another player's gun shows the parts on it (relayed by the server, Network.remote_parts), and their shot flashes
	# at its muzzle like ours (its size from the gun with those parts).
	HeldGun.dress_headless = true   # (looks are never built headless; the test builds them to check)
	Network.main.remote_parts[77] = ["ak", {"barrel": "suppressor", "scope": "holo_sight"}]
	var armed_ak := RemotePlayer.FLAG_ARMED | (AILoadouts.NET_GUNS.find("ak") << Hitbox.GUN_SHIFT)
	net_raid.sync_remotes({77: [near_you + Vector3(0, 0.1, 6), 0.0, 0.0, 0.0, armed_ak]})
	var other_body: RemotePlayer = net_raid.remotes.get(77)
	other_body.update_view(Time.get_ticks_msec() / 1000.0, 0.016)
	var their_gun := other_body.gun_model
	var their_parts := their_gun.get_node_or_null("Attachments")
	_check(their_gun.get_meta("gun", "") == "ak" and their_parts != null and their_parts.get_child_count() == 2,
		"another player's held gun shows the parts on it (%s)" % [their_parts.get_child_count() if their_parts else -1])
	var parts_ak := ItemStack.new("ak")
	parts_ak.attachments = {"barrel": "suppressor", "scope": "holo_sight"}
	net_raid.on_player_fired(77, near_you + Vector3(0, 1.5, 6), near_you + Vector3(0, 1.5, 30), "ak", true)
	var their_flash := their_gun.get_node_or_null("Muzzle/Flash") as Node3D
	_check(their_flash != null and their_flash.visible and is_equal_approx(their_flash.scale.x, float(ItemDB.weapon_stats(parts_ak).get("flash", 1.0))),
		"their shot flashes at their gun's muzzle, sized like our own")
	other_body._process(0.1)
	_check(not their_flash.visible, "and the flash is gone a moment later")
	# Their armor, helmet and backpack are on their body, over the outfit (0.40.73).
	WornGear.dress_headless = true
	var worn_on := func() -> int: return other_body.model.find_children("Worn*", "MeshInstance3D", true, false).size()
	Network.main.remote_gear[77] = ["armor_heavy", "helmet_good", "backpack_large"]
	var there := near_you + Vector3(0, 0.1, 6)
	net_raid.sync_remotes({77: [there, 0.0, 0.0, 0.0, armed_ak]})
	var all_on: int = worn_on.call()
	Network.main.remote_gear[77] = ["", "helmet_good", ""]
	net_raid.sync_remotes({77: [there, 0.0, 0.0, 0.0, armed_ak]})
	var helmet_only: int = worn_on.call()
	Network.main.remote_gear[77] = ["", "", ""]
	net_raid.sync_remotes({77: [there, 0.0, 0.0, 0.0, armed_ak]})
	_check(all_on > helmet_only and helmet_only >= 1 and worn_on.call() == 0, "another player's gear is on their body and comes off with it (%d, %d, %d pieces)" % [all_on, helmet_only, worn_on.call()])
	Network.main.remote_gear.erase(77)
	WornGear.dress_headless = false
	# Their gun tilts with where they look (0.40.81), and their body's hitbox stays put.
	var gun_up := []
	for look: float in [-0.8, 0.0, 0.8]:
		other_body._buffer.clear()
		for i in 60:
			other_body.push_state([there, 0.0, look, 0.0, armed_ak | RemotePlayer.FLAG_AIM], 400.0 + look * 10.0 + i / 60.0)
			other_body.update_view(400.0 + look * 10.0 + i / 60.0, 1.0 / 60.0)
		gun_up.append([asin(-other_body.gun_model.global_basis.z.normalized().y), other_body.body_shape.position])
	_check(gun_up[0][0] < -0.6 and absf(gun_up[1][0]) < 0.15 and gun_up[2][0] > 0.6 and gun_up[0][1] == gun_up[2][1],
		"another player's gun points where they look, down, level and up (%.2f, %.2f, %.2f)" % [gun_up[0][0], gun_up[1][0], gun_up[2][0]])
	other_body._buffer.clear()
	# What their hands do and the way they move (0.40.73): reloading, off the ground, sideways and backward steps.
	var pose := other_body.pose
	var at := 500.0
	for i in 40:
		other_body.push_state([there + Vector3(3.0 * i / 60.0, 0, 0), 0.0, 0.0, 0.0, armed_ak | Hitbox.ACT_RELOAD << Hitbox.ACT_SHIFT | Hitbox.FLAG_AIR], at)
		other_body.update_view(at, 1.0 / 60.0)
		at += 1.0 / 60.0
	_check(pose.act == "reload" and pose.act_t > 0.0 and pose.air == 1.0 and pose.move.x > 1.0 and absf(pose.move.y) < 0.5,
		"other players reload, jump and step sideways on screen (%s %.2f, air %.1f, %s)" % [pose.act, pose.act_t, pose.air, pose.move])
	_check(Hitbox.gun_of(armed_ak | Hitbox.ACT_RELOAD << Hitbox.ACT_SHIFT | Hitbox.FLAG_AIR) == AILoadouts.NET_GUNS.find("ak"), "and it's still the gun they hold")
	net_raid.sync_remotes({})
	Network.main.remote_parts.erase(77)
	net_raid.sync_enemies(c1.enemies)
	var puppet: Scav = net_raid.enemy_puppets.values()[0]
	_check(net_raid.enemy_puppets.size() == 3 and puppet.puppet and puppet.is_in_group("enemies"), "the raid shows the 3 scavs as puppets")
	var same_gun := true
	for e: Scav in scavs1:
		var copy: Scav = net_raid.enemy_puppets.get(e.get_instance_id())
		same_gun = same_gun and copy != null and copy.carried_gun == e.carried_gun and copy.shot_sound == e.shot_sound and copy.shot_damage == e.shot_damage
	_check(same_gun, "each puppet carries, sounds and shoots like its server scav's real gun")
	# The parts on an AI's gun (the ones it drops) show on the gun it holds, the same on every screen (rolled from its id).
	var same_parts := true
	var dressed := 0
	for e: Scav in scavs1:
		var copy: Scav = net_raid.enemy_puppets.get(e.get_instance_id())
		same_parts = same_parts and (copy._gun_stack != null and e._gun_stack != null
			and copy._gun_stack.attachments == e._gun_stack.attachments)
		if copy._gun_stack != null and not copy._gun_stack.attachments.is_empty() and copy.model.has_node("Gun/Attachments"):
			dressed += 1
	var with_parts := scavs1.filter(func(e: Scav) -> bool: return e._gun_stack != null and not e._gun_stack.attachments.is_empty()).size()
	_check(same_parts and dressed == with_parts, "puppets' guns have the server AI's parts, shown on the gun (%d of %d)" % [dressed, with_parts])
	var boss_gun := (load("res://scenes/boss_raijin.tscn") as PackedScene).instantiate() as Scav
	main.add_child(boss_gun)
	_check(boss_gun._gun_stack != null and boss_gun.model.has_node("Gun/Attachments") == (not boss_gun._gun_stack.attachments.is_empty()),
		"an AI's own gun shows its parts too")
	boss_gun.free()
	HeldGun.dress_headless = false
	var puppet_state := puppet.state
	puppet.hear_noise(puppet.global_position, 50.0)
	puppet.notice_near_miss(puppet.global_position)
	_check(puppet.state == puppet_state, "puppets don't think for themselves (no reacting to noise)")

	# Scavs hurt and bash players through their proxy: passed on to the player's game; the proxy stays alive.
	var proxy: Node = w1.proxies[c1_id]
	proxy.health.take_damage(15, Vector3(0, 0, -20))
	proxy.take_bash(20, Vector3(0, 0, -29), 6.0, 0.6)
	await _until(func() -> bool: return got["hits"].size() == 1 and got["bashes"] == 1)
	_check(got["hits"] == [15] and got["bashes"] == 1 and proxy.health.current == proxy.health.max_health,
		"a scav's shot and bash reach the player's game (the server's copy of them never dies)")
	# (0.16.9, owner: a friend took no damage from scav bursts online) A server scav's real shots hit the proxy.
	var shooter: Node = scavs1[1]
	# (0.39.43: held still and placed on a side with a clear line, as the players'-shots check below does. It stood
	# 8 m to one side whatever was there, and its AI kept thinking between shots: on CI it sometimes hit 1-4 of 5.)
	shooter.process_mode = Node.PROCESS_MODE_DISABLED
	var shoot_side := Vector3(0, 0, 8)
	for try_side: Vector3 in [Vector3(0, 0, 8), Vector3(0, 0, -8), Vector3(8, 0, 0), Vector3(-8, 0, 0)]:
		var probe := PhysicsRayQueryParameters3D.create(proxy.global_position + try_side + Vector3(0, 1.3, 0),
			proxy.global_position + Vector3(0, 1.0, 0), 1)
		if w1.find_world_3d().direct_space_state.intersect_ray(probe).is_empty():
			shoot_side = try_side
			break
	shooter.global_position = proxy.global_position + shoot_side
	shooter.accuracy_near = 1.0
	shooter.accuracy_far = 1.0
	shooter.point_blank_accuracy = 1.0
	shooter.moving_target_penalty = 0.0
	shooter.opening_shot_accuracy = PackedFloat32Array()   # (sure shots: settling in is checked on its own)
	shooter._target = proxy
	await _frames(2)
	var hits_before: int = got["hits"].size()
	shooter._target = proxy   # (again: in those frames its AI may have picked the other player's proxy)
	shooter._flinch_left = 0.0
	shooter._snap_shot = false   # (a fresh sighting's rushed first shot is checked on its own)
	for i in 5:
		shooter._fire_at_target(8.0)
	await _until(func() -> bool: return got["hits"].size() >= hits_before + 5)
	_check(got["hits"].size() - hits_before == 5, "online, a server scav's shots hit the player (%d of 5)" % (got["hits"].size() - hits_before))
	shooter.process_mode = Node.PROCESS_MODE_INHERIT

	# Players' shots hit server scavs (and make noise they hear).
	var target: Node3D = scavs1[0]
	# (Held still where it is, shot from whichever side has a clear line: a fighting scav can end up by a wall.)
	target.process_mode = Node.PROCESS_MODE_DISABLED
	w1.enemy_history.clear()   # (where it walked a moment ago doesn't count: it stands here now)
	var side := Vector3(0, 0, 6)
	for try_side: Vector3 in [Vector3(0, 0, 6), Vector3(0, 0, -6), Vector3(6, 0, 0), Vector3(-6, 0, 0)]:
		var probe := PhysicsRayQueryParameters3D.create(target.global_position + try_side + Vector3(0, 1.5, 0), target.global_position + Vector3(0, 0.8, 0), 1)
		if w1.find_world_3d().direct_space_state.intersect_ray(probe).is_empty():
			side = try_side
			break
	for i in 3:
		c1.send_state([target.global_position + side, 0.0, 0.0, 0.0, 0])
		await _frames(2)
	# (States go unreliably: wait until the server has us standing there, or it rejects the shot's origin.)
	var stand_at: Vector3 = target.global_position + side
	await _until(func() -> bool:
		c1.send_state([stand_at, 0.0, 0.0, 0.0, 0])
		return server._player_states.has(c1_id) and (server._player_states[c1_id][0] as Vector3).distance_to(stand_at) < 0.1)
	var before: int = target.health.current
	OS.delay_msec(60)
	var eye := target.global_position + side + Vector3(0, 1.5, 0)
	c1.send_shot(eye, PackedVector3Array([(target.global_position + Vector3(0, 0.8, 0) - eye).normalized()]), "ak")
	await _until(func() -> bool: return got["confirmed"] >= 1)
	_check(got["confirmed"] == 1 and target.health.current < before, "a player's shot hits a server scav (%d -> %d)" % [before, target.health.current])
	# (0.15.28) Shots at AI are checked where the shooter saw them, like players: a moving AI isn't missed.
	var t_now: float = server._now()
	var start := target.global_position
	w1.enemy_history.clear()
	w1.record_enemies(t_now - 0.3)
	target.global_position = start + Vector3(3, 0, 0)
	w1.record_enemies(t_now)
	var eye2 := start + side + Vector3(0, 1.5, 0)
	var aim := (start + Vector3(0, 0.8, 0) - eye2).normalized()
	var seen_then := w1.trace_shot(c1_id, eye2, aim, 50.0, t_now - 0.3, t_now)
	var seen_now := w1.trace_shot(c1_id, eye2, aim, 50.0, t_now, t_now)
	_check(seen_then.get("enemy") == target and not seen_now.has("enemy") and target.global_position.is_equal_approx(start + Vector3(3, 0, 0)),
		"a shot at a moving AI counts where the shooter saw it (then %s, now %s)" % [str(seen_then.keys()), str(seen_now.keys())])
	target.global_position = start
	target.process_mode = Node.PROCESS_MODE_INHERIT
	w1.enemy_history.clear()
	var allowed := 0
	for i in 4:
		allowed += 1 if server._spend_shot(777, 900.0) else 0
	_check(allowed == 4 and not server._spend_shot(777, 900.0), "shots that arrive bunched up all count; an impossible rate doesn't")
	var listener: Node = scavs1[1]
	listener.set("state", Scav.State.IDLE)
	w1.shot_noise(listener.global_position, listener.global_position, 25.0, listener.global_position + Vector3(5, 0, 0))
	_check(listener.state != Scav.State.IDLE, "server scavs hear online gunshots")

	# A scav dying on the server: everyone sees it pop (its puppet goes).
	var dead_id := target.get_instance_id()
	target.health.take_damage(9999)
	await _until(func() -> bool: return got["events"].any(func(e: Array) -> bool: return e[0] == dead_id and e[1] == "died"))
	for e in got["events"]:
		net_raid.on_enemy_event(e[0], e[1], e[2])
	_check(not net_raid.enemy_puppets.has(dead_id), "a scav killed on the server disappears from players' screens")

	net_raid.sync_enemies([])
	await _frames(1)
	_check(net_raid.enemy_puppets.is_empty(), "puppets go when the server's scavs do")
	for c in [c1, c2]:
		c.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	await _frames(2)
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1, c2]:
		n.get_parent().queue_free()
	await _frames(2)
	_check(RaidScope.nodes(main, &"enemies").is_empty(), "nothing from online raids is left in the solo raid")


func _section_anticheat() -> void:
	# The security update (0.25.0): the server's own checks on what players send (NetGuard).
	var g := NetGuard.new()
	# Rate limits: a burst up to the saved-up allowance gets through, then requests are dropped until it refills.
	var passed := 0
	for i in 100:
		if g.allow(5, "grenade", 10.0):
			passed += 1
	_check(passed == int(NetGuard.RATES["grenade"][1]) and not g.allow(5, "grenade", 10.1) and g.allow(5, "grenade", 10.6),
		"requests over their rate limit are dropped until the allowance refills (%d got through)" % passed)
	_check(g.allow(6, "grenade", 10.1), "each player has their own allowance")
	# Movement: sprinting (and a lag spike's worth more) is fine; faster, a teleport, or flying up isn't.
	_check(g.check_move(1, Vector3(0, 0, 0), 0.0) == "", "a player's first position is taken (where they spawned)")
	var t := 0.0
	var pos := Vector3.ZERO
	var ok := true
	for i in 200:   # 10 s of sprinting, 20 updates a second
		t += 0.05
		pos.x += 5.6 * 0.05
		ok = ok and g.check_move(1, pos, t) == ""
	_check(ok, "sprinting flat out for 10 s passes the movement check")
	t += 1.0
	pos.x += 5.6 * 1.0
	_check(g.check_move(1, pos, t) == "", "a 1 s lag spike's worth of sprinting in one update passes")
	t += 0.05
	pos.y -= 20.0
	_check(g.check_move(1, pos, t) == "", "falling is never too fast")
	ok = true
	var caught := ""
	for i in 100:   # twice sprint speed
		t += 0.05
		var problem := g.check_move(1, pos + Vector3(0, 0, 11.2 * 0.05 * (i + 1)), t)
		if problem != "" and caught == "":
			caught = problem
	_check(caught == "speed" and (g.position_of(1) as Vector3).z < 11.2 * 5.0 - 10.0,
		"moving at twice sprint speed is caught, and the server keeps them back (%s)" % caught)
	t += 0.05
	_check(g.check_move(1, pos + Vector3(0, 0, 200), t) == "fixing", "moves sent before their game took the put-back are ignored")
	g.reset_moves(1)
	g.check_move(1, Vector3.ZERO, t)
	_check(g.check_move(1, Vector3(60, 0, 0), t + 0.05) == "teleport", "a teleport is caught")
	g.reset_moves(1)
	g.check_move(1, Vector3.ZERO, t)
	caught = ""
	for i in 40:   # flying straight up at 10 m/s
		if caught == "":
			caught = g.check_move(1, Vector3(0, 0.5 * (i + 1), 0), t + 0.05 * (i + 1))
	_check(caught == "speed", "flying up is caught")
	# Walls: walking through solid map is caught; vaulting a low crate isn't.
	var blocked_called := []
	g.reset_moves(2)
	g.check_move(2, Vector3.ZERO, 0.0)
	_check(g.check_move(2, Vector3(5, 0, 0), 1.0, func(_a: Vector3, _b: Vector3) -> bool:
		blocked_called.append(true)
		return true) == "wall" and blocked_called.size() == 1, "a move through a wall is caught")
	# What a player carries (0.25.1): counted with the gun's attachments and loaded rounds.
	var counts := NetGuard.count_stacks([["ak", 1, 0, 0, false, 30, 0, {"scope": "red_dot"}], ["rifle_ammo", 60, 0, 0, false, 0], ["nope", 1, 0, 0, false, 0]], {})
	_check(counts == {"ak": 1, "red_dot": 1, "rifle_ammo": 90}, "a kit is counted with the gun's attachments and loaded rounds (%s)" % counts)
	var carried := {"bandage": 2}
	_check(NetGuard.move_items(carried, {"phone": 1}, {}) == "" and carried == {"bandage": 2, "phone": 1}, "taking from a container adds to what you carry")
	_check(NetGuard.move_items(carried, {}, {"bandage": 1, "gold_watch": 1}) == "gold_watch" and carried["bandage"] == 2,
		"putting in something you don't carry is refused (and nothing changes)")
	var kept := NetGuard.take_entries(carried, [["bandage", 1, 0, 0, false, 0], ["ak", 1, 0, 0, false, 0]])
	_check(kept[0].size() == 1 and kept[1] == 1 and carried["bandage"] == 1, "a drop keeps only what you carry")
	# Strikes fade; one that keeps cheating gets kicked.
	var kick := false
	for i in 3:
		kick = g.strike(3, "teleport", "test", 0.0) or kick
	_check(not kick and g.strike_points(3, 100.0) < g.strike_points(3, 0.0), "strikes fade over time")
	for i in 3:
		kick = g.strike(3, "teleport", "test", 0.0) or kick
	_check(kick, "a player who keeps getting caught earns a kick (%.0f points)" % g.strike_points(3, 0.0))

	# Lag-type strikes (movement, flood) are a "connection problem"; only strikes lag can't cause make a clear cheat.
	for kind: String in ["flood", "speed", "teleport", "wall"]:
		g.strike(40, kind, "test", 0.0)
	_check(not g.is_clear_cheat(40), "movement and flood strikes are never a clear cheat")
	g.strike(40, "item", "test", 0.0)
	_check(g.is_clear_cheat(40), "an item strike is a clear cheat")
	g.rebind(40, 41)
	_check(g.is_clear_cheat(41) and not g.is_clear_cheat(40), "a reconnect keeps the cheat mark")
	_check(NetGuard.APPEAL_TEXT.contains("contact@bloxov.com") and NetGuard.LAG_KICK_TEXT.begins_with("Connection problem"), "kick and ban messages carry the connection text and the appeal address")
	# Save migrations (0.40.16): older saves step up one version at a time, newer or failing ones are refused.
	var steps := {1: func(d: Dictionary) -> Dictionary:
			d["a"] = 1
			return d,
		2: func(d: Dictionary) -> Dictionary:
			d["b"] = d["a"] + 1
			return d}
	var migrated := OnlineProfile.run_migrations({"version": 1, "money": 5}, 3, steps)
	_check(migrated.get("version") == 3 and migrated.get("b") == 2 and migrated.get("money") == 5, "an old save is migrated step by step")
	_check(OnlineProfile.run_migrations({"version": 4}, 3, steps).is_empty(), "a save from a newer version isn't migrated")
	_check(OnlineProfile.run_migrations({"version": 1}, 3, {1: steps[1]}).is_empty(), "a missing migration step refuses the save")
	_check(OnlineProfile.run_migrations({"version": 1}, 2, {1: func(_d: Dictionary) -> Dictionary: return {}}).is_empty(), "a failing migration refuses the save")
	_check(not Profile.migrate({"version": Profile.VERSION, "money": 7}).is_empty() and Profile.migrate({"money": 7}).is_empty(), "the current version loads, a save with no version doesn't")
	# The server address comes from one place; a remote file may only name a plain wss:// host.
	_check(ServerAddress.parse('{"address": "wss://game.bloxov.com"}') == "wss://game.bloxov.com" and ServerAddress.parse('{"address": "wss://a.b.herokuapp.com:443"}') != "",
		"server.json with a wss address is taken")
	_check(ServerAddress.parse('{"address": "ws://evil.com"}') == "" and ServerAddress.parse('{"address": "wss://evil.com/x y"}') == "" and ServerAddress.parse("{}") == "",
		"server.json with anything else is ignored")
	_check(ServerAddress.valid(ServerAddress.BUILT_IN) and Network.DEFAULT_ADDRESS == ServerAddress.BUILT_IN, "the built-in server address is valid")

	# Over a real connection: a teleport is undone (the server keeps them where they were and puts them back), and a
	# player who keeps teleporting is kicked.
	var server := _net_peer("GuardServer")
	var c1 := _net_peer("GuardClient")
	server.start_server(19085)
	var got := {"back": [], "lost": false, "why": ""}
	c1.put_back.connect(func(at: Vector3) -> void: got["back"].append(at))
	c1.connection_lost.connect(func() -> void: got["lost"] = true)
	c1.connect_failed.connect(func(reason: String) -> void: got["why"] = reason)
	c1.go_online("localhost:19085", "Cheater")
	await _until(func() -> bool: return c1.is_client() and c1.party_code != "")
	c1.start_now()
	await _until(func() -> bool: return c1.in_raid)
	var id: int = c1.multiplayer.get_unique_id()
	await _until(func() -> bool:
		c1.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, 0])
		return server._player_states.has(id))
	var world: RaidWorld = server._worlds.values()[0]
	_check(world.blocked(Vector3(39, 0.1, 0), Vector3(42, 0.1, 0)) and not world.blocked(Vector3(-2, 0.1, -24), Vector3(2, 0.1, -24))
		and not world.blocked(Vector3(0, 0.1, -10), Vector3(3, 0.1, -10)),
		"the server sees walls between two positions, but not a low crate (vault) or open ground")
	OS.delay_msec(100)
	c1.send_state([Vector3(0, 0.1, 30), 0.0, 0.0, 0.0, 0])
	await _until(func() -> bool: return not got["back"].is_empty())
	_check(not got["back"].is_empty() and (got["back"][0] as Vector3).is_equal_approx(Vector3(0, 0.1, -10))
		and (server._player_states[id][0] as Vector3).is_equal_approx(Vector3(0, 0.1, -10)),
		"a teleport isn't taken: the server keeps them where they were and their game puts them back")
	# What they carry (0.25.1): only their own gun, only rounds they have, only their own things into a crate or
	# onto the ground, grenades and keys only if they have one.
	server.kick_cheaters = false
	var c1_got := {"opened": {}}
	c1.container_opened.connect(func(box: String, data: Array) -> void: c1_got["opened"][box] = data)
	c1.send_kit([["pistol", 1, 0, 0, false, 1], ["pistol_ammo", 1, 0, 0, false, 0], ["bandage", 1, 0, 0, false, 0]])
	await _until(func() -> bool: return server._carried.has(id))
	_check(server._carried.get(id, {}).get("pistol_ammo") == 2 and server._carried[id].get("pistol") == 1,
		"the server counts the kit a player brings (the round loaded in the gun counts as a round)")
	var muzzle := Vector3(0, 1.5, -10)
	var strikes_before := server.guard.strike_points(id, server._now())
	c1.send_shot(muzzle, PackedVector3Array([Vector3.FORWARD]), "ak")
	for i in 3:
		OS.delay_msec(200)
		c1.send_shot(muzzle, PackedVector3Array([Vector3.FORWARD]), "pistol")
	await _until(func() -> bool: return server.guard.strike_points(id, server._now()) > strikes_before + 5.0)
	_check(server._carried[id]["pistol_ammo"] == 0 and server.guard.strike_points(id, server._now()) > strikes_before + 5.0,
		"a gun they don't carry, and a third shot from two rounds, are refused")
	var crate := world.container("Crate0")
	# (its loot is random: something big over the spot the made-up watch goes in, or a real watch, and there was nothing to undo)
	var known := crate.net_data()
	known[2] = [["bandage", 1, 0, 0, false, 0]]
	crate.load_net_data(known)
	var crate_before := crate.net_data()
	var refused := []
	c1.container_busy.connect(func(box: String) -> void: refused.append(box))
	c1.open_container("Crate0")
	await _until(func() -> bool: return not refused.is_empty())
	_check(refused == ["Crate0"] and not c1_got["opened"].has("Crate0"), "a crate on the other side of the map doesn't open")
	server.guard.reset_moves(id)
	await _until(func() -> bool:
		c1.send_state([crate.global_position + Vector3(0, 0, 1.5), 0.0, 0.0, 0.0, 0])
		return server._near(id, crate))
	c1.open_container("Crate0")
	await _until(func() -> bool: return c1_got["opened"].has("Crate0"), 10.0)   # (real time: slow Windows CI)
	var stuffed: Array = c1_got["opened"]["Crate0"].duplicate(true)
	stuffed[2] = stuffed[2].filter(func(e: Array) -> bool: return e[2] != 3 or e[3] != 2)
	stuffed[2].append(["gold_watch", 1, 3, 2, false, 0])
	c1_got["opened"].erase("Crate0")
	c1.update_container("Crate0", stuffed)
	await _until(func() -> bool: return c1_got["opened"].has("Crate0"), 10.0)   # (real time: slow Windows CI)
	_check(crate.net_data() == crate_before and c1_got["opened"]["Crate0"] == crate_before,
		"putting a made-up item in a crate is undone (and the player's screen gets the real contents back)")
	var taken: Array = crate_before.duplicate(true)
	var took: Array = taken[2].pop_front()
	c1.update_container("Crate0", taken)
	await _frames(4)
	_check(int(server._carried[id].get(took[0], 0)) >= int(took[1]), "what a player takes from a crate counts as theirs (%s)" % took[0])
	c1.close_container()
	server.guard.reset_moves(id)
	await _until(func() -> bool:
		c1.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, 0])
		return (server._player_states[id][0] as Vector3).is_equal_approx(Vector3(0, 0.1, -10)))
	var bags_before := world.raid.get_children().filter(func(n: Node) -> bool: return n is LootContainer).size()
	var bandages_before := int(server._carried[id].get("bandage", 0))   # (the crate may have had one too)
	c1.drop_items([["sniper", 1, 0, 0, false, 5], ["bandage", 1, 0, 0, false, 0]])
	await _until(func() -> bool: return not world.raid.get_children().filter(func(n: Node) -> bool: return n is GroundItem).is_empty())
	await _frames(2)
	var all_dropped := world.raid.get_children().filter(func(n: Node) -> bool: return n is GroundItem)
	var dropped: GroundItem = all_dropped[0] if all_dropped.size() == 1 else null
	_check(dropped != null and dropped.stack.id == "bandage" and dropped.stack.count == 1
		and not server._carried[id].has("sniper") and server._carried[id]["bandage"] == bandages_before - 1,
		"a drop only holds what they carry: the made-up rifle is left out (%s, %s)" % [dropped.synced if dropped != null else null, server._carried[id]])
	strikes_before = server.guard.strike_points(id, server._now())
	c1.send_grenade(Vector3(0, 1.5, -10), Vector3(0, 2, -5))
	await _until(func() -> bool: return server.guard.strike_points(id, server._now()) > strikes_before + 2.5)
	_check(server.guard.strike_points(id, server._now()) > strikes_before + 2.5, "a grenade they don't have is refused")
	# Broken numbers in what they send (a changed game) go no further: not a position, a shot or a throw.
	_check(not Network.is_valid_state([Vector3(NAN, 0, 0), 0.0, 0.0, 0.0, 0]) and not Network.is_valid_state([Vector3.ZERO, INF, 0.0, 0.0, 0]),
		"a position or a turn that isn't a number isn't a state")
	var leaning: Array = server._checked_state(id, [server._player_states[id][0], 0.0, 9.0, 50.0, 0], 0, world)
	_check(leaning[3] == 1.0 and leaning[2] < 1.6, "a lean and a look only go as far as a body does (%s)" % [leaning])
	server._carried[id]["grenade"] = 1
	server._carried[id]["pistol_ammo"] = 1
	OS.delay_msec(300)
	c1.send_grenade(Vector3(0, 1.5, -10), Vector3(NAN, 0, 0))
	c1.send_shot(muzzle, PackedVector3Array([Vector3(NAN, 0, 0)]), "pistol")
	await _frames(6)
	_check(server._carried[id]["grenade"] == 1 and server._carried[id]["pistol_ammo"] == 1, "nor a throw or a shot")
	# Health (0.25.2): the server counts other players' hits (through the best armor carried) and finished heals; a
	# game that stays up at 0 is dead on the server.
	_check(Network.MAX_HEALTH == player.health.max_health and Network.REVIVE_HEALTH == player.revive_health,
		"the server's health numbers match the player's")
	var died := []
	c1.forced_dead.connect(func() -> void: died.append(true))
	server._carried[id]["bandage"] = 1   # (one to heal with: the kit's was dropped above)
	server._hurt(id, 90, false)
	c1.report_heal("bandage")
	await _until(func() -> bool: return server._health[id][0] > 10.0)
	_check(is_equal_approx(server._health[id][0], 35.0) and int(server._carried[id].get("bandage", 0)) == 0,
		"a finished heal goes on the server's count and comes off what they carry (%.0f)" % server._health[id][0])
	server._carried[id]["medkit"] = 0   # (the one taken from the crate above: not carried any more, whatever the timing)
	c1.report_heal("medkit")
	await _frames(4)
	_check(is_equal_approx(server._health[id][0], 35.0), "a medkit they don't carry doesn't heal (%.0f)" % server._health[id][0])
	# (straight to the check, with the grace period wound on by hand: real time varies with the machine)
	server._health[id] = [-5.0, -1.0]
	var up := [Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, 0]
	server._check_health(id, up, 0)
	_check(not up[4] & Hitbox.FLAG_DEAD and server._health[id][1] >= 0.0, "at 0 health their game gets a moment to say it went down")
	var downed := [Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, Hitbox.FLAG_DOWNED]
	server._check_health(id, downed, 0)
	_check(not downed[4] & Hitbox.FLAG_DEAD and server._health[id][1] < 0.0, "going down counts as down")
	server._health[id] = [-5.0, server._now() - Network.GOD_GRACE - 0.1]
	server._check_health(id, up, 0)
	await _until(func() -> bool: return not died.is_empty())
	_check(up[4] & Hitbox.FLAG_DEAD and not died.is_empty(),
		"a player who stays up with no health left is dead on the server, and their game is told")
	server._player_states[id][4] = 0   # (back up, for the checks below)
	server._health[id] = [100.0, -1.0]
	# Extracting (0.25.2): only after standing in an extract for its time.
	c1.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, Hitbox.FLAG_EXTRACTED])
	await _frames(4)
	_check(not server._player_states[id][4] & Hitbox.FLAG_EXTRACTED, "saying you extracted away from an extract doesn't count")
	var zone := world.raid.get_node("Extracts").get_child(0) as Node3D
	var on_pad := zone.global_position
	_check(world.extract_at(on_pad).size() == 2 and world.extract_at(Vector3(0, 0.1, -10)).is_empty(), "the server knows where the extracts are")
	server.guard.reset_moves(id)
	await _until(func() -> bool:
		c1.send_state([on_pad, 0.0, 0.0, 0.0, 0])
		return server._in_extract.has(id))
	c1.send_state([on_pad, 0.0, 0.0, 0.0, Hitbox.FLAG_EXTRACTED])
	await _frames(4)
	_check(not server._player_states[id][4] & Hitbox.FLAG_EXTRACTED, "extracting before its timer runs out doesn't count")
	server._in_extract[id][1] -= 10.0
	await _until(func() -> bool:
		c1.send_state([on_pad, 0.0, 0.0, 0.0, Hitbox.FLAG_EXTRACTED])
		return server._player_states[id][4] & Hitbox.FLAG_EXTRACTED != 0)
	_check(server._player_states[id][4] & Hitbox.FLAG_EXTRACTED != 0, "standing in an extract for its time, you extract")
	await _frames(6)
	server._player_states[id][4] = 0
	server._in_extract.erase(id)
	server.guard.reset_moves(id)
	await _until(func() -> bool:
		c1.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, 0])
		return (server._player_states[id][0] as Vector3).is_equal_approx(Vector3(0, 0.1, -10)))
	# Dead stays dead (a cheat can't get back up), and a dead body doesn't move.
	await _until(func() -> bool:
		c1.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, Hitbox.FLAG_DEAD])
		return server._player_states[id][4] & Hitbox.FLAG_DEAD != 0)
	c1.send_state([Vector3(1, 0.1, -10), 0.0, 0.0, 0.0, 0])
	await _frames(6)
	_check(server._player_states[id][4] & Hitbox.FLAG_DEAD and (server._player_states[id][0] as Vector3).is_equal_approx(Vector3(0, 0.1, -10)),
		"a dead player stays dead, and their body stays put")
	var bags_then := world.bags().size()
	server._carried[id]["bandage"] = 1
	server._player_states[id][4] = Hitbox.FLAG_EXTRACTED
	c1.drop_items([["bandage", 1, 0, 0, false, 0]])
	c1.drop_items([["bandage", 1, 0, 0, false, 0]], true)
	await _frames(6)
	_check(world.bags().size() == bags_then and server._carried[id]["bandage"] == 1, "once out, nothing they took out can be dropped back into the raid")
	server.kick_cheaters = true
	server.guard.forget(id)   # (the item strikes above were on purpose; this kick is for movement alone)
	for i in 5:
		server._caught(id, "teleport", "test")
	await _until(func() -> bool: return got["lost"] and not c1.is_online())
	_check(got["lost"] and got["why"].contains("Connection problem") and not got["why"].contains("cheating") and not c1.is_online(),
		"a player kicked for movement strikes (lag can cause them) gets the neutral connection message (%s)" % got["why"])
	await _until(func() -> bool: return not server.matchmaker.players.has(id))
	_check(not server.matchmaker.players.has(id), "the server lets go of a kicked player")
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1]:
		n.get_parent().queue_free()
	await _frames(2)


func _section_bloxov() -> void:
	# Bloxov, the super AI PMC (0.40.60, owner 2026-12-22): about 1 raid in 5 with bots, in one bot's place; tougher than
	# any other AI PMC, his own tag, his own puppet, and a name no player can take. No message says he's there.
	var hits := 0
	BotNames.bloxov_one_in = BotNames.BLOXOV_ONE_IN
	for i in 5000:
		hits += int(BotNames.bloxov_in_raid(i * 7919))
	_check(BotNames.BLOXOV_ONE_IN == 5 and absi(hits - 1000) < 150, "Bloxov is in about 1 raid in 5 (%d of 5000)" % hits)
	_check(BotNames.is_bot_name(" bloxov ") and not BotNames.LIST.has("Bloxov"), "nobody can sign up as Bloxov, and no ordinary bot is called that")
	BotNames.bloxov_one_in = 1
	var world := RaidWorld.new()
	root.add_child(world)
	await physics_frame
	var made: Array[Node] = world.spawn_bots(3, 4242, [0], ["Koda_77"])
	BotNames.bloxov_one_in = 0
	for bot in made:
		bot.process_mode = Node.PROCESS_MODE_DISABLED
	var his := made.filter(func(b: Node) -> bool: return b is BloxovAI)
	_check(made.size() == 3 and his.size() == 1 and his[0].bot_name == "Bloxov" and world.bot_name_of(his[0]) == "Bloxov",
		"he takes one bot's place (3 bots, one is him)")
	var him := his[0] as BloxovAI
	var plain := (load(PMC_AI_SCENE) as PackedScene).instantiate() as Scav
	var same: Array = ["shot_damage", "burst_size", "burst_interval", "burst_cooldown_min", "burst_cooldown_max", "accuracy_near", "accuracy_far", "accuracy_long",
		"reaction_time", "aim_time", "move_speed", "heals", "heal_amount", "gear_holds", "sight_range", "hearing_mult"]
	_check(same.all(func(stat: String) -> bool: return him.get(stat) == plain.get(stat)) and him.health.max_health == plain.get_node("Health").max_health
		and him.carried_gun == "ak" and him.counts_as_pmc() and him.loner, "Bloxov has an ordinary AI PMC's numbers, a Hound, and is always alone (owner: smarter, not stronger)")
	plain.free()
	_check(BloxovAI._gun_by_noise(float(ItemDB.ITEMS["sniper"]["noise"])) == "sniper" and BloxovAI._gun_by_noise(float(ItemDB.ITEMS["ak"]["noise"])) == "",
		"he knows a sniper rifle by its shot")
	# Grenades: two, a real one of his own that hurts who it lands by, and the feed names him.
	him.global_position = Vector3(300, 200, 300)
	var victim := made.filter(func(b: Node) -> bool: return b != him)[0] as Scav
	victim.global_position = him.global_position + Vector3(14, 0, 0)
	world.update_proxy(7, [victim.global_position + Vector3(0, 0, 1), 0.0, 0.0, 0.0, 0])
	await physics_frame
	him._camp_at = victim.global_position
	var thrown := [0]
	world.ai_grenade.connect(func(_from: Vector3, _vel: Vector3) -> void: thrown[0] += 1)
	him._throw_grenade()
	var nade := world.raid.get_children().filter(func(n: Node) -> bool: return n is Grenade)[0] as Grenade
	var flight := 14.0 / 15.0
	for i in int(flight * 60.0):
		nade._physics_process(1.0 / 60.0)
	_check(thrown[0] == 1 and him._nades_left == 1 and Array(him.extra_drops) == ["grenade"] and nade.global_position.distance_to(victim.global_position) < 2.0,
		"he throws a grenade that lands by his target, one left on him (%.1f m off)" % nade.global_position.distance_to(victim.global_position))
	nade.explode()
	_check(victim.health.current < victim.health.max_health and world.bot_killer(7, 10.0) == "Bloxov", "his blast hurts, and the feed would name him")
	him.health.current = 10
	him._heals_left = 0
	him._age = 99999.0
	_check(not him.wants_to_leave() and him.curious and him._others_at().is_empty(), "he never extracts, goes toward gunfire and steers round nobody")
	_check(NetRaid.ENEMY_SCENES[him.net_kind].resource_path == "res://scenes/bloxov_ai.tscn" and Characters.KIND_OF["bloxov_ai"] == "pmc", "he has his own puppet and counts as a PMC kill")
	var at := him.global_position
	him.health.take_damage(9999, at)
	await physics_frame
	var bag: LootContainer = null
	for node in world.raid.get_children():
		if node is LootContainer and (node as LootContainer).display_name == "Bloxov's Body":
			bag = node
	_check(bag != null, "he leaves \"Bloxov's Body\"")
	if bag != null:
		var tag: ItemStack = bag.gear["tag"].stacks[0] if not bag.gear["tag"].is_empty() else null
		_check(tag != null and tag.id == "bloxov_tag", "his own dog tag is in the tag slot")
		var ids: Array = bag.grid.stacks.map(func(st: ItemStack) -> String: return st.id)
		var parts := {}
		for slot: String in bag.gear:
			for st: ItemStack in bag.gear[slot].stacks:
				ids.append(st.id)
				if st.id == "ak":
					parts = st.attachments
		_check(not ids.has("player_tag") and ids.has("armor_heavy") and ids.has("helmet_good") and ids.has("backpack_large") and ids.has("ak"),
			"and his gear, with no second tag (%s)" % [ids])
		_check(parts.values().has("drum_mag") and parts.values().has("tactical_grip") and parts.values().has("heavy_suppressor"), "his Hound has its purple parts (%s)" % [parts])
	world.queue_free()
	await physics_frame


func _section_online_bots() -> void:
	# AI PMCs on the server (0.36.2, piece 3 of the owner's AI PMC plan): with the fill rule on, a lone player's raid
	# gets its bots, each alone at the free spawn point farthest from the real squads, with a made-up player name. A
	# bot's death and kills go in the kill feed like a player's, its body has its dog tag, and its kill counts as a PMC's.
	var names := BotNames.LIST
	var lower := {}
	for bot_name in names:
		lower[bot_name.to_lower()] = true
	_check(names.size() >= 150 and lower.size() == names.size()
		and Array(names).all(func(n: String) -> bool: return NameFilter.clean(n, "") == n and n.length() <= NameFilter.MAX_LENGTH),
		"%d different bot names, each one passes the name filter as it is" % names.size())
	var picked := BotNames.pick(3, 42, ["koda_77"])
	_check(picked.size() == 3 and picked == BotNames.pick(3, 42, ["koda_77"]) and not picked.has("Koda_77")
		and BotNames.pick(3, 42, [picked[0]]).find(picked[0]) == -1 and BotNames.is_bot_name("KODA_77") and not BotNames.is_bot_name("Koda"),
		"bot names come from the raid's seed, never one a real player there uses; sign-up spots them in any case")
	# The spawner's limit only counts its own AI: a bot never takes a scav's place.
	var spawner := EnemySpawner.new()
	spawner.enemy_scene = load(SCAV_SCENE)
	spawner.raider_scene = load(RAIDER_SCENE)
	spawner.initial_count = 0
	spawner.max_alive = 1
	spawner.scav_interval_min = 0.0
	spawner.scav_interval_max = 0.0
	spawner.set_physics_process(false)
	for i in 4:
		var marker := Marker3D.new()
		marker.position = player.global_position + Vector3(70, 0, 0).rotated(Vector3.UP, i * TAU / 4.0)
		spawner.add_child(marker)
	# (a wall in front of the point farthest from the bot, so neither he nor the player can see it wherever this runs)
	var screen := StaticBody3D.new()
	var screen_shape := CollisionShape3D.new()
	screen_shape.shape = BoxShape3D.new()
	(screen_shape.shape as BoxShape3D).size = Vector3(20, 12, 1)
	screen.add_child(screen_shape)
	screen.position = player.global_position + Vector3(0, 0, -65)
	spawner.add_child(screen)
	main.add_child(spawner)
	var lone_bot := _spawn(PMC_AI_SCENE, player.global_position + Vector3(0, 0, 60)) as Scav
	await physics_frame
	spawner.tick(1.0)
	_check(spawner.scavs_spawned == 1, "the spawner leaves AI PMCs out of its count (a bot never takes a scav's place)")
	for node in RaidScope.nodes(spawner, &"enemies"):
		node.queue_free()
	spawner.queue_free()
	await physics_frame

	var server := _net_peer("BotServer")
	var c1 := _net_peer("BotClient")
	server.start_server(19087)
	server.guard.check_moves = false
	server.matchmaker.bots_on = true
	server.matchmaker.bot_wait = 0.2
	var got := {"feed": [], "target": ""}
	c1.kill_feed.connect(func(killer: String, victim: String, mine: bool, ours: bool) -> void:
		got["feed"].append(["%s>%s" % [killer, victim], mine, ours]))
	c1.kill_confirmed.connect(func(target: String) -> void: got["target"] = target)
	c1.go_online("localhost:19087", "Koda_77")
	await _until(func() -> bool: return c1.is_client() and c1.party_code != "")
	c1.set_queued(true)
	await _until(func() -> bool: return c1.in_raid and not server._worlds.is_empty(), 5.0)
	_send_test_kit(c1)
	var id: int = c1.multiplayer.get_unique_id()
	var raid_id: int = server.matchmaker.players[id]["raid"]
	var raid: Dictionary = server.matchmaker.raids[raid_id]
	var world: RaidWorld = server._worlds[raid_id]
	var bots := RaidScope.nodes(world.raid, &"enemies").filter(func(e: Node) -> bool: return e.get("bot_name") != "")
	_check(raid["bots"] == Matchmaker.bots_for(1, raid["seed"], server.matchmaker.bots_fill) and bots.size() == raid["bots"] and world.bots.size() == bots.size()
		and bots.all(func(b: Node) -> bool: return b.net_kind == 6 and b.loner),
		"a lone player's raid gets its %d AI PMCs on the server" % bots.size())
	var bot_names: Array = bots.map(func(b: Node) -> String: return b.bot_name)
	var unique := {}
	for n: String in bot_names:
		unique[n] = true
	_check(bot_names.all(func(n: String) -> bool: return BotNames.is_bot_name(n)) and not bot_names.has("Koda_77") and unique.size() == bot_names.size(),
		"each bot has its own name, never the real player's (%s)" % ", ".join(bot_names))
	_check(bots.all(func(b: Node) -> bool: return is_equal_approx(b.raid_length, float(raid["time"])) and b.leave_at >= PmcAI.STAY_MIN and b.leave_at <= raid["time"] * 0.85),
		"each server bot knows the raid's length (%.0f s) and has rolled when it leaves (%s s)" % [raid["time"], str(bots.map(func(b: Node) -> int: return roundi(b.leave_at)))])
	# Where they start: free player spawn points, the farthest ones from the real squad.
	var points := world.raid.get_node("PlayerSpawns").get_children()
	var slot: int = raid["spawns"][id][0]
	var me := Raid.spawn_position(points, slot, 0, raid["seed"])
	# (0.36.5: only the calmest points, fewest AI spawn spots within RaidWorld.BOT_CALM_RANGE, are used)
	var busy := {}
	for s in points.size():
		var p := Raid.spawn_position(points, s, 0, raid["seed"])
		busy[s] = world.raid.get_node("EnemySpawner").get_children().filter(func(m: Node) -> bool:
			return m is Marker3D and (m as Marker3D).global_position.distance_to(p) < RaidWorld.BOT_CALM_RANGE).size()
	# (the same picks the server makes, one bot at a time)
	var left: Array[int] = []
	for s in points.size():
		if s != posmod(slot, points.size()):
			left.append(s)
	var spots: Array[float] = []
	for n in bots.size():
		var calmest := 1 << 30
		for s in left:
			calmest = mini(calmest, busy[s])
		var pick := -1
		var far := -1.0
		for s in left:
			var p := Raid.spawn_position(points, s, 0, raid["seed"])
			var d := Vector2(p.x - me.x, p.z - me.z).length()
			if busy[s] <= calmest + RaidWorld.BOT_CALM_SLACK and d > far:
				far = d
				pick = s
		left.erase(pick)
		spots.append(far)
	spots.sort()
	spots.reverse()
	var bot_dist: Array[float] = []
	for b: Node3D in bots:
		bot_dist.append(Vector2(b.global_position.x - me.x, b.global_position.z - me.z).length())
	bot_dist.sort()
	bot_dist.reverse()
	# (0.38.13: a full lobby can need more points than the test map has; the extra bots share one, as squads do, so
	# each free point's distance must match one bot's)
	var farthest := true
	var unmatched := bot_dist.duplicate()
	for spot_d in spots:
		if spot_d < 0.0:
			continue
		var hit := -1
		for j in unmatched.size():
			if absf(unmatched[j] - spot_d) < 1.0:
				hit = j
				break
		farthest = farthest and hit >= 0
		if hit >= 0:
			unmatched.remove_at(hit)
	_check(farthest and bots.all(func(b: Node) -> bool: return b.state == Scav.State.IDLE),
		"the bots start at the calmest free spawn points farthest from the player, not told where they are (%s m)" % str(bot_dist) + " vs " + str(spots))
	await _until(func() -> bool: return c1.enemies.filter(func(e: Array) -> bool: return e[1] == 6).size() == bots.size())
	_check(c1.enemies.filter(func(e: Array) -> bool: return e[1] == 6).size() == bots.size(), "the player's game gets them as AI PMC puppets")

	# A bot hurts the player: its kill if they die; a scav's hit after it takes that back.
	var bot := bots[0] as Scav
	bot.process_mode = Node.PROCESS_MODE_DISABLED
	await _until(func() -> bool:
		c1.send_state([Vector3(0, 0.1, -30), 0.0, 0.0, 0.0, 0])
		return world.proxies.has(id))
	var proxy: Node = world.proxies[id]
	proxy.health.take_damage(15, bot.global_position)
	_check(world.bot_killer(id, 10.0) == bot.bot_name, "the server knows which bot hurt the player")
	proxy.health.take_damage(15, Vector3(999, 0, 999))
	_check(world.bot_killer(id, 10.0) == "", "another AI's hit after it: not the bot's kill")
	proxy.take_bash(10, bot.global_position, 0.0, 0.0)
	_check(world.bot_killer(id, 10.0) == bot.bot_name, "a bot's rifle butt counts too")

	# The player kills a bot: the kill feed names it, it counts as a PMC kill, its body has its dog tag.
	var bot_name: String = bot.bot_name
	var at := bot.global_position
	server._damage(id, {"enemy": bot, "headshot": false, "end": at}, 9999, at + Vector3(0, 0, 5), "ak")
	await _until(func() -> bool: return got["target"] != "" and not got["feed"].is_empty())
	_check(got["target"] == "player" and got["feed"].has(["Koda_77>%s" % bot_name, true, false]),
		"killing a bot: a PMC kill, and the raid's kill feed names it (%s, %s)" % [got["target"], str(got["feed"])])
	await _frames(2)
	var body: LootContainer = null
	for node in world.raid.get_children():
		if node is LootContainer and (node as LootContainer).display_name == "%s's Body" % bot_name:
			body = node
	var tag: ItemStack = body.gear[LootContainer.TAG_SLOT].stacks[0] if body != null and body.gear.has(LootContainer.TAG_SLOT) and not body.gear[LootContainer.TAG_SLOT].is_empty() else null
	_check(tag != null and tag.id == "player_tag" and tag.title() == "%s's Dog Tag" % bot_name,
		"a bot leaves \"%s's Body\" with its dog tag in the tag slot" % bot_name)

	# Another bot kills the player: the feed names it as their killer.
	got["feed"].clear()
	var killer := bots[1] as Scav
	proxy.health.take_damage(15, killer.global_position)
	await _until(func() -> bool:
		c1.send_state([Vector3(0, 0.1, -30), 0.0, 0.0, 0.0, Hitbox.FLAG_DEAD])
		return not got["feed"].is_empty())
	_check(got["feed"].has(["%s>Koda_77" % killer.bot_name, false, true]), "killed by a bot: the feed names the bot (%s)" % str(got["feed"]))

	# Loot and leaving (0.36.7): a bot's search opens the lid for everyone and takes an item for real, unless a player
	# has the container open; a bot that leaves through an extract goes quietly (no "died", no body, no feed line).
	var lids: Array = []
	var events: Array = []
	c1.lid_moved.connect(func(box_id: String, open: bool) -> void: lids.append([box_id, open]))
	c1.enemy_event.connect(func(enemy: int, kind: String, _pos: Vector3) -> void: events.append([enemy, kind]))
	var loot_bot := bots[1] as PmcAI
	var lootbox: LootContainer = null
	for node in RaidScope.nodes(world.raid, &"loot_containers"):
		var candidate := node as LootContainer
		if lootbox == null and candidate != null and not candidate.grid.is_empty() and not candidate.has_meta("locked") \
				and candidate.grid.stacks.any(func(st: ItemStack) -> bool: return PmcAI._takeable(st.id)):
			lootbox = candidate
	if lootbox != null:
		lootbox.set_meta("look", "safe")   # (the test map's crates have no lids: this one is a safe for the check)
	var box_id := String(lootbox.name) if lootbox != null else ""
	var stacks_before := lootbox.grid.stacks.size() if lootbox != null else 0
	world.locks[box_id] = id   # (the player has it open)
	loot_bot._on_search_done(lootbox)
	await _frames(3)
	_check(lootbox != null and lootbox.grid.stacks.size() == stacks_before and loot_bot.carried_loot.is_empty() and lids.has([box_id, true]),
		"a player has the container open: the bot opens the lid (everyone sees it) but takes nothing")
	world.locks.erase(box_id)
	loot_bot._on_search_done(lootbox)
	_check(lootbox.grid.stacks.size() == stacks_before - 1 and loot_bot.carried_loot.size() == 1
		and not lootbox.grid.stacks.any(func(st: ItemStack) -> bool: return st == loot_bot.carried_loot[0]),
		"otherwise it takes one item for real: gone from the server's container (%s)" % loot_bot.carried_loot.map(func(st: ItemStack) -> String: return st.id))
	await _frames(3)
	lids.clear()
	world.locks[box_id] = id   # (a player opens it and shuts it again: the lid the bot left open isn't shut)
	world.close_containers(id)
	await _frames(3)
	_check(lids.is_empty(), "the lid a bot opened stays open")
	var gone_id: int = loot_bot.get_instance_id()
	var bodies_now := RaidScope.nodes(world.raid, &"loot_containers").size()
	got["feed"].clear()
	loot_bot._leave_raid()
	await _until(func() -> bool: return events.any(func(e: Array) -> bool: return e[0] == gone_id))
	await _frames(3)
	_check(events.has([gone_id, "left"]) and not events.has([gone_id, "died"]) and not world.bots.has(gone_id)
		and c1.enemies.filter(func(e: Array) -> bool: return e[0] == gone_id).is_empty()
		and RaidScope.nodes(world.raid, &"loot_containers").size() == bodies_now and got["feed"].is_empty(),
		"a bot that leaves is told to the raid as \"left\" (no pop), forgotten by the server, and leaves no body or kill feed line")

	# AI against AI (0.36.10): the feed says what it would for a player killed that way. A bot kills a bot: named as a
	# player killing a player; a scav kills a bot: "Scav" (0.40.51, as for a player); a bot kills a scav: nothing (as a
	# player's scav kill is only on their own screen); a player who hurt the bot in the last 10 s gets the kill.
	var fighters: Array[Node] = world.spawn_bots(3, 4242, [], ["Koda_77"])
	for f: Node in fighters:
		f.process_mode = Node.PROCESS_MODE_DISABLED
	var scav := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	scav.process_mode = Node.PROCESS_MODE_DISABLED
	world.raid.add_child(scav)
	scav.global_position = Vector3(0, 0.1, 40)
	proxy.health.take_damage(15, scav.global_position)
	_check(world.bot_killer(id, 10.0) == "Scav", "a scav that kills a player is named by its kind (%s)" % world.bot_killer(id, 10.0))
	var unnamed := NetRaid.ENEMY_SCENES.values().filter(func(s: PackedScene) -> bool:
		return not KillNames.LIST.has(s.resource_path.get_file().get_basename()))
	_check(unnamed.is_empty(), "every AI has a kill feed name")
	var feed_hud := KillFeedHUD.new()
	feed_hud.add_kill("", "Brisket")
	_check(feed_hud.lines() == PackedStringArray(["Brisket died"]), "no killer (a fall): the feed just says they died")
	feed_hud.free()
	var a := fighters[0] as Scav
	var b := fighters[1] as Scav
	var c := fighters[2] as Scav
	var names_abc: Array = [a.bot_name, b.bot_name, c.bot_name]
	got["feed"].clear()
	got["target"] = ""
	b.health.current = 1
	b.take_hit_from(a, 30, false)
	await _until(func() -> bool: return not got["feed"].is_empty())
	_check(got["feed"] == [["%s>%s" % [names_abc[0], names_abc[1]], false, false]], "a bot kills a bot: the feed names both, as players (%s)" % str(got["feed"]))
	got["feed"].clear()
	a.health.current = 1
	a.take_hit_from(scav, 30, false)
	await _until(func() -> bool: return not got["feed"].is_empty())
	_check(got["feed"] == [["Scav>%s" % names_abc[0], false, false]], "a scav kills a bot: the feed says Scav (%s)" % str(got["feed"]))
	got["feed"].clear()
	server._damage(id, {"enemy": c, "headshot": false, "end": c.global_position}, 10, c.global_position + Vector3(0, 0, 5), "ak")
	await _frames(3)
	got["target"] = ""
	c.health.current = 1
	c.take_hit_from(scav, 30, false)
	await _until(func() -> bool: return not got["feed"].is_empty() and got["target"] != "")
	_check(got["feed"].has(["Koda_77>%s" % names_abc[2], true, false]) and got["target"] == "player",
		"a scav finishes off a bot the player hurt: the player's kill, as for a player (%s)" % str(got["feed"]))
	got["feed"].clear()
	var bot4: Node = world.spawn_bots(1, 4343, [], ["Koda_77"])[0]
	bot4.process_mode = Node.PROCESS_MODE_DISABLED
	scav.health.current = 1
	scav.take_hit_from(bot4, 30, false)
	await _frames(10)
	_check(got["feed"].is_empty(), "a bot kills a scav: no feed line, as for a player's scav kill")
	bot4.queue_free()

	# The raid closes when its last player leaves: its bots go with it.
	var ids: Array = world.bots.keys()
	c1.leave_raid()
	await _until(func() -> bool: return server._worlds.is_empty())
	await _frames(2)
	_check(server._worlds.is_empty() and ids.all(func(i: int) -> bool: return not is_instance_id_valid(i)), "the raid's bots go when it closes")
	c1.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1]:
		n.get_parent().queue_free()
	await _frames(2)


func _section_online_loot() -> void:
	# Shared loot (0.7.9): containers live on the server; one player at a time has one open; bodies (scavs and
	# players) and dropped items are bags everyone sees.
	var server := _net_peer("LootServer")
	var c1 := _net_peer("LootClient1")
	var c2 := _net_peer("LootClient2")
	server.start_server(19084)
	server.guard.check_moves = false   # (this section puts players wherever it needs them; "anticheat" checks moves)
	server.matchmaker.queue_countdown = 0.2
	var got := {}
	for c in [c1, c2]:
		got[c] = {"opened": {}, "busy": [], "bags": {}, "gone": [], "lids": [], "ground": {}, "refused": []}
		c.lid_moved.connect(func(id: String, open: bool) -> void: got[c]["lids"].append([id, open]))
		c.container_opened.connect(func(id: String, data: Array) -> void: got[c]["opened"][id] = data)
		c.container_busy.connect(func(id: String) -> void: got[c]["busy"].append(id))
		c.bag_spawned.connect(func(id: String, _p: Vector3, _y: float, title: String, _s: float) -> void: got[c]["bags"][id] = title)
		c.bag_removed.connect(func(id: String) -> void: got[c]["gone"].append(id))
		c.ground_item_seen.connect(func(id: String, _p: Vector3, _y: float, data: Array) -> void: got[c]["ground"][id] = data)
		c.ground_refused.connect(func(id: String, before: Array, after: Array) -> void: got[c]["refused"].append([id, before, after]))
	c1.go_online("localhost:19084", "Looter")
	c2.go_online("localhost:19084", "Rival")
	await _until(func() -> bool: return c1.is_client() and c2.is_client() and c1.party_code != "" and c2.party_code != "")
	c1.set_queued(true)
	c2.set_queued(true)
	await _until(func() -> bool: return c1.in_raid and c2.in_raid)
	for c in [c1, c2]:
		_send_test_kit(c)
	for i in 4:
		c1.send_state([Vector3(0, 0.1, -10), 0.0, 0.0, 0.0, 0])
		c2.send_state([Vector3(2, 0.1, -10), 0.0, 0.0, 0.0, 0])
		await _frames(2)
	var world: RaidWorld = server._worlds.values()[0]
	var crate := world.container("Crate0")
	_check(crate != null and not crate.grid.is_empty(), "the server rolls the raid's container contents")

	# One looter at a time; changes are kept for the next person.
	c1.open_container("Crate0")
	await _until(func() -> bool: return got[c1]["opened"].has("Crate0"))
	c2.open_container("Crate0")
	await _until(func() -> bool: return got[c2]["busy"].has("Crate0"))
	_check(got[c1]["opened"]["Crate0"] == crate.grid.to_data() and got[c2]["busy"] == ["Crate0"],
		"the first player gets the crate's contents; the second is told someone's looting it")
	var taken: Array = got[c1]["opened"]["Crate0"].duplicate(true)
	taken[2].pop_front()
	c1.update_container("Crate0", taken)
	c1.close_container()
	await _frames(4)
	c2.open_container("Crate0")
	await _until(func() -> bool: return got[c2]["opened"].has("Crate0"))
	_check(got[c2]["opened"]["Crate0"] == taken, "what the first player took is gone for the second")
	c1.update_container("Crate0", [4, 3, []])
	await _frames(4)
	_check(crate.grid.to_data() == taken, "only the player who has a container open can change it")
	c2.close_container()

	# Dropped items (0.40.91): each lies there as itself for both players, and either can take it.
	c1.drop_items([["bandage", 2, 0, 0, false, 0]])
	await _until(func() -> bool: return got[c1]["ground"].size() >= 1 and got[c2]["ground"].size() >= 1)
	var drop_id: String = got[c2]["ground"].keys()[0]
	var drop_data: Array = got[c2]["ground"][drop_id]
	_check(got[c1]["ground"].get(drop_id) == drop_data and drop_data[0] == "bandage" and drop_data[1] == 2, "a dropped item is seen by both players as what it is")
	c1.drop_items([["phone", 1, 0, 0, false, 0]])
	await _until(func() -> bool: return got[c2]["ground"].size() >= 2)
	var phone_id: String = got[c2]["ground"].keys()[1]
	var first_item := world.item_on_ground(drop_id)
	var second_item := world.item_on_ground(phone_id)
	_check(first_item != null and second_item != null and first_item.global_position.distance_to(second_item.global_position) > 0.3,
		"a second drop lies beside it, not on it")
	_check(world.container(drop_id) == null and world.open_container(0, drop_id) == null, "a dropped item can't be opened like a crate")
	var one_left: Array = drop_data.duplicate(true)
	one_left[1] = 1
	var c2_id: int = c2.multiplayer.get_unique_id()
	var c2_had := int(server._carried.get(c2_id, {}).get("bandage", 0))
	c2.change_ground(drop_id, drop_data, one_left)
	await _until(func() -> bool: return got[c1]["ground"][drop_id][1] == 1)
	_check(got[c1]["ground"][drop_id][1] == 1 and int(server._carried[c2_id].get("bandage", 0)) == c2_had + 1, "taking one of two leaves one, for everyone")
	# Both reach for it: the second one's too late, and is told.
	c1.change_ground(drop_id, drop_data, [])
	await _until(func() -> bool: return not got[c1]["refused"].is_empty())
	_check(got[c1]["refused"] == [[drop_id, drop_data, []]] and world.item_on_ground(drop_id) != null, "taking what isn't there any more is refused (%s)" % [got[c1]["refused"]])
	var stuffed: Array = one_left.duplicate(true)
	stuffed[1] = 5
	server._carried[c2_id]["bandage"] = 1
	c2.change_ground(drop_id, one_left, stuffed)
	await _until(func() -> bool: return not got[c2]["refused"].is_empty())
	_check(world.item_on_ground(drop_id).stack.count == 1, "nobody can add things they don't carry to it")
	await _frames(2)
	c2.change_ground(drop_id, one_left, [])
	c2.change_ground(phone_id, got[c2]["ground"][phone_id], [])
	await _until(func() -> bool: return got[c1]["gone"].size() >= 2)
	await _frames(2)
	_check(got[c1]["gone"] == [drop_id, phone_id] and world.item_on_ground(drop_id) == null and int(server._carried[c2_id].get("bandage", 0)) == 2,
		"a taken item disappears for everyone (%s)" % str(got[c1]["gone"]))
	c2.drop_items([["ak", 1, 0, 0, false, 30], ["gold_watch", 1, 0, 0, false, 0], ["not_an_item", 1, 0, 0, false, 0]], true)
	await _until(func() -> bool: return got[c1]["bags"].values().has("Rival's Body"))
	_check(got[c1]["bags"].values().has("Rival's Body"), "a dead player's gear becomes a body others can loot")
	var body_id: String = got[c1]["bags"].find_key("Rival's Body")
	var rival_body := world.container(body_id)
	_check(rival_body.gear["primary"].count_of("ak") == 1 and rival_body.grid.count_of("gold_watch") == 1
		and rival_body.all_grids().reduce(func(n: int, g: GridInventory) -> int: return n + g.stacks.size(), 0) == 2,
		"a dead player's AK is in their body's Primary slot, the rest in its pockets, fake items left out")
	# Bodies online: the gear slots go with the contents, and taking the gun is seen by the next player.
	c1.open_container(body_id)
	await _until(func() -> bool: return got[c1]["opened"].has(body_id))
	var body_data: Array = got[c1]["opened"][body_id]
	_check(body_data.size() == 4 and body_data[3][0][2].size() == 1 and body_data[3][0][2][0][0] == "ak" and body_data[3][0][2][0][5] == 30,
		"opening a body online sends its gear slots too (the AK keeps its 30 rounds)")
	body_data[3][0] = [1, 1, []]
	c1.update_container(body_id, body_data)
	await _frames(4)
	_check(rival_body.gear["primary"].is_empty() and rival_body.grid.count_of("gold_watch") == 1, "taking a body's gun online empties its Primary slot")
	var bad_data := body_data.duplicate(true)
	bad_data[3][2] = [1, 1, [["bandage", 1, 0, 0, false, 0]]]
	c1.update_container(body_id, bad_data)
	await _frames(4)
	_check(rival_body.gear["armor"].is_empty(), "a body's armor slot only takes armor")
	c1.close_container()
	await _frames(2)
	# (0.38.9) A dead player's backpack keeps what was in it on their body.
	var packed_before: int = got[c1]["bags"].size()
	c2.drop_items([["backpack_medium", 1, 0, 0, false, 0]], true, [["phone", 1, 1, 1, false, 0], ["not_an_item", 1, 0, 0, false, 0]])
	await _until(func() -> bool: return got[c1]["bags"].size() > packed_before)
	var packed := world.container(got[c1]["bags"].keys()[-1])
	_check(packed != null and packed.worn_pack() != null and packed.pack.width == 5 and packed.pack.stacks.size() == 1
		and packed.pack.stacks[0].id == "phone" and packed.pack.stacks[0].x == 1 and packed.grid.is_empty(),
		"online, a dead player's backpack keeps its contents on their body (fake items left out)")
	# PMC dog tag (0.15.28, owner): only on a player killed by another player, named, in its own slot.
	_check(not rival_body.gear.has(LootContainer.TAG_SLOT), "a player who wasn't killed by a player leaves no dog tag")
	var c1_peer: int = c1.multiplayer.get_unique_id()
	var c2_peer: int = c2.multiplayer.get_unique_id()
	server._last_attacker[c2_peer] = [c1_peer, server._now()]
	var bodies_before: int = got[c1]["bags"].size()
	c2.drop_items([["bandage", 1, 0, 0, false, 0]], true)
	await _until(func() -> bool: return got[c1]["bags"].size() > bodies_before)
	var tagged := world.container(got[c1]["bags"].keys()[-1])
	var tag_stack: ItemStack = tagged.gear[LootContainer.TAG_SLOT].stacks[0] if tagged != null and tagged.gear.has(LootContainer.TAG_SLOT) and not tagged.gear[LootContainer.TAG_SLOT].is_empty() else null
	_check(tag_stack != null and tag_stack.id == "player_tag" and tag_stack.title() == "Rival's Dog Tag",
		"killed by another player: \"Rival's Dog Tag\" in the body's own Dog Tag slot")
	server._last_attacker[c2_peer] = [c1_peer, server._now()]
	bodies_before = got[c1]["bags"].size()
	c2.drop_items([["bandage", 1, 0, 0, false, 0]], true)
	await _until(func() -> bool: return got[c1]["bags"].size() > bodies_before)
	_check(not world.container(got[c1]["bags"].keys()[-1]).gear.has(LootContainer.TAG_SLOT), "one dog tag a player a raid")
	# Someone still loading (their first state hasn't come) hears what the raid has been through so far.
	var missed := {"bags": [], "doors": []}
	c2.bag_spawned.connect(func(id: String, _p: Vector3, _y: float, _t: String, _s: float) -> void: missed["bags"].append(id))
	c2.door_state.connect(func(id: String, state: int) -> void: missed["doors"].append([id, state]))
	# (the test map has no doors: one made for this)
	var doors := Node3D.new()
	doors.name = "Doors"
	world.raid.add_child(doors)
	var a_door := Door.new()
	a_door.name = "TestDoor"
	doors.add_child(a_door)
	a_door.set_state(-1)
	server._player_states.erase(c2_peer)
	c2.send_state([Vector3(2, 0.1, -10), 0.0, 0.0, 0.0, 0])
	await _until(func() -> bool: return missed["bags"].size() >= world.bags().size())
	_check(not world.bags().is_empty() and missed["bags"] == world.bags().map(func(b: LootContainer) -> String: return String(b.name))
		and missed["doors"] == [["TestDoor", -1]],
		"a player who loads in late gets the bags and open doors already there (%s)" % [missed])
	var copy := LootContainer.new()
	copy.grid = GridInventory.new("Pockets", 4, 3)
	copy.load_net_data(tagged.net_data())
	_check(copy.gear.has(LootContainer.TAG_SLOT) and copy.gear[LootContainer.TAG_SLOT].stacks[0].title() == "Rival's Dog Tag"
		and not copy.gear[LootContainer.TAG_SLOT].fits("bandage", 0, 0, false), "the tag slot and name go over the network; the slot only takes a dog tag")
	copy.free()
	var saved := ItemStack.new("player_tag")
	saved.label = "Rival"
	_check(Profile._read_stack(Profile._write_stack(saved)).title() == "Rival's Dog Tag", "a dog tag keeps its name in your stash")

	# A Raider's body on the server: announced to everyone. A scav in a backpack leaves only the backpack (0.17.12).
	# Scavs wait to spawn while a player is still loading (0.39.34), so give one time to appear (test only). The
	# Sometimes none spawned at the start (every spot was near or in sight of the test's players), and none ever would:
	# waiting 15 s of real time for one then used up the whole test's game-time watchdog on CI. So the test brings one
	# in itself, at one of the spawner's spots, the way the spawner does (0.39.41).
	var spawner := world.raid.find_child("EnemySpawner", true, false)
	var has_scav := func() -> bool:
		for e: Node in RaidScope.nodes(world.raid, &"enemies"):
			if not e.is_in_group(&"pmc_bots") and e.has_node("Model/Hips/Spine/Backpack"):
				return true
		return false
	await _until(has_scav, 2.0)
	if not has_scav.call() and spawner != null:
		var spots := spawner.get_children().filter(func(m: Node) -> bool: return m is Marker3D and not m.get_meta("perch", false))
		var brought := spawner.enemy_scene.instantiate() as Node3D
		spawner.get_parent().add_child(brought)
		brought.global_position = spawner.on_floor((spots.pick_random() as Marker3D).global_position)
		await _until(has_scav)
	var raider: Node = null
	var scav: Node = null
	for enemy: Node in RaidScope.nodes(world.raid, &"enemies"):
		if enemy.is_in_group(&"pmc_bots"):
			continue   # Frontlines raids have AI PMCs since 0.36.26; their bodies are checked in online_bots
		if enemy.has_node("Model/Hips/Spine/Backpack"):
			scav = enemy
		elif raider == null:
			raider = enemy
	if raider != null:
		var body_name: String = raider.body_name
		raider.health.take_damage(9999)
		await _until(func() -> bool: return got[c1]["bags"].values().has(body_name))
		_check(got[c1]["bags"].values().has(body_name), "an AI without a backpack killed on the server leaves a body for everyone")
	_check(scav != null, "the test raid has a scav in a backpack")
	if scav != null:
		var scav_body: String = scav.body_name
		# (only this scav's kind of body: another enemy can die at the same moment)
		var bags_before: int = got[c2]["bags"].values().count(scav_body)
		scav.health.take_damage(9999)
		await _until(func() -> bool: return got[c2]["bags"].values().count(scav_body) > bags_before)
		await _frames(10)
		var pack_id: Variant = got[c2]["bags"].find_key(scav_body)
		_check(pack_id != null and scav_body in LootContainer.BACKPACK_BODIES and got[c2]["bags"].values().count(scav_body) == bags_before + 1,
			"a scav killed on the server leaves one body, shown as its backpack (%d new bags)" % (got[c2]["bags"].values().count(scav_body) - bags_before))
		if pack_id != null:
			got[c2]["lids"].clear()   # (the kit bags opened above have lids of their own)
			c1.open_container(pack_id)
			await _until(func() -> bool: return got[c2]["lids"].has([pack_id, true]))
			c1.close_container()
			await _until(func() -> bool: return got[c2]["lids"].has([pack_id, false]))
			_check(got[c2]["lids"] == [[pack_id, true], [pack_id, false]], "the other player sees its flap open and shut (0.17.10)")

	# The raid on players' screens: bags appear and go with the server's.
	var net_raid := main.get_node("NetRaid") as NetRaid
	net_raid.on_bag_spawned("Bag99", player.global_position + Vector3(2, 0, 0), 0.0, "Test Body", 0.0)
	var shown := net_raid.find_container("Bag99")
	_check(shown != null and shown.display_name == "Test Body", "a bag from the server shows up in the raid")
	net_raid.on_bag_removed("Bag99")
	await _frames(1)
	_check(not is_instance_valid(shown), "and goes when the server's does")
	# Opening: the screen shows the server's contents; closing it lets the container go.
	var local_crate := net_raid.find_container("Crate0")
	net_raid._asks = [["Crate0", Time.get_ticks_msec()]]
	net_raid.on_container_opened("Crate0", [4, 3, [["gold_watch", 1, 0, 0, false, 0]]])
	_check(loot_ui.visible and loot_ui.container == local_crate and local_crate.grid.count_of("gold_watch") == 1,
		"the loot screen opens with the server's contents")
	local_crate.grid.add("bandage")
	_check(net_raid._dirty, "changes are noted to send to the server")
	net_raid._send_container_change()   # (what Network.items_leaving runs before a drop, 0.38.13)
	_check(not net_raid._dirty and net_raid._open == local_crate, "a loot move can be sent at once, the container stays open")
	net_raid._update_open_container()
	loot_ui.close()
	net_raid._update_open_container()
	_check(net_raid._open == null and not net_raid._dirty, "closing the screen lets the container go")
	# A late answer about a container we've already left for another isn't opened (letting it go again dropped the new one).
	var other_box := LootContainer.spawn_bag(main, player.global_position, "Test Bag", [])
	net_raid._asks = [["Crate0", Time.get_ticks_msec()], [String(other_box.name), Time.get_ticks_msec()]]
	net_raid.on_container_opened("Crate0", [4, 3, []])
	_check(net_raid._open == null and net_raid._asks.size() == 1 and net_raid._asks[0][0] == String(other_box.name) and not loot_ui.visible, "a late answer about another container is left alone")
	net_raid._asks.clear()
	other_box.queue_free()
	await _check_late_answer(net_raid, server, world, c1, got[c1]["opened"])

	# Take something out and drop it at once (0.38.13: a gold watch vanished while swapping backpacks): the game sends
	# the loot move before the drop, so the server knows it's carried and the drop isn't refused.
	var leaving := [0]
	c1.items_leaving.connect(func() -> void: leaving[0] += 1)
	crate.grid.load_data([4, 3, [["cpu", 1, 0, 0, false, 0]]])
	got[c1]["opened"].erase("Crate0")
	c1.open_container("Crate0")
	await _until(func() -> bool: return got[c1]["opened"].has("Crate0"))
	var bags_seen: Array = got[c1]["ground"].keys()
	c1.update_container("Crate0", [4, 3, []])
	c1.drop_items([["cpu", 1, 0, 0, false, 0]])
	await _until(func() -> bool: return got[c1]["ground"].size() > bags_seen.size())
	var cpu_bag: Variant = got[c1]["ground"].keys().filter(func(id: String) -> bool: return not bags_seen.has(id)).front()
	var cpu_box := world.item_on_ground(str(cpu_bag)) if cpu_bag != null else null
	_check(leaving[0] == 1 and cpu_box != null and cpu_box.stack.id == "cpu",
		"taken out of a crate and dropped at once: it lands on the ground (%d, %s)" % [leaving[0], cpu_bag])
	c1.close_container()
	await _frames(2)

	# Leaving lets go of anything open.
	c1.open_container(body_id)
	await _until(func() -> bool: return got[c1]["opened"].has(body_id))
	c1.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.size() == 1)
	await _frames(4)
	_check(not world.locks.has(body_id), "a player who leaves stops holding the container")
	c2.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1, c2]:
		n.get_parent().queue_free()
	await _frames(2)


func _section_leave_raid() -> void:
	# LEAVE RAID in the pause menu (0.14.24, owner): asks first, then counts as dying. On a fresh raid scene.
	var raid_scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(raid_scene)
	raid_scene.get_node("HUD").process_mode = Node.PROCESS_MODE_DISABLED
	paused = false
	await _frames(3)
	var hud = raid_scene.get_node("HUD")
	var leaver: Player = raid_scene.get_node("Player")
	var leave_raid: Raid = raid_scene.get_node("Raid")
	_check(hud.leave_button.get_index() == hud.play_button.get_index() + 1 and hud.leave_button.visible and not hud.leave_confirm.visible,
		"the pause menu has LEAVE RAID under PLAY")
	hud.leave_button.pressed.emit()
	_check(not hud.leave_button.visible and hud.leave_confirm.visible and leave_raid.result == "", "LEAVE RAID asks first")
	var confirm_buttons := {}
	for button: Button in hud.leave_confirm.find_children("*", "Button", true, false):
		confirm_buttons[button.text] = button
	confirm_buttons["STAY"].pressed.emit()
	_check(hud.leave_button.visible and not hud.leave_confirm.visible and leave_raid.result == "" and not leaver.is_dead, "STAY keeps you in the raid")
	var deaths: int = Profile.stats["deaths"]
	hud.ask_leave()
	confirm_buttons["LEAVE"].pressed.emit()
	_check(leave_raid.result == "left" and leaver.is_dead and Profile.stats["deaths"] == deaths + 1, "LEAVE counts as dying")
	_check(hud.end_screen.visible and hud.end_screen.summary()["stamp"] == "LEFT THE RAID", "the end screen says you left (%s)" % hud.end_screen.summary()["stamp"])
	raid_scene.queue_free()
	await _frames(2)


## An AI `who` left standing halfway down the hold's aft stairs on Riptide, with nowhere to go.
func _left_on_stairs(world: RaidWorld, who: String) -> Scav:
	var lost := (load("res://scenes/%s.tscn" % who) as PackedScene).instantiate() as Scav
	world.raid.add_child(lost)
	lost.global_position = Vector3(64.1, 0.1, 63.0)
	lost._wander_dir = Vector3.ZERO
	lost._wander_time = 60.0
	if lost is PmcAI:
		(lost as PmcAI)._set_plan(PmcAI.Plan.HOLD, 60.0)
	return lost


func _section_riptide() -> void:
	# Map 2 (2026-11-09): Riptide, the Leviathan and Site Zero under it, a gray box built by tools/gen_riptide.py. A
	# solo raid can pick it in the hideout (RaidMap.MAPS); online raids stay on Frontlines for now.
	const MAP := "res://scenes/maps/riptide.tscn"
	_check(RaidMap.MAPS.any(func(m: Array) -> bool: return m[1] == MAP) and RaidMap.MAPS[0][1] == RaidMap.FRONTLINES,
		"Riptide is in the map list, Frontlines first")
	var map := (load(MAP) as PackedScene).instantiate()
	_check(map.get_meta("map_name", "") == "Riptide" and map.get_node("Extracts").get_child_count() == 8
		and map.get_node("PlayerSpawns").get_child_count() == 8, "Riptide: 8 extracts and 8 player spawns")
	var short := []
	for spawn: Node3D in map.get_node("PlayerSpawns").get_children():
		var far := map.get_node("Extracts").get_children().filter(func(e: Node3D) -> bool:
			return Vector2(e.position.x - spawn.position.x, e.position.z - spawn.position.z).length() >= Raid.CLOSED_NEAR_SPAWN)
		if far.size() < 3:
			short.append(spawn.name)
	_check(short.is_empty(), "every Riptide spawn has 3+ extracts far enough away to be open for it (%s)" % [short])
	# (the map design pass) the same without the ones a switch opens: with only two left, a spawn got the same two every raid
	short.clear()
	for spawn: Node3D in map.get_node("PlayerSpawns").get_children():
		var picks := map.get_node("Extracts").get_children().filter(func(e: Node3D) -> bool:
			return String(e.get("needs_power")) == "" and Vector2(e.position.x - spawn.position.x, e.position.z - spawn.position.z).length() >= Raid.CLOSED_NEAR_SPAWN)
		if picks.size() < 3:
			short.append([spawn.name, picks.size()])
	_check(short.is_empty(), "every Riptide spawn's two open extracts come out of 3 or more (%s)" % [short])
	var unknown := map.get_node("Loot").get_children().filter(func(c: Node) -> bool:
		var place: String = c.get_meta("place", "")
		return not ItemDB.PLACE_LOOT.has(place) and place not in ["Shore", "Boathouse", "Barges", "PumpRoom", "Hold",
			"Deck", "BowStore", "Crew", "Officers", "LabDock", "Lighthouse"])
	_check(map.get_node("Loot").get_child_count() > 40 and unknown.is_empty(),
		"Riptide's loot spots are tagged by place (%s unknown)" % [unknown.map(func(c: Node) -> String: return c.name)])
	var ladders := map.find_child("Ladders", true, false)
	_check(ladders != null and ladders.get_child_count() >= 12, "Riptide has its ladders (boats, bow, tower, tube...)")
	map.free()
	RaidMap.scene_path = MAP
	var world := RaidWorld.new()
	root.add_child(world)
	RaidMap.scene_path = ""
	var spawner := world.raid.get_node("EnemySpawner")
	var zone_names: Array = spawner.zones.map(func(z: Dictionary) -> String: return z.name)
	var boss_starts := spawner.get_children().filter(func(m: Node) -> bool: return m.get_meta("boss_start", false))
	_check(zone_names.has("Lab") and zone_names.has("Landing") and boss_starts.size() >= 1
		and boss_starts.all(func(m: Node) -> bool: return m.get_meta("boss_zone", "") == "Lab")
		and spawner.bosses.map(func(b: Dictionary) -> String: return b.zone) == ["Lab", "Fore", "Aft"],
		"Riptide's AI zones, and its three bosses: Raijin in the lab's core, Ace fore and Orbit aft in the lower hull")
	# 0.35.34 (owner): three boss groups, each boss with two weak guards; Riptide's own Deckhands and Exion Troopers
	await process_frame
	await process_frame
	var crews: Array = spawner.bosses_spawned.map(func(b: Scav) -> String: return "%s:%d" % [b.body_name,
		RaidScope.nodes(spawner, &"enemies").filter(func(e: Node) -> bool: return e is Scav and (e as Scav).leader == b).size()])
	_check(crews == ["Raijin:2", "Ace:2", "Orbit:2"], "Riptide raids start with Raijin, Ace and Orbit, two guards each (%s)" % [crews])
	var ace_spawned: Scav = spawner.bosses_spawned[1] if spawner.bosses_spawned.size() > 1 else null
	_check(ace_spawned != null and is_equal_approx(ace_spawned.home_height, 4.0) and ace_spawned.global_position.z < -15.0
		and ace_spawned.global_position.y > -10.0 and ace_spawned.global_position.y < 0.0
		and not ace_spawned._in_home(Vector3(48, 4.0, -60)) and ace_spawned._in_home(Vector3(48, -8.0, -60)),
		"Ace starts and patrols in the lower hull's fore end, not the deck above")
	# 0.39.26 (owner's friend shot Raijin's crew from the stairs and they did nothing): the height band limits where
	# a boss patrols, not where he fights or hears: he follows you up the moon pool ramp (just above the lab's band)
	# and hears shots from there, as he does past the edge of his area.
	var raijin_spawned: Scav = spawner.bosses_spawned[0] if spawner.bosses_spawned.size() > 0 else null
	var ramp := Vector3(56.7, -10.6, -3.0)
	_check(raijin_spawned != null and not raijin_spawned._in_home(ramp) and raijin_spawned._near_home(ramp)
		and not raijin_spawned._near_home(Vector3(48, -18.25 + 7.0 + raijin_spawned.leash + 1.0, 30)),
		"Raijin doesn't give up a fight or ignore shots on the stairs just above the lab (only past his leash)")
	var kinds := {}
	for e in RaidScope.nodes(spawner, &"enemies"):
		kinds[String(e.scene_file_path).get_file().get_basename()] = true
	_check(kinds.has("deckhand") and not kinds.has("scav") and not kinds.has("raider"),
		"Riptide's scavs are Deckhands and its Raiders Exion Troopers (%s)" % [kinds.keys()])
	if _ai_scale_was < 1.0:   # TEMP playtest AI cut (0.35.21)
		var cut := EnemySpawner.new()
		cut.set("zones", spawner.zones)
		cut.set("bosses", spawner.bosses)
		cut.set("max_alive", spawner.max_alive)
		RaidMap._scale_ai(cut, _ai_scale_was)
		var cut_zones: Array = cut.get("zones")
		_check(int(cut.get("max_alive")) == roundi((spawner.max_alive - 9) * _ai_scale_was) + 9 and int(cut_zones[0].scavs) < int(spawner.zones[0].scavs)
			and spawner.zones[0].scavs == 5, "playtest: Riptide's AI cut to %d%% (max alive %d)" % [roundi(_ai_scale_was * 100), cut.get("max_alive")])
		cut.free()
	# 0.33.3: 15-minute raids (owner), and the sub bay shut until its power switch is thrown (which opens it)
	var fake := Node.new()
	var raid_node := Raid.new()
	raid_node.name = "Raid"
	fake.add_child(raid_node)
	RaidMap.load_map(fake, MAP)
	_check(is_equal_approx(raid_node.raid_time, Network.PLAYTEST_RAID_TIME if Network.PLAYTEST_RAID_TIME > 0.0 else 900.0), "Riptide raids last 15 minutes (the map's raid metadata)")
	fake.free()
	var sub: ExtractZone = world.raid.find_child("SubBay", true, false)
	var power: MapSwitch = world.raid.find_child("SubBayPower", true, false)
	_check(sub != null and power != null and sub.needs_power == power.switch_id, "the sub bay waits on its power switch")
	if sub != null and power != null:
		sub.set_open(false)
		power.use(Vector3.ZERO)
		_check(sub.is_open and power.used and power.prompt() == "Power on", "throwing the switch opens the sub bay")
	# 0.38.7 (owner): the lifeboat (30 s) and the bow pilot boat (20 s) open a while after their switches, alarm and all
	var boats := {"Lifeboat": ["LifeboatWinch", 30.0], "BowBoat": ["PilotBoatEngine", 20.0]}
	for zone_name: String in boats:
		var boat: ExtractZone = world.raid.find_child(zone_name, true, false)
		var winch: MapSwitch = world.raid.find_child(boats[zone_name][0], true, false)
		_check(boat != null and winch != null and boat.needs_power == winch.switch_id and not boat.is_open
			and is_equal_approx(winch.open_delay, boats[zone_name][1]), "%s waits %d s on its switch" % [zone_name, boats[zone_name][1]])
		if boat != null and winch != null:
			winch.open_delay = 0.25
			winch.use(Vector3.ZERO)
			await physics_frame
			_check(winch.used and not boat.is_open and winch.prompt().begins_with("Wait"), "%s: not ready at once" % zone_name)
			var was_paused := paused
			paused = true
			await create_timer(0.45).timeout
			_check(not boat.is_open, "%s: its wait stops while a solo raid is paused" % zone_name)
			paused = was_paused
			await create_timer(0.45).timeout
			_check(boat.is_open and winch.prompt() == "Ready", "%s: ready once its time is up" % zone_name)
	_check(world.raid.find_child("SternLadder", true, false) == null, "the stern ladder is no longer an extract (the lifeboat is)")
	# 0.38.7 (owner): Harbor Tower's impound room, behind a key door the Impound Key opens; its loot is out of the AI's reach
	var impound := world.raid.get_node_or_null("KeyDoors/ImpoundDoor") as KeyDoor
	_check(impound != null and impound.key == "impound_key" and ItemDB.item("impound_key")["door"] == "ImpoundDoor"
		and impound.look == "plain", "the impound room's steel door (no vault door on Riptide) takes the Impound Key")
	var impound_loot := RaidScope.nodes(world.raid, &"loot_containers").filter(func(c: Node) -> bool:
		return String(c.get_meta("place", "")) == "Impound")
	_check(impound_loot.size() == 2 and impound_loot.all(func(c: Node) -> bool: return c.has_meta("locked")),
		"the impound room holds a crate and a safe, left alone by the AI")
	var clinic_loot := RaidScope.nodes(world.raid, &"loot_containers").filter(func(c: Node) -> bool:
		return String(c.get_meta("place", "")) == "Clinic")
	_check(clinic_loot.size() == 2 and ItemDB.PLACE_LOOT["Clinic"].has("painkillers") and ItemDB.PLACE_LOOT["SickBay"].has("trauma_kit"),
		"the Port Clinic has its med cabinet and crate; painkillers and trauma kits turn up there and in the sick bay")
	_check(spawner.scav_keys.has("impound_key"), "Riptide's scavs sometimes carry the Impound Key")
	# The storm (0.33.5): the map names its look and asks for rain; rain is looks only, so never on a headless run
	var storm_map := (load(MAP) as PackedScene).instantiate()
	var storm := load(String(storm_map.get_meta("look", ""))) as Look
	_check(storm != null and storm.title == "Storm" and storm_map.get_meta("rain", false), "Riptide has its storm look and rain")
	storm_map.free()
	_check(world.raid.get_node_or_null("Rain") == null, "no rain on a headless raid (the server)")
	var rain := Rain.new()
	root.add_child(rain)
	await physics_frame
	_check(rain.get_child_count() == 2 and (rain.get_child(1) as AudioStreamPlayer).playing, "the rain falls and is heard")
	rain.free()
	_check((load(Look.current) as Look).title != "Storm", "Frontlines keeps its own look")
	# (0.40.55, owner: "a railing on the actual floor ... not connecting to the ramp") the boat doors' stairs: the rail
	# follows the stair all the way up, and nothing sticks out level with the landing above it
	await physics_frame
	var ship_space := (world.raid as Node3D).get_world_3d().direct_space_state
	var rail_gaps := []
	for door_z: float in [-84.0, 44.0]:
		var way := 1.0 if door_z < 0.0 else -1.0
		for along: float in [0.5, 3.0, 5.0, 8.0, 14.0]:
			var stair_y := 1.0 - 5.0 * along / 15.0
			var at_z := door_z + (2.5 + along) * way
			for up: float in [0.5, 1.4]:   # (at the rail, and over it: solid there and clear here)
				var over := PhysicsRayQueryParameters3D.create(Vector3(62.6, stair_y + up, at_z), Vector3(63.6, stair_y + up, at_z), 1)
				if ship_space.intersect_ray(over).is_empty() == (up < 1.0):
					rail_gaps.append([at_z, up])
	_check(rail_gaps.is_empty(), "the boat doors' stairs have one rail from foot to landing (%s)" % [rail_gaps])
	# (0.40.58) the AI can still climb the stairs with rails on: from the floor to the deck above, a path gets there
	var stair_nav: NavBaker = null
	for n in world.raid.find_children("*", "NavigationRegion3D", true, false):
		if n is NavBaker:
			stair_nav = n
	if stair_nav != null and not stair_nav.is_baked:
		await stair_nav.baked
	for i in 5: await physics_frame
	var cut_off := []
	for stair: Array in [["gangway", Vector3(17, 1.5, 0), Vector3(35, 4, 0)], ["customs hall", Vector3(-72, 2.5, -4), Vector3(-54, 7, 0)],
			["cannery", Vector3(-128, 2.5, -135), Vector3(-137, 7, -148)], ["boat door", Vector3(62, -4, -60), Vector3(62, 1, -84)],
			["pilot boat", Vector3(50, 2.5, -121), Vector3(64, 2.5, -120)], ["pier", Vector3(-27, 2.5, 3), Vector3(0, 1.5, 1.6)],   # (0.40.76)
			["freight line", Vector3(-160, 2.5, 90), Vector3(-172.5, 2.5, 104)],
			# (the map design pass) every room of the lighthouse off its winding stairs, up to the watch room
			["lighthouse, room 2", Vector3(-60, 2.5, -154), Vector3(-61.8, 9.5, -163.8)], ["lighthouse, balcony room", Vector3(-60, 2.5, -154), Vector3(-61.8, 16.5, -163.8)],
			["lighthouse, room 4", Vector3(-60, 2.5, -154), Vector3(-61.8, 23.5, -161)], ["lighthouse, watch room", Vector3(-60, 2.5, -154), Vector3(-58, 30.5, -161)]]:
		var way_up := NavigationServer3D.map_get_path(stair_nav.get_navigation_map(), stair[1], stair[2], true) if stair_nav != null else PackedVector3Array()
		if way_up.is_empty() or way_up[-1].distance_to(stair[2]) > 1.5:
			cut_off.append(stair[0])
	_check(cut_off.is_empty(), "the AI has a way up Riptide's railed stairs (cut off: %s)" % [cut_off])
	# The blast, the open stairs and the new ways off the ship's stairs (owner, 2026-12-22: "maybe even a blasted part of the
	# boat", "the stairway loops are bad game design"): every one can be walked
	cut_off.clear()
	for way: Array in [["the blast, main deck to hold", Vector3(42, 4, 70), Vector3(48, -4, 55)],
			["the blast, hold to engine room", Vector3(47.5, -4, 68), Vector3(47.5, -8, 57)],
			["the loader's open stairs", Vector3(10, 14, 43.5), Vector3(32, 4, 54.5)],
			["the headhouse's fire stairs", Vector3(-42, 14, 43.5), Vector3(-36.6, 2.5, 59)],
			["the service deck to the offices", Vector3(34, -12.25, -65), Vector3(62, -12.25, -35)],
			["the stores to the observation room", Vector3(45, -12.25, 90), Vector3(48, -12.25, 32)],
			["the engine deck, end to end", Vector3(48, -8, -80), Vector3(48, -8, 72)]]:
		var walk := NavigationServer3D.map_get_path(stair_nav.get_navigation_map(), way[1], way[2], true) if stair_nav != null else PackedVector3Array()
		if walk.is_empty() or walk[-1].distance_to(way[2]) > 1.5:
			cut_off.append(way[0])
	_check(cut_off.is_empty(), "the ship's blast and its new ways through can all be walked (cut off: %s)" % [cut_off])
	# (0.41.17, owner: stairs are "something that they go to just like move around the map ... make sure they don't chill near
	# the stairway") AI PMCs and the bosses' crews never pick a spot to stop on them, and step off when left standing there
	var flights: Dictionary = Stairs.of(world.raid.get_node("EnemySpawner"))
	_check(Stairs.covers(flights, Vector3(56, -10.1, 88)) and Stairs.covers(flights, Vector3(64.1, 0, 63)) and Stairs.covers(flights, Vector3(53, -8, 88))
		and not Stairs.covers(flights, Vector3(64.1, 4, 66)) and not Stairs.covers(flights, Vector3(48, -8, 70)),
		"Riptide's stairs are noted: the stairwells, their doors, the single flights, not the floor over one or a room")
	var starts_on := world.raid.get_node("EnemySpawner").get_children().filter(func(m: Node) -> bool:
		return m is Marker3D and Stairs.covers(flights, (m as Marker3D).global_position))
	_check(starts_on.is_empty(), "no AI on Riptide starts on the stairs (%s)" % [starts_on])
	for who: String in ["guard_riptide", "trooper", "pmc_ai", "deckhand"]:
		var lost := _left_on_stairs(world, who)
		_check(lost._stop_spot(Vector3(64.1, 0, 63)) == Vector3.ZERO, "%s: a spot on the stairs is no place to stop" % who)
		# (0.41.57, owner: "a lot of fights happen around the stairways") trading shots there, it walks off them firing
		lost.tactic = Scav.Tactic.STAND
		lost._fight_off_stairs()
		_check(lost._reposition_to != Vector3.INF and not Stairs.covers(flights, lost._reposition_to), "%s fighting on the stairs heads off them (%s)" % [who, lost._reposition_to])
		lost.tactic = Scav.Tactic.NONE
		lost._reposition_to = Vector3.INF
		# (0.41.54: about 1 time in 25 the raid's other AI drew the PMC into a fight or it went after a noise, and then it
		# rightly stays on the stairs a while. That says nothing about this, so another one is left there, up to 4 times;
		# one that nothing disturbs and that stays there fails at once.)
		for attempt in 4:
			var disturbed := false
			for i in 600:
				await physics_frame
				disturbed = disturbed or lost.state != Scav.State.IDLE
				if not lost.on_stairs():
					break
			if not lost.on_stairs() or not disturbed or attempt == 3:
				break
			lost.free()
			lost = _left_on_stairs(world, who)
		_check(not Stairs.covers(flights, lost.global_position), "%s left standing on the stairs steps off them" % who)
		lost.free()
	# The war on the shore (0.41.0, owner: "war torn shore for riptide makes sense a lot"): its ways through
	cut_off.clear()
	for way: Array in [["the fallen crane, quay to ship", Vector3(-40, 2.5, -46), Vector3(34, 4, -73), 110.0],
			["Harbor Tower's roof to floor 5", Vector3(-100, 23.5, -14), Vector3(-113.5, 20, -12), 25.0],
			["Harbor Tower's floor 5 to floor 4", Vector3(-110, 20, -12), Vector3(-122, 16.5, -14.3), 25.0],
			["Harbor Tower's front door", Vector3(-119, 2.5, -2), Vector3(-119, 2.5, -12), 20.0],
			["through the shelled shed", Vector3(-38, 2.5, -84), Vector3(-65, 2.5, -77), 40.0],
			["along the quay past the fallen crane", Vector3(-39.5, 2.5, -44), Vector3(-39.5, 2.5, -72), 40.0]]:
		var walk := NavigationServer3D.map_get_path(stair_nav.get_navigation_map(), way[1], way[2], true) if stair_nav != null else PackedVector3Array()
		var far := 0.0
		for i in range(1, walk.size()):
			far += walk[i].distance_to(walk[i - 1])
		if walk.is_empty() or walk[-1].distance_to(way[2]) > 1.5 or far > way[3]:
			cut_off.append("%s, %.0f m" % [way[0], far])
	_check(cut_off.is_empty(), "the shelled shore's ways through are open and short (cut off or a long way round: %s)" % [cut_off])
	# The lab after the experiment (0.41.0, owner: "some of those like pods in the lab be like destroyed too"): its rooms can
	# still be walked between the burst tanks and the pods, and the pods' thick glass stops people and shots
	cut_off.clear()
	for way: Array in [["the hall to its east door", Vector3(48, -18.25, 58), Vector3(61.5, -18.25, 50)],
			["the ring, west side", Vector3(33.5, -18.25, 36), Vector3(33.5, -18.25, 66)],
			["the ring, east side", Vector3(62, -18.25, 34), Vector3(62, -18.25, 66)],
			["cell 09 to the corridor", Vector3(52.5, -18.25, 28.3), Vector3(48, -18.25, 33.5)],
			["the stores", Vector3(45, -12.25, 90), Vector3(50.5, -12.25, 93)],
			["the hub", Vector3(48, -18.25, -8), Vector3(55, -18.25, 8)]]:
		var walk := NavigationServer3D.map_get_path(stair_nav.get_navigation_map(), way[1], way[2], true) if stair_nav != null else PackedVector3Array()
		if walk.is_empty() or walk[-1].distance_to(way[2]) > 1.5:
			cut_off.append(way[0])
	_check(cut_off.is_empty(), "the wrecked lab can still be walked (cut off: %s)" % [cut_off])
	for pod: Array in [["cracked tank", Vector3(40, -14.5, 52), Vector3(40, -14.5, 60)], ["dark pod", Vector3(31.1, -16.8, 48), Vector3(31.1, -16.8, 54)]]:
		_check(not ship_space.intersect_ray(PhysicsRayQueryParameters3D.create(pod[1], pod[2], 1)).is_empty(), "nobody walks through the lab's %s" % pod[0])
	# ... you drop into Raijin's hall through the last hole and there's no walking back up it, and it doesn't hurt
	var fall := ship_space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(48, -12.0, 48.8), Vector3(48, -20, 48.8), 1))
	_check(not fall.is_empty() and fall.position.y > -13.7 - 3.5 and fall.position.y < -13.7 - 2.0,
		"the bent deck over Raijin's hall ends a safe drop above the wreckage (%s)" % [fall.get("position")])
	for line: Array in [["engine deck, port", Vector3(34, -6.4, -90), Vector3(34, -6.4, 100)], ["engine deck, starboard", Vector3(62, -6.4, -90), Vector3(62, -6.4, 100)],
			["port passage", Vector3(33, -2.4, -90), Vector3(33, -2.4, 72)], ["starboard passage", Vector3(63, -2.4, -90), Vector3(63, -2.4, 72)]]:
		_check(not ship_space.intersect_ray(PhysicsRayQueryParameters3D.create(line[1], line[2], 1)).is_empty(),
			"no clear line down the whole ship (%s)" % line[0])
	# Swimming (0.33.6): the sea is deep water with ladders down into it (tools/riptide_swim.gd swims to each one)
	var swim_zones := world.raid.find_children("Swim*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is SwimZone)
	var water_ladders := world.raid.find_children("Ladder*", "Area3D", true, false).filter(func(n: Node) -> bool:
		return String(n.get_meta("place", "")) == "Water")
	# (0.36.17: four pieces round the hull's box, plus strips in the corners round its shaped bow and stern)
	_check(swim_zones.size() > 4 and water_ladders.size() >= 12 and water_ladders.all(func(l: Ladder) -> bool:
		return l.global_position.y < -1.3 and l.top_y() > 0.5), "the sea is swimmable and has ladders out of it all round")
	# (0.36.17) the Leviathan's shaped bow and stern: the sea's surface fills the corners round them, and you swim there
	var fill := world.raid.find_child("SeaFill", true, false) as SeaFill
	_check(fill != null and fill.polygons.size() == 4 and fill.mesh != null and fill.mesh.get_surface_count() == 1,
		"the sea's surface reaches round the ship's shaped bow and stern")
	_check(swim_zones.any(func(z: SwimZone) -> bool: return z.covers(Vector3(33.0, 0.0, -102.0))) and
		not swim_zones.any(func(z: SwimZone) -> bool: return z.covers(Vector3(48.0, 0.0, -100.0))),
		"the water beside the bow is swimmable, the bow itself isn't")
	var swimmer := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	world.raid.add_child(swimmer)
	swimmer.global_position = Vector3(0, 0.5, 80)   # open water between the quay and the ship
	for i in 200: await physics_frame
	_check(swimmer.is_swimming() and absf(swimmer.global_position.y + Player.SWIM_FLOAT) < 0.1 and not swimmer.hands_free(),
		"in the sea you float with your head out, hands busy (y %.2f)" % swimmer.global_position.y)
	# (0.39.24, owner: crouching or lying in the water put your eyes under it) no crouch or prone afloat
	swimmer.set_crouching(true)
	swimmer.set_prone(true)
	for i in 20: await physics_frame
	_check(not swimmer.is_crouching and not swimmer.is_prone and swimmer.camera.global_position.y > 0.1,
		"afloat you can't crouch or lie down, and your eyes stay above the water (eyes at %.2f)" % swimmer.camera.global_position.y)
	swimmer.global_position = Vector3(-100, 2.7, 0)
	for i in 30: await physics_frame
	_check(not swimmer.is_swimming() and swimmer.hands_free(), "back on land you have your hands again")
	swimmer.free()
	# Going down into the lab never puts you back at your spawn (0.35.16: the default kill height is -20)
	var diver := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	world.raid.add_child(diver)
	diver.global_position = Vector3(48.0, -18.0, 86.0)   # the south wing's corridor, the lab's lower deck
	for i in 30:
		await physics_frame
	_check(float(world.raid.get_meta("kill_height", 0.0)) < -40.0 and diver.global_position.y < -17.0 and diver.global_position.y > -19.0 and diver.is_on_floor(),
		"you can stand on the lab's lower deck (y %.2f, kill height %.0f)" % [diver.global_position.y, float(world.raid.get_meta("kill_height", 0.0))])
	diver.global_position = Vector3(48.0, -30.0, 150.0)   # under the old kill height, in open water: still not put back
	await physics_frame
	await physics_frame
	_check(diver.global_position.distance_to(Vector3(48.0, -18.0, 86.0)) > 30.0, "and -30 is still inside the map")
	diver.free()
	# The AI stays out of the sea (0.35.3): a move off the pier's edge is stopped, a move along the pier isn't
	var dry := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	world.raid.add_child(dry)
	dry.global_position = Vector3(12.0, 1.6, -1.2)
	for i in 20:
		await physics_frame
	dry.global_position = Vector3(12.0, 1.5, -1.2)   # (it may have wandered: back to the edge, checked at once)
	_check(dry.is_on_floor() and dry._keep_out_of_water(Vector3(0, 0, -4), 0.0) == Vector3.ZERO,
		"a scav's step off the pier over the sea is stopped (on floor %s)" % dry.is_on_floor())
	_check(dry._keep_out_of_water(Vector3(4, 0, 0), 0.0) == Vector3(4, 0, 0) and dry._keep_out_of_water(Vector3(0, 0, 4), 0.0) == Vector3(0, 0, 4),
		"and its steps along and across the pier are left alone")
	dry.free()
	# Raijin (0.33.4 as Zero, renamed 0.35.6, owner's list): his own scene, gun and gear, and what only he drops
	var raijin := (load("res://scenes/boss_raijin.tscn") as PackedScene).instantiate() as Scav
	root.add_child(raijin)
	_check(raijin.body_name == "Raijin" and raijin.carried_gun == "reaper" and raijin.weapon_drop == "reaper" and raijin.weapon_drop_chance == 1.0
		and raijin.armor == "armor_assault" and raijin.helmet == "helmet_assault"
		and is_equal_approx(raijin.health.damage_multiplier, 0.5) and is_equal_approx(raijin.health.head_multiplier, 0.45),
		"Raijin carries the Reaper and wears assault armor and helmet")
	_check(Array(raijin.extra_drops) == ["formula", "backpack_raid"], "Raijin drops the Formula and the Raid Pack")
	# (0.39.6, owner picked "Relentless push"): longer chases, short breaks, no side-steps, no waiting on his guards
	_check(raijin.never_cover and raijin.guard_leash == 0.0 and raijin.chase_range == 60.0 and raijin.push_speed == 1.0
		and raijin.chase_burst_min == 6.0 and raijin.chase_burst_max == 9.0 and raijin.chase_pause_min == 0.5
		and raijin.chase_pause_max == 1.0 and raijin.reposition_chance == 0.0, "Raijin pushes relentlessly (0.39.6)")
	# (0.39.31, owner picked "armor holds + fires harder": a rusher in blue armor with a Hornet beat him every time)
	_check(raijin.gear_holds and raijin.burst_size == 7 and raijin.burst_cooldown_min == 0.25 and raijin.burst_cooldown_max == 0.4,
		"Raijin fires 7-round bursts with short pauses, and his gear holds while he's alive")
	var mult_before := raijin.health.damage_multiplier
	for i in 20:
		raijin.health.take_damage(24, Vector3.ZERO)
	var vest: ItemStack = raijin._gear_for(false)
	_check(is_equal_approx(raijin.health.damage_multiplier, mult_before) and vest.durability == ItemDB.max_durability("armor_assault"),
		"20 hits later his armor still stops as much (%.2f -> %.2f)" % [mult_before, raijin.health.damage_multiplier])
	raijin._held_wear.map(func(hit: Array) -> void: ItemDB.wear(hit[0], hit[1]))
	_check(vest.durability == maxi(ItemDB.max_durability("armor_assault") - 20 * 12, 0),
		"and it's as worn as it would have been when it ends up on his body (%d)" % vest.durability)
	var bon_check := (load("res://scenes/boss.tscn") as PackedScene).instantiate() as Scav
	_check(bon_check.guard_leash == 15.0 and bon_check.chase_range == 45.0 and bon_check.reposition_chance == 0.5,
		"Bon keeps his own style")
	bon_check.free()
	raijin.free()
	var riptide_map := (load(MAP) as PackedScene).instantiate()
	var spawner_meta: Dictionary = riptide_map.get_meta("spawner", {})
	riptide_map.free()
	var bosses_meta: Array = spawner_meta.get("bosses", [])
	_check(bosses_meta.map(func(b: Dictionary) -> String: return String(b.scene).get_file()) == ["boss_raijin.tscn", "boss_ace.tscn", "boss_orbit.tscn"]
		and bosses_meta.all(func(b: Dictionary) -> bool: return int(b.guards) == 2 and b.guard_scene == "res://scenes/guard_riptide.tscn"),
		"Riptide's bosses are Raijin, Ace and Orbit, two guards each")
	# (owner, 0.35.34: every boss tougher than Bon, Raijin the toughest; the guards "somewhat non threatening")
	var hp := {}
	for who in ["boss", "boss_raijin", "boss_ace", "boss_orbit", "guard_riptide", "deckhand", "trooper"]:
		var one := (load("res://scenes/%s.tscn" % who) as PackedScene).instantiate() as Scav
		root.add_child(one)
		hp[who] = [one.health.max_health, one.armor, one.shot_damage, one.accuracy_near, one.body_name, one.faction, one.net_kind]
		one.free()
	_check(hp.boss[0] == 250 and hp.boss_ace[0] == 300 and hp.boss_orbit[0] == 300 and hp.boss_raijin[0] == 400
		and hp.boss_ace[4] == "Ace" and hp.boss_orbit[4] == "Orbit", "Ace and Orbit have 300 hp, Raijin 400, Bon 250 (%s)" % [hp])
	# (0.40.x) Each Riptide boss has his own body, outfit and voice (were Bon's: raider.glb and his voice), and his own
	# online puppet (they all showed as Bon online).
	var boss_looks := {}
	for who in ["boss", "boss_raijin", "boss_ace", "boss_orbit"]:
		var one := (load("res://scenes/%s.tscn" % who) as PackedScene).instantiate() as Scav
		root.add_child(one)
		var worn := (one.model as PixelModel).outfit
		var fixed_ok := one.fixed_outfit.keys().all(func(slot: String) -> bool: return worn.get(slot) == one.fixed_outfit[slot])
		boss_looks[who] = [one.model.scene_file_path, one.voice_set, one.net_kind, fixed_ok, var_to_str(worn)]
		one.free()
	_check(boss_looks.boss[1] == "bon" and ["boss_raijin", "boss_ace", "boss_orbit"].all(func(who: String) -> bool:
			return boss_looks[who][0] != boss_looks.boss[0] and boss_looks[who][1] != "bon" and boss_looks[who][3]),
		"Raijin, Ace and Orbit have their own bodies, outfits and voices (%s)" % [boss_looks])
	# (0.41.56) Every callout of Riptide's own voices is there, three takes each, and the guards have a puppet of their own.
	var unsaid := []
	var speakers := {"raijin": "boss_raijin", "ace": "boss_ace", "orbit": "boss_orbit", "soldier": "trooper"}
	for who: String in speakers:
		var scene: String = speakers[who]
		var one := (load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate() as Scav
		if one.voice_set != who or one.voice_pitch != 1.0:
			unsaid.append(scene)
		one.free()
		for kind: String in Scav.VOICE:
			for take in ["", "_2", "_3"]:
				if not ResourceLoader.exists("res://audio/voice/%s/%s%s.wav" % [who, kind, take]):
					unsaid.append("%s/%s%s" % [who, kind, take])
	_check(unsaid.is_empty(), "Riptide's bosses and soldiers have a full voice of their own (missing: %s)" % [unsaid])
	_check(hp.guard_riptide[6] == 14 and NetRaid.ENEMY_SCENES[14].resource_path == "res://scenes/guard_riptide.tscn",
		"online the bosses' guards show as guards")
	_check(boss_looks.boss_raijin[4] != boss_looks.boss_ace[4] and boss_looks.boss_ace[4] != boss_looks.boss_orbit[4],
		"and they don't look alike")
	_check(["boss", "boss_raijin", "boss_ace", "boss_orbit"].all(func(who: String) -> bool:
			return (NetRaid.ENEMY_SCENES.get(boss_looks[who][2]) as PackedScene).resource_path == "res://scenes/%s.tscn" % who),
		"online each boss shows as himself (his own puppet kind)")
	_check(hp.guard_riptide[0] == 100 and hp.guard_riptide[1] == "armor_light"
		and is_equal_approx(hp.guard_riptide[3], 0.6) and hp.guard_riptide[5] == &"raider", "the bosses' guards are weak: 100 hp, light armor, scav aim (%s)" % [hp.guard_riptide])
	_check(hp.deckhand[5] == &"scav" and hp.deckhand[6] == 4 and hp.trooper[5] == &"raider" and hp.trooper[6] == 5
		and NetRaid.ENEMY_SCENES[4].resource_path == "res://scenes/deckhand.tscn" and NetRaid.ENEMY_SCENES[5].resource_path == "res://scenes/trooper.tscn",
		"Deckhands and Exion Troopers have their own online puppets")
	_check(Quests.kill_counts(Quests.LIST["hard_targets"], ["trooper", "", []]) and Quests.kill_counts({"kind": "kill", "target": "scav"}, ["deckhand", "", []])
		and not Quests.kill_counts(Quests.LIST["big_game"], ["boss_ace", "", []]), "a Deckhand counts as a scav and a Trooper as a Raider for quests")
	_check(KillFeedHUD.display_name("trooper") == "Exion Trooper" and KillFeedHUD.display_name("boss_orbit") == "Orbit"
		and KillFeedHUD.display_name("deckhand") == "Deckhand", "the kill feed names Riptide's AI")
	_check(ItemDB.item("formula")["value"] == 100000 and ItemDB.item("formula")["rarity"] == "legendary"
		and ItemDB.item("reaper")["ammo"] == "rifle_ammo" and ItemDB.item("reaper")["rarity"] == "epic" and ItemDB.item("reaper")["value"] == 30000
		and ItemDB.item("armor_assault")["reduction"] == 0.5 and ItemDB.item("helmet_assault")["reduction"] == 0.55
		and ItemDB.item("backpack_raid")["grid"] == [7, 6], "Raijin's loot: Formula $100k, Reaper on Hound rounds, assault gear, 7x6 Raid Pack")
	_check(ItemDB.attachment_slot_for("reaper", "suppressor") != "" and Traders.trader_for("reaper") == "" and Traders.trader_for("armor_assault") == "",
		"the Reaper takes the Hound's parts; Raijin's gear is never sold")
	world.queue_free()
	await process_frame
	# Riptide online (0.33.8): the leader picks the map, the server runs that raid on it for 15 minutes, and the
	# sub bay's power switch is thrown on the server for everyone
	var mm := Matchmaker.new()
	mm.bot_maps = []   # (the queue rules without the AI PMC fill)
	for p in [1, 2, 3, 4]:
		mm.add_player(p, "P%d" % p)
	_check(mm.set_map(1, 1) == "" and mm.set_map(2, 1) == "" and mm.set_map(3, 5) != "" and mm.party_of(1)["map"] == 1, "a party's leader picks its map")
	for p in [1, 3, 4]:
		mm.set_queued(p, true)
	_check(mm.set_map(1, 0) != "", "not while queued")
	mm.tick(1.0)
	_check(mm.queued_count(0) == 2 and mm.queued_count(1) == 1 and mm.countdown_for(0) > 0.0 and mm.countdown_for(1) < 0.0,
		"each map has its own queue: two waiting for Frontlines start its countdown, one for Riptide waits")
	mm.set_queued(2, true)
	var started := mm.tick(mm.queue_countdown + 1.0)
	_check(started.size() == 2 and mm.raids[started[0]]["map"] != mm.raids[started[1]]["map"]
		and mm.players[1]["raid"] == mm.players[2]["raid"] and mm.players[3]["raid"] == mm.players[4]["raid"]
		and mm.players[1]["raid"] != mm.players[3]["raid"], "a raid starts on each map with the players who chose it")
	var rip_raid: int = mm.players[1]["raid"]
	_check(is_equal_approx(mm.raid_time_left(rip_raid), 900.0) and is_equal_approx(mm.raid_time_left(mm.players[3]["raid"]), mm.raid_time),
		"Riptide raids run 15 minutes online too, Frontlines' as before")
	var server := _net_peer("RipServer")
	var c1 := _net_peer("RipClient")
	server.start_server(19093)
	c1.go_online("localhost:19093", "Diver")
	await _until(func() -> bool: return c1.is_client() and c1.party_code != "")
	c1.set_map(1)
	await _until(func() -> bool: return c1.party_map == 1)
	c1.start_now()
	await _until(func() -> bool: return c1.in_raid)
	var rip: RaidWorld = server._worlds.values()[0]
	var sub_zone := rip.raid.get_node("Extracts/SubBay") as Node3D
	var rip_switch := rip.switches().filter(func(n: Node) -> bool: return n.get("switch_id") == "sub_bay")[0] as Node3D
	_check(c1.raid_map == 1 and RaidMap.scene_path == MAP and rip.raid.get_node("Extracts").get_child_count() == 8
		and is_equal_approx(c1.raid_time_left, Network.PLAYTEST_RAID_TIME if Network.PLAYTEST_RAID_TIME > 0.0 else 900.0), "the server runs the raid on Riptide, for 15 minutes, and tells the players")
	RaidMap.scene_path = ""
	_check(rip.extract_at(sub_zone.global_position).is_empty() and not rip.extract_at(rip.raid.get_node("Extracts/Cove").global_position).is_empty(),
		"the server's sub bay is shut until the power is on (other extracts count)")
	var thrown := []
	c1.switch_thrown.connect(func(id: String) -> void: thrown.append(id))
	var me: int = c1.multiplayer.get_unique_id()
	await _until(func() -> bool:
		c1.send_state([rip_switch.global_position + Vector3(1.0, -1.0, 0), 0.0, 0.0, 0.0, 0])
		return server._player_states.has(me))
	c1.use_switch("no_such_switch")
	c1.use_switch(String(rip_switch.get("switch_id")))
	await _until(func() -> bool: return not thrown.is_empty())
	_check(thrown == ["sub_bay"] and rip_switch.get("used") and not rip.extract_at(sub_zone.global_position).is_empty(),
		"a player at the switch throws it on the server: the sub bay opens for the whole raid")
	c1.go_offline()
	await _until(func() -> bool: return server.matchmaker.players.is_empty())
	server.multiplayer.multiplayer_peer.close()
	for n in [server, c1]:
		n.get_parent().queue_free()
	await process_frame


func _section_park() -> void:
	# Map 3 (0.40.2): the amusement park, a gray box built by tools/gen_park.py (owner, 2026-12-08: it ships before
	# Steam). Last in the map list; Volt and his spotters come in a later step.
	const MAP := "res://scenes/maps/park.tscn"
	_check(RaidMap.MAPS.size() == 3 and RaidMap.MAPS[2][1] == MAP and RaidMap.MAPS[0][1] == RaidMap.FRONTLINES,
		"the park is map 3, at the end of the map list")
	var map := (load(MAP) as PackedScene).instantiate()
	_check(map.get_meta("map_name", "") == "The Park" and map.get_node("Extracts").get_child_count() == 6
		and map.get_node("PlayerSpawns").get_child_count() == 8, "the park: 6 extracts and 8 player spawns")
	var short := []
	for spawn: Node3D in map.get_node("PlayerSpawns").get_children():
		var far := map.get_node("Extracts").get_children().filter(func(e: Node3D) -> bool:
			return Vector2(e.position.x - spawn.position.x, e.position.z - spawn.position.z).length() >= Raid.CLOSED_NEAR_SPAWN)
		if far.size() < 3:
			short.append(spawn.name)
	_check(short.is_empty(), "every park spawn has 3+ extracts far enough away to be open for it (%s)" % [short])
	var untagged := map.get_node("Loot").get_children().filter(func(c: Node) -> bool: return c.get_meta("place", "") == "")
	_check(map.get_node("Loot").get_child_count() > 100 and untagged.is_empty(), "the park's loot spots are tagged by place")
	var needs_power := map.get_node("Extracts").get_children().filter(func(e: Node) -> bool:
		return String(e.get("needs_power")) == "monorail")
	var switch := map.find_child("MonorailPower", true, false)
	_check(needs_power.size() == 1 and switch != null and String(switch.get("switch_id")) == "monorail",
		"the monorail extract needs the power switch in the Backlot's control room")
	var perches := map.get_node("EnemySpawns").get_children().filter(func(m: Node) -> bool: return m.get_meta("perch", false))
	_check(perches.size() == 4, "the park has Volt's four perches (Drop Tower, Sky Wheel, lift hill, clock tower)")
	var spawner_meta: Dictionary = map.get_meta("spawner", {})
	_check((spawner_meta["raider_times"] as PackedFloat32Array).size() + 2 == int(spawner_meta["raider_budget"]),
		"all the park's Raiders come: 2 at the start, one for each time (0.40.56)")
	var volt_entry: Array = spawner_meta.get("bosses", []).filter(func(b: Dictionary) -> bool: return b.get("perches", false))
	_check(perches.all(func(m: Node) -> bool: return m.has_meta("ground")) and volt_entry.size() == 1
		and String(volt_entry[0]["scene"]).ends_with("boss_volt.tscn") and int(volt_entry[0]["guards"]) == 2
		and int(spawner_meta.get("snipers", -1)) == 0,
		"the park has Volt and two spotters (its perches are his: no sniper scavs), every perch with a spot below for them")
	# 0.40.66 (owner: "that map is a sniper haven so make sure most ai stay inside"; Volt's guards and troops approved).
	var insides := {}
	var guard_posts := {}
	for m in map.get_node("EnemySpawns").get_children():
		if m.has_meta("building"):
			insides[String(m.get_meta("building"))] = true
		if m.has_meta("volt_guard"):
			guard_posts[int(m.get_meta("volt_guard"))] = true
	var posts: Array = []
	for crew: Dictionary in spawner_meta["troops"]:
		posts.append_array(crew["posts"])
	_check(spawner_meta["shelter"] and float(spawner_meta["indoor_chance"]) >= 0.9 and insides.size() >= 20,
		"the park's AI start and stay inside: %d buildings with spots for them" % insides.size())
	_check(posts.size() == 8 and posts.filter(func(p: Array) -> bool: return int(p[0]) == 0).size() == 4
		and posts.all(func(p: Array) -> bool: return insides.has(p[1])) and int(spawner_meta["scav_budget"]) == 23,
		"Volt's 8 troops (4 at the start, 2 at 3:20, 2 at 6:40) come in for 8 of the park's scavs")
	# The Works (owner, 2026-12-23): scavs and Raiders in the outer rooms, Volt's troops in the machine hall and round it,
	# moved there from elsewhere: the park's totals stay the same.
	var zones := {}
	var starts := {"scavs": int(spawner_meta["roamers"]), "raiders": 0}
	for z: Dictionary in spawner_meta["zones"]:
		zones[String(z["name"])] = z
		starts["scavs"] += int(z["scavs"])
		starts["raiders"] += int(z["raiders"])
	var works: Dictionary = zones.get("Works", {})
	var inner: Dictionary = zones.get("Works Inner", {})
	_check(int(works.get("scavs", 0)) == 1 and int(works.get("raiders", 0)) == 1 and float(works.get("trickle", 0.0)) > 0.0
		and starts == {"scavs": 8, "raiders": 2} and int(spawner_meta["raider_budget"]) == 7 and int(spawner_meta["max_alive"]) == 32,
		"The Works gets a scav, a Raider and later ones, out of the same totals (%s at the start)" % [starts])
	var below: Array = posts.filter(func(p: Array) -> bool: return p[1] == "Machine Hall")
	_check(below.map(func(p: Array) -> int: return int(p[0])) == [0, 200, 400] and ["Drop Tower", "Coaster Station", "Lift Hill"].all(
		func(b: String) -> bool: return posts.any(func(p: Array) -> bool: return p[1] == b)),
		"three of Volt's troops keep the machine hall, the rest his tower, the station and the lift hill")
	var counts := {"Works": 0, "Works Inner": 0}
	var misplaced := []
	for m in map.get_node("EnemySpawns").get_children():
		var where := String(m.get_meta("zone", ""))
		var y := (m as Node3D).position.y
		if counts.has(where):
			counts[where] += 1
			var z: Dictionary = zones[where]
			var c: Vector3 = z["center"]
			if absf(y - c.y) > float(z["height"]) or Vector2(m.position.x - c.x, m.position.z - c.z).length() > float(z["radius"]):
				misplaced.append(m.name)
			for start: Node3D in map.get_node("PlayerSpawns").get_children():
				if Vector2(m.position.x - start.position.x, m.position.z - start.position.z).length() < 25.0:
					misplaced.append(m.name)
		elif y < -1.0:
			misplaced.append(m.name)
	_check(counts["Works"] >= 5 and counts["Works Inner"] >= 5 and misplaced.is_empty(),
		"The Works' AI spots are under the ground and in their zone, nobody else's are, none near a player start (%s, odd %s)" % [counts, misplaced])
	var trickler := EnemySpawner.new()
	trickler.zones = spawner_meta["zones"]
	var later := {}
	for i in 600:
		for kind: String in ["scavs", "raiders"]:
			later[kind + " " + String(trickler._trickle_zone(kind)["name"])] = true
	trickler.free()
	_check(later.has("scavs Works") and later.has("raiders Works") and later.has("scavs Hub") and later.has("raiders Backlot")
		and not later.has("scavs Works Inner") and not later.has("raiders Works Inner"), "later scavs and Raiders come to The Works too (%s)" % [later.keys()])
	_check(volt_entry[0]["tower_guards"] == ["shotgun", "smg"] and guard_posts.size() == 2, "two guards on Volt's tower, a Mauler and a Wasp")
	_check(map.find_children("*", "Area3D", true, false).any(func(a: Node) -> bool: return a is SwimZone),
		"the park's lake is swimmable")
	# Art step 1 (make_park.py): every drawn surface is a textured model on the park's own atlas, the gray boxes
	# stay only as collision (none drawn), and the ground is drawn by its own shader (paths, asphalt, lawn).
	var models := map.get_node_or_null("Level/Models")
	var kinds := {}
	var untextured := []
	if models != null:
		for model: Node in models.get_children():
			if not String(model.scene_file_path).begins_with("res://assets/models/buildings/park_"):
				untextured.append(model.name)
				continue
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
				for i in mesh.mesh.get_surface_count():
					var mat := mesh.mesh.surface_get_material(i)
					kinds[mat.resource_name if mat != null else "none"] = true
	_check(models != null and models.get_child_count() >= 20 and untextured.is_empty() and kinds.keys() == ["park_atlas"],
		"the park's models load, all on the park atlas (%d models, materials %s, odd %s)"
			% [models.get_child_count() if models != null else 0, kinds.keys(), untextured])
	var blocks := map.get_node("Level/Blocks")
	var drawn := 0
	for i in range(9, blocks.boxes.size(), 10):
		if int(blocks.boxes[i]) < 2:
			drawn += 1
	var ground: Material = blocks.get("ground_material")
	_check(drawn == 0 and ground != null and ground.resource_name == "park_ground",
		"the park's gray boxes are collision only (%d still drawn), its ground on the park ground shader" % drawn)
	# The park sweep (owner, 2026-12-22): "there's an invisible wall, and you can just walk through and there's nothing",
	# "hitboxes ... actually matching as it visually shows", "the extracts are way too in the open".
	_check(blocks.shaped_indices.size() > 3 * 50000 and blocks.shot_indices.size() > 3 * 5000,
		"the park's hitboxes follow its models (%d shaped triangles, %d for shots only; art_source/park_shapes.json)"
			% [blocks.shaped_indices.size() / 3, blocks.shot_indices.size() / 3])
	var solid := TriangleMesh.new()
	solid.create_from_faces((blocks as BoxMap)._solid_faces([]))
	var bay := solid.intersect_segment(Vector3(-14, -2.5, -26), Vector3(-14, -12, -26))
	_check(not bay.is_empty() and absf((bay.position as Vector3).y + 4.0) < 0.05,
		"the staff tunnel's stairwell has a floor on both sides of its stairs (%s)" % [bay.get("position")])
	var open_extracts := []
	for extract: Node3D in map.get_node("Extracts").get_children():
		var eye := extract.position + Vector3(0, 1.3, 0)
		var covered := 0
		for k in 72:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 72.0)
			if not solid.intersect_segment(eye, eye + way * 15.0).is_empty():
				covered += 1
		if covered < 36:
			open_extracts.append("%s %d%%" % [extract.name, covered * 100 / 72])
	_check(open_extracts.is_empty(), "every park extract has cover within 15 m on half its sides or more (%s)" % [open_extracts])
	# The Works and the Drop Tower's open decks (owner, 2026-12-22: "dont make it just one big ass long hallway", "the
	# stairway loops are bad game design"): the saved walking routes go in three ways, out two ways, and up every deck.
	var nav_holder := SubViewport.new()                 # (its own raid: no other map's walls get in the paths)
	root.add_child(nav_holder)
	nav_holder.add_child(map)
	blocks.add_to_group(NavBaker.SOURCE_GROUP)
	var baker := NavBaker.new()
	nav_holder.add_child(baker)
	if not baker.is_baked:
		await baker.baked
	var nav_map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_active(nav_map, true)
	NavigationServer3D.map_set_cell_size(nav_map, baker.navigation_mesh.cell_size)
	NavigationServer3D.map_set_cell_height(nav_map, baker.navigation_mesh.cell_height)
	var nav_region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(nav_region, nav_map)
	NavigationServer3D.region_set_navigation_mesh(nav_region, baker.navigation_mesh)
	for i in 3:
		await physics_frame
	var hall := Vector3(-33, -8, -75.4)
	var cut_off := []
	for leg: Array in [["the Hub's stairs", Vector3(-24, 0, -32.5), hall], ["the coaster station", Vector3(-79, 0, -48.5), hall],
			["the Drop Tower's stairs", Vector3(2, 0, -92.5), hall], ["the lower way out", hall, Vector3(-50, -4, -150)],
			["the upper way out", Vector3(-25, -4, -98.5), Vector3(-50, -4, -150)],
			["the ground to the winch deck", Vector3(2, 0, -92.5), Vector3(0, 10.5, -106.5)],
			["the winch deck to the balcony", Vector3(0, 10.5, -106.5), Vector3(6.2, 21, -102.5)],
			["the balcony to the ride controls", Vector3(6.2, 21, -102.5), Vector3(0, 31.5, -106.5)],
			["the ride controls to the top", Vector3(0, 31.5, -106.5), Vector3(0, 42, -88.4)],
			["the hotel lobby up to the first gallery", Vector3(-165, 0, 11), Vector3(-173, 4, -5)],
			["the first gallery to the second", Vector3(-173, 4, -5), Vector3(-165, 7.5, -21)],
			["the second gallery to the third", Vector3(-165, 7.5, -21), Vector3(-165, 11, 11)],
			["the hotel's top corridor, end to end", Vector3(-164, 11, -88), Vector3(-164, 11, 78)],
			["the Lift Hill's catwalk", Vector3(-134, 0, -132.5), Vector3(-129, 10.5, -105)],
			["the Lift Hill's stair beside the track", Vector3(-129, 10.5, -101.5), Vector3(-120, 21, -130)],
			["the Drop Tower's catwalk", Vector3(-12.6, 0, -80), Vector3(-12.6, 10.5, -101)],
			["the Drop Tower's stuck seats", Vector3(6.2, 21, -102.5), Vector3(2, 24.5, -108.4)],
			["the Sky Wheel tower's landing", Vector3(106, 0, -17.5), Vector3(113, 12, -3.5)],
			["the clock tower's landing", Vector3(4, 0, 129.5), Vector3(10, 8, 132.5)]]:
		var query := NavigationPathQueryParameters3D.new()
		query.map = nav_map
		query.start_position = leg[1]
		query.target_position = leg[2]
		query.path_search_max_polygons = 0
		var found := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(query, found)
		if found.path.is_empty() or found.path[-1].distance_to(leg[2]) > 1.2:
			cut_off.append(leg[0])
	_check(cut_off.is_empty(), "The Works, the towers' decks and landings and the hotel's open lobby can all be walked (cut off: %s)" % [cut_off])
	# (0.40.93, owner picked "all eight bad ones" and "hotel and ship") halfway ladders, and no long view down the hotel
	for place: String in ["LiftHill", "SkyWheel", "MainGate"]:
		_check(map.find_children("*", "Ladder", true, false).any(func(l: Node) -> bool: return l.get_meta("place", "") == place),
			"the %s stair has a ladder down from its halfway door" % place)
	var hotel_space := nav_holder.find_world_3d().direct_space_state
	for floor_y: float in [0.0, 4.0, 7.5, 11.0]:
		var down := PhysicsRayQueryParameters3D.create(Vector3(-164, floor_y + 1.6, -88), Vector3(-164, floor_y + 1.6, 78), 1)
		_check(not hotel_space.intersect_ray(down).is_empty(), "the hotel's corridor has no clear line end to end (%.1f m up)" % floor_y)
	NavigationServer3D.free_rid(nav_region)
	NavigationServer3D.free_rid(nav_map)
	var tower_ladders := map.find_children("*", "Ladder", true, false).filter(func(l: Node) -> bool: return l.get_meta("place", "") == "DropTower")
	_check(tower_ladders.size() == 4, "a ladder goes up outside every stage of the Drop Tower")
	nav_holder.free()


func _section_old_bloxov() -> void:
	# The first real map (0.10.0): Bloxov Frontlines (first called Old Bloxov), a 350 m gray box built by tools/gen_old_bloxov.py. Its pieces
	# replace the test map's when a raid scene is made. Checked on a server raid copy (its own world).
	const MAP := "res://scenes/maps/old_bloxov.tscn"
	var map := (load(MAP) as PackedScene).instantiate()
	_check(map.get_node("Extracts").get_child_count() == 6 and map.get_node("PlayerSpawns").get_child_count() == 8,
		"Bloxov Frontlines: 6 extracts and 8 player spawns")
	# Extracts near your spawn are closed for you (owner, 0.10.3): every spawn still has enough far ones to open.
	var short := []
	for spawn: Node3D in map.get_node("PlayerSpawns").get_children():
		var far := map.get_node("Extracts").get_children().filter(func(e: Node3D) -> bool:
			return Vector2(e.position.x - spawn.position.x, e.position.z - spawn.position.z).length() >= Raid.CLOSED_NEAR_SPAWN)
		if far.size() < 3:
			short.append(spawn.name)
	_check(short.is_empty(), "every spawn has 3+ extracts far enough away to be open for it (%s)" % [short])
	_check(map.get_node_or_null("KeyDoors/BunkerDoor") is KeyDoor and map.get_node("KeyDoors/BunkerDoor").key == "bunker_key"
		and map.get_node_or_null("KeyDoors/BankVaultDoor") is KeyDoor and map.get_node("KeyDoors/BankVaultDoor").key == "bank_vault_key",
		"locked doors at the bunker and the bank vault, with their keys (0.14.0)")
	var doors := map.get_node("Doors").get_children()
	var clash := doors.filter(func(d: Node3D) -> bool:
		return d.position.distance_to(map.get_node("KeyDoors/BankVaultDoor").position) < 1.0)
	_check(doors.size() > 50 and doors.all(func(d: Node) -> bool: return d is Door) and clash.is_empty(),
		"%d doors in the inner doorways, none on top of a key door (0.17)" % doors.size())
	var wrecks := doors.filter(func(d: Door) -> bool: return d.broken != "")
	_check(wrecks.size() > 10 and doors.size() - wrecks.size() > 50
		and wrecks.any(func(d: Door) -> bool: return d.broken == "fallen")
		and wrecks.any(func(d: Door) -> bool: return d.broken == "hanging"),
		"%d of them wrecked (lying on the floor or hanging off), the rest work (round 3)" % wrecks.size())
	var minimap: Dictionary = map.get_meta("minimap", {})
	var names: Array = minimap.get("labels", []).map(func(l: Array) -> String: return l[0])
	_check(minimap.get("size", 0.0) == 350.0 and minimap.get("buildings", PackedFloat32Array()).size() >= 4 * 30
		and names.has("BANK") and names.has("TOWN HALL") and minimap.get("roads", []).size() >= 5,
		"the map (M) has Bloxov Frontlines' buildings, roads and place names (%d names)" % names.size())
	# The trees' list is a file of its own (0.29.8), so the hideout can build them before the raid.
	var map_trees := map.find_child("Trees", true, false)
	var tree_list := load(MAP.get_basename() + "_trees.tres")
	_check(map_trees != null and map_trees.get(&"source") == tree_list
		and (tree_list.get_meta(&"data", PackedFloat32Array()) as PackedFloat32Array).size() > 7 * 1000
		and tree_list.get_meta(&"look", -1) == map_trees.get(&"look"),
		"the map's trees come from their own list file, which the hideout builds them from")
	# Fog (0.40.63, owner: "so you can't just kill ppl from anywhere"): nobody sees past FOG_END, the AI included.
	var was_path := RaidMap.scene_path
	RaidMap.scene_path = MAP
	var foggy: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	RaidMap.scene_path = was_path
	var fog_end: float = RaidMap.FOG_END[MAP]
	var env := (foggy.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(foggy.get_meta(&"sight_fog", 0.0) == fog_end and env.fog_mode == Environment.FOG_MODE_DEPTH
		and env.fog_depth_end == fog_end and env.fog_density == 1.0 and _sky_hides_fog_edge(env)
		and (load(Look.current) as Look).environment.fog_mode != Environment.FOG_MODE_DEPTH,
		"Frontlines: fog solid at %d m, sky too (the saved look stays clear)" % fog_end)
	# (0.41.16) a piece of the map is drawn until all of it is behind the fog
	var piece := MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	(piece.mesh as BoxMesh).size = Vector3(60, 0, 80)
	main.add_child(piece)
	_check(is_equal_approx(Look.fog_reach(fog_end, piece), fog_end + 51.0), "the fog hides a map piece only once all of it is behind it")
	piece.free()
	foggy.free()
	var sniper: Scav = (load(SNIPER_SCENE) as PackedScene).instantiate()
	var fogged_raid := SubViewport.new()
	fogged_raid.own_world_3d = true
	root.add_child(fogged_raid)
	fogged_raid.add_child(sniper)
	sniper.set_physics_process(false)
	var clear_reach: float = sniper._sight_reach()
	var fog_marker := Node3D.new()
	fog_marker.set_meta(&"sight_fog", fog_end)
	fog_marker.add_to_group(&"sight_fog")
	fogged_raid.add_child(fog_marker)
	_check(clear_reach > fog_end and sniper._sight_reach() == fog_end,
		"a sniper sees %d m in clear air, only %d m in the fog" % [clear_reach, fog_end])
	fogged_raid.free()
	# 0.35.27 (owner: "the ladder in the barn makes u climb it backwards"): it was turned the wrong way, leaning out
	# into the barn, so you faced away from the loft. It leans west onto the loft (tools/ladder_audit.gd checks them all).
	var barn_ladder := map.get_node_or_null("Ladders/Ladder1") as Node3D
	_check(barn_ladder != null and barn_ladder.get_meta(&"place", "") == "Barn" and barn_ladder.transform.basis.z.x > 0.9,
		"the barn's ladder leans west onto the loft, so you climb it facing the loft")
	var spots: Array[Vector3] = []
	for node in map.get_node("PlayerSpawns").get_children() + map.get_node("Extracts").get_children():
		spots.append((node as Node3D).position)
	map.free()

	RaidMap.scene_path = MAP
	var world := RaidWorld.new()
	root.add_child(world)
	RaidMap.scene_path = ""
	var spawner := world.raid.get_node("EnemySpawner")
	var zone_names: Array = spawner.zones.map(func(z: Dictionary) -> String: return z.name)
	var start_ai: int = spawner.roamers
	for z: Dictionary in spawner.zones:
		start_ai += int(z.scavs) + int(z.raiders)
	var zone_spots := {}
	for m: Node in spawner.get_children():
		zone_spots[m.get_meta("zone", "")] = zone_spots.get(m.get_meta("zone", ""), 0) + 1
	_check(zone_names.has("PoliceBank") and zone_names.has("SouthEast") and start_ai >= 15 and start_ai <= 30
		and spawner.roamers == 2 and spawner.max_alive >= 30,
		"Scavs 2.0: the map has AI zones (%s), %d AI at the start, 2 roamers" % [zone_names, start_ai])
	_check(spawner.zones.all(func(z: Dictionary) -> bool: return zone_spots.get(z.name, 0) > int(z.scavs) + int(z.raiders)),
		"...and every zone has more spawn spots than AI starting there (%s)" % [zone_spots])
	var loot := world.raid.get_node("Loot").get_children()
	_check(loot.size() >= 80 and loot.all(func(c: Node) -> bool: return c is LootContainer and c.has_meta("place")),
		"%d loot containers, each tagged with its place (police, bunker, ...)" % loot.size())
	var nav := world.raid.get_node("Navigation") as NavBaker
	await _until(func() -> bool: return nav.is_baked)
	for i in 3:
		await physics_frame
	var nav_map := nav.get_navigation_map()
	var start := spots[0]
	var off_nav := spots.filter(func(p: Vector3) -> bool:
		return NavigationServer3D.map_get_closest_point(nav_map, p).distance_to(p) > 1.5)
	_check(off_nav.is_empty(), "every player spawn and extract is on walkable ground (%s)" % [off_nav])
	# Loading faster (0.29.3): the real map's navigation is baked ahead and loaded, not baked at the start of every raid,
	# and raids running the same map at once (the server) share its triangle shape.
	_check(ResourceLoader.exists(NavBaker.PREBAKED_DIR + nav.source_key + ".res"),
		"the map's enemy navigation is baked ahead (after changing the map, run: godot --headless -s tools/nav_bake.gd)")
	var shared_map := RaidScope.nodes(world.raid, &"box_maps")[0] as BoxMap
	_check(BoxMap._shared_shape(shared_map.collision_faces) == (shared_map.get_node("Shape") as CollisionShape3D).shape,
		"...and a second raid on the same map would share its collision shape, not build its own")
	# The map's edge (outdoor step 9): the wall is collision only now (a border fence, the land outside and its forest
	# are looks), but it still stops everyone. Rays out across the edge at walking and jumping height hit it, and the
	# AI's walkable area stays inside.
	var edge_map := RaidScope.nodes(world.raid, &"box_maps")[0] as BoxMap
	var edge_space := edge_map.get_world_3d().direct_space_state
	var open_edge := []
	for k in 28:
		var t := -170.0 + k * 340.0 / 27.0
		for out: Vector3 in [Vector3(t, 0, -175), Vector3(t, 0, 175), Vector3(-175, 0, t), Vector3(175, 0, t)]:
			var inward := -Vector3(signf(out.x) if absf(out.x) == 175.0 else 0.0, 0, signf(out.z) if absf(out.z) == 175.0 else 0.0)
			var from := out + inward * 4.0
			if is_nan(edge_map.ground_height(from)):   # (over a hole: the waterfall's room, walled all round)
				continue
			for lift: float in [1.0, 3.5]:
				var a := Vector3(from.x, edge_map.ground_height(from) + lift, from.z)
				var hit := edge_space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - inward * 10.0, 1))
				if hit.is_empty():
					open_edge.append(Vector2(out.x, out.z))
	var nav_out := NavigationServer3D.map_get_closest_point(nav_map, Vector3(-200, 0, 0)).x < -175.5 \
		or NavigationServer3D.map_get_closest_point(nav_map, Vector3(200, 0, 40)).x > 175.5 \
		or NavigationServer3D.map_get_closest_point(nav_map, Vector3(30, 0, -200)).z < -175.5 \
		or NavigationServer3D.map_get_closest_point(nav_map, Vector3(-40, 0, 200)).z > 175.5
	_check(open_edge.is_empty() and not nav_out,
		"the map's edge still stops players and the AI all the way round (open at %s)" % [open_edge])
	# Far view (outdoor step 10): every building model has a far version (tools/far_bake.gd; re-bake after rebuilding one).
	var no_far := []
	for file in DirAccess.get_files_at(FarView.MODELS):
		if file.ends_with(".glb") and file != "hideout.glb" and not file.get_basename() in FarView.NO_FAR:   # (the hideout isn't on the map: no far view)
			var far := FarView.FAR + file.get_basename() + ".res"
			if not FileAccess.file_exists(far):
				no_far.append(file.get_basename())
	_check(no_far.is_empty(), "every building has a far version (run tools/far_bake.gd for %s)" % [no_far])
	# Nobody starts under the hills (0.12.35, owner's screenshot): squadmates stand off to the side of a spawn marker,
	# where the slope can be higher; they're lifted onto the ground. And anyone who ends up under it gets put back on
	# top, but not someone down in the bunker (it has its own ceiling).
	var ground_map := RaidScope.nodes(world.raid, &"box_maps")[0] as BoxMap
	var map_copy := (load(MAP) as PackedScene).instantiate()
	var spawn_node := map_copy.get_node("PlayerSpawns")
	map_copy.remove_child(spawn_node)
	map_copy.free()
	world.raid.add_child(spawn_node)   # (a server raid has no player spawns of its own)
	var markers := spawn_node.get_children()
	var under := []
	for slot in markers.size() * 2:
		for place in 4:
			var at := BoxMap.above_ground(ground_map, Raid.spawn_position(markers, slot, place), 0.0)
			if at.y < ground_map.ground_height(at) - 0.02:
				under.append("%d/%d" % [slot, place])
	_check(under.is_empty(), "no squad spawn spot is under the ground (%s)" % [under])
	var sunk := Vector3(-150.0, 0.0, 120.0)
	sunk.y = ground_map.ground_height(sunk) - 1.5
	var bunker := Vector3(-60.0, 0.0, -24.0)
	var floor_hit := ground_map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(bunker.x, ground_map.ground_height(bunker) - 1.6, bunker.z), Vector3(bunker.x, -20.0, bunker.z), 1))
	bunker.y = (floor_hit.position as Vector3).y + 0.1 if not floor_hit.is_empty() else 0.0
	_check(BoxMap.above_ground(ground_map, sunk).y > sunk.y + 1.0 and BoxMap.above_ground(ground_map, bunker) == bunker
		and bunker.y < ground_map.ground_height(bunker) - 2.0,
		"someone stuck under the ground is put back on top, but not someone down in the bunker (floor %.1f)" % bunker.y)
	spawn_node.queue_free()
	# Every container (upstairs, in the bunker, in the bank vault) can be walked to from a spawn: the AI's paths
	# go there too (ramps, doorways and stair landings wide enough for them).
	var unreachable: Array[String] = []
	var query := NavigationPathQueryParameters3D.new()
	query.map = nav_map
	query.start_position = start
	query.path_search_max_polygons = 0  # (as the scavs do: a path across the whole map)
	for c: Node3D in loot:
		# (A searchable prop of a building's model, 0.18.4, may face any way: one of its sides will do.)
		var size: Vector3 = c.get_meta("prop", Vector3.ZERO)
		var fronts := [c.global_basis.z * -1.3]
		if c.has_meta("prop"):
			fronts = [c.global_basis.z * -(size.z / 2 + 0.6), c.global_basis.z * (size.z / 2 + 0.6),
				c.global_basis.x * (size.x / 2 + 0.6), c.global_basis.x * -(size.x / 2 + 0.6)]
		var reached := false
		for offset: Vector3 in fronts:
			var front: Vector3 = c.global_position + offset + Vector3.UP * 0.4
			query.target_position = front
			var result := NavigationPathQueryResult3D.new()
			NavigationServer3D.query_path(query, result)
			var path := result.path
			reached = reached or not (path.is_empty() or path[path.size() - 1].distance_to(front) > (2.0 if c.has_meta("prop") else 1.3))
		# (The east woods cabin's loft is up a ladder, which the AI doesn't climb.)
		var loft := String(c.get_meta("place", "")) == "Cabin3" and c.global_position.y > ground_map.ground_height(c.global_position) + 2.0
		if reached == c.has_meta("locked") and not loft:
			unreachable.append(String(c.name))
	_check(unreachable.is_empty(), "every loot container can be walked to, except behind the shut key doors (wrong: %s)" % [unreachable])
	var locked := loot.filter(func(c: Node) -> bool: return c.has_meta("locked"))
	_check(locked.size() == 8, "8 containers behind the bunker and bank vault doors (%d)" % locked.size())
	# The waterfall's secret room (World art 0.17): two safes behind the falling water, which has no collision (you
	# walk through it; the reach check above walks the AI's path in through the doorway).
	var cave := loot.filter(func(c: Node) -> bool: return String(c.get_meta("place", "")) == "Waterfall")
	var sheet := world.raid.find_child("WaterfallSheet", true, false)
	_check(cave.size() == 2 and cave.all(func(c: Node) -> bool: return c is LootContainer and c.get("loot_table") == "safe")
		and sheet is MeshInstance3D and sheet.get_child_count() == 0,
		"the waterfall room has two safes behind walk-through falling water (%d)" % cave.size())
	# Field caches (map pass 0.25.17, owner: loot out in the countryside, but only cheap stuff): army crates out of
	# town rolling the "field" table, which holds only ammo, meds, food and common scrap (no guns, gear or valuables).
	var field := loot.filter(func(c: Node) -> bool: return String(c.get_meta("place", "")) == "Field")
	var cheap := ItemDB.LOOT_TABLES["field"].keys().all(func(id: String) -> bool:
		var it := ItemDB.item(id)
		return ItemDB.ITEMS.has(id) and (it["kind"] in ["ammo", "heal", "drink"] or it["kind"] == "valuable" and it["rarity"] == "common"))
	_check(field.size() >= 8 and field.all(func(c: Node) -> bool: return c is LootContainer and c.get("loot_table") == "field") and cheap,
		"%d field caches out in the countryside, rolling only cheap loot (ammo, meds, food, scrap)" % field.size())
	# 0.18.4 (owner: "anything that looks lootable should be lootable"): the drawers, cabinets, trunks, lockers and
	# crates the building models draw can be searched: each rolls loot, and looking at it finds it (not the wall of
	# the map's own box for it).
	var props := loot.filter(func(c: Node) -> bool: return c.has_meta("prop"))
	var not_found: Array[String] = []
	for c: LootContainer in props:
		var size: Vector3 = c.get_meta("prop")
		var found := false
		var mid: Vector3 = c.global_position + Vector3.UP * size.y * 0.6
		# (From above, or from in front or behind: something may stand on it, a lamp, a TV, wreckage.)
		for offset: Vector3 in [Vector3.UP * (size.y * 0.4 + 0.4), c.global_basis.z * (size.z / 2 + 0.5),
				c.global_basis.z * -(size.z / 2 + 0.5)]:
			var hit: Dictionary = world.raid.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(mid + offset, mid, 1 | 8))
			found = found or (not hit.is_empty() and hit.collider == c)
		if not found or c.grid.is_empty() or c.display_name == "Crate":
			not_found.append(String(c.name))
	_check(props.size() >= 100 and not_found.is_empty(),
		"%d searchable props roll loot and are found by a look (wrong: %s)" % [props.size(), not_found])
	# Breakable windows (0.18.8, owner): the panes still glazed are the map's, not the models'; a shot through one
	# breaks it and carries on, and a broken one no longer stops anyone.
	var glass := world.raid.get_node("Level/Blocks") as BoxMap
	var panes := glass.panes()
	var pane_body := glass.get_node_or_null("Windows") as StaticBody3D
	var pane_at := glass._pane_transform(0)
	var ahead := pane_at.origin + pane_at.basis.z * 2.0
	var panes_space: PhysicsDirectSpaceState3D = world.raid.get_world_3d().direct_space_state
	var before: Dictionary = panes_space.intersect_ray(PhysicsRayQueryParameters3D.create(
		ahead, pane_at.origin - pane_at.basis.z * 2.0, BoxMap.WINDOW_LAYER))
	var broke := BoxMap.break_window_along(glass, ahead, pane_at.origin - pane_at.basis.z * 2.0, false)
	var after: Dictionary = panes_space.intersect_ray(PhysicsRayQueryParameters3D.create(
		ahead, pane_at.origin - pane_at.basis.z * 2.0, BoxMap.WINDOW_LAYER))
	# (Shots: the glass is only on its own layer, which no shot checks. A ray test here could meet a scav walking by.)
	var shot_through := pane_body != null and pane_body.collision_layer == BoxMap.WINDOW_LAYER
	_check(panes >= 60 and pane_body != null and not before.is_empty() and broke == 0 and after.is_empty()
		and not glass.pane_whole(0) and shot_through and glass.break_pane(0) == false,
		"%d window panes: one breaks once, then lets you through; shots never stopped by glass (%s)" % [panes,
		[not before.is_empty(), broke, after.is_empty(), shot_through]])
	# The server breaks a pane for the whole raid (online), and sends it on.
	var broken_sent := []
	world.window_broken.connect(func(pane: int) -> void: broken_sent.append(pane))
	world.break_window(1)
	world.break_window(1)
	_check(broken_sent == [1] and not glass.pane_whole(1), "the server breaks a pane once and tells the raid (%s)" % [broken_sent])
	# An AI's shot breaks glass on the server only: the raid is told of that one too.
	var third := glass._pane_transform(2)
	var hit_panes := BoxMap.break_window_along(glass, third.origin + third.basis.z * 0.3, third.origin - third.basis.z * 0.3, false)
	_check(hit_panes == 2 and broken_sent == [1, 2], "a pane an AI's shot breaks is sent to the raid (%s)" % [broken_sent])
	# A grenade smashes the pane it hits and flies on (0.41.11, owner), and the raid is told; a player's own copy, which
	# only shows it, breaks theirs as well.
	for real: bool in [true, false]:
		var n := 3 if real else 4
		var at := glass._pane_transform(n)
		var frag := Grenade.spawn(world.raid, at.origin + at.basis.z * 0.3, -at.basis.z * 14.0, real)
		for i in 4:
			frag._physics_process(1.0 / 60.0)
		var past := (frag.global_position - at.origin).dot(-at.basis.z)
		frag.free()
		_check(not glass.pane_whole(n) and past > 0.3 and broken_sent.back() == n,
			"a grenade (%s) smashes a window and flies on in (%.2f m past it)" % ["the server's" if real else "a player's own copy", past])
	# A shot in one window and out of another breaks both.
	var two := BoxMap.new()
	two.window_panes = PackedFloat32Array([0, 1, 0, 1, 1, 0, 0, 1, -4, 1, 1, 0])
	world.raid.add_child(two)
	two.global_position = Vector3(0, 300, 0)
	await physics_frame
	await physics_frame
	BoxMap.break_window_along(two, Vector3(0, 301, 3), Vector3(0, 301, -8), false)
	_check(not two.pane_whole(0) and not two.pane_whole(1), "a shot through two windows breaks both")
	two.free()
	# The ghost cloth over the bunker ramp (0.18.6, owner): it fades once someone goes through it.
	var cloth := world.raid.find_child("GhostCloth", true, false) as GhostCloth
	var walker := CharacterBody3D.new()
	walker.collision_layer = 2
	var walker_shape := CollisionShape3D.new()
	walker_shape.shape = CapsuleShape3D.new()
	walker.add_child(walker_shape)
	world.raid.add_child(walker)
	walker.global_position = cloth.global_position + Vector3(0, 30, 0) if cloth != null else Vector3.ZERO
	await physics_frame
	await physics_frame
	var untouched := cloth != null and not cloth.tripped and not cloth._runner().is_empty()
	# (0.22.9: the see-through copy goes on from the start, so tripping it never makes the renderer build a shader)
	var ready_runner: Array = cloth._runner() if cloth != null else []
	var faded_early: Material = ready_runner[0].get_surface_override_material(ready_runner[1]) if untouched else null
	untouched = untouched and faded_early is BaseMaterial3D and faded_early.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	walker.global_position = cloth.global_position if cloth != null else Vector3.ZERO
	for i in 3:
		await physics_frame
	var runner: Array = cloth._runner() if cloth != null else []
	_check(untouched and cloth.tripped and runner[0].get_surface_override_material(runner[1]) == faded_early,
		"the ghost cloth over the bunker ramp fades once someone goes through it (same material: no hitch)")
	walker.queue_free()
	# The church's pitched roof collides (0.22.9, owner: "You can walk through the church roof"): a ray down on the
	# east slope stops on the tiles (~9.7 m up), not on the flat slab at the eaves (6 m); one along the ridge stops at
	# the north gable.
	var church := world.raid.find_child("church", true, false) as Node3D
	var roof_hit := {}
	var gable_hit := {}
	if church != null:
		var o := church.global_position
		roof_hit = panes_space.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(3, 30, 3.5), o + Vector3(3, 0.5, 3.5), 1))
		gable_hit = panes_space.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 8, -20), o + Vector3(0, 8, 0), 1))
	_check(not roof_hit.is_empty() and roof_hit.position.y - church.global_position.y > 9.0 and not gable_hit.is_empty()
		and gable_hit.position.z - church.global_position.z < -11.9, "the church roof's slopes and gable ends are solid")
	# Online the server's copy of the map has the doors too; a player unlocking one opens it there and tells the raid.
	var opened := []
	world.door_opened.connect(func(id: String) -> void: opened.append(id))
	_check(world.door_key("BunkerDoor") == "bunker_key" and world.door_key("../Loot") == "",
		"the server knows which key a door needs (it checks the player carries it, 0.25.1)")
	world.open_door("BunkerDoor")
	world.open_door("BunkerDoor")
	world.open_door("../Loot")
	var server_door := world.raid.get_node_or_null("KeyDoors/BunkerDoor") as KeyDoor
	_check(server_door != null and server_door.is_open and opened == ["BunkerDoor"], "the server opens a key door once and tells the raid (%s)" % [opened])
	var swung := []
	world.door_changed.connect(func(id: String, state: int) -> void: swung.append([id, state]))
	world.set_door("Door1", 1)
	world.set_door("Door1", 1)
	world.set_door("../Loot", 1)
	var server_swing := world.raid.get_node_or_null("Doors/Door1") as Door
	_check(server_swing != null and server_swing.state == 1 and swung == [["Door1", 1]],
		"the server swings a door a player opened and tells the raid once (%s)" % [swung])
	world.throw_grenade(Vector3(0, 40, 0), Vector3.ZERO)
	var server_nade := world.raid.get_children().filter(func(n: Node) -> bool: return n is Grenade)
	_check(server_nade.size() == 1 and server_nade[0].deals_damage, "a player's grenade flies in the server's raid, and does the damage there")
	# Hills (0.11.17): the ground rolls, the AI can still walk from a spawn to every AI spawn point over it, and
	# spawns and extracts stand on the ground (not floating over a hollow or buried in a hill).
	var blocks := world.raid.get_node("Level/Blocks") as BoxMap
	# 0.18.3 (owner: hitboxes didn't match the models; bushes stopped shots; barred windows were jumpable): boulders,
	# banks, crater rims and the train collide as drawn, every bush is walk-through, barred windows have their boxes.
	var solid_bushes := 0
	var crop_strips := 0
	for i in range(0, blocks.boxes.size(), BoxMap.STRIDE):
		var leafy: Color = blocks.colors[int(blocks.boxes[i + 8])]   # (0.28.7: the farm's crops are bushes too)
		if (leafy.is_equal_approx(BoxMap.BUSH_COLOUR) or leafy.is_equal_approx(BoxMap.CROP_COLOUR)) and int(blocks.boxes[i + 9]) in [1, 2]:
			solid_bushes += 1
		elif leafy.is_equal_approx(BoxMap.CROP_COLOUR):
			crop_strips += 1
	_check(blocks.shaped_indices.size() > 3000 and blocks.bar_boxes.size() >= 7 * 10 and solid_bushes == 0 and crop_strips >= 5,
		"the map collides as drawn (%d shaped triangles, %d barred windows, %d solid bushes, %d walk-through crop strips)"
		% [blocks.shaped_indices.size() / 3, blocks.bar_boxes.size() / 7, solid_bushes, crop_strips])
	# 0.19.8/0.19.9 (owner: "i cannot shoot through these cracks in the bus stop, stuff like this needs to be fixed"):
	# the station square's bus shelter lets shots through its missing pane and glass, not its kick plate, and still
	# stops people; car windows, gaps under tables and the like are the same (shot triangles inside people boxes).
	var shelter := Vector3(221.5 - 175.0, 0.0, 175.5 - 175.0 + 0.8)
	var shelter_space: PhysicsDirectSpaceState3D = world.raid.get_world_3d().direct_space_state
	var shelter_floor: float = shelter_space.intersect_ray(PhysicsRayQueryParameters3D.create(
		shelter + Vector3(0, 20, -2), shelter + Vector3(0, -20, -2), 1)).position.y
	var through := func(x: float, h: float, mask: int) -> bool:
		var a := Vector3(shelter.x + x, shelter_floor + h, shelter.z - 1.5)
		return shelter_space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3(0, 0, 3), mask)).is_empty()
	_check(through.call(1.0, 1.5, 1 | 4) and through.call(-1.0, 1.5, 1 | 4) and not through.call(1.0, 0.25, 1 | 4)
		and not through.call(1.0, 1.5, BoxMap.BARS_LAYER) and not through.call(-1.0, 1.5, BoxMap.BARS_LAYER),
		"the bus shelter: shots go through its missing pane and its glass, not its kick plate; people can't")
	# 0.23.3 (owner: "u can still go through broken windows, windows with blinds ... church windows"; "You cant walk
	# into most of the washrooms"): every window stops players (a church lancet here), a washroom door lets one in.
	var lancet := Vector3(-15.0, 1.922 + 2.5, -143.0)
	var lancet_ray := PhysicsRayQueryParameters3D.create(lancet + Vector3(-1, 0, 0), lancet + Vector3(1, 0, 0), BoxMap.PROPS_LAYER)
	var wc_walk := PhysicsShapeQueryParameters3D.new()
	wc_walk.shape = CapsuleShape3D.new()
	(wc_walk.shape as CapsuleShape3D).radius = 0.4
	wc_walk.collision_mask = 917   # (the player's)
	wc_walk.transform = Transform3D(Basis(), Vector3(31.075 - 0.6, -0.127 + 0.96, 93.05))
	wc_walk.motion = Vector3(1.1, 0, 0)
	_check(not shelter_space.intersect_ray(lancet_ray).is_empty() and blocks.prop_boxes.size() / 7 > 500
		and shelter_space.cast_motion(wc_walk)[0] > 0.99,
		"shut windows stop players (a church lancet; %d players-only boxes), a washroom door lets one in" % (blocks.prop_boxes.size() / 7))
	_check(blocks.shot_indices.size() / 3 > 50000 and blocks.bar_boxes.size() / 7 > 400,
		"see-through pieces: %d shot triangles inside %d people-only boxes" % [blocks.shot_indices.size() / 3, blocks.bar_boxes.size() / 7])
	# 0.19.4 (owner: a friend vaulted into a dirt bank and was stuck inside it): no vault ends inside a bank, from any
	# side of the one he was at, and someone inside one is found and has a free spot to be put on.
	var vaulter := CharacterBody3D.new()
	vaulter.collision_layer = 2
	world.raid.add_child(vaulter)
	await physics_frame
	var bank := Vector3(-18.95, 0.0, 83.62)
	var bank_space := vaulter.get_world_3d().direct_space_state
	var vaults := 0
	var into := 0
	for gx in range(-14, 15):
		for gz in range(-14, 15):
			var at := bank + Vector3(gx, 0.0, gz) * 0.5
			var ground_hit := bank_space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.DOWN * 40.0, 1))
			if ground_hit.is_empty() or BoxMap.inside_solid(vaulter, ground_hit.position + Vector3.UP * 0.3):
				continue
			vaulter.global_position = ground_hit.position
			for k in 8:
				var move := Vault.plan(vaulter, Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0)), 0.4, 1.8, 1.2, 0.7)
				if move.is_empty():
					continue
				vaults += 1
				var path: PackedVector3Array = move["path"]
				if [0.7, 0.85, 1.0].any(func(t: float) -> bool: return BoxMap.inside_solid(vaulter, Vault.position_at(path, t) + Vector3.UP * 0.6)):
					into += 1
	var bank_top := bank_space.intersect_ray(PhysicsRayQueryParameters3D.create(bank + Vector3.UP * 40.0, bank, 1))
	var buried: Vector3 = bank_top.position + Vector3.DOWN * 0.5
	var freed := BoxMap.free_spot(vaulter, buried, 0.4, 1.8)
	_check(into == 0 and BoxMap.inside_solid(vaulter, buried) and freed != buried
		and not BoxMap.inside_solid(vaulter, freed + Vector3.UP * 0.3),
		"no vault ends inside the dirt bank (%d vaults, %d inside); someone inside it gets a free spot" % [vaults, into])
	# Plain windows open again (0.25.33, owner picked "open plain windows too"; online you only jumped at them): you
	# vault in and out through one of the school's, while a cabin's cross-barred sash and an old house's boarded-up
	# window still stop you (tools/window_audit.gd decides which are plain).
	var window_vault := func(sill: Vector3, outward: Vector3, from_outside: bool) -> bool:
		var stand := sill + outward * (0.85 if from_outside else -0.85)
		var sill_floor := bank_space.intersect_ray(PhysicsRayQueryParameters3D.create(stand + Vector3.UP * 0.3, stand + Vector3.DOWN * 3.0, 1))
		if sill_floor.is_empty():
			return false
		vaulter.global_position = sill_floor.position
		var move := Vault.plan(vaulter, -outward if from_outside else outward, 0.4, 1.8, 1.2, 0.7)
		if move.is_empty() or not move["over"]:
			return false
		var end: Vector3 = (move["path"] as PackedVector3Array)[2]
		return (end - sill).dot(outward) * (-1.0 if from_outside else 1.0) > 0.3
	var shut_at := func(sill: Vector3, outward: Vector3) -> bool:
		var mid := sill + Vector3.UP * 0.6
		return not bank_space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + outward * 0.5, mid - outward * 0.5, BoxMap.PROPS_LAYER)).is_empty()
	var school_sill := Vector3(-142.0, 4.574, -101.0)
	var cabin_sill := Vector3(-75.15, 6.951, 123.0)
	var boarded_sill := Vector3(21.0, 0.873, 96.5)
	_check(window_vault.call(school_sill, Vector3(0, 0, 1), true) and window_vault.call(school_sill, Vector3(0, 0, 1), false)
		and not shut_at.call(school_sill, Vector3(0, 0, 1)),
		"a plain window (the school's) is open: vault in through it and back out")
	_check(shut_at.call(cabin_sill, Vector3(0, 0, 1)) and not window_vault.call(cabin_sill, Vector3(0, 0, 1), true)
		and shut_at.call(boarded_sill, Vector3(-1, 0, 0)) and not window_vault.call(boarded_sill, Vector3(-1, 0, 0), true),
		"a cabin's barred sash and a boarded-up window stay shut")
	vaulter.queue_free()
	var heights := blocks.terrain_heights
	var lowest := INF
	var highest := -INF
	for h in heights:
		lowest = minf(lowest, h)
		highest = maxf(highest, h)
	_check(highest - lowest > 8.0, "the ground has hills and hollows (%.1f m from lowest to highest)" % (highest - lowest))
	var stranded: Array[String] = []
	for marker: Node3D in spawner.get_children():
		query.target_position = marker.global_position
		var result := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(query, result)
		if result.path.is_empty() or result.path[result.path.size() - 1].distance_to(marker.global_position) > 1.5:
			stranded.append(String(marker.name))
	_check(stranded.is_empty(), "every AI spawn point can be walked to over the hills (%s)" % [stranded])
	var space: PhysicsDirectSpaceState3D = (world.raid as Node3D).get_world_3d().direct_space_state
	var off_ground: Array[Vector3] = []
	for spot in spots:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 3.0,
			spot + Vector3.DOWN * 3.0, 1))
		if hit.is_empty() or absf(hit.position.y - spot.y) > 0.3:
			off_ground.append(spot)
	_check(off_ground.is_empty(), "spawns and extracts stand on the ground (%s)" % [off_ground])
	# (0.40.76, owner: hitboxes "as pixel perfect as possible") you stand on the road that's drawn, not inside it
	var road_sunk := 0
	var road_tried := 0
	for i in range(0, blocks.road_points.size() - 1, 6):   # (left, right edge of every third section: its middle)
		var road_at: Vector3 = blocks.global_transform * blocks.road_points[i].lerp(blocks.road_points[i + 1], 0.4)
		var on_road: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(road_at + Vector3.UP * 0.3, road_at + Vector3.DOWN, 1))
		road_tried += 1
		if not on_road.is_empty() and road_at.y - on_road.position.y > 0.03:
			road_sunk += 1
	_check(road_tried > 100 and road_sunk == 0, "Frontlines' roads are solid where they're drawn (%d of %d spots sink in)" % [road_sunk, road_tried])
	# Scavs 2.0 zones: the raid starts with each zone's AI in it, they patrol only their zone, roamers anywhere.
	var ai := RaidScope.nodes(world.raid, &"enemies")
	var snipers := ai.filter(func(e: Node) -> bool: return (e as Scav).holds_position)
	var zoned := ai.filter(func(e: Node) -> bool: return (e as Scav).home_radius > 0.0 and not (e as Scav).holds_position)
	_check(ai.size() == start_ai + spawner.snipers + 4 and zoned.size() == start_ai - spawner.roamers + 4 and snipers.size() == 2,
		"the raid starts with %d AI, %d of them in zones, plus 2 snipers and the boss with 3 guards (%d, %d, %d)" % [start_ai, start_ai - spawner.roamers, ai.size(), zoned.size(), snipers.size()])
	var the_boss: Scav = spawner.boss_spawned
	var guards := ai.filter(func(e: Node) -> bool: return (e as Scav).leader == the_boss and the_boss != null)
	_check(the_boss != null and the_boss.net_kind == 3 and guards.size() == 3 and spawner.boss.zone == "TownHall"
		and Vector2(the_boss.global_position.x - the_boss.home_center.x, the_boss.global_position.z - the_boss.home_center.z).length() <= the_boss.home_radius + 3.0,
		"the boss and 3 guards start at the town hall (owner: every raid while testing)")
	# Snipers stand on their perches: high up (a roof or the hunting stand), on something solid.
	var perches := spawner.get_children().filter(func(m: Node) -> bool: return m.get_meta("perch", false))
	var bad_perches: Array[String] = []
	for perch: Marker3D in perches:
		var p := perch.global_position
		var roof: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 1.5, 1))
		if roof.is_empty() or p.y - roof.position.y > 0.6:
			bad_perches.append("%s: nothing under it" % perch.name)
	_check(perches.size() >= 4 and bad_perches.is_empty(), "%d sniper perches, each on a roof or stand (%s)" % [perches.size(), bad_perches])
	# Every AI spawn spot is on a floor with head room (0.12.38, owner: scavs spawned with their heads in the ceiling).
	var cramped: Array[String] = []
	for m in spawner.get_children():
		if not m is Marker3D or m.get_meta("perch", false):
			continue
		var p: Vector3 = (m as Marker3D).global_position
		var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 3.0, 1))
		var floor_y: float = (down.position as Vector3).y if not down.is_empty() else -INF
		var up: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, floor_y + 0.05, p.z), Vector3(p.x, floor_y + 2.2, p.z), 1))
		if p.y - floor_y > 0.4 or not up.is_empty():
			cramped.append("%s %.1f m up, ceiling %s" % [m.name, p.y - floor_y, "%.1f" % ((up.position as Vector3).y - floor_y) if not up.is_empty() else "ok"])
	_check(cramped.is_empty(), "every AI spawn spot is on a floor with head room (%s)" % [cramped])
	var strays := 0
	for e: Scav in zoned:
		if Vector2(e.global_position.x - e.home_center.x, e.global_position.z - e.home_center.z).length() > e.home_radius + 3.0:
			strays += 1
		for i in 4:
			var p := e._pick_patrol_point()
			# (Bon also stops just outside his building, up to 12 m past its edge: 0.12.36, owner)
			# (An indoor guard walks its building's rooms, and one can sit just past the zone's edge: a few steps round
			# it are fine. CI failed on that now and then, 0.21.1 and 0.21.3.)
			var by_room := e.indoor_rooms.any(func(r: Vector3) -> bool: return Vector2(p.x - r.x, p.z - r.z).length() < 3.5)
			if Vector2(p.x - e.home_center.x, p.z - e.home_center.z).length() > e.home_radius + (12.5 if e.outside_patrol > 0.0 else 4.0) \
					and not by_room:
				strays += 1
	_check(strays == 0, "zone AI spawn in their zone and pick patrol spots inside it (%d outside)" % strays)
	# The creek (0.11.20): real water in a dug channel (the bed under the surface), the AI can walk into it, and
	# anyone in it is wading (slower, owner).
	var water := blocks.water_points
	var mid := blocks.global_transform * water[water.size() / 2]
	var bed: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 3.0, mid + Vector3.DOWN * 3.0, 1))
	_check(water.size() > 20 and blocks.has_node("Water") and not bed.is_empty() and mid.y - bed.position.y > 0.4,
		"the creek is water over a dug bed (%.2f m deep)" % (mid.y - bed.position.y if not bed.is_empty() else 0.0))
	query.target_position = bed.get("position", mid)
	var to_creek := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, to_creek)
	_check(not to_creek.path.is_empty() and to_creek.path[to_creek.path.size() - 1].distance_to(bed.get("position", mid)) < 1.5,
		"the AI can walk into the creek")
	var wader: Node3D = RaidScope.nodes(world.raid, &"enemies")[0]
	wader.global_position = bed.get("position", mid) + Vector3.UP * 0.1
	wader._glide_frame = 0   # (a far AI mid LOD glide would slide itself back)
	for i in 4:
		await physics_frame
	_check(BoxMap.is_wading(wader), "an AI standing in the creek is wading")
	for enemy_node in RaidScope.nodes(world.raid, &"enemies"):
		enemy_node.queue_free()
	world.queue_free()
	await _frames(2)


func _pmc_kit_checks() -> void:
	# Kits (0.36.4, piece 5): what an AI PMC wears and carries, and what its body holds. The odds are proposals.
	var wears := {"armor_light": 0, "": 0, "armor_heavy": 0}
	var helmets := 0
	var packs := 0
	var matched := true
	for i in 300:
		var bot := (load(PMC_AI_SCENE) as PackedScene).instantiate() as Scav
		bot.puppet = false
		main.add_child(bot)
		wears[bot.armor] += 1
		helmets += 1 if bot.helmet != "" else 0
		packs += 1 if bot.pack != "" else 0
		var hat := String((bot.model as PixelModel).outfit["Hat"])
		matched = matched and (hat.begins_with("helmet") == (bot.helmet != ""))
		bot.queue_free()
	_check(wears["armor_light"] > wears[""] and wears[""] > 0 and wears["armor_heavy"] > 0 and wears["armor_light"] > wears["armor_heavy"],
		"AI PMCs wear light armor most of the time, sometimes none or heavy (%s)" % [wears])
	# (0.41.2: the odds over fixed ids. The 300 above have ids in a row, whose rolls go together, so their share swings a lot.)
	var hatted := 0
	for i in 3000:
		hatted += 1 if AILoadouts.pmc_helmet(i * 7919 + 13) != "" else 0
	_check(helmets > 0 and helmets < 300 and hatted > 1500 and hatted < 1770,
		"about half of AI PMCs wear a helmet (0.39.29 kit levels: %d of 3000)" % hatted)
	_check(packs > 190 and packs < 260, "about 3 in 4 AI PMCs carry a backpack (0.39.29 kit levels: %d of 300)" % packs)
	_check(matched, "an AI PMC's hat matches its helmet")
	_check(AILoadouts.pmc_helmet(1234) == AILoadouts.pmc_helmet(1234), "a bot's helmet is decided by its id alone")
	# Its body: the gun, its worn gear, rounds, meds, 1-3 rolled items, a backpack sometimes, and its dog tag.
	var rounds_ok := true
	var gun_ok := true
	var worn_ok := true
	for i in 20:
		var bot := (load(PMC_AI_SCENE) as PackedScene).instantiate() as Scav
		bot.puppet = false
		bot.bot_name = "Koda_77"
		main.add_child(bot)
		bot.global_position = Vector3(0, 0.1, 60)
		await physics_frame
		var gun := bot.carried_gun
		bot.health.take_damage(500)
		await physics_frame
		var bag: LootContainer = null
		for node in main.get_children():
			if node is LootContainer and node.global_position.distance_to(Vector3(0, 0.1, 60)) < 3.0:
				bag = node
		if bag == null:
			gun_ok = false
			continue
		var all: Array = bag.grid.stacks.duplicate()
		for slot: String in bag.gear:
			all.append_array(bag.gear[slot].stacks)
		var ids := all.map(func(st: ItemStack) -> String: return st.id)
		for st: ItemStack in all:
			if st.id == gun:
				worn_ok = worn_ok and st.condition() >= 0.39
		gun_ok = gun_ok and ids.has(gun) and ids.has("player_tag") and ids.has("bandage")
		var ammo: String = ItemDB.ITEMS[gun].get("ammo", "")
		rounds_ok = rounds_ok and (ammo == "" or ids.has(ammo))
		bag.queue_free()
	_check(gun_ok, "an AI PMC's body holds its gun, bandages and its dog tag")
	_check(rounds_ok, "an AI PMC's body holds rounds for its gun")
	_check(worn_ok, "an AI PMC's gun comes off worn 40-100%")
	_check(AILoadouts.TABLES["pmc"].has("pistol") and ItemDB.LOOT_TABLES.has("pmc"), "AI PMCs use the pmc gun table and the pmc loot table")


func _section_pmc_ai() -> void:
	# AI PMCs (0.36.1, piece 2 of the owner's AI PMC plan): the player model on the shared AI brain, net kind 4.
	# Owner's picks: hit chance 70% close, 35% at 28 m, 20% far, 100 HP, always alone, silent, never uses up the
	# fight tickets scavs and Raiders share. Only new settings; every other AI keeps its own (behaviour LOCKED).
	var a := _spawn(PMC_AI_SCENE, Vector3(30, 0.1, 30)) as Scav
	var b := _spawn(PMC_AI_SCENE, Vector3(-30, 0.1, 30)) as Scav
	var scav := _spawn(SCAV_SCENE, Vector3(30, 0.1, -30)) as Scav
	await physics_frame
	_check(NetRaid.ENEMY_SCENES[6].resource_path == PMC_AI_SCENE and a.net_kind == 6, "AI PMCs are net kind 6 (the seventh puppet scene)")
	_check(a.health.max_health == 100, "an AI PMC has 100 HP")
	# (0.39.14, owner: "not taking proper cover (like cover over a tree)") Cover must hide an AI PMC's head and both
	# shoulders: a thin post hides a scav's chest (its cover), not a bot. Bots shoot on cover runs; scavs don't.
	var post := StaticBody3D.new()
	var post_shape := CollisionShape3D.new()
	post_shape.shape = BoxShape3D.new()
	(post_shape.shape as BoxShape3D).size = Vector3(0.3, 4.0, 0.3)
	post.add_child(post_shape)
	root.add_child(post)
	post.global_position = Vector3(500, 300, 500)
	await physics_frame
	var post_space := (a as Node3D).get_world_3d().direct_space_state
	var post_eyes := Vector3(500, 301.6, 490)
	var behind := Vector3(500, 298.0, 501)
	_check(scav._hides_at(post_space, post_eyes, behind) == 2 and a._hides_at(post_space, post_eyes, behind) == 0,
		"a thin post is cover for a scav (%d) but not for an AI PMC (%d)" % [scav._hides_at(post_space, post_eyes, behind), a._hides_at(post_space, post_eyes, behind)])
	(post_shape.shape as BoxShape3D).size = Vector3(2.0, 4.0, 0.3)
	await physics_frame
	await physics_frame
	_check(a._hides_at(post_space, post_eyes, behind) == 2, "a wall is cover for an AI PMC")
	post.queue_free()
	_check(a._fires_on_cover_runs() and not scav._fires_on_cover_runs(), "AI PMCs shoot on their way to cover, scavs don't")
	var ref := (load(PMC_AI_SCENE) as PackedScene).instantiate() as Scav
	_check(is_equal_approx(ref.accuracy_near, 0.85) and is_equal_approx(ref.accuracy_far, 0.5) and is_equal_approx(ref.accuracy_long, 0.3)
		and is_equal_approx(ref.skill_spread, 0.1), "AI PMC hit chance 85/50/30, each one +/- 10%")
	ref.free()
	var spread_ok := true
	for bot: Scav in [a, b]:
		# (its character's recoil and spread change its hit chances too, 0.38.8: taken out here, checked below)
		var m := Characters.multipliers((bot as PmcAI).character["state"], (bot as PmcAI).character["id"])
		var near := 0.85 / (float(m.get("recoil", 1.0)) * float(m.get("hip_spread", 1.0)))
		var aimed := 1.0 / (float(m.get("recoil", 1.0)) * float(m.get("aim_spread", 1.0)))
		var skill := bot.accuracy_far / (0.5 * aimed)
		spread_ok = spread_ok and skill >= 0.899 and skill <= 1.101 and is_equal_approx(bot.accuracy_near, minf(minf(near, 1.0) * skill, 1.0)) \
			and is_equal_approx(bot.accuracy_long, 0.3 * aimed * skill)
	_check(spread_ok, "each AI PMC rolls one skill for all its hit chances (%.3f, %.3f)" % [a.accuracy_near, b.accuracy_near])
	_check(String(a.faction).begins_with("pmc_") and a.faction != b.faction, "every AI PMC is its own side (always alone)")
	_check(not scav.loner and scav.uses_fight_budget and not scav.silent and not scav.operator_look and scav.skill_spread == 0.0
		and scav.faction == &"scav", "scavs keep their settings")
	# Looks like a player: one of the wardrobe's ready-made outfits; online the server's id picks which.
	var looks: Array = Operators.LIST.map(func(e: Dictionary) -> Dictionary: return e["look"])
	_check(looks.has((a.model as PixelModel).outfit), "an AI PMC wears a player outfit")
	a.pick_look(7)
	var first_look: Dictionary = (a.model as PixelModel).outfit
	a.pick_look(7)
	_check(looks.has(first_look) and (a.model as PixelModel).outfit == first_look, "the same id gives the same outfit on every screen")
	var puppet := (load(PMC_AI_SCENE) as PackedScene).instantiate() as Scav
	puppet.puppet = true
	main.add_child(puppet)
	puppet.pick_look(-3)
	var puppet_look: Dictionary = (puppet.model as PixelModel).outfit
	puppet.pick_look(-3)
	_check(looks.has(puppet_look) and (puppet.model as PixelModel).outfit == puppet_look
		and puppet.faction == &"pmc_%d" % puppet.get_instance_id(), "a puppet AI PMC takes its outfit from the id")
	puppet.queue_free()
	await _pmc_character_checks()
	await _pmc_kit_checks()
	# Silent: no callouts, no chatter.
	var said := []
	a.barked.connect(func(kind: String) -> void: said.append(kind))
	a._bark_left = 0.0
	a._bark("spotted")
	a._chatter("idle")
	_check(said.is_empty(), "AI PMCs never say anything")
	# Alone: a bot's call for help reaches nobody, not even another bot right beside it.
	b.global_position = a.global_position + Vector3(3, 0, 0)
	await physics_frame
	_check(not a._call_for_help(a.global_position + Vector3(0, 0, -20)) and b.state == Scav.State.IDLE, "an AI PMC calls nobody for help")
	# Leaves the fight budget alone: with a fight's tickets used up, a scav waits on alert but a bot still goes.
	FightBudget.reset(a)
	var fight := a.global_position + Vector3(0, 0, -15)
	for i in FightBudget.BUDGET:
		FightBudget.take(a, fight)
	a.curious = true
	a.hear_noise(fight, 25.0, true)
	scav.global_position = fight + Vector3(0, 0, -10)
	await physics_frame
	scav.hear_noise(fight, 25.0, true)
	_check(a.state in [Scav.State.ALERT, Scav.State.INVESTIGATE] and scav.state == Scav.State.SEARCH and FightBudget.used(a, fight) == FightBudget.BUDGET,
		"AI PMCs don't take fight tickets (bot %s, scav %s)" % [Scav.State.keys()[a.state], Scav.State.keys()[scav.state]])
	FightBudget.reset(a)
	for node: Node in [a, b, scav]:
		node.queue_free()
	await physics_frame


## AI PMCs are the six characters (0.38.8, owner 2026-11-20; levels 5-15, owner's pick 2026-11-21).
func _pmc_character_checks() -> void:
	var seen := {}
	var levels_ok := true
	var points_ok := true
	for seed_value in 300:
		var pick := Characters.ai_pick(seed_value * 7919 + 13)
		seen[pick["id"]] = true
		var lv: int = pick["level"]
		levels_ok = levels_ok and lv >= 5 and lv <= 15 and Characters.level(pick["state"], pick["id"]) == lv \
			and (Characters.SKINS[pick["id"]] as Array).has(pick["skin"])
		points_ok = points_ok and Characters.points_earned(pick["state"]) == lv \
			and Characters.points_left(pick["state"], pick["id"]) == 0
	_check(seen.size() == 6, "AI PMCs come as all six characters (%s)" % str(seen.keys()))
	_check(levels_ok, "an AI PMC is level 5-15, in one of its character's skins")
	_check(points_ok, "an AI PMC has spent its level points (1 per level, like a player)")
	_check(Characters.ai_pick(4242) == Characters.ai_pick(4242), "the same id gives the same character, skin and level on every screen")
	# Its traits on the AI's numbers.
	var ref := (load(PMC_AI_SCENE) as PackedScene).instantiate() as PmcAI
	var bot := _spawn(PMC_AI_SCENE, Vector3(40, 0.1, -40)) as PmcAI
	await physics_frame
	var m := Characters.multipliers(bot.character["state"], bot.character["id"])
	var f := func(stat: String) -> float: return float(m.get(stat, 1.0))
	_check(bot.character_seed == bot.get_instance_id() and is_equal_approx(bot.move_speed, ref.move_speed * f.call("move") * f.call("sprint"))
		and is_equal_approx(bot.hearing_mult, ref.hearing_mult * f.call("hearing")) and is_equal_approx(bot.heal_time, ref.heal_time * f.call("heal_time"))
		and is_equal_approx(bot.aim_time, ref.aim_time * f.call("ads")) and is_equal_approx(bot.search_mult, f.call("search"))
		and is_equal_approx(bot.footstep_range, Scav.STEP_HEAR_RANGE * f.call("steps")),
		"an AI PMC moves, hears, heals, aims, searches and makes noise as its character (%s level %d)" % [bot.character["id"], bot.character["level"]])
	# A KORR searches faster, a VEGA's steps carry less far, a SABLE hears further (a character's real numbers).
	var korr := ref.duplicate() as PmcAI
	korr.apply_character(Characters.multipliers({"chars": {"korr": {"xp": 0, "lvl_points": 0, "exp_points": 0, "spent": {}}}}, "korr"))
	_check(korr.search_mult < 1.0 and korr.accuracy_far < ref.accuracy_far and korr.accuracy_near > ref.accuracy_near, "KORR: faster searches and hip-fire, worse aimed shots")
	korr.free()
	bot.queue_free()
	# A puppet wears the server AI's character: its model, all in that skin, and no operator outfit on top.
	var who := Characters.ai_pick(-3)
	var puppet := ref
	puppet.puppet = true
	puppet.dress_as_character(-3)
	main.add_child(puppet)
	puppet.pick_look(-3)
	var outfit: Dictionary = (puppet.model as PixelModel).outfit
	_check(puppet.character["id"] == who["id"] and not outfit.is_empty() and outfit.values().all(func(v: Variant) -> bool: return v == who["skin"])
		and puppet.model.get_node_or_null("Gun/Muzzle") != null and puppet.muzzle != null,
		"a puppet AI PMC is the server AI's character (%s, %s)" % [who["id"], who["skin"]])
	puppet.queue_free()
	await physics_frame


## A test AI PMC that can't see anyone (the test map is small: it would spot the player and fight).
func _blind_bot(pos: Vector3) -> PmcAI:
	var bot := _spawn(PMC_AI_SCENE, pos) as PmcAI
	bot.sight_range = 0.5
	return bot


## A loot container for the AI PMC checks (`place`: its building, `table`: its loot table).
func _plan_box(pos: Vector3, place: String, table := "crate", locked := false) -> LootContainer:
	var box := LootContainer.new()
	box.loot_table = table
	box.set_meta("place", place)
	if locked:
		box.set_meta("locked", true)
	main.add_child(box)
	box.global_position = pos
	return box


## 0.41.34 (owner): with you in range it only goes to cover it's almost at; otherwise it shoots on the move. Cover that
## stopped hiding it is no cover.
func _check_near_cover() -> void:
	player.teleport_to(START_SPOT)
	var shooter := _spawn(RAIDER_SCENE, player.global_position + Vector3(0, 0, 25)) as Scav
	_face_player(shooter)
	shooter.shot_damage = 0
	await physics_frame
	shooter._target = player
	shooter._can_see = true
	shooter._set_state(Scav.State.ENGAGE)
	shooter._opening = false
	shooter.chase_range = 0.0
	shooter.flank_chance = 0.0
	var far_wall := _block(shooter.global_position + Vector3(8.0, 1.5, 1.0), Vector3(3, 3, 0.4))
	await physics_frame
	shooter._try_take_cover()
	_check(shooter._cover_phase == Scav.Cover.NONE, "a wall 8 m off: it doesn't run for it with you in range")
	var shots := [0]
	shooter.fired.connect(func(_end: Vector3) -> void: shots[0] += 1)
	shooter._stood_last = true
	shooter.health.current = int(shooter.health.max_health * 0.3)
	shooter.heals = 0
	var from := shooter.global_position
	var went := 0.0
	for i in 60 * 5:
		await physics_frame
		went = maxf(went, shooter.global_position.distance_to(from))
	_check(shots[0] > 3 and went > 1.5, "badly hurt with no cover near, it keeps shooting on the move (%d shots, %.1f m)" % [shots[0], went])
	far_wall.queue_free()
	var near_wall := _block(shooter.global_position + Vector3(0, 1.5, -1.5), Vector3(4, 3, 0.4))
	await physics_frame
	shooter._cover_phase = Scav.Cover.NONE
	shooter._cover_point = shooter.global_position
	_check(shooter._cover_still_hides(), "cover beside it hides it")
	near_wall.queue_free()
	await physics_frame
	await physics_frame
	_check(not shooter._cover_still_hides(), "...and it notices when that spot is in your view")
	shooter._cover_phase = Scav.Cover.HOLDING
	shooter._cover_low = false
	shooter._cover_hold_left = 5.0
	await _frames(60)
	_check(shooter._cover_phase != Scav.Cover.HOLDING, "seen where it's holding, it fights instead of sitting it out")
	shooter.queue_free()
	await physics_frame


## 0.41.34 (owner: "pushed by like 3 people back to back to back"): they come at you one at a time, with a gap.
func _check_push_turns() -> void:
	PushTurns.reset(player)
	var men: Array[Scav] = []
	for x: float in [-3.0, 0.0, 3.0]:
		var man := _spawn(RAIDER_SCENE, player.global_position + Vector3(x, 0, 20)) as Scav
		man._target = player
		men.append(man)
	var boss := _spawn(BOSS_SCENE, player.global_position + Vector3(6, 0, 20)) as Scav
	boss._target = player
	for man: Scav in men + [boss]:
		man.set_physics_process(false)   # (asked only: nobody shoots at you)
	_check(men.all(func(m: Scav) -> bool: return m._can_chase(20.0)), "nobody pushing: any of them may")
	men[0]._take_turn()
	_check(men[0]._can_chase(20.0) and not men[1]._can_chase(20.0) and not men[2]._can_chase(20.0), "one coming at you: the others hold")
	_check(boss._can_chase(20.0), "...but a boss doesn't wait his turn")
	men[0]._target = null   # (its push is over)
	await _frames(int(60 * (PushTurns.GAP.x - 0.5)))
	_check(not men[1]._can_chase(20.0), "a breather before the next one")
	await _frames(int(60 * (PushTurns.GAP.y - PushTurns.GAP.x + 1.0)))
	_check(men[1]._can_chase(20.0) and men[2]._can_chase(20.0), "...then the next one may")
	men[2]._take_turn()
	_check(not men[1]._can_chase(20.0), "...one of them")
	for man in men:
		man.queue_free()
	boss.queue_free()
	PushTurns.reset(player)
	await physics_frame


func _section_ai_cleanup() -> void:
	# The 0.40.28 AI bug fixes: each restores what the AI was meant to do (no behaviour or numbers changed).
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	var spot := player.global_position + Vector3(0, 0, 25)
	var scav := _spawn(SCAV_SCENE, spot) as Scav
	_face_player(scav)
	await physics_frame
	scav._target = player
	scav._set_state(Scav.State.ENGAGE)
	# A bash wound up, then cut off when it loses sight: dropped, so it can still patch up later.
	scav._windup_left = scav.melee_windup * 0.5
	scav._fight(0.016, false, player.global_position - scav.global_position, 25.0)
	_check(scav._windup_left <= 0.0, "a bash cut off by losing sight is dropped, not frozen (%.2f left)" % scav._windup_left)
	scav._windup_left = scav.melee_windup * 0.5
	scav._set_state(Scav.State.IDLE)
	_check(scav._windup_left <= 0.0, "...and when whoever it was bashing is gone")
	scav._set_state(Scav.State.ENGAGE)
	# A heal throws away pinning-down time left over, so it doesn't fire at an old spot afterwards.
	scav._suppress_left = 2.0
	scav._start_heal()
	_check(scav._suppress_left <= 0.0, "a heal drops leftover suppressing time")
	scav._cover_phase = Scav.Cover.NONE
	# No pinning down a spot behind a wall: its bursts would only hit the wall.
	var wall := _block(scav.global_position + Vector3(0, 1.5, -2.0), Vector3(6.0, 3.0, 0.4))
	await physics_frame
	scav._may_suppress = true
	scav._lost_sight_time = 0.0
	scav._last_seen = player.global_position
	scav._suppress_at = player.global_position
	_check(not scav._has_line_to(player.global_position + Vector3(0, 1.1, 0)) and not scav._try_suppress(),
		"it doesn't start suppressing a spot it has no line to")
	wall.queue_free()
	# A spot right overhead isn't reached by standing under it.
	_check(not scav._arrived(scav.global_position + Vector3(0, 3.0, 0)) and scav._arrived(scav.global_position + Vector3(0.5, 0.3, 0)),
		"a spot a floor up doesn't count as reached from below")
	# A partner whose leader died starts its own patrol instead of walking the last leg it never set.
	var lead := _spawn(SCAV_SCENE, spot + Vector3(3, 0, 0)) as Scav
	var mate := _spawn(SCAV_SCENE, spot + Vector3(5, 0, 0)) as Scav
	await physics_frame
	mate.follow(lead)
	mate._wander(0.016)
	lead.state = Scav.State.DEAD
	mate._wander_point = Vector3.ZERO   # (the leg it never walked: the map's middle)
	mate._wander_dir = Vector3.FORWARD
	mate._wander(0.016)
	_check(mate._wander_point != Vector3.ZERO or mate._wander_dir == Vector3.ZERO,
		"a partner whose leader died picks its own patrol (not the map's middle)")
	# A far noise: long enough to walk there, and a second noise starts the clock again.
	scav._set_state(Scav.State.IDLE)
	scav.hearing_mult = 10.0
	scav.hear_noise(scav.global_position + Vector3(60, 0, 0), 30.0)
	_check(scav._investigate_limit > 15.0, "a far noise gives it time to get there (%.0f s)" % scav._investigate_limit)
	scav._state_time = 10.0
	scav.hear_noise(scav.global_position + Vector3(5, 0, 0), 30.0)
	_check(scav._state_time == 0.0, "a fresh noise while checking one restarts the check")
	for node in [scav, lead, mate]:
		node.queue_free()
	# A sniper that lost you looks out slowly over the area, not spinning on the spot.
	var sniper := _spawn(SNIPER_SCENE, spot) as Scav
	await physics_frame
	sniper._set_state(Scav.State.SEARCH)
	sniper._start_hunt()
	var turned := 0.0
	var yaw := sniper.rotation.y
	for i in 60 * 3:
		await physics_frame
		turned += absf(angle_difference(yaw, sniper.rotation.y))
		yaw = sniper.rotation.y
	_check(turned < 1.5, "a sniper searching doesn't spin on the spot (%.1f rad in 3 s)" % turned)
	sniper.queue_free()
	# 0.40.35 (owner picked part B): a cover run with you in view and the cover far off fires back on the way.
	var runner := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 25)) as Scav
	_face_player(runner)
	runner.shot_damage = 0
	var run_shots := [0]
	runner.fired.connect(func(_end: Vector3) -> void:
		if runner._cover_phase == Scav.Cover.MOVING:
			run_shots[0] += 1)
	await physics_frame
	runner._target = player
	runner._set_state(Scav.State.ENGAGE)
	runner._opening = false
	runner.run_fire = 0.0   # (one of the runs it doesn't pick for bursts)
	runner._try_take_cover()   # (resets the run's checks)
	runner.tactic = Scav.Tactic.COVER
	runner._cover_point = runner.global_position + Vector3(25, 0, 10)
	runner._cover_phase = Scav.Cover.MOVING
	runner._note_move_start()
	var run_wall := _block(runner._cover_point + Vector3(-1.0, 1.5, -1.5), Vector3(6, 3, 0.4))   # (something to hide behind there)
	await _frames(60 * 2)
	_check(runner._run_and_gun and run_shots[0] > 0,
		"a cover run with the cover far off and you in view fires back on the way (%d shots)" % run_shots[0])
	# Holding in cover and you walk right up: it fights instead of waiting out the hold.
	runner._cover_phase = Scav.Cover.HOLDING
	runner._cover_hold_left = 5.0
	player.teleport_to(runner.global_position + Vector3(0, 0, -6))
	await _frames(12)
	_check(runner._cover_phase != Scav.Cover.HOLDING, "holding in cover, it fights when you walk up close")
	runner.queue_free()
	run_wall.queue_free()
	# 0.40.54 (owner: Raijin stood there taking shots from high up): a boss shot from farther than he spots people
	# (60 m) but inside his gun's range (80 m) sees the shooter and fires back. Unaware, he still doesn't notice you there.
	var floor_far := _block(player.global_position + Vector3(0, 11.5, 70), Vector3(8, 1, 8))   # (up over the yard's wall)
	var sniped := _spawn("res://scenes/boss.tscn", player.global_position + Vector3(0, 12.1, 70)) as Scav
	_face_player(sniped)
	sniped.shot_damage = 0
	var back_shots := [0]
	sniped.fired.connect(func(_end: Vector3) -> void: back_shots[0] += 1)
	sniped._wander_time = 99.0
	await _frames(20)
	_check(not sniped._can_see and sniped.state == Scav.State.IDLE, "an unaware boss doesn't notice you 70 m off")
	sniped.health.take_damage(1, player.global_position)
	await _frames(60 * 3)
	_check(back_shots[0] > 0, "a boss shot from 70 m fires back (%d shots)" % back_shots[0])
	sniped.queue_free()
	floor_far.queue_free()
	# 0.40.57 (owner picked it): shot from beyond his gun's range he runs at you and fires; if he can't get closer (here:
	# it's out of his area) he gets out of your sight. (Short ranges, so it fits in the yard.)
	for can_come: bool in [true, false]:
		var boss := _spawn("res://scenes/boss.tscn", player.global_position + Vector3(0, 0, 25)) as Scav
		_face_player(boss)
		boss.shot_damage = 0
		boss.sight_range = 16.0
		boss.shoot_range = 20.0
		boss.guard_leash = 0.0
		boss._wander_time = 99.0
		if not can_come:
			boss.home_center = boss.global_position + Vector3(0, 0, 3)
			boss.home_radius = 2.0
			boss.leash = 4.0
			boss.stays_home = true
		var hide_wall := _block(boss.global_position + Vector3(4, 1.5, -0.6), Vector3(5, 3, 0.6))
		var fired_back := [0]
		boss.fired.connect(func(_end: Vector3) -> void: fired_back[0] += 1)
		await _frames(12)
		for i in 8:
			boss.health.take_damage(1, player.global_position)
			await _frames(30)
		if can_come:
			_check(fired_back[0] > 0 and boss.global_position.distance_to(player.global_position) < 20.0,
				"a boss sniped from out of his range runs at you and fires (%d shots, %.0f m off)" % [fired_back[0], boss.global_position.distance_to(player.global_position)])
		else:
			var hidden := boss.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(player.eye_position(), boss.eye_position(), 1))
			_check(not hidden.is_empty(), "...and one that can't get closer gets out of your sight")
		boss.queue_free()
		hide_wall.queue_free()
		await physics_frame
	# 0.40.50 (owner): on the runs `run_fire` picks it fires short bursts, running properly in between, short runs too.
	player.teleport_to(player.global_position + Vector3(0, 0, -4))
	var burster := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 22)) as Scav
	_face_player(burster)
	burster.shot_damage = 0
	burster.run_fire = 1.0
	var burst_shots := [0]
	burster.fired.connect(func(_end: Vector3) -> void:
		if burster._cover_phase == Scav.Cover.MOVING:
			burst_shots[0] += 1)
	await physics_frame
	burster._target = player
	burster._set_state(Scav.State.ENGAGE)
	burster._opening = false
	await _frames(12)   # (it has seen you: a run that starts unseen stops to fight instead)
	burster._try_take_cover()
	burster.tactic = Scav.Tactic.COVER
	burster._cover_point = burster.global_position + Vector3(5.5, 0, 2)
	burster._cover_phase = Scav.Cover.MOVING
	burster._note_move_start()
	var burst_wall := _block(burster._cover_point + Vector3(0, 1.5, -1.2), Vector3(3, 3, 0.4))
	var ran_facing_away := 0
	for i in 60 * 3:
		await physics_frame
		if burster._cover_phase != Scav.Cover.MOVING:
			break
		if not burster._run_and_gun and burster.velocity.length() > 1.0 \
				and (-burster.global_basis.z).dot(burster.velocity.normalized()) > 0.8:
			ran_facing_away += 1
	_check(burst_shots[0] > 0 and burst_shots[0] <= 10, "a short cover run fires quick bursts too (%d shots)" % burst_shots[0])
	_check(ran_facing_away > 10, "...and faces where it runs in between (%d frames)" % ran_facing_away)
	burster.queue_free()
	burst_wall.queue_free()
	player.teleport_to(START_SPOT)
	await _check_near_cover()
	await _check_push_turns()
	# Looking round a spot: a sweep either side with pauses, never a full spin.
	var looker := _spawn(SCAV_SCENE, START_SPOT + Vector3(0, 0, 60)) as Scav
	await physics_frame
	looker.sight_range = 0.5
	looker._set_state(Scav.State.SEARCH)
	looker.search_time = 99.0
	var start_yaw := looker.rotation.y
	var widest := 0.0
	for i in 60 * 6:
		await physics_frame
		widest = maxf(widest, absf(angle_difference(start_yaw, looker.rotation.y)))
	_check(widest > 0.4 and widest < 1.4, "searching, it looks round either side, no 360 spin (widest %.2f rad)" % widest)
	looker.queue_free()


func _section_pmc_routes() -> void:
	# AI PMC routes (0.39.29, owner 2026-11-23): a bot takes a route starting near it, walks its turns, loots its stops
	# in order and then leaves; in a fight with AI it doesn't chase more than CHASE_LEASH m from where the fight began.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	Scav.lod_enabled = false
	player.teleport_to(Vector3(-35, 0.1, -35))
	var shelved: Array[Node] = []
	for c in RaidScope.nodes(main, &"loot_containers"):
		if not c.has_meta("locked"):
			c.set_meta("locked", true)
			shelved.append(c)
	var boxes: Array[Node] = [_plan_box(Vector3(20, 0, 5), "RouteA"), _plan_box(Vector3(-20, 0, 5), "RouteB")]
	PmcAI.reset_places(main)
	PmcRoutes.test_routes = [
		{"name": "far", "points": [[200, 200], [-20, 5, "RouteB"]], "extract": "Nope"},
		{"name": "near", "points": [[0, 0], [10, 10], [20, 5, "RouteA"], [0, 20]], "extract": "Nope"},
	]
	var bot := _spawn(PMC_AI_SCENE, Vector3(0, 0.1, 0)) as PmcAI
	await physics_frame
	bot._pick_route()
	_check(String(bot.route.get("name", "")) == "near" and bot._route_stops.size() == 3 and (bot._route_stops[1] as Dictionary).has("place"),
		"a bot takes the route that starts near it: 3 stops, the 2nd a loot stop (%s, %d)" % [bot.route.get("name", ""), bot._route_stops.size()])
	_check(bot._route_next() and bot.plan == PmcAI.Plan.TRAVEL and bot._place_container == null,
		"its first leg is the route's first turn")
	bot.global_position = Vector3(10, 0.1, 10)
	bot._set_plan(PmcAI.Plan.HOLD)
	_check(bot._route_next() and bot._route_i == 1 and is_instance_valid(bot._place_container) and bot._place_container == boxes[0],
		"at the turn, it heads for the loot stop's container")
	bot._searches_left = 0
	bot.global_position = Vector3(20, 0.1, 6)
	_check(bot._route_next() and bot._route_i == 2 and bot._place_container == null, "searched: on to the next turn")
	bot.global_position = Vector3(0, 0.1, 20)
	_check(bot._route_next() and bot.route.get("name", "") == "far" and bot._place_container == boxes[1] and not bot.wants_to_leave(),
		"route done before its leave time: it goes on along another one (%s)" % bot.route.get("name", ""))
	bot._age = bot.leave_at + 1.0
	_check(not bot._route_next() and bot.route.is_empty() and bot.wants_to_leave(),
		"time to leave and its route's extract isn't there: it leaves by the nearest one")
	bot._age = 0.0
	# The chase leash: against an AI it stays within CHASE_LEASH m of where the fight began; against a player, no leash.
	var scav := _spawn(SCAV_SCENE, Vector3(0, 0.1, -40)) as Scav
	await physics_frame
	bot._fight_at = bot.global_position
	bot._target = scav
	var far := bot._fight_at + Vector3(0, 0, -30)
	_check(bot._strays_from_guards(far) and not bot._strays_from_guards(bot._fight_at + Vector3(0, 0, -10)),
		"in a fight with a scav it won't go 30 m off to chase, 10 m is fine")
	# (0.40.56, owner) an AI it can't chase, out of sight a while: on with its raid. A player: it keeps after them.
	bot._last_seen = far
	bot._set_state(Scav.State.ENGAGE)
	bot._lost_sight_time = PmcAI.MOVE_ON + 1.0
	bot._wait_for_target(0.016)
	var moved_on: bool = bot.state == Scav.State.IDLE
	bot._target = player
	_check(not bot._strays_from_guards(far), "against a player: no leash")
	_check(moved_on and not bot._gives_up_foe(), "it moves on from an AI it can't chase, not from a player")
	# (0.40.56, owner) it stays away from every boss: Bon, Riptide's three and the foot of Volt's tower.
	var spawner := EnemySpawner.new()
	spawner.name = "EnemySpawner"
	spawner.process_mode = Node.PROCESS_MODE_DISABLED
	spawner.zones = [{"name": "A", "center": Vector3(5, 0, 5), "radius": 9.0}, {"name": "B", "center": Vector3(50, -6, 5), "radius": 40.0}]
	spawner.boss = {"zone": "A"}
	spawner.bosses = [{"zone": "B"}, {"perches": true}]
	var perch := Marker3D.new()
	perch.set_meta("volt_spot", true)
	spawner.add_child(perch)
	main.add_child(spawner)
	var areas := PmcAI._boss_areas(main)
	_check(areas.size() == 3 and areas[1]["radius"] == 40.0 and areas[2]["radius"] == PmcAI.TOWER_RADIUS,
		"AI PMCs stay out of every boss's place (%s)" % [areas])
	spawner.free()
	PmcRoutes.test_routes = []
	# 0.41.1 (owner: starts "too close"): on Riptide and the Park the starts are 100 m apart or more, and each has routes
	# of its own to an extract the AI can walk to, open from the start (the Park's flume is a swim).
	for m in [1, 2]:
		var map := (load(String(RaidMap.MAPS[m][1])) as PackedScene).instantiate()
		var its_name := String(map.get_meta("map_name"))
		var its_routes := PmcRoutes.for_map(its_name)
		var starts: Array = map.get_node("PlayerSpawns").get_children()
		var closest_pair := INF
		var fewest := 99
		for one: Node3D in starts:
			for other: Node3D in starts:
				if other != one:
					closest_pair = minf(closest_pair, Vector2(one.position.x - other.position.x, one.position.z - other.position.z).length())
			fewest = mini(fewest, its_routes.filter(func(r: Dictionary) -> bool:
				return Vector2(r["points"][0][0], r["points"][0][1]).distance_to(Vector2(one.position.x, one.position.z)) < 5.0).size())
		_check(closest_pair >= 100.0 and fewest >= 2, "%s's starts: closest two %.0f m apart, at least %d routes from each" % [its_name, closest_pair, fewest])
		_check(its_routes.all(func(r: Dictionary) -> bool:
			return r["extract"] not in ["FlumeOut", "BowBoat", "Lifeboat", "SubBay", "Monorail"] and map.has_node("Extracts/" + String(r["extract"]))),
			"%s's routes end at extracts the AI can walk to" % its_name)
		map.free()
	bot.free()
	scav.free()
	for b in boxes:
		b.free()
	for c in shelved:
		c.remove_meta("locked")
	PmcAI.reset_places(main)
	Scav.lod_enabled = true


func _section_pmc_ears() -> void:
	# AI PMCs' sharp ears (0.39.21, owner approved 2026-11-22): a player's noises carry farther to a bot (shots 2.5x,
	# steps 2x, crouch 3 m, prone nothing), reloads/doors/heals only bots hear, steps coming its way make it stop and
	# watch; other AI's noises and scavs' hearing are as before.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	Scav.lod_enabled = false
	player.teleport_to(Vector3(0, 0.1, 0))
	await physics_frame
	var bot := _spawn(PMC_AI_SCENE, Vector3(0, 0.1, 18)) as PmcAI
	var scav := _spawn(SCAV_SCENE, Vector3(18, 0.1, 0)) as Scav
	await physics_frame
	var at := player.global_position
	var reset := func(b: Scav) -> void:
		b._set_state(Scav.State.IDLE)
		if b is PmcAI:
			(b as PmcAI)._watch_left = 0.0
			(b as PmcAI)._step_age = INF
			(b as PmcAI)._step_dist = INF
	bot.curious = true
	bot.plan = PmcAI.Plan.HOLD
	bot._step_trait = 1.0   # (no character trait on its ears here)
	bot.hear_noise(at, 10.0)
	scav.hear_noise(at, 10.0)
	_check(bot.state == Scav.State.INVESTIGATE and scav.state == Scav.State.IDLE,
		"a walking step 18 m off: a bot hears it (20 m), a scav doesn't (10 m, unchanged)")
	_check(bot._alarmed and is_equal_approx(bot._look_at_sound_left, PmcAI.TURN_LOOK), "a bot turns to it at once and jogs over")
	reset.call(bot)
	bot.global_position = Vector3(0, 0.1, 22)
	bot.hear_noise(at, 10.0)
	_check(bot.state == Scav.State.IDLE, "a walking step 22 m off: not heard")
	bot.global_position = Vector3(0, 0.1, 2.5)
	bot.hear_noise(at, 1.5)
	_check(bot.state == Scav.State.INVESTIGATE, "crouch-walking 2.5 m off: heard (3 m)")
	reset.call(bot)
	bot.global_position = Vector3(0, 0.1, 1.0)
	bot.hear_noise(at, 0.6)
	_check(bot.state == Scav.State.IDLE, "prone right next to it: silent")
	bot.global_position = Vector3(0, 0.1, 8.0)
	bot.hear_player_noise(at, Network.QUIET_NOISES[Network.NOISE_RELOAD])
	_check(bot.state == Scav.State.INVESTIGATE, "a reload 8 m off: heard (10 m)")
	reset.call(bot)
	bot.global_position = Vector3(0, 0.1, 12.0)
	bot.hear_player_noise(at, Network.QUIET_NOISES[Network.NOISE_RELOAD])
	_check(bot.state == Scav.State.IDLE, "a reload 12 m off: not heard")
	# (the test map is walled in at ~41 m: a suppressed AK, noise 17.5, carries ~44 m to a bot now, ~20 m before)
	bot.global_position = at + Vector3(0, 0.1, 38.0)
	bot.hear_noise(at, 35.0 * 0.5, true)
	_check(bot.state == Scav.State.INVESTIGATE, "a suppressed AK 38 m off: a curious bot goes to look (was heard to ~20 m)")
	reset.call(bot)
	bot.hear_noise(at, 12.0, true)
	_check(bot.state == Scav.State.IDLE, "a quieter shot (30 m reach) 38 m off: not heard")
	reset.call(bot)
	bot.curious = false
	bot.global_position = Vector3(0, 0.1, 40.0)
	bot.hear_noise(at, 35.0, true)
	_check(bot._watch_left > 0.0 and bot.state in [Scav.State.INVESTIGATE, Scav.State.SEARCH],
		"an AK shot 40 m off: a cautious bot takes cover and watches that way")
	reset.call(bot)
	bot.curious = true
	bot.global_position = Vector3(0, 0.1, 18.0)
	bot.hear_noise(at, 10.0)
	reset.call(bot)
	bot._step_age = 0.5
	bot._step_dist = 18.0
	bot.global_position = Vector3(0, 0.1, 15.0)
	bot.hear_noise(at, 10.0)
	_check(bot.state == Scav.State.SEARCH and bot._watch_left > 0.0 and bot._look_after,
		"steps coming its way: it stops and watches, then goes to look")
	# (turned away from the noise first)
	bot.look_at(bot.global_position + Vector3(0, 0, 1), Vector3.UP)
	for f in 30:
		await physics_frame
	var facing := Vector3(-bot.global_basis.z.x, 0, -bot.global_basis.z.z).normalized()
	var to_sound := Vector3(bot._watch_at.x - bot.global_position.x, 0, bot._watch_at.z - bot.global_position.z).normalized()
	_check(bot.state in [Scav.State.SEARCH, Scav.State.ALERT, Scav.State.ENGAGE] and (bot.state != Scav.State.SEARCH or facing.dot(to_sound) > 0.9),
		"half a second later it's facing the noise (dot %.2f) or has spotted the player" % facing.dot(to_sound))
	reset.call(bot)
	# A noise with no player at it (another AI's) is heard as before: 1.5x (x its trait), so a 10 m step from 19 m isn't.
	bot.global_position = Vector3(0, 0.1, 13.0)
	bot.hear_noise(Vector3(0, 0.1, 32.0), 10.0)
	_check(bot.state == Scav.State.IDLE, "another AI's step 19 m off: heard as before (not at all)")
	# Shot at (0.39.21, owner: "suppression + hide"): a player's bullet within 5 m pins a bot down; a scav still only
	# notices one within 2.5 m. It aims as well as ever (0.40.89).
	var aim_before := bot.hit_chance(20.0)
	bot.notice_near_miss(at)
	_check(bot.near_miss_radius == 5.0 and scav.near_miss_radius == 2.5 and bot._suppressed_left > 0.0
		and is_equal_approx(bot.hit_chance(20.0), aim_before), "a near miss pins a bot down (scavs notice misses within 2.5 m, bots 5 m), its aim stays")
	bot._suppressed_left = 0.0
	# In a fight in the open with a wall close by, a near miss from far off sends it into cover; from close by it doesn't
	# (0.40.89: it presses a player closer than PRESS_RANGE).
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	(wall_shape.shape as BoxShape3D).size = Vector3(4.0, 3.0, 0.4)
	wall.add_child(wall_shape)
	main.add_child(wall)
	var hid := {}
	wall.global_position = at + Vector3(4.0, 1.5, 12.0)
	for off: float in [12.0, PmcAI.PRESS_RANGE + 5.0]:   # (the shooter's distance)
		bot.global_position = at + Vector3(0, 0.1, 12.0)
		_face_player(bot)
		await physics_frame
		bot._target = player
		bot._last_seen = at
		bot._set_state(Scav.State.ENGAGE)
		bot._cover_phase = Scav.Cover.NONE
		bot._cover_cooldown_left = 0.0
		for f in 3:
			await physics_frame
		bot._cover_phase = Scav.Cover.NONE
		bot._cover_cooldown_left = 0.0
		bot.notice_near_miss(at)
		bot._last_seen = at + Vector3(0, 0, 12.0 - off)
		bot._update_shot_at(0.0)
		hid[off] = bot._cover_phase != Scav.Cover.NONE
	_check(not hid[12.0] and hid[PmcAI.PRESS_RANGE + 5.0], "shot at mid-fight: it heads for cover from far off, not from close by (%s)" % hid)
	wall.queue_free()
	bot.free()
	scav.free()
	Scav.lod_enabled = true


func _section_pmc_plan() -> void:
	# AI PMCs' raid plan (0.36.5, owner approved): places come from the loot containers, scored by what their loot is
	# worth (best ~3x as likely as poorest), never Bon's; the nearest first, 2-4 places, 2-4 searches of 4-8 s each.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	_check(PmcAI.roll_value("safe") > PmcAI.roll_value("locker") and PmcAI.roll_value("locker") > PmcAI.roll_value("crate")
		and PmcAI.roll_value("crate") > PmcAI.roll_value("field") and PmcAI.roll_value("crate", "Bank") > PmcAI.roll_value("crate"),
		"loot value: safes > lockers > crates > field caches, and a bank's crates beat plain ones (%.0f %.0f %.0f %.0f)" % [
		PmcAI.roll_value("safe"), PmcAI.roll_value("locker"), PmcAI.roll_value("crate"), PmcAI.roll_value("field")])
	var boxes: Array[Node] = []
	for i in 3:
		boxes.append(_plan_box(Vector3(30 + i, 0, 30), "PlanVault", "safe"))
	boxes.append(_plan_box(Vector3(-30, 0, 30), "PlanShed", "field"))
	boxes.append(_plan_box(Vector3(-30, 0, -30), "PlanLocked", "safe", true))
	boxes.append(_plan_box(Vector3(30, 0, -30), "PlanBoss", "safe"))
	PmcAI.reset_places(main)
	var list := PmcAI.places(main)
	var find := func(prefix: String) -> Dictionary:
		for p: Dictionary in PmcAI.places(main):
			if String(p["name"]).begins_with(prefix + "@"):
				return p
		return {}
	var vault: Dictionary = find.call("PlanVault")
	var shed: Dictionary = find.call("PlanShed")
	var weights: Array = list.map(func(p: Dictionary) -> float: return p["weight"])
	_check(not vault.is_empty() and (vault["containers"] as Array).size() == 3 and find.call("PlanLocked").is_empty(),
		"a building's containers make one place; locked ones are left out")
	_check(is_equal_approx(weights.max(), PmcAI.VALUE_WEIGHT_MAX) and is_equal_approx(weights.min(), PmcAI.VALUE_WEIGHT_MIN)
		and is_equal_approx(vault["weight"], 3.0) and shed["weight"] < vault["weight"] and vault["value"] > shed["value"],
		"places weigh 1x (poorest) to 3x (best) by loot value (vault %.1f, shed %.1f)" % [vault["weight"], shed["weight"]])
	var bot := _blind_bot(Vector3(0, 0.1, 30))
	await physics_frame
	var rich := {"id": 900, "name": "rich", "center": Vector3.ZERO, "radius": 0.0, "weight": 3.0}
	var poor := {"id": 901, "name": "poor", "center": Vector3.ZERO, "radius": 0.0, "weight": 1.0}
	var rich_picks := 0
	for i in 4000:
		if bot._weighted_pick([rich, poor]) == rich:
			rich_picks += 1
	_check(absf(rich_picks / float(4000 - rich_picks) - 3.0) < 0.4, "the best place is picked ~3x as often as the poorest (%.2fx)" % (rich_picks / float(4000 - rich_picks)))
	# Never the boss's place (from the spawner's boss zone; a map without a boss has none to leave out).
	var spawner := main.find_child("EnemySpawner", true, false) as EnemySpawner
	var own_spawner := spawner == null
	if own_spawner:
		spawner = EnemySpawner.new()
		spawner.name = "EnemySpawner"
		spawner.set_physics_process(false)
		main.add_child(spawner)
	var old_zones := spawner.zones
	var old_boss := spawner.boss
	spawner.zones = [{"name": "PlanBossZone", "center": Vector3(30, 0, -30), "radius": 10.0}]
	spawner.boss = {"zone": "PlanBossZone"}
	PmcAI.reset_places(main)
	list = PmcAI.places(main)
	_check(find.call("PlanBoss").is_empty() and not find.call("PlanVault").is_empty(), "a place in the boss's zone is never on the list")
	spawner.zones = old_zones
	spawner.boss = old_boss
	PmcAI.reset_places(main)
	list = PmcAI.places(main)
	_check(not find.call("PlanBoss").is_empty(), "without a boss zone that place is back")
	if own_spawner:
		spawner.free()
	# The first place: the nearest it may go to. Then 2-4 searches there, each one tells the looting hook.
	var allowed := bot._allowed_places()
	allowed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["center"].distance_to(bot.global_position) < b["center"].distance_to(bot.global_position))
	bot._plan_wait = 0.0
	bot._wander(0.1)
	_check(bot.plan == PmcAI.Plan.TRAVEL and not bot.place.is_empty() and bot.place["id"] == allowed[0]["id"] and bot.visited.size() == 1
		and bot._searches_left >= mini(2, (bot.place["containers"] as Array).size()) and bot._searches_left <= 4,
		"after its wait it heads for the nearest place (%s), %d searches there" % [bot.place.get("name", "-"), bot._searches_left])
	_check(bot._patrol_jog and is_equal_approx(bot.jog_speed, 0.85), "it jogs between places")
	var searches := bot._searches_left
	bot.plan = PmcAI.Plan.SEARCH
	bot._looting_left = 0.01
	bot._wander(0.1)
	_check(bot._searches_left == searches - 1 and bot._searched.size() == 1 and bot.plan == PmcAI.Plan.HOLD,
		"a finished search counts (and calls the looting hook, _on_search_done)")
	_check(PmcAI.SEARCH_TIME_MIN == 4.0 and PmcAI.SEARCH_TIME_MAX == 8.0 and PmcAI.PLACES_MIN == 2 and PmcAI.PLACES_MAX == 4
		and bot._places_left >= PmcAI.PLACES_MIN - 1 and bot._places_left <= PmcAI.PLACES_MAX - 1 and not bot.wants_to_leave(),
		"2-4 places, 4-8 s searches; it never wants to leave yet (the extract piece's hook)")
	bot.queue_free()
	for box in boxes:
		box.queue_free()
	await physics_frame
	PmcAI.reset_places(main)


func _section_pmc_apart() -> void:
	# AI PMCs and other AI (0.36.11, owner approved; the keep-apart rule of 0.36.5 is gone, AI fight AI now): no place
	# with too much threat within 40 m of it (0.36.12: other AI weighed by kind, PLACE_THREAT or more is too much; none
	# left: the least threatening), never the boss's area, not one another bot is going to; gunfire is heard like a
	# player's; later spawns still keep off bots.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	player.teleport_to(Vector3(38, 0.1, 38))
	# (no slow far ticks here: their glide would put the AI moved below back where they were)
	Scav.lod_enabled = false
	var spots := {"One": Vector3(30, 0, 30), "Two": Vector3(-30, 0, 30), "Three": Vector3(-30, 0, -30), "Boss": Vector3(30, 0, -30)}
	var boxes: Array[Node] = []
	for key: String in spots:
		boxes.append(_plan_box(spots[key], "Apart" + key, "safe"))
	# (the test map's own containers are left out of the places for now: marked locked, restored at the end)
	var shelved: Array[Node] = []
	for c in RaidScope.nodes(main, &"loot_containers"):
		if not boxes.has(c) and not c.has_meta("locked"):
			c.set_meta("locked", true)
			shelved.append(c)
	var spawner := main.find_child("EnemySpawner", true, false) as EnemySpawner
	var own_spawner := spawner == null
	if own_spawner:
		spawner = EnemySpawner.new()
		spawner.name = "EnemySpawner"
		spawner.set_physics_process(false)
		main.add_child(spawner)
	var old_zones := spawner.zones
	var old_boss := spawner.boss
	spawner.zones = [{"name": "ApartBossZone", "center": spots["Boss"], "radius": 10.0}]
	spawner.boss = {"zone": "ApartBossZone"}
	PmcAI.reset_places(main)
	var bot := _blind_bot(Vector3(0, 0.1, 0))
	var other := _blind_bot(Vector3(200, 0.1, 200))
	await physics_frame
	var names := func() -> Array:
		return bot._allowed_places().map(func(p: Dictionary) -> String: return String(p["name"]).split("@")[0])
	var crowd: Array[Scav] = []
	var add_ai := func(key: String, count: int, scene := SCAV_SCENE) -> void:
		for i in count:
			var ai := _spawn(scene, spots[key] + Vector3(2 + i, 0.1, 3)) as Scav
			ai.sight_range = 0.5
			ai.set_physics_process(false)   # (stands still: these checks place it by hand)
			crowd.append(ai)
	var clear_crowd := func() -> void:
		for ai in crowd:
			ai.free()
		crowd.clear()
	# 0.36.14 (owner: "steer around AI, fight if they meet"): the 0.36.9 keep-apart numbers are back for where it goes.
	_check(PmcAI.AI_PLACE_CLEAR == 40.0 and PmcAI.BOT_CLEAR == 60.0 and PmcAI.AI_ROUTE_CLEAR == 30.0 and PmcAI.AI_NEAR == 30.0,
		"(steering: no other AI within 40 m of a place it picks, 30 m of its way or of itself; other bots 60 m)")
	other.global_position = bot.global_position + Vector3(0, 0, 400)
	await physics_frame
	var open: Array = names.call()
	_check(open.has("ApartOne") and open.has("ApartTwo") and open.has("ApartThree"), "clear places may all be picked (%s)" % [open])
	_check(not open.has("ApartBoss"), "the boss's area is never picked")
	add_ai.call("One", 1)
	await physics_frame
	open = names.call()
	_check(not open.has("ApartOne") and open.has("ApartTwo") and open.has("ApartThree"), "a place with a scav within 40 m is skipped (%s)" % [open])
	clear_crowd.call()
	# (another bot within 60 m of it too; a dead one doesn't count)
	var third := _blind_bot(spots["One"] + Vector3(-3, 0.1, -3))
	await physics_frame
	_check(not (names.call() as Array).has("ApartOne"), "a place with another bot within 60 m is skipped")
	third.health.take_damage(900)
	await physics_frame
	await physics_frame
	_check((names.call() as Array).has("ApartOne"), "a dead AI doesn't count")
	other.place = (PmcAI.places(main).filter(func(p: Dictionary) -> bool: return String(p["name"]).begins_with("ApartTwo@")))[0]
	open = names.call()
	_check(not open.has("ApartTwo") and open.has("ApartOne"), "nor one another bot is already heading to or looting (%s)" % [open])
	other.place = {}
	# Every place busy: none is picked (it waits or moves off, and tries again).
	add_ai.call("One", 1)
	add_ai.call("Two", 1)
	add_ai.call("Three", 1)
	await physics_frame
	open = names.call()
	_check(open.is_empty(), "with other AI at every place it picks none (%s)" % [open])
	bot._plan_wait = 0.0
	bot._wander(0.1)
	_check(bot.place.is_empty(), "and doesn't walk to one (%s)" % bot.place.get("name", "-"))
	# (0.39.5) Boxed in like that for HOLD_GIVE_UP s it goes anyway: it stops steering round AI for a while.
	bot._set_plan(PmcAI.Plan.HOLD, 99.0)
	bot._held_for = PmcAI.HOLD_GIVE_UP + 0.5
	bot._wander(0.1)
	_check(bot._commit_left > 0.0 and bot._others_at().is_empty() and not bot.place.is_empty(),
		"held up %d s with every place busy: it walks to one anyway (0.39.5)" % int(PmcAI.HOLD_GIVE_UP))
	bot._commit_left = 0.0
	bot.place = {}
	bot.visited.clear()
	bot._places_left = 4
	bot._set_plan(PmcAI.Plan.HOLD, 99.0)
	# On the move: a scav coming within 30 m turns it away (it runs for a moment), unless it is in a fight.
	clear_crowd.call()
	bot._set_plan(PmcAI.Plan.HOLD, 99.0)
	var walker := _spawn(SCAV_SCENE, bot.global_position + Vector3(20, 0, 0)) as Scav
	walker.sight_range = 0.5
	walker.set_physics_process(false)
	await physics_frame
	var turned := bot.turned_away
	bot._keep_apart()
	_check(bot.turned_away == turned + 1 and bot._hurry_left > 0.0, "a scav within 30 m: it turns away and hurries")
	bot.state = Scav.State.ENGAGE
	turned = bot.turned_away
	bot._keep_apart()
	_check(bot.turned_away == turned, "in a fight it doesn't turn away: it fights (0.36.10)")
	bot.state = Scav.State.IDLE
	walker.free()
	clear_crowd.call()
	other.free()
	bot._set_plan(PmcAI.Plan.HOLD, 99.0)
	bot.place = {}
	bot.visited.clear()
	bot._places_left = 4
	_check(not (names.call() as Array).has("ApartBoss"), "never the boss's area, even with nobody near it and nowhere else to go")
	spawner.zones = old_zones
	spawner.boss = old_boss
	if own_spawner:
		spawner.free()
	for box in boxes:
		if is_instance_valid(box):
			box.free()
	for c in shelved:
		if is_instance_valid(c):
			c.remove_meta("locked")
	PmcAI.reset_places(main)

	# Gunfire is heard like a player's (0.36.11): a bot's shot reaches every other AI, within the fight's limit of 4.
	other = _blind_bot(Vector3(0, 0.1, 25))
	other.curious = true
	bot.global_position = Vector3(0, 0.1, 0)
	bot.carried_gun = "ak"
	_check(float(ItemDB.ITEMS["ak"]["noise"]) == 35.0, "(the ak's shot noise is 35 m)")
	FightBudget.reset(bot)
	BotFight.reset(bot)
	for i in 6:
		var ai := _spawn(SCAV_SCENE, Vector3(-6 + i * 2, 0.1, 6)) as Scav
		ai.sight_range = 0.5
		ai.set_physics_process(false)
		crowd.append(ai)
	await physics_frame
	bot._set_plan(PmcAI.Plan.HOLD, 99.0)
	bot._shot_noise()
	var coming := 0
	var waiting := 0
	for ai in crowd:
		coming += 1 if ai.state == Scav.State.INVESTIGATE else 0
		waiting += 1 if ai.state == Scav.State.SEARCH else 0
	_check(BotFight.BUDGET == 1 and coming == 1 and waiting == 0,
		"scavs hear a bot's shot: %d comes over (0.36.13: 1 a fight, not 4), %d wait on alert (the rest heard nothing)" % [coming, waiting])
	bot._shot_noise()
	coming = crowd.filter(func(ai: Scav) -> bool: return ai.state == Scav.State.INVESTIGATE).size()
	_check(coming == 1, "more shots in the same fight pull nobody else (%d coming)" % coming)
	_check(bot.state == Scav.State.IDLE and other.state == Scav.State.INVESTIGATE,
		"another curious bot hears it too and goes to look; the shooter never hears itself")
	clear_crowd.call()
	# A scav's shots: bots hear them, other scavs do not (their ways with each other are locked).
	other.free()
	var shooter := _spawn(SCAV_SCENE, Vector3(0, 0.1, 5)) as Scav
	shooter.sight_range = 0.5
	shooter.set_physics_process(false)
	shooter.carried_gun = "ak"
	var listener := _spawn(SCAV_SCENE, Vector3(5, 0.1, 5)) as Scav
	listener.sight_range = 0.5
	listener.set_physics_process(false)
	bot.global_position = Vector3(-10, 0.1, 5)
	bot.curious = true
	FightBudget.reset(bot)
	await physics_frame
	shooter._shot_noise()
	_check(bot.state == Scav.State.INVESTIGATE and listener.state == Scav.State.IDLE,
		"a curious bot hears a scav's shots and goes to look; a scav beside the shooter hears nothing")
	bot._set_state(Scav.State.IDLE)
	bot.curious = false
	shooter._shot_noise()
	_check(bot.state == Scav.State.IDLE and bot._shot_at == shooter.global_position, "a cautious bot notes where the shots came from")
	for node: Node in [shooter, listener, bot]:
		node.free()
	await physics_frame
	_check(RaidScope.nodes(main, &"pmc_bots").is_empty(), "(no bots left)")
	var lone := _spawn(SCAV_SCENE, Vector3(0, 0.1, 5)) as Scav
	lone.carried_gun = "ak"
	var neighbour := _spawn(SCAV_SCENE, Vector3(4, 0.1, 5)) as Scav
	var raider := _spawn(RAIDER_SCENE, Vector3(-4, 0.1, 5)) as Scav
	for ai: Scav in [lone, neighbour, raider]:
		ai.sight_range = 0.5
		ai.set_physics_process(false)
	await physics_frame
	lone._shot_noise()
	_check(neighbour.state == Scav.State.IDLE and raider.state == Scav.State.IDLE, "with no bots in the raid, scav gunfire is heard by nobody, as before")
	for node: Node in [lone, neighbour, raider]:
		node.free()

	# Cautious bots steer their next place away from gunshots; about half the bots are curious.
	var careful := _blind_bot(Vector3(0, 0.1, 0))
	await physics_frame
	careful.curious = false
	var noise := careful.global_position + Vector3(0, 0, 15)
	careful.hear_noise(noise, 40.0, true)
	var toward := {"id": 960, "name": "toward", "center": noise + Vector3(0, 0, 10), "radius": 0.0, "weight": 3.0}
	var away := {"id": 961, "name": "away", "center": careful.global_position + Vector3(0, 0, -90), "radius": 0.0, "weight": 1.0}
	var toward_picks := 0
	for i in 1000:
		if careful._weighted_pick([toward, away]) == toward:
			toward_picks += 1
	_check(toward_picks < 400, "a cautious bot prefers its next place away from the shots (%d in 1000 toward them)" % toward_picks)
	careful.free()
	var rolls := 0
	for i in 200:
		var b := (load(PMC_AI_SCENE) as PackedScene).instantiate() as PmcAI
		main.add_child(b)
		rolls += 1 if b.curious else 0
		b.free()
	_check(rolls > 70 and rolls < 130, "about half the bots are curious (%d of 200)" % rolls)

	# Later arrivals keep away from bots (40 m, out of sight) like from players; with no bots nothing changes.
	var late := EnemySpawner.new()
	late.set_physics_process(false)
	var markers: Array[Marker3D] = []
	# (up in the air, so nothing earlier sections left on the ground is in the way)
	for at: Vector3 in [Vector3(-30, 30, -30), Vector3(30, 30, -35), Vector3(30, 30, -25)]:
		var marker := Marker3D.new()
		marker.position = at
		late.add_child(marker)
		markers.append(marker)
	main.add_child(late)
	var wall := _block(Vector3(24, 2, -24), Vector3(1, 80, 8))
	var watcher := _blind_bot(Vector3(-30, 0.1, -10))
	watcher.sight_range = 80.0
	await physics_frame
	var players: Array[Node] = []
	var bots := late._living_bots()
	var with_bots := late._usable_points(markers, players, bots)
	_check(bots.size() == 1 and not with_bots.has(markers[0]) and not with_bots.has(markers[1]) and with_bots.has(markers[2]),
		"a later arrival never spawns within 40 m of a bot or where it can see (left: %s)" % str(markers.map(func(m: Marker3D) -> bool: return with_bots.has(m))))
	watcher.free()
	await physics_frame
	_check(late._living_bots().is_empty() and late._usable_points(markers, players, late._living_bots()) == late._usable_points(markers, players),
		"with no bots in the raid the spawner picks from the same spots as before")
	late.queue_free()
	wall.queue_free()
	Scav.lod_enabled = true
	player.teleport_to(START_SPOT)
	await physics_frame


## Physics frames until `condition` holds (at most `frames`).
func _ticks_until(condition: Callable, frames: int) -> void:
	for i in frames:
		if condition.call():
			return
		await physics_frame


## Two AI facing each other `gap` m apart around `center` (a looks along -Z at b).
func _face_off(a: Scav, b: Scav, center: Vector3, gap: float) -> void:
	a.global_position = center + Vector3(0, 0, gap * 0.5)
	b.global_position = center - Vector3(0, 0, gap * 0.5)
	a.look_at(Vector3(b.global_position.x, a.global_position.y, b.global_position.z))
	b.look_at(Vector3(a.global_position.x, b.global_position.y, a.global_position.z))


## An AI PMC for the AI-against-AI checks.
func _fighting_bot(pos: Vector3) -> PmcAI:
	return _spawn(PMC_AI_SCENE, pos) as PmcAI


func _section_pmc_fights_ai() -> void:
	# AI against AI (0.36.10, owner approved): AI PMCs fight everyone (players, scavs, Raiders, snipers, Bon, other
	# bots); every other AI fights AI PMCs as it fights players, and never each other. Same hit chances, no opening-burst
	# mercy for AI, a hit turns the victim on its shooter, a real player in view beats a hidden closer bot.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	var lod_was := Scav.lod_enabled
	Scav.lod_enabled = true
	# (no player in the fight for most checks: the AI here only have each other)
	player.remove_from_group("player")
	var center := Vector3(30, 0.1, 30)

	# A scav spots a bot and fights it; the bot, hit, turns on the scav.
	var scav := _spawn(SCAV_SCENE, center) as Scav
	var bot := _fighting_bot(center)
	bot.sight_range = 0.5   # (it can't see the scav: the scav has to see it first)
	_face_off(scav, bot, center, 20.0)
	scav._wander_time = 99.0   # (stands looking that way instead of setting off on patrol)
	# (its shots land: missing its first ones, it could go round the side, lose the bot and give up, 1 run in 20)
	scav.accuracy_near = 1.0
	scav.accuracy_far = 1.0
	scav.opening_shot_accuracy = PackedFloat32Array()
	scav._lod_check_left = 0.0   # (no player anywhere: it thinks on slow ticks, and must still spot the bot)
	var bot_hp := bot.health.current
	await _ticks_until(func() -> bool: return scav.state in [Scav.State.ALERT, Scav.State.ENGAGE], 240)
	_check(scav._target == bot and scav.state in [Scav.State.ALERT, Scav.State.ENGAGE],
		"a scav spots an AI PMC and goes for it (%s, far from any player: slow ticks %s)" % [Scav.State.keys()[scav.state], scav._lod_far])
	# (up to 30 s: about 1 fight in 60 went its first 10 s without a hit, on luck alone)
	await _ticks_until(func() -> bool: return bot.health.current < bot_hp, 1800)
	_check(bot.health.current < bot_hp and bot._target == scav and bot.state in [Scav.State.ALERT, Scav.State.ENGAGE],
		"its shots hurt the bot (%d -> %d HP) and the bot turns on it (%s)" % [bot_hp, bot.health.current, Scav.State.keys()[bot.state]])
	scav.free()
	bot.free()
	await physics_frame

	# A bot spots a scav and fights it; the scav, hit, turns on the bot.
	bot = _fighting_bot(center)
	scav = _spawn(SCAV_SCENE, center) as Scav
	scav.sight_range = 0.5
	_face_off(bot, scav, center, 20.0)
	# (its shots land, and up to 30 s, as the scav's above: on luck alone about 1 fight in 90 went 10 s without a hit)
	bot.accuracy_near = 1.0
	bot.accuracy_far = 1.0
	bot.opening_shot_accuracy = PackedFloat32Array()
	var scav_hp := scav.health.current
	await _ticks_until(func() -> bool: return bot.state in [Scav.State.ALERT, Scav.State.ENGAGE], 240)
	_check(bot._target == scav and bot.state in [Scav.State.ALERT, Scav.State.ENGAGE], "an AI PMC spots a scav and goes for it")
	await _ticks_until(func() -> bool: return scav.health.current < scav_hp, 1800)
	_check(scav.health.current < scav_hp and scav._target == bot and scav.state in [Scav.State.ALERT, Scav.State.ENGAGE],
		"the bot's shots hurt the scav (%d -> %d HP) and the scav turns on it" % [scav_hp, scav.health.current])
	scav.free()
	bot.free()
	await physics_frame

	# Two bots fight each other.
	var b1 := _fighting_bot(center)
	var b2 := _fighting_bot(center)
	_face_off(b1, b2, center, 16.0)
	await _ticks_until(func() -> bool: return b1.health.current < b1.health.max_health or b2.health.current < b2.health.max_health, 900)
	_check(b1._target == b2 and b2._target == b1 and (b1.health.current < 100 or b2.health.current < 100),
		"two AI PMCs fight each other (%d / %d HP)" % [b1.health.current, b2.health.current])
	b1.free()
	b2.free()
	await physics_frame

	# Scavs, Raiders, snipers and Bon never fight each other, face to face or hit.
	var s1 := _spawn(SCAV_SCENE, center) as Scav
	var s2 := _spawn(SCAV_SCENE, center) as Scav
	_face_off(s1, s2, center + Vector3(-8, 0, 0), 8.0)
	var raider := _spawn(RAIDER_SCENE, center) as Scav
	var s3 := _spawn(SCAV_SCENE, center) as Scav
	_face_off(raider, s3, center + Vector3(8, 0, 0), 8.0)
	await _frames(120)
	var calm := [s1, s2, raider, s3].all(func(s: Scav) -> bool: return s._target == null and s.state == Scav.State.IDLE)
	_check(calm and not s1._may_fight(s2) and not raider._may_fight(s3) and s1._closest_rival() == null,
		"two scavs, or a scav and a Raider, face to face: neither ever targets the other")
	var sniper := _spawn(SNIPER_SCENE, center + Vector3(0, 0, -20)) as Scav
	var boss := _spawn(BOSS_SCENE, center + Vector3(0, 0, -25)) as Scav
	await physics_frame
	_check(not sniper._may_fight(s1) and not boss._may_fight(raider) and not boss._may_fight(sniper),
		"nor do snipers or Bon fight any of them")
	# (if one were hit by another, it wouldn't turn on it either)
	var hp_before := s2.health.current
	s2.take_hit_from(s1, 10, false)
	_check(s2.health.current < hp_before and s2._target != s1, "a scav hit by a scav doesn't turn on it")

	# A bot's hit: damage through the scav's own armor, and it turns on the bot (from a player too, co-op style).
	player.add_to_group("player")
	bot = _fighting_bot(center + Vector3(0, 0, -40))
	await physics_frame
	s1._target = player
	var armored := s1.health.damage_multiplier
	hp_before = s1.health.current
	s1.take_hit_from(bot, 20, false)
	_check(s1.health.current == hp_before - maxi(roundi(20 * armored), 1) and s1._target == bot and s1._last_hit_from == bot.global_position,
		"an AI PMC's hit lands like a player's bullet (through armor: %d HP off) and the scav turns on it, even from a player" % (hp_before - s1.health.current))
	# Bashed: the hit and a shove.
	hp_before = s3.health.current
	s3.take_bash_from(bot, 20, 6.0)
	_check(s3.health.current < hp_before and s3._target == bot and s3._knockback.length() > 5.0, "an AI PMC's bash hurts and shoves a scav")
	# Shot by a scav, a bot turns on that scav (and fights rather than runs: it's alerted).
	bot._target = null
	bot.take_hit_from(raider, 10, false)
	_check(bot._target == raider and bot.state == Scav.State.ALERT, "an AI PMC shot by a Raider turns to fight it")

	# No opening-burst mercy against AI; players still get it.
	s1._target = bot
	s1._opened_on = null
	s1._start_burst()
	var burst_vs_bot := s1._opening_burst
	s1._target = player
	s1._opened_on = null
	s1._start_burst()
	_check(burst_vs_bot == 0 and s1._opening_burst > 0, "an opening burst at an AI can kill; at a player it's still an opening burst (%d)" % s1._opening_burst)
	s1._target = bot
	bot.health.current = 5
	for i in 4:
		if not bot.health.is_dead:
			s1._hit_target()
	_check(bot.health.is_dead and bot.killer_ai_id == s1.get_instance_id(), "a bot near death goes down to a scav's hit (no mercy), and knows who killed it")
	await physics_frame
	_check(s1._target != bot, "a dead bot is dropped as a target")
	for node: Node in [s1, s2, s3, raider, sniper, boss]:
		node.free()
	await physics_frame

	# A real player it can see beats a closer AI it can't; a closer AI in view beats the player.
	var spot := player.global_position + Vector3(0, 0, -20)
	scav = _spawn(SCAV_SCENE, spot) as Scav
	_face_player(scav)
	bot = _fighting_bot(spot + Vector3(8, 0, 0))
	var wall := _block(spot + Vector3(4, 1.5, 0), Vector3(0.4, 3.0, 4.0))
	await physics_frame
	_check(scav._sees_body(player) and not scav._sees_body(bot) and scav._pick_target() == player,
		"a player in view beats a closer bot behind a wall")
	wall.free()
	await physics_frame
	scav._target = player
	_check(scav._sees_body(bot) and scav._pick_target() == bot and scav._recheck_target() and scav._target == bot,
		"with the wall gone the closer bot is picked, even over the player it had")
	# A bot that leaves the raid is dropped too.
	bot._leave_raid()
	await physics_frame
	await physics_frame
	_check(scav._target == player, "an AI PMC that left is dropped: back to the player")
	scav.free()
	await physics_frame
	Scav.lod_enabled = lod_was


## An AI for the break-off checks that stands still (placed by hand) and, if `on` is given, is fighting it.
func _still_ai(scene: String, pos: Vector3, on: Scav = null) -> Scav:
	var ai := _spawn(scene, pos) as Scav
	ai.sight_range = 0.5
	ai.set_physics_process(false)
	if on != null:
		ai._target = on
		ai.state = Scav.State.ENGAGE
	return ai


func _section_pmc_breakoff() -> void:
	# AI PMCs against AI (0.36.12, the owner's "smarter bots"; numbers pending the owner's OK): it drops a place with a
	# group of AI ahead of it; in a fight with AI it breaks off when outnumbered or hurt, runs out of sight 40-70 m away,
	# patches up there and plans again; it never flees a lone scav at full health, never flips between running and
	# fighting, and with a real player in the fight it fights exactly as before.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	var lod_was := Scav.lod_enabled
	Scav.lod_enabled = false
	player.remove_from_group("player")   # (no player in these fights, except where one is put back)
	var place_box := _plan_box(Vector3(-30, 0, 30), "BreakPlace", "safe")
	PmcAI.reset_places(main)
	var target_place: Dictionary = PmcAI.places(main).filter(func(p: Dictionary) -> bool:
		return String(p["name"]).begins_with("BreakPlace@"))[0]

	var bot := _blind_bot(Vector3(20, 0.1, 30))
	await physics_frame
	var go_to_place := func() -> void:
		bot._set_plan(PmcAI.Plan.HOLD, 99.0)
		bot.place = target_place
		bot._go_to(AINav.closest(bot, place_box.global_position), place_box)
	go_to_place.call()
	bot.free()
	await physics_frame

	# In a fight with AI. Constants first.
	_check(PmcAI.BREAK_THREAT == 2.0 and PmcAI.BREAK_NEAR == 30.0 and PmcAI.BREAK_HURT == 0.5 and PmcAI.FLEE_MIN == 40.0
		and PmcAI.FLEE_MAX == 70.0 and PmcAI.FLEE_CLEAR == 30.0 and PmcAI.FLEE_FIGHT == 12.0 and PmcAI.BREAK_COOLDOWN == 10.0,
		"(0.36.12: breaks off at threat 2 fighting it or within 30 m in view, or under 50%; runs to 40-70 m, 30 m clear of others)")
	var center := Vector3(20, 0.1, 20)
	var fighter := func(hp: int) -> PmcAI:
		var b := _fighting_bot(center)
		b.global_position = center
		b.health.current = hp
		return b
	var start_fight := func(b: PmcAI, foe: Scav) -> void:
		b._target = foe
		b._set_state(Scav.State.ENGAGE)
		b._seen_state = Scav.State.ENGAGE
		b._break_cooldown = 0.0
	# A lone scav at full health: it fights as before.
	bot = fighter.call(100)
	var s1 := _still_ai(SCAV_SCENE, center + Vector3(10, 0, 10), bot)
	await physics_frame
	start_fight.call(bot, s1)
	bot._check_break_off()
	_check(bot.state == Scav.State.ENGAGE and bot.plan != PmcAI.Plan.FLEE and bot.breaks == 0, "a lone scav, at full health: it fights it (no running off)")
	# Outnumbered: a second scav on it.
	var s2 := _still_ai(SCAV_SCENE, center + Vector3(14, 0, 8), bot)
	bot._check_break_off()
	var spot := bot._wander_point
	var min_d := minf(_flat_dist(spot, s1.global_position), _flat_dist(spot, s2.global_position))
	_check(bot.plan == PmcAI.Plan.FLEE and bot.state == Scav.State.IDLE and bot.breaks == 1 and min_d >= 39.0 and min_d <= 71.0,
		"two scavs on it: it breaks off and runs to a spot %.0f m from them" % min_d)
	# It runs at full speed and doesn't turn back for a glimpse of them from afar.
	var fastest := 0.0
	for i in 60:
		await physics_frame
		fastest = maxf(fastest, bot.horizontal_speed())
	_check(fastest >= bot.move_speed * 0.95 and bot.plan == PmcAI.Plan.FLEE, "it runs flat out (%.1f m/s of %.1f)" % [fastest, bot.move_speed])
	bot._alert(s1.global_position)
	_check(bot.plan == PmcAI.Plan.FLEE and bot.state == Scav.State.IDLE, "seeing (or shot by) the same scavs from afar it keeps running")
	# Cornered: one within 12 m makes it fight, and that fight it fights out (no flip back to running).
	s1.global_position = bot.global_position + Vector3(6, 0, 0)
	bot._alert(s1.global_position)
	_check(bot.state == Scav.State.ALERT and bot.plan != PmcAI.Plan.FLEE and bot._holding_ground, "one within 12 m: it turns and fights")
	bot._set_state(Scav.State.ENGAGE)
	bot._seen_state = Scav.State.ENGAGE
	bot._break_cooldown = 0.0
	bot._check_break_off()
	_check(bot.plan != PmcAI.Plan.FLEE and bot.breaks == 1, "still outnumbered, it doesn't run off again in that fight (no flee/fight loop)")
	# Once the fight is over the next one may be broken off again, but not within BREAK_COOLDOWN s of a run.
	bot._set_state(Scav.State.IDLE)
	await physics_frame
	_check(not bot._holding_ground, "a fight over: the next one starts fresh")
	start_fight.call(bot, s1)
	bot._break_cooldown = PmcAI.BREAK_COOLDOWN
	bot._check_break_off()
	_check(bot.plan != PmcAI.Plan.FLEE, "within 10 s of a run it doesn't break off again")
	for node: Node in [bot, s1, s2]:
		node.free()
	await physics_frame

	# Hurt (under half health) against a lone scav: it breaks off, arrives, patches up and plans again.
	bot = fighter.call(40)
	s1 = _still_ai(SCAV_SCENE, center + Vector3(8, 0, 12), bot)
	await physics_frame
	start_fight.call(bot, s1)
	var heals := bot._heals_left
	bot._check_break_off()
	_check(bot.plan == PmcAI.Plan.FLEE, "hurt (40 of 100 HP), a lone scav on it: it breaks off")
	var healed := false
	var ran := false
	for i in 60:
		await physics_frame
		ran = ran or bot.horizontal_speed() > 3.0
	bot.global_position = bot._wander_point + Vector3(0, 0.1, 0)   # (the rest of the way: game time is short here)
	for i in 60 * 12:
		await physics_frame
		if bot._heals_left < heals:
			healed = true
			break
	_check(ran and healed and bot.health.current > 40 and bot.plan != PmcAI.Plan.FLEE,
		"it gets away, then patches itself up (%d HP, %d heals left)" % [bot.health.current, bot._heals_left])
	var replanned := false
	for i in 60 * 6:
		await physics_frame
		if bot.plan in [PmcAI.Plan.TRAVEL, PmcAI.Plan.SEARCH, PmcAI.Plan.EXIT]:
			replanned = true
			break
	_check(replanned, "and then plans again (%s)" % PmcAI.Plan.keys()[bot.plan])
	for node: Node in [bot, s1]:
		node.free()
	await physics_frame

	# A real player in the fight: exactly as before. Its target a player, a player within sight, or a player's hit.
	player.add_to_group("player")
	bot = fighter.call(30)
	s1 = _still_ai(SCAV_SCENE, center + Vector3(10, 0, 10), bot)
	s2 = _still_ai(SCAV_SCENE, center + Vector3(14, 0, 8), bot)
	await physics_frame
	start_fight.call(bot, s1)
	player.teleport_to(center + Vector3(-20, 0, 0))
	bot._check_break_off()
	_check(bot.plan != PmcAI.Plan.FLEE and bot.state == Scav.State.ENGAGE, "a player within its sight range: no breaking off, outnumbered and hurt")
	player.teleport_to(center + Vector3(-200, 0, -200))
	bot._target = player
	bot._check_break_off()
	_check(bot.plan != PmcAI.Plan.FLEE, "fighting a player: no breaking off")
	bot._target = s1
	bot._since_player_hit = 0.0
	bot._check_break_off()
	_check(bot.plan != PmcAI.Plan.FLEE, "a player hit it a moment ago: no breaking off")
	bot._since_player_hit = INF
	bot._check_break_off()
	_check(bot.plan == PmcAI.Plan.FLEE, "(the same fight with the player gone: it breaks off)")
	player.teleport_to(bot.global_position + Vector3(0, 0, -25))
	bot._check_break_off()
	_check(bot.plan == PmcAI.Plan.HOLD, "running off, a player turns up: it stops running and the usual brain takes over")
	for node: Node in [bot, s1, s2]:
		node.free()
	player.teleport_to(START_SPOT)
	await physics_frame

	# 0.36.13 (owner: "scavs hunt bots less, bots sneak"). A bot doesn't open fire on a far scav that isn't after it.
	player.remove_from_group("player")
	bot = _blind_bot(Vector3(0, 0.1, 30))
	await physics_frame
	var far := _still_ai(SCAV_SCENE, Vector3(0, 0.1, 60))
	bot._target = far
	bot._spot = 1.0
	bot._alert(far.global_position)
	_check(PmcAI.BOT_OPEN_FIRE == 25.0 and bot.state == Scav.State.IDLE and bot._spot == 0.0,
		"a scav 30 m off that isn't after it: the bot lets it be (it opens fire within 25 m)")
	far._target = bot
	far.state = Scav.State.ENGAGE
	bot._alert(far.global_position)
	_check(bot.state == Scav.State.ALERT, "the same scav fighting it: the bot fights")
	bot._set_state(Scav.State.IDLE)
	far.state = Scav.State.IDLE
	far.global_position = Vector3(0, 0.1, 50)
	bot._alert(far.global_position)
	_check(bot.state == Scav.State.ALERT, "a scav 20 m off: the bot fights it as before")
	bot._set_state(Scav.State.IDLE)
	var far_bot := _blind_bot(Vector3(0, 0.1, 90))
	far_bot.set_physics_process(false)
	bot._target = far_bot
	bot._alert(far_bot.global_position)
	_check(bot.state == Scav.State.ALERT, "another bot far off: it fights (bots against bots are unchanged)")
	far_bot.free()
	bot._set_state(Scav.State.IDLE)
	# A scav that hasn't seen the bot it is fighting for 4 s lets it go; a player it keeps hunting as ever.
	far.set_physics_process(true)
	far.global_position = Vector3(0, 0.1, 44)
	far._target = bot
	far.state = Scav.State.ENGAGE
	far._unseen_time = Scav.BOT_GIVE_UP + 0.1
	far._sight_check_time = 99.0
	far._can_see = false
	await physics_frame
	_check(Scav.BOT_GIVE_UP == 4.0 and far.state == Scav.State.IDLE, "a scav that lost sight of a bot for 4 s goes back to what it was doing")
	player.add_to_group("player")
	far._target = player
	far.state = Scav.State.ENGAGE
	far._unseen_time = Scav.BOT_GIVE_UP + 0.1
	far._sight_check_time = 99.0
	far._can_see = false
	await physics_frame
	_check(far.state == Scav.State.ENGAGE, "the same against a player: it keeps at it (unchanged)")
	player.remove_from_group("player")
	far.set_physics_process(false)
	far.state = Scav.State.IDLE
	# The reserve dial (pending the owner): AI hits on a bot do AI_DAMAGE_TO_BOT of their damage; 1.0 = no change.
	var hp_before := bot.health.current
	bot.take_hit_from(far, 20, false)
	var full_loss := hp_before - bot.health.current
	var was_damage := bot.ai_damage
	bot.ai_damage = 0.5
	hp_before = bot.health.current
	bot.take_hit_from(far, 20, false)
	var half_loss := hp_before - bot.health.current
	bot.ai_damage = was_damage
	_check(PmcAI.AI_DAMAGE_TO_BOT == 1.0 and was_damage == 1.0 and full_loss > 0 and half_loss < full_loss,
		"AI damage to bots: off by default (x1.0); at x0.5 a scav's hit takes %d instead of %d" % [half_loss, full_loss])
	# Per map (0.36.15): Frontlines gets its MAP_TUNING (hidden handicap, leave after 2 broken-off fights).
	var tuned_root := Node3D.new()
	tuned_root.set_meta("map_name", "Bloxov Frontlines")
	tuned_root.add_child(Node3D.new())
	var probe := PmcAI.new()
	tuned_root.get_child(0).add_child(probe)
	probe._apply_map_tuning()
	var fl_damage := probe.ai_damage
	var fl_breaks := probe.leave_after_breaks
	tuned_root.set_meta("map_name", "Riptide")
	probe._apply_map_tuning()
	_check(fl_damage == float(PmcAI.MAP_TUNING["Bloxov Frontlines"]["ai_damage"]) and fl_breaks == 2 \
		and probe.ai_damage == 1.0 and probe.leave_after_breaks == 0,
		"Frontlines bots get their own tuning (x%.2f damage, leave after %d breaks); Riptide's are untouched" % [fl_damage, fl_breaks])
	probe.free()
	tuned_root.free()
	bot.health.heal(bot.health.max_health)
	bot._set_state(Scav.State.IDLE)
	# Its call for help when it spots a bot, and a buddy dropped by a bot, pull in one at most between them.
	BotFight.reset(bot)
	FightBudget.reset(bot)
	var mates: Array[Scav] = []
	for i in 4:
		mates.append(_still_ai(SCAV_SCENE, Vector3(-4 + i * 2, 0.1, 40)))
	far._target = bot
	far._call_for_help(bot.global_position)
	var answering := mates.filter(func(m: Scav) -> bool: return m.state == Scav.State.INVESTIGATE).size()
	_check(answering == 1, "a scav that spots a bot calls one friend over, not all of them (%d)" % answering)
	far._hit_by = bot
	far._last_hit_from = bot.global_position
	far._warn_friends()
	far._hit_by = null
	var stirred := mates.filter(func(m: Scav) -> bool: return m.state != Scav.State.IDLE).size()
	_check(stirred == 1, "dropped by the bot in that same fight: no more friends notice (%d stirred)" % stirred)
	BotFight.reset(bot)
	FightBudget.reset(bot)
	for m in mates:
		m.state = Scav.State.IDLE
		m._answering_call = false
	player.add_to_group("player")
	far._target = player
	far._call_for_help(player.global_position)
	answering = mates.filter(func(m: Scav) -> bool: return m.state == Scav.State.INVESTIGATE).size()
	_check(answering == 4, "the same call about a player brings them all, as before (%d)" % answering)
	for node: Node in [bot, far] + mates:
		node.free()
	FightBudget.reset(main)
	BotFight.reset(main)
	place_box.free()
	PmcAI.reset_places(main)
	player.teleport_to(START_SPOT)
	Scav.lod_enabled = lod_was
	await physics_frame


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _section_pmc_leave() -> void:
	# AI PMCs take loot and extract (0.36.7, owner approved): a finished search opens the lid for good and takes the
	# most valuable whole stack (4 a raid at most, never keys or special items, never from a locked box); at its
	# leave time (5:00 to 85% of the raid's length) or hurt with no heals left it jogs to an open extract, stands in it
	# for its extract_time and is gone with no body, no loot bag and no death.
	for node in RaidScope.nodes(main, &"enemies"):
		node.free()
	player.teleport_to(Vector3(38, 0.1, 38))
	Scav.lod_enabled = false
	# Gear odds (owner): heavy stuff rarer, good loot on bodies.
	var sum_of := func(t: Dictionary) -> int:
		var n := 0
		for w: int in t.values():
			n += w
		return n
	# (0.39.29, owner approved: richer bots) three kit levels from the bot's id: Light 50, Kitted 35, Geared 15.
	_check(sum_of.call(AILoadouts.PMC_TIERS) == 100 and AILoadouts.PMC_TIERS == {"light": 50, "kitted": 35, "geared": 15}
		and AILoadouts.PMC_KITS["geared"]["armor"] == {"armor_heavy": 1} and AILoadouts.PMC_KITS["light"]["armor"] == {"armor_light": 70, "": 30}
		and AILoadouts.PMC_KITS["kitted"]["armor"] == {"armor_light": 85, "armor_heavy": 15},
		"kit levels 50/35/15; Light wears light armor 70%, Kitted light (heavy 15%), Geared heavy")
	var tiers := {"light": 0, "kitted": 0, "geared": 0}
	var helmet_ok := true
	var helmeted := 0
	for i in 4000:
		var tier := AILoadouts.pmc_tier(i)
		tiers[tier] += 1
		var h := AILoadouts.pmc_helmet(i)
		helmeted += 1 if h != "" else 0
		helmet_ok = helmet_ok and h == AILoadouts.pmc_helmet(i) and (tier != "geared" or h == "helmet_good") and (tier != "light" or h in ["", "helmet_basic"])
	_check(absf(tiers.light / 4000.0 - 0.5) < 0.03 and absf(tiers.kitted / 4000.0 - 0.35) < 0.03 and absf(tiers.geared / 4000.0 - 0.15) < 0.02
		and helmet_ok and absf(helmeted / 4000.0 - 0.545) < 0.04,
		"kit levels by id %s; the same id always gets the same helmet, Geared the Combat Helmet, Light never; %d%% in a helmet" % [tiers, roundi(helmeted / 40.0)])
	# Its armor and backpack too (0.40.73), so what it wears on every screen is what's on its body.
	var bot_gear_ok := true
	for i in 200:
		var ai := Scav.new()
		ai.loadout = ""
		AILoadouts.roll_pmc_kit(ai, i)
		bot_gear_ok = bot_gear_ok and ai.armor == AILoadouts.pmc_armor(i) and ai.helmet == AILoadouts.pmc_helmet(i) and ai.pack == AILoadouts.pmc_pack(i)
		ai.free()
	_check(bot_gear_ok, "an AI PMC carries the armor, helmet and backpack its id shows")
	for id: String in ["armor_light", "armor_heavy", "armor_assault", "helmet_basic", "helmet_good", "helmet_assault"]:
		_check(WornGear.shows(id), "%s has a model to wear" % id)
	for id: String in ItemDB.ITEMS:
		if ItemDB.ITEMS[id].get("slot", "") in ["armor", "helmet", "backpack"]:
			_check(WornGear.shows(id), "%s shows on a body" % id)
	var parts_ok := true
	var best_seen := 0
	for i in 400:
		var geared := AILoadouts.pmc_gun("ak", "geared")
		var light := AILoadouts.pmc_gun("ak", "light")
		parts_ok = parts_ok and geared.attachments.size() >= 2 and geared.attachments.size() <= 3 and light.attachments.size() <= 1
		best_seen += 1 if geared.attachments.values().any(func(p: String) -> bool: return p in AILoadouts.BEST_PARTS) else 0
		parts_ok = parts_ok and not light.attachments.values().any(func(p: String) -> bool: return p in AILoadouts.BEST_PARTS)
	_check(parts_ok and best_seen > 60 and best_seen < 150, "a Geared bot's gun has 2-3 attachments, a purple one about 1 in 4 (%d of 400); a Light one 0-1, never purple" % best_seen)
	var extras: Array = AILoadouts.pmc_extras("ak", "backpack_large", "geared")
	var count_of := func(list: Array, id: String) -> int:
		return list.filter(func(e: Variant) -> bool: return (e.id if e is ItemStack else e[0]) == id).size()
	var valuable_ok := false
	for e: Variant in extras:
		if e is Array and ItemDB.kind(e[0]) == "valuable" and ItemDB.ITEMS[e[0]]["rarity"] in ["rare", "epic", "legendary"]:
			valuable_ok = true
	_check(count_of.call(extras, "medkit") == 2 and count_of.call(extras, "grenade") == 1 and count_of.call(extras, "backpack_large") == 1 and valuable_ok,
		"a Geared body also holds 2 medkits, a grenade, its backpack and a rare-or-better valuable")
	var pmc: Dictionary = (ItemDB.LOOT_TABLES["pmc"] as Dictionary).duplicate()
	var raider: Dictionary = (ItemDB.LOOT_TABLES["raider"] as Dictionary).duplicate()
	raider.erase("backpack_medium")
	_check(pmc["rare"] == 14 and pmc["epic"] == 4 and not pmc.has("backpack_medium") and pmc.has("grenade")
		and not ItemDB.TABLE_CHANCES.has("pmc"), "the pmc loot table: rare 14, epic 4, no medium backpack, grenades and attachments")
	pmc.erase("rare"); pmc.erase("epic"); raider.erase("rare"); raider.erase("epic")
	_check(pmc == raider, "otherwise the pmc table is the Raider's")
	# (0.39.29) Orbit and Ace: a large backpack with 5-7 boss-table items inside, a third attachment, one more epic+ valuable.
	# (0.40.31: at least 4 stacks, not 6: two rolls of the same thing, like rifle rounds, share a stack, which failed CI)
	var boss_table: Dictionary = ItemDB.LOOT_TABLES["boss"]
	_check(boss_table["rare"] == 20 and boss_table["epic"] == 4 and boss_table["legendary"] == 2, "the boss table doubles rare and epic and adds legendary")
	for who: Array in [["boss_ace", "drum_mag", "intel_exion"], ["boss_orbit", "heavy_suppressor", "mil_chip"]]:
		var boss := _spawn("res://scenes/%s.tscn" % who[0], Vector3(0, 0.1, 30)) as Scav
		await physics_frame
		var boss_at := boss.global_position
		boss.health.take_damage(5000)
		await physics_frame
		await physics_frame
		var boss_body: LootContainer = null
		for node in RaidScope.nodes(main, &"loot_containers"):
			if node is LootContainer and (node as LootContainer).remove_when_empty and node.global_position.distance_to(boss_at) < 3.0:
				boss_body = node
		var gun_parts: Array = []
		if boss_body != null and not boss_body.gear["primary"].is_empty():
			gun_parts = (boss_body.gear["primary"].stacks[0] as ItemStack).attachments.values()
		var in_pack: int = boss_body.pack.stacks.size() if boss_body != null and boss_body.pack != null else 0
		var has_sig := boss_body != null and boss_body.all_grids().any(func(g: GridInventory) -> bool: return g.count_of(who[2]) >= 1)
		_check(boss_body != null and boss_body.worn_pack() != null and boss_body.worn_pack().id == "backpack_large" and in_pack >= 4
			and who[1] in gun_parts and gun_parts.size() == 3 and has_sig,
			"%s's body: a large backpack with %d items in it, a 3-attachment gun %s, and its %s" % [who[0], in_pack, gun_parts, who[2]])
		if boss_body != null:
			boss_body.free()

	# Leave time (0.41.2, owner: "vary but balanced ... 5 mins is minimum"): 5:00 to 85% of the raid's length, seeded, each of
	# a raid's bots in its own share of that; no known length counts as 600 s.
	var bot := _blind_bot(Vector3(0, 0.1, 30))
	await physics_frame
	var lows := {600.0: INF, 900.0: INF, 0.0: INF}
	var highs := {600.0: 0.0, 900.0: 0.0, 0.0: 0.0}
	var in_order := true
	bot.leave_slots = 5
	for length: float in lows:
		var latest := 0.85 * (length if length > 0.0 else 600.0)
		for i in 300:
			bot.leave_at = -1.0
			bot.raid_length = length
			bot.leave_seed = 1000 + i
			bot.leave_slot = i % 5
			bot._roll_leave_time()
			lows[length] = minf(lows[length], bot.leave_at)
			highs[length] = maxf(highs[length], bot.leave_at)
			in_order = in_order and int((bot.leave_at - 300.0) / ((latest - 300.0) / 5.0) - 0.0001) == i % 5
	_check(lows[600.0] >= 300.0 and highs[600.0] <= 510.0 and lows[600.0] < 320.0 and highs[600.0] > 490.0
		and lows[900.0] >= 300.0 and highs[900.0] <= 765.0 and lows[900.0] < 330.0 and highs[900.0] > 735.0
		and lows[0.0] >= 300.0 and highs[0.0] <= 510.0 and in_order,
		"leave time: 5:00-8:30 in a 600 s raid (%.0f-%.0f), 5:00-12:45 in a 900 s one (%.0f-%.0f), five bots spread evenly over it" % [lows[600.0], highs[600.0], lows[900.0], highs[900.0]])
	bot.leave_at = -1.0
	bot.raid_length = 900.0
	bot.leave_seed = 77
	bot._roll_leave_time()
	var again := bot.leave_at
	bot.leave_at = -1.0
	bot._roll_leave_time()
	_check(bot.leave_at == again, "a bot's leave time comes from its seed")
	bot.leave_at = 400.0
	_check(not bot.wants_to_leave(), "before its time it stays")
	bot._age = 400.0
	_check(bot.wants_to_leave(), "at its time it wants to go")

	# Early leave: under 40% health with no heals left, but nothing sends it home before 5:00.
	bot._age = PmcAI.STAY_MIN + 1.0
	bot._heals_left = 1
	bot.health.current = int(bot.health.max_health * 0.3)
	var with_heals := bot.wants_to_leave()
	bot._heals_left = 0
	var hurt_dry := bot.wants_to_leave()
	bot.health.current = int(bot.health.max_health * 0.5)
	var half := bot.wants_to_leave()
	bot.health.current = int(bot.health.max_health * 0.3)
	bot._age = PmcAI.STAY_MIN - 1.0
	bot.leave_at = 0.0
	_check(not bot.wants_to_leave(), "before 5:00 it stays, whatever happened to it")
	bot.leave_at = 400.0
	bot.health.current = bot.health.max_health
	_check(not with_heals and hurt_dry and not half, "hurt (under 40%) with no heals left it wants to go; with a heal, or at half health, it doesn't")

	# Taking loot.
	var box := _plan_box(Vector3(30, 0, 30), "LeaveVault", "crate")
	box.grid.stacks.clear()
	box.grid.add("bandage", 3)
	box.grid.add("gold_watch", 1)
	box.grid.add("bank_vault_key", 1)
	box.grid.add("player_tag", 1)
	bot._on_search_done(box)
	_check(bot.carried_loot.size() == 1 and bot.carried_loot[0].id == "gold_watch" and box.grid.count_of("gold_watch") == 0
		and box.has_meta(RaidWorld.BOT_LID), "a finished search opens the lid and takes the most valuable item, for real (%s)" % [bot.carried_loot.map(func(s: ItemStack) -> String: return s.id)])
	bot._on_search_done(box)
	bot._on_search_done(box)
	_check(bot.carried_loot.size() == 2 and bot.carried_loot[1].id == "bandage" and box.grid.count_of("bandage") == 0
		and box.grid.count_of("bank_vault_key") == 1 and box.grid.count_of("player_tag") == 1,
		"a whole stack at a time; never a key, never a special item (the tag), nothing when only those are left")
	var locked := _plan_box(Vector3(34, 0, 30), "LeaveLocked", "crate", true)
	locked.grid.stacks.clear()
	locked.grid.add("gold_watch", 1)
	bot._on_search_done(locked)
	_check(bot.carried_loot.size() == 2 and locked.grid.count_of("gold_watch") == 1, "nothing from a locked container")
	var stash := _plan_box(Vector3(38, 0, 30), "LeaveStash", "crate")
	for n in 6:
		stash.grid.stacks.clear()
		stash.grid.add(["beans", "water", "duct_tape", "phone", "ration", "scrap"][n], 1)
		bot._on_search_done(stash)
	_check(bot._taken == PmcAI.MAX_TAKEN and bot.carried_loot.size() == 4 and stash.grid.count_of("scrap") == 1,
		"at most 4 items a raid (%d taken)" % bot.carried_loot.size())
	# It ends up on the body when the bot dies.
	bot.carried_loot.clear()
	bot.carried_loot.append(ItemStack.new("holy_grail"))   # (a rolled item can never be one)
	var body_at := bot.global_position
	bot.health.take_damage(900)
	await physics_frame
	await physics_frame
	var body: LootContainer = null
	for node in RaidScope.nodes(main, &"loot_containers"):
		if node is LootContainer and (node as LootContainer).remove_when_empty and node.global_position.distance_to(body_at) < 3.0:
			body = node
	var on_body := body != null and body.all_grids().any(func(g: GridInventory) -> bool: return g.count_of("holy_grail") == 1)
	_check(on_body, "what it took is on its body when it dies")
	if body != null:
		body.free()
	for c in [box, locked, stash]:
		c.free()

	# Walking to an extract and vanishing. (The test map's own extracts are shut for this; they come back after.)
	var zones := main.find_children("*", "ExtractZone", true, false)
	var was_open := {}
	for z: ExtractZone in zones:
		was_open[z] = z.is_open
		z.set_open(false)
	var make_zone := func(pos: Vector3, secs: float) -> ExtractZone:
		var z := (load("res://scenes/extract_zone.tscn") as PackedScene).instantiate() as ExtractZone
		z.extract_time = secs
		main.add_child(z)
		z.global_position = pos
		return z
	var near: ExtractZone = make_zone.call(Vector3(22, 0, 30), 1.0)
	var enemies_before := RaidScope.nodes(main, &"enemies").size()
	var walker := _blind_bot(Vector3(0, 0.1, 30))
	walker.leave_at = 0.0
	walker._age = PmcAI.STAY_MIN
	walker._plan_wait = 0.0
	var way := PackedVector3Array([Vector3(0, 0.5, 30), Vector3(12, 0.5, 30)])
	_check(walker._reaches(way, Vector3(12.5, 0, 30)) and not walker._reaches(way, Vector3(26, 0, 30)),
		"an extract whose way stops short (across water) isn't one it can take")
	var died := [false]
	walker.health.died.connect(func() -> void: died[0] = true)
	var bags_before := RaidScope.nodes(main, &"loot_containers").size()
	var seen_exit := false
	var stood := 0
	for i in 2400:
		await physics_frame
		if not is_instance_valid(walker) or walker.left_raid:
			break
		seen_exit = seen_exit or walker.plan == PmcAI.Plan.EXIT
		stood += 1 if walker.plan == PmcAI.Plan.EXTRACT else 0
	var gone := not is_instance_valid(walker) or walker.left_raid
	await physics_frame
	await physics_frame
	_check(seen_exit and gone and not died[0], "at its leave time it walks to the extract and leaves (it was %s)" % ("gone" if gone else "still there"))
	_check(stood >= 55 and stood <= 90, "it stands in the extract for its extract_time first (%d frames of 60)" % stood)
	_check(RaidScope.nodes(main, &"loot_containers").size() == bags_before and RaidScope.nodes(main, &"enemies").size() == enemies_before,
		"leaving quietly: no body, no loot bag, not an enemy any more")
	near.free()

	# Hurt, no heals: it goes without waiting for its time. A shut extract is passed over for an open one.
	var shut: ExtractZone = make_zone.call(Vector3(22, 0, 30), 1.0)
	shut.needs_power = "test_switch"
	shut.set_open(false)
	var open_far: ExtractZone = make_zone.call(Vector3(-30, 0, 30), 1.0)
	var hurt := _blind_bot(Vector3(0, 0.1, 30))
	hurt.leave_at = 99999.0
	hurt._age = PmcAI.STAY_MIN
	hurt._heals_left = 0
	hurt.health.current = int(hurt.health.max_health * 0.3)
	hurt._plan_wait = 0.0
	var usable := hurt._usable_extracts()
	for i in 6:
		await physics_frame
	_check(usable == [open_far] and hurt.plan == PmcAI.Plan.EXIT and hurt.extract == open_far,
		"hurt with no heals it leaves early, by the open extract, not the shut one nearer (%s)" % [hurt.extract])
	# Other AI near an extract (0.36.14, the 0.36.8 rule again): a clear one is preferred; none clear, it takes none.
	shut.needs_power = ""
	shut.set_open(true)
	var guard := _spawn(SCAV_SCENE, Vector3(28, 0.1, 30)) as Scav
	guard.sight_range = 0.5
	guard.set_physics_process(false)
	await physics_frame
	hurt.extract = null
	hurt._set_plan(PmcAI.Plan.HOLD, 99.0)
	hurt._exit_retry = 0.0
	hurt._next_destination()
	_check(hurt.extract == open_far and hurt.plan == PmcAI.Plan.EXIT, "an extract with another AI within 40 m is passed over for a clear one")
	open_far.free()
	hurt.extract = null
	hurt._set_plan(PmcAI.Plan.HOLD, 99.0)
	hurt._next_destination()
	_check(hurt.extract == null and hurt.plan != PmcAI.Plan.EXIT, "with no clear extract it takes none and tries again later")
	for node: Node in [hurt, guard, shut]:
		node.free()
	for z: ExtractZone in zones:
		z.set_open(was_open[z])
	await physics_frame


func _section_hud() -> void:
	# HUD look (0.8.4 "Ammo Can"): its fonts load, a hit knocks health cubes off, a reload shows the tape.
	_check(HudStyle.font() != null and HudStyle.label_font() != null and HudStyle.tape_font() != null, "the HUD fonts load")
	# Pixel-perfect text (0.8.13): sizes 20/30/40/50 use Jersey 10/15/20/25 at exactly 1 screen pixel per font pixel.
	_check(String(HudStyle.FONT_PATHS[HudStyle.design_size(30)]).contains("Jersey15") and String(HudStyle.FONT_PATHS[HudStyle.design_size(50)]).contains("Jersey25")
		and HudStyle.font(30) != HudStyle.font(20) and HudStyle.cap_height(HudStyle.font(40), 40) == 20.0, "each text size uses its own Jersey design")
	var health_widget := HealthHUD.new(player)
	var ammo_widget := AmmoHUD.new(player)
	root.add_child(health_widget)
	root.add_child(ammo_widget)
	await _frames(2)
	player.health.heal(player.health.max_health)
	await _frames(2)
	var old_multiplier := player.health.damage_multiplier
	player.health.damage_multiplier = 1.0
	player.health.take_damage(25)
	player.health.damage_multiplier = old_multiplier
	await _frames(2)
	_check(health_widget._chips.size() == 2, "100 -> 75 HP knocks 2 cubes off the health bar (%d)" % health_widget._chips.size())
	player.health.heal(player.health.max_health)
	gun.is_reloading = true  # (a fake long reload: no ammo or sound needed)
	gun._reload_left = 99.0
	await _frames(10)
	_check(ammo_widget._reload_tape > 0.5, "reloading shows the RELOADING tape")
	gun.is_reloading = false
	# (0.41.61, owner) The fire mode's three bullets: all lit on full auto, one on a single-shot gun.
	var was_auto := gun.auto
	gun.auto = true
	var lit_auto := ammo_widget.fire_mode_lit()
	gun.auto = false
	_check(lit_auto == 3 and ammo_widget.fire_mode_lit() == 1, "the ammo plate lights 3 bullets on full auto, 1 on single fire")
	gun.auto = was_auto
	health_widget.queue_free()
	ammo_widget.queue_free()
	# (0.41.24, owner) Looking through a scope, the HUD is out of the way; back when you lower it.
	var scope_hud := main.get_node("HUD")
	var was_reticle: String = scope_hud.crosshair.reticle
	var behind: Array = [scope_hud.hotbar, scope_hud.health_hud, scope_hud.ammo_hud, scope_hud.timer_hud, scope_hud.kill_feed]
	for element: CanvasItem in behind:
		element.visible = true
	scope_hud.crosshair.visible = true
	scope_hud.crosshair.reticle = "scope"
	scope_hud._update_recording()
	_check(behind.all(func(e: CanvasItem) -> bool: return not e.visible) and scope_hud.crosshair.visible,
		"through a scope only the scope is left of the HUD")
	scope_hud.crosshair.reticle = ""
	scope_hud.kill_feed.visible = false
	scope_hud._update_recording()
	_check(scope_hud.kill_feed.visible and scope_hud.corner_version.visible, "and it comes back after")
	scope_hud.crosshair.reticle = was_reticle
	# Hotbar (0.8.6): the gun in your hands pops up; empty gun slots show a faint ghost of what goes there.
	var bar := HotbarHUD.new(player)
	root.add_child(bar)
	await _frames(20)
	_check(bar.held_slot() == 0 and bar.slot_rect(0).position.y < bar.slot_rect(2).position.y, "the held rifle's slot pops up above the others")
	_check(bar._ghost_icon(1) == HudStyle.PISTOL and bar._ghost_icon(3) == HudStyle.GRENADE and bar._ghost_icon(5).is_empty(), "empty slots ghost a pistol (2) and a grenade (4)")
	bar.queue_free()
	# Damage numbers (0.8.16): a marker the HUD draws in the pixel font (no blurry Label3D), gone after a moment.
	Effects.damage_number(main, player.global_position + Vector3(0, 1, -3), 28, true)
	var numbers := get_nodes_in_group(Effects.WORLD_LABELS).filter(func(n: Node) -> bool: return n.get_meta("label_kind", "") == "damage")
	_check(numbers.size() == 1 and numbers[0].get_meta("label_text") == "28" and numbers[0].get_meta("label_critical") and not numbers[0] is Label3D,
		"a damage number is a HUD-drawn marker (a headshot: 28, its own colour, no \"!\")")
	_check(HealthHUD.stamina_color(1.0) == HealthHUD.STAMINA_HIGH and HealthHUD.stamina_color(0.4) == HudStyle.HAZARD
		and HealthHUD.stamina_color(0.1) == HudStyle.BLOOD, "the stamina bar goes green, yellow, red as it runs down")
	await create_timer(Effects.DAMAGE_NUMBER_LIFE + 0.2).timeout
	_check(get_nodes_in_group(Effects.WORLD_LABELS).filter(func(n: Node) -> bool: return n.get_meta("label_kind", "") == "damage").is_empty(),
		"damage numbers disappear on their own")
	# Pause menu (0.8.14): the controls list is re-flowed to fit, with every control still in it.
	var listed := "WASD move · Mouse look · Click shoot · Right-click aim · R reload\nQ/E lean · F search/loot\nFind loot, then extract."
	var flowed := PauseMenuStyle.reflow(listed, HudStyle.font(20), 20, 200.0)
	var kept := true
	for item in ["WASD move", "Right-click aim", "R reload", "Q/E lean", "F search/loot", "Find loot, then extract."]:
		kept = kept and flowed.contains(item)
	_check(kept and flowed.count("\n") >= 3, "the pause menu's controls list re-flows without losing a control")
	# Timer (0.8.7): the timer reads the raid clock. Map (0.10.2): M opens and closes it, it shows the open extracts.
	var hud_node := main.get_node("HUD")
	var old_time := raid.time_left
	raid.time_left = 75.2
	_check(hud_node.timer_hud.text() == "01:16", "the raid timer shows 01:16 (%s)" % hud_node.timer_hud.text())
	raid.time_left = old_time
	# The pause menu never gets taller than the screen: with MIX open its rows scroll, every slider in the same look.
	var pause: PanelContainer = hud_node.menu
	var mix_button: Button = pause.get_node("Margin/VBox/VolumeRow/MixButton")
	mix_button.pressed.emit()
	PauseMenuStyle.fit(pause)
	_check(pause.get_combined_minimum_size().y <= pause.get_viewport_rect().size.y, "the pause menu fits the screen with MIX open (%d px)" % pause.get_combined_minimum_size().y)
	_check(GameSettings.mix.keys().all(func(key: String) -> bool:
		return pause.get_node("Margin/VBox/Mix_%s/Slider" % key).has_theme_stylebox_override("slider")), "every MIX slider has the menu's look")
	mix_button.pressed.emit()
	# The kill feed (0.18.9, owner): your kills show up in it, the oldest lines drop off, and they fade away.
	var feed: KillFeedHUD = hud_node.kill_feed
	feed._lines.clear()   # (earlier sections shot a scav or two)
	player.killed.emit("scav")
	player.killed.emit("boss")
	var two := feed.lines()
	for i in KillFeedHUD.MOST + 2:
		feed.add_kill("Someone", "Someone Else")
	var most := feed.lines().size()
	for line: Array in feed._lines:
		line[3] = 0.01
	feed._process(0.1)
	_check(two == PackedStringArray(["You killed Scav", "You killed Bon"]) and most == KillFeedHUD.MOST
		and feed.lines().is_empty(), "the kill feed shows your kills, keeps the last %d and fades them (%s)" % [KillFeedHUD.MOST, two])
	var map_hud: MapHUD = hud_node.map_hud
	var press := InputEventAction.new()
	press.action = "map"
	press.pressed = true
	hud_node._input(press)
	_check(map_hud.visible, "M opens the map (loot screen open: %s)" % hud_node.loot_ui.visible)
	_check(map_hud.open_extracts().size() == raid.open_extract_count, "the map shows the open extracts (%d)" % map_hud.open_extracts().size())
	_check(map_hud.get_viewport_rect().encloses(map_hud.map_rect()), "the map fits on screen")
	_check(map_hud.map_rect().end.y + 10.0 <= hud_node.hotbar.get_global_rect().end.y - HotbarHUD.SLOT_SIZE.y - HotbarHUD.RISE,
		"...and its frame stays clear of the hotbar's slots")
	hud_node.timer_hud.set_aside(true)
	_check(hud_node.timer_hud.get_global_rect().end.x > map_hud.get_viewport_rect().size.x - 20.0, "the timer moves to the corner beside the open inventory")
	hud_node.timer_hud.set_aside(false)
	# Polish: the crosshair's gap follows the gun's spread; a worn gun's stat bars show its wear.
	var xh: CrosshairHUD = hud_node.crosshair
	xh.gun = player.gun
	_check(xh.gun == player.gun and xh.target_gap() >= CrosshairHUD.BASE_GAP and xh.target_gap() <= CrosshairHUD.MAX_GAP, "the crosshair is tied to the gun in hand (gap %.1f)" % xh.target_gap())
	var fresh := ItemStack.new("rifle" if ItemDB.ITEMS.has("rifle") else "ak", 1)
	fresh.durability = ItemDB.max_durability(fresh.id)
	var worn_gun := ItemStack.new(fresh.id, 1)
	worn_gun.durability = int(ItemDB.max_durability(fresh.id) * 0.1)
	var bars := GunStatBars.new()
	bars.show_gun(worn_gun)
	var control_now: float = bars._values[3][1]
	var control_bare: float = bars._values[3][0]
	_check(control_now <= control_bare, "a worn gun's CONTROL bar shows a loss (%.3f vs %.3f)" % [control_now, control_bare])
	bars.free()
	# Floors: arrows for markers well above or below you, and the underground place you're in (polish).
	_check(MapHUD.vertical_hint(8.0, 0.0) == 1 and MapHUD.vertical_hint(-4.0, 0.0) == -1 and MapHUD.vertical_hint(2.0, 0.0) == 0,
		"the map's up/down hint: well above, well below, same floor")
	var saved_data := map_hud.data
	map_hud.data = {"offset": -180.0, "size": 360.0, "layers": MapHUD.LAYERS["Riptide"]}
	_check(map_hud.layer_at(Vector3(48, -4, 0)).get("name") == "CARGO HOLD" and map_hud.layer_at(Vector3(48, -8, 0)).get("name") == "ENGINE ROOM DECK"
		and map_hud.layer_at(Vector3(48, -18, 0)).get("name") == "SITE ZERO" and map_hud.layer_at(Vector3(48, 4, 0)).is_empty()
		and map_hud.layer_at(Vector3(-20, -4, 0)).is_empty(), "Riptide: the hold, the engine deck and Site Zero are found by where and how deep you are")
	map_hud.data = {"offset": -175.0, "size": 350.0, "layers": MapHUD.LAYERS["Bloxov Frontlines"]}
	for place: String in MapHUD.LAYERS:   # (0.41.24: each has a floor plan, and its names and stairs are inside it)
		for layer: Dictionary in MapHUD.LAYERS[place]:
			var r: Array = layer["rect"]
			var plan := load(MapHUD.PLANS % MapHUD.plan_id(layer)) as Texture2D
			_check(plan != null and plan.get_size() == Vector2(r[2] - r[0], r[3] - r[1]) * 4.0, "%s has its floor plan" % layer["name"])
			for spot: Array in layer["labels"] + layer["ups"]:
				_check(spot[1] > r[0] and spot[1] < r[2] and spot[2] > r[1] and spot[2] < r[3], "%s: %s is on the plan" % [layer["name"], spot[0]])
	_check(map_hud.view_rect({}).size.x == map_hud._size() and map_hud.view_rect(MapHUD.LAYERS["The Park"][0]).size.x < 160.0,
		"the map closes in on the underground place you're in")
	_check(map_hud.layer_at(Vector3(-75, -3.5, -20)).get("name") == "BUNKER" and map_hud.layer_at(Vector3(-75, 0, -20)).is_empty(),
		"Frontlines: the bunker under the town hall, not the hall above it")
	var was_at := player.global_position
	player.global_position = Vector3(-75, -3.5, -20)
	await _frames(2)   # (draws the underground view: no errors)
	player.global_position = was_at
	map_hud.data = saved_data
	await _frames(2)
	hud_node._input(press)
	_check(not map_hud.visible, "M closes the map")
	# O (0.11.1, owner): a list of the extracts open for you, only when you press it.
	var extracts: ExtractHUD = hud_node.extract_hud
	_check(not extracts.is_list_showing(), "the extract list is hidden until you press O")
	var press_o := InputEventAction.new()
	press_o.action = "extracts"
	press_o.pressed = true
	hud_node._input(press_o)
	_check(extracts.is_list_showing() and extracts.open_extracts().size() == raid.open_extract_count,
		"O shows the open extracts (%d)" % extracts.open_extracts().size())
	hud_node._input(press_o)
	_check(not extracts.is_list_showing(), "O again hides the list")

	# Escape (0.13.9): closes the inventory back to playing (a "click to keep playing" hint, not the pause menu,
	# since a browser won't recapture the mouse on Escape); Escape again, or Escape while playing, is the pause menu.
	var hud := main.get_node("HUD")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	loot_ui.open_for(null)
	loot_ui._menu.popup()
	hud._input(escape)
	_check(not loot_ui._menu.visible, "closing the inventory takes its right-click menu with it")
	hud._process(0.0)
	_check(not loot_ui.visible and not hud.menu.visible and hud.resume_pending, "Escape closes the inventory, back to playing (no pause menu)")
	hud._input(escape)
	hud._process(0.0)
	_check(hud.menu.visible and not hud.resume_pending, "Escape again opens the pause menu")
	paused = false

func _section_owner_rules() -> void:
	# Damage numbers use the damage actually dealt: an AK body shot on an armored Raider shows 20, not 25.
	var raider := _spawn(RAIDER_SCENE, player.global_position + Vector3(0, 0, 30))
	var dealt: int = (raider.get_node("Health") as Health).take_damage(ItemDB.item("ak")["damage"])
	_check(dealt == 20, "armored Raider takes (and shows) 20 from an AK body shot (%d)" % dealt)
	raider.queue_free()

	# Hotbar (owner, 0.8.1): 1-2 guns, 3 = all your meds (best fit, like H), 4-5 bindable (later: grenades), 6 = knife.
	inv.clear()
	inv.add("bandage", 2)
	inv.add("medkit", 1)
	_check(inv.heal_count() == 3 and not inv.can_bind("bandage") and inv.bind_to_hotbar("medkit") == -1 and not inv.hotbar.has("medkit"),
		"heals don't bind to keys: key 3 holds all of them (3)")
	var old_save := Profile.capture_inventory(inv)
	old_save["hotbar"] = ["bandage", "medkit", "", ""]
	Profile.apply_inventory(inv, old_save)
	_check(inv.hotbar == ["", "", "", ""], "old saves with heals on the hotbar load with them on key 3 instead")
	var bar := HotbarHUD.new(player)
	root.add_child(bar)
	var meds := bar.slot_info(2)
	var knife := bar.slot_info(5)
	# The meds slot shows what key 3 would use now: at full health a bandage (the closest fit), badly hurt the medkit.
	if not player.controls_locked():
		player.health.heal(100)
		player.health.take_damage(10)
		meds = bar.slot_info(2)
		_check(meds.get("item") == "bandage" and meds["icon"] == HudStyle.BANDAGE and meds["count"] == "x2", "meds slot: a scratch would use a bandage (x2)")
		player.health.take_damage(70)
		_check(bar.slot_info(2).get("item") == "medkit" and bar.slot_info(2)["icon"] == HudStyle.MED, "meds slot: badly hurt, it shows the medkit")
		player.health.heal(100)
	meds["count"] = "x3"
	_check(meds["count"] == "x3" and knife["icon"] == HudStyle.KNIFE and bar.slot_info(3)["state"] == "empty" and bar.slot_info(4)["state"] == "empty",
		"the hotbar shows meds on key 3, 4 and 5 empty, and the knife (V) last (%s %s)" % [meds["count"], knife["state"]])
	inv.take("bandage", 2)
	inv.take("medkit", 1)
	_check(bar.slot_info(2)["state"] == "out", "no heals left: the meds slot is crossed out")
	inv.add("bandage", 2)
	inv.add("medkit", 1)
	bar.queue_free()
	if not player.controls_locked():
		player.health.take_damage(10)
		player.use_hotbar(Inventory.MEDS_KEY)
		_check(player.is_healing() and inv.count_of("bandage") == 1, "key 3 uses the best-fitting heal (a bandage for a scratch)")
		player.heal_time_left = 0.0

	# "Put in" a full container says so instead of doing nothing.
	var full := LootContainer.spawn_bag(main, player.global_position + Vector3(3, 0, 0), "Full Bag", [["phone", 1]])
	while full.grid.add("phone", 1) == 0:
		pass
	loot_ui.close()
	loot_ui.open_for(full)
	await _frames(2)
	inv.pockets.add("gold_watch")
	loot_ui.quick_move(inv.pockets, inv.find("gold_watch")[1])
	_check(inv.count_of("gold_watch") == 1 and loot_ui._info_label.text.begins_with("No room"), "putting into a full bag says \"No room\" (%s)" % loot_ui._info_label.text)
	# 0.15.19 (owner): right-click has "Drop" (on the ground) while looting too.
	var watch: ItemStack = inv.find("gold_watch")[1]
	loot_ui.open_menu(inv.pockets, watch)
	var labels := []
	for i in loot_ui._menu.item_count:
		labels.append(loot_ui._menu.get_item_text(i))
	loot_ui._menu.hide()
	loot_ui.drop_to_ground(inv.pockets, watch)
	_check(labels.has("Drop") and labels.any(func(t: String) -> bool: return t.begins_with("Put in")) and inv.count_of("gold_watch") == 0
		and full.grid.count_of("gold_watch") == 0, "while looting, right-click offers Drop as well as Put in (%s)" % ", ".join(labels))
	# 0.16.10 (owner): drag an item out onto empty space to drop it; letting go on a panel keeps it.
	var corner := Vector2(4, 4)
	_check(not loot_ui._over_panels(corner) and loot_ui._over_panels(loot_ui._columns.get_global_rect().get_center()),
		"the screen corner is empty space, the middle of the inventory isn't")
	inv.pockets.add("gold_watch")
	var dragged: ItemStack = inv.find("gold_watch")[1]
	loot_ui.start_drag(inv.pockets, dragged, Vector2(GridView.CELL, GridView.CELL) * 0.5)
	var away := InputEventMouseMotion.new()
	away.position = root.get_screen_transform() * corner
	away.global_position = away.position
	Input.parse_input_event(away)
	Input.flush_buffered_events()
	loot_ui._update_drag()
	loot_ui._finish_drag()
	_check(inv.count_of("gold_watch") == 0, "dragging an item onto empty space drops it on the ground")
	# 0.36.28 (owner): the empty space beside the panels counts too (the panel row stretches to the footer's width,
	# so with only your own inventory open the whole right side used to do nothing).
	loot_ui.close()
	loot_ui.open_for(null)
	await _frames(2)
	var right_edge := 0.0
	for panel: Control in loot_ui._columns.get_children():
		if panel.visible:
			right_edge = maxf(right_edge, panel.get_global_rect().end.x)
	var beside := Vector2(right_edge + 40.0, loot_ui._columns.get_global_rect().get_center().y)
	_check(not loot_ui._over_panels(beside) and loot_ui._over_panels(loot_ui._close_button.get_global_rect().get_center()),
		"the empty space beside your own inventory is empty space, the CLOSE button isn't")
	loot_ui.close()
	full.queue_free()  # (the medkit bag despawned by itself once emptied)


func _section_senses() -> void:
	# Hearing: an unaware scav walks over to investigate roughly where a sound was; it doesn't lock on to you.
	var far_spot := player.global_position + Vector3(0, 0, 14)
	var scav := _spawn(SCAV_SCENE, far_spot) as Scav
	scav.look_at(far_spot + Vector3(0, 0, 10))  # facing away from the player
	scav._wander_time = 99.0
	scav._wander_dir = Vector3.ZERO
	await physics_frame
	scav.hear_noise(player.global_position, 20.0)
	_check(scav.state == Scav.State.INVESTIGATE, "a scav that hears you comes to investigate (not instantly fighting)")
	_check(scav._goal.distance_to(player.global_position) <= scav.noise_uncertainty + 0.01, "it heads roughly where the sound was")
	scav.hear_noise(player.global_position + Vector3(0, 0, 200), 20.0)
	_check(scav._goal.distance_to(player.global_position) <= scav.noise_uncertainty + 0.01, "sounds out of earshot are ignored")
	scav.queue_free()

	# Losing sight: a scav fighting you goes to where it last saw you and searches; it doesn't track you.
	var hunter := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 10)) as Scav
	_face_player(hunter)
	await physics_frame
	var seen_at := player.global_position
	player.teleport_to(player.global_position + Vector3(80, 0, 0))  # far out of sight range
	await create_timer(0.25).timeout  # let its sight check notice you're gone
	hunter._alert(seen_at)
	hunter._set_state(Scav.State.ENGAGE)
	var reached := false
	for i in 300:
		await physics_frame
		if hunter.state == Scav.State.SEARCH:
			reached = true
			break
	_check(reached and hunter.global_position.distance_to(seen_at) < 3.0,
		"lost sight: it goes to where it last saw you and searches (%.1f m away)" % hunter.global_position.distance_to(seen_at))
	# 0.12.14: it hunts around that spot (30 s in the game; shortened here), checking places, then patrols, wary.
	_check(hunter._hunting, "...and hunts for you around there")
	hunter.hunt_time = 5.0
	hunter.notices_bodies = false   # (one left by an earlier section would start it searching again)
	var start_spot := hunter.global_position
	var roamed := 0.0
	for i in int((hunter.hunt_time + 0.5) * 60):
		await physics_frame
		roamed = maxf(roamed, hunter.global_position.distance_to(start_spot))
	_check(roamed > 2.5, "it walks around checking spots nearby (up to %.1f m away)" % roamed)
	_check(hunter.state == Scav.State.IDLE and hunter._wary_left > 0.0, "after searching a while it goes back to wandering, wary")
	hunter.queue_free()
	# 0.12.36 (owner: indoors it lost you the moment you broke line of sight): nearby, it still knows where you are
	# for a few seconds after losing sight, and sees you again the moment you're in view.
	var track_home := player.global_position
	player.teleport_to(Vector3(30, 0.1, -30))
	await _frames(5)
	var tracker := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 12)) as Scav
	_face_player(tracker)
	tracker.shot_damage = 0
	await physics_frame
	tracker._alert(player.global_position)
	tracker._set_state(Scav.State.ENGAGE)
	await _frames(20)
	var wall := _block(player.global_position + Vector3(0, 1.5, 6), Vector3(10, 3, 0.5))
	await _frames(12)
	var moved_to := player.global_position + Vector3(4, 0, 0)
	player.teleport_to(moved_to)
	await _frames(30)
	_check(tracker._last_seen.distance_to(moved_to) < 0.5 and tracker._lost_sight_time > 0.0,
		"out of sight close by, it still knows where you went for a few seconds (%.1f m off, lost %.2f s)" % [tracker._last_seen.distance_to(moved_to), tracker._lost_sight_time])
	wall.queue_free()
	await _frames(12)
	_check(tracker._lost_sight_time == 0.0, "...and sees you again the moment you're in view")
	player.teleport_to(Vector3(30, 0.1, -30))
	tracker.queue_free()
	# Its first instinct in the open is to shoot, not run for cover (0.12.36, owner).
	var opener := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 40)) as Scav
	_face_player(opener)
	opener.shot_damage = 0
	opener.flank_chance = 0.0
	var opener_shots := [0]
	opener.fired.connect(func(_end: Vector3) -> void: opener_shots[0] += 1)
	await physics_frame
	opener._alert(player.global_position)
	var first_plan := Scav.Tactic.NONE
	var shots_before_moving := -1
	for i in 60 * 3:
		await physics_frame
		if first_plan == Scav.Tactic.NONE and opener.tactic != Scav.Tactic.NONE:
			first_plan = opener.tactic
		if shots_before_moving < 0 and opener._cover_phase == Scav.Cover.MOVING:
			shots_before_moving = opener_shots[0]
	_check(first_plan == Scav.Tactic.STAND and opener_shots[0] > 0 and shots_before_moving != 0,
		"out of chase range in the open it shoots first, cover after (%d shots before moving)" % shots_before_moving)
	opener.queue_free()
	# 0.17.9 (owner: a Raider ran off the moment it saw him): even a Raider set to always flank, and from far off,
	# opens fire before any flank or cover run.
	for far in [20.0, 50.0]:
		var raider_opener := _spawn(RAIDER_SCENE, player.global_position + Vector3(0, 0, far)) as Scav
		_face_player(raider_opener)
		raider_opener.shot_damage = 0
		raider_opener.flank_chance = 1.0
		raider_opener._since_threat = 100.0
		var r_shots := [0]
		raider_opener.fired.connect(func(_end: Vector3) -> void: r_shots[0] += 1)
		await physics_frame
		raider_opener._alert(player.global_position)
		var ran_at := -1
		var ran_away := false
		for i in 60 * 8:
			await physics_frame
			if ran_at < 0 and raider_opener._cover_phase in [Scav.Cover.MOVING, Scav.Cover.FLANKING]:
				ran_at = r_shots[0]
			if raider_opener.global_position.distance_to(player.global_position) > far + 3.0:
				ran_away = true
			if r_shots[0] > 0 and ran_at < 0:
				break
		_check(r_shots[0] > 0 and ran_at != 0 and not ran_away,
			"a Raider %d m off shoots first, never runs on first sight (%d shots, %d before a cover/flank run)" % [far, r_shots[0], ran_at])
		raider_opener.queue_free()
	# ...and from there it strafes to cover still shooting (0.12.37, owner), unlike other cover runs.
	var strafer := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 40)) as Scav
	_face_player(strafer)
	strafer.shot_damage = 0
	strafer.flank_chance = 0.0
	# (0.40.28: wider and taller, so there's a spot behind it that hides the head too, not just the chest)
	var _cover_spot := _block(strafer.global_position + Vector3(4, 1.2, 1.5), Vector3(3.0, 2.4, 1.5))
	var strafe_shots := [0]
	strafer.fired.connect(func(_end: Vector3) -> void:
		if strafer._cover_phase == Scav.Cover.MOVING:
			strafe_shots[0] += 1)
	await physics_frame
	strafer._alert(player.global_position)
	var strafed := false
	for i in 60 * 6:
		await physics_frame
		strafed = strafed or (strafer._cover_phase == Scav.Cover.MOVING and strafer._strafe_to_cover)
	_check(strafed and strafe_shots[0] > 0, "out in the open it strafes to cover still shooting (%d shots on the way)" % strafe_shots[0])
	strafer.queue_free()
	_cover_spot.queue_free()
	# On its way to cover and you come at it, or you show up after it lost you: it stops and fights (0.14.11, owner:
	# one kept repositioning while he walked right up to it).
	var runner := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 30)) as Scav
	_face_player(runner)
	runner.shot_damage = 0
	var runner_shots := [0]
	runner.fired.connect(func(_end: Vector3) -> void: runner_shots[0] += 1)
	await physics_frame
	runner._alert(player.global_position)
	runner._set_state(Scav.State.ENGAGE)
	var send_off := func() -> void:
		runner.tactic = Scav.Tactic.COVER
		runner._cover_point = runner.global_position + Vector3(20, 0, 10)
		runner._cover_phase = Scav.Cover.MOVING
		runner._strafe_to_cover = false
		runner._note_move_start()
	await _frames(12)
	send_off.call()
	await _frames(20)
	_check(runner._cover_phase == Scav.Cover.MOVING, "a cover run with you in view 30 m off carries on")
	player.teleport_to(runner.global_position + Vector3(0, 0, -8))
	await _frames(6)
	_check(runner._cover_phase != Scav.Cover.MOVING, "...but stops when you come up close")
	runner_shots[0] = 0
	await _frames(60 * 2)
	_check(runner_shots[0] > 0, "...and it shoots at you (%d shots)" % runner_shots[0])
	player.teleport_to(runner.global_position + Vector3(0, 0, -25))
	var blind := _block(runner.global_position + Vector3(0, 1.5, -3), Vector3(10, 3, 0.5))
	await _frames(12)
	send_off.call()
	await _frames(20)
	_check(runner._cover_phase == Scav.Cover.MOVING and runner._move_seen_from == INF, "a run that starts with you out of sight")
	blind.queue_free()
	await _frames(12)
	_check(runner._cover_phase != Scav.Cover.MOVING, "...stops when you show up in range")
	runner.queue_free()
	player.teleport_to(track_home)


func _section_spotting() -> void:
	# Far away it takes a while to notice you; up close almost instantly.
	var far := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 32)) as Scav
	_face_player(far)
	far._wander_time = 99.0
	far._wander_dir = Vector3.ZERO
	await create_timer(0.4).timeout
	_check(far.state == Scav.State.IDLE, "a scav 32 m away hasn't noticed you after 0.4 s")
	await create_timer(2.5).timeout
	_check(far.state != Scav.State.IDLE, "...but does after a couple of seconds in view")
	far.queue_free()
	# 0.34.6: three trees beside the line between you, 32 m apart: it doesn't spot you (the woods hide you).
	var woods := BoxMap.new()
	woods.colors = PackedColorArray([Color.BROWN])
	woods.colour_names = PackedStringArray(["trunk"])
	var trunks := PackedFloat32Array()
	for z in [8.0, 16.0, 24.0]:
		var at := player.global_position + Vector3(1.0, 2.0, z)
		trunks.append_array([at.x, at.y, at.z, 0.4, 4, 0.4, 0, 0, 0, 0])
	woods.boxes = trunks
	main.add_child(woods)
	_check(woods.trees_between(player.global_position, player.global_position + Vector3(0, 0, 32), 1.5) == 3
		and woods.trees_between(player.global_position, player.global_position + Vector3(0, 0, 32), 0.5) == 0
		and woods.trees_between(player.global_position, player.global_position + Vector3(0, 0, 12), 1.5) == 1,
		"the map counts the trees beside a line, between its ends")
	var hidden := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 32)) as Scav
	_face_player(hidden)
	hidden._wander_time = 99.0
	hidden._wander_dir = Vector3.ZERO
	await create_timer(3.0).timeout
	_check(hidden.state == Scav.State.IDLE and hidden._can_see, "...a scav 32 m away through three trees doesn't spot you (it could see you)")
	hidden.queue_free()
	woods.free()
	var near := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 4)) as Scav
	_face_player(near)
	near._wander_time = 99.0
	near._wander_dir = Vector3.ZERO
	await create_timer(0.45).timeout
	_check(near.state != Scav.State.IDLE, "a scav 4 m away notices you almost instantly")
	near.queue_free()

	# A bullet passing close to a scav that's too far to hear the shot still gets its attention.
	var distant := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 45)) as Scav
	distant.look_at(distant.global_position + Vector3(0, 0, 10))  # facing away
	distant._wander_time = 99.0
	distant._wander_dir = Vector3.ZERO
	gun.noise_radius = 20.0  # (a quiet gun: the AK carries 50 m now, and the test map is small)
	await physics_frame
	_check(distant.global_position.distance_to(player.global_position) > gun.noise_radius, "the scav is out of earshot")
	gun.base_spread_deg = 0.0
	gun.hip_spread_deg = 0.0
	_aim(distant.global_position + Vector3(1.2, 1.2, 0))  # just past its shoulder
	await physics_frame
	gun.in_mag = gun.mag_size
	gun.shoot_once()
	_check(distant.state == Scav.State.ALERT, "a near miss alerts it even out of earshot")
	distant.queue_free()
	gun._apply_weapon(gun.weapon)

	# Shot while unaware (from behind): it's startled, turns and shoots back quickly instead of dying before it reacts.
	var victim := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 20)) as Scav
	victim.look_at(victim.global_position + Vector3(0, 0, 10))  # facing away
	victim._wander_time = 99.0
	victim._wander_dir = Vector3.ZERO
	victim.shot_damage = 0
	var shots := [0]
	victim.fired.connect(func(_end: Vector3) -> void: shots[0] += 1)
	await physics_frame
	victim.health.take_damage(10, player.global_position)
	_check(victim.state == Scav.State.ALERT and victim._reaction == victim.startle_reaction_time, "getting shot startles an unaware scav")
	for i in int((victim.startle_reaction_time + victim.aim_time + 0.1) * 60):
		await physics_frame
	_check(shots[0] > 0, "a startled scav shoots back within about half a second")
	victim.queue_free()

	# 0.34.9: the reaction time scales with distance (quick up close, slow far off).
	var far_react := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 45)) as Scav
	far_react.set_physics_process(false)
	far_react._alert(player.global_position)
	var far_time := far_react._reaction
	var far_limit := far_react.reaction_time_far
	_check(is_equal_approx(far_time, far_limit),
		"a scav 45 m off needs the full far reaction time (%.2f s)" % far_time)
	far_react.queue_free()
	var near_react := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 4)) as Scav
	near_react.set_physics_process(false)
	near_react._alert(player.global_position)
	_check(near_react._reaction < far_limit * 0.5,
		"a scav 4 m off reacts much faster than one far off (%.2f s)" % near_react._reaction)
	near_react.queue_free()

	# 0.34.9: re-acquiring you in a fight (a quick pass behind a window) makes it line the shot up again,
	# instead of firing the instant you reappear, even from an already-primed AI.
	var peek := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 20)) as Scav
	_face_player(peek)
	peek.shot_damage = 0
	peek._wander_time = 99.0
	peek._wander_dir = Vector3.ZERO
	await physics_frame
	peek._set_state(Scav.State.ENGAGE)
	peek._can_see = false
	peek._blind_time = peek.reacquire_grace + 0.2
	await create_timer(0.25).timeout
	_check(peek._prep_left > 0.0 and peek._snap_shot,
		"re-acquiring you in a fight adds a prep delay before it fires")
	peek._set_state(Scav.State.IDLE)
	_check(peek._prep_left == 0.0 and not peek._snap_shot, "leaving a fight clears the prep delay")
	peek.queue_free()


func _section_close_range() -> void:
	# Point blank (even standing right on its gun barrel), a scav's shots still hit.
	var scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 0.9)) as Scav
	_face_player(scav)
	scav.set_physics_process(false)
	scav._target = player
	scav.point_blank_accuracy = 1.0   # (this checks the bullet's path, not the dice: 90% could roll 3 of 6)
	await physics_frame
	var hp := player.health.current
	var hits := 0
	for i in 6:
		var before := player.health.current
		scav._fire_at_target(0.9)
		if player.health.current < before:
			hits += 1
	_check(hits >= 4, "point-blank scav shots hit (%d of 6)" % hits)
	player.health.heal(player.health.max_health)
	scav.queue_free()
	player.teleport_to(START_SPOT)  # the hits knocked the player back; start the next check still
	await physics_frame

	# Too close: it backs off instead of walking into you.
	var pusher := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 1.8)) as Scav
	_face_player(pusher)
	pusher._alert(player.global_position)
	pusher._set_state(Scav.State.ENGAGE)
	pusher.shot_damage = 0  # just watching it move
	for i in 90:
		await physics_frame
	var gap := pusher.global_position.distance_to(player.global_position)
	_check(gap >= pusher.min_distance - 0.3 and gap < pusher.min_distance + 2.5, "a scav that's too close backs off to about %.0f m (%.1f m)" % [pusher.min_distance, gap])
	pusher.queue_free()
	player.health.heal(player.health.max_health)


func _section_bushes_bars() -> void:
	# Bushes (0.18.3, owner: all walk-through, but slower; they stopped the scavs' shots): people and bullets pass,
	# the AI can't see through them but its shots go through; inside one you're slower. Barred windows: they stop
	# people and vaulting, not bullets. A low ledge (0.25 m) is stepped onto without jumping.
	var map := BoxMap.new()
	map.colors = PackedColorArray([Color(0.5, 0.5, 0.5), BoxMap.BUSH_COLOUR])
	var spot := Vector3(40, 0, -40)   # (the vault test's flat ground: the ledge and the bars; the bush further on)
	var back := player.global_position
	player.teleport_to(spot + Vector3(0, 0.1, 8))
	await create_timer(0.2).timeout
	var bush := player.global_position + Vector3(0, 1.0, 5)
	map.boxes = PackedFloat32Array([bush.x, bush.y, bush.z, 4, 2, 1, 0, 0, 1, 3,
		spot.x, 0.125, spot.z + 3.0, 3, 0.25, 2, 0, 0, 0, 1])
	map.bar_boxes = PackedFloat32Array([spot.x + 4, 1.5, spot.z, 0.5, 1.4, 1.5, 0])
	main.add_child(map)
	var scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 10)) as Scav
	_face_player(scav)
	scav.set_physics_process(false)
	scav._target = player
	scav.accuracy_near = 1.0
	scav.accuracy_far = 1.0
	await physics_frame
	await physics_frame
	var space := (main as Node3D).get_world_3d().direct_space_state
	var through := space.intersect_ray(PhysicsRayQueryParameters3D.create(bush + Vector3(0, 0, -3), bush + Vector3(0, 0, 3), 1 | 2 | 4))
	_check(through.is_empty() and map.get_node_or_null("BushLeaves") != null, "bushes don't block people or bullets")
	_check(scav._has_line_of_sight() and scav._leaves_in_way(), "the AI can't see you through a bush")
	var hp := player.health.current
	for i in 4:
		scav._fire_at_target(10.0)
	_check(player.health.current < hp, "...but its shots go through one (%d -> %d)" % [hp, player.health.current])
	scav.queue_free()
	player.health.heal(player.health.max_health)
	player.teleport_to(bush + Vector3(0, -0.9, 0))
	await create_timer(0.2).timeout
	var slow := player._target_velocity(Vector2(0, -1)).length()
	_check(BoxMap.in_bush(player), "standing in a bush counts as in it")
	player.teleport_to(spot + Vector3(0, 0.1, 0))
	await create_timer(0.2).timeout
	var fast := player._target_velocity(Vector2(0, -1)).length()
	_check(not BoxMap.in_bush(player) and slow < fast * 0.8, "slower in a bush (%.1f vs %.1f m/s)" % [slow, fast])
	# Bars: bullets through, people and vaulting not.
	var bar := spot + Vector3(4, 1.5, 0)
	_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(bar + Vector3(-2, 0, 0), bar + Vector3(2, 0, 0), 1 | 4)).is_empty(),
		"bullets go through barred windows")
	_check(player.test_move(player.global_transform, Vector3(5, 0, 0)), "players can't walk through barred windows")
	# The ledge: walked onto.
	player.rotation.y = PI
	Input.action_press("move_forward")
	await create_timer(1.2).timeout
	Input.action_release("move_forward")
	_check(player.global_position.y > 0.2 and player.global_position.z > spot.z + 2.2,
		"a 25 cm ledge is stepped onto (at %s)" % player.global_position)
	map.queue_free()
	await physics_frame
	player.teleport_to(back)
	await create_timer(0.2).timeout


## The world reacts (0.22.0): hanging lamps swing when a head, a shot or a blast knocks them; cans and bottles get
## kicked about; curtains part. All looks only, client-side: none of it runs on the game server (headless).
func _section_reacts() -> void:
	player.global_position = Vector3(30, 0.1, -25)   # (open ground, away from the target dummy and the map's edge)
	player.velocity = Vector3.ZERO
	await create_timer(0.5).timeout
	var ground := player.global_position
	var lamps: Node3D = load("res://scripts/swing_lamps.gd").new()
	lamps.data = PackedFloat32Array([ground.x, ground.y + 3.2, ground.z, 1.0, 0, ground.x + 6.0, ground.y + 4.0, ground.z, 2.0, 1])
	main.add_child(lamps)
	_check(not lamps.is_in_group(Reacts.GROUP), "no swinging lamps on the game server (headless)")
	lamps.queue_free()
	lamps = load("res://scripts/swing_lamps.gd").new()
	lamps.set_meta(&"force_reacts", true)
	lamps.data = PackedFloat32Array([ground.x, ground.y + 3.2, ground.z, 1.0, 0, ground.x + 6.0, ground.y + 4.0, ground.z, 2.0, 1])
	main.add_child(lamps)
	await physics_frame
	var rest: Vector3 = lamps.bulb_at(0)
	for i in 30:
		await physics_frame
	_check(lamps.bulb_at(0).distance_to(rest) < 0.001, "a lamp hung over your head stays still while you stand under it")
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	var most := 0.0
	for i in 40:
		await physics_frame
		most = maxf(most, lamps.bulb_at(0).distance_to(rest))
	_check(most > 0.05, "jumping into a hanging lamp swings it (%.2f m)" % most)
	var far_rest: Vector3 = lamps.bulb_at(1)
	Reacts.shot(main, far_rest + Vector3(0, 0, -5), far_rest + Vector3(0, 0, 5))
	for i in 20:
		await physics_frame
	_check(lamps.bulb_at(1).z - far_rest.z > 0.05, "a shot going past a lamp swings it the way the shot went")
	for i in 1200:
		await physics_frame
	_check(lamps.bulb_at(0).distance_to(rest) < 0.01 and lamps.bulb_at(1).distance_to(far_rest) < 0.01,
		"swinging lamps slow back to still")
	lamps.queue_free()
	# Cans and bottles: one at your feet's way, one off to the side for a grenade.
	var ahead := -player.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var can_at := ground + ahead * 1.2
	var kicks: Node3D = load("res://scripts/kickables.gd").new()
	kicks.set_meta(&"force_reacts", true)
	kicks.data = PackedFloat32Array([can_at.x, ground.y, can_at.z, 30.0, 0, ground.x - 5.0, ground.y, ground.z, 80.0, 1])
	main.add_child(kicks)
	await physics_frame
	var bottle_start: Vector3 = kicks.pos[1]
	Input.action_press("move_forward")
	for i in 50:
		await physics_frame
	Input.action_release("move_forward")
	_check((kicks.pos[0] - can_at).dot(ahead) > 0.4, "walking into a can kicks it the way you're going (%.2f m)" % (kicks.pos[0] - can_at).dot(ahead))
	Reacts.blast(main, bottle_start + Vector3(1.0, 0.0, 0.0), 4.0)
	var top := 0.0
	for i in 20:
		await physics_frame
		top = maxf(top, kicks.pos[1].y - bottle_start.y)
	_check(top > 0.3 and kicks.pos[1].x < bottle_start.x, "a blast throws a bottle up and away (%.2f m up)" % top)
	for i in 600:
		await physics_frame
	_check(kicks._awake.is_empty(), "kicked cans come to rest")
	_check(absf(kicks.pos[0].y - (ground.y + 0.035)) < 0.08 and absf(kicks.pos[1].y - (ground.y + 0.04)) < 0.08,
		"and lie on the ground, not in it or floating (%.2f, %.2f above it)" % [kicks.pos[0].y - ground.y, kicks.pos[1].y - ground.y])
	kicks.queue_free()
	# Curtains: one mesh of sheets, never anything that collides.
	var cloth: Node3D = load("res://scripts/cloth.gd").new()
	cloth.set_meta(&"force_reacts", true)
	cloth.data = PackedFloat32Array([ground.x, ground.y + 1.2, ground.z + 3.0, 1.0, 1.8, 90.0, 0.8])
	cloth.colors = PackedColorArray([Color(0.3, 0.4, 0.5)])
	main.add_child(cloth)
	await physics_frame
	var sheet := cloth.get_child(0) as MeshInstance3D
	_check(sheet != null and sheet.mesh.get_faces().size() == 8 * 5 * 6, "a curtain is one hanging sheet")
	_check(Reacts.pushers(cloth)[0].w > 0.0, "and the player pushes curtains and bushes aside")
	cloth.queue_free()
	# Blinds (0.23.4, owner: climb through the motel's windows, the blinds swing aside): one hung across your way,
	# its into-the-room side ahead of you.
	var blind_at := player.global_position + ahead * 1.5
	var blind_data := PackedFloat32Array([blind_at.x, blind_at.y + 2.2, blind_at.z, rad_to_deg(atan2(ahead.x, ahead.z)),
		1.4, 1.8, 0.0])
	var blinds: Node3D = load("res://scripts/blinds.gd").new()
	blinds.data = blind_data
	main.add_child(blinds)
	_check(not blinds.is_in_group(Reacts.GROUP) and blinds.get_child_count() == 0, "no blinds on the game server (headless)")
	blinds.queue_free()
	blinds = load("res://scripts/blinds.gd").new()
	blinds.set_meta(&"force_reacts", true)
	blinds.data = blind_data
	main.add_child(blinds)
	await physics_frame
	var swung := 0.0
	Input.action_press("move_forward")
	for i in 60:
		await physics_frame
		# (the first big swing: walking on past, they can swing back the other way; 0.37.0, characters walk faster)
		if absf(swung) < 0.6 and absf(blinds.swing[0]) > absf(swung):
			swung = blinds.swing[0]
	Input.action_release("move_forward")
	_check(swung < -0.6, "walking through blinds swings them up and away from you (%.2f rad)" % swung)
	for i in 300:
		await physics_frame
	_check(absf(blinds.swing[0]) < 0.01, "and they settle back after")
	blinds.queue_free()
	# Flags (0.26.1, owner: the flag should wave instead of being stiff): one waving sheet per flag, never on the game
	# server, never anything that collides.
	var flag_data := PackedFloat32Array([ground.x, ground.y + 6.0, ground.z + 4.0, 90.0, 1.8, 1.36])
	var flags: Node3D = load("res://scripts/flags.gd").new()
	flags.data = flag_data
	flags.pictures = PackedStringArray(["res://assets/textures/flags/big_house_3_0.png"])
	main.add_child(flags)
	_check(flags.get_child_count() == 0, "no flags on the game server (headless)")
	flags.queue_free()
	flags = load("res://scripts/flags.gd").new()
	flags.set_meta(&"force_reacts", true)
	flags.data = flag_data
	flags.pictures = PackedStringArray(["res://assets/textures/flags/big_house_3_0.png"])
	main.add_child(flags)
	var cloth_flag := flags.get_child(0) as MeshInstance3D
	_check(cloth_flag != null and cloth_flag.mesh.get_faces().size() == 3 * 2 * 18 * 4
		and (cloth_flag.material_override as ShaderMaterial).get_shader_parameter(&"picture") is Texture2D,
		"a flag is one waving sheet with its picture")
	_check(not flags.find_children("*", "CollisionObject3D", true, false), "and nothing on it collides")
	flags.queue_free()
	# Moving parts (0.28.0, owner: give the world some life): a clock's pendulum swings and ticks near you, nothing on
	# it collides, and the game server draws none of it.
	var mover_data := PackedFloat32Array([ground.x, ground.y + 1.5, ground.z + 2.0, 0.0, 0.0, 0.0, 1.0, 1.0])
	var movers: Node3D = load("res://scripts/movers.gd").new()
	movers.data = mover_data
	movers.models = PackedStringArray(["res://assets/models/movers/big_house_1_0.glb"])
	main.add_child(movers)
	_check(movers.get_child_count() == 0, "no moving parts on the game server (headless)")
	movers.queue_free()
	movers = load("res://scripts/movers.gd").new()
	movers.set_meta(&"force_reacts", true)
	movers.data = mover_data
	movers.models = PackedStringArray(["res://assets/models/movers/big_house_1_0.glb"])
	main.add_child(movers)
	var swung_to := 0.0
	for _k in 40:
		await physics_frame
		swung_to = maxf(swung_to, absf(movers.parts[0].basis.x.y))
	_check(movers.parts[0].get_child_count() == 2 and swung_to > 0.01,
		"a clock's pendulum swings (%.3f) and has its tick" % swung_to)
	_check(movers._tick[0] != null and movers._tick[0].bus == Hearing.world_bus(),
		"a clock's tick is on the World bus, not a missing SFX one (0.30.3)")
	_check(not movers.find_children("*", "CollisionObject3D", true, false), "and nothing that moves collides")
	movers.queue_free()
	# Crows and blowing leaves: drawn only on players' screens, nothing on them collides.
	var birds: Node3D = load("res://scripts/birds.gd").new()
	birds.set_meta(&"force_reacts", true)
	birds.data = PackedFloat32Array([ground.x, ground.y, ground.z, 5.0])
	main.add_child(birds)
	await physics_frame
	var crows := birds.get_node_or_null("Crows") as MultiMeshInstance3D
	_check(crows != null and crows.multimesh.instance_count == 5
		and birds.positions[0].y > ground.y + 15.0, "crows circle high over their spot")
	birds.queue_free()
	# Leaves (0.28.10, owner: "make sure they actually come down from trees"): only from a leafy tree near you.
	var leaf_place := Node3D.new()
	main.add_child(leaf_place)
	var leaf_trees: Node3D = load("res://scripts/trees.gd").new()
	leaf_trees.data = PackedFloat32Array([ground.x + 5.0, ground.y, ground.z, 4.0, 4.0, 1, 0.0])   # a pine
	leaf_place.add_child(leaf_trees)
	var drift: Node3D = load("res://scripts/drift.gd").new()
	drift.set_meta(&"force_reacts", true)
	leaf_place.add_child(drift)
	await physics_frame
	await physics_frame
	_check(drift.leaves != null and drift.crowns.is_empty() and not drift.drop_leaf(ground),
		"no leaves where there's no leafy tree (pines don't drop them)")
	leaf_place.queue_free()
	await physics_frame
	leaf_place = Node3D.new()
	main.add_child(leaf_place)
	leaf_trees = load("res://scripts/trees.gd").new()
	leaf_trees.data = PackedFloat32Array([ground.x + 5.0, ground.y, ground.z, 4.0, 4.0, 0, 0.0])   # a broadleaf
	leaf_place.add_child(leaf_trees)
	drift = load("res://scripts/drift.gd").new()
	drift.set_meta(&"force_reacts", true)
	leaf_place.add_child(drift)
	await physics_frame
	await physics_frame
	_check(drift.crowns.size() == 1 and drift.drop_leaf(ground) and not drift.drop_leaf(ground + Vector3(200, 0, 0))
		and not drift.find_children("*", "CollisionObject3D", true, false),
		"a leaf comes down off a leafy tree near you, none far from the trees, and nothing on them collides")
	leaf_place.queue_free()
	# The hideout's life (0.28.5): steam, the stove's fire, the TV's picture, dust. None on a headless run.
	var life: Node3D = load("res://scripts/hideout_life.gd").new()
	for key: StringName in [&"steam", &"fire", &"tv", &"dust"]:
		life.set_meta(key, ground + Vector3(0, 1, 0))
	main.add_child(life)
	_check(life.get_child_count() == 0, "no hideout steam or dust on a headless run")
	life.queue_free()
	life = load("res://scripts/hideout_life.gd").new()
	life.set_meta(&"force_reacts", true)
	for key: StringName in [&"steam", &"fire", &"tv", &"dust", &"drip", &"pipes", &"generator"]:
		life.set_meta(key, ground + Vector3(0, 1, 0))
	life.set_meta(&"rat", ground)
	life.set_meta(&"rat_to", ground + Vector3(3, 0, 0))
	main.add_child(life)
	await physics_frame
	_check(life.steam != null and life.dust != null and life.glows.size() == 1
		and not life.find_children("*", "CollisionObject3D", true, false),
		"the hideout has steam, the stove's fire, the TV's picture and dust, and none of it collides")
	# Lively hideout: the tap drips, the generator's fan turns and it chugs (heard only near it), the pipe knocks.
	var fan_turn: Basis = life.fan.basis
	life._drip_left = 0.0
	for i in 20:
		await process_frame
	_check(life.drop != null and life.fan.basis != fan_turn and life.engine.playing and life.engine.max_distance > 0.0
		and life.engine.max_distance <= 15.0 and life.exhaust != null,
		"lively hideout: a drop falls off the tap, the generator's fan turns, its chug is heard only near it")
	life.knock_pipe()
	life.start_rat()
	var rat_from: Vector3 = life.rat.position
	for i in 20:
		await process_frame
	_check(life.rat.visible and life.rat.position.distance_to(rat_from) > 0.05 and life.rat.position.y < ground.y + 0.1,
		"lively hideout: the rat comes out and runs along the floor")
	life.queue_free()
	# The hideout's hanging signs (0.28.8, owner: "they should like move if u run into them"): knocked, they swing back.
	var hung: Node3D = load("res://scripts/hanging_signs.gd").new()
	hung.set_meta(&"force_reacts", true)
	hung.data = PackedFloat32Array([ground.x, ground.y + 6.0, ground.z, 1.0, 0.0, 3.0, 1.5, 0.3])
	hung.models = PackedStringArray(["res://assets/models/movers/hideout_0.glb"])
	main.add_child(hung)
	await physics_frame
	hung.knock(0, Vector3(0.0, 0.0, 1.5))
	var sign_swung := 0.0
	for i in 30:
		await physics_frame
		sign_swung = maxf(sign_swung, absf(hung.swing[0]))
	_check(hung.parts.size() == 1 and sign_swung > 0.05 and sign_swung <= 0.22
		and not hung.find_children("*", "CollisionObject3D", true, false),
		"a hanging sign swings when knocked (%.2f rad), not too far, and nothing on it collides" % sign_swung)
	hung.queue_free()
	var hideout_level := (load("res://scenes/hideout/hideout_level.tscn") as PackedScene).instantiate()
	var level_signs := hideout_level.get_node_or_null("Signs")
	_check(level_signs != null and level_signs.models.size() == 5 and level_signs.data.size() == 5 * 8,
		"the hideout's five trader signs hang from the roof and swing")
	var level_life := hideout_level.get_node_or_null("Life")
	_check(level_life != null and level_life.has_meta(&"steam") and level_life.has_meta(&"tv")
		and level_life.has_meta(&"screen"),
		"the hideout says where its steam, TV and projector screen are")
	hideout_level.free()
	_check(load("res://assets/materials/kit_sway.tres") is ShaderMaterial, "wires, tents and nets have their wind material")


func _section_leaves() -> void:
	# Tree tops (0.17.13, owner: the AI shot through the leaves): people and bullets pass through them, but the AI
	# can't see or shoot through them.
	player.global_position = Vector3(40, 0.1, -25)   # (open ground, away from the target dummy)
	player.velocity = Vector3.ZERO
	await physics_frame
	var map := BoxMap.new()
	map.colors = PackedColorArray([Color(0.5, 0.5, 0.5), BoxMap.LEAVES_COLOUR])
	# A tree top between the player and the scav (center xyz, size xyz, yaw, pitch, colour, solid).
	var middle := player.global_position + Vector3(0, 1.5, -5)   # (behind the player: open road)
	map.boxes = PackedFloat32Array([middle.x, middle.y, middle.z, 4, 3, 1, 0, 0, 1, 0])
	main.add_child(map)
	var scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, -10)) as Scav
	_face_player(scav)
	scav.set_physics_process(false)
	scav._target = player
	scav.accuracy_near = 1.0
	scav.accuracy_far = 1.0
	await physics_frame
	await physics_frame
	var through := get_root().get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(middle + Vector3(0, 0, -3), middle + Vector3(0, 0, 3), 1 | 2 | 4))
	_check(through.is_empty() and map.get_node_or_null("Leaves") != null, "leaves don't block people or bullets (%s)" % [through.get("collider")])
	_check(scav._has_line_of_sight() and scav._leaves_in_way(), "the AI can't see you through the leaves")
	var hp := player.health.current
	for i in 4:
		scav._fire_at_target(10.0)
		scav._fire_at_point(player.global_position + Vector3(0, 1.2, 0))
	_check(player.health.current == hp, "...or shoot you through them")
	map.queue_free()
	await physics_frame
	await physics_frame
	_check(scav._has_line_of_sight() and not scav._leaves_in_way(), "without the tree it sees you")
	scav.queue_free()
	player.health.heal(player.health.max_health)
	# A dead scav's backpack: its loot hitbox is on the model (0.17.13, owner: it was off to one side).
	# Everyone else's body is a closed bag, one for each kind of enemy (0.40.98); a scav's its backpack, dropped items a bag.
	for title: String in {"Volt's Body": "pmc", "Scav Body": "", "Dropped Items": "", "Somebody New Body": "raider"}:
		var expected: String = {"Volt's Body": "pmc", "Scav Body": "", "Dropped Items": "", "Somebody New Body": "raider"}[title]
		_check(LootContainer.kit_bag_look(title) == expected, "%s is shown as '%s'" % [title, expected])
	var no_bag := PackedStringArray()
	for file in DirAccess.get_files_at("res://scenes"):
		var made := (load("res://scenes/" + file) as PackedScene).instantiate() if file.ends_with(".tscn") \
			and file.get_basename() in ["raider", "sniper", "boss", "bloxov_ai", "pmc_ai", "deckhand", "trooper", "guard_riptide", "boss_raijin", "boss_ace",
			"boss_orbit", "troop_volt", "guard_volt", "spotter_volt", "boss_volt"] else null
		if made != null:
			if not LootContainer.KIT_BAGS.has(made.get("body_name")):
				no_bag.append(file)
			made.free()
	_check(no_bag.is_empty() and LootContainer.KIT_BAGS.size() == 15, "every kind of enemy has a bag of its own (without: %s)" % ", ".join(no_bag))
	var kit_bag := LootContainer.spawn_bag(main, player.global_position + Vector3(1, 0, 0), "Raider Body", [["bandage", 1]], 0.0, true)
	_check(kit_bag.has_lid() and kit_bag.get_node("Look") is KitBag, "a dead raider is a kit bag that opens")
	for look: String in LootContainer.KIT_BAGS.values():
		var built := KitBag.build(look)
		_check(built.find_children("Lid*", "Node3D", true, false).size() == 1, "%s has a top that opens" % look)
		built.free()
	await _frames(3)
	var bag_look := kit_bag.get_node("Look") as KitBag
	# Dying (0.40.94): an enemy's body falls down, lies on the ground, and is gone once what it left takes its place.
	var falling := (load("res://scenes/scav.tscn") as PackedScene).instantiate() as Scav
	main.add_child(falling)
	falling.global_position = player.global_position + Vector3(3, 0, 0)
	await _frames(2)
	falling.health.take_damage(9999, player.global_position)
	await _frames(1)
	var fallen := get_nodes_in_group(FallenBody.GROUP)
	_check(fallen.size() == 1 and not is_instance_valid(falling) or falling.is_queued_for_deletion(), "a dead scav leaves a falling body")
	if fallen.size() == 1:
		var body := fallen[0] as FallenBody
		for i in 60:
			await process_frame
		var pose := body._pose
		_check(pose.dead >= 1.0 and body.to_local(pose.joint("Neck").global_position).y < 0.6
			and body.to_local(pose.joint("Hips").global_position).y < 0.45, "it lies on the ground")
		var left := (load("res://scenes/backpack_bag.tscn") as PackedScene).instantiate() as Node3D
		main.add_child(left)
		left.global_position = body.global_position
		FallenBody.swap(left, left.get_node("Pack") as Node3D)
		_check(not (left.get_node("Pack") as Node3D).visible, "what it left waits for the body")
		for i in 40:
			await physics_frame
		_check((left.get_node("Pack") as Node3D).visible and (not is_instance_valid(body) or body.is_queued_for_deletion()),
			"then takes its place")
		left.queue_free()
	_check(bag_look.global_basis.y.y > 0.99 and absf(bag_look.global_position.y - player.global_position.y) < 0.1,
		"on flat ground the kit bag lies flat on it (%s, tilt %.3f)" % [bag_look.global_position - player.global_position, bag_look.global_basis.y.y])
	kit_bag.queue_free()
	var pack := (load("res://scenes/backpack_bag.tscn") as PackedScene).instantiate() as Node3D
	main.add_child(pack)
	var box := AABB()
	for mesh: MeshInstance3D in pack.find_children("*", "MeshInstance3D", true, false):
		var part := (pack.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var hit_shape := pack.get_node("CollisionShape3D") as CollisionShape3D
	var hit_box := AABB(hit_shape.position - (hit_shape.shape as BoxShape3D).size / 2, (hit_shape.shape as BoxShape3D).size)
	_check(hit_box.grow(0.05).encloses(box) and hit_box.get_center().distance_to(box.get_center()) < 0.1,
		"the backpack's hitbox fits the model (%s vs %s)" % [hit_box, box])
	pack.queue_free()


func _section_crest() -> void:
	# Over a hill crest (0.11.17 hills): the scav sees the player's head over the ridge but its chest-height line
	# hits the ground. It shoots from its eyes at what it can see instead of into the hill.
	var scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 10)) as Scav
	_face_player(scav)
	scav.set_physics_process(false)
	scav._target = player
	scav.accuracy_near = 1.0
	scav.accuracy_far = 1.0
	# Settling in (0.34.14, owner): a scav's first shots at you hit less often (x0.4, then x0.7), then normal.
	scav._last_shot_at = -1000.0
	var chances := []
	for k in 3:
		chances.append(snappedf(scav._settling_in(), 0.01))
	var raider_test := (load("res://scenes/raider.tscn") as PackedScene).instantiate()
	var raider_settles: bool = not (raider_test.get("opening_shot_accuracy") as PackedFloat32Array).is_empty()
	raider_test.free()
	_check(is_equal_approx(chances[0], 0.4) and is_equal_approx(chances[1], 0.7) and chances[2] == 1.0 and not raider_settles,
		"a scav's first shots at you hit less often (%s); Raiders have no settling in" % [chances])
	scav.opening_shot_accuracy = PackedFloat32Array()
	var ridge := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4, 1.45, 0.5)
	ridge.add_child(shape)
	main.add_child(ridge)
	ridge.global_position = player.global_position + Vector3(0, 0.725, 5)
	await physics_frame
	await physics_frame
	_check(scav._has_line_of_sight(), "the scav can see the player's head over the ridge")
	var hits := 0
	for i in 4:
		var before := player.health.current
		scav._fire_at_target(10.0)
		if player.health.current < before:
			hits += 1
	_check(hits == 4, "...and its shots go over the crest and hit (%d of 4), not into the ground" % hits)
	# Taller ridge, nothing of the player showing: no clear line, so it holds fire.
	(shape.shape as BoxShape3D).size = Vector3(4, 4, 0.5)
	await physics_frame
	var hp := player.health.current
	scav._fire_at_target(10.0)
	_check(player.health.current == hp, "with no clear line it doesn't fire into the hill")
	ridge.queue_free()
	scav.queue_free()
	player.health.heal(player.health.max_health)
	player.teleport_to(START_SPOT)
	await physics_frame


func _section_melee() -> void:
	# Get right up to a scav and it bashes you: damage, a shove, and a moment you can't aim.
	var scav := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 1.2)) as Scav
	_face_player(scav)
	scav.shot_damage = 0  # only the bash hurts here
	scav.min_distance = 0.0  # stand still and bash (don't back off out of reach)
	scav._alert(player.global_position)
	scav._set_state(Scav.State.ENGAGE)
	var hp := player.health.current
	var bashed := false
	for i in 120:
		await physics_frame
		if player.health.current < hp:
			bashed = true
			break
	_check(bashed and hp - player.health.current == scav.melee_damage, "a scav bashes you up close (-%d hp)" % (hp - player.health.current))
	_check(gun._aim_block_left > 0.0 and not gun.wants_aim(), "the bash knocks you out of aiming for a moment")
	_check(player.velocity.length() > 3.0, "the bash shoves you back (%.1f m/s)" % player.velocity.length())
	scav.queue_free()
	var raider := _spawn(RAIDER_SCENE, player.global_position + Vector3(0, 0, 30)) as Scav
	_check(raider.melee_damage > scav.melee_damage and raider.melee_cooldown < scav.melee_cooldown, "Raiders bash harder and faster")
	raider.queue_free()
	player.health.heal(player.health.max_health)


func _section_spawn_budget() -> void:
	# A raid has a limited number of enemies, spread out: 3 scavs at the start, one every 25-35 s up to 20,
	# Raiders at minutes 2, 3.5, 5, 6.5 and 8. Never more than 5 alive. Dead ones don't come back.
	var spawner := EnemySpawner.new()
	spawner.enemy_scene = load(SCAV_SCENE)
	spawner.raider_scene = load(RAIDER_SCENE)
	spawner.set_physics_process(false)  # the test drives the raid clock itself
	for i in 6:
		var marker := Marker3D.new()
		marker.position = player.global_position + Vector3(70, 0, 0).rotated(Vector3.UP, i * TAU / 6.0)
		spawner.add_child(marker)
	main.add_child(spawner)
	await _frames(2)
	_check(spawner.scavs_spawned == 3 and spawner.raiders_spawned == 0, "raid starts with 3 scavs, no Raiders")
	var alive_max := 0
	var raiders_at := {}
	for second in 600:
		spawner.tick(1.0)
		alive_max = maxi(alive_max, get_nodes_in_group("enemies").size())
		if second == 110:
			raiders_at[110] = spawner.raiders_spawned
		if second == 125:
			raiders_at[125] = spawner.raiders_spawned
		if second == 20:
			raiders_at["scavs_30"] = spawner.scavs_spawned
		# Kill everything every 20 s so slots free up (like the player clearing areas).
		if second % 20 == 0:
			for enemy in get_nodes_in_group("enemies"):
				enemy.remove_from_group("enemies")
				enemy.queue_free()
	_check(raiders_at["scavs_30"] == 3, "no extra scavs in the first 20 s")
	# (1, or 2 if it came as a duo: 15% of Raiders bring a partner.)
	_check(raiders_at[110] == 0 and raiders_at[125] in [1, 2], "the first Raider arrives around minute 2 (%d)" % raiders_at[125])
	_check(spawner.scavs_spawned == spawner.scav_budget and spawner.raiders_spawned == spawner.raider_budget,
		"over a whole raid: exactly %d scavs and %d Raiders (%d, %d)" % [spawner.scav_budget, spawner.raider_budget, spawner.scavs_spawned, spawner.raiders_spawned])
	spawner.queue_free()
	await _frames(2)
	# The cap: with nobody dying and spawns due constantly, it stops at max_alive.
	var crowded := EnemySpawner.new()
	crowded.enemy_scene = load(SCAV_SCENE)
	crowded.raider_scene = load(RAIDER_SCENE)
	crowded.set_physics_process(false)
	crowded.initial_count = 0
	crowded.scav_budget = 20
	crowded.scav_interval_min = 1.0
	crowded.scav_interval_max = 1.0
	var marker := Marker3D.new()
	marker.position = player.global_position + Vector3(70, 0, 0)
	crowded.add_child(marker)
	main.add_child(crowded)
	for second in 60:
		crowded.tick(1.0)
		alive_max = maxi(alive_max, get_nodes_in_group("enemies").size())
	_check(get_nodes_in_group("enemies").size() == crowded.max_alive and alive_max <= crowded.max_alive,
		"never more than %d alive at once (max seen %d)" % [crowded.max_alive, alive_max])
	for enemy in get_nodes_in_group("enemies"):
		enemy.remove_from_group("enemies")
		enemy.queue_free()
	crowded.queue_free()
	await _frames(2)
	# 0.38.10 (owner: online, AI shot players before they could move): the server makes its AI before any player is in
	# the raid world, so it's told where the squads start; no AI starts near one or in its sight, and none after the
	# start guard ends is kept off that spot any more (the real players count then).
	var start := player.global_position + Vector3(-90, 0, -90)
	# (0.39.34: a spot a start can see is never used at the start, so the far one has cover between it and the start)
	var wall := _block(start + Vector3(-35, 1.5, -35), Vector3(30, 3, 30))
	await physics_frame   # (the wall must be in the physics world before the spawner looks through it)
	var guarded := EnemySpawner.new()
	guarded.enemy_scene = load(SCAV_SCENE)
	guarded.set_physics_process(false)
	guarded.initial_count = 2
	guarded.player_starts = [start]
	for spot: Vector3 in [start + Vector3(8, 0, 0), start + Vector3(-70, 0, -70)]:
		var m := Marker3D.new()
		m.position = spot
		guarded.add_child(m)
	main.add_child(guarded)
	await _frames(2)
	var near_start := get_nodes_in_group("enemies").filter(func(e: Node) -> bool:
		return Vector2((e as Node3D).global_position.x - start.x, (e as Node3D).global_position.z - start.z).length() < guarded.min_distance_from_player)
	_check(guarded.scavs_spawned >= 1 and near_start.is_empty(),
		"no AI starts beside where a player will spawn, and none where they can see it (%d spawned, %d near the start)" % [guarded.scavs_spawned, near_start.size()])
	# A spot in the open waits: with no cover it isn't used while a player is still loading in.
	var open := EnemySpawner.new()
	open.enemy_scene = load(SCAV_SCENE)
	open.set_physics_process(false)
	open.initial_count = 1
	open.player_starts = [start]
	var open_marker := Marker3D.new()
	open_marker.position = start + Vector3(0, 0, 200)   # (well past the map: nothing to hide behind)
	open.add_child(open_marker)
	player.remove_from_group("player")   # (only the start counts here)
	main.add_child(open)
	await _frames(2)
	_check(open.scavs_spawned == 0, "a spawn point a player's start can see is not used while they load in")
	open.queue_free()
	player.add_to_group("player")
	guarded._elapsed = EnemySpawner.START_GUARD + 1.0
	_check(guarded._starts().is_empty(), "the start spots stop counting once the start is over")
	for enemy in get_nodes_in_group("enemies"):
		enemy.remove_from_group("enemies")
		enemy.queue_free()
	guarded.queue_free()
	wall.queue_free()
	await _frames(2)
	# 0.12.31 (owner: a Raider's partner spawned stuck in a roof): a partner/guard spot that would be inside
	# something moves to a clear spot next to the leader instead.
	var origin := Vector3(-30, 0.1, 30)
	var shelf := _block(origin + Vector3(1.5, 1.0, 1.0), Vector3(1.6, 2.0, 1.6))
	var placer := EnemySpawner.new()
	placer.set_process(false)
	placer.set_physics_process(false)
	main.add_child(placer)
	await physics_frame
	var clear := placer.clear_spot_near(origin, Vector3(1.5, 0, 1.0))
	var shelf_box := AABB(shelf.global_position - Vector3(0.8, 1.0, 0.8), Vector3(1.6, 2.0, 1.6)).grow(0.3)
	_check(clear != origin and not shelf_box.has_point(clear + Vector3(0, 1.0, 0)) and absf(clear.y - origin.y) < 0.3,
		"a partner's spawn spot blocked by something moves to a clear spot beside the leader (%s)" % (clear - origin))
	shelf.queue_free()
	# ...and never into another AI (0.12.35, owner's screenshot: two in one spot stacked, one stuck in the ceiling).
	var squatter := _spawn(SCAV_SCENE, origin + Vector3(1.5, 0, 1.0)) as Scav
	squatter.set_physics_process(false)
	await physics_frame
	var beside := placer.clear_spot_near(origin, Vector3(1.5, 0, 1.0))
	_check(Vector2(beside.x - squatter.global_position.x, beside.z - squatter.global_position.z).length() > 0.9,
		"a spawn spot never lands inside another AI (%.1f m from it)" % beside.distance_to(squatter.global_position))
	squatter.queue_free()
	# Standing on another AI's head, it steps off.
	var bottom := _spawn(SCAV_SCENE, origin + Vector3(6, 0, 0)) as Scav
	var top := _spawn(SCAV_SCENE, origin + Vector3(6, 1.95, 0)) as Scav
	var low_ceiling := _block(origin + Vector3(6, 4.0, 0), Vector3(6, 0.2, 6))   # (its head stuck in it)
	bottom.set_physics_process(false)
	top._set_state(Scav.State.SEARCH)
	await _frames(90)
	low_ceiling.queue_free()
	_check(top.global_position.y < origin.y + 0.5, "an AI that lands on another's head steps off it (feet at %.1f m)" % (top.global_position.y - origin.y))
	bottom.queue_free()
	top.queue_free()
	placer.queue_free()


func _section_zones() -> void:
	# Scavs 2.0: AI zones. Each zone starts with its own scavs and Raiders (who patrol only there), roamers start
	# anywhere, and later arrivals go only to zones with a trickle weight (the hot zones).
	var spawner := EnemySpawner.new()
	spawner.enemy_scene = load(SCAV_SCENE)
	spawner.raider_scene = load(RAIDER_SCENE)
	spawner.set_physics_process(false)
	var hot := {"name": "Hot", "center": player.global_position + Vector3(60, 0, 0), "radius": 15.0, "scavs": 2, "raiders": 1, "trickle": 1.0}
	var quiet := {"name": "Quiet", "center": player.global_position + Vector3(-60, 0, 0), "radius": 15.0, "scavs": 1, "raiders": 0, "trickle": 0.0}
	spawner.zones = [hot, quiet]
	spawner.roamers = 1
	spawner.scav_budget = 8
	spawner.raider_budget = 2
	spawner.max_alive = 20
	spawner.raider_times = PackedFloat32Array([30.0])
	spawner.scav_interval_min = 10.0
	spawner.scav_interval_max = 10.0
	for zone: Dictionary in [hot, quiet, {"name": ""}]:
		for i in 4:
			var marker := Marker3D.new()
			marker.position = zone.get("center", player.global_position + Vector3(0, 0, 70)) + Vector3(i * 3.0, 0, 0)
			if zone.name != "":
				marker.set_meta("zone", zone.name)
			spawner.add_child(marker)
	main.add_child(spawner)
	await _frames(2)
	var in_zone := func(zone: Dictionary) -> Array:
		var found := []
		for e: Scav in get_nodes_in_group("enemies"):
			var gap := Vector2(e.global_position.x - zone.center.x, e.global_position.z - zone.center.z).length()
			if e.home_radius > 0.0 and e.home_center == zone.center and gap < 15.0:
				found.append(e)
		return found
	var roamers := get_nodes_in_group("enemies").filter(func(e: Scav) -> bool: return e.home_radius == 0.0)
	_check(in_zone.call(hot).size() == 3 and in_zone.call(quiet).size() == 1 and roamers.size() == 1,
		"each zone starts with its own AI (hot 3, quiet 1) plus 1 roamer (%d, %d, %d)" % [in_zone.call(hot).size(), in_zone.call(quiet).size(), roamers.size()])
	_check(spawner.raiders_spawned == 1 and in_zone.call(hot).filter(func(e: Scav) -> bool: return e.scene_file_path == RAIDER_SCENE).size() == 1,
		"the hot zone's Raider starts there")
	for second in 60:
		spawner.tick(1.0)
	_check(in_zone.call(hot).size() >= 7 and in_zone.call(quiet).size() == 1 and spawner.raiders_spawned == 2,
		"later arrivals (scavs and the 0:30 Raider) all go to the hot zone (hot %d, quiet %d)" % [in_zone.call(hot).size(), in_zone.call(quiet).size()])
	# 0.12.23 (owner): a zone's AI start inside its buildings about half the time (indoor_chance).
	var indoor := Marker3D.new()
	indoor.position = quiet.center + Vector3(0, 0, 8)
	indoor.set_meta("zone", quiet.name)
	indoor.set_meta("indoor", true)
	spawner.add_child(indoor)
	var landed := func(chance: float) -> bool:
		spawner.indoor_chance = chance
		spawner._spawn(spawner.enemy_scene, quiet, false)
		var newest := get_nodes_in_group("enemies").back() as Scav
		return newest.global_position.distance_to(indoor.global_position) < 3.0
	_check(landed.call(1.0) and not landed.call(0.0), "a zone's AI can start inside a building (or outside)")
	# 0.20.14 (owner): one that starts inside patrols that building's rooms.
	indoor.set_meta("building", "TestHouse")
	var room2 := Marker3D.new()
	room2.position = quiet.center + Vector3(6, 0, 8)
	room2.set_meta("zone", quiet.name)
	room2.set_meta("indoor", true)
	room2.set_meta("building", "TestHouse")
	spawner.add_child(room2)
	spawner.indoor_chance = 1.0
	spawner._spawn(spawner.enemy_scene, quiet, false)
	var guard := get_nodes_in_group("enemies").back() as Scav
	guard.global_position = indoor.global_position
	guard.indoor_patrol = 1.0
	var stop := guard._pick_room([])
	_check(guard.indoor_rooms.size() == 2 and stop != Vector3.ZERO and stop.distance_to(AINav.closest(guard, room2.global_position)) < 0.1,
		"an AI that starts inside a building patrols to its other rooms")
	for enemy in get_nodes_in_group("enemies"):
		enemy.remove_from_group("enemies")
		enemy.queue_free()
	spawner.queue_free()
	await _frames(2)


func _section_sniper() -> void:
	# Sniper scavs (Scavs 2.0, owner): stay on their perch, shoot slow heavy single shots from far, sound different
	# from scavs, and show a scope glint when looking your way so you can spot them.
	var sniper := _spawn(SNIPER_SCENE, player.global_position + Vector3(0, 0, 35)) as Scav
	_face_player(sniper)
	sniper.home_center = sniper.global_position
	sniper.home_radius = 3.0
	sniper.shot_damage = 0  # just watching it
	var scav := load(SCAV_SCENE).instantiate() as Scav
	_check(sniper.holds_position and sniper.glint and sniper.shoot_range >= 100.0 and sniper.burst_size == 1
		and sniper.shot_damage == 0 and scav.shot_damage < 35 and sniper.shot_pitch < scav.shot_pitch
		and sniper.shot_volume_db > scav.shot_volume_db and sniper.shot_unit_size > scav.shot_unit_size,
		"snipers: long range single shots, a deeper and louder shot heard from farther away")
	scav.free()
	var eye := player.camera.global_position
	_check(sniper.glint_strength(eye) > 0.0 and sniper.glint_strength(eye) < 0.6, "an unaware sniper looking your way glints faintly")
	sniper._alert(player.global_position)
	var shots := [0]
	# The glint as it fires its first shot, facing you and turned away (not at the end of the 5 s: when it gets its second
	# shot off in time it ducks down on its perch by then, 0.41.3, and rightly shows none).
	var glints := []
	sniper.fired.connect(func(_end: Vector3) -> void:
		shots[0] += 1
		if glints.is_empty():
			glints.append(sniper.glint_strength(player.camera.global_position))
			sniper.rotation.y += PI
			glints.append(sniper.glint_strength(player.camera.global_position))
			sniper.rotation.y -= PI)
	var start := sniper.global_position
	var farthest := 0.0
	for i in 300:
		await physics_frame
		farthest = maxf(farthest, Vector2(sniper.global_position.x - start.x, sniper.global_position.z - start.z).length())
	_check(shots[0] >= 1 and shots[0] <= 3, "it fires slow single shots (%d in 5 s)" % shots[0])
	_check(farthest <= 3.2, "it stays on its perch while fighting (moved %.1f m)" % farthest)
	_check(glints.size() == 2 and glints[0] >= 0.9, "aiming at you, its scope glints brightly")
	_check(glints.size() == 2 and glints[1] == 0.0, "facing away: no glint")
	sniper.queue_free()
	player.health.heal(player.health.max_health)
	await physics_frame


func _section_volt() -> void:
	# Volt (0.40.21, owner OK'd 2026-12-12): the park's sniper boss. Moves between perches, glints and holds aim a
	# second before he fires, pistol and falls back up close, two spotters on the ground who point him at you.
	var volt := (load("res://scenes/boss_volt.tscn") as PackedScene).instantiate() as Volt
	main.add_child(volt)
	_check(volt.body_name == "Volt" and volt.health.max_health == 360 and volt.carried_gun == "arclight"
		and volt.weapon_drop == "arclight" and volt.weapon_drop_chance == 1.0 and volt.shot_damage == 75
		and is_equal_approx(volt.head_mult, 2.0) and is_equal_approx(volt.aim_time, 1.0) and not volt.glint
		and volt.extra_drops[0] == "storm_cell" and Array(volt.extra_drops).slice(1) in [[], ["jolt"]] and volt.sidearm_drop_chance == 0.5 and volt.armor == "armor_heavy" and volt.helmet == "helmet_good"
		and volt.net_kind == 7 and NetRaid.ENEMY_SCENES[7].resource_path == "res://scenes/boss_volt.tscn",
		"Volt: 360 health, Heavy Armor and a Combat Helmet, 75 a shot (head 2x), a second's aim, drops the Arclight and the Storm Cell, half the time his Jolt")
	# (owner, 2026-12-22: the Assault Armor and Helmet come only off Raijin, whatever else is on the maps)
	var assault_in: Array[String] = []
	for file in DirAccess.get_files_at("res://scenes"):
		if file.ends_with(".tscn") and FileAccess.get_file_as_string("res://scenes/" + file).contains("_assault\""):
			assault_in.append(file)
	_check(assault_in == ["boss_raijin.tscn"], "only Raijin wears (and drops) the Assault Armor and Helmet (%s)" % [assault_in])
	var assault_rolls := false
	for table: String in ItemDB.LOOT_TABLES:
		assault_rolls = assault_rolls or ItemDB.LOOT_TABLES[table].has("armor_assault") or ItemDB.LOOT_TABLES[table].has("helmet_assault")
	for table: String in ItemDB.TABLE_CHANCES:
		assault_rolls = assault_rolls or ItemDB.TABLE_CHANCES[table].has("armor_assault") or ItemDB.TABLE_CHANCES[table].has("helmet_assault")
	_check(not assault_rolls and ItemDB.item("armor_assault").get("special", false) and ItemDB.item("helmet_assault").get("special", false),
		"no loot roll gives the Assault Armor or Helmet")
	var arc := ItemDB.item("arclight")
	var lancer := ItemDB.item("sniper")
	var sold := false
	for trader: Variant in Traders.LIST.values():
		sold = sold or JSON.stringify(trader).contains("arclight")
	_check(arc["rarity"] == "epic" and arc["value"] == 30000 and arc["damage"] == 95 and arc["mag"] == 6
		and arc["damage"] > lancer["damage"] and arc["mag"] > lancer["mag"] and arc["ads_time"] < lancer["ads_time"]
		and arc["rpm"] > lancer["rpm"] and arc.get("special", false) and not sold and HeldGun.MODELS.has("arclight")
		and AILoadouts.NET_GUNS.has("arclight") and ItemDB.attachment_slot_for("arclight", "scope_8x") == "scope",
		"the Arclight: purple, better than the Lancer, takes the 8x, and no trader sells it")
	var cell := ItemDB.item("storm_cell")
	_check(cell["rarity"] == "legendary" and cell["value"] == 60000 and cell["w"] == 1 and cell["h"] == 2
		and cell.get("special", false), "the Storm Cell: a $60,000 legendary, never a random find")
	# His tower, 35 m from the player: four lookouts round a deck facing out, a hide spot in the middle; the spotters'
	# ground spot below. (0.40.21, owner: he patrols the tower, looks out to different sides, hides inside a bit.)
	var c := player.global_position + Vector3(0, 0.1, 35)
	var tower: Marker3D = Marker3D.new()
	main.add_child(tower)
	tower.global_position = c
	tower.set_meta("ground", c + Vector3(0, -0.1, 10))
	var spots: Array[Marker3D] = []
	for f: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]:
		var m := Marker3D.new()
		main.add_child(m)
		m.global_position = c + f * 4.0
		m.set_meta("volt_spot", "look")
		m.set_meta("face", f)
		spots.append(m)
	var hide := Marker3D.new()
	main.add_child(hide)
	hide.global_position = c + Vector3(2, 0, 2)
	hide.set_meta("volt_spot", "hide")
	spots.append(hide)
	var guards: Array[Scav] = []
	for i in 2:
		var g := (load("res://scenes/spotter_volt.tscn") as PackedScene).instantiate() as Scav
		main.add_child(g)
		g.shot_damage = 0
		guards.append(g)
	var perch_list: Array[Marker3D] = [tower]
	volt.take_perches(perch_list, tower, guards, spots)
	var watching := true
	for g in guards:
		watching = watching and g.home_center.is_equal_approx(tower.get_meta("ground")) and g.health.max_health == 150 \
			and g.armor == "armor_light" and g.carried_gun == "ak"
	_check(volt.at_spot == spots[0] and volt.global_position.is_equal_approx(spots[0].global_position) and volt.holds_position
		and watching, "Volt starts at the lookout nearest his perch; his two spotters (150 health, Hound, light armor) keep watch below")
	volt.shot_damage = 0   # (just watching him)
	# Calm, he moves round the tower: another lookout, or inside for a bit.
	var eyes := volt.sight_range
	volt.sight_range = 1.0   # (nobody in sight)
	volt._spot_left = 0.0
	var his_spotters := volt.spotters
	volt.spotters = []   # (nor any word from them)
	var visited := {spots[0]: true}
	for i in 600:
		await physics_frame
		if volt.going_to == null and volt.at_spot != null:
			visited[volt.at_spot] = true
			if volt.at_spot != spots[0]:
				break
	_check(visited.size() >= 2 and volt.at_spot != spots[0], "calm, he moves on to another spot on his tower after a while")
	# (Setting off in the middle of a far AI's slow step doesn't put him back where he was once he's there.)
	volt._settle_on(spots[2])
	volt.global_position = spots[2].global_position
	volt._lod_glide_start(volt.global_position + Vector3(0.1, 0, 0), volt.rotation.y)
	var left_at := volt.global_position
	volt._go_to(spots[0])
	for i in 600:
		await physics_frame
		if volt.going_to == null:
			break
	await _frames(45)
	_check(volt.going_to == null and volt._flat(volt.global_position - left_at).length() > 2.0, "at his new lookout he stays there")
	# 0.40.66 (owner: not close to the edge that often, never standing still on it): calm, he stands back from the rail.
	volt._settle_on(spots[0])
	volt._spot_left = 60.0
	await _frames(90)
	_check(volt.global_position.z > spots[0].global_position.z + 1.2, "calm at a lookout, he stands back from the rail")
	volt._step_up_to_rail(2.0)
	var stood := 0.0
	var stood_at := volt.global_position
	var longest := 0.0
	var up := false
	for i in 110:
		await physics_frame
		up = up or volt.global_position.z < spots[0].global_position.z - 0.4
		stood += 1.0 / 60.0
		if volt.global_position.distance_to(stood_at) > 0.3:
			stood_at = volt.global_position
			stood = 0.0
		longest = maxf(longest, stood)
	_check(up and longest < 1.2, "looking over the rail he keeps moving from side to side (%.1f s on one spot at most)" % longest)
	volt.sight_range = eyes
	volt.spotters = his_spotters
	volt._settle_on(spots[0])
	volt.global_position = spots[0].global_position
	_face_player(volt)
	volt._alert(player.global_position, 0.0)
	var first := [-1.0]
	var t := [0.0]
	var shot_from := [Vector3.ZERO]
	volt.fired.connect(func(_end: Vector3) -> void:
		if first[0] < 0.0:
			first[0] = t[0]
			shot_from[0] = volt.global_position)
	var ran_to: Marker3D = null
	var glinted := false
	for i in 150:
		await physics_frame
		t[0] += 1.0 / 60.0
		glinted = glinted or volt.glint_strength(player.camera.global_position) > 0.0
		if ran_to == null and volt.going_to != null:
			ran_to = volt.going_to
	_check(first[0] >= 0.95 and not glinted, "no scope glint while he aims (owner), and his first shot comes a second in (%.2f s)" % first[0])
	_check(shot_from[0].z < spots[0].global_position.z - 0.3, "in a fight he steps up to the rail to shoot, to see down over it")
	_check(ran_to != null and ran_to != spots[0], "after his shot he runs to another lookout")
	volt._settle_on(spots[0])
	volt.global_position = spots[0].global_position
	# 0.40.47 (owner: "when he gets shot, he just runs away, he doesn't even shoot back"): he fires back, then moves to
	# another lookout that can see the shooter, and is back on them.
	volt._fire_timer = 1.0
	first[0] = -1.0
	t[0] = 0.0
	volt.health.take_damage(1, player.global_position)
	var moved_at := -1.0
	var moved_to: Marker3D = null
	for i in 420:
		await physics_frame
		t[0] += 1.0 / 60.0
		if moved_at < 0.0 and volt.going_to != null:
			moved_at = t[0]
			moved_to = volt.going_to
	_check(first[0] > 0.0 and first[0] < 2.5 and moved_at >= first[0] and spots.slice(0, 4).has(moved_to)
		and volt.state == Scav.State.ENGAGE and volt._can_see,
		"hit, Volt fires back first (%.1f s), then fights on from another lookout that sees you (moved at %.1f s)" % [first[0], moved_at])
	# Badly hurt, he backs off from the rail (or ducks inside, if that's close) for 2-3 seconds, then comes back at you.
	volt._settle_on(spots[0])
	volt.global_position = spots[0].global_position
	volt.hide_near = 0.0
	volt.health.current = 100
	volt.health.take_damage(1, player.global_position)
	var backed := false
	var back := false
	for i in 420:
		await physics_frame
		backed = backed or volt._back_left > 0.0
		back = back or (backed and volt._back_left <= 0.0 and volt.going_to == null and volt._can_see and volt.state == Scav.State.ENGAGE)
	_check(backed and back, "badly hurt, he drops back out of sight for a breath, then fights on")
	volt.health.current = volt.health.max_health
	volt._hide_cooldown = 0.0
	volt._settle_on(spots[0])
	volt.global_position = player.global_position + Vector3(0, 0.1, 8)
	_face_player(volt)
	volt._prep_left = 0.5   # (a fresh sighting: he lines the shot up first)
	var pistol_shots := [0]
	var count_shot := func(_end: Vector3) -> void: pistol_shots[0] += 1
	volt.fired.connect(count_shot)
	for i in 60:
		await physics_frame
	volt.fired.disconnect(count_shot)
	_check(pistol_shots[0] > 0, "backing off, he fires his pistol")
	_check(volt.sidearm_out and volt.carried_gun == "jolt" and volt.burst_size == 1 and volt.going_to != null
		and volt.glint_strength(player.camera.global_position) == 0.0,
		"someone close: out comes his pistol (no glint) and he backs off to the far side")
	volt._settle_on(spots[0])
	volt.global_position = spots[0].global_position
	volt._calm_left = 0.0
	await physics_frame
	await physics_frame
	_check(not volt.sidearm_out and volt.carried_gun == "arclight" and volt.shot_damage == 0,
		"settled with nobody close, the rifle comes back")
	# His troops and tower guards (0.40.66, numbers approved by the owner 2026-12-22).
	var crew := {}
	for kind in ["troop_volt", "guard_volt"]:
		var one := (load("res://scenes/%s.tscn" % kind) as PackedScene).instantiate() as Scav
		crew[kind] = [one.get_node("Health").max_health, one.armor, one.helmet, one.heals, one.shot_damage, one.burst_size,
			snappedf(one.accuracy_near, 0.01), snappedf(one.accuracy_far, 0.01), one.min_drops, one.max_drops,
			snappedf(one.weapon_drop_chance, 0.01), one.net_kind, NetRaid.ENEMY_SCENES[one.net_kind].resource_path.get_file().get_basename() == kind]
		one.free()
	_check(str(crew["troop_volt"]) == str([80, "armor_light", "helmet_basic", 1, 16, 3, 0.7, 0.38, 1, 3, 0.2, 8, true]),
		"Volt's troops: 80 health, light armor, one heal, a bit weaker than Raiders (%s)" % [crew["troop_volt"]])
	_check(str(crew["guard_volt"]) == str([150, "armor_light", "helmet_good", 1, 18, 4, 0.85, 0.5, 2, 4, 1.0, 9, true]),
		"Volt's guards: 150 health, a Combat Helmet, a Raider's aim, always drop their gun (%s)" % [crew["guard_volt"]])
	# What a spotter sees, he goes to look at.
	volt._settle_on(spots[2])
	volt.global_position = spots[2].global_position
	volt._set_state(Scav.State.IDLE)
	volt._target = null
	var spotter := guards[0]
	spotter._target = player
	spotter._set_state(Scav.State.ENGAGE)
	for i in 20:
		await physics_frame
	_check(volt._target == player and volt.state in [Scav.State.ALERT, Scav.State.ENGAGE] and volt.going_to == spots[0],
		"a spotter that sees you puts Volt on you: he heads for the side of his tower that looks your way")
	for node: Node in [volt, tower] + guards + spots:
		node.queue_free()
	player.health.heal(player.health.max_health)
	await physics_frame


func _section_shelter() -> void:
	# 0.40.66 (owner, the park): AI in the open run for a building or cover and don't walk out to far-off trouble.
	var here := player.global_position + Vector3(0, 0, 48)
	var ai := (load(SCAV_SCENE) as PackedScene).instantiate() as Scav
	main.add_child(ai)
	ai.global_position = here + Vector3(0, 0.1, 0)
	ai.shelter = true
	await _frames(5)
	_check(ai._in_the_open(), "with no roof over it, it knows it's in the open")
	# A roof 14 m off, its "building".
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.3, 8)
	shape.shape = box
	roof.add_child(shape)
	main.add_child(roof)
	roof.global_position = here + Vector3(14, 4, 0)
	var rooms: Array[Vector3] = [here + Vector3(14, 0, 0), here + Vector3(16, 0, 2)]
	ai.shelter_buildings = [rooms]
	var eyes := ai.sight_range
	ai.sight_range = 1.0
	ai._wander_dir = Vector3.ZERO
	ai._wander_time = 5.0
	var fastest := 0.0
	var inside := false
	for i in 480:
		await physics_frame
		fastest = maxf(fastest, ai._flat(ai.velocity).length())
		if not ai._in_the_open():
			inside = true
			break
	_check(inside and fastest > ai.move_speed * 0.9, "calm but out in the open, it runs straight inside (%.1f m/s)" % fastest)
	ai.hear_noise(ai.global_position + Vector3(0, 0, 45), 200.0, true)
	_check(inside and ai.state != Scav.State.INVESTIGATE, "inside, it doesn't walk out to a gunshot 45 m off")
	ai._set_state(Scav.State.IDLE)
	ai.hear_noise(ai.global_position + Vector3(0, 0, 12), 200.0, true)
	_check(ai.state == Scav.State.INVESTIGATE, "but it does go and look at one close by")
	# Sniped in the open: off to the building, not standing there trading shots.
	ai.global_position = here + Vector3(0, 0.1, 0)
	ai.velocity = Vector3.ZERO
	ai._glide_frame = 0   # (a far AI's slow step in progress would put it back)
	ai.sight_range = eyes
	ai._open_checked = -1.0
	ai._target = player
	ai._alert(player.global_position, 0.0)
	var ran := false
	for i in 90:
		await physics_frame
		ran = ran or ai._cover_phase == Scav.Cover.MOVING
	_check(ran and ai._in_the_open(), "seen from 48 m out in the open, it runs for cover")
	ai.queue_free()
	roof.queue_free()
	player.health.heal(player.health.max_health)
	await physics_frame


func _section_boss() -> void:
	# The boss (Scavs 2.0, owner): a Raider commander, tougher and better armed than a Raider, with Raider guards
	# that follow it round its zone and keep patrolling the zone if it dies.
	var spawner := EnemySpawner.new()
	spawner.enemy_scene = load(SCAV_SCENE)
	spawner.raider_scene = load(RAIDER_SCENE)
	spawner.set_physics_process(false)
	var hall := {"name": "Hall", "center": player.global_position + Vector3(0, 0, 60), "radius": 12.0, "scavs": 0, "raiders": 0, "trickle": 0.0}
	spawner.zones = [hall]
	spawner.boss = {"zone": "Hall", "guards": 3, "chance": 1.0}
	var marker := Marker3D.new()
	marker.position = hall.center
	marker.set_meta("zone", "Hall")
	spawner.add_child(marker)
	# 0.12.18 (owner): it starts inside its building (a boss start spot), then goes out on patrol.
	var inside := Marker3D.new()
	inside.position = hall.center + Vector3(3, 0, 0)
	inside.set_meta("boss_start", true)
	spawner.add_child(inside)
	main.add_child(spawner)
	await _frames(2)
	var the_boss := spawner.boss_spawned
	var guards := get_nodes_in_group("enemies").filter(func(e: Scav) -> bool: return e.leader == the_boss)
	var raider := load(RAIDER_SCENE).instantiate() as Scav
	_check(the_boss != null and guards.size() == 3 and get_nodes_in_group("enemies").size() == 4, "a boss with 3 guards")
	_check(Vector2(the_boss.global_position.x - inside.global_position.x, the_boss.global_position.z - inside.global_position.z).length() < 0.5, "the boss starts at its start spot inside its building")
	_check(the_boss.get_node("Health").max_health > 2 * raider.get_node("Health").max_health and the_boss.shot_damage > raider.shot_damage
		and the_boss.heals > raider.heals and the_boss.weapon_drop_chance == 1.0 and the_boss.max_drops > raider.max_drops,
		"the boss is much tougher than a Raider, hits harder and always carries its rifle and more loot")
	_check(the_boss.body_name == "Bon" and the_boss.armor == "armor_heavy" and the_boss.helmet == "helmet_good"
		and is_equal_approx(the_boss.health.damage_multiplier, 0.6) and is_equal_approx(the_boss.health.head_multiplier, 0.55),
		"the boss is Bon and wears heavy armor and a combat helmet, which protect him like a player (owner)")
	raider.free()
	var offsets := guards.map(func(g: Scav) -> Vector3: return g.follow_offset)
	_check(offsets.size() == 3 and offsets[0] != offsets[1] and offsets[1] != offsets[2], "each guard has its own spot round the boss")
	_check(guards.all(func(g: Scav) -> bool: return g.body_name == "Bon's Guard"), "Bon's guards are named Bon's Guard (owner)")
	# 0.12.20 (owner: Bon and his guards stood still): they walk through each other, so the guards can't box him in.
	var apart := true
	for g: Scav in guards:
		for o in guards + [the_boss]:
			if o != g and not g.get_collision_exceptions().has(o):
				apart = false
	_check(apart, "the boss and its guards don't block each other")
	# The boss walks off on patrol; its guards keep up.
	the_boss._wander_point = hall.center + Vector3(8, 0, 0)
	for i in 240:
		await physics_frame
	var near := guards.filter(func(g: Scav) -> bool: return g.global_position.distance_to(the_boss.global_position) < 7.0)
	_check(near.size() == 3, "the guards stay with the boss while it patrols (%d of 3 close)" % near.size())
	# 0.12.36 (owner): once or twice a raid it takes its guards on a trip to another building (the bank most
	# often), and some patrol stops are just outside its area. A fight on a trip doesn't send it straight home.
	_check(the_boss.excursions == 2 and the_boss.outside_patrol > 0.0, "the boss makes 1-2 trips a raid and patrols outside its building too")
	var far_spot := Node3D.new()
	far_spot.set_meta("place", "Bank")
	main.add_child(far_spot)
	far_spot.global_position = hall.center + Vector3(the_boss.home_radius + 20.0, 0, 0)
	var spots: Array[Node] = [far_spot]
	var trip := the_boss._pick_trip(spots)
	_check(trip != Vector3.ZERO and not the_boss._in_home(trip), "a trip goes to a building outside its area")
	the_boss._trip_point = trip
	_check(guards[0]._near_home(trip + Vector3(5, 0, 0)), "on a trip, a fight there counts as near home (no instant walk back)")
	the_boss._trip_point = Vector3.INF
	far_spot.queue_free()
	# 0.17.3 (owner: "more aggro, never runs to cover", but "there needs to be some break"): Bon never takes cover or
	# plays safe when hurt, chases from farther, and stops for a short pause (standing or stepping aside) between chases.
	var raider_ref := load(RAIDER_SCENE).instantiate() as Scav
	_check(the_boss.never_cover and not raider_ref.never_cover and the_boss.chase_range > raider_ref.chase_range,
		"Bon never takes cover and chases from farther than a Raider")
	raider_ref.free()
	the_boss._cover_cooldown_left = 0.0
	the_boss._try_take_cover()
	the_boss.health.current = 1
	_check(the_boss._cover_phase == Scav.Cover.NONE and not the_boss.is_hurt(), "Bon doesn't run to cover or play safe when badly hurt")
	the_boss.health.current = the_boss.health.max_health
	var bon_to := Vector3(0, 0, 20)
	the_boss._opening = false   # (past his opening volley, 0.17.9)
	the_boss._since_threat = 0.0   # (mid-fight, no lull: no random flank roll)
	the_boss._decide(true, bon_to, 20.0)
	var chased := the_boss.tactic == Scav.Tactic.CHASE
	the_boss._tactic_time = the_boss._chase_burst + 0.1
	var breaks := the_boss._should_rethink(true, 20.0)
	the_boss._decide(true, bon_to, 20.0)
	var paused := the_boss.tactic == Scav.Tactic.STAND and the_boss._pausing and not the_boss._should_rethink(true, 20.0)
	var opens_fire := the_boss._fire_timer <= 0.15
	the_boss._tactic_time = the_boss._stand_time + 0.1
	the_boss._decide(true, bon_to, 20.0)
	_check(chased and breaks and paused and opens_fire and the_boss.tactic == Scav.Tactic.CHASE and the_boss.flank_chance > 0.0,
		"Bon chases, takes a short break shooting (stands or steps aside), then chases again; he still flanks")
	the_boss.tactic = Scav.Tactic.NONE
	# 0.21.18 (owner: "he can't stray too far from his guards or else this can be abused"): past 15 m from his nearest
	# guard he won't chase or go after you farther away; back toward them he can. His and his guards' opening bursts
	# can kill (only theirs).
	var guards_mid := Vector3.ZERO
	for g in guards:
		guards_mid += g.global_position / guards.size()
	var bon_was := the_boss.global_position
	var out := player.global_position - guards_mid
	out.y = 0.0
	out = out.normalized()
	the_boss.global_position = guards_mid + out * 25.0
	var beyond := guards_mid + out * 45.0
	var back := guards_mid + out * 10.0
	var held := the_boss._strays_from_guards(beyond) and not the_boss._strays_from_guards(back)
	the_boss.global_position = guards_mid + out * 8.0
	var free_near := not the_boss._strays_from_guards(beyond)
	the_boss.global_position = bon_was
	_check(held and free_near, "Bon holds at 15 m from his guards rather than chase you farther (free closer in)")
	the_boss._target = player
	the_boss._opened_on = null
	the_boss._start_burst()
	guards[0]._target = player
	guards[0]._opened_on = null
	guards[0]._start_burst()
	_check(the_boss._opening_burst == 0 and guards[0]._opening_burst == 0, "Bon's and his guards' opening bursts can kill")
	# 0.40.47 (owner: "the bosses are kind of stupid"): he weaves while firing, fires at the corner you went behind, and
	# sends his guards round your sides. Nobody else does.
	var plain := load(RAIDER_SCENE).instantiate() as Scav
	_check(the_boss.weave > 0.0 and the_boss.corner_fire > 0.0 and the_boss.orders_every > 0.0 and plain.weave == 0.0
		and plain.corner_fire == 0.0 and plain.corner_flank == 0.0 and plain.orders_every == 0.0, "only bosses use the boss tactics")
	plain.free()
	the_boss.set_physics_process(false)
	the_boss.global_position = AINav.closest(the_boss, player.global_position + Vector3(0, 0, 12))
	var straight := Vector3(0, 0, -3.0)
	the_boss._weave_left = 1.0
	var woven := the_boss._weaving(0.01, straight, Vector3(0, 0, -20), 3.0)
	the_boss._weave_left = 0.0
	var other_way := the_boss._weaving(0.01, straight, Vector3(0, 0, -20), 3.0)
	_check(absf(woven.x) > 1.0 and woven.x * other_way.x < 0.0 and woven.z < -2.0 and woven.length() < 3.1,
		"coming at you Bon weaves from side to side, no faster than before")
	the_boss._target = player
	the_boss._suppress_at = player.global_position
	the_boss._lost_sight_time = 0.1
	the_boss._corner_done = false
	var pins := the_boss._try_corner_fire() and the_boss._suppress_left > 0.0
	_check(pins and not the_boss._try_corner_fire(), "you duck out of sight: he fires at that corner a moment, once")
	the_boss._suppress_left = 0.0
	the_boss.get_node("Health").take_damage(10000)
	await _frames(2)
	_check(guards.all(func(g: Scav) -> bool: return g.home_radius == 12.0), "without the boss, the guards keep to its zone")
	for enemy in get_nodes_in_group("enemies"):
		enemy.remove_from_group("enemies")
		enemy.queue_free()
	spawner.queue_free()
	await _frames(2)


func _section_teamwork() -> void:
	# Smarter fights (0.12.3, owner: AI were "too dumb"): a scav that starts a fight calls unaware AI nearby over,
	# heads for cover when it spots you from far off, and pushes in while you heal or reload.
	var caller := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 25)) as Scav
	var buddy := _spawn(SCAV_SCENE, player.global_position + Vector3(12, 0, 40)) as Scav
	var far_away := _spawn(SCAV_SCENE, player.global_position + Vector3(-60, 0, 30)) as Scav
	for s: Scav in [caller, buddy, far_away]:
		s.shot_damage = 0
	await physics_frame
	FightBudget.reset(player)   # (earlier checks fought near here)
	caller._alert(player.global_position)
	_check(buddy.state == Scav.State.INVESTIGATE and buddy._answering_call and far_away.state == Scav.State.IDLE,
		"a scav that starts a fight calls nearby AI over (they jog toward it); AI far off don't hear it")
	far_away.queue_free()
	buddy.queue_free()
	# Spotted from 25 m: it goes for cover first (if there's any) instead of standing in the open.
	_check(caller.shoot_range >= 70.0, "it shoots back from far off (up to %.0f m) before heading for cover" % caller.shoot_range)
	caller.queue_free()
	await physics_frame
	# You heal (or reload): it pushes in on you instead of strafing.
	var pusher := _spawn(SCAV_SCENE, player.global_position + Vector3(0, 0, 18)) as Scav
	_face_player(pusher)
	pusher.shot_damage = 0
	pusher.flank_chance = 0.0
	pusher._cover_cooldown_left = 99.0
	pusher._alert(player.global_position)
	pusher._set_state(Scav.State.ENGAGE)
	for i in 20:
		await physics_frame
	var before := pusher.global_position.distance_to(player.global_position)
	player.heal_time_left = 2.0  # (as if patching up; reloading works the same)
	for i in 60:
		await physics_frame
	player.heal_time_left = 0.0
	var after := pusher.global_position.distance_to(player.global_position)
	_check(before - after > 1.5, "while you heal or reload it pushes in (%.1f m -> %.1f m)" % [before, after])
	# 0.15.18 (owner): under 40% health counts too, and a proxy (online) goes by the flag its player's game sends.
	var real_health := player.health.current
	pusher._target = player
	player.health.current = 39
	var low_pushes: bool = pusher._target_busy() and int(RemotePlayer.capture(player)[4]) & Hitbox.FLAG_LOW != 0
	player.health.current = 41
	_check(low_pushes and not pusher._target_busy(), "under 40% health the AI push you")
	player.health.current = real_health
	pusher.queue_free()
	var bursts := load(SCAV_SCENE).instantiate() as Scav
	var close := {}
	var far := {}
	for i in 200:
		close[bursts._burst_length(5.0)] = true
		far[bursts._burst_length(35.0)] = true
	_check(close.size() >= 2 and far.size() >= 2 and close.keys().max() > far.keys().max() and far.keys().min() == 1,
		"bursts vary: longer up close (%s), short taps far away (%s)" % [close.keys(), far.keys()])
	bursts.free()
	var idle := load(SCAV_SCENE).instantiate() as Scav
	_check(idle.patrol_pause_max <= 3.0 and idle.loot_time_max <= 4.0, "shorter pauses on patrol, so they keep moving")
	idle.free()
	# 0.12.7 (owner: from a hill he shot lots of scavs that never noticed him).
	# A friend shot dead nearby: it turns toward where the shots came from.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var victim := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	var friend := _spawn(SCAV_SCENE, Vector3(16, 0.1, 30)) as Scav
	var loner := _spawn(SCAV_SCENE, Vector3(-25, 0.1, 30)) as Scav
	for s: Scav in [victim, friend, loner]:
		s._wander_time = 99.0
		s._wander_dir = Vector3.ZERO
	await physics_frame
	victim.health.take_damage(9999, Vector3(30, 0, 60))
	await physics_frame
	_check(friend.state == Scav.State.ALERT and loner.state == Scav.State.IDLE,
		"a friend dying next to it alerts it toward the shooter; AI far off don't notice")
	friend.queue_free()
	loner.queue_free()
	# Gunshots carry farther and alarm it (it hurries over).
	var listener := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	await physics_frame
	listener.hear_noise(listener.global_position + Vector3(30, 0, 0), ItemDB.ITEMS["ak"]["noise"], true)
	_check(listener.state == Scav.State.IDLE, "an AK shot 30 m off is past its hearing (gunshots carry 3/4 of their noise, 0.20.10)")
	listener.hear_noise(listener.global_position + Vector3(24, 0, 0), ItemDB.ITEMS["ak"]["noise"], true)
	_check(listener.state == Scav.State.INVESTIGATE and listener._alarmed, "it hears an AK from 24 m and hurries toward it")
	_check(listener.sight_range >= 75.0, "it can spot you from 75 m (players on hills)")
	# Patrol stops in the open prefer a spot next to cover.
	listener._set_state(Scav.State.IDLE)
	var covered := 0
	for i in 20:
		var spot := listener._pick_patrol_point()
		if listener._patrol_container != null or listener._has_cover_at(spot):
			covered += 1
	_check(covered >= 16, "patrol stops are next to cover or loot (%d of 20)" % covered)
	listener.queue_free()
	await physics_frame
	# 0.12.8 (owner): accuracy is a gradient, worse the farther you are, very poor at the edge of its range.
	var aim := load(SCAV_SCENE).instantiate() as Scav
	_check(aim.hit_chance(5.0) > aim.hit_chance(25.0) and aim.hit_chance(25.0) > aim.hit_chance(50.0)
		and aim.hit_chance(50.0) > aim.hit_chance(75.0) and aim.hit_chance(75.0) <= 0.19,
		"accuracy drops with range: %.2f at 5 m, %.2f at 25, %.2f at 50, %.2f at 75" % [aim.hit_chance(5.0), aim.hit_chance(25.0), aim.hit_chance(50.0), aim.hit_chance(75.0)])
	aim.free()
	# Pressed against a wall going nowhere: it gives up on that spot instead of hugging the wall.
	var hugger := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	await physics_frame
	hugger._cover_phase = Scav.Cover.MOVING
	for i in 60 * 2:
		hugger._check_stuck(1.0 / 60.0, Vector3(3, 0, 0))   # wants to move, doesn't
	_check(hugger._cover_phase == Scav.Cover.NONE, "an AI stuck against a wall gives up on where it was going")
	hugger.queue_free()
	# 0.12.10 (owner: it didn't hide behind the tents): behind low cover it crouches, hitboxes and all.
	var croucher := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	await physics_frame
	var head_up := (croucher.get_node("HeadShape") as Node3D).position.y
	croucher._set_state(Scav.State.ENGAGE)
	croucher._cover_low = true
	croucher._cover_phase = Scav.Cover.HOLDING
	croucher._cover_hold_left = 99.0
	croucher._target = player
	for i in 30:
		await physics_frame
	var head_down := (croucher.get_node("HeadShape") as Node3D).position.y
	var kneel_gap := (croucher.body_pose.joint("Neck").global_transform * BodyPose.HEAD_MID).distance_to(
		(croucher.get_node("HeadShape") as Node3D).global_position)
	_check(croucher._crouched and absf(head_down - head_up * Scav.CROUCH_HEIGHT) < 0.01 and kneel_gap < 0.03
		and croucher.net_capture()[2] & Scav.NET_CROUCH,
		"behind low cover it kneels, head box on its head at the old height (head %.2f m -> %.2f m, %.3f m off)" % [head_up, head_down, kneel_gap])
	croucher.queue_free()
	# 0.12.11 (owner: a friend in town had to fight 8-9 at once): only a few come over; the rest hold, on alert.
	FightBudget.reset(player)
	var crowd: Array[Scav] = []
	for i in 7:
		var c := _spawn(SCAV_SCENE, Vector3(-10 + i * 3.0, 0.1, 30)) as Scav
		c._wander_time = 99.0
		c._wander_dir = Vector3.ZERO
		crowd.append(c)
	await physics_frame
	for c in crowd:
		c.hear_noise(Vector3(0, 0, 0), 50.0)
	var coming := crowd.filter(func(c: Scav) -> bool: return c._is_responding())
	var holding := crowd.filter(func(c: Scav) -> bool: return c.state == Scav.State.SEARCH)
	_check(coming.size() == crowd[0].max_responders and holding.size() == crowd.size() - coming.size(),
		"a gunshot brings at most %d over; the other %d go on alert where they are" % [coming.size(), holding.size()])
	for c in crowd:
		c.queue_free()
	await physics_frame
	# 0.28.11 (owner: AI kept flooding in from all across town to one house fight): one fight pulls in at most
	# FightBudget.BUDGET from elsewhere in total, not just at once; after QUIET_RESET s of quiet there it's full again.
	FightBudget.reset(player)
	var fight_at := Vector3(0, 0, 0)
	for i in FightBudget.BUDGET:
		FightBudget.take(player, fight_at)
	var late := _spawn(SCAV_SCENE, Vector3(5, 0.1, 15)) as Scav
	late._wander_time = 99.0
	late._wander_dir = Vector3.ZERO
	await physics_frame
	late.hear_noise(fight_at + Vector3(3, 0, 0), ItemDB.ITEMS["ak"]["noise"], true)
	var held := late.state == Scav.State.SEARCH and not late._is_responding()
	late._set_state(Scav.State.IDLE)
	late.answer_call(fight_at)
	held = held and late.state == Scav.State.SEARCH
	var far_ok := FightBudget.take(player, fight_at + Vector3(FightBudget.RADIUS + 10.0, 0, 0))
	for f: Dictionary in player.get_viewport().get_meta(&"fight_budget"):
		f["last"] = float(f["last"]) - FightBudget.QUIET_RESET - 1.0
	late._set_state(Scav.State.IDLE)
	late.hear_noise(fight_at, ItemDB.ITEMS["ak"]["noise"], true)
	_check(held and far_ok and late._is_responding(),
		"a fight that already pulled in %d holds the next one on alert (shot or call), a fight elsewhere has its own, and after %d s of quiet it draws again" % [FightBudget.BUDGET, int(FightBudget.QUIET_RESET)])
	late.queue_free()
	FightBudget.reset(player)
	await physics_frame
	# 0.12.12 callouts: it says what it's doing (once per few seconds at most).
	var talker := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	var said: Array[String] = []
	talker.barked.connect(func(kind: String) -> void: said.append(kind))
	await physics_frame
	talker._bark("spotted")
	talker._bark("hurt")
	_check(said == ["spotted"] and Scav.VOICE.has("man_down") and Scav.VOICE.has("flank"),
		"AI call out what they're doing, at most one callout every %.0f s (%s)" % [talker.bark_cooldown, said])
	talker.queue_free()
	# 0.12.12 (owner): Bon and his guards stick to their area: no running to far gunshots; a chase ends at the leash.
	var homebody := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	homebody.stays_home = true
	homebody.home_center = homebody.global_position
	homebody.home_radius = 10.0
	homebody.leash = 20.0
	homebody._wander_time = 99.0
	homebody._wander_dir = Vector3.ZERO
	await physics_frame
	homebody.hear_noise(homebody.global_position + Vector3(0, 0, 40), 60.0)
	var ignored := homebody.state == Scav.State.IDLE
	homebody.global_position = homebody.home_center + Vector3(0, 0, 35)
	homebody._target = player
	homebody._set_state(Scav.State.ENGAGE)
	await physics_frame
	await physics_frame
	_check(ignored and homebody.state == Scav.State.IDLE and homebody._home_return_left > 0.0,
		"a boss ignores gunshots far from its area and gives up a chase past its leash")
	homebody.queue_free()
	# 0.12.13 wounded (owner): badly hurt it limps, shouts for help (calling nearby AI over) and won't push or flank.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var bleeder := _spawn(SCAV_SCENE, Vector3(10, 0.1, 30)) as Scav
	var nearby := _spawn(SCAV_SCENE, Vector3(18, 0.1, 30)) as Scav
	nearby._wander_time = 99.0
	nearby._wander_dir = Vector3.ZERO
	bleeder.heals = 0
	bleeder._heals_left = 0
	var cries: Array[String] = []
	bleeder.barked.connect(func(kind: String) -> void: cries.append(kind))
	await physics_frame
	bleeder._target = player
	bleeder._set_state(Scav.State.ENGAGE)
	bleeder.health.take_damage(70, player.global_position)
	await physics_frame
	_check(bleeder.is_wounded() and "help" in cries and nearby.state == Scav.State.INVESTIGATE
		and bleeder.net_capture()[2] & Scav.NET_WOUNDED,
		"badly hurt it limps and calls for help (%s); a nearby AI comes over" % [cries])
	bleeder.queue_free()
	nearby.queue_free()
	await physics_frame
	# 0.12.17 rivals (owner): scavs never answer a Raider's call.
	var shouter := _spawn(RAIDER_SCENE, Vector3(10, 0.1, 30)) as Scav
	var other_side := _spawn(SCAV_SCENE, Vector3(16, 0.1, 30)) as Scav
	other_side._wander_time = 99.0
	other_side._wander_dir = Vector3.ZERO
	await physics_frame
	shouter._call_for_help(shouter.global_position)
	_check(other_side.state == Scav.State.IDLE, "a scav doesn't answer a Raider's call for help")
	shouter.queue_free()
	other_side.queue_free()
	await physics_frame
	# 0.12.15 suppress and push (owner): you duck out of sight with two on you: one keeps shooting where you were,
	# the other goes around.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var pinner := _spawn(RAIDER_SCENE, Vector3(-30, 0.1, -12)) as Scav
	var mover := _spawn(RAIDER_SCENE, Vector3(-24, 0.1, -12)) as Scav
	var pin_shots := [0]
	pinner.fired.connect(func(_end: Vector3) -> void: pin_shots[0] += 1)
	var flank_wall := _block(Vector3(-21.6, 1.5, -29.6), Vector3(2, 3, 3))   # a flank spot you can't see (0.12.28)
	await physics_frame
	for s: Scav in [pinner, mover]:
		s.shot_damage = 0
		s._target = player
		s._set_state(Scav.State.ENGAGE)
		s._opening = false   # (mid-fight: both already opened fire, 0.17.9)
	pinner._last_seen = player.global_position
	pinner._can_see = false
	pinner._lost_sight_time = 0.5
	_check(pinner._try_suppress() and mover._cover_phase == Scav.Cover.FLANKING,
		"you duck out of sight: one Raider suppresses where you were while the other flanks")
	for i in 120:
		pinner._can_see = false
		pinner._sight_check_time = 1.0
		await physics_frame
	_check(pin_shots[0] >= 2, "...firing at your cover while it does (%d shots)" % pin_shots[0])
	pinner.queue_free()
	mover.queue_free()
	flank_wall.queue_free()
	await physics_frame
	# Shot at from too far to shoot back: it doesn't just walk at you in the open.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var far_one := _spawn(SCAV_SCENE, Vector3(25, 0.1, 25)) as Scav
	far_one.shot_damage = 0
	await physics_frame
	far_one._target = player
	far_one._alert(player.global_position)
	var space := far_one.get_world_3d().direct_space_state
	var exposed := 0.0
	for i in 60 * 4:
		await physics_frame
		var in_view := space.intersect_ray(PhysicsRayQueryParameters3D.create(player.eye_position(), far_one.global_position + Vector3(0, 1.2, 0), 1)).is_empty()
		if in_view and Vector2(far_one.velocity.x, far_one.velocity.z).length() > 0.5 and far_one._cover_phase == Scav.Cover.NONE:
			exposed += 1.0 / 60.0
	_check(far_one._peeks_left == 0 and exposed < 1.0,
		"from %.0f m it moves up cover to cover, not walking at you in the open (%.1f s in the open)" % [far_one.global_position.distance_to(player.global_position), exposed])
	far_one.queue_free()
	player.health.heal(player.health.max_health)
	await physics_frame
	player.health.heal(player.health.max_health)
	await physics_frame


func _section_pathing() -> void:
	# The raid builds a navigation map; a scav walks around a building instead of into its wall.
	var nav := main.get_node("Navigation") as NavBaker
	_check(nav.is_baked and nav.navigation_mesh.get_polygon_count() > 50, "the raid builds a navigation map (%d areas)" % nav.navigation_mesh.get_polygon_count())
	player.teleport_to(Vector3(-30, 0.1, -30))  # out of the way (it shouldn't spot you)
	# Behind the grocery's back wall (z 19.75); the goal is inside, so it has to go round to the front door.
	var scav := _spawn(SCAV_SCENE, Vector3(15, 0.1, 23)) as Scav
	scav.investigate_speed = 1.0
	await physics_frame
	var inside := Vector3(15, 0, 15)
	scav._goal = inside
	scav._set_state(Scav.State.INVESTIGATE)
	var last := scav.global_position
	var stuck_for := 0.0
	var arrived := false
	for i in 60 * 20:
		await physics_frame
		if scav.global_position.distance_to(last) < 0.005:
			stuck_for += 1.0 / 60.0
		else:
			stuck_for = 0.0
		last = scav.global_position
		if Vector2(scav.global_position.x - inside.x, scav.global_position.z - inside.z).length() < 1.5:
			arrived = true
			break
		if stuck_for > 2.0:
			break
	_check(scav._path.size() > 2, "its path goes around the building (%d points)" % scav._path.size())
	_check(arrived, "it walks around the grocery to a spot inside (ended at %s)" % str(scav.global_position.snapped(Vector3.ONE * 0.1)))
	scav.queue_free()


## No AI vaulting (0.14.20, owner: it made AI drop through stair ramps; scrapped): the navigation map has no links
## over cover, and a scav walks round a low wall to get to the far side.
func _section_ai_vault() -> void:
	var nav := main.get_node("Navigation") as NavBaker
	player.teleport_to(Vector3(-30, 0.1, -30))
	# A long sandbag-high wall in the open south-west, a scav on one side and its goal straight across.
	var wall := StaticBody3D.new()
	wall.add_to_group(NavBaker.SOURCE_GROUP)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(24, 1.0, 0.6)
	wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = Vector3(-20, 0.5, 30)
	nav._bake()
	await nav.baked
	await physics_frame
	await physics_frame
	_check(nav.get_children().filter(func(c: Node) -> bool: return c is NavigationLink3D).is_empty(),
		"no navigation links over cover")
	var scav := _spawn(SCAV_SCENE, Vector3(-20, 0.1, 27)) as Scav
	await physics_frame
	var path := AINav.path(scav, scav.global_position, Vector3(-20, 0, 33))
	var round_end := false
	for p in path:
		round_end = round_end or absf(p.x + 20.0) > 12.0
	_check(path.size() > 2 and round_end and path[path.size() - 1].distance_to(Vector3(-20, 0.5, 33)) < 1.0,
		"a scav's path goes round low cover, not over it (%s)" % [path])
	scav.queue_free()
	wall.queue_free()
	# A low platform its path goes over (a carousel's floor): it steps up onto it instead of pushing against the edge.
	var platform := StaticBody3D.new()
	platform.add_to_group(NavBaker.SOURCE_GROUP)
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(8, 0.35, 8)
	platform.add_child(slab)
	main.add_child(platform)
	platform.global_position = Vector3(-20, 0.175, 28)
	await physics_frame
	nav._bake()
	await nav.baked
	for i in 3:
		await physics_frame
	var stepper := _spawn(SCAV_SCENE, Vector3(-20, 0.1, 21.5)) as Scav
	stepper.sight_range = 0.0
	for i in 300:
		stepper._wander_dir = Vector3.BACK
		stepper._wander_point = Vector3(-20, 0.35, 29)
		stepper._patrol_time = 0.0
		await physics_frame
		if stepper.global_position.y > 0.3 and stepper.global_position.z > 26.0:
			break
	_check(stepper.global_position.y > 0.3 and stepper.global_position.z > 26.0,
		"a scav steps up onto a low platform its path goes over (%.1v)" % stepper.global_position)
	stepper.queue_free()
	platform.queue_free()
	await physics_frame
	nav._bake()
	await nav.baked


func _section_patrol() -> void:
	# Unaware scavs patrol across the map at a walking pace instead of idling where they spawned.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var scav := _spawn(SCAV_SCENE, Vector3(30, 0.1, 30)) as Scav  # a corner spawn point
	await physics_frame
	var start := scav.global_position
	var farthest := 0.0
	var top_speed := 0.0
	# Only while it's unaware (left long enough it may well wander into view of the player and react).
	# (20 s, or up to 40 s when its first stop happened to be a close one: it got 14 m once on CI)
	for i in 60 * 40:
		await physics_frame
		if scav.state != Scav.State.IDLE or (i >= 60 * 20 and farthest > 15.0):
			break
		farthest = maxf(farthest, scav.global_position.distance_to(start))
		top_speed = maxf(top_speed, Vector2(scav.velocity.x, scav.velocity.z).length())
	_check(farthest > 15.0, "an unaware scav patrols away from its spawn (%.0f m)" % farthest)
	_check(top_speed > 1.7 and top_speed < scav.move_speed, "it patrols at a walking pace (%.1f m/s)" % top_speed)
	scav.queue_free()
	# 0.12.31 (owner): a zone can keep its AI out of part of it (the town's scavs stay away from the town hall and the
	# bank) and send its patrols round the edges.
	var edger := _spawn(SCAV_SCENE, Vector3(0, 0.1, 30)) as Scav
	await physics_frame
	edger.home_center = Vector3(0, 0, 30)
	edger.home_radius = 25.0
	edger.home_avoid = [Vector3(10, 8.0, 30)]
	edger.home_edge = 0.45
	var in_avoid := 0
	var near_middle := 0
	for i in 40:
		var p := edger._pick_patrol_point()
		if Vector2(p.x - 10, p.z - 30).length() <= 8.0:
			in_avoid += 1
		if edger._patrol_container == null and Vector2(p.x, p.z - 30).length() < 25.0 * 0.3:
			near_middle += 1
	_check(in_avoid == 0 and near_middle == 0, "patrol stops stay out of the zone's no-go part and round its edges (%d in it, %d in the middle)" % [in_avoid, near_middle])
	# 0.15.16 (owner: four AI walking the same path): a patrol doesn't pick a stop another AI is already heading to.
	var walker := _spawn(SCAV_SCENE, Vector3(0, 0.1, 30)) as Scav
	await physics_frame
	walker._wander_point = Vector3(0, 0, 30)
	walker._wander_dir = Vector3.FORWARD
	_check(edger._patrol_taken(Vector3(5, 0, 30)) and not edger._patrol_taken(Vector3(0, 0, 0)),
		"patrols spread out: a stop near where another AI is going is taken")
	walker.queue_free()
	edger.queue_free()


func _section_ai_lod() -> void:
	# 0.14.4 (health check: 32 AI were too slow for phones): a calm AI far from every player thinks and moves 10 times
	# a second instead of every frame, but still moves smoothly, and anything that alerts it brings it straight back.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var scav := _spawn(SCAV_SCENE, Vector3(30, 0.1, 30)) as Scav
	scav.sight_range = 20.0   # (the test map is small: "far" is past what it can see, plus a margin)
	await _frames(40)
	_check(scav._lod_far and scav.state == Scav.State.IDLE, "a calm AI far from the player goes to the slow rate")
	var slow_ticks := 0
	var frames := 0
	var biggest_step := 0.0
	var top_speed := 0.0
	var start := scav.global_position
	var last := scav.global_position
	for i in 60 * 15:
		await physics_frame
		if scav.state != Scav.State.IDLE:
			break
		frames += 1
		if scav._glide_frame == 1 and scav._tick_delta > 0.09:   # (just took a slow tick)
			slow_ticks += 1
		biggest_step = maxf(biggest_step, Vector2(scav.global_position.x - last.x, scav.global_position.z - last.z).length())
		top_speed = maxf(top_speed, Vector2(scav.velocity.x, scav.velocity.z).length())
		last = scav.global_position
	_check(slow_ticks > 0 and absf(frames / float(slow_ticks) - Scav.LOD_FRAMES) < 1.0,
		"it thinks every %d frames (%d slow ticks in %d frames)" % [Scav.LOD_FRAMES, slow_ticks, frames])
	_check(scav.global_position.distance_to(start) > 8.0 and top_speed < scav.move_speed,
		"it still patrols at a walking pace (%.0f m, %.1f m/s)" % [scav.global_position.distance_to(start), top_speed])
	_check(biggest_step < top_speed / 60.0 * 1.6 + 0.01,
		"it glides smoothly between ticks (biggest step in one frame %.3f m)" % biggest_step)
	# A noise reaches it at once and brings it back to every frame.
	scav.noise_uncertainty = 0.0   # (a random guess right where it stands would end the walk at once)
	scav.hear_noise(scav.global_position + Vector3(3, 0, 0), 20.0)
	await physics_frame
	await physics_frame
	_check(scav.state == Scav.State.INVESTIGATE and absf(scav._tick_delta - 1.0 / 60.0) < 0.001,
		"a noise wakes it straight away (%s, tick %.3f s)" % [Scav.State.keys()[scav.state], scav._tick_delta])
	# A player coming near brings it back too.
	scav._set_state(Scav.State.IDLE)
	await _frames(40)
	player.teleport_to(scav.global_position + Vector3(20, 0, 0))
	await _frames(40)
	_check(not scav._lod_far, "a player within range keeps it at full rate")
	scav.queue_free()


func _section_scav_looting() -> void:
	# Like a player, a patrolling scav stops at a loot container and searches it, but takes nothing (owner).
	player.teleport_to(Vector3(-30, 0.1, -30))
	var crate := main.get_node("Loot/Crate0") as LootContainer
	var before: int = crate.grid.stacks.size()
	var scav := _spawn(SCAV_SCENE, crate.global_position + Vector3(6, 0.1, 0)) as Scav
	await physics_frame
	scav._wander_dir = Vector3.ZERO
	scav._wander_time = 0.0
	scav.jog_chance = 0.0
	# Force this patrol leg to the crate.
	var map := scav.get_world_3d().navigation_map
	var looted := false
	for i in 60 * 15:
		if scav._wander_dir == Vector3.ZERO and scav._wander_time <= 0.0 and not looted:
			scav._wander_point = NavigationServer3D.map_get_closest_point(map, crate.global_position)
			scav._patrol_container = crate
			scav._wander_dir = Vector3.FORWARD
			scav._patrol_time = 0.0
		await physics_frame
		if scav._looting_left > 0.0:
			looted = true
			break
	_check(looted and scav.state == Scav.State.IDLE, "a patrolling scav stops to search a crate")
	var after: int = crate.grid.stacks.size()
	_check(after == before, "...but takes nothing from it (%d -> %d stacks)" % [before, after])
	scav.queue_free()
	# About a third of patrol legs are jogs.
	var tester := _spawn(SCAV_SCENE, Vector3(30, 0.1, 30)) as Scav
	await physics_frame
	var jogs := 0
	for i in 90:
		tester._pick_patrol_point()
		if tester._patrol_jog:
			jogs += 1
	_check(jogs > 15 and jogs < 45, "about 1 in 3 patrol legs is a jog (%d of 90)" % jogs)
	tester.queue_free()


func _section_cover() -> void:
	# 0.15.26 (owner): sniped from beyond its range with no way to shoot back, it runs off and lies low.
	player.teleport_to(Vector3(-30, 0.1, -30))
	var sniped := _spawn(SCAV_SCENE, Vector3(-30, 0.1, -30) + Vector3(1, 0, 1).normalized() * 80.0) as Scav
	sniped.shot_damage = 0
	await _frames(5)
	var sniped_from := sniped.global_position.distance_to(player.global_position)
	sniped.health.take_damage(10, player.global_position + Vector3(0, 1.5, 0))
	for i in 60 * 10:
		await physics_frame
	var sniped_to := sniped.global_position.distance_to(player.global_position)
	_check(sniped._fled_left > 0.0 and sniped._hides_at(sniped.get_world_3d().direct_space_state, player.eye_position(), sniped.global_position) > 0,
		"sniped from out of its range, it gets into the nearest cover and lies low (%.0f m -> %.0f m)" % [sniped_from, sniped_to])
	sniped.queue_free()
	await physics_frame
	# Fighting comes first; in a break (nobody shooting at it for a bit) a scav ducks behind something nearby,
	# holds a moment, then comes back out to fight. Next to the police station (walls x -20..-10, z -20..-10).
	player.teleport_to(Vector3(-15, 0.1, 0))
	# (0.41.34: only cover a few steps away, so it starts by the corner.)
	var scav := _spawn(SCAV_SCENE, Vector3(-8, 0.1, -10.5)) as Scav
	_face_player(scav)
	scav.shot_damage = 0  # watching it move, not dying
	scav.flank_chance = 0.0  # (scavs flank sometimes since 0.12.3; this checks cover)
	scav.close_fight_range = 0.0  # (10 m away: up close it would shoot back first, 0.12.30)
	scav.chase_range = 0.0  # (and in range it would mostly chase you, 0.12.33)
	await physics_frame
	scav._alert(player.global_position)
	scav._set_state(Scav.State.ENGAGE)
	var took_cover := false
	var hidden_in_cover := false
	var came_back := false
	for i in 60 * 12:
		await physics_frame
		if scav._cover_phase == Scav.Cover.HOLDING and not took_cover:
			took_cover = true
			var eyes := player.camera.global_position
			var query := PhysicsRayQueryParameters3D.create(eyes, scav.global_position + Vector3(0, 1.3, 0), 1)
			hidden_in_cover = not scav.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
		if took_cover and scav._cover_phase == Scav.Cover.PEEKING and scav._can_see:
			came_back = true
			break
	_check(took_cover and hidden_in_cover, "in a break in the fight, a scav moves to cover you can't see")
	_check(came_back, "...then peeks back out to fight")
	scav.queue_free()
	# Two friends side by side don't pick the same cover spot (0.12.29: each gets its own, no bunching).
	var pair: Array[Scav] = []
	for x in [-8.0, -7.0]:
		var s := _spawn(SCAV_SCENE, Vector3(x, 0.1, -8)) as Scav
		_face_player(s)
		s.shot_damage = 0
		s.flank_chance = 0.0
		pair.append(s)
	await physics_frame
	for s in pair:
		s._target = player
		s._set_state(Scav.State.ENGAGE)
		s._try_take_cover(s.cover_search_radius)
	_check(pair[0]._cover_phase == Scav.Cover.MOVING and pair[1]._cover_phase == Scav.Cover.MOVING
		and pair[1]._spot_taken(pair[0]._cover_point) and pair[0]._cover_point.distance_to(pair[1]._cover_point) >= 2.0,
		"two scavs side by side head for different cover spots (%.1f m apart)" % pair[0]._cover_point.distance_to(pair[1]._cover_point))
	for s in pair:
		s.queue_free()
	# Fights from cover (0.12.6, owner): even while you keep shooting, between its bursts it gets to cover, then
	# peeks out to shoot from where it could see you, and ducks back in.
	var fighter := _spawn(SCAV_SCENE, Vector3(-8, 0.1, -10.5)) as Scav   # (cover a few steps away, 0.41.34)
	_face_player(fighter)
	fighter.shot_damage = 0
	fighter.flank_chance = 0.0
	fighter.close_fight_range = 0.0
	fighter.chase_range = 0.0
	await physics_frame
	fighter._alert(player.global_position)
	fighter._set_state(Scav.State.ENGAGE)
	var phases := {}
	var shots := [0]
	fighter.fired.connect(func(_end: Vector3) -> void:
		if fighter._cover_phase == Scav.Cover.PEEKING:
			shots[0] += 1)
	# (Up to 16 s: how soon it gets a lull to duck in depends on the random rolls.)
	for i in 60 * 16:
		if i % 30 == 0:
			fighter.notice_threat()  # the player firing every half second
		await physics_frame
		phases[fighter._cover_phase] = true
		if phases.has(Scav.Cover.HOLDING) and phases.has(Scav.Cover.PEEKING) and shots[0] > 0:
			break
	_check(phases.has(Scav.Cover.HOLDING) and phases.has(Scav.Cover.PEEKING) and shots[0] > 0,
		"under fire it fights from cover: ducks in, peeks out and shoots from there (%d shots peeking)" % shots[0])
	fighter.queue_free()
	# In range to really hurt you it comes at you shooting (0.12.33, owner: "should prio chasing u"), all the way in
	# (0.12.36), and doesn't take cover first.
	var chaser := _spawn(SCAV_SCENE, Vector3(-15, 0.1, 22)) as Scav
	_face_player(chaser)
	chaser.shot_damage = 0
	chaser.flank_chance = 0.0
	chaser.chase_cover_chance = 0.0
	await physics_frame
	chaser._alert(player.global_position)
	chaser._set_state(Scav.State.ENGAGE)
	var chase_shots := [0]
	chaser.fired.connect(func(_end: Vector3) -> void: chase_shots[0] += 1)
	var chased := false
	var closest := 99.0
	for i in 60 * 13:   # (+3 s: it opens fire standing first, 0.17.9)
		await physics_frame
		chased = chased or chaser.tactic == Scav.Tactic.CHASE
		closest = minf(closest, chaser.global_position.distance_to(player.global_position))
	_check(chased and chase_shots[0] > 0 and closest < 3.5,
		"in range it chases you while shooting, all the way in (%d shots, got to %.1f m)" % [chase_shots[0], closest])
	chaser.queue_free()


func _section_comfort() -> void:
	# Comfort and control options (0.41.28): each does what it says, and off is how the game always was.
	var gun := player.gun
	player.teleport_to(START_SPOT)
	player.rotation.y = PI
	gun.in_mag = gun.mag_size
	await create_timer(0.8).timeout
	_check(is_equal_approx(player.look_speed(), GameSettings.sensitivity), "from the hip the look speed is the sensitivity")
	GameSettings.aim_sensitivity = 0.5
	gun.aim = 1.0
	# Field of view (0.41.31): narrower if you like, never wider than the game's own; aimed in, nothing changes.
	_check(is_equal_approx(GameSettings.camera_fov(80.0), 80.0), "the view starts as wide as it always was")
	GameSettings.fov = 90.0
	_check(absf(GameSettings.camera_fov(80.0) - 58.7) < 0.2, "a 90 degree view is narrower")
	GameSettings.set_fov(150.0)
	_check(is_equal_approx(GameSettings.camera_fov(80.0), 80.0), "it can't be made wider than the game's own")
	_check(is_equal_approx(player.look_speed(), GameSettings.sensitivity * 0.5 * player.camera.fov / player.base_fov), "aimed, the aim sensitivity counts too")
	gun.aim = 0.0
	GameSettings.aim_sensitivity = 1.0
	GameSettings.invert_y = true
	_check(Player.look_up_sign() < 0.0, "inverted, up looks down")
	GameSettings.invert_y = false
	# Tap to sprint: one tap keeps you sprinting until you stop going forward.
	GameSettings.sprint_toggle = true
	Input.action_press("move_forward")
	await create_timer(0.2).timeout
	await _press_physics("sprint")
	await create_timer(0.4).timeout
	_check(player.is_sprinting(), "tap to sprint: one tap keeps sprinting")
	_check(player._sprint_fov > 0.5, "the view widens while sprinting")
	GameSettings.camera_motion = false
	await create_timer(1.2).timeout
	_check(player.is_sprinting() and player._sprint_fov < 0.2 and player._cam_bob.length() < 0.002, "camera motion off: no wider view and no head bob")
	GameSettings.camera_motion = true
	Input.action_release("move_forward")
	await create_timer(0.2).timeout
	Input.action_press("move_forward")
	await create_timer(0.2).timeout
	_check(not player.is_sprinting(), "stopping ends the sprint")
	GameSettings.sprint_toggle = false
	# Firing wins over a held sprint (owner OK'd 2026-12-25), after the usual raise.
	player.teleport_to(START_SPOT)
	Input.action_press("sprint")
	await create_timer(0.4).timeout
	_check(player.is_sprinting(), "sprinting with the key held")
	TouchInput.test_playing = true
	await _frames(3)
	var before := gun.in_mag
	Input.action_press("shoot")
	await create_timer(0.1).timeout
	_check(not player.is_sprinting() and gun.in_mag == before, "firing stops the sprint, and the gun comes up first")
	await create_timer(gun.raise_time + 0.25).timeout
	_check(gun.in_mag < before, "then it shoots")
	Input.action_release("shoot")
	await create_timer(0.3).timeout
	_check(player.is_sprinting(), "letting go, the sprint picks up again")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await create_timer(0.5).timeout
	# An early click with a semi-auto counts once the gun is ready, and only once.
	var was_auto := gun.auto
	gun.auto = false
	gun._cooldown = 0.08
	var loaded := gun.in_mag
	await _press("shoot")
	_check(gun.in_mag == loaded, "an early click doesn't beat the gun's rate")
	await create_timer(0.4).timeout
	_check(gun.in_mag == loaded - 1, "the early click fires once when the gun is ready")
	gun._cooldown = 0.5
	await _press("shoot")
	await create_timer(0.7).timeout
	_check(gun.in_mag == loaded - 1, "a click far too early is forgotten")
	gun.auto = was_auto
	# Tap to aim.
	GameSettings.aim_toggle = true
	await _press("aim")
	await create_timer(0.3).timeout
	_check(gun.wants_aim(), "tap to aim: one tap stays aimed")
	await _press("aim")
	await create_timer(0.1).timeout
	_check(not gun.wants_aim(), "a second tap stops")
	GameSettings.aim_toggle = false
	TouchInput.test_playing = false
	gun.in_mag = gun.mag_size
	player.teleport_to(START_SPOT)
	player.rotation.y = 0.0


## Taps an action long enough for the physics step to see it.
func _press_physics(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)


func _section_lean() -> void:
	# Online (0.13.8): leaning tips the body's hitbox with the model, so a shoulder round a corner can be hit.
	var shoulder_shot := func(lean: float) -> bool:
		var state := [Vector3.ZERO, 0.0, 0.0, lean, 0]
		return not Hitbox.trace(state, Vector3(0.55, 1.2, 3), Vector3(0.55, 1.2, -3)).is_empty()
	_check(shoulder_shot.call(1.0) and not shoulder_shot.call(0.0), "online, a leaning player's shoulder is hittable past their feet")
	# Q/E lean: the head shifts and tilts; no sprinting while leaning. Interact moved to F.
	var interact_keys := InputMap.action_get_events("interact")
	_check(interact_keys.size() > 0 and (interact_keys[0] as InputEventKey).physical_keycode == KEY_F, "interact is on F")
	_check((InputMap.action_get_events("lean_left")[0] as InputEventKey).physical_keycode == KEY_Q
		and (InputMap.action_get_events("lean_right")[0] as InputEventKey).physical_keycode == KEY_E, "lean is on Q / E")
	Input.action_press("lean_right")
	await create_timer(0.5).timeout
	_check(player.lean > 0.9 and player.head.position.x > 0.3, "leaning right moves the head over (%.2f m)" % player.head.position.x)
	_check(player.camera.rotation.z < -0.15, "...and tilts the camera")
	player.rotation.y = PI
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await create_timer(0.5).timeout
	_check(not player.is_sprinting(), "can't sprint while leaning")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	Input.action_release("lean_right")
	await create_timer(0.5).timeout
	_check(absf(player.head.position.x) < 0.05, "letting go stops leaning")
	# Tap-to-toggle mode (the setting for touch screens).
	GameSettings.lean_toggle = true
	await _press("lean_left")
	await create_timer(0.5).timeout
	_check(player.lean < -0.9, "tap mode: one tap leans and stays leaning")
	await _press("lean_left")
	await create_timer(0.5).timeout
	_check(absf(player.lean) < 0.1, "tap mode: tapping again stops")
	GameSettings.lean_toggle = false
	# No leaning through walls: next to the grocery's west wall (surface at x 9.0), facing +Z so "left" is +X,
	# leaning left goes only as far as there's room.
	player.teleport_to(Vector3(8.5, 0.1, 15))
	player.rotation.y = PI
	await physics_frame
	Input.action_press("lean_left")
	await create_timer(0.5).timeout
	Input.action_release("lean_left")
	var head_x := player.head.global_position.x
	_check(head_x < 9.25 - 0.1, "leaning into a wall stops short of it (head at x %.2f, wall at 9.25)" % head_x)
	# ...and other players see the lean as far as it really went (0.25.19): their body and hitboxes don't tip into it.
	player.teleport_to(Vector3(8.6, 0.1, 15))   # right against it
	await physics_frame
	Input.action_press("lean_left")
	await create_timer(0.5).timeout
	var sent := RemotePlayer.capture(player)
	Input.action_release("lean_left")
	var head_box: Vector3 = Basis(Vector3.UP, sent[1]) * (Hitbox.parts(sent[4], sent[3], sent[2])[0][0] as Vector3)
	var head_side: float = sent[0].x + head_box.x + Hitbox.HEAD_SIZE.x * 0.5
	_check(player.lean < -0.9 and absf(sent[3]) < 0.7 and head_side < 9.02,
		"leaning at a wall, others see you lean only as far as there's room (lean %.2f, head box's side at x %.2f, wall 9.0)" % [sent[3], head_side])


func _section_hurt() -> void:
	# 0.12.32 (owner): badly hurt AI don't run away. They play safer (no pushing or flanking) and keep fighting,
	# and patch up (+40 HP over 4 s) only once the fight goes quiet; shooting it interrupts the heal.
	var checker := _spawn(SCAV_SCENE, Vector3(30, 0.1, 30)) as Scav
	await physics_frame
	checker.health.take_damage(60)
	var hurt_at_40 := checker.is_hurt()
	checker.health.take_damage(15)
	_check(not hurt_at_40 and checker.is_hurt(), "a scav plays safer once badly hurt (not at 40 HP, yes at 25)")
	checker.queue_free()
	player.teleport_to(Vector3(-15, 0.1, 0))
	var scav := _spawn(SCAV_SCENE, Vector3(-8, 0.1, -8)) as Scav
	_face_player(scav)
	scav.shot_damage = 0
	scav.close_fight_range = 0.0
	await physics_frame
	scav._alert(player.global_position)
	scav._set_state(Scav.State.ENGAGE)
	scav.health.take_damage(75, player.global_position)  # 25 HP left: below 30%
	var hp_hurt := scav.health.current
	var hurt_shots := [0]
	scav.fired.connect(func(_end: Vector3) -> void: hurt_shots[0] += 1)
	var bold := false
	var hurt_start := scav.global_position
	var strayed := 0.0
	for i in 60 * 8:
		await physics_frame
		bold = bold or scav.tactic in [Scav.Tactic.PUSH, Scav.Tactic.FLANK, Scav.Tactic.CHASE]
		strayed = maxf(strayed, scav.global_position.distance_to(hurt_start))
	_check(hurt_shots[0] >= 1 and strayed < 8.0 and not bold,
		"badly hurt it repositions and keeps fighting: no running off, pushing or flanking (%d shots, moved %.1f m)" % [hurt_shots[0], strayed])
	# Out of sight and nothing shooting at it: it patches up after a few quiet seconds.
	var screen := _block((player.global_position + scav.global_position) / 2.0 + Vector3(0, 1.5, 0), Vector3(8, 3, 8))
	var healed := false
	for i in 60 * 12:
		await physics_frame
		if scav.health.current > hp_hurt:
			healed = true
			break
	_check(healed and scav.health.current == hp_hurt + scav.heal_amount, "once it's quiet it patches up (+%d HP: %d -> %d)" % [scav.heal_amount, hp_hurt, scav.health.current])
	screen.queue_free()
	scav.queue_free()
	# Shooting it while it heals interrupts the heal.
	var patient := _spawn(SCAV_SCENE, Vector3(-8, 0.1, -8)) as Scav
	patient.shot_damage = 0
	await physics_frame
	patient._alert(player.global_position)
	patient._set_state(Scav.State.ENGAGE)
	patient.health.take_damage(65)
	patient._start_heal()
	await create_timer(1.0).timeout
	patient.health.take_damage(5, player.global_position)
	await create_timer(3.5).timeout
	_check(patient._cover_phase != Scav.Cover.HEALING and patient.health.current == 30, "getting shot interrupts its heal (hp %d)" % patient.health.current)
	patient.queue_free()
	await physics_frame
	# 0.12.30 (owner): up close with no cover a step away, its first instinct is to shoot back, not run round.
	player.teleport_to(Vector3(30, 0.1, -30))
	var brawler := _spawn(SCAV_SCENE, Vector3(30, 0.1, -36)) as Scav
	_face_player(brawler)
	brawler.shot_damage = 0
	var brawl_shots := [0]
	brawler.fired.connect(func(_end: Vector3) -> void: brawl_shots[0] += 1)
	await physics_frame
	brawler._alert(player.global_position)
	var backed := 0.0
	var brawl_dist := brawler.global_position.distance_to(player.global_position)
	for i in 60 * 2:
		await physics_frame
		backed = maxf(backed, brawler.global_position.distance_to(player.global_position) - brawl_dist)
	_check(brawl_shots[0] >= 2 and backed < 1.0, "up close it shoots back first, no running off (%d shots, backed off %.1f m)" % [brawl_shots[0], backed])
	brawler.queue_free()
	await physics_frame
	# 0.12.31 (owner: priorities felt wrong): badly hurt up close with no cover a few steps away, it keeps shooting
	# back instead of turning its back to run (or patching up in the open in front of you).
	var cornered := _spawn(SCAV_SCENE, Vector3(30, 0.1, -36)) as Scav
	_face_player(cornered)
	cornered.shot_damage = 0
	var cornered_shots := [0]
	cornered.fired.connect(func(_end: Vector3) -> void: cornered_shots[0] += 1)
	await physics_frame
	cornered._alert(player.global_position)
	await create_timer(0.4).timeout
	cornered.health.take_damage(75, player.global_position)
	var shots_before: int = cornered_shots[0]
	var cornered_start := cornered.global_position
	var cornered_moved := 0.0
	var healed_in_open := false
	for i in 60 * 2:
		await physics_frame
		cornered_moved = maxf(cornered_moved, cornered.global_position.distance_to(cornered_start))
		healed_in_open = healed_in_open or cornered._cover_phase == Scav.Cover.HEALING
	_check(cornered_shots[0] - shots_before >= 2 and cornered_moved < 4.0 and not healed_in_open,
		"hurt up close with no cover near, it fights back (%d shots, moved %.1f m, healed in the open: %s)" % [
			cornered_shots[0] - shots_before, cornered_moved, healed_in_open])
	cornered.queue_free()
	await physics_frame
	# 0.12.30 (owner): it hears you walk up behind it, looks round and spots you.
	player.teleport_to(Vector3(30, 0.1, -25))
	var listener := _spawn(SCAV_SCENE, Vector3(30, 0.1, -30)) as Scav
	listener.look_at(listener.global_position + Vector3(0, 0, -10))   # facing away from you
	listener._wander_time = 99.0
	listener._wander_dir = Vector3.ZERO
	listener.shot_damage = 0
	await physics_frame
	player._make_noise(player.walk_noise)
	var noticed := false
	for i in 90:
		await physics_frame
		if listener.state in [Scav.State.ALERT, Scav.State.ENGAGE]:
			noticed = true
			break
	_check(noticed, "a scav facing away hears your footsteps 5 m behind it, turns and spots you")
	listener.queue_free()


func _section_ai_reload() -> void:
	# 0.41.3 (owner): AI run out of bullets: after a full magazine it stops about 2.5 s to reload, then fires again. Not
	# bosses or snipers. In the open here (no cover close by).
	player.teleport_to(Vector3(0, 0.1, -30))
	player.health.heal(player.health.max_health)
	var scav := _spawn(SCAV_SCENE, Vector3(0, 0.1, -14)) as Scav
	_face_player(scav)
	scav.shot_damage = 0
	scav.never_cover = true
	scav._alert(player.global_position)
	scav._set_state(Scav.State.ENGAGE)
	var shots := [0, 0]   # all, and while it reloads
	scav.fired.connect(func(_end: Vector3) -> void:
		shots[0] += 1
		shots[1] += 1 if scav.is_reloading() else 0)
	var mag := int(ItemDB.ITEMS.get(scav.carried_gun, {}).get("mag", 30))
	var at_reload := -1
	var reload_time := 0.0
	var flagged := false
	for i in 60 * 40:
		await physics_frame
		if scav.is_reloading():
			if at_reload < 0:
				at_reload = shots[0]
			reload_time += 1.0 / 60.0
			flagged = flagged or int(scav.net_capture()[2]) & Scav.NET_RELOAD != 0
		elif at_reload >= 0 and shots[0] > at_reload:
			break
	_check(at_reload == mag, "a scav reloads after a full magazine (%d of %d shots)" % [at_reload, mag])
	_check(absf(reload_time - Scav.RELOAD_TIME) < 0.2 and shots[1] == 0 and shots[0] > at_reload and flagged,
		"for about 2.5 s without a shot (every screen is told), then it fires again (%.1f s)" % reload_time)
	scav.queue_free()
	for path: String in [BOSS_SCENE, SNIPER_SCENE, "res://scenes/boss_raijin.tscn", "res://scenes/boss_volt.tscn"]:
		var foe := (load(path) as PackedScene).instantiate() as Scav
		_check(not foe.reloads, "%s doesn't reload" % path.get_file())
		foe.free()
	# A sniper hit on its perch gets a shot off, then ducks and comes up somewhere else.
	var sniper := _spawn(SNIPER_SCENE, Vector3(0, 0.1, 10)) as Scav
	_face_player(sniper)
	sniper.shot_damage = 0
	sniper.home_center = sniper.global_position
	sniper.home_radius = 3.0
	sniper._alert(player.global_position)
	await _frames(60)
	sniper.health.take_damage(1, player.global_position)
	var down := 0.0
	var moved := 0.0
	var strayed := 0.0
	for i in 60 * 9:
		await physics_frame
		strayed = maxf(strayed, Vector2(sniper.global_position.x - sniper.home_center.x, sniper.global_position.z - sniper.home_center.z).length())
		if sniper._cover_phase == Scav.Cover.HOLDING:
			down += 1.0 / 60.0
		elif down > 0.0 and sniper._cover_phase == Scav.Cover.NONE:
			var shown := sniper._shown_at   # (where it ducked: the hit knocks it back a step first)
			moved = Vector2(sniper.global_position.x - shown.x, sniper.global_position.z - shown.z).length()
			break
	_check(down >= 1.9 and down <= 4.1 and moved >= 1.0 and strayed <= 3.2,
		"a sniper that's hit ducks for 2-4 s, then shows itself somewhere else on its perch (%.1f s, %.1f m)" % [down, moved])
	sniper.queue_free()
	await physics_frame


func _section_ai_grenades() -> void:
	# 0.41.3 (owner): AI run from a grenade that lands by them; a scav may freeze instead.
	player.teleport_to(Vector3(0, 0.1, -40))
	var runner := _spawn(RAIDER_SCENE, Vector3(0, 0.1, 5)) as Scav
	var frozen := _spawn(SCAV_SCENE, Vector3(2, 0.1, 5)) as Scav
	for ai: Scav in [runner, frozen]:
		ai._wander_time = 99.0
		ai._wander_dir = Vector3.ZERO
	frozen.grenade_freeze = 1.0
	_check(runner.grenade_freeze == 0.0 and runner.grenade_reaction < frozen.grenade_reaction, "Raiders react to a grenade faster than scavs and never freeze")
	await _frames(3)
	var from := runner.global_position
	var stood := frozen.global_position
	var grenade := Grenade.spawn(main, Vector3(1, 1.2, 5), Vector3(0, -2, 0))
	var at := grenade.global_position
	while is_instance_valid(grenade) and grenade.fuse > 0.1:
		await physics_frame
	var ran := runner.global_position.distance_to(from)
	_check(ran > 3.0 and runner.global_position.distance_to(at) > 4.0, "a Raider runs from a grenade at its feet (%.1f m)" % ran)
	_check(frozen.global_position.distance_to(stood) < 1.0, "a scav that freezes stays put")
	await _frames(20)
	_check(runner._grenade == null and runner.health.current > frozen.health.current, "the one that ran is hurt less, and both carry on")
	runner.queue_free()
	frozen.queue_free()
	await physics_frame


func _section_boss_styles() -> void:
	# 0.41.4 (owner): Ace hunts (comes round your side), Orbit commands (keeps 20-35 m off), Bon and Raijin as they were.
	# Same gun, health, damage and aim as before. Bloxov presses you up close and doesn't stay hidden long.
	var got := {}
	for who: String in ["boss", "boss_raijin", "boss_ace", "boss_orbit"]:
		var b := (load("res://scenes/%s.tscn" % who) as PackedScene).instantiate() as Scav
		got[who] = [b.circles, b.stand_off, [b.shot_damage, b.accuracy_near, b.accuracy_far, b.burst_size, b.loadout]]
		b.free()
	_check(got["boss_ace"][0] > 0.0 and got["boss_ace"][1] == Vector2.ZERO and got["boss_orbit"][0] == 0.0 and got["boss_orbit"][1] == Vector2(20, 35)
		and ["boss", "boss_raijin"].all(func(w: String) -> bool: return got[w][0] == 0.0 and got[w][1] == Vector2.ZERO)
		and got["boss_ace"][2] == got["boss"][2] and got["boss_orbit"][2] == got["boss"][2],
		"Ace is the hunter, Orbit the commander, with Bon's gun, damage and aim")
	# (the practice dummy stands right behind him: out of his way for this)
	var dummy_at := dummy.position
	dummy.position.x += 30.0
	player.teleport_to(Vector3(0, 0.1, -30))
	var orbit := _spawn("res://scenes/boss_orbit.tscn", Vector3(0, 0.1, -20)) as Scav
	_face_player(orbit)
	orbit.shot_damage = 0
	orbit.melee_damage = 0
	orbit._alert(player.global_position)
	# How far he gets while he stands and fights: he may set off round your side after a few seconds, which brings
	# him closer again.
	var off := 0.0
	for i in 60 * 6:
		await physics_frame
		if orbit.tactic == Scav.Tactic.STAND:
			off = maxf(off, orbit.global_position.distance_to(player.global_position))
	_check(off > 14.0 and off < 36.0, "10 m from you, Orbit backs off as he fights (%.0f m)" % off)
	dummy.position = dummy_at
	orbit.queue_free()
	await physics_frame
	var him := _spawn("res://scenes/bloxov_ai.tscn", Vector3(0, 0.1, -14)) as BloxovAI
	him.shot_damage = 0
	him._target = player
	him._last_seen = player.global_position
	him.state = Scav.State.ENGAGE
	_check(him._presses(), "Bloxov presses a player close by like any AI PMC")
	him._cover_phase = Scav.Cover.HOLDING
	him._ambush_left = 9.0
	him._unseen_time = BloxovAI.HIDE_MOST - 0.5
	him._come_out()
	var still_hid: bool = him._cover_phase == Scav.Cover.HOLDING and him._ambush_left > 0.0
	him._unseen_time = BloxovAI.HIDE_MOST + 0.1
	him._come_out()
	_check(still_hid and him._cover_phase == Scav.Cover.NONE and him._ambush_left == 0.0, "and comes out after 4 s hidden")
	him._cover_phase = Scav.Cover.HEALING
	him._come_out()
	_check(him._cover_phase == Scav.Cover.HEALING, "unless he's patching up")
	him.queue_free()
	await physics_frame


func _section_ai_bodies() -> void:
	# 0.41.5 (owner): a patrol that comes across one of its own dead stops, calls it out, looks around and is wary for 30 s,
	# without learning where you are.
	player.teleport_to(Vector3(0, 0.1, -60))
	for node in main.get_tree().get_nodes_in_group(Scav.UNFOUND):
		node.remove_from_group(Scav.UNFOUND)   # (bodies earlier tests left)
	var dead := _spawn(SCAV_SCENE, Vector3(0, 0.1, 5)) as Scav
	await _frames(3)
	dead.health.take_damage(500, dead.global_position + Vector3(0, 0, 5))
	await _frames(3)
	_check(main.get_tree().get_nodes_in_group(Scav.UNFOUND).size() >= 1, "a scav that dies alone leaves a body nobody knows of")
	var raider := _spawn(RAIDER_SCENE, Vector3(2, 0.1, -4)) as Scav
	var scav := _spawn(SCAV_SCENE, Vector3(-2, 0.1, -4)) as Scav
	var calls: Array[String] = []
	scav.barked.connect(func(kind: String) -> void: calls.append(kind))
	for ai: Scav in [raider, scav]:
		ai._wander_time = 99.0
		ai._wander_dir = Vector3.ZERO
		ai.rotation.y = 0.0   # (their backs to it)
	await _frames(60)
	_check(scav.state == Scav.State.IDLE and calls.is_empty(), "with its back to the body it doesn't notice it")
	for ai: Scav in [raider, scav]:
		ai.rotation.y = PI
	await _frames(45)
	_check(scav.state == Scav.State.SEARCH and calls == ["man_down"] and scav._wary_left > 25.0,
		"a scav that sees it stops, calls it out and is wary for 30 s (%s)" % [calls])
	_check(raider.state == Scav.State.IDLE, "another side's body means nothing to a Raider")
	for i in 60 * 8:
		await physics_frame
		if scav.state == Scav.State.IDLE:
			break
	await _frames(60)
	_check(scav.state == Scav.State.IDLE and calls == ["man_down"], "it goes back to its patrol, and one body is found once")
	raider.queue_free()
	scav.queue_free()
	for node in main.get_tree().get_nodes_in_group("loot_containers"):
		if (node as Node3D).global_position.distance_to(Vector3(0, 0.1, 5)) < 2.0:
			node.queue_free()
	await physics_frame


func _section_raiders() -> void:
	# Raiders are harder (owner); scavs keep their behavior. Raiders: hear fights from farther, flank, sneak when close,
	# hunt longer, cover/heal better, and sometimes come as a duo.
	var scav := _spawn(SCAV_SCENE, Vector3(30, 0.1, 30)) as Scav
	var raider := _spawn(RAIDER_SCENE, Vector3(-30, 0.1, 30)) as Scav
	_check(scav.hearing_mult == 1.0 and scav.flank_chance > 0.0 and scav.flank_chance < raider.flank_chance and scav.sneak_range == 0.0
		and scav.give_up_time == 6.0 and scav.heals == 1,
		"scavs keep their behavior (no Raider tricks except flanking, less often: 0.12.3)")
	_check(raider.hearing_mult > 1.0 and raider.flank_chance > 0.0 and raider.sneak_range > 0.0 and raider.give_up_time > scav.give_up_time
		and raider.search_time > scav.search_time and raider.heals > scav.heals and raider.cover_cooldown < scav.cover_cooldown, "Raiders get the harder behavior")
	# Hears a gunshot from farther than a scav would (comes toward fights).
	for s in [scav, raider]:
		s._wander_time = 99.0
		s._wander_dir = Vector3.ZERO
	await physics_frame
	var shot_from := raider.global_position + Vector3(0, 0, -35)
	raider.hear_noise(shot_from, 25.0)
	scav.hear_noise(scav.global_position + Vector3(0, 0, -35), 25.0)
	_check(raider.state == Scav.State.INVESTIGATE and scav.state == Scav.State.IDLE, "a Raider hears a gunshot 35 m away (a scav doesn't)")
	# Sneaks (quiet, slower) when close to where it's going.
	raider._goal = raider.global_position + Vector3(0, 0, -8)
	_check(raider._sneaking(), "a Raider closing in moves quietly")
	# Weapon drops (owner, 0.11.11): Raiders sometimes leave their AK in the body bag; scavs too, less often (0.15.5).
	# 0.21.18 (owner: "a raider should not be able to kill you instantly without being able to react"): its first
	# burst in a fight is an opening one, which kills only on a roll (20% bare, 0% in the best armor and helmet).
	raider._target = player
	raider._opened_on = null
	raider._start_burst()
	var opening := raider._opening_burst
	raider._start_burst()
	_check(opening > 0 and raider._opening_burst == 0, "a Raider's first burst at you is an opening one, the next isn't")
	var keep_hp := player.health.current
	player.health.current = 10
	var spared := player.spares_hit(18, false, opening, 0.99)
	var may_kill := not player.spares_hit(18, false, opening + 100000, 0.0)
	var lands := not player.spares_hit(5, false, opening)
	var later_kills := not player.spares_hit(18, false, 0)
	player.health.current = keep_hp
	var bare := player.opening_kill_chance()
	var keep_armor := player.inventory.unequip("armor") if player.inventory.equipped("armor") != null else null
	var keep_helmet := player.inventory.unequip("helmet") if player.inventory.equipped("helmet") != null else null
	player.inventory.equip("armor", ItemStack.new("armor_light"))
	var light := player.opening_kill_chance()
	player.inventory.unequip("armor")
	player.inventory.equip("armor", ItemStack.new("armor_heavy"))
	player.inventory.equip("helmet", ItemStack.new("helmet_good"))
	var full := player.opening_kill_chance()
	player.inventory.unequip("armor")
	player.inventory.unequip("helmet")
	if keep_armor != null:
		player.inventory.equip("armor", keep_armor)
	if keep_helmet != null:
		player.inventory.equip("helmet", keep_helmet)
	_check(spared and may_kill and lands and later_kills, "an opening burst's killing shot misses unless its roll allows it; other hits land")
	_check(is_equal_approx(bare, 0.2) and light < bare and light > 0.0 and is_zero_approx(full),
		"opening-burst kill chance: %.0f%% bare, %.0f%% light armor, %.0f%% heavy armor + combat helmet" % [bare * 100, light * 100, full * 100])
	_check(raider.weapon_drop == "ak" and raider.weapon_drop_chance > 0.0 and raider.weapon_drop_chance < 1.0, "Raiders have a chance to drop an AK")
	_check(is_equal_approx(scav.weapon_drop_chance, 0.15), "scavs drop their gun 15% of the time (owner, 0.15.5)")
	raider.weapon_drop_chance = 1.0
	raider.max_drops = 3
	raider.min_drops = 3
	var bags_before := get_nodes_in_group("loot_containers")
	raider.health.take_damage(9999)
	await _frames(3)
	var body: LootContainer = null
	for bag in get_nodes_in_group("loot_containers"):
		if not bag in bags_before:
			body = bag
	_check(body != null and not body.gear.is_empty() and body.gear["primary"].count_of("ak") == 1, "a Raider's AK is in its body's Primary slot")
	if body != null:
		body.queue_free()
	# The bag grows so an AK and a big backpack both fit.
	var packed := LootContainer.spawn_bag(main, Vector3(50, 0, 50), "Test Body", [["ak", 1], ["backpack_medium", 1], ["medkit", 1], ["armor_light", 1]])
	_check(packed.grid.stacks.size() == 4, "a body bag fits an AK, a backpack, a medkit and armor (%d of 4)" % packed.grid.stacks.size())
	packed.queue_free()
	scav.queue_free()
	# Flanking: in a lull, a Raider may circle around instead of trading shots, to a spot you can't see (0.12.28).
	player.teleport_to(Vector3(0, 0.1, -10))
	var flanker := _spawn(RAIDER_SCENE, Vector3(0, 0.1, 5)) as Scav
	_face_player(flanker)
	flanker.shot_damage = 0
	await physics_frame
	flanker._alert(player.global_position)
	flanker._set_state(Scav.State.ENGAGE)
	flanker._target = player
	flanker._try_flank(player.global_position - flanker.global_position, 15.0)
	_check(flanker._cover_phase != Scav.Cover.FLANKING, "with nowhere hidden to flank to, it doesn't run across in the open")
	var side_wall := _block(Vector3(6, 1.5, -7), Vector3(2, 3, 2))
	await physics_frame
	# 0.21.18 (playtesters: shot through walls online): an AI's hit that reaches you behind a wall (the server saw you a
	# moment late) misses.
	_check(player.hidden_from(Vector3(12, 0.1, -4)) and not player.hidden_from(Vector3(-12, 0.1, -4)),
		"online, an AI's hit from behind a wall misses; one with a clear line lands")
	flanker._cover_phase = Scav.Cover.NONE
	flanker._try_flank(player.global_position - flanker.global_position, 15.0)
	var start := flanker.global_position
	var to_player := (player.global_position - start).normalized()
	var faced_ahead := 0
	for i in 120:
		await physics_frame
		if flanker._cover_phase == Scav.Cover.FLANKING and flanker.velocity.length() > 1.0:
			faced_ahead += 1 if (-flanker.global_basis.z).dot(flanker.velocity.normalized()) > 0.5 else 0
	var moved := flanker.global_position - start
	var sideways := absf(moved.dot(to_player.cross(Vector3.UP)))
	var hidden := flanker.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(flanker._cover_point + Vector3.UP * 1.5, player.eye_position(), 1))
	_check(sideways > 2.0 and not hidden.is_empty(), "a flanking Raider circles around to your side, somewhere you can't see (%.1f m sideways)" % sideways)
	_check(faced_ahead > 30, "it runs there facing where it's going, not sideways (%d frames)" % faced_ahead)
	flanker.queue_free()
	side_wall.queue_free()
	# Out in the open it fights with short side-steps, not long sideways runs (0.12.28, owner: "just moving sideways").
	var weaver := _spawn(SCAV_SCENE, Vector3(0, 0.1, 8)) as Scav
	_face_player(weaver)
	weaver.shot_damage = 0
	weaver.flank_chance = 0.0
	await physics_frame
	weaver._target = player
	weaver._alert(player.global_position)
	var run := 0
	var longest := 0
	var plan_changes := 0
	var last_plan := weaver.tactic
	for i in 60 * 8:
		await physics_frame
		if weaver.tactic != last_plan:
			plan_changes += 1
			last_plan = weaver.tactic
		var v := Vector3(weaver.velocity.x, 0, weaver.velocity.z)
		var to := Vector3(player.global_position.x - weaver.global_position.x, 0, player.global_position.z - weaver.global_position.z)
		if weaver._cover_phase == Scav.Cover.NONE and v.length() > 1.0 and absf(v.normalized().dot(to.normalized())) < 0.45:
			run += 1
			longest = maxi(longest, run)
		else:
			run = 0
	_check(longest < 50, "in the open it side-steps briefly, it doesn't keep running sideways (longest %.1f s)" % (longest / 60.0))
	# 0.12.29 fight brain (owner: AI felt "cluttered and messy"): one plan at a time, kept until something changes.
	_check(plan_changes <= 6, "it sticks to a plan instead of flip-flopping (%d plan changes in 8 s)" % plan_changes)
	weaver.queue_free()
	# Duos: a Raider can arrive with a partner that follows it.
	var spawner := EnemySpawner.new()
	spawner.enemy_scene = load(SCAV_SCENE)
	spawner.raider_scene = load(RAIDER_SCENE)
	spawner.set_physics_process(false)
	spawner.initial_count = 0
	spawner.raider_duo_chance = 1.0
	var marker := Marker3D.new()
	marker.position = Vector3(30, 0.1, 30)
	spawner.add_child(marker)
	main.add_child(spawner)
	await physics_frame
	spawner._spawn(spawner.raider_scene)
	var partners := 0
	for e in get_nodes_in_group("enemies"):
		if e is Scav and (e as Scav).leader != null:
			partners += 1
	_check(spawner.raiders_spawned == 2 and partners == 1, "a Raider duo spawns (2 Raiders, one following the other)")
	for e in get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()
	spawner.queue_free()
	await _frames(2)


# --- Helpers -------------------------------------------------------------------

## Points the player's camera at `target` with no recoil.
func _aim(target: Vector3) -> void:
	var dir := (target - player.camera.global_position).normalized()
	player.rotation.y = atan2(-dir.x, -dir.z)
	player.head.rotation.x = asin(dir.y)
	player.recoil.rotation = Vector3.ZERO
	player._recoil_debt = Vector2.ZERO


## First stack of `id` in `stacks` (with exactly `count` items, if given), or null.
func _find_stack(stacks: Array, id: String, count := -1) -> ItemStack:
	for stack: ItemStack in stacks:
		if stack.id == id and (count < 0 or stack.count == count):
			return stack
	return null


## Instances a scene into the level at `pos`.
func _spawn(path: String, pos: Vector3) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	if node is Scav:
		# AI tests are built around the AK's numbers: no random gun (the "ai_loadouts" section checks those).
		(node as Scav).loadout = ""
	main.add_child(node)
	node.global_position = pos
	return node


## Turns `node` (around Y only) to face the player.
func _face_player(node: Node3D) -> void:
	node.look_at(Vector3(player.global_position.x, node.global_position.y, player.global_position.z))


func _section_sound() -> void:
	# Less war (0.38.13, owner): far shots past 150 m are silent, at most 4 far ones at once; ones at you always play.
	var ear_cam := Hearing.listener(main)
	if ear_cam != null:
		var ear := ear_cam.global_position
		Hearing._far_ends.clear()
		var away := Vector3(1, 0, 0)
		_check(not Hearing.shot_heard(main, ear + away * 200.0, ear + away * 260.0, 1.0), "a shot 200 m off, away from you, isn't heard")
		_check(Hearing.shot_heard(main, ear + away * 200.0, ear, 1.0), "a shot 200 m off that comes at you is heard")
		_check(Hearing.shot_heard(main, ear + away * 20.0, ear + away * 60.0, 1.0), "a shot 20 m off is heard")
		var played := 0
		for k in 6:
			if Hearing.shot_heard(main, ear + away * 100.0, ear + away * 140.0, 1.0):
				played += 1
		_check(played == Hearing.FAR_AT_ONCE, "only %d far shots sound at once (%d)" % [Hearing.FAR_AT_ONCE, played])
		Hearing._far_ends.clear()
	# The Sound update (0.20, owner: only ADD sounds, today's stay). 0.20.0: footsteps by surface. A box's colour
	# says what it sounds like; plain floors and the ground inside a building sound like the building's floor.
	var map := BoxMap.new()
	map.colors = PackedColorArray([Color.GRAY, Color.BROWN, Color.DIM_GRAY, Color.WHITE])
	map.colour_names = PackedStringArray(["grass", "wood", "metal", "slab"])
	var spot := Vector3(-40, 0, 40)
	map.boxes = PackedFloat32Array([spot.x, 0.1, spot.z, 2, 0.2, 2, 0, 0, 1, 1,
		spot.x + 4, 0.1, spot.z, 2, 0.2, 2, 0, 0, 2, 1,
		spot.x + 8, 0.1, spot.z, 2, 0.2, 2, 0, 0, 3, 1,
		spot.x + 12, 0.1, spot.z, 2, 0.2, 2, 30, 0, 1, 1])
	map.floor_rects = PackedFloat32Array([spot.x + 6, spot.z - 3, spot.x + 10, spot.z + 3, Surfaces.CONCRETE])
	main.add_child(map)
	var at := func(dx: float, y := 0.2) -> int: return map.surface_at(spot + Vector3(dx, y, 0.3))
	_check(at.call(0.0) == Surfaces.WOOD and at.call(4.0) == Surfaces.METAL and at.call(12.0) == Surfaces.WOOD,
		"footsteps by surface: wood and metal boxes (a turned one too)")
	_check(at.call(8.0) == Surfaces.CONCRETE and at.call(6.5, 0.0) == Surfaces.CONCRETE and at.call(2.0, 0.0) == Surfaces.GROUND
		and at.call(0.0, 1.5) == Surfaces.GROUND,
		"a plain floor and the ground in a building sound like its floor; outdoors and in mid-air, the ground")
	var back := player.global_position
	player.teleport_to(spot + Vector3(0, 0.3, 0))
	await create_timer(0.3).timeout
	_check(Surfaces.under(player) == Surfaces.WOOD, "the player standing on the wood box hears wood")
	player.set_meta(BoxMap.WADE_META, 1)
	_check(Surfaces.under(player) == Surfaces.WATER, "...and water while wading")
	player.remove_meta(BoxMap.WADE_META)
	var steps := main.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer).size()
	Surfaces.step(player, -9.0)
	_check(main.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer).size() == steps + 1,
		"a footstep plays")
	# Sound 2.0 (0.30.0): the same shot at distance and indoors, made from the gun's own file; up close it is still
	# today's sound, and the pistol is no longer the Hound's shot.
	# (0.40.42: the remade shots ring longer up close, but a far one holds its FAR_AT_ONCE place no longer than before.)
	var far_lens := {"default": 0.86, "pistol": 0.72, "wasp": 0.78, "mauler": 0.96, "lancer": 1.08}
	_check(far_lens.keys().all(func(k: String) -> bool: return ["mid", "far", "room_far", "floor"].all(func(v: String) -> bool:
		return (GunSounds.VARIANTS[k][v] as AudioStream).get_length() <= far_lens[k])), "far shots are no longer than before the remake")
	_check(GunSounds.shot_for("ak", 5.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, false) == GunSounds.DEFAULT_SHOT
		and GunSounds.shot_for("ak", 30.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, false) == GunSounds.VARIANTS["default"]["mid"]
		and GunSounds.shot_for("ak", 80.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, false) == GunSounds.VARIANTS["default"]["far"]
		and GunSounds.shot_for("ak", 5.0, GunSounds.Place.ROOM, Hearing.Block.NONE, false) == GunSounds.VARIANTS["default"]["room"]
		and GunSounds.shot_for("ak", 30.0, GunSounds.Place.ROOM, Hearing.Block.NONE, false) == GunSounds.VARIANTS["default"]["room_far"],
		"a shot changes with distance and indoors, and up close it is today's sound (0.30.0)")
	_check(GunSounds.shot("pistol") == GunSounds.PISTOL_SHOT and GunSounds.PISTOL_SHOT != GunSounds.DEFAULT_SHOT
		and GunSounds.shot_for("pistol", 30.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, false) == GunSounds.VARIANTS["pistol"]["mid"],
		"the Stinger has its own shot now (0.30.0)")
	# Sound 2.0 step 2 (0.30.1): through a floor, a wall, an opening, from behind, and the room precedence.
	_check(GunSounds.shot_for("ak", 5.0, GunSounds.Place.OUTDOOR, Hearing.Block.FLOOR, false)
			== GunSounds.VARIANTS["default"]["floor"]
		and GunSounds.shot_for("ak", 5.0, GunSounds.Place.OUTDOOR, Hearing.Block.WALL, false)
			== GunSounds.VARIANTS["default"]["far"]
		and GunSounds.shot_for("ak", 5.0, GunSounds.Place.OUTDOOR, Hearing.Block.OPENING, false)
			== GunSounds.DEFAULT_SHOT
		and GunSounds.shot_for("ak", 5.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, true)
			== GunSounds.VARIANTS["default"]["behind"]
		and GunSounds.shot_for("ak", 80.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, true)
			== GunSounds.VARIANTS["default"]["far"]
		and GunSounds.shot_for("ak", 5.0, GunSounds.Place.ROOM, Hearing.Block.NONE, true)
			== GunSounds.VARIANTS["default"]["room"]
		and GunSounds.shot_for("ak", 5.0, GunSounds.Place.ROOM, Hearing.Block.WALL, false)
			== GunSounds.VARIANTS["default"]["room_far"],
		"floor, wall, opening, behind and the room precedence pick the right shot (0.30.1)")
	_check(GunSounds.block_db(Hearing.Block.OPENING) == GunSounds.OPENING_DB
		and GunSounds.block_db(Hearing.Block.WALL) == GunSounds.BLOCKED_DB
		and GunSounds.block_db(Hearing.Block.FLOOR) == 0.0
		and GunSounds.block_delay(Hearing.Block.OPENING) == GunSounds.OPENING_DELAY
		and GunSounds.block_delay(Hearing.Block.WALL) == 0.0,
		"a shot through an opening is 3 dB down and a frame late; a wall keeps today's -5 dB (0.30.1)")
	var all_guns := ["ak", "pistol", "smg", "shotgun", "sniper", "reaper"]
	var complete := GunSounds.VARIANTS.size() == 6   # (sound polish: the Reaper's own)
	for id in all_guns:
		for place in [GunSounds.Place.OUTDOOR, GunSounds.Place.ROOM]:
			for d in [5.0, 30.0, 80.0]:
				for block in [Hearing.Block.NONE, Hearing.Block.OPENING, Hearing.Block.WALL,
						Hearing.Block.FLOOR, Hearing.Block.DOOR, Hearing.Block.GLASS]:
					for behind in [false, true]:
						var variant := GunSounds.shot_for(id, d, place, block, behind) as AudioStreamWAV
						complete = complete and variant != null and variant.data.size() > 0
	_check(complete, "every gun has a shot at every distance, indoors and out, through every blocker, with no missing files")
	# 0.20.1, hearing where things are: a far shot rolls in as a boom too, a sound behind a wall is muffled, a bullet
	# passing close snaps past, and there's an echo under a roof.
	var sounds := func() -> Array: return main.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D)
	var ear := player.camera.global_position
	var before: int = sounds.call().size()
	var crowd := Effects._playing   # (said if it fails: past MAX_SOUNDS playing, the far boom is skipped)
	# (0.39.24) sounds left over from earlier sections can still be playing on a slow runner (46 on Windows CI): this
	# checks the boom and the snap, not the crowd limit (that has its own check above), so count from an empty mix.
	Effects._playing = 0
	Hearing.gunshot(main, ear + Vector3(0, 0, 120), ear + Vector3(1, 0, -50), -4.0)
	Effects._playing += crowd
	var added: Array = sounds.call().slice(before)
	_check(added.size() == 2 and added.any(func(a: AudioStreamPlayer3D) -> bool: return a.stream == Hearing.DISTANT_SHOT)
		and added.any(func(a: AudioStreamPlayer3D) -> bool: return a.stream in Hearing.SNAPS),
		"a far shot rolls in as a boom, and it snaps past when it flies by your head (0.20.1)%s" % (""
		if added.size() == 2 else " [%d added, %d playing before, listener %s]" % [added.size(), crowd,
		Hearing.listener(main) == player.camera]))
	before = sounds.call().size()
	Hearing.gunshot(main, ear + Vector3(0, 0, 20), ear + Vector3(30, 0, 20), -4.0)
	_check(sounds.call().size() == before, "...a near shot that goes elsewhere adds nothing (today's shot only)")
	var snap: AudioStreamPlayer3D = added.filter(func(a: AudioStreamPlayer3D) -> bool: return a.stream in Hearing.SNAPS)[0]
	_check(snap.global_position.z > ear.z and snap.global_position.distance_to(ear) < Hearing.SNAP_SIDE + 0.1,
		"...the snap comes from the shooter's side of your head (0.22.8)")
	_check(Hearing.at_you_db(main, ear + Vector3(0, 0, 60), ear + Vector3(0.5, 0, -10), 6.0) > 3.0
		and Hearing.at_you_db(main, ear + Vector3(0, 0, 60), ear + Vector3(30, 0, 60), 6.0) == 0.0,
		"a gun shooting at you sounds louder than one shooting elsewhere at that range (0.22.8)")
	Effects.sound_at(main, Surfaces.RUSTLES[0], ear + Vector3(5, 0, 0), 0.0)
	_check((sounds.call().back() as AudioStreamPlayer3D).panning_strength == Effects.PANNING,
		"sounds in the world pan fully left/right, so you hear which side they're on (0.20.19)")
	var wall := BoxMap.new()
	wall.boxes = PackedFloat32Array([ear.x, 2.0, ear.z + 3.0, 6, 4, 0.3, 0, 0, 0, 1,
		ear.x, ear.y + 3.0, ear.z, 4, 0.2, 4, 0, 0, 0, 1])
	wall.colors = PackedColorArray([Color.GRAY])
	main.add_child(wall)
	await physics_frame
	await physics_frame
	Effects.sound_at(main, Surfaces.RUSTLES[0], ear + Vector3(0, 0, 8), 0.0)
	Effects.sound_at(main, Surfaces.RUSTLES[0], ear + Vector3(8, 0, 0), 0.0)
	var two: Array = sounds.call().slice(-2)
	_check(two[0].attenuation_filter_cutoff_hz == Hearing.MUFFLED_CUTOFF and two[1].attenuation_filter_cutoff_hz > 4000.0,
		"a sound behind a wall comes through muffled, one in plain sight doesn't")
	# 0.36.24: someone's footsteps behind a wall play the muffled file (baked: the web skips the runtime low-pass),
	# quieter by Hearing.MUFFLED_DB; in plain sight they play today's step.
	var walker_behind := Node3D.new()
	var walker_clear := Node3D.new()
	main.add_child(walker_behind)
	main.add_child(walker_clear)
	walker_behind.global_position = ear + Vector3(0, 0, 8)
	walker_clear.global_position = ear + Vector3(8, 0, 0)
	Surfaces.step(walker_behind, -2.0, true, 1.0, 3.0, 30.0)
	var step_behind := sounds.call().back() as AudioStreamPlayer3D
	Surfaces.step(walker_clear, -2.0, true, 1.0, 3.0, 30.0)
	var step_clear := sounds.call().back() as AudioStreamPlayer3D
	var floor_behind := Surfaces.under(walker_behind)
	var floor_clear := Surfaces.under(walker_clear)
	_check(step_behind.stream in (Surfaces.STEPS_WALL[floor_behind] as Array)
		and is_equal_approx(step_behind.volume_db, -2.0 + float(Surfaces.STEP_DB[floor_behind]) + Hearing.MUFFLED_DB)
		and step_behind.attenuation_filter_cutoff_hz > 4000.0
		and step_clear.stream in (Surfaces.STEPS[floor_clear] as Array)
		and is_equal_approx(step_clear.volume_db, -2.0 + float(Surfaces.STEP_DB[floor_clear])),
		"footsteps behind a wall play the muffled step, a bit quieter; in plain sight today's step (0.36.24)")
	var shapes_match := Surfaces.STEPS_WALL.size() == Surfaces.STEPS.size() and Surfaces.STEPS_FLOOR.size() == Surfaces.STEPS.size()
	for k in Surfaces.STEPS.size():
		shapes_match = shapes_match and (Surfaces.STEPS_WALL[k] as Array).size() == (Surfaces.STEPS[k] as Array).size() \
			and (Surfaces.STEPS_FLOOR[k] as Array).size() == (Surfaces.STEPS[k] as Array).size()
	_check(shapes_match and Surfaces.RUSTLES_WALL.size() == Surfaces.RUSTLES.size(),
		"every surface's step has a wall and a floor version (0.36.24)")
	walker_behind.free()
	walker_clear.free()
	# 0.30.1: what is in the way, and whether the shooter is behind your ear. The box tests use a fixed probe camera
	# high above the map, so the player drifting (or map geometry beyond the test boxes) cannot make the fan flaky.
	var probe := Vector3(0, 300, 0)
	var probe_cam := Camera3D.new()
	main.add_child(probe_cam)
	probe_cam.global_position = probe
	var probe_wall := BoxMap.new()
	probe_wall.boxes = PackedFloat32Array([probe.x, probe.y + 0.4, probe.z + 3.0, 6, 4, 0.3, 0, 0, 0, 1,
		probe.x, probe.y + 3.0, probe.z, 4, 0.2, 4, 0, 0, 0, 1])
	probe_wall.colors = PackedColorArray([Color.GRAY])
	main.add_child(probe_wall)
	await physics_frame
	await physics_frame
	var wall_block := Hearing.block_of(probe_cam, probe + Vector3(0, 0, 8))
	var floor_block := Hearing.block_of(probe_cam, probe + Vector3(0, 5.0, 0))
	var clear_block := Hearing.block_of(probe_cam, probe + Vector3(8, 0, 0))
	_check(wall_block == Hearing.Block.WALL and floor_block == Hearing.Block.FLOOR and clear_block == Hearing.Block.NONE,
		"a wall, a floor above and a clear line are told apart (wall %d, floor %d, clear %d; 0.30.1)"
			% [wall_block, floor_block, clear_block])
	Effects.sound_at(main, Surfaces.RUSTLES[0], ear + Vector3(0, 0, 8), 0.0, 0.08, 1.0, 6.0, 0.0, &"", false)
	_check((sounds.call().back() as AudioStreamPlayer3D).attenuation_filter_cutoff_hz > 4000.0,
		"a gunshot is not muffled twice: its wall colour is baked into the file (0.30.1)")
	Hearing.listen(player, 1.0)
	var indoor := Hearing.indoors and AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(Hearing.WORLD_BUS), 0)
	wall.free()
	await physics_frame
	Hearing.listen(player, 1.0)
	_check(indoor and not Hearing.indoors, "an echo under a roof, none outdoors")
	probe_wall.free()
	await physics_frame
	var gap := BoxMap.new()
	gap.boxes = PackedFloat32Array([
		probe.x - 2.5, probe.y + 0.4, probe.z + 3.0, 3, 4, 0.3, 0, 0, 0, 1,
		probe.x + 2.5, probe.y + 0.4, probe.z + 3.0, 3, 4, 0.3, 0, 0, 0, 1])
	gap.colors = PackedColorArray([Color.GRAY])
	main.add_child(gap)
	await physics_frame
	await physics_frame
	var gap_block := Hearing.block_of(probe_cam, probe + Vector3(2, 0, 4))
	_check(gap_block == Hearing.Block.OPENING,
		"a shot through a 2 m gap in a wall comes round the opening, not through the wall (%d, 0.30.1)" % gap_block)
	gap.free()
	await physics_frame
	var test_door: Door = (load("res://scenes/door.tscn") as PackedScene).instantiate()
	main.add_child(test_door)
	test_door.global_position = Vector3(probe.x, probe.y - 1.6, probe.z - 4.0)
	await physics_frame
	await physics_frame
	var door_block := Hearing.block_of(probe_cam, probe + Vector3(0.3, 0, -8))
	_check(door_block == Hearing.Block.DOOR,
		"a shut door is a wall to sound, and it is told apart from one (%d, 0.30.1)" % door_block)
	test_door.free()
	await physics_frame
	var glass := BoxMap.new()
	glass.window_panes = PackedFloat32Array([probe.x, probe.y, probe.z - 4.0, 3, 2, 0])
	main.add_child(glass)
	await physics_frame
	await physics_frame
	var pane_block := Hearing.block_of(probe_cam, probe + Vector3(0, 0, -8))
	_check(pane_block == Hearing.Block.GLASS,
		"a whole window pane is not acoustically invisible (%d, 0.30.1)" % pane_block)
	glass.break_pane(0, true)
	await physics_frame
	var broken_block := Hearing.block_of(probe_cam, probe + Vector3(0, 0, -8))
	_check(broken_block == Hearing.Block.NONE,
		"...and a broken one lets the sound straight through (%d, 0.30.1)" % broken_block)
	glass.free()
	probe_cam.free()
	await physics_frame
	var ear_now := player.camera.global_position
	var forward := -player.camera.global_transform.basis.z
	_check(not Hearing.behind(player.camera, ear_now + forward * 5.0)
		and Hearing.behind(player.camera, ear_now - forward * 5.0),
		"a shot from behind the ear is told apart from one in front (0.30.1)")
	# 0.20.2, movement and the world: bullet impacts by surface, going prone, doors, searching.
	_check(map.surface_hit(spot + Vector3(4.95, 0.1, 0.3)) == Surfaces.METAL and map.surface_hit(spot + Vector3(0.5, 0.15, 0.95)) == Surfaces.WOOD
		and map.surface_hit(spot + Vector3(2, -0.5, 0)) == Surfaces.GROUND, "a bullet hitting a box: metal, wood; the ground")
	var newest := func() -> AudioStream:
		var all := main.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer or n is AudioStreamPlayer3D)
		return all.back().stream if not all.is_empty() else null
	WorldSounds.impact(main, spot + Vector3(4.95, 0.1, 0.3), Vector3.RIGHT)
	_check(newest.call() == WorldSounds.IMPACTS[Surfaces.METAL], "...and it pings off the metal one")
	# (0.38.5: on open ground away from the test boxes, still and standing, so there's always room to lie down; it used
	# to lie down wherever the player had drifted to and failed about every other run.)
	var stood_at := player.global_position
	player.set_prone(false)
	player.teleport_to(spot + Vector3(-12, 0.3, -12))
	for i in 3:
		await physics_frame
	for turn in 4:   # (face where there's room to lie down: 0.25.26)
		if player.lying_room():
			break
		player.rotation.y += PI * 0.5
	var room: bool = player.lying_room()
	player.set_prone(true)
	var prone_sound: AudioStream = newest.call()
	player.set_prone(false)
	player.teleport_to(stood_at)
	var door: Door = (load("res://scenes/door.tscn") as PackedScene).instantiate()
	main.add_child(door)
	door.global_position = spot + Vector3(0, 0, 6)
	door._born_msec -= 2000
	door.use(spot)
	var opened: AudioStream = newest.call()
	door.set_state(0)
	_check(prone_sound == WorldSounds.PRONE and opened == WorldSounds.DOOR_OPEN and newest.call() == WorldSounds.DOOR_CLOSE,
		"going prone rustles; a door creaks open and thuds shut (room %s: %s, %s, %s)" % [room, prone_sound == WorldSounds.PRONE, opened == WorldSounds.DOOR_OPEN, newest.call() == WorldSounds.DOOR_CLOSE])
	door.queue_free()
	# 0.20.3, items and guns: each gun's reload pitched its own way (today's sounds), sounds for each med and drink.
	_check(GunSounds.reload_pitch("pistol") > GunSounds.reload_pitch("ak") and GunSounds.reload_pitch("sniper") < 1.0
		and GunSounds.RELOAD_PITCH.keys().all(func(id: String) -> bool: return ItemDB.kind(id) == "weapon")
		and WorldSounds.ITEMS.keys().all(func(id: String) -> bool: return ItemDB.ITEMS.has(id)),
		"lighter guns reload higher, the Lancer lower; every med and the drink have a sound")
	# 0.20.4, voices (cartoony gibberish): muttering on patrol, a chuckle after a kill, a grenade warning; Bon's own set.
	var scav := _spawn(SCAV_SCENE, spot + Vector3(-6, 0.1, 0)) as Scav
	scav.set_physics_process(false)
	var said: Array[String] = []
	scav.barked.connect(func(kind: String) -> void: said.append(kind))
	scav._bark_left = 0.0
	scav._chatter("idle")
	var line: AudioStream = newest.call()
	var grenade := Grenade.spawn(main, scav.global_position + Vector3(2, 0.3, 0), Vector3.ZERO, true)
	grenade.fuse = Grenade.WARN_AT + 0.05
	grenade.damage = 0
	await create_timer(0.2).timeout
	grenade.queue_free()
	_check(said == ["idle", "grenade"] and line != null and line.resource_path.contains("/voice/idle")
		and scav._bark_left <= 0.0, "the AI mutters and warns of a grenade, without using up its callout cooldown %s" % [said])
	scav.queue_free()
	var bon := (load(BOSS_SCENE) as PackedScene).instantiate()
	_check(Scav._voice_line("spotted", "bon").resource_path.contains("/voice/bon/spotted") and bon.get("voice_set") == "bon",
		"Bon has a voice of his own")
	bon.free()
	# 0.20.5, ambience: wind, woods by the trees about, the creek where it's nearest, rumbles, room tone indoors.
	var ambience := player.get_node_or_null("Ambience") as Ambience
	_check(ambience != null and ambience._wind.playing and ambience._wind.bus == Ambience.BUS
		and (ambience._wind.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "the raid has ambience: wind, looping")
	_check(ambience != null and ambience._air != null and ambience._air.playing and ambience._air.bus == Ambience.BUS
		and (ambience._air.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"...and the steady background noise, on the Ambience bus (its slider mutes it)")
	_check(not ambience._creek.playing, "a map with no creek has no creek sound")
	# 0.30.3: a fight you can hear ducks the ambience for a few seconds; a far shot or step does not.
	var ear_duck := Hearing.listener(main).global_position
	Hearing.reset_duck()
	Hearing.heard_shot(main, ear_duck + Vector3(0, 0, 20))
	_check(Hearing.fight_left == Hearing.FIGHT_TIME, "a shot within 50 m starts a fight (the ambience ducks; 0.30.3)")
	Hearing.reset_duck()
	Hearing.heard_shot(main, ear_duck + Vector3(0, 0, 60))
	_check(Hearing.fight_left == 0.0, "...a shot beyond 50 m does not")
	Hearing.reset_duck()
	Hearing.heard_shot(main, ear_duck + Vector3(0, 0, 20))
	for i in 6:
		Hearing.tick(0.05)
		ambience._process(0.05)
	_check(ambience._duck_db <= Ambience.DUCK_DB + 0.01, "...the ambience is 5 dB down a quarter second later")
	for i in 100:
		Hearing.tick(0.05)
		ambience._process(0.05)
	_check(Hearing.fight_left == 0.0 and absf(ambience._duck_db) < 0.01, "...and back to normal after ~4 s")
	Hearing.reset_duck()
	Hearing.heard_step(main, ear_duck + Vector3(1, 0, 0))
	_check(Hearing.step_left == Hearing.STEP_TIME, "someone walking within 8 m dips it for a moment (0.30.3)")
	Hearing.reset_duck()
	Hearing.heard_step(main, ear_duck + Vector3(9, 0, 0))
	_check(Hearing.step_left == 0.0, "...someone beyond 8 m does not")
	var woods := BoxMap.new()
	woods.colors = PackedColorArray([Color.BROWN])
	woods.colour_names = PackedStringArray(["trunk"])
	woods.water_points = PackedVector3Array([spot + Vector3(-20, 0, 30), spot + Vector3(20, 0, 30)])
	var trunks := PackedFloat32Array()
	for i in 8:
		trunks.append_array([spot.x + i * 2.0, 2.0, spot.z + 5.0, 0.4, 4, 0.4, 0, 0, 0, 1])
	woods.boxes = trunks
	main.add_child(woods)
	_check(woods.trees_near(spot, 25.0) == 8 and woods.trees_near(spot + Vector3(100, 0, 0), 25.0) == 0
		and woods.nearest_water(spot + Vector3(3, 0, 0)).is_equal_approx(spot + Vector3(3, 0, 30)),
		"the map tells the ambience how wooded it is round you and where the nearest water is")
	woods.free()
	# 0.20.8: the buses come from default_bus_layout.tres at start-up (none added while running: that silenced the
	# web build), Master first.
	_check(AudioServer.get_bus_name(0) == "Master" and AudioServer.bus_count == 6
		and [Hearing.WORLD_BUS, &"Voices", Ambience.BUS, UISounds.BUS, Music.BUS].all(func(b: StringName) -> bool:
			return AudioServer.get_bus_index(b) > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index(b)) == &"Master"),
		"sound buses World, Voices, Ambience, UI, Music from the bus layout, all into Master")
	_check(AudioServer.get_bus_index(&"SFX") == -1, "there is no SFX bus: the clock and the hideout doors use World (0.30.3)")
	# 0.20.6, UI: every button clicks (on the UI bus), buying, START RAID, the end of the raid have their own.
	var button := Button.new()
	main.add_child(button)
	var on_ui := func() -> Array: return root.get_children().filter(func(n: Node) -> bool:
		return n is AudioStreamPlayer and (n as AudioStreamPlayer).bus == UISounds.BUS)
	var ui_before: int = on_ui.call().size()
	button.pressed.emit()
	_check(UISounds._hooked and on_ui.call().size() == ui_before + 1 and (on_ui.call().back() as AudioStreamPlayer).stream == UISounds.CLICK,
		"buttons click, on the UI bus (0.20.6)")
	button.queue_free()
	# More sounds (0.31.14, owner: new sounds only, all soft): an armor clink and a crack when it gives out, a
	# grenade clunking as it lands, a spent case tinking on the floor, a heartbeat when badly hurt.
	var heard: Array[AudioStream] = []
	var listen := func(n: Node) -> void:
		if n is AudioStreamPlayer:
			heard.append((n as AudioStreamPlayer).stream)
		elif n is AudioStreamPlayer3D:
			heard.append((n as AudioStreamPlayer3D).stream)
	main.child_entered_tree.connect(listen)
	var inv := player.inventory
	var old_armor := inv.unequip("armor") if inv.equipped("armor") != null else null
	var vest := ItemStack.new("armor_light")
	inv.equip("armor", vest)
	player._on_armor_hit(5, false)
	_check(heard.has(WorldSounds.ARMOR_HIT) and not heard.has(WorldSounds.GEAR_BREAK), "a hit on your armor clinks (0.31.14)")
	vest.durability = 1
	player._on_armor_hit(5, false)
	_check(heard.has(WorldSounds.GEAR_BREAK), "...and cracks when that hit wears it out")
	inv.unequip("armor")
	if old_armor != null:
		inv.equip("armor", old_armor)
	heard.clear()
	var nade := Grenade.spawn(main, spot + Vector3(0, 2.5, 0), Vector3(0, -6, 0), false)
	await create_timer(0.5).timeout
	_check(heard.has(WorldSounds.GRENADE_BOUNCE), "a grenade clunks as it lands (0.31.14)")
	nade.queue_free()
	heard.clear()
	Gun._casing_at = -1000.0  # (the 0.12 s gap is wall-clock time: a shot just before could skip this one)
	player.gun._casing()
	await create_timer(Gun.CASING_DELAY + 0.15).timeout
	_check(heard.any(func(s: AudioStream) -> bool: return WorldSounds.CASINGS.has(s)), "your spent case tinks on the wood floor (0.31.14)")
	# (by now this test's player has died and extracted in earlier sections: alive again for a moment)
	var was := [player.health.current, player.health.is_dead, player.extracted]
	player.health.current = 1
	player.health.is_dead = false
	player.extracted = false
	player._heart_wait = 0.0
	player._body_sounds(0.0)
	_check(heard.has(WorldSounds.HEARTBEAT), "a soft heartbeat when badly hurt (0.31.14)")
	player.health.current = was[0]
	player.health.is_dead = was[1]
	player.extracted = was[2]
	main.child_entered_tree.disconnect(listen)
	player.teleport_to(back)
	map.queue_free()
	var real := (load("res://scenes/maps/old_bloxov.tscn") as PackedScene).instantiate()
	var blocks := real.get_node("Level/Blocks") as BoxMap
	_check(blocks.colour_names.size() == blocks.colors.size() and blocks.floor_rects.size() >= 5 * 30,
		"Bloxov Frontlines names its colours and %d buildings' floors" % (blocks.floor_rects.size() / 5))
	real.free()
	await create_timer(0.1).timeout


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_failures += 1
		print("  FAIL ", what)


## Sends a key action through the real input path (as if the key was pressed).
func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _backup_profile() -> void:
	if FileAccess.file_exists(PROFILE_PATH):
		_profile_backup = FileAccess.get_file_as_bytes(PROFILE_PATH)


## Puts the player's own save back (or removes the test's save if there wasn't one).
func _restore_profile() -> void:
	if _profile_backup == null:
		if FileAccess.file_exists(PROFILE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE_PATH))
		return
	var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_buffer(_profile_backup)
		file.close()


func _quit(code: int) -> void:
	_restore_profile()
	quit(code)


## A solid world-layer box (cover for the AI checks).
func _block(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	main.add_child(body)
	body.global_position = pos
	return body



## (0.15.28, owner: hide for 5 s up close and AI went back to patrolling) An AI that loses you up close mid-fight
## and can't get to where you were hunts for you (30 s), not a 5 s look round.
func _section_lost_close() -> void:
	var p := player.global_position
	var scav := _spawn(SCAV_SCENE, p + Vector3(0, 0, 10)) as Scav
	_face_player(scav)
	scav.shot_damage = 0
	scav._alert(p)
	await _frames(60)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	# (0.40.80: 200 m wide: a hunter could walk round the end of a 30 m one in the 12 s, rightly see you and engage)
	(shape.shape as BoxShape3D).size = Vector3(200, 4, 0.5)
	wall.add_child(shape)
	main.add_child(wall)
	# Put it between where the player and the scav are NOW: the scav closes in during the 1 s above, and a wall
	# placed at the player's starting spot could end up behind it (a rare flake).
	var between := (player.global_position + scav.global_position) * 0.5
	wall.global_position = Vector3(between.x, p.y + 2, between.z)
	for i in 600:
		if scav.state != Scav.State.ENGAGE:
			break
		await physics_frame
	var hunting := scav.state == Scav.State.SEARCH and scav._hunting
	await create_timer(12.0).timeout
	_check(hunting and scav.state == Scav.State.SEARCH, "lost you up close behind a wall: still hunting for you 12 s later (%s)" % Scav.State.keys()[scav.state])
	scav.queue_free()
	wall.queue_free()
	await physics_frame


## Nothing out past the fog shows up against the sky: the fog covers the sky too, or the sky is painted the fog's colour up
## past the rooftops (haze_sky.gdshader, 0.41.22).
func _sky_hides_fog_edge(env: Environment) -> bool:
	var painted := env.sky.sky_material as ShaderMaterial
	if painted == null:
		return env.fog_sky_affect == 1.0
	return env.fog_sky_affect == 0.0 and env.fog_light_color.is_equal_approx(painted.get_shader_parameter("haze"))


## Look update (0.19): the raid wears the current look, and every saved look (the classic one included, the owner
## asked to keep it) loads with what a raid needs.
func _section_look() -> void:
	var current := load(Look.current) as Look
	var world := main.get_node("WorldEnvironment") as WorldEnvironment
	var sun := main.get_node("Sun") as DirectionalLight3D
	_check(current != null and world.environment == current.environment and is_equal_approx(sun.light_energy,
		current.sun_energy), "the raid uses the current look (%s)" % Look.current)
	var classic := load(Look.CLASSIC) as Look
	_check(classic != null and is_equal_approx(classic.sun_energy, 1.4) and classic.environment.sky != null,
		"the classic look is still there to put back")
	var bad := []
	for dir in ["res://assets/looks/", "res://assets/looks/options/"]:
		for file in DirAccess.get_files_at(dir):
			var path: String = dir + file.trim_suffix(".remap")
			if path.ends_with(".tres") and not (load(path) is Look and (load(path) as Look).environment != null):
				bad.append(path)
	_check(bad.is_empty(), "every saved look loads %s" % str(bad))
	# The loading screen (0.19.3): the map's picture, its name and a tip.
	var screen := LoadingScreen.make()
	root.add_child(screen)
	await _frames(1)
	var words := screen.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check(load(LoadingScreen.PICTURE) is Texture2D and LoadingScreen.tip in LoadingScreen.TIPS and
		("TIP: " + LoadingScreen.tip) in words and LoadingScreen.MAP_NAME.to_upper() in words,
		"the loading screen shows the map, its name and a tip")
	screen.queue_free()


## A touch at `pos` on the HUD (events arrive in window pixels, which the window's stretch scales).
func _touch_event(index: int, pos: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * pos
	event.pressed = pressed
	Input.parse_input_event(event)


func _drag_event(index: int, pos: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * pos
	event.relative = root.get_final_transform().basis_xform(relative)
	Input.parse_input_event(event)


func _section_free_cam() -> void:
	# Recording tools (0.31.12): a free camera in solo raids; your character stays put (shown by a stand-in body),
	# takes no input and can't shoot. Slow motion and stopped time, and everything put back after.
	var hud := main.get_node("HUD")
	var cam: FreeCam = hud.free_cam
	var touch: TouchControls = hud.touch
	touch.process_mode = Node.PROCESS_MODE_ALWAYS   # (the test turns the HUD off)
	_check(Keybinds.key_of("hide_hud") == "F1" and Keybinds.key_of("free_cam") == "F2" and Keybinds.key_of("cam_time") == "T",
		"recording keys: F1 hide HUD, F2 free camera, T slow-mo (%s %s %s)" % [Keybinds.key_of("hide_hud"), Keybinds.key_of("free_cam"), Keybinds.key_of("cam_time")])
	_check(FreeCam.allowed(), "the free camera is allowed offline")
	# Playing, as far as input goes (touch on, not paused: there's no captured mouse headless).
	TouchInput.set_active(true)
	TouchInput.paused = false
	TouchInput.screen_free = true
	gun.in_mag = gun.mag_size
	var start_spot := player.global_position
	_check(cam.start() and cam.active and player.camera_away, "the free camera starts")
	await _frames(2)
	_check(player.get_viewport().get_camera_3d() == cam.camera, "the free camera has the view")
	_check(is_instance_valid(cam.stand_in) and cam.stand_in.collision_layer == 0
		and not cam.stand_in.is_in_group(RemotePlayer.GROUP) and cam.stand_in.quiet, "a looks-only stand-in body shows you")
	var gun_model := player.gun.get_node("Model") as Node3D
	var mesh: GeometryInstance3D = null
	for node in gun_model.find_children("*", "GeometryInstance3D", true, false):
		mesh = node
		break
	_check(mesh == null or (mesh.layers & ~FreeCam.VIEW_LAYER == 0 and cam.camera.cull_mask & FreeCam.VIEW_LAYER == 0),
		"the first-person gun isn't seen by the free camera")
	_check(touch.button_shown("cam_up") and touch.button_shown("cam_exit") and not touch.button_shown("fire"),
		"touch: the free camera's buttons replace the fight buttons")
	# Flying forward moves the camera, not you; the trigger does nothing.
	var cam_from := cam.camera.global_position
	var player_yaw := player.rotation.y
	touch.process_mode = Node.PROCESS_MODE_INHERIT   # (its idle stick would let go of the keys pressed here)
	Input.action_press("move_forward")
	Input.action_press("shoot")
	for i in 40:
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("shoot")
	await _frames(2)
	_check(cam.camera.global_position.distance_to(cam_from) > 0.5, "the free camera flies (%.2f m)" % cam.camera.global_position.distance_to(cam_from))
	var moved := Vector2(player.global_position.x - start_spot.x, player.global_position.z - start_spot.z).length()
	_check(moved < 0.05, "you stay where you were (%.3f m)" % moved)
	_check(gun.in_mag == gun.mag_size, "no shooting from the free camera")
	var yaw := cam.yaw
	touch._fingers[7] = "look"
	touch._last_at[7] = Vector2(600, 300)
	touch._finger_moved(7, Vector2(660, 300))
	touch._fingers.erase(7)
	touch._last_at.erase(7)
	await _frames(20)
	_check(absf(angle_difference(cam.yaw, yaw)) > 0.02 and absf(angle_difference(player.rotation.y, player_yaw)) < 0.001,
		"a touch look drag turns the free camera, not you")
	var up_from := cam.camera.global_position.y
	Input.action_press("jump")
	for i in 30:
		await physics_frame
	Input.action_release("jump")
	_check(cam.camera.global_position.y > up_from + 0.3 and player.is_on_floor(), "jump flies up (and you don't jump)")
	# TEMP playtest (0.35.29): no leash, through walls; still never in online (PvP) raids (0.35.30).
	var head := player.global_position + Vector3.UP * 1.5
	var anywhere := FreeCam.playtest_anywhere
	if anywhere:
		_check(head.distance_to(cam.blocked_move(head, head + Vector3(0, 0, 300))) > 299.0, "playtest: the free camera flies anywhere")
		var net_mode: int = Network.main.mode
		var net_in_raid: bool = Network.main.in_raid
		Network.main.mode = Network.Mode.CLIENT
		Network.main.in_raid = true
		_check(not FreeCam.allowed() and not FreeCam.time_allowed(), "playtest: still not in online (PvP) raids")
		Network.main.in_raid = false
		_check(not FreeCam.allowed(), "playtest: not in the hideout while connected either (0.39.12)")
		Network.main.mode = net_mode
		Network.main.in_raid = net_in_raid
		var profile_mode := Profile.mode
		Profile.mode = Profile.ONLINE
		_check(not FreeCam.allowed(), "playtest: not on the PvP stash (0.39.12)")
		Profile.mode = profile_mode
		_check(FreeCam.allowed(), "playtest: offline PvE still has it")
	FreeCam.playtest_anywhere = false
	# Not for scouting (0.31.13): it stays near you, stops at walls and keeps you in sight.
	var far := cam.blocked_move(head + Vector3(0, 0, 2), head + Vector3(0, 0, 200))
	_check(far.distance_to(head) <= FreeCam.LEASH + 0.01, "the free camera stays within %d m (%.1f m)" % [FreeCam.LEASH, far.distance_to(head)])
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 10, 0.5)
	wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = head + Vector3(0, 0, 6)
	await physics_frame
	var through := cam.blocked_move(head + Vector3(0, 0, 2), head + Vector3(0, 0, 10))
	_check(through.z < wall.global_position.z, "the free camera can't fly through a wall (z %.2f, wall %.2f)" % [through.z, wall.global_position.z])
	var hidden_spot := head + Vector3(0, 0, 9)   # (behind the wall, out of your sight: can't move there)
	_check(cam.blocked_move(hidden_spot, hidden_spot + Vector3(1, 0, 0)) == hidden_spot, "the free camera can't move where it can't see you")
	wall.queue_free()
	FreeCam.playtest_anywhere = anywhere
	await physics_frame
	cam.change_speed(1)
	_check(cam.speed() > FreeCam.SPEEDS[FreeCam.START_SPEED], "the speed goes up")
	cam.change_speed(-1)
	cam.cycle_time()
	_check(is_equal_approx(Engine.time_scale, FreeCam.SLOW_SCALE), "slow motion")
	cam.cycle_time()
	_check(cam.frozen() and is_equal_approx(Engine.time_scale, 1.0), "then time stops")
	cam.cycle_time()
	_check(not cam.frozen() and cam.time_mode == FreeCam.TimeMode.NORMAL, "then back to normal")
	cam.cycle_time()   # (left in slow motion: turning the camera off puts time back)
	cam.stop()
	await _frames(2)
	_check(not cam.active and not player.camera_away and is_equal_approx(Engine.time_scale, 1.0), "the free camera stops, time back to normal")
	_check(player.get_viewport().get_camera_3d() == player.camera, "the view is yours again")
	_check(mesh == null or mesh.layers & FreeCam.VIEW_LAYER == 0, "the first-person gun is back on its layer")
	_check(cam.stand_in == null and main.find_child("FreeCamStandIn", true, false) == null, "the stand-in is gone")
	_check(player.hands_free(), "hands free again")
	# Hide HUD: the touch controls draw nothing but still work.
	hud.hud_hidden = true
	_check(touch.hud_hidden() and touch.button_shown("fire"), "with the HUD hidden the touch buttons still work")
	hud.hud_hidden = false
	TouchInput.set_active(false)
	touch.process_mode = Node.PROCESS_MODE_INHERIT


func _section_pings() -> void:
	# Pinging for teammates (PingHUD): what a press marks, two presses, taking one away, how many and how long.
	var hud: Node = main.get_node("HUD")
	var pings: PingHUD = hud.pings
	var was := [player.global_transform, player.camera.global_transform]
	pings.marks.clear()
	_check(not PingHUD.available(), "solo: nobody to ping for")
	# Out in the open, high above the map: a wall ahead, then things in front of it.
	var spot := Vector3(400, 200, 400)
	var solid := func(at: Vector3, box: Vector3, layer: int) -> StaticBody3D:
		var body := StaticBody3D.new()
		body.collision_layer = layer
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = box
		body.add_child(shape)
		main.add_child(body)
		body.global_position = at
		return body
	var wall: StaticBody3D = solid.call(spot + Vector3(0, 0, -20), Vector3(12, 12, 1), 1)
	player.set_physics_process(false)
	player.camera.global_transform = Transform3D(Basis.IDENTITY, spot)
	await physics_frame
	await physics_frame
	player.camera.global_transform = Transform3D(Basis.IDENTITY, spot)
	var seen := pings.look()
	_check(seen.get("kind") == PingHUD.Kind.SPOT and absf(seen["pos"].z - (spot.z - 19.5)) < 0.05, "looking at a wall pings that spot (%s)" % seen)
	var scav := _spawn(SCAV_SCENE, spot + Vector3(0, -1.0, -10)) as Scav
	scav.set_physics_process(false)
	scav.shot_damage = 0
	scav.global_position = spot + Vector3(0, -1.0, -10)
	await physics_frame
	await physics_frame
	player.camera.global_transform = Transform3D(Basis.IDENTITY, spot)
	seen = pings.look()
	_check(seen.get("kind") == PingHUD.Kind.ENEMY and seen["pos"].z > spot.z - 11.0, "looking at an enemy pings an enemy (%s)" % seen)
	var bush: StaticBody3D = solid.call(spot + Vector3(0, 0, -5), Vector3(4, 4, 1), BoxMap.BUSH_LAYER)
	await physics_frame
	await physics_frame
	player.camera.global_transform = Transform3D(Basis.IDENTITY, spot)
	seen = pings.look()
	_check(seen.get("kind") == PingHUD.Kind.SPOT and absf(seen["pos"].z - (spot.z - 19.5)) < 0.05,
		"an enemy in a bush isn't given away: the same ping as with nobody there (%s)" % seen)
	bush.free()
	scav.free()
	var item := GroundItem.lay(main, spot + Vector3(0.3, -0.2, -19.2), ItemStack.new("medkit"), 0.0)
	await physics_frame
	await physics_frame
	player.camera.global_transform = Transform3D(Basis.IDENTITY, spot)
	seen = pings.look()
	_check(seen.get("kind") == PingHUD.Kind.LOOT and seen["target"] == String(item.name), "looking right by an item pings the item (%s)" % seen)
	pings.press()
	_check(pings.marks.size() == 1 and pings.marks[0]["label"] == item.display_name.to_upper(), "the ping says what it is (%s)" % pings.marks[0]["label"])
	item.free()
	pings.marks.clear()
	pings._last_press = -10.0
	# One press, then a second right after: an enemy there instead.
	pings.press()
	var first: int = pings.marks[0]["kind"]
	pings.press()
	_check(first == PingHUD.Kind.SPOT and pings.marks.size() == 1 and pings.marks[0]["kind"] == PingHUD.Kind.ENEMY, "two quick presses: enemy here")
	pings.marks[0]["born"] -= PingHUD.ENEMY_TIME
	pings._process(0.016)
	_check(pings.marks.is_empty(), "an enemy ping goes after %d s" % int(PingHUD.ENEMY_TIME))
	wall.free()
	# Everyone keeps to their own: one mark each, of any kind (owner); CLEAR takes only that player's.
	pings._tokens = PingHUD.BURST
	pings.add(0, PingHUD.Kind.SPOT, Vector3(0, 0, 0))
	pings.add(0, PingHUD.Kind.SPOT, Vector3(9, 0, 0))
	for i in 5:
		pings.add(78, PingHUD.Kind.ENEMY, Vector3(20 + i * 3, 0, 0))
	_check(pings.marks.size() == 2 and pings.marks[0]["pos"] == Vector3(9, 0, 0) and pings.marks[1]["pos"] == Vector3(32, 0, 0),
		"each player has one ping: a new one replaces their last")
	pings.add(0, PingHUD.Kind.ENEMY, Vector3(50, 0, 0))
	_check(pings.marks.size() == 2 and pings.marks[1]["kind"] == PingHUD.Kind.ENEMY and pings.marks[1]["peer"] == 0, "whatever kind they are")
	pings.add(78, PingHUD.Kind.CLEAR, Vector3(32, 0, 0))
	_check(pings.marks.size() == 1 and pings.marks[0]["peer"] == 0, "taking a ping away only takes your own")
	pings.marks.clear()
	for i in 20:
		pings._put(PingHUD.Kind.ENEMY, Vector3(i * 5, 0, 0), "")
	_check(pings._tokens < 1.0 and pings._tokens >= 0.0 and PingHUD.BURST < NetGuard.RATES["mark"][1] and PingHUD.REFILL < NetGuard.RATES["mark"][0],
		"pinging can't be spammed, and stays under the server's limit")
	pings.marks.clear()
	pings._tokens = PingHUD.BURST
	# On screen: at the edge when it's out of view, whichever way it is.
	var cam := get_root().get_viewport().get_camera_3d()
	var ahead := pings.place(cam.global_transform * Vector3(0, 0, -30))
	var behind := pings.place(cam.global_transform * Vector3(0, 0, 30))
	var right := pings.place(cam.global_transform * Vector3(60, 0, 1))
	_check(not ahead["edge"] and behind["edge"] and behind["at"].y > 500.0 and right["edge"] and right["at"].x > 1200.0,
		"a ping out of view waits at the edge of the screen (%s, %s, %s)" % [ahead["at"], behind["at"], right["at"]])
	# Pressing it while looking at your own takes it away.
	pings.add(0, PingHUD.Kind.SPOT, cam.global_transform * Vector3(0, 0, -30))
	_check(not pings._own_mark_looked_at().is_empty(), "looking at your own ping picks it")
	pings.marks.clear()
	# A player who already has something on the middle mouse button keeps it; pinging goes on a spare key.
	var mmb := "mouse:%d" % MOUSE_BUTTON_MIDDLE
	Keybinds.reset_all()
	_check(Keybinds.name_of("ping") == "Middle mouse", "ping is on the middle mouse button")
	var old_save := Keybinds.saved()
	old_save.erase("ping")
	old_save["melee"] = mmb
	Keybinds.load_saved(old_save)
	_check(Keybinds.code("melee") == mmb and Keybinds.name_of("ping") == "G", "an older save with the knife there: ping goes on G")
	Keybinds.reset_all()
	player.set_physics_process(true)
	player.global_transform = was[0]
	player.camera.global_transform = was[1]
	await _frames(2)


func _section_touch() -> void:
	# Touch controls (0.29.9): off until the screen is touched, then a stick, look drag and buttons that send the
	# same actions the keys do. Desktop play doesn't change.
	var touch: TouchControls = main.get_node("HUD").touch
	touch.process_mode = Node.PROCESS_MODE_ALWAYS   # (the test turns the HUD off)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	TouchInput.layout = {}
	TouchInput.set_active(false)
	_check(not TouchInput.active and not TouchInput.playing(), "touch controls start off on a computer")
	_check(Keybinds.name_of("interact") == Keybinds.key_of("interact"), "prompts name keys without touch")
	_touch_event(0, Vector2(20, 20), true)
	_touch_event(0, Vector2(20, 20), false)
	await _frames(2)
	_check(TouchInput.active, "touching the screen turns the touch controls on")
	_check(Keybinds.name_of("interact") == "USE" and Keybinds.cap("interact") == "USE", "with touch, prompts say USE")
	TouchInput.paused = false
	TouchInput.screen_free = true
	await _frames(2)
	_check(TouchInput.playing() and touch.visible, "touch: playing without a captured mouse")
	_check(not Input.emulate_mouse_from_touch, "while playing, touches aren't copied as mouse clicks")
	# A touch on the look side doesn't fire (it used to arrive as a left click too).
	var look_at := Vector2(touch.size.x * 0.55, touch.size.y * 0.3)
	var yaw := player.rotation.y
	_touch_event(1, look_at, true)
	await _frames(1)
	_drag_event(1, look_at + Vector2(60, 0), Vector2(60, 0))
	await _frames(2)
	_check(not Input.is_action_pressed("shoot"), "a look touch doesn't press FIRE")
	_check(absf(angle_difference(player.rotation.y, yaw)) > 0.05, "dragging on the right turns the view")
	# 0.29.11: the turn comes from the finger's own positions, not the event's relative (a phone browser measures
	# it from the wrong finger when two are down).
	yaw = player.rotation.y
	_drag_event(1, look_at + Vector2(70, 0), Vector2(-900, 400))
	await _frames(3)
	var turned := absf(angle_difference(player.rotation.y, yaw))
	_check(turned > 0.001 and turned < 0.1 and player.rotation.y < yaw, "a look drag turns by how far the finger moved, not a bad relative (%.3f)" % turned)
	_touch_event(1, look_at + Vector2(70, 0), false)
	# The stick: thumb down on the left, pushed up = forward.
	var start := player.global_position
	var stick := Vector2(touch.size.x * 0.15, touch.size.y * 0.7)
	_touch_event(2, stick, true)
	await _frames(1)
	_drag_event(2, stick + Vector2(0, -80), Vector2(0, -80))
	await _frames(3)
	_check(Input.get_action_strength("move_forward") > 0.9 and not Input.is_action_pressed("sprint"), "the stick pushes forward")
	for i in 30:
		await physics_frame
	_check(player.global_position.distance_to(start) > 0.5, "the stick walks the player (%.2f m)" % player.global_position.distance_to(start))
	_drag_event(2, stick + Vector2(0, -120), Vector2(0, -40))
	await _frames(4)
	_check(Input.is_action_pressed("sprint"), "the stick pushed past the edge sprints")
	_touch_event(2, stick + Vector2(0, -120), false)
	await _frames(2)
	_check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"), "letting go of the stick stops")
	await _reset()
	# FIRE: holding it shoots and (auto-aim on) aims down sights.
	TouchInput.auto_ads = true
	gun.in_mag = gun.mag_size
	await _frames(30)
	var mag := gun.in_mag
	_touch_event(3, touch.button_center("fire"), true)
	await _frames(20)
	_check(Input.is_action_pressed("shoot") and Input.is_action_pressed("aim"), "holding FIRE shoots and aims")
	_check(gun.in_mag < mag, "FIRE fires the gun (%d -> %d)" % [mag, gun.in_mag])
	_touch_event(3, touch.button_center("fire"), false)
	await _frames(2)
	_check(not Input.is_action_pressed("shoot") and not Input.is_action_pressed("aim"), "letting go of FIRE stops")
	# AIM taps on and off.
	_touch_event(4, touch.button_center("aim"), true)
	_touch_event(4, touch.button_center("aim"), false)
	await _frames(2)
	_check(Input.is_action_pressed("aim"), "AIM tapped on")
	_touch_event(4, touch.button_center("aim"), true)
	_touch_event(4, touch.button_center("aim"), false)
	await _frames(2)
	_check(not Input.is_action_pressed("aim"), "AIM tapped off")
	# CROUCH: tap crouches, hold goes prone.
	_touch_event(5, touch.button_center("crouch"), true)
	_touch_event(5, touch.button_center("crouch"), false)
	await _frames(10)
	_check(player.is_crouching and not player.is_prone, "CROUCH tapped crouches")
	_touch_event(5, touch.button_center("crouch"), true)
	await _frames(int(TouchControls.PRONE_HOLD * 60.0) + 10)
	_touch_event(5, touch.button_center("crouch"), false)
	await _frames(10)
	_check(player.is_prone, "CROUCH held goes prone")
	await _reset()
	player.set_prone(false)
	player.set_crouching(false)
	await _frames(30)
	# ITEM: the wheel lists meds, drinks, grenades and the knife; picking a med heals.
	inv.add("medkit", 1)
	_touch_event(6, touch.button_center("item"), true)
	_touch_event(6, touch.button_center("item"), false)
	await _frames(2)
	var ids := touch.wheel_items().map(func(entry: Dictionary) -> String: return entry["id"])
	_check(touch._wheel_open and ids.has("medkit") and ids.back() == "knife", "ITEM opens the wheel (%s)" % str(ids))
	player.health.take_damage(30)
	_touch_event(7, touch.wheel_spot(ids.find("medkit")), true)
	_touch_event(7, touch.wheel_spot(ids.find("medkit")), false)
	await _frames(2)
	_check(player.is_healing() and not touch._wheel_open, "picking a med on the wheel uses it")
	player.cancel_heal()
	player.heal_time_left = 0.0
	# Hotbar slots take taps: slot 2 is the sidearm.
	var hud_bar: HotbarHUD = main.get_node("HUD").hotbar
	# The pause button: the menu's turn (nothing plays).
	_touch_event(8, touch.button_center("pause"), true)
	_touch_event(8, touch.button_center("pause"), false)
	await _frames(2)
	_check(TouchInput.paused and not TouchInput.playing(), "the pause button pauses")
	TouchInput.paused = false
	# Moved / resized / hidden buttons survive a save.
	touch._set_spot("fire", Vector2(touch.size.x * 0.5, touch.size.y * 0.5))
	TouchInput.layout["fire"]["scale"] = 1.4
	TouchInput.layout["jump"] = {"x": 0.5, "y": 0.5, "scale": 1.0, "hidden": true}
	var saved := TouchInput.layout_text()
	TouchInput.load_layout(saved)
	_check(is_equal_approx(float(TouchInput.layout["fire"]["x"]), 0.5) and is_equal_approx(touch.button_radius("fire"), 60.0 * 1.4)
		and not touch.button_shown("jump"), "the touch layout saves (moved, resized, hidden)")
	_check(GameSettings.from_text(GameSettings.save_text()).get_value("touch", "layout", "") == saved, "the layout is in the settings")
	TouchInput.layout = {}
	# A real mouse click: back to mouse and keyboard.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.device = 0
	Input.parse_input_event(click)
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await _frames(3)
	_check(not TouchInput.active and Input.emulate_mouse_from_touch, "a mouse click turns the touch controls off")
	_check(hud_bar.slot_at(Vector2(-100, -100)) == -1, "no hotbar slot off screen")
	# The meds slot only takes a finger while you're playing (not through the pause menu over it).
	var on_meds := InputEventScreenTouch.new()
	on_meds.pressed = true
	on_meds.position = hud_bar.get_global_transform_with_canvas() * hud_bar.slot_rect(2 + Inventory.MEDS_KEY).get_center()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud_bar._input(on_meds)
	_check(hud_bar.slot_at(on_meds.position) == 2 + Inventory.MEDS_KEY and hud_bar._meds_touch == -1, "a tap on the pause menu doesn't use the meds slot under it")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	touch.process_mode = Node.PROCESS_MODE_INHERIT


## The online contract lock (0.35.14): the @rpc list and the shared rule files must match tests/net_lock.txt, so nobody
## changes what client and server agree on without deciding about config/net_version (docs/context/ONLINE.md).
func _section_sound_polish() -> void:
	# Sound polish (owner-approved 2026-12): items sound like what they are, the knife and the Reaper have their own,
	# water has its own impact, and there's music (never in raids beyond stings).
	_check(WorldSounds.loot_kind("ak") == "weapon" and WorldSounds.loot_kind("rifle_ammo") == "ammo"
		and WorldSounds.loot_kind("bandage") == "med" and WorldSounds.loot_kind("beans") == "food"
		and WorldSounds.loot_kind("water") == "drink" and WorldSounds.loot_kind("gold_watch") == "valuable"
		and WorldSounds.loot_kind("bunker_key") == "key" and WorldSounds.loot_kind("armor_light") == "gear"
		and WorldSounds.loot_kind("bolts") == "part" and WorldSounds.loot_kind("intel_novarra") == "paper",
		"moving an item sounds like its kind (weapon, ammo, med, food, drink, valuable, key, gear, part, paper)")
	var missing := []
	for id: String in ItemDB.ITEMS:
		if WorldSounds.loot_sound(id) == null:
			missing.append(id)
		if ItemDB.ITEMS[id].has("use_time") and not WorldSounds.ITEMS.has(id) and ItemDB.kind(id) != "throwable":
			missing.append(id + " (use)")
	_check(missing.is_empty(), "every item has a move sound, and every usable one a use sound (%s)" % [missing])
	_check(WorldSounds.ITEMS["trauma_kit"] != WorldSounds.ITEMS["medkit"], "the trauma kit has its own use sound")
	_check(WorldSounds.IMPACTS[BoxMap.SURFACE_WATER] != WorldSounds.IMPACTS[BoxMap.SURFACE_GROUND], "bullets into water splash")
	_check(GunSounds.shot("reaper") != GunSounds.shot("ak") and GunSounds.base_key("reaper") == "reaper"
		and GunSounds.shot_for("reaper", 80.0, GunSounds.Place.OUTDOOR, Hearing.Block.NONE, false) == GunSounds.VARIANTS["reaper"]["far"],
		"the Reaper has its own shot, near and far")
	_check(not Knife.SWING_SOUNDS.has(preload("res://audio/swing.wav")) and Knife.STAB_SOUND != Gun.HIT_SOUND,
		"the knife has its own swing and stab")
	_check(WorldSounds.RUNGS.size() == 3 and WorldSounds.SWIM.size() == 3, "ladder rungs and swim strokes vary")
	# Music: the title theme and the hideout bed loop; the bed ducks while the radio plays; a sting stops the loop.
	_check(GameSettings.MIX_BUSES.has("music") and AudioServer.get_bus_index(&"Music") != -1, "there's a Music bus and slider")
	_check((Music.TRACKS[&"title"] as AudioStreamOggVorbis).loop and (Music.TRACKS[&"hideout"] as AudioStreamOggVorbis).loop
		and not (Music.STINGS[&"raid"] as AudioStreamOggVorbis).loop, "the title and hideout music loop, the stings don't")
	Music.play(&"hideout", 0.1)
	await create_timer(0.5).timeout
	_check(Music.current() == &"hideout" and Music.level_db() > -20.0, "the hideout bed plays (%.1f dB)" % Music.level_db())
	var radio_was := HideoutToys.radio_on
	HideoutToys.radio_on = true
	await create_timer(2.0).timeout
	_check(Music.level_db() < -40.0, "the bed fades away while the radio plays (%.1f dB)" % Music.level_db())
	HideoutToys.radio_on = radio_was
	Music.sting(&"raid")
	await create_timer(0.8).timeout
	_check(Music.current() == &"" and Music.level_db() <= Music.SILENT_DB + 0.01, "a raid's sting stops the music")


func _section_netlock() -> void:
	var lock := load("res://tools/net_lock_core.gd")
	var problems: PackedStringArray = lock.problems()
	_check(problems.is_empty(), ("The online contract changed: %s. Raise config/net_version in project.godot if old games would break, then re-record with `godot --headless -s tools/net_lock.gd`. If old games still work, just re-record." % "; ".join(problems)) if not problems.is_empty() else "the online contract matches tests/net_lock.txt")


## A map model that wasn't redrawn after its generator moved things shows cover where it isn't solid (the park in 0.41.37).
func _section_mapmodels() -> void:
	var built: GDScript = load("res://tools/built_from.gd")
	var stale: PackedStringArray = built.stale()
	_check(stale.is_empty(), "every park and Riptide model is drawn from the map as it is now" if stale.is_empty() else
		"redraw these map models (make_park.py / make_riptide.py <model>, then the map's generator again): %s" % ", ".join(stale))


## Web packs (0.36.30, faster first load): the web build starts without the map models (tools/split_pck.py LATE) and
## downloads them in the background, so nothing the title or the hideout loads may come from them. Walks everything
## those scenes (and the autoloads and shader warm-up lists) use, scenes' own dependencies plus every res:// path and
## class a script names (more than it really loads, so it errs on the safe side), and fails on any building, outdoor or far-view model other than the hideout's own.
func _section_web_packs() -> void:
	var packs: GDScript = load("res://scripts/web_packs.gd")
	_check(packs.raid_ready() and packs.progress() == 1.0, "off the web, raids never wait for packs")
	var seen := {}
	var queue: Array[String] = ["res://scenes/title.tscn", "res://scenes/hideout_world.tscn", "res://scenes/hideout.tscn",
			"res://scripts/web_packs.gd", "res://scripts/net.gd", "res://assets/warm/raid_warm.tscn",
			"res://assets/warm/hideout_warm.tscn"]
	var paths := RegEx.create_from_string("res://[A-Za-z0-9_/.\\-]+")
	var words := RegEx.create_from_string("\\b[A-Z][A-Za-z0-9_]*\\b")
	var classes := {}
	for entry in ProjectSettings.get_global_class_list():
		classes[entry["class"]] = entry["path"]
	var late: PackedStringArray = []
	while not queue.is_empty():
		var path: String = queue.pop_back()
		# (the raid scene and the maps are what the late packs are for)
		if seen.has(path) or path.begins_with("res://scenes/maps/") or path == "res://scenes/main.tscn":
			continue
		seen[path] = true
		if _web_late(path):
			late.append(path)
		var next: Array[String] = []
		for dep in ResourceLoader.get_dependencies(path):
			var dep_path := ""
			for part in dep.split("::"):   # ("uid://...::Type::res://path" or "res://path::Type")
				if part.begins_with("res://"):
					dep_path = part
			if dep_path == "" and dep.begins_with("uid://"):
				dep_path = ResourceUID.get_id_path(ResourceUID.text_to_id(dep.get_slice("::", 0)))
			next.append(dep_path)
		if path.ends_with(".gd"):
			var source := FileAccess.get_file_as_string(path)
			for found in paths.search_all(source):
				next.append(found.get_string())
			for found in words.search_all(source):   # (classes it uses by name)
				next.append(classes.get(found.get_string(), ""))
		for dep_path in next:
			if dep_path != "" and not seen.has(dep_path) and ResourceLoader.exists(dep_path):
				queue.append(dep_path)
	_check(seen.size() > 100, "walked what the title and hideout use (%d files)" % seen.size())
	_check(late.is_empty(), "the title and hideout use no map models (late web packs): %s" % ", ".join(late)
			if not late.is_empty() else "the title and hideout use no map models (late web packs)")


## Whether the web build downloads this file in the background (mirrors tools/split_pck.py GROUPS and LATE).
func _web_late(path: String) -> bool:
	if path.begins_with("res://assets/models/buildings/hideout"):
		return false
	for folder in ["res://assets/models/buildings/", "res://assets/models/outdoor/", "res://assets/models/far/",
			"res://assets/models/props/cars/", "res://assets/textures/trees/", "res://assets/nav/", "res://assets/models/props/haven/"]:
		if path.begins_with(folder):
			return true
	return false


## Fewer, smaller things to draw (0.41.35, owner: "160 FPS... it goes all the way down to 30"): the big building models
## are cut into chunks as they're imported, and the loot, doors and guns have a joined-up mesh made from today's models.
func _section_draw_calls() -> void:
	for name in ["park_hotel", "site_zero", "town_hall"]:
		var model: Node = (load("res://assets/models/buildings/%s.glb" % name) as PackedScene).instantiate()
		var chunks := 0
		var too_big := []
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not (String(mesh.name).begins_with("Chunk_") or String(mesh.name).begins_with("Bits_")):
				continue
			chunks += 1
			if (mesh.mesh as ArrayMesh).surface_get_array_index_len(0) / 3 > 5000 and mesh.mesh.get_aabb().get_longest_axis_size() > 40.0:
				too_big.append(mesh.name)
		_check(chunks >= 5 and too_big.is_empty(), "%s is drawn in chunks (%d, too big %s)" % [name, chunks, too_big])
		model.free()
	var joined := load(Layered.MESHES)
	var hashes: Dictionary = joined.get_meta(&"hashes")
	var stale := hashes.keys().filter(func(path: String) -> bool:
		return not FileAccess.file_exists(path) or FileAccess.get_md5(path) != hashes[path])
	for look: String in LootContainer.LOOKS:
		var path := "res://assets/models/loot/%s.glb" % look
		if ResourceLoader.exists(path) and not hashes.has(path) and not look.begins_with("kit_bag"):
			stale.append(path)
	_check(stale.is_empty(), "the joined-up loot, door and gun meshes are up to date (else run tools/gen_layered.gd: %s)" % [stale])
	var gun := HeldGun.scene("ak").instantiate()
	var body := gun.get_node("Body") as MeshInstance3D
	var one: Mesh = joined.get_meta(&"meshes").get(Layered.key(body))
	_check(one != null and one.get_surface_count() == 1 and body.mesh.get_surface_count() > 1, "a held gun's body is one draw call")
	gun.free()


## Visitor steps (0.41.54): counted once each, names only, and the page's script is in place before Cloudflare's.
func _section_visit_steps() -> void:
	_check(VisitSteps.reached.has(VisitSteps.RAID_OFFLINE), "starting an offline raid counts as a visitor step")
	var before := VisitSteps.reached.duplicate()
	VisitSteps.reached.clear()
	VisitSteps.reach(VisitSteps.SIGNED_IN)
	VisitSteps.reach(VisitSteps.SIGNED_IN)
	VisitSteps.reach("tavish")
	_check(VisitSteps.reached == [VisitSteps.SIGNED_IN], "a step counts once, and only the known steps count")
	VisitSteps.reached = before
	var plain := RegEx.create_from_string("^[a-z0-9-]+$")
	_check(VisitSteps.ALL.all(func(s: String) -> bool: return plain.search(s) != null), "step names are safe in a web address")
	_check(FileAccess.get_file_as_string("res://web/seo/steps.js").contains("window.bloxovStep = function")
		and FileAccess.get_file_as_string("res://tools/web_seo.py").contains('"steps.js"'), "the web page has the step counter")
	_check(TitleScreen.PRIVACY.contains("start a raid, finish one and sign in"), "the privacy page says steps are counted")


## The slim web engine (0.36.34, tools/web_engine): the web build's engine leaves out classes and modules Bloxov
## doesn't use. A scene, resource or script that uses one would break only in the browser, so this fails first:
## the classes bloxov.gdbuild leaves out (and their subclasses), plus the main classes of the modules custom.py drops.
func _section_web_engine() -> void:
	var profile = JSON.parse_string(FileAccess.get_file_as_string("res://tools/web_engine/bloxov.gdbuild"))
	_check(profile is Dictionary and profile.has("disabled_classes"), "tools/web_engine/bloxov.gdbuild reads")
	if not (profile is Dictionary):
		return
	var gone: Array = (profile["disabled_classes"] as Array).duplicate()
	# (modules custom.py drops: their main classes)
	gone.append_array(["GLTFDocument", "FastNoiseLite", "NoiseTexture2D", "GridMap", "MeshLibrary",
			"AudioStreamMP3", "VideoStreamTheora", "ENetMultiplayerPeer", "WebRTCPeerConnection", "WebRTCMultiplayerPeer",
			"UPNP", "JSONRPC", "ZIPPacker", "ZIPReader", "AudioStreamInteractive", "AudioStreamPlaylist",
			"AudioStreamSynchronized", "VisualShader", "NavigationRegion2D", "NavigationAgent2D", "Area2D",
			"CollisionObject2D", "OpenXRInterface", "CameraFeed"])
	var types := RegEx.create_from_string("type=\"([A-Za-z0-9_]+)\"")
	var words := RegEx.create_from_string("\\b[A-Z][A-Za-z0-9_]*\\b")
	var found := {}
	var stack: Array[String] = ["res://scenes", "res://scripts", "res://assets"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			stack.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			var ext := file.get_extension()
			if not ext in ["tscn", "tres", "gd"]:
				continue
			var path := dir.path_join(file)
			var text := FileAccess.get_file_as_string(path)
			var names: Array[String] = []
			for m in (types.search_all(text) if ext != "gd" else words.search_all(text)):
				names.append(m.get_string(1) if ext != "gd" else m.get_string())
			for class_name_used in names:
				for gone_class in gone:
					if class_name_used == gone_class or (ClassDB.class_exists(class_name_used) and ClassDB.class_exists(gone_class)
							and ClassDB.is_parent_class(class_name_used, gone_class)):
						found["%s in %s" % [class_name_used, path.trim_prefix("res://")]] = true
	_check(found.is_empty(), "nothing uses what the slim web engine leaves out%s" % (
			(": " + ", ".join(found.keys()) + " (turn it back on in tools/web_engine)") if not found.is_empty() else ""))


## Getting raids ready ahead (0.36.35, RaidPrep, web builds): the map's collision shape built ahead is the very one
## the raid's box map then uses, with the same triangles; and RaidPrep holds things only until it's told to let go.
func _section_raid_prep() -> void:
	const MAP := "res://scenes/maps/old_bloxov.tscn"
	var scene := load(MAP) as PackedScene
	var held := BoxMap.prebuild(scene)
	_check(held.size() == 1 and held[0][0] is ConcavePolygonShape3D, "Frontlines: its box map's shape built ahead (%d)" % held.size())
	# The raid's box map, in a world of its own (its own physics space).
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	var map := scene.instantiate()
	var box_map: BoxMap = map.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n is BoxMap)[0]
	box_map.get_parent().remove_child(box_map)
	box_map.owner = null
	view.add_child(box_map)
	var shape: Shape3D = (box_map.get_node("Shape") as CollisionShape3D).shape
	_check(not held.is_empty() and shape == held[0][0], "the raid's box map uses the shape built ahead")
	_check(box_map.collision_faces.size() > 100000 and box_map.collision_faces.size() == (shape.get_meta(&"faces") as PackedVector3Array).size(),
		"with the same triangles (%d)" % box_map.collision_faces.size())
	# (0.39.32) it takes them from what was built ahead instead of building them again: the same parts either way
	var marks := [box_map._shaped_from, box_map._shaped_to, box_map._shots_to]
	var fresh := box_map._solid_faces(box_map._terrain_arrays())
	_check(box_map._prepped_shape() == shape and fresh == box_map.collision_faces and marks[2] > marks[0]
		and marks == [box_map._shaped_from, box_map._shaped_to, box_map._shots_to],
		"the raid's box map reuses the triangles built ahead, identical to building them again")
	BoxMap.let_go(held)
	view.queue_free()
	map.free()
	await process_frame
	RaidPrep.always = true
	await RaidPrep.prepare(self, MAP)
	_check(RaidPrep.ready_for(MAP) and RaidPrep.raid_scene() != null, "RaidPrep gets Frontlines ready")
	RaidPrep.prepare_now(MAP)   # (already ready: nothing to do)
	RaidPrep.release()
	_check(not RaidPrep.ready_for(MAP), "and lets go when told")
	RaidPrep.always = false


## 0.40.69 (a playtester's medium backpack and all its loot vanished): the open key pressed twice on a slow connection.
## The body is really on the server, and what the raid's screen does to it goes there through `c`. The server's second
## answer must never undo a backpack swap made since the first, and nothing may be lost or doubled.
func _check_late_answer(net_raid: NetRaid, server: Network, world: RaidWorld, c: Network, answers: Dictionary) -> void:
	var real := LootContainer.spawn_bag(world.raid, server._player_states[c.multiplayer.get_unique_id()][0], "Rival's Body",
		[ItemStack.new("backpack_small"), ItemStack.new("bandage")], 0.0, true)
	await _frames(4)
	var id := String(real.name)
	net_raid.on_bag_spawned(id, player.global_position, 0.0, "Rival's Body", 0.0)
	var shown := net_raid.find_container(id)
	var worn := inv.equipment.duplicate()
	var worn_pack := inv.backpack
	inv.equipment["backpack"] = null
	inv.backpack = null
	inv.equip("backpack", ItemStack.new("backpack_medium"))
	inv.backpack.add("phone")
	inv.backpack.add("gold_watch")
	var peer: int = c.multiplayer.get_unique_id()
	for item: String in ["backpack_medium", "phone", "gold_watch"]:   # (the server counts them as ours)
		server._carried[peer][item] = int(server._carried[peer].get(item, 0)) + 1
	# Every backpack, phone and watch on us and on the server's body.
	var tally := func() -> Array:
		return ["backpack_medium", "backpack_small", "phone", "gold_watch"].map(func(item: String) -> int:
			var n := real.all_grids().reduce(func(sum: int, g: GridInventory) -> int: return sum + g.count_of(item), 0) as int
			for stack: ItemStack in [inv.equipped("backpack")] + inv.backpack.stacks:
				n += stack.count if stack.id == item else 0
			return n)
	var before: Array = tally.call()
	answers.erase(id)
	c.open_container(id)
	await _until(func() -> bool: return answers.has(id))
	var first: Array = answers[id]
	# Pressed twice: asked once.
	net_raid._asks = [[id, Time.get_ticks_msec()]]
	_check(net_raid._answered(id) and not net_raid._answered(id), "one answer for each time we ask")
	# (a body, asked for, left for a crate, then asked for again: its first answer opens nothing)
	net_raid._asks = [[id, Time.get_ticks_msec()], ["Crate0", Time.get_ticks_msec()], [id, Time.get_ticks_msec()]]
	net_raid.on_container_opened(id, first)
	_check(not loot_ui.visible and net_raid._open == null, "an answer we've asked again since opens nothing")
	net_raid.on_container_opened("Crate0", [4, 3, []])
	_check(not loot_ui.visible, "nor does the crate's in between")
	net_raid.on_container_opened(id, first)
	_check(loot_ui.visible and loot_ui.container == shown and net_raid._asks.is_empty(), "the last answer opens the body")
	loot_ui.swap_backpacks()
	c.update_container(id, LootContainer.grids_data(net_raid._open_grids))
	await _frames(6)
	_check(real.worn_pack().id == "backpack_medium" and real.pack.count_of("gold_watch") == 1 and inv.equipped("backpack").id == "backpack_small"
		and tally.call() == before, "online, the medium backpack goes on the body with its loot, the small one on us (%s)" % [tally.call()])
	# Somebody else takes a look: it's all there for them too (it's the server's body).
	loot_ui.close()
	net_raid._update_open_container()
	net_raid._asks = [[id, Time.get_ticks_msec()]]
	net_raid.on_container_opened(id, real.net_data())
	loot_ui.swap_backpacks()
	c.update_container(id, LootContainer.grids_data(net_raid._open_grids))
	await _frames(6)
	_check(inv.equipped("backpack").id == "backpack_medium" and inv.backpack.count_of("phone") == 1 and inv.backpack.count_of("gold_watch") == 1
		and real.worn_pack().id == "backpack_small" and tally.call() == before, "put back on, it still has everything in it (%s)" % [tally.call()])
	loot_ui.close()
	net_raid._update_open_container()
	c.close_container()
	inv.equipment["backpack"] = null
	inv.backpack = null
	inv.equipment = worn
	inv.backpack = worn_pack
	shown.free()
	world.raid.remove_child(real)
	real.queue_free()
	# Dropped items (0.40.91) as the raid shows them: one the server put near us is on the list; less of it, less there; one
	# somebody was quicker to isn't kept; one that's gone is off the list.
	net_raid.on_ground_item("Bag900", player.global_position + Vector3(0.5, 0, 0.5), 0.0, GroundItem.data_of(ItemStack.new("mil_chip", 1)))
	net_raid.on_ground_item("Bag901", player.global_position + Vector3(-0.5, 0, 0.5), 0.0, GroundItem.data_of(ItemStack.new("bandage", 3)))
	loot_ui.open_for(null)
	var ground := loot_ui.ground.grid
	_check(ground.count_of("mil_chip") == 1 and ground.count_of("bandage") == 3, "what the server puts near us is on the list")
	net_raid.on_ground_item("Bag901", player.global_position, 0.0, GroundItem.data_of(ItemStack.new("bandage", 1)))
	_check(ground.count_of("bandage") == 1, "somebody took two of them: one's left")
	var chips := inv.count_of("mil_chip")
	loot_ui.quick_move(ground, _find_stack(ground.stacks, "mil_chip"))
	var held := inv.count_of("mil_chip")
	net_raid.on_ground_refused("Bag900", GroundItem.data_of(ItemStack.new("mil_chip", 1)), [])
	_check(held == chips + 1 and inv.count_of("mil_chip") == chips, "taken a moment too late: it isn't ours (%d, %d, %d)" % [chips, held, inv.count_of("mil_chip")])
	net_raid.on_bag_removed("Bag901")
	loot_ui._look_at_ground()
	_check(ground.is_empty(), "taken by somebody else: off the list (%s)" % [ground.to_data()])
	loot_ui.close()


## Swapping backpacks with a body (0.38.9, owner): you see what's in a body's backpack, and dragging its backpack onto
## yours swaps them, each with what's inside.
func _check_backpack_swap(main: Node, player: Node, loot_ui: LootUI, inv: Inventory) -> void:
	var gold := ItemStack.new("gold_watch", 1, 2, 1)
	var corpse := LootContainer.spawn_bag(main, player.global_position, "Rival's Body",
		[ItemStack.new("backpack_large"), ["bandage", 1]], 0.0, true, [gold])
	_check(corpse.pack != null and corpse.pack.width == 6 and corpse.pack.height == 5 and corpse.pack.stacks == [gold]
		and gold.x == 2 and gold.y == 1 and corpse.grid.count_of("bandage") == 1,
		"a body's backpack keeps what was in it (in its own 6x5 grid, where it was); the rest is in its pockets")
	var copy := LootContainer.new()
	copy.grid = GridInventory.new("Pockets", 4, 3)
	copy.load_net_data(corpse.net_data())
	_check(copy.worn_pack() != null and copy.pack.width == 6 and copy.pack.count_of("gold_watch") == 1, "a body's backpack contents go over the network")
	var bad := corpse.net_data()
	bad[3][0] = [1, 1, [["ak", 1, 0, 0, false, 0]]]   # (a backpack slot can't hold a gun: no backpack, so no backpack grid)
	bad[3][4] = [1, 1, []]
	copy.load_net_data(bad)
	_check(copy.worn_pack() == null and copy.pack.width == 0 and copy.grid.count_of("gold_watch") == 1,
		"no backpack in the slot: its contents fall into the pockets, nothing is lost")
	copy.free()
	var had_bag := inv.equipped("backpack") != null
	if not had_bag:
		inv.equip("backpack", ItemStack.new("backpack_small"))
	var my_bag := inv.equipped("backpack")
	var spot := inv.backpack.find_spot("phone")
	var my_stuff := ItemStack.new("phone", 1, spot[0], spot[1], spot[2])
	inv.backpack.place(my_stuff)
	var my_count := inv.backpack.stacks.size()
	var their_bag: ItemStack = corpse.gear["backpack"].stacks[0]
	loot_ui.open_for(corpse)
	await process_frame
	_check(loot_ui._views.any(func(v: Control) -> bool: return v is GridView and (v as GridView).grid == corpse.pack),
		"the loot screen shows what's in a body's backpack")
	_check(not loot_ui.move_stack(their_bag, corpse.gear["backpack"], corpse.grid, Vector2i(0, 0), false)
		and corpse.gear["backpack"].stacks == [their_bag], "a body's full backpack can't be pulled off its contents")
	loot_ui.drag_stack = their_bag
	loot_ui.drag_from = corpse.gear["backpack"]
	_check(loot_ui.can_drop_on_slot("backpack"), "its backpack can be dropped on yours even though yours has things in it")
	loot_ui.drag_stack = null
	loot_ui.drag_from = null
	_check(loot_ui.equip_from_grid(corpse.gear["backpack"], their_bag, "backpack") and inv.equipped("backpack") == their_bag
		and inv.backpack.width == 6 and inv.backpack.stacks == [gold] and gold.x == 2 and gold.y == 1,
		"drag the body's backpack onto yours: it comes to you with what's in it")
	_check(corpse.gear["backpack"].stacks == [my_bag] and corpse.pack.stacks.has(my_stuff) and corpse.pack.stacks.size() == my_count
		and corpse.pack.width == int(ItemDB.item(my_bag.id)["grid"][0]), "and yours goes on the body with what was in it")
	loot_ui.quick_move(corpse.gear["backpack"], my_bag)
	_check(inv.equipped("backpack") == my_bag and inv.backpack.stacks.has(my_stuff) and inv.backpack.stacks.size() == my_count and corpse.gear["backpack"].stacks == [their_bag]
		and corpse.pack.stacks == [gold], "shift+click it back: they swap again")
	# With no backpack of your own on: a straight move, contents and all (it used to do nothing).
	var my_pack := inv.backpack
	inv.equipment["backpack"] = null
	inv.backpack = null
	loot_ui.quick_move(corpse.gear["backpack"], their_bag)
	_check(inv.equipped("backpack") == their_bag and inv.backpack.stacks == [gold] and corpse.gear["backpack"].is_empty() and corpse.pack.is_empty(),
		"shift+click a body's full backpack with none on: you wear it, with what's in it")
	inv.equipment["backpack"] = my_bag
	inv.backpack = my_pack
	loot_ui.close()
	corpse.queue_free()
	inv.backpack.remove(my_stuff)   # (the rest of the test expects the kit as it was)
	if not had_bag:
		inv.unequip("backpack")


## The boxes of a pet with faces that flicker: same way round, a face in the same plane facing the same way, overlapping,
## a different colour, and not buried in the rest of it.
func _same_faces(pet: String) -> Array[String]:
	var out: Array[String] = []
	var holder := Node3D.new()
	root.add_child(holder)
	PetLooks.make(holder, pet)
	var boxes := holder.find_children("*", "MeshInstance3D", true, false).filter(func(b: MeshInstance3D) -> bool: return b.is_visible_in_tree() and b.mesh is BoxMesh)
	for i in boxes.size():
		var a: MeshInstance3D = boxes[i]
		var half := (a.mesh as BoxMesh).size * 0.5
		for k in range(i + 1, boxes.size()):
			var b: MeshInstance3D = boxes[k]
			var rel := a.global_transform.affine_inverse() * b.global_transform
			if a.get_parent() != b.get_parent() or not rel.basis.is_equal_approx(Basis.IDENTITY) or _box_colour(a) == _box_colour(b):
				continue
			var other := (b.mesh as BoxMesh).size * 0.5
			for axis in 3:
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				if absf(rel.origin[u]) > half[u] + other[u] - 0.001 or absf(rel.origin[v]) > half[v] + other[v] - 0.001:
					continue
				for side: float in [-1.0, 1.0]:
					if absf(rel.origin[axis] + side * other[axis] - side * half[axis]) < 0.0008 and _seen_face(boxes, a, rel.origin, other, axis, side):
						out.append("%s: %s at %s and %s" % [pet, a.get_parent().name, a.position, b.position])
	holder.free()
	return out


## Is any of the patch where the two faces lie together out in the open (not inside another of the boxes)?
func _seen_face(boxes: Array, a: MeshInstance3D, at: Vector3, other: Vector3, axis: int, side: float) -> bool:
	var half := (a.mesh as BoxMesh).size * 0.5
	var low := (-half).max(at - other)
	var high := half.min(at + other)
	for i in 25:
		var share := Vector3.ONE * 0.5
		share[(axis + 1) % 3] = 0.05 + 0.225 * (i % 5)
		share[(axis + 2) % 3] = 0.05 + 0.225 * (i / 5)
		var spot := low + (high - low) * share
		spot[axis] = side * (half[axis] + 0.001)
		var there := a.global_transform * spot
		if not boxes.any(func(b: MeshInstance3D) -> bool: return b.mesh.get_aabb().has_point(b.global_transform.affine_inverse() * there)):
			return true
	return false


func _box_colour(b: MeshInstance3D) -> Color:
	var m := b.get_active_material(0) as BaseMaterial3D
	return m.albedo_color if m != null else Color.WHITE


## Presses BUY on the purchase card, once it takes presses.
func _confirm_buy(card: PurchaseCard) -> void:
	card._shown_at -= 1000
	(card.find_child("Buy", true, false) as Button).pressed.emit()
	card.close()


## The hideout menu as far as the SHOP needs it.
class ShopStandIn extends Control:
	var purchase := PurchaseCard.new()
