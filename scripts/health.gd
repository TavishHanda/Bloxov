class_name Health
extends Node
## Health component. Add as a child named "Health" to anything that can be damaged
## (the gun and knife look for a child with that name via Health.of, like GetComponent in Unity).
##
## Downed (0.9.2): when `can_go_down` says so (a player with a teammate who can revive them), reaching 0 HP knocks
## you down instead of killing you. Down, a second bar (`down_hp`, 100) drains to 0 over `bleed_out_time`, hits
## take from it too, and at 0 you die (owner, 0.9.2). `revive()` stands you back up.

signal damaged(amount: int, source_position: Vector3)
## A hit armor applies to, with its damage before armor (0.14.0: armor wears from it) and whether it was on the head
## (0.14.2: the helmet takes those).
signal armor_hit(amount: int, head: bool)
signal died
signal downed
signal revived

## The downed bar starts here (owner: a bar from 100 to 0).
const DOWN_HP := 100.0

@export var max_health := 100
## Incoming damage is multiplied by this (armor lowers it). Always deals at least 1.
@export var damage_multiplier := 1.0
## The same for hits on the head (a helmet lowers it, 0.14.2).
@export var head_multiplier := 1.0
## Seconds the downed bar takes to drain on its own (owner: 30 s).
@export var bleed_out_time := 30.0

var current: int
var is_dead := false
var is_downed := false
## The downed bar (DOWN_HP to 0) while downed.
var down_hp := 0.0
## Asked when health reaches 0: true = go down instead of dying. Unset = always die (solo, scavs).
var can_go_down := Callable()
## Whether the last hit was on the head (the server passes it on with a proxy's hits).
var last_hit_head := false


func _ready() -> void:
	current = max_health


## The "Health" child of a node (null if it has none, or isn't a node).
static func of(target: Object) -> Health:
	if target is Node:
		return (target as Node).get_node_or_null("Health") as Health
	return null


## Returns the damage actually dealt (after armor), 0 if none. While downed it comes off the downed bar.
## `ignore_armor`: damage armor doesn't stop (falls). `head`: a hit on the head (the helmet applies, not the armor).
## `head_part` (0.40.63, owner): how much of `amount` hit the head, for a shotgun blast that hit both: that part goes
## through the helmet and the rest through the armor. -1 = all of it, as for any single bullet.
func take_damage(amount: int, source_position := Vector3.ZERO, ignore_armor := false, head := false, head_part := -1) -> int:
	if is_dead or amount <= 0:
		return 0
	last_hit_head = head
	if not ignore_armor:
		# (the gear as it was when hit; the wear counts from the next hit)
		if head and head_part >= 0 and head_part < amount:
			var body_part := amount - head_part
			var through := head_part * head_multiplier + body_part * damage_multiplier
			if head_part > 0:
				armor_hit.emit(head_part, true)
			armor_hit.emit(body_part, false)
			amount = maxi(roundi(through), 1)
		else:
			var multiplier := head_multiplier if head else damage_multiplier
			armor_hit.emit(amount, head)
			amount = maxi(roundi(amount * multiplier), 1)
	if is_downed:
		down_hp = maxf(down_hp - amount, 0.0)
		damaged.emit(amount, source_position)
		if down_hp <= 0.0:
			kill()
		return amount
	current = maxi(current - amount, 0)
	damaged.emit(amount, source_position)
	if current == 0:
		if can_go_down.is_valid() and can_go_down.call():
			is_downed = true
			down_hp = DOWN_HP
			downed.emit()
		else:
			kill()
	return amount


## Downed: the bar drains on its own (call every frame).
func bleed(delta: float) -> void:
	if not is_downed or is_dead:
		return
	down_hp = maxf(down_hp - DOWN_HP / maxf(bleed_out_time, 0.01) * delta, 0.0)
	if down_hp <= 0.0:
		kill()


## Back up from downed with `hp` health.
func revive(hp: int) -> void:
	if not is_downed or is_dead:
		return
	is_downed = false
	down_hp = 0.0
	current = clampi(hp, 1, max_health)
	revived.emit()


## Dead now, whatever's left (out of time, bled out, no one left to revive you).
func kill() -> void:
	if is_dead:
		return
	current = 0
	is_downed = false
	down_hp = 0.0
	is_dead = true
	died.emit()


func heal(amount: int) -> void:
	if is_dead or is_downed:
		return
	current = mini(current + amount, max_health)
