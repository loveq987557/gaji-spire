extends Control
## 現實世界「阿嬤的房間」記憶碎片升級中樞 & 阿嬤舊物故事館
## 玩家可花費跨局保留的記憶碎片強化初始能力，並翻閱所有 14 件阿嬤舊物的溫馨故事。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

var _active_tab: String = "upgrades" # "upgrades" | "stories"
var _fragments_lbl: Label = null
var _feedback_lbl: Label = null
var _content_box: VBoxContainer = null
var _tab_upgrade_btn: Button = null
var _tab_story_btn: Button = null
var _action_locked: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(payload: Dictionary = {}) -> void:
	_action_locked = false
	_active_tab = str(payload.get("tab", "upgrades"))
	for child in get_children():
		child.queue_free()

	# 溫暖夜晚房間底色搭配淡淡茄芷袋底紋
	var bg: Control = ThemeFactory.create_gaji_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var overlay_tint := ColorRect.new()
	overlay_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_tint.color = Color(0.08, 0.06, 0.09, 0.78)
	overlay_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay_tint)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", 14)
	margin.add_child(root_col)

	# 頂部房間橫幅 + 記憶碎片餘額
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#221b20"), Color("#d4a259"), 16, 2))
	var h_pad := MarginContainer.new()
	h_pad.add_theme_constant_override("margin_left", 18)
	h_pad.add_theme_constant_override("margin_right", 18)
	h_pad.add_theme_constant_override("margin_top", 14)
	h_pad.add_theme_constant_override("margin_bottom", 14)
	header_panel.add_child(h_pad)

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 12)
	h_pad.add_child(h_row)

	var room_icon: Control = IconRenderer.create_icon("gaji_bag", Vector2(58, 58))
	h_row.add_child(room_icon)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_lbl := Label.new()
	title_lbl.text = "阿嬤的房間"
	title_lbl.add_theme_font_size_override("font_size", 30)
	title_lbl.add_theme_color_override("font_color", Color("#ffe7b3"))
	title_col.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "床頭小夜燈亮著，把帶回來的記憶碎片縫進心裡。"
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 17)
	desc_lbl.add_theme_color_override("font_color", Color("#cec4b8"))
	title_col.add_child(desc_lbl)
	h_row.add_child(title_col)

	var frag_badge := PanelContainer.new()
	frag_badge.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1b2a40"), Color("#6bb6ff"), 14, 2))
	var f_pad := MarginContainer.new()
	f_pad.add_theme_constant_override("margin_left", 14)
	f_pad.add_theme_constant_override("margin_right", 14)
	f_pad.add_theme_constant_override("margin_top", 8)
	f_pad.add_theme_constant_override("margin_bottom", 8)
	frag_badge.add_child(f_pad)

	_fragments_lbl = Label.new()
	_fragments_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fragments_lbl.add_theme_font_size_override("font_size", 22)
	_fragments_lbl.add_theme_color_override("font_color", Color("#a9dcff"))
	f_pad.add_child(_fragments_lbl)
	h_row.add_child(frag_badge)
	root_col.add_child(header_panel)

	# 分頁切換按鈕：記憶碎片升級 vs 阿嬤舊物故事館
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 12)
	root_col.add_child(tab_row)

	_tab_upgrade_btn = ThemeFactory.make_button("✨ 記憶碎片升級", Color("#1f5c99"), 21, 64)
	_tab_upgrade_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_upgrade_btn.pressed.connect(func():
		DeckRelicOverlay.haptic_tap(16)
		SfxManager.play("click")
		_active_tab = "upgrades"
		_refresh_view()
	)
	tab_row.add_child(_tab_upgrade_btn)

	_tab_story_btn = ThemeFactory.make_button("📖 阿嬤舊物故事館", Color("#7c4f2b"), 21, 64)
	_tab_story_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_story_btn.pressed.connect(func():
		DeckRelicOverlay.haptic_tap(16)
		SfxManager.play("click")
		_active_tab = "stories"
		_refresh_view()
	)
	tab_row.add_child(_tab_story_btn)

	# 提示回饋文字
	_feedback_lbl = Label.new()
	_feedback_lbl.text = ""
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 19)
	_feedback_lbl.add_theme_color_override("font_color", Color("#9af0a6"))
	_feedback_lbl.visible = false
	root_col.add_child(_feedback_lbl)

	# 捲動主體內容區
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeckRelicOverlay.configure_mobile_scroll(scroll)
	root_col.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_content_box)

	# 底部固定導覽按鈕
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 14)
	root_col.add_child(bottom_row)

	var back_btn := ThemeFactory.make_button("返回主畫面", Color("#4a434f"), 22, 68)
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_btn.pressed.connect(func():
		_emit_once("title", {}, "click")
	)
	bottom_row.add_child(back_btn)

	var dive_btn := ThemeFactory.make_button("帶著記憶再進袋子", Color("#c83e3b"), 22, 68)
	dive_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dive_btn.size_flags_stretch_ratio = 1.4
	dive_btn.pressed.connect(func():
		_emit_once("start_run", {}, "bag_swallow")
	)
	bottom_row.add_child(dive_btn)

	_refresh_view()


func _refresh_view() -> void:
	_fragments_lbl.text = "✨ 記憶碎片\n%d" % GameState.total_fragments

	# 更新分頁按鈕高亮狀態
	var up_active := (_active_tab == "upgrades")
	_tab_upgrade_btn.add_theme_stylebox_override("normal", ThemeFactory.make_panel_style(
		Color("#1f5c99") if up_active else Color("#2b2833"),
		Color("#8fd0ff") if up_active else Color("#555060"), 12, 3 if up_active else 1
	))
	_tab_story_btn.add_theme_stylebox_override("normal", ThemeFactory.make_panel_style(
		Color("#9c622c") if not up_active else Color("#2b2833"),
		Color("#ffd280") if not up_active else Color("#555060"), 12, 3 if not up_active else 1
	))

	for child in _content_box.get_children():
		child.queue_free()

	if _active_tab == "upgrades":
		_populate_upgrades()
	else:
		_populate_stories()
	DeckRelicOverlay.enable_touch_pass_recursive(_content_box)


func _populate_upgrades() -> void:
	var upgrades: Array = DataRegistry.get_meta_upgrades()
	if upgrades.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "目前沒有可升級的記憶項目。"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 20)
		_content_box.add_child(empty_lbl)
		return

	for upg in upgrades:
		var upg_id: String = str(upg.get("id", ""))
		var upg_name: String = str(upg.get("name", "記憶強化"))
		var desc: String = str(upg.get("description", ""))
		var max_lv: int = int(upg.get("max_level", 5))
		var cur_lv: int = GameState.get_meta_level(upg_id)
		var cost: int = GameState.get_meta_cost(upg_id)
		var val_per: int = int(upg.get("value_per_level", 1))
		var is_maxed: bool = cur_lv >= max_lv
		var can_afford: bool = (not is_maxed) and (GameState.total_fragments >= cost)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border_col := Color("#66c77c") if is_maxed else (Color("#d4a259") if can_afford else Color("#534b5c"))
		card.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#241e29"), border_col, 16, 2))

		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 16)
		pad.add_theme_constant_override("margin_right", 16)
		pad.add_theme_constant_override("margin_top", 14)
		pad.add_theme_constant_override("margin_bottom", 14)
		card.add_child(pad)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		pad.add_child(v)

		var top := HBoxContainer.new()
		v.add_child(top)

		var name_lbl := Label.new()
		name_lbl.text = upg_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_size_override("font_size", 23)
		name_lbl.add_theme_color_override("font_color", Color("#fff2d6"))
		top.add_child(name_lbl)

		var lv_lbl := Label.new()
		lv_lbl.text = "Lv.%d / %d" % [cur_lv, max_lv]
		lv_lbl.add_theme_font_size_override("font_size", 20)
		lv_lbl.add_theme_color_override("font_color", Color("#8ff0a4") if is_maxed else Color("#ffd478"))
		top.add_child(lv_lbl)

		# 等級進度條（格子視覺）
		var bar_row := HBoxContainer.new()
		bar_row.add_theme_constant_override("separation", 6)
		for pip_i in range(max_lv):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(0, 10)
			pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pip.color = Color("#5fd17c") if pip_i < cur_lv else Color("#3c3545")
			bar_row.add_child(pip)
		v.add_child(bar_row)

		var desc_lbl := Label.new()
		var stat_key: String = str(upg.get("stat", ""))
		var bonus_str: String = "+%d%%" % (cur_lv * val_per) if stat_key == "fragment_bonus" else "+%d" % (cur_lv * val_per)
		desc_lbl.text = "%s（目前總加成：%s）" % [desc, bonus_str]
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 18)
		desc_lbl.add_theme_color_override("font_color", Color("#dbd3c9"))
		v.add_child(desc_lbl)

		var btn_text: String = "已達最高記憶" if is_maxed else "升級回憶（花費 %d 記憶碎片）" % cost
		var btn_bg: Color = Color("#395c43") if is_maxed else (Color("#2d7d46") if can_afford else Color("#3e3845"))
		var buy_btn := ThemeFactory.make_button(btn_text, btn_bg, 20, 64)
		buy_btn.disabled = (not can_afford)
		buy_btn.pressed.connect(func():
			if GameState.buy_meta_upgrade(upg_id):
				DeckRelicOverlay.haptic_tap(28)
				SfxManager.play("upgrade")
				_show_feedback("✨ 已強化《%s》至 Lv.%d！下次進袋子就能感受到阿嬤的加持。" % [upg_name, GameState.get_meta_level(upg_id)], Color("#9af0a6"))
				_refresh_view()
			else:
				DeckRelicOverlay.haptic_tap(14)
				SfxManager.play("click")
				_show_feedback("記憶碎片還不夠喔，再進茄芷袋裡收集一點吧！", Color("#f29d8d"))
		)
		v.add_child(buy_btn)

		_content_box.add_child(card)


func _populate_stories() -> void:
	var all_relics: Array = DataRegistry.get_all_relics()
	var unlocked_total: int = 0
	for r in all_relics:
		var rid: String = str(r.get("id", ""))
		if rid == "gaji_bag" or (rid in GameState.unlocked_relic_stories):
			unlocked_total += 1

	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#2b211a"), Color("#d4a259"), 14, 2))
	var s_pad := MarginContainer.new()
	s_pad.add_theme_constant_override("margin_left", 16)
	s_pad.add_theme_constant_override("margin_right", 16)
	s_pad.add_theme_constant_override("margin_top", 12)
	s_pad.add_theme_constant_override("margin_bottom", 12)
	summary.add_child(s_pad)

	var s_lbl := Label.new()
	s_lbl.text = "阿嬤的舊物收藏進度：%d / %d 件\n每在茄芷袋中撿回一件舊物，就能永久解鎖一段關於阿嬤的故事。" % [unlocked_total, all_relics.size()]
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_lbl.add_theme_font_size_override("font_size", 18)
	s_lbl.add_theme_color_override("font_color", Color("#f4dfbc"))
	s_pad.add_child(s_lbl)
	_content_box.add_child(summary)

	for relic in all_relics:
		var rid: String = str(relic.get("id", ""))
		var unlocked: bool = (rid == "gaji_bag") or (rid in GameState.unlocked_relic_stories)
		_content_box.add_child(_build_story_card(relic, unlocked))


func _build_story_card(relic: Dictionary, unlocked: bool) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Color("#261f24") if unlocked else Color("#1b1820")
	var border := Color("#e0b15e") if unlocked else Color("#4a4454")
	card.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(bg, border, 16, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	card.add_child(pad)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	pad.add_child(hbox)

	var icon_tint: Color = Color.WHITE if unlocked else Color(0.32, 0.30, 0.38, 0.72)
	var icon: Control = IconRenderer.create_icon(str(relic.get("icon", "gaji_bag")), Vector2(64, 64), icon_tint)
	hbox.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	hbox.add_child(col)

	var name_lbl := Label.new()
	var r_name: String = str(relic.get("name", "舊物"))
	name_lbl.text = r_name if unlocked else "🔒 未解鎖舊物（%s）" % r_name
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color("#ffe09e") if unlocked else Color("#958e9e"))
	col.add_child(name_lbl)

	var eff_lbl := Label.new()
	eff_lbl.text = "效果：" + str(relic.get("effect_text", ""))
	eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff_lbl.add_theme_font_size_override("font_size", 18)
	eff_lbl.add_theme_color_override("font_color", Color("#9ee3b2") if unlocked else Color("#787282"))
	col.add_child(eff_lbl)

	var story_panel := PanelContainer.new()
	story_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#19141a"), Color("#544332"), 10, 1))
	var sp := MarginContainer.new()
	sp.add_theme_constant_override("margin_left", 12)
	sp.add_theme_constant_override("margin_right", 12)
	sp.add_theme_constant_override("margin_top", 10)
	sp.add_theme_constant_override("margin_bottom", 10)
	story_panel.add_child(sp)

	var story_lbl := Label.new()
	if unlocked:
		story_lbl.text = "「%s」" % str(relic.get("story", ""))
		story_lbl.add_theme_color_override("font_color", Color("#f2dfc2"))
	else:
		story_lbl.text = "「這段記憶還藏在茄芷袋的某個年代裡……在爬塔過程中找到這件舊物，就能聽見阿嬤說的故事。」"
		story_lbl.add_theme_color_override("font_color", Color("#878091"))
	story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_lbl.add_theme_font_size_override("font_size", 18)
	sp.add_child(story_lbl)
	col.add_child(story_panel)

	return card


func _show_feedback(msg: String, col: Color) -> void:
	_feedback_lbl.text = msg
	_feedback_lbl.add_theme_color_override("font_color", col)
	_feedback_lbl.visible = true


func _emit_once(action: String, payload: Dictionary, sfx_name: String) -> void:
	if _action_locked:
		return
	_action_locked = true
	DeckRelicOverlay.haptic_tap(20)
	SfxManager.play(sfx_name)
	screen_finished.emit(action, payload)
