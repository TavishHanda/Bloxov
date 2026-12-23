class_name Grenade
extends Node3D
## A thrown frag grenade (0.14.5): flies, bounces off the world, and goes off when its fuse runs out.
## The blast hurts everyone in `radius` it has a clear line to (players, you included, and AI), through their armor,
## most in the middle; AI hear it from far away.
## Online the server's copy does the damage (in its RaidWorld, hits on players go to their games like any other);
## the copies on players' screens only show it (`deals_damage` false). Plain motion with rays, not a physics body,
## so every copy flies the same way.

const EXPLOSION_SOUND := preload("res://audio/explosion.wav")
const GRAVITY := 18.0
const BOUNCE := 0.35

## Seconds from the throw to the blast.
@export var fuse := 3.0
## Full damage within `core` meters, falling evenly to 0 at `radius` (0.14.18, owner: 80 on a direct hit).
@export var damage := 80
@export var core := 0.0
@export var radius := 7.0
## AI within this many meters hear the blast.
@export var noise_radius := 60.0

## The nearest AI within radius x WARN_REACH shouts a warning this long before the blast (Sound update 0.20.4).
const WARN_AT := 1.6
const WARN_REACH := 1.6

var velocity := Vector3.ZERO
var deals_damage := true
var exploded := false
var _resting := false


const OLIVE := Color(0.25, 0.32, 0.18)
const METAL := Color(0.62, 0.64, 0.68)


## A small blocky frag in the same parts as the one in your hand (make_hands.py's item_grenade), about 1.6x: a body
## with a band round the middle, a fuze on top, the lever down one side and the pin ring.
func _ready() -> void:
	_box(Vector3.ZERO, Vector3(0.106, 0.134, 0.106), OLIVE)
	_box(Vector3(0, 0.0, 0), Vector3(0.116, 0.02, 0.116), OLIVE.darkened(0.35))   # the band
	_box(Vector3(0, 0.08, 0), Vector3(0.054, 0.03, 0.054), METAL)                 # fuze
	_box(Vector3(0.038, 0.064, 0), Vector3(0.03, 0.02, 0.02), METAL)
	_box(Vector3(0.06, 0.02, 0), Vector3(0.014, 0.1, 0.024), METAL)               # lever (spoon)
	_box(Vector3(-0.03, 0.098, 0), Vector3(0.05, 0.008, 0.008), METAL)            # the pin
	_box(Vector3(-0.058, 0.098, 0), Vector3(0.012, 0.03, 0.03), METAL)            # and its ring


func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = Effects.unshaded(color)
	mesh.mesh = box
	mesh.position = at
	add_child(mesh)


## A short bright flash of light that dies away (looks only; never on the game server).
func _flash(world: Node, at: Vector3) -> void:
	if not Reacts.wanted(self) or world == null or not world.is_inside_tree():
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.5)
	light.light_energy = 10.0
	light.omni_range = radius * 1.8
	light.shadow_enabled = false
	world.add_child(light)
	light.global_position = at + Vector3(0, 0.6, 0)
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(light.queue_free)


## Called with an AI's scene name and the AI itself when this grenade kills it (quests, the kill feed for AI PMCs).
var on_kill := Callable()
## Called with each player or AI just before this grenade hurts it (the server: who to credit if it dies of it).
var on_hurt := Callable()
## The AI that threw it (Bloxov, 0.40.60): an AI it hurts knows who to blame. null = a player's.
var thrower: Node3D = null


## Where a grenade leaves `body`'s hand: `at`, or just short of what's between the eyes and there (hitbox sweep,
## 2026-12-23: thrown with your nose to a wall it started inside the wall, and its blast reached nobody).
static func hand_point(body: CollisionObject3D, eyes: Vector3, at: Vector3) -> Vector3:
	var hit := body.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(eyes, at, 1, [body.get_rid()]))
	return at if hit.is_empty() else (hit.position as Vector3) - (at - eyes).normalized() * 0.1


## Throws a grenade into `world` from `from` at `vel`.
static func spawn(world: Node, from: Vector3, vel: Vector3, real := true) -> Grenade:
	var grenade := Grenade.new()
	grenade.velocity = vel
	grenade.deals_damage = real
	world.add_child(grenade)
	grenade.global_position = from
	return grenade


func _physics_process(delta: float) -> void:
	if exploded:
		return
	fuse -= delta
	if fuse <= 0.0:
		explode()
		return
	if deals_damage and fuse <= WARN_AT and fuse + delta > WARN_AT:
		_warn()
	if _resting:
		return
	velocity.y -= GRAVITY * delta
	var step := velocity * delta
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + step, 1))
	# Window panes on the way smash and it flies on (owner, 2026-12-23). Every copy flies the same way and breaks its own
	# game's pane; the server's tells the raid, so nothing's reported from here.
	BoxMap.break_window_along(self, global_position, global_position + step if hit.is_empty() else hit.position, false)
	if hit.is_empty():
		global_position += step
		rotate_x(delta * 9.0)
		return
	var normal: Vector3 = hit.normal
	global_position = (hit.position as Vector3) + normal * 0.08
	# A clunk as it lands and bounces (0.31.14, owner), softer as it slows; not once it's barely moving.
	var speed := velocity.length()
	if speed > 1.5:
		WorldSounds.at_soft(get_parent(), WorldSounds.GRENADE_BOUNCE, global_position,
			WorldSounds.BOUNCE_DB - clampf((8.0 - speed) * 1.2, 0.0, 8.0), WorldSounds.BOUNCE_RANGE)
	if deals_damage:
		_tell_ai()
	velocity = velocity.bounce(normal) * BOUNCE
	if normal.y > 0.7 and velocity.length() < 1.2:
		velocity = Vector3.ZERO
		_resting = true


func explode() -> void:
	if exploded:
		return
	exploded = true
	var world := get_parent()
	var at := global_position
	_flash(world, at)
	Effects.burst(world, at + Vector3(0, 0.3, 0), Color(1.0, 0.6, 0.2))
	Effects.burst(world, at + Vector3(0, 0.4, 0), Color(1.0, 0.92, 0.6))   # (a brighter, hotter puff)
	Effects.burst(world, at + Vector3(0, 0.5, 0), Color(0.35, 0.33, 0.3))
	Effects.sound_at(world, EXPLOSION_SOUND, at, 6.0, 0.05, 1.0, 14.0, 150.0)
	Reacts.blast(world, at, radius)   # (0.22.0: lamps swing, cans fly; looks only)
	for node in RaidScope.nodes(self, &"player"):
		# A shake for anyone close (only the local player's camera has one that shows).
		if node.has_method("add_shake") and (node as Node3D).global_position.distance_to(at) < radius * 2.0:
			node.add_shake(clampf(1.0 - (node as Node3D).global_position.distance_to(at) / (radius * 2.0), 0.0, 1.0) * 0.8)
	if deals_damage:
		_hurt_around(at)
		RaidScope.call_all(self, &"enemies", &"hear_noise", [at, noise_radius])
	queue_free()


## Landed or bounced (0.41.3, owner): AI in its reach with nothing in between get away from it.
func _tell_ai() -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.3, 0)
	for node in RaidScope.nodes(self, &"enemies"):
		if not node.has_method(&"notice_grenade"):
			continue
		var middle := (node as Node3D).global_position + Vector3(0, 0.9, 0)
		if middle.distance_to(from) < radius + 1.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(from, middle, 1)).is_empty():
			node.call(&"notice_grenade", self)


func _warn() -> void:
	var nearest: Node3D = null
	var best := radius * WARN_REACH
	for node in RaidScope.nodes(self, &"enemies"):
		var d := (node as Node3D).global_position.distance_to(global_position)
		if d < best and node.has_method(&"_chatter") and not (node.get(&"health") as Health).is_dead:
			best = d
			nearest = node
	if nearest != null:
		nearest.call(&"_chatter", "grenade")


## Damage for something `distance` meters from the blast.
func damage_at(distance: float) -> int:
	if distance >= radius:
		return 0
	return roundi(damage * clampf((radius - distance) / (radius - core), 0.0, 1.0))


func _hurt_around(at: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var targets: Array[Node] = RaidScope.nodes(self, &"player") + RaidScope.nodes(self, &"enemies")
	for node in targets:
		var target := node as Node3D
		var health := Health.of(target)
		if target == null or health == null or health.is_dead or target.get(&"extracted") == true:
			continue   # (nor someone who's already out: they died on their own end screen)
		var middle := target.global_position + Vector3(0, 0.9, 0)
		var amount := damage_at(middle.distance_to(at))
		if amount <= 0:
			continue
		# Walls (and floors) between it and the blast stop it.
		var from := at + Vector3(0, 0.3, 0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, middle, 1)).is_empty():
			continue
		# (asked before the hit: a dying AI leaves the group at once, 0.36.2, so the check after it never passed)
		var is_enemy := target.is_in_group(&"enemies")
		if on_hurt.is_valid():
			on_hurt.call(target)
		if is_enemy and is_instance_valid(thrower) and target != thrower and target.has_method(&"take_hit_from"):
			target.call(&"take_hit_from", thrower, amount, false)
		else:
			health.take_damage(amount, at)
		# (an AI it killed counts for the thrower's grenade quests, 0.31.15)
		if health.is_dead and on_kill.is_valid() and is_enemy and target.scene_file_path != "":
			on_kill.call(target.scene_file_path.get_file().get_basename(), target)
