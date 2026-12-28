# 《茄芷袋尖塔》(Gaji Spire) 技術架構文件

## 1. 專案概覽

《茄芷袋尖塔》是一款專為行動端直向螢幕（`720x1280`）設計的 Godot 4.3 Roguelite 卡牌爬塔遊戲，以台灣阿嬤的紅綠藍茄芷袋為舞台，從現代一路倒數年代深入 15 層，挑戰袋底的「萬界魔王」。

- **引擎版本**：Godot 4.3+（`config_version=5`，`gl_compatibility` 渲染器，支援 Windows / Android / iOS）
- **視窗與觸控**：`720x1280` 直向、`canvas_items` + `expand` 縮放、`emulate_touch_from_mouse=true`、`emulate_mouse_from_touch=true`
- **零外部素材依賴**：字型自動載入繁體中文系統字型（絕無缺字豆腐塊）、圖示透過 2D `_draw()` 向量繪製、音效由 `AudioStreamGenerator` 即時程式合成。

---

## 2. 目錄結構

```text
gaji-spire/
├── project.godot                     # Godot 4.3 專案設定與 Autoload 註冊
├── scenes/
│   └── main.tscn                     # 根場景（掛載 scripts/main.gd）
├── data/                             # 遊戲靜態 JSON 資料（UTF-8）
│   ├── cards_food.json               # 料理系 15 張
│   ├── cards_animal.json             # 動物系 15 張
│   ├── cards_plant.json              # 植物系 15 張
│   ├── cards_item.json               # 生活用品系 15 張
│   ├── relics.json                   # 阿嬤舊物遺物 14 件（含溫馨故事）
│   ├── enemies.json                  # 15 層年代與普通／菁英／魔王敵人
│   ├── events.json                   # 10 個台灣渡口 NPC 事件
│   └── meta_upgrades.json            # 6 項記憶碎片永久升級
├── scripts/
│   ├── main.gd                       # 根場景與茄芷袋編織轉場路由器
│   ├── autoload/
│   │   ├── data_registry.gd          # Autoload：JSON 資料載入與查詢 API
│   │   ├── game_state.gd             # Autoload：單局狀態與永久存檔
│   │   └── sfx_manager.gd            # Autoload：程式化合成音效引擎
│   ├── combat/                       # 戰鬥引擎（CombatManager / Enemy / Summon）
│   ├── map/                          # 15 層 DAG 地圖產生器（MapGenerator）
│   └── ui/
│       ├── theme_factory.gd          # 繁中字型、色彩樣式、茄芷袋編織背景
│       ├── icon_renderer.gd          # 全遊戲台灣主題 2D 向量圖示繪製器
│       ├── deck_relic_overlay.gd     # 牌組與阿嬤舊物故事檢視彈窗
│       ├── card_widget.gd            # 行動端卡牌元件
│       └── *_screen.gd               # 各畫面（title / meta_hub / map / battle / event / rest / shop / ending）
├── tests/                            # 資料驗證與 Headless 自動化測試
└── docs/
    └── ARCHITECTURE.md               # 本文件
```

---

## 3. 核心 Autoload 介面

### 3.1 `DataRegistry` (`res://scripts/autoload/data_registry.gd`)
啟動時自動讀取 `res://data/*.json`（檔案缺漏時僅輸出警告，不中斷程式），並提供深拷貝回傳避免外部誤改資料。

| 方法 | 說明 |
|---|---|
| `get_card(card_id, upgraded=false) -> Dictionary` | 取得卡牌資料；`upgraded=true` 時自動合併升級後數值與敘述，並標記 `upgraded: bool` |
| `get_all_cards() -> Array` | 取得全部 60 張卡牌 |
| `get_cards_by_category(category) -> Array` | 依 `food` / `animal` / `plant` / `item` 篩選 |
| `get_random_cards(count, category="", exclude_starter=true) -> Array` | 不重複隨機抽牌 |
| `get_relic(relic_id) -> Dictionary` | 取得單一遺物資料 |
| `get_all_relics() -> Array` | 取得全部 14 件遺物 |
| `get_random_relic(exclude_ids=[]) -> Dictionary` | 取得未擁有之隨機遺物（優先非 starter） |
| `get_era(floor_num) -> Dictionary` | 取得第 1～15 層對應台灣年代資訊 |
| `get_enemy_for_floor(floor_num, tier) -> Array` | 依樓層與階級（`normal` / `elite` / `boss`）產生敵人陣列 |
| `get_random_event(exclude_ids=[]) -> Dictionary` | 取得未觸發之渡口事件 |
| `get_meta_upgrades() -> Array` | 取得全部記憶碎片永久升級定義 |

### 3.2 `GameState` (`res://scripts/autoload/game_state.gd`)
管理單局爬塔與跨局永久記憶碎片存檔（`user://gaji_spire_save.json`）。

- **起始牌組**：`start_new_run()` 從四大分類各挑選 2 張 `starter` 卡並補齊至 10 張均衡起始牌組，同時發放起始遺物 `gaji_bag` 並套用已購的永久升級加成（生命、銅板、能量、抽牌、起始格擋）。
- **記憶碎片結算**：單局中以 `add_fragments(amount)` 累積 `run_fragments`；局末呼叫 `end_run(victory)` 時，依樓層進度、通關獎勵與 `fragment_bonus`（百分比加成，每級 +20%）結算匯入 `total_fragments` 並寫入存檔。
- **遺物故事解鎖**：每次呼叫 `add_relic(relic_id)` 時，自動將該遺物加入 `unlocked_relic_stories` 並存檔，同時套用 `passive_max_hp` / `passive_gold` 被動效果。

### 3.3 `SfxManager` (`res://scripts/autoload/sfx_manager.gd`)
以 4 聲道 `AudioStreamPlayer` + `AudioStreamGenerator` 即時合成 12 種音效：`click`、`card_play`、`hit`、`block`、`heal`、`poison`、`summon`、`coin`、`upgrade`、`victory`、`defeat`、`bag_swallow`。在 `headless` 模式下自動靜默跳過。

---

## 4. 畫面路由狀態機 (`scripts/main.gd`)

所有畫面腳本皆繼承 `Control`、採用 `PRESET_FULL_RECT`，並實作統一介面：

- `signal screen_finished(next_action: String, payload: Dictionary)`
- `func setup(payload: Dictionary = {}) -> void`

```text
title ──(start_run)──> [GameState.start_new_run()] ──> map
  │                                                     │
  ├──(meta_hub)──> meta_hub ──(start_run)──────────────>┤
  │                                                     ├──(battle)──> battle ──(map / victory / defeat)
  │                                                     ├──(event)───> event  ──(map)
  │                                                     ├──(rest)────> rest   ──(map)
  │                                                     └──(shop)────> shop   ──(map)
  └──────────────────────────<───(title / meta_hub)───── ending <──(victory / defeat)
```

---

## 5. 視覺主題與手繪水彩素材

- **`assets/sprites/sprite_manifest.json`**：集中管理 47 張手繪台灣水彩去背 PNG 素材與 149 組圖示鍵值對照（`icons`、`scenes`、`ui`、`pwa_icons`），涵蓋全部 60 張卡牌、14 件遺物、14 種敵人與魔王、10 個渡口事件、場景背景與 UI 數值圖示。
- **`IconRenderer`**（`res://scripts/ui/icon_renderer.gd`）：讀取並快取 `sprite_manifest.json` 與 PNG `Texture2D`，提供：
  - `create_icon(icon_name, size, tint)`：回傳等比置中 `TextureRect`
  - `create_scene_background(scene_key, tint, stretch_mode)`：載入手繪場景圖（`title` / `yushan` / `shop` / `kitchen` / `lantern_alley` / `old_street` 及畫面別名 `map` / `rest` / `event` / `battle` / `ending`）
  - `get_ui_icon(key, size, tint)`：載入手繪 UI 數值圖示（`heart` / `shield` / `fragment` / `energy` / `card_frame` / `tag_1` / `tag_2`）
  - `get_texture(file_or_key)`：共用紋理快取查詢
- **`ThemeFactory`**（`res://scripts/ui/theme_factory.gd`）：自動偵測 Windows / Android / Linux / macOS / Web 繁體中文字型，整體採用暖米色水彩紙張（`#F4EBDC`）、淡奶茶面板（`#EDE0C8`）、深棕墨字（`#3B2418`）與手繪 `border_gaji_strip.png` 茄芷袋編織邊條，並提供 `create_scene_backdrop(scene_key, paper_veil)` 與 `create_title_hero(max_height)` 供各畫面使用。

---

## 6. 執行方式

1. 開啟 Godot 4.3+，選擇 Import（匯入）並指向 `gaji-spire/project.godot`。
2. 按下 **F5**（Run Project）即可於直向行動端視窗中試玩完整第一幕 15 層流程。
3. Headless 自動化測試指令：
   ```powershell
   godot --headless --path gaji-spire --script res://tests/test_headless.gd
   ```
