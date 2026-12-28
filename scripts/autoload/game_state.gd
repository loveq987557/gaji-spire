extends Node
## GameState — 全域遊戲狀態與永久存檔管理
## 管理單局爬塔狀態（生命、銅板、牌組、遺物、地圖）與跨局記憶碎片升級進度。

const SAVE_PATH := "user://gaji_spire_save.json"
const BASE_MAX_HP := 70
const BASE_STARTING_GOLD := 99
const BASE_STARTING_ENERGY := 3
const BASE_STARTING_DRAW := 5

signal state_changed
signal hp_changed(current_hp: int, max_hp: int)
signal gold_changed(new_gold: int)
signal fragments_changed(run_fragments: int, total_fragments: int)
signal deck_changed
signal relics_changed

# 單局狀態
var max_hp: int = BASE_MAX_HP
var hp: int = BASE_MAX_HP
var gold: int = BASE_STARTING_GOLD
var run_fragments: int = 0
var current_floor: int = 0
var deck: Array = []
var relics: Array = []
var map_data: Dictionary = {}
var visited_nodes: Array = []
var current_node_id: String = ""
var seen_events: Array = []
var run_stats: Dictionary = {}
var in_run: bool = false

# 跨局永久進度（存檔於 user://gaji_spire_save.json）
var total_fragments: int = 0
var meta_levels: Dictionary = {}
var unlocked_relic_stories: Array = []
var runs_played: int = 0
var victories: int = 0

var _next_card_uid: int = 1
var _last_run_summary: Dictionary = {}


func _ready() -> void:
	load_meta()


## 開始全新的一局茄芷袋探險
func start_new_run() -> void:
	in_run = true
	current_floor = 0
	run_fragments = 0
	deck.clear()
	relics.clear()
	map_data = {}
	visited_nodes.clear()
	current_node_id = ""
	seen_events.clear()
	_next_card_uid = 1
	_last_run_summary = {}

	run_stats = {
		"floors_cleared": 0,
		"enemies_defeated": 0,
		"elites_defeated": 0,
		"cards_played": 0,
		"cards_obtained": 0,
		"gold_earned": 0,
		"fragments_earned": 0,
		"victory": false,
	}

	max_hp = BASE_MAX_HP + get_meta_bonus("max_hp")
	hp = max_hp
	gold = BASE_STARTING_GOLD + get_meta_bonus("starting_gold")

	# 起始遺物：阿嬤的紅綠藍茄芷袋
	add_relic("gaji_bag")

	# 建構 10 張跨四系均衡起始牌組
	_build_starter_deck()

	hp_changed.emit(hp, max_hp)
	gold_changed.emit(gold)
	fragments_changed.emit(run_fragments, total_fragments)
	deck_changed.emit()
	relics_changed.emit()
	state_changed.emit()


func _build_starter_deck() -> void:
	var registry := _get_registry()
	if registry == null:
		return

	var categories := ["food", "animal", "plant", "item"]
	var primary_by_cat: Dictionary = {}

	for cat in categories:
		var cat_cards: Array = registry.get_cards_by_category(cat)
		var starters: Array = []
		for card in cat_cards:
			if str(card.get("rarity", "")) == "starter":
				starters.append(card)
		# 若該分類未滿 2 張 starter，以該分類前幾張補齊
		for card in cat_cards:
			if starters.size() >= 2:
				break
			var cid := str(card.get("id", ""))
			var exists := false
			for s in starters:
				if str(s.get("id", "")) == cid:
					exists = true
					break
			if not exists:
				starters.append(card)

		var pick_count := mini(2, starters.size())
		for i in range(pick_count):
			var cid := str(starters[i].get("id", ""))
			if i == 0:
				primary_by_cat[cat] = cid
			add_card(cid, false)

	# 補足到 10 張：額外加 1 張料理基本攻與 1 張植物基本防
	if deck.size() < 10 and primary_by_cat.has("food"):
		add_card(str(primary_by_cat["food"]), false)
	if deck.size() < 10 and primary_by_cat.has("plant"):
		add_card(str(primary_by_cat["plant"]), false)


## 結算本局冒險，將記憶碎片存入永久進度並存檔
func end_run(victory: bool) -> Dictionary:
	if not in_run and not _last_run_summary.is_empty():
		return _last_run_summary.duplicate(true)

	var floor_bonus: int = maxi(current_floor, 0) * 3
	var clear_bonus: int = 40 if victory else 8
	var base_earned: int = run_fragments + floor_bonus + clear_bonus
	# fragment_bonus 為百分比加成（例：20 代表 +20%）
	var bonus_pct: int = get_meta_bonus("fragment_bonus")
	var pct_extra: int = int(round(float(base_earned) * float(bonus_pct) / 100.0))
	var bonus_fragments: int = floor_bonus + clear_bonus + pct_extra
	var total_earned: int = run_fragments + bonus_fragments

	total_fragments += total_earned
	runs_played += 1
	if victory:
		victories += 1
	run_stats["victory"] = victory
	run_stats["floors_cleared"] = maxi(int(run_stats.get("floors_cleared", 0)), current_floor)
	in_run = false

	save_meta()

	_last_run_summary = {
		"victory": victory,
		"floor_reached": current_floor,
		"run_fragments": run_fragments,
		"bonus_fragments": bonus_fragments,
		"total_earned": total_earned,
		"total_fragments": total_fragments,
		"runs_played": runs_played,
		"victories": victories,
		"deck_size": deck.size(),
		"relic_count": relics.size(),
		"stats": run_stats.duplicate(true),
	}

	fragments_changed.emit(run_fragments, total_fragments)
	state_changed.emit()
	return _last_run_summary.duplicate(true)


## 將永久進度寫入 user://gaji_spire_save.json
func save_meta() -> void:
	var payload := {
		"version": 1,
		"total_fragments": total_fragments,
		"meta_levels": meta_levels,
		"unlocked_relic_stories": unlocked_relic_stories,
		"runs_played": runs_played,
		"victories": victories,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("[GameState] 無法寫入存檔：%s（錯誤碼 %d）" % [SAVE_PATH, FileAccess.get_open_error()])
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


## 從 user://gaji_spire_save.json 讀取永久進度
func load_meta() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("[GameState] 存檔格式異常，已略過讀取。")
		return
	var data: Dictionary = json.data
	total_fragments = maxi(0, int(data.get("total_fragments", 0)))
	var loaded_levels: Variant = data.get("meta_levels", {})
	if typeof(loaded_levels) == TYPE_DICTIONARY:
		meta_levels = {}
		for k in (loaded_levels as Dictionary).keys():
			meta_levels[str(k)] = maxi(0, int((loaded_levels as Dictionary)[k]))
	var loaded_stories: Variant = data.get("unlocked_relic_stories", [])
	if typeof(loaded_stories) == TYPE_ARRAY:
		unlocked_relic_stories = []
		for rid in loaded_stories:
			var s := str(rid)
			if not s.is_empty() and not unlocked_relic_stories.has(s):
				unlocked_relic_stories.append(s)
	runs_played = maxi(0, int(data.get("runs_played", 0)))
	victories = maxi(0, int(data.get("victories", 0)))


## 購買一級記憶碎片永久升級
func buy_meta_upgrade(upgrade_id: String) -> bool:
	var registry := _get_registry()
	if registry == null:
		return false
	var spec: Dictionary = registry.get_meta_upgrade(upgrade_id)
	if spec.is_empty():
		return false
	var cur_level := get_meta_level(upgrade_id)
	var max_level := int(spec.get("max_level", 1))
	if cur_level >= max_level:
		return false
	var cost := get_meta_cost(upgrade_id)
	if cost < 0 or total_fragments < cost:
		return false
	total_fragments -= cost
	meta_levels[upgrade_id] = cur_level + 1
	save_meta()
	fragments_changed.emit(run_fragments, total_fragments)
	state_changed.emit()
	return true


## 取得指定升級目前等級
func get_meta_level(upgrade_id: String) -> int:
	return maxi(0, int(meta_levels.get(upgrade_id, 0)))


## 取得指定升級下一級所需記憶碎片（已滿級或不存在回傳 -1）
func get_meta_cost(upgrade_id: String) -> int:
	var registry := _get_registry()
	if registry == null:
		return -1
	var spec: Dictionary = registry.get_meta_upgrade(upgrade_id)
	if spec.is_empty():
		return -1
	var cur_level := get_meta_level(upgrade_id)
	var max_level := int(spec.get("max_level", 1))
	if cur_level >= max_level:
		return -1
	var base_cost := int(spec.get("base_cost", 15))
	var cost_step := int(spec.get("cost_step", 10))
	return base_cost + cur_level * cost_step


## 計算指定屬性（max_hp / starting_gold / starting_block / starting_draw / starting_energy / fragment_bonus）的總加成
func get_meta_bonus(stat: String) -> int:
	var registry := _get_registry()
	if registry == null:
		return 0
	var total := 0
	for spec in registry.get_meta_upgrades():
		if str(spec.get("stat", "")) == stat:
			var uid := str(spec.get("id", ""))
			var lvl := get_meta_level(uid)
			total += lvl * int(spec.get("value_per_level", 0))
	return total


## 將一張卡牌加入目前牌組（同時附上完整欄位與唯一 uid，方便戰鬥與 UI 共用）
func add_card(card_id: String, upgraded: bool = false) -> Dictionary:
	var registry := _get_registry()
	if registry == null:
		return {}
	var card_data: Dictionary = registry.get_card(card_id, upgraded)
	if card_data.is_empty():
		return {}
	card_data["uid"] = "card_%d" % _next_card_uid
	_next_card_uid += 1
	card_data["upgraded"] = upgraded
	card_data["is_upgraded"] = upgraded
	deck.append(card_data)
	run_stats["cards_obtained"] = int(run_stats.get("cards_obtained", 0)) + 1
	deck_changed.emit()
	state_changed.emit()
	return card_data


## 依 uid 從牌組移除指定卡牌
func remove_card_by_uid(uid: String) -> bool:
	for i in range(deck.size()):
		if str(deck[i].get("uid", "")) == uid:
			deck.remove_at(i)
			deck_changed.emit()
			state_changed.emit()
			return true
	return false


## 依 uid 升級牌組中的指定卡牌
func upgrade_card_by_uid(uid: String) -> bool:
	var registry := _get_registry()
	if registry == null:
		return false
	for i in range(deck.size()):
		var entry: Dictionary = deck[i]
		if str(entry.get("uid", "")) == uid:
			if bool(entry.get("upgraded", false)):
				return false
			var card_id := str(entry.get("id", ""))
			var upgraded_data: Dictionary = registry.get_card(card_id, true)
			if upgraded_data.is_empty():
				return false
			upgraded_data["uid"] = uid
			upgraded_data["upgraded"] = true
			upgraded_data["is_upgraded"] = true
			deck[i] = upgraded_data
			deck_changed.emit()
			state_changed.emit()
			return true
	return false


## 取得遺物並自動解鎖阿嬤舊物故事；支援取得當下觸發的被動最大生命／銅板加成
func add_relic(relic_id: String) -> bool:
	if relic_id.is_empty() or has_relic(relic_id):
		return false
	var registry := _get_registry()
	var relic_data: Dictionary = {}
	if registry != null:
		relic_data = registry.get_relic(relic_id)
		if relic_data.is_empty() and relic_id != "gaji_bag":
			return false
	relics.append(relic_id)
	if not unlocked_relic_stories.has(relic_id):
		unlocked_relic_stories.append(relic_id)
		save_meta()

	# 處理被動取得型遺物效果
	if not relic_data.is_empty():
		var trigger := str(relic_data.get("trigger", ""))
		var eff: Dictionary = relic_data.get("effect", {})
		var eff_type := str(eff.get("type", ""))
		var eff_val := int(eff.get("value", 0))
		if trigger == "passive_max_hp" or eff_type == "max_hp":
			if eff_val != 0:
				increase_max_hp(eff_val)
		if trigger == "passive_gold" and eff_type == "gold":
			if eff_val != 0:
				change_gold(eff_val)

	relics_changed.emit()
	state_changed.emit()
	return true


## 檢查是否已擁有指定遺物
func has_relic(relic_id: String) -> bool:
	return relics.has(relic_id)


## 回復玩家生命，回傳實際回復量
func heal_player(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	var actual := hp - before
	if actual > 0:
		hp_changed.emit(hp, max_hp)
		state_changed.emit()
	return actual


## 對玩家造成傷害，回傳實際扣血量
func damage_player(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := hp
	hp = maxi(0, hp - amount)
	var actual := before - hp
	if actual > 0:
		hp_changed.emit(hp, max_hp)
		state_changed.emit()
	return actual


## 增加或減少最大生命上限（若增加則同步回補等量生命）
func increase_max_hp(amount: int) -> void:
	max_hp = maxi(1, max_hp + amount)
	if amount > 0:
		hp = mini(max_hp, hp + amount)
	else:
		hp = mini(hp, max_hp)
	hp_changed.emit(hp, max_hp)
	state_changed.emit()


## 增減銅板數量
func change_gold(delta: int) -> void:
	if delta == 0:
		return
	gold = maxi(0, gold + delta)
	if delta > 0:
		run_stats["gold_earned"] = int(run_stats.get("gold_earned", 0)) + delta
	gold_changed.emit(gold)
	state_changed.emit()


## 獲得單局記憶碎片（局末結算時會匯入 total_fragments）
func add_fragments(amount: int) -> void:
	if amount <= 0:
		return
	run_fragments += amount
	run_stats["fragments_earned"] = int(run_stats.get("fragments_earned", 0)) + amount
	fragments_changed.emit(run_fragments, total_fragments)
	state_changed.emit()


## 取得每回合起始能量（基礎 3 + 記憶碎片加成）
func get_starting_energy() -> int:
	return BASE_STARTING_ENERGY + get_meta_bonus("starting_energy")


## 取得每回合起始抽牌數（基礎 5 + 記憶碎片加成）
func get_starting_draw() -> int:
	return BASE_STARTING_DRAW + get_meta_bonus("starting_draw")


## 取得每場戰鬥起始格擋（記憶碎片加成）
func get_starting_block() -> int:
	return get_meta_bonus("starting_block")


func _get_registry() -> Node:
	if get_tree() != null and get_tree().root.has_node("DataRegistry"):
		return get_tree().root.get_node("DataRegistry")
	return null
