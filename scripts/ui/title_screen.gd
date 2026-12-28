extends Control
## 《茄芷袋尖塔》(Gaji Spire) 主標題畫面
## 採用手繪台灣水彩風格（玉山杜鵑暖米底＋茄芷袋古廟尖塔主視覺＋紅綠藍編織邊條）與直式單手操作按鈕。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

var _action_locked: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(_payload: Dictionary = {}) -> void:
	_action_locked = false
	for child in get_children():
		child.queue_free()

	# 玉山杜鵑水彩暖米背景＋上下手繪茄芷袋編織邊條
	var bg: Control = ThemeFactory.create_scene_backdrop("yushan", 0.72)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.add_theme_constant_override("margin_left", 30)
	safe_margin.add_theme_constant_override("margin_right", 30)
	safe_margin.add_theme_constant_override("margin_top", 44)
	safe_margin.add_theme_constant_override("margin_bottom", 40)
	add_child(safe_margin)

	var main_col := VBoxContainer.new()
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.alignment = BoxContainer.ALIGNMENT_CENTER
	main_col.add_theme_constant_override("separation", 16)
	safe_margin.add_child(main_col)

	# 20:9 長螢幕上方彈性留白，使主視覺落在上中段、主要 CTA 落在拇指區
	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.size_flags_stretch_ratio = 0.25
	top_spacer.custom_minimum_size = Vector2(0, 4)
	main_col.add_child(top_spacer)

	# 頂部懷舊標籤
	var badge_wrap := HBoxContainer.new()
	badge_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG_SOFT, ThemeFactory.GAJI_RED, 20, 2))
	var badge_lbl := Label.new()
	badge_lbl.text = "  台灣懷舊水彩肉鴿卡牌・Act 1 完整版  "
	badge_lbl.add_theme_font_size_override("font_size", 18)
	badge_lbl.add_theme_color_override("font_color", ThemeFactory.GAJI_RED)
	badge.add_child(badge_lbl)
	badge_wrap.add_child(badge)
	main_col.add_child(badge_wrap)

	# 手繪主視覺：茄芷袋高塔＋台灣古廟＋紅燈籠（title_spire_temple.png）
	var hero_frame := PanelContainer.new()
	var hero_sb := ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG_SOFT, ThemeFactory.PANEL_BORDER, 18, 3)
	hero_sb.content_margin_left = 10
	hero_sb.content_margin_right = 10
	hero_sb.content_margin_top = 10
	hero_sb.content_margin_bottom = 10
	hero_frame.add_theme_stylebox_override("panel", hero_sb)
	hero_frame.add_child(ThemeFactory.create_title_hero(256.0))
	main_col.add_child(hero_frame)

	# 主標題
	var title_lbl := Label.new()
	title_lbl.text = "《茄芷袋尖塔》"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 48)
	title_lbl.add_theme_color_override("font_color", ThemeFactory.INK)
	title_lbl.add_theme_color_override("font_outline_color", Color("#fff8eb"))
	title_lbl.add_theme_constant_override("outline_size", 6)
	main_col.add_child(title_lbl)

	var en_lbl := Label.new()
	en_lbl.text = "G A J I   S P I R E"
	en_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en_lbl.add_theme_font_size_override("font_size", 18)
	en_lbl.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	main_col.add_child(en_lbl)

	# 核心故事副標面板
	var story_panel := PanelContainer.new()
	story_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG, ThemeFactory.PANEL_BORDER, 16, 2))
	var story_pad := MarginContainer.new()
	story_pad.add_theme_constant_override("margin_left", 20)
	story_pad.add_theme_constant_override("margin_right", 20)
	story_pad.add_theme_constant_override("margin_top", 14)
	story_pad.add_theme_constant_override("margin_bottom", 14)
	story_panel.add_child(story_pad)

	var sub_lbl := Label.new()
	sub_lbl.text = "「每晚被阿嬤的茄芷袋吸進去，一層一個年代，\n爬到袋底見她最後一面」"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 21)
	sub_lbl.add_theme_color_override("font_color", ThemeFactory.INK)
	story_pad.add_child(sub_lbl)
	main_col.add_child(story_panel)

	# 玩家累積紀錄小卡（如果有記憶碎片或遊玩過）
	if GameState.runs_played > 0 or GameState.total_fragments > 0:
		var stat_panel := PanelContainer.new()
		stat_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#e6eff8"), ThemeFactory.GAJI_BLUE, 14, 2))
		var stat_pad := MarginContainer.new()
		stat_pad.add_theme_constant_override("margin_left", 16)
		stat_pad.add_theme_constant_override("margin_right", 16)
		stat_pad.add_theme_constant_override("margin_top", 10)
		stat_pad.add_theme_constant_override("margin_bottom", 10)
		stat_panel.add_child(stat_pad)

		var stat_lbl := Label.new()
		stat_lbl.text = "✨ 記憶碎片：%d　｜　探索次數：%d　｜　見阿嬤次數：%d" % [
			GameState.total_fragments,
			GameState.runs_played,
			GameState.victories
		]
		stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stat_lbl.add_theme_font_size_override("font_size", 18)
		stat_lbl.add_theme_color_override("font_color", Color("#164675"))
		stat_pad.add_child(stat_lbl)
		main_col.add_child(stat_panel)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(0, 8)
	main_col.add_child(spacer)

	# 主要操作按鈕群
	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 14)
	main_col.add_child(btn_col)

	if GameState.in_run:
		var floor_disp: int = maxi(1, GameState.current_floor)
		var cont_btn := ThemeFactory.make_button("繼續爬塔（第 %d 層）" % floor_disp, ThemeFactory.GAJI_GREEN, 25, 72)
		cont_btn.pressed.connect(func():
			_emit_once("map", {}, "click")
		)
		btn_col.add_child(cont_btn)

	var start_btn := ThemeFactory.make_button("進入茄芷袋（開始爬塔）", ThemeFactory.GAJI_RED, 25, 74)
	start_btn.pressed.connect(func():
		_emit_once("start_run", {}, "bag_swallow")
	)
	btn_col.add_child(start_btn)

	var hub_btn := ThemeFactory.make_button("阿嬤房間・記憶碎片升級", ThemeFactory.GAJI_BLUE, 23, 68)
	hub_btn.pressed.connect(func():
		_emit_once("meta_hub", {}, "click")
	)
	btn_col.add_child(hub_btn)

	# 頁尾說明
	var footer := Label.new()
	footer.text = "紅・綠・藍三色網格裡，裝滿台灣味與阿嬤的牽掛"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_theme_font_size_override("font_size", 17)
	footer.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	main_col.add_child(footer)


func _emit_once(action: String, payload: Dictionary, sfx_name: String) -> void:
	if _action_locked:
		return
	_action_locked = true
	DeckRelicOverlay.haptic_tap(22)
	SfxManager.play(sfx_name)
	screen_finished.emit(action, payload)
