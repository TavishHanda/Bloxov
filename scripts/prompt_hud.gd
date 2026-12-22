class_name PromptHUD
extends Control
## Under the crosshair (0.8.7, "Ammo Can"): what F does on the thing you're looking at ("[F] SEARCH": a cream key cap
## and the action on a gunmetal plate), with a brass progress bar while it takes time. Healing shows a red cross,
## "HEALING" and a green bar. Next to a downed teammate (0.9.2): "[F] REVIVE" with a green bar while you hold it.

const PLATE_H := 32.0
const BELOW_CENTER := 48.0

var player: Player


func _init(owner_player: Player) -> void:
	player = owner_player
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## What to show: {text, key ("" = the med cross), progress (-1 = no bar), bar color}, or {} for nothing.
func current() -> Dictionary:
	if player.is_healing():
		return {"text": "DRINKING" if player.is_drinking() else "HEALING", "key": "", "progress": 1.0 - player.heal_time_left / player.heal_duration, "bar": HudStyle.LIFE,
			"cancel": player.can_cancel_heal()}
	if player.gun != null and player.gun.no_ammo_until > Time.get_ticks_msec():
		return {"text": "NO SPARE AMMO", "key": "", "plain": true, "progress": -1.0, "bar": HudStyle.BLOOD}
	var interactor := player.interactor
	if interactor.revive_target != null:
		var revive := interactor.revive_progress if interactor.revive_progress > 0.0 else -1.0
		return {"text": "REVIVE", "key": Keybinds.cap("interact"), "progress": revive, "bar": HudStyle.LIFE}
	if interactor.door != null:
		var unlocking := interactor.progress if interactor.progress > 0.0 else -1.0
		return {"text": interactor.door.prompt(player.inventory).to_upper(), "key": Keybinds.cap("interact"), "progress": unlocking, "bar": HudStyle.BRASS}
	if interactor.map_switch != null:
		return {"text": interactor.map_switch.prompt().to_upper(), "key": Keybinds.cap("interact"), "progress": -1.0, "bar": HudStyle.BRASS}
	if interactor.swing_door != null:
		return {"text": interactor.swing_door.prompt().to_upper(), "key": Keybinds.cap("interact"), "progress": -1.0, "bar": HudStyle.BRASS}
	if interactor.target != null:
		var progress := interactor.progress if interactor.progress > 0.0 else -1.0
		return {"text": interactor.target.prompt().to_upper(), "key": Keybinds.cap("interact"), "progress": progress, "bar": HudStyle.BRASS}
	if player.ladder_to_grab() != null:
		return {"text": "CLIMB", "key": Keybinds.cap("interact"), "progress": -1.0, "bar": HudStyle.BRASS}
	return {}


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var info := current()
	if info.is_empty():
		return
	var text: String = info["text"]
	var text_w := HudStyle.text_width(text, 20) - 1.0
	var plain: bool = info.get("plain", false)
	var lead := 0.0 if plain else 22.0 if info["key"] == "" else HudStyle.keycap_width(info["key"], 22.0)
	var width := 6.0 + lead + (0.0 if plain else 9.0) + text_w + 12.0
	var rect := Rect2(Vector2(roundf(size.x * 0.5 - width * 0.5), roundf(size.y * 0.5 + BELOW_CENTER)), Vector2(width, PLATE_H))
	HudStyle.draw_plate(self, rect)
	var lead_box := Rect2(rect.position + Vector2(6, 5), Vector2(lead, 22.0))
	if plain:
		pass
	elif info["key"] == "":
		var cross := HudStyle.icon_size(HudStyle.MED, 3)
		HudStyle.draw_icon(self, HudStyle.MED, (lead_box.get_center() - cross * 0.5).round(), 3, HudStyle.BLOOD)
	else:
		HudStyle.draw_keycap(self, lead_box, info["key"])
	HudStyle.draw_text(self, text, Vector2(lead_box.end.x + (0.0 if plain else 9.0), HudStyle.centered_baseline(rect.get_center().y, 20)), 20, HudStyle.INK)
	var progress: float = info["progress"]
	if progress >= 0.0:
		var bar := Rect2(rect.position + Vector2(0, PLATE_H + 6), Vector2(width, 6))
		draw_rect(bar.grow(2), HudStyle.OUTLINE)
		draw_rect(bar, HudStyle.DEEP)
		var fill := Rect2(bar.position, Vector2(roundf(bar.size.x * clampf(progress, 0.0, 1.0)), bar.size.y))
		var color: Color = info["bar"]
		draw_rect(fill, color)
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2)), color.lightened(0.35))
		if info.get("cancel", false):
			_draw_cancel_hint(Vector2(rect.get_center().x, bar.end.y + 10))


## What cancels a heal, as its hint shows it: "mouse" (the right button, drawn), a key's cap if Aim is on another one,
## or "" with touch controls (their AIM button says CANCEL).
static func cancel_key() -> String:
	if TouchInput.active:
		return ""
	return "mouse" if Keybinds.code("aim") == "mouse:%d" % MOUSE_BUTTON_RIGHT else Keybinds.cap("aim")


## A mouse with its right button lit (or Aim's key), and "TO CANCEL" (0.14.18, owner).
func _draw_cancel_hint(top_center: Vector2) -> void:
	var label := "TO CANCEL"
	var key := cancel_key()
	if key == "":
		return
	if key != "mouse":
		var cap_w := HudStyle.keycap_width(key, 22.0)
		var plate_w := cap_w + 8.0 + HudStyle.text_width(label, 20) + 18.0
		var plate := Rect2(Vector2(roundf(top_center.x - plate_w * 0.5), top_center.y), Vector2(plate_w, 30))
		HudStyle.draw_plate(self, plate)
		HudStyle.draw_keycap(self, Rect2(plate.position + Vector2(8, 4), Vector2(cap_w, 22)), key)
		HudStyle.draw_text(self, label, Vector2(plate.position.x + cap_w + 16, HudStyle.centered_baseline(plate.get_center().y, 20)), 20, HudStyle.INK)
		return
	var mouse_size := Vector2(14, 20)
	var width := mouse_size.x + 8.0 + HudStyle.text_width(label, 20)
	var mouse := Rect2(Vector2(roundf(top_center.x - width * 0.5), top_center.y + 5), mouse_size)
	HudStyle.draw_plate(self, Rect2(mouse.position - Vector2(8, 5), Vector2(width + 18, mouse_size.y + 10)))
	draw_rect(mouse.grow(2), HudStyle.OUTLINE)
	draw_rect(mouse, HudStyle.INK)
	draw_rect(Rect2(mouse.position + Vector2(mouse_size.x * 0.5, 0), Vector2(mouse_size.x * 0.5, 8)), HudStyle.BRASS)
	draw_rect(Rect2(mouse.position + Vector2(mouse_size.x * 0.5 - 1, 0), Vector2(2, 8)), HudStyle.OUTLINE)
	draw_rect(Rect2(mouse.position + Vector2(0, 8), Vector2(mouse_size.x, 2)), HudStyle.OUTLINE)
	HudStyle.draw_text(self, label, Vector2(mouse.end.x + 8, HudStyle.centered_baseline(mouse.get_center().y, 20)), 20, HudStyle.INK)
