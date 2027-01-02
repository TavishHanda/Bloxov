extends CharacterBody3D
## The player's settings and shared state, plus questions other scripts ask about it (healing? sprinting? where are
## its eyes?). The player is one object built from a chain of scripts (split up in 0.14.6, no behaviour change):
## player_base.gd -> player_movement.gd (stance, ladders, vaulting, lean, stamina, footsteps, camera motion) ->
## player.gd (class Player: input, the per-frame update, items and the hotbar, damage, online).

@export_group("Movement")
## Meters per second. For reference, a real jog is ~3, a run ~5. 0.25.30 (owner: "moves too fast"): about 8% slower
## (were 3.4 and 5.6), still a little quicker than scavs (3.35 since 0.24.2).
@export var walk_speed := 3.1
## Sprint only works moving forward, and lowers your gun.
@export var sprint_speed := 5.15
## Speed multipliers when walking backwards / sideways.
@export var backward_multiplier := 0.7
@export var strafe_multiplier := 0.85
## How fast you speed up and slow down on the ground (m/s per second). Lower = heavier.
@export var ground_acceleration := 16.0
@export var ground_deceleration := 20.0
## How much you can steer in the air (m/s per second). Low = jumps commit you.
@export var air_control := 2.5
## About 0.8 m high (0.40.31, owner: "shouldn't be able to just fully jump on cars": a car's bonnet is 0.86 m; vaulting
## gets you over and onto things now). 0.18.3 to 0.40: 4.4, about 1 m.
@export var jump_velocity := 3.96
## Seconds after landing before the next jump (0.40.31: 0.45 from takeoff until then, which ate quick re-jumps).
@export var jump_cooldown := 0.25
## Gravity is this much stronger on the way down (0.40.31, owner: jumping felt "clunky"): less floaty, same height.
@export var fall_gravity_multiplier := 1.35
## Landing from a jump or fall slows you briefly.
@export var landing_slowdown_time := 0.3
## Fall damage (0.13.3): drops up to this high (meters) are free; past it, `fall_damage_per_meter` each extra meter.
## About: a one-storey roof (2.75 m) is free, a two-storey roof (5.5 m) costs ~24, 12 m kills. Armor doesn't help.
@export var safe_fall_height := 3.5
@export var fall_damage_per_meter := 12.0
@export var landing_slowdown := 0.5
## Speed multiplier while fully aimed down sights.
@export var ads_move_multiplier := 0.7

@export_group("Vault")
## Space while moving into low cover vaults over it or climbs onto it (0.13.0; heights etc. in `Vault`).
## Up to this (chest high), you climb onto ledges and wide tops.
@export var mantle_max_height := Vault.MANTLE_HEIGHT
## How far in front of you (past your body) cover counts.
@export var vault_reach := 0.9
## Sprinting, cover this much further away still counts (you're further off when you press Space).
@export var vault_sprint_reach := 0.2
## Seconds to vault over (walking in; sprinting in, sprint_vault_time) / climb onto something (0.40.31: 0.7 until then).
@export var vault_time := 0.45
@export var sprint_vault_time := 0.35
@export var mantle_time := 0.55
@export var vault_noise := 12.0

@export_group("Ladders")
## Meters per second up a ladder (0.13.5; 2.2 until 0.32.1, owner: "a little too slow").
@export var climb_speed := 2.8
## And down one (0.41.24, owner: "you go down ladders way too fast... shoot someone going down a ladder").
@export var climb_down_speed := 1.8
## Sliding down one, holding sprint (0.32.1; 5.0 until 0.41.24).
@export var slide_speed := 3.0

@export_group("Prone")
## Z (0.13.6): lie down. Slow crawl, very quiet, hard to hit, steadiest aim. Z or Space gets you up, C to a crouch.
@export var prone_speed := 1.0
@export var prone_height := 0.8
@export var prone_eye_height := 0.4

@export_group("Crouch")
## C toggles crouch. Slower, quieter, smaller, steadier aim.
@export var crouch_speed := 2.2
## Paddling in deep water (0.33.6, owner: slow).
@export var swim_speed := 1.6
## Wading through water (the creek, 0.11.20; owner): this fraction of the speed, and no sprinting.
@export var wade_multiplier := 0.6
## Pushing through a bush (0.18.3, owner: every bush walk-through, but slower): this fraction of the speed.
@export var bush_multiplier := 0.7
@export var stand_height := 1.8
@export var crouch_height := 1.2
@export var stand_eye_height := 1.6
@export var crouch_eye_height := 1.0

@export_group("Stamina")
@export var max_stamina := 100.0
## Per second while sprinting. 100 / 12 = about 8 seconds of sprint.
@export var sprint_drain := 12.0
@export var jump_cost := 12.0
@export var stamina_regen := 16.0
## Seconds after sprinting/jumping before stamina starts coming back.
@export var stamina_regen_delay := 1.0
## ...and this many times as fast while you stand still (0.43.17, owner, playtest: it came back slowly).
@export var still_regen := 1.5
## Run out completely and you can't sprint again until stamina is back to this.
@export var exhausted_recover_at := 25.0

@export_group("Footsteps")
## Meters per step you see and hear: the camera dip, the gun's swing and your own footstep all run on this
## (PlayerMovement.step_phase). 0.41.104, owner: the sound ran twice as fast as the gun, "like you're running so fast".
@export var walk_step := 1.9
@export var sprint_step := 2.35
@export var crouch_step := 1.6
@export var prone_step := 1.0
## Meters between the footsteps others and the AI pick up (not the ones you hear yourself).
@export var walk_stride := 1.5
@export var sprint_stride := 1.9
@export var crouch_stride := 1.1
@export var prone_stride := 1.0
## How far away enemies hear each step (meters). 0 = silent. (0.12.30, owner: AI didn't hear him walking right past
## them: walk 7, sprint 15, crouch silent before. Crouching is still nearly silent: only right next to them.)
## 0.30.4 (owner: sprinting should carry farther, walking and crouching less, prone least): sprint 28, walk 10,
## crouch 1.5, prone 0.6. Sprint stays under the alarm's 30 m (scav_senses.gd), so a step alone doesn't start it.
@export var walk_noise := 10.0
@export var sprint_noise := 28.0
@export var crouch_noise := 1.5
@export var prone_noise := 0.6
@export var landing_noise := 10.0

@export_group("Lean")
## Q/E: the head shifts sideways and tilts to peek around corners. Can't sprint while leaning; walk slower.
## The body (hitbox) stays put, so peeking only exposes what the camera can see past.
@export var lean_distance := 0.35
@export var lean_angle_deg := 12.0
@export var lean_speed := 8.0
@export var lean_move_multiplier := 0.6

@export_group("Camera")
@export var mouse_sensitivity := 0.0025
@export var base_fov := 80.0
## Extra field of view while sprinting, for a sense of speed.
@export var sprint_fov_boost := 6.0
## Head bob strength (meters) when walking / sprinting.
@export var walk_bob := 0.03
@export var sprint_bob := 0.055
## Camera lean when strafing (degrees).
@export var strafe_tilt := 1.5

@export_group("Recoil")
## How quickly the quick visual kick (and flinch from getting shot) settles.
@export var recoil_recovery := 9.0
## After you stop firing, the recoil you didn't pull down against returns at this rate (per second, smoothed).
@export var recoil_return_speed := 7.0
## Seconds after the last shot before recoil starts returning.
@export var recoil_return_delay := 0.12
## Getting shot kicks your aim this far (degrees, at 25 damage; scales with damage).
@export var flinch_deg := 2.2

@export_group("Downed")
## In a squad, 0 HP knocks you down instead of killing you (owner, 0.9.2): you crawl at this fraction of walk speed
## and can't shoot, heal, loot or extract until a teammate revives you (back up at `revive_health`).
@export var crawl_multiplier := 0.25
@export var downed_eye_height := 0.45
@export var revive_health := 30

@export_group("Other")
## A lone mouse move bigger than this (in pixels, in one event) and far bigger than the one before is treated
## as a glitch and ignored (a Chrome bug sometimes reports a huge bogus jump). See is_mouse_spike().
@export var max_mouse_delta := 200.0
## Falling below this height respawns the player. A map that goes deeper sets its own (`kill_height` metadata on the
## map scene, 0.35.16: Riptide's lab was at -22 and -28, so walking down into it put you back at your spawn; owner:
## "everytime my friend would get low enough to get to the lab he would teleport up").
@export var kill_height := -20.0
var _map_kill_height := NAN

@onready var head: Node3D = $Head
@onready var body_shape: CollisionShape3D = $CollisionShape3D
@onready var recoil: Node3D = $Head/Recoil
@onready var camera: Camera3D = $Head/Recoil/Camera3D
@onready var gun: Gun = $Head/Recoil/Camera3D/Gun
@onready var knife: Knife = $Head/Recoil/Camera3D/Knife
@onready var health: Health = $Health
@onready var inventory: Inventory = $Inventory
@onready var interactor: Interactor = $Interactor

var is_dead := false
## True once the player has extracted (raid over, controls off).
var extracted := false
## Knocked down at 0 HP with a teammate around (see Health). On a proxy, from the player's state flags.
var downed := false

## Seconds left on the current heal, and the item being used.
var heal_time_left := 0.0
var _heal_item := ""
var _sprinting := false
## The free camera has the view (FreeCam, 0.31.12): we stand still, take no input, can't shoot or loot.
var camera_away := false
## -1 = fully leaning left, 1 = right (smoothed). _lean_toggled is the held direction in tap-to-toggle mode.
var lean := 0.0
## While vaulting: the path (start, over the top, end), time into it and how long it takes; empty = not vaulting.
var _vault_path := PackedVector3Array()
var _climbing: Ladder = null
## The deep water we're in (SwimZone, 0.33.6) and whether we're swimming in it now.
var _swim_zones: Array[SwimZone] = []
var _swimming := false
## The water's surface while swimming (world Y), to keep the eyes above it.
var _swim_surface := -INF


func controls_locked() -> bool:
	return is_dead or extracted


## Keys and touches move and turn us (not dead or out, and the free camera isn't flying about instead).
func takes_input() -> bool:
	return not controls_locked() and not camera_away


## Dead, out, or downed: scavs leave you alone (owner, 0.9.2) and you can't extract.
func out_of_fight() -> bool:
	return controls_locked() or downed


## Free to shoot, swing, heal or loot: not dead/out, downed, healing or reviving someone.
func hands_free() -> bool:
	return (not out_of_fight() and not camera_away and not is_healing() and not interactor.is_reviving() and not is_vaulting()
		and not is_climbing() and not is_swimming())


## Online: is a teammate up (alive, not downed, still in the raid) who could revive us?
func teammate_can_revive() -> bool:
	if not Network.main.in_online_raid():
		return false
	for peer in Network.main.teammates:
		var state: Array = Network.main.states.get(peer, [])
		if not state.is_empty() and int(state[4]) & (Hitbox.FLAG_DEAD | Hitbox.FLAG_EXTRACTED | Hitbox.FLAG_DOWNED) == 0:
			return true
	return false


func is_healing() -> bool:
	return heal_time_left > 0.0


## Healing, but with an energy drink.
func is_drinking() -> bool:
	return is_healing() and ItemDB.kind(_heal_item) == "drink"


## True while actually sprinting (holding Shift, moving forward, on the ground).
func is_sprinting() -> bool:
	return _sprinting


## Height of the player's eyes / chest above their feet (lower when crouched). Used by enemies to aim.
func eye_height() -> float:
	return head.position.y


## Where the player's eyes actually are (includes leaning). Enemies check line of sight to this.
## How far ahead of the player's middle the eyes are lying prone: in the lying body's head (Hitbox.PRONE_PARTS).
static func prone_eye_z() -> float:
	return (Hitbox.PRONE_PARTS[0][0] as Vector3).z


func eye_position() -> Vector3:
	return head.global_position


func chest_height() -> float:
	return (body_shape.shape as CapsuleShape3D).height * 0.65


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_climbing() -> bool:
	return _climbing != null


## Afloat in deep water (SwimZone): no hands for anything until you're up a ladder.
func is_swimming() -> bool:
	return _swimming


func is_vaulting() -> bool:
	return not _vault_path.is_empty()


func is_leaning() -> bool:
	return absf(lean) > 0.1


func _ceiling_blocked(height := stand_height) -> bool:
	var from := global_position + Vector3(0, 0.2, 0)
	var to := global_position + Vector3(0, height + 0.05, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
