# 核心戰鬥引擎（無 UI 相依，支援無頭模式自動化測試與完整 Slay-the-Spire 規則）
extends Node

const EnemyInstanceScript = preload("res://scripts/combat/enemy_instance.gd")
const SummonInstanceScript = preload("res://scripts/combat/summon_instance.gd")

const MAX_HAND_SIZE: int = 8
const MAX_SUMMONS: int = 3

signal state_changed()
signal floating_text_requested(target_key: String, text: String, color: Color)
signal hit_feedback_requested(target_key: String, kind: String)
signal combat_log(msg: String)
signal battle_won(rewards: Dictionary)
signal battle_lost()

# 玩家戰鬥狀態
var player_hp: int = 70
var player_max_hp: int = 70
var player_block: int = 0
var energy: int = 3
var max_energy: int = 3
var player_strength: int = 0
var player_thorns: int = 0
var player_weak: int = 0
var player_vulnerable: int = 0
var player_poison: int = 0
var double_next_card: int = 0

# 牌堆（每張牌皆為戰鬥用獨立 Dictionary 副本）
var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []
var exhaust_pile: Array = []

# 場上實體
var enemies: Array = []
var summons: Array = []

# 戰鬥進度資訊
var turn_number: int = 0
var floor_num: int = 1
var tier: String = "normal"
var is_battle_over: bool = false
var battle_result: String = ""
var player_turn_active: bool = false
var cards_played_this_turn: int = 0
var combat_gold_bonus: int = 0
var combat_fragments_bonus: int = 0

# 內部防遞迴與減益追蹤旗標
var _in_heal_trigger: bool = false
var _in_damage_trigger: bool = false
var _had_vuln_before_enemy_turn: bool = false
var _uid_counter: int = 0

# 可選相依注入（預設自動讀取 Autoload）
var _override_game_state: Object = null
var _override_data_registry: Object = null
var _override_sfx: Object = null


func set_dependencies(gs: Object, dr: Object, sfx: Object = null) -> void:
	_override_game_state = gs
	_override_data_registry = dr
	_override_sfx = sfx


func _get_game_state() -> Object:
	if _override_game_state != null:
		return _override_game_state
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("/root/GameState")
	return null


func _get_data_registry() -> Object:
	if _override_data_registry != null:
		return _override_data_registry
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("/root/DataRegistry")
	return null


func _get_sfx() -> Object:
	if _override_sfx != null:
		return _override_sfx
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("/root/SfxManager")
	return null


func _play_sfx(sfx_name: String) -> void:
	var sfx: Object = _get_sfx()
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", sfx_name)


func start_combat(battle_tier: String = "normal", current_floor: int = 1, custom_enemies: Array = []) -> void:
	tier = battle_tier
	floor_num = maxi(1, current_floor)
	is_battle_over = false
	battle_result = ""
	player_turn_active = false
	turn_number = 1
	cards_played_this_turn = 0
	combat_gold_bonus = 0
	combat_fragments_bonus = 0

	player_block = 0
	player_strength = 0
	player_thorns = 0
	player_weak = 0
	player_vulnerable = 0
	player_poison = 0
	double_next_card = 0

	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	exhaust_pile.clear()
	enemies.clear()
	summons.clear()

	var gs: Object = _get_game_state()
	var dr: Object = _get_data_registry()

	# 同步玩家生命與起始能量
	if gs != null:
		player_max_hp = maxi(1, int(gs.get("max_hp")))
		player_hp = clampi(int(gs.get("hp")), 1, player_max_hp)
		max_energy = maxi(1, int(gs.call("get_starting_energy"))) if gs.has_method("get_starting_energy") else 3
	else:
		player_max_hp = 70
		player_hp = 70
		max_energy = 3
	energy = max_energy

	# 建立敵人實例
	var enemy_defs: Array = []
	if not custom_enemies.is_empty():
		enemy_defs = custom_enemies
	elif dr != null and dr.has_method("get_enemy_for_floor"):
		var fetched: Variant = dr.call("get_enemy_for_floor", floor_num, tier)
		if fetched is Array:
			enemy_defs = fetched

	if enemy_defs.is_empty():
		enemy_defs = [{
			"id": "fallback_bag_sprite",
			"name": "袋角灰塵精",
			"tier": tier,
			"max_hp": 32 + floor_num * 3,
			"icon": "cockroach",
			"color": "#6b4226",
			"taunt": "「這只茄芷袋裡藏的可不只菜錢喔！」",
			"intents": [
				{"type": "attack", "value": 7, "label": "猛撲"},
				{"type": "defend_buff", "block": 6, "strength": 1, "label": "捲起灰塵"},
			],
		}]

	for i in range(enemy_defs.size()):
		var def_dict: Dictionary = enemy_defs[i] if enemy_defs[i] is Dictionary else {}
		var inst: RefCounted = EnemyInstanceScript.new(def_dict, "enemy_%d" % i)
		enemies.append(inst)

	# 從玩家牌組建立抽牌堆
	_build_draw_pile_from_deck()
	draw_pile.shuffle()

	# 套用永久記憶升級的起始格擋
	var starting_blk: int = 0
	if gs != null and gs.has_method("get_meta_bonus"):
		starting_blk = int(gs.call("get_meta_bonus", "starting_block"))
	if starting_blk > 0:
		gain_player_block(starting_blk, false)
		combat_log.emit("記憶加成：開場獲得 %d 點格擋。" % starting_blk)

	# 起始抽牌
	var start_draw: int = 5
	if gs != null and gs.has_method("get_starting_draw"):
		start_draw = maxi(1, int(gs.call("get_starting_draw")))
	draw_cards(start_draw)

	# 觸發開場遺物與回合開始遺物
	_trigger_relics("combat_start")
	_trigger_relics("turn_start")

	if not is_battle_over:
		player_turn_active = true
		var enemy_names: Array = []
		for e in enemies:
			enemy_names.append(e.enemy_name)
		combat_log.emit("第 %d 層開戰！遭遇：%s" % [floor_num, "、".join(enemy_names)])
	state_changed.emit()


func _build_draw_pile_from_deck() -> void:
	var gs: Object = _get_game_state()
	var dr: Object = _get_data_registry()
	var raw_deck: Array = []
	if gs != null and gs.get("deck") is Array:
		raw_deck = gs.get("deck")

	for entry in raw_deck:
		if not (entry is Dictionary):
			continue
		var card_id: String = str(entry.get("id", entry.get("card_id", "")))
		var upgraded: bool = bool(entry.get("upgraded", false))
		var card_data: Dictionary = {}
		if dr != null and dr.has_method("get_card") and not card_id.is_empty():
			card_data = dr.call("get_card", card_id, upgraded)
		if card_data.is_empty():
			card_data = entry.duplicate(true)
		var combat_card: Dictionary = _make_combat_card(card_data, str(entry.get("uid", "")), upgraded)
		draw_pile.append(combat_card)

	# 若測試環境牌組為空，放幾張基本測試牌避免無法操作
	if draw_pile.is_empty() and dr != null and dr.has_method("get_all_cards"):
		var all_cards: Variant = dr.call("get_all_cards")
		if all_cards is Array and not all_cards.is_empty():
			for idx in range(mini(8, all_cards.size())):
				if all_cards[idx] is Dictionary:
					draw_pile.append(_make_combat_card(all_cards[idx], "", false))


func _make_combat_card(card_data: Dictionary, deck_uid: String = "", upgraded: bool = false) -> Dictionary:
	_uid_counter += 1
	var copy: Dictionary = card_data.duplicate(true)
	copy["combat_uid"] = deck_uid if not deck_uid.is_empty() else "c_%d" % _uid_counter
	# 注意：原始卡牌資料的 upgraded 可能是字典（升級版內容），戰鬥副本一律改存布林旗標
	copy["upgraded"] = upgraded
	copy["cost_reduction"] = 0
	return copy


func get_card_effective_cost(card: Dictionary) -> int:
	var base_cost: int = int(card.get("cost", 0))
	var reduction: int = int(card.get("cost_reduction", 0))
	return maxi(0, base_cost - reduction)


func can_play_card(hand_index: int, target_enemy_index: int = -1) -> bool:
	if is_battle_over or not player_turn_active:
		return false
	if hand_index < 0 or hand_index >= hand.size():
		return false
	var card: Dictionary = hand[hand_index]
	var cost: int = get_card_effective_cost(card)
	if energy < cost:
		return false
	var target_mode: String = str(card.get("target", "self"))
	if target_mode == "enemy":
		var resolved_idx: int = _resolve_target_enemy_index(target_enemy_index)
		if resolved_idx < 0:
			return false
	return true


func get_first_alive_enemy_index() -> int:
	for i in range(enemies.size()):
		if enemies[i].is_alive():
			return i
	return -1


func get_alive_enemies() -> Array:
	var alive: Array = []
	for e in enemies:
		if e.is_alive():
			alive.append(e)
	return alive


func _resolve_target_enemy_index(preferred_index: int) -> int:
	if preferred_index >= 0 and preferred_index < enemies.size() and enemies[preferred_index].is_alive():
		return preferred_index
	return get_first_alive_enemy_index()


func draw_cards(count: int) -> int:
	var drawn: int = 0
	for _i in range(maxi(0, count)):
		if hand.size() >= MAX_HAND_SIZE:
			combat_log.emit("手牌已達上限（%d 張）！" % MAX_HAND_SIZE)
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_reshuffle_discard_into_draw()
		if draw_pile.is_empty():
			break
		var next_card: Dictionary = draw_pile.pop_back()
		next_card["cost_reduction"] = 0
		hand.append(next_card)
		drawn += 1
	return drawn


func _reshuffle_discard_into_draw() -> void:
	for card in discard_pile:
		card["cost_reduction"] = 0
		draw_pile.append(card)
	discard_pile.clear()
	draw_pile.shuffle()
	combat_log.emit("棄牌堆已洗回抽牌堆。")


func play_card(hand_index: int, target_enemy_index: int = -1) -> bool:
	if not can_play_card(hand_index, target_enemy_index):
		return false

	var card: Dictionary = hand[hand_index]
	var cost: int = get_card_effective_cost(card)
	var card_name: String = str(card.get("name", "卡牌"))
	var category: String = str(card.get("category", ""))
	var target_mode: String = str(card.get("target", "self"))
	var resolved_enemy_idx: int = _resolve_target_enemy_index(target_enemy_index)

	energy -= cost
	hand.remove_at(hand_index)
	cards_played_this_turn += 1
	var gs_play: Object = _get_game_state()
	if gs_play != null and gs_play.get("run_stats") is Dictionary:
		var stats: Dictionary = gs_play.get("run_stats")
		stats["cards_played"] = int(stats.get("cards_played", 0)) + 1
	_play_sfx("card_play")

	# 判斷是否觸發「複製下一張牌」效果（須於執行自身效果前先讀取，避免複製到自己剛掛上的旗標）
	var executions: int = 1
	if double_next_card > 0:
		double_next_card -= 1
		executions = 2
		combat_log.emit("雙倍發動！【%s】效果觸發兩次！" % card_name)
	else:
		combat_log.emit("打出【%s】（消耗 %d 能量）。" % [card_name, cost])

	var effects: Variant = card.get("effects", [])
	for exec_round in range(executions):
		if is_battle_over:
			break
		if exec_round > 0 and target_mode == "enemy":
			resolved_enemy_idx = _resolve_target_enemy_index(resolved_enemy_idx)
		if effects is Array:
			for eff in effects:
				if is_battle_over:
					break
				if eff is Dictionary:
					_apply_card_effect(eff, target_mode, resolved_enemy_idx)

	# 移入消耗堆或棄牌堆
	card["cost_reduction"] = 0
	if bool(card.get("exhaust", false)):
		exhaust_pile.append(card)
		combat_log.emit("【%s】已消耗。" % card_name)
	else:
		discard_pile.append(card)

	# 觸發依卡牌類型發動的遺物
	if not is_battle_over:
		match category:
			"food":
				_trigger_relics("on_play_food")
			"animal":
				_trigger_relics("on_play_animal")
			"plant":
				_trigger_relics("on_play_plant")
			"item":
				_trigger_relics("on_play_item")

	_check_battle_end()
	state_changed.emit()
	return true


func calculate_card_damage(base_value: int, target_enemy: RefCounted = null) -> int:
	var dmg: float = float(maxi(0, base_value + player_strength))
	if player_weak > 0:
		dmg = floor(dmg * 0.75)
	if target_enemy != null and target_enemy.vulnerable > 0:
		dmg = floor(dmg * 1.5)
	return maxi(0, int(dmg))


func _apply_card_effect(effect: Dictionary, card_target_mode: String, target_enemy_idx: int) -> void:
	var eff_type: String = str(effect.get("type", ""))
	var val: int = int(effect.get("value", 0))
	var is_all: bool = bool(effect.get("all", false)) or card_target_mode == "all_enemies"

	match eff_type:
		"damage":
			var hits: int = maxi(1, int(effect.get("hits", 1)))
			for _h in range(hits):
				if is_battle_over:
					break
				if is_all:
					for enemy in get_alive_enemies():
						var dmg: int = calculate_card_damage(val, enemy)
						_deal_damage_to_enemy(enemy, dmg, false)
				else:
					var idx: int = _resolve_target_enemy_index(target_enemy_idx)
					if idx >= 0:
						var enemy: RefCounted = enemies[idx]
						if enemy.is_alive():
							var dmg: int = calculate_card_damage(val, enemy)
							_deal_damage_to_enemy(enemy, dmg, false)

		"block":
			gain_player_block(val)

		"heal":
			heal_player(val, true)

		"poison":
			if is_all:
				for enemy in get_alive_enemies():
					_apply_poison_to_enemy(enemy, val)
			else:
				var idx: int = _resolve_target_enemy_index(target_enemy_idx)
				if idx >= 0:
					_apply_poison_to_enemy(enemies[idx], val)

		"weak":
			if is_all:
				for enemy in get_alive_enemies():
					enemy.apply_weak(val)
					floating_text_requested.emit(enemy.uid, "虛弱 +%d" % val, Color("#9b59b6"))
					hit_feedback_requested.emit(enemy.uid, "debuff")
			else:
				var idx: int = _resolve_target_enemy_index(target_enemy_idx)
				if idx >= 0:
					enemies[idx].apply_weak(val)
					floating_text_requested.emit(enemies[idx].uid, "虛弱 +%d" % val, Color("#9b59b6"))
					hit_feedback_requested.emit(enemies[idx].uid, "debuff")

		"vulnerable":
			if is_all:
				for enemy in get_alive_enemies():
					enemy.apply_vulnerable(val)
					floating_text_requested.emit(enemy.uid, "脆弱 +%d" % val, Color("#e67e22"))
					hit_feedback_requested.emit(enemy.uid, "debuff")
			else:
				var idx: int = _resolve_target_enemy_index(target_enemy_idx)
				if idx >= 0:
					enemies[idx].apply_vulnerable(val)
					floating_text_requested.emit(enemies[idx].uid, "脆弱 +%d" % val, Color("#e67e22"))
					hit_feedback_requested.emit(enemies[idx].uid, "debuff")

		"strength":
			player_strength += val
			floating_text_requested.emit("player", "力量 +%d" % val, Color("#f39c12"))
			hit_feedback_requested.emit("player", "buff")
			combat_log.emit("獲得 %d 點力量！" % val)

		"thorns":
			player_thorns += val
			floating_text_requested.emit("player", "反傷 +%d" % val, Color("#27ae60"))
			hit_feedback_requested.emit("player", "buff")
			combat_log.emit("獲得 %d 層荊棘反傷！" % val)

		"draw":
			var drawn: int = draw_cards(val)
			if drawn > 0:
				floating_text_requested.emit("player", "抽 %d 張牌" % drawn, Color("#3498db"))

		"energy":
			energy += val
			floating_text_requested.emit("player", "+%d 能量" % val, Color("#f1c40f"))
			combat_log.emit("恢復 %d 點能量！" % val)

		"summon":
			_handle_summon(effect)

		"cleanse":
			var had_debuff: bool = (player_weak > 0 or player_vulnerable > 0 or player_poison > 0)
			player_weak = 0
			player_vulnerable = 0
			player_poison = 0
			_play_sfx("heal")
			floating_text_requested.emit("player", "淨化完成！" if had_debuff else "神清氣爽", Color("#1abc9c"))
			hit_feedback_requested.emit("player", "buff")
			combat_log.emit("清除了身上所有負面狀態！")

		"discard_draw":
			var to_discard: int = maxi(0, int(effect.get("discard", 1)))
			var to_draw: int = maxi(0, int(effect.get("draw", 1)))
			var discarded_count: int = 0
			for _d in range(to_discard):
				if hand.is_empty():
					break
				var dropped: Dictionary = hand.pop_front()
				dropped["cost_reduction"] = 0
				discard_pile.append(dropped)
				discarded_count += 1
			var drawn_count: int = draw_cards(to_draw)
			combat_log.emit("棄掉 %d 張手牌，抽出 %d 張新牌。" % [discarded_count, drawn_count])
			if drawn_count > 0:
				floating_text_requested.emit("player", "換牌 +%d" % drawn_count, Color("#3498db"))

		"damage_per_summon":
			var count: int = summons.size()
			if count <= 0:
				combat_log.emit("場上沒有神獸，無法造成額外傷害。")
				return
			var raw_dmg: int = val * count
			if is_all:
				for enemy in get_alive_enemies():
					var dmg: int = calculate_card_damage(raw_dmg, enemy)
					_deal_damage_to_enemy(enemy, dmg, false)
			else:
				var idx: int = _resolve_target_enemy_index(target_enemy_idx)
				if idx >= 0:
					var enemy: RefCounted = enemies[idx]
					var dmg: int = calculate_card_damage(raw_dmg, enemy)
					_deal_damage_to_enemy(enemy, dmg, false)

		"damage_per_poison":
			if is_all:
				for enemy in get_alive_enemies():
					if enemy.poison > 0:
						var raw_p: int = val * enemy.poison
						var dmg: int = calculate_card_damage(raw_p, enemy)
						_deal_damage_to_enemy(enemy, dmg, false)
			else:
				var idx: int = _resolve_target_enemy_index(target_enemy_idx)
				if idx >= 0:
					var enemy: RefCounted = enemies[idx]
					if enemy.poison > 0:
						var raw_p: int = val * enemy.poison
						var dmg: int = calculate_card_damage(raw_p, enemy)
						_deal_damage_to_enemy(enemy, dmg, false)
					else:
						combat_log.emit("%s 尚未中毒，引爆傷害為 0。" % enemy.enemy_name)

		"copy_next_card":
			var stacks: int = maxi(1, val)
			double_next_card += stacks
			floating_text_requested.emit("player", "下張牌雙倍！", Color("#f1c40f"))
			hit_feedback_requested.emit("player", "buff")
			combat_log.emit("下一張打出的卡牌將發動兩次！")

		"reduce_hand_cost":
			var reduce_amt: int = maxi(1, val)
			for card in hand:
				card["cost_reduction"] = int(card.get("cost_reduction", 0)) + reduce_amt
			floating_text_requested.emit("player", "手牌耗能 -%d" % reduce_amt, Color("#00d2d3"))
			combat_log.emit("目前手牌耗能降低 %d 點（本回合有效）！" % reduce_amt)

		_:
			combat_log.emit("未知卡牌效果類型：%s" % eff_type)


func _handle_summon(effect: Dictionary) -> void:
	var sid: String = str(effect.get("summon_id", "taiwan_animal"))
	var sname: String = str(effect.get("summon_name", "台灣神獸"))
	_play_sfx("summon")

	# 若已有同款神獸：刷新回合並微幅強化數值
	for i in range(summons.size()):
		if summons[i].summon_id == sid:
			summons[i].refresh_and_boost(effect)
			floating_text_requested.emit("summon_%d" % i, "強化！Lv.%d" % summons[i].level, Color("#f1c40f"))
			hit_feedback_requested.emit("summon_%d" % i, "summon")
			combat_log.emit("【%s】氣勢大漲！回合刷新並獲得強化！" % sname)
			return

	var new_summon: RefCounted = SummonInstanceScript.new(effect)
	if summons.size() < MAX_SUMMONS:
		summons.append(new_summon)
		var slot_idx: int = summons.size() - 1
		floating_text_requested.emit("summon_%d" % slot_idx, "召喚 %s！" % sname, Color("#2ecc71"))
		hit_feedback_requested.emit("summon_%d" % slot_idx, "summon")
		combat_log.emit("召喚了【%s】（持續 %d 回合）！" % [sname, new_summon.duration])
	else:
		# 3 格已滿時替換剩餘回合最少的神獸
		var replace_idx: int = 0
		for i in range(1, summons.size()):
			if summons[i].duration < summons[replace_idx].duration:
				replace_idx = i
		var old_name: String = summons[replace_idx].summon_name
		summons[replace_idx] = new_summon
		floating_text_requested.emit("summon_%d" % replace_idx, "接棒 %s！" % sname, Color("#2ecc71"))
		hit_feedback_requested.emit("summon_%d" % replace_idx, "summon")
		combat_log.emit("神獸欄位已滿，【%s】接替【%s】上場！" % [sname, old_name])


func _deal_damage_to_enemy(enemy: RefCounted, amount: int, bypass_block: bool = false) -> Dictionary:
	if enemy == null or not enemy.is_alive() or amount <= 0:
		return {"hp_lost": 0, "blocked": 0, "killed": false}
	var res: Dictionary = enemy.take_damage(amount, bypass_block)
	var hp_lost: int = int(res["hp_lost"])
	var blocked: int = int(res["blocked"])
	if hp_lost > 0:
		_play_sfx("hit")
		floating_text_requested.emit(enemy.uid, "-%d" % hp_lost, Color("#ff6b6b"))
		hit_feedback_requested.emit(enemy.uid, "damage")
	elif blocked > 0:
		_play_sfx("block")
		floating_text_requested.emit(enemy.uid, "格擋 %d" % blocked, Color("#74b9ff"))
		hit_feedback_requested.emit(enemy.uid, "block")

	if bool(res["killed"]):
		combat_log.emit("擊敗了【%s】！" % enemy.enemy_name)
		var gs_kill: Object = _get_game_state()
		if gs_kill != null and gs_kill.get("run_stats") is Dictionary:
			var kstats: Dictionary = gs_kill.get("run_stats")
			kstats["enemies_defeated"] = int(kstats.get("enemies_defeated", 0)) + 1
			if enemy.tier == "elite":
				kstats["elites_defeated"] = int(kstats.get("elites_defeated", 0)) + 1
		_trigger_relics("on_kill")
		_check_battle_end()
	return res


func _apply_poison_to_enemy(enemy: RefCounted, amount: int) -> void:
	if enemy == null or not enemy.is_alive() or amount <= 0:
		return
	enemy.apply_poison(amount)
	_play_sfx("poison")
	floating_text_requested.emit(enemy.uid, "毒 +%d" % amount, Color("#2ecc71"))
	hit_feedback_requested.emit(enemy.uid, "poison")


func gain_player_block(amount: int, play_audio: bool = true) -> void:
	if amount <= 0:
		return
	player_block += amount
	if play_audio:
		_play_sfx("block")
	floating_text_requested.emit("player", "+%d 格擋" % amount, Color("#5dade2"))
	hit_feedback_requested.emit("player", "block")


func heal_player(amount: int, allow_relic_trigger: bool = true) -> int:
	if amount <= 0 or player_hp <= 0:
		return 0
	var before: int = player_hp
	player_hp = mini(player_max_hp, player_hp + amount)
	var healed: int = player_hp - before
	_sync_hp_to_game_state()
	_play_sfx("heal")
	if healed > 0:
		floating_text_requested.emit("player", "+%d 生命" % healed, Color("#2ecc71"))
		hit_feedback_requested.emit("player", "heal")
		combat_log.emit("回復了 %d 點生命。" % healed)
	else:
		floating_text_requested.emit("player", "生命已滿", Color("#2ecc71"))
	if allow_relic_trigger and not _in_heal_trigger and healed > 0:
		_in_heal_trigger = true
		_trigger_relics("on_heal")
		_in_heal_trigger = false
	return healed


func damage_player(amount: int, bypass_block: bool = false) -> Dictionary:
	if amount <= 0 or is_battle_over:
		return {"hp_lost": 0, "blocked": 0}
	var remaining: int = amount
	var blocked: int = 0
	if not bypass_block and player_block > 0:
		blocked = mini(player_block, remaining)
		player_block -= blocked
		remaining -= blocked

	var hp_lost: int = mini(player_hp, remaining)
	player_hp -= hp_lost
	_sync_hp_to_game_state()

	if hp_lost > 0:
		_play_sfx("hit")
		floating_text_requested.emit("player", "-%d" % hp_lost, Color("#ff4757"))
		hit_feedback_requested.emit("player", "damage")
		if not _in_damage_trigger and player_hp > 0:
			_in_damage_trigger = true
			_trigger_relics("on_take_damage")
			_in_damage_trigger = false
	elif blocked > 0:
		_play_sfx("block")
		floating_text_requested.emit("player", "完美格擋！", Color("#74b9ff"))
		hit_feedback_requested.emit("player", "block")

	_check_battle_end()
	return {"hp_lost": hp_lost, "blocked": blocked}


func _sync_hp_to_game_state() -> void:
	var gs: Object = _get_game_state()
	if gs != null:
		gs.set("hp", player_hp)


# 完整同步結束回合（無頭測試與直接呼叫使用）
func end_player_turn() -> void:
	if is_battle_over or not player_turn_active:
		return
	resolve_player_turn_end()
	if is_battle_over:
		return
	for i in range(enemies.size()):
		if is_battle_over:
			break
		resolve_single_enemy_turn(i)
	if not is_battle_over:
		start_next_player_turn()


# 階段 1：結束玩家回合、觸發回合結束遺物與神獸行動、棄置手牌
func resolve_player_turn_end() -> void:
	if is_battle_over or not player_turn_active:
		return
	player_turn_active = false
	double_next_card = 0
	_had_vuln_before_enemy_turn = (player_vulnerable > 0)

	# 觸發回合結束遺物
	_trigger_relics("turn_end")
	if is_battle_over:
		state_changed.emit()
		return

	# 所有在場台灣神獸依序行動
	_resolve_summons_end_of_turn()
	if is_battle_over:
		state_changed.emit()
		return

	# 棄置剩餘手牌
	while not hand.is_empty():
		var card: Dictionary = hand.pop_back()
		card["cost_reduction"] = 0
		discard_pile.append(card)

	# 玩家虛弱於玩家回合結束後遞減
	if player_weak > 0:
		player_weak -= 1

	_check_battle_end()
	state_changed.emit()


func _resolve_summons_end_of_turn() -> void:
	var expired_indices: Array = []
	for i in range(summons.size()):
		if is_battle_over:
			break
		var s: RefCounted = summons[i]
		var target_idx: int = get_first_alive_enemy_index()

		if s.atk > 0 and target_idx >= 0:
			var target_enemy: RefCounted = enemies[target_idx]
			var dmg: float = float(s.atk)
			if target_enemy.vulnerable > 0:
				dmg = floor(dmg * 1.5)
			combat_log.emit("神獸【%s】出擊！" % s.summon_name)
			_deal_damage_to_enemy(target_enemy, maxi(1, int(dmg)), false)

		if not is_battle_over and s.poison > 0:
			target_idx = get_first_alive_enemy_index()
			if target_idx >= 0:
				_apply_poison_to_enemy(enemies[target_idx], s.poison)

		if not is_battle_over and s.block > 0:
			gain_player_block(s.block)

		if not is_battle_over and s.heal > 0:
			heal_player(s.heal, true)

		if s.tick_duration():
			expired_indices.append(i)

	# 由後往前移除到期神獸
	for j in range(expired_indices.size() - 1, -1, -1):
		var idx: int = int(expired_indices[j])
		if idx >= 0 and idx < summons.size():
			var gone_name: String = summons[idx].summon_name
			summons.remove_at(idx)
			combat_log.emit("【%s】功成身退，鑽回茄芷袋休息。" % gone_name)


# 階段 2：單一敵人執行中毒結算與當前意圖
func resolve_single_enemy_turn(enemy_index: int) -> void:
	if is_battle_over or enemy_index < 0 or enemy_index >= enemies.size():
		return
	var enemy: RefCounted = enemies[enemy_index]
	if not enemy.is_alive():
		return

	# 敵人回合開始：先結算中毒（無視格擋）
	if enemy.poison > 0:
		var p_res: Dictionary = enemy.process_poison_tick()
		var p_dmg: int = int(p_res["damage"])
		if p_dmg > 0:
			_play_sfx("poison")
			floating_text_requested.emit(enemy.uid, "-%d 毒" % p_dmg, Color("#2ecc71"))
			hit_feedback_requested.emit(enemy.uid, "poison")
			combat_log.emit("【%s】毒發受到 %d 點傷害！" % [enemy.enemy_name, p_dmg])
		if bool(p_res["killed"]):
			combat_log.emit("【%s】毒發身亡！" % enemy.enemy_name)
			var gs_pkill: Object = _get_game_state()
			if gs_pkill != null and gs_pkill.get("run_stats") is Dictionary:
				var pkstats: Dictionary = gs_pkill.get("run_stats")
				pkstats["enemies_defeated"] = int(pkstats.get("enemies_defeated", 0)) + 1
				if enemy.tier == "elite":
					pkstats["elites_defeated"] = int(pkstats.get("elites_defeated", 0)) + 1
			_trigger_relics("on_kill")
			_check_battle_end()
			state_changed.emit()
			return

	# 敵人清除自身格擋並執行意圖
	enemy.clear_block()
	var intent: Dictionary = enemy.get_current_intent()
	var intent_type: String = str(intent.get("type", "attack"))
	var intent_label: String = str(intent.get("label", "攻擊"))
	var val: int = int(intent.get("value", 0))
	var hits: int = maxi(1, int(intent.get("hits", 1)))
	var blk: int = int(intent.get("block", 0))
	var str_val: int = int(intent.get("strength", 0))
	var heal_val: int = int(intent.get("heal", 0))
	var debuff_type: String = str(intent.get("debuff", ""))
	var debuff_val: int = maxi(1, int(intent.get("debuff_value", 1)))

	match intent_type:
		"attack", "heavy_attack":
			combat_log.emit("【%s】施展「%s」！" % [enemy.enemy_name, intent_label])
			_execute_enemy_attack(enemy, val, hits)

		"defend":
			var defend_amt: int = blk if blk > 0 else val
			enemy.gain_block(defend_amt)
			_play_sfx("block")
			floating_text_requested.emit(enemy.uid, "+%d 格擋" % defend_amt, Color("#5dade2"))
			hit_feedback_requested.emit(enemy.uid, "block")
			combat_log.emit("【%s】使用「%s」，獲得 %d 點格擋。" % [enemy.enemy_name, intent_label, defend_amt])

		"attack_defend":
			combat_log.emit("【%s】施展「%s」，攻守兼備！" % [enemy.enemy_name, intent_label])
			_execute_enemy_attack(enemy, val, hits)
			if enemy.is_alive() and not is_battle_over and blk > 0:
				enemy.gain_block(blk)
				floating_text_requested.emit(enemy.uid, "+%d 格擋" % blk, Color("#5dade2"))
				hit_feedback_requested.emit(enemy.uid, "block")

		"attack_debuff":
			combat_log.emit("【%s】施展「%s」！" % [enemy.enemy_name, intent_label])
			_execute_enemy_attack(enemy, val, hits)
			if not is_battle_over and enemy.is_alive():
				_apply_debuff_to_player(debuff_type, debuff_val)

		"defend_buff":
			if blk > 0:
				enemy.gain_block(blk)
				floating_text_requested.emit(enemy.uid, "+%d 格擋" % blk, Color("#5dade2"))
			if str_val != 0:
				enemy.apply_strength(str_val)
				floating_text_requested.emit(enemy.uid, "力量 +%d" % str_val, Color("#f39c12"))
			hit_feedback_requested.emit(enemy.uid, "buff")
			combat_log.emit("【%s】使用「%s」（格擋 %d、力量 +%d）。" % [enemy.enemy_name, intent_label, blk, str_val])

		"buff":
			if str_val != 0:
				enemy.apply_strength(str_val)
				floating_text_requested.emit(enemy.uid, "力量 +%d" % str_val, Color("#f39c12"))
			if heal_val > 0:
				var healed: int = enemy.heal(heal_val)
				if healed > 0:
					floating_text_requested.emit(enemy.uid, "+%d 生命" % healed, Color("#2ecc71"))
			hit_feedback_requested.emit(enemy.uid, "buff")
			combat_log.emit("【%s】施展「%s」，氣勢暴漲！" % [enemy.enemy_name, intent_label])

		_:
			_execute_enemy_attack(enemy, maxi(4, val), 1)

	if not is_battle_over and enemy.is_alive():
		enemy.advance_intent()
		enemy.decay_debuffs()

	_check_battle_end()
	state_changed.emit()


func _execute_enemy_attack(enemy: RefCounted, base_value: int, hits: int) -> void:
	for _h in range(hits):
		if is_battle_over or not enemy.is_alive():
			break
		var dmg: int = enemy.calculate_intent_damage(base_value, player_vulnerable)
		damage_player(dmg, false)
		# 觸發玩家反傷（荊棘）
		if not is_battle_over and player_thorns > 0 and enemy.is_alive():
			combat_log.emit("荊棘反傷！彈回 %d 點傷害給【%s】！" % [player_thorns, enemy.enemy_name])
			_deal_damage_to_enemy(enemy, player_thorns, false)


func _apply_debuff_to_player(debuff_type: String, amount: int) -> void:
	if amount <= 0:
		return
	match debuff_type:
		"weak":
			player_weak += amount
			floating_text_requested.emit("player", "虛弱 +%d" % amount, Color("#9b59b6"))
			hit_feedback_requested.emit("player", "debuff")
		"vulnerable":
			player_vulnerable += amount
			floating_text_requested.emit("player", "脆弱 +%d" % amount, Color("#e67e22"))
			hit_feedback_requested.emit("player", "debuff")
		"poison":
			player_poison += amount
			_play_sfx("poison")
			floating_text_requested.emit("player", "中毒 +%d" % amount, Color("#2ecc71"))
			hit_feedback_requested.emit("player", "poison")


# 階段 3：所有敵人行動完畢，進入下一玩家回合
func start_next_player_turn() -> void:
	if is_battle_over:
		return

	# 玩家脆弱於敵方行動完畢後遞減（確保當回合剛被施加的脆弱可維持到下個敵方回合）
	if _had_vuln_before_enemy_turn and player_vulnerable > 0:
		player_vulnerable -= 1
	_had_vuln_before_enemy_turn = false

	# 若玩家身上有中毒，於新回合開始結算
	if player_poison > 0:
		var p_dmg: int = player_poison
		player_poison = maxi(0, player_poison - 1)
		combat_log.emit("玩家毒發受到 %d 點傷害！" % p_dmg)
		damage_player(p_dmg, true)
		if is_battle_over:
			state_changed.emit()
			return

	turn_number += 1
	player_block = 0
	energy = max_energy
	cards_played_this_turn = 0
	double_next_card = 0

	var gs: Object = _get_game_state()
	var base_draw: int = 5
	if gs != null and gs.has_method("get_starting_draw"):
		base_draw = maxi(1, int(gs.call("get_starting_draw")))
	draw_cards(base_draw)

	_trigger_relics("turn_start")

	if not is_battle_over:
		player_turn_active = true
		combat_log.emit("── 第 %d 回合 ──" % turn_number)
	state_changed.emit()


func _trigger_relics(trigger_name: String) -> void:
	var gs: Object = _get_game_state()
	var dr: Object = _get_data_registry()
	if gs == null or dr == null:
		return
	var owned_relics: Variant = gs.get("relics")
	if not (owned_relics is Array):
		return

	for relic_entry in owned_relics:
		var relic_id: String = ""
		if relic_entry is String:
			relic_id = relic_entry
		elif relic_entry is Dictionary:
			relic_id = str(relic_entry.get("id", ""))
		if relic_id.is_empty():
			continue

		var relic: Dictionary = dr.call("get_relic", relic_id) if dr.has_method("get_relic") else {}
		if relic.is_empty():
			continue
		if str(relic.get("trigger", "")) != trigger_name:
			continue

		var relic_name: String = str(relic.get("name", "阿嬤舊物"))
		var effect: Variant = relic.get("effect", {})
		if effect is Dictionary:
			var primary_type: String = str(effect.get("type", ""))
			var primary_val: int = int(effect.get("value", 0))
			if not primary_type.is_empty() and primary_val != 0:
				_execute_relic_effect(primary_type, primary_val, relic_name)

			var extra_type: String = str(effect.get("extra_type", ""))
			var extra_val: int = int(effect.get("extra_value", 0))
			if not extra_type.is_empty() and extra_val != 0:
				_execute_relic_effect(extra_type, extra_val, relic_name)


func _execute_relic_effect(eff_type: String, val: int, relic_name: String) -> void:
	var gs: Object = _get_game_state()
	match eff_type:
		"draw":
			var drawn: int = draw_cards(val)
			if drawn > 0:
				combat_log.emit("遺物【%s】觸發：抽 %d 張牌。" % [relic_name, drawn])
		"block":
			gain_player_block(val)
			combat_log.emit("遺物【%s】觸發：獲得 %d 點格擋。" % [relic_name, val])
		"heal":
			heal_player(val, true)
			combat_log.emit("遺物【%s】觸發：回復 %d 點生命。" % [relic_name, val])
		"energy":
			energy += val
			floating_text_requested.emit("player", "+%d 能量" % val, Color("#f1c40f"))
			combat_log.emit("遺物【%s】觸發：獲得 %d 點能量。" % [relic_name, val])
		"strength":
			player_strength += val
			floating_text_requested.emit("player", "力量 +%d" % val, Color("#f39c12"))
			combat_log.emit("遺物【%s】觸發：獲得 %d 點力量。" % [relic_name, val])
		"poison_all":
			for enemy in get_alive_enemies():
				_apply_poison_to_enemy(enemy, val)
			combat_log.emit("遺物【%s】觸發：全體敵人中毒 +%d。" % [relic_name, val])
		"damage_all":
			combat_log.emit("遺物【%s】觸發：全體敵人受到 %d 點傷害！" % [relic_name, val])
			for enemy in get_alive_enemies():
				_deal_damage_to_enemy(enemy, val, false)
		"thorns":
			player_thorns += val
			floating_text_requested.emit("player", "反傷 +%d" % val, Color("#27ae60"))
			combat_log.emit("遺物【%s】觸發：獲得 %d 層反傷。" % [relic_name, val])
		"gold":
			combat_gold_bonus += val
			if gs != null and gs.has_method("change_gold"):
				gs.call("change_gold", val)
			_play_sfx("coin")
			floating_text_requested.emit("player", "+%d 銅板" % val, Color("#f1c40f"))
			combat_log.emit("遺物【%s】觸發：獲得 %d 枚銅板。" % [relic_name, val])
		"fragments":
			combat_fragments_bonus += val
			if gs != null and gs.has_method("add_fragments"):
				gs.call("add_fragments", val)
			floating_text_requested.emit("player", "+%d 記憶碎片" % val, Color("#a29bfe"))
			combat_log.emit("遺物【%s】觸發：獲得 %d 個記憶碎片。" % [relic_name, val])
		"max_hp":
			pass


func _check_battle_end() -> void:
	if is_battle_over:
		return
	if player_hp <= 0:
		is_battle_over = true
		player_turn_active = false
		battle_result = "defeat"
		_play_sfx("defeat")
		combat_log.emit("體力耗盡……你被茄芷袋吐回現實的床上了！")
		battle_lost.emit()
		return

	if get_alive_enemies().is_empty():
		is_battle_over = true
		player_turn_active = false
		battle_result = "victory"
		_play_sfx("victory")
		var rewards: Dictionary = _build_victory_rewards()
		combat_log.emit("戰鬥勝利！獲得 %d 銅板、%d 記憶碎片！" % [int(rewards["gold"]), int(rewards["fragments"])])
		battle_won.emit(rewards)


func _build_victory_rewards() -> Dictionary:
	var gs: Object = _get_game_state()
	var dr: Object = _get_data_registry()
	var frag_bonus_pct: int = 0
	if gs != null and gs.has_method("get_meta_bonus"):
		frag_bonus_pct = int(gs.call("get_meta_bonus", "fragment_bonus"))

	var gold_reward: int = 16 + floor_num * 2 + randi_range(0, 6)
	var base_frag: int = 4 + floori(float(floor_num) / 3.0)
	var relic_reward: Dictionary = {}
	var is_boss: bool = (tier == "boss" or floor_num >= 15)

	if tier == "elite":
		gold_reward = 32 + floor_num * 2 + randi_range(0, 8)
		base_frag = 12 + floori(float(floor_num) / 2.0)
		if dr != null and dr.has_method("get_random_relic"):
			var owned: Array = gs.get("relics") if (gs != null and gs.get("relics") is Array) else []
			var r: Variant = dr.call("get_random_relic", owned)
			if r is Dictionary:
				relic_reward = r
	elif is_boss:
		gold_reward = 80
		base_frag = 35

	var frag_reward: int = maxi(1, roundi(float(base_frag) * (1.0 + float(frag_bonus_pct) / 100.0)))

	var card_choices: Array = []
	if not is_boss and dr != null and dr.has_method("get_random_cards"):
		var fetched: Variant = dr.call("get_random_cards", 3, "", true)
		if fetched is Array:
			card_choices = fetched

	return {
		"gold": gold_reward,
		"fragments": frag_reward,
		"relic": relic_reward,
		"card_choices": card_choices,
		"is_boss": is_boss,
		"tier": tier,
		"floor": floor_num,
	}
