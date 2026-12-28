extends SceneTree
## 啟動完整 GUI 渲染並擷取關鍵直式畫面截圖供視覺品質驗證
## 測試結束後自動還原／清理 user://gaji_spire_save.json，不殘留測試分數。

const OUT_DIR := "C:/Users/Tingyuan/.gemini/antigravity/brain/1b1f1d72-7db1-4eb7-b8c3-db3c828dce74"
const SAVE_PATH := "user://gaji_spire_save.json"

var _had_save: bool = false
var _save_backup: String = ""


func _initialize() -> void:
	await process_frame
	await process_frame
	_backup_save()
	await _capture_all()
	_restore_save()
	quit(0)


func _backup_save() -> void:
	_had_save = FileAccess.file_exists(SAVE_PATH)
	if _had_save:
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f != null:
			_save_backup = f.get_as_text()
			f.close()


func _restore_save() -> void:
	if _had_save:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(_save_backup)
			f.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _wait_transition_and_render(main_node: Node, extra_frames: int = 8) -> void:
	var guard := 0
	while bool(main_node.get("_is_transitioning")) and guard < 240:
		guard += 1
		await process_frame
	for _i in range(extra_frames):
		await process_frame
	await RenderingServer.frame_post_draw


func _save_shot(filename: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[ERR] 無法擷取畫面：", filename)
		return
	var full_path: String = OUT_DIR.path_join(filename)
	var err: int = img.save_png(full_path)
	print("[SHOT] ", full_path, " size=", img.get_size(), " err=", err)


func _capture_all() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	var dr: Node = root.get_node_or_null("DataRegistry")
	if gs == null or dr == null:
		print("[ERR] Autoload 遺失")
		return

	root.content_scale_size = Vector2i(720, 1280)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	var packed: PackedScene = load("res://scenes/main.tscn")
	var main_node: Node = packed.instantiate()
	root.add_child(main_node)
	await _wait_transition_and_render(main_node, 12)

	# 1. 標題畫面
	_save_shot("screenshot_title.png")

	# 2. 記憶碎片升級中心
	gs.total_fragments = 120
	gs.unlocked_relic_stories = ["gaji_bag", "tatung_rice_cooker", "green_oil_bottle", "sewing_tin"]
	main_node.call("_on_screen_finished", "meta_hub", {})
	await _wait_transition_and_render(main_node, 10)
	_save_shot("screenshot_meta_hub.png")

	# 3. 開始新局 → 15 層地圖畫面
	main_node.call("_on_screen_finished", "start_run", {})
	await _wait_transition_and_render(main_node, 12)
	_save_shot("screenshot_map.png")

	# 4. 第 3 層戰鬥畫面（召喚兩隻台灣神獸並等待漂浮字散去以清晰檢查欄位排版）
	gs.current_floor = 3
	gs.add_relic("tatung_rice_cooker")
	gs.add_relic("green_oil_bottle")
	main_node.call("_on_screen_finished", "battle", {"tier": "normal", "floor": 3})
	await _wait_transition_and_render(main_node, 10)
	var cur_screen: Node = main_node.get("_current_screen")
	if cur_screen != null and cur_screen.get("combat") != null:
		var cm: Node = cur_screen.get("combat")
		for cid in ["animal_black_bear", "animal_formosan_dog"]:
			var scard: Dictionary = dr.get_card(cid, false)
			if not scard.is_empty():
				cm.energy = 5
				cm.hand.insert(0, cm._make_combat_card(scard, "", false))
				cm.play_card(0, 0)
		if cur_screen.has_method("_refresh_all_ui"):
			cur_screen.call("_refresh_all_ui")
	# 等待漂浮字淡出，清楚檢視神獸槽位與狀態列
	await create_timer(1.25).timeout
	await _wait_transition_and_render(main_node, 4)
	_save_shot("screenshot_battle.png")

	# 5. 第 15 層袋底「萬界魔王」Boss 戰鬥畫面
	gs.current_floor = 15
	main_node.call("_on_screen_finished", "battle", {"tier": "boss", "floor": 15})
	await _wait_transition_and_render(main_node, 10)
	_save_shot("screenshot_boss.png")

	main_node.queue_free()
	await process_frame
