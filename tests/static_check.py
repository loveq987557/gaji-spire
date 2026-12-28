#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
《茄芷袋尖塔》(Gaji Spire) 靜態跨檔案 API 與 GDScript 4 語法檢查腳本
檢查項目：
1. project.godot 的 main_scene 與所有 [autoload] 檔案存在
2. 所有 .tscn 的 ext_resource 路徑與 .gd 的 preload()/load() 路徑存在
3. DataRegistry / GameState / SfxManager / ThemeFactory / IconRenderer /
   DeckRelicOverlay / MapGenerator 的方法名稱與參數個數跨檔一致
4. 所有畫面腳本皆繼承 Control，具備 signal screen_finished 與 func setup()
5. 偵測常見 Godot 3 舊語法殘留或未閉合括號
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = ROOT / "scripts"

API_SOURCES = {
    "DataRegistry": ROOT / "scripts/autoload/data_registry.gd",
    "GameState": ROOT / "scripts/autoload/game_state.gd",
    "SfxManager": ROOT / "scripts/autoload/sfx_manager.gd",
    "ThemeFactory": ROOT / "scripts/ui/theme_factory.gd",
    "IconRenderer": ROOT / "scripts/ui/icon_renderer.gd",
    "DeckRelicOverlay": ROOT / "scripts/ui/deck_relic_overlay.gd",
    "MapGenerator": ROOT / "scripts/map/map_generator.gd",
}

EXPECTED_SCREENS = [
    "scripts/ui/title_screen.gd",
    "scripts/ui/meta_hub_screen.gd",
    "scripts/ui/map_screen.gd",
    "scripts/ui/battle_screen.gd",
    "scripts/ui/event_screen.gd",
    "scripts/ui/rest_screen.gd",
    "scripts/ui/shop_screen.gd",
    "scripts/ui/ending_screen.gd",
]

GODOT3_HAZARDS = [
    (re.compile(r"\.instance\s*\("), "Godot 3 `.instance()` 應改為 `.instantiate()`"),
    (re.compile(r"\byield\s*\("), "Godot 3 `yield()` 應改為 `await`"),
    (re.compile(r"^\s*export\s+var\b", re.MULTILINE), "Godot 3 `export var` 應改為 `@export var`"),
    (re.compile(r"^\s*onready\s+var\b", re.MULTILINE), "Godot 3 `onready var` 應改為 `@onready var`"),
    (re.compile(r"\brand_range\s*\("), "Godot 3 `rand_range()` 應改為 `randf_range()`"),
    (re.compile(r"\bPoolStringArray\b"), "Godot 3 `PoolStringArray` 應改為 `PackedStringArray`"),
]


def res_to_path(res_uri: str) -> Path:
    assert res_uri.startswith("res://")
    return ROOT / res_uri[len("res://"):]


def strip_comments_and_strings(line: str) -> str:
    """移除字串字面值與註解（保留括號結構以便分析參數）"""
    out = []
    in_str = None
    escape = False
    for ch in line:
        if in_str:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = None
                out.append('"')
            continue
        if ch == "#":
            break
        if ch in ('"', "'"):
            in_str = ch
            out.append('"')
        else:
            out.append(ch)
    return "".join(out)


def split_top_level_args(arg_str: str):
    """分割函式呼叫或宣告的頂層參數（尊重巢狀 () [] {} 與字串）"""
    s = arg_str.strip()
    if not s:
        return []
    args = []
    cur = []
    depth = 0
    in_str = None
    escape = False
    for ch in s:
        if in_str:
            cur.append(ch)
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = None
            continue
        if ch in ('"', "'"):
            in_str = ch
            cur.append(ch)
        elif ch in "([{":
            depth += 1
            cur.append(ch)
        elif ch in ")]}":
            depth -= 1
            cur.append(ch)
        elif ch == "," and depth == 0:
            args.append("".join(cur).strip())
            cur = []
        else:
            cur.append(ch)
    tail = "".join(cur).strip()
    if tail:
        args.append(tail)
    return args


def parse_api_signatures(gd_path: Path):
    """解析腳本中的 func / static func 簽章與公開 var / signal"""
    funcs = {}
    props = set()
    signals = set()
    if not gd_path.exists():
        return funcs, props, signals
    text = gd_path.read_text(encoding="utf-8")
    func_re = re.compile(r"^\s*(static\s+)?func\s+([A-Za-z_]\w*)\s*\(", re.MULTILINE)
    for m in func_re.finditer(text):
        is_static = bool(m.group(1))
        name = m.group(2)
        params_raw = extract_balanced_call(text, m.end() - 1)
        if params_raw is None:
            continue
        params_raw = params_raw.strip()
        params = split_top_level_args(params_raw)
        min_args = 0
        max_args = len(params)
        for p in params:
            # 檢查是否有預設值（頂層 =）
            clean_p = strip_comments_and_strings(p)
            if "=" not in clean_p:
                min_args += 1
        funcs[name] = (min_args, max_args, is_static, params_raw)
    for m in re.finditer(r"^\s*(?:var|const)\s+([A-Za-z_]\w*)", text, re.MULTILINE):
        props.add(m.group(1))
    for m in re.finditer(r"^\s*signal\s+([A-Za-z_]\w*)", text, re.MULTILINE):
        signals.add(m.group(1))
    return funcs, props, signals


def extract_balanced_call(text: str, open_paren_idx: int):
    """從 '(' 位置提取到對應 ')' 的內容"""
    depth = 0
    in_str = None
    escape = False
    i = open_paren_idx
    n = len(text)
    while i < n:
        ch = text[i]
        if in_str:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = None
        else:
            if ch == "#":
                # 跳到行尾
                nl = text.find("\n", i)
                if nl == -1:
                    break
                i = nl + 1
                continue
            elif ch in ('"', "'"):
                in_str = ch
            elif ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
                if depth == 0:
                    return text[open_paren_idx + 1 : i]
        i += 1
    return None


def main():
    errors = []
    warnings = []

    def err(src, msg):
        errors.append(f"[ERROR] {src}: {msg}")

    def warn(src, msg):
        warnings.append(f"[WARN]  {src}: {msg}")

    # 1. project.godot 檢查
    proj_path = ROOT / "project.godot"
    if not proj_path.exists():
        err("project.godot", "檔案不存在")
    else:
        proj_text = proj_path.read_text(encoding="utf-8")
        m_main = re.search(r'run/main_scene="(res://[^"]+)"', proj_text)
        if not m_main:
            err("project.godot", "缺少 run/main_scene 設定")
        else:
            p = res_to_path(m_main.group(1))
            if not p.exists():
                err("project.godot", f"main_scene 目標不存在：{m_main.group(1)}")
        for m in re.finditer(r'^\s*(\w+)="\*?(res://[^"]+)"', proj_text, re.MULTILINE):
            name, uri = m.group(1), m.group(2)
            if not res_to_path(uri).exists():
                err("project.godot", f"Autoload {name} 目標不存在：{uri}")

    # 2. .tscn ext_resource 檢查
    for tscn in ROOT.rglob("*.tscn"):
        text = tscn.read_text(encoding="utf-8")
        rel = tscn.relative_to(ROOT).as_posix()
        for m in re.finditer(r'path="(res://[^"]+)"', text):
            uri = m.group(1)
            if not res_to_path(uri).exists():
                err(rel, f"ext_resource 目標不存在：{uri}")

    # 3. 收集所有 API 簽章
    apis = {}
    for sym, path in API_SOURCES.items():
        if not path.exists():
            err(sym, f"API 定義檔不存在：{path.relative_to(ROOT).as_posix()}")
            apis[sym] = ({}, set(), set())
        else:
            apis[sym] = parse_api_signatures(path)

    # 4. 檢查所有預期畫面腳本存在與契約
    for rel in EXPECTED_SCREENS:
        p = ROOT / rel
        if not p.exists():
            err(rel, "預期的畫面腳本尚未建立")
            continue
        txt = p.read_text(encoding="utf-8")
        if not re.search(r"^\s*extends\s+Control\b", txt, re.MULTILINE):
            err(rel, "必須 `extends Control`")
        if not re.search(r"^\s*signal\s+screen_finished\b", txt, re.MULTILINE):
            err(rel, "缺少 `signal screen_finished`")
        if not re.search(r"^\s*func\s+setup\s*\(", txt, re.MULTILINE):
            err(rel, "缺少 `func setup(...)`")

    # 5. 掃描 scripts/ 下所有 .gd 檔
    gd_files = sorted(SCRIPTS_DIR.rglob("*.gd")) if SCRIPTS_DIR.exists() else []
    print(f"掃描 GDScript 檔案數：{len(gd_files)}")

    # 內建 Node/Object/RefCounted 方法（避免誤報）
    BUILTIN_METHODS = {
        "new", "call", "has_method", "get", "set", "connect", "disconnect",
        "is_connected", "emit_signal", "get_node", "get_node_or_null", "has_node",
        "queue_free", "free", "add_child", "remove_child", "duplicate",
    }

    for gd in gd_files:
        rel = gd.relative_to(ROOT).as_posix()
        text = gd.read_text(encoding="utf-8")

        # 5a. preload / load 路徑存在性
        for m in re.finditer(r'\b(?:preload|load)\s*\(\s*"(res://[^"]+)"\s*\)', text):
            uri = m.group(1)
            if not res_to_path(uri).exists():
                err(rel, f"preload/load 目標不存在：{uri}")

        # 5b. Godot 3 語法殘留
        for pat, desc in GODOT3_HAZARDS:
            if pat.search(text):
                err(rel, desc)

        # 5c. 找出本檔對 API 模組的別名（const Foo = preload("res://scripts/ui/theme_factory.gd")）
        aliases = {}
        for sym, path in API_SOURCES.items():
            aliases[sym] = sym
            uri = "res://" + path.relative_to(ROOT).as_posix()
            for m in re.finditer(
                r'(?:const|var)\s+([A-Za-z_]\w*)\s*(?::\s*\w+)?\s*=\s*(?:preload|load)\s*\(\s*"' + re.escape(uri) + r'"\s*\)',
                text,
            ):
                aliases[m.group(1)] = sym

        # 5d. 逐行檢查註解外的方法呼叫
        lines = text.splitlines()
        # 建立行號對照
        line_starts = []
        pos = 0
        for ln in lines:
            line_starts.append(pos)
            pos += len(ln) + 1

        def offset_to_line(off: int) -> int:
            lo, hi = 0, len(line_starts) - 1
            while lo <= hi:
                mid = (lo + hi) // 2
                if line_starts[mid] <= off:
                    lo = mid + 1
                else:
                    hi = mid - 1
            return hi + 1

        for alias, target_sym in aliases.items():
            funcs, props, signals = apis[target_sym]
            call_re = re.compile(r"\b" + re.escape(alias) + r"\.([A-Za-z_]\w*)\s*\(")
            for m in call_re.finditer(text):
                # 跳過註解行內出現的呼叫
                ln_no = offset_to_line(m.start())
                raw_line = lines[ln_no - 1]
                col = m.start() - line_starts[ln_no - 1]
                prefix = raw_line[:col]
                if "#" in strip_comments_and_strings(prefix):
                    continue
                # 若該呼叫出現在字串裡也略過
                if prefix.count('"') % 2 == 1:
                    continue

                method = m.group(1)
                if method in BUILTIN_METHODS or method in signals:
                    continue
                if method not in funcs:
                    err(rel, f"L{ln_no}: 呼叫了 `{alias}.{method}()`，但 `{target_sym}` 未定義此方法")
                    continue
                arg_str = extract_balanced_call(text, m.end() - 1)
                if arg_str is None:
                    err(rel, f"L{ln_no}: `{alias}.{method}(` 括號未閉合")
                    continue
                args = split_top_level_args(arg_str)
                min_a, max_a, _is_st, sig = funcs[method]
                if not (min_a <= len(args) <= max_a):
                    err(
                        rel,
                        f"L{ln_no}: `{alias}.{method}()` 傳入 {len(args)} 個參數，"
                        f"但 `{target_sym}.{method}({sig})` 預期 {min_a}..{max_a} 個參數",
                    )

    print("=== 《茄芷袋尖塔》靜態跨檔案 API 檢查結果 ===")
    print(f"錯誤數: {len(errors)} / 警告數: {len(warnings)}")
    for w in warnings:
        print(w)
    for e in errors:
        print(e)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
