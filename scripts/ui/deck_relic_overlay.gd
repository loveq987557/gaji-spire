extends Control
## 可重複使用的全螢幕牌組／阿嬤舊物彈出式檢視面板
## 提供靜態方法 show_deck(parent, title, cards) 與 show_relics(parent)。

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")

const RARITY_LABELS := {
	"starter": "基礎",
	"common": "普通",
	"uncommon": "罕見",
	"rare": "稀有"
}

const RARITY_COLORS := {
	"starter": Color("#6b4c38"),
	"common": Color("#543d2c"),
	"uncommon": Color("#1f5c99"),
	"rare": Color("#a86910")
}


## 靜態開啟牌組檢視視窗
static func show_deck(parent: Node, title: String, cards: Array) -> Control:
	var script: GDScript = load("res://scripts/ui/deck_relic_overlay.gd")
	var overlay: Control = script.new()
	parent.add_child(overlay)
	overlay.open_deck(title, cards)
	return overlay


## 靜態開啟目前持有之阿嬤舊物（遺物）檢視視窗
static func show_relics(parent: Node) -> Control:
	var script: GDScript = load("res://scripts/ui/deck_relic_overlay.gd")
	var overlay: Control = script.new()
	parent.add_child(overlay)
	overlay.open_relics()
	return overlay


## 靜態開啟全部阿嬤舊物故事館（包含未解鎖提示）
static func show_relic_museum(parent: Node) -> Control:
	var script: GDScript = load("res://scripts/ui/deck_relic_overlay.gd")
	var overlay: Control = script.new()
	parent.add_child(overlay)
	overlay.open_relic_museum()
	return overlay


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	add_to_group("gaji_modal_overlay")
	ThemeFactory.apply_app_theme(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_overlay()
		get_viewport().set_input_as_handled()


## 安全封裝的手機點擊觸覺震動（僅在行動端／觸控裝置啟用，桌面與 headless 不報錯）
static func haptic_tap(duration_ms: int = 18) -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("headless"):
		return
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(clampi(duration_ms, 8, 60))


## 設定 ScrollContainer 的手機手指拖曳捲動體驗（避免微抖誤觸並允許從按鈕起滑）
static func configure_mobile_scroll(scroll: ScrollContainer) -> void:
	if scroll == null:
		return
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.scroll_deadzone = 12
	scroll.follow_focus = false


## 遞迴將 ScrollContainer 內容中的 STOP 轉為 PASS，讓手指拖曳清單時不被卡片或按鈕吃掉捲動事件
static func enable_touch_pass_recursive(node: Node) -> void:
	if node == null:
		return
	if node is Control:
		var ctrl := node as Control
		if ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		enable_touch_pass_recursive(child)


func open_deck(title: String, cards: Array) -> void:
	var body := _build_shell(title, "共 %d 張卡牌" % cards.size())

	# 分類統計列
	var counts := {"food": 0, "animal": 0, "plant": 0, "item": 0}
	var resolved_cards: Array = []
	for entry in cards:
		var card_info: Dictionary = resolve_card_entry(entry)
		if card_info.is_empty():
			continue
		resolved_cards.append(card_info)
		var cat: String = str(card_info.get("category", "item"))
		if counts.has(cat):
			counts[cat] += 1

	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 10)
	for cat_key in ["food", "animal", "plant", "item"]:
		var pill := PanelContainer.new()
		var cat_col: Color = ThemeFactory.get_category_color(cat_key)
		pill.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(cat_col.lightened(0.84), cat_col, 10, 2))
		var lbl := Label.new()
		lbl.text = " %s %d " % [ThemeFactory.get_category_label(cat_key), counts[cat_key]]
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", cat_col.darkened(0.28))
		pill.add_child(lbl)
		stats_row.add_child(pill)
	body.add_child(stats_row)

	var scroll := _make_scroll_list()
	body.add_child(scroll)
	var list_box: VBoxContainer = scroll.get_child(0)

	if resolved_cards.is_empty():
		list_box.add_child(_make_empty_label("袋子裡目前空空如也，還沒有任何卡牌。"))
		return

	for card_info in resolved_cards:
		list_box.add_child(build_card_row(card_info))
	enable_touch_pass_recursive(list_box)


func open_relics() -> void:
	var owned_ids: Array = GameState.relics
	var body := _build_shell("阿嬤的舊物袋", "本輪已拾獲 %d 件舊物" % owned_ids.size())
	var scroll := _make_scroll_list()
	body.add_child(scroll)
	var list_box: VBoxContainer = scroll.get_child(0)

	if owned_ids.is_empty():
		list_box.add_child(_make_empty_label("目前還沒有拾獲任何阿嬤的舊物。"))
		return

	for relic_id in owned_ids:
		var relic: Dictionary = DataRegistry.get_relic(str(relic_id))
		if relic.is_empty():
			continue
		list_box.add_child(build_relic_row(relic, true))
	enable_touch_pass_recursive(list_box)


func open_relic_museum() -> void:
	var all_relics: Array = DataRegistry.get_all_relics()
	var unlocked_count: int = 0
	for relic in all_relics:
		var rid: String = str(relic.get("id", ""))
		if rid == "gaji_bag" or (rid in GameState.unlocked_relic_stories):
			unlocked_count += 1

	var body := _build_shell("阿嬤舊物故事館", "已喚醒記憶：%d / %d 件" % [unlocked_count, all_relics.size()])
	var scroll := _make_scroll_list()
	body.add_child(scroll)
	var list_box: VBoxContainer = scroll.get_child(0)

	if all_relics.is_empty():
		list_box.add_child(_make_empty_label("暫無舊物資料。"))
		return

	for relic in all_relics:
		var rid: String = str(relic.get("id", ""))
		var is_unlocked: bool = (rid == "gaji_bag") or (rid in GameState.unlocked_relic_stories)
		list_box.add_child(build_relic_row(relic, is_unlocked))
	enable_touch_pass_recursive(list_box)


func _build_shell(title_text: String, subtitle_text: String) -> VBoxContainer:
	# 半透明深棕遮罩（點擊外部區域也可關閉）
	var scrim := Button.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.flat = true
	var scrim_style := StyleBoxFlat.new()
	scrim_style.bg_color = Color(0.18, 0.11, 0.07, 0.72)
	scrim.add_theme_stylebox_override("normal", scrim_style)
	scrim.add_theme_stylebox_override("hover", scrim_style)
	scrim.add_theme_stylebox_override("pressed", scrim_style)
	scrim.pressed.connect(close_overlay)
	add_child(scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 34)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PAPER_BG, ThemeFactory.PANEL_BORDER, 18, 3))
	margin.add_child(panel)

	var inner_margin := MarginContainer.new()
	inner_margin.add_theme_constant_override("margin_left", 18)
	inner_margin.add_theme_constant_override("margin_right", 18)
	inner_margin.add_theme_constant_override("margin_top", 18)
	inner_margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(inner_margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	inner_margin.add_child(vbox)

	# 標題列
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", ThemeFactory.INK)
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle_text
	sub_lbl.add_theme_font_size_override("font_size", 18)
	sub_lbl.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	title_box.add_child(sub_lbl)
	header.add_child(title_box)

	var close_btn := ThemeFactory.make_button("關閉", ThemeFactory.GAJI_RED, 22, 64)
	close_btn.custom_minimum_size = Vector2(116, 64)
	close_btn.pressed.connect(close_overlay)
	header.add_child(close_btn)

	return vbox


func _make_scroll_list() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	configure_mobile_scroll(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.mouse_filter = Control.MOUSE_FILTER_PASS
	list_box.add_theme_constant_override("separation", 12)
	scroll.add_child(list_box)
	return scroll


static func build_card_row(card_info: Dictionary) -> Control:
	var category: String = str(card_info.get("category", "item"))
	var cat_color: Color = ThemeFactory.get_category_color(category)
	var upgraded: bool = bool(card_info.get("is_upgraded", false))
	var rarity: String = str(card_info.get("rarity", "common"))

	var card_panel := PanelContainer.new()
	card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border_col: Color = ThemeFactory.GAJI_GREEN if upgraded else cat_color
	card_panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PANEL_BG_SOFT, border_col, 14, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	card_panel.add_child(pad)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	pad.add_child(hbox)

	# 左側：費用與圖示
	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 6)
	hbox.add_child(left_col)

	var cost_badge := PanelContainer.new()
	cost_badge.custom_minimum_size = Vector2(46, 46)
	cost_badge.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(cat_color, Color("#fff3d6"), 23, 2))
	var cost_lbl := Label.new()
	cost_lbl.text = str(card_info.get("cost", 1))
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 22)
	cost_lbl.add_theme_color_override("font_color", Color("#ffffff"))
	cost_badge.add_child(cost_lbl)
	left_col.add_child(cost_badge)

	var icon_ctrl: Control = IconRenderer.create_icon(str(card_info.get("icon", "card")), Vector2(52, 52))
	left_col.add_child(icon_ctrl)

	# 右側：名稱、屬性、效果與台語諧音風味字
	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 4)
	hbox.add_child(info_col)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 8)
	info_col.add_child(top_line)

	var name_lbl := Label.new()
	name_lbl.text = str(card_info.get("name", "未命名卡牌"))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color("#1e6b38") if upgraded else ThemeFactory.INK)
	top_line.add_child(name_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = "%s・%s" % [ThemeFactory.get_category_label(category), RARITY_LABELS.get(rarity, "普通")]
	tag_lbl.add_theme_font_size_override("font_size", 16)
	tag_lbl.add_theme_color_override("font_color", RARITY_COLORS.get(rarity, ThemeFactory.INK_MUTED))
	top_line.add_child(tag_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(card_info.get("description", ""))
	if bool(card_info.get("exhaust", false)):
		desc_lbl.text += "（消耗）"
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 19)
	desc_lbl.add_theme_color_override("font_color", ThemeFactory.INK)
	info_col.add_child(desc_lbl)

	var flavor_text: String = str(card_info.get("flavor", ""))
	if not flavor_text.is_empty():
		var flavor_lbl := Label.new()
		flavor_lbl.text = flavor_text
		flavor_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		flavor_lbl.add_theme_font_size_override("font_size", 16)
		flavor_lbl.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
		info_col.add_child(flavor_lbl)

	var preview_text: String = str(card_info.get("preview_text", ""))
	if not preview_text.is_empty():
		var preview_lbl := Label.new()
		preview_lbl.text = preview_text
		preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		preview_lbl.add_theme_font_size_override("font_size", 18)
		preview_lbl.add_theme_color_override("font_color", Color("#1e6b38"))
		info_col.add_child(preview_lbl)

	return card_panel


static func build_relic_row(relic: Dictionary, unlocked: bool) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := ThemeFactory.PANEL_BG_SOFT if unlocked else Color("#e4d8c3")
	var border := ThemeFactory.GOLD if unlocked else Color("#9e8b74")
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(bg, border, 14, 2))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(pad)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	pad.add_child(hbox)

	var icon_tint: Color = Color.WHITE if unlocked else Color(0.42, 0.35, 0.28, 0.55)
	var icon_ctrl: Control = IconRenderer.create_icon(str(relic.get("icon", "gaji_bag")), Vector2(64, 64), icon_tint)
	hbox.add_child(icon_ctrl)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	hbox.add_child(col)

	var title_lbl := Label.new()
	var relic_name: String = str(relic.get("name", "阿嬤的舊物"))
	title_lbl.text = relic_name if unlocked else "【未拾獲】%s" % relic_name
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", ThemeFactory.INK if unlocked else ThemeFactory.INK_MUTED)
	col.add_child(title_lbl)

	var eff_lbl := Label.new()
	eff_lbl.text = "效果：" + str(relic.get("effect_text", ""))
	eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff_lbl.add_theme_font_size_override("font_size", 18)
	eff_lbl.add_theme_color_override("font_color", Color("#1e6b38") if unlocked else ThemeFactory.INK_MUTED)
	col.add_child(eff_lbl)

	var story_box := PanelContainer.new()
	story_box.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(ThemeFactory.PAPER_BG, Color("#bca484"), 10, 1))
	var story_pad := MarginContainer.new()
	story_pad.add_theme_constant_override("margin_left", 10)
	story_pad.add_theme_constant_override("margin_right", 10)
	story_pad.add_theme_constant_override("margin_top", 8)
	story_pad.add_theme_constant_override("margin_bottom", 8)
	story_box.add_child(story_pad)

	var story_lbl := Label.new()
	if unlocked:
		story_lbl.text = "「%s」" % str(relic.get("story", ""))
		story_lbl.add_theme_color_override("font_color", ThemeFactory.INK)
	else:
		story_lbl.text = "在茄芷袋的某個年代裡，仍留著這件阿嬤的舊物……於冒險中拾獲即可喚醒完整故事。"
		story_lbl.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_lbl.add_theme_font_size_override("font_size", 18)
	story_pad.add_child(story_lbl)
	col.add_child(story_box)

	return panel


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var root := (loop as SceneTree).root
		if root and root.has_node("DataRegistry"):
			return root.get_node("DataRegistry")
	return null


static func resolve_card_entry(entry) -> Dictionary:
	if not (entry is Dictionary):
		return {}
	var result: Dictionary = entry.duplicate(true)
	var is_upgraded: bool = bool(result.get("upgraded", result.get("is_upgraded", false)))
	# 若傳入的資料不完整（例如只有 id），則從 DataRegistry 補齊
	if not result.has("name") or not result.has("description"):
		var card_id: String = str(result.get("card_id", result.get("id", "")))
		var reg := _get_data_registry()
		if not card_id.is_empty() and reg != null and reg.has_method("get_card"):
			var data: Dictionary = reg.get_card(card_id, is_upgraded)
			for k in data.keys():
				if not result.has(k):
					result[k] = data[k]
			if is_upgraded and data.has("name"):
				result["name"] = data["name"]
	result["is_upgraded"] = is_upgraded
	return result


func _make_empty_label(text_str: String) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", ThemeFactory.INK_MUTED)
	return lbl


## 靜態開啟「選牌」視窗：點選任一張卡牌後呼叫 callback(uid: String) 並自動關閉。
static func show_card_picker(parent: Node, title: String, subtitle: String, cards: Array, callback: Callable) -> Control:
	var script: GDScript = load("res://scripts/ui/deck_relic_overlay.gd")
	var overlay: Control = script.new()
	parent.add_child(overlay)
	overlay.open_picker(title, subtitle, cards, callback)
	return overlay


## 製作整張可點擊的選項卡片（標題＋說明文字，不會溢出且支援自動換行）。
## 回傳 PanelContainer，可用 get_meta("button") 取得內部 Button 以連接 pressed 訊號。
static func make_choice_card(title: String, desc: String, bg: Color, border: Color, enabled: bool = true, title_size: int = 24, desc_size: int = 19) -> PanelContainer:
	var is_light_bg: bool = bg.get_luminance() > 0.50
	var actual_bg: Color = bg if enabled else (Color("#dfd3bf") if is_light_bg else bg.darkened(0.45))
	var actual_border: Color = border if enabled else Color("#a6957e")

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(actual_bg, actual_border, 16, 3))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)

	var title_col: Color = (ThemeFactory.INK if enabled else Color("#8a7866")) if is_light_bg else (Color("#fff4dc") if enabled else Color("#8d8696"))
	var desc_col: Color = (ThemeFactory.INK_MUTED if enabled else Color("#968574")) if is_light_bg else (Color("#e4dccf") if enabled else Color("#7a7483"))

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", title_size)
	title_lbl.add_theme_color_override("font_color", title_col)
	col.add_child(title_lbl)

	if not desc.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_lbl.add_theme_font_size_override("font_size", desc_size)
		desc_lbl.add_theme_color_override("font_color", desc_col)
		col.add_child(desc_lbl)
		panel.set_meta("desc_label", desc_lbl)
	panel.set_meta("title_label", title_lbl)

	var btn := Button.new()
	btn.flat = true
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.disabled = not enabled
	btn.custom_minimum_size = Vector2(0, 68)
	var empty_style := StyleBoxEmpty.new()
	var hover_style := ThemeFactory.make_panel_style(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 16, 0)
	var press_style := ThemeFactory.make_panel_style(Color(1, 1, 1, 0.18), Color(0, 0, 0, 0), 16, 0)
	btn.add_theme_stylebox_override("normal", empty_style)
	btn.add_theme_stylebox_override("disabled", empty_style)
	btn.add_theme_stylebox_override("focus", empty_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", press_style)
	panel.add_child(btn)
	panel.set_meta("button", btn)
	return panel


func open_picker(title: String, subtitle: String, cards: Array, callback: Callable) -> void:
	var body := _build_shell(title, subtitle)
	var scroll := _make_scroll_list()
	body.add_child(scroll)
	var list_box: VBoxContainer = scroll.get_child(0)

	var added: int = 0
	for entry in cards:
		var card_info: Dictionary = resolve_card_entry(entry)
		if card_info.is_empty():
			continue
		var uid: String = str(card_info.get("uid", ""))
		var row: Control = build_card_row(card_info)
		var tap_btn := Button.new()
		tap_btn.flat = true
		tap_btn.focus_mode = Control.FOCUS_NONE
		var empty_style := StyleBoxEmpty.new()
		tap_btn.add_theme_stylebox_override("normal", empty_style)
		tap_btn.add_theme_stylebox_override("focus", empty_style)
		tap_btn.add_theme_stylebox_override("hover", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 14, 0))
		tap_btn.add_theme_stylebox_override("pressed", ThemeFactory.make_panel_style(Color(1, 1, 1, 0.2), Color(0, 0, 0, 0), 14, 0))
		tap_btn.pressed.connect(func():
			haptic_tap(18)
			SfxManager.play("click")
			queue_free()
			if callback.is_valid():
				callback.call(uid)
		)
		row.add_child(tap_btn)
		list_box.add_child(row)
		added += 1

	if added == 0:
		list_box.add_child(_make_empty_label("沒有可以選擇的卡牌。"))
	enable_touch_pass_recursive(list_box)


## 供 main.gd（Android 返回鍵）與遮罩點擊呼叫的公開關閉介面
func close_overlay() -> void:
	if is_queued_for_deletion():
		return
	haptic_tap(14)
	SfxManager.play("click")
	queue_free()


func _close_overlay() -> void:
	close_overlay()
