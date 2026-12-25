## Enemies come at a player one at a time (0.41.30, owner: "if you get pushed by like 3 people back to back to back, it
## seems too trash of a mechanic"; the timing was left to us). Before, everyone in range walked in at once: the second
## one reached you about 1.5 s after the first.
class_name PushTurns
extends RefCounted
## One turn per player: whoever has it may chase, rush or go round the corner after them; the rest shoot from where
## they are, sidestep, use close cover or flank. The turn ends when its owner dies, gives up or hides, and the next one
## can take it GAP seconds later: long enough to reload or patch up, too short to be left alone. Its last owner may go on
## without the wait, so a lone enemy fights as it always did. Bosses don't take turns.
## One ledger per raid (kept on the raid's viewport, as FightBudget's: the server runs several raids at once).

const GAP := Vector2(4.0, 6.0)
## Someone with the turn keeps it this long at most while others want it (seconds).
const LONGEST := 15.0
## Not heard from for this long: its push is over.
const LAPSE := 0.5
const _META := &"push_turns"


## Whether `who` could come at `target` now (asks only, takes nothing).
static func free_for(who: Node3D, target: Node3D) -> bool:
	var turn := _turn(who, target)
	if turn.is_empty() or int(turn["who"]) == who.get_instance_id():
		return true
	var ended: float = turn["last"]
	if _now() - ended < LAPSE:   # (still at it)
		return _now() - float(turn["since"]) > LONGEST
	return _now() - ended >= float(turn["gap"])


## `who` is coming at `target`: call it every frame of the push.
static func take(who: Node3D, target: Node3D) -> void:
	var turns: Dictionary = who.get_viewport().get_meta(_META, {})
	var turn := _turn(who, target)
	if turn.is_empty() or int(turn["who"]) != who.get_instance_id():
		turn = {"who": who.get_instance_id(), "since": _now(), "gap": randf_range(GAP.x, GAP.y)}
	elif _now() - float(turn["last"]) >= LAPSE:
		turn["since"] = _now()   # (a new push of its own)
	turn["last"] = _now()
	turns[target.get_instance_id()] = turn
	who.get_viewport().set_meta(_META, turns)


## Forgets every turn in `node`'s raid (tests).
static func reset(node: Node) -> void:
	node.get_viewport().set_meta(_META, {})


static func _turn(who: Node3D, target: Node3D) -> Dictionary:
	return who.get_viewport().get_meta(_META, {}).get(target.get_instance_id(), {})


## Game time (physics frames), so headless tests at --fixed-fps agree with real play.
static func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
