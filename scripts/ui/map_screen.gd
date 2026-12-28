extends Control
## 15 層茄芷袋垂直探索地圖畫面（從第 1 層袋口一路深入第 15 層 1955 紅磚灶腳・萬界魔王）
## 繪製紅綠藍懷舊路徑連線、脈動可前往節點、年代標籤與頂部即時狀態 HUD。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const MapGenerator = preload("res://scripts/map/map_generator.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

const NODE_META := {
	"battle": {"label": "遭遇戰", "icon": "sword", "color": Color("#c83e3b")},
	"elite": {"label": "菁英強敵", "icon": "lion_dance", "color": Color("#9c27b0")},
	"event": {"label": "渡口奇遇", "icon": "ferry", "color": Color("#1f6ea8")},
	"rest": {"label": "阿嬤灶腳", "icon": "soup_bowl", "color": Color("#2d7d46")},
	"shop": {"label": "柑仔店", "icon": "candy_jar", "color": Color("#c98a22")},
	"boss": {"label": "萬界魔王", "icon": "wanjie_boss", "color": Color("#b71c1c")}
}

var _scroll: ScrollContainer = null
var _map_canvas: _MapCanvas = null
var _hp_lbl: Label = null
var _gold_lbl: Label = null
var _frag_lbl: Label = null
var _floor_lbl: Label = null
var _deck_btn: Button = null
var _relic_btn: Button = null
var _action_locked: bool = false


class _MapCanvas extends Control:
	const FLOOR_SPACING: float = 152.0
	const TOP_PAD: float = 132.0
	const BOTTOM_PAD: float = 136.0
	const DEFAULT_CANVAS_WIDTH: float = 660.0

	var map_data: Dictionary = {}
	var reachable_ids: Array = []
	var visited_ids: Array = []
	var current_node_id: String = ""
	var node_centers: Dictionary = {}
	var _pulse_t: float = 0.0
	var _last_layout_w: float = 0.0
	var _node_click_cb: Callable

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		resized.connect(_on_canvas_resized)

	func _on_canvas_resized() -> void:
		if map_data.is_empty():
			return
		var cur_w: float = _get_layout_width()
		if absf(cur_w - _last_layout_w) >= 2.0:
			_build_node_widgets()
			queue_redraw()

	func _get_layout_width() -> float:
		return size.x if size.x > 120.0 else DEFAULT_CANVAS_WIDTH

	func configure(p_map: Dictionary, p_reachable: Array, p_visited: Array, p_current: String, p_cb: Callable) -> void:
		map_data = p_map
		reachable_ids = p_reachable
		visited_ids = p_visited
		current_node_id = p_current
		_node_click_cb = p_cb

		var total_floors: int = int(map_data.get("total_floors", 15))
		var total_h: float = TOP_PAD + float(total_floors - 1) * FLOOR_SPACING + BOTTOM_PAD
		custom_minimum_size = Vector2(0.0, total_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS

		_build_node_widgets()
		queue_redraw()

	func get_floor_y(floor_num: int) -> float:
		return TOP_PAD + float(clampi(floor_num, 1, 15) - 1) * FLOOR_SPACING

	func _process(delta: float) -> void:
		_pulse_t += delta
		queue_redraw()

	func _build_node_widgets() -> void:
		for child in get_children():
			child.queue_free()
		node_centers.clear()

		var layout_w: float = _get_layout_width()
		_last_layout_w = layout_w

		# 頂部袋口標示
		var top_tag := Label.new()
		top_tag.text = "▼ 袋口入口：從深夜房間跌入茄芷袋（越往下越接近阿嬤）▼"
		top_tag.position = Vector2(10, 14)
		top_tag.size = Vector2(layout_w - 20.0, 34)
		top_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_tag.add_theme_font_size_override("font_size", 18)
		top_tag.add_theme_color_override("font_color", ThemeFactory.GAJI_RED)
		add_child(top_tag)

		var floors: Array = map_data.get("floors", [])
		for floor_entry in floors:
			var floor_num: int = int(floor_entry.get("floor", 1))
			var era: Dictionary = floor_entry.get("era", {})
			var y_pos: float = get_floor_y(floor_num)

			# 左側年代標籤（不干擾節點點擊）
			var era_lbl := Label.new()
			var yr: String = str(era.get("year", ""))
			var era_title: String = str(era.get("title", ""))
			era_lbl.text = "F%d・%s %s" % [floor_num, yr, era_title]
			era_lbl.position = Vector2(12, y_pos - 68.0)
			era_lbl.size = Vector2(layout_w - 24.0, 26)
			era_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			era_lbl.add_theme_font_size_override("font_size", 15)
			era_lbl.add_theme_color_override("font_color", ThemeFactory.GAJI_RED if floor_num == 15 else ThemeFactory.INK_MUTED)
			add_child(era_lbl)

			var nodes: Array = floor_entry.get("nodes", [])
			for node in nodes:
				var nid: String = str(node.get("id", ""))
				var ntype: String = str(node.get("type", "battle"))
				var x_ratio: float = float(node.get("x_ratio", 0.5))
				var side_pad: float = 114.0 if ntype == "boss" else 74.0
				var cx: float = clampf(x_ratio * layout_w, side_pad, layout_w - side_pad)
				var cy: float = y_pos + 12.0
				node_centers[nid] = Vector2(cx, cy)

				var widget: Control = _make_node_widget(node, Vector2(cx, cy), ntype)
				add_child(widget)

		# 底部袋底終點提示
		var boss_y: float = get_floor_y(15)
		var bottom_tag := Label.new()
		bottom_tag.text = "★ 袋底終點：1955 紅磚灶腳・擊敗萬界魔王見阿嬤最後一面 ★"
		bottom_tag.position = Vector2(10, boss_y + 74.0)
		bottom_tag.size = Vector2(layout_w - 20.0, 34)
		bottom_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bottom_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom_tag.add_theme_font_size_override("font_size", 17)
		bottom_tag.add_theme_color_override("font_color", ThemeFactory.GAJI_RED)
		add_child(bottom_tag)

		DeckRelicOverlay.enable_touch_pass_recursive(self)

	func _make_node_widget(node: Dictionary, center_pos: Vector2, ntype: String) -> Control:
		var nid: String = str(node.get("id", ""))
		var meta: Dictionary = NODE_META.get(ntype, NODE_META["battle"])
		var base_col: Color = meta["color"]
		var is_boss: bool = (ntype == "boss")
		var is_reachable: bool = nid in reachable_ids
		var is_visited: bool = nid in visited_ids
		var is_current: bool = (nid == current_node_id)

		var w: float = 216.0 if is_boss else 128.0
		var h: float = 96.0 if is_boss else 82.0

		var panel := PanelContainer.new()
		panel.position = center_pos - Vector2(w * 0.5, h * 0.5)
		panel.size = Vector2(w, h)
		panel.custom_minimum_size = Vector2(w, h)

		var bg_col: Color
		var border_col: Color
		var border_w: int = 2
		var use_light_text: bool = false
		if is_reachable:
			bg_col = base_col
			border_col = Color("#fff3c4")
			border_w = 4
			use_light_text = true
		elif is_current:
			bg_col = base_col.darkened(0.10)
			border_col = ThemeFactory.GAJI_GREEN
			border_w = 3
			use_light_text = true
		elif is_visited:
			bg_col = ThemeFactory.PANEL_BG
			border_col = ThemeFactory.GOLD
			border_w = 2
		else:
			bg_col = ThemeFactory.PANEL_BG_SOFT
			border_col = base_col.lerp(ThemeFactory.PANEL_BORDER, 0.35)
			border_w = 2

		panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(bg_col, border_col, 16, border_w))

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_top", 6)
		pad.add_theme_constant_override("margin_bottom", 6)
		panel.add_child(pad)

		var content: BoxContainer = HBoxContainer.new() if is_boss else VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 6 if is_boss else 2)
		pad.add_child(content)

		var icon_sz: Vector2 = Vector2(54, 54) if is_boss else Vector2(36, 36)
		var icon_tint: Color = Color.WHITE if (is_reachable or is_current) else (Color(1.0, 1.0, 1.0, 0.78) if is_visited else Color(1.0, 1.0, 1.0, 0.85))
		var icon_holder := CenterContainer.new()
		icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.add_child(IconRenderer.create_icon(str(meta["icon"]), icon_sz, icon_tint))
		content.add_child(icon_holder)

		var lbl_box := VBoxContainer.new()
		lbl_box.alignment = BoxContainer.ALIGNMENT_CENTER
		lbl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(lbl_box)

		var name_lbl := Label.new()
		var suffix: String = ""
		if is_visited and not is_current:
			suffix = " ✓"
		elif is_current:
			suffix = " ★"
		name_lbl.text = str(meta["label"]) + suffix
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 22 if is_boss else 17)
		name_lbl.add_theme_color_override("font_color", Color("#ffffff") if use_light_text else (ThemeFactory.INK if is_visited else ThemeFactory.INK_MUTED))
		lbl_box.add_child(name_lbl)

		if is_boss:
			var sub := Label.new()
			sub.text = "最終決戰"
			sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub.add_theme_font_size_override("font_size", 16)
			sub.add_theme_color_override("font_color", Color("#ffe7b3") if use_light_text else ThemeFactory.GAJI_RED)
			lbl_box.add_child(sub)

		# 透明覆蓋按鈕以提供大觸控範圍（MOUSE_FILTER_PASS 避免吃掉手指拖曳捲動）
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.disabled = not is_reachable
		var empty_sb := StyleBoxEmpty.new()
		btn.add_theme_stylebox_override("normal", empty_sb)
		btn.add_theme_stylebox_override("disabled", empty_sb)
		btn.add_theme_stylebox_override("focus", empty_sb)
		btn.add_theme_stylebox_override("hover", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 16, 0))
		btn.add_theme_stylebox_override("pressed", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.28), Color(0, 0, 0, 0), 16, 0))
		btn.pressed.connect(func():
			if _node_click_cb.is_valid():
				_node_click_cb.call(node)
		)
		panel.add_child(btn)
		return panel

	func _draw() -> void:
		var floors: Array = map_data.get("floors", [])
		var total_w: float = _get_layout_width()

		# 1. 每層柔和暖紙年代底帶與分隔線
		for f_idx in range(floors.size()):
			var floor_num: int = f_idx + 1
			var y_pos: float = get_floor_y(floor_num)
			var band_rect := Rect2(Vector2(6.0, y_pos - 72.0), Vector2(total_w - 12.0, FLOOR_SPACING - 6.0))
			var band_col: Color
			if floor_num == 15:
				band_col = Color(0.78, 0.24, 0.23, 0.16)
			elif f_idx % 2 == 0:
				band_col = Color(0.84, 0.75, 0.63, 0.26)
			else:
				band_col = Color(0.96, 0.92, 0.85, 0.34)
			draw_rect(band_rect, band_col, true)
			draw_line(Vector2(14.0, y_pos - 72.0), Vector2(total_w - 14.0, y_pos - 72.0), Color(0.49, 0.34, 0.22, 0.22), 1.5)

		# 2. 繪製節點間的分支路線
		var nodes_by_id: Dictionary = map_data.get("nodes_by_id", {})
		var pulse_alpha: float = 0.65 + 0.35 * sin(_pulse_t * 4.2)

		for nid in nodes_by_id.keys():
			if not node_centers.has(nid):
				continue
			var from_pos: Vector2 = node_centers[nid]
			var node: Dictionary = nodes_by_id[nid]
			var from_visited: bool = nid in visited_ids
			var from_is_current: bool = (nid == current_node_id)

			for next_id in node.get("next", []):
				if not node_centers.has(next_id):
					continue
				var to_pos: Vector2 = node_centers[next_id]
				var to_visited: bool = next_id in visited_ids
				var to_reachable: bool = next_id in reachable_ids

				if from_is_current and to_reachable:
					# 正在前往的高亮發光路線
					draw_line(from_pos, to_pos, Color(0.88, 0.56, 0.18, 0.32 * pulse_alpha), 12.0, true)
					draw_line(from_pos, to_pos, Color(0.78, 0.24, 0.23, 0.95), 4.5, true)
				elif from_visited and to_visited:
					# 已走過的回憶金棕線
					draw_line(from_pos, to_pos, Color(0.74, 0.49, 0.14, 0.88), 4.0, true)
				else:
					# 尚未探索的編織引導線
					draw_dashed_line(from_pos, to_pos, Color(0.45, 0.32, 0.22, 0.42), 2.5, 8.0)

		# 3. 繪製可點擊節點的脈動光暈
		var ring_r_bonus: float = 6.0 + 6.0 * sin(_pulse_t * 3.8)
		for rid in reachable_ids:
			if not node_centers.has(rid):
				continue
			var c: Vector2 = node_centers[rid]
			var is_boss_node: bool = nodes_by_id.has(rid) and str(nodes_by_id[rid].get("type", "")) == "boss"
			var glow_rect: Rect2 = Rect2(c - Vector2(114.0 if is_boss_node else 70.0, 54.0 if is_boss_node else 47.0), Vector2(228.0 if is_boss_node else 140.0, 108.0 if is_boss_node else 94.0))
			glow_rect = glow_rect.grow(ring_r_bonus * 0.65)
			draw_rect(glow_rect, Color(0.86, 0.54, 0.16, 0.24 * pulse_alpha), true)
			draw_rect(glow_rect, Color(0.78, 0.24, 0.23, 0.72 * pulse_alpha), false, 3.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(_payload: Dictionary = {}) -> void:
	_action_locked = false
	if GameState.map_data.is_empty():
		GameState.map_data = MapGenerator.generate_act1_map()

	for child in get_children():
		child.queue_free()

	var bg: Control = ThemeFactory.create_scene_backdrop("old_street", 0.76)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 16)
	root_margin.add_theme_constant_override("margin_right", 16)
	root_margin.add_theme_constant_override("margin_top", 28)
	root_margin.add_theme_constant_override("margin_bottom", 28)
	add_child(root_margin)

	var root_col := VBoxContainer.new()
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", 10)
	root_margin.add_child(root_col)

	# 頂部狀態 HUD
	root_col.add_child(_build_top_hud())

	# 當前年代／目標提示橫幅
	root_col.add_child(_build_era_banner())

	# 捲動 15 層垂直地圖區
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var map_frame_sb := ThemeFactory.make_panel_style(Color(0.957, 0.922, 0.863, 0.88), ThemeFactory.PANEL_BORDER, 16, 2)
	map_frame_sb.content_margin_left = 4
	map_frame_sb.content_margin_right = 4
	map_frame_sb.content_margin_top = 4
	map_frame_sb.content_margin_bottom = 4
	map_frame.add_theme_stylebox_override("panel", map_frame_sb)
	root_col.add_child(map_frame)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DeckRelicOverlay.configure_mobile_scroll(_scroll)
	map_frame.add_child(_scroll)

	var reachable_ids: Array = _get_reachable_node_ids()
	var canvas := _MapCanvas.new()
	canvas.configure(GameState.map_data, reachable_ids, GameState.visited_nodes, GameState.current_node_id, _on_node_selected)
	_map_canvas = canvas
	_scroll.add_child(canvas)

	_refresh_hud()
	call_deferred("_auto_scroll_to_active_floor")


func _build_top_hud() -> Control:
	var hud_panel := PanelContainer.new()
	hud_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG, ThemeFactory.PANEL_BORDER, 14, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	hud_panel.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)

	# 第一列：HP / 銅板 / 記憶碎片 / 層數
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 10)
	v.add_child(stats_row)

	_hp_lbl = _make_hud_label(Color("#b82d2a"))
	_gold_lbl = _make_hud_label(Color("#9c6514"))
	_frag_lbl = _make_hud_label(Color("#1a528a"))
	_floor_lbl = _make_hud_label(ThemeFactory.INK)
	_floor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	stats_row.add_child(_hp_lbl)
	stats_row.add_child(_gold_lbl)
	stats_row.add_child(_frag_lbl)
	stats_row.add_child(_floor_lbl)

	# 第二列：牌組與阿嬤舊物按鈕
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	v.add_child(btn_row)

	_deck_btn = ThemeFactory.make_button("🃏 牌組 (0)", Color("#1f5c99"), 20, 64)
	_deck_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_btn.pressed.connect(func():
		DeckRelicOverlay.haptic_tap(16)
		SfxManager.play("click")
		DeckRelicOverlay.show_deck(self, "目前牌組", GameState.deck)
	)
	btn_row.add_child(_deck_btn)

	_relic_btn = ThemeFactory.make_button("🎒 阿嬤舊物 (0)", Color("#2d7d46"), 20, 64)
	_relic_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relic_btn.pressed.connect(func():
		DeckRelicOverlay.haptic_tap(16)
		SfxManager.play("click")
		DeckRelicOverlay.show_relics(self)
	)
	btn_row.add_child(_relic_btn)

	return hud_panel


func _build_era_banner() -> Control:
	var target_floor: int = clampi(GameState.current_floor + 1, 1, 15)
	var era: Dictionary = DataRegistry.get_era(target_floor)
	var yr: String = str(era.get("year", "2024"))
	var title: String = str(era.get("title", "深入茄芷袋"))
	var subtitle: String = str(era.get("subtitle", "選擇亮起的節點繼續往下層探索。"))

	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG_SOFT, ThemeFactory.GAJI_RED, 14, 2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	banner.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pad.add_child(v)

	var t_lbl := Label.new()
	t_lbl.text = "下一層・第 %d 層（%s）%s" % [target_floor, yr, title]
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 20)
	t_lbl.add_theme_color_override("font_color", ThemeFactory.GAJI_RED)
	v.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = subtitle
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_lbl.add_theme_font_size_override("font_size", 16)
	s_lbl.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	v.add_child(s_lbl)

	return banner


func _make_hud_label(col: Color) -> Label:
	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _refresh_hud() -> void:
	var disp_floor: int = maxi(1, GameState.current_floor)
	var era: Dictionary = DataRegistry.get_era(disp_floor)
	var yr: String = str(era.get("year", "2024"))
	_hp_lbl.text = "❤ %d/%d" % [GameState.hp, GameState.max_hp]
	_gold_lbl.text = "🪙 %d" % GameState.gold
	_frag_lbl.text = "✨ %d" % GameState.run_fragments
	_floor_lbl.text = "第%d層・%s" % [GameState.current_floor, yr] if GameState.current_floor > 0 else "袋口・%s" % yr
	_deck_btn.text = "🃏 牌組 (%d)" % GameState.deck.size()
	_relic_btn.text = "🎒 阿嬤舊物 (%d)" % GameState.relics.size()


func _get_reachable_node_ids() -> Array:
	if GameState.current_node_id.is_empty():
		return GameState.map_data.get("start_nodes", [])
	var nodes_by_id: Dictionary = GameState.map_data.get("nodes_by_id", {})
	if nodes_by_id.has(GameState.current_node_id):
		return nodes_by_id[GameState.current_node_id].get("next", [])
	return GameState.map_data.get("start_nodes", [])


func _auto_scroll_to_active_floor() -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(_map_canvas):
		return
	var target_floor: int = clampi(GameState.current_floor + 1, 1, 15)
	if target_floor <= 1:
		_scroll.scroll_vertical = 0
		return
	if _scroll.size.y <= 10.0 and is_inside_tree():
		await get_tree().process_frame
		if not is_instance_valid(_scroll) or not is_instance_valid(_map_canvas):
			return
	var target_y: float = _map_canvas.get_floor_y(target_floor)
	var view_h: float = _scroll.size.y if _scroll.size.y > 10.0 else 880.0
	var desired: int = maxi(0, int(target_y - view_h * 0.42))
	_scroll.scroll_vertical = desired


func _on_node_selected(node: Dictionary) -> void:
	if _action_locked:
		return
	var nid: String = str(node.get("id", ""))
	if not (nid in _get_reachable_node_ids()):
		return

	_action_locked = true
	DeckRelicOverlay.haptic_tap(25)
	var floor_num: int = int(node.get("floor", 1))
	var ntype: String = str(node.get("type", "battle"))

	GameState.current_floor = floor_num
	GameState.current_node_id = nid
	if not (nid in GameState.visited_nodes):
		GameState.visited_nodes.append(nid)

	if ntype == "boss":
		SfxManager.play("bag_swallow")
		screen_finished.emit("battle", {"tier": "boss", "floor": floor_num})
	elif ntype == "elite":
		SfxManager.play("click")
		screen_finished.emit("battle", {"tier": "elite", "floor": floor_num})
	elif ntype == "battle":
		SfxManager.play("click")
		screen_finished.emit("battle", {"tier": "normal", "floor": floor_num})
	elif ntype == "event":
		SfxManager.play("click")
		screen_finished.emit("event", {"floor": floor_num})
	elif ntype == "rest":
		SfxManager.play("click")
		screen_finished.emit("rest", {"floor": floor_num})
	elif ntype == "shop":
		SfxManager.play("coin")
		screen_finished.emit("shop", {"floor": floor_num})
	else:
		SfxManager.play("click")
		screen_finished.emit("battle", {"tier": "normal", "floor": floor_num})
