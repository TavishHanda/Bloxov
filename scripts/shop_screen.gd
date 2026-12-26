class_name ShopScreen
extends Control
## The SHOP (0.40.0, WalletRules; look B "tabs" since 0.40.27, owner picked it from 3 mock-ups): your tokens and gems,
## the season's battle pass, the cosmetics shop, gem packs and the PvP stash upgrade, one tab each. Account-wide, so it
## needs the PvP account (the server keeps the wallet; this screen only asks it). Rewards and prices show as pixel
## icons (PixelIcons) and skins as pictures (tools/gen_skin_portraits.gd -> assets/textures/skins/).
## Spending gems or tokens asks on a card with the price, which then says whether it went through (PurchaseCard, 0.41.45).

## Real-money gem packs are shown on GET GEMS but can't be bought until purchases exist (store rules: docs/STORE_RULES.md
## §5; Steam / Xsolla, docs/context/WALLET.md). Flip when they go on sale (and wire the purchase). The phone apps have
## their own switch: PhoneStore.ON; the Android app has no GET GEMS at all (PhoneStore.sells_here). The Steam version sells once the server says so: SteamStore.
const GEM_PACKS_ON := false
const TABS := ["pass", "skins", "guns", "pets", "gems", "stash"]
## Tiers shown at once on the pass (the arrows page through the rest).
const PAGE := 10
const PURPLE_DEEP := Color("1d1430")
## Rarities, best first, as the SKINS tab lists them.
const RARITY_ORDER := ["legendary", "epic", "rare", "uncommon"]

var hideout: Node
var tab := "pass"
var _tab_buttons := {}
var _pages := {}
var _tokens: Label
var _gems: Label
var _test: Button
var _season: Label
var _tier_badge: Label
var _tier: Label
var _xp: Label
var _strip: Control
var _buy_pass: Button
var _claim: Button
var _hero_note: Label
var _owed_note: Label
var _owed := 0   # (gems owed from a refund, as of the last refresh)
var _track: GridContainer
var _prev: Button
var _next: Button
var _page := 0
var _page_picked := false
var _shop: VBoxContainer
var _gun_shop: VBoxContainer
var _pet_shop: VBoxContainer
var _stash: Button
var _stash_rows: Label
var _cover: Control
var _cover_text: Label
## The buy the server hasn't answered yet ("" = none), what was last asked for, and what the stash button sells.
var _buying := ""
var _offered := {}
var _stash_offer := {}
## NOT ON SALE YET, while that's so.
var _gems_soon: Label
## Gems -> its button, where there is a store (GemStore).
var _pack_buttons := {}


func _init(menu: Node) -> void:
	hideout = menu
	name = "ShopScreen"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_top = 56
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color(0.08, 0.09, 0.1)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 4)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	margin.add_child(column)

	# The tabs, and your tokens and gems on the right.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	for t: Array in [["pass", "BATTLE PASS", "star"], ["skins", "SKINS", "shirt"], ["guns", "GUN SKINS", "gun"], ["pets", "PETS", "paw"], ["gems", "GET GEMS", "gem"], ["stash", "STASH SPACE", "crate"]]:
		var b := UiKit.icon_button(t[1], t[2], UiKit.PANEL_DARK, 30, 2)
		b.name = "Tab_" + t[0]
		b.custom_minimum_size.y = 44
		var id: String = t[0]
		b.pressed.connect(func() -> void: show_tab(id))
		tabs.add_child(b)
		b.visible = _has_tab(id)
		_tab_buttons[id] = b
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	_tokens = _pill(tabs, "token", HudStyle.INK)
	_tokens.name = "Tokens"
	_tokens.tooltip_text = "Tokens: free, from the battle pass. They buy uncommon and rare skins."
	_gems = _pill(tabs, "gem", Color("cdb0ff"))
	_gems.name = "Gems"
	_gems.tooltip_text = "Gems: the paid pass, epic and legendary skins, PvP stash space."
	(_gems.get_parent().get_parent() as Control).visible = PhoneStore.sells_here()

	var body := PanelContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	LootUI.skin_panel(body, 3.0)
	column.add_child(body)
	var inner := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 12)
	body.add_child(inner)
	_pages["pass"] = _build_pass()
	_pages["skins"] = _build_skins()
	_pages["guns"] = _build_guns()
	_pages["pets"] = _build_pets()
	_pages["gems"] = _build_gems()
	_pages["stash"] = _build_stash()
	for id: String in TABS:
		inner.add_child(_pages[id])

	_cover = ColorRect.new()
	(_cover as ColorRect).color = Color(0.06, 0.07, 0.06, 0.94)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_cover)
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	_cover.add_child(center)
	_cover_text = UiKit.heading("")
	_cover_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_cover_text)
	var sign_in := Button.new()
	sign_in.name = "SignIn"
	sign_in.text = "SIGN IN"
	sign_in.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(sign_in, 30, HudStyle.HAZARD)
	sign_in.pressed.connect(func() -> void:
		if hideout.has_method("open_signin"):
			hideout.open_signin())
	center.add_child(sign_in)
	Network.main.account_result.connect(_on_result)
	if GemStore.instance != null:
		GemStore.instance.packs_changed.connect(refresh)
		GemStore.instance.finished.connect(_on_gems_bought)
	show_tab("pass")


# --- The tabs -------------------------------------------------------------------------------------------------------

func _build_pass() -> Control:
	var page := HBoxContainer.new()
	page.name = "PassPage"
	page.add_theme_constant_override("separation", 12)
	# The top reward, big, with the paid pass button under it.
	var hero := PanelContainer.new()
	hero.name = "PaidPass"
	hero.visible = PhoneStore.sells_here()
	hero.custom_minimum_size = Vector2(270, 0)
	hero.add_theme_stylebox_override("panel", UiKit.box(Color("1c170b"), Color.BLACK, 3, 3))
	page.add_child(hero)
	hero.add_child(UiKit.glow(WalletRules.RARITY["legendary"]["color"], 0.5))
	var hero_box := UiKit.margin(hero, 12)
	var top := UiKit.small(_tier_name(WalletRules.TIERS) + " · PAID TRACK", WalletRules.RARITY["legendary"]["color"])
	hero_box.add_child(top)
	var top_skin: Dictionary = WalletRules.SHOP.get(WalletRules.PASS_TOP_SKIN, {})
	hero_box.add_child(UiKit.heading(str(top_skin.get("name", "")), 30))
	var portrait := _portrait(WalletRules.PASS_TOP_SKIN)
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_box.add_child(portrait)
	_hero_note = UiKit.note("", HudStyle.INK_DIM)
	hero_box.add_child(_hero_note)
	_buy_pass = UiKit.icon_button("", "gem", UiKit.GEM_FACE, 20, 2)
	_buy_pass.name = "BuyPass"
	_buy_pass.pressed.connect(func() -> void: _spend("pass_buy", {},
		{"name": "Paid battle pass", "icon": "star", "price": WalletRules.PASS_GEMS, "currency": "gem", "detail": str(WalletRules.SEASON["name"])}))
	hero_box.add_child(_buy_pass)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 8)
	page.add_child(main)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	main.add_child(head)
	_season = UiKit.heading("", 40)
	head.add_child(_season)
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(46, 46)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", UiKit.box(HudStyle.BRASS, Color.BLACK, 3, 3))
	head.add_child(badge)
	_tier_badge = UiKit.heading("", 30, HudStyle.DEEP)
	_tier_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_tier_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(_tier_badge)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(words)
	_tier = UiKit.note("", HudStyle.INK_DIM)
	words.add_child(_tier)
	_xp = UiKit.note("", HudStyle.INK)
	words.add_child(_xp)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_claim = UiKit.icon_button("", "", UiKit.CLAIM_GREEN, 20)
	_claim.name = "Claim"
	_claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_claim.pressed.connect(func() -> void: ask("pass_claim"))
	head.add_child(_claim)
	_strip = Control.new()
	_strip.name = "XpStrip"
	_strip.custom_minimum_size = Vector2(0, 16)
	_strip.draw.connect(_draw_strip)
	main.add_child(_strip)
	var track_row := HBoxContainer.new()
	track_row.add_theme_constant_override("separation", 5)
	track_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(track_row)
	_prev = _arrow("<", -1)
	track_row.add_child(_prev)
	_track = GridContainer.new()
	_track.name = "Track"
	_track.columns = PAGE + 1
	_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_track.add_theme_constant_override("h_separation", 5)
	_track.add_theme_constant_override("v_separation", 5)
	track_row.add_child(_track)
	_next = _arrow(">", 1)
	track_row.add_child(_next)
	main.add_child(UiKit.note("EARN PASS XP IN PVP RAIDS (SOLO RAIDS GIVE NONE)." + (" THE PAID TRACK IS LOOKS, TOKENS AND GEMS ONLY." if PhoneStore.sells_here() else ""), HudStyle.INK_DIM, true))
	var how := HBoxContainer.new()
	how.add_theme_constant_override("separation", 6)
	main.add_child(how)
	for pair: Array in [[WalletRules.XP_RAID, "PLAY A RAID"], [WalletRules.XP_EXTRACT, "EXTRACT"], [WalletRules.XP_KILL, "KILL"],
			[WalletRules.XP_PMC_KILL, "PMC KILL"], [WalletRules.XP_BOSS_KILL, "BOSS KILL"]]:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 4))
		how.add_child(chip)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 0)
		chip.add_child(lines)
		var n := UiKit.heading("+%d" % int(pair[0]), 30, HudStyle.BRASS)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(n)
		var what := UiKit.note(str(pair[1]), HudStyle.INK_DIM)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(what)
	return page


func _build_skins() -> Control:
	var page := VBoxContainer.new()
	page.name = "SkinsPage"
	page.add_theme_constant_override("separation", 6)
	page.add_child(UiKit.note("SKINS STAY IN THE SHOP FOR GOOD. TRY ANY SKIN ON FIRST: CHARACTERS > THE SKIN'S BUTTON.", HudStyle.INK_DIM, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_shop = VBoxContainer.new()
	_shop.name = "Skins"
	_shop.add_theme_constant_override("separation", 6)
	_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_shop)
	return page


## Gun skins (0.40.65): bought here and put on here.
func _build_guns() -> Control:
	var page := VBoxContainer.new()
	page.name = "GunsPage"
	page.add_theme_constant_override("separation", 6)
	page.add_child(UiKit.note("YOURS FOR GOOD, EVEN IF YOU LOSE THE GUN. A SKIN SHOWS ON EVERY GUN OF ITS KIND YOU HOLD.", HudStyle.INK_DIM, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_gun_shop = VBoxContainer.new()
	_gun_shop.name = "GunSkins"
	_gun_shop.add_theme_constant_override("separation", 6)
	_gun_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_gun_shop)
	return page


## Pets (0.41.18): cat colours and other animals for the hideout, bought here and let out here.
func _build_pets() -> Control:
	var page := VBoxContainer.new()
	page.name = "PetsPage"
	page.add_theme_constant_override("separation", 6)
	page.add_child(UiKit.note("ONE PET LIVES IN YOUR HIDEOUT AT A TIME. THE GINGER CAT IS FREE: PRESS IN USE TO BRING IT BACK.", HudStyle.INK_DIM, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_pet_shop = VBoxContainer.new()
	_pet_shop.name = "Pets"
	_pet_shop.add_theme_constant_override("separation", 6)
	_pet_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_pet_shop)
	return page


func _build_gems() -> Control:
	var page := PanelContainer.new()
	page.name = "GemsPage"
	var purple := StyleBoxFlat.new()
	purple.bg_color = Color("2c1f4a")
	purple.border_color = Color.BLACK
	purple.set_border_width_all(3)
	page.add_theme_stylebox_override("panel", purple)
	page.add_child(UiKit.glow(Color("6b4f9e"), 0.6, Vector2(0.5, 0.0)))
	var box := UiKit.margin(page, 14)
	box.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	head.add_child(PixelIcons.rect("gem", 4))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	head.add_child(words)
	words.add_child(UiKit.heading("GET GEMS", 40))
	words.add_child(UiKit.note("THE PAID PASS, EPIC AND LEGENDARY SKINS, BIGGER PVP STASH", Color("d9c9ff")))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_gems_soon = UiKit.note("NOT ON SALE YET" if OS.has_feature("mobile") or GemStore.instance is SteamStore else "ON SALE WITH THE STEAM RELEASE", HudStyle.HAZARD)
	_gems_soon.name = "GemsSoon"
	_gems_soon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gems_soon.add_theme_stylebox_override("normal", UiKit.box(Color(0, 0, 0, 0.55), Color.BLACK, 2, 2, 10))
	_gems_soon.visible = not _selling_gems()
	head.add_child(_gems_soon)
	_owed_note = UiKit.note("", HudStyle.HAZARD, true)
	_owed_note.name = "OwedNote"
	_owed_note.visible = false
	box.add_child(_owed_note)
	var packs := HBoxContainer.new()
	packs.name = "Packs"
	packs.add_theme_constant_override("separation", 12)
	packs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(packs)
	var piles := [1, 2, 3, 6]
	for i in WalletRules.GEM_PACKS.size():
		var pack: Array = WalletRules.GEM_PACKS[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var face := UiKit.box(Color("140e24"), Color.BLACK, 3, 3)
		face.border_width_top = 3
		card.add_theme_stylebox_override("panel", face)
		packs.add_child(card)
		card.add_child(UiKit.glow(Color("7a5bc0"), 0.4, Vector2(0.5, 0.38)))
		var lines := UiKit.margin(card, 12)
		lines.alignment = BoxContainer.ALIGNMENT_END
		var ribbon := "POPULAR" if i == 1 else "BEST VALUE" if i == WalletRules.GEM_PACKS.size() - 1 else ""
		# (0.40.32, owner: the tiny yellow tags "look a little weird") a brass banner across the top, in the big font.
		var tag := UiKit.tag(ribbon if ribbon != "" else " ", HudStyle.BRASS)
		tag.size_flags_horizontal = Control.SIZE_FILL
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if ribbon == "":
			tag.modulate.a = 0.0
		lines.add_child(tag)
		var pile := GridContainer.new()
		var count: int = piles[mini(i, piles.size() - 1)]
		pile.columns = 3 if count >= 3 else count
		pile.add_theme_constant_override("h_separation", 0)
		pile.add_theme_constant_override("v_separation", 2)
		var holder := CenterContainer.new()
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		holder.add_child(pile)
		lines.add_child(holder)
		for g in count:
			pile.add_child(PixelIcons.rect("gem", 6 if count < 6 else 5))
		var gems := int(pack[0])
		var amount := UiKit.heading(_thousands(gems), 50)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(amount)
		var bonus := gems - roundi(int(pack[1]) / 100.0) * 100
		var extra := UiKit.note("+%s BONUS" % _thousands(bonus) if bonus > 0 else " ", HudStyle.LIFE)
		extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(extra)
		var price := UiKit.icon_button(WalletRules.price_text(int(pack[1])), "", UiKit.GEM_BRIGHT, 30)
		price.name = "Pack%d" % gems
		price.disabled = not GEM_PACKS_ON
		if GemStore.instance != null:
			price.pressed.connect(_buy_gems.bind(gems))
			_pack_buttons[gems] = price
		var waiting := UiKit.box(UiKit.GEM_FACE.darkened(0.2), Color.BLACK, 2, 4)
		price.add_theme_stylebox_override("disabled", waiting)
		if not _selling_gems():
			price.tooltip_text = "Not on sale yet" if OS.has_feature("mobile") else "Not on sale yet: gem packs go on sale with the Steam release"
		lines.add_child(price)
	box.add_child(UiKit.note("GEMS NEVER TURN INTO MONEY OR TOKENS. EVERYTHING THEY BUY SHOWS ITS PRICE FIRST. NOTHING RANDOM IS SOLD.", Color("cbbfe6"), true))
	if PhoneApp.separate_note() != "":
		box.add_child(UiKit.note(PhoneApp.separate_note().to_upper(), Color("cbbfe6"), true))
	_test = Button.new()
	_test.name = "TestGems"
	_test.text = "TEST: +%d GEMS, +%d TOKENS" % [WalletRules.TEST_GEMS, WalletRules.TEST_TOKENS]
	_test.tooltip_text = "Test accounts only: free gems and tokens to try the shop"
	_test.focus_mode = Control.FOCUS_NONE
	_test.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	LootUI.style_button(_test, 20)
	_test.pressed.connect(func() -> void: ask("test_gems"))
	box.add_child(_test)
	return page


func _build_stash() -> Control:
	var page := CenterContainer.new()
	page.name = "StashPage"
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 3, 3))
	page.add_child(card)
	var box := UiKit.margin(card, 20)
	box.add_theme_constant_override("separation", 12)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	head.add_child(PixelIcons.rect("crate", 4))
	head.add_child(UiKit.heading("PVP STASH SPACE", 40))
	_stash_rows = UiKit.heading("", 30, HudStyle.INK)
	box.add_child(_stash_rows)
	_stash = UiKit.icon_button("", "gem", UiKit.GEM_FACE, 30, 2)
	_stash.name = "StashGems"
	_stash.pressed.connect(func() -> void: _spend("stash_gems", {}, _stash_offer.duplicate()))
	box.add_child(_stash)
	var note := UiKit.note("THE SAME UPGRADES EARNED MONEY BUYS AT THE STASH: GEMS ONLY SKIP THE GRIND. AN EXPEDITION STARTS THE PVP STASH OVER.", HudStyle.INK_DIM, true)
	box.add_child(note)
	return page


## Every tab, but GET GEMS and what only gems buy just where gems may be sold (never in the Android app).
static func _has_tab(id: String) -> bool:
	return id in TABS and (not id in ["gems", "stash"] or PhoneStore.sells_here())


func show_tab(id: String) -> void:
	tab = id if _has_tab(id) else "pass"
	for t: String in TABS:
		(_pages[t] as Control).visible = t == tab
		var face := UiKit.GEM_FACE if t == "gems" else UiKit.PANEL_DARK
		if t == tab:
			face = UiKit.GEM_BRIGHT if t == "gems" else HudStyle.FACE_HI
		UiKit.restyle(_tab_buttons[t], face)
	if is_inside_tree():
		refresh()


# --- Talking to the server ------------------------------------------------------------------------------------------

func open(which := "") -> void:
	visible = true
	_page_picked = false
	if which != "":
		show_tab(which)
	if Network.main.signed_in() and Network.main.wallet.is_empty():
		ask("wallet")
	refresh()


## Opens the skins with one of them in view and lit up (0.41.24, from BUY on the character screen).
func open_skin(id: String) -> void:
	open("skins")
	await get_tree().process_frame   # (the cards are laid out)
	await get_tree().process_frame
	var card := _shop.find_child("Card_" + id.replace(":", "_").replace("/", "_"), true, false) as Control
	if card == null or not visible:
		return
	(_shop.get_parent() as ScrollContainer).ensure_control_visible(card)
	var light := Panel.new()
	light.name = "Light"
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.add_theme_stylebox_override("panel", UiKit.box(Color(HudStyle.HAZARD, 0.16), HudStyle.HAZARD, 4, 4))
	card.add_child(light)
	light.modulate.a = 0.0
	var tween := light.create_tween()
	for i in 2:   # (two slow swells, then it stays lit)
		tween.tween_property(light, "modulate:a", 1.0, 0.3)
		tween.tween_property(light, "modulate:a", 0.35, 0.35)
	tween.tween_property(light, "modulate:a", 1.0, 0.3)


func _process(_delta: float) -> void:
	if _buying == "":
		return
	if not Network.main.signed_in():
		_buying = ""
		_card().failed("The connection dropped before the answer came. Sign in and check what you have before buying it again.")
	elif _card().step == PurchaseCard.Step.CLOSED:   # (they stopped waiting)
		_buying = ""


## Sends a wallet action to the server (it answers through Network.account_result).
func ask(action: String, fields := {}) -> void:
	if Network.main.signed_in():
		Network.main.account(action, fields)


## A spend: the card asks, BUY sends it, and the same card says when the server has done it (PurchaseCard). One at a
## time: nothing else can be bought until the answer is in.
func _spend(action: String, fields: Dictionary, what: Dictionary) -> void:
	if _buying != "":
		return
	what["have"] = _balance(what["currency"])
	_card().ask(what, func() -> void:
		if not Network.main.signed_in():
			_card().failed("You're not signed in any more. Sign in and try again.")
			return
		_buying = action
		_offered = what
		_card().waiting()
		ask(action, fields))


func _card() -> PurchaseCard:
	return hideout.purchase


func _balance(currency: String) -> int:
	return int(WalletRules.clean(Network.main.wallet)["gems" if currency == "gem" else "tokens"])


func _on_result(action: String, ok: bool, data: Dictionary) -> void:
	if not action in ["wallet", "pass_buy", "pass_claim", "shop_buy", "stash_gems", "test_gems"]:
		return
	if action in ["pass_buy", "shop_buy", "stash_gems"] and not _offered.is_empty():   # (late ones too: they stopped waiting, but it happened)
		_buying = ""
		if ok and not data.has("error"):
			_card().done(_balance(_offered["currency"]), _offered)
		else:
			_card().failed(_error_text(str(data.get("error", ""))))
	elif data.has("error") and action != "wallet":
		_say(_error_text(str(data["error"])))
	elif ok:
		match action:
			"pass_claim":
				_say("Rewards claimed" + (": $%d to your PvP stash" % int(data["money"]) if int(data.get("money", 0)) > 0 else ""), true)
			"wallet":
				if int(data.get("xp_gained", 0)) > 0:
					_say("+%d pass XP" % int(data["xp_gained"]))
	if visible:
		refresh()


func _say(text: String, good := false) -> void:
	if hideout.has_method("show_message"):
		hideout.show_message(text, good)


static func _selling_gems() -> bool:
	return GEM_PACKS_ON or (GemStore.instance != null and GemStore.instance.on_sale())


## A gem pack: the phone's store, or Steam, asks and takes the money, our card says when the gems are here.
func _buy_gems(gems: int) -> void:
	var product := GemStore.product_id(gems)
	if _buying != "" or not GemStore.instance.ready_to_buy():
		return
	_offered = {"name": "%s GEMS" % _thousands(gems), "icon": "gem", "currency": "gem", "gems": gems,
		"paid": GemStore.instance.prices.get(product, "")}
	if GemStore.instance is SteamStore:
		_offered["asking"] = "Steam is asking you to confirm. If you don't see its window, press Shift+Tab"
	_buying = "gems_buy"
	_card().item = _offered
	_card().waiting()
	GemStore.instance.buy(product)


func _on_gems_bought(gems: int, error: String) -> void:
	if _buying != "gems_buy":   # (one from earlier that only got through now)
		if gems > 0:
			_say("%s gems from your purchase are here" % _thousands(gems), true)
	elif error == "cancelled":
		_card().close()
	elif error != "":
		_card().failed(_error_text(error))
	else:
		if gems < int(_offered["gems"]):
			_offered["detail"] = "%s of them paid back a refunded purchase" % _thousands(int(_offered["gems"]) - gems)
		_card().done(_balance("gem"), _offered)
	_buying = "" if _buying == "gems_buy" else _buying
	if visible:
		refresh()


static func _error_text(code: String) -> String:
	match code:
		"waiting":
			return "Your payment went through, but the gems aren't here yet. They come on their own: please don't buy them again"
		"purchase_pending":
			return "Your payment isn't finished yet. The gems come on their own when it is"
		"other_account":
			return "That was bought for another account. Sign in to it and the gems arrive"
		"refunded":
			return "That purchase was refunded, so it gives no gems"
		"not_paid":
			return "Steam didn't take the payment, so nothing was bought"
		"steam_open_order":
			return "Steam is still waiting for your answer to another purchase. Press Shift+Tab to see it"
		"steam_refused":
			return "Steam couldn't start that purchase. Try again in a bit"
		"no_overlay":
			return "Steam asks you to confirm in its overlay, which is off or still starting. Switch it on in Steam's settings (In Game), start Bloxov from Steam and try again"
		"no_steam", "bad_steam", "steam_off":
			return "Steam isn't answering. Is it running and online?"
		"store_off":
			return "Gems aren't on sale right now"
		"bad_purchase":
			return "The store couldn't confirm that purchase"
		"not_enough":
			return "Not enough for that"
		"owned":
			return "You already have that"
		"nothing":
			return "Nothing to claim yet"
		"in_raid":
			return "Not during a raid"
		"busy":
			return "One moment, still working on the last one"
		"max":
			return "Your PvP stash is as big as it gets"
		"bad_wallet", "bad_profile":
			return "Your wallet couldn't be read. Please sign in again"
		"conflict":
			return "Your account changed somewhere else. Sign in again to load the latest"
		"unavailable", "no_accounts":
			return "The shop is unavailable right now. Try again in a bit"
		"bad_item":
			return "That isn't for sale"
		"not_tester":
			return "That's for test accounts only"
		"bad_session", "no_account":
			return "Please sign in again"
		"taken_over":
			return "You signed in somewhere else, so you were signed out here"
	return "The shop couldn't do that right now. Please try again"


# --- Filling it in --------------------------------------------------------------------------------------------------

func refresh() -> void:
	var signed := Network.main.signed_in()
	_cover.visible = not signed or Network.main.wallet.is_empty()
	_cover_text.text = "Sign in to your PvP account to use the shop" if not signed else "Loading your wallet..."
	(_cover.get_child(0).get_child(1) as Button).visible = not signed
	var wallet := WalletRules.clean(Network.main.wallet)
	var bp: Dictionary = wallet["pass"]
	_owed = int(wallet["owed"])
	_tokens.text = _thousands(int(wallet["tokens"]))
	_gems.text = _thousands(int(wallet["gems"]))
	_test.visible = Network.main.wallet_tester and not SteamBuild.running()   # (never in Steam builds)
	var tier := WalletRules.tier_of(int(bp["xp"]))
	var claimable := 0
	var first_claim := 0
	for t in range(1, tier + 1):
		for track: String in ["free", "paid"]:
			if WalletRules.claim_problem(bp, track, t, _owed) == "":
				claimable += 1
				if first_claim == 0:
					first_claim = t
	if not _page_picked:
		_page = (maxi(first_claim if first_claim > 0 else tier + 1, 1) - 1) / PAGE
		_page = clampi(_page, 0, (WalletRules.TIERS - 1) / PAGE)
		_page_picked = true
	_season.text = str(WalletRules.SEASON["name"])
	_tier_badge.text = str(tier)
	_tier.text = "TIER %d OF %d" % [tier, WalletRules.TIERS] + ("" if PhoneStore.sells_here() else " · ENDS %s" % WalletRules.SEASON["ends"])
	var into := int(bp["xp"]) % WalletRules.XP_PER_TIER
	_xp.text = "PASS COMPLETE" if tier >= WalletRules.TIERS else "%d / %d XP TO TIER %d" % [into, WalletRules.XP_PER_TIER, tier + 1]
	_xp.tooltip_text = "%d XP" % int(bp["xp"])
	_hero_note.text = "%s ENDS %s" % [WalletRules.SEASON["name"], WalletRules.SEASON["ends"]] if _owed == 0 or not bp["paid"] \
		else "PAID REWARDS WAIT: %s GEMS OWED" % _thousands(_owed)
	_owed_note.visible = _owed > 0
	_owed_note.text = "YOU OWE %s GEMS FROM A REFUND. YOUR NEXT GEMS PAY IT OFF AND UNLOCK YOUR THINGS." % _thousands(_owed)
	_buy_pass.disabled = bp["paid"]
	UiKit.set_text(_buy_pass, "PAID PASS UNLOCKED" if bp["paid"] else "UNLOCK PAID PASS · %d" % WalletRules.PASS_GEMS)
	UiKit.set_text(_claim, "CLAIM %d REWARD%s" % [claimable, "" if claimable == 1 else "S"] if claimable > 0 else "NOTHING TO CLAIM")
	_claim.disabled = claimable == 0
	_fill_track(bp, tier)
	_strip.set_meta("tier", tier)
	_strip.set_meta("into", into)
	_strip.queue_redraw()
	_gems_soon.visible = not _selling_gems()
	for gems: int in _pack_buttons:
		var button: Button = _pack_buttons[gems]
		button.disabled = not GemStore.instance.ready_to_buy()
		if _selling_gems():
			button.tooltip_text = ""
		var price: String = GemStore.instance.prices.get(GemStore.product_id(gems), "")
		if price != "":   # (in the player's own money)
			UiKit.set_text(button, price)
	_fill_shop(_shop, wallet, "char", 6)
	_fill_shop(_gun_shop, wallet, "gun", 3)
	_fill_shop(_pet_shop, wallet, "pet", 3)
	var rows := int(Network.main.online_profile.get("stash_size", [8, OnlineProfile.STASH_ROWS[0]])[1])
	var price := WalletRules.stash_gems(rows)
	_stash_offer = {"name": "PvP stash space", "icon": "crate", "price": price, "currency": "gem"}
	_stash.disabled = price <= 0
	var next_rows := rows
	for r: int in OnlineProfile.STASH_ROWS:
		if r > rows:
			next_rows = r
			break
	_stash_offer["detail"] = "%d rows > %d rows" % [rows, next_rows]
	_stash_rows.text = "%d ROWS NOW" % rows if price <= 0 else "%d ROWS NOW  >  %d ROWS" % [rows, next_rows]
	UiKit.set_text(_stash, "YOUR STASH IS AT ITS BIGGEST" if price <= 0 else "+%d ROWS · %d" % [next_rows - rows, price])
	for b: Button in [_buy_pass, _claim, _stash]:
		UiKit.dim(b)


func _fill_track(bp: Dictionary, tier: int) -> void:
	for child in _track.get_children():
		child.free()
	var first := _page * PAGE + 1
	_prev.disabled = _page <= 0
	_next.disabled = first + PAGE > WalletRules.TIERS
	for track: String in ["free", "paid"] if PhoneStore.sells_here() else ["free"]:
		var side := Label.new()
		side.text = track.to_upper()
		HudStyle.style_label(side, 20)
		side.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		side.custom_minimum_size = Vector2(56, 0)
		side.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_theme_stylebox_override("normal", UiKit.box(Color("2b2f34") if track == "free" else Color("4a3577"), Color.BLACK, 2, 2))
		_track.add_child(side)
		for t in range(first, first + PAGE):
			_track.add_child(_tile(bp, track, t, tier))


## One reward on the pass: its icon and amount, the tier number, and a tick (claimed) or lock (paid pass not bought).
func _tile(bp: Dictionary, track: String, t: int, tier: int) -> Control:
	var tile := PanelContainer.new()
	tile.name = "Tier_%s_%d" % [track, t]
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0, 120)
	var reward := WalletRules.reward(track, t)
	if reward.is_empty():
		tile.modulate.a = 0.0
		return tile
	var got: bool = (bp["free"] if track == "free" else bp["paid_got"]).has(t)
	var problem := WalletRules.claim_problem(bp, track, t, _owed)
	var ready := problem == ""
	var face := UiKit.box(Color("2f353c") if track == "free" else Color("3a2b58"), HudStyle.HAZARD if ready else Color.BLACK, 3 if ready else 2, 3 if ready else 2)
	if ready:
		face.bg_color = face.bg_color.lerp(HudStyle.BRASS, 0.25)
	tile.add_theme_stylebox_override("panel", face)
	tile.tooltip_text = "Tier %d, %s track: %s%s" % [t, track, reward_text(reward), " (claimed)" if got else " (ready to claim)" if ready
		else " (waits until the %s gems owed are paid off)" % _thousands(_owed) if problem == "owed" else ""]
	if got:
		tile.modulate.a = 0.45
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 8)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(lines)
	if reward.has("own"):
		var pic := _portrait(str(reward["own"]))
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lines.add_child(pic)
	else:
		var icon := PixelIcons.rect(PixelIcons.for_reward(reward), 4)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lines.add_child(icon)
	var amount := Label.new()
	amount.text = _amount_text(reward)
	HudStyle.style_label(amount, 20)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(amount)
	var corner := Control.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(corner)
	var number := Label.new()
	number.text = str(t)
	HudStyle.style_label(number, 20, HudStyle.BRASS if t <= tier else HudStyle.INK_DIM)
	number.position = Vector2(4, -2)
	corner.add_child(number)
	var mark := "check" if got else "lock" if track == "paid" and (not bp["paid"] or _owed > 0) else ""
	if mark != "":
		var m := PixelIcons.rect(mark, 2)
		m.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		m.position = Vector2(-22, 4)
		corner.add_child(m)
	return tile


func _draw_strip() -> void:
	var tier := int(_strip.get_meta("tier", 0))
	var into := int(_strip.get_meta("into", 0))
	var first := _page * PAGE + 1
	var w := (_strip.size.x - 3.0 * (PAGE - 1)) / PAGE
	for i in PAGE:
		var t := first + i
		var r := Rect2(i * (w + 3.0), 0, w, _strip.size.y)
		_strip.draw_rect(r, Color.BLACK)
		var inside := r.grow(-2)
		_strip.draw_rect(inside, HudStyle.DEEP)
		var fill := 1.0 if t <= tier else float(into) / WalletRules.XP_PER_TIER if t == tier + 1 else 0.0
		if fill > 0.0:
			_strip.draw_rect(Rect2(inside.position, Vector2(inside.size.x * fill, inside.size.y)), HudStyle.BRASS)
			_strip.draw_rect(Rect2(inside.position, Vector2(inside.size.x * fill, 2)), HudStyle.BRASS_HI)


## Puts the cards for sale into `shop`: the `what` ones ("char", "gun" or "pet"), so many `across`.
func _fill_shop(shop: Control, wallet: Dictionary, what: String, across: int) -> void:
	for child in shop.get_children():
		child.free()
	for rarity: String in RARITY_ORDER:
		var info: Dictionary = WalletRules.RARITY[rarity]
		var grid := GridContainer.new()
		grid.columns = across
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		var ids := WalletRules.SHOP.keys().filter(func(k: String) -> bool:
			return (WalletRules.SHOP[k]["rarity"] == rarity and WalletRules.SHOP[k].has(what)
				and (PhoneStore.sells_here() or not WalletRules.price_of(k).has("gems"))))
		for id: String in ids:
			grid.add_child(_skin_card(id, info, wallet["owned"].has(id), wallet["locked"].has(id)))
		if grid.get_child_count() == 0:
			grid.free()
			continue
		var price := WalletRules.price_of(ids[0])
		shop.add_child(UiKit.heading("%s  ·  %s" % [info["name"], _price_words(price)], 30, info["color"]))
		shop.add_child(grid)


## One thing for sale. `locked`: owned, but bought with gems that were refunded, so it can't be used until they're paid off.
func _skin_card(id: String, info: Dictionary, owned: bool, locked: bool) -> Control:
	var item: Dictionary = WalletRules.SHOP[id]
	var color: Color = info["color"]
	var card := PanelContainer.new()
	card.name = "Card_" + id.replace(":", "_").replace("/", "_")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 215 if item.has("char") else 190)
	card.add_theme_stylebox_override("panel", UiKit.box(Color("16181b"), color, 2, 2))
	card.add_child(UiKit.glow(color, 0.45, Vector2(0.5, 0.6)))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	card.add_child(lines)
	var tag := UiKit.tag(str(info["name"]), color)
	tag.size_flags_horizontal = Control.SIZE_FILL
	lines.add_child(tag)
	var pic := _portrait(id)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(pic)
	var name_label := Label.new()
	name_label.text = str(item["name"])
	HudStyle.style_label(name_label, 20)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(name_label)
	var price := WalletRules.price_of(id)
	var gems := price.has("gems")
	var cost := "%d GEMS" % int(price["gems"]) if gems else "%d TOKENS" % int(price["tokens"])
	var button := UiKit.icon_button("OWNED" if owned else _thousands(int(price.get("gems", price.get("tokens", 0)))), "" if owned else "gem" if gems else "token",
		UiKit.GEM_FACE if gems else UiKit.TOKEN_TEAL, 20, 2)
	button.name = "Buy_" + id.replace(":", "_").replace("/", "_")
	button.tooltip_text = "%s: %s" % [item["name"], "you have it" if owned else cost]
	if locked:
		pic.modulate = Color(0.35, 0.35, 0.4)
		var why := UiKit.note("%s GEMS OWED" % _thousands(_owed), HudStyle.HAZARD)
		why.name = "Owed"
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(why)
		UiKit.set_text(button, "LOCKED")
		button.tooltip_text = "Locked: %s gems owed from a refund. Your next gems pay it off" % _thousands(_owed)
		button.pressed.connect(func() -> void: show_tab.call_deferred("gems"))   # (that draws the cards anew, this button too)
	elif owned and item.has("gun"):   # (a gun skin is put on right here)
		var worn: bool = GunSkins.worn(Profile.characters, Characters.owned_skins()).get(item["gun"], "") == item["skin"]
		UiKit.set_text(button, "IN USE" if worn else "USE")
		button.tooltip_text = "Back to the plain gun" if worn else "Put it on"
		button.pressed.connect(func() -> void: wear_gun_skin(item["gun"], "" if worn else str(item["skin"])))
	elif owned and item.has("pet"):
		var out: bool = PetLooks.allowed(Profile.characters.get("pet"), Characters.owned_skins()) == item["pet"]
		UiKit.set_text(button, "IN USE" if out else "USE")
		button.tooltip_text = "Back to the ginger cat" if out else "Have it live in your hideout"
		button.pressed.connect(func() -> void: pick_pet(PetLooks.FREE if out else str(item["pet"])))
	elif owned:
		button.disabled = true
	else:
		button.pressed.connect(func() -> void: _spend("shop_buy", {"id": id}, _offer(id)))
	UiKit.dim(button)
	var holder := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		holder.add_theme_constant_override("margin_" + side, 6)
	holder.add_child(button)
	lines.add_child(holder)
	return card


## What the purchase card shows for a skin or a pet, and its button to use it right away.
func _offer(id: String) -> Dictionary:
	var item: Dictionary = WalletRules.SHOP[id]
	var price := WalletRules.price_of(id)
	var gems := price.has("gems")
	var out := {"name": str(item["name"]), "price": int(price["gems"] if gems else price["tokens"]), "currency": "gem" if gems else "token",
		"texture": UiKit.portrait_texture(str(item.get("char", item.get("gun", "pet"))), str(item.get("skin", item.get("pet", ""))))}
	if item.has("gun"):
		out["detail"] = "%s skin" % ItemDB.display_name(item["gun"])
		out["use"] = ["PUT IT ON", wear_gun_skin.bind(item["gun"], str(item["skin"]))]
	elif item.has("pet"):
		out["detail"] = "Pet for your hideout"
		out["use"] = ["BRING IT HOME", pick_pet.bind(str(item["pet"]))]
	else:
		out["detail"] = "%s skin" % Characters.LIST[item["char"]]["name"]
		out["use"] = ["SEE IT ON", func() -> void:
			hideout.show_screen("characters")
			hideout.character_screen.look_at_character(item["char"])
			hideout.character_screen.pick_skin(str(item["skin"]))]
	return out


## Puts a gun skin on ("" = the plain gun), saves it, and tells the server (others see it from the next raid).
func wear_gun_skin(weapon: String, skin: String) -> void:
	GunSkins.wear(Profile.characters, weapon, skin)
	Network.main.set_look(Operators.to_text(Profile.look) + Characters.net_tag(Profile.characters))
	if hideout.has_method("save_now"):
		hideout.save_now()
	refresh()


## Has `look` (PetLooks.LOOKS) live in the hideout, and saves it. (The hideout swaps it as you leave the menu.)
func pick_pet(look: String) -> void:
	Profile.characters["pet"] = PetLooks.clean(look)
	if hideout.has_method("save_now"):
		hideout.save_now()
	refresh()


static func reward_text(reward: Dictionary) -> String:
	if reward.has("own"):
		return "%s + %d gems" % [str(WalletRules.SHOP.get(reward["own"], {}).get("name", "a skin")), int(reward.get("gems", 0))]
	if reward.has("tokens"):
		return "%d tokens" % int(reward["tokens"])
	if reward.has("gems"):
		return "%d gems" % int(reward["gems"])
	if reward.has("money"):
		return "$%d" % int(reward["money"])
	return ""


## The short amount under a reward's icon ("$5,000", "40", "+200").
static func _amount_text(reward: Dictionary) -> String:
	if reward.has("own"):
		return "+%d GEMS" % int(reward.get("gems", 0)) if int(reward.get("gems", 0)) > 0 else "SKIN"
	if reward.has("money"):
		return ItemDB.money(int(reward["money"]))
	return _thousands(int(reward.get("tokens", reward.get("gems", 0))))


static func _price_words(price: Dictionary) -> String:
	return "%s GEMS" % _thousands(int(price["gems"])) if price.has("gems") else "%s TOKENS" % _thousands(int(price.get("tokens", 0)))


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func _tier_name(t: int) -> String:
	return "TIER %d" % t


# --- Pieces ---------------------------------------------------------------------------------------------------------











func _arrow(text: String, step: int) -> Button:
	var b := Button.new()
	b.text = text
	b.name = "Prev" if step < 0 else "Next"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(34, 0)
	LootUI.style_button(b, 30, UiKit.PANEL_DARK)
	b.pressed.connect(func() -> void:
		_page = clampi(_page + step, 0, (WalletRules.TIERS - 1) / PAGE)
		refresh())
	return b


func _pill(parent: Control, icon: String, color: Color) -> Label:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 8))
	parent.add_child(pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	pill.add_child(row)
	row.add_child(PixelIcons.rect(icon, 2))
	var n := UiKit.heading("0", 30, color)
	n.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(n)
	return n


## A shop skin's picture.
func _portrait(id: String) -> TextureRect:
	var item: Dictionary = WalletRules.SHOP.get(id, {})
	return UiKit.portrait(str(item.get("char", item.get("gun", "pet"))), str(item.get("skin", item.get("pet", ""))))












