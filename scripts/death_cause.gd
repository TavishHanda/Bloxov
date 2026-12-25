class_name DeathCause
extends RefCounted
## What last hurt the player, for the end screen (0.41.33): who, their gun and how far away they were. Worked out on this
## screen from where the hit came from, so it works the same offline and online. A player is named as in the kill feed (a
## teammate by name, anyone else by the raid's call sign).

## Whoever stands within this of where a hit came from did it, metres (online bodies are drawn a moment behind).
const NEAR := 2.5
## A hit longer ago than this didn't kill you, seconds (being downed lasts up to 30).
const MEMORY := 45.0

var player: Player
var _who := ""
var _gun := ""
var _metres := 0.0
var _at := -1000.0


func _init(owner_player: Player) -> void:
	player = owner_player
	player.health.damaged.connect(_on_hurt)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _on_hurt(_amount: int, from: Vector3) -> void:
	_at = _now()
	_gun = ""
	_metres = from.distance_to(player.global_position)
	if _metres < 0.05:
		_who = "a fall"
		return
	_who = "an explosion"
	var best := NEAR
	for body: Node in RaidScope.nodes(player, &"enemies") + RaidScope.nodes(player, RemotePlayer.GROUP):
		var at := (body as Node3D).global_position.distance_to(from)
		if at >= best:
			continue
		best = at
		if body is RemotePlayer:
			_who = NameFilter.clean((body as RemotePlayer).player_name, "PMC")
			var flags := int((body as RemotePlayer).shown[4]) if (body as RemotePlayer).shown.size() > 4 else 0
			_gun = AILoadouts.NET_GUNS[Hitbox.gun_of(flags)] if Hitbox.gun_of(flags) < AILoadouts.NET_GUNS.size() else ""
		else:
			_who = KillNames.of_ai(body)
			_gun = String(body.get("carried_gun")) if body.get("carried_gun") != null else ""


## "Killed by Raider, Reaper, 43 m away." ("" when nothing hurt you lately.)
func text() -> String:
	if _who == "" or _now() - _at > MEMORY:
		return ""
	if _who in ["a fall", "an explosion"]:
		return "Killed by %s." % _who
	var parts: PackedStringArray = [_who]
	if ItemDB.ITEMS.has(_gun):
		parts.append(ItemDB.display_name(_gun))
	parts.append("%d m away" % maxi(roundi(_metres), 1))
	return "Killed by %s." % ", ".join(parts)
