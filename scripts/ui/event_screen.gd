extends Control
## 渡口 NPC 奇遇事件畫面（淡水、旗津、安平、大稻埕、鹿港等台灣渡口故事）
## 支援所有事件條件檢查與 10 種結果類型，完整回饋數值變化並防呆。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

var _event_data: Dictionary = {}
var _floor_num: int = 1
var _choice_taken: bool = false
var _action_locked: bool = false

var _hp_lbl: Label = null
var _gold_lbl: Label = null
var _frag_lbl: Label = null
var _deck_btn: Button = null
var _relic_btn: Button = null
var _choices_box: VBoxContainer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(payload: Dictionary = {}) -> void:
	_choice_taken = false
	_action_locked = false
	_floor_num = int(payload.get("floor", maxi(1, GameState.current_floor)))

	_event_data = DataRegistry.get_random_event(GameState.seen_events)
	if _event_data.is_empty():
		_event_data = _make_fallback_event()
	else:
		var eid: String = str(_event_data.get("id", ""))
		if not eid.is_empty() and not (eid in GameState.seen_events):
			GameState.seen_events.append(eid)

	for child in get_children():
		child.queue_free()

	var bg: Control = ThemeFactory.create_gaji_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.06, 0.08, 0.12, 0.80)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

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

	# 地點與年代徽章
	var era: Dictionary = DataRegistry.get_era(_floor_num)
	var loc_row := HBoxContainer.new()
	loc_row.alignment = BoxContainer.ALIGNMENT_CENTER
	loc_row.add_theme_constant_override("separation", 10)
	content.add_child(loc_row)

	var loc_badge := PanelContainer.new()
	loc_badge.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#19344c"), Color("#5fb0e8"), 18, 2))
	var loc_lbl := Label.new()
	loc_lbl.text = "  📍 %s・第 %d 層（%s）  " % [str(_event_data.get("location", "神秘渡口")), _floor_num, str(era.get("year", ""))]
	loc_lbl.add_theme_font_size_override("font_size", 18)
	loc_lbl.add_theme_color_override("font_color", Color("#cde9ff"))
	loc_badge.add_child(loc_lbl)
	loc_row.add_child(loc_badge)

	# NPC 圖示與故事卡片
	var story_card := PanelContainer.new()
	story_card.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#201c26"), Color("#d4a259"), 18, 3))
	var s_pad := MarginContainer.new()
	s_pad.add_theme_constant_override("margin_left", 20)
	s_pad.add_theme_constant_override("margin_right", 20)
	s_pad.add_theme_constant_override("margin_top", 20)
	s_pad.add_theme_constant_override("margin_bottom", 20)
	story_card.add_child(s_pad)

	var s_col := VBoxContainer.new()
	s_col.add_theme_constant_override("separation", 14)
	s_pad.add_child(s_col)

	var npc_center := CenterContainer.new()
	var icon_frame := PanelContainer.new()
	icon_frame.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#2d2633"), Color("#e8be6b"), 24, 2))
	var icon_pad := MarginContainer.new()
	icon_pad.add_theme_constant_override("margin_left", 16)
	icon_pad.add_theme_constant_override("margin_right", 16)
	icon_pad.add_theme_constant_override("margin_top", 16)
	icon_pad.add_theme_constant_override("margin_bottom", 16)
	icon_frame.add_child(icon_pad)
	icon_pad.add_child(IconRenderer.create_icon(str(_event_data.get("icon", "ferry")), Vector2(92, 92)))
	npc_center.add_child(icon_frame)
	s_col.add_child(npc_center)

	var npc_lbl := Label.new()
	npc_lbl.text = str(_event_data.get("npc_name", "渡口旅人"))
	npc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	npc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	npc_lbl.add_theme_font_size_override("font_size", 28)
	npc_lbl.add_theme_color_override("font_color", Color("#ffe3a3"))
	s_col.add_child(npc_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(_event_data.get("description", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 21)
	desc_lbl.add_theme_color_override("font_color", Color("#f2ebe0"))
	s_col.add_child(desc_lbl)
	content.add_child(story_card)

	# 選項 / 結果區
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 12)
	content.add_child(_choices_box)

	_build_choice_buttons()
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


func _build_choice_buttons() -> void:
	for child in _choices_box.get_children():
		child.queue_free()

	var choices: Array = _event_data.get("choices", [])
	for choice in choices:
		var cond: Dictionary = choice.get("condition", {}) if (choice.get("condition") is Dictionary) else {}
		var min_gold: int = int(cond.get("min_gold", 0))
		var can_choose: bool = GameState.gold >= min_gold

		var label_text: String = str(choice.get("label", "繼續"))
		var hint_text: String = str(choice.get("hint", ""))
		if not can_choose:
			hint_text += "（銅板不足，需要 %d 銅板）" % min_gold

		var card: PanelContainer = DeckRelicOverlay.make_choice_card(
			label_text,
			hint_text,
			Color("#233a52"),
			Color("#6cb8f0"),
			can_choose,
			22,
			18
		)
		var btn: Button = card.get_meta("button")
		btn.pressed.connect(func():
			_execute_choice(choice)
		)
		_choices_box.add_child(card)
	DeckRelicOverlay.enable_touch_pass_recursive(_choices_box)


func _execute_choice(choice: Dictionary) -> void:
	if _choice_taken:
		return
	_choice_taken = true
	DeckRelicOverlay.haptic_tap(22)

	var summaries: Array = []
	var outcomes: Array = choice.get("outcomes", [])
	var played_sfx: String = "click"

	for outcome in outcomes:
		if not (outcome is Dictionary):
			continue
		var otype: String = str(outcome.get("type", "nothing"))
		var val: int = int(outcome.get("value", 0))
		match otype:
			"gold":
				GameState.change_gold(val)
				if val > 0:
					summaries.append("🪙 獲得 %d 銅板" % val)
					played_sfx = "coin"
				elif val < 0:
					summaries.append("🪙 花費 %d 銅板" % abs(val))
					played_sfx = "coin"
			"heal":
				var healed: int = GameState.heal_player(val)
				summaries.append("❤ 回復 %d 點生命" % healed)
				played_sfx = "heal"
			"damage":
				var dmg: int = GameState.damage_player(val)
				summaries.append("💥 受到 %d 點傷害" % dmg)
				played_sfx = "hit"
			"max_hp":
				GameState.increase_max_hp(val)
				if val >= 0:
					summaries.append("❤ 最大生命 +%d" % val)
					played_sfx = "heal"
				else:
					summaries.append("💔 最大生命 %d" % val)
					played_sfx = "hit"
			"fragments":
				GameState.add_fragments(val)
				summaries.append("✨ 獲得 %d 記憶碎片" % val)
				played_sfx = "upgrade"
			"add_random_card":
				var cat: String = str(outcome.get("category", ""))
				var picks: Array = DataRegistry.get_random_cards(1, cat, true)
				if picks.is_empty():
					picks = DataRegistry.get_random_cards(1, "", true)
				if not picks.is_empty():
					var cid: String = str(picks[0].get("id", ""))
					var added: Dictionary = GameState.add_card(cid, false)
					if not added.is_empty():
						summaries.append("🃏 獲得卡牌：《%s》" % str(added.get("name", cid)))
						played_sfx = "card_play"
			"upgrade_random_card":
				var candidates: Array = []
				for entry in GameState.deck:
					if not bool(entry.get("upgraded", false)):
						candidates.append(entry)
				if not candidates.is_empty():
					var rng := RandomNumberGenerator.new()
					rng.randomize()
					var target_entry: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
					var uid: String = str(target_entry.get("uid", ""))
					var old_name: String = str(target_entry.get("name", "卡牌"))
					if GameState.upgrade_card_by_uid(uid):
						summaries.append("⬆ 升級卡牌：《%s+》" % old_name)
						played_sfx = "upgrade"
				else:
					summaries.append("✨ 牌組已全部升級完畢！")
			"remove_random_card":
				if GameState.deck.size() > 1:
					var rng := RandomNumberGenerator.new()
					rng.randomize()
					var target_entry: Dictionary = GameState.deck[rng.randi_range(0, GameState.deck.size() - 1)]
					var uid: String = str(target_entry.get("uid", ""))
					var old_name: String = str(target_entry.get("name", "卡牌"))
					if GameState.remove_card_by_uid(uid):
						summaries.append("🗑 移除卡牌：《%s》" % old_name)
				else:
					summaries.append("🃏 袋裡只剩最後一張牌，無法再移除了。")
			"add_random_relic":
				var relic: Dictionary = DataRegistry.get_random_relic(GameState.relics)
				if not relic.is_empty():
					var rid: String = str(relic.get("id", ""))
					if GameState.add_relic(rid):
						summaries.append("🎒 獲得阿嬤舊物：《%s》" % str(relic.get("name", rid)))
						played_sfx = "upgrade"
				else:
					GameState.change_gold(30)
					summaries.append("🪙 所有舊物皆已收藏，改獲 30 銅板！")
					played_sfx = "coin"
			"nothing":
				summaries.append("🌿 平安揮手告別渡口。")
			_:
				pass

	SfxManager.play(played_sfx)
	_refresh_hud()
	_show_outcome_panel(str(choice.get("result_text", "這段渡口回憶深深印在腦海裡。")), summaries)


func _show_outcome_panel(result_text: String, summaries: Array) -> void:
	for child in _choices_box.get_children():
		child.queue_free()

	var result_panel := PanelContainer.new()
	result_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1e2824"), Color("#6ad48b"), 16, 2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	result_panel.add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	pad.add_child(col)

	var res_lbl := Label.new()
	res_lbl.text = result_text
	res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	res_lbl.add_theme_font_size_override("font_size", 21)
	res_lbl.add_theme_color_override("font_color", Color("#f5efe4"))
	col.add_child(res_lbl)

	if not summaries.is_empty():
		var sum_box := PanelContainer.new()
		sum_box.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#151c1a"), Color("#4d8a65"), 12, 1))
		var sp := MarginContainer.new()
		sp.add_theme_constant_override("margin_left", 14)
		sp.add_theme_constant_override("margin_right", 14)
		sp.add_theme_constant_override("margin_top", 10)
		sp.add_theme_constant_override("margin_bottom", 10)
		sum_box.add_child(sp)

		var sum_lbl := Label.new()
		sum_lbl.text = "\n".join(summaries)
		sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sum_lbl.add_theme_font_size_override("font_size", 20)
		sum_lbl.add_theme_color_override("font_color", Color("#ffe79e"))
		sp.add_child(sum_lbl)
		col.add_child(sum_box)

	_choices_box.add_child(result_panel)

	var died: bool = GameState.hp <= 0
	var next_label: String = "意識漸漸模糊……" if died else "繼續深入袋底"
	var next_color: Color = Color("#8c2d2d") if died else Color("#2d7d46")
	var next_btn := ThemeFactory.make_button(next_label, next_color, 24, 72)
	next_btn.pressed.connect(func():
		if _action_locked:
			return
		_action_locked = true
		DeckRelicOverlay.haptic_tap(20)
		SfxManager.play("click")
		if died:
			screen_finished.emit("defeat", {"victory": false})
		else:
			screen_finished.emit("map", {})
	)
	_choices_box.add_child(next_btn)
	DeckRelicOverlay.enable_touch_pass_recursive(_choices_box)


func _make_fallback_event() -> Dictionary:
	return {
		"id": "fallback_ferry",
		"npc_name": "霧中擺渡人",
		"location": "懷舊古渡口",
		"icon": "ferry",
		"description": "迷霧散開，一位慈祥的擺渡阿伯遞來一碗熱薑茶：「少年仔，路還長，先暖暖身子再走！」",
		"choices": [
			{
				"label": "道謝並喝下熱薑茶",
				"hint": "回復 15 點生命",
				"outcomes": [{"type": "heal", "value": 15}],
				"result_text": "薑茶微辣回甘，整個人都精神起來了！"
			},
			{
				"label": "向阿伯打聽阿嬤的消息",
				"hint": "獲得 10 記憶碎片",
				"outcomes": [{"type": "fragments", "value": 10}],
				"result_text": "阿伯指著袋底方向笑說：「一直往下走，聞到滷肉香就到了！」"
			}
		]
	}
