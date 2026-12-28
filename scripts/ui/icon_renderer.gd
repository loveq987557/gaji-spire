extends RefCounted
## IconRenderer — 台灣在地風格 2D 向量圖示繪製器
## 以純 CanvasItem `_draw()` 繪製所有料理、台灣特有種動物、植物、懷舊用品、阿嬤遺物、敵人、渡口事件與地圖圖示。
## 使用方式：const IconRenderer = preload("res://scripts/ui/icon_renderer.gd")

const GAJI_RED := Color("#c83e3b")
const GAJI_GREEN := Color("#2d7d46")
const GAJI_BLUE := Color("#1f5c99")
const CREAM := Color("#f7ebd2")
const GOLD := Color("#f0bd42")
const INK := Color("#261812")


## 建立指定名稱與尺寸的向量圖示控制項
static func create_icon(icon_name: String, size: Vector2 = Vector2(64, 64), tint: Color = Color.WHITE) -> Control:
	var ctrl := GajiIconControl.new()
	ctrl.name = "Icon_" + icon_name
	ctrl.icon_name = icon_name
	ctrl.icon_tint = tint
	ctrl.custom_minimum_size = size
	ctrl.size = size
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ctrl


class GajiIconControl extends Control:
	const GAJI_RED := Color("#c83e3b")
	const GAJI_GREEN := Color("#2d7d46")
	const GAJI_BLUE := Color("#1f5c99")
	const CREAM := Color("#f7ebd2")
	const GOLD := Color("#f0bd42")
	const INK := Color("#261812")

	var icon_name: String = ""
	var icon_tint: Color = Color.WHITE

	func _ready() -> void:
		resized.connect(queue_redraw)
		queue_redraw()

	func _c(col: Color) -> Color:
		return col * icon_tint

	func _p(nx: float, ny: float, c: Vector2, r: float) -> Vector2:
		return c + Vector2(nx * r, ny * r)

	func _draw_oval(center: Vector2, rx: float, ry: float, col: Color, segs: int = 20) -> void:
		var pts := PackedVector2Array()
		pts.resize(segs)
		for i in range(segs):
			var a := TAU * float(i) / float(segs)
			pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
		draw_colored_polygon(pts, _c(col))

	func _draw_poly(norm_pts: Array, c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		pts.resize(norm_pts.size())
		for i in range(norm_pts.size()):
			var v: Vector2 = norm_pts[i]
			pts[i] = c + v * r
		draw_colored_polygon(pts, _c(col))

	func _draw_star(center: Vector2, outer_r: float, inner_r: float, points: int, col: Color, rot: float = -PI * 0.5) -> void:
		var pts := PackedVector2Array()
		pts.resize(points * 2)
		for i in range(points * 2):
			var a := rot + PI * float(i) / float(points)
			var rad := outer_r if i % 2 == 0 else inner_r
			pts[i] = center + Vector2(cos(a) * rad, sin(a) * rad)
		draw_colored_polygon(pts, _c(col))

	func _draw_steam(c: Vector2, r: float, top_y: float = -0.35, col: Color = Color(1, 0.98, 0.9, 0.72)) -> void:
		for sx in [-0.28, 0.0, 0.28]:
			var pts := PackedVector2Array([
				_p(sx, top_y, c, r),
				_p(sx - 0.08, top_y - 0.16, c, r),
				_p(sx + 0.08, top_y - 0.30, c, r),
				_p(sx, top_y - 0.44, c, r),
			])
			draw_polyline(pts, _c(col), maxf(1.5, r * 0.07), true)

	func _draw() -> void:
		var dim: float = minf(size.x, size.y)
		if dim <= 2.0:
			return
		var c := size * 0.5
		var r := dim * 0.46
		var key := icon_name.to_lower().strip_edges()

		# 柔和圓形徽章底光，讓圖示在深色卡面上更立體
		draw_circle(c, r * 0.98, _c(Color(0.08, 0.05, 0.06, 0.36)))

		match key:
			# ── 料理系 (15) ──
			"rice_bowl", "soup_bowl":
				_draw_rice_bowl(c, r, key == "soup_bowl")
			"oyster_omelette":
				_draw_oyster_omelette(c, r)
			"boba_tea", "bubble_tea", "milk_tea":
				_draw_boba_tea(c, r)
			"stinky_tofu":
				_draw_stinky_tofu(c, r)
			"fried_chicken", "salty_chicken":
				_draw_fried_chicken(c, r, key == "salty_chicken")
			"scallion_pancake":
				_draw_scallion_pancake(c, r)
			"pig_blood_cake":
				_draw_pig_blood_cake(c, r)
			"beef_noodle":
				_draw_beef_noodle(c, r)
			"ginger_duck", "buddha_jumps_wall":
				_draw_clay_pot(c, r, key == "buddha_jumps_wall")
			"xiaolongbao":
				_draw_xiaolongbao(c, r)
			"mango_ice", "shaved_ice":
				_draw_mango_ice(c, r, key == "shaved_ice")
			"meatball":
				_draw_meatball(c, r)
			"banquet_feast":
				_draw_banquet_feast(c, r)

			# ── 動物系 (15) ──
			"black_bear", "bear":
				_draw_black_bear(c, r)
			"formosan_dog", "dog":
				_draw_formosan_dog(c, r)
			"macaque", "monkey":
				_draw_macaque(c, r)
			"blue_magpie", "magpie":
				_draw_blue_magpie(c, r)
			"leopard_cat", "orange_cat", "cat":
				_draw_cat(c, r, key == "orange_cat")
			"pangolin":
				_draw_pangolin(c, r)
			"sika_deer", "deer":
				_draw_sika_deer(c, r)
			"tree_frog", "frog":
				_draw_tree_frog(c, r)
			"salmon", "fish":
				_draw_salmon(c, r)
			"sea_turtle", "turtle":
				_draw_sea_turtle(c, r)
			"fiddler_crab", "crab":
				_draw_fiddler_crab(c, r)
			"masked_civet":
				_draw_masked_civet(c, r)
			"mikado_pheasant", "feather":
				_draw_pheasant(c, r, key == "feather")
			"swallowtail", "butterfly":
				_draw_swallowtail(c, r)

			# ── 植物系 (15) ──
			"banyan_tree", "acacia_tree", "tree":
				_draw_tree(c, r, key == "acacia_tree")
			"cypress_tree", "incense_cedar":
				_draw_conifer(c, r, key == "incense_cedar")
			"bamboo":
				_draw_bamboo(c, r)
			"stinging_nettle", "prickly_ash":
				_draw_thorny_leaf(c, r, key == "prickly_ash")
			"giant_taro", "basil", "shell_ginger":
				_draw_broad_leaf(c, r, key)
			"betel_nut":
				_draw_betel_nut(c, r)
			"taiwan_lily", "orchid", "azalea":
				_draw_flower(c, r, key)
			"aiyu_jelly":
				_draw_aiyu_jelly(c, r)

			# ── 生活用品與遺物系 ──
			"gaji_bag", "bag":
				_draw_gaji_bag(c, r)
			"blue_white_slipper", "slipper":
				_draw_slipper(c, r)
			"red_stool":
				_draw_red_stool(c, r)
			"green_oil", "florida_water":
				_draw_bottle(c, r, key == "green_oil")
			"mosquito_coil":
				_draw_mosquito_coil(c, r)
			"easycard", "almanac", "old_photo":
				_draw_card_object(c, r, key)
			"plastic_bag":
				_draw_plastic_bag(c, r)
			"electric_fan":
				_draw_electric_fan(c, r)
			"rice_cooker":
				_draw_rice_cooker(c, r)
			"kuai_kuai":
				_draw_kuai_kuai(c, r)
			"abacus":
				_draw_abacus(c, r)
			"beer_glass":
				_draw_beer_glass(c, r)
			"fanny_pack":
				_draw_fanny_pack(c, r)
			"tiffin_box", "sewing_tin":
				_draw_tiffin_box(c, r, key == "sewing_tin")
			"tea_kettle", "tea_cup":
				_draw_tea_vessel(c, r, key == "tea_kettle")
			"amulet", "talisman":
				_draw_amulet(c, r)
			"straw_hat":
				_draw_straw_hat(c, r)
			"piggy_bank":
				_draw_piggy_bank(c, r)
			"candy_jar":
				_draw_candy_jar(c, r)
			"hairpin":
				_draw_hairpin(c, r)

			# ── 敵人、魔王與渡口事件 ──
			"cockroach":
				_draw_cockroach(c, r)
			"mosquito":
				_draw_mosquito(c, r)
			"phone_ghost":
				_draw_phone_ghost(c, r)
			"modem":
				_draw_modem(c, r)
			"old_tv":
				_draw_old_tv(c, r)
			"bicycle":
				_draw_bicycle(c, r)
			"umbrella":
				_draw_umbrella(c, r)
			"moth":
				_draw_moth(c, r)
			"microphone":
				_draw_microphone(c, r)
			"lion_dance":
				_draw_lion_dance(c, r)
			"fog_clock":
				_draw_fog_clock(c, r)
			"wanjie_boss", "wanjie_demon_lord", "boss":
				_draw_wanjie_boss(c, r)
			"ferry", "ship", "boat":
				_draw_ferry(c, r, key == "ship")
			"lantern", "spirit_lantern":
				_draw_lantern(c, r, key == "spirit_lantern")
			"craft":
				_draw_craft_dough(c, r)
			"fishing":
				_draw_fishing(c, r)
			"shell":
				_draw_shell(c, r)

			# ── 地圖與介面通用圖示 ──
			"battle", "sword":
				_draw_sword(c, r)
			"elite", "skull":
				_draw_elite_skull(c, r)
			"event", "question":
				_draw_ferry(c, r, false)
			"rest", "campfire", "stove":
				_draw_campfire(c, r)
			"shop", "store":
				_draw_shop_awning(c, r)
			"deck", "cards":
				_draw_deck_icon(c, r)
			"relic", "chest":
				_draw_gaji_bag(c, r)
			"shield", "block":
				_draw_shield(c, r)
			"heart", "hp":
				_draw_heart(c, r)
			"energy", "lightning":
				_draw_energy(c, r)
			"gold", "coin":
				_draw_coin(c, r)
			"fragment", "crystal":
				_draw_fragment(c, r)
			"poison":
				_draw_poison_drop(c, r)
			_:
				_draw_fallback_emblem(c, r, key)

	# ═══════════════════ 料理系繪製 ═══════════════════

	func _draw_rice_bowl(c: Vector2, r: float, is_soup: bool) -> void:
		_draw_steam(c, r, -0.35)
		if is_soup:
			_draw_oval(_p(0, 0.05, c, r), r * 0.78, r * 0.25, Color("#d48a2e"))
			draw_circle(_p(-0.22, 0.04, c, r), r * 0.12, _c(Color("#f4e8c1")))
			draw_circle(_p(0.2, 0.06, c, r), r * 0.1, _c(Color("#54a852")))
		else:
			# 白飯山丘與滷肉丁
			_draw_oval(_p(0, -0.02, c, r), r * 0.68, r * 0.36, Color("#fbf7ee"))
			_draw_oval(_p(0, -0.10, c, r), r * 0.45, r * 0.2, Color("#7c3a17"))
			draw_circle(_p(-0.18, -0.12, c, r), r * 0.09, _c(Color("#a85824")))
			draw_circle(_p(0.16, -0.06, c, r), r * 0.08, _c(Color("#f2c14e"))) # 醃黃蘿蔔
		# 復古公雞碗
		_draw_poly([Vector2(-0.78, 0.04), Vector2(0.78, 0.04), Vector2(0.54, 0.62), Vector2(-0.54, 0.62)], c, r, Color("#efe5d0"))
		draw_line(_p(-0.72, 0.16, c, r), _p(0.72, 0.16, c, r), _c(GAJI_RED), maxf(2.0, r * 0.08))
		draw_line(_p(-0.62, 0.30, c, r), _p(0.62, 0.30, c, r), _c(GAJI_BLUE), maxf(1.5, r * 0.06))
		draw_rect(Rect2(_p(-0.36, 0.60, c, r), Vector2(r * 0.72, r * 0.14)), _c(Color("#d8cbb2")))

	func _draw_oyster_omelette(c: Vector2, r: float) -> void:
		_draw_oval(_p(0, 0.15, c, r), r * 0.85, r * 0.55, Color("#d4dde6")) # 鐵盤
		_draw_oval(_p(0, 0.10, c, r), r * 0.68, r * 0.42, Color("#f2c968")) # 蛋餅皮
		_draw_oval(_p(-0.12, 0.05, c, r), r * 0.42, r * 0.25, Color("#e05a3a")) # 甜辣醬
		for pos in [Vector2(-0.25, 0.18), Vector2(0.18, 0.0), Vector2(0.05, 0.22)]:
			draw_circle(_p(pos.x, pos.y, c, r), r * 0.11, _c(Color("#3e8e41"))) # 小白菜
		draw_circle(_p(-0.08, 0.04, c, r), r * 0.11, _c(Color("#d7cfc2"))) # 蚵仔
		draw_circle(_p(0.22, 0.16, c, r), r * 0.10, _c(Color("#d7cfc2")))

	func _draw_boba_tea(c: Vector2, r: float) -> void:
		# 粗吸管
		draw_line(_p(0.12, -0.82, c, r), _p(-0.05, 0.58, c, r), _c(GAJI_RED), maxf(3.0, r * 0.16))
		# 奶茶杯身
		_draw_poly([Vector2(-0.52, -0.36), Vector2(0.52, -0.36), Vector2(0.36, 0.78), Vector2(-0.36, 0.78)], c, r, Color("#d8a670"))
		# 封膜蓋
		_draw_oval(_p(0, -0.36, c, r), r * 0.56, r * 0.14, Color("#f4ede0"))
		# 黑糖珍珠
		for pos in [Vector2(-0.22, 0.62), Vector2(0.0, 0.65), Vector2(0.20, 0.60), Vector2(-0.12, 0.46), Vector2(0.12, 0.48), Vector2(0.0, 0.34)]:
			draw_circle(_p(pos.x, pos.y, c, r), r * 0.095, _c(Color("#2a1914")))
			draw_circle(_p(pos.x - 0.03, pos.y - 0.03, c, r), r * 0.03, _c(Color(1, 1, 1, 0.55)))

	func _draw_stinky_tofu(c: Vector2, r: float) -> void:
		# 臭氣綠煙
		_draw_steam(c, r, -0.22, Color("#8ce063"))
		# 兩塊金黃炸豆腐
		draw_rect(Rect2(_p(-0.62, -0.05, c, r), Vector2(r * 0.58, r * 0.52)), _c(Color("#d99a38")))
		draw_rect(Rect2(_p(0.04, 0.08, c, r), Vector2(r * 0.58, r * 0.52)), _c(Color("#c98628")))
		draw_circle(_p(-0.33, 0.18, c, r), r * 0.14, _c(Color("#6b2d18"))) # 蒜泥洞
		draw_circle(_p(0.33, 0.32, c, r), r * 0.14, _c(Color("#6b2d18")))
		# 泡菜點綴
		_draw_oval(_p(-0.08, 0.58, c, r), r * 0.32, r * 0.15, Color("#f2efe4"))
		draw_circle(_p(-0.02, 0.56, c, r), r * 0.07, _c(Color("#e24a33")))

	func _draw_fried_chicken(c: Vector2, r: float, is_salty: bool) -> void:
		# 紙袋
		_draw_poly([Vector2(-0.48, 0.12), Vector2(0.48, 0.12), Vector2(0.40, 0.80), Vector2(-0.40, 0.80)], c, r, Color("#f2e4cc"))
		draw_line(_p(-0.44, 0.32, c, r), _p(0.44, 0.32, c, r), _c(GAJI_RED), maxf(2.0, r * 0.08))
		if is_salty:
			# 鹽酥雞塊 + 九層塔 + 竹籤
			draw_line(_p(0.32, -0.78, c, r), _p(0.08, 0.20, c, r), _c(Color("#e8cfa0")), maxf(2.0, r * 0.06))
			for pos in [Vector2(-0.24, -0.08), Vector2(0.18, -0.14), Vector2(-0.04, -0.34), Vector2(0.24, 0.06), Vector2(-0.18, 0.10)]:
				draw_circle(_p(pos.x, pos.y, c, r), r * 0.22, _c(Color("#c97e2c")))
			_draw_oval(_p(-0.30, -0.26, c, r), r * 0.16, r * 0.09, Color("#2f7d42"))
		else:
			# 巨無霸豪大雞排
			_draw_oval(_p(0.0, -0.18, c, r), r * 0.66, r * 0.50, Color("#cc7c28"))
			_draw_oval(_p(-0.12, -0.22, c, r), r * 0.42, r * 0.30, Color("#df943d"))
			for pos in [Vector2(-0.26, -0.18), Vector2(0.16, -0.28), Vector2(0.02, -0.04), Vector2(0.26, -0.06)]:
				draw_circle(_p(pos.x, pos.y, c, r), r * 0.045, _c(Color("#5c2e14")))

	func _draw_scallion_pancake(c: Vector2, r: float) -> void:
		draw_circle(c, r * 0.74, _c(Color("#dfae57")))
		draw_arc(c, r * 0.52, 0.2, TAU - 0.4, 24, _c(Color("#b57626")), maxf(2.0, r * 0.08), true)
		draw_arc(c, r * 0.28, 0.8, TAU, 18, _c(Color("#b57626")), maxf(2.0, r * 0.07), true)
		for pos in [Vector2(-0.32, -0.20), Vector2(0.28, -0.26), Vector2(-0.10, 0.34), Vector2(0.34, 0.18), Vector2(-0.36, 0.18)]:
			_draw_oval(_p(pos.x, pos.y, c, r), r * 0.12, r * 0.06, Color("#3a9649"))

	func _draw_pig_blood_cake(c: Vector2, r: float) -> void:
		# 竹籤
		draw_line(_p(0, 0.35, c, r), _p(0, 0.88, c, r), _c(Color("#e8cfa0")), maxf(2.5, r * 0.10))
		# 豬血糕梯形
		_draw_poly([Vector2(-0.46, -0.68), Vector2(0.46, -0.68), Vector2(0.36, 0.42), Vector2(-0.36, 0.42)], c, r, Color("#3a2224"))
		# 花生粉與香菜
		_draw_poly([Vector2(-0.44, -0.64), Vector2(0.44, -0.64), Vector2(0.39, 0.05), Vector2(-0.39, 0.05)], c, r, Color("#d49b4b"))
		for pos in [Vector2(-0.18, -0.34), Vector2(0.16, -0.24), Vector2(-0.04, -0.08)]:
			_draw_oval(_p(pos.x, pos.y, c, r), r * 0.13, r * 0.07, Color("#3c9c4a"))

	func _draw_beef_noodle(c: Vector2, r: float) -> void:
		_draw_steam(c, r, -0.35)
		_draw_oval(_p(0, 0.02, c, r), r * 0.74, r * 0.26, Color("#8a3418"))
		# 麵條波紋
		draw_arc(_p(-0.18, 0.02, c, r), r * 0.22, 0.1, PI - 0.1, 14, _c(Color("#f4e2b8")), maxf(2.0, r * 0.07), true)
		draw_arc(_p(0.18, 0.02, c, r), r * 0.22, 0.1, PI - 0.1, 14, _c(Color("#f4e2b8")), maxf(2.0, r * 0.07), true)
		# 牛肉塊與青江菜
		draw_rect(Rect2(_p(-0.38, -0.14, c, r), Vector2(r * 0.30, r * 0.20)), _c(Color("#5c2414")))
		draw_rect(Rect2(_p(0.08, -0.16, c, r), Vector2(r * 0.30, r * 0.20)), _c(Color("#692a17")))
		_draw_oval(_p(-0.02, 0.06, c, r), r * 0.18, r * 0.09, Color("#49a853"))
		# 紅黑拉麵碗
		_draw_poly([Vector2(-0.78, 0.06), Vector2(0.78, 0.06), Vector2(0.52, 0.68), Vector2(-0.52, 0.68)], c, r, Color("#292121"))
		draw_line(_p(-0.70, 0.20, c, r), _p(0.70, 0.20, c, r), _c(GAJI_RED), maxf(2.5, r * 0.09))

	func _draw_clay_pot(c: Vector2, r: float, is_jar: bool) -> void:
		_draw_steam(c, r, -0.44)
		if is_jar:
			# 佛跳牆紅綢甕
			_draw_oval(_p(0, 0.18, c, r), r * 0.64, r * 0.60, Color("#8d3a24"))
			draw_rect(Rect2(_p(-0.42, -0.44, c, r), Vector2(r * 0.84, r * 0.20)), _c(GAJI_RED))
			_draw_oval(_p(0, -0.44, c, r), r * 0.44, r * 0.12, GOLD)
			draw_circle(_p(0, 0.22, c, r), r * 0.20, _c(GOLD))
		else:
			# 薑母鴨炭火砂鍋
			_draw_oval(_p(0, 0.16, c, r), r * 0.72, r * 0.50, Color("#6e3522"))
			_draw_oval(_p(0, -0.12, c, r), r * 0.62, r * 0.22, Color("#c96b24"))
			draw_circle(_p(-0.18, -0.12, c, r), r * 0.12, _c(Color("#e8c068")))
			draw_circle(_p(0.20, -0.10, c, r), r * 0.11, _c(Color("#4ea854")))
			# 底部紅炭火
			_draw_oval(_p(0, 0.70, c, r), r * 0.42, r * 0.12, Color("#ff622e"))

	func _draw_xiaolongbao(c: Vector2, r: float) -> void:
		# 竹蒸籠
		draw_circle(c, r * 0.78, _c(Color("#c49354")))
		draw_circle(c, r * 0.64, _c(Color("#9e703a")))
		# 三顆小籠包
		for pos in [Vector2(0.0, -0.24), Vector2(-0.28, 0.20), Vector2(0.28, 0.20)]:
			draw_circle(_p(pos.x, pos.y, c, r), r * 0.26, _c(Color("#fbf5e8")))
			draw_circle(_p(pos.x, pos.y - 0.04, c, r), r * 0.07, _c(Color("#d9cdb6")))

	func _draw_mango_ice(c: Vector2, r: float, classic_shaved: bool) -> void:
		# 冰山
		_draw_poly([Vector2(-0.62, 0.22), Vector2(0.62, 0.22), Vector2(0.0, -0.68)], c, r, Color("#fff7e2") if classic_shaved else Color("#ffdc5c"))
		if classic_shaved:
			for pos in [Vector2(-0.18, -0.05), Vector2(0.16, 0.04), Vector2(0.0, -0.28), Vector2(-0.06, 0.12)]:
				draw_circle(_p(pos.x, pos.y, c, r), r * 0.11, _c(Color("#9e3828"))) # 紅豆芋圓
		else:
			# 芒果丁 + 冰淇淋球
			for pos in [Vector2(-0.24, 0.0), Vector2(0.18, -0.04), Vector2(-0.04, 0.12), Vector2(0.04, -0.24)]:
				draw_rect(Rect2(_p(pos.x, pos.y, c, r), Vector2(r * 0.20, r * 0.18)), _c(Color("#ff9f1c")))
			draw_circle(_p(0, -0.58, c, r), r * 0.18, _c(Color("#fff3c4")))
		# 玻璃碗
		_draw_poly([Vector2(-0.72, 0.22), Vector2(0.72, 0.22), Vector2(0.46, 0.72), Vector2(-0.46, 0.72)], c, r, Color("#7ec4cf"))

	func _draw_meatball(c: Vector2, r: float) -> void:
		# 彰化肉圓：半透明晶瑩外皮與粉紅米醬
		_draw_oval(_p(0, 0.28, c, r), r * 0.78, r * 0.36, Color("#e8dfd1"))
		_draw_oval(_p(0, 0.05, c, r), r * 0.56, r * 0.42, Color("#f2e6cf"))
		_draw_oval(_p(0, -0.04, c, r), r * 0.40, r * 0.24, Color("#e68a78"))
		draw_circle(_p(-0.14, 0.0, c, r), r * 0.08, _c(Color("#3e9c4c")))

	func _draw_banquet_feast(c: Vector2, r: float) -> void:
		# 辦桌大紅圓桌與滿漢菜餚
		draw_circle(c, r * 0.80, _c(GAJI_RED))
		draw_arc(c, r * 0.72, 0, TAU, 28, _c(GOLD), maxf(2.0, r * 0.07), true)
		for pos in [Vector2(0, -0.36), Vector2(0.36, 0.0), Vector2(0, 0.36), Vector2(-0.36, 0.0)]:
			draw_circle(_p(pos.x, pos.y, c, r), r * 0.22, _c(CREAM))
			draw_circle(_p(pos.x, pos.y, c, r), r * 0.12, _c(Color("#d98a32")))
		draw_circle(c, r * 0.22, _c(GOLD))

	# ═══════════════════ 動物系繪製 ═══════════════════

	func _draw_black_bear(c: Vector2, r: float) -> void:
		# 台灣黑熊：招牌胸前白色 V 字
		draw_circle(_p(-0.44, -0.52, c, r), r * 0.22, _c(Color("#242228")))
		draw_circle(_p(0.44, -0.52, c, r), r * 0.22, _c(Color("#242228")))
		draw_circle(_p(0, -0.10, c, r), r * 0.56, _c(Color("#242228")))
		_draw_oval(_p(0, 0.56, c, r), r * 0.62, r * 0.36, Color("#242228"))
		# 胸前白色大 V
		draw_polyline(PackedVector2Array([_p(-0.28, 0.36, c, r), _p(0.0, 0.68, c, r), _p(0.28, 0.36, c, r)]), _c(Color("#fff9ee")), maxf(3.0, r * 0.14), true)
		# 口鼻與眼神
		_draw_oval(_p(0, 0.04, c, r), r * 0.24, r * 0.17, Color("#a07855"))
		draw_circle(_p(0, -0.02, c, r), r * 0.08, _c(INK))
		draw_circle(_p(-0.22, -0.22, c, r), r * 0.07, _c(Color.WHITE))
		draw_circle(_p(0.22, -0.22, c, r), r * 0.07, _c(Color.WHITE))

	func _draw_formosan_dog(c: Vector2, r: float) -> void:
		# 台灣土狗（歐告）：尖豎雙耳、紅項圈
		_draw_poly([Vector2(-0.52, -0.18), Vector2(-0.62, -0.78), Vector2(-0.14, -0.44)], c, r, Color("#2e2724"))
		_draw_poly([Vector2(0.52, -0.18), Vector2(0.62, -0.78), Vector2(0.14, -0.44)], c, r, Color("#2e2724"))
		draw_circle(_p(0, -0.04, c, r), r * 0.54, _c(Color("#382f2b")))
		_draw_oval(_p(0, 0.18, c, r), r * 0.26, r * 0.20, Color("#594b44"))
		draw_circle(_p(0, 0.10, c, r), r * 0.09, _c(INK))
		draw_circle(_p(-0.20, -0.14, c, r), r * 0.07, _c(GOLD))
		draw_circle(_p(0.20, -0.14, c, r), r * 0.07, _c(GOLD))
		draw_line(_p(-0.42, 0.54, c, r), _p(0.42, 0.54, c, r), _c(GAJI_RED), maxf(3.0, r * 0.14))
		draw_circle(_p(0, 0.62, c, r), r * 0.11, _c(GOLD))

	func _draw_macaque(c: Vector2, r: float) -> void:
		draw_circle(_p(-0.56, -0.06, c, r), r * 0.20, _c(Color("#a67c52")))
		draw_circle(_p(0.56, -0.06, c, r), r * 0.20, _c(Color("#a67c52")))
		draw_circle(_p(0, -0.04, c, r), r * 0.58, _c(Color("#6b5344")))
		_draw_oval(_p(0, 0.06, c, r), r * 0.44, r * 0.36, Color("#e8b698"))
		draw_circle(_p(-0.18, -0.08, c, r), r * 0.07, _c(INK))
		draw_circle(_p(0.18, -0.08, c, r), r * 0.07, _c(INK))
		draw_arc(_p(0, 0.18, c, r), r * 0.16, 0.2, PI - 0.2, 12, _c(INK), maxf(2.0, r * 0.06))

	func _draw_blue_magpie(c: Vector2, r: float) -> void:
		# 台灣藍鵲：豔藍身羽、紅嘴、黑白長尾
		_draw_poly([Vector2(0.18, 0.16), Vector2(0.84, 0.72), Vector2(0.64, 0.80), Vector2(0.05, 0.32)], c, r, Color("#2474c4"))
		draw_line(_p(0.50, 0.48, c, r), _p(0.78, 0.74, c, r), _c(Color.WHITE), maxf(2.0, r * 0.08))
		_draw_oval(_p(-0.04, 0.12, c, r), r * 0.46, r * 0.32, Color("#2474c4"))
		draw_circle(_p(-0.28, -0.26, c, r), r * 0.28, _c(Color("#1f1d24")))
		_draw_poly([Vector2(-0.52, -0.32), Vector2(-0.84, -0.22), Vector2(-0.52, -0.14)], c, r, GAJI_RED)
		draw_circle(_p(-0.34, -0.28, c, r), r * 0.07, _c(GOLD))

	func _draw_cat(c: Vector2, r: float, is_orange: bool) -> void:
		var body_col := Color("#e89238") if is_orange else Color("#c9a268")
		_draw_poly([Vector2(-0.48, -0.16), Vector2(-0.54, -0.72), Vector2(-0.12, -0.44)], c, r, body_col)
		_draw_poly([Vector2(0.48, -0.16), Vector2(0.54, -0.72), Vector2(0.12, -0.44)], c, r, body_col)
		draw_circle(_p(0, 0.02, c, r), r * 0.54, _c(body_col))
		if not is_orange:
			# 石虎臉上招牌白色額紋
			draw_line(_p(-0.14, -0.42, c, r), _p(-0.12, -0.06, c, r), _c(Color.WHITE), maxf(2.0, r * 0.09))
			draw_line(_p(0.14, -0.42, c, r), _p(0.12, -0.06, c, r), _c(Color.WHITE), maxf(2.0, r * 0.09))
		else:
			draw_line(_p(0, -0.46, c, r), _p(0, -0.24, c, r), _c(Color("#b55c18")), maxf(2.0, r * 0.08))
		draw_circle(_p(-0.20, -0.02, c, r), r * 0.08, _c(Color("#2d7d46")))
		draw_circle(_p(0.20, -0.02, c, r), r * 0.08, _c(Color("#2d7d46")))
		_draw_poly([Vector2(-0.08, 0.14), Vector2(0.08, 0.14), Vector2(0, 0.22)], c, r, Color("#d96a6a"))

	func _draw_pangolin(c: Vector2, r: float) -> void:
		# 穿山甲捲甲鱗片球
		draw_circle(_p(0, 0.05, c, r), r * 0.66, _c(Color("#8c6239")))
		for rad in [0.48, 0.28]:
			draw_arc(_p(0, 0.05, c, r), r * rad, -2.5, 1.8, 16, _c(Color("#54381e")), maxf(2.0, r * 0.08))
		_draw_poly([Vector2(0.32, 0.24), Vector2(0.76, 0.42), Vector2(0.36, 0.50)], c, r, Color("#c49a6c"))
		draw_circle(_p(0.46, 0.34, c, r), r * 0.06, _c(INK))

	func _draw_sika_deer(c: Vector2, r: float) -> void:
		# 梅花鹿角
		draw_line(_p(-0.20, -0.34, c, r), _p(-0.46, -0.82, c, r), _c(Color("#d9c298")), maxf(2.0, r * 0.08))
		draw_line(_p(-0.34, -0.58, c, r), _p(-0.14, -0.72, c, r), _c(Color("#d9c298")), maxf(2.0, r * 0.07))
		draw_line(_p(0.20, -0.34, c, r), _p(0.46, -0.82, c, r), _c(Color("#d9c298")), maxf(2.0, r * 0.08))
		draw_line(_p(0.34, -0.58, c, r), _p(0.14, -0.72, c, r), _c(Color("#d9c298")), maxf(2.0, r * 0.07))
		_draw_oval(_p(0, 0.08, c, r), r * 0.44, r * 0.50, Color("#c9894b"))
		draw_circle(_p(-0.18, -0.02, c, r), r * 0.07, _c(INK))
		draw_circle(_p(0.18, -0.02, c, r), r * 0.07, _c(INK))
		draw_circle(_p(0, 0.34, c, r), r * 0.11, _c(INK))
		# 梅花斑點
		draw_circle(_p(-0.22, 0.26, c, r), r * 0.05, _c(CREAM))
		draw_circle(_p(0.22, 0.26, c, r), r * 0.05, _c(CREAM))

	func _draw_tree_frog(c: Vector2, r: float) -> void:
		draw_circle(_p(-0.34, -0.32, c, r), r * 0.22, _c(Color("#4cb848")))
		draw_circle(_p(0.34, -0.32, c, r), r * 0.22, _c(Color("#4cb848")))
		_draw_oval(_p(0, 0.10, c, r), r * 0.64, r * 0.48, Color("#4cb848"))
		_draw_oval(_p(0, 0.28, c, r), r * 0.44, r * 0.24, Color("#d8f09c"))
		draw_circle(_p(-0.34, -0.32, c, r), r * 0.12, _c(GOLD))
		draw_circle(_p(0.34, -0.32, c, r), r * 0.12, _c(GOLD))
		draw_circle(_p(-0.34, -0.32, c, r), r * 0.06, _c(INK))
		draw_circle(_p(0.34, -0.32, c, r), r * 0.06, _c(INK))

	func _draw_salmon(c: Vector2, r: float) -> void:
		# 櫻花鉤吻鮭
		_draw_poly([Vector2(0.42, 0), Vector2(0.84, -0.34), Vector2(0.84, 0.34)], c, r, Color("#5682a3"))
		_draw_oval(_p(-0.08, 0, c, r), r * 0.66, r * 0.32, Color("#6f9ec2"))
		_draw_oval(_p(-0.10, 0.12, c, r), r * 0.56, r * 0.15, Color("#e88c8c"))
		for sx in [-0.20, 0.02, 0.22]:
			_draw_oval(_p(sx, -0.02, c, r), r * 0.07, r * 0.14, Color("#2f4a66"))
		draw_circle(_p(-0.48, -0.06, c, r), r * 0.07, _c(INK))

	func _draw_sea_turtle(c: Vector2, r: float) -> void:
		_draw_oval(_p(-0.56, -0.26, c, r), r * 0.24, r * 0.13, Color("#4b9c64"))
		_draw_oval(_p(0.56, -0.26, c, r), r * 0.24, r * 0.13, Color("#4b9c64"))
		_draw_oval(_p(-0.44, 0.46, c, r), r * 0.16, r * 0.11, Color("#4b9c64"))
		_draw_oval(_p(0.44, 0.46, c, r), r * 0.16, r * 0.11, Color("#4b9c64"))
		draw_circle(_p(0, -0.58, c, r), r * 0.20, _c(Color("#5eb878")))
		_draw_oval(_p(0, 0.06, c, r), r * 0.52, r * 0.56, Color("#2d6e43"))
		_draw_oval(_p(0, 0.06, c, r), r * 0.30, r * 0.34, Color("#4ea067"))

	func _draw_fiddler_crab(c: Vector2, r: float) -> void:
		_draw_oval(_p(0.05, 0.14, c, r), r * 0.46, r * 0.32, Color("#d9483b"))
		# 超大隻招牌白螯
		_draw_oval(_p(-0.46, -0.18, c, r), r * 0.38, r * 0.28, Color("#f5efe2"))
		draw_line(_p(-0.78, -0.18, c, r), _p(-0.34, -0.18, c, r), _c(Color("#8c3026")), maxf(2.0, r * 0.07))
		draw_circle(_p(-0.10, -0.26, c, r), r * 0.08, _c(INK))
		draw_circle(_p(0.20, -0.26, c, r), r * 0.08, _c(INK))

	func _draw_masked_civet(c: Vector2, r: float) -> void:
		# 白鼻心
		draw_circle(_p(0, 0.02, c, r), r * 0.54, _c(Color("#4a3b34")))
		_draw_poly([Vector2(-0.12, -0.48), Vector2(0.12, -0.48), Vector2(0.08, 0.38), Vector2(-0.08, 0.38)], c, r, Color("#fbf7ef"))
		draw_circle(_p(-0.24, -0.02, c, r), r * 0.08, _c(GOLD))
		draw_circle(_p(0.24, -0.02, c, r), r * 0.08, _c(GOLD))
		draw_circle(_p(0, 0.38, c, r), r * 0.09, _c(INK))

	func _draw_pheasant(c: Vector2, r: float, feather_only: bool) -> void:
		if feather_only:
			draw_line(_p(-0.55, 0.65, c, r), _p(0.55, -0.65, c, r), _c(CREAM), maxf(2.5, r * 0.09))
			_draw_oval(_p(0.08, -0.08, c, r), r * 0.52, r * 0.22, Color("#24529e"))
			draw_circle(_p(0.22, -0.22, c, r), r * 0.14, _c(GOLD))
			return
		# 帝雉：千元鈔神鳥
		_draw_poly([Vector2(0.15, 0.15), Vector2(0.86, 0.66), Vector2(0.72, 0.78), Vector2(0.05, 0.30)], c, r, Color("#1f3b73"))
		_draw_oval(_p(-0.06, 0.12, c, r), r * 0.48, r * 0.32, Color("#24458a"))
		draw_circle(_p(-0.34, -0.26, c, r), r * 0.24, _c(Color("#1f3b73")))
		_draw_oval(_p(-0.38, -0.28, c, r), r * 0.13, r * 0.09, GAJI_RED)
		_draw_poly([Vector2(-0.56, -0.28), Vector2(-0.80, -0.18), Vector2(-0.54, -0.16)], c, r, GOLD)

	func _draw_swallowtail(c: Vector2, r: float) -> void:
		# 寬尾鳳蝶
		_draw_oval(_p(-0.42, -0.20, c, r), r * 0.42, r * 0.34, Color("#221e26"))
		_draw_oval(_p(0.42, -0.20, c, r), r * 0.42, r * 0.34, Color("#221e26"))
		_draw_oval(_p(-0.32, 0.34, c, r), r * 0.28, r * 0.36, Color("#221e26"))
		_draw_oval(_p(0.32, 0.34, c, r), r * 0.28, r * 0.36, Color("#221e26"))
		draw_circle(_p(-0.42, -0.18, c, r), r * 0.16, _c(Color("#f7f2e4")))
		draw_circle(_p(0.42, -0.18, c, r), r * 0.16, _c(Color("#f7f2e4")))
		draw_circle(_p(-0.34, 0.40, c, r), r * 0.11, _c(GAJI_RED))
		draw_circle(_p(0.34, 0.40, c, r), r * 0.11, _c(GAJI_RED))
		_draw_oval(c, r * 0.10, r * 0.48, Color("#3a3240"))

	# ═══════════════════ 植物系繪製 ═══════════════════

	func _draw_tree(c: Vector2, r: float, is_acacia: bool) -> void:
		draw_rect(Rect2(_p(-0.14, 0.16, c, r), Vector2(r * 0.28, r * 0.64)), _c(Color("#6b4428")))
		if not is_acacia:
			# 榕樹氣根
			draw_line(_p(-0.38, 0.04, c, r), _p(-0.42, 0.66, c, r), _c(Color("#8c623e")), maxf(1.5, r * 0.06))
			draw_line(_p(0.36, 0.04, c, r), _p(0.40, 0.62, c, r), _c(Color("#8c623e")), maxf(1.5, r * 0.06))
		var leaf_col := Color("#4ea84f") if is_acacia else GAJI_GREEN
		draw_circle(_p(0, -0.26, c, r), r * 0.46, _c(leaf_col))
		draw_circle(_p(-0.38, -0.06, c, r), r * 0.36, _c(leaf_col.darkened(0.08)))
		draw_circle(_p(0.38, -0.06, c, r), r * 0.36, _c(leaf_col.lightened(0.08)))
		if is_acacia:
			for pos in [Vector2(-0.26, -0.32), Vector2(0.18, -0.20), Vector2(0.0, -0.44)]:
				draw_circle(_p(pos.x, pos.y, c, r), r * 0.10, _c(GOLD))

	func _draw_conifer(c: Vector2, r: float, is_cedar: bool) -> void:
		draw_rect(Rect2(_p(-0.12, 0.44, c, r), Vector2(r * 0.24, r * 0.38)), _c(Color("#6b3e24")))
		var col := Color("#236b4a") if is_cedar else Color("#2d7d46")
		_draw_poly([Vector2(0, -0.82), Vector2(0.42, -0.22), Vector2(-0.42, -0.22)], c, r, col.lightened(0.1))
		_draw_poly([Vector2(0, -0.46), Vector2(0.56, 0.14), Vector2(-0.56, 0.14)], c, r, col)
		_draw_poly([Vector2(0, -0.10), Vector2(0.68, 0.48), Vector2(-0.68, 0.48)], c, r, col.darkened(0.1))

	func _draw_bamboo(c: Vector2, r: float) -> void:
		for bx in [-0.26, 0.16]:
			draw_rect(Rect2(_p(bx, -0.76, c, r), Vector2(r * 0.18, r * 1.52)), _c(Color("#4ca65a")))
			for ny in [-0.30, 0.18]:
				draw_line(_p(bx - 0.04, ny, c, r), _p(bx + 0.22, ny, c, r), _c(Color("#d8f0a8")), maxf(2.0, r * 0.07))
		_draw_oval(_p(-0.48, -0.34, c, r), r * 0.24, r * 0.09, Color("#68c46a"))
		_draw_oval(_p(0.52, -0.10, c, r), r * 0.24, r * 0.09, Color("#68c46a"))

	func _draw_thorny_leaf(c: Vector2, r: float, is_prickly: bool) -> void:
		var base := Color("#6a9e3a") if is_prickly else Color("#3c8c4a")
		_draw_poly([Vector2(0, -0.78), Vector2(0.54, -0.10), Vector2(0.36, 0.56), Vector2(0, 0.72), Vector2(-0.36, 0.56), Vector2(-0.54, -0.10)], c, r, base)
		draw_line(_p(0, -0.62, c, r), _p(0, 0.78, c, r), _c(Color("#b6e896")), maxf(2.0, r * 0.07))
		# 刺與毒滴
		for pos in [Vector2(-0.56, -0.26), Vector2(0.56, -0.26), Vector2(-0.46, 0.28), Vector2(0.46, 0.28)]:
			draw_circle(_p(pos.x, pos.y, c, r), r * 0.11, _c(Color("#b652e0") if not is_prickly else GAJI_RED))

	func _draw_broad_leaf(c: Vector2, r: float, kind: String) -> void:
		var col := Color("#3d9e52")
		if kind == "giant_taro":
			col = Color("#2a8244")
		elif kind == "shell_ginger":
			col = Color("#4da356")
		_draw_oval(_p(0, -0.02, c, r), r * 0.54, r * 0.68, col)
		draw_line(_p(0, -0.58, c, r), _p(0, 0.78, c, r), _c(Color("#a8e6a3")), maxf(2.0, r * 0.07))
		if kind == "shell_ginger":
			draw_circle(_p(0.26, -0.26, c, r), r * 0.15, _c(Color("#ff99aa")))
			draw_circle(_p(0.18, -0.06, c, r), r * 0.12, _c(Color("#fff2f5")))

	func _draw_betel_nut(c: Vector2, r: float) -> void:
		# 檳榔雙果與荖葉
		_draw_oval(_p(0.22, 0.12, c, r), r * 0.46, r * 0.56, Color("#2d7d46"))
		_draw_oval(_p(-0.20, 0.05, c, r), r * 0.26, r * 0.44, Color("#6ab84d"))
		_draw_oval(_p(0.14, 0.20, c, r), r * 0.24, r * 0.40, Color("#7cc957"))

	func _draw_flower(c: Vector2, r: float, kind: String) -> void:
		var petal := Color("#fffaf0")
		var center := GOLD
		if kind == "orchid":
			petal = Color("#f078b8")
		elif kind == "azalea":
			petal = Color("#e84874")
		for i in range(5):
			var a := -PI * 0.5 + TAU * float(i) / 5.0
			draw_circle(c + Vector2(cos(a), sin(a)) * (r * 0.42), r * 0.28, _c(petal))
		draw_circle(c, r * 0.22, _c(center))

	func _draw_aiyu_jelly(c: Vector2, r: float) -> void:
		# 檸檬愛玉冰
		_draw_poly([Vector2(-0.68, -0.05), Vector2(0.68, -0.05), Vector2(0.46, 0.68), Vector2(-0.46, 0.68)], c, r, Color("#b8e4f0"))
		draw_rect(Rect2(_p(-0.40, -0.18, c, r), Vector2(r * 0.34, r * 0.30)), _c(Color("#f2c84b")))
		draw_rect(Rect2(_p(0.02, -0.10, c, r), Vector2(r * 0.34, r * 0.30)), _c(Color("#e8b63a")))
		draw_circle(_p(0.32, -0.30, c, r), r * 0.24, _c(Color("#76c947")))
		draw_circle(_p(0.32, -0.30, c, r), r * 0.16, _c(Color("#e8f7b8")))

	# ═══════════════════ 生活用品與遺物繪製 ═══════════════════

	func _draw_gaji_bag(c: Vector2, r: float) -> void:
		# 提把
		draw_arc(_p(0, -0.34, c, r), r * 0.34, PI, TAU, 16, _c(GAJI_RED), maxf(3.0, r * 0.11), true)
		# 袋身三色條紋（紅、綠、藍）
		var bx := c.x - r * 0.72
		var by := c.y - r * 0.34
		var bw := r * 1.44
		var bh := r * 1.08
		draw_rect(Rect2(bx, by, bw, bh * 0.34), _c(GAJI_RED))
		draw_rect(Rect2(bx, by + bh * 0.34, bw, bh * 0.33), _c(GAJI_GREEN))
		draw_rect(Rect2(bx, by + bh * 0.67, bw, bh * 0.33), _c(GAJI_BLUE))
		# 編織格線
		for gx in [-0.45, -0.15, 0.15, 0.45]:
			draw_line(_p(gx, -0.34, c, r), _p(gx, 0.74, c, r), _c(Color(1, 1, 1, 0.25)), maxf(1.0, r * 0.04))
		draw_rect(Rect2(bx, by, bw, bh), _c(CREAM), false, maxf(1.5, r * 0.06))

	func _draw_slipper(c: Vector2, r: float) -> void:
		# 台灣國寶藍白拖
		_draw_oval(_p(0, 0.02, c, r), r * 0.44, r * 0.78, Color("#f7f9fc"))
		_draw_oval(_p(0, 0.02, c, r), r * 0.34, r * 0.64, Color("#2471c4"))
		_draw_poly([Vector2(-0.42, -0.26), Vector2(0.42, -0.26), Vector2(0.36, 0.16), Vector2(-0.36, 0.16)], c, r, Color("#f7f9fc"))
		draw_line(_p(-0.38, -0.06, c, r), _p(0.38, -0.06, c, r), _c(Color("#2471c4")), maxf(2.0, r * 0.10))

	func _draw_red_stool(c: Vector2, r: float) -> void:
		# 紅色塑膠椅
		_draw_poly([Vector2(-0.56, -0.46), Vector2(0.56, -0.46), Vector2(0.68, 0.72), Vector2(0.44, 0.72), Vector2(0.36, -0.16), Vector2(-0.36, -0.16), Vector2(-0.44, 0.72), Vector2(-0.68, 0.72)], c, r, GAJI_RED)
		_draw_oval(_p(0, -0.46, c, r), r * 0.56, r * 0.16, Color("#e0524f"))
		draw_circle(_p(0, -0.46, c, r), r * 0.11, _c(INK))

	func _draw_bottle(c: Vector2, r: float, is_green_oil: bool) -> void:
		var body_col := Color("#2ea658") if is_green_oil else Color("#3c8c78")
		draw_rect(Rect2(_p(-0.16, -0.76, c, r), Vector2(r * 0.32, r * 0.22)), _c(CREAM if is_green_oil else GOLD))
		draw_rect(Rect2(_p(-0.42, -0.48, c, r), Vector2(r * 0.84, r * 1.24)), _c(body_col))
		draw_rect(Rect2(_p(-0.30, -0.18, c, r), Vector2(r * 0.60, r * 0.56)), _c(CREAM))
		draw_circle(_p(0, 0.10, c, r), r * 0.16, _c(GAJI_RED if not is_green_oil else GAJI_GREEN))

	func _draw_mosquito_coil(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array()
		for i in range(48):
			var t := float(i) / 47.0
			var a := t * TAU * 2.6
			var rad := t * r * 0.78
			pts.append(c + Vector2(cos(a) * rad, sin(a) * rad))
		draw_polyline(pts, _c(Color("#2e7d46")), maxf(3.0, r * 0.12), true)
		var tip := pts[pts.size() - 1]
		draw_circle(tip, r * 0.12, _c(Color("#ff5c2b")))

	func _draw_card_object(c: Vector2, r: float, kind: String) -> void:
		if kind == "easycard":
			draw_rect(Rect2(_p(-0.74, -0.46, c, r), Vector2(r * 1.48, r * 0.92)), _c(Color("#f7f4eb")))
			draw_circle(_p(-0.32, -0.02, c, r), r * 0.22, _c(GAJI_RED))
			draw_circle(_p(-0.08, 0.08, c, r), r * 0.22, _c(GAJI_GREEN))
			draw_circle(_p(0.16, -0.04, c, r), r * 0.22, _c(GAJI_BLUE))
			draw_circle(_p(0.42, 0.06, c, r), r * 0.18, _c(GOLD))
		elif kind == "almanac":
			# 農民曆
			draw_rect(Rect2(_p(-0.54, -0.72, c, r), Vector2(r * 1.08, r * 1.44)), _c(GAJI_RED))
			draw_rect(Rect2(_p(-0.42, -0.58, c, r), Vector2(r * 0.84, r * 1.16)), _c(GOLD), false, maxf(2.0, r * 0.07))
			draw_rect(Rect2(_p(-0.22, -0.44, c, r), Vector2(r * 0.44, r * 0.88)), _c(CREAM))
		else:
			# 泛黃老照片
			draw_rect(Rect2(_p(-0.62, -0.54, c, r), Vector2(r * 1.24, r * 1.12)), _c(Color("#f2e6cf")))
			draw_rect(Rect2(_p(-0.50, -0.42, c, r), Vector2(r * 1.00, r * 0.72)), _c(Color("#9e7d5a")))
			draw_circle(_p(-0.18, -0.14, c, r), r * 0.14, _c(Color("#5c442e")))
			draw_circle(_p(0.18, -0.10, c, r), r * 0.12, _c(Color("#5c442e")))

	func _draw_plastic_bag(c: Vector2, r: float) -> void:
		# 紅白條紋菜市場塑膠袋
		_draw_poly([Vector2(-0.56, -0.34), Vector2(-0.34, -0.78), Vector2(-0.16, -0.78), Vector2(-0.20, -0.34), Vector2(0.20, -0.34), Vector2(0.16, -0.78), Vector2(0.34, -0.78), Vector2(0.56, -0.34), Vector2(0.60, 0.76), Vector2(-0.60, 0.76)], c, r, Color("#fbf7f2"))
		for sx in [-0.36, 0.0, 0.36]:
			draw_line(_p(sx, -0.30, c, r), _p(sx, 0.74, c, r), _c(GAJI_RED), maxf(3.0, r * 0.13))

	func _draw_electric_fan(c: Vector2, r: float) -> void:
		draw_rect(Rect2(_p(-0.32, 0.62, c, r), Vector2(r * 0.64, r * 0.18)), _c(Color("#5d7d8c")))
		draw_line(_p(0, 0.36, c, r), _p(0, 0.64, c, r), _c(Color("#7fa2b2")), maxf(3.0, r * 0.12))
		draw_circle(_p(0, -0.14, c, r), r * 0.58, _c(Color("#dcebf2")))
		for i in range(3):
			var a := -PI * 0.5 + TAU * float(i) / 3.0
			_draw_oval(_p(0, -0.14, c, r) + Vector2(cos(a), sin(a)) * (r * 0.24), r * 0.16, r * 0.22, Color("#3a8ac4"))
		draw_circle(_p(0, -0.14, c, r), r * 0.14, _c(Color("#2a5d87")))
		draw_arc(_p(0, -0.14, c, r), r * 0.58, 0, TAU, 24, _c(Color("#476270")), maxf(2.0, r * 0.07))

	func _draw_rice_cooker(c: Vector2, r: float) -> void:
		# 經典紅色大同電鍋
		draw_rect(Rect2(_p(-0.64, -0.16, c, r), Vector2(r * 1.28, r * 0.84)), _c(GAJI_RED))
		_draw_oval(_p(0, -0.18, c, r), r * 0.64, r * 0.28, Color("#d4dde6"))
		draw_circle(_p(0, -0.46, c, r), r * 0.14, _c(INK))
		draw_rect(Rect2(_p(-0.18, 0.18, c, r), Vector2(r * 0.36, r * 0.22)), _c(Color("#e8e0d2")))
		draw_circle(_p(0.36, 0.30, c, r), r * 0.08, _c(Color("#ff9d2e"))) # 保溫亮燈

	func _draw_kuai_kuai(c: Vector2, r: float) -> void:
		# 機台守護神：綠色乖乖
		draw_rect(Rect2(_p(-0.56, -0.74, c, r), Vector2(r * 1.12, r * 1.48)), _c(Color("#2ca348")))
		draw_rect(Rect2(_p(-0.56, -0.74, c, r), Vector2(r * 1.12, r * 0.18)), _c(GOLD))
		draw_rect(Rect2(_p(-0.56, 0.56, c, r), Vector2(r * 1.12, r * 0.18)), _c(GOLD))
		draw_circle(_p(0, 0.0, c, r), r * 0.34, _c(CREAM))
		draw_circle(_p(-0.12, -0.04, c, r), r * 0.06, _c(INK))
		draw_circle(_p(0.12, -0.04, c, r), r * 0.06, _c(INK))
		draw_arc(_p(0, 0.08, c, r), r * 0.14, 0.1, PI - 0.1, 10, _c(GAJI_RED), maxf(2.0, r * 0.07))

	func _draw_abacus(c: Vector2, r: float) -> void:
		draw_rect(Rect2(_p(-0.74, -0.50, c, r), Vector2(r * 1.48, r * 1.00)), _c(Color("#5c361d")), false, maxf(3.0, r * 0.12))
		draw_line(_p(-0.72, -0.14, c, r), _p(0.72, -0.14, c, r), _c(Color("#5c361d")), maxf(2.5, r * 0.09))
		for bx in [-0.42, 0.0, 0.42]:
			draw_line(_p(bx, -0.48, c, r), _p(bx, 0.48, c, r), _c(Color("#a67c52")), maxf(1.5, r * 0.05))
			_draw_oval(_p(bx, -0.32, c, r), r * 0.13, r * 0.09, GOLD)
			_draw_oval(_p(bx, 0.08, c, r), r * 0.13, r * 0.09, Color("#c96b28"))
			_draw_oval(_p(bx, 0.28, c, r), r * 0.13, r * 0.09, Color("#c96b28"))

	func _draw_beer_glass(c: Vector2, r: float) -> void:
		# 台啤 143ml 熱炒玻璃杯
		_draw_poly([Vector2(-0.46, -0.54), Vector2(0.46, -0.54), Vector2(0.36, 0.74), Vector2(-0.36, 0.74)], c, r, Color("#f2b629"))
		draw_rect(Rect2(_p(-0.46, -0.58, c, r), Vector2(r * 0.92, r * 0.26)), _c(Color("#fffdf5")))
		draw_circle(_p(-0.18, -0.60, c, r), r * 0.14, _c(Color("#fffdf5")))
		draw_circle(_p(0.18, -0.58, c, r), r * 0.15, _c(Color("#fffdf5")))

	func _draw_fanny_pack(c: Vector2, r: float) -> void:
		# 市場阿嬤霹靂腰包
		draw_line(_p(-0.82, -0.06, c, r), _p(0.82, -0.06, c, r), _c(Color("#2a262e")), maxf(3.0, r * 0.14))
		_draw_oval(_p(0, 0.08, c, r), r * 0.62, r * 0.36, Color("#3a3242"))
		draw_line(_p(-0.42, -0.02, c, r), _p(0.42, -0.02, c, r), _c(GOLD), maxf(2.0, r * 0.08))

	func _draw_tiffin_box(c: Vector2, r: float, is_sewing: bool) -> void:
		if is_sewing:
			# 喜餅鐵盒針線盒
			draw_circle(c, r * 0.72, _c(Color("#285c99")))
			draw_arc(c, r * 0.56, 0, TAU, 24, _c(GOLD), maxf(2.0, r * 0.07))
			draw_circle(_p(-0.16, 0.04, c, r), r * 0.18, _c(GAJI_RED))
			draw_line(_p(0.10, -0.34, c, r), _p(0.34, 0.34, c, r), _c(Color("#e6eef5")), maxf(2.0, r * 0.07))
		else:
			# 不鏽鋼圓便當盒
			draw_arc(_p(0, -0.30, c, r), r * 0.54, PI, TAU, 16, _c(Color("#9eb2bd")), maxf(2.5, r * 0.08))
			draw_rect(Rect2(_p(-0.52, -0.24, c, r), Vector2(r * 1.04, r * 0.86)), _c(Color("#c4d2db")))
			draw_line(_p(-0.52, 0.06, c, r), _p(0.52, 0.06, c, r), _c(Color("#6f8491")), maxf(2.0, r * 0.07))
			draw_line(_p(-0.52, 0.36, c, r), _p(0.52, 0.36, c, r), _c(Color("#6f8491")), maxf(2.0, r * 0.07))

	func _draw_tea_vessel(c: Vector2, r: float, is_kettle: bool) -> void:
		if is_kettle:
			draw_arc(_p(0, -0.32, c, r), r * 0.44, PI, TAU, 16, _c(Color("#593a24")), maxf(3.0, r * 0.09))
			draw_line(_p(0.42, 0.08, c, r), _p(0.76, -0.18, c, r), _c(Color("#c47a44")), maxf(3.0, r * 0.14))
			_draw_oval(_p(-0.04, 0.18, c, r), r * 0.56, r * 0.44, Color("#c47a44"))
			_draw_oval(_p(-0.04, -0.22, c, r), r * 0.30, r * 0.10, Color("#8c4f24"))
		else:
			_draw_steam(c, r, -0.28)
			_draw_poly([Vector2(-0.54, -0.16), Vector2(0.54, -0.16), Vector2(0.36, 0.62), Vector2(-0.36, 0.62)], c, r, Color("#efe5d0"))
			_draw_oval(_p(0, -0.16, c, r), r * 0.54, r * 0.14, Color("#73a845"))

	func _draw_amulet(c: Vector2, r: float) -> void:
		# 廟口紅布平安符
		draw_line(_p(0, -0.82, c, r), _p(0, -0.44, c, r), _c(GOLD), maxf(2.5, r * 0.09))
		_draw_poly([Vector2(-0.46, -0.48), Vector2(0.46, -0.48), Vector2(0.56, 0.52), Vector2(0, 0.78), Vector2(-0.56, 0.52)], c, r, GAJI_RED)
		draw_rect(Rect2(_p(-0.26, -0.24, c, r), Vector2(r * 0.52, r * 0.56)), _c(GOLD), false, maxf(2.0, r * 0.08))
		draw_circle(_p(0, 0.04, c, r), r * 0.12, _c(GOLD))

	func _draw_straw_hat(c: Vector2, r: float) -> void:
		# 斗笠
		_draw_poly([Vector2(0, -0.46), Vector2(0.84, 0.42), Vector2(-0.84, 0.42)], c, r, Color("#dfb869"))
		draw_line(_p(-0.78, 0.42, c, r), _p(0.78, 0.42, c, r), _c(Color("#9e7232")), maxf(2.5, r * 0.08))
		draw_line(_p(0, -0.46, c, r), _p(0, 0.42, c, r), _c(Color("#b5893e")), maxf(1.5, r * 0.05))

	func _draw_piggy_bank(c: Vector2, r: float) -> void:
		# 紅色透明小豬撲滿
		_draw_oval(_p(0, 0.08, c, r), r * 0.64, r * 0.48, Color("#e85668"))
		_draw_oval(_p(-0.62, 0.08, c, r), r * 0.16, r * 0.22, Color("#f28594"))
		draw_line(_p(-0.18, -0.34, c, r), _p(0.18, -0.34, c, r), _c(INK), maxf(2.5, r * 0.10))
		draw_circle(_p(0, -0.58, c, r), r * 0.16, _c(GOLD))
		draw_circle(_p(-0.34, -0.06, c, r), r * 0.07, _c(INK))

	func _draw_candy_jar(c: Vector2, r: float) -> void:
		draw_rect(Rect2(_p(-0.36, -0.74, c, r), Vector2(r * 0.72, r * 0.22)), _c(GAJI_RED))
		draw_rect(Rect2(_p(-0.54, -0.50, c, r), Vector2(r * 1.08, r * 1.24)), _c(Color("#d4eef5")))
		for pair in [[Vector2(-0.22, 0.34), GAJI_RED], [Vector2(0.18, 0.38), GOLD], [Vector2(0.0, 0.08), GAJI_GREEN], [Vector2(-0.20, -0.14), Color("#e874a8")], [Vector2(0.22, -0.12), GAJI_BLUE]]:
			draw_circle(_p(pair[0].x, pair[0].y, c, r), r * 0.17, _c(pair[1]))

	func _draw_hairpin(c: Vector2, r: float) -> void:
		draw_line(_p(-0.66, 0.66, c, r), _p(0.52, -0.52, c, r), _c(Color("#d4a442")), maxf(3.0, r * 0.11))
		draw_circle(_p(0.46, -0.46, c, r), r * 0.24, _c(Color("#4ca878"))) # 翡翠玉珠
		draw_circle(_p(0.40, -0.52, c, r), r * 0.08, _c(Color("#d4ffe8")))

	# ═══════════════════ 敵人、魔王與渡口繪製 ═══════════════════

	func _draw_cockroach(c: Vector2, r: float) -> void:
		draw_line(_p(-0.14, -0.34, c, r), _p(-0.62, -0.82, c, r), _c(Color("#542d1a")), maxf(1.5, r * 0.06))
		draw_line(_p(0.14, -0.34, c, r), _p(0.62, -0.82, c, r), _c(Color("#542d1a")), maxf(1.5, r * 0.06))
		for ly in [-0.14, 0.12, 0.38]:
			draw_line(_p(-0.36, ly, c, r), _p(-0.74, ly + 0.16, c, r), _c(Color("#4a2514")), maxf(2.0, r * 0.07))
			draw_line(_p(0.36, ly, c, r), _p(0.74, ly + 0.16, c, r), _c(Color("#4a2514")), maxf(2.0, r * 0.07))
		_draw_oval(_p(0, 0.12, c, r), r * 0.42, r * 0.62, Color("#733b1d"))
		draw_circle(_p(0, -0.38, c, r), r * 0.20, _c(Color("#4f2612")))

	func _draw_mosquito(c: Vector2, r: float) -> void:
		_draw_oval(_p(-0.38, -0.22, c, r), r * 0.38, r * 0.14, Color(0.85, 0.92, 0.96, 0.7))
		_draw_oval(_p(0.38, -0.22, c, r), r * 0.38, r * 0.14, Color(0.85, 0.92, 0.96, 0.7))
		draw_line(_p(0, 0.36, c, r), _p(0, 0.86, c, r), _c(Color("#d9dce0")), maxf(2.0, r * 0.06))
		_draw_oval(_p(0, 0.02, c, r), r * 0.16, r * 0.42, Color("#302c36"))
		draw_circle(_p(0, -0.24, c, r), r * 0.16, _c(GAJI_RED))

	func _draw_phone_ghost(c: Vector2, r: float) -> void:
		draw_rect(Rect2(_p(-0.46, -0.74, c, r), Vector2(r * 0.92, r * 1.48)), _c(Color("#252836")))
		draw_rect(Rect2(_p(-0.38, -0.58, c, r), Vector2(r * 0.76, r * 1.16)), _c(Color("#5eb8ff")))
		draw_circle(_p(-0.16, -0.14, c, r), r * 0.10, _c(Color("#ff3b5c")))
		draw_circle(_p(0.16, -0.14, c, r), r * 0.10, _c(Color("#ff3b5c")))
		draw_arc(_p(0, 0.16, c, r), r * 0.18, 0.2, PI - 0.2, 12, _c(INK), maxf(2.0, r * 0.07))

	func _draw_modem(c: Vector2, r: float) -> void:
		draw_line(_p(-0.36, -0.14, c, r), _p(-0.44, -0.76, c, r), _c(Color("#b0b8c4")), maxf(2.5, r * 0.08))
		draw_line(_p(0.36, -0.14, c, r), _p(0.44, -0.76, c, r), _c(Color("#b0b8c4")), maxf(2.5, r * 0.08))
		draw_rect(Rect2(_p(-0.74, -0.14, c, r), Vector2(r * 1.48, r * 0.66)), _c(Color("#d8d0be")))
		draw_rect(Rect2(_p(-0.62, 0.02, c, r), Vector2(r * 1.24, r * 0.30)), _c(Color("#2d3138")))
		for pair in [[Vector2(-0.40, 0.16), Color("#4be864")], [Vector2(-0.14, 0.16), GOLD], [Vector2(0.12, 0.16), GAJI_RED], [Vector2(0.38, 0.16), Color("#4be864")]]:
			draw_circle(_p(pair[0].x, pair[0].y, c, r), r * 0.08, _c(pair[1]))

	func _draw_old_tv(c: Vector2, r: float) -> void:
		draw_line(_p(-0.12, -0.44, c, r), _p(-0.48, -0.84, c, r), _c(Color("#b0b8c4")), maxf(2.0, r * 0.07))
		draw_line(_p(0.12, -0.44, c, r), _p(0.48, -0.84, c, r), _c(Color("#b0b8c4")), maxf(2.0, r * 0.07))
		draw_rect(Rect2(_p(-0.74, -0.46, c, r), Vector2(r * 1.48, r * 1.12)), _c(Color("#734a2d")))
		draw_rect(Rect2(_p(-0.60, -0.32, c, r), Vector2(r * 0.94, r * 0.84)), _c(Color("#6b8c9e")))
		draw_circle(_p(0.52, -0.12, c, r), r * 0.11, _c(CREAM))
		draw_circle(_p(0.52, 0.22, c, r), r * 0.11, _c(CREAM))

	func _draw_bicycle(c: Vector2, r: float) -> void:
		draw_arc(_p(-0.46, 0.30, c, r), r * 0.32, 0, TAU, 18, _c(Color("#cfd8e0")), maxf(2.5, r * 0.09))
		draw_arc(_p(0.46, 0.30, c, r), r * 0.32, 0, TAU, 18, _c(Color("#cfd8e0")), maxf(2.5, r * 0.09))
		draw_polyline(PackedVector2Array([_p(-0.46, 0.30, c, r), _p(-0.06, -0.22, c, r), _p(0.46, 0.30, c, r), _p(0.28, -0.34, c, r)]), _c(GAJI_RED), maxf(2.5, r * 0.09))

	func _draw_umbrella(c: Vector2, r: float) -> void:
		draw_arc(_p(0, 0.02, c, r), r * 0.72, PI, TAU, 20, _c(GAJI_BLUE), maxf(4.0, r * 0.22))
		_draw_poly([Vector2(-0.74, 0.02), Vector2(0, -0.68), Vector2(0.74, 0.02)], c, r, GAJI_BLUE)
		draw_line(_p(0, -0.76, c, r), _p(0, 0.68, c, r), _c(Color("#d9c298")), maxf(2.5, r * 0.08))
		draw_arc(_p(0.14, 0.66, c, r), r * 0.14, 0, PI, 10, _c(Color("#d9c298")), maxf(2.5, r * 0.08))

	func _draw_moth(c: Vector2, r: float) -> void:
		_draw_poly([Vector2(0, -0.22), Vector2(-0.80, -0.36), Vector2(-0.62, 0.44), Vector2(0, 0.22)], c, r, Color("#b08d68"))
		_draw_poly([Vector2(0, -0.22), Vector2(0.80, -0.36), Vector2(0.62, 0.44), Vector2(0, 0.22)], c, r, Color("#b08d68"))
		draw_circle(_p(-0.42, 0.0, c, r), r * 0.15, _c(Color("#473022")))
		draw_circle(_p(0.42, 0.0, c, r), r * 0.15, _c(Color("#473022")))
		_draw_oval(c, r * 0.14, r * 0.46, Color("#594230"))

	func _draw_microphone(c: Vector2, r: float) -> void:
		draw_circle(_p(0, -0.34, c, r), r * 0.34, _c(Color("#c4ced9")))
		draw_line(_p(-0.34, -0.34, c, r), _p(0.34, -0.34, c, r), _c(Color("#4d5661")), maxf(2.0, r * 0.08))
		_draw_poly([Vector2(-0.18, -0.02), Vector2(0.18, -0.02), Vector2(0.12, 0.72), Vector2(-0.12, 0.72)], c, r, Color("#323842"))

	func _draw_lion_dance(c: Vector2, r: float) -> void:
		# 廟會醒獅菁英
		draw_circle(c, r * 0.70, _c(GAJI_RED))
		draw_arc(c, r * 0.70, 0, TAU, 24, _c(GOLD), maxf(3.0, r * 0.10))
		draw_circle(_p(-0.26, -0.14, c, r), r * 0.18, _c(Color.WHITE))
		draw_circle(_p(0.26, -0.14, c, r), r * 0.18, _c(Color.WHITE))
		draw_circle(_p(-0.24, -0.14, c, r), r * 0.09, _c(INK))
		draw_circle(_p(0.24, -0.14, c, r), r * 0.09, _c(INK))
		_draw_oval(_p(0, 0.24, c, r), r * 0.36, r * 0.20, GOLD)
		draw_circle(_p(0, -0.58, c, r), r * 0.16, _c(GOLD))

	func _draw_fog_clock(c: Vector2, r: float) -> void:
		draw_circle(c, r * 0.74, _c(Color("#8c6b3f")))
		draw_circle(c, r * 0.60, _c(CREAM))
		draw_line(c, _p(0, -0.42, c, r), _c(INK), maxf(2.5, r * 0.09))
		draw_line(c, _p(0.34, 0.12, c, r), _c(GAJI_RED), maxf(2.0, r * 0.08))
		draw_circle(c, r * 0.08, _c(INK))

	func _draw_wanjie_boss(c: Vector2, r: float) -> void:
		# 萬界魔王：虛空紅紫氣場、雙角冠冕、裂縫魔眼
		_draw_star(c, r * 0.92, r * 0.62, 8, Color(0.55, 0.12, 0.65, 0.55))
		# 雙彎魔角
		_draw_poly([Vector2(-0.34, -0.26), Vector2(-0.74, -0.86), Vector2(-0.14, -0.44)], c, r, Color("#2a1638"))
		_draw_poly([Vector2(0.34, -0.26), Vector2(0.74, -0.86), Vector2(0.14, -0.44)], c, r, Color("#2a1638"))
		# 魔王頭面與皇冠
		draw_circle(_p(0, 0.04, c, r), r * 0.54, _c(Color("#1e102b")))
		_draw_poly([Vector2(-0.28, -0.34), Vector2(-0.18, -0.70), Vector2(0, -0.46), Vector2(0.18, -0.70), Vector2(0.28, -0.34)], c, r, GOLD)
		# 發光魔眼
		_draw_poly([Vector2(-0.34, -0.06), Vector2(-0.10, 0.04), Vector2(-0.30, 0.12)], c, r, Color("#ff3864"))
		_draw_poly([Vector2(0.34, -0.06), Vector2(0.10, 0.04), Vector2(0.30, 0.12)], c, r, Color("#ff3864"))
		# 裂縫紫嘴
		draw_polyline(PackedVector2Array([_p(-0.28, 0.30, c, r), _p(-0.12, 0.22, c, r), _p(0, 0.32, c, r), _p(0.12, 0.22, c, r), _p(0.28, 0.30, c, r)]), _c(Color("#d966ff")), maxf(2.0, r * 0.08))

	func _draw_ferry(c: Vector2, r: float, is_ship: bool) -> void:
		# 台灣渡口小船與水波
		_draw_poly([Vector2(-0.76, 0.12), Vector2(0.76, 0.12), Vector2(0.50, 0.56), Vector2(-0.50, 0.56)], c, r, Color("#8a4b26") if not is_ship else GAJI_BLUE)
		draw_rect(Rect2(_p(-0.24, -0.34, c, r), Vector2(r * 0.52, r * 0.46)), _c(CREAM))
		draw_line(_p(0, -0.68, c, r), _p(0, 0.12, c, r), _c(GOLD), maxf(2.0, r * 0.07))
		draw_line(_p(-0.74, 0.66, c, r), _p(0.74, 0.66, c, r), _c(Color("#5ec4e6")), maxf(2.5, r * 0.09))

	func _draw_lantern(c: Vector2, r: float, is_spirit: bool) -> void:
		var body_col := Color("#4ec9b0") if is_spirit else GAJI_RED
		draw_line(_p(0, -0.84, c, r), _p(0, -0.52, c, r), _c(GOLD), maxf(2.0, r * 0.08))
		_draw_oval(_p(0, -0.02, c, r), r * 0.52, r * 0.54, body_col)
		draw_rect(Rect2(_p(-0.24, -0.58, c, r), Vector2(r * 0.48, r * 0.12)), _c(GOLD))
		draw_rect(Rect2(_p(-0.24, 0.46, c, r), Vector2(r * 0.48, r * 0.12)), _c(GOLD))
		draw_line(_p(0, 0.58, c, r), _p(0, 0.84, c, r), _c(GOLD), maxf(2.5, r * 0.09))

	func _draw_craft_dough(c: Vector2, r: float) -> void:
		# 鹿港捏麵人
		draw_line(_p(0, 0.34, c, r), _p(0, 0.86, c, r), _c(Color("#e8cfa0")), maxf(2.5, r * 0.09))
		draw_circle(_p(0, -0.30, c, r), r * 0.28, _c(Color("#f7d5b2")))
		_draw_poly([Vector2(-0.36, -0.02), Vector2(0.36, -0.02), Vector2(0.42, 0.46), Vector2(-0.42, 0.46)], c, r, GAJI_RED)
		draw_circle(_p(0, -0.54, c, r), r * 0.14, _c(GOLD))

	func _draw_fishing(c: Vector2, r: float) -> void:
		draw_line(_p(-0.68, 0.68, c, r), _p(0.34, -0.68, c, r), _c(Color("#c49354")), maxf(2.5, r * 0.09))
		draw_line(_p(0.34, -0.68, c, r), _p(0.34, 0.36, c, r), _c(CREAM), maxf(1.5, r * 0.05))
		draw_arc(_p(0.24, 0.36, c, r), r * 0.14, 0, PI, 12, _c(Color("#d4dde6")), maxf(2.0, r * 0.07))

	func _draw_shell(c: Vector2, r: float) -> void:
		draw_circle(_p(0, 0.10, c, r), r * 0.56, _c(Color("#f2c8b8")))
		for a in [-0.7, -0.35, 0.0, 0.35, 0.7]:
			draw_line(_p(0, 0.62, c, r), _p(sin(a) * 0.66, 0.10 - cos(a) * 0.54, c, r), _c(Color("#c47d68")), maxf(1.5, r * 0.06))

	# ═══════════════════ 地圖與 UI 通用圖示 ═══════════════════

	func _draw_sword(c: Vector2, r: float) -> void:
		draw_line(_p(-0.56, 0.56, c, r), _p(0.62, -0.62, c, r), _c(Color("#e2ebf2")), maxf(3.5, r * 0.15))
		draw_line(_p(-0.44, 0.14, c, r), _p(-0.14, 0.44, c, r), _c(GOLD), maxf(3.0, r * 0.12))
		draw_line(_p(0.56, 0.56, c, r), _p(-0.62, -0.62, c, r), _c(Color("#c8d6e3")), maxf(3.5, r * 0.15))
		draw_line(_p(0.44, 0.14, c, r), _p(0.14, 0.44, c, r), _c(GOLD), maxf(3.0, r * 0.12))

	func _draw_elite_skull(c: Vector2, r: float) -> void:
		draw_circle(_p(0, -0.10, c, r), r * 0.56, _c(Color("#f2eadc")))
		draw_rect(Rect2(_p(-0.30, 0.30, c, r), Vector2(r * 0.60, r * 0.34)), _c(Color("#f2eadc")))
		draw_circle(_p(-0.22, -0.06, c, r), r * 0.15, _c(GAJI_RED))
		draw_circle(_p(0.22, -0.06, c, r), r * 0.15, _c(GAJI_RED))
		_draw_poly([Vector2(-0.08, 0.22), Vector2(0.08, 0.22), Vector2(0, 0.08)], c, r, INK)

	func _draw_campfire(c: Vector2, r: float) -> void:
		draw_line(_p(-0.56, 0.58, c, r), _p(0.56, 0.38, c, r), _c(Color("#734222")), maxf(3.5, r * 0.14))
		draw_line(_p(-0.56, 0.38, c, r), _p(0.56, 0.58, c, r), _c(Color("#8c532b")), maxf(3.5, r * 0.14))
		_draw_poly([Vector2(0, -0.76), Vector2(0.46, 0.12), Vector2(0.26, 0.44), Vector2(-0.26, 0.44), Vector2(-0.46, 0.12)], c, r, Color("#ff6b2b"))
		_draw_poly([Vector2(0, -0.34), Vector2(0.24, 0.20), Vector2(0, 0.40), Vector2(-0.24, 0.20)], c, r, GOLD)

	func _draw_shop_awning(c: Vector2, r: float) -> void:
		draw_rect(Rect2(_p(-0.64, -0.06, c, r), Vector2(r * 1.28, r * 0.74)), _c(CREAM))
		draw_rect(Rect2(_p(-0.20, 0.18, c, r), Vector2(r * 0.40, r * 0.50)), _c(Color("#734424")))
		var cols := [GAJI_RED, GAJI_GREEN, GAJI_BLUE, GAJI_RED]
		for i in range(4):
			var x := -0.72 + float(i) * 0.36
			draw_rect(Rect2(_p(x, -0.56, c, r), Vector2(r * 0.36, r * 0.50)), _c(cols[i]))

	func _draw_deck_icon(c: Vector2, r: float) -> void:
		draw_rect(Rect2(_p(-0.54, -0.52, c, r), Vector2(r * 0.84, r * 1.12)), _c(GAJI_BLUE))
		draw_rect(Rect2(_p(-0.36, -0.66, c, r), Vector2(r * 0.84, r * 1.12)), _c(CREAM))
		draw_rect(Rect2(_p(-0.24, -0.52, c, r), Vector2(r * 0.60, r * 0.84)), _c(GAJI_RED), false, maxf(2.0, r * 0.07))

	func _draw_shield(c: Vector2, r: float) -> void:
		_draw_poly([Vector2(0, -0.76), Vector2(0.64, -0.48), Vector2(0.52, 0.28), Vector2(0, 0.80), Vector2(-0.52, 0.28), Vector2(-0.64, -0.48)], c, r, Color("#3a86c9"))
		_draw_poly([Vector2(0, -0.56), Vector2(0.44, -0.34), Vector2(0.36, 0.18), Vector2(0, 0.56), Vector2(-0.36, 0.18), Vector2(-0.44, -0.34)], c, r, Color("#6cb5f0"))

	func _draw_heart(c: Vector2, r: float) -> void:
		draw_circle(_p(-0.28, -0.18, c, r), r * 0.34, _c(GAJI_RED))
		draw_circle(_p(0.28, -0.18, c, r), r * 0.34, _c(GAJI_RED))
		_draw_poly([Vector2(-0.58, -0.06), Vector2(0.58, -0.06), Vector2(0, 0.74)], c, r, GAJI_RED)

	func _draw_energy(c: Vector2, r: float) -> void:
		_draw_poly([Vector2(0.12, -0.82), Vector2(-0.46, 0.08), Vector2(0.02, 0.08), Vector2(-0.14, 0.82), Vector2(0.46, -0.08), Vector2(-0.02, -0.08)], c, r, GOLD)

	func _draw_coin(c: Vector2, r: float) -> void:
		draw_circle(c, r * 0.72, _c(GOLD))
		draw_arc(c, r * 0.56, 0, TAU, 24, _c(Color("#b57c1d")), maxf(2.0, r * 0.07))
		draw_rect(Rect2(_p(-0.20, -0.20, c, r), Vector2(r * 0.40, r * 0.40)), _c(Color("#472e12")))

	func _draw_fragment(c: Vector2, r: float) -> void:
		# 記憶碎片發光結晶
		_draw_poly([Vector2(0, -0.84), Vector2(0.52, -0.12), Vector2(0.32, 0.72), Vector2(0, 0.84), Vector2(-0.32, 0.72), Vector2(-0.52, -0.12)], c, r, Color("#6ed4ff"))
		_draw_poly([Vector2(0, -0.60), Vector2(0.28, -0.08), Vector2(0, 0.56), Vector2(-0.28, -0.08)], c, r, Color("#d4f4ff"))

	func _draw_poison_drop(c: Vector2, r: float) -> void:
		_draw_poly([Vector2(0, -0.78), Vector2(0.52, 0.16), Vector2(-0.52, 0.16)], c, r, Color("#73cf44"))
		draw_circle(_p(0, 0.24, c, r), r * 0.50, _c(Color("#73cf44")))
		draw_circle(_p(-0.16, 0.14, c, r), r * 0.12, _c(Color("#d8ffad")))

	func _draw_fallback_emblem(c: Vector2, r: float, key: String) -> void:
		# 依名稱雜湊生成獨一無二的台灣花磚紋章，確保絕不出現空白
		var h: int = abs(key.hash())
		var palette := [GAJI_RED, GAJI_GREEN, GAJI_BLUE, GOLD, Color("#c45c8a"), Color("#3fa69a")]
		var col_a: Color = palette[h % palette.size()]
		var col_b: Color = palette[(h / 7 + 1) % palette.size()]
		draw_circle(c, r * 0.74, _c(col_a))
		draw_arc(c, r * 0.62, 0, TAU, 24, _c(CREAM), maxf(2.0, r * 0.07))
		_draw_star(c, r * 0.52, r * 0.24, 4 + (h % 4), col_b)
		draw_circle(c, r * 0.18, _c(CREAM))
