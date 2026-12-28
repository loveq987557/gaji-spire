# 手牌與獎勵用單張卡牌元件（專為手機直向單手觸控與 20:9 長螢幕設計）
# 支援：水平滑動優先捲動手牌列、垂直上滑超過 55px 直接出牌並顯示上移回饋、
# 單擊選取展開預覽、再次點擊已選取卡牌直接打出（雙相容觸控與滑鼠事件，防重複觸發）。
extends PanelContainer

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const ICON_RENDERER_PATH := "res://scripts/ui/icon_renderer.gd"

const CARD_SIZE := Vector2(158, 232)
const DRAG_PLAY_THRESHOLD := 55.0
const GESTURE_LOCK_DIST := 12.0
const TAP_MAX_DIST := 18.0
const TOUCH_MOUSE_DEDUP_MS := 90

enum GestureMode { NONE, HORIZONTAL_SCROLL, VERTICAL_PLAY }

const RARITY_BADGES := {
	"starter": {"text": "基礎", "color": Color("#f5ebd6")},
	"common": {"text": "普通", "color": Color("#ffffff")},
	"uncommon": {"text": "罕見", "color": Color("#d4f4ff")},
	"rare": {"text": "稀有", "color": Color("#fff0a6")},
}

signal card_tapped(hand_index: int)
signal card_drag_played(hand_index: int)

var card_data: Dictionary = {}
var hand_index: int = -1
var effective_cost: int = 1
var playable: bool = true
var selected: bool = false
var enable_drag_play: bool = true

var _pressing: bool = false
var _active_touch_index: int = -1
var _last_touch_ms: int = -1000
var _gesture_mode: int = GestureMode.NONE
var _press_global_pos: Vector2 = Vector2.ZERO
var _drag_offset_y: float = 0.0
var _base_pos_y: float = 0.0
var _has_base_pos_y: bool = false
var _threshold_haptic_fired: bool = false

var _header_panel: PanelContainer = null
var _cost_badge: PanelContainer = null
var _cost_label: Label = null
var _cat_label: Label = null
var _icon_holder: CenterContainer = null
var _name_label: Label = null
var _desc_label: Label = null
var _flavor_label: Label = null
var _drag_hint_label: Label = null


func _init() -> void:
	custom_minimum_size = CARD_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_END
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_structure()


func _build_structure() -> void:
	var outer_pad := MarginContainer.new()
	outer_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_pad.add_theme_constant_override("margin_left", 6)
	outer_pad.add_theme_constant_override("margin_right", 6)
	outer_pad.add_theme_constant_override("margin_top", 6)
	outer_pad.add_theme_constant_override("margin_bottom", 6)
	add_child(outer_pad)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	outer_pad.add_child(vbox)

	# 頂部橫幅：耗能球 + 分類與稀有度標籤
	_header_panel = PanelContainer.new()
	_header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_hbox.add_theme_constant_override("separation", 6)
	_header_panel.add_child(header_hbox)

	_cost_badge = PanelContainer.new()
	_cost_badge.custom_minimum_size = Vector2(32, 32)
	_cost_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_hbox.add_child(_cost_badge)

	_cost_label = Label.new()
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_cost_label.add_theme_font_size_override("font_size", 18)
	_cost_badge.add_child(_cost_label)

	_cat_label = Label.new()
	_cat_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cat_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_cat_label.add_theme_font_size_override("font_size", 13)
	header_hbox.add_child(_cat_label)

	# 中央插畫區（暖白水彩紙底，讓手繪透明 PNG 更立體清晰）
	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(0, 62)
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_style := ThemeFactory.make_panel_style(Color("#fdf9f0"), Color("#c7ae8e"), 8, 1)
	art_style.shadow_size = 0
	art_style.content_margin_left = 4
	art_style.content_margin_right = 4
	art_style.content_margin_top = 4
	art_style.content_margin_bottom = 4
	art_frame.add_theme_stylebox_override("panel", art_style)
	vbox.add_child(art_frame)

	_icon_holder = CenterContainer.new()
	_icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(_icon_holder)

	# 卡名
	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.max_lines_visible = 2
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_name_label.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_name_label)

	# 效果描述
	_desc_label = Label.new()
	_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.clip_text = true
	_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_label.add_theme_font_override("font", ThemeFactory.get_font(false))
	_desc_label.add_theme_font_size_override("font_size", 13)
	_desc_label.add_theme_color_override("font_color", ThemeFactory.INK)
	vbox.add_child(_desc_label)

	# 底部台味風味語提示
	_flavor_label = Label.new()
	_flavor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flavor_label.clip_text = true
	_flavor_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_flavor_label.max_lines_visible = 1
	_flavor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flavor_label.add_theme_font_override("font", ThemeFactory.get_font(false))
	_flavor_label.add_theme_font_size_override("font_size", 11)
	_flavor_label.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	vbox.add_child(_flavor_label)

	# 上滑打出即時提示（預設隱藏）
	_drag_hint_label = Label.new()
	_drag_hint_label.text = "▲ 放開打出！"
	_drag_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drag_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_hint_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_drag_hint_label.add_theme_font_size_override("font_size", 13)
	_drag_hint_label.add_theme_color_override("font_color", Color("#1e6e36"))
	_drag_hint_label.visible = false
	vbox.add_child(_drag_hint_label)


func setup_card(data: Dictionary, index: int, cost: int, is_playable: bool, is_selected: bool = false, allow_drag: bool = true) -> void:
	card_data = data.duplicate(true)
	hand_index = index
	effective_cost = cost
	playable = is_playable
	selected = is_selected
	enable_drag_play = allow_drag

	var category: String = str(card_data.get("category", "food"))
	var cat_color: Color = ThemeFactory.get_category_color(category)
	var cat_label_str: String = ThemeFactory.get_category_label(category)
	var rarity: String = str(card_data.get("rarity", "common"))
	var rarity_info: Dictionary = RARITY_BADGES.get(rarity, RARITY_BADGES["common"])
	var upgraded: bool = bool(card_data.get("upgraded", card_data.get("is_upgraded", false)))
	var base_cost: int = int(card_data.get("cost", cost))

	# 費用顯示
	_cost_label.text = str(effective_cost)
	var cost_bg: Color = Color("#e0a63a")
	if not playable:
		cost_bg = Color("#8a2b2b")
	elif effective_cost < base_cost:
		cost_bg = Color("#16a085")
	var cost_style := ThemeFactory.make_panel_style(cost_bg, Color("#fff5db"), 16, 2)
	cost_style.shadow_size = 0
	cost_style.content_margin_left = 2
	cost_style.content_margin_right = 2
	cost_style.content_margin_top = 0
	cost_style.content_margin_bottom = 0
	_cost_badge.add_theme_stylebox_override("panel", cost_style)
	_cost_label.add_theme_color_override("font_color", Color.WHITE if playable else Color("#ffc0c0"))

	# 頂部橫幅樣式
	var header_style := ThemeFactory.make_panel_style(cat_color.darkened(0.15), Color(0, 0, 0, 0), 8, 0)
	header_style.shadow_size = 0
	header_style.content_margin_left = 4
	header_style.content_margin_right = 6
	header_style.content_margin_top = 3
	header_style.content_margin_bottom = 3
	_header_panel.add_theme_stylebox_override("panel", header_style)

	_cat_label.text = "%s・%s" % [cat_label_str, str(rarity_info["text"])]
	_cat_label.add_theme_color_override("font_color", rarity_info["color"])

	# 圖示渲染
	for child in _icon_holder.get_children():
		child.queue_free()
	var icon_name: String = str(card_data.get("icon", "rice_bowl"))
	var icon_ctrl: Control = _create_icon_safe(icon_name, Vector2(52, 52))
	icon_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_holder.add_child(icon_ctrl)

	# 卡名、效果、台味語
	_name_label.text = str(card_data.get("name", "神秘卡牌"))
	_name_label.add_theme_color_override("font_color", Color("#1e6e36") if upgraded else ThemeFactory.INK)

	var desc_str: String = str(card_data.get("description", ""))
	if bool(card_data.get("exhaust", false)):
		desc_str += "（消耗）"
	_desc_label.text = desc_str

	var flavor_str: String = str(card_data.get("flavor", ""))
	_flavor_label.text = flavor_str
	_flavor_label.visible = not flavor_str.is_empty()

	_refresh_visual_state()


func set_selected(val: bool) -> void:
	selected = val
	_refresh_visual_state()


func _refresh_visual_state() -> void:
	var category: String = str(card_data.get("category", "food"))
	var cat_color: Color = ThemeFactory.get_category_color(category)

	var bg_col: Color = Color("#f9f3e6") if playable else Color("#e3d8c4")
	var border_col: Color = cat_color if playable else Color("#9c8a74")
	var border_w: int = 2
	var is_vertical_dragging: bool = (_gesture_mode == GestureMode.VERTICAL_PLAY)
	var ready_to_play: bool = is_vertical_dragging and _drag_offset_y <= -DRAG_PLAY_THRESHOLD

	if ready_to_play:
		bg_col = Color("#e4f6e8")
		border_col = Color("#2d7d46")
		border_w = 4
	elif is_vertical_dragging:
		bg_col = Color("#fff5d6")
		border_col = Color("#c98a24")
		border_w = 3
	elif selected:
		bg_col = Color("#fff8e0")
		border_col = Color("#c98a24")
		border_w = 4

	var card_style := ThemeFactory.make_panel_style(bg_col, border_col, 14, border_w)
	card_style.content_margin_left = 0
	card_style.content_margin_right = 0
	card_style.content_margin_top = 0
	card_style.content_margin_bottom = 0
	add_theme_stylebox_override("panel", card_style)

	modulate = Color.WHITE if playable else Color(0.86, 0.83, 0.78, 0.92)
	if ready_to_play:
		_drag_hint_label.text = "▲ 放開直接打出！"
		_drag_hint_label.add_theme_color_override("font_color", Color("#1e6e36"))
		_drag_hint_label.visible = true
	elif is_vertical_dragging and _drag_offset_y < -GESTURE_LOCK_DIST:
		_drag_hint_label.text = "▲ 繼續上滑出牌"
		_drag_hint_label.add_theme_color_override("font_color", Color("#9e6214"))
		_drag_hint_label.visible = true
	else:
		_drag_hint_label.visible = false


func _gui_input(event: InputEvent) -> void:
	# 1. 原生觸控事件（手機真機優先處理，避免與模擬滑鼠重複觸發）
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		_last_touch_ms = Time.get_ticks_msec()
		var gpos: Vector2 = get_global_transform_with_canvas() * st.position
		if st.pressed:
			if _active_touch_index == -1:
				_active_touch_index = st.index
				_begin_pointer(gpos)
		elif st.index == _active_touch_index:
			_active_touch_index = -1
			_end_pointer(gpos)
		return

	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_last_touch_ms = Time.get_ticks_msec()
		if sd.index == _active_touch_index and _pressing:
			var gpos: Vector2 = get_global_transform_with_canvas() * sd.position
			_move_pointer(gpos)
		return

	# 2. 滑鼠事件（桌面遊玩與測試；若剛有觸控事件則略過模擬滑鼠防雙重觸發）
	if _active_touch_index != -1 or (Time.get_ticks_msec() - _last_touch_ms) < TOUCH_MOUSE_DEDUP_MS:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pointer(mb.global_position)
			elif _pressing:
				_end_pointer(mb.global_position)
	elif event is InputEventMouseMotion and _pressing:
		var mm: InputEventMouseMotion = event
		_move_pointer(mm.global_position)


func _begin_pointer(global_pos: Vector2) -> void:
	_pressing = true
	_gesture_mode = GestureMode.NONE
	_press_global_pos = global_pos
	_drag_offset_y = 0.0
	_base_pos_y = position.y
	_has_base_pos_y = true
	_threshold_haptic_fired = false


func _move_pointer(global_pos: Vector2) -> void:
	var delta: Vector2 = global_pos - _press_global_pos

	# 尚未鎖定手勢方向前，依首次明顯位移精準判定「水平捲動手牌」或「垂直上滑出牌」
	if _gesture_mode == GestureMode.NONE:
		if delta.length() < GESTURE_LOCK_DIST:
			return
		# 水平位移優先交還給 ScrollContainer 順暢捲動手牌
		if absf(delta.x) >= absf(delta.y) * 0.9 or not (enable_drag_play and playable):
			_gesture_mode = GestureMode.HORIZONTAL_SCROLL
			return
		if delta.y < -GESTURE_LOCK_DIST and absf(delta.y) > absf(delta.x) * 1.15:
			_gesture_mode = GestureMode.VERTICAL_PLAY
		else:
			_gesture_mode = GestureMode.HORIZONTAL_SCROLL
			return

	if _gesture_mode == GestureMode.VERTICAL_PLAY:
		_drag_offset_y = clampf(delta.y, -110.0, 0.0)
		pivot_offset = size * 0.5
		scale = Vector2(1.06, 1.06)
		z_index = 20
		if _has_base_pos_y:
			position.y = _base_pos_y + _drag_offset_y * 0.52
		if _drag_offset_y <= -DRAG_PLAY_THRESHOLD and not _threshold_haptic_fired:
			_threshold_haptic_fired = true
			_vibrate_haptic(15)
		_refresh_visual_state()
		accept_event()


func _end_pointer(global_pos: Vector2) -> void:
	var dist: float = global_pos.distance_to(_press_global_pos)
	var was_ready_drag: bool = (_gesture_mode == GestureMode.VERTICAL_PLAY) and (_drag_offset_y <= -DRAG_PLAY_THRESHOLD)
	var was_tap: bool = (_gesture_mode == GestureMode.NONE) and (dist <= TAP_MAX_DIST)
	_reset_drag_visual()
	_pressing = false
	_gesture_mode = GestureMode.NONE

	if was_ready_drag and enable_drag_play and playable:
		accept_event()
		card_drag_played.emit(hand_index)
	elif was_tap:
		accept_event()
		card_tapped.emit(hand_index)


func _reset_drag_visual() -> void:
	_drag_offset_y = 0.0
	_threshold_haptic_fired = false
	scale = Vector2.ONE
	z_index = 0
	if _has_base_pos_y:
		position.y = _base_pos_y
	_has_base_pos_y = false
	_refresh_visual_state()


func _vibrate_haptic(duration_ms: int) -> void:
	if duration_ms <= 0 or DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(duration_ms)


func _create_icon_safe(icon_name: String, icon_size: Vector2) -> Control:
	if ResourceLoader.exists(ICON_RENDERER_PATH):
		var renderer: GDScript = load(ICON_RENDERER_PATH)
		if renderer != null and renderer.has_method("create_icon"):
			var ctrl: Variant = renderer.call("create_icon", icon_name, icon_size, Color.WHITE)
			if ctrl is Control:
				return ctrl
	var fallback := ColorRect.new()
	fallback.custom_minimum_size = icon_size
	fallback.color = ThemeFactory.get_category_color(str(card_data.get("category", "food")))
	return fallback
