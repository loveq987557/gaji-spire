extends Control
## 「阿嬤的灶腳」休息點畫面（Rest Site）
## 提供三大選項：喝碗熱湯歇口氣（回血 35%）、在灶邊擦亮回憶（升級 1 張牌）、翻找袋縫（獲得 12 記憶碎片）。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

var _floor_num: int = 7
var _action_taken: bool = false
var _action_locked: bool = false

var _hp_lbl: Label = null
var _gold_lbl: Label = null
var _frag_lbl: Label = null
var _deck_btn: Button = null
var _relic_btn: Button = null
var _options_box: VBoxContainer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(payload: Dictionary = {}) -> void:
	_action_taken = false
	_action_locked = false
	_floor_num = int(payload.get("floor", maxi(1, GameState.current_floor)))

	for child in get_children():
		child.queue_free()

	var bg: Control = ThemeFactory.create_gaji_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var warm_shade := ColorRect.new()
	warm_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warm_shade.color = Color(0.11, 0.06, 0.05, 0.80)
	warm_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(warm_shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", 14)
	margin.add_child(root_col)

	root_col.add_child(_build_mini_hud())

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeckRelicOverlay.configure_mobile_scroll(scroll)
	root_col.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	content.add_theme_constant_override("separation", 16)
	scroll.add_child(content)

	# 灶腳溫馨主視覺卡片
	var hearth := PanelContainer.new()
	hearth.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#2a1b17"), Color("#e89e4c"), 18, 3))
	var h_pad := MarginContainer.new()
	h_pad.add_theme_constant_override("margin_left", 20)
	h_pad.add_theme_constant_override("margin_right", 20)
	h_pad.add_theme_constant_override("margin_top", 20)
	h_pad.add_theme_constant_override("margin_bottom", 20)
	hearth.add_child(h_pad)

	var h_col := VBoxContainer.new()
	h_col.add_theme_constant_override("separation", 12)
	h_pad.add_child(h_col)

	var icon_center := CenterContainer.new()
	var icon_box := PanelContainer.new()
	icon_box.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#3d2218"), Color("#ffb75e"), 26, 2))
	var ip := MarginContainer.new()
	ip.add_theme_constant_override("margin_left", 18)
	ip.add_theme_constant_override("margin_right", 18)
	ip.add_theme_constant_override("margin_top", 18)
	ip.add_theme_constant_override("margin_bottom", 18)
	icon_box.add_child(ip)
	ip.add_child(IconRenderer.create_icon("soup_bowl", Vector2(92, 92)))
	icon_center.add_child(icon_box)
	h_col.add_child(icon_center)

	var title_lbl := Label.new()
	title_lbl.text = "🔥 阿嬤的灶腳"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", Color("#ffe0a6"))
	h_col.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "紅磚大灶冒著溫熱白煙，鍋裡燉著阿嬤最拿手的排骨湯。\n「走累了吧？先在灶邊歇一下再繼續找阿嬤喔。」"
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 20)
	desc_lbl.add_theme_color_override("font_color", Color("#f2e4d3"))
	h_col.add_child(desc_lbl)
	content.add_child(hearth)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 14)
	content.add_child(_options_box)

	_build_rest_options()
	DeckRelicOverlay.enable_touch_pass_recursive(content)
	_refresh_hud()


func _build_mini_hud() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1d1720"), Color("#b5894a"), 14, 2))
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
	_gold_lbl.add_theme_font_size_override("font_size", 18)
	_gold_lbl.add_theme_color_override("font_color", Color("#ffd966"))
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


func _refresh_hud() -> void:
	_hp_lbl.text = "❤ %d/%d" % [GameState.hp, GameState.max_hp]
	_gold_lbl.text = "🪙 %d" % GameState.gold
	_frag_lbl.text = "✨ %d" % GameState.run_fragments
	_deck_btn.text = "牌組(%d)" % GameState.deck.size()
	_relic_btn.text = "舊物(%d)" % GameState.relics.size()


func _build_rest_options() -> void:
	for child in _options_box.get_children():
		child.queue_free()

	# 選項 1：喝碗熱湯歇口氣（回復 35% 最大生命）
	var heal_amt: int = maxi(1, int(round(float(GameState.max_hp) * 0.35)))
	var opt_heal := DeckRelicOverlay.make_choice_card(
		"🍲 喝碗熱湯歇口氣",
		"回復 35%% 最大生命（+%d 點生命，目前 %d / %d）" % [heal_amt, GameState.hp, GameState.max_hp],
		Color("#255736"),
		Color("#74e095"),
		true,
		24,
		19
	)
	(opt_heal.get_meta("button") as Button).pressed.connect(func():
		if _action_taken:
			return
		_action_taken = true
		DeckRelicOverlay.haptic_tap(24)
		var actual: int = GameState.heal_player(heal_amt)
		SfxManager.play("heal")
		_refresh_hud()
		_show_done_card(
			"熱騰騰的湯暖進胃裡，整個人重新充滿氣力！",
			"❤ 回復 %d 點生命（目前 %d / %d）" % [actual, GameState.hp, GameState.max_hp]
		)
	)
	_options_box.add_child(opt_heal)

	# 選項 2：在灶邊擦亮回憶（升級 1 張未升級卡牌）
	var upgradable: Array = _get_upgradable_cards()
	var can_upgrade: bool = not upgradable.is_empty()
	var opt_upg := DeckRelicOverlay.make_choice_card(
		"✨ 在灶邊擦亮回憶（升級 1 張卡牌）",
		"挑選牌組中 1 張尚未升級的卡牌進行強化（可升級 %d 張）" % upgradable.size() if can_upgrade else "牌組中所有卡牌皆已升級至最高狀態！",
		Color("#6e451e"),
		Color("#f5c26b"),
		can_upgrade,
		24,
		19
	)
	(opt_upg.get_meta("button") as Button).pressed.connect(func():
		if _action_taken:
			return
		DeckRelicOverlay.haptic_tap(18)
		SfxManager.play("click")
		_open_upgrade_picker(upgradable)
	)
	_options_box.add_child(opt_upg)

	# 選項 3：翻找袋縫（獲得 12 記憶碎片）
	var opt_frag := DeckRelicOverlay.make_choice_card(
		"🔎 翻找袋縫（獲得 12 記憶碎片）",
		"在紅綠藍尼龍袋縫裡仔細翻找，拾回散落的 12 枚記憶碎片（跨局永久保留）",
		Color("#1f446e"),
		Color("#7cc4ff"),
		true,
		24,
		19
	)
	(opt_frag.get_meta("button") as Button).pressed.connect(func():
		if _action_taken:
			return
		_action_taken = true
		DeckRelicOverlay.haptic_tap(24)
		GameState.add_fragments(12)
		SfxManager.play("coin")
		_refresh_hud()
		_show_done_card(
			"你在茄芷袋的角落摸到閃閃發亮的記憶光點，輕輕收進口袋。",
			"✨ 獲得 12 記憶碎片（本輪累積：%d）" % GameState.run_fragments
		)
	)
	_options_box.add_child(opt_frag)
	DeckRelicOverlay.enable_touch_pass_recursive(_options_box)


func _get_upgradable_cards() -> Array:
	var list: Array = []
	for entry in GameState.deck:
		if not bool(entry.get("upgraded", false)):
			var copy: Dictionary = entry.duplicate(true)
			var cid: String = str(entry.get("id", entry.get("card_id", "")))
			var upg_preview: Dictionary = DataRegistry.get_card(cid, true)
			if not upg_preview.is_empty():
				var new_cost: int = int(upg_preview.get("cost", copy.get("cost", 1)))
				var old_cost: int = int(copy.get("cost", 1))
				var cost_note: String = "（費用 %d → %d）" % [old_cost, new_cost] if new_cost != old_cost else ""
				copy["preview_text"] = "⬆ 升級後%s：%s" % [cost_note, str(upg_preview.get("description", ""))]
			list.append(copy)
	return list


func _open_upgrade_picker(upgradable_cards: Array) -> void:
	DeckRelicOverlay.show_card_picker(
		self,
		"選擇要擦亮的回憶卡牌",
		"點選任一張卡牌立即強化",
		upgradable_cards,
		func(uid: String):
			if _action_taken or uid.is_empty():
				return
			var card_name: String = "回憶卡牌"
			for entry in GameState.deck:
				if str(entry.get("uid", "")) == uid:
					card_name = str(entry.get("name", card_name))
					break
			if GameState.upgrade_card_by_uid(uid):
				_action_taken = true
				SfxManager.play("upgrade")
				_refresh_hud()
				_show_done_card(
					"灶火映照在回憶上，這張牌變得更加清晰動人！",
					"⬆ 已將《%s》升級為《%s+》！" % [card_name, card_name]
				)
	)


func _show_done_card(warm_msg: String, effect_summary: String) -> void:
	for child in _options_box.get_children():
		child.queue_free()

	var done_panel := PanelContainer.new()
	done_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#202a22"), Color("#7ce098"), 16, 2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	done_panel.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pad.add_child(v)

	var msg_lbl := Label.new()
	msg_lbl.text = warm_msg
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_lbl.add_theme_font_size_override("font_size", 22)
	msg_lbl.add_theme_color_override("font_color", Color("#f7eedc"))
	v.add_child(msg_lbl)

	var sum_lbl := Label.new()
	sum_lbl.text = effect_summary
	sum_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sum_lbl.add_theme_font_size_override("font_size", 20)
	sum_lbl.add_theme_color_override("font_color", Color("#ffe596"))
	v.add_child(sum_lbl)

	_options_box.add_child(done_panel)

	var cont_btn := ThemeFactory.make_button("繼續旅程", Color("#c83e3b"), 24, 72)
	cont_btn.pressed.connect(func():
		if _action_locked:
			return
		_action_locked = true
		DeckRelicOverlay.haptic_tap(20)
		SfxManager.play("click")
		screen_finished.emit("map", {})
	)
	_options_box.add_child(cont_btn)
	DeckRelicOverlay.enable_touch_pass_recursive(_options_box)
