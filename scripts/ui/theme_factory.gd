extends RefCounted
## ThemeFactory — 茄芷袋視覺主題工廠
## 提供繁體中文系統字型自動載入、共用樣式、分類配色與紅綠藍編織背景。
## 全部為 static 函式，使用方式：const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")

# 茄芷袋三原色
const GAJI_RED := Color("#c83e3b")
const GAJI_GREEN := Color("#2d7d46")
const GAJI_BLUE := Color("#1f5c99")
const CREAM := Color("#f6e7c8")
const INK := Color("#3b2418")
const GOLD := Color("#e8b43c")
const PANEL_BG := Color(0.13, 0.08, 0.06, 0.92)

const CATEGORY_COLORS := {
	"food": Color("#d9503f"),
	"animal": Color("#2f84c9"),
	"plant": Color("#3f9e5a"),
	"item": Color("#d9a441"),
}
const CATEGORY_LABELS := {
	"food": "料理",
	"animal": "動物",
	"plant": "植物",
	"item": "用品",
}

const REGULAR_FONT_PATHS := [
	"C:/Windows/Fonts/msjh.ttc",
	"C:/Windows/Fonts/mingliu.ttc",
	"C:/Windows/Fonts/msjh.ttf",
	"/system/fonts/NotoSansCJK-Regular.ttc",
	"/system/fonts/NotoSansTC-Regular.otf",
	"/system/fonts/NotoSansTC-Regular.ttf",
	"/system/fonts/NotoSansCJKtc-Regular.otf",
	"/system/fonts/DroidSansFallbackFull.ttf",
	"/system/fonts/DroidSansFallback.ttf",
	"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/google-noto-cjk/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
	"/System/Library/Fonts/PingFang.ttc",
	"/System/Library/Fonts/STHeiti Medium.ttc",
]
const BOLD_FONT_PATHS := [
	"C:/Windows/Fonts/msjhbd.ttc",
	"C:/Windows/Fonts/msjh.ttc",
	"/system/fonts/NotoSansCJK-Bold.ttc",
	"/system/fonts/NotoSansTC-Bold.otf",
	"/system/fonts/NotoSansTC-Bold.ttf",
	"/system/fonts/NotoSansCJK-Regular.ttc",
	"/system/fonts/DroidSansFallback.ttf",
	"/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
	"/usr/share/fonts/truetype/noto/NotoSansCJK-Bold.ttc",
	"/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc",
	"/System/Library/Fonts/PingFang.ttc",
]
const SYSTEM_FONT_NAMES := [
	"Noto Sans CJK TC",
	"Noto Sans TC",
	"PingFang TC",
	"Hiragino Sans TC",
	"Microsoft JhengHei",
	"Heiti TC",
	"Droid Sans Fallback",
	"WenQuanYi Zen Hei",
	"sans-serif",
]
const EMOJI_FONT_NAMES := ["Segoe UI Emoji", "Noto Color Emoji", "Apple Color Emoji"]

static var _font_regular: Font = null
static var _font_bold: Font = null
static var _bg_texture: ImageTexture = null


# ───────────────────────── 字型 ─────────────────────────

static func _make_system_font(bold: bool) -> SystemFont:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(SYSTEM_FONT_NAMES)
	sf.font_weight = 700 if bold else 400
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.allow_system_fallback = true
	return sf


static func _make_emoji_font() -> SystemFont:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(EMOJI_FONT_NAMES)
	sf.allow_system_fallback = true
	return sf


static func _build_font(paths: Array, bold: bool) -> Font:
	var primary: Font = null
	for path in paths:
		if FileAccess.file_exists(str(path)):
			var ff := FontFile.new()
			var err := ff.load_dynamic_font(str(path))
			if err == OK and ff.data.size() > 0:
				ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
				ff.allow_system_fallback = true
				primary = ff
				break
	var sys_font := _make_system_font(bold)
	var emoji_font := _make_emoji_font()
	if primary == null:
		primary = sys_font
		sys_font.fallbacks = [emoji_font]
	else:
		primary.fallbacks = [sys_font, emoji_font]
	return primary


## 取得支援繁體中文的字型（bold=true 取粗體）
static func get_font(bold: bool = false) -> Font:
	if bold:
		if _font_bold == null:
			_font_bold = _build_font(BOLD_FONT_PATHS, true)
		return _font_bold
	if _font_regular == null:
		_font_regular = _build_font(REGULAR_FONT_PATHS, false)
	return _font_regular


# ───────────────────────── 樣式 ─────────────────────────

## 建立圓角面板樣式
static func make_panel_style(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 14, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if border.a > 0.0 and border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func _apply_button_styles(btn: Control, bg: Color, radius: int = 16) -> void:
	var normal := make_panel_style(bg, bg.lightened(0.35), radius, 3)
	var hover := make_panel_style(bg.lightened(0.12), Color.WHITE.darkened(0.1), radius, 3)
	var pressed := make_panel_style(bg.darkened(0.22), bg.lightened(0.2), radius, 3)
	pressed.shadow_size = 0
	var disabled := make_panel_style(bg.darkened(0.55).lerp(Color(0.25, 0.22, 0.2), 0.5), Color(0.4, 0.36, 0.33), radius, 2)
	disabled.shadow_size = 0
	var focus := make_panel_style(Color(0, 0, 0, 0), GOLD, radius, 3)
	focus.shadow_size = 0
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)


## 建立符合茄芷袋風格的大型觸控按鈕
static func make_button(text: String, bg: Color = Color("#c83e3b"), font_size: int = 24, min_height: int = 64) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_height)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", get_font(true))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color("#fff7e6"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#ffe9b8"))
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.6, 0.55))
	btn.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.02, 0.9))
	btn.add_theme_constant_override("outline_size", 3)
	_apply_button_styles(btn, bg)
	return btn


## 建立帶字型與顏色的標籤
static func make_label(text: String, font_size: int = 22, color: Color = Color("#fff3d6"), bold: bool = false) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_override("font", get_font(bold))
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", color)
	lb.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02, 0.85))
	lb.add_theme_constant_override("outline_size", 2)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lb


## 建立整體應用 Theme（預設字型、按鈕、面板、捲動條、進度條）
static func build_theme() -> Theme:
	var theme := Theme.new()
	var font := get_font(false)
	theme.default_font = font
	theme.default_font_size = 22

	theme.set_font("font", "Label", font)
	theme.set_font_size("font_size", "Label", 22)
	theme.set_color("font_color", "Label", Color("#fff3d6"))
	theme.set_color("font_outline_color", "Label", Color(0.08, 0.03, 0.02, 0.85))
	theme.set_constant("outline_size", "Label", 2)

	theme.set_font("font", "Button", get_font(true))
	theme.set_font_size("font_size", "Button", 24)
	theme.set_color("font_color", "Button", Color("#fff7e6"))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color("#ffe9b8"))
	theme.set_color("font_disabled_color", "Button", Color(0.65, 0.6, 0.55))
	theme.set_stylebox("normal", "Button", make_panel_style(GAJI_RED, GAJI_RED.lightened(0.35), 16, 3))
	theme.set_stylebox("hover", "Button", make_panel_style(GAJI_RED.lightened(0.12), Color(1, 0.95, 0.85), 16, 3))
	theme.set_stylebox("pressed", "Button", make_panel_style(GAJI_RED.darkened(0.22), GAJI_RED.lightened(0.2), 16, 3))
	theme.set_stylebox("disabled", "Button", make_panel_style(Color(0.28, 0.2, 0.18), Color(0.4, 0.36, 0.33), 16, 2))
	theme.set_stylebox("focus", "Button", make_panel_style(Color(0, 0, 0, 0), GOLD, 16, 3))

	theme.set_stylebox("panel", "Panel", make_panel_style(PANEL_BG, Color("#8a5a34"), 16, 2))
	theme.set_stylebox("panel", "PanelContainer", make_panel_style(PANEL_BG, Color("#8a5a34"), 16, 2))
	theme.set_stylebox("panel", "PopupPanel", make_panel_style(Color(0.1, 0.06, 0.05, 0.98), GOLD, 18, 3))

	theme.set_font("font", "RichTextLabel", font)
	theme.set_font("normal_font", "RichTextLabel", font)
	theme.set_font("bold_font", "RichTextLabel", get_font(true))
	theme.set_font_size("normal_font_size", "RichTextLabel", 22)
	theme.set_color("default_color", "RichTextLabel", Color("#fff3d6"))

	var bar_bg := make_panel_style(Color(0.08, 0.04, 0.03, 0.9), Color(0.35, 0.22, 0.14), 10, 2)
	bar_bg.shadow_size = 0
	var bar_fill := make_panel_style(GAJI_GREEN, Color(0, 0, 0, 0), 10, 0)
	bar_fill.shadow_size = 0
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)
	theme.set_font("font", "ProgressBar", font)
	theme.set_color("font_color", "ProgressBar", Color.WHITE)

	var scroll_grab := make_panel_style(Color(0.9, 0.7, 0.4, 0.55), Color(0, 0, 0, 0), 6, 0)
	scroll_grab.shadow_size = 0
	scroll_grab.content_margin_left = 6
	scroll_grab.content_margin_right = 6
	var scroll_bg := make_panel_style(Color(0, 0, 0, 0.2), Color(0, 0, 0, 0), 6, 0)
	scroll_bg.shadow_size = 0
	theme.set_stylebox("grabber", "VScrollBar", scroll_grab)
	theme.set_stylebox("grabber_highlight", "VScrollBar", scroll_grab)
	theme.set_stylebox("grabber_pressed", "VScrollBar", scroll_grab)
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)
	theme.set_stylebox("grabber", "HScrollBar", scroll_grab)
	theme.set_stylebox("grabber_highlight", "HScrollBar", scroll_grab)
	theme.set_stylebox("grabber_pressed", "HScrollBar", scroll_grab)
	theme.set_stylebox("scroll", "HScrollBar", scroll_bg)

	theme.set_font("font", "LineEdit", font)
	theme.set_font("font", "TooltipLabel", font)
	return theme


## 將全域主題套用到根節點（子節點自動繼承）
static func apply_app_theme(root: Control) -> void:
	if root == null:
		return
	root.theme = build_theme()


# ───────────────────────── 分類 ─────────────────────────

## 取得卡牌分類主色
static func get_category_color(category: String) -> Color:
	return CATEGORY_COLORS.get(category, Color("#8a7a6a"))


## 取得卡牌分類中文名稱
static func get_category_label(category: String) -> String:
	return CATEGORY_LABELS.get(category, "雜貨")


# ───────────────────────── 茄芷袋編織背景 ─────────────────────────

## 產生可平鋪的紅綠藍編織紋理（144x144，每格 16px，三條 3 格寬的色帶）
static func _get_weave_texture() -> ImageTexture:
	if _bg_texture != null:
		return _bg_texture
	var tile := 16
	var stripe_tiles := 3
	var cols := [GAJI_RED, GAJI_GREEN, GAJI_BLUE]
	var tiles_n: int = stripe_tiles * cols.size()
	var dim: int = tile * tiles_n
	var img := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	for ty in range(tiles_n):
		for tx in range(tiles_n):
			var col_v: Color = cols[(tx / stripe_tiles) % cols.size()]
			var col_h: Color = cols[(ty / stripe_tiles) % cols.size()]
			var vertical_on_top: bool = ((tx + ty) % 2 == 0)
			var base: Color = col_v if vertical_on_top else col_h
			for py in range(tile):
				for px in range(tile):
					# 線繩圓弧高光：沿線繩垂直方向呈現明暗
					var u: float = (float(px) + 0.5) / tile if vertical_on_top else (float(py) + 0.5) / tile
					var ridge: float = sin(u * PI)
					var shade: float = lerpf(0.62, 1.12, ridge)
					var c := Color(base.r * shade, base.g * shade, base.b * shade, 1.0)
					# 交織邊緣的陰影
					var edge_v: float = float(px) if vertical_on_top else float(py)
					if edge_v < 1.0 or edge_v > tile - 2.0:
						c = c.darkened(0.25)
					# 粗略尼龍紋理
					if (px + py * 3) % 7 == 0:
						c = c.lightened(0.05)
					img.set_pixel(tx * tile + px, ty * tile + py, c)
	_bg_texture = ImageTexture.create_from_image(img)
	return _bg_texture


class GajiBackground extends Control:
	var dim_alpha: float = 0.55
	var weave_texture: Texture2D = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		if weave_texture != null:
			draw_texture_rect(weave_texture, rect, true)
		else:
			draw_rect(rect, Color("#1a1014"))
		# 溫暖深色疊層，保證前景文字可讀
		draw_rect(rect, Color(0.1, 0.045, 0.03, dim_alpha))
		# 上下暈影
		var vig_h: float = minf(size.y * 0.28, 320.0)
		var top_pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, vig_h), Vector2(0, vig_h)])
		var top_cols := PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])
		draw_polygon(top_pts, top_cols)
		var bot_pts := PackedVector2Array([Vector2(0, size.y - vig_h), Vector2(size.x, size.y - vig_h), Vector2(size.x, size.y), Vector2(0, size.y)])
		var bot_cols := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6)])
		draw_polygon(bot_pts, bot_cols)
		# 袋口縫線邊框
		var stitch := Color(0.96, 0.9, 0.78, 0.35)
		var x := 8.0
		while x < size.x - 8.0:
			draw_line(Vector2(x, 10), Vector2(x + 10, 10), stitch, 2.0)
			draw_line(Vector2(x, size.y - 10), Vector2(x + 10, size.y - 10), stitch, 2.0)
			x += 20.0


## 建立全螢幕茄芷袋編織背景（紅 #c83e3b、綠 #2d7d46、藍 #1f5c99 + 暖色暗化疊層）
static func create_gaji_background(dim_alpha: float = 0.55) -> Control:
	var bg := GajiBackground.new()
	bg.name = "GajiBackground"
	bg.dim_alpha = dim_alpha
	bg.weave_texture = _get_weave_texture()
	return bg
