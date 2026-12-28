extends Control
## 《茄芷袋尖塔》(Gaji Spire) 主標題畫面
## 展現紅綠藍茄芷袋編織封面、發光旋轉袋徽、劇情引言與直式單手操作按鈕。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

var _emblem_node: Control = null
var _action_locked: bool = false


class _GlowingBagEmblem extends Control:
	var _t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(260, 260)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var bob_y: float = sin(_t * 1.9) * 7.0
		var c: Vector2 = center + Vector2(0.0, bob_y)

		# 外層溫暖夢境漩渦光環
		for ring_i in range(4):
			var r: float = 72.0 + float(ring_i) * 20.0 + sin(_t * 2.2 + float(ring_i)) * 4.0
			var alpha: float = 0.24 - float(ring_i) * 0.045
			var col: Color
			if ring_i % 3 == 0:
				col = Color(0.86, 0.29, 0.27, alpha) # 茄芷紅
			elif ring_i % 3 == 1:
				col = Color(0.24, 0.62, 0.36, alpha) # 茄芷綠
			else:
				col = Color(0.20, 0.45, 0.76, alpha) # 茄芷藍
			draw_arc(c, r, _t * 0.4 + float(ring_i), _t * 0.4 + float(ring_i) + TAU * 0.82, 48, col, 4.0, true)

		# 內部柔和光暈
		draw_circle(c, 86.0, Color(0.98, 0.84, 0.52, 0.14 + 0.05 * sin(_t * 2.8)))

		# 繪製編織茄芷袋主體
		var bag_w: float = 128.0
		var bag_h: float = 104.0
		var top_left: Vector2 = c - Vector2(bag_w * 0.5, bag_h * 0.38)
		var bag_rect := Rect2(top_left, Vector2(bag_w, bag_h))

		# 提把（紅藍編織感）
		draw_arc(c + Vector2(0.0, -bag_h * 0.38), 32.0, PI, TAU, 24, Color("#c83e3b"), 9.0, true)
		draw_arc(c + Vector2(0.0, -bag_h * 0.38), 24.0, PI, TAU, 24, Color("#f2d49b"), 3.0, true)

		# 袋身三色條紋（紅／綠／藍）
		var stripe_h: float = bag_h / 3.0
		draw_rect(Rect2(top_left, Vector2(bag_w, stripe_h)), Color("#c83e3b"), true)
		draw_rect(Rect2(top_left + Vector2(0.0, stripe_h), Vector2(bag_w, stripe_h)), Color("#2d7d46"), true)
		draw_rect(Rect2(top_left + Vector2(0.0, stripe_h * 2.0), Vector2(bag_w, stripe_h)), Color("#1f5c99"), true)

		# 尼龍網格交叉編織線
		var mesh_col := Color(1.0, 0.96, 0.88, 0.22)
		for gx in range(1, 8):
			var lx: float = top_left.x + bag_w * (float(gx) / 8.0)
			draw_line(Vector2(lx, top_left.y), Vector2(lx, top_left.y + bag_h), mesh_col, 1.5)
		for gy in range(1, 6):
			var ly: float = top_left.y + bag_h * (float(gy) / 6.0)
			draw_line(Vector2(top_left.x, ly), Vector2(top_left.x + bag_w, ly), mesh_col, 1.5)

		# 袋緣金色包邊
		draw_rect(bag_rect, Color("#f3cf82"), false, 3.5)

		# 漂浮的記憶碎片星點
		for s in range(6):
			var ang: float = _t * 0.9 + float(s) * (TAU / 6.0)
			var dist: float = 96.0 + sin(_t * 2.5 + float(s) * 1.3) * 10.0
			var pos: Vector2 = c + Vector2(cos(ang) * dist, sin(ang) * dist * 0.72)
			var star_r: float = 3.5 + 1.5 * sin(_t * 4.0 + float(s))
			draw_circle(pos, star_r, Color(1.0, 0.92, 0.62, 0.85))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(_payload: Dictionary = {}) -> void:
	_action_locked = false
	for child in get_children():
		child.queue_free()

	# 茄芷袋紅綠藍編織底圖
	var bg: Control = ThemeFactory.create_gaji_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 柔光暗角遮罩提升可讀性
	var vignette := ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.06, 0.04, 0.08, 0.56)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)

	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.add_theme_constant_override("margin_left", 36)
	safe_margin.add_theme_constant_override("margin_right", 36)
	safe_margin.add_theme_constant_override("margin_top", 56)
	safe_margin.add_theme_constant_override("margin_bottom", 44)
	add_child(safe_margin)

	var main_col := VBoxContainer.new()
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.alignment = BoxContainer.ALIGNMENT_CENTER
	main_col.add_theme_constant_override("separation", 18)
	safe_margin.add_child(main_col)

	# 20:9 長螢幕上方彈性留白，使主視覺落在上中段、主要 CTA 落在拇指區
	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.size_flags_stretch_ratio = 0.35
	top_spacer.custom_minimum_size = Vector2(0, 4)
	main_col.add_child(top_spacer)

	# 頂部懷舊標籤
	var badge_wrap := HBoxContainer.new()
	badge_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#2a1d19"), Color("#e0b15e"), 20, 2))
	var badge_lbl := Label.new()
	badge_lbl.text = "  台灣懷舊肉鴿卡牌・Act 1 完整版  "
	badge_lbl.add_theme_font_size_override("font_size", 18)
	badge_lbl.add_theme_color_override("font_color", Color("#f7d894"))
	badge.add_child(badge_lbl)
	badge_wrap.add_child(badge)
	main_col.add_child(badge_wrap)

	# 動態發光茄芷袋徽章
	var emblem_center := CenterContainer.new()
	_emblem_node = _GlowingBagEmblem.new()
	emblem_center.add_child(_emblem_node)
	main_col.add_child(emblem_center)

	# 主標題
	var title_lbl := Label.new()
	title_lbl.text = "《茄芷袋尖塔》"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 50)
	title_lbl.add_theme_color_override("font_color", Color("#fff3d1"))
	title_lbl.add_theme_color_override("font_outline_color", Color("#4a1c17"))
	title_lbl.add_theme_constant_override("outline_size", 8)
	main_col.add_child(title_lbl)

	var en_lbl := Label.new()
	en_lbl.text = "G A J I   S P I R E"
	en_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en_lbl.add_theme_font_size_override("font_size", 18)
	en_lbl.add_theme_color_override("font_color", Color("#d7c29e"))
	main_col.add_child(en_lbl)

	# 核心故事副標面板
	var story_panel := PanelContainer.new()
	story_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color(0.11, 0.09, 0.13, 0.86), Color("#b5894a"), 16, 2))
	var story_pad := MarginContainer.new()
	story_pad.add_theme_constant_override("margin_left", 22)
	story_pad.add_theme_constant_override("margin_right", 22)
	story_pad.add_theme_constant_override("margin_top", 16)
	story_pad.add_theme_constant_override("margin_bottom", 16)
	story_panel.add_child(story_pad)

	var sub_lbl := Label.new()
	sub_lbl.text = "「每晚被阿嬤的茄芷袋吸進去，一層一個年代，\n爬到袋底見她最後一面」"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 22)
	sub_lbl.add_theme_color_override("font_color", Color("#f5ead8"))
	story_pad.add_child(sub_lbl)
	main_col.add_child(story_panel)

	# 玩家累積紀錄小卡（如果有記憶碎片或遊玩過）
	if GameState.runs_played > 0 or GameState.total_fragments > 0:
		var stat_panel := PanelContainer.new()
		stat_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color(0.10, 0.14, 0.18, 0.84), Color("#4a82b5"), 14, 2))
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
		stat_lbl.add_theme_color_override("font_color", Color("#d8ecff"))
		stat_pad.add_child(stat_lbl)
		main_col.add_child(stat_panel)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(0, 12)
	main_col.add_child(spacer)

	# 主要操作按鈕群
	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 16)
	main_col.add_child(btn_col)

	if GameState.in_run:
		var floor_disp: int = maxi(1, GameState.current_floor)
		var cont_btn := ThemeFactory.make_button("繼續爬塔（第 %d 層）" % floor_disp, Color("#2d7d46"), 26, 74)
		cont_btn.pressed.connect(func():
			_emit_once("map", {}, "click")
		)
		btn_col.add_child(cont_btn)

	var start_btn := ThemeFactory.make_button("進入茄芷袋（開始爬塔）", Color("#c83e3b"), 26, 76)
	start_btn.pressed.connect(func():
		_emit_once("start_run", {}, "bag_swallow")
	)
	btn_col.add_child(start_btn)

	var hub_btn := ThemeFactory.make_button("阿嬤房間・記憶碎片升級", Color("#1f5c99"), 24, 70)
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
	footer.add_theme_color_override("font_color", Color("#bfb4a8"))
	main_col.add_child(footer)


func _emit_once(action: String, payload: Dictionary, sfx_name: String) -> void:
	if _action_locked:
		return
	_action_locked = true
	DeckRelicOverlay.haptic_tap(22)
	SfxManager.play(sfx_name)
	screen_finished.emit(action, payload)
