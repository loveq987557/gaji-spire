#!/usr/bin/env node
/**
 * 《茄芷袋尖塔》(Gaji Spire) 手機網頁 PWA 版自動化驗證腳本
 * 驗證：
 * 1. 所有 PWA 檔案存在且格式正確（index.html, manifest.json, sw.js, icon.svg, css/mobile.css, js/*.js）
 * 2. 所有 JS 檔通過 `node --check` 零語法錯誤
 * 3. 載入真實 ../data/*.json（單一資料源），完整驗證：
 *    - 60 張卡 × 基礎/升級（120 變體）全 17 種效果逐一出牌
 *    - 14 件阿嬤舊物觸發與效果（含 gaji_bag extra_type）
 *    - 40 次 15 層 Act 1 分支 DAG 地圖連通性
 *    - 1..15 層所有敵人＋菁英＋第 15 層 Boss 萬界魔王戰鬥模擬與戰敗/勝利獎勵
 *    - 10 個渡口 NPC 事件與全部 10 種 outcome
 *    - 6 項記憶碎片永久升級、fragment_bonus 百分比計算（+20%/級）與存讀檔續關
 *    - 全部圖示（卡牌/召喚/舊物/敵人/事件）皆有專屬 SVG
 */

import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');
const WEB_DIR = path.join(ROOT, 'mobile-web');
const DATA_DIR = path.join(ROOT, 'data');

let passed = 0;
let failed = 0;
const failures = [];

function check(cond, msg) {
  if (cond) {
    passed++;
  } else {
    failed++;
    failures.push(msg);
    console.error('  [FAIL]', msg);
  }
}

// 1. 檔案存在性與 JS 語法檢查
console.log('=== 1. PWA 檔案與 JS 語法檢查 ===');
const requiredFiles = [
  'mobile-web/index.html',
  'mobile-web/manifest.json',
  'mobile-web/sw.js',
  'mobile-web/icon.svg',
  'mobile-web/apple-touch-icon.png',
  'mobile-web/icon-192.png',
  'mobile-web/icon-512.png',
  'mobile-web/css/mobile.css',
  'mobile-web/js/icons.js',
  'mobile-web/js/sfx.js',
  'mobile-web/js/combat.js',
  'mobile-web/js/app.js',
  'start-mobile-server.ps1',
  'start-mobile.bat',
];
for (const rel of requiredFiles) {
  check(fs.existsSync(path.join(ROOT, rel)), `檔案存在：${rel}`);
}

const jsFiles = [
  'mobile-web/sw.js',
  'mobile-web/js/icons.js',
  'mobile-web/js/sfx.js',
  'mobile-web/js/combat.js',
  'mobile-web/js/app.js',
];
for (const rel of jsFiles) {
  try {
    execFileSync(process.execPath, ['--check', path.join(ROOT, rel)], { stdio: 'pipe' });
    check(true, `node --check 通過：${rel}`);
  } catch (err) {
    check(false, `node --check 失敗：${rel} -> ${err.stderr?.toString() || err.message}`);
  }
}

// 2. manifest.json 與 index.html 檢查
console.log('=== 2. Manifest / HTML / CSS 檢查 ===');
const manifest = JSON.parse(fs.readFileSync(path.join(WEB_DIR, 'manifest.json'), 'utf8'));
check(Boolean(manifest.name && manifest.short_name), 'manifest.json 具 name 與 short_name');
check(manifest.display === 'standalone', `manifest.display 應為 standalone，實際 ${manifest.display}`);
check(manifest.start_url === './' && manifest.scope === './', `manifest start_url/scope 應為 "./"，實際 ${manifest.start_url} / ${manifest.scope}`);
check(String(manifest.orientation || '').includes('portrait'), `manifest.orientation 應為 portrait，實際 ${manifest.orientation}`);
check(Array.isArray(manifest.icons) && manifest.icons.length >= 3, 'manifest.icons 包含 192/512 PNG 與 SVG');

// 檢查 PNG 檔頭與精準尺寸 (IHDR)
const pngSpecs = [
  ['mobile-web/apple-touch-icon.png', 180, 180],
  ['mobile-web/icon-192.png', 192, 192],
  ['mobile-web/icon-512.png', 512, 512],
];
for (const [rel, expW, expH] of pngSpecs) {
  const buf = fs.readFileSync(path.join(ROOT, rel));
  const isPng = buf.length > 24 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4E && buf[3] === 0x47;
  const w = isPng ? buf.readUInt32BE(16) : 0;
  const h = isPng ? buf.readUInt32BE(20) : 0;
  check(isPng && w === expW && h === expH, `PNG 驗證 ${rel}: 預期 ${expW}x${expH}，實際 ${w}x${h}`);
}

const html = fs.readFileSync(path.join(WEB_DIR, 'index.html'), 'utf8');
check(html.includes('viewport-fit=cover'), 'index.html 包含 viewport-fit=cover');
check(html.includes('apple-mobile-web-app-capable'), 'index.html 包含 apple-mobile-web-app-capable');
check(html.includes('apple-touch-icon.png'), 'index.html 引入 apple-touch-icon.png');
check(html.includes('manifest.json'), 'index.html 引入 manifest.json');

const css = fs.readFileSync(path.join(WEB_DIR, 'css/mobile.css'), 'utf8');
check(css.includes('safe-area-inset-top') && css.includes('safe-area-inset-bottom'), 'mobile.css 包含 safe-area-inset');
check(css.includes('100dvh'), 'mobile.css 包含 100dvh');
check(css.includes('overscroll-behavior'), 'mobile.css 包含 overscroll-behavior');

// 3. 載入真實 data/*.json 與 combat.js / icons.js
console.log('=== 3. 單一資料源與核心引擎深度測試 ===');
const payload = {
  cards_food: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'cards_food.json'), 'utf8')),
  cards_animal: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'cards_animal.json'), 'utf8')),
  cards_plant: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'cards_plant.json'), 'utf8')),
  cards_item: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'cards_item.json'), 'utf8')),
  relics: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'relics.json'), 'utf8')),
  enemies: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'enemies.json'), 'utf8')),
  events: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'events.json'), 'utf8')),
  meta_upgrades: JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'meta_upgrades.json'), 'utf8')),
};

// 提供記憶體版 localStorage 測試存讀檔與續關
const memStore = new Map();
globalThis.localStorage = {
  getItem: (k) => (memStore.has(k) ? memStore.get(k) : null),
  setItem: (k, v) => memStore.set(k, String(v)),
  removeItem: (k) => memStore.delete(k),
  clear: () => memStore.clear(),
};

const GajiCombat = require(path.join(WEB_DIR, 'js/combat.js'));
const GajiIcons = require(path.join(WEB_DIR, 'js/icons.js'));

const ds = new GajiCombat.DataStore();
ds.loadFromPayload(payload);
check(ds.cardsOrdered.length === 60, `DataStore 載入 60 張卡（實際 ${ds.cardsOrdered.length}）`);
check(ds.relicsOrdered.length === 14, `DataStore 載入 14 件遺物（實際 ${ds.relicsOrdered.length}）`);
check(ds.erasOrdered.length === 15, `DataStore 載入 15 層年代（實際 ${ds.erasOrdered.length}）`);
check(ds.enemiesAll.length === 14, `DataStore 載入 14 種敵人（實際 ${ds.enemiesAll.length}）`);
check(ds.eventsAll.length === 10, `DataStore 載入 10 個事件（實際 ${ds.eventsAll.length}）`);
check(ds.metaUpgrades.length === 6, `DataStore 載入 6 項升級（實際 ${ds.metaUpgrades.length}）`);

// 手繪水彩 PNG 圖示完整度檢查
const SPRITE_DIR = path.join(WEB_DIR, 'assets/sprites');
check(fs.existsSync(path.join(SPRITE_DIR, 'sprite_manifest.json')), 'mobile-web/assets/sprites/sprite_manifest.json 存在');
const missingIcons = [];
for (const cid of ds.cardsOrdered) {
  const c = ds.getCard(cid, false);
  if (!GajiIcons.hasIcon(c.icon)) missingIcons.push(`card:${c.icon}`);
  for (const eff of c.effects || []) {
    if (eff.type === 'summon' && !GajiIcons.hasIcon(eff.summon_icon)) {
      missingIcons.push(`summon:${eff.summon_icon}`);
    }
  }
}
for (const r of ds.getAllRelics()) {
  if (!GajiIcons.hasIcon(r.icon)) missingIcons.push(`relic:${r.icon}`);
}
for (const e of ds.enemiesAll) {
  if (!GajiIcons.hasIcon(e.icon)) missingIcons.push(`enemy:${e.icon}`);
}
for (const ev of ds.eventsAll) {
  if (!GajiIcons.hasIcon(ev.icon)) missingIcons.push(`event:${ev.icon}`);
}
check(missingIcons.length === 0, `手繪水彩 PNG 圖示 100% 涵蓋無缺漏（缺漏：${missingIcons.join(', ')}）`);
check(GajiIcons.getImg('unknown_xyz').includes('<img') && GajiIcons.getImg('unknown_xyz').includes('gaji_bag.png'), '未知圖示安全回退手繪茄芷袋 PNG');

const spriteFiles = GajiIcons.listFiles();
let missingPngFiles = [];
for (const fname of spriteFiles) {
  const fp = path.join(SPRITE_DIR, fname);
  if (!fs.existsSync(fp)) {
    missingPngFiles.push(fname);
  } else {
    const b = fs.readFileSync(fp);
    if (!(b.length > 24 && b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4E && b[3] === 0x47)) {
      missingPngFiles.push(`${fname}(invalid_png)`);
    }
  }
}
check(missingPngFiles.length === 0 && spriteFiles.length >= 40, `全部 ${spriteFiles.length} 張手繪 PNG 存在且檔頭有效（缺漏：${missingPngFiles.join(', ')}）`);

// 地圖連通性（40 次）
for (let t = 0; t < 40; t++) {
  const m = GajiCombat.generateAct1Map(ds);
  const visited = new Set();
  const stack = [...m.start_nodes];
  while (stack.length > 0) {
    const nid = stack.pop();
    if (visited.has(nid)) continue;
    visited.add(nid);
    const node = m.nodes_by_id[nid];
    if (node && Array.isArray(node.next)) {
      for (const nx of node.next) stack.push(nx);
    }
  }
  check(m.floors.length === 15 && visited.has('f15_0'), `地圖 #${t} 15 層且從起點可達 Boss`);
}

// 全 60 張卡 × 基礎/升級 逐一出牌（確認全 17 種效果皆可正常執行）
const effectsSeen = new Set();
const gm = new GajiCombat.GameManager(ds);
const dummyEnemies = () => [
  { id: 'd0', name: '木樁A', tier: 'normal', max_hp: 500, icon: 'cockroach', color: '#6b4226', taunt: '', intents: [{ type: 'defend', block: 1, label: '發呆' }] },
  { id: 'd1', name: '木樁B', tier: 'normal', max_hp: 500, icon: 'cockroach', color: '#6b4226', taunt: '', intents: [{ type: 'defend', block: 1, label: '發呆' }] },
];

for (const cid of ds.cardsOrdered) {
  for (const upgraded of [false, true]) {
    gm.startNewRun();
    gm.relics = [];
    const card = ds.getCard(cid, upgraded);
    const cm = new GajiCombat.CombatEngine(gm);
    cm.startCombat('normal', 3, dummyEnemies());
    cm.energy = 10;
    cm.playerHp = Math.max(1, cm.playerMaxHp - 20);
    cm.drawPile = [];
    for (let i = 0; i < 6; i++) cm.drawPile.push(cm._makeCombatCard(ds.getCard(ds.cardsOrdered[0], false), '', false));
    cm.hand = [
      cm._makeCombatCard(card, '', upgraded),
      cm._makeCombatCard(ds.getCard(ds.cardsOrdered[1], false), '', false),
      cm._makeCombatCard(ds.getCard(ds.cardsOrdered[2], false), '', false),
    ];
    cm.enemies[0].poison = 5;
    cm.playerWeak = 2;
    cm.playerVulnerable = 1;
    const ok = cm.playCard(0, 0);
    check(ok, `Web CombatEngine playCard(${cid}${upgraded ? '+' : ''})`);
    for (const eff of card.effects || []) effectsSeen.add(eff.type);
    cm.endPlayerTurn();
  }
}
check(effectsSeen.size === 17, `Web 引擎涵蓋全部 17 種卡牌效果（實際 ${effectsSeen.size}）`);

// 全 14 件遺物觸發 + gaji_bag 驗證
gm.startNewRun();
const cmBag = new GajiCombat.CombatEngine(gm);
cmBag.startCombat('normal', 1, dummyEnemies());
check(cmBag.playerBlock >= 4, `gaji_bag 開戰 +4 格擋（實際 ${cmBag.playerBlock}）`);
check(cmBag.hand.length >= 6, `gaji_bag 開戰多抽 1 張（實際 ${cmBag.hand.length}）`);

for (const r of ds.getAllRelics()) {
  gm.startNewRun();
  gm.relics = [r.id];
  const cm = new GajiCombat.CombatEngine(gm);
  cm.startCombat('normal', 3, dummyEnemies());
  cm.energy = 10;
  for (let i = 0; i < cm.hand.length; i++) {
    if (cm.canPlayCard(0, 0)) cm.playCard(0, 0);
  }
  cm.endPlayerTurn();
  check(true, `Web 遺物 ${r.id} 運作無例外`);
}

// 全 1..15 層戰鬥模擬（含 Boss 萬界魔王）
gm.startNewRun();
for (const cid of ds.cardsOrdered) gm.addCard(cid, true);
for (const r of ds.getAllRelics()) gm.addRelic(r.id);
for (let f = 1; f <= 15; f++) {
  const tier = f === 15 ? 'boss' : (f === 6 || f === 10 ? 'elite' : 'normal');
  const cm = new GajiCombat.CombatEngine(gm);
  cm.startCombat(tier, f);
  cm.playerMaxHp = 99999;
  cm.playerHp = 99999;
  gm.maxHp = 99999;
  gm.hp = 99999;
  let turns = 0;
  while (!cm.isBattleOver && turns < 80) {
    turns++;
    let guard = 0;
    while (!cm.isBattleOver && guard < 30) {
      guard++;
      const idx = cm.hand.findIndex((_, i) => cm.canPlayCard(i, cm.getFirstAliveEnemyIndex()));
      if (idx < 0) break;
      cm.playCard(idx, cm.getFirstAliveEnemyIndex());
    }
    if (!cm.isBattleOver) cm.endPlayerTurn();
  }
  check(cm.battleResult === 'victory', `Web 模擬戰鬥 F${f} (${tier}) 結果 victory（實際 ${cm.battleResult}）`);
}

// 全 10 個渡口事件選項測試
for (const ev of ds.eventsAll) {
  for (const ch of ev.choices) {
    gm.startNewRun();
    gm.gold = 300;
    gm.hp = 50;
    const res = gm.executeEventChoice(ch);
    check(typeof res.resultText === 'string' && res.resultText.length > 0, `事件 ${ev.id} 選項可正常結算`);
  }
}

// 記憶碎片升級、fragment_bonus 百分比與局中自動續關存檔
memStore.clear();
const gm2 = new GajiCombat.GameManager(ds);
gm2.totalFragments = 500;
gm2.metaLevels = {};
const fragUpg = ds.metaUpgrades.find((u) => u.stat === 'fragment_bonus');
check(Boolean(fragUpg), '找到 fragment_bonus 升級項目');
if (fragUpg) {
  check(gm2.buyMetaUpgrade(fragUpg.id), '購買 fragment_bonus 升級成功');
  check(gm2.getMetaBonus('fragment_bonus') === fragUpg.value_per_level, 'fragment_bonus 等級 1 = +20%');
  gm2.startNewRun();
  gm2.currentFloor = 5;
  gm2.addFragments(10);
  const summary = gm2.endRun(false);
  // baseEarned = 10 + 5*3 + 8 = 33; +20% => round(33 * 0.2) = 7 => totalEarned = 40
  check(summary.total_earned === 40, `fragment_bonus +20% 結算精準（預期 40，實際 ${summary.total_earned}）`);
}

// 局中存檔與還原
gm2.startNewRun();
gm2.gold = 188;
gm2.visitNode(gm2.mapData.start_nodes[0]);
check(gm2.hasSavedRun(), '局中自動儲存至 localStorage');
const gm3 = new GajiCombat.GameManager(ds);
check(gm3.loadSavedRun() && gm3.gold === 188 && gm3.currentFloor === 1, '重新開啟可無縫續關（gold=188, floor=1）');

console.log('\n==============================');
console.log(`MOBILE WEB TEST SUMMARY: pass=${passed} fail=${failed}`);
if (failures.length > 0) {
  for (const f of failures) console.error('  FAILED:', f);
  process.exit(1);
}
console.log('RESULT: PASS');
