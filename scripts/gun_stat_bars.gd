class_name GunStatBars
extends HBoxContainer
## A gun's stats as bars in the inventory's details area (0.15.12, owner OK'd), so guns can be compared without firing
## them. Seven bars (0.43.0, owner: "too many bars", so no QUIET, ZOOM or FIRE RATE: the line above has the rpm, and a
## change to zoom or noise is words beside the title, put_words). Longer is always better for you: a longer RELOAD bar is
## a quicker reload.
## Two ways to show one: a gun as it is (show_gun: what its attachments add up to against the bare gun), or a change
## (show_change: a gun before and after an attachment goes on or comes off). What gets better is a green part and "+18%",
## what gets worse a red part and "-10%" (plus always means better, so it reads without telling red from green).
## Wear isn't an attachment's fault: what a worn gun has lost is brown, and says WORN.
## Empty (but keeping its height) for anything that isn't a gun.

const STATS := ["DAMAGE", "RANGE", "ACCURACY", "CONTROL", "AIM SPEED", "MAG", "RELOAD"]
## (Together no wider than the raid's inventory above them, owner 2026-12-29: they "look too big".)
const BAR_SIZE := Vector2(96, 6)
const BIG_BAR := Vector2(102, 8)
## The smallest part drawn for a change, so a small one (a Holo Sight's steadier aim) still shows.
const LEAST := 3.0
const BETTER := HudStyle.LIFE
const WORSE := Color("ff6a55")   # HudStyle.BLOOD, light enough to read as small words
const WORN := HudStyle.BRASS_DK

var _bars: Array[Control] = []
var _changes: Array[Label] = []
## "+94% zoom" and "+50% quiet", beside the title (put_words): without them a scope or a suppressor would look like
## it only costs you.
var _words: Array[Label] = []
## Per bar, each 0..1: [before, after, after if the gun were new].
var _values: Array = []


## Larger words and bars, for phones (their screens are wider, and small words are smaller still).
static var big := GameSettings.is_phone()


func _init() -> void:
	var bar_size := BIG_BAR if big else BAR_SIZE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8 if big else 12)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stat: String in STATS:
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 2 if big else 0)
		entry.custom_minimum_size.x = bar_size.x
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(entry)
		var words := Control.new()   # (not a row: longer words must never push the bars apart)
		words.custom_minimum_size = Vector2(bar_size.x, 16 if big else 14)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(words)
		var label := _word(words, 12 if big else 11, HORIZONTAL_ALIGNMENT_LEFT)
		label.text = stat
		label.modulate = Color(1, 1, 1, 0.7)
		_changes.append(_word(words, 13 if big else 12, HORIZONTAL_ALIGNMENT_RIGHT))
		var bar := Control.new()
		bar.custom_minimum_size = bar_size
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var index := _bars.size()
		bar.draw.connect(func() -> void: _draw_bar(bar, index))
		entry.add_child(bar)
		_bars.append(bar)
		_values.append([0.0, 0.0, 0.0])
	clear()


func _word(parent: Control, font_size: int, side: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = side
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


## Puts the title `label` in a row in `parent`, with what changes to zoom and noise beside it.
func put_words(parent: Control, label: Label) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	row.add_child(label)
	for i in EXTRAS.size():
		var word := Label.new()
		HudStyle.style_label(word, 20)
		word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		word.visible = false
		row.add_child(word)
		_words.append(word)


## Shows `stack`'s bars (a gun), with what its attachments change, or clears them for anything else.
func show_gun(stack: ItemStack) -> void:
	if stack == null or ItemDB.kind(stack.id) != "weapon":
		clear()
		return
	var bare := ItemStack.new(stack.id)
	bare.durability = stack.durability
	show_change(bare, stack)


## Shows what changes from `before` to `after`: the same gun with different attachments.
func show_change(before: ItemStack, after: ItemStack) -> void:
	var was := scores(_worn_stats(before))
	var now := scores(_worn_stats(after))
	var new := scores(ItemDB.weapon_stats(after))
	var by := changes(before, after)
	for i in _bars.size():
		_values[i] = [was[i], now[i], new[i]]
		_changes[i].text = change_text(i, by[i])
		_changes[i].add_theme_color_override("font_color", BETTER if by[i] > 0 else WORSE)
		var worn: bool = by[i] == 0 and new[i] > now[i] + 0.005
		_changes[i].add_theme_font_size_override("font_size", (13 if big else 12) - (2 if worn else 0))   # (the word is a tight fit)
		if worn:
			_changes[i].text = "WORN"
			_changes[i].add_theme_color_override("font_color", HudStyle.BRASS)
		_bars[i].queue_redraw()
	var also := extras(before, after)
	for i in _words.size():
		_words[i].visible = also[i] != 0
		_words[i].text = "%+d%% %s" % [also[i], EXTRAS[i]]
		_words[i].add_theme_color_override("font_color", BETTER if also[i] > 0 else WORSE)
	modulate.a = 1.0


func clear() -> void:
	modulate.a = 0.0
	for word in _words:
		word.visible = false


## True while a gun's bars are up.
func showing() -> bool:
	return modulate.a > 0.0


## A gun's stats with its wear (0.28.1: only its spread grows).
static func _worn_stats(stack: ItemStack) -> Dictionary:
	var stats := ItemDB.weapon_stats(stack)
	stats["spread"] = float(stats["spread"]) * ItemDB.wear_spread(stack)
	return stats


## What each STATS entry is on a gun (ItemDB.weapon_stats), in its own unit. LOWER lists the ones where less is better.
const LOWER := ["ACCURACY", "CONTROL", "AIM SPEED", "RELOAD"]

static func amounts(stats: Dictionary) -> Array:
	var pellets := int(stats.get("pellets", 1))
	# Range: where damage has fallen off the most (none: long). A shotgun's pellets miss before that, so a tighter
	# choke reaches farther.
	var falloff: Array = stats.get("falloff", [])
	var reach := float(falloff[1]) if not falloff.is_empty() else 150.0
	if pellets > 1:
		reach /= maxf(float(stats.get("pellet_spread", 3.0)) / 3.0, 0.1) * 1.5
	return [
		float(stats["damage"]) * pellets,   # a shot (every pellet hitting)
		reach,   # m
		float(stats["spread"]),   # degrees, aimed
		float(stats["recoil"]),   # degrees a shot
		float(stats["ads_time"]),   # s
		float(stats["mag"]),
		float(stats["reload"]) * (float(stats["mag"]) if bool(stats.get("load_one", false)) else 1.0),   # s for a whole mag
	]


## 0..1 per STATS entry for a gun's stats: the length of its bar. Scaled so the best gun at each is near full, and so
## the worst attachments on the worst gun still leave something (a change always moves the bar).
static func scores(stats: Dictionary) -> Array:
	var is_now := amounts(stats)
	return [
		clampf(is_now[0] / 100.0, 0.03, 1.0),
		clampf(is_now[1] / 150.0, 0.03, 1.0),
		clampf(1.0 - is_now[2] / 0.4, 0.03, 1.0),
		# (by how many times, not how much: a grip that takes 18% off a gentle gun's kick shows as well as on a hard one's)
		clampf(log(6.0 / is_now[3]) / log(6.0 / 0.8), 0.03, 1.0),
		clampf(1.0 - (is_now[4] - 0.1) / 0.55, 0.03, 1.0),
		clampf(is_now[5] / 60.0, 0.03, 1.0),
		clampf(1.0 - (is_now[6] - 0.8) / 3.0, 0.03, 1.0),
	]


## How much better (over 0) or worse (under 0) `after` is than `before` per STATS entry: percent of the bare gun's, so
## putting something on and taking it off are the same number, and MAG in rounds. Wear is left out.
static func changes(before: ItemStack, after: ItemStack) -> Array[int]:
	var bare := amounts(ItemDB.item(after.id))
	var was := amounts(ItemDB.weapon_stats(before))
	var now := amounts(ItemDB.weapon_stats(after))
	var by: Array[int] = []
	for i in STATS.size():
		var more: float = now[i] - was[i]
		if STATS[i] == "MAG":
			by.append(roundi(more))
			continue
		var percent: float = more / bare[i] * (-100.0 if STATS[i] in LOWER else 100.0)
		# (never "0%" for something that did change)
		by.append(int(signf(percent)) if absf(percent) > 0.01 and absf(percent) < 1.0 else roundi(percent))
	return by


## What an attachment changes that has no bar, better or worse like `changes`: [zoom, quiet], in percent.
const EXTRAS := ["zoom", "quiet"]

static func extras(before: ItemStack, after: ItemStack) -> Array[int]:
	var close := func(stats: Dictionary) -> float: return 1.0 / tan(deg_to_rad(float(stats["ads_fov"])) * 0.5)
	var bare := ItemDB.item(after.id)
	var was := ItemDB.weapon_stats(before)
	var now := ItemDB.weapon_stats(after)
	return [roundi((close.call(now) - close.call(was)) / close.call(bare) * 100.0),
		roundi((float(was["noise"]) - float(now["noise"])) / float(bare["noise"]) * 100.0)]


## "+18%", "-10%", "+15" for rounds, "" for no change.
static func change_text(stat: int, by: int) -> String:
	return "" if by == 0 else "%+d" % by + ("" if STATS[stat] == "MAG" else "%")


## A copy of `gun` with `part` in `slot` ("" = nothing there), to see what it would be like. The gun isn't touched.
static func with_part(gun: ItemStack, slot: String, part: String) -> ItemStack:
	var copy := ItemStack.new(gun.id)
	copy.durability = gun.durability
	copy.attachments = gun.attachments.duplicate()
	copy.attachments.erase(slot)
	if part != "":
		copy.attachments[slot] = part
	return copy


func _draw_bar(bar: Control, index: int) -> void:
	var was: float = _values[index][0]
	var now: float = _values[index][1]
	var w := bar.size.x
	var h := bar.size.y
	bar.draw_rect(Rect2(0, 0, w, h), HudStyle.DEEP)
	var from := roundf(w * minf(was, now))
	var to := roundf(w * maxf(was, now))
	if _changes[index].text != "" and _changes[index].text != "WORN" and to - from < LEAST:
		to = minf(maxf(to, from + LEAST), w)
		from = to - LEAST
	bar.draw_rect(Rect2(0, 0, from, h), HudStyle.INK)
	if to > from:
		bar.draw_rect(Rect2(from, 0, to - from, h), BETTER if now > was else HudStyle.BLOOD)
		# (a dark line where it starts, so the two parts stay apart whatever the colours look like to you)
		bar.draw_rect(Rect2(from, 0, 1, h), Color.BLACK)
	var new := roundf(w * float(_values[index][2]))
	if new > to and float(_values[index][2]) > now + 0.005:
		bar.draw_rect(Rect2(to, 0, new - to, h), WORN)
	bar.draw_rect(Rect2(0, 0, w, h), Color.BLACK, false, 1.0)
