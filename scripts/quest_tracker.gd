class_name QuestTracker
extends PanelContainer
## The quest tracker (0.17.1, owner: "add it to the pause menu, that way it's not a different button"): a plate next
## to the pause menu listing the quests you can work on now, with your progress and what this raid adds once you
## get out. Shown while the pause menu is.

const WIDTH := 300.0

var _list: VBoxContainer


func _init() -> void:
	name = "QuestTracker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	LootUI.skin_panel(self)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	margin.add_child(_list)


var _menu: Control


## Fills the list; it sits just right of the pause menu `menu`, level with its top.
func refresh(menu: Control) -> void:
	_menu = menu
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.add_child(_label("QUESTS", 30, HudStyle.INK, true))
	var open := Quests.open_here()
	# (this map's inside job first: it's what you can do right now)
	open.sort_custom(func(a: String, b: String) -> bool: return Quests.is_inside_job(a) and not Quests.is_inside_job(b))
	for trader: String in Traders.LIST:
		if Profile.can_level_up(trader):
			_list.add_child(_label("%s can level up: press LEVEL UP at the trader." % Traders.title(trader), 15, HudStyle.EXTRACT))
	if open.is_empty() and Quests.daily_of(Quests.today()).all(Quests.daily_done):
		_list.add_child(_label("No open quests right now.", 15, HudStyle.INK_DIM))
	var entries: Array[Control] = []
	# Today's quests first (0.41.39), the ones already done left out.
	var today: Array[String] = Quests.daily_of(Quests.today()).filter(func(id: String) -> bool: return not Quests.daily_done(id))
	for id in today + open:
		var quest := Quests.entry(id)
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 0)
		_list.add_child(entry)
		entries.append(entry)
		var row := HBoxContainer.new()
		entry.add_child(row)
		var title := _label(quest["name"].to_upper(), 20, HudStyle.BRASS, true)
		title.custom_minimum_size.x = 0
		UiKit.two_lines(title)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		row.add_child(_label("%d/%d" % [Quests.progress(id), int(quest["count"])], 20, HudStyle.INK, true))
		var count: Label = row.get_child(1)
		count.custom_minimum_size.x = 0
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		var about := "%s: %s" % ["Today" if Quests.DAILY.has(id) else Traders.title(quest["trader"]), quest["text"]]
		var pending := Quests.this_raid(id)
		if pending > 0:
			about += " +%d when you extract." % pending
		elif quest["kind"] == "hand_in":
			about += " (At the trader.)"
		entry.add_child(_label(about, 14, HudStyle.INK_DIM))
	_fit(entries)
	reset_size()
	_place()


## (0.40.4) With many quests open the plate ran off the bottom of the screen: drop the last ones until it fits under
## the pause menu's top, and say how many more there are.
func _fit(entries: Array[Control]) -> void:
	if _menu == null or not is_instance_valid(_menu) or not is_inside_tree():
		return
	await get_tree().process_frame   # (wrapped labels know their height once laid out)
	if not is_inside_tree() or entries.any(func(e: Control) -> bool: return not is_instance_valid(e)):
		return   # (refreshed again meanwhile)
	var room := get_viewport_rect().size.y - _menu.position.y - 12.0
	var more: Label = null
	var hidden := 0
	while get_combined_minimum_size().y > room and entries.size() > 1:
		var last: Control = entries.pop_back()
		_list.remove_child(last)
		last.queue_free()
		hidden += 1
		if more == null:
			more = _label("", 15, HudStyle.INK_DIM)
			_list.add_child(more)
		more.text = "+%d more (the traders list them all)" % hidden
	reset_size()


func _process(_delta: float) -> void:
	if visible:
		_place()


func _place() -> void:
	if _menu != null and is_instance_valid(_menu):
		# (Pulled up when it would run off the bottom: the KEYS page makes the menu shorter, so its top is lower.)
		var lowest := get_viewport_rect().size.y - size.y - 12.0
		position = Vector2(_menu.position.x + _menu.size.x + 12.0, maxf(minf(_menu.position.y, lowest), 8.0))


func _label(text: String, size: int, color: Color, pixel := false) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH - 36.0
	HudStyle.style_label(label, size, color, pixel)
	return label
