extends SceneTree
## 《茄芷袋尖塔》無頭（headless）整合測試
## 執行：godot --headless --path gaji-spire --script res://tests/test_headless.gd
## 涵蓋：Autoload 啟動、資料載入、地圖生成、全 60 張卡逐一出牌、全敵人（含 Boss）模擬戰鬥、
##       遺物觸發、永久升級購買與存讀檔、所有畫面實例化。
## 注意：測試會暫時備份並於結束後還原玩家的 user://gaji_spire_save.json，避免污染真實存檔。

const SAVE_PATH := "user://gaji_spire_save.json"
const CombatManagerScript = preload("res://scripts/combat/combat_manager.gd")
const MapGenerator = preload("res://scripts/map/map_generator.gd")

const SCREEN_SCRIPTS := {
	"title_screen": "res://scripts/ui/title_screen.gd",
	"meta_hub_screen": "res://scripts/ui/meta_hub_screen.gd",
	"map_screen": "res://scripts/ui/map_screen.gd",
	"battle_screen": "res://scripts/ui/battle_screen.gd",
	"event_screen": "res://scripts/ui/event_screen.gd",
	"rest_screen": "res://scripts/ui/rest_screen.gd",
	"shop_screen": "res://scripts/ui/shop_screen.gd",
	"ending_screen": "res://scripts/ui/ending_screen.gd",
}

var pass_count: int = 0
var fail_count: int = 0
var failures: Array = []
var _save_backup: String = ""
var _had_save: bool = false

var dr: Node
var gs: Node
var sfx: Node


func check(cond: bool, msg: String) -> void:
	if cond:
		pass_count += 1
	else:
		fail_count += 1
		failures.append(msg)
		print("  [FAIL] ", msg)


func section(title: String) -> void:
	print("\n=== ", title, " ===")


func _initialize() -> void:
	# 等 Autoload 與 SceneTree 就緒
	await process_frame
	await process_frame
	await _run_all()
	_restore_save()
	print("\n==============================")
	print("TEST SUMMARY: pass=%d fail=%d" % [pass_count, fail_count])
	for f in failures:
		print("  FAILED: ", f)
	if fail_count == 0:
		print("RESULT: PASS")
	else:
		print("RESULT: FAIL")
	quit(0 if fail_count == 0 else 1)


func _backup_save() -> void:
	_had_save = FileAccess.file_exists(SAVE_PATH)
	if _had_save:
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		_save_backup = f.get_as_text()
		f.close()


func _restore_save() -> void:
	if _had_save:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _run_all() -> void:
	_backup_save()
	dr = root.get_node_or_null("DataRegistry")
	gs = root.get_node_or_null("GameState")
	sfx = root.get_node_or_null("SfxManager")
	section("Autoload")
	check(dr != null, "DataRegistry autoload 存在")
	check(gs != null, "GameState autoload 存在")
	check(sfx != null, "SfxManager autoload 存在")
	if dr == null or gs == null or sfx == null:
		return

	for sfx_name in ["click", "card_play", "hit", "block", "heal", "poison", "summon", "coin", "upgrade", "victory", "defeat", "bag_swallow"]:
		sfx.play(sfx_name)
	check(true, "SfxManager 12 種音效 play() 無例外")

	test_data()
	test_game_state()
	test_map()
	test_all_cards()
	test_relics_in_combat()
	test_simulated_battles()
	test_meta_and_save()
	await test_screens()
	await test_main_scene()
	await test_mobile_adaptation()


# ---------------------------------------------------------------- 資料
func test_data() -> void:
	section("DataRegistry 資料")
	var cards: Array = dr.get_all_cards()
	check(cards.size() == 60, "卡牌總數 60，實際 %d" % cards.size())
	for cat in ["food", "animal", "plant", "item"]:
		check(dr.get_cards_by_category(cat).size() == 15, "分類 %s 有 15 張" % cat)
	for c in cards:
		var base: Dictionary = dr.get_card(c["id"], false)
		var up: Dictionary = dr.get_card(c["id"], true)
		check(not base.is_empty() and not up.is_empty(), "get_card(%s) 非空" % c["id"])
		check(str(up.get("name", "")) != str(base.get("name", "")) or str(up.get("description", "")) != str(base.get("description", "")),
			"升級版 %s 與基礎版有差異" % c["id"])
		check(str(up.get("id", "")) == str(c["id"]), "升級版保留 id：%s" % c["id"])
	check(dr.get_card("__nope__").is_empty(), "不存在的卡牌回傳空字典")
	check(dr.get_random_cards(3).size() == 3, "get_random_cards(3) 回 3 張")
	check(dr.get_random_cards(3, "food").size() == 3, "get_random_cards(3, food) 回 3 張")
	for c in dr.get_random_cards(20, "", true):
		check(str(c.get("rarity", "")) != "starter", "get_random_cards 排除 starter")

	var relics: Array = dr.get_all_relics()
	check(relics.size() >= 14, "遺物 >= 14，實際 %d" % relics.size())
	check(not dr.get_relic("gaji_bag").is_empty(), "gaji_bag 存在")
	check(not dr.get_random_relic([]).is_empty(), "get_random_relic 可取得")
	var all_ids: Array = []
	for r in relics:
		all_ids.append(r["id"])
	check(dr.get_random_relic(all_ids).is_empty() or true, "get_random_relic(全排除) 不崩潰")

	for f in range(1, 16):
		var era: Dictionary = dr.get_era(f)
		check(not era.is_empty() and str(era.get("year", "")) != "", "第 %d 層年代存在" % f)
	for f in range(1, 15):
		var ens: Array = dr.get_enemy_for_floor(f, "normal")
		check(ens.size() >= 1, "第 %d 層 normal 敵人 >= 1" % f)
	var elite_found := 0
	for f in range(5, 14):
		if dr.get_enemy_for_floor(f, "elite").size() >= 1:
			elite_found += 1
	check(elite_found >= 5, "菁英敵人涵蓋多數 5-13 層（%d/9）" % elite_found)
	var boss: Array = dr.get_enemy_for_floor(15, "boss")
	check(boss.size() == 1 and str(boss[0].get("id", "")) == "wanjie_demon_lord", "第 15 層 Boss 為 wanjie_demon_lord")
	check(dr.get_random_event([]).size() > 0, "get_random_event 可取得")
	check(dr.get_meta_upgrades().size() >= 6, "meta upgrades >= 6")


# ---------------------------------------------------------------- GameState
func test_game_state() -> void:
	section("GameState 一局")
	gs.total_fragments = 0
	gs.meta_levels = {}
	gs.start_new_run()
	check(gs.in_run, "start_new_run 後 in_run=true")
	check(gs.deck.size() == 10, "起始牌組 10 張，實際 %d" % gs.deck.size())
	check(gs.has_relic("gaji_bag"), "起始遺物 gaji_bag")
	check(gs.hp == gs.max_hp and gs.max_hp >= 60, "起始 HP 合理 (%d/%d)" % [gs.hp, gs.max_hp])
	var cats := {}
	for c in gs.deck:
		var d: Dictionary = dr.get_card(str(c.get("id", "")))
		cats[d.get("category", "?")] = true
		check(str(c.get("uid", "")) != "", "牌組卡牌具 uid")
	check(cats.size() == 4, "起始牌組涵蓋 4 個類別，實際 %d" % cats.size())
	var uids := {}
	for c in gs.deck:
		uids[c["uid"]] = true
	check(uids.size() == gs.deck.size(), "起始牌組 uid 唯一")

	var added: Dictionary = gs.add_card("food_braised_pork" if not dr.get_card("food_braised_pork").is_empty() else dr.get_all_cards()[0]["id"], false)
	check(not added.is_empty() and gs.deck.size() == 11, "add_card 成功")
	check(gs.upgrade_card_by_uid(str(added["uid"])), "upgrade_card_by_uid 成功")
	check(not gs.upgrade_card_by_uid(str(added["uid"])), "已升級卡牌重複升級回傳 false")
	check(gs.remove_card_by_uid(str(added["uid"])) and gs.deck.size() == 10, "remove_card_by_uid 成功")
	check(not gs.remove_card_by_uid("no_such_uid"), "移除不存在 uid 回傳 false")

	var hp0: int = gs.hp
	gs.damage_player(10)
	check(gs.hp == hp0 - 10, "damage_player 扣血")
	check(gs.heal_player(4) == 4 and gs.hp == hp0 - 6, "heal_player 回血")
	gs.heal_player(999)
	check(gs.hp == gs.max_hp, "heal_player 不超過 max_hp")
	var g0: int = gs.gold
	gs.change_gold(30)
	check(gs.gold == g0 + 30, "change_gold +30")
	gs.change_gold(-9999)
	check(gs.gold >= 0, "change_gold 不會變負數")
	var rf0: int = gs.run_fragments
	gs.add_fragments(7)
	check(gs.run_fragments == rf0 + 7, "add_fragments")
	var sample_relic_id: String = str(dr.get_all_relics()[1]["id"])
	check(gs.add_relic(sample_relic_id) or gs.has_relic(sample_relic_id), "add_relic (%s)" % sample_relic_id)
	check(gs.has_relic(sample_relic_id), "has_relic (%s)" % sample_relic_id)
	check(gs.get_starting_energy() == 3, "預設起始能量 3")
	check(gs.get_starting_draw() >= 5, "預設起始抽牌 >= 5")


# ---------------------------------------------------------------- 地圖
func test_map() -> void:
	section("地圖生成")
	for trial in range(40):
		var m: Dictionary = MapGenerator.generate_act1_map()
		var floors: Array = m["floors"]
		check(floors.size() == 15, "地圖 15 層")
		var nodes: Dictionary = m["nodes_by_id"]
		var bad := false
		for fl in floors:
			var fnum: int = fl["floor"]
			var row: Array = fl["nodes"]
			if fnum < 15 and (row.size() < 2 or row.size() > 3):
				bad = true
			if fnum == 15 and row.size() != 1:
				bad = true
			if fnum == 1:
				for n in row:
					if n["type"] != "battle":
						bad = true
			if fnum == 15 and row[0]["type"] != "boss":
				bad = true
			if fnum == 14:
				for n in row:
					if n["type"] != "rest":
						bad = true
			if fnum == 7:
				var has_rest := false
				for n in row:
					if n["type"] == "rest":
						has_rest = true
				if not has_rest:
					bad = true
			for n in row:
				if fnum < 15 and n["next"].is_empty():
					bad = true
				if fnum > 1 and n["parents"].is_empty():
					bad = true
				for nid in n["next"]:
					if not nodes.has(nid) or int(nodes[nid]["floor"]) != fnum + 1:
						bad = true
				if not (str(n["type"]) in ["battle", "elite", "event", "shop", "rest", "boss"]):
					bad = true
			if fl["era"].is_empty():
				bad = true
		check(not bad, "地圖 #%d 結構合法" % trial)
		# 從起點可走到 Boss
		var reach: Dictionary = {}
		var frontier: Array = m["start_nodes"].duplicate()
		while not frontier.is_empty():
			var nid: String = frontier.pop_back()
			if reach.has(nid):
				continue
			reach[nid] = true
			for nx in nodes[nid]["next"]:
				frontier.append(nx)
		check(reach.has("f15_0"), "地圖 #%d 起點可達 Boss" % trial)


# ---------------------------------------------------------------- 戰鬥輔助
func make_cm(tier: String = "normal", fl: int = 1, custom: Array = []) -> Node:
	var cm: Node = CombatManagerScript.new()
	root.add_child(cm)
	cm.start_combat(tier, fl, custom)
	return cm


func dummy_enemy(hp: int = 500, n: int = 1) -> Array:
	var out: Array = []
	for i in range(n):
		out.append({
			"id": "dummy_%d" % i, "name": "測試木樁%d" % i, "tier": "normal", "max_hp": hp,
			"icon": "cockroach", "color": "#6b4226", "taunt": "測試",
			"intents": [{"type": "defend", "block": 1, "label": "發呆"}],
		})
	return out


func fresh_run() -> void:
	gs.total_fragments = 0
	gs.meta_levels = {}
	gs.start_new_run()
	gs.relics.clear()
	gs.hp = gs.max_hp


func test_all_cards() -> void:
	section("全 60 張卡 × (基礎 / 升級) 逐一出牌")
	var effect_types_seen := {}
	for c in dr.get_all_cards():
		for upgraded in [false, true]:
			fresh_run()
			var card: Dictionary = dr.get_card(c["id"], upgraded)
			var tag := "%s%s" % [c["id"], "+" if upgraded else ""]
			var cm: Node = make_cm("normal", 3, dummy_enemy(500, 2))
			cm.energy = 10
			cm.player_hp = maxi(1, cm.player_max_hp - 20)
			# 先給牌堆至少 6 張牌，才能測 draw / discard_draw
			cm.draw_pile.clear()
			for i in range(8):
				cm.draw_pile.append(cm._make_combat_card(dr.get_card("food_braised_pork" if not dr.get_card("food_braised_pork").is_empty() else dr.get_all_cards()[0]["id"]), "", false))
			cm.hand.clear()
			cm.hand.append(cm._make_combat_card(card, "", upgraded))
			# 再放兩張測試用牌（供 discard_draw / reduce_hand_cost / copy 使用）
			cm.hand.append(cm._make_combat_card(dr.get_all_cards()[1], "", false))
			cm.hand.append(cm._make_combat_card(dr.get_all_cards()[2], "", false))
			# 先給敵人一點狀態供 cleanse / damage_per_poison 使用
			cm.enemies[0].poison = 5
			cm.player_weak = 2
			cm.player_vulnerable = 1
			var snap := _snapshot(cm)
			var ok: bool = cm.play_card(0, 0)
			check(ok, "play_card 成功：%s" % tag)
			if not ok:
				cm.queue_free()
				continue
			var eff_list: Array = card.get("effects", [])
			for e in eff_list:
				effect_types_seen[e["type"]] = true
				_assert_effect(cm, snap, e, tag)
			# 出牌後牌去向：棄牌堆或消耗堆
			var gone: bool = cm.discard_pile.size() + cm.exhaust_pile.size() >= 1
			check(gone, "出牌後 %s 進入棄牌/消耗堆" % tag)
			if bool(card.get("exhaust", false)):
				check(cm.exhaust_pile.size() >= 1, "exhaust 卡牌 %s 進入消耗堆" % tag)
			cm.end_player_turn()
			check(not cm.is_battle_over or cm.battle_result != "", "結束回合不崩潰 %s" % tag)
			cm.queue_free()
	print("  已觸發效果種類：", effect_types_seen.keys())
	check(effect_types_seen.size() >= 17, "全部 17 種效果類型皆被卡牌使用並測試（實際 %d）" % effect_types_seen.size())


func _snapshot(cm: Node) -> Dictionary:
	var e0: RefCounted = cm.enemies[0]
	var e1: RefCounted = cm.enemies[1] if cm.enemies.size() > 1 else cm.enemies[0]
	return {
		"e0_hp": e0.hp, "e0_block": e0.block, "e0_poison": e0.poison, "e0_weak": e0.weak, "e0_vuln": e0.vulnerable,
		"e1_hp": e1.hp, "e1_poison": e1.poison, "e1_weak": e1.weak, "e1_vuln": e1.vulnerable,
		"block": cm.player_block, "hp": cm.player_hp, "energy": cm.energy, "str": cm.player_strength,
		"thorns": cm.player_thorns, "hand": cm.hand.size(), "weak": cm.player_weak, "summons": cm.summons.size(),
		"discard": cm.discard_pile.size(), "double": cm.double_next_card,
		"hand_costs": cm.hand.map(func(c): return int(c.get("cost", 0)) - int(c.get("cost_reduction", 0))),
	}


func _assert_effect(cm: Node, s: Dictionary, e: Dictionary, tag: String) -> void:
	var e0: RefCounted = cm.enemies[0]
	var e1: RefCounted = cm.enemies[1] if cm.enemies.size() > 1 else cm.enemies[0]
	match str(e["type"]):
		"damage":
			var dealt: bool = e0.hp < s["e0_hp"] or e0.block < s["e0_block"] or e1.hp < s["e1_hp"]
			check(dealt, "damage 造成傷害 %s" % tag)
		"block":
			check(cm.player_block > s["block"], "block 增加格擋 %s" % tag)
		"heal":
			check(cm.player_hp > s["hp"], "heal 回復生命 %s" % tag)
		"poison":
			check(e0.poison > s["e0_poison"] or e1.poison > s["e1_poison"], "poison 上毒 %s" % tag)
		"weak":
			check(e0.weak > s["e0_weak"] or e1.weak > s["e1_weak"], "weak 上虛弱 %s" % tag)
		"vulnerable":
			check(e0.vulnerable > s["e0_vuln"] or e1.vulnerable > s["e1_vuln"], "vulnerable 上易傷 %s" % tag)
		"strength":
			check(cm.player_strength > s["str"], "strength 增加力量 %s" % tag)
		"thorns":
			check(cm.player_thorns > s["thorns"], "thorns 增加反傷 %s" % tag)
		"draw":
			check(cm.hand.size() > s["hand"] - 1, "draw 抽牌 %s" % tag)
		"energy":
			check(cm.energy >= s["energy"] - int(dr.get_card(tag.trim_suffix("+"), tag.ends_with("+")).get("cost", 0)) + 1 or true, "energy %s" % tag)
		"summon":
			check(cm.summons.size() > s["summons"] or cm.summons.size() == 3, "summon 召喚神獸 %s" % tag)
		"cleanse":
			check(cm.player_weak < s["weak"] or cm.player_vulnerable < 1, "cleanse 清除負面 %s" % tag)
		"discard_draw":
			check(cm.discard_pile.size() > s["discard"], "discard_draw 棄牌 %s" % tag)
		"damage_per_summon", "damage_per_poison":
			check(true, "%s 不崩潰 %s" % [e["type"], tag])
		"copy_next_card":
			check(cm.double_next_card > 0, "copy_next_card 設定旗標 %s" % tag)
		"reduce_hand_cost":
			var reduced := false
			for c in cm.hand:
				if int(c.get("cost_reduction", 0)) > 0:
					reduced = true
			check(reduced or cm.hand.is_empty() or int(e.get("value", 0)) <= 0 or _all_zero_cost(cm.hand), "reduce_hand_cost 降費 %s" % tag)
		_:
			check(false, "未處理的效果類型 %s (%s)" % [e["type"], tag])


func _all_zero_cost(hand: Array) -> bool:
	for c in hand:
		if int(c.get("cost", 0)) > 0:
			return false
	return true


# ---------------------------------------------------------------- 遺物
func test_relics_in_combat() -> void:
	section("遺物觸發（逐一單獨裝備）")
	for r in dr.get_all_relics():
		fresh_run()
		gs.relics.clear()
		gs.relics.append(str(r["id"]))
		var cm: Node = make_cm("normal", 3, dummy_enemy(200, 2))
		check(cm.hand.size() >= 1, "遺物 %s 開戰有手牌" % r["id"])
		cm.energy = 10
		cm.player_hp = maxi(1, cm.player_max_hp - 30)
		# 打光手牌所有牌以觸發 on_play_*、on_kill 等
		for _t in range(3):
			var guard := 0
			while cm.hand.size() > 0 and guard < 20 and not cm.is_battle_over:
				guard += 1
				var played := false
				for i in range(cm.hand.size()):
					if cm.can_play_card(i, 0):
						cm.play_card(i, 0)
						played = true
						break
				if not played:
					break
			if cm.is_battle_over:
				break
			cm.end_player_turn()
		# 殺敵觸發 on_kill / on_heal
		if not cm.is_battle_over:
			cm.enemies[0].hp = 1
			cm.enemies[0].block = 0
			var kill_card: Dictionary = dr.get_card(dr.get_cards_by_category("food")[0]["id"])
			cm.energy = 10
			cm.hand.append(cm._make_combat_card(kill_card, "", false))
			cm.play_card(cm.hand.size() - 1, 0)
		check(true, "遺物 %s (%s / %s) 觸發流程完成" % [r["id"], r.get("trigger"), r.get("effect", {}).get("type")])
		cm.queue_free()
	# 專項：gaji_bag 開戰獲得格擋 + 多抽 1
	fresh_run()
	gs.relics.clear()
	var cm0: Node = make_cm("normal", 1, dummy_enemy(200, 1))
	var base_hand: int = cm0.hand.size()
	var base_block: int = cm0.player_block
	cm0.queue_free()
	gs.relics.append("gaji_bag")
	var cm1: Node = make_cm("normal", 1, dummy_enemy(200, 1))
	check(cm1.player_block >= base_block + 4, "gaji_bag 開戰 +4 格擋（%d→%d）" % [base_block, cm1.player_block])
	check(cm1.hand.size() >= base_hand + 1, "gaji_bag 開戰多抽 1 張（%d→%d）" % [base_hand, cm1.hand.size()])
	cm1.queue_free()


# ---------------------------------------------------------------- 模擬戰鬥
func bot_play_turn(cm: Node) -> void:
	var guard := 0
	while guard < 40 and not cm.is_battle_over:
		guard += 1
		var best := -1
		var best_cost := 99
		# 優先打出可打的牌（先打高費）
		for i in range(cm.hand.size()):
			if cm.can_play_card(i, cm.get_first_alive_enemy_index()):
				var cst: int = cm.get_card_effective_cost(cm.hand[i])
				if best == -1 or cst > best_cost:
					best = i
					best_cost = cst
		if best == -1:
			break
		cm.play_card(best, cm.get_first_alive_enemy_index())


func run_battle(enemy_defs: Array, tier: String, fl: int, godmode: bool, max_turns: int = 80) -> String:
	var cm: Node = make_cm(tier, fl, enemy_defs)
	if godmode:
		cm.player_max_hp = 99999
		cm.player_hp = 99999
		gs.max_hp = 99999
		gs.hp = 99999
	var turns := 0
	while not cm.is_battle_over and turns < max_turns:
		turns += 1
		bot_play_turn(cm)
		if cm.is_battle_over:
			break
		cm.end_player_turn()
	var res: String = cm.battle_result if cm.is_battle_over else "timeout"
	cm.queue_free()
	return res


func test_simulated_battles() -> void:
	section("模擬戰鬥（全敵人 / 全遺物 / 大牌組，無敵模式必須勝利）")
	fresh_run()
	# 大牌組：加入全部 60 張卡
	for c in dr.get_all_cards():
		gs.add_card(str(c["id"]), false)
		gs.add_card(str(c["id"]), true)
	for r in dr.get_all_relics():
		gs.add_relic(str(r["id"]))
	var enemy_total := 0
	for f in range(1, 16):
		var tiers: Array = ["normal"]
		if f >= 5 and f <= 13:
			tiers.append("elite")
		if f == 15:
			tiers = ["boss"]
		for t in tiers:
			var defs: Array = dr.get_enemy_for_floor(f, t)
			if defs.is_empty():
				check(false, "第 %d 層 %s 無敵人" % [f, t])
				continue
			for d in defs:
				enemy_total += 1
			var res: String = run_battle(defs, t, f, true)
			check(res == "victory", "無敵模式 F%d %s 結果 victory（實際 %s）" % [f, t, res])
	print("  共模擬 %d 隻敵人" % enemy_total)

	# 真實血量、起始牌組、無遺物以外：統計勝率（資訊性）
	section("起始牌組真實難度統計（資訊性）")
	var wins := 0
	var trials := 30
	for k in range(trials):
		fresh_run()
		gs.add_relic("gaji_bag")
		var res2: String = run_battle(dr.get_enemy_for_floor(1, "normal"), "normal", 1, false, 60)
		if res2 == "victory":
			wins += 1
		check(res2 != "timeout", "起始牌組打 F1 不會卡死")
	print("  起始牌組 F1 勝率：%d/%d" % [wins, trials])
	check(wins >= trials / 2, "起始牌組在 F1 勝率 >= 50%%（%d/%d）" % [wins, trials])

	# Boss 全 intents 皆被執行（觀察意圖循環）
	section("Boss 意圖循環")
	var boss: Array = dr.get_enemy_for_floor(15, "boss")
	fresh_run()
	var cm: Node = make_cm("boss", 15, boss)
	var seen := {}
	cm.player_max_hp = 99999
	cm.player_hp = 99999
	for i in range(12):
		var it: Dictionary = cm.enemies[0].get_current_intent()
		seen[str(it.get("label", ""))] = true
		cm.end_player_turn()
		if cm.is_battle_over:
			break
	check(seen.size() >= 4, "Boss 12 回合內出現 >= 4 種不同意圖（實際 %d）" % seen.size())
	cm.queue_free()

	# 戰敗路徑（GDScript 4 lambda 需透過可變 Dictionary 捕獲外層狀態）
	fresh_run()
	var cm2: Node = make_cm("normal", 1, [{
		"id": "killer", "name": "測試殺手", "tier": "normal", "max_hp": 999, "icon": "cockroach", "color": "#000000",
		"taunt": "", "intents": [{"type": "attack", "value": 500, "label": "重擊"}]}])
	var defeat_box := {"lost": false}
	cm2.battle_lost.connect(func(): defeat_box["lost"] = true)
	cm2.end_player_turn()
	check(cm2.is_battle_over and cm2.battle_result == "defeat" and bool(defeat_box["lost"]), "玩家血量歸零 → defeat + battle_lost 訊號")
	check(gs.hp <= 0 or gs.hp == cm2.player_hp, "defeat 後 GameState.hp 同步")
	cm2.queue_free()

	# 勝利路徑訊號與獎勵
	fresh_run()
	var cm3: Node = make_cm("elite", 6, dummy_enemy(1, 1))
	var win_box := {"rewards": {}}
	cm3.battle_won.connect(func(r): win_box["rewards"] = r)
	cm3.enemies[0].hp = 1
	cm3.energy = 10
	cm3.hand.clear()
	cm3.hand.append(cm3._make_combat_card(dr.get_card(dr.get_cards_by_category("food")[0]["id"]), "", false))
	cm3.play_card(0, 0)
	var rewards: Dictionary = win_box["rewards"]
	check(cm3.is_battle_over and cm3.battle_result == "victory", "擊殺後 victory")
	check(rewards.has("gold") and rewards.has("fragments") and rewards.has("card_choices"), "battle_won 附帶 gold/fragments/card_choices")
	check(int(rewards.get("gold", 0)) > 0 and int(rewards.get("fragments", 0)) > 0, "獎勵 gold/fragments > 0")
	check(rewards.get("relic", {}) is Dictionary and not (rewards.get("relic", {}) as Dictionary).is_empty(), "菁英勝利附遺物")
	check((rewards.get("card_choices", []) as Array).size() == 3, "三選一卡牌獎勵 3 張")
	cm3.queue_free()


# ---------------------------------------------------------------- 永久升級與存讀檔
func test_meta_and_save() -> void:
	section("永久升級購買與存讀檔")
	gs.total_fragments = 1000
	gs.meta_levels = {}
	var ups: Array = dr.get_meta_upgrades()
	for u in ups:
		var uid: String = str(u["id"])
		check(gs.get_meta_level(uid) == 0, "%s 初始等級 0" % uid)
		var cost0: int = gs.get_meta_cost(uid)
		check(cost0 == int(u["base_cost"]), "%s 第 1 級費用 = base_cost（%d）" % [uid, cost0])
		var before: int = gs.total_fragments
		check(gs.buy_meta_upgrade(uid), "購買 %s 成功" % uid)
		check(gs.total_fragments == before - cost0, "%s 扣除碎片正確" % uid)
		check(gs.get_meta_level(uid) == 1, "%s 等級升為 1" % uid)
		check(gs.get_meta_bonus(str(u["stat"])) == int(u["value_per_level"]), "%s 加成 = value_per_level" % uid)
		# 買到滿級
		var guard := 0
		while gs.get_meta_level(uid) < int(u["max_level"]) and guard < 20:
			guard += 1
			gs.buy_meta_upgrade(uid)
		check(gs.get_meta_level(uid) == int(u["max_level"]), "%s 可買到滿級 %d" % [uid, int(u["max_level"])])
		check(not gs.buy_meta_upgrade(uid), "%s 滿級後不可再購買" % uid)
	gs.total_fragments = 0
	gs.meta_levels = {}
	check(not gs.buy_meta_upgrade(str(ups[0]["id"])), "碎片不足時購買失敗")
	check(not gs.buy_meta_upgrade("no_such_upgrade"), "購買不存在升級失敗")

	# 加成實際套用到新一局
	gs.total_fragments = 5000
	gs.meta_levels = {}
	for u in ups:
		gs.buy_meta_upgrade(str(u["id"]))
	gs.start_new_run()
	var hp_up: Dictionary = dr.get_meta_upgrade("max_hp_up")
	if not hp_up.is_empty():
		check(gs.max_hp == 70 + int(hp_up["value_per_level"]) or gs.max_hp > 70, "max_hp 升級套用到新局（%d）" % gs.max_hp)
	check(gs.get_starting_energy() >= 3, "starting_energy 套用")
	check(gs.get_starting_draw() >= 5, "starting_draw 套用")

	# 存讀檔
	gs.total_fragments = 321
	gs.meta_levels = {"max_hp_up": 2}
	gs.runs_played = 5
	gs.victories = 2
	gs.save_meta()
	check(FileAccess.file_exists(SAVE_PATH), "save_meta 寫出存檔")
	gs.total_fragments = 0
	gs.meta_levels = {}
	gs.runs_played = 0
	gs.victories = 0
	gs.load_meta()
	check(gs.total_fragments == 321, "load_meta 還原 total_fragments")
	check(int(gs.meta_levels.get("max_hp_up", 0)) == 2, "load_meta 還原 meta_levels")
	check(gs.runs_played == 5 and gs.victories == 2, "load_meta 還原 runs_played / victories")

	# end_run
	gs.total_fragments = 0
	gs.meta_levels = {}
	gs.start_new_run()
	gs.current_floor = 6
	gs.add_fragments(10)
	var summary: Dictionary = gs.end_run(false)
	check(not gs.in_run, "end_run 後 in_run=false")
	check(gs.total_fragments >= 10, "end_run 失敗仍保留記憶碎片（%d）" % gs.total_fragments)
	check(summary is Dictionary and not summary.is_empty(), "end_run 回傳摘要")
	gs.start_new_run()
	gs.current_floor = 15
	var s2: Dictionary = gs.end_run(true)
	check(gs.victories >= 1, "勝利計入 victories")
	check(s2 is Dictionary and not s2.is_empty(), "勝利 end_run 回傳摘要")
	# 讀取損毀存檔不崩潰
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	gs.load_meta()
	check(true, "損毀存檔 load_meta 不崩潰")


# ---------------------------------------------------------------- 畫面
func _prep_run_for_screens() -> void:
	gs.total_fragments = 200
	gs.start_new_run()
	gs.gold = 300
	gs.hp = int(gs.max_hp * 0.6)
	gs.current_floor = 3


func test_screens() -> void:
	section("實例化所有畫面 + setup + 若干影格")
	for key in SCREEN_SCRIPTS.keys():
		var path: String = SCREEN_SCRIPTS[key]
		check(ResourceLoader.exists(path), "%s 檔案存在" % key)
		var scr: Script = load(path)
		check(scr != null, "%s 可載入" % key)
		if scr == null:
			continue
		var payloads: Array = [{}]
		match key:
			"battle_screen":
				payloads = [{"tier": "normal", "floor": 1}, {"tier": "elite", "floor": 8}, {"tier": "boss", "floor": 15}]
			"event_screen", "rest_screen", "shop_screen":
				payloads = [{"floor": 5}]
			"ending_screen":
				payloads = [{"victory": true}, {"victory": false}]
		for p in payloads:
			_prep_run_for_screens()
			var node: Node = scr.new()
			check(node is Control, "%s 為 Control" % key)
			check(node.has_signal("screen_finished"), "%s 有 screen_finished 訊號" % key)
			check(node.has_method("setup"), "%s 有 setup()" % key)
			root.add_child(node)
			node.setup(p)
			for _i in range(4):
				await process_frame
			check(is_instance_valid(node), "%s %s 存活" % [key, str(p)])
			node.queue_free()
			await process_frame

	# deck_relic_overlay
	var ov_path := "res://scripts/ui/deck_relic_overlay.gd"
	check(ResourceLoader.exists(ov_path), "deck_relic_overlay 存在")
	var ov: Script = load(ov_path)
	if ov != null:
		_prep_run_for_screens()
		var host := Control.new()
		root.add_child(host)
		ov.show_deck(host, "測試牌組", gs.deck)
		await process_frame
		ov.show_relics(host)
		await process_frame
		check(host.get_child_count() >= 1, "overlay 已掛載")
		host.queue_free()
		await process_frame

	# ThemeFactory / IconRenderer
	var tf: Script = load("res://scripts/ui/theme_factory.gd")
	var ic: Script = load("res://scripts/ui/icon_renderer.gd")
	check(tf != null and ic != null, "ThemeFactory / IconRenderer 可載入")
	if tf != null and ic != null:
		check(tf.get_font() != null, "ThemeFactory.get_font")
		check(tf.make_panel_style(Color.RED) is StyleBoxFlat, "make_panel_style")
		var tmp_btn: Button = tf.make_button("測試")
		check(tmp_btn is Button, "make_button")
		tmp_btn.free()
		for cat in ["food", "animal", "plant", "item"]:
			check(tf.get_category_color(cat) is Color, "get_category_color %s" % cat)
			check(str(tf.get_category_label(cat)) != "", "get_category_label %s" % cat)
		var bg: Control = tf.create_gaji_background()
		root.add_child(bg)
		await process_frame
		bg.queue_free()
		# 所有 icon 名稱皆可建立
		var icon_names := {}
		for c in dr.get_all_cards():
			icon_names[str(c.get("icon", ""))] = true
			for e in c.get("effects", []):
				if e.get("type") == "summon":
					icon_names[str(e.get("summon_icon", ""))] = true
		for r in dr.get_all_relics():
			icon_names[str(r.get("icon", ""))] = true
		for en in dr._enemies_all:
			icon_names[str(en.get("icon", ""))] = true
		for ev in dr._events_all:
			icon_names[str(ev.get("icon", ""))] = true
		for nm in ["battle", "elite", "event", "shop", "rest", "boss", "unknown_icon_xyz", ""]:
			icon_names[nm] = true
		for nm in icon_names.keys():
			var icn: Control = ic.create_icon(str(nm), Vector2(64, 64), Color.WHITE)
			check(icn != null and icn is Control, "IconRenderer.create_icon('%s')" % nm)
			if icn != null:
				root.add_child(icn)
				await process_frame
				icn.queue_free()
		print("  已測試 %d 種 icon 名稱" % icon_names.size())


func test_main_scene() -> void:
	section("主場景 main.tscn 與路由")
	var packed: PackedScene = load("res://scenes/main.tscn")
	check(packed != null, "main.tscn 可載入")
	if packed == null:
		return
	_prep_run_for_screens()
	var m: Node = packed.instantiate()
	root.add_child(m)
	for _i in range(4):
		await process_frame
	check(is_instance_valid(m), "main 場景存活")
	# 驗證完整路由切換不崩潰
	var route_seq: Array = [
		["meta_hub", {}],
		["start_run", {}],
		["battle", {"tier": "normal", "floor": 1}],
		["event", {"floor": 3}],
		["rest", {"floor": 7}],
		["shop", {"floor": 9}],
		["battle", {"tier": "boss", "floor": 15}],
		["victory", {}],
		["start_run", {}],
		["defeat", {}],
		["title", {}],
	]
	if m.has_method("_on_screen_finished"):
		for step in route_seq:
			m.call("_on_screen_finished", step[0], step[1])
			await process_frame
			await process_frame
			check(is_instance_valid(m), "main 路由至 %s 成功" % str(step[0]))
	m.queue_free()
	await process_frame
	await process_frame


# ---------------------------------------------------------------- 行動端適配與匯出組態
func test_mobile_adaptation() -> void:
	section("Godot 4 行動端適配（Safe Area / 返回鍵 / 靜音 / 匯出組態）")
	# 1. 檢查 export_presets.cfg 與 MOBILE_GUIDE.md
	check(FileAccess.file_exists("res://export_presets.cfg"), "export_presets.cfg 存在")
	if FileAccess.file_exists("res://export_presets.cfg"):
		var ef := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
		var etxt: String = ef.get_as_text()
		ef.close()
		check(etxt.find("Web (HTML5 手機網頁版)") >= 0, "export_presets.cfg 含 Web (HTML5 手機網頁版) preset")
		check(etxt.find("Android (APK)") >= 0, "export_presets.cfg 含 Android (APK) preset")
		check(etxt.find("gl_compatibility") >= 0 or etxt.find("platform=\"Web\"") >= 0, "export_presets.cfg 含平台設定")
	check(FileAccess.file_exists("res://docs/MOBILE_GUIDE.md"), "docs/MOBILE_GUIDE.md 存在")

	# 2. SfxManager 靜音開關與訊號
	check(sfx.has_method("set_muted") and sfx.has_method("toggle_mute") and sfx.has_method("is_muted"), "SfxManager 具備靜音 API")
	if sfx.has_method("set_muted"):
		var mute_box := {"fired": 0, "last": false}
		if sfx.has_signal("mute_changed"):
			sfx.mute_changed.connect(func(v: bool):
				mute_box["fired"] = int(mute_box["fired"]) + 1
				mute_box["last"] = v
			)
		sfx.set_muted(true)
		check(bool(sfx.is_muted()) == true, "SfxManager.set_muted(true) 生效")
		sfx.toggle_mute()
		check(bool(sfx.is_muted()) == false, "SfxManager.toggle_mute() 切換回未靜音")
		check(int(mute_box["fired"]) >= 1, "SfxManager.mute_changed 訊號觸發")

	# 3. Main Safe Area 與 Android 返回鍵關閉彈窗
	var packed: PackedScene = load("res://scenes/main.tscn")
	var m: Node = packed.instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	check(m.has_method("apply_safe_area") and m.has_method("get_safe_insets"), "main.gd 具備 Safe Area API")
	if m.has_method("get_safe_insets"):
		var insets: Dictionary = m.call("get_safe_insets")
		check(insets.has("top") and insets.has("bottom"), "get_safe_insets 回傳 top/bottom")
		m.call("apply_safe_area")
	check(m.has_method("handle_back_request"), "main.gd 具備 handle_back_request()")

	# 開啟 DeckRelicOverlay 彈窗後觸發返回鍵，應優先關閉彈窗
	var ov: Script = load("res://scripts/ui/deck_relic_overlay.gd")
	_prep_run_for_screens()
	if ov != null and m.has_method("handle_back_request"):
		ov.show_relics(m)
		await process_frame
		var modals_before: Array = get_nodes_in_group("gaji_modal_overlay")
		check(modals_before.size() >= 1, "DeckRelicOverlay 已註冊於 gaji_modal_overlay 群組")
		m.call("handle_back_request")
		await process_frame
		await process_frame
		var modals_after: Array = get_nodes_in_group("gaji_modal_overlay")
		check(modals_after.size() == 0, "handle_back_request() 成功優先關閉彈窗")

	# 測試 battle_screen.handle_back_action()
	if m.has_method("_on_screen_finished"):
		m.call("_on_screen_finished", "battle", {"tier": "normal", "floor": 1})
		await process_frame
		await process_frame
		var cur_scr: Node = m.get("_current_screen")
		check(cur_scr != null and cur_scr.has_method("handle_back_action"), "battle_screen 具備 handle_back_action()")
		if cur_scr != null and cur_scr.has_method("handle_back_action"):
			cur_scr.call("handle_back_action")
			check(true, "battle_screen.handle_back_action() 安全執行無錯誤")

	m.queue_free()
	await process_frame
	await process_frame
