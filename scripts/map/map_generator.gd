extends RefCounted
## Act 1（15 層）茄芷袋分支地圖生成器（Slay the Spire 風格 DAG）
## 確保每一層（1..14）有 2~3 條路徑，所有節點皆可通往下一層並匯聚至第 15 層「萬界魔王」。

const TOTAL_FLOORS: int = 15

## 生成完整的 Act 1 15 層地圖資料結構
static func generate_act1_map() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var floors_data: Array = []
	var nodes_by_id: Dictionary = {}

	# 第一步：決定每一層的節點數量與初步類型
	var floor_node_lists: Array = []
	for floor_num in range(1, TOTAL_FLOORS + 1):
		var lane_count: int = 1
		if floor_num < TOTAL_FLOORS:
			if floor_num == 1:
				lane_count = 3
			elif floor_num == 14:
				lane_count = 2 if rng.randf() < 0.4 else 3
			else:
				lane_count = 2 if rng.randf() < 0.35 else 3

		var x_positions: Array = _compute_lane_positions(lane_count, floor_num, rng)
		var types: Array = _pick_floor_node_types(floor_num, lane_count, rng)

		var row_nodes: Array = []
		for lane_idx in range(lane_count):
			var node_id: String = "f%d_%d" % [floor_num, lane_idx]
			var node_dict: Dictionary = {
				"id": node_id,
				"floor": floor_num,
				"lane": lane_idx,
				"x_ratio": x_positions[lane_idx],
				"type": types[lane_idx],
				"next": [],
				"parents": []
			}
			row_nodes.append(node_dict)
			nodes_by_id[node_id] = node_dict

		floor_node_lists.append(row_nodes)

	# 第二步：建立不交叉且保證連通的 DAG 邊（每個節點至少有 1 條往下一層的邊，下一層每個節點至少有 1 個父節點）
	for f_idx in range(TOTAL_FLOORS - 1):
		var curr_row: Array = floor_node_lists[f_idx]
		var next_row: Array = floor_node_lists[f_idx + 1]
		var n_curr: int = curr_row.size()
		var n_next: int = next_row.size()

		if n_next == 1:
			# 第 14 層全部匯聚至第 15 層 Boss
			var boss_node: Dictionary = next_row[0]
			for c_node in curr_row:
				_link_nodes(c_node, boss_node)
			continue

		# 1. 每個當前節點連向最接近的下一層對應車道
		var primary_target: Array = []
		for i in range(n_curr):
			var j: int = 0
			if n_curr == 1:
				j = 0
			else:
				j = int(round(float(i) * float(n_next - 1) / float(n_curr - 1)))
			j = clampi(j, 0, n_next - 1)
			primary_target.append(j)
			_link_nodes(curr_row[i], next_row[j])

		# 2. 確保下一層每個節點都有父節點
		for j in range(n_next):
			var target_node: Dictionary = next_row[j]
			if target_node["parents"].is_empty():
				var best_i: int = int(round(float(j) * float(n_curr - 1) / float(max(1, n_next - 1))))
				best_i = clampi(best_i, 0, n_curr - 1)
				_link_nodes(curr_row[best_i], target_node)

		# 3. 隨機增加 1~2 條不交叉的斜向分支，讓路線選擇更有策略性
		var extra_attempts: int = rng.randi_range(1, 2)
		for _a in range(extra_attempts):
			var i: int = rng.randi_range(0, n_curr - 1)
			var base_j: int = primary_target[i]
			var dir: int = -1 if rng.randf() < 0.5 else 1
			var cand_j: int = base_j + dir
			if cand_j < 0 or cand_j >= n_next:
				cand_j = base_j - dir
			if cand_j < 0 or cand_j >= n_next:
				continue
			if not _would_cross(curr_row, next_row, i, cand_j):
				_link_nodes(curr_row[i], next_row[cand_j])

	# 第三步：調整連續相同特殊節點（避免連續兩層菁英或連續兩層商店，但保留第 1/7/14/15 層的強制節奏）
	_smooth_consecutive_types(floor_node_lists, nodes_by_id, rng)

	# 第四步：組裝每層年代資訊與起點節點
	var start_nodes: Array = []
	for node in floor_node_lists[0]:
		start_nodes.append(node["id"])

	for f_idx in range(TOTAL_FLOORS):
		var floor_num: int = f_idx + 1
		var era: Dictionary = _get_era_safe(floor_num)
		floors_data.append({
			"floor": floor_num,
			"era": era,
			"nodes": floor_node_lists[f_idx]
		})

	return {
		"act": 1,
		"total_floors": TOTAL_FLOORS,
		"floors": floors_data,
		"nodes_by_id": nodes_by_id,
		"start_nodes": start_nodes
	}


static func _compute_lane_positions(lane_count: int, floor_num: int, rng: RandomNumberGenerator) -> Array:
	if lane_count == 1:
		return [0.5]
	var positions: Array = []
	if lane_count == 2:
		var jitter_a: float = rng.randf_range(-0.04, 0.04)
		var jitter_b: float = rng.randf_range(-0.04, 0.04)
		positions.append(clampf(0.30 + jitter_a, 0.20, 0.40))
		positions.append(clampf(0.70 + jitter_b, 0.60, 0.80))
	else:
		var jitter_0: float = rng.randf_range(-0.03, 0.03)
		var jitter_1: float = rng.randf_range(-0.035, 0.035)
		var jitter_2: float = rng.randf_range(-0.03, 0.03)
		positions.append(clampf(0.20 + jitter_0, 0.15, 0.27))
		positions.append(clampf(0.50 + jitter_1, 0.43, 0.57))
		positions.append(clampf(0.80 + jitter_2, 0.73, 0.85))
	# 第 1 層略為對齊方便視覺辨識
	if floor_num == 1 and lane_count == 3:
		return [0.22, 0.50, 0.78]
	return positions


static func _pick_floor_node_types(floor_num: int, lane_count: int, rng: RandomNumberGenerator) -> Array:
	var result: Array = []
	if floor_num == 1:
		for _i in range(lane_count):
			result.append("battle")
		return result

	if floor_num == TOTAL_FLOORS:
		return ["boss"]

	if floor_num == 14:
		# 第 14 層固定為阿嬤的灶腳營火，讓玩家備戰萬界魔王
		for _i in range(lane_count):
			result.append("rest")
		return result

	if floor_num == 7:
		# 第 7 層中段整補：至少包含 1~2 個阿嬤的灶腳（rest）
		result.append("rest")
		for i in range(1, lane_count):
			var roll: float = rng.randf()
			if i == 1 and roll < 0.55:
				result.append("rest")
			elif roll < 0.78:
				result.append("shop")
			else:
				result.append("event")
		_shuffle_array(result, rng)
		return result

	if floor_num in [2, 3, 4]:
		# 前期（2-4 層）：一般戰鬥、渡口奇遇、偶爾柑仔店（尚無菁英）
		for _i in range(lane_count):
			var r: float = rng.randf()
			if r < 0.52:
				result.append("battle")
			elif r < 0.82:
				result.append("event")
			else:
				result.append("shop")
		# 確保至少有一條路是戰鬥或事件
		if not ("battle" in result) and rng.randf() < 0.65:
			result[0] = "battle"
		_shuffle_array(result, rng)
		return result

	# 中後期（5-13 層，除第 7 層）：混合菁英、渡口事件、柑仔店、灶腳休息、一般戰鬥
	for _i in range(lane_count):
		var r: float = rng.randf()
		if r < 0.34:
			result.append("battle")
		elif r < 0.56:
			result.append("event")
		elif r < 0.74:
			result.append("elite")
		elif r < 0.88:
			result.append("shop")
		else:
			result.append("rest")

	# 第 6、10、12 層提高菁英出現機率，確保整輪體驗充足的菁英挑戰
	if floor_num in [6, 10, 12] and not ("elite" in result):
		result[rng.randi_range(0, lane_count - 1)] = "elite"
	# 第 5、9 層確保柑仔店或渡口事件豐富度
	if floor_num == 5 and not ("event" in result):
		result[0] = "event"
	if floor_num == 9 and not ("shop" in result):
		result[lane_count - 1] = "shop"

	_shuffle_array(result, rng)
	return result


static func _link_nodes(parent_node: Dictionary, child_node: Dictionary) -> void:
	var child_id: String = child_node["id"]
	var parent_id: String = parent_node["id"]
	if not (child_id in parent_node["next"]):
		parent_node["next"].append(child_id)
	if not (parent_id in child_node["parents"]):
		child_node["parents"].append(parent_id)


static func _would_cross(curr_row: Array, next_row: Array, from_i: int, to_j: int) -> bool:
	# 檢查新邊 (from_i -> to_j) 是否與既有邊交叉
	for other_i in range(curr_row.size()):
		if other_i == from_i:
			continue
		var other_node: Dictionary = curr_row[other_i]
		for next_id in other_node["next"]:
			var other_j: int = _find_lane_by_id(next_row, next_id)
			if other_j < 0:
				continue
			if (other_i < from_i and other_j > to_j) or (other_i > from_i and other_j < to_j):
				return true
	return false


static func _find_lane_by_id(row: Array, target_id: String) -> int:
	for idx in range(row.size()):
		if row[idx]["id"] == target_id:
			return idx
	return -1


static func _smooth_consecutive_types(floor_node_lists: Array, nodes_by_id: Dictionary, rng: RandomNumberGenerator) -> void:
	var no_repeat_types: Array = ["elite", "shop", "rest"]
	for f_idx in range(1, TOTAL_FLOORS - 2):
		var floor_num: int = f_idx + 1
		if floor_num == 7 or floor_num == 14:
			continue
		var row: Array = floor_node_lists[f_idx]
		for node in row:
			var t: String = node["type"]
			if not (t in no_repeat_types):
				continue
			var has_same_parent: bool = false
			for pid in node["parents"]:
				if nodes_by_id.has(pid) and nodes_by_id[pid]["type"] == t:
					has_same_parent = true
					break
			if has_same_parent:
				node["type"] = "battle" if rng.randf() < 0.6 else "event"


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## 透過 SceneTree 安全讀取 DataRegistry.get_era（避免在 static 函式中直接參照 Autoload）
static func _get_era_safe(floor_num: int) -> Dictionary:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var root := (loop as SceneTree).root
		if root and root.has_node("DataRegistry"):
			var reg = root.get_node("DataRegistry")
			if reg and reg.has_method("get_era"):
				var era = reg.get_era(floor_num)
				if era is Dictionary and not era.is_empty():
					return era
	return {
		"floor": floor_num,
		"year": str(2025 - (floor_num - 1) * 5),
		"title": "第 %d 層・記憶夾層" % floor_num,
		"subtitle": "茄芷袋的紅綠藍網格裡，飄散著熟悉年代的氣味。"
	}
