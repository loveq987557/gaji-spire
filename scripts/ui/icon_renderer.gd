extends RefCounted
## IconRenderer — 手繪台灣水彩素材圖示與場景載入器
## 讀取 res://assets/sprites/sprite_manifest.json，以 TextureRect 載入並快取所有 PNG 素材。
## 使用方式：const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")

const SPRITES_DIR := "res://assets/sprites/"
const MANIFEST_PATH := "res://assets/sprites/sprite_manifest.json"

const SCENE_ALIASES := {
	"title": "title",
	"yushan": "yushan",
	"ending": "yushan",
	"shop": "shop",
	"kitchen": "kitchen",
	"rest": "kitchen",
	"meta_hub": "kitchen",
	"lantern_alley": "lantern_alley",
	"event": "lantern_alley",
	"battle": "lantern_alley",
	"old_street": "old_street",
	"map": "old_street",
	"border_strip": "border_strip",
}

static var _manifest_loaded: bool = false
static var _manifest: Dictionary = {}
static var _texture_cache: Dictionary = {}


static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_warning("[IconRenderer] 找不到素材對照表：%s" % MANIFEST_PATH)
		return
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		push_warning("[IconRenderer] 無法開啟素材對照表：%s" % MANIFEST_PATH)
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) == OK and typeof(json.data) == TYPE_DICTIONARY:
		_manifest = json.data
	else:
		push_warning("[IconRenderer] 解析素材對照表失敗：%s" % MANIFEST_PATH)
	file.close()


## 清除快取（供測試或熱重載使用）
static func clear_cache() -> void:
	_manifest_loaded = false
	_manifest.clear()
	_texture_cache.clear()


## 依檔名或對照表鍵名載入並快取 Texture2D
static func get_texture(file_or_key: String) -> Texture2D:
	_ensure_manifest()
	var key := file_or_key.strip_edges()
	if key.is_empty():
		return null

	var filename := key
	if not filename.ends_with(".png"):
		var lower := filename.to_lower()
		var icons: Dictionary = _manifest.get("icons", {})
		var ui_map: Dictionary = _manifest.get("ui", {})
		var scenes: Dictionary = _manifest.get("scenes", {})
		if icons.has(lower):
			filename = str(icons[lower])
		elif ui_map.has(lower):
			filename = str(ui_map[lower])
		elif scenes.has(lower):
			filename = str(scenes[lower])
		elif SCENE_ALIASES.has(lower) and scenes.has(str(SCENE_ALIASES[lower])):
			filename = str(scenes[str(SCENE_ALIASES[lower])])
		else:
			filename = lower + ".png"

	if _texture_cache.has(filename):
		return _texture_cache[filename]

	var res_path := SPRITES_DIR + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	# 若尚未產生 .import（例如初次啟動或動態載入），改以實體檔案直接讀取 PNG
	if tex == null and FileAccess.file_exists(res_path):
		var abs_path := ProjectSettings.globalize_path(res_path)
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)

	if tex != null:
		_texture_cache[filename] = tex
	return tex


## 建立指定名稱與尺寸的手繪水彩圖示 TextureRect
static func create_icon(icon_name: String, size: Vector2 = Vector2(64, 64), tint: Color = Color.WHITE) -> Control:
	var key := icon_name.to_lower().strip_edges()
	var tex := get_texture(key)
	if tex != null:
		var rect := TextureRect.new()
		rect.name = "Icon_" + key
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = size
		rect.size = size
		rect.modulate = tint
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rect

	# 極簡 fallback（僅於 manifest 與 PNG 均缺漏時啟用）
	var fb := ColorRect.new()
	fb.name = "IconFallback_" + key
	fb.color = Color("#c83e3b") * tint
	fb.custom_minimum_size = size
	fb.size = size
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fb


## 依 manifest 的 ui 區塊建立 UI 數值／裝飾圖示（heart / shield / fragment / energy / card_frame / tag_1 / tag_2）
static func get_ui_icon(key: String, size: Vector2 = Vector2(32, 32), tint: Color = Color.WHITE) -> Control:
	_ensure_manifest()
	var lower := key.to_lower().strip_edges()
	var ui_map: Dictionary = _manifest.get("ui", {})
	var filename := str(ui_map.get(lower, ""))
	var tex := get_texture(filename if not filename.is_empty() else lower)
	if tex != null:
		var rect := TextureRect.new()
		rect.name = "UiIcon_" + lower
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = size
		rect.size = size
		rect.modulate = tint
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rect
	return create_icon(lower, size, tint)


## 依 manifest 的 scenes 區塊建立全螢幕場景水彩背景（支援 title / yushan / shop / kitchen / lantern_alley / old_street 及畫面別名 map / rest / event / battle / ending）
static func create_scene_background(scene_key: String, tint: Color = Color.WHITE, stretch_mode: int = TextureRect.STRETCH_KEEP_ASPECT_COVERED) -> Control:
	_ensure_manifest()
	var lower := scene_key.to_lower().strip_edges()
	var mapped: String = str(SCENE_ALIASES.get(lower, lower))
	var scenes: Dictionary = _manifest.get("scenes", {})
	var filename := str(scenes.get(mapped, ""))
	var tex := get_texture(filename if not filename.is_empty() else mapped)

	var rect := TextureRect.new()
	rect.name = "SceneBg_" + lower
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = stretch_mode
	rect.modulate = tint
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex != null:
		rect.texture = tex
	return rect
