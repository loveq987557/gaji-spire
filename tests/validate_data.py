#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
《茄芷袋尖塔》(Gaji Spire) 資料完整性驗證腳本
驗證 data/ 目錄下所有 JSON 檔案的結構、數值、型別、欄位與繁體中文品質。
"""

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"

CARD_FILES = {
    "cards_food.json": "food",
    "cards_animal.json": "animal",
    "cards_plant.json": "plant",
    "cards_item.json": "item",
}

ALLOWED_RARITIES = {"starter", "common", "uncommon", "rare"}
ALLOWED_TARGETS = {"enemy", "all_enemies", "self"}
ALLOWED_CARD_EFFECTS = {
    "damage",
    "block",
    "heal",
    "poison",
    "weak",
    "vulnerable",
    "strength",
    "thorns",
    "draw",
    "energy",
    "summon",
    "cleanse",
    "discard_draw",
    "damage_per_summon",
    "damage_per_poison",
    "copy_next_card",
    "reduce_hand_cost",
}

ALLOWED_RELIC_TRIGGERS = {
    "combat_start",
    "turn_start",
    "turn_end",
    "on_play_food",
    "on_play_animal",
    "on_play_plant",
    "on_play_item",
    "on_kill",
    "on_heal",
    "on_take_damage",
    "passive_max_hp",
    "passive_gold",
}

ALLOWED_RELIC_EFFECTS = {
    "draw",
    "block",
    "heal",
    "energy",
    "strength",
    "poison_all",
    "damage_all",
    "thorns",
    "gold",
    "max_hp",
    "fragments",
}

ALLOWED_ENEMY_TIERS = {"normal", "elite", "boss"}
ALLOWED_INTENT_TYPES = {
    "attack",
    "defend",
    "attack_defend",
    "attack_debuff",
    "defend_buff",
    "buff",
    "heavy_attack",
}
ALLOWED_DEBUFFS = {"weak", "vulnerable", "poison"}

ALLOWED_EVENT_OUTCOMES = {
    "gold",
    "heal",
    "damage",
    "max_hp",
    "fragments",
    "add_random_card",
    "upgrade_random_card",
    "remove_random_card",
    "add_random_relic",
    "nothing",
}

ALLOWED_META_STATS = {
    "max_hp",
    "starting_gold",
    "starting_block",
    "starting_draw",
    "starting_energy",
    "fragment_bonus",
}

def is_simplified_only(ch):
    """可用 GBK 編碼但無法用 Big5 (cp950) 編碼者，視為簡體專用字。"""
    if ord(ch) < 0x4E00:
        return False
    try:
        ch.encode("cp950")
        return False
    except UnicodeEncodeError:
        pass
    try:
        ch.encode("gbk")
        return True
    except UnicodeEncodeError:
        return False


PLACEHOLDER_PATTERNS = [
    re.compile(r"\bTODO\b", re.IGNORECASE),
    re.compile(r"\bTBD\b", re.IGNORECASE),
    re.compile(r"\bFIXME\b", re.IGNORECASE),
    re.compile(r"placeholder", re.IGNORECASE),
    re.compile(r"\ufffd"),
]


class ValidationReport:
    def __init__(self):
        self.errors = []
        self.warnings = []

    def error(self, source: str, msg: str):
        self.errors.append(f"[ERROR] {source}: {msg}")

    def warn(self, source: str, msg: str):
        self.warnings.append(f"[WARN]  {source}: {msg}")


def load_json(path: Path, report: ValidationReport):
    if not path.exists():
        report.error(path.name, f"檔案不存在：{path}")
        return None
    try:
        raw = path.read_text(encoding="utf-8")
    except UnicodeDecodeError as e:
        report.error(path.name, f"UTF-8 解碼失敗：{e}")
        return None
    try:
        return json.loads(raw)
    except json.JSONDecodeError as e:
        report.error(path.name, f"JSON 語法錯誤：{e}")
        return None


def check_text(source: str, field: str, text, report: ValidationReport, allow_empty: bool = False):
    if not isinstance(text, str):
        report.error(source, f"欄位 `{field}` 必須是字串，實際為 {type(text).__name__}")
        return
    if not allow_empty and not text.strip():
        report.error(source, f"欄位 `{field}` 不可為空")
        return
    for pat in PLACEHOLDER_PATTERNS:
        if pat.search(text):
            report.error(source, f"欄位 `{field}` 含有佔位符或損壞字元：{text!r}")
    found_simp = sorted(set(ch for ch in text if is_simplified_only(ch)))
    if found_simp:
        report.warn(source, f"欄位 `{field}` 偵測到疑似簡體字 {''.join(found_simp)}：{text!r}")


def validate_card_effect(source: str, eff, idx: int, report: ValidationReport):
    if not isinstance(eff, dict):
        report.error(source, f"effects[{idx}] 必須是物件")
        return
    etype = eff.get("type")
    if etype not in ALLOWED_CARD_EFFECTS:
        report.error(source, f"effects[{idx}] 不支援的效果類型：{etype!r}")
        return
    if etype == "summon":
        for req_str in ("summon_id", "summon_name", "summon_icon", "passive_desc"):
            check_text(source, f"effects[{idx}].{req_str}", eff.get(req_str), report)
        for req_int in ("duration", "atk", "block", "poison", "heal"):
            val = eff.get(req_int)
            if not isinstance(val, int) or isinstance(val, bool):
                report.error(source, f"effects[{idx}].{req_int} 必須是整數，實際為 {val!r}")
        if isinstance(eff.get("duration"), int) and eff["duration"] <= 0:
            report.error(source, f"effects[{idx}].duration 必須 > 0")
    elif etype == "discard_draw":
        for req_int in ("discard", "draw"):
            val = eff.get(req_int)
            if not isinstance(val, int) or isinstance(val, bool) or val < 0:
                report.error(source, f"effects[{idx}].{req_int} 必須是非負整數")
    else:
        val = eff.get("value")
        if not isinstance(val, int) or isinstance(val, bool):
            report.error(source, f"effects[{idx}].value 必須是整數，實際為 {val!r}")
        if etype == "damage" and "hits" in eff:
            if not isinstance(eff["hits"], int) or eff["hits"] <= 0:
                report.error(source, f"effects[{idx}].hits 必須是正整數")
        if "all" in eff and not isinstance(eff["all"], bool):
            report.error(source, f"effects[{idx}].all 必須是布林值")


def validate_cards(report: ValidationReport):
    all_ids = {}
    total_cards = 0

    # 檢查 data/ 目錄下 cards_*.json 數量必須剛好 4 個
    actual_card_files = sorted(p.name for p in DATA_DIR.glob("cards_*.json")) if DATA_DIR.exists() else []
    expected_card_files = sorted(CARD_FILES.keys())
    if actual_card_files != expected_card_files:
        report.error("cards", f"卡牌檔案清單不符：預期 {expected_card_files}，實際 {actual_card_files}")

    for filename, expected_cat in CARD_FILES.items():
        data = load_json(DATA_DIR / filename, report)
        if not isinstance(data, list):
            if data is not None:
                report.error(filename, "頂層必須是 JSON 陣列")
            continue

        if len(data) != 15:
            report.error(filename, f"必須剛好有 15 張卡牌，實際為 {len(data)} 張")

        starter_count = 0
        for i, card in enumerate(data):
            src = f"{filename}[{i}]"
            if not isinstance(card, dict):
                report.error(src, "卡牌必須是物件")
                continue

            cid = card.get("id")
            check_text(src, "id", cid, report)
            if isinstance(cid, str) and cid:
                if cid in all_ids:
                    report.error(src, f"重複的卡牌 id `{cid}`（已出現於 {all_ids[cid]}）")
                else:
                    all_ids[cid] = src
                src = f"{filename}:{cid}"

            check_text(src, "name", card.get("name"), report)
            cat = card.get("category")
            if cat != expected_cat:
                report.error(src, f"category 應為 `{expected_cat}`，實際為 {cat!r}")

            rarity = card.get("rarity")
            if rarity not in ALLOWED_RARITIES:
                report.error(src, f"無效的 rarity：{rarity!r}")
            elif rarity == "starter":
                starter_count += 1

            cost = card.get("cost")
            if not isinstance(cost, int) or isinstance(cost, bool) or cost < 0:
                report.error(src, f"cost 必須為非負整數，實際為 {cost!r}")

            target = card.get("target")
            if target not in ALLOWED_TARGETS:
                report.error(src, f"無效的 target：{target!r}")

            check_text(src, "description", card.get("description"), report)
            check_text(src, "flavor", card.get("flavor"), report)
            check_text(src, "icon", card.get("icon"), report)

            if "exhaust" in card and not isinstance(card["exhaust"], bool):
                report.error(src, f"exhaust 必須是布林值，實際為 {card['exhaust']!r}")

            effects = card.get("effects")
            if not isinstance(effects, list) or len(effects) == 0:
                report.error(src, "effects 必須是非空陣列")
            else:
                for idx, eff in enumerate(effects):
                    validate_card_effect(src, eff, idx, report)

            upgraded = card.get("upgraded")
            if not isinstance(upgraded, dict):
                report.error(src, "缺少 upgraded 物件")
            else:
                check_text(src, "upgraded.name", upgraded.get("name"), report)
                ucost = upgraded.get("cost")
                if not isinstance(ucost, int) or isinstance(ucost, bool) or ucost < 0:
                    report.error(src, f"upgraded.cost 必須為非負整數，實際為 {ucost!r}")
                check_text(src, "upgraded.description", upgraded.get("description"), report)
                ueffects = upgraded.get("effects")
                if not isinstance(ueffects, list) or len(ueffects) == 0:
                    report.error(src, "upgraded.effects 必須是非空陣列")
                else:
                    for idx, eff in enumerate(ueffects):
                        validate_card_effect(f"{src}(upgraded)", eff, idx, report)

            total_cards += 1

        if starter_count < 2:
            report.warn(filename, f"starter 卡牌僅有 {starter_count} 張（建議至少 2 張）")

    if total_cards != 60:
        report.error("cards", f"總卡牌數必須為 60，實際為 {total_cards}")
    if len(all_ids) != 60:
        report.error("cards", f"唯一卡牌 id 數必須為 60，實際為 {len(all_ids)}")
    return total_cards, len(all_ids)


def validate_relics(report: ValidationReport):
    data = load_json(DATA_DIR / "relics.json", report)
    if not isinstance(data, list):
        if data is not None:
            report.error("relics.json", "頂層必須是 JSON 陣列")
        return 0

    if len(data) < 14:
        report.error("relics.json", f"遺物數量必須至少 14 個（gaji_bag + 13+），實際為 {len(data)}")

    seen_ids = set()
    has_gaji_bag = False
    for i, relic in enumerate(data):
        src = f"relics.json[{i}]"
        if not isinstance(relic, dict):
            report.error(src, "遺物必須是物件")
            continue
        rid = relic.get("id")
        check_text(src, "id", rid, report)
        if isinstance(rid, str):
            if rid in seen_ids:
                report.error(src, f"重複遺物 id：{rid}")
            seen_ids.add(rid)
            src = f"relics.json:{rid}"
            if rid == "gaji_bag":
                has_gaji_bag = True
                if relic.get("rarity") != "starter":
                    report.error(src, f"gaji_bag 的 rarity 應為 'starter'，實際為 {relic.get('rarity')!r}")

        check_text(src, "name", relic.get("name"), report)
        check_text(src, "rarity", relic.get("rarity"), report)
        check_text(src, "icon", relic.get("icon"), report)
        check_text(src, "effect_text", relic.get("effect_text"), report)
        check_text(src, "story", relic.get("story"), report)

        trigger = relic.get("trigger")
        if trigger not in ALLOWED_RELIC_TRIGGERS:
            report.error(src, f"不支援的 trigger：{trigger!r}")

        eff = relic.get("effect")
        if not isinstance(eff, dict):
            report.error(src, "effect 必須是物件")
        else:
            etype = eff.get("type")
            if etype not in ALLOWED_RELIC_EFFECTS:
                report.error(src, f"不支援的 effect.type：{etype!r}")
            val = eff.get("value")
            if not isinstance(val, int) or isinstance(val, bool):
                report.error(src, f"effect.value 必須是整數，實際為 {val!r}")
            if "extra_type" in eff:
                if eff["extra_type"] not in ALLOWED_RELIC_EFFECTS:
                    report.error(src, f"不支援的 effect.extra_type：{eff['extra_type']!r}")
                eval2 = eff.get("extra_value")
                if not isinstance(eval2, int) or isinstance(eval2, bool):
                    report.error(src, f"effect.extra_value 必須是整數，實際為 {eval2!r}")

    if not has_gaji_bag:
        report.error("relics.json", "缺少 starter 遺物 `gaji_bag`")
    return len(data)


def validate_enemies(report: ValidationReport):
    data = load_json(DATA_DIR / "enemies.json", report)
    if not isinstance(data, dict):
        if data is not None:
            report.error("enemies.json", "頂層必須是 JSON 物件")
        return 0, 0

    eras = data.get("eras")
    if not isinstance(eras, list):
        report.error("enemies.json", "缺少 eras 陣列")
        eras = []
    else:
        if len(eras) != 15:
            report.error("enemies.json", f"eras 必須剛好 15 層，實際為 {len(eras)}")
        floors_seen = set()
        for i, era in enumerate(eras):
            src = f"enemies.json:eras[{i}]"
            if not isinstance(era, dict):
                report.error(src, "era 必須是物件")
                continue
            fl = era.get("floor")
            if not isinstance(fl, int) or fl < 1 or fl > 15:
                report.error(src, f"floor 必須是 1..15 整數，實際為 {fl!r}")
            else:
                floors_seen.add(fl)
            check_text(src, "year", era.get("year"), report)
            check_text(src, "title", era.get("title"), report)
            check_text(src, "subtitle", era.get("subtitle"), report)
        missing_era_floors = set(range(1, 16)) - floors_seen
        if missing_era_floors:
            report.error("enemies.json", f"eras 缺少樓層：{sorted(missing_era_floors)}")

    enemies = data.get("enemies")
    if not isinstance(enemies, list):
        report.error("enemies.json", "缺少 enemies 陣列")
        return len(eras), 0

    seen_ids = set()
    normal_floors = set()
    elite_floors = set()
    boss_found = False

    for i, enemy in enumerate(enemies):
        src = f"enemies.json:enemies[{i}]"
        if not isinstance(enemy, dict):
            report.error(src, "enemy 必須是物件")
            continue
        eid = enemy.get("id")
        check_text(src, "id", eid, report)
        if isinstance(eid, str):
            if eid in seen_ids:
                report.error(src, f"重複敵人 id：{eid}")
            seen_ids.add(eid)
            src = f"enemies.json:{eid}"

        check_text(src, "name", enemy.get("name"), report)
        tier = enemy.get("tier")
        if tier not in ALLOWED_ENEMY_TIERS:
            report.error(src, f"無效 tier：{tier!r}")

        floors = enemy.get("floors")
        if not isinstance(floors, list) or not floors or not all(isinstance(f, int) and 1 <= f <= 15 for f in floors):
            report.error(src, f"floors 必須為 1..15 的非空整數陣列，實際為 {floors!r}")
        else:
            if tier == "normal":
                normal_floors.update(floors)
            elif tier == "elite":
                elite_floors.update(floors)
            elif tier == "boss" and eid == "wanjie_demon_lord":
                if 15 in floors:
                    boss_found = True
                else:
                    report.error(src, "wanjie_demon_lord 必須出現在第 15 層")

        max_hp = enemy.get("max_hp")
        if not isinstance(max_hp, int) or max_hp <= 0:
            report.error(src, f"max_hp 必須為正整數，實際為 {max_hp!r}")

        check_text(src, "icon", enemy.get("icon"), report)
        check_text(src, "color", enemy.get("color"), report)
        check_text(src, "taunt", enemy.get("taunt"), report)

        intents = enemy.get("intents")
        if not isinstance(intents, list) or len(intents) == 0:
            report.error(src, "intents 必須是非空陣列")
        else:
            for j, intent in enumerate(intents):
                isrc = f"{src}.intents[{j}]"
                if not isinstance(intent, dict):
                    report.error(isrc, "intent 必須是物件")
                    continue
                itype = intent.get("type")
                if itype not in ALLOWED_INTENT_TYPES:
                    report.error(isrc, f"不支援的 intent.type：{itype!r}")
                    continue
                check_text(isrc, "label", intent.get("label"), report)
                if itype in ("attack", "heavy_attack", "attack_defend", "attack_debuff"):
                    if not isinstance(intent.get("value"), int) or intent["value"] <= 0:
                        report.error(isrc, f"{itype} 需要正整數 value")
                if itype in ("defend", "attack_defend", "defend_buff"):
                    if not isinstance(intent.get("block"), int) or intent["block"] <= 0:
                        report.error(isrc, f"{itype} 需要正整數 block")
                if itype == "attack_debuff":
                    if intent.get("debuff") not in ALLOWED_DEBUFFS:
                        report.error(isrc, f"無效 debuff：{intent.get('debuff')!r}")
                    if not isinstance(intent.get("debuff_value"), int) or intent["debuff_value"] <= 0:
                        report.error(isrc, "attack_debuff 需要正整數 debuff_value")
                if itype == "defend_buff":
                    if not isinstance(intent.get("strength"), int) or intent["strength"] <= 0:
                        report.error(isrc, "defend_buff 需要正整數 strength")
                if itype == "buff":
                    has_str = isinstance(intent.get("strength"), int) and intent["strength"] > 0
                    has_heal = isinstance(intent.get("heal"), int) and intent["heal"] > 0
                    if not (has_str or has_heal):
                        report.error(isrc, "buff 需要正整數 strength 或 heal")

    missing_normal = set(range(1, 15)) - normal_floors
    if missing_normal:
        report.error("enemies.json", f"normal 敵人未涵蓋樓層 1..14，缺少：{sorted(missing_normal)}")
    if not elite_floors:
        report.error("enemies.json", "缺少 elite 敵人")
    if not boss_found:
        report.error("enemies.json", "缺少第 15 層 Boss `wanjie_demon_lord`")
    return len(eras), len(enemies)


def validate_events(report: ValidationReport):
    data = load_json(DATA_DIR / "events.json", report)
    if not isinstance(data, list):
        if data is not None:
            report.error("events.json", "頂層必須是 JSON 陣列")
        return 0

    if len(data) < 8:
        report.error("events.json", f"渡口事件至少需要 8 個，實際為 {len(data)}")

    seen_ids = set()
    for i, ev in enumerate(data):
        src = f"events.json[{i}]"
        if not isinstance(ev, dict):
            report.error(src, "事件必須是物件")
            continue
        eid = ev.get("id")
        check_text(src, "id", eid, report)
        if isinstance(eid, str):
            if eid in seen_ids:
                report.error(src, f"重複事件 id：{eid}")
            seen_ids.add(eid)
            src = f"events.json:{eid}"

        check_text(src, "npc_name", ev.get("npc_name"), report)
        check_text(src, "location", ev.get("location"), report)
        check_text(src, "icon", ev.get("icon"), report)
        check_text(src, "description", ev.get("description"), report)

        choices = ev.get("choices")
        if not isinstance(choices, list) or len(choices) < 2:
            report.error(src, "choices 必須至少包含 2 個選項")
            continue

        unconditional_count = 0
        for j, ch in enumerate(choices):
            csrc = f"{src}.choices[{j}]"
            if not isinstance(ch, dict):
                report.error(csrc, "選項必須是物件")
                continue
            check_text(csrc, "label", ch.get("label"), report)
            check_text(csrc, "hint", ch.get("hint"), report)
            check_text(csrc, "result_text", ch.get("result_text"), report)

            cond = ch.get("condition")
            if not cond or (isinstance(cond, dict) and not cond.get("min_gold")):
                unconditional_count += 1
            elif isinstance(cond, dict):
                if "min_gold" in cond and (not isinstance(cond["min_gold"], int) or cond["min_gold"] < 0):
                    report.error(csrc, "condition.min_gold 必須是非負整數")

            outcomes = ch.get("outcomes")
            if not isinstance(outcomes, list) or len(outcomes) == 0:
                report.error(csrc, "outcomes 必須是非空陣列")
            else:
                for k, out in enumerate(outcomes):
                    osrc = f"{csrc}.outcomes[{k}]"
                    if not isinstance(out, dict):
                        report.error(osrc, "outcome 必須是物件")
                        continue
                    otype = out.get("type")
                    if otype not in ALLOWED_EVENT_OUTCOMES:
                        report.error(osrc, f"不支援的 outcome.type：{otype!r}")
                    elif otype in ("gold", "heal", "damage", "max_hp", "fragments"):
                        if not isinstance(out.get("value"), int):
                            report.error(osrc, f"{otype} 需要整數 value")
                    elif otype == "add_random_card" and "category" in out:
                        if out["category"] not in ("", "food", "animal", "plant", "item"):
                            report.error(osrc, f"無效 category：{out['category']!r}")

        if unconditional_count == 0:
            report.error(src, "每個事件至少必須有一個無條件（不需金幣）的選項，避免玩家卡關")
    return len(data)


def validate_meta_upgrades(report: ValidationReport):
    data = load_json(DATA_DIR / "meta_upgrades.json", report)
    if not isinstance(data, list):
        if data is not None:
            report.error("meta_upgrades.json", "頂層必須是 JSON 陣列")
        return 0

    if len(data) == 0:
        report.error("meta_upgrades.json", "升級項目不可為空")

    seen_ids = set()
    for i, upg in enumerate(data):
        src = f"meta_upgrades.json[{i}]"
        if not isinstance(upg, dict):
            report.error(src, "升級項目必須是物件")
            continue
        uid = upg.get("id")
        check_text(src, "id", uid, report)
        if isinstance(uid, str):
            if uid in seen_ids:
                report.error(src, f"重複升級 id：{uid}")
            seen_ids.add(uid)
            src = f"meta_upgrades.json:{uid}"

        check_text(src, "name", upg.get("name"), report)
        check_text(src, "description", upg.get("description"), report)

        for key in ("max_level", "base_cost", "value_per_level"):
            val = upg.get(key)
            if not isinstance(val, int) or val <= 0:
                report.error(src, f"{key} 必須是正整數，實際為 {val!r}")
        cs = upg.get("cost_step")
        if not isinstance(cs, int) or cs < 0:
            report.error(src, f"cost_step 必須是非負整數，實際為 {cs!r}")

        stat = upg.get("stat")
        if stat not in ALLOWED_META_STATS:
            report.error(src, f"不支援的 stat：{stat!r}")

    return len(data)


def main():
    report = ValidationReport()
    total_cards, unique_cards = validate_cards(report)
    relic_count = validate_relics(report)
    era_count, enemy_count = validate_enemies(report)
    event_count = validate_events(report)
    meta_count = validate_meta_upgrades(report)

    print("=== 《茄芷袋尖塔》資料驗證結果 ===")
    print(f"卡牌總數: {total_cards} (唯一 ID: {unique_cards})")
    print(f"阿嬤遺物數: {relic_count}")
    print(f"歷史年代數: {era_count} / 敵人種類數: {enemy_count}")
    print(f"渡口 NPC 事件數: {event_count}")
    print(f"記憶碎片升級項目數: {meta_count}")
    print(f"錯誤數: {len(report.errors)} / 警告數: {len(report.warnings)}")

    for w in report.warnings:
        print(w)
    for e in report.errors:
        print(e)

    return 1 if report.errors else 0


if __name__ == "__main__":
    sys.exit(main())
