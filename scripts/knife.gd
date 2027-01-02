class_name Knife
extends Node3D
## Quick melee (V). Everyone always has a knife: it isn't an item, so it can't be lost, dropped or sold.
## Works with any gun out; cancels aiming and reloading. Stabbing someone from behind always kills (even armored).
## Lives under the player's camera, next to the Gun.

signal hit_confirmed(killed: bool, headshot: bool)

## Its own sounds (sound polish, owner 2026-12; it used to borrow the gun's swing, hit and kill pings): two swings (fore
## and backhand), a stab into someone, and the blade striking the world (hard on wood, metal and concrete; dull on
## the ground). A kill still gets the quiet kill ping, so you know.
const SWING_SOUNDS: Array[AudioStream] = [preload("res://audio/items/knife_swing1.wav"), preload("res://audio/items/knife_swing2.wav")]
const STAB_SOUND := preload("res://audio/items/knife_stab.wav")
const HIT_HARD_SOUND := preload("res://audio/items/knife_hit_hard.wav")
const HIT_SOFT_SOUND := preload("res://audio/items/knife_hit_soft.wav")
const KILL_SOUND := preload("res://audio/kill.wav")

@export var damage := 45
## A stab in the back: a set amount (0.25.22, owner; it used to be whatever it took to kill, which showed as ~10k on the
## range's dummy). Armor takes its share as with any hit. Online the server uses the same number (Net._knife).
@export var backstab_damage := 100
@export var reach := 2.2
## Seconds from pressing V until the blade connects, and the whole swing (you can't shoot until it ends).
@export var windup := 0.12
@export var swing_time := 0.55
## Enemies within this radius hear the stab (after it lands, so it can't warn the victim).
@export var noise_radius := 4.0

@onready var player: Player = owner
@onready var camera: Camera3D = get_parent()

var _swing_left := 0.0
var _hit_pending := false
## Your right hand with the knife (HandItem.load_hands, 0.40.15), and which way this swing goes (they alternate:
## a forehand slash to the left, then a backhand back to the right).
var _blade: Node3D
var _backhand := false


func _ready() -> void:
	_blade = HandItem.load_hands(["small_R", "ArmR", "item_knife"])
	if _blade == null:
		_blade = Node3D.new()
	add_child(_blade)
	_blade.visible = false


func is_swinging() -> bool:
	return _swing_left > 0.0


## Starts a swing. Returns false if one is already going (or the player can't act).
func swing() -> bool:
	if is_swinging() or not player.hands_free():
		return false
	_swing_left = swing_time
	_hit_pending = true
	_backhand = not _backhand
	_pose_blade(0.0)
	_blade.visible = true
	Effects.sound(get_tree().current_scene, SWING_SOUNDS[1 if _backhand else 0], -6.0, 0.08)
	return true


func _process(delta: float) -> void:
	if not is_swinging():
		return
	_swing_left -= delta
	if _hit_pending and _swing_left <= swing_time - windup:
		_hit_pending = false
		# Dying, getting downed, extracting or starting to heal during the windup cancels the stab.
		if player.hands_free():
			_strike()
	_pose_blade(1.0 - _swing_left / swing_time)
	if _swing_left <= 0.0:
		_blade.visible = false


## The slash (0.40.15): the hand comes up on one side with the blade cocked back, sweeps across the middle of the
## screen (the blade connects as it crosses) and drops away on the other. t = 0..1 of the swing.
func _pose_blade(t: float) -> void:
	pose_swing(_blade, t, _backhand)


## Poses knife hands `hands` (HandItem.load_hands) at `t` of a swing; `backhand`: right to left mirrored. Public so
## tools/hand_anim_view.gd can render it.
static func pose_swing(hands: Node3D, t: float, backhand: bool) -> void:
	if hands.get_node_or_null("small_R") == null:
		return
	var s := -1.0 if backhand else 1.0
	# Where the hand is, which way the blade points and which way its edge faces (camera frame), along the swing.
	var at := HandItem.track([[0.0, Vector3(0.3 * s, -0.3, -0.24)], [0.18, Vector3(0.24 * s, -0.02, -0.36)],
		[0.42, Vector3(-0.06 * s, -0.08, -0.42)], [0.65, Vector3(-0.22 * s, -0.17, -0.36)], [1.0, Vector3(-0.14 * s, -0.55, -0.24)]], t)
	var blade := HandItem.track([[0.0, Vector3(0.2 * s, 1.0, 0.2)], [0.18, Vector3(0.35 * s, 0.9, -0.3)],
		[0.42, Vector3(-0.6 * s, 0.5, -0.6)], [0.65, Vector3(-0.9 * s, 0.0, -0.4)], [1.0, Vector3(-0.6 * s, -0.5, -0.3)]], t)
	var edge := Vector3(-s, -0.4, 0.0)
	var y := blade.normalized()
	var z := -(edge - y * edge.dot(y)).normalized()
	var x := y.cross(z)
	var grip := Transform3D(Basis(x, y, x.cross(y)), at)
	var elbow := HandItem.ELBOW_R.lerp(Vector3(0.02, -0.45, 0.04), clampf(t * 2.0 - 0.3, 0.0, 1.0) if not backhand else 0.2)
	HandItem.place(hands, "small_R", grip, elbow)
	HandItem.place(hands, "item_knife", grip)


func _strike() -> void:
	var smashed := _smash_window()
	if Network.main.in_online_raid():
		# Online, the server decides what the blade reached (hit marker and sounds come when it confirms).
		Network.main.send_knife(camera.global_position, -camera.global_basis.z)
		if not smashed:
			_strike_world()   # (looks and sound only; the server judges hits on people)
		return
	var target := _find_target()
	if target.is_empty():
		if not smashed:
			_strike_world()
		return
	var health: Health = target.health
	var victim: Node3D = target.node
	var backstab := _is_behind(victim)
	var amount := backstab_damage if backstab else damage
	var dealt := health.take_damage(amount, player.global_position)
	RaidScope.call_all(self, &"enemies", &"hear_noise", [player.global_position, noise_radius])
	player.on_hit_landed(health, target.position, target.normal, dealt, backstab, "knife")
	Effects.sound(get_tree().current_scene, STAB_SOUND, -3.0, 0.08)
	if health.is_dead:
		Effects.sound(get_tree().current_scene, KILL_SOUND, -6.0, 0.0)
	hit_confirmed.emit(health.is_dead, false)


## A window in front of the blade smashes (owner, 2026-12-25), with the same small fan as a stab. Never through a
## wall, a shut door or a person: each ray only breaks glass that is the first thing it meets.
func _smash_window() -> bool:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var forward := -camera.global_basis.z
	for angle in [0.0, 0.25, -0.25]:
		var dir := forward.rotated(camera.global_basis.y, angle)
		var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1 | 4 | Door.LAYER | BoxMap.WINDOW_LAYER,
			[player.get_rid()])
		var hit := space.intersect_ray(query)
		# (The layer first: break_window_at counts the shape, which only means a pane on the glass body.)
		var body := hit.get("collider") as CollisionObject3D
		if body != null and body.collision_layer == BoxMap.WINDOW_LAYER and BoxMap.break_window_at(body, hit["shape"]) >= 0:
			return true
	return false


## The blade meets the world, not a person (sound polish): a strike and a few sparks (or dust, or a splash).
## Returns what it hit: "hard", "soft", "water" or "" (nothing in reach, or a person).
func _strike_world() -> String:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * reach, 1, [player.get_rid()])
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty() or Health.of(result.collider) != null:
		return ""
	var world := get_tree().current_scene
	var pos: Vector3 = result.position
	var normal: Vector3 = result.normal
	var surface := BoxMap.SURFACE_GROUND
	for map in RaidScope.nodes(world, &"box_maps"):
		surface = (map as BoxMap).surface_hit(pos - normal * 0.05)
		if surface != BoxMap.SURFACE_GROUND:
			break
	if surface == BoxMap.SURFACE_WATER:
		Effects.sound_at(world, WorldSounds.impact_sound(surface), pos, -8.0, 0.1, 1.2, 3.0, 20.0)
		Effects.water_splash(world, pos)
		return "water"
	var hard := surface != BoxMap.SURFACE_GROUND
	Effects.sound_at(world, HIT_HARD_SOUND if hard else HIT_SOFT_SOUND, pos, -5.0, 0.08, 1.0, 3.0, 20.0)
	Effects.impact(world, pos, normal, Color(1.0, 0.85, 0.45) if hard else Color(0.55, 0.48, 0.38), 5 if hard else 4)
	return "hard" if hard else "soft"


## A few rays in a small fan, so the knife is a bit forgiving. Returns {node, health, position, normal} or {}.
func _find_target() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var forward := -camera.global_basis.z
	for angle in [0.0, 0.25, -0.25]:
		var dir := forward.rotated(camera.global_basis.y, angle)
		var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1 | 4 | Door.LAYER, [player.get_rid()])
		var result := space.intersect_ray(query)
		if result.is_empty():
			continue
		var health := Health.of(result.collider)
		if health != null and not health.is_dead:
			return {"node": result.collider, "health": health, "position": result.position, "normal": result.normal}
	return {}


## True if the player is behind the victim (the victim is facing away).
func _is_behind(victim: Node3D) -> bool:
	var to_player := player.global_position - victim.global_position
	to_player.y = 0.0
	var facing := -victim.global_basis.z
	facing.y = 0.0
	return facing.normalized().dot(to_player.normalized()) < -0.3
