# 戰鬥畫面 UI（專為 720x1280 直向手機單手操作設計）
# 負責呈現敵人意圖、台灣神獸召喚區、玩家狀態、手牌操作、漂浮傷害字與戰後獎勵結算。
extends Control

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const CombatManagerScript = preload("res://scripts/combat/combat_manager.gd")
const CardWidgetScript = preload("res://scripts/ui/card_widget.gd")

const ICON_RENDERER_PATH := "res://scripts/ui/icon_renderer.gd"
const OVERLAY_PATH := "res://scripts/ui/deck_relic_overlay.gd"

signal screen_finished(next_action: String, payload: Dictionary)

var combat: Node = null
var _ui_built: bool = false
var _selected_enemy_index: int = 0
var _selected_hand_index: int = -1
var _enemy_turn_busy: bool = false
var _battle_tier: String = "normal"
var _battle_floor: int = 1
var _transition_emitted: bool = false

# 頂部狀態列與版面容器元件
var _main_vbox: VBoxContainer = null
var _arena_center: CenterContainer = null
var _hand_scroll: ScrollContainer = null
var _era_label: Label = null
var _hp_top_label: Label = null
var _gold_top_label: Label = null
var _frag_top_label: Label = null
var _relic_strip: HBoxContainer = null
var _log_label: Label = null

# 中央敵人與神獸區元件
var _enemy_row: HBoxContainer = null
var _enemy_panels: Array = []
var _summon_row: HBoxContainer = null
var _summon_slots: Array = []

# 玩家狀態列元件
var _player_bar_panel: PanelContainer = null
var _energy_orb_panel: PanelContainer = null
var _energy_label: Label = null
var _player_hp_bar: ProgressBar = null
var _player_hp_text: Label = null
var _player_block_badge: PanelContainer = null
var _player_block_label: Label = null
var _player_status_row: HBoxContainer = null
var _turn_badge_label: Label = null

# 手牌與底部行動列元件
var _hand_hbox: HBoxContainer = null
var _draw_pile_btn: Button = null
var _discard_pile_btn: Button = null
var _end_turn_btn: Button = null

# 浮動元件：放大卡牌預覽、漂浮傷害字層、戰後獎勵/戰敗彈窗
var _preview_panel: PanelContainer = null
var _preview_title: Label = null
var _preview_meta: Label = null
var _preview_desc: Label = null
var _preview_calc: Label = null
var _preview_flavor: Label = null
var _preview_icon_holder: CenterContainer = null
var _preview_play_btn: Button = null
var _preview_cancel_btn: Button = null

var _fx_layer: Control = null
var _modal_layer: Control = null
var _layout_ready: bool = false
var _pending_floating_texts: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)
	if not _ui_built:
		_build_ui()
	if not resized.is_connected(_apply_responsive_layout):
		resized.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if handle_back_action():
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back_action()


## 處理手機返回鍵或 ui_cancel：優先關閉開啟中的彈窗，其次取消已選取卡牌預覽
func handle_back_action() -> bool:
	# 1. 若有開啟的牌組／遺物彈窗，優先關閉最上層彈窗
	var overlays: Array = get_tree().get_nodes_in_group("gaji_modal_overlay") if is_inside_tree() else []
	if not overlays.is_empty():
		var top_overlay: Node = overlays[overlays.size() - 1]
		if is_instance_valid(top_overlay):
			if top_overlay.has_method("close_overlay"):
				top_overlay.call("close_overlay")
			else:
				top_overlay.queue_free()
			_vibrate_haptic(12)
			return true

	# 2. 若已選取手牌或展開預覽面板，取消選取並收起預覽
	if _selected_hand_index >= 0 or (_preview_panel != null and _preview_panel.visible):
		_selected_hand_index = -1
		if _preview_panel != null:
			_preview_panel.visible = false
		_play_sfx("click")
		_vibrate_haptic(12)
		_refresh_hand_ui()
		return true

	return false


func _vibrate_haptic(duration_ms: int) -> void:
	if duration_ms <= 0 or DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(duration_ms)


func setup(payload: Dictionary = {}) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _ui_built:
		ThemeFactory.apply_app_theme(self)
		_build_ui()

	_battle_tier = str(payload.get("tier", "normal"))
	_battle_floor = maxi(1, int(payload.get("floor", _get_current_floor_fallback())))
	_selected_enemy_index = 0
	_selected_hand_index = -1
	_enemy_turn_busy = false
	_transition_emitted = false
	_layout_ready = false
	_pending_floating_texts.clear()

	# 清除舊彈窗
	for c in _modal_layer.get_children():
		c.queue_free()

	# 建立或重置 CombatManager
	if combat != null and is_instance_valid(combat):
		combat.queue_free()
	combat = CombatManagerScript.new()
	add_child(combat)
	combat.state_changed.connect(_refresh_all_ui)
	combat.floating_text_requested.connect(_on_floating_text_requested)
	combat.hit_feedback_requested.connect(_on_hit_feedback_requested)
	combat.combat_log.connect(_on_combat_log)
	combat.battle_won.connect(_on_battle_won)
	combat.battle_lost.connect(_on_battle_lost)

	combat.start_combat(_battle_tier, _battle_floor)
	_selected_enemy_index = maxi(0, combat.get_first_alive_enemy_index())
	_refresh_all_ui()

	# 開戰顯示第一位敵人的台味嗆聲
	if not combat.enemies.is_empty():
		var taunt: String = str(combat.enemies[0].taunt)
		if not taunt.is_empty():
			_log_label.text = "%s：%s" % [combat.enemies[0].enemy_name, taunt]

	# 等待首幀版面排版完成後再顯示開場遺物漂浮字，避免出現在左上角 (0, 0)
	call_deferred("_mark_layout_ready_and_flush")


func _get_current_floor_fallback() -> int:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		return maxi(1, int(gs.get("current_floor")))
	return 1


func _play_sfx(sfx_name: String) -> void:
	var sfx: Node = get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", sfx_name)


func _build_ui() -> void:
	_ui_built = true

	# 1. 手繪水彩紅燈籠老街背景＋暖米紙張與茄芷袋織紋上下邊條
	var bg: Control = ThemeFactory.create_scene_backdrop("lantern_alley", 0.74)
	add_child(bg)

	# 2. 主直向版面容器（上下留白 26px 避開 22px 茄芷袋編織邊條）
	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 12)
	root_margin.add_theme_constant_override("margin_right", 12)
	root_margin.add_theme_constant_override("margin_top", 26)
	root_margin.add_theme_constant_override("margin_bottom", 26)
	add_child(root_margin)

	_main_vbox = VBoxContainer.new()
	_main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_vbox.add_theme_constant_override("separation", 8)
	root_margin.add_child(_main_vbox)

	# ── 區塊一：頂部狀態與遺物列 ──
	_main_vbox.add_child(_build_top_hud())

	# ── 區塊二：單行戰況提示條 ──
	var log_panel := PanelContainer.new()
	var log_style := ThemeFactory.make_panel_style(Color(0.97, 0.94, 0.88, 0.92), Color("#a8845e"), 10, 1)
	log_style.shadow_size = 0
	log_style.content_margin_left = 12
	log_style.content_margin_right = 12
	log_style.content_margin_top = 5
	log_style.content_margin_bottom = 5
	log_panel.add_theme_stylebox_override("panel", log_style)
	_log_label = Label.new()
	_log_label.text = "準備迎戰！"
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_log_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_log_label.max_lines_visible = 1
	_log_label.add_theme_font_size_override("font_size", 16)
	_log_label.add_theme_color_override("font_color", ThemeFactory.INK)
	log_panel.add_child(_log_label)
	_main_vbox.add_child(log_panel)

	# ── 區塊三：敵人戰場區（中央上方）──
	_arena_center = CenterContainer.new()
	_arena_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arena_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena_center.custom_minimum_size = Vector2(0, 280)
	_main_vbox.add_child(_arena_center)

	_enemy_row = HBoxContainer.new()
	_enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_row.add_theme_constant_override("separation", 14)
	_arena_center.add_child(_enemy_row)

	# ── 區塊四：台灣神獸召喚區（3 格）──
	_main_vbox.add_child(_build_summon_zone())

	# ── 區塊五：玩家狀態列（能量球 + HP + 格擋 + 狀態標籤）──
	_main_vbox.add_child(_build_player_status_bar())

	# ── 區塊六：橫向可捲動手牌區 ──
	var hand_panel := PanelContainer.new()
	hand_panel.custom_minimum_size = Vector2(0, 256)
	var hand_style := ThemeFactory.make_panel_style(Color(0.91, 0.85, 0.75, 0.82), Color("#8c6848"), 14, 2)
	hand_style.shadow_size = 0
	hand_style.content_margin_left = 6
	hand_style.content_margin_right = 6
	hand_style.content_margin_top = 8
	hand_style.content_margin_bottom = 6
	hand_panel.add_theme_stylebox_override("panel", hand_style)
	_main_vbox.add_child(hand_panel)

	_hand_scroll = ScrollContainer.new()
	_hand_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hand_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_hand_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_hand_scroll.follow_focus = false
	_hand_scroll.scroll_deadzone = 8
	hand_panel.add_child(_hand_scroll)

	_hand_hbox = HBoxContainer.new()
	_hand_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hand_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_hand_hbox.add_theme_constant_override("separation", 8)
	_hand_scroll.add_child(_hand_hbox)

	# ── 區塊七：底部操作列（抽牌堆 / 棄牌堆 / 結束回合）──
	_main_vbox.add_child(_build_bottom_action_bar())

	# 3. 浮動卡牌放大預覽面板（點選卡牌時顯示於手牌上方）
	_build_card_preview_popup()

	# 4. 漂浮傷害字特效層
	_fx_layer = Control.new()
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.z_index = 45
	add_child(_fx_layer)

	# 5. 戰後獎勵 / 戰敗遮罩層
	_modal_layer = Control.new()
	_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_layer.z_index = 60
	add_child(_modal_layer)


func _build_top_hud() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := ThemeFactory.make_panel_style(Color(0.95, 0.90, 0.81, 0.94), ThemeFactory.PANEL_BORDER, 14, 2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	# 上排：年代層數 + 手繪圖示狀態（HP / 銅板 / 記憶碎片）+ 牌組按鈕
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vbox.add_child(row1)

	_era_label = Label.new()
	_era_label.text = "第 1 層・2024"
	_era_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_era_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_era_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_era_label.add_theme_font_size_override("font_size", 18)
	_era_label.add_theme_color_override("font_color", Color("#8c2d23"))
	row1.add_child(_era_label)

	var hp_chip := HBoxContainer.new()
	hp_chip.add_theme_constant_override("separation", 3)
	hp_chip.add_child(_create_ui_icon_safe("heart", Vector2(20, 20)))
	_hp_top_label = _make_hud_stat_label("70/70", Color("#b52d2a"))
	hp_chip.add_child(_hp_top_label)
	row1.add_child(hp_chip)

	_gold_top_label = _make_hud_stat_label("🪙 99", Color("#9c6210"))
	row1.add_child(_gold_top_label)

	var frag_chip := HBoxContainer.new()
	frag_chip.add_theme_constant_override("separation", 3)
	frag_chip.add_child(_create_ui_icon_safe("fragment", Vector2(20, 20)))
	_frag_top_label = _make_hud_stat_label("0", Color("#5a3b8c"))
	frag_chip.add_child(_frag_top_label)
	row1.add_child(frag_chip)

	var deck_btn := ThemeFactory.make_button("牌組", Color("#1f5c99"), 16, 44)
	deck_btn.custom_minimum_size = Vector2(76, 44)
	deck_btn.pressed.connect(_on_view_full_deck_pressed)
	row1.add_child(deck_btn)

	# 下排：阿嬤舊物（遺物）橫向條（可點擊查看阿嬤故事）
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	vbox.add_child(row2)

	var relic_title_btn := ThemeFactory.make_button("阿嬤舊物", Color("#6e4b2b"), 14, 40)
	relic_title_btn.custom_minimum_size = Vector2(96, 40)
	relic_title_btn.pressed.connect(_on_view_relics_pressed)
	row2.add_child(relic_title_btn)

	var relic_scroll := ScrollContainer.new()
	relic_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_scroll.custom_minimum_size = Vector2(0, 40)
	relic_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	relic_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	relic_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	relic_scroll.scroll_deadzone = 8
	row2.add_child(relic_scroll)

	_relic_strip = HBoxContainer.new()
	_relic_strip.add_theme_constant_override("separation", 6)
	relic_scroll.add_child(_relic_strip)

	return panel


func _make_hud_stat_label(initial_text: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = initial_text
	lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _build_summon_zone() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := ThemeFactory.make_panel_style(Color(0.91, 0.94, 0.88, 0.93), ThemeFactory.GAJI_GREEN, 12, 2)
	style.shadow_size = 0
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var caption := Label.new()
	caption.text = "台灣神獸召喚區（回合結束自動支援）"
	caption.add_theme_font_override("font", ThemeFactory.get_font(true))
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("#1e5c31"))
	vbox.add_child(caption)

	_summon_row = HBoxContainer.new()
	_summon_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_summon_row)

	_summon_slots.clear()
	for i in range(3):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 62)
		_summon_row.add_child(slot)
		_summon_slots.append(slot)

	return panel


func _build_player_status_bar() -> PanelContainer:
	_player_bar_panel = PanelContainer.new()
	var style := ThemeFactory.make_panel_style(Color(0.95, 0.90, 0.81, 0.95), ThemeFactory.GAJI_RED, 14, 2)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_player_bar_panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_player_bar_panel.add_child(hbox)

	# 左：能量球（搭配手繪閃電氣力圖示）
	_energy_orb_panel = PanelContainer.new()
	_energy_orb_panel.custom_minimum_size = Vector2(68, 68)
	hbox.add_child(_energy_orb_panel)

	var energy_vbox := VBoxContainer.new()
	energy_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	energy_vbox.add_theme_constant_override("separation", -2)
	_energy_orb_panel.add_child(energy_vbox)

	var e_top := HBoxContainer.new()
	e_top.alignment = BoxContainer.ALIGNMENT_CENTER
	e_top.add_theme_constant_override("separation", 2)
	e_top.add_child(_create_ui_icon_safe("energy", Vector2(14, 14)))
	var e_cap := Label.new()
	e_cap.text = "氣力"
	e_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	e_cap.add_theme_font_size_override("font_size", 10)
	e_cap.add_theme_color_override("font_color", Color("#fff8dc"))
	e_top.add_child(e_cap)
	energy_vbox.add_child(e_top)

	_energy_label = Label.new()
	_energy_label.text = "3/3"
	_energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_energy_label.add_theme_font_size_override("font_size", 20)
	_energy_label.add_theme_color_override("font_color", Color.WHITE)
	energy_vbox.add_child(_energy_label)

	# 中：生命條 + 格擋 + 狀態列
	var mid_vbox := VBoxContainer.new()
	mid_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_vbox.add_theme_constant_override("separation", 6)
	hbox.add_child(mid_vbox)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	mid_vbox.add_child(hp_row)

	var hp_bar_wrap := Control.new()
	hp_bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar_wrap.custom_minimum_size = Vector2(0, 28)
	hp_row.add_child(hp_bar_wrap)

	_player_hp_bar = ProgressBar.new()
	_player_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player_hp_bar.show_percentage = false
	var p_fill := ThemeFactory.make_panel_style(Color("#d9483b"), Color(0, 0, 0, 0), 8, 0)
	p_fill.shadow_size = 0
	_player_hp_bar.add_theme_stylebox_override("fill", p_fill)
	hp_bar_wrap.add_child(_player_hp_bar)

	_player_hp_text = Label.new()
	_player_hp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_player_hp_text.add_theme_font_override("font", ThemeFactory.get_font(true))
	_player_hp_text.add_theme_font_size_override("font_size", 16)
	_player_hp_text.add_theme_color_override("font_color", Color.WHITE)
	hp_bar_wrap.add_child(_player_hp_text)

	_player_block_badge = PanelContainer.new()
	var blk_style := ThemeFactory.make_panel_style(Color("#1f5c99"), Color("#89c4ff"), 10, 2)
	blk_style.shadow_size = 0
	blk_style.content_margin_left = 6
	blk_style.content_margin_right = 8
	blk_style.content_margin_top = 2
	blk_style.content_margin_bottom = 2
	_player_block_badge.add_theme_stylebox_override("panel", blk_style)
	var blk_hbox := HBoxContainer.new()
	blk_hbox.add_theme_constant_override("separation", 4)
	blk_hbox.add_child(_create_ui_icon_safe("shield", Vector2(18, 18)))
	_player_block_label = Label.new()
	_player_block_label.text = "0"
	_player_block_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_player_block_label.add_theme_font_size_override("font_size", 16)
	_player_block_label.add_theme_color_override("font_color", Color("#ffffff"))
	blk_hbox.add_child(_player_block_label)
	_player_block_badge.add_child(blk_hbox)
	hp_row.add_child(_player_block_badge)

	_player_status_row = HBoxContainer.new()
	_player_status_row.add_theme_constant_override("separation", 6)
	mid_vbox.add_child(_player_status_row)

	# 右：回合數徽章
	var turn_box := PanelContainer.new()
	var turn_style := ThemeFactory.make_panel_style(Color("#f7efe0"), Color("#a67c52"), 10, 1)
	turn_style.shadow_size = 0
	turn_style.content_margin_left = 8
	turn_style.content_margin_right = 8
	turn_style.content_margin_top = 4
	turn_style.content_margin_bottom = 4
	turn_box.add_theme_stylebox_override("panel", turn_style)
	_turn_badge_label = Label.new()
	_turn_badge_label.text = "第 1\n回合"
	_turn_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_badge_label.add_theme_font_override("font", ThemeFactory.get_font(true))
	_turn_badge_label.add_theme_font_size_override("font_size", 14)
	_turn_badge_label.add_theme_color_override("font_color", ThemeFactory.INK)
	turn_box.add_child(_turn_badge_label)
	hbox.add_child(turn_box)

	return _player_bar_panel


func _build_bottom_action_bar() -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)

	_draw_pile_btn = ThemeFactory.make_button("抽牌堆 (0)", Color("#2a547e"), 18, 66)
	_draw_pile_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_draw_pile_btn.pressed.connect(_on_draw_pile_pressed)
	hbox.add_child(_draw_pile_btn)

	_discard_pile_btn = ThemeFactory.make_button("棄牌堆 (0)", Color("#5c4a3d"), 18, 66)
	_discard_pile_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_discard_pile_btn.pressed.connect(_on_discard_pile_pressed)
	hbox.add_child(_discard_pile_btn)

	_end_turn_btn = ThemeFactory.make_button("結束回合", Color("#c83e3b"), 24, 68)
	_end_turn_btn.custom_minimum_size = Vector2(236, 68)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	hbox.add_child(_end_turn_btn)

	return hbox


func _build_card_preview_popup() -> void:
	_preview_panel = PanelContainer.new()
	_preview_panel.z_index = 35
	_preview_panel.visible = false
	# 固定錨定於手牌與底部列正上方，確保在 16:9 與 20:9 長螢幕都不會過度拉伸
	_preview_panel.anchor_left = 0.03
	_preview_panel.anchor_right = 0.97
	_preview_panel.anchor_top = 1.0
	_preview_panel.anchor_bottom = 1.0
	_preview_panel.offset_left = 0
	_preview_panel.offset_right = 0
	_preview_panel.offset_top = -690
	_preview_panel.offset_bottom = -352
	var p_style := ThemeFactory.make_panel_style(Color(0.98, 0.95, 0.89, 0.98), Color("#c98a24"), 18, 3)
	p_style.content_margin_left = 16
	p_style.content_margin_right = 16
	p_style.content_margin_top = 12
	p_style.content_margin_bottom = 12
	_preview_panel.add_theme_stylebox_override("panel", p_style)
	add_child(_preview_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_preview_panel.add_child(vbox)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(top_hbox)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(72, 72)
	var ib_style := ThemeFactory.make_panel_style(Color("#fdf9f0"), Color("#bfa27e"), 12, 2)
	ib_style.shadow_size = 0
	ib_style.content_margin_left = 4
	ib_style.content_margin_right = 4
	ib_style.content_margin_top = 4
	ib_style.content_margin_bottom = 4
	icon_box.add_theme_stylebox_override("panel", ib_style)
	_preview_icon_holder = CenterContainer.new()
	icon_box.add_child(_preview_icon_holder)
	top_hbox.add_child(icon_box)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 3)
	top_hbox.add_child(text_col)

	_preview_title = Label.new()
	_preview_title.add_theme_font_override("font", ThemeFactory.get_font(true))
	_preview_title.add_theme_font_size_override("font_size", 24)
	_preview_title.add_theme_color_override("font_color", ThemeFactory.INK)
	text_col.add_child(_preview_title)

	_preview_meta = Label.new()
	_preview_meta.add_theme_font_size_override("font_size", 16)
	_preview_meta.add_theme_color_override("font_color", Color("#8c5618"))
	text_col.add_child(_preview_meta)

	_preview_desc = Label.new()
	_preview_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc.add_theme_font_size_override("font_size", 19)
	_preview_desc.add_theme_color_override("font_color", ThemeFactory.INK)
	vbox.add_child(_preview_desc)

	_preview_calc = Label.new()
	_preview_calc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_calc.add_theme_font_override("font", ThemeFactory.get_font(true))
	_preview_calc.add_theme_font_size_override("font_size", 16)
	_preview_calc.add_theme_color_override("font_color", Color("#1e6e36"))
	vbox.add_child(_preview_calc)

	_preview_flavor = Label.new()
	_preview_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_flavor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_flavor.add_theme_font_size_override("font_size", 15)
	_preview_flavor.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	vbox.add_child(_preview_flavor)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_preview_cancel_btn = ThemeFactory.make_button("收起預覽", Color("#594c48"), 20, 64)
	_preview_cancel_btn.custom_minimum_size = Vector2(148, 64)
	_preview_cancel_btn.pressed.connect(_on_preview_cancel_pressed)
	btn_row.add_child(_preview_cancel_btn)

	_preview_play_btn = ThemeFactory.make_button("打出此牌", Color("#2d7d46"), 22, 64)
	_preview_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_play_btn.pressed.connect(_on_preview_play_pressed)
	btn_row.add_child(_preview_play_btn)


func _apply_responsive_layout() -> void:
	if not _ui_built:
		return
	var vw: float = size.x if size.x >= 200.0 else 720.0
	var vh: float = size.y if size.y >= 400.0 else 1280.0
	var is_tall_phone: bool = vh >= 1420.0

	if _main_vbox != null:
		_main_vbox.add_theme_constant_override("separation", 11 if is_tall_phone else 8)
	if _end_turn_btn != null:
		_end_turn_btn.custom_minimum_size = Vector2(clampf(vw * 0.34, 210.0, 248.0), 68.0)
	if _preview_panel != null:
		# 讓預覽視窗穩穩浮在手牌正上方，高度在 20:9 長螢幕維持舒適不拉長
		var preview_h: float = 342.0 if is_tall_phone else 334.0
		var bottom_clear: float = 354.0 if is_tall_phone else 348.0
		_preview_panel.offset_bottom = -bottom_clear
		_preview_panel.offset_top = -(bottom_clear + preview_h)


# ═════════════════════ UI 更新邏輯 ═════════════════════

func _refresh_all_ui() -> void:
	if combat == null or not _ui_built:
		return

	# 若當前鎖定目標已陣亡，自動切換到第一位存活敵人
	if _selected_enemy_index < 0 or _selected_enemy_index >= combat.enemies.size() or not combat.enemies[_selected_enemy_index].is_alive():
		_selected_enemy_index = maxi(0, combat.get_first_alive_enemy_index())

	if _selected_hand_index >= combat.hand.size():
		_selected_hand_index = -1

	_refresh_top_hud()
	_refresh_enemies_ui()
	_refresh_summons_ui()
	_refresh_player_bar()
	_refresh_hand_ui()
	_refresh_preview_popup()
	_refresh_bottom_buttons()


func _refresh_top_hud() -> void:
	var dr: Node = get_node_or_null("/root/DataRegistry")
	var gs: Node = get_node_or_null("/root/GameState")

	var era_year: String = ""
	if dr != null and dr.has_method("get_era"):
		var era: Dictionary = dr.call("get_era", _battle_floor)
		era_year = str(era.get("year", ""))

	var tier_prefix: String = ""
	if _battle_tier == "boss" or _battle_floor >= 15:
		tier_prefix = "【魔王】"
	elif _battle_tier == "elite":
		tier_prefix = "【菁英】"

	if not era_year.is_empty():
		_era_label.text = "%s第 %d 層・%s" % [tier_prefix, _battle_floor, era_year]
	else:
		_era_label.text = "%s第 %d 層" % [tier_prefix, _battle_floor]

	_hp_top_label.text = "%d/%d" % [combat.player_hp, combat.player_max_hp]
	var cur_gold: int = int(gs.get("gold")) if gs != null else 0
	var cur_frag: int = int(gs.get("run_fragments")) if gs != null else 0
	_gold_top_label.text = "🪙 %d" % cur_gold
	_frag_top_label.text = "%d" % cur_frag

	# 重建遺物小圖示條
	for child in _relic_strip.get_children():
		child.queue_free()

	var owned_relics: Array = gs.get("relics") if (gs != null and gs.get("relics") is Array) else []
	for rid in owned_relics:
		var relic_id: String = str(rid)
		var relic_data: Dictionary = dr.call("get_relic", relic_id) if (dr != null and dr.has_method("get_relic")) else {}
		var r_name: String = str(relic_data.get("name", relic_id))
		var r_icon: String = str(relic_data.get("icon", "gaji_bag"))

		var chip := Button.new()
		chip.flat = false
		chip.focus_mode = Control.FOCUS_NONE
		chip.custom_minimum_size = Vector2(0, 34)
		chip.tooltip_text = "%s：%s" % [r_name, str(relic_data.get("effect_text", ""))]
		var chip_style := ThemeFactory.make_panel_style(Color("#f7efe0"), Color("#a67c52"), 10, 1)
		chip_style.shadow_size = 0
		chip_style.content_margin_left = 8
		chip_style.content_margin_right = 8
		chip_style.content_margin_top = 2
		chip_style.content_margin_bottom = 2
		chip.add_theme_stylebox_override("normal", chip_style)
		chip.add_theme_stylebox_override("hover", ThemeFactory.make_panel_style(Color("#fff8ea"), Color("#c98a24"), 10, 1))
		chip.add_theme_stylebox_override("pressed", chip_style)
		chip.pressed.connect(_on_view_relics_pressed)

		var chip_hbox := HBoxContainer.new()
		chip_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_hbox.add_theme_constant_override("separation", 4)
		chip.add_child(chip_hbox)

		var ico: Control = _create_icon_safe(r_icon, Vector2(22, 22))
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_hbox.add_child(ico)

		var lbl := Label.new()
		lbl.text = r_name
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", ThemeFactory.INK)
		chip_hbox.add_child(lbl)

		chip.custom_minimum_size.x = maxi(88, r_name.length() * 14 + 42)
		_relic_strip.add_child(chip)


func _refresh_enemies_ui() -> void:
	for child in _enemy_row.get_children():
		child.queue_free()
	_enemy_panels.clear()

	var enemy_count: int = combat.enemies.size()
	var avail_w: float = (size.x if size.x >= 200.0 else 720.0) - 28.0
	var card_w: int = mini(336, int(avail_w - 20.0)) if enemy_count <= 1 else mini(296, int((avail_w - 16.0) * 0.5))
	var icon_dim: float = 114.0 if (enemy_count <= 1 and _battle_tier == "boss") else (96.0 if enemy_count <= 1 else 76.0)

	for i in range(enemy_count):
		var enemy: RefCounted = combat.enemies[i]
		var is_alive: bool = enemy.is_alive()
		var is_target: bool = (i == _selected_enemy_index and is_alive)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(card_w, 258)
		var border_col: Color = Color("#c98a24") if is_target else (enemy.accent_color if is_alive else Color("#9a8b78"))
		var border_w: int = 4 if is_target else 2
		var bg_col: Color = Color(0.98, 0.95, 0.89, 0.95) if is_alive else Color(0.86, 0.81, 0.73, 0.65)
		var style := ThemeFactory.make_panel_style(bg_col, border_col, 16, border_w)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", style)
		card.modulate = Color.WHITE if is_alive else Color(0.82, 0.80, 0.76, 0.72)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		# 意圖橫幅
		var intent_banner := PanelContainer.new()
		intent_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var summary: Dictionary = enemy.get_intent_summary(combat.player_vulnerable)
		var intent_col: Color = summary["color"] if is_alive else Color("#5a545e")
		var ib_style := ThemeFactory.make_panel_style(intent_col.darkened(0.42), intent_col, 10, 2)
		ib_style.shadow_size = 0
		ib_style.content_margin_left = 8
		ib_style.content_margin_right = 8
		ib_style.content_margin_top = 4
		ib_style.content_margin_bottom = 4
		intent_banner.add_theme_stylebox_override("panel", ib_style)

		var intent_lbl := Label.new()
		intent_lbl.text = str(summary["detail"]) if is_alive else "💀 已擊敗"
		intent_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		intent_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		intent_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		intent_lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
		intent_lbl.add_theme_font_size_override("font_size", 16)
		intent_lbl.add_theme_color_override("font_color", Color.WHITE)
		intent_banner.add_child(intent_lbl)
		vbox.add_child(intent_banner)

		# 敵人插畫
		var ico_wrap := CenterContainer.new()
		ico_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ico_ctrl: Control = _create_icon_safe(enemy.icon, Vector2(icon_dim, icon_dim))
		ico_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico_wrap.add_child(ico_ctrl)
		vbox.add_child(ico_wrap)

		# 敵人名稱與鎖定標記
		var name_lbl := Label.new()
		var target_mark: String = "🎯 " if is_target else ""
		name_lbl.text = "%s%s" % [target_mark, enemy.enemy_name]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
		name_lbl.add_theme_font_size_override("font_size", 19)
		name_lbl.add_theme_color_override("font_color", Color("#9c2f24") if is_target else ThemeFactory.INK)
		vbox.add_child(name_lbl)

		# 血條 + 格擋
		var hp_hbox := HBoxContainer.new()
		hp_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_hbox.add_theme_constant_override("separation", 6)
		vbox.add_child(hp_hbox)

		var bar_wrap := Control.new()
		bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_wrap.custom_minimum_size = Vector2(0, 24)
		bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_hbox.add_child(bar_wrap)

		var hp_bar := ProgressBar.new()
		hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hp_bar.max_value = enemy.max_hp
		hp_bar.value = enemy.hp
		hp_bar.show_percentage = false
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill_col: Color = Color("#c83e3b") if enemy.tier != "boss" else Color("#9b2c6b")
		var e_fill := ThemeFactory.make_panel_style(fill_col, Color(0, 0, 0, 0), 8, 0)
		e_fill.shadow_size = 0
		hp_bar.add_theme_stylebox_override("fill", e_fill)
		bar_wrap.add_child(hp_bar)

		var hp_lbl := Label.new()
		hp_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hp_lbl.text = "%d / %d" % [enemy.hp, enemy.max_hp]
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
		hp_lbl.add_theme_font_size_override("font_size", 14)
		hp_lbl.add_theme_color_override("font_color", Color.WHITE)
		bar_wrap.add_child(hp_lbl)

		if enemy.block > 0:
			hp_hbox.add_child(_make_status_pill("🛡️%d" % enemy.block, Color("#2471a3")))

		# 狀態徽章列（毒 / 力量 / 虛弱 / 脆弱）
		var status_hbox := HBoxContainer.new()
		status_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		status_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_hbox.add_theme_constant_override("separation", 5)
		vbox.add_child(status_hbox)

		if enemy.poison > 0:
			status_hbox.add_child(_make_status_pill("☠️毒%d" % enemy.poison, Color("#1e8449")))
		if enemy.strength != 0:
			status_hbox.add_child(_make_status_pill("💪力%+d" % enemy.strength, Color("#b9770e")))
		if enemy.weak > 0:
			status_hbox.add_child(_make_status_pill("💫虛%d" % enemy.weak, Color("#7d3c98")))
		if enemy.vulnerable > 0:
			status_hbox.add_child(_make_status_pill("🎯脆%d" % enemy.vulnerable, Color("#ba4a00")))

		# 點擊切換鎖定目標
		if is_alive:
			var tap_btn := Button.new()
			tap_btn.flat = true
			tap_btn.focus_mode = Control.FOCUS_NONE
			var empty_sb := StyleBoxEmpty.new()
			tap_btn.add_theme_stylebox_override("normal", empty_sb)
			tap_btn.add_theme_stylebox_override("hover", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.05), Color(0, 0, 0, 0), 16, 0))
			tap_btn.add_theme_stylebox_override("pressed", empty_sb)
			var idx_copy: int = i
			tap_btn.pressed.connect(func():
				_selected_enemy_index = idx_copy
				_play_sfx("click")
				_vibrate_haptic(12)
				_refresh_enemies_ui()
				_refresh_preview_popup()
			)
			card.add_child(tap_btn)

		_enemy_row.add_child(card)
		_enemy_panels.append(card)


func _refresh_summons_ui() -> void:
	for i in range(_summon_slots.size()):
		var slot: PanelContainer = _summon_slots[i]
		for child in slot.get_children():
			child.queue_free()

		if i < combat.summons.size():
			var s: RefCounted = combat.summons[i]
			var active_style := ThemeFactory.make_panel_style(Color("#e8f4e8"), ThemeFactory.GAJI_GREEN, 10, 2)
			active_style.shadow_size = 0
			active_style.content_margin_left = 6
			active_style.content_margin_right = 6
			active_style.content_margin_top = 4
			active_style.content_margin_bottom = 4
			slot.add_theme_stylebox_override("panel", active_style)

			slot.clip_contents = true
			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 5)
			slot.add_child(hbox)

			var ico: Control = _create_icon_safe(s.summon_icon, Vector2(34, 34))
			ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hbox.add_child(ico)

			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.clip_contents = true
			col.alignment = BoxContainer.ALIGNMENT_CENTER
			col.add_theme_constant_override("separation", 2)
			hbox.add_child(col)

			var name_row := HBoxContainer.new()
			name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_row.add_theme_constant_override("separation", 4)
			col.add_child(name_row)

			var s_name := Label.new()
			var lv_tag: String = "+%d" % (s.level - 1) if s.level > 1 else ""
			s_name.text = "%s%s" % [s.summon_name, lv_tag]
			s_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s_name.custom_minimum_size = Vector2(0, 0)
			s_name.clip_text = true
			s_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			s_name.add_theme_font_override("font", ThemeFactory.get_font(true))
			s_name.add_theme_font_size_override("font_size", 12)
			s_name.add_theme_color_override("font_color", Color("#1d4729"))
			name_row.add_child(s_name)

			var dur_lbl := Label.new()
			dur_lbl.text = "%d回" % s.duration
			dur_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
			dur_lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
			dur_lbl.add_theme_font_size_override("font_size", 12)
			dur_lbl.add_theme_color_override("font_color", Color("#9e5b10"))
			name_row.add_child(dur_lbl)

			var eff_lbl := Label.new()
			eff_lbl.text = s.get_effect_summary()
			eff_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eff_lbl.clip_text = true
			eff_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			eff_lbl.add_theme_font_size_override("font_size", 12)
			eff_lbl.add_theme_color_override("font_color", Color("#276338"))
			col.add_child(eff_lbl)
		else:
			var empty_style := ThemeFactory.make_panel_style(Color(0.95, 0.92, 0.86, 0.78), Color("#a8b8a4"), 10, 1)
			empty_style.shadow_size = 0
			empty_style.content_margin_left = 6
			empty_style.content_margin_right = 6
			empty_style.content_margin_top = 4
			empty_style.content_margin_bottom = 4
			slot.add_theme_stylebox_override("panel", empty_style)

			var empty_lbl := Label.new()
			empty_lbl.text = "神獸空位 %d" % (i + 1)
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.add_theme_font_size_override("font_size", 13)
			empty_lbl.add_theme_color_override("font_color", Color("#6e7d6b"))
			slot.add_child(empty_lbl)


func _refresh_player_bar() -> void:
	_energy_label.text = "%d/%d" % [combat.energy, combat.max_energy]
	var orb_bg: Color = Color("#d48b1c") if combat.energy > 0 else Color("#4a3f3a")
	var orb_border: Color = Color("#fff0a8") if combat.energy > 0 else Color("#7d7068")
	var orb_style := ThemeFactory.make_panel_style(orb_bg, orb_border, 34, 3)
	orb_style.shadow_size = 2
	orb_style.content_margin_left = 4
	orb_style.content_margin_right = 4
	orb_style.content_margin_top = 8
	orb_style.content_margin_bottom = 6
	_energy_orb_panel.add_theme_stylebox_override("panel", orb_style)

	_player_hp_bar.max_value = combat.player_max_hp
	_player_hp_bar.value = combat.player_hp
	_player_hp_text.text = "❤️ %d / %d" % [combat.player_hp, combat.player_max_hp]

	_player_block_label.text = "%d" % combat.player_block
	_player_block_badge.visible = combat.player_block > 0

	_turn_badge_label.text = "第 %d\n回合" % combat.turn_number

	for child in _player_status_row.get_children():
		child.queue_free()

	if combat.player_strength != 0:
		_player_status_row.add_child(_make_status_pill("💪力量 %+d" % combat.player_strength, Color("#b9770e")))
	if combat.player_thorns > 0:
		_player_status_row.add_child(_make_status_pill("🌿反傷 %d" % combat.player_thorns, Color("#229954")))
	if combat.double_next_card > 0:
		_player_status_row.add_child(_make_status_pill("⚡下牌雙倍", Color("#d4ac0d")))
	if combat.player_weak > 0:
		_player_status_row.add_child(_make_status_pill("💫虛弱 %d" % combat.player_weak, Color("#7d3c98")))
	if combat.player_vulnerable > 0:
		_player_status_row.add_child(_make_status_pill("🎯脆弱 %d" % combat.player_vulnerable, Color("#ba4a00")))
	if combat.player_poison > 0:
		_player_status_row.add_child(_make_status_pill("☠️中毒 %d" % combat.player_poison, Color("#1e8449")))

	if _player_status_row.get_child_count() == 0:
		var hint := Label.new()
		hint.text = "點牌預覽，再點一次或上滑打出"
		hint.add_theme_font_size_override("font_size", 13)
		hint.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
		_player_status_row.add_child(hint)


func _refresh_hand_ui() -> void:
	for child in _hand_hbox.get_children():
		child.queue_free()

	for i in range(combat.hand.size()):
		var card_dict: Dictionary = combat.hand[i]
		var eff_cost: int = combat.get_card_effective_cost(card_dict)
		var is_playable: bool = (not _enemy_turn_busy) and combat.can_play_card(i, _selected_enemy_index)
		var is_sel: bool = (i == _selected_hand_index)

		var widget: PanelContainer = CardWidgetScript.new()
		widget.setup_card(card_dict, i, eff_cost, is_playable, is_sel, true)
		widget.card_tapped.connect(_on_hand_card_tapped)
		widget.card_drag_played.connect(_on_hand_card_drag_played)
		_hand_hbox.add_child(widget)


func _refresh_preview_popup() -> void:
	if combat == null or _selected_hand_index < 0 or _selected_hand_index >= combat.hand.size() or combat.is_battle_over:
		_preview_panel.visible = false
		return

	var card: Dictionary = combat.hand[_selected_hand_index]
	var eff_cost: int = combat.get_card_effective_cost(card)
	var can_play: bool = (not _enemy_turn_busy) and combat.can_play_card(_selected_hand_index, _selected_enemy_index)
	var category: String = str(card.get("category", "food"))
	var target_mode: String = str(card.get("target", "self"))

	_preview_panel.visible = true
	_preview_title.text = str(card.get("name", "卡牌"))
	var target_cn: String = "單體敵人" if target_mode == "enemy" else ("全體敵人" if target_mode == "all_enemies" else "自身／神獸")
	_preview_meta.text = "耗能 %d ・ %s ・ 目標：%s" % [eff_cost, ThemeFactory.get_category_label(category), target_cn]

	var desc_str: String = str(card.get("description", ""))
	if bool(card.get("exhaust", false)):
		desc_str += "（使用後消耗）"
	_preview_desc.text = desc_str

	# 計算預計傷害提示（含力量/虛弱/目標脆弱加成）
	_preview_calc.text = _build_live_damage_hint(card)
	_preview_calc.visible = not _preview_calc.text.is_empty()

	_preview_flavor.text = str(card.get("flavor", ""))

	for child in _preview_icon_holder.get_children():
		child.queue_free()
	var ico: Control = _create_icon_safe(str(card.get("icon", "rice_bowl")), Vector2(58, 58))
	_preview_icon_holder.add_child(ico)

	_preview_play_btn.disabled = not can_play
	if can_play:
		_preview_play_btn.text = "打出此牌（耗能 %d）" % eff_cost
	elif _enemy_turn_busy:
		_preview_play_btn.text = "敵方行動中…"
	else:
		_preview_play_btn.text = "氣力不足（需要 %d）" % eff_cost


func _build_live_damage_hint(card: Dictionary) -> String:
	var target_enemy: RefCounted = null
	if _selected_enemy_index >= 0 and _selected_enemy_index < combat.enemies.size() and combat.enemies[_selected_enemy_index].is_alive():
		target_enemy = combat.enemies[_selected_enemy_index]

	var hints: Array = []
	var effects: Variant = card.get("effects", [])
	if effects is Array:
		for eff in effects:
			if not (eff is Dictionary):
				continue
			var etype: String = str(eff.get("type", ""))
			var val: int = int(eff.get("value", 0))
			if etype == "damage":
				var hits: int = maxi(1, int(eff.get("hits", 1)))
				var calc: int = combat.calculate_card_damage(val, target_enemy)
				if calc != val:
					var dmg_str: String = "%d×%d" % [calc, hits] if hits > 1 else str(calc)
					hints.append("加成後預計傷害：%s" % dmg_str)
			elif etype == "damage_per_summon":
				var s_count: int = combat.summons.size()
				var calc_s: int = combat.calculate_card_damage(val * s_count, target_enemy) if s_count > 0 else 0
				hints.append("目前場上 %d 隻神獸 → 預計傷害 %d" % [s_count, calc_s])
			elif etype == "damage_per_poison" and target_enemy != null:
				var calc_p: int = combat.calculate_card_damage(val * target_enemy.poison, target_enemy) if target_enemy.poison > 0 else 0
				hints.append("目標中毒 %d 層 → 引爆傷害 %d" % [target_enemy.poison, calc_p])
	if combat.double_next_card > 0:
		hints.append("⚡ 雙倍狀態生效：將發動 2 次！")
	return "　".join(hints)


func _refresh_bottom_buttons() -> void:
	_draw_pile_btn.text = "抽牌堆 (%d)" % combat.draw_pile.size()
	_discard_pile_btn.text = "棄牌堆 (%d)" % combat.discard_pile.size()
	_end_turn_btn.disabled = _enemy_turn_busy or combat.is_battle_over or not combat.player_turn_active
	_end_turn_btn.text = "敵方回合…" if _enemy_turn_busy else "結束回合"


func _make_status_pill(text_str: String, bg_col: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := ThemeFactory.make_panel_style(bg_col, bg_col.lightened(0.35), 8, 1)
	style.shadow_size = 0
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text_str
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	pill.add_child(lbl)
	return pill


# ═════════════════════ 玩家互動事件 ═════════════════════

func _on_hand_card_tapped(hand_index: int) -> void:
	if _enemy_turn_busy or combat == null or combat.is_battle_over:
		return
	if hand_index == _selected_hand_index:
		# 第二次點擊同一張牌：直接打出！
		_try_play_selected_card(hand_index)
	else:
		_selected_hand_index = hand_index
		_play_sfx("click")
		_vibrate_haptic(12)
		_refresh_hand_ui()
		_refresh_preview_popup()


func _on_hand_card_drag_played(hand_index: int) -> void:
	if _enemy_turn_busy or combat == null or combat.is_battle_over:
		return
	_try_play_selected_card(hand_index)


func _on_preview_play_pressed() -> void:
	if _selected_hand_index >= 0:
		_try_play_selected_card(_selected_hand_index)


func _on_preview_cancel_pressed() -> void:
	_selected_hand_index = -1
	_play_sfx("click")
	_vibrate_haptic(12)
	_refresh_hand_ui()
	_refresh_preview_popup()


func _try_play_selected_card(hand_index: int) -> void:
	if combat == null or _enemy_turn_busy or combat.is_battle_over:
		return
	if combat.can_play_card(hand_index, _selected_enemy_index):
		_selected_hand_index = -1
		_preview_panel.visible = false
		_vibrate_haptic(20)
		combat.play_card(hand_index, _selected_enemy_index)
	else:
		_play_sfx("click")
		_vibrate_haptic(10)
		_on_combat_log("氣力不足，無法打出這張牌！")


func _on_end_turn_pressed() -> void:
	if combat == null or _enemy_turn_busy or combat.is_battle_over or not combat.player_turn_active:
		return
	_selected_hand_index = -1
	_preview_panel.visible = false
	_enemy_turn_busy = true
	_play_sfx("click")
	_vibrate_haptic(16)
	_refresh_bottom_buttons()

	# 分階段呈現回合結束 → 神獸支援 → 各敵人依序行動 → 進入下回合
	combat.resolve_player_turn_end()
	if not is_inside_tree() or combat.is_battle_over:
		_enemy_turn_busy = false
		_refresh_bottom_buttons()
		return

	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree() or combat == null or combat.is_battle_over:
		_enemy_turn_busy = false
		return

	for i in range(combat.enemies.size()):
		if not is_inside_tree() or combat == null or combat.is_battle_over:
			break
		if combat.enemies[i].is_alive():
			combat.resolve_single_enemy_turn(i)
			await get_tree().create_timer(0.36).timeout

	if not is_inside_tree() or combat == null:
		return

	_enemy_turn_busy = false
	if not combat.is_battle_over:
		combat.start_next_player_turn()
	_refresh_all_ui()


func _on_view_full_deck_pressed() -> void:
	_play_sfx("click")
	var gs: Node = get_node_or_null("/root/GameState")
	var full_deck: Array = gs.get("deck") if (gs != null and gs.get("deck") is Array) else []
	_open_deck_overlay("目前茄芷袋牌組", full_deck)


func _on_draw_pile_pressed() -> void:
	_play_sfx("click")
	if combat != null:
		_open_deck_overlay("抽牌堆（尚未抽到）", combat.draw_pile)


func _on_discard_pile_pressed() -> void:
	_play_sfx("click")
	if combat != null:
		_open_deck_overlay("棄牌堆", combat.discard_pile)


func _on_view_relics_pressed() -> void:
	_play_sfx("click")
	if ResourceLoader.exists(OVERLAY_PATH):
		var overlay_script: GDScript = load(OVERLAY_PATH)
		if overlay_script != null and overlay_script.has_method("show_relics"):
			overlay_script.call("show_relics", self)


func _open_deck_overlay(title: String, cards: Array) -> void:
	if ResourceLoader.exists(OVERLAY_PATH):
		var overlay_script: GDScript = load(OVERLAY_PATH)
		if overlay_script != null and overlay_script.has_method("show_deck"):
			overlay_script.call("show_deck", self, title, cards)


# ═════════════════════ 視覺特效（漂浮字與震動） ═════════════════════

func _on_combat_log(msg: String) -> void:
	if _log_label != null:
		_log_label.text = msg


func _mark_layout_ready_and_flush() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layout_ready = true
	var queued: Array = _pending_floating_texts.duplicate()
	_pending_floating_texts.clear()
	for idx in range(queued.size()):
		var item: Dictionary = queued[idx]
		_spawn_floating_text(str(item["target_key"]), str(item["text"]), item["color"], -float(idx) * 28.0)


func _on_floating_text_requested(target_key: String, text: String, color: Color) -> void:
	if _fx_layer == null or not is_inside_tree():
		return
	if not _layout_ready:
		_pending_floating_texts.append({"target_key": target_key, "text": text, "color": color})
		return
	_spawn_floating_text(target_key, text, color, 0.0)


func _spawn_floating_text(target_key: String, text: String, color: Color, extra_y_offset: float = 0.0) -> void:
	if _fx_layer == null or not is_inside_tree():
		return
	var anchor_pos: Vector2 = _get_target_screen_center(target_key)
	anchor_pos += Vector2(randf_range(-20.0, 20.0), randf_range(-8.0, 8.0) + extra_y_offset)

	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = anchor_pos - Vector2(60, 18)
	_fx_layer.add_child(lbl)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 58.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)


func _on_hit_feedback_requested(target_key: String, kind: String) -> void:
	if not is_inside_tree():
		return
	# 依事件類型給予手機輕重有別的觸覺震動回饋
	if kind == "damage":
		_vibrate_haptic(38 if target_key == "player" else 26)
	elif kind == "poison":
		_vibrate_haptic(20)
	elif kind == "summon":
		_vibrate_haptic(26)
	elif kind == "block" or kind == "heal":
		_vibrate_haptic(14)

	var target_ctrl: Control = _get_target_control(target_key)
	if target_ctrl == null:
		return

	var base_x: float = target_ctrl.position.x
	var tw: Tween = create_tween()
	if kind == "damage" or kind == "poison":
		var flash_col: Color = Color(1.35, 0.55, 0.55) if kind == "damage" else Color(0.65, 1.35, 0.7)
		tw.tween_property(target_ctrl, "modulate", flash_col, 0.06)
		tw.tween_property(target_ctrl, "position:x", base_x + 10.0, 0.04)
		tw.tween_property(target_ctrl, "position:x", base_x - 10.0, 0.05)
		tw.tween_property(target_ctrl, "position:x", base_x + 6.0, 0.04)
		tw.tween_property(target_ctrl, "position:x", base_x, 0.04)
		tw.tween_property(target_ctrl, "modulate", Color.WHITE, 0.12)
	elif kind == "block" or kind == "heal" or kind == "summon":
		var glow_col: Color = Color(0.75, 1.15, 1.4) if kind == "block" else Color(0.75, 1.35, 0.85)
		tw.tween_property(target_ctrl, "modulate", glow_col, 0.08)
		tw.tween_property(target_ctrl, "modulate", Color.WHITE, 0.18)


func _get_target_control(target_key: String) -> Control:
	if target_key == "player":
		return _player_bar_panel
	if target_key.begins_with("enemy_"):
		var idx: int = int(target_key.trim_prefix("enemy_"))
		if idx >= 0 and idx < _enemy_panels.size() and is_instance_valid(_enemy_panels[idx]):
			return _enemy_panels[idx]
	if target_key.begins_with("summon_"):
		var sidx: int = int(target_key.trim_prefix("summon_"))
		if sidx >= 0 and sidx < _summon_slots.size() and is_instance_valid(_summon_slots[sidx]):
			return _summon_slots[sidx]
	return null


func _get_target_screen_center(target_key: String) -> Vector2:
	var ctrl: Control = _get_target_control(target_key)
	var min_valid_y: float = 300.0 if target_key == "player" else (220.0 if target_key.begins_with("summon_") else 120.0)
	if ctrl != null and ctrl.size.length() > 1.0 and ctrl.global_position.y >= min_valid_y:
		return ctrl.get_global_rect().get_center() - global_position
	var vw: float = size.x if size.x >= 100.0 else 720.0
	var vh: float = size.y if size.y >= 100.0 else 1280.0
	if target_key == "player":
		return Vector2(vw * 0.5, vh * 0.58)
	if target_key.begins_with("summon_"):
		return Vector2(vw * 0.5, vh * 0.49)
	return Vector2(vw * 0.5, vh * 0.28)


# ═════════════════════ 勝利獎勵與戰敗演出 ═════════════════════

func _on_battle_won(rewards: Dictionary) -> void:
	_selected_hand_index = -1
	_preview_panel.visible = false
	_enemy_turn_busy = false
	_vibrate_haptic(55)
	_refresh_all_ui()

	# 立即發放銅板、記憶碎片與菁英遺物（避免漏領）
	var gs: Node = get_node_or_null("/root/GameState")
	var gold_gain: int = int(rewards.get("gold", 0))
	var frag_gain: int = int(rewards.get("fragments", 0))
	var relic_dict: Dictionary = rewards.get("relic", {}) if rewards.get("relic", {}) is Dictionary else {}
	var is_boss: bool = bool(rewards.get("is_boss", false))

	if gs != null:
		if gold_gain > 0 and gs.has_method("change_gold"):
			gs.call("change_gold", gold_gain)
		if frag_gain > 0 and gs.has_method("add_fragments"):
			gs.call("add_fragments", frag_gain)
		if not relic_dict.is_empty() and gs.has_method("add_relic"):
			gs.call("add_relic", str(relic_dict.get("id", "")))

	_refresh_top_hud()

	if is_boss:
		_show_boss_victory_overlay(gold_gain, frag_gain)
	else:
		_show_reward_overlay(rewards)


func _show_boss_victory_overlay(gold_gain: int, frag_gain: int) -> void:
	var card_vbox: VBoxContainer = _create_modal_shell("萬界魔王・擊退成功！", Color("#9e5a10"))

	var story := Label.new()
	story.text = "隨著最後一記重擊，盤踞袋底的萬界魔王化作漫天金紅絲線散去。\n\n紅綠藍編織網的深處透出一盞暖黃燈泡，空氣中飄來熟悉的紅蔥頭與滷肉飯香氣——\n第 15 層・1955 年阿嬤的紅磚灶腳，就在眼前。"
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_size_override("font_size", 20)
	story.add_theme_color_override("font_color", ThemeFactory.INK)
	card_vbox.add_child(story)

	var loot := Label.new()
	loot.text = "獲得 🪙 +%d 銅板　✨ +%d 記憶碎片" % [gold_gain, frag_gain]
	loot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loot.add_theme_font_override("font", ThemeFactory.get_font(true))
	loot.add_theme_font_size_override("font_size", 20)
	loot.add_theme_color_override("font_color", Color("#9c5d12"))
	card_vbox.add_child(loot)

	var go_btn := ThemeFactory.make_button("推開紅磚灶腳的門", Color("#c83e3b"), 24, 68)
	go_btn.pressed.connect(func():
		_play_sfx("victory")
		_emit_finish_once("victory", {})
	)
	card_vbox.add_child(go_btn)


func _show_reward_overlay(rewards: Dictionary) -> void:
	var gold_gain: int = int(rewards.get("gold", 0))
	var frag_gain: int = int(rewards.get("fragments", 0))
	var relic_dict: Dictionary = rewards.get("relic", {}) if rewards.get("relic", {}) is Dictionary else {}
	var card_choices: Array = rewards.get("card_choices", []) if rewards.get("card_choices", []) is Array else []

	var card_vbox: VBoxContainer = _create_modal_shell("戰鬥勝利！清點茄芷袋戰利品", Color("#9e5a10"))

	# 銅板與記憶碎片摘要
	var loot_panel := PanelContainer.new()
	loot_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG, Color("#a67c52"), 12, 2))
	var loot_vbox := VBoxContainer.new()
	loot_vbox.add_theme_constant_override("separation", 6)
	loot_panel.add_child(loot_vbox)

	var base_loot := Label.new()
	base_loot.text = "已收入袋中：🪙 +%d 銅板　　✨ +%d 記憶碎片" % [gold_gain, frag_gain]
	base_loot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	base_loot.add_theme_font_override("font", ThemeFactory.get_font(true))
	base_loot.add_theme_font_size_override("font_size", 20)
	base_loot.add_theme_color_override("font_color", Color("#7c4610"))
	loot_vbox.add_child(base_loot)

	# 菁英戰限定：阿嬤舊物獎勵
	if not relic_dict.is_empty():
		var relic_row := HBoxContainer.new()
		relic_row.add_theme_constant_override("separation", 10)
		loot_vbox.add_child(relic_row)

		relic_row.add_child(_create_icon_safe(str(relic_dict.get("icon", "gaji_bag")), Vector2(46, 46)))
		var r_col := VBoxContainer.new()
		r_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var r_title := Label.new()
		r_title.text = "拾獲阿嬤舊物：【%s】" % str(relic_dict.get("name", "舊物"))
		r_title.add_theme_font_override("font", ThemeFactory.get_font(true))
		r_title.add_theme_font_size_override("font_size", 18)
		r_title.add_theme_color_override("font_color", Color("#8c4a12"))
		r_col.add_child(r_title)

		var r_eff := Label.new()
		r_eff.text = str(relic_dict.get("effect_text", ""))
		r_eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_eff.add_theme_font_size_override("font_size", 15)
		r_eff.add_theme_color_override("font_color", Color("#1e6e36"))
		r_col.add_child(r_eff)
		relic_row.add_child(r_col)

	card_vbox.add_child(loot_panel)

	# 3 選 1 卡牌獎勵
	var pick_title := Label.new()
	pick_title.text = "請選擇 1 張新卡牌收入茄芷袋（或略過）："
	pick_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick_title.add_theme_font_override("font", ThemeFactory.get_font(true))
	pick_title.add_theme_font_size_override("font_size", 19)
	pick_title.add_theme_color_override("font_color", ThemeFactory.INK)
	card_vbox.add_child(pick_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_vbox.add_child(scroll)

	var choice_list := VBoxContainer.new()
	choice_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice_list.add_theme_constant_override("separation", 10)
	scroll.add_child(choice_list)

	for choice_card in card_choices:
		if not (choice_card is Dictionary):
			continue
		choice_list.add_child(_build_reward_card_button(choice_card))

	var skip_btn := ThemeFactory.make_button("略過選牌，回到地圖", Color("#5c4d49"), 20, 66)
	skip_btn.pressed.connect(func():
		_play_sfx("click")
		_emit_finish_once("map", {})
	)
	card_vbox.add_child(skip_btn)


func _build_reward_card_button(card_dict: Dictionary) -> PanelContainer:
	var category: String = str(card_dict.get("category", "food"))
	var cat_col: Color = ThemeFactory.get_category_color(category)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#fbf6ec"), cat_col, 14, 2))

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)

	var ico: Control = _create_icon_safe(str(card_dict.get("icon", "rice_bowl")), Vector2(54, 54))
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(ico)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	hbox.add_child(col)

	var top := Label.new()
	top.text = "[%d費・%s] %s" % [int(card_dict.get("cost", 1)), ThemeFactory.get_category_label(category), str(card_dict.get("name", "卡牌"))]
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_font_override("font", ThemeFactory.get_font(true))
	top.add_theme_font_size_override("font_size", 19)
	top.add_theme_color_override("font_color", ThemeFactory.INK)
	col.add_child(top)

	var desc := Label.new()
	desc.text = str(card_dict.get("description", ""))
	if bool(card_dict.get("exhaust", false)):
		desc.text += "（消耗）"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color("#4a3020"))
	col.add_child(desc)

	var flavor := Label.new()
	flavor.text = str(card_dict.get("flavor", ""))
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flavor.add_theme_font_size_override("font_size", 14)
	flavor.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	col.add_child(flavor)

	var cid: String = str(card_dict.get("id", ""))
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	var empty_sb := StyleBoxEmpty.new()
	tap.add_theme_stylebox_override("normal", empty_sb)
	tap.add_theme_stylebox_override("hover", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.09), Color(0, 0, 0, 0), 14, 0))
	tap.add_theme_stylebox_override("pressed", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.18), Color(0, 0, 0, 0), 14, 0))
	tap.pressed.connect(func():
		_play_sfx("upgrade")
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("add_card") and not cid.is_empty():
			gs.call("add_card", cid, false)
		_emit_finish_once("map", {})
	)
	panel.add_child(tap)
	return panel


func _on_battle_lost() -> void:
	_selected_hand_index = -1
	_preview_panel.visible = false
	_enemy_turn_busy = false
	_refresh_all_ui()
	_play_sfx("bag_swallow")
	_vibrate_haptic(75)

	var card_vbox: VBoxContainer = _create_modal_shell("噗通！被茄芷袋吐出來了！", Color("#b82d2a"))

	var msg := Label.new()
	msg.text = "一陣天旋地轉，你從紅綠藍交織的夢境跌回現實的床單上。\n\n阿嬤的茄芷袋安靜地靠在床邊，而你掌心還緊緊握著發光的記憶碎片……明天晚上，再重新爬進去一次吧。"
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.add_theme_font_size_override("font_size", 20)
	msg.add_theme_color_override("font_color", ThemeFactory.INK)
	card_vbox.add_child(msg)

	var wake_btn := ThemeFactory.make_button("醒來整理記憶碎片", Color("#c83e3b"), 22, 66)
	wake_btn.pressed.connect(func():
		_play_sfx("click")
		_emit_finish_once("defeat", {})
	)
	card_vbox.add_child(wake_btn)

	# 短暫展示後亦自動進入戰敗結算（若玩家尚未點擊）
	if is_inside_tree():
		await get_tree().create_timer(2.4).timeout
		if is_inside_tree() and not _transition_emitted:
			_emit_finish_once("defeat", {})


func _create_modal_shell(title_text: String, title_col: Color) -> VBoxContainer:
	for c in _modal_layer.get_children():
		c.queue_free()

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.18, 0.12, 0.08, 0.74)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(scrim)

	var center := MarginContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_theme_constant_override("margin_left", 24)
	center.add_theme_constant_override("margin_right", 24)
	center.add_theme_constant_override("margin_top", 80)
	center.add_theme_constant_override("margin_bottom", 80)
	_modal_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p_style := ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG_SOFT, title_col, 20, 3)
	p_style.content_margin_left = 18
	p_style.content_margin_right = 18
	p_style.content_margin_top = 18
	p_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", p_style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_override("font", ThemeFactory.get_font(true))
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", title_col)
	vbox.add_child(title_lbl)

	return vbox


func _emit_finish_once(next_action: String, payload: Dictionary) -> void:
	if _transition_emitted:
		return
	_transition_emitted = true
	screen_finished.emit(next_action, payload)


func _create_icon_safe(icon_name: String, icon_size: Vector2) -> Control:
	if ResourceLoader.exists(ICON_RENDERER_PATH):
		var renderer: GDScript = load(ICON_RENDERER_PATH)
		if renderer != null and renderer.has_method("create_icon"):
			var ctrl: Variant = renderer.call("create_icon", icon_name, icon_size, Color.WHITE)
			if ctrl is Control:
				return ctrl
	var fallback := ColorRect.new()
	fallback.custom_minimum_size = icon_size
	fallback.color = Color("#8a5a34")
	return fallback


func _create_ui_icon_safe(ui_key: String, icon_size: Vector2) -> Control:
	if ResourceLoader.exists(ICON_RENDERER_PATH):
		var renderer: GDScript = load(ICON_RENDERER_PATH)
		if renderer != null and renderer.has_method("get_ui_icon"):
			var ctrl: Variant = renderer.call("get_ui_icon", ui_key, icon_size, Color.WHITE)
			if ctrl is Control:
				return ctrl
	return _create_icon_safe(ui_key, icon_size)
