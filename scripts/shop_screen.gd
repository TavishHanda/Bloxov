class_name ShopScreen
extends Control
## The SHOP (0.40.0, WalletRules): your tokens and gems, the season's battle pass and the cosmetics shop. Account-wide,
## so it needs the PvP account (the server keeps the wallet; this screen only asks it). Left: the wallet and the gem
## packs (shown, not on sale yet). Middle: the pass, its tiers and CLAIM. Right: skins and the PvP stash upgrade.
## Spending gems asks once more on the same button (store rules: the price is always on it before you buy).

const SIDE_WIDTH := 320.0
const CONFIRM_TIME := 4.0
## Real-money gem packs are hidden until purchases exist (store rules: docs/STORE_RULES.md); flip when they go on sale.
const GEM_PACKS_ON := false

var hideout: Node
var _tokens: Label
var _gems: Label
var _test: Button
var _season: Label
var _tier: Label
var _bar: ProgressBar
var _buy_pass: Button
var _claim: Button
var _tiers: VBoxContainer
var _shop: VBoxContainer
var _stash: Button
var _cover: Control
var _cover_text: Label
## The gem button waiting for its second press, and until when.
var _armed: Button
var _armed_until := 0.0


func _init(menu: Node) -> void:
	hideout = menu
	name = "ShopScreen"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_top = 56
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color(0.1, 0.11, 0.1)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom", "top"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	margin.add_child(columns)

	var left := _panel(columns, SIDE_WIDTH)
	left.add_child(_heading("WALLET"))
	_tokens = _text(26, HudStyle.INK)
	_tokens.name = "Tokens"
	left.add_child(_tokens)
	_gems = _text(26, HudStyle.BRASS)
	_gems.name = "Gems"
	left.add_child(_gems)
	left.add_child(_text(14, HudStyle.INK_DIM, "Tokens are free: earn them on the battle pass. Gems are bought. Neither turns into money, and earned money never buys them." if GEM_PACKS_ON \
		else "Tokens are free: earn them on the battle pass. Neither turns into money, and earned money never buys them."))
	if GEM_PACKS_ON:
		left.add_child(_heading("GEMS", 24))
		for pack: Array in WalletRules.GEM_PACKS:
			var row := Button.new()
			row.text = "%d GEMS  %s" % [pack[0], WalletRules.price_text(pack[1])]
			row.disabled = true
			row.tooltip_text = "Not on sale yet"
			row.focus_mode = Control.FOCUS_NONE
			LootUI.style_button(row, 20)
			left.add_child(row)
		left.add_child(_text(14, HudStyle.INK_DIM, "Gem packs go on sale with the Steam release."))
	_test = Button.new()
	_test.name = "TestGems"
	_test.text = "TEST: +%d GEMS, +%d TOKENS" % [WalletRules.TEST_GEMS, WalletRules.TEST_TOKENS]
	_test.tooltip_text = "Test accounts only: free gems and tokens to try the shop"
	_test.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_test, 18)
	_test.pressed.connect(func() -> void: ask("test_gems"))
	left.add_child(_test)

	var middle := _panel(columns, 0.0)
	middle.get_parent().get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_season = _heading("")
	middle.add_child(_season)
	_tier = _text(22)
	middle.add_child(_tier)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	middle.add_child(_bar)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	middle.add_child(buttons)
	_buy_pass = Button.new()
	_buy_pass.name = "BuyPass"
	_buy_pass.focus_mode = Control.FOCUS_NONE
	_buy_pass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	LootUI.style_button(_buy_pass, 22, HudStyle.BRASS)
	_buy_pass.pressed.connect(func() -> void: _spend(_buy_pass, "pass_buy", {}))
	buttons.add_child(_buy_pass)
	_claim = Button.new()
	_claim.name = "Claim"
	_claim.focus_mode = Control.FOCUS_NONE
	_claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	LootUI.style_button(_claim, 22)
	_claim.pressed.connect(func() -> void: ask("pass_claim"))
	buttons.add_child(_claim)
	middle.add_child(_text(14, HudStyle.INK_DIM, "Pass XP comes from PvP raids: %d for playing one, %d more for getting out, and more for kills. The paid track is looks, tokens and gems only." % [WalletRules.XP_RAID, WalletRules.XP_EXTRACT]))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	middle.add_child(scroll)
	_tiers = VBoxContainer.new()
	_tiers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_tiers)

	var right := _panel(columns, SIDE_WIDTH)
	right.add_child(_heading("SHOP"))
	var shop_scroll := ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(shop_scroll)
	_shop = VBoxContainer.new()
	_shop.add_theme_constant_override("separation", 6)
	_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_scroll.add_child(_shop)
	right.add_child(_heading("PVP STASH", 24))
	_stash = Button.new()
	_stash.name = "StashGems"
	_stash.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_stash, 20)
	_stash.pressed.connect(func() -> void: _spend(_stash, "stash_gems", {}))
	right.add_child(_stash)
	right.add_child(_text(14, HudStyle.INK_DIM, "The same upgrades earned money buys at the stash. An expedition starts the PvP stash over."))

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
	_cover_text = _heading("")
	_cover_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_cover_text)
	var sign_in := Button.new()
	sign_in.name = "SignIn"
	sign_in.text = "SIGN IN"
	sign_in.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(sign_in, 26, HudStyle.HAZARD)
	sign_in.pressed.connect(func() -> void:
		if hideout.has_method("open_signin"):
			hideout.open_signin())
	center.add_child(sign_in)
	Network.main.account_result.connect(_on_result)


func open() -> void:
	visible = true
	_armed = null
	if Network.main.signed_in() and Network.main.wallet.is_empty():
		ask("wallet")
	refresh()


func _process(_delta: float) -> void:
	if _armed != null and Time.get_ticks_msec() / 1000.0 > _armed_until:
		_armed = null
		refresh()


## Sends a wallet action to the server (it answers through Network.account_result).
func ask(action: String, fields := {}) -> void:
	if Network.main.signed_in():
		Network.main.account(action, fields)


## A gem spend: the first press shows the price to confirm, the second buys.
func _spend(button: Button, action: String, fields: Dictionary) -> void:
	if _armed == button:
		_armed = null
		ask(action, fields)
		refresh()
		return
	if _armed != null and is_instance_valid(_armed):
		_armed.text = str(_armed.get_meta("label", _armed.text))
	button.set_meta("label", button.text)
	_armed = button
	_armed_until = Time.get_ticks_msec() / 1000.0 + CONFIRM_TIME
	button.text = "CONFIRM: SPEND %s?" % button.get_meta("price", "")


func _on_result(action: String, ok: bool, data: Dictionary) -> void:
	if not action in ["wallet", "pass_buy", "pass_claim", "shop_buy", "stash_gems", "test_gems"]:
		return
	if data.has("error") and action != "wallet":
		_say(_error_text(str(data["error"])))
	elif ok:
		match action:
			"pass_buy":
				_say("Battle pass unlocked")
			"pass_claim":
				_say("Rewards claimed" + (": $%d to your PvP stash" % int(data["money"]) if int(data.get("money", 0)) > 0 else ""))
			"shop_buy":
				_say("Bought")
			"stash_gems":
				_say("PvP stash upgraded")
			"wallet":
				if int(data.get("xp_gained", 0)) > 0:
					_say("+%d pass XP" % int(data["xp_gained"]))
	if visible:
		refresh()


func _say(text: String) -> void:
	if hideout.has_method("show_message"):
		hideout.show_message(text)


static func _error_text(code: String) -> String:
	match code:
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


func refresh() -> void:
	if _armed != null and (not is_instance_valid(_armed) or _shop.is_ancestor_of(_armed)):
		_armed = null   # (the shop's buttons are made again below)
	var signed := Network.main.signed_in()
	_cover.visible = not signed or Network.main.wallet.is_empty()
	_cover_text.text = "Sign in to your PvP account to use the shop" if not signed else "Loading your wallet..."
	(_cover.get_child(0).get_child(1) as Button).visible = not signed
	var wallet := WalletRules.clean(Network.main.wallet)
	var bp: Dictionary = wallet["pass"]
	_tokens.text = "%d TOKENS" % int(wallet["tokens"])
	_gems.text = "%d GEMS" % int(wallet["gems"])
	_test.visible = Network.main.wallet_tester and not SteamBuild.running()   # (never in Steam builds)
	var tier := WalletRules.tier_of(int(bp["xp"]))
	_season.text = "%s BATTLE PASS" % WalletRules.SEASON["name"]
	_tier.text = "TIER %d / %d   (ends %s)" % [tier, WalletRules.TIERS, WalletRules.SEASON["ends"]]
	_bar.max_value = WalletRules.XP_PER_TIER
	_bar.value = WalletRules.XP_PER_TIER if tier >= WalletRules.TIERS else int(bp["xp"]) % WalletRules.XP_PER_TIER
	_bar.tooltip_text = "%d XP" % int(bp["xp"])
	_buy_pass.set_meta("price", "%d GEMS" % WalletRules.PASS_GEMS)
	_buy_pass.disabled = bp["paid"]
	_buy_pass.text = "PAID TRACK UNLOCKED" if bp["paid"] else "UNLOCK PAID TRACK: %d GEMS" % WalletRules.PASS_GEMS
	var claimable := 0
	for t in range(1, tier + 1):
		for track: String in ["free", "paid"]:
			if WalletRules.claim_problem(bp, track, t) == "":
				claimable += 1
	_claim.text = "CLAIM REWARDS (%d)" % claimable
	_claim.disabled = claimable == 0
	_fill_tiers(bp, tier)
	_fill_shop(wallet)
	var rows := int(Network.main.online_profile.get("stash_size", [8, OnlineProfile.STASH_ROWS[0]])[1])
	var price := WalletRules.stash_gems(rows)
	_stash.set_meta("price", "%d GEMS" % price)
	_stash.disabled = price <= 0
	_stash.text = "STASH IS AT ITS BIGGEST" if price <= 0 else "+10 ROWS: %d GEMS" % price
	if _armed != null:
		_armed.text = "CONFIRM: SPEND %s?" % _armed.get_meta("price", "")


func _fill_tiers(bp: Dictionary, tier: int) -> void:
	for child in _tiers.get_children():
		child.queue_free()
	for t in range(1, WalletRules.TIERS + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var number := _text(18, HudStyle.BRASS if t <= tier else HudStyle.INK_DIM, "%d" % t)
		number.custom_minimum_size = Vector2(36, 0)
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(number)
		for track: String in ["free", "paid"]:
			var got: bool = (bp["free"] if track == "free" else bp["paid_got"]).has(t)
			var text := ("FREE  " if track == "free" else "PAID  ") + reward_text(WalletRules.reward(track, t))
			if got:
				text += "  (claimed)"
			var dim: bool = got or t > tier or (track == "paid" and not bp["paid"])
			var cell := _text(16, HudStyle.INK_DIM if dim else HudStyle.INK, text)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(cell)
		_tiers.add_child(row)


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


func _fill_shop(wallet: Dictionary) -> void:
	for child in _shop.get_children():
		child.queue_free()
	_shop.add_child(_text(14, HudStyle.INK_DIM, "See any skin on its character first: CHARACTERS > the skin's button."))
	for rarity: String in ["legendary", "epic", "rare", "uncommon"]:
		var info: Dictionary = WalletRules.RARITY[rarity]
		_shop.add_child(_text(16, info["color"], info["name"]))
		for id: String in WalletRules.SHOP:
			var item: Dictionary = WalletRules.SHOP[id]
			if item["rarity"] != rarity:
				continue
			var price := WalletRules.price_of(id)
			var cost := "%d TOKENS" % int(price["tokens"]) if price.has("tokens") else "%d GEMS" % int(price.get("gems", 0))
			var button := Button.new()
			button.name = "Buy_" + id.replace(":", "_").replace("/", "_")
			button.focus_mode = Control.FOCUS_NONE
			LootUI.style_button(button, 16)
			button.set_meta("price", cost)
			if wallet["owned"].has(id):
				button.text = "%s  (owned)" % item["name"]
				button.disabled = true
			else:
				button.text = "%s  %s" % [item["name"], cost]
				button.pressed.connect(func() -> void: _spend(button, "shop_buy", {"id": id}))
			_shop.add_child(button)


func _panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	LootUI.skin_panel(panel)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	return box


func _heading(text: String, size := 30) -> Label:
	var label := Label.new()
	label.text = text
	HudStyle.style_label(label, size)
	return label


func _text(size: int, color := HudStyle.INK, text := "") -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
