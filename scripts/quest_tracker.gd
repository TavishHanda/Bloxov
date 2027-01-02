class_name QuestTracker
extends VBoxContainer
## The quest tracker (0.17.1, owner: "add it to the pause menu, that way it's not a different button"): the raid menu's QUESTS
## page. The quests you can work on now as picture cards (RecordScreen's), with your progress and what this raid adds
## once you get out.


func _init() -> void:
	name = "QuestTracker"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", 10)


func refresh() -> void:
	UiKit.clear(self)
	for trader: String in Traders.LIST:
		if Profile.can_level_up(trader):
			add_child(UiKit.note("%s can level up: press LEVEL UP at the trader." % Traders.title(trader), HudStyle.EXTRACT, true))
	var ids := listed()
	if ids.is_empty():
		add_child(UiKit.note("No open quests right now."))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(grid)
	for id in ids:
		grid.add_child(RecordScreen.raid_card(id))
	add_child(UiKit.note("Find loot, then get to an open extract (green beam) before the timer runs out.", HudStyle.INK_DIM, true))


## This map's inside job first (it's what you can do right now), then today's that aren't done, then the traders'.
static func listed() -> Array[String]:
	var ids: Array[String] = []
	var open := Quests.open_here()
	ids.append_array(open.filter(Quests.is_inside_job))
	ids.append_array(Quests.daily_of(Quests.today()).filter(func(id: String) -> bool: return not Quests.daily_done(id)))
	ids.append_array(open.filter(func(id: String) -> bool: return not Quests.is_inside_job(id)))
	return ids
