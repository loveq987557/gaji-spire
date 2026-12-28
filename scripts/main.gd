extends Control
## Main — 《茄芷袋尖塔》根場景與畫面路由器
## 動態實例化各遊戲畫面、連接 screen_finished(next_action, payload)、播放紅綠藍茄芷袋編織轉場，
## 並處理行動端 Safe Area（瀏海／動態島／底部手勢條）自適應與 Android 返回鍵保護。

const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")

const SCREEN_PATHS := {
	"title": "res://scripts/ui/title_screen.gd",
	"meta_hub": "res://scripts/ui/meta_hub_screen.gd",
	"map": "res://scripts/ui/map_screen.gd",
	"battle": "res://scripts/ui/battle_screen.gd",
	"event": "res://scripts/ui/event_screen.gd",
	"rest": "res://scripts/ui/rest_screen.gd",
	"shop": "res://scripts/ui/shop_screen.gd",
	"ending": "res://scripts/ui/ending_screen.gd",
}
const MODAL_OVERLAY_GROUP := "gaji_modal_overlay"
const BACK_EXIT_WINDOW_MS := 2000

var _screen_container: Control = null
var _current_screen: Control = null
var _current_key: String = ""
var _wipe_overlay: GajiWipeOverlay = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _is_transitioning: bool = false
var _is_headless: bool = false
var _safe_insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
var _last_title_back_ms: int = -99999


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless") or OS.has_feature("headless")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeFactory.apply_app_theme(self)

	# 關閉 Android 返回鍵預設直接退出程式，改由 _notification(NOTIFICATION_WM_GO_BACK_REQUEST) 統一保護處理
	if get_tree() != null:
		get_tree().quit_on_go_back = false

	# 1. 常駐暖米色水彩紙張與茄芷袋邊條底圖（滿版延伸至瀏海與手勢條下方，避免黑邊與閃黑）
	var bg: Control = ThemeFactory.create_gaji_background()
	add_child(bg)

	# 2. 主畫面容器（自動套用行動端 Safe Area 邊距）
	_screen_container = Control.new()
	_screen_container.name = "ScreenContainer"
	_screen_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen_container)

	# 3. 茄芷袋編織轉場布幕
	_wipe_overlay = GajiWipeOverlay.new()
	_wipe_overlay.name = "GajiWipeOverlay"
	_wipe_overlay.strip_texture = preload("res://scripts/ui/icon_renderer.gd").get_texture("border_gaji_strip.png")
	_wipe_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe_overlay.visible = false
	add_child(_wipe_overlay)

	# 4. 行動端輕量提示條（返回鍵防誤觸提示等）
	_build_toast_overlay()

	# 監聽視窗尺寸變更（手機螢幕旋轉、虛擬鍵盤或瀏覽器網址列收合時即時重算 Safe Area）
	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	apply_safe_area()

	# 啟動後直接進入標題畫面（無需轉場動畫）
	switch_to_screen("title", {}, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back_request()


func _on_viewport_size_changed() -> void:
	apply_safe_area()


## 依 DisplayServer.get_display_safe_area() 動態計算並套用手機瀏海／手勢條內距
## 在桌面視窗與 Headless 模式下安全維持 0，不擠壓版面
func apply_safe_area() -> void:
	if _screen_container == null:
		return
	if _is_headless:
		_set_safe_insets(0.0, 0.0, 0.0, 0.0)
		return

	var is_mobile: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if not is_mobile:
		_set_safe_insets(0.0, 0.0, 0.0, 0.0)
		return

	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp_rect: Rect2 = get_viewport_rect()
	if safe.size.x <= 0 or safe.size.y <= 0 or win_size.x <= 0 or win_size.y <= 0:
		_set_safe_insets(0.0, 0.0, 0.0, 0.0)
		return

	var scale_x: float = vp_rect.size.x / float(win_size.x)
	var scale_y: float = vp_rect.size.y / float(win_size.y)
	var left_px: float = clampf(float(safe.position.x) * scale_x, 0.0, 80.0)
	var top_px: float = clampf(float(safe.position.y) * scale_y, 0.0, 120.0)
	var right_px: float = clampf(float(win_size.x - safe.end.x) * scale_x, 0.0, 80.0)
	var bottom_px: float = clampf(float(win_size.y - safe.end.y) * scale_y, 0.0, 100.0)
	_set_safe_insets(left_px, top_px, right_px, bottom_px)


func _set_safe_insets(left_px: float, top_px: float, right_px: float, bottom_px: float) -> void:
	_safe_insets = {
		"left": left_px,
		"top": top_px,
		"right": right_px,
		"bottom": bottom_px,
	}
	if _screen_container == null:
		return
	_screen_container.anchor_left = 0.0
	_screen_container.anchor_top = 0.0
	_screen_container.anchor_right = 1.0
	_screen_container.anchor_bottom = 1.0
	_screen_container.offset_left = left_px
	_screen_container.offset_top = top_px
	_screen_container.offset_right = -right_px
	_screen_container.offset_bottom = -bottom_px


## 取得目前套用的 Safe Area 內距（供測試與子元件查詢）
func get_safe_insets() -> Dictionary:
	return _safe_insets.duplicate()


## 統一處理 Android 實體／手勢返回鍵，避免誤按直接退出遊戲
## 回傳 true 表示已攔截並處理完畢
func handle_back_request() -> bool:
	# 1. 優先關閉最上層彈窗（如 DeckRelicOverlay 等掛載 gaji_modal_overlay 群組的遮罩）
	if get_tree() != null:
		var modals: Array = get_tree().get_nodes_in_group(MODAL_OVERLAY_GROUP)
		for i in range(modals.size() - 1, -1, -1):
			var modal: Node = modals[i]
			if is_instance_valid(modal) and not modal.is_queued_for_deletion():
				if modal.has_method("close_overlay"):
					modal.call("close_overlay")
				else:
					modal.queue_free()
				if has_node("/root/SfxManager"):
					SfxManager.play("click")
				return true

	# 2. 交給當前畫面優先處理（例如戰鬥中取消已選取卡牌或關閉預覽）
	if _current_screen != null and is_instance_valid(_current_screen):
		if _current_screen.has_method("handle_back_request"):
			if bool(_current_screen.call("handle_back_request")):
				return true
		elif _current_screen.has_method("handle_back_action"):
			if bool(_current_screen.call("handle_back_action")):
				return true

	# 3. 依目前頁面執行安全的返回行為
	match _current_key:
		"meta_hub", "ending", "map":
			if has_node("/root/SfxManager"):
				SfxManager.play("click")
			switch_to_screen("title", {}, not _is_headless)
			return true
		"battle", "event", "rest", "shop":
			show_toast("請先完成目前節點，以免遺失本局進度")
			return true
		"title":
			var now_ms: int = Time.get_ticks_msec()
			if now_ms - _last_title_back_ms <= BACK_EXIT_WINDOW_MS and not _is_headless:
				if get_tree() != null:
					get_tree().quit()
				return true
			_last_title_back_ms = now_ms
			show_toast("再按一次返回鍵離開《茄芷袋尖塔》")
			return true
		_:
			switch_to_screen("title", {}, not _is_headless)
			return true


func _build_toast_overlay() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "MobileToast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override(
		"panel",
		ThemeFactory.make_panel_style(Color(0.08, 0.05, 0.05, 0.94), ThemeFactory.GOLD, 18, 2)
	)
	_toast_panel.anchor_left = 0.08
	_toast_panel.anchor_right = 0.92
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_top = -148.0
	_toast_panel.offset_bottom = -86.0

	_toast_label = ThemeFactory.make_label("", 20, ThemeFactory.CREAM, true)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)
	add_child(_toast_panel)


## 顯示短暫浮動提示（自動淡出，Headless 安全）
func show_toast(msg: String, duration: float = 1.8) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate = Color.WHITE
	if _is_headless:
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(maxf(0.4, duration))
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void:
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


## 切換到指定畫面（screen_key 對應 SCREEN_PATHS）
func switch_to_screen(screen_key: String, payload: Dictionary = {}, animated: bool = true) -> void:
	if _is_transitioning:
		return
	if not animated or _is_headless or _wipe_overlay == null:
		_mount_screen(screen_key, payload)
		return

	_is_transitioning = true
	_wipe_overlay.visible = true
	_wipe_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_wipe_overlay.progress = 0.0
	_wipe_overlay.closing = true
	_wipe_overlay.queue_redraw()

	var tween_in := create_tween()
	tween_in.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween_in.tween_method(_set_wipe_progress, 0.0, 1.0, 0.20)
	await tween_in.finished

	_mount_screen(screen_key, payload)

	_wipe_overlay.closing = false
	var tween_out := create_tween()
	tween_out.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween_out.tween_method(_set_wipe_progress, 1.0, 0.0, 0.20)
	await tween_out.finished

	_wipe_overlay.visible = false
	_wipe_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false


func _set_wipe_progress(val: float) -> void:
	if _wipe_overlay != null:
		_wipe_overlay.progress = val
		_wipe_overlay.queue_redraw()


func _mount_screen(screen_key: String, payload: Dictionary) -> void:
	if _current_screen != null and is_instance_valid(_current_screen):
		_current_screen.queue_free()
		_current_screen = null

	_current_key = screen_key
	var path: String = str(SCREEN_PATHS.get(screen_key, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("[Main] 找不到畫面腳本：%s (%s)" % [screen_key, path])
		_current_screen = _create_fallback_screen(screen_key)
		_screen_container.add_child(_current_screen)
		return

	var script_res: Resource = load(path)
	if script_res == null or not (script_res is GDScript):
		push_warning("[Main] 無法載入畫面腳本：%s" % path)
		_current_screen = _create_fallback_screen(screen_key)
		_screen_container.add_child(_current_screen)
		return

	var instance: Variant = (script_res as GDScript).new()
	if not (instance is Control):
		push_warning("[Main] 畫面腳本未繼承 Control：%s" % path)
		_current_screen = _create_fallback_screen(screen_key)
		_screen_container.add_child(_current_screen)
		return

	var screen_ctrl: Control = instance as Control
	screen_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_current_screen = screen_ctrl
	_screen_container.add_child(screen_ctrl)

	if screen_ctrl.has_signal("screen_finished"):
		screen_ctrl.connect("screen_finished", _on_screen_finished)
	if screen_ctrl.has_method("setup"):
		screen_ctrl.call("setup", payload)


## 統一處理所有畫面的轉跳訊號
func _on_screen_finished(next_action: String, payload: Dictionary = {}) -> void:
	var action := next_action.strip_edges().to_lower()
	match action:
		"title":
			switch_to_screen("title", payload, true)
		"meta_hub":
			switch_to_screen("meta_hub", payload, true)
		"start_run":
			if has_node("/root/SfxManager"):
				SfxManager.play("bag_swallow")
			if has_node("/root/GameState"):
				GameState.start_new_run()
			switch_to_screen("map", payload, true)
		"continue_run":
			if has_node("/root/GameState") and not GameState.in_run:
				GameState.start_new_run()
			switch_to_screen("map", payload, true)
		"map":
			switch_to_screen("map", payload, true)
		"battle":
			switch_to_screen("battle", payload, true)
		"event":
			switch_to_screen("event", payload, true)
		"rest":
			switch_to_screen("rest", payload, true)
		"shop":
			switch_to_screen("shop", payload, true)
		"victory":
			if has_node("/root/SfxManager"):
				SfxManager.play("victory")
			var p := payload.duplicate(true)
			p["victory"] = true
			switch_to_screen("ending", p, true)
		"defeat":
			if has_node("/root/SfxManager"):
				SfxManager.play("defeat")
			var p := payload.duplicate(true)
			p["victory"] = false
			switch_to_screen("ending", p, true)
		"ending":
			switch_to_screen("ending", payload, true)
		_:
			push_warning("[Main] 未知的轉跳動作：%s，返回標題畫面。" % next_action)
			switch_to_screen("title", {}, true)


## 取得目前顯示中的畫面實例
func get_current_screen() -> Control:
	return _current_screen


## 取得目前畫面鍵名
func get_current_screen_key() -> String:
	return _current_key


## 若某畫面缺漏時的友善備援介面
func _create_fallback_screen(screen_key: String) -> Control:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_panel_style(Color(0.12, 0.08, 0.07, 0.92), ThemeFactory.GOLD, 16, 3))

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)

	var title := ThemeFactory.make_label("畫面載入中（%s）" % screen_key, 28, ThemeFactory.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var btn := ThemeFactory.make_button("返回標題畫面", ThemeFactory.GAJI_RED, 24, 64)
	btn.pressed.connect(func() -> void: switch_to_screen("title", {}, false))
	box.add_child(btn)
	return panel


## 茄芷袋紅綠藍編織滑動轉場布幕（結合手繪 border_gaji_strip.png 織紋）
class GajiWipeOverlay extends Control:
	const WIPE_PAPER := Color("#f4ebdc")
	const WIPE_RED := Color("#c83e3b")
	const WIPE_GREEN := Color("#2d7d46")
	const WIPE_BLUE := Color("#1f5c99")

	var progress: float = 0.0
	var closing: bool = true
	var strip_texture: Texture2D = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		if progress <= 0.001:
			return
		var cols := [WIPE_RED, WIPE_GREEN, WIPE_BLUE]
		var stripes := 9
		var sw: float = size.x / float(stripes)
		for i in range(stripes):
			var stagger: float = float(i) * 0.045
			var local_p: float = clampf((progress * 1.36) - stagger, 0.0, 1.0)
			var h: float = size.y * local_p
			var y: float = 0.0 if closing else (size.y - h)
			var rect := Rect2(float(i) * sw, y, sw + 1.0, h)
			var col: Color = cols[i % cols.size()]
			draw_rect(rect, col)
			if strip_texture != null and h > 16.0:
				var edge_y: float = (y + h - 22.0) if closing else y
				draw_texture_rect(strip_texture, Rect2(rect.position.x, edge_y, sw + 1.0, 22.0), true)
		# 中央暖米縫線
		if progress > 0.65:
			var a := clampf((progress - 0.65) / 0.35, 0.0, 1.0)
			draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(WIPE_PAPER, a * 0.75), 4.0)
