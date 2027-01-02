class_name OwnShadow
extends Node
## Your own sun shadow (0.41.95, owner 2026-12-26: "give the player a shadow as well"). First person has no body to cast one, so
## this keeps the body other players see of you (RemotePlayer: your character, gun and gear, posed from your own state)
## where you stand and draws only its shadow. Looks only: no collision, no sounds, never sent, never on the server.
## Costs nothing while the graphics setting has no sun shadows (Low), and steps aside for the free camera's own stand-in.

const SHADER := preload("res://assets/own_shadow.gdshader")
## How far the shadow's upper body is slid along the sunlight so it doesn't darken your own gun and hands (m; the
## shader), less when something is this near that the shadow must fall on (a held gun reaches GUN_REACH ahead).
const SLIDE := 1.4
const GUN_REACH := 1.0
const BODY_SCENE := preload("res://scenes/remote_player.tscn")
## Tests: make it headless too.
static var headless_too := false

var player: Player
var body: RemotePlayer
var _sun: DirectionalLight3D
var _since_shot := 0.0
var _material := ShaderMaterial.new()
var _slide := 0.0


func _init(owner_player: Player) -> void:
	player = owner_player
	name = "OwnShadow"
	_material.shader = SHADER
	process_priority = 1   # (after the player has moved this frame, so the shadow never trails behind)


## Whether there's anything to draw it for: headless (the server, most tests) has none.
static func wanted() -> bool:
	return headless_too or DisplayServer.get_name() != "headless"


func _ready() -> void:
	_make_body.call_deferred()   # (the raid is still adding its own children)


func _make_body() -> void:
	if not is_inside_tree() or player.get_parent() == null:
		return
	body = BODY_SCENE.instantiate() as RemotePlayer
	body.name = "OwnShadowBody"
	body.quiet = true
	body.collision_layer = 0
	body.collision_mask = 0
	var id := str(Profile.characters.get("selected", "vega"))
	PlayableModels.replace(body, id, Characters.skin_of(Profile.characters, id))
	body.gun_skins = GunSkins.worn(Profile.characters, Characters.owned_skins())
	body.gear = RemotePlayer.gear_of(player)
	# Everything drawn on it, now or later (another gun, a med in the hand, the merged body), is only ever a shadow.
	get_tree().node_added.connect(_on_node_added)
	player.get_parent().add_child(body)
	body.remove_from_group(RemotePlayer.GROUP)
	body.set_process(false)   # (moved from here instead: no online delay)
	body.model.process_priority = 2   # (the merged body copies the pose after it's set)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if is_instance_valid(body):
		body.queue_free()


func _on_node_added(node: Node) -> void:
	var drawn := node as GeometryInstance3D
	if drawn != null and is_instance_valid(body) and body.is_ancestor_of(drawn):
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		drawn.material_override = _material
		drawn.extra_cull_margin = SLIDE   # (drawn away from its own place)


## Whether you cast a shadow right now.
func casting() -> bool:
	if not is_instance_valid(_sun):   # (looked for here: the raid isn't the current scene yet as it's being added)
		var raid := get_tree().current_scene
		_sun = raid.get_node_or_null("Sun") as DirectionalLight3D if raid != null else null
	return is_instance_valid(_sun) and _sun.shadow_enabled and _sun.is_visible_in_tree() and not player.camera_away \
		and not player.extracted and not body.has_fallen()


const RATE := 60.0   # (times a second: posing it every frame is for nothing)
var _owed := 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(body):
		return
	_owed += delta
	if _owed < 1.0 / RATE - 0.001 and Scav.pose_rests:
		return
	delta = _owed
	_owed = 0.0
	var on := casting()
	body.model.visible = on
	if not on:
		return
	body.gear = RemotePlayer.gear_of(player)
	var weapon := player.gun.weapon
	body.gun_parts = [weapon.id, weapon.attachments] if weapon != null else []
	var since := player.gun.since_shot()
	if since < _since_shot:
		body.pose.kick()
	_since_shot = since
	var state := RemotePlayer.capture(player)
	# Where the view is drawn, not the last physics step (Player._smooth_view), or it would shake under you.
	state[0] = player.global_position + player.head.global_basis * player.recoil.position
	body.pose.walk_phase = player.step_phase()
	body.follow(state, delta)
	_slide_past_gun(delta)


## Sets how far the shader slides the upper body: up to the nearest thing the sunlight reaches past you.
func _slide_past_gun(delta: float) -> void:
	var along := -_sun.global_basis.z.normalized()
	var eyes := player.head.global_position
	var want := 0.0
	if not player.is_prone and not player.downed and not player.is_dead:
		var reach := SLIDE + GUN_REACH
		var query := PhysicsRayQueryParameters3D.create(eyes, eyes + along * reach, RemotePlayer.WALL_MASK, [player.get_rid()])
		var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
		want = SLIDE if hit.is_empty() else clampf(eyes.distance_to(hit["position"]) - GUN_REACH, 0.0, SLIDE)
	_slide = move_toward(_slide, want, delta * 6.0)
	_material.set_shader_parameter(&"light_dir", along)
	_material.set_shader_parameter(&"slide", _slide)
	_material.set_shader_parameter(&"feet_y", body.global_position.y)
	_material.set_shader_parameter(&"eyes_y", eyes.y)
