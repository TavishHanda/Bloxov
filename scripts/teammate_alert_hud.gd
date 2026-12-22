class_name TeammateAlertHUD
extends Control
## Teammate down (0.40.7, owner OK'd from the unfinished-parts list; in the backlog since 0.9): when a teammate goes
## down online, a red plate under the raid timer says "BRAVO IS DOWN" with a warning beep, for a few seconds. Their
## name tag already turns red and shows through walls (WorldLabelsHUD), so you can find them. Names go through
## NameFilter. Reads the teammates' states the server sends (Network.main.states); looks only, nothing is synced.

const SHOW_TIME := 4.0
const TOP := 64.0
const SIZE := 22
## Further down while a tip or the SPECTATING plate and its buttons are where it goes (set by the HUD).
var top := TOP
const ALERT := preload("res://audio/alert.wav")

## Each teammate's last downed flag, by peer.
var _was_down := {}
## What the plate says, and how long it has left.
var text := ""
var _left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if Network.main.in_online_raid():
		for peer in Network.main.teammates:
			var state: Array = Network.main.states.get(peer, [])
			var down := not state.is_empty() and int(state[4]) & Hitbox.FLAG_DOWNED != 0
			if down and not _was_down.get(peer, false):
				alert(String(Network.main.names.get(peer, "")))
			_was_down[peer] = down
	if _left > 0.0:
		_left -= delta
		queue_redraw()


## Shows "<NAME> IS DOWN" (the name cleaned) and beeps.
func alert(player_name: String) -> void:
	text = "%s IS DOWN" % NameFilter.clean(player_name, "Teammate").to_upper()
	_left = SHOW_TIME
	UISounds.play(self, ALERT, -6.0)
	queue_redraw()


func _draw() -> void:
	if _left <= 0.0 or text == "":
		return
	var alpha := clampf(_left / 0.5, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(_left * 10.0)
	var width := HudStyle.text_width(text, SIZE) + 40.0
	var rect := Rect2(Vector2(roundf((size.x - width) * 0.5), top), Vector2(width, 36))
	HudStyle.draw_plate(self, rect, Color(HudStyle.BLOOD, alpha), Color(HudStyle.FACE, HudStyle.FACE.a * alpha))
	HudStyle.draw_centered(self, text, rect, SIZE, Color(HudStyle.BLOOD.lightened(0.25 * pulse), alpha))
