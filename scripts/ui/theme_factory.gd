extends RefCounted
## ThemeFactory — 茄芷袋手繪水彩紙張視覺主題工廠
## 採用暖米色水彩紙底（#F4EBDC）、淡奶茶面板、深棕墨字與紅綠藍茄芷袋編織邊條（border_gaji_strip.png）。
## 全部為 static 函式，使用方式：const ThemeFactory = preload("res://scripts/ui/theme_factory.gd")

const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")

# 暖米色水彩紙張 + 茄芷袋三原色調色盤
const PAPER_BG := Color("#f4ebdc")
const PANEL_BG := Color("#ede0c8")
const PANEL_BG_SOFT := Color("#f7efe0")
const PANEL_BORDER := Color("#7d5638")
const INK := Color("#3b2418")
const INK_MUTED := Color("#6b4c38")
const GAJI_RED := Color("#c83e3b")
const GAJI_GREEN := Color("#2d7d46")
const GAJI_BLUE := Color("#1f5c99")
const CREAM := Color("#f6e7c8")
const GOLD := Color("#c98a24")

const CATEGORY_COLORS := {
	"food": Color("#c83e3b"),
	"animal": Color("#1f5c99"),
	"plant": Color("#2d7d46"),
	"item": Color("#b87d24"),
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

## 建立暖紙張圓角面板樣式（預設淡奶茶色＋溫暖深棕邊框）
static func make_panel_style(bg: Color = Color("#ede0c8"), border: Color = Color("#7d5638"), radius: int = 14, border_w: int = 2) -> StyleBoxFlat:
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
	sb.shadow_color = Color(0.24, 0.14, 0.08, 0.22)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func _apply_button_styles(btn: Control, bg: Color, radius: int = 16) -> void:
	var normal := make_panel_style(bg, bg.darkened(0.28), radius, 3)
	var hover := make_panel_style(bg.lightened(0.10), bg.darkened(0.18), radius, 3)
	var pressed := make_panel_style(bg.darkened(0.18), bg.darkened(0.32), radius, 3)
	pressed.shadow_size = 0
	var disabled := make_panel_style(Color("#c9bca8"), Color("#9a8b78"), radius, 2)
	disabled.shadow_size = 0
	var focus := make_panel_style(Color(0, 0, 0, 0), GOLD, radius, 3)
	focus.shadow_size = 0
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)


## 建立符合手繪水彩茄芷袋風格的大型觸控按鈕
static func make_button(text: String, bg: Color = Color("#c83e3b"), font_size: int = 24, min_height: int = 64) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_height)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", get_font(true))
	btn.add_theme_font_size_override("font_size", font_size)
	# 淺色底按鈕自動切換為深棕字以確保對比度
	var is_light_bg: bool = bg.get_luminance() > 0.58
	var fg := INK if is_light_bg else Color("#fff9ed")
	var fg_outline := Color(1, 0.98, 0.92, 0.5) if is_light_bg else Color(0.18, 0.08, 0.04, 0.85)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", INK if is_light_bg else Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", INK if is_light_bg else Color("#ffe9b8"))
	btn.add_theme_color_override("font_disabled_color", Color("#7d6f60"))
	btn.add_theme_color_override("font_outline_color", fg_outline)
	btn.add_theme_constant_override("outline_size", 1 if is_light_bg else 2)
	_apply_button_styles(btn, bg)
	return btn


## 建立帶字型與顏色的標籤（預設深棕墨字，於暖米紙張上清晰易讀）
static func make_label(text: String, font_size: int = 22, color: Color = Color("#3b2418"), bold: bool = false) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_override("font", get_font(bold))
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", color)
	if color.get_luminance() > 0.55:
		lb.add_theme_color_override("font_outline_color", Color(0.18, 0.09, 0.05, 0.78))
		lb.add_theme_constant_override("outline_size", 2)
	else:
		lb.add_theme_constant_override("outline_size", 0)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lb


## 建立整體應用 Theme（暖米色水彩紙張、深棕墨字、茄芷袋三原色強調）
static func build_theme() -> Theme:
	var theme := Theme.new()
	var font := get_font(false)
	theme.default_font = font
	theme.default_font_size = 22

	theme.set_font("font", "Label", font)
	theme.set_font_size("font_size", "Label", 22)
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_outline_color", "Label", Color(0.98, 0.94, 0.88, 0.45))
	theme.set_constant("outline_size", "Label", 0)

	theme.set_font("font", "Button", get_font(true))
	theme.set_font_size("font_size", "Button", 24)
	theme.set_color("font_color", "Button", Color("#fff9ed"))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color("#ffe9b8"))
	theme.set_color("font_disabled_color", "Button", Color("#7d6f60"))
	theme.set_stylebox("normal", "Button", make_panel_style(GAJI_RED, GAJI_RED.darkened(0.28), 16, 3))
	theme.set_stylebox("hover", "Button", make_panel_style(GAJI_RED.lightened(0.10), GAJI_RED.darkened(0.18), 16, 3))
	theme.set_stylebox("pressed", "Button", make_panel_style(GAJI_RED.darkened(0.18), GAJI_RED.darkened(0.32), 16, 3))
	theme.set_stylebox("disabled", "Button", make_panel_style(Color("#c9bca8"), Color("#9a8b78"), 16, 2))
	theme.set_stylebox("focus", "Button", make_panel_style(Color(0, 0, 0, 0), GOLD, 16, 3))

	theme.set_stylebox("panel", "Panel", make_panel_style(PANEL_BG, PANEL_BORDER, 16, 2))
	theme.set_stylebox("panel", "PanelContainer", make_panel_style(PANEL_BG, PANEL_BORDER, 16, 2))
	theme.set_stylebox("panel", "PopupPanel", make_panel_style(PANEL_BG_SOFT, PANEL_BORDER, 18, 3))

	theme.set_font("font", "RichTextLabel", font)
	theme.set_font("normal_font", "RichTextLabel", font)
	theme.set_font("bold_font", "RichTextLabel", get_font(true))
	theme.set_font_size("normal_font_size", "RichTextLabel", 22)
	theme.set_color("default_color", "RichTextLabel", INK)

	var bar_bg := make_panel_style(Color("#d8c8ae"), PANEL_BORDER, 10, 2)
	bar_bg.shadow_size = 0
	var bar_fill := make_panel_style(GAJI_GREEN, Color(0, 0, 0, 0), 10, 0)
	bar_fill.shadow_size = 0
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)
	theme.set_font("font", "ProgressBar", font)
	theme.set_color("font_color", "ProgressBar", Color.WHITE)

	var scroll_grab := make_panel_style(Color(0.49, 0.34, 0.22, 0.55), Color(0, 0, 0, 0), 6, 0)
	scroll_grab.shadow_size = 0
	scroll_grab.content_margin_left = 6
	scroll_grab.content_margin_right = 6
	var scroll_bg := make_panel_style(Color(0.24, 0.14, 0.08, 0.12), Color(0, 0, 0, 0), 6, 0)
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
	return CATEGORY_COLORS.get(category, Color("#7d624c"))


## 取得卡牌分類中文名稱
static func get_category_label(category: String) -> String:
	return CATEGORY_LABELS.get(category, "雜貨")


# ───────────────────────── 手繪水彩紙底與場景背景 ─────────────────────────

class GajiPaperBackground extends Control:
	const BASE_PAPER := Color("#f4ebdc")
	const WARM_VIGNETTE := Color("#d9c5a7")
	const STRIP_BORDER := Color("#7d5638")

	var strip_texture: Texture2D = null
	var scene_texture: Texture2D = null
	var paper_veil: float = 0.78

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		# 1. 暖米色水彩紙張底色
		draw_rect(rect, BASE_PAPER)

		# 2. 若有指定手繪場景圖，滿版置中柔化疊於紙底上
		if scene_texture != null:
			var ts := scene_texture.get_size()
			if ts.x > 0.0 and ts.y > 0.0:
				var scale_f := maxf(size.x / ts.x, size.y / ts.y)
				var draw_sz := ts * scale_f
				var draw_pos := (size - draw_sz) * 0.5
				draw_texture_rect(scene_texture, Rect2(draw_pos, draw_sz), false, Color(1, 1, 1, clampf(1.0 - paper_veil, 0.12, 0.85)))
			draw_rect(rect, Color(BASE_PAPER.r, BASE_PAPER.g, BASE_PAPER.b, clampf(paper_veil * 0.65, 0.0, 0.85)))

		# 3. 柔和紙張邊緣暖暈影
		var vig_h: float = minf(size.y * 0.16, 180.0)
		var top_pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, vig_h), Vector2(0, vig_h)])
		var top_cols := PackedColorArray([Color(WARM_VIGNETTE, 0.42), Color(WARM_VIGNETTE, 0.42), Color(WARM_VIGNETTE, 0.0), Color(WARM_VIGNETTE, 0.0)])
		draw_polygon(top_pts, top_cols)
		var bot_pts := PackedVector2Array([Vector2(0, size.y - vig_h), Vector2(size.x, size.y - vig_h), Vector2(size.x, size.y), Vector2(0, size.y)])
		var bot_cols := PackedColorArray([Color(WARM_VIGNETTE, 0.0), Color(WARM_VIGNETTE, 0.0), Color(WARM_VIGNETTE, 0.45), Color(WARM_VIGNETTE, 0.45)])
		draw_polygon(bot_pts, bot_cols)

		# 4. 上下緣平鋪手繪紅綠藍茄芷袋編織邊條（border_gaji_strip.png）
		var strip_h := 22.0
		if strip_texture != null:
			draw_texture_rect(strip_texture, Rect2(0, 0, size.x, strip_h), true)
			draw_texture_rect(strip_texture, Rect2(0, size.y - strip_h, size.x, strip_h), true)
			draw_line(Vector2(0, strip_h), Vector2(size.x, strip_h), Color(STRIP_BORDER, 0.55), 2.0)
			draw_line(Vector2(0, size.y - strip_h), Vector2(size.x, size.y - strip_h), Color(STRIP_BORDER, 0.55), 2.0)


## 建立全螢幕暖米色水彩紙底＋上下茄芷袋編織邊條（保留 dim_alpha 參數相容既有呼叫）
static func create_gaji_background(_dim_alpha: float = 0.0) -> Control:
	var bg := GajiPaperBackground.new()
	bg.name = "GajiBackground"
	bg.strip_texture = IconRenderer.get_texture("border_gaji_strip.png")
	return bg


## 建立結合指定手繪水彩場景（title / yushan / shop / kitchen / lantern_alley / old_street / map / rest / event / battle）與暖米紙底的背景
static func create_scene_backdrop(scene_key: String, paper_veil: float = 0.68) -> Control:
	var bg := GajiPaperBackground.new()
	bg.name = "SceneBackdrop_" + scene_key
	bg.strip_texture = IconRenderer.get_texture("border_gaji_strip.png")
	bg.scene_texture = IconRenderer.get_texture(scene_key)
	bg.paper_veil = paper_veil
	return bg


## 建立標題主視覺（title_spire_temple.png）比例縮放元件，供 title_screen.gd 直接掛載
static func create_title_hero(max_height: float = 260.0) -> Control:
	var rect := TextureRect.new()
	rect.name = "TitleSpireHero"
	rect.texture = IconRenderer.get_texture("title_spire_temple.png")
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(0, max_height)
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
