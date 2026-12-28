# 敵人實例（單場戰鬥中的敵人狀態與意圖控制）
extends RefCounted

var uid: String = ""
var id: String = ""
var enemy_name: String = "神秘袋中妖"
var tier: String = "normal"
var icon: String = "enemy"
var accent_color: Color = Color("#8c4a32")
var taunt: String = ""

var max_hp: int = 30
var hp: int = 30
var block: int = 0
var strength: int = 0
var poison: int = 0
var weak: int = 0
var vulnerable: int = 0

var intents: Array = []
var intent_index: int = 0


func _init(data: Dictionary = {}, instance_uid: String = "enemy_0") -> void:
	uid = instance_uid
	id = str(data.get("id", "unknown_enemy"))
	enemy_name = str(data.get("name", "袋中怪客"))
	tier = str(data.get("tier", "normal"))
	icon = str(data.get("icon", "enemy"))
	taunt = str(data.get("taunt", ""))

	var raw_color: String = str(data.get("color", "#8c4a32"))
	if Color.html_is_valid(raw_color):
		accent_color = Color(raw_color)
	else:
		accent_color = Color("#8c4a32")

	max_hp = maxi(1, int(data.get("max_hp", 30)))
	hp = max_hp
	block = 0
	strength = 0
	poison = 0
	weak = 0
	vulnerable = 0

	intents = []
	var raw_intents: Variant = data.get("intents", [])
	if raw_intents is Array:
		for item in raw_intents:
			if item is Dictionary:
				intents.append(item.duplicate(true))

	if intents.is_empty():
		intents.append({"type": "attack", "value": 6, "label": "猛烈衝撞"})
	intent_index = 0


func is_alive() -> bool:
	return hp > 0


func get_current_intent() -> Dictionary:
	if intents.is_empty():
		return {"type": "attack", "value": 6, "label": "猛烈衝撞"}
	return intents[intent_index % intents.size()]


func advance_intent() -> void:
	if intents.is_empty():
		return
	intent_index = (intent_index + 1) % intents.size()


func calculate_intent_damage(base_value: int, player_vulnerable: int = 0) -> int:
	var dmg: float = float(maxi(0, base_value + strength))
	if weak > 0:
		dmg = floor(dmg * 0.75)
	if player_vulnerable > 0:
		dmg = floor(dmg * 1.5)
	return maxi(0, int(dmg))


func get_intent_summary(player_vulnerable: int = 0) -> Dictionary:
	var intent: Dictionary = get_current_intent()
	var intent_type: String = str(intent.get("type", "attack"))
	var label_text: String = str(intent.get("label", "行動"))
	var hits: int = maxi(1, int(intent.get("hits", 1)))
	var val: int = int(intent.get("value", 0))
	var blk: int = int(intent.get("block", 0))
	var str_val: int = int(intent.get("strength", 0))
	var heal_val: int = int(intent.get("heal", 0))
	var debuff_type: String = str(intent.get("debuff", ""))
	var debuff_val: int = int(intent.get("debuff_value", 1))

	var calc_dmg: int = calculate_intent_damage(val, player_vulnerable)
	var dmg_text: String = str(calc_dmg) if hits <= 1 else "%d×%d" % [calc_dmg, hits]

	match intent_type:
		"attack":
			return {
				"icon": "⚔️",
				"label": label_text,
				"detail": "⚔️ %s %s" % [label_text, dmg_text],
				"color": Color("#e05a47"),
				"type": intent_type,
			}
		"heavy_attack":
			return {
				"icon": "💥",
				"label": label_text,
				"detail": "💥 %s %s" % [label_text, dmg_text],
				"color": Color("#ff4757"),
				"type": intent_type,
			}
		"defend":
			var defend_amt: int = blk if blk > 0 else val
			return {
				"icon": "🛡️",
				"label": label_text,
				"detail": "🛡️ %s 格擋 %d" % [label_text, defend_amt],
				"color": Color("#4a90d9"),
				"type": intent_type,
			}
		"attack_defend":
			return {
				"icon": "⚔️🛡️",
				"label": label_text,
				"detail": "⚔️ %s %s / 🛡️%d" % [label_text, dmg_text, blk],
				"color": Color("#e67e22"),
				"type": intent_type,
			}
		"attack_debuff":
			var debuff_cn: String = _debuff_name_cn(debuff_type)
			return {
				"icon": "⚔️☠️",
				"label": label_text,
				"detail": "⚔️ %s %s + %s%d" % [label_text, dmg_text, debuff_cn, debuff_val],
				"color": Color("#c0392b"),
				"type": intent_type,
			}
		"defend_buff":
			return {
				"icon": "🛡️💪",
				"label": label_text,
				"detail": "🛡️ %s 盾%d 力量+%d" % [label_text, blk, str_val],
				"color": Color("#2ecc71"),
				"type": intent_type,
			}
		"buff":
			var parts: Array = []
			if str_val > 0:
				parts.append("力量+%d" % str_val)
			if heal_val > 0:
				parts.append("回血%d" % heal_val)
			if parts.is_empty():
				parts.append("強化")
			return {
				"icon": "✨",
				"label": label_text,
				"detail": "✨ %s %s" % [label_text, " ".join(parts)],
				"color": Color("#f1c40f"),
				"type": intent_type,
			}
		_:
			return {
				"icon": "❓",
				"label": label_text,
				"detail": "❓ %s" % label_text,
				"color": Color("#bdc3c7"),
				"type": intent_type,
			}


func take_damage(amount: int, bypass_block: bool = false) -> Dictionary:
	if not is_alive() or amount <= 0:
		return {"hp_lost": 0, "blocked": 0, "killed": false}

	var remaining: int = amount
	var blocked: int = 0
	if not bypass_block and block > 0:
		blocked = mini(block, remaining)
		block -= blocked
		remaining -= blocked

	var hp_lost: int = mini(hp, remaining)
	hp -= hp_lost
	var killed: bool = hp <= 0
	return {"hp_lost": hp_lost, "blocked": blocked, "killed": killed}


func gain_block(amount: int) -> void:
	if amount > 0 and is_alive():
		block += amount


func clear_block() -> void:
	block = 0


func heal(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	var before: int = hp
	hp = mini(max_hp, hp + amount)
	return hp - before


func apply_poison(amount: int) -> void:
	if amount > 0 and is_alive():
		poison += amount


func apply_weak(amount: int) -> void:
	if amount > 0 and is_alive():
		weak += amount


func apply_vulnerable(amount: int) -> void:
	if amount > 0 and is_alive():
		vulnerable += amount


func apply_strength(amount: int) -> void:
	if is_alive():
		strength += amount


func process_poison_tick() -> Dictionary:
	if not is_alive() or poison <= 0:
		return {"damage": 0, "killed": false}
	var tick_dmg: int = poison
	var res: Dictionary = take_damage(tick_dmg, true)
	poison = maxi(0, poison - 1)
	return {"damage": int(res["hp_lost"]), "killed": bool(res["killed"])}


func decay_debuffs() -> void:
	if weak > 0:
		weak -= 1
	if vulnerable > 0:
		vulnerable -= 1


func _debuff_name_cn(debuff_type: String) -> String:
	match debuff_type:
		"weak":
			return "虛弱"
		"vulnerable":
			return "脆弱"
		"poison":
			return "中毒"
		_:
			return "減益"


func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"id": id,
		"name": enemy_name,
		"tier": tier,
		"hp": hp,
		"max_hp": max_hp,
		"block": block,
		"strength": strength,
		"poison": poison,
		"weak": weak,
		"vulnerable": vulnerable,
		"intent_index": intent_index,
	}
