extends Node
## DataRegistry — 遊戲靜態資料登錄中心
## 負責安全載入 res://data/ 下的所有卡牌、遺物、敵人、年代、渡口事件與記憶碎片升級資料。

const CARD_FILES := [
	"res://data/cards_food.json",
	"res://data/cards_animal.json",
	"res://data/cards_plant.json",
	"res://data/cards_item.json",
]
const RELICS_FILE := "res://data/relics.json"
const ENEMIES_FILE := "res://data/enemies.json"
const EVENTS_FILE := "res://data/events.json"
const META_UPGRADES_FILE := "res://data/meta_upgrades.json"

var _cards_by_id: Dictionary = {}
var _cards_ordered: Array = []
var _cards_by_category: Dictionary = {
	"food": [],
	"animal": [],
	"plant": [],
	"item": [],
}
var _relics_by_id: Dictionary = {}
var _relics_ordered: Array = []
var _eras_by_floor: Dictionary = {}
var _eras_ordered: Array = []
var _enemies_all: Array = []
var _events_all: Array = []
var _meta_upgrades: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	reload_all()


## 重新載入所有 JSON 資料檔案（支援熱重載或測試環境重複呼叫）
func reload_all() -> void:
	_cards_by_id.clear()
	_cards_ordered.clear()
	for cat in _cards_by_category.keys():
		_cards_by_category[cat] = []
	_relics_by_id.clear()
	_relics_ordered.clear()
	_eras_by_floor.clear()
	_eras_ordered.clear()
	_enemies_all.clear()
	_events_all.clear()
	_meta_upgrades.clear()

	_load_cards()
	_load_relics()
	_load_enemies_and_eras()
	_load_events()
	_load_meta_upgrades()


func _load_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("[DataRegistry] 找不到資料檔案：%s" % path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("[DataRegistry] 無法開啟資料檔案：%s（錯誤碼 %d）" % [path, FileAccess.get_open_error()])
		return null
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		push_warning("[DataRegistry] 資料檔案為空：%s" % path)
		return null
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_warning("[DataRegistry] JSON 解析失敗：%s（第 %d 行：%s）" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


func _load_cards() -> void:
	for path in CARD_FILES:
		var parsed: Variant = _load_json_file(path)
		if typeof(parsed) != TYPE_ARRAY:
			continue
		for item in parsed:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var card_id := str(item.get("id", ""))
			if card_id.is_empty():
				continue
			var card_copy: Dictionary = item.duplicate(true)
			_cards_by_id[card_id] = card_copy
			_cards_ordered.append(card_id)
			var cat := str(card_copy.get("category", ""))
			if not _cards_by_category.has(cat):
				_cards_by_category[cat] = []
			_cards_by_category[cat].append(card_id)


func _load_relics() -> void:
	var parsed: Variant = _load_json_file(RELICS_FILE)
	if typeof(parsed) != TYPE_ARRAY:
		return
	for item in parsed:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var relic_id := str(item.get("id", ""))
		if relic_id.is_empty():
			continue
		var relic_copy: Dictionary = item.duplicate(true)
		_relics_by_id[relic_id] = relic_copy
		_relics_ordered.append(relic_id)


func _load_enemies_and_eras() -> void:
	var parsed: Variant = _load_json_file(ENEMIES_FILE)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var eras: Variant = parsed.get("eras", [])
	if typeof(eras) == TYPE_ARRAY:
		for era in eras:
			if typeof(era) != TYPE_DICTIONARY:
				continue
			var era_copy: Dictionary = era.duplicate(true)
			var floor_num := int(era_copy.get("floor", 0))
			if floor_num > 0:
				_eras_by_floor[floor_num] = era_copy
				_eras_ordered.append(era_copy)
	var enemies: Variant = parsed.get("enemies", [])
	if typeof(enemies) == TYPE_ARRAY:
		for enemy in enemies:
			if typeof(enemy) != TYPE_DICTIONARY:
				continue
			_enemies_all.append(enemy.duplicate(true))


func _load_events() -> void:
	var parsed: Variant = _load_json_file(EVENTS_FILE)
	if typeof(parsed) != TYPE_ARRAY:
		return
	for item in parsed:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		_events_all.append(item.duplicate(true))


func _load_meta_upgrades() -> void:
	var parsed: Variant = _load_json_file(META_UPGRADES_FILE)
	if typeof(parsed) != TYPE_ARRAY:
		return
	for item in parsed:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		_meta_upgrades.append(item.duplicate(true))


## 取得單張卡牌資料；upgraded=true 時合併升級後的 name/cost/description/effects，並保留核心欄位
func get_card(card_id: String, upgraded: bool = false) -> Dictionary:
	if not _cards_by_id.has(card_id):
		return {}
	var raw: Dictionary = _cards_by_id[card_id]
	var result: Dictionary = {
		"id": str(raw.get("id", card_id)),
		"name": str(raw.get("name", card_id)),
		"category": str(raw.get("category", "food")),
		"rarity": str(raw.get("rarity", "common")),
		"cost": int(raw.get("cost", 1)),
		"target": str(raw.get("target", "enemy")),
		"description": str(raw.get("description", "")),
		"flavor": str(raw.get("flavor", "")),
		"icon": str(raw.get("icon", "rice_bowl")),
		"exhaust": bool(raw.get("exhaust", false)),
		"effects": (raw.get("effects", []) as Array).duplicate(true),
		"upgraded": false,
		"is_upgraded": false,
	}
	var up_spec: Variant = raw.get("upgraded", null)
	if typeof(up_spec) == TYPE_DICTIONARY:
		result["upgrade_spec"] = (up_spec as Dictionary).duplicate(true)
		if upgraded:
			var up_dict: Dictionary = up_spec
			if up_dict.has("name"):
				result["name"] = str(up_dict["name"])
			else:
				result["name"] = result["name"] + "+"
			if up_dict.has("cost"):
				result["cost"] = int(up_dict["cost"])
			if up_dict.has("description"):
				result["description"] = str(up_dict["description"])
			if up_dict.has("effects") and typeof(up_dict["effects"]) == TYPE_ARRAY:
				result["effects"] = (up_dict["effects"] as Array).duplicate(true)
			if up_dict.has("target"):
				result["target"] = str(up_dict["target"])
			if up_dict.has("exhaust"):
				result["exhaust"] = bool(up_dict["exhaust"])
			result["upgraded"] = true
			result["is_upgraded"] = true
	elif upgraded:
		result["name"] = result["name"] + "+"
		result["upgraded"] = true
		result["is_upgraded"] = true
	return result


## 取得全部卡牌（回傳深拷貝陣列）
func get_all_cards() -> Array:
	var out: Array = []
	for card_id in _cards_ordered:
		out.append(get_card(card_id, false))
	return out


## 依分類取得卡牌（"food" / "animal" / "plant" / "item"）
func get_cards_by_category(category: String) -> Array:
	var out: Array = []
	var ids: Array = _cards_by_category.get(category, [])
	for card_id in ids:
		out.append(get_card(card_id, false))
	return out


## 隨機抽取不重複的卡牌
func get_random_cards(count: int, category: String = "", exclude_starter: bool = true) -> Array:
	if count <= 0:
		return []
	var pool_ids: Array = []
	var source_ids: Array = _cards_by_category.get(category, []) if not category.is_empty() else _cards_ordered
	for card_id in source_ids:
		var raw: Dictionary = _cards_by_id.get(card_id, {})
		if exclude_starter and str(raw.get("rarity", "")) == "starter":
			continue
		pool_ids.append(card_id)
	# 若排除起始牌後牌池為空，退回使用完整來源
	if pool_ids.is_empty() and exclude_starter:
		pool_ids = source_ids.duplicate()
	_shuffle_array(pool_ids)
	var out: Array = []
	var take: int = mini(count, pool_ids.size())
	for i in range(take):
		out.append(get_card(str(pool_ids[i]), false))
	return out


## 取得單一遺物資料
func get_relic(relic_id: String) -> Dictionary:
	if not _relics_by_id.has(relic_id):
		return {}
	return (_relics_by_id[relic_id] as Dictionary).duplicate(true)


## 取得所有遺物資料
func get_all_relics() -> Array:
	var out: Array = []
	for relic_id in _relics_ordered:
		out.append(get_relic(relic_id))
	return out


## 隨機取得一個未排除的遺物（優先排除 starter 稀有度）
func get_random_relic(exclude_ids: Array = []) -> Dictionary:
	var excluded_set: Dictionary = {}
	for item in exclude_ids:
		if typeof(item) == TYPE_DICTIONARY:
			excluded_set[str((item as Dictionary).get("id", ""))] = true
		else:
			excluded_set[str(item)] = true

	var pool: Array = []
	var fallback_pool: Array = []
	for relic_id in _relics_ordered:
		if excluded_set.has(relic_id):
			continue
		var relic: Dictionary = _relics_by_id[relic_id]
		if str(relic.get("rarity", "")) == "starter":
			fallback_pool.append(relic_id)
		else:
			pool.append(relic_id)
	if pool.is_empty():
		pool = fallback_pool
	if pool.is_empty():
		return {}
	var chosen_id: String = str(pool[_rng.randi_range(0, pool.size() - 1)])
	return get_relic(chosen_id)


## 取得指定樓層對應的台灣年代資訊（1..15）
func get_era(floor_num: int) -> Dictionary:
	var clamped: int = clampi(floor_num, 1, 15)
	if _eras_by_floor.has(clamped):
		return (_eras_by_floor[clamped] as Dictionary).duplicate(true)
	if not _eras_ordered.is_empty():
		var idx: int = clampi(clamped - 1, 0, _eras_ordered.size() - 1)
		return (_eras_ordered[idx] as Dictionary).duplicate(true)
	return {
		"floor": clamped,
		"year": "懷舊年代",
		"title": "第 %d 層・茄芷袋深處" % clamped,
		"subtitle": "紅綠藍的尼龍網紋在微光中閃爍，引領你一步步靠近袋底。",
	}


## 依樓層與階級（"normal" / "elite" / "boss"）回傳該場戰鬥的敵人陣列
func get_enemy_for_floor(floor_num: int, tier: String) -> Array:
	var norm_tier := tier.to_lower()
	if norm_tier == "boss" or floor_num >= 15:
		var boss_exact := _filter_enemies("boss", floor_num)
		if not boss_exact.is_empty():
			return [boss_exact[0].duplicate(true)]
		var any_boss := _filter_enemies("boss", -1)
		if not any_boss.is_empty():
			return [any_boss[0].duplicate(true)]
		return []

	if norm_tier == "elite":
		var elite_pool := _filter_enemies("elite", floor_num)
		if elite_pool.is_empty():
			elite_pool = _filter_enemies_closest("elite", floor_num)
		if elite_pool.is_empty():
			elite_pool = _filter_enemies("normal", floor_num)
		if elite_pool.is_empty():
			return []
		var picked: Dictionary = elite_pool[_rng.randi_range(0, elite_pool.size() - 1)]
		return [picked.duplicate(true)]

	# normal 戰鬥：第 1~2 層出 1 隻（教學友善），第 3 層起依樓層機率出 1~2 隻
	var normal_pool := _filter_enemies("normal", floor_num)
	if normal_pool.is_empty():
		normal_pool = _filter_enemies_closest("normal", floor_num)
	if normal_pool.is_empty():
		return []

	var count := 1
	if floor_num >= 3 and floor_num <= 6:
		count = 2 if _rng.randf() < 0.45 else 1
	elif floor_num >= 7:
		count = 2 if _rng.randf() < 0.65 else 1

	var result: Array = []
	var shuffled := normal_pool.duplicate()
	_shuffle_array(shuffled)
	for i in range(count):
		var src: Dictionary = shuffled[i % shuffled.size()]
		result.append(src.duplicate(true))
	return result


func _filter_enemies(tier: String, floor_num: int) -> Array:
	var out: Array = []
	for enemy in _enemies_all:
		if str(enemy.get("tier", "")) != tier:
			continue
		if floor_num < 0:
			out.append(enemy)
			continue
		var floors: Variant = enemy.get("floors", [])
		if typeof(floors) == TYPE_ARRAY:
			for f in floors:
				if int(f) == floor_num:
					out.append(enemy)
					break
	return out


func _filter_enemies_closest(tier: String, floor_num: int) -> Array:
	var best_dist := 999
	var out: Array = []
	for enemy in _enemies_all:
		if str(enemy.get("tier", "")) != tier:
			continue
		var floors: Variant = enemy.get("floors", [])
		var dist := 999
		if typeof(floors) == TYPE_ARRAY and not (floors as Array).is_empty():
			for f in floors:
				dist = mini(dist, absi(int(f) - floor_num))
		else:
			dist = 100
		if dist < best_dist:
			best_dist = dist
			out = [enemy]
		elif dist == best_dist:
			out.append(enemy)
	return out


## 隨機取得一個渡口 NPC 事件（優先排除已看過的事件 ID）
func get_random_event(exclude_ids: Array = []) -> Dictionary:
	if _events_all.is_empty():
		return {}
	var excluded_set: Dictionary = {}
	for eid in exclude_ids:
		excluded_set[str(eid)] = true
	var pool: Array = []
	for ev in _events_all:
		var eid := str(ev.get("id", ""))
		if not excluded_set.has(eid):
			pool.append(ev)
	if pool.is_empty():
		pool = _events_all
	var picked: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
	return picked.duplicate(true)


## 取得全部記憶碎片永久升級項目
func get_meta_upgrades() -> Array:
	var out: Array = []
	for item in _meta_upgrades:
		out.append((item as Dictionary).duplicate(true))
	return out


## 依 ID 取得單一記憶碎片升級項目
func get_meta_upgrade(upgrade_id: String) -> Dictionary:
	for item in _meta_upgrades:
		if str((item as Dictionary).get("id", "")) == upgrade_id:
			return (item as Dictionary).duplicate(true)
	return {}


func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
