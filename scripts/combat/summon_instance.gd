# 台灣神獸召喚物實例（最多同時存在 3 格，每回合結束自動觸發效果）
extends RefCounted

var summon_id: String = ""
var summon_name: String = "台灣小神獸"
var summon_icon: String = "animal"
var duration: int = 2
var max_duration: int = 2
var atk: int = 0
var block: int = 0
var poison: int = 0
var heal: int = 0
var passive_desc: String = ""
var level: int = 1


func _init(data: Dictionary = {}) -> void:
	summon_id = str(data.get("summon_id", "default_summon"))
	summon_name = str(data.get("summon_name", "台灣特有種"))
	summon_icon = str(data.get("summon_icon", "animal"))
	duration = maxi(1, int(data.get("duration", 2)))
	max_duration = duration
	atk = maxi(0, int(data.get("atk", 0)))
	block = maxi(0, int(data.get("block", 0)))
	poison = maxi(0, int(data.get("poison", 0)))
	heal = maxi(0, int(data.get("heal", 0)))
	passive_desc = str(data.get("passive_desc", ""))
	level = 1


func refresh_and_boost(data: Dictionary) -> void:
	# 若場上已有相同神獸：刷新回合數並小幅強化各項數值
	var incoming_dur: int = maxi(1, int(data.get("duration", duration)))
	duration = maxi(duration, incoming_dur)
	max_duration = maxi(max_duration, duration)
	level += 1

	var in_atk: int = maxi(0, int(data.get("atk", 0)))
	var in_block: int = maxi(0, int(data.get("block", 0)))
	var in_poison: int = maxi(0, int(data.get("poison", 0)))
	var in_heal: int = maxi(0, int(data.get("heal", 0)))

	if atk > 0 or in_atk > 0:
		atk = maxi(atk, in_atk) + 2
	if block > 0 or in_block > 0:
		block = maxi(block, in_block) + 2
	if poison > 0 or in_poison > 0:
		poison = maxi(poison, in_poison) + 1
	if heal > 0 or in_heal > 0:
		heal = maxi(heal, in_heal) + 1

	var new_desc: String = str(data.get("passive_desc", ""))
	if not new_desc.is_empty():
		passive_desc = new_desc


func tick_duration() -> bool:
	duration -= 1
	return duration <= 0


func get_effect_summary() -> String:
	var parts: Array = []
	if atk > 0:
		parts.append("攻%d" % atk)
	if block > 0:
		parts.append("盾%d" % block)
	if poison > 0:
		parts.append("毒%d" % poison)
	if heal > 0:
		parts.append("回%d" % heal)
	if parts.is_empty():
		return passive_desc if not passive_desc.is_empty() else "待命支援"
	return " ".join(parts)


func to_dict() -> Dictionary:
	return {
		"summon_id": summon_id,
		"summon_name": summon_name,
		"summon_icon": summon_icon,
		"duration": duration,
		"max_duration": max_duration,
		"atk": atk,
		"block": block,
		"poison": poison,
		"heal": heal,
		"passive_desc": passive_desc,
		"level": level,
	}
