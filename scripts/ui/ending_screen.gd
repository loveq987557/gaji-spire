extends Control
## 結局與結算畫面（通關重逢阿嬤／敗北被茄芷袋吐回床邊）
## 呼叫 GameState.end_run(victory) 永久保存記憶碎片與通關紀錄，呈現溫馨台灣味結局。

signal screen_finished(next_action: String, payload: Dictionary)

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")
const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")
const DeckRelicOverlay = preload("res://scripts/ui/deck_relic_overlay.gd")

var _action_locked: bool = false


class _EndingGlowCanvas extends Control:
	var is_victory: bool = false
	var _t: float = 0.0

	func _init(p_victory: bool) -> void:
		is_victory = p_victory
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var cx: float = w * 0.5
		var cy: float = h * 0.25

		if is_victory:
			# 1955 紅磚灶腳午後暖陽金色光暈
			for i in range(4):
				var r: float = 80.0 + float(i) * 58.0 + sin(_t * 1.4 + float(i)) * 8.0
				draw_circle(Vector2(cx, cy), r, Color(1.0, 0.85, 0.48, 0.09 - float(i) * 0.018))
			for p in range(10):
				var px: float = fmod(float(p) * 97.0 + _t * 14.0, maxf(1.0, w))
				var py: float = fmod(float(p) * 131.0 - _t * 22.0 + h * 10.0, maxf(1.0, h))
				draw_circle(Vector2(px, py), 3.0 + sin(_t * 3.0 + float(p)) * 1.4, Color(1.0, 0.92, 0.65, 0.45))
		else:
			# 深夜房間床邊閃耀的記憶碎片微光
			for i in range(3):
				var r: float = 70.0 + float(i) * 54.0 + sin(_t * 1.8 + float(i)) * 6.0
				draw_circle(Vector2(cx, cy), r, Color(0.38, 0.68, 1.0, 0.08 - float(i) * 0.02))
			for p in range(8):
				var ang: float = _t * 0.5 + float(p) * (TAU / 8.0)
				var px: float = cx + cos(ang) * (120.0 + float(p % 3) * 35.0)
				var py: float = cy + sin(ang) * 75.0
				draw_circle(Vector2(px, py), 3.5, Color(0.65, 0.88, 1.0, 0.42))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)


func setup(payload: Dictionary = {}) -> void:
	_action_locked = false
	var victory: bool = bool(payload.get("victory", false))
	var summary: Dictionary = GameState.end_run(victory)

	SfxManager.play("victory" if victory else "defeat")
	DeckRelicOverlay.haptic_tap(36 if victory else 26)

	for child in get_children():
		child.queue_free()

	var bg: Control = ThemeFactory.create_gaji_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.14, 0.08, 0.05, 0.78) if victory else Color(0.05, 0.06, 0.11, 0.84)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

	var glow := _EndingGlowCanvas.new(victory)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(glow)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", 16)
	margin.add_child(root_col)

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

	if victory:
		_build_victory_body(content, summary)
	else:
		_build_defeat_body(content, summary)
	DeckRelicOverlay.enable_touch_pass_recursive(content)

	# 底部行動按鈕群
	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 12)
	root_col.add_child(btn_box)

	if victory:
		var hub_btn := ThemeFactory.make_button("回房間升級記憶", Color("#2d7d46"), 24, 70)
		hub_btn.pressed.connect(func():
			_emit_once("meta_hub", {}, "click")
		)
		btn_box.add_child(hub_btn)

		var title_btn := ThemeFactory.make_button("返回標題", Color("#1f5c99"), 22, 66)
		title_btn.pressed.connect(func():
			_emit_once("title", {}, "click")
		)
		btn_box.add_child(title_btn)
	else:
		var hub_btn := ThemeFactory.make_button("前往記憶碎片升級（現有 ✨ %d）" % int(summary.get("total_fragments", GameState.total_fragments)), Color("#1f5c99"), 22, 72)
		hub_btn.pressed.connect(func():
			_emit_once("meta_hub", {}, "click")
		)
		btn_box.add_child(hub_btn)

		var retry_btn := ThemeFactory.make_button("立刻再挑戰", Color("#c83e3b"), 24, 68)
		retry_btn.pressed.connect(func():
			_emit_once("start_run", {}, "bag_swallow")
		)
		btn_box.add_child(retry_btn)

		var title_btn := ThemeFactory.make_button("返回標題", Color("#4a434f"), 20, 64)
		title_btn.pressed.connect(func():
			_emit_once("title", {}, "click")
		)
		btn_box.add_child(title_btn)


func _build_victory_body(parent: VBoxContainer, summary: Dictionary) -> void:
	var icon_center := CenterContainer.new()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#3a2417"), Color("#ffd26f"), 32, 3))
	var ip := MarginContainer.new()
	ip.add_theme_constant_override("margin_left", 20)
	ip.add_theme_constant_override("margin_right", 20)
	ip.add_theme_constant_override("margin_top", 20)
	ip.add_theme_constant_override("margin_bottom", 20)
	frame.add_child(ip)
	ip.add_child(IconRenderer.create_icon("rice_bowl", Vector2(96, 96)))
	icon_center.add_child(frame)
	parent.add_child(icon_center)

	var tag_lbl := Label.new()
	tag_lbl.text = "第 15 層・1955 紅磚灶腳・袋底重逢"
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 19)
	tag_lbl.add_theme_color_override("font_color", Color("#ffd88a"))
	parent.add_child(tag_lbl)

	var title_lbl := Label.new()
	title_lbl.text = "終於見到阿嬤了"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 40)
	title_lbl.add_theme_color_override("font_color", Color("#fff3d4"))
	parent.add_child(title_lbl)

	var epilogue := PanelContainer.new()
	epilogue.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color(0.18, 0.12, 0.10, 0.90), Color("#e5b15c"), 18, 2))
	var ep := MarginContainer.new()
	ep.add_theme_constant_override("margin_left", 22)
	ep.add_theme_constant_override("margin_right", 22)
	ep.add_theme_constant_override("margin_top", 18)
	ep.add_theme_constant_override("margin_bottom", 18)
	epilogue.add_child(ep)

	var story_lbl := Label.new()
	story_lbl.text = "萬界魔王在最後一道溫熱的光裡散成滿天星塵。\n\n紅磚灶腳灑進 1955 年金黃色的午後陽光，阿嬤轉過身，臉上還是記憶裡最溫柔的笑容，手裡端著一碗冒著白煙的滷肉飯：\n\n「憨孫仔，爬這麼多層一定餓壞了吧？這碗先呷飽，以後別再半夜偷哭囉——阿嬤一直都在你心裡，好好的。」\n\n你笑著流下眼淚，把這份暖意連同紅綠藍茄芷袋的氣味，緊緊收進清晨醒來的掌心。"
	story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_lbl.add_theme_font_size_override("font_size", 20)
	story_lbl.add_theme_color_override("font_color", Color("#f7ebd8"))
	ep.add_child(story_lbl)
	parent.add_child(epilogue)

	parent.add_child(_build_stats_panel(summary, true))


func _build_defeat_body(parent: VBoxContainer, summary: Dictionary) -> void:
	var icon_center := CenterContainer.new()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1d2436"), Color("#72b7f2"), 32, 3))
	var ip := MarginContainer.new()
	ip.add_theme_constant_override("margin_left", 20)
	ip.add_theme_constant_override("margin_right", 20)
	ip.add_theme_constant_override("margin_top", 20)
	ip.add_theme_constant_override("margin_bottom", 20)
	frame.add_child(ip)
	ip.add_child(IconRenderer.create_icon("gaji_bag", Vector2(96, 96)))
	icon_center.add_child(frame)
	parent.add_child(icon_center)

	var title_lbl := Label.new()
	title_lbl.text = "被茄芷袋吐出來了！"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 36)
	title_lbl.add_theme_color_override("font_color", Color("#ffd599"))
	parent.add_child(title_lbl)

	var floor_reached: int = maxi(1, int(summary.get("floor_reached", GameState.current_floor)))
	var era: Dictionary = DataRegistry.get_era(floor_reached)

	var epilogue := PanelContainer.new()
	epilogue.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color(0.11, 0.13, 0.19, 0.90), Color("#5c98cf"), 18, 2))
	var ep := MarginContainer.new()
	ep.add_theme_constant_override("margin_left", 22)
	ep.add_theme_constant_override("margin_right", 22)
	ep.add_theme_constant_override("margin_top", 18)
	ep.add_theme_constant_override("margin_bottom", 18)
	epilogue.add_child(ep)

	var story_lbl := Label.new()
	story_lbl.text = "一陣天旋地轉後，你猛然在深夜的床上坐起身。\n\n床邊那只紅綠藍茄芷袋安靜地垂在椅背上，而你緊握的掌心裡，正散發著溫暖微光——這趟走到第 %d 層（%s・%s）所收集到的記憶碎片，全都完整留在現實世界裡！\n\n耳邊彷彿傳來阿嬤輕輕的笑聲：\n「別氣餒啦，先把記憶補好，明晚再進來找阿嬤喔！」" % [
		floor_reached,
		str(era.get("year", "")),
		str(era.get("title", "歲月夾層"))
	]
	story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_lbl.add_theme_font_size_override("font_size", 20)
	story_lbl.add_theme_color_override("font_color", Color("#e5eef8"))
	ep.add_child(story_lbl)
	parent.add_child(epilogue)

	parent.add_child(_build_stats_panel(summary, false))


func _build_stats_panel(summary: Dictionary, victory: bool) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color("#1e1a24"), Color("#d4a259") if victory else Color("#5e8ec2"), 16, 2))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pad.add_child(v)

	var header := Label.new()
	header.text = "📊 本輪探索結算"
	header.add_theme_font_size_override("font_size", 22)
	header.add_theme_color_override("font_color", Color("#ffe09e"))
	v.add_child(header)

	var floor_reached: int = int(summary.get("floor_reached", GameState.current_floor))
	var run_frags: int = int(summary.get("run_fragments", 0))
	var bonus_frags: int = int(summary.get("bonus_fragments", 0))
	var total_earned: int = int(summary.get("total_earned", run_frags + bonus_frags))
	var total_frags: int = int(summary.get("total_fragments", GameState.total_fragments))
	var stats: Dictionary = summary.get("stats", {})

	var lines: Array = [
		"• 抵達深度：第 %d / 15 層%s" % [floor_reached, "（成功抵達袋底！）" if victory else ""],
		"• 擊敗敵人：%d 名　｜　牌組張數：%d 張　｜　收集舊物：%d 件" % [
			int(stats.get("enemies_defeated", 0)),
			int(summary.get("deck_size", GameState.deck.size())),
			int(summary.get("relic_count", GameState.relics.size()))
		],
		"• 本次帶回記憶碎片：+%d（旅途 %d + 結算獎勵 %d）" % [total_earned, run_frags, bonus_frags],
		"• 現實房間累積記憶碎片：✨ %d" % total_frags
	]

	for line in lines:
		var lbl := Label.new()
		lbl.text = line
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color("#f2e8d8"))
		v.add_child(lbl)

	return panel


func _emit_once(action: String, payload: Dictionary, sfx_name: String) -> void:
	if _action_locked:
		return
	_action_locked = true
	DeckRelicOverlay.haptic_tap(20)
	SfxManager.play(sfx_name)
	screen_finished.emit(action, payload)
