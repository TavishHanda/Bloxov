class_name RecordScreen
extends Control
## Your record and your quests on one screen (0.21.10, owner: everything the 3D hideout has must work on phones, which
## open on the menu). Rebuilt in the SHOP's look in 0.41.42 (owner: "looks super ugly... make it a bit nicer, like the
## other ones"): left, your character with your numbers and trader levels; right, today's three quests as big picture
## cards and each trader's quests under them, with a button to the trader (where HAND IN is).

const SIDE_WIDTH := 300.0
const FACES := "res://assets/textures/faces/%s.png"
## A daily quest's group, by its tier: what the tag says and its colour (the war table's danger colours).
const TIER_NAMES := ["EASY", "MEDIUM", "HARD"]
const TIER_COLORS := [Color("8fd14f"), Color("f4a030"), Color("e2503c")]
## A quest's photo (tools/gen_quest_pictures.gd takes them), by what it asks for: who to kill (with what), what to hand in,
## where to go. `picture_of` looks in this order: ammo or weapon, tag, target, item, place
## (a quest with several places goes by the last one).
const WEB_PACKS := preload("res://scripts/web_packs.gd")
const PHOTOS := "res://assets/textures/quests/%s.jpg"
const PICTURES := {
	"pistol_ammo": "pistol", "smg_ammo": "smg", "rifle_ammo": "rifle", "shells": "shotgun", "shotgun": "shotgun", "sniper_ammo": "sniper_rifle",
	"quiet": "quiet", "far": "far", "grenade": "grenade",
	"scav": "scav", "raider": "raider", "sniper": "sniper", "ai": "crowd", "boss": "bon", "boss_raijin": "raijin", "boss_volt": "volt", "any_boss": "ace",
	"kind:attachment": "attachments", "kind:armor,helmet": "armor", "kind:weapon": "guns", "bandage": "bandages", "gunpowder": "powder",
	"med_supplies": "med_parts", "fuel_can": "fuel", "scrap": "scrap", "battery": "batteries", "cash": "cash", "intel_novarra": "reports",
	"intel_exion": "orders", "dog_tag": "dog_tags",
	"Highway": "highway", "Monorail": "monorail", "FlumeOut": "flume", "SubBay": "pilot_boat",
	"Pharmacy": "pharmacy", "Bank": "bank", "BankVault": "bank_vault", "Bunker": "bunker", "TownHall": "town_hall", "Motel": "motel",
	"School": "school", "Farmhouse": "farm", "TrainStation": "train",
	"Lighthouse": "lighthouse", "Impound": "impound", "Hold": "hold", "LabWing": "lab", "SickBay": "sick_bay", "ShipBridge": "ship_bridge",
	"LabArmory": "lab_armory", "LabDock": "moon_pool",
	"Arcade": "arcade", "SkyWheel": "sky_wheel", "Haunted": "haunted", "LiftHill": "lift_hill", "Costumes": "works", "TowerTop": "drop_tower",
	"CountRoom": "count_room",
}

var hideout: Node
var _side: VBoxContainer
var _today_panel: Control
var _today_head: HBoxContainer
var _today: HBoxContainer
var _jobs: VBoxContainer


func _init(menu: Node) -> void:
	hideout = menu
	name = "RecordScreen"
	var columns := UiKit.menu_columns(self)
	_side = UiKit.menu_panel(columns, SIDE_WIDTH)
	_side.add_theme_constant_override("separation", 6)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	columns.add_child(right)
	var today_box := UiKit.menu_panel(right, 0.0)
	_today_panel = right.get_child(0)
	_today_head = HBoxContainer.new()
	today_box.add_child(_today_head)
	_today = HBoxContainer.new()
	_today.add_theme_constant_override("separation", 10)
	today_box.add_child(_today)
	var jobs_box := UiKit.menu_panel(right, 0.0)
	(right.get_child(1) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jobs_box.add_child(scroll)
	_jobs = VBoxContainer.new()
	_jobs.add_theme_constant_override("separation", 8)
	_jobs.mouse_filter = Control.MOUSE_FILTER_PASS
	UiKit.scroll_inset(scroll).add_child(_jobs)


func open() -> void:
	visible = true
	refresh()


func refresh() -> void:
	_fill_side()
	_fill_today()
	UiKit.clear(_jobs)
	for trader: String in Traders.LIST:
		if not open_quests(trader).is_empty():
			_add_trader(trader)
	if _jobs.get_child_count() == 0:
		_jobs.add_child(UiKit.heading("ALL CAUGHT UP", 30, HudStyle.EXTRACT))
		_jobs.add_child(UiKit.note("Every trader is at their top level or ready to level up, and every job is done.", HudStyle.INK_DIM, true))


# --- Your record ------------------------------------------------------------------------------------------------
func _fill_side() -> void:
	UiKit.clear(_side)
	var who := str(Profile.characters.get("selected", "vega"))
	var frame := PanelContainer.new()
	frame.clip_contents = true
	frame.custom_minimum_size = Vector2(0, 232)
	frame.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK))
	frame.add_child(UiKit.glow(HudStyle.BRASS, 0.45))
	var bust := AtlasTexture.new()
	bust.atlas = UiKit.portrait_texture(who, Characters.skin_of(Profile.characters, who))
	bust.region = Rect2(15, 24, 210, 180)
	frame.add_child(UiKit.picture(bust, Vector2(0, 228)))
	_side.add_child(frame)
	var c := Characters.char_of(Profile.characters, who)
	var progress := Characters.level_progress(int(c.get("xp", 0)))
	var row := _row(_side, 8)
	row.add_child(UiKit.tag("LV %d" % Characters.level(Profile.characters, who), HudStyle.BRASS))
	var called := UiKit.heading(str(Characters.LIST[who]["name"]).to_upper(), 30)
	row.add_child(called)
	var xp := UiKit.bar(float(progress[0]) / float(progress[1]) if int(progress[1]) > 0 else 1.0, HudStyle.BRASS, 12.0)
	xp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(xp)
	var chips := GridContainer.new()
	chips.name = "Stats"
	chips.columns = 2
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	_side.add_child(chips)
	var raids := int(Profile.stats["raids"])
	var extracts := int(Profile.stats["extracts"])
	for stat: Array in [["RAIDS", str(raids), HudStyle.INK],
			["GOT OUT", "%d%%" % roundi(100.0 * extracts / raids) if raids > 0 else "-", HudStyle.INK],
			["EXTRACTED", str(extracts), HudStyle.EXTRACT], ["DIED", str(int(Profile.stats["deaths"])), TIER_COLORS[2]],
			["EARNED", short_money(int(Profile.stats["earned"])), HudStyle.BRASS],
			["STASH WORTH", short_money(Profile.stash.total_value()), HudStyle.BRASS]]:
		chips.add_child(_stat_chip(stat[0], stat[1], stat[2]))
	_side.add_child(UiKit.note("TRADERS", HudStyle.BRASS))
	for trader: String in Traders.LIST:
		var top := Traders.max_level(trader)
		if top <= 1:
			continue
		var line := _row(_side, 8)
		line.add_child(_face(trader, Vector2(44, 34)))
		var label := UiKit.note(Traders.title(trader))
		label.custom_minimum_size.x = 86
		label.add_theme_color_override("font_color", HudStyle.INK)
		line.add_child(label)
		var level := UiKit.meter(top, Profile.trader_level(trader))
		level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(level)


func _stat_chip(title: String, value: String, color: Color) -> Control:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 10))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	chip.add_child(words)
	words.add_child(UiKit.heading(value, 30, color))
	words.add_child(UiKit.note(title))
	return chip


## "$1.2M", "$350K", "$9,500": short enough for half a column.
static func short_money(amount: int) -> String:
	if amount >= 1000000:
		return "$%.1fM" % (floorf(amount / 100000.0) / 10.0)
	return "$%dK" % floori(amount / 1000.0) if amount >= 100000 else ItemDB.money(amount)


# --- Today's quests ---------------------------------------------------------------------------------------------
func _fill_today() -> void:
	UiKit.clear(_today_head)
	UiKit.clear(_today)
	var today := Quests.daily_of(Quests.today())
	_today_panel.visible = not today.is_empty()
	if today.is_empty():
		return
	var title := UiKit.heading("TODAY'S QUESTS", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_today_head.add_child(title)
	var hours := Quests.hours_left()
	var clock := UiKit.tag("NEW ONES IN %d %s" % [hours, "HOUR" if hours == 1 else "HOURS"], HudStyle.BRASS)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_today_head.add_child(clock)
	for id in today:
		_today.add_child(_daily_card(id))


## One of today's: a picture across the top with its tag, the name, what to do, how far you are and the pay.
func _daily_card(id: String) -> Control:
	var quest: Dictionary = Quests.DAILY[id]
	var tier: int = quest["tier"]
	var done := Quests.daily_done(id)
	var color: Color = HudStyle.EXTRACT if done else TIER_COLORS[tier]
	var card := PanelContainer.new()
	card.name = "Daily_" + id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(200, 0)
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_DARK, color.darkened(0.25), 2, 4))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	var top := _picture_box(quest, Vector2(0, 108))
	rows.add_child(top)
	var tag := UiKit.tag("DONE" if done else TIER_NAMES[tier], color)
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(tag)
	var words := UiKit.margin(rows, 10)
	words.add_theme_constant_override("separation", 4)
	(words.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var called := UiKit.heading(quest["name"], 30)
	called.clip_text = true
	words.add_child(called)
	var about := UiKit.note(quest["text"], HudStyle.INK_DIM, true)
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about.custom_minimum_size.y = 46   # (two lines, so the three cards line up)
	words.add_child(about)
	_progress_line(words, id, int(quest["count"]), done)
	_pay(words, id, done)
	return card


# --- The traders' quests ----------------------------------------------------------------------------------------
## A trader's face, name and the button to them, then their open quests two to a row.
func _add_trader(trader: String) -> void:
	var head := _row(_jobs, 10)
	head.add_child(_face(trader, Vector2(60, 48)))
	head.add_child(UiKit.heading(Traders.title(trader).to_upper(), 30))
	var level := Profile.trader_level(trader)
	var what := UiKit.note("QUESTS FOR LEVEL %d" % (level + 1) if level < Traders.max_level(trader) else "JOBS", HudStyle.BRASS)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(what)
	var go := UiKit.menu_button("GO TO TRADER", func() -> void:
		visible = false
		hideout.open_trader_screen(trader), HudStyle.FACE_HI, 20, 44.0)
	go.name = "Go_" + trader
	head.add_child(go)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_jobs.add_child(grid)
	for id: String in open_quests(trader):
		grid.add_child(_job_card(id))
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	_jobs.add_child(gap)


func _job_card(id: String) -> Control:
	var quest: Dictionary = Quests.LIST[id]
	var card := PanelContainer.new()
	card.name = "Job_" + id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(200, 0)
	card.mouse_filter = Control.MOUSE_FILTER_PASS   # (a finger on a card still scrolls the list)
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_DARK, Color.BLACK, 2, 4, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(_picture_box(quest, Vector2(136, 0)))
	var words := UiKit.margin(row, 8)
	words.add_theme_constant_override("separation", 3)
	(words.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := _row(words, 6)
	var called := UiKit.note(quest["name"], HudStyle.INK)
	called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	called.clip_text = true
	title.add_child(called)
	if Quests.is_job(id):
		title.add_child(UiKit.note("INSIDE JOB" if Quests.is_inside_job(id) else "JOB", HudStyle.BRASS))
	var about := UiKit.note(quest["text"], HudStyle.INK_DIM, true)
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(about)
	_progress_line(words, id, int(quest["count"]), false)
	_pay(words, id, false)
	return card


## A quest's card in the raid's Escape menu: who it's from, and what this raid adds once you're out.
static func raid_card(id: String) -> Control:
	var quest := Quests.entry(id)
	var card := PanelContainer.new()
	card.name = "Quest_" + id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(200, 126)
	card.mouse_filter = Control.MOUSE_FILTER_PASS   # (a finger on a card still scrolls the list)
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_DARK, Color.BLACK, 2, 4, 0))
	var row := _row(card, 0)
	row.add_child(_picture_box(quest, Vector2(136, 0)))
	var words := UiKit.margin(row, 8)
	words.add_theme_constant_override("separation", 3)
	(words.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := _row(words, 6)
	var called := UiKit.note(quest["name"], HudStyle.INK)
	called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.two_lines(called)
	title.add_child(called)
	var from := "TODAY" if Quests.DAILY.has(id) else "INSIDE JOB" if Quests.is_inside_job(id) else Traders.title(quest["trader"]).to_upper()
	var who := UiKit.note(from, HudStyle.BRASS)
	who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title.add_child(who)
	var about := UiKit.note(str(quest["text"]) + (" (At the trader.)" if quest["kind"] == "hand_in" else ""), HudStyle.INK_DIM, true)
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(about)
	var pending := Quests.this_raid(id)
	if pending > 0:
		words.add_child(UiKit.note("+%d when you extract." % pending, HudStyle.EXTRACT))
	_progress_line(words, id, int(quest["count"]), false)
	return card


# --- Pieces -----------------------------------------------------------------------------------------------------
static func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	return row


## How far you are: a bar and "2/5".
static func _progress_line(parent: Control, id: String, count: int, done: bool) -> void:
	var have := count if done else mini(Quests.progress(id), count)
	var row := _row(parent, 8)
	var bar := UiKit.bar(float(have) / maxi(count, 1), HudStyle.EXTRACT if done else HudStyle.BRASS, 12.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.note("%d/%d" % [have, count], HudStyle.EXTRACT if done else HudStyle.INK))


static func _pay(parent: Control, id: String, done: bool) -> void:
	var row := _row(parent, 8)
	var quest := Quests.entry(id)
	if not done and int(quest["reward"]) == 0 and quest.has("items"):   # (paid in things, not money)
		row.add_child(UiKit.item_picture(quest["items"][0][0], Vector2(30, 24)))
	else:
		row.add_child(PixelIcons.rect("check" if done else "cash", 2))
	var pay := UiKit.note(("PAID " if done else "") + Quests.reward_text(id), HudStyle.EXTRACT if done else HudStyle.BRASS, true)
	pay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pay)


func _face(id: String, size: Vector2) -> Control:
	var frame := PanelContainer.new()
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK))
	var face := AtlasTexture.new()
	face.atlas = load(FACES % id)
	face.region = Rect2(40, 10, 120, 96)
	frame.add_child(UiKit.picture(face, size))
	return frame


## A quest's photo filling a dark box.
static func _picture_box(quest: Dictionary, size: Vector2) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = size
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK))
	if not WEB_PACKS.has("pictures"):   # (a first visit on the web: the photos are in a moment)
		return box
	var photo := UiKit.picture(load(PHOTOS % picture_of(quest)), Vector2.ZERO)
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	box.add_child(photo)
	return box


## Which photo a quest shows. One with nothing of its own in PICTURES gets the helicopter: getting out.
static func picture_of(quest: Dictionary) -> String:
	if quest.has("min_value"):
		return "haul"
	for what: String in ["ammo", "weapon", "tag", "target", "item", "place", "at"]:
		if quest.has(what):
			var wanted: Variant = quest[what].back() if quest[what] is Array else quest[what]
			if PICTURES.has(wanted):
				return PICTURES[wanted]
	return "extract"


## A trader's quests for their next level that you haven't done, and their current job.
static func open_quests(trader: String) -> Array:
	return Quests.open_for(trader)


## Your record in words (the stats board in the 3D hideout).
static func stats_text() -> String:
	var raids := int(Profile.stats["raids"])
	var extracts := int(Profile.stats["extracts"])
	var levels: Array[String] = []
	for trader: String in Traders.LIST:
		if Traders.max_level(trader) > 1:
			levels.append("%s %d/%d" % [Traders.LIST[trader]["tab"], Profile.trader_level(trader), Traders.max_level(trader)])
	return "\n".join([
		"RAIDS  %d" % raids,
		"EXTRACTED  %d   (%d%%)" % [extracts, roundi(100.0 * extracts / raids) if raids > 0 else 0],
		"DIED  %d" % int(Profile.stats["deaths"]),
		"EARNED  %s" % ItemDB.money(int(Profile.stats["earned"])),
		"STASH WORTH  %s" % ItemDB.money(Profile.stash.total_value()),
		"TRADERS  " + "   ".join(levels.slice(0, 2)),
		"   ".join(levels.slice(2))])
