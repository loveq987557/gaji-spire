extends Control
## 「阿嬤的柑仔店」商店畫面
## 販售 4 張精選卡牌（盡量涵蓋 4 系，45-90 銅板）、2 件未擁有阿嬤舊物（110-150 銅板），
## 以及 1 次「整理茄芷袋（移除 1 張牌，60 銅板）」服務。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

const REMOVE_CARD_PRICE: int = 60

var _hp_lbl: Label = null
var _gold_lbl: Label = null
var _frag_lbl: Label = null
var _deck_btn: Button = null
var _relic_btn: Button = null
var _banner_msg: Label = null

var _card_offers: Array = []
var _relic_offers: Array = []
var _remove_used: bool = false
var _remove_btn: Button = null
var _action_locked: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(_payload: Dictionary = {}) -> void:
	_action_locked = false
	_remove_used = false
	_card_offers.clear()
	_relic_offers.clear()

	_roll_merchandise()

	for child in get_children():
		child.queue_free()

	var bg: Control = ThemeFactory.create_gaji_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.09, 0.06, 0.05, 0.80)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", 12)
	margin.add_child(root_col)

	root_col.add_child(_build_mini_hud())
	root_col.add_child(_build_shop_header())

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeckRelicOverlay.configure_mobile_scroll(scroll)
	root_col.add_child(scroll)

	var shelf := VBoxContainer.new()
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.mouse_filter = Control.MOUSE_FILTER_PASS
	shelf.add_theme_constant_override("separation", 14)
	scroll.add_child(shelf)

	# 區塊一：精選卡牌（4 張）
	shelf.add_child(_make_section_label("🃏 古早味精選卡牌"))
	for offer in _card_offers:
		shelf.add_child(_build_card_offer_row(offer))

	# 區塊二：阿嬤珍藏舊物（2 件）
	shelf.add_child(_make_section_label("🎒 阿嬤珍藏舊物"))
	if _relic_offers.is_empty():
		var empty_r := Label.new()
		empty_r.text = "架上的舊物都已經被你收進袋子裡囉！"
		empty_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_r.add_theme_font_size_override("font_size", 19)
		empty_r.add_theme_color_override("font_color", Color("#c7bfb5"))
		shelf.add_child(empty_r)
	else:
		for offer in _relic_offers:
			shelf.add_child(_build_relic_offer_row(offer))

	# 區塊三：整理茄芷袋（移除 1 張牌）
	shelf.add_child(_make_section_label("🧹 柑仔店整理服務"))
	shelf.add_child(_build_remove_service_card())
	DeckRelicOverlay.enable_touch_pass_recursive(shelf)

	# 底部離開按鈕
	var leave_btn := ThemeFactory.make_button("離開柑仔店", Color("#c83e3b"), 24, 70)
	leave_btn.pressed.connect(func():
		if _action_locked:
			return
		_action_locked = true
		DeckRelicOverlay.haptic_tap(20)
		SfxManager.play("click")
		screen_finished.emit("map", {})
	)
	root_col.add_child(leave_btn)

	_refresh_all()


func _roll_merchandise() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# 盡量從 4 大分類各抽 1 張非起始卡
	var used_card_ids: Array = []
	for cat in ["food", "animal", "plant", "item"]:
		var picks: Array = DataRegistry.get_random_cards(1, cat, true)
		if picks.is_empty():
			picks = DataRegistry.get_random_cards(1, "", true)
		if not picks.is_empty():
			var c: Dictionary = picks[0]
			var cid: String = str(c.get("id", ""))
			if not (cid in used_card_ids):
				used_card_ids.append(cid)
				_card_offers.append({
					"card": c,
					"price": _card_price_for_rarity(str(c.get("rarity", "common")), rng),
					"sold": false,
					"button": null
				})

	# 若不足 4 張則隨機補齊
	var guard: int = 0
	while _card_offers.size() < 4 and guard < 12:
		guard += 1
		var extra: Array = DataRegistry.get_random_cards(1, "", true)
		if extra.is_empty():
			break
		var c: Dictionary = extra[0]
		var cid: String = str(c.get("id", ""))
		if cid in used_card_ids:
			continue
		used_card_ids.append(cid)
		_card_offers.append({
			"card": c,
			"price": _card_price_for_rarity(str(c.get("rarity", "common")), rng),
			"sold": false,
			"button": null
		})

	# 抽取 2 件未擁有的阿嬤舊物
	var excluded_relics: Array = GameState.relics.duplicate()
	for _i in range(2):
		var r: Dictionary = DataRegistry.get_random_relic(excluded_relics)
		if r.is_empty():
			break
		var rid: String = str(r.get("id", ""))
		excluded_relics.append(rid)
		_relic_offers.append({
			"relic": r,
			"price": rng.randi_range(110, 150),
			"sold": false,
			"button": null
		})


func _card_price_for_rarity(rarity: String, rng: RandomNumberGenerator) -> int:
	match rarity:
		"rare":
			return rng.randi_range(80, 90)
		"uncommon":
			return rng.randi_range(62, 76)
		_:
			return rng.randi_range(45, 58)


func _build_mini_hud() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1d1720"), Color("#d4a259"), 14, 2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pad.add_child(row)

	_hp_lbl = Label.new()
	_hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_lbl.add_theme_font_size_override("font_size", 18)
	_hp_lbl.add_theme_color_override("font_color", Color("#ff8b8b"))
	row.add_child(_hp_lbl)

	_gold_lbl = Label.new()
	_gold_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold_lbl.add_theme_font_size_override("font_size", 20)
	_gold_lbl.add_theme_color_override("font_color", Color("#ffe066"))
	row.add_child(_gold_lbl)

	_frag_lbl = Label.new()
	_frag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frag_lbl.add_theme_font_size_override("font_size", 18)
	_frag_lbl.add_theme_color_override("font_color", Color("#94d4ff"))
	row.add_child(_frag_lbl)

	_deck_btn = ThemeFactory.make_button("牌組", Color("#1f5c99"), 18, 60)
	_deck_btn.custom_minimum_size = Vector2(102, 60)
	_deck_btn.pressed.connect(func():
		DeckRelicOverlay.haptic_tap(16)
		SfxManager.play("click")
		DeckRelicOverlay.show_deck(self, "目前牌組", GameState.deck)
	)
	row.add_child(_deck_btn)

	_relic_btn = ThemeFactory.make_button("舊物", Color("#2d7d46"), 18, 60)
	_relic_btn.custom_minimum_size = Vector2(102, 60)
	_relic_btn.pressed.connect(func():
		DeckRelicOverlay.haptic_tap(16)
		SfxManager.play("click")
		DeckRelicOverlay.show_relics(self)
	)
	row.add_child(_relic_btn)

	return panel


func _build_shop_header() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#2e1e18"), Color("#e8a846"), 16, 2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(pad)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	pad.add_child(hbox)

	hbox.add_child(IconRenderer.create_icon("candy_jar", Vector2(58, 58)))

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	hbox.add_child(col)

	var title := Label.new()
	title.text = "🏪 阿嬤的柑仔店"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffe3a3"))
	col.add_child(title)

	_banner_msg = Label.new()
	_banner_msg.text = "「來喔來喔！銅板拿出來，古早味好貨隨你挑，俗擱大碗啦！」"
	_banner_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_msg.add_theme_font_size_override("font_size", 17)
	_banner_msg.add_theme_color_override("font_color", Color("#ebd9c3"))
	col.add_child(_banner_msg)

	return panel


func _make_section_label(txt: String) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color("#ffd88a"))
	return lbl


func _build_card_offer_row(offer: Dictionary) -> Control:
	var card: Dictionary = offer["card"]
	var price: int = int(offer["price"])
	var category: String = str(card.get("category", "item"))
	var cat_col: Color = ThemeFactory.get_category_color(category)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#241e28"), cat_col, 14, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	top.add_child(IconRenderer.create_icon(str(card.get("icon", "card")), Vector2(52, 52)))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	top.add_child(info)

	var title_lbl := Label.new()
	title_lbl.text = "[%d費] %s（%s）" % [int(card.get("cost", 1)), str(card.get("name", "卡牌")), ThemeFactory.get_category_label(category)]
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color("#fff5e0"))
	info.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(card.get("description", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 18)
	desc_lbl.add_theme_color_override("font_color", Color("#e0d8ce"))
	info.add_child(desc_lbl)

	var buy_btn := ThemeFactory.make_button("購買・🪙 %d 銅板" % price, Color("#2d7d46"), 20, 64)
	buy_btn.pressed.connect(func():
		if offer["sold"] or GameState.gold < price:
			return
		GameState.change_gold(-price)
		GameState.add_card(str(card.get("id", "")), false)
		offer["sold"] = true
		DeckRelicOverlay.haptic_tap(24)
		SfxManager.play("coin")
		_banner_msg.text = "「多謝惠顧！《%s》已經幫你裝進茄芷袋囉！」" % str(card.get("name", "卡牌"))
		_refresh_all()
	)
	v.add_child(buy_btn)
	offer["button"] = buy_btn

	return panel


func _build_relic_offer_row(offer: Dictionary) -> Control:
	var relic: Dictionary = offer["relic"]
	var price: int = int(offer["price"])

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#282022"), Color("#e0b15e"), 14, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	top.add_child(IconRenderer.create_icon(str(relic.get("icon", "gaji_bag")), Vector2(56, 56)))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	top.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = str(relic.get("name", "阿嬤舊物"))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color("#ffe19c"))
	info.add_child(name_lbl)

	var eff_lbl := Label.new()
	eff_lbl.text = str(relic.get("effect_text", ""))
	eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff_lbl.add_theme_font_size_override("font_size", 18)
	eff_lbl.add_theme_color_override("font_color", Color("#a9e6bc"))
	info.add_child(eff_lbl)

	var buy_btn := ThemeFactory.make_button("收藏舊物・🪙 %d 銅板" % price, Color("#a36b22"), 20, 64)
	buy_btn.pressed.connect(func():
		if offer["sold"] or GameState.gold < price:
			return
		GameState.change_gold(-price)
		GameState.add_relic(str(relic.get("id", "")))
		offer["sold"] = true
		DeckRelicOverlay.haptic_tap(28)
		SfxManager.play("upgrade")
		_banner_msg.text = "「這件《%s》可是阿嬤的寶貝，故事館也同步解鎖囉！」" % str(relic.get("name", "舊物"))
		_refresh_all()
	)
	v.add_child(buy_btn)
	offer["button"] = buy_btn

	return panel


func _build_remove_service_card() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1d2633"), Color("#5ea9e8"), 14, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)

	var title_lbl := Label.new()
	title_lbl.text = "整理茄芷袋（移除 1 張牌，%d 銅板）" % REMOVE_CARD_PRICE
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color("#d6eeff"))
	v.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "從目前牌組中清掉 1 張不需要的牌，讓抽牌更精準俐落（每次造訪限用 1 次）。"
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 18)
	desc_lbl.add_theme_color_override("font_color", Color("#cad6e3"))
	v.add_child(desc_lbl)

	_remove_btn = ThemeFactory.make_button("整理茄芷袋・🪙 %d 銅板" % REMOVE_CARD_PRICE, Color("#1f5c99"), 20, 64)
	_remove_btn.pressed.connect(func():
		if _remove_used or GameState.gold < REMOVE_CARD_PRICE or GameState.deck.size() <= 1:
			return
		DeckRelicOverlay.haptic_tap(18)
		SfxManager.play("click")
		DeckRelicOverlay.show_card_picker(
			self,
			"選擇要移出茄芷袋的卡牌",
			"花費 %d 銅板移除 1 張牌" % REMOVE_CARD_PRICE,
			GameState.deck,
			func(uid: String):
				if _remove_used or uid.is_empty() or GameState.gold < REMOVE_CARD_PRICE:
					return
				var removed_name: String = "卡牌"
				for entry in GameState.deck:
					if str(entry.get("uid", "")) == uid:
						removed_name = str(entry.get("name", removed_name))
						break
				if GameState.remove_card_by_uid(uid):
					GameState.change_gold(-REMOVE_CARD_PRICE)
					_remove_used = true
					SfxManager.play("coin")
					_banner_msg.text = "「袋子清清爽爽！已經把《%s》整理出來囉。」" % removed_name
					_refresh_all()
		)
	)
	v.add_child(_remove_btn)
	return panel


func _refresh_all() -> void:
	_hp_lbl.text = "❤ %d/%d" % [GameState.hp, GameState.max_hp]
	_gold_lbl.text = "🪙 %d" % GameState.gold
	_frag_lbl.text = "✨ %d" % GameState.run_fragments
	_deck_btn.text = "牌組(%d)" % GameState.deck.size()
	_relic_btn.text = "舊物(%d)" % GameState.relics.size()

	for offer in _card_offers:
		var btn: Button = offer.get("button")
		if btn == null:
			continue
		var price: int = int(offer["price"])
		if bool(offer["sold"]):
			btn.text = "已售出"
			btn.disabled = true
		elif GameState.gold < price:
			btn.text = "銅板不足（需 %d 銅板）" % price
			btn.disabled = true
		else:
			btn.text = "購買・🪙 %d 銅板" % price
			btn.disabled = false

	for offer in _relic_offers:
		var btn: Button = offer.get("button")
		if btn == null:
			continue
		var price: int = int(offer["price"])
		if bool(offer["sold"]):
			btn.text = "已售出"
			btn.disabled = true
		elif GameState.gold < price:
			btn.text = "銅板不足（需 %d 銅板）" % price
			btn.disabled = true
		else:
			btn.text = "收藏舊物・🪙 %d 銅板" % price
			btn.disabled = false

	if _remove_btn != null:
		if _remove_used:
			_remove_btn.text = "已售出（本次已整理）"
			_remove_btn.disabled = true
		elif GameState.deck.size() <= 1:
			_remove_btn.text = "至少需保留 1 張牌"
			_remove_btn.disabled = true
		elif GameState.gold < REMOVE_CARD_PRICE:
			_remove_btn.text = "銅板不足（需 %d 銅板）" % REMOVE_CARD_PRICE
			_remove_btn.disabled = true
		else:
			_remove_btn.text = "整理茄芷袋・🪙 %d 銅板" % REMOVE_CARD_PRICE
			_remove_btn.disabled = false
