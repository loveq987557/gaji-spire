/* 茄芷袋尖塔 — 100% 同步 Godot 規則的核心引擎
 * 包含：資料中心（DataStore）、永久進度（MetaState）、單局狀態與自動存檔（RunState）、
 *       15 層分支地圖生成器（MapGenerator）、完整戰鬥引擎（CombatEngine）與渡口事件執行器。
 * 同時支援瀏覽器（window.GajiCombat）與 Node.js（module.exports）自動化驗證。
 */
(function (root) {
  'use strict';

  var META_STORAGE_KEY = 'gaji_spire_meta_v1';
  var RUN_STORAGE_KEY = 'gaji_spire_run_v1';
  var TOTAL_FLOORS = 15;
  var BASE_MAX_HP = 70;
  var BASE_STARTING_GOLD = 99;
  var BASE_STARTING_ENERGY = 3;
  var BASE_STARTING_DRAW = 5;
  var MAX_HAND_SIZE = 8;
  var MAX_SUMMONS = 3;

  function deepClone(obj) {
    return obj === undefined ? undefined : JSON.parse(JSON.stringify(obj));
  }

  function clamp(val, minVal, maxVal) {
    return Math.max(minVal, Math.min(maxVal, val));
  }

  function randInt(minVal, maxVal) {
    return Math.floor(Math.random() * (maxVal - minVal + 1)) + minVal;
  }

  function shuffleArray(arr) {
    for (var i = arr.length - 1; i > 0; i--) {
      var j = Math.floor(Math.random() * (i + 1));
      var tmp = arr[i];
      arr[i] = arr[j];
      arr[j] = tmp;
    }
    return arr;
  }

  // ==================== 資料中心 DataStore ====================
  function DataStore() {
    this.cardsById = {};
    this.cardsOrdered = [];
    this.cardsByCategory = { food: [], animal: [], plant: [], item: [] };
    this.relicsById = {};
    this.relicsOrdered = [];
    this.erasByFloor = {};
    this.erasOrdered = [];
    this.enemiesAll = [];
    this.eventsAll = [];
    this.metaUpgrades = [];
  }

  DataStore.prototype.loadFromPayload = function (payload) {
    this.cardsById = {};
    this.cardsOrdered = [];
    this.cardsByCategory = { food: [], animal: [], plant: [], item: [] };
    this.relicsById = {};
    this.relicsOrdered = [];
    this.erasByFloor = {};
    this.erasOrdered = [];
    this.enemiesAll = [];
    this.eventsAll = [];
    this.metaUpgrades = [];

    var cardSets = [
      payload.cards_food || [],
      payload.cards_animal || [],
      payload.cards_plant || [],
      payload.cards_item || []
    ];
    for (var s = 0; s < cardSets.length; s++) {
      var arr = cardSets[s];
      for (var i = 0; i < arr.length; i++) {
        var c = arr[i];
        if (!c || !c.id) continue;
        this.cardsById[c.id] = deepClone(c);
        this.cardsOrdered.push(c.id);
        var cat = String(c.category || 'item');
        if (!this.cardsByCategory[cat]) this.cardsByCategory[cat] = [];
        this.cardsByCategory[cat].push(c.id);
      }
    }

    var relics = payload.relics || [];
    for (var r = 0; r < relics.length; r++) {
      var rel = relics[r];
      if (!rel || !rel.id) continue;
      this.relicsById[rel.id] = deepClone(rel);
      this.relicsOrdered.push(rel.id);
    }

    var enemiesDoc = payload.enemies || {};
    var eras = enemiesDoc.eras || [];
    for (var e = 0; e < eras.length; e++) {
      var era = deepClone(eras[e]);
      if (era.floor > 0) {
        this.erasByFloor[era.floor] = era;
        this.erasOrdered.push(era);
      }
    }
    var enemies = enemiesDoc.enemies || [];
    for (var m = 0; m < enemies.length; m++) {
      this.enemiesAll.push(deepClone(enemies[m]));
    }

    var events = payload.events || [];
    for (var v = 0; v < events.length; v++) {
      this.eventsAll.push(deepClone(events[v]));
    }

    var metas = payload.meta_upgrades || [];
    for (var u = 0; u < metas.length; u++) {
      this.metaUpgrades.push(deepClone(metas[u]));
    }
  };

  DataStore.prototype.fetchAll = function (basePath) {
    var base = basePath || '../data';
    var files = {
      cards_food: base + '/cards_food.json',
      cards_animal: base + '/cards_animal.json',
      cards_plant: base + '/cards_plant.json',
      cards_item: base + '/cards_item.json',
      relics: base + '/relics.json',
      enemies: base + '/enemies.json',
      events: base + '/events.json',
      meta_upgrades: base + '/meta_upgrades.json'
    };
    var keys = Object.keys(files);
    var self = this;
    return Promise.all(
      keys.map(function (k) {
        return fetch(files[k], { cache: 'no-cache' }).then(function (res) {
          if (!res.ok) throw new Error('無法載入 ' + files[k] + ' (HTTP ' + res.status + ')');
          return res.json();
        });
      })
    ).then(function (results) {
      var payload = {};
      for (var i = 0; i < keys.length; i++) {
        payload[keys[i]] = results[i];
      }
      self.loadFromPayload(payload);
      return self;
    });
  };

  DataStore.prototype.getCard = function (cardId, upgraded) {
    var raw = this.cardsById[cardId];
    if (!raw) return null;
    var isUp = Boolean(upgraded);
    var result = {
      id: String(raw.id),
      name: String(raw.name || cardId),
      category: String(raw.category || 'food'),
      rarity: String(raw.rarity || 'common'),
      cost: Number(raw.cost != null ? raw.cost : 1),
      target: String(raw.target || 'enemy'),
      description: String(raw.description || ''),
      flavor: String(raw.flavor || ''),
      icon: String(raw.icon || 'rice_bowl'),
      exhaust: Boolean(raw.exhaust),
      effects: deepClone(raw.effects || []),
      upgraded: false,
      is_upgraded: false
    };
    if (raw.upgraded && typeof raw.upgraded === 'object') {
      result.upgrade_spec = deepClone(raw.upgraded);
      if (isUp) {
        var up = raw.upgraded;
        result.name = up.name != null ? String(up.name) : result.name + '+';
        if (up.cost != null) result.cost = Number(up.cost);
        if (up.description != null) result.description = String(up.description);
        if (Array.isArray(up.effects)) result.effects = deepClone(up.effects);
        if (up.target != null) result.target = String(up.target);
        if (up.exhaust != null) result.exhaust = Boolean(up.exhaust);
        result.upgraded = true;
        result.is_upgraded = true;
      }
    } else if (isUp) {
      result.name += '+';
      result.upgraded = true;
      result.is_upgraded = true;
    }
    return result;
  };

  DataStore.prototype.getCardsByCategory = function (category) {
    var ids = this.cardsByCategory[category] || [];
    var out = [];
    for (var i = 0; i < ids.length; i++) {
      var c = this.getCard(ids[i], false);
      if (c) out.push(c);
    }
    return out;
  };

  DataStore.prototype.getRandomCards = function (count, category, excludeStarter) {
    if (count <= 0) return [];
    var excl = excludeStarter !== false;
    var srcIds = category ? (this.cardsByCategory[category] || []) : this.cardsOrdered;
    var pool = [];
    for (var i = 0; i < srcIds.length; i++) {
      var raw = this.cardsById[srcIds[i]];
      if (!raw) continue;
      if (excl && raw.rarity === 'starter') continue;
      pool.push(srcIds[i]);
    }
    if (pool.length === 0 && excl) pool = srcIds.slice();
    shuffleArray(pool);
    var out = [];
    var take = Math.min(count, pool.length);
    for (var j = 0; j < take; j++) {
      out.push(this.getCard(pool[j], false));
    }
    return out;
  };

  DataStore.prototype.getRelic = function (relicId) {
    return this.relicsById[relicId] ? deepClone(this.relicsById[relicId]) : null;
  };

  DataStore.prototype.getAllRelics = function () {
    var out = [];
    for (var i = 0; i < this.relicsOrdered.length; i++) {
      out.push(this.getRelic(this.relicsOrdered[i]));
    }
    return out;
  };

  DataStore.prototype.getRandomRelic = function (excludeIds) {
    var excl = {};
    var arr = excludeIds || [];
    for (var i = 0; i < arr.length; i++) {
      var id = typeof arr[i] === 'object' ? arr[i].id : arr[i];
      if (id) excl[id] = true;
    }
    var pool = [];
    var fallback = [];
    for (var j = 0; j < this.relicsOrdered.length; j++) {
      var rid = this.relicsOrdered[j];
      if (excl[rid]) continue;
      var rel = this.relicsById[rid];
      if (rel.rarity === 'starter') fallback.push(rid);
      else pool.push(rid);
    }
    if (pool.length === 0) pool = fallback;
    if (pool.length === 0) return null;
    return this.getRelic(pool[randInt(0, pool.length - 1)]);
  };

  DataStore.prototype.getEra = function (floorNum) {
    var f = clamp(floorNum || 1, 1, TOTAL_FLOORS);
    if (this.erasByFloor[f]) return deepClone(this.erasByFloor[f]);
    return {
      floor: f,
      year: String(2025 - (f - 1) * 5),
      title: '第 ' + f + ' 層・茄芷袋深處',
      subtitle: '紅綠藍的尼龍網紋在微光中閃爍，引領你一步步靠近袋底。'
    };
  };

  DataStore.prototype._filterEnemies = function (tier, floorNum) {
    var out = [];
    for (var i = 0; i < this.enemiesAll.length; i++) {
      var e = this.enemiesAll[i];
      if (e.tier !== tier) continue;
      if (floorNum < 0) {
        out.push(e);
        continue;
      }
      if (Array.isArray(e.floors) && e.floors.indexOf(floorNum) >= 0) {
        out.push(e);
      }
    }
    return out;
  };

  DataStore.prototype._filterEnemiesClosest = function (tier, floorNum) {
    var bestDist = 999;
    var out = [];
    for (var i = 0; i < this.enemiesAll.length; i++) {
      var e = this.enemiesAll[i];
      if (e.tier !== tier) continue;
      var dist = 999;
      if (Array.isArray(e.floors) && e.floors.length > 0) {
        for (var j = 0; j < e.floors.length; j++) {
          dist = Math.min(dist, Math.abs(e.floors[j] - floorNum));
        }
      }
      if (dist < bestDist) {
        bestDist = dist;
        out = [e];
      } else if (dist === bestDist) {
        out.push(e);
      }
    }
    return out;
  };

  DataStore.prototype.getEnemyForFloor = function (floorNum, tier) {
    var normTier = String(tier || 'normal').toLowerCase();
    if (normTier === 'boss' || floorNum >= TOTAL_FLOORS) {
      var bossExact = this._filterEnemies('boss', floorNum);
      if (bossExact.length > 0) return [deepClone(bossExact[0])];
      var anyBoss = this._filterEnemies('boss', -1);
      if (anyBoss.length > 0) return [deepClone(anyBoss[0])];
      return [];
    }
    if (normTier === 'elite') {
      var elitePool = this._filterEnemies('elite', floorNum);
      if (elitePool.length === 0) elitePool = this._filterEnemiesClosest('elite', floorNum);
      if (elitePool.length === 0) elitePool = this._filterEnemies('normal', floorNum);
      if (elitePool.length === 0) return [];
      return [deepClone(elitePool[randInt(0, elitePool.length - 1)])];
    }
    var normalPool = this._filterEnemies('normal', floorNum);
    if (normalPool.length === 0) normalPool = this._filterEnemiesClosest('normal', floorNum);
    if (normalPool.length === 0) return [];

    var count = 1;
    if (floorNum >= 3 && floorNum <= 6) {
      count = Math.random() < 0.45 ? 2 : 1;
    } else if (floorNum >= 7) {
      count = Math.random() < 0.65 ? 2 : 1;
    }
    var shuffled = shuffleArray(normalPool.slice());
    var res = [];
    for (var i = 0; i < count; i++) {
      res.push(deepClone(shuffled[i % shuffled.length]));
    }
    return res;
  };

  DataStore.prototype.getRandomEvent = function (excludeIds) {
    if (this.eventsAll.length === 0) return null;
    var excl = {};
    var arr = excludeIds || [];
    for (var i = 0; i < arr.length; i++) excl[arr[i]] = true;
    var pool = this.eventsAll.filter(function (ev) { return !excl[ev.id]; });
    if (pool.length === 0) pool = this.eventsAll;
    return deepClone(pool[randInt(0, pool.length - 1)]);
  };

  DataStore.prototype.getMetaUpgrades = function () {
    return deepClone(this.metaUpgrades);
  };

  DataStore.prototype.getMetaUpgrade = function (id) {
    for (var i = 0; i < this.metaUpgrades.length; i++) {
      if (this.metaUpgrades[i].id === id) return deepClone(this.metaUpgrades[i]);
    }
    return null;
  };

  // ==================== 15 層分支地圖生成器 ====================
  function computeLanePositions(laneCount, floorNum) {
    if (laneCount === 1) return [0.5];
    if (laneCount === 2) {
      return [
        clamp(0.30 + (Math.random() * 0.08 - 0.04), 0.22, 0.38),
        clamp(0.70 + (Math.random() * 0.08 - 0.04), 0.62, 0.78)
      ];
    }
    if (floorNum === 1) return [0.22, 0.50, 0.78];
    return [
      clamp(0.20 + (Math.random() * 0.06 - 0.03), 0.16, 0.26),
      clamp(0.50 + (Math.random() * 0.07 - 0.035), 0.43, 0.57),
      clamp(0.80 + (Math.random() * 0.06 - 0.03), 0.74, 0.84)
    ];
  }

  function pickFloorNodeTypes(floorNum, laneCount) {
    var result = [];
    var i;
    if (floorNum === 1) {
      for (i = 0; i < laneCount; i++) result.push('battle');
      return result;
    }
    if (floorNum === TOTAL_FLOORS) return ['boss'];
    if (floorNum === 14) {
      for (i = 0; i < laneCount; i++) result.push('rest');
      return result;
    }
    if (floorNum === 7) {
      result.push('rest');
      for (i = 1; i < laneCount; i++) {
        var roll = Math.random();
        if (i === 1 && roll < 0.55) result.push('rest');
        else if (roll < 0.78) result.push('shop');
        else result.push('event');
      }
      return shuffleArray(result);
    }
    if (floorNum >= 2 && floorNum <= 4) {
      for (i = 0; i < laneCount; i++) {
        var r = Math.random();
        if (r < 0.52) result.push('battle');
        else if (r < 0.82) result.push('event');
        else result.push('shop');
      }
      if (result.indexOf('battle') < 0 && Math.random() < 0.65) result[0] = 'battle';
      return shuffleArray(result);
    }
    for (i = 0; i < laneCount; i++) {
      var m = Math.random();
      if (m < 0.34) result.push('battle');
      else if (m < 0.56) result.push('event');
      else if (m < 0.74) result.push('elite');
      else if (m < 0.88) result.push('shop');
      else result.push('rest');
    }
    if ((floorNum === 6 || floorNum === 10 || floorNum === 12) && result.indexOf('elite') < 0) {
      result[randInt(0, laneCount - 1)] = 'elite';
    }
    if (floorNum === 5 && result.indexOf('event') < 0) result[0] = 'event';
    if (floorNum === 9 && result.indexOf('shop') < 0) result[laneCount - 1] = 'shop';
    return shuffleArray(result);
  }

  function linkNodes(parentNode, childNode) {
    if (parentNode.next.indexOf(childNode.id) < 0) parentNode.next.push(childNode.id);
    if (childNode.parents.indexOf(parentNode.id) < 0) childNode.parents.push(parentNode.id);
  }

  function findLaneById(row, targetId) {
    for (var i = 0; i < row.length; i++) {
      if (row[i].id === targetId) return i;
    }
    return -1;
  }

  function wouldCross(currRow, nextRow, fromI, toJ) {
    for (var otherI = 0; otherI < currRow.length; otherI++) {
      if (otherI === fromI) continue;
      var otherNode = currRow[otherI];
      for (var k = 0; k < otherNode.next.length; k++) {
        var otherJ = findLaneById(nextRow, otherNode.next[k]);
        if (otherJ < 0) continue;
        if ((otherI < fromI && otherJ > toJ) || (otherI > fromI && otherJ < toJ)) {
          return true;
        }
      }
    }
    return false;
  }

  function generateAct1Map(dataStore) {
    var floorNodeLists = [];
    var nodesById = {};
    for (var f = 1; f <= TOTAL_FLOORS; f++) {
      var laneCount = 1;
      if (f < TOTAL_FLOORS) {
        if (f === 1) laneCount = 3;
        else if (f === 14) laneCount = Math.random() < 0.4 ? 2 : 3;
        else laneCount = Math.random() < 0.35 ? 2 : 3;
      }
      var xPos = computeLanePositions(laneCount, f);
      var types = pickFloorNodeTypes(f, laneCount);
      var row = [];
      for (var lane = 0; lane < laneCount; lane++) {
        var id = 'f' + f + '_' + lane;
        var node = {
          id: id,
          floor: f,
          lane: lane,
          x_ratio: xPos[lane],
          type: types[lane],
          next: [],
          parents: []
        };
        row.push(node);
        nodesById[id] = node;
      }
      floorNodeLists.push(row);
    }

    for (var fi = 0; fi < TOTAL_FLOORS - 1; fi++) {
      var currRow = floorNodeLists[fi];
      var nextRow = floorNodeLists[fi + 1];
      var nCurr = currRow.length;
      var nNext = nextRow.length;
      if (nNext === 1) {
        for (var c = 0; c < nCurr; c++) linkNodes(currRow[c], nextRow[0]);
        continue;
      }
      var primaryTarget = [];
      for (var i = 0; i < nCurr; i++) {
        var j = nCurr === 1 ? 0 : Math.round((i * (nNext - 1)) / (nCurr - 1));
        j = clamp(j, 0, nNext - 1);
        primaryTarget.push(j);
        linkNodes(currRow[i], nextRow[j]);
      }
      for (var tj = 0; tj < nNext; tj++) {
        if (nextRow[tj].parents.length === 0) {
          var bestI = clamp(Math.round((tj * (nCurr - 1)) / Math.max(1, nNext - 1)), 0, nCurr - 1);
          linkNodes(currRow[bestI], nextRow[tj]);
        }
      }
      var extra = randInt(1, 2);
      for (var a = 0; a < extra; a++) {
        var idx = randInt(0, nCurr - 1);
        var baseJ = primaryTarget[idx];
        var dir = Math.random() < 0.5 ? -1 : 1;
        var candJ = baseJ + dir;
        if (candJ < 0 || candJ >= nNext) candJ = baseJ - dir;
        if (candJ < 0 || candJ >= nNext) continue;
        if (!wouldCross(currRow, nextRow, idx, candJ)) {
          linkNodes(currRow[idx], nextRow[candJ]);
        }
      }
    }

    // 避免連續兩層相同特殊節點（保留 F1/F7/F14/F15）
    var noRepeat = { elite: true, shop: true, rest: true };
    for (var si = 1; si < TOTAL_FLOORS - 2; si++) {
      var fl = si + 1;
      if (fl === 7 || fl === 14) continue;
      var sRow = floorNodeLists[si];
      for (var sn = 0; sn < sRow.length; sn++) {
        var nd = sRow[sn];
        if (!noRepeat[nd.type]) continue;
        var sameParent = false;
        for (var p = 0; p < nd.parents.length; p++) {
          var pNode = nodesById[nd.parents[p]];
          if (pNode && pNode.type === nd.type) {
            sameParent = true;
            break;
          }
        }
        if (sameParent) {
          nd.type = Math.random() < 0.6 ? 'battle' : 'event';
        }
      }
    }

    var floors = [];
    for (var k = 0; k < TOTAL_FLOORS; k++) {
      floors.push({
        floor: k + 1,
        era: dataStore ? dataStore.getEra(k + 1) : { floor: k + 1, year: '', title: '第 ' + (k + 1) + ' 層', subtitle: '' },
        nodes: floorNodeLists[k]
      });
    }

    return {
      act: 1,
      total_floors: TOTAL_FLOORS,
      floors: floors,
      nodes_by_id: nodesById,
      start_nodes: floorNodeLists[0].map(function (n) { return n.id; })
    };
  }

  // ==================== 永久進度與單局狀態 GameManager ====================
  function GameManager(dataStore, storage) {
    this.data = dataStore;
    this.storage = storage || (typeof localStorage !== 'undefined' ? localStorage : null);

    // 永久跨局狀態
    this.totalFragments = 0;
    this.metaLevels = {};
    this.unlockedRelicStories = ['gaji_bag'];
    this.runsPlayed = 0;
    this.victories = 0;

    // 單局狀態
    this.inRun = false;
    this.maxHp = BASE_MAX_HP;
    this.hp = BASE_MAX_HP;
    this.gold = BASE_STARTING_GOLD;
    this.runFragments = 0;
    this.currentFloor = 0;
    this.deck = [];
    this.relics = [];
    this.mapData = null;
    this.visitedNodes = [];
    this.currentNodeId = '';
    this.seenEvents = [];
    this.runStats = {};
    this.nextCardUid = 1;
    this.lastRunSummary = null;

    this.loadMeta();
  }

  GameManager.prototype.loadMeta = function () {
    if (!this.storage) return;
    try {
      var raw = this.storage.getItem(META_STORAGE_KEY);
      if (!raw) return;
      var parsed = JSON.parse(raw);
      if (!parsed || typeof parsed !== 'object') return;
      this.totalFragments = Math.max(0, Number(parsed.total_fragments || 0));
      this.metaLevels = parsed.meta_levels && typeof parsed.meta_levels === 'object' ? parsed.meta_levels : {};
      this.unlockedRelicStories = Array.isArray(parsed.unlocked_relic_stories) ? parsed.unlocked_relic_stories : ['gaji_bag'];
      if (this.unlockedRelicStories.indexOf('gaji_bag') < 0) this.unlockedRelicStories.push('gaji_bag');
      this.runsPlayed = Math.max(0, Number(parsed.runs_played || 0));
      this.victories = Math.max(0, Number(parsed.victories || 0));
    } catch (e) {}
  };

  GameManager.prototype.saveMeta = function () {
    if (!this.storage) return;
    try {
      this.storage.setItem(META_STORAGE_KEY, JSON.stringify({
        version: 1,
        total_fragments: this.totalFragments,
        meta_levels: this.metaLevels,
        unlocked_relic_stories: this.unlockedRelicStories,
        runs_played: this.runsPlayed,
        victories: this.victories
      }));
    } catch (e) {}
  };

  GameManager.prototype.hasSavedRun = function () {
    if (!this.storage) return false;
    try {
      var raw = this.storage.getItem(RUN_STORAGE_KEY);
      if (!raw) return false;
      var parsed = JSON.parse(raw);
      return Boolean(parsed && parsed.in_run && parsed.map_data && parsed.hp > 0);
    } catch (e) {
      return false;
    }
  };

  GameManager.prototype.getSavedRunPreview = function () {
    if (!this.storage) return null;
    try {
      var raw = this.storage.getItem(RUN_STORAGE_KEY);
      if (!raw) return null;
      var parsed = JSON.parse(raw);
      if (!parsed || !parsed.in_run || parsed.hp <= 0) return null;
      return {
        floor: Number(parsed.current_floor || 0),
        hp: Number(parsed.hp || 0),
        maxHp: Number(parsed.max_hp || BASE_MAX_HP),
        gold: Number(parsed.gold || 0)
      };
    } catch (e) {
      return null;
    }
  };

  GameManager.prototype.saveRun = function () {
    if (!this.storage || !this.inRun) return;
    try {
      this.storage.setItem(RUN_STORAGE_KEY, JSON.stringify({
        version: 1,
        in_run: this.inRun,
        max_hp: this.maxHp,
        hp: this.hp,
        gold: this.gold,
        run_fragments: this.runFragments,
        current_floor: this.currentFloor,
        deck: this.deck,
        relics: this.relics,
        map_data: this.mapData,
        visited_nodes: this.visitedNodes,
        current_node_id: this.currentNodeId,
        seen_events: this.seenEvents,
        run_stats: this.runStats,
        next_card_uid: this.nextCardUid
      }));
    } catch (e) {}
  };

  GameManager.prototype.loadSavedRun = function () {
    if (!this.storage) return false;
    try {
      var raw = this.storage.getItem(RUN_STORAGE_KEY);
      if (!raw) return false;
      var d = JSON.parse(raw);
      if (!d || !d.in_run || !d.map_data || d.hp <= 0) return false;
      this.inRun = true;
      this.maxHp = Math.max(1, Number(d.max_hp || BASE_MAX_HP));
      this.hp = clamp(Number(d.hp || this.maxHp), 1, this.maxHp);
      this.gold = Math.max(0, Number(d.gold || 0));
      this.runFragments = Math.max(0, Number(d.run_fragments || 0));
      this.currentFloor = Math.max(0, Number(d.current_floor || 0));
      this.deck = Array.isArray(d.deck) ? d.deck : [];
      this.relics = Array.isArray(d.relics) ? d.relics : ['gaji_bag'];
      this.mapData = d.map_data;
      this.visitedNodes = Array.isArray(d.visited_nodes) ? d.visited_nodes : [];
      this.currentNodeId = String(d.current_node_id || '');
      this.seenEvents = Array.isArray(d.seen_events) ? d.seen_events : [];
      this.runStats = d.run_stats || {};
      this.nextCardUid = Math.max(1, Number(d.next_card_uid || this.deck.length + 1));
      this.lastRunSummary = null;
      return true;
    } catch (e) {
      return false;
    }
  };

  GameManager.prototype.clearSavedRun = function () {
    if (!this.storage) return;
    try {
      this.storage.removeItem(RUN_STORAGE_KEY);
    } catch (e) {}
  };

  GameManager.prototype.getMetaLevel = function (upgradeId) {
    return Math.max(0, Number(this.metaLevels[upgradeId] || 0));
  };

  GameManager.prototype.getMetaCost = function (upgradeId) {
    var spec = this.data.getMetaUpgrade(upgradeId);
    if (!spec) return -1;
    var cur = this.getMetaLevel(upgradeId);
    if (cur >= Number(spec.max_level || 1)) return -1;
    return Number(spec.base_cost || 15) + cur * Number(spec.cost_step || 10);
  };

  GameManager.prototype.buyMetaUpgrade = function (upgradeId) {
    var cost = this.getMetaCost(upgradeId);
    if (cost < 0 || this.totalFragments < cost) return false;
    this.totalFragments -= cost;
    this.metaLevels[upgradeId] = this.getMetaLevel(upgradeId) + 1;
    this.saveMeta();
    return true;
  };

  GameManager.prototype.getMetaBonus = function (stat) {
    var total = 0;
    var list = this.data.metaUpgrades || [];
    for (var i = 0; i < list.length; i++) {
      if (list[i].stat === stat) {
        total += this.getMetaLevel(list[i].id) * Number(list[i].value_per_level || 0);
      }
    }
    return total;
  };

  GameManager.prototype.getStartingEnergy = function () {
    return BASE_STARTING_ENERGY + this.getMetaBonus('starting_energy');
  };

  GameManager.prototype.getStartingDraw = function () {
    return BASE_STARTING_DRAW + this.getMetaBonus('starting_draw');
  };

  GameManager.prototype.getStartingBlock = function () {
    return this.getMetaBonus('starting_block');
  };

  GameManager.prototype.startNewRun = function () {
    this.inRun = true;
    this.currentFloor = 0;
    this.runFragments = 0;
    this.deck = [];
    this.relics = [];
    this.visitedNodes = [];
    this.currentNodeId = '';
    this.seenEvents = [];
    this.nextCardUid = 1;
    this.lastRunSummary = null;
    this.runStats = {
      floors_cleared: 0,
      enemies_defeated: 0,
      elites_defeated: 0,
      cards_played: 0,
      cards_obtained: 0,
      gold_earned: 0,
      fragments_earned: 0,
      victory: false
    };

    this.maxHp = BASE_MAX_HP + this.getMetaBonus('max_hp');
    this.hp = this.maxHp;
    this.gold = BASE_STARTING_GOLD + this.getMetaBonus('starting_gold');
    this.addRelic('gaji_bag');
    this._buildStarterDeck();
    this.mapData = generateAct1Map(this.data);
    this.saveRun();
  };

  GameManager.prototype._buildStarterDeck = function () {
    var categories = ['food', 'animal', 'plant', 'item'];
    var primaryByCat = {};
    for (var c = 0; c < categories.length; c++) {
      var cat = categories[c];
      var catCards = this.data.getCardsByCategory(cat);
      var starters = catCards.filter(function (x) { return x.rarity === 'starter'; });
      for (var i = 0; i < catCards.length && starters.length < 2; i++) {
        var cid = catCards[i].id;
        if (!starters.some(function (s) { return s.id === cid; })) starters.push(catCards[i]);
      }
      var pick = Math.min(2, starters.length);
      for (var p = 0; p < pick; p++) {
        if (p === 0) primaryByCat[cat] = starters[p].id;
        this.addCard(starters[p].id, false);
      }
    }
    if (this.deck.length < 10 && primaryByCat.food) this.addCard(primaryByCat.food, false);
    if (this.deck.length < 10 && primaryByCat.plant) this.addCard(primaryByCat.plant, false);
  };

  GameManager.prototype.addCard = function (cardId, upgraded) {
    var card = this.data.getCard(cardId, Boolean(upgraded));
    if (!card) return null;
    card.uid = 'card_' + this.nextCardUid++;
    card.upgraded = Boolean(upgraded);
    card.is_upgraded = Boolean(upgraded);
    this.deck.push(card);
    this.runStats.cards_obtained = Number(this.runStats.cards_obtained || 0) + 1;
    return card;
  };

  GameManager.prototype.removeCardByUid = function (uid) {
    for (var i = 0; i < this.deck.length; i++) {
      if (this.deck[i].uid === uid) {
        this.deck.splice(i, 1);
        return true;
      }
    }
    return false;
  };

  GameManager.prototype.upgradeCardByUid = function (uid) {
    for (var i = 0; i < this.deck.length; i++) {
      var entry = this.deck[i];
      if (entry.uid === uid) {
        if (entry.upgraded) return false;
        var up = this.data.getCard(entry.id, true);
        if (!up) return false;
        up.uid = uid;
        up.upgraded = true;
        up.is_upgraded = true;
        this.deck[i] = up;
        return true;
      }
    }
    return false;
  };

  GameManager.prototype.hasRelic = function (relicId) {
    return this.relics.indexOf(relicId) >= 0;
  };

  GameManager.prototype.addRelic = function (relicId) {
    if (!relicId || this.hasRelic(relicId)) return false;
    var relic = this.data.getRelic(relicId);
    if (!relic && relicId !== 'gaji_bag') return false;
    this.relics.push(relicId);
    if (this.unlockedRelicStories.indexOf(relicId) < 0) {
      this.unlockedRelicStories.push(relicId);
      this.saveMeta();
    }
    if (relic && relic.effect) {
      var trig = relic.trigger || '';
      var effType = relic.effect.type || '';
      var effVal = Number(relic.effect.value || 0);
      if ((trig === 'passive_max_hp' || effType === 'max_hp') && effVal !== 0) {
        this.increaseMaxHp(effVal);
      }
      if (trig === 'passive_gold' && effType === 'gold' && effVal !== 0) {
        this.changeGold(effVal);
      }
    }
    return true;
  };

  GameManager.prototype.healPlayer = function (amount) {
    if (amount <= 0) return 0;
    var before = this.hp;
    this.hp = Math.min(this.maxHp, this.hp + amount);
    return this.hp - before;
  };

  GameManager.prototype.damagePlayer = function (amount) {
    if (amount <= 0) return 0;
    var before = this.hp;
    this.hp = Math.max(0, this.hp - amount);
    return before - this.hp;
  };

  GameManager.prototype.increaseMaxHp = function (amount) {
    this.maxHp = Math.max(1, this.maxHp + amount);
    if (amount > 0) this.hp = Math.min(this.maxHp, this.hp + amount);
    else this.hp = Math.min(this.hp, this.maxHp);
  };

  GameManager.prototype.changeGold = function (delta) {
    if (!delta) return;
    this.gold = Math.max(0, this.gold + delta);
    if (delta > 0) this.runStats.gold_earned = Number(this.runStats.gold_earned || 0) + delta;
  };

  GameManager.prototype.addFragments = function (amount) {
    if (amount <= 0) return;
    this.runFragments += amount;
    this.runStats.fragments_earned = Number(this.runStats.fragments_earned || 0) + amount;
  };

  GameManager.prototype.getReachableNodeIds = function () {
    if (!this.mapData) return [];
    if (!this.currentNodeId) return this.mapData.start_nodes.slice();
    var node = this.mapData.nodes_by_id[this.currentNodeId];
    return node ? node.next.slice() : [];
  };

  GameManager.prototype.visitNode = function (nodeId) {
    if (!this.mapData || !this.mapData.nodes_by_id[nodeId]) return null;
    var node = this.mapData.nodes_by_id[nodeId];
    this.currentNodeId = nodeId;
    this.currentFloor = node.floor;
    if (this.visitedNodes.indexOf(nodeId) < 0) this.visitedNodes.push(nodeId);
    this.saveRun();
    return node;
  };

  GameManager.prototype.endRun = function (victory) {
    if (!this.inRun && this.lastRunSummary) return deepClone(this.lastRunSummary);
    var floorBonus = Math.max(this.currentFloor, 0) * 3;
    var clearBonus = victory ? 40 : 8;
    var baseEarned = this.runFragments + floorBonus + clearBonus;
    // fragment_bonus 為百分比加成（例：20 代表 +20%）
    var bonusPct = this.getMetaBonus('fragment_bonus');
    var pctExtra = Math.round((baseEarned * bonusPct) / 100);
    var bonusFragments = floorBonus + clearBonus + pctExtra;
    var totalEarned = this.runFragments + bonusFragments;

    this.totalFragments += totalEarned;
    this.runsPlayed += 1;
    if (victory) this.victories += 1;
    this.runStats.victory = Boolean(victory);
    this.runStats.floors_cleared = Math.max(Number(this.runStats.floors_cleared || 0), this.currentFloor);
    this.inRun = false;

    this.saveMeta();
    this.clearSavedRun();

    this.lastRunSummary = {
      victory: Boolean(victory),
      floor_reached: this.currentFloor,
      run_fragments: this.runFragments,
      bonus_fragments: bonusFragments,
      bonus_pct: bonusPct,
      total_earned: totalEarned,
      total_fragments: this.totalFragments,
      runs_played: this.runsPlayed,
      victories: this.victories,
      deck_size: this.deck.length,
      relic_count: this.relics.length,
      stats: deepClone(this.runStats)
    };
    return deepClone(this.lastRunSummary);
  };

  // ==================== 渡口事件執行器（全 10 種結果） ====================
  GameManager.prototype.executeEventChoice = function (choice) {
    var summaries = [];
    var outcomes = choice.outcomes || [];
    var sfx = 'click';

    for (var i = 0; i < outcomes.length; i++) {
      var o = outcomes[i];
      if (!o) continue;
      var type = String(o.type || 'nothing');
      var val = Number(o.value || 0);

      switch (type) {
        case 'gold':
          this.changeGold(val);
          if (val > 0) summaries.push('🪙 獲得 ' + val + ' 銅板');
          else if (val < 0) summaries.push('🪙 花費 ' + Math.abs(val) + ' 銅板');
          sfx = 'coin';
          break;
        case 'heal': {
          var healed = this.healPlayer(val);
          summaries.push('❤ 回復 ' + healed + ' 點生命');
          sfx = 'heal';
          break;
        }
        case 'damage': {
          var dmg = this.damagePlayer(val);
          summaries.push('💥 受到 ' + dmg + ' 點傷害');
          sfx = 'hit';
          break;
        }
        case 'max_hp':
          this.increaseMaxHp(val);
          summaries.push(val >= 0 ? '❤ 最大生命 +' + val : '💔 最大生命 ' + val);
          sfx = val >= 0 ? 'heal' : 'hit';
          break;
        case 'fragments':
          this.addFragments(val);
          summaries.push('✨ 獲得 ' + val + ' 記憶碎片');
          sfx = 'upgrade';
          break;
        case 'add_random_card': {
          var cat = String(o.category || '');
          var picks = this.data.getRandomCards(1, cat, true);
          if (picks.length === 0) picks = this.data.getRandomCards(1, '', true);
          if (picks.length > 0) {
            var added = this.addCard(picks[0].id, false);
            if (added) {
              summaries.push('🃏 獲得卡牌：《' + added.name + '》');
              sfx = 'card_play';
            }
          }
          break;
        }
        case 'upgrade_random_card': {
          var candidates = this.deck.filter(function (c) { return !c.upgraded; });
          if (candidates.length > 0) {
            var target = candidates[randInt(0, candidates.length - 1)];
            var oldName = target.name;
            if (this.upgradeCardByUid(target.uid)) {
              summaries.push('⬆ 升級卡牌：《' + oldName + '+》');
              sfx = 'upgrade';
            }
          } else {
            summaries.push('✨ 牌組已全部升級完畢！');
          }
          break;
        }
        case 'remove_random_card':
          if (this.deck.length > 1) {
            var rem = this.deck[randInt(0, this.deck.length - 1)];
            if (this.removeCardByUid(rem.uid)) {
              summaries.push('🗑 移除卡牌：《' + rem.name + '》');
            }
          } else {
            summaries.push('🃏 袋裡只剩最後一張牌，無法再移除了。');
          }
          break;
        case 'add_random_relic': {
          var rel = this.data.getRandomRelic(this.relics);
          if (rel && this.addRelic(rel.id)) {
            summaries.push('🎒 獲得阿嬤舊物：《' + rel.name + '》');
            sfx = 'upgrade';
          } else {
            this.changeGold(30);
            summaries.push('🪙 所有舊物皆已收藏，改獲 30 銅板！');
            sfx = 'coin';
          }
          break;
        }
        case 'nothing':
          summaries.push('🌿 平安揮手告別渡口。');
          break;
        default:
          break;
      }
    }

    if (this.hp > 0) this.saveRun();
    return {
      resultText: String(choice.result_text || '這段渡口回憶深深印在腦海裡。'),
      summaries: summaries,
      sfx: sfx,
      died: this.hp <= 0
    };
  };

  // ==================== 敵人實例 EnemyInstance ====================
  function EnemyInstance(def, uid) {
    this.uid = uid || 'enemy_0';
    this.id = String(def.id || 'unknown_enemy');
    this.name = String(def.name || '袋中怪客');
    this.tier = String(def.tier || 'normal');
    this.icon = String(def.icon || 'cockroach');
    this.color = String(def.color || '#8c4a32');
    this.taunt = String(def.taunt || '');
    this.maxHp = Math.max(1, Number(def.max_hp || 30));
    this.hp = this.maxHp;
    this.block = 0;
    this.strength = 0;
    this.poison = 0;
    this.weak = 0;
    this.vulnerable = 0;
    this.intents = Array.isArray(def.intents) && def.intents.length > 0
      ? deepClone(def.intents)
      : [{ type: 'attack', value: 6, label: '猛烈衝撞' }];
    this.intentIndex = 0;
  }

  EnemyInstance.prototype.isAlive = function () { return this.hp > 0; };

  EnemyInstance.prototype.getCurrentIntent = function () {
    return this.intents[this.intentIndex % this.intents.length];
  };

  EnemyInstance.prototype.advanceIntent = function () {
    this.intentIndex = (this.intentIndex + 1) % this.intents.length;
  };

  EnemyInstance.prototype.calculateIntentDamage = function (baseValue, playerVulnerable) {
    var dmg = Math.max(0, baseValue + this.strength);
    if (this.weak > 0) dmg = Math.floor(dmg * 0.75);
    if (playerVulnerable > 0) dmg = Math.floor(dmg * 1.5);
    return Math.max(0, Math.floor(dmg));
  };

  EnemyInstance.prototype.getIntentSummary = function (playerVulnerable) {
    var intent = this.getCurrentIntent();
    var t = String(intent.type || 'attack');
    var lbl = String(intent.label || '行動');
    var hits = Math.max(1, Number(intent.hits || 1));
    var val = Number(intent.value || 0);
    var blk = Number(intent.block || 0);
    var strVal = Number(intent.strength || 0);
    var healVal = Number(intent.heal || 0);
    var debuffType = String(intent.debuff || '');
    var debuffVal = Number(intent.debuff_value || 1);
    var calcDmg = this.calculateIntentDamage(val, playerVulnerable);
    var dmgText = hits <= 1 ? String(calcDmg) : calcDmg + '×' + hits;
    var debuffMap = { weak: '虛弱', vulnerable: '易傷', poison: '中毒' };

    switch (t) {
      case 'attack':
        return { detail: '⚔️ ' + lbl + ' ' + dmgText, color: '#ff7675', type: t };
      case 'heavy_attack':
        return { detail: '💥 ' + lbl + ' ' + dmgText, color: '#ff5252', type: t };
      case 'defend':
        return { detail: '🛡️ ' + lbl + ' 格擋 ' + (blk > 0 ? blk : val), color: '#74b9ff', type: t };
      case 'attack_defend':
        return { detail: '⚔️ ' + lbl + ' ' + dmgText + ' / 🛡️' + blk, color: '#ffa552', type: t };
      case 'attack_debuff':
        return { detail: '⚔️ ' + lbl + ' ' + dmgText + ' +' + (debuffMap[debuffType] || '減益') + debuffVal, color: '#ff6b81', type: t };
      case 'defend_buff':
        return { detail: '🛡️ ' + lbl + ' 盾' + blk + ' 力+' + strVal, color: '#55efc4', type: t };
      case 'buff': {
        var parts = [];
        if (strVal > 0) parts.push('力量+' + strVal);
        if (healVal > 0) parts.push('回血' + healVal);
        return { detail: '✨ ' + lbl + ' ' + (parts.join(' ') || '強化'), color: '#ffe066', type: t };
      }
      default:
        return { detail: '❓ ' + lbl, color: '#dfe6e9', type: t };
    }
  };

  EnemyInstance.prototype.takeDamage = function (amount, bypassBlock) {
    if (!this.isAlive() || amount <= 0) return { hpLost: 0, blocked: 0, killed: false };
    var rem = amount;
    var blocked = 0;
    if (!bypassBlock && this.block > 0) {
      blocked = Math.min(this.block, rem);
      this.block -= blocked;
      rem -= blocked;
    }
    var hpLost = Math.min(this.hp, rem);
    this.hp -= hpLost;
    return { hpLost: hpLost, blocked: blocked, killed: this.hp <= 0 };
  };

  EnemyInstance.prototype.processPoisonTick = function () {
    if (!this.isAlive() || this.poison <= 0) return { damage: 0, killed: false };
    var tick = this.poison;
    var res = this.takeDamage(tick, true);
    this.poison = Math.max(0, this.poison - 1);
    return { damage: res.hpLost, killed: res.killed };
  };

  EnemyInstance.prototype.decayDebuffs = function () {
    if (this.weak > 0) this.weak -= 1;
    if (this.vulnerable > 0) this.vulnerable -= 1;
  };

  // ==================== 台灣神獸召喚實例 SummonInstance ====================
  function SummonInstance(effect) {
    this.summonId = String(effect.summon_id || 'default_summon');
    this.name = String(effect.summon_name || '台灣神獸');
    this.icon = String(effect.summon_icon || 'formosan_dog');
    this.duration = Math.max(1, Number(effect.duration || 2));
    this.maxDuration = this.duration;
    this.atk = Math.max(0, Number(effect.atk || 0));
    this.block = Math.max(0, Number(effect.block || 0));
    this.poison = Math.max(0, Number(effect.poison || 0));
    this.heal = Math.max(0, Number(effect.heal || 0));
    this.passiveDesc = String(effect.passive_desc || '');
    this.level = 1;
  }

  SummonInstance.prototype.refreshAndBoost = function (effect) {
    var inDur = Math.max(1, Number(effect.duration || this.duration));
    this.duration = Math.max(this.duration, inDur);
    this.maxDuration = Math.max(this.maxDuration, this.duration);
    this.level += 1;
    var inAtk = Math.max(0, Number(effect.atk || 0));
    var inBlk = Math.max(0, Number(effect.block || 0));
    var inPoi = Math.max(0, Number(effect.poison || 0));
    var inHeal = Math.max(0, Number(effect.heal || 0));
    if (this.atk > 0 || inAtk > 0) this.atk = Math.max(this.atk, inAtk) + 2;
    if (this.block > 0 || inBlk > 0) this.block = Math.max(this.block, inBlk) + 2;
    if (this.poison > 0 || inPoi > 0) this.poison = Math.max(this.poison, inPoi) + 1;
    if (this.heal > 0 || inHeal > 0) this.heal = Math.max(this.heal, inHeal) + 1;
    if (effect.passive_desc) this.passiveDesc = String(effect.passive_desc);
  };

  SummonInstance.prototype.tickDuration = function () {
    this.duration -= 1;
    return this.duration <= 0;
  };

  SummonInstance.prototype.getEffectSummary = function () {
    var parts = [];
    if (this.atk > 0) parts.push('攻' + this.atk);
    if (this.block > 0) parts.push('盾' + this.block);
    if (this.poison > 0) parts.push('毒' + this.poison);
    if (this.heal > 0) parts.push('回' + this.heal);
    return parts.join(' ') || this.passiveDesc || '待命';
  };

  // ==================== 戰鬥引擎 CombatEngine ====================
  function CombatEngine(gameManager, callbacks) {
    this.gm = gameManager;
    this.cb = callbacks || {};
    this.reset();
  }

  CombatEngine.prototype.reset = function () {
    this.playerHp = this.gm ? this.gm.hp : BASE_MAX_HP;
    this.playerMaxHp = this.gm ? this.gm.maxHp : BASE_MAX_HP;
    this.playerBlock = 0;
    this.energy = BASE_STARTING_ENERGY;
    this.maxEnergy = BASE_STARTING_ENERGY;
    this.playerStrength = 0;
    this.playerThorns = 0;
    this.playerWeak = 0;
    this.playerVulnerable = 0;
    this.playerPoison = 0;
    this.doubleNextCard = 0;

    this.drawPile = [];
    this.hand = [];
    this.discardPile = [];
    this.exhaustPile = [];
    this.enemies = [];
    this.summons = [];

    this.turnNumber = 1;
    this.floorNum = 1;
    this.tier = 'normal';
    this.isBattleOver = false;
    this.battleResult = '';
    this.rewards = null;
    this.playerTurnActive = false;
    this.cardsPlayedThisTurn = 0;
    this.lastLog = '';
    this._inHealTrigger = false;
    this._inDamageTrigger = false;
    this._hadVulnBeforeEnemyTurn = false;
    this._uidCounter = 0;
  };

  CombatEngine.prototype._sfx = function (name) {
    if (this.cb.onSfx) this.cb.onSfx(name);
  };

  CombatEngine.prototype._float = function (targetKey, text, color) {
    if (this.cb.onFloat) this.cb.onFloat(targetKey, text, color);
  };

  CombatEngine.prototype._hitFx = function (targetKey, kind) {
    if (this.cb.onHitFx) this.cb.onHitFx(targetKey, kind);
  };

  CombatEngine.prototype._log = function (msg) {
    this.lastLog = msg;
    if (this.cb.onLog) this.cb.onLog(msg);
  };

  CombatEngine.prototype.startCombat = function (tier, floorNum, customEnemies) {
    this.reset();
    this.tier = tier || 'normal';
    this.floorNum = Math.max(1, Number(floorNum || 1));
    this.playerMaxHp = Math.max(1, this.gm.maxHp);
    this.playerHp = clamp(this.gm.hp, 1, this.playerMaxHp);
    this.maxEnergy = Math.max(1, this.gm.getStartingEnergy());
    this.energy = this.maxEnergy;

    var defs = Array.isArray(customEnemies) && customEnemies.length > 0
      ? customEnemies
      : this.gm.data.getEnemyForFloor(this.floorNum, this.tier);
    if (defs.length === 0) {
      defs = [{
        id: 'fallback_sprite',
        name: '袋角灰塵精',
        tier: this.tier,
        max_hp: 32 + this.floorNum * 3,
        icon: 'cockroach',
        taunt: '「這只茄芷袋裡藏的可不只菜錢喔！」',
        intents: [{ type: 'attack', value: 7, label: '猛撲' }]
      }];
    }
    for (var i = 0; i < defs.length; i++) {
      this.enemies.push(new EnemyInstance(defs[i], 'enemy_' + i));
    }

    // 從牌組建立抽牌堆
    for (var d = 0; d < this.gm.deck.length; d++) {
      var entry = this.gm.deck[d];
      var resolved = this.gm.data.getCard(entry.id, Boolean(entry.upgraded)) || deepClone(entry);
      this.drawPile.push(this._makeCombatCard(resolved, entry.uid, Boolean(entry.upgraded)));
    }
    shuffleArray(this.drawPile);

    // 永久升級：起始格擋
    var startBlk = this.gm.getStartingBlock();
    if (startBlk > 0) {
      this.gainPlayerBlock(startBlk, false);
      this._log('記憶加成：開場獲得 ' + startBlk + ' 點格擋。');
    }

    // 起始抽牌
    this.drawCards(Math.max(1, this.gm.getStartingDraw()));

    // 觸發開場遺物與首回合遺物
    this._triggerRelics('combat_start');
    this._triggerRelics('turn_start');

    if (!this.isBattleOver) {
      this.playerTurnActive = true;
      var names = this.enemies.map(function (e) { return e.name; }).join('、');
      this._log('第 ' + this.floorNum + ' 層開戰！遭遇：' + names);
    }
  };

  CombatEngine.prototype._makeCombatCard = function (cardData, deckUid, upgraded) {
    this._uidCounter += 1;
    var copy = deepClone(cardData);
    copy.combat_uid = deckUid || 'c_' + this._uidCounter;
    copy.upgraded = Boolean(upgraded);
    copy.cost_reduction = 0;
    return copy;
  };

  CombatEngine.prototype.getCardEffectiveCost = function (card) {
    return Math.max(0, Number(card.cost || 0) - Number(card.cost_reduction || 0));
  };

  CombatEngine.prototype.getFirstAliveEnemyIndex = function () {
    for (var i = 0; i < this.enemies.length; i++) {
      if (this.enemies[i].isAlive()) return i;
    }
    return -1;
  };

  CombatEngine.prototype.getAliveEnemies = function () {
    return this.enemies.filter(function (e) { return e.isAlive(); });
  };

  CombatEngine.prototype._resolveTargetIndex = function (preferred) {
    if (preferred >= 0 && preferred < this.enemies.length && this.enemies[preferred].isAlive()) {
      return preferred;
    }
    return this.getFirstAliveEnemyIndex();
  };

  CombatEngine.prototype.canPlayCard = function (handIndex, targetEnemyIndex) {
    if (this.isBattleOver || !this.playerTurnActive) return false;
    if (handIndex < 0 || handIndex >= this.hand.length) return false;
    var card = this.hand[handIndex];
    if (this.energy < this.getCardEffectiveCost(card)) return false;
    if (card.target === 'enemy' && this._resolveTargetIndex(targetEnemyIndex) < 0) return false;
    return true;
  };

  CombatEngine.prototype.drawCards = function (count) {
    var drawn = 0;
    for (var i = 0; i < Math.max(0, count); i++) {
      if (this.hand.length >= MAX_HAND_SIZE) {
        this._log('手牌已達上限（' + MAX_HAND_SIZE + ' 張）！');
        break;
      }
      if (this.drawPile.length === 0) {
        if (this.discardPile.length === 0) break;
        this._reshuffleDiscard();
      }
      if (this.drawPile.length === 0) break;
      var card = this.drawPile.pop();
      card.cost_reduction = 0;
      this.hand.push(card);
      drawn += 1;
    }
    return drawn;
  };

  CombatEngine.prototype._reshuffleDiscard = function () {
    while (this.discardPile.length > 0) {
      var c = this.discardPile.pop();
      c.cost_reduction = 0;
      this.drawPile.push(c);
    }
    shuffleArray(this.drawPile);
    this._log('棄牌堆已洗回抽牌堆。');
  };

  CombatEngine.prototype.calculateCardDamage = function (baseValue, targetEnemy) {
    var dmg = Math.max(0, baseValue + this.playerStrength);
    if (this.playerWeak > 0) dmg = Math.floor(dmg * 0.75);
    if (targetEnemy && targetEnemy.vulnerable > 0) dmg = Math.floor(dmg * 1.5);
    return Math.max(0, Math.floor(dmg));
  };

  CombatEngine.prototype.playCard = function (handIndex, targetEnemyIndex) {
    if (!this.canPlayCard(handIndex, targetEnemyIndex)) return false;
    var card = this.hand.splice(handIndex, 1)[0];
    var cost = this.getCardEffectiveCost(card);
    var resolvedIdx = this._resolveTargetIndex(targetEnemyIndex);

    this.energy -= cost;
    this.cardsPlayedThisTurn += 1;
    this.gm.runStats.cards_played = Number(this.gm.runStats.cards_played || 0) + 1;
    this._sfx('card_play');

    var executions = 1;
    if (this.doubleNextCard > 0) {
      this.doubleNextCard -= 1;
      executions = 2;
      this._log('雙倍發動！【' + card.name + '】效果觸發兩次！');
    } else {
      this._log('打出【' + card.name + '】（消耗 ' + cost + ' 能量）。');
    }

    var effects = Array.isArray(card.effects) ? card.effects : [];
    for (var r = 0; r < executions; r++) {
      if (this.isBattleOver) break;
      if (r > 0 && card.target === 'enemy') {
        resolvedIdx = this._resolveTargetIndex(resolvedIdx);
      }
      for (var i = 0; i < effects.length; i++) {
        if (this.isBattleOver) break;
        this._applyCardEffect(effects[i], card.target, resolvedIdx);
      }
    }

    card.cost_reduction = 0;
    if (card.exhaust) {
      this.exhaustPile.push(card);
      this._log('【' + card.name + '】已消耗。');
    } else {
      this.discardPile.push(card);
    }

    if (!this.isBattleOver) {
      if (card.category === 'food') this._triggerRelics('on_play_food');
      else if (card.category === 'animal') this._triggerRelics('on_play_animal');
      else if (card.category === 'plant') this._triggerRelics('on_play_plant');
      else if (card.category === 'item') this._triggerRelics('on_play_item');
    }

    this._checkBattleEnd();
    return true;
  };

  CombatEngine.prototype._applyCardEffect = function (eff, cardTargetMode, targetEnemyIdx) {
    var type = String(eff.type || '');
    var val = Number(eff.value || 0);
    var isAll = Boolean(eff.all) || cardTargetMode === 'all_enemies';
    var alive, idx, enemy, dmg;

    switch (type) {
      case 'damage': {
        var hits = Math.max(1, Number(eff.hits || 1));
        for (var h = 0; h < hits; h++) {
          if (this.isBattleOver) break;
          if (isAll) {
            alive = this.getAliveEnemies();
            for (var a = 0; a < alive.length; a++) {
              dmg = this.calculateCardDamage(val, alive[a]);
              this._dealDamageToEnemy(alive[a], dmg, false);
            }
          } else {
            idx = this._resolveTargetIndex(targetEnemyIdx);
            if (idx >= 0 && this.enemies[idx].isAlive()) {
              dmg = this.calculateCardDamage(val, this.enemies[idx]);
              this._dealDamageToEnemy(this.enemies[idx], dmg, false);
            }
          }
        }
        break;
      }
      case 'block':
        this.gainPlayerBlock(val, true);
        break;
      case 'heal':
        this.healPlayer(val, true);
        break;
      case 'poison':
        if (isAll) {
          alive = this.getAliveEnemies();
          for (var p = 0; p < alive.length; p++) this._applyPoisonToEnemy(alive[p], val);
        } else {
          idx = this._resolveTargetIndex(targetEnemyIdx);
          if (idx >= 0) this._applyPoisonToEnemy(this.enemies[idx], val);
        }
        break;
      case 'weak':
        if (isAll) {
          alive = this.getAliveEnemies();
          for (var w = 0; w < alive.length; w++) {
            alive[w].weak += val;
            this._float(alive[w].uid, '虛弱 +' + val, '#c39bd3');
            this._hitFx(alive[w].uid, 'debuff');
          }
        } else {
          idx = this._resolveTargetIndex(targetEnemyIdx);
          if (idx >= 0) {
            this.enemies[idx].weak += val;
            this._float(this.enemies[idx].uid, '虛弱 +' + val, '#c39bd3');
            this._hitFx(this.enemies[idx].uid, 'debuff');
          }
        }
        break;
      case 'vulnerable':
        if (isAll) {
          alive = this.getAliveEnemies();
          for (var v = 0; v < alive.length; v++) {
            alive[v].vulnerable += val;
            this._float(alive[v].uid, '易傷 +' + val, '#f5b041');
            this._hitFx(alive[v].uid, 'debuff');
          }
        } else {
          idx = this._resolveTargetIndex(targetEnemyIdx);
          if (idx >= 0) {
            this.enemies[idx].vulnerable += val;
            this._float(this.enemies[idx].uid, '易傷 +' + val, '#f5b041');
            this._hitFx(this.enemies[idx].uid, 'debuff');
          }
        }
        break;
      case 'strength':
        this.playerStrength += val;
        this._float('player', '力量 +' + val, '#ffd87a');
        this._hitFx('player', 'buff');
        this._log('獲得 ' + val + ' 點力量！');
        break;
      case 'thorns':
        this.playerThorns += val;
        this._float('player', '反傷 +' + val, '#82e0aa');
        this._hitFx('player', 'buff');
        this._log('獲得 ' + val + ' 層荊棘反傷！');
        break;
      case 'draw': {
        var drawn = this.drawCards(val);
        if (drawn > 0) this._float('player', '抽 ' + drawn + ' 張', '#74b9ff');
        break;
      }
      case 'energy':
        this.energy += val;
        this._float('player', '+' + val + ' 能量', '#ffe066');
        this._log('恢復 ' + val + ' 點能量！');
        break;
      case 'summon':
        this._handleSummon(eff);
        break;
      case 'cleanse': {
        var had = this.playerWeak > 0 || this.playerVulnerable > 0 || this.playerPoison > 0;
        this.playerWeak = 0;
        this.playerVulnerable = 0;
        this.playerPoison = 0;
        this._sfx('heal');
        this._float('player', had ? '淨化完成！' : '神清氣爽', '#55efc4');
        this._log('清除了身上所有負面狀態！');
        break;
      }
      case 'discard_draw': {
        var toDiscard = Math.max(0, Number(eff.discard != null ? eff.discard : 1));
        var toDraw = Math.max(0, Number(eff.draw != null ? eff.draw : 1));
        var droppedCnt = 0;
        for (var dd = 0; dd < toDiscard && this.hand.length > 0; dd++) {
          var dropped = this.hand.shift();
          dropped.cost_reduction = 0;
          this.discardPile.push(dropped);
          droppedCnt += 1;
        }
        var drawnCnt = this.drawCards(toDraw);
        this._log('棄掉 ' + droppedCnt + ' 張手牌，抽出 ' + drawnCnt + ' 張新牌。');
        if (drawnCnt > 0) this._float('player', '換牌 +' + drawnCnt, '#74b9ff');
        break;
      }
      case 'damage_per_summon': {
        var cnt = this.summons.length;
        if (cnt <= 0) {
          this._log('場上沒有神獸，無法造成額外傷害。');
          return;
        }
        var rawDmg = val * cnt;
        if (isAll) {
          alive = this.getAliveEnemies();
          for (var ds = 0; ds < alive.length; ds++) {
            this._dealDamageToEnemy(alive[ds], this.calculateCardDamage(rawDmg, alive[ds]), false);
          }
        } else {
          idx = this._resolveTargetIndex(targetEnemyIdx);
          if (idx >= 0) {
            enemy = this.enemies[idx];
            this._dealDamageToEnemy(enemy, this.calculateCardDamage(rawDmg, enemy), false);
          }
        }
        break;
      }
      case 'damage_per_poison':
        if (isAll) {
          alive = this.getAliveEnemies();
          for (var dp = 0; dp < alive.length; dp++) {
            if (alive[dp].poison > 0) {
              this._dealDamageToEnemy(alive[dp], this.calculateCardDamage(val * alive[dp].poison, alive[dp]), false);
            }
          }
        } else {
          idx = this._resolveTargetIndex(targetEnemyIdx);
          if (idx >= 0) {
            enemy = this.enemies[idx];
            if (enemy.poison > 0) {
              this._dealDamageToEnemy(enemy, this.calculateCardDamage(val * enemy.poison, enemy), false);
            } else {
              this._log(enemy.name + ' 尚未中毒，引爆傷害為 0。');
            }
          }
        }
        break;
      case 'copy_next_card':
        this.doubleNextCard += Math.max(1, val);
        this._float('player', '下張牌雙倍！', '#ffe066');
        this._log('下一張打出的卡牌將發動兩次！');
        break;
      case 'reduce_hand_cost': {
        var red = Math.max(1, val);
        for (var hc = 0; hc < this.hand.length; hc++) {
          this.hand[hc].cost_reduction = Number(this.hand[hc].cost_reduction || 0) + red;
        }
        this._float('player', '手牌耗能 -' + red, '#55efc4');
        this._log('目前手牌耗能降低 ' + red + ' 點（本回合有效）！');
        break;
      }
      default:
        break;
    }
  };

  CombatEngine.prototype._handleSummon = function (eff) {
    var sid = String(eff.summon_id || 'taiwan_animal');
    var sname = String(eff.summon_name || '台灣神獸');
    this._sfx('summon');

    for (var i = 0; i < this.summons.length; i++) {
      if (this.summons[i].summonId === sid) {
        this.summons[i].refreshAndBoost(eff);
        this._float('summon_' + i, '強化 Lv.' + this.summons[i].level, '#ffe066');
        this._log('【' + sname + '】氣勢大漲！回合刷新並獲得強化！');
        return;
      }
    }

    var inst = new SummonInstance(eff);
    if (this.summons.length < MAX_SUMMONS) {
      this.summons.push(inst);
      this._float('summon_' + (this.summons.length - 1), '召喚 ' + sname + '！', '#55efc4');
      this._log('召喚了【' + sname + '】（持續 ' + inst.duration + ' 回合）！');
    } else {
      var repIdx = 0;
      for (var j = 1; j < this.summons.length; j++) {
        if (this.summons[j].duration < this.summons[repIdx].duration) repIdx = j;
      }
      var oldName = this.summons[repIdx].name;
      this.summons[repIdx] = inst;
      this._float('summon_' + repIdx, '接棒 ' + sname + '！', '#55efc4');
      this._log('神獸欄位已滿，【' + sname + '】接替【' + oldName + '】上場！');
    }
  };

  CombatEngine.prototype._dealDamageToEnemy = function (enemy, amount, bypassBlock) {
    if (!enemy || !enemy.isAlive() || amount <= 0) return { hpLost: 0, blocked: 0, killed: false };
    var res = enemy.takeDamage(amount, bypassBlock);
    if (res.hpLost > 0) {
      this._sfx('hit');
      this._float(enemy.uid, '-' + res.hpLost, '#ff6b6b');
      this._hitFx(enemy.uid, 'damage');
    } else if (res.blocked > 0) {
      this._sfx('block');
      this._float(enemy.uid, '格擋 ' + res.blocked, '#74b9ff');
      this._hitFx(enemy.uid, 'block');
    }
    if (res.killed) {
      this._log('擊敗了【' + enemy.name + '】！');
      this.gm.runStats.enemies_defeated = Number(this.gm.runStats.enemies_defeated || 0) + 1;
      if (enemy.tier === 'elite') {
        this.gm.runStats.elites_defeated = Number(this.gm.runStats.elites_defeated || 0) + 1;
      }
      this._triggerRelics('on_kill');
      this._checkBattleEnd();
    }
    return res;
  };

  CombatEngine.prototype._applyPoisonToEnemy = function (enemy, amount) {
    if (!enemy || !enemy.isAlive() || amount <= 0) return;
    enemy.poison += amount;
    this._sfx('poison');
    this._float(enemy.uid, '毒 +' + amount, '#55efc4');
    this._hitFx(enemy.uid, 'poison');
  };

  CombatEngine.prototype.gainPlayerBlock = function (amount, playAudio) {
    if (amount <= 0) return;
    this.playerBlock += amount;
    if (playAudio !== false) this._sfx('block');
    this._float('player', '+' + amount + ' 格擋', '#74b9ff');
    this._hitFx('player', 'block');
  };

  CombatEngine.prototype.healPlayer = function (amount, allowRelicTrigger) {
    if (amount <= 0 || this.playerHp <= 0) return 0;
    var before = this.playerHp;
    this.playerHp = Math.min(this.playerMaxHp, this.playerHp + amount);
    var healed = this.playerHp - before;
    this.gm.hp = this.playerHp;
    this._sfx('heal');
    if (healed > 0) {
      this._float('player', '+' + healed + ' 生命', '#55efc4');
      this._hitFx('player', 'heal');
      this._log('回復了 ' + healed + ' 點生命。');
    }
    if (allowRelicTrigger !== false && !this._inHealTrigger && healed > 0) {
      this._inHealTrigger = true;
      this._triggerRelics('on_heal');
      this._inHealTrigger = false;
    }
    return healed;
  };

  CombatEngine.prototype.damagePlayer = function (amount, bypassBlock) {
    if (amount <= 0 || this.isBattleOver) return { hpLost: 0, blocked: 0 };
    var rem = amount;
    var blocked = 0;
    if (!bypassBlock && this.playerBlock > 0) {
      blocked = Math.min(this.playerBlock, rem);
      this.playerBlock -= blocked;
      rem -= blocked;
    }
    var hpLost = Math.min(this.playerHp, rem);
    this.playerHp -= hpLost;
    this.gm.hp = this.playerHp;

    if (hpLost > 0) {
      this._sfx('hit');
      this._float('player', '-' + hpLost, '#ff4757');
      this._hitFx('player', 'damage');
      if (!this._inDamageTrigger && this.playerHp > 0) {
        this._inDamageTrigger = true;
        this._triggerRelics('on_take_damage');
        this._inDamageTrigger = false;
      }
    } else if (blocked > 0) {
      this._sfx('block');
      this._float('player', '完美格擋！', '#74b9ff');
      this._hitFx('player', 'block');
    }
    this._checkBattleEnd();
    return { hpLost: hpLost, blocked: blocked };
  };

  CombatEngine.prototype.endPlayerTurn = function () {
    if (this.isBattleOver || !this.playerTurnActive) return;
    this.resolvePlayerTurnEnd();
    if (this.isBattleOver) return;
    for (var i = 0; i < this.enemies.length; i++) {
      if (this.isBattleOver) break;
      this.resolveSingleEnemyTurn(i);
    }
    if (!this.isBattleOver) {
      this.startNextPlayerTurn();
    }
  };

  CombatEngine.prototype.resolvePlayerTurnEnd = function () {
    if (this.isBattleOver || !this.playerTurnActive) return;
    this.playerTurnActive = false;
    this.doubleNextCard = 0;
    this._hadVulnBeforeEnemyTurn = this.playerVulnerable > 0;
    this._sfx('turn_end');

    this._triggerRelics('turn_end');
    if (this.isBattleOver) return;

    this._resolveSummonsEndOfTurn();
    if (this.isBattleOver) return;

    while (this.hand.length > 0) {
      var c = this.hand.pop();
      c.cost_reduction = 0;
      this.discardPile.push(c);
    }

    if (this.playerWeak > 0) this.playerWeak -= 1;
    this._checkBattleEnd();
  };

  CombatEngine.prototype._resolveSummonsEndOfTurn = function () {
    var expired = [];
    for (var i = 0; i < this.summons.length; i++) {
      if (this.isBattleOver) break;
      var s = this.summons[i];
      var tIdx = this.getFirstAliveEnemyIndex();
      if (s.atk > 0 && tIdx >= 0) {
        var enemy = this.enemies[tIdx];
        var dmg = s.atk;
        if (enemy.vulnerable > 0) dmg = Math.floor(dmg * 1.5);
        this._log('神獸【' + s.name + '】出擊！');
        this._dealDamageToEnemy(enemy, Math.max(1, dmg), false);
      }
      if (!this.isBattleOver && s.poison > 0) {
        tIdx = this.getFirstAliveEnemyIndex();
        if (tIdx >= 0) this._applyPoisonToEnemy(this.enemies[tIdx], s.poison);
      }
      if (!this.isBattleOver && s.block > 0) {
        this.gainPlayerBlock(s.block, true);
      }
      if (!this.isBattleOver && s.heal > 0) {
        this.healPlayer(s.heal, true);
      }
      if (s.tickDuration()) expired.push(i);
    }
    for (var j = expired.length - 1; j >= 0; j--) {
      var gone = this.summons.splice(expired[j], 1)[0];
      if (gone) this._log('【' + gone.name + '】功成身退，鑽回茄芷袋休息。');
    }
  };

  CombatEngine.prototype.resolveSingleEnemyTurn = function (enemyIndex) {
    if (this.isBattleOver || enemyIndex < 0 || enemyIndex >= this.enemies.length) return;
    var enemy = this.enemies[enemyIndex];
    if (!enemy.isAlive()) return;

    if (enemy.poison > 0) {
      var pRes = enemy.processPoisonTick();
      if (pRes.damage > 0) {
        this._sfx('poison');
        this._float(enemy.uid, '-' + pRes.damage + ' 毒', '#55efc4');
        this._hitFx(enemy.uid, 'poison');
        this._log('【' + enemy.name + '】毒發受到 ' + pRes.damage + ' 點傷害！');
      }
      if (pRes.killed) {
        this._log('【' + enemy.name + '】毒發身亡！');
        this.gm.runStats.enemies_defeated = Number(this.gm.runStats.enemies_defeated || 0) + 1;
        if (enemy.tier === 'elite') {
          this.gm.runStats.elites_defeated = Number(this.gm.runStats.elites_defeated || 0) + 1;
        }
        this._triggerRelics('on_kill');
        this._checkBattleEnd();
        return;
      }
    }

    enemy.block = 0;
    var intent = enemy.getCurrentIntent();
    var t = String(intent.type || 'attack');
    var lbl = String(intent.label || '攻擊');
    var val = Number(intent.value || 0);
    var hits = Math.max(1, Number(intent.hits || 1));
    var blk = Number(intent.block || 0);
    var strVal = Number(intent.strength || 0);
    var healVal = Number(intent.heal || 0);
    var debuffType = String(intent.debuff || '');
    var debuffVal = Math.max(1, Number(intent.debuff_value || 1));

    switch (t) {
      case 'attack':
      case 'heavy_attack':
        this._log('【' + enemy.name + '】施展「' + lbl + '」！');
        this._executeEnemyAttack(enemy, val, hits);
        break;
      case 'defend': {
        var amt = blk > 0 ? blk : val;
        enemy.block += amt;
        this._sfx('block');
        this._float(enemy.uid, '+' + amt + ' 格擋', '#74b9ff');
        this._log('【' + enemy.name + '】獲得 ' + amt + ' 點格擋。');
        break;
      }
      case 'attack_defend':
        this._log('【' + enemy.name + '】施展「' + lbl + '」，攻守兼備！');
        this._executeEnemyAttack(enemy, val, hits);
        if (enemy.isAlive() && !this.isBattleOver && blk > 0) {
          enemy.block += blk;
          this._float(enemy.uid, '+' + blk + ' 格擋', '#74b9ff');
        }
        break;
      case 'attack_debuff':
        this._log('【' + enemy.name + '】施展「' + lbl + '」！');
        this._executeEnemyAttack(enemy, val, hits);
        if (!this.isBattleOver && enemy.isAlive()) {
          this._applyDebuffToPlayer(debuffType, debuffVal);
        }
        break;
      case 'defend_buff':
        if (blk > 0) {
          enemy.block += blk;
          this._float(enemy.uid, '+' + blk + ' 格擋', '#74b9ff');
        }
        if (strVal !== 0) {
          enemy.strength += strVal;
          this._float(enemy.uid, '力量 +' + strVal, '#ffd87a');
        }
        this._log('【' + enemy.name + '】使用「' + lbl + '」。');
        break;
      case 'buff':
        if (strVal !== 0) {
          enemy.strength += strVal;
          this._float(enemy.uid, '力量 +' + strVal, '#ffd87a');
        }
        if (healVal > 0) {
          var before = enemy.hp;
          enemy.hp = Math.min(enemy.maxHp, enemy.hp + healVal);
          var healed = enemy.hp - before;
          if (healed > 0) this._float(enemy.uid, '+' + healed + ' 生命', '#55efc4');
        }
        this._log('【' + enemy.name + '】施展「' + lbl + '」，氣勢暴漲！');
        break;
      default:
        this._executeEnemyAttack(enemy, Math.max(4, val), 1);
        break;
    }

    if (!this.isBattleOver && enemy.isAlive()) {
      enemy.advanceIntent();
      enemy.decayDebuffs();
    }
    this._checkBattleEnd();
  };

  CombatEngine.prototype._executeEnemyAttack = function (enemy, baseValue, hits) {
    for (var h = 0; h < hits; h++) {
      if (this.isBattleOver || !enemy.isAlive()) break;
      var dmg = enemy.calculateIntentDamage(baseValue, this.playerVulnerable);
      this.damagePlayer(dmg, false);
      if (!this.isBattleOver && this.playerThorns > 0 && enemy.isAlive()) {
        this._log('荊棘反傷！彈回 ' + this.playerThorns + ' 點傷害給【' + enemy.name + '】！');
        this._dealDamageToEnemy(enemy, this.playerThorns, false);
      }
    }
  };

  CombatEngine.prototype._applyDebuffToPlayer = function (debuffType, amount) {
    if (amount <= 0) return;
    if (debuffType === 'weak') {
      this.playerWeak += amount;
      this._float('player', '虛弱 +' + amount, '#c39bd3');
    } else if (debuffType === 'vulnerable') {
      this.playerVulnerable += amount;
      this._float('player', '易傷 +' + amount, '#f5b041');
    } else if (debuffType === 'poison') {
      this.playerPoison += amount;
      this._sfx('poison');
      this._float('player', '中毒 +' + amount, '#55efc4');
    }
  };

  CombatEngine.prototype.startNextPlayerTurn = function () {
    if (this.isBattleOver) return;
    if (this._hadVulnBeforeEnemyTurn && this.playerVulnerable > 0) {
      this.playerVulnerable -= 1;
    }
    this._hadVulnBeforeEnemyTurn = false;

    if (this.playerPoison > 0) {
      var pDmg = this.playerPoison;
      this.playerPoison = Math.max(0, this.playerPoison - 1);
      this._log('玩家毒發受到 ' + pDmg + ' 點傷害！');
      this.damagePlayer(pDmg, true);
      if (this.isBattleOver) return;
    }

    this.turnNumber += 1;
    this.playerBlock = 0;
    this.energy = this.maxEnergy;
    this.cardsPlayedThisTurn = 0;
    this.doubleNextCard = 0;

    this.drawCards(Math.max(1, this.gm.getStartingDraw()));
    this._triggerRelics('turn_start');
    if (!this.isBattleOver) {
      this.playerTurnActive = true;
      this._log('── 第 ' + this.turnNumber + ' 回合 ──');
    }
  };

  CombatEngine.prototype._triggerRelics = function (triggerName) {
    var owned = this.gm.relics || [];
    for (var i = 0; i < owned.length; i++) {
      var rid = typeof owned[i] === 'object' ? owned[i].id : owned[i];
      var rel = this.gm.data.getRelic(rid);
      if (!rel || rel.trigger !== triggerName || !rel.effect) continue;
      var eff = rel.effect;
      if (eff.type && Number(eff.value || 0) !== 0) {
        this._executeRelicEffect(eff.type, Number(eff.value), rel.name);
      }
      if (eff.extra_type && Number(eff.extra_value || 0) !== 0) {
        this._executeRelicEffect(eff.extra_type, Number(eff.extra_value), rel.name);
      }
    }
  };

  CombatEngine.prototype._executeRelicEffect = function (effType, val, relicName) {
    var alive, i;
    switch (effType) {
      case 'draw':
        if (this.drawCards(val) > 0) this._log('遺物【' + relicName + '】：抽 ' + val + ' 張牌。');
        break;
      case 'block':
        this.gainPlayerBlock(val, true);
        this._log('遺物【' + relicName + '】：獲得 ' + val + ' 點格擋。');
        break;
      case 'heal':
        this.healPlayer(val, true);
        break;
      case 'energy':
        this.energy += val;
        this._float('player', '+' + val + ' 能量', '#ffe066');
        this._log('遺物【' + relicName + '】：能量 +' + val + '。');
        break;
      case 'strength':
        this.playerStrength += val;
        this._float('player', '力量 +' + val, '#ffd87a');
        this._log('遺物【' + relicName + '】：力量 +' + val + '。');
        break;
      case 'poison_all':
        alive = this.getAliveEnemies();
        for (i = 0; i < alive.length; i++) this._applyPoisonToEnemy(alive[i], val);
        this._log('遺物【' + relicName + '】：全體敵人中毒 +' + val + '。');
        break;
      case 'damage_all':
        alive = this.getAliveEnemies();
        for (i = 0; i < alive.length; i++) this._dealDamageToEnemy(alive[i], val, false);
        this._log('遺物【' + relicName + '】：全體敵人受到 ' + val + ' 點傷害！');
        break;
      case 'thorns':
        this.playerThorns += val;
        this._float('player', '反傷 +' + val, '#82e0aa');
        break;
      case 'gold':
        this.gm.changeGold(val);
        this._sfx('coin');
        this._float('player', '+' + val + ' 銅板', '#ffe066');
        this._log('遺物【' + relicName + '】：獲得 ' + val + ' 枚銅板。');
        break;
      case 'fragments':
        this.gm.addFragments(val);
        this._float('player', '+' + val + ' 記憶碎片', '#94d4ff');
        break;
      case 'max_hp':
        break;
      default:
        break;
    }
  };

  CombatEngine.prototype._checkBattleEnd = function () {
    if (this.isBattleOver) return;
    if (this.playerHp <= 0) {
      this.isBattleOver = true;
      this.playerTurnActive = false;
      this.battleResult = 'defeat';
      this._sfx('defeat');
      this._log('體力耗盡……你被茄芷袋吐回現實的床上了！');
      if (this.cb.onBattleLost) this.cb.onBattleLost();
      return;
    }
    if (this.getAliveEnemies().length === 0) {
      this.isBattleOver = true;
      this.playerTurnActive = false;
      this.battleResult = 'victory';
      this._sfx('victory');
      this.rewards = this._buildVictoryRewards();
      this._log('戰鬥勝利！獲得 ' + this.rewards.gold + ' 銅板、' + this.rewards.fragments + ' 記憶碎片！');
      if (this.cb.onBattleWon) this.cb.onBattleWon(this.rewards);
    }
  };

  CombatEngine.prototype._buildVictoryRewards = function () {
    var bonusPct = this.gm.getMetaBonus('fragment_bonus');
    var goldReward = 16 + this.floorNum * 2 + randInt(0, 6);
    var baseFrag = 4 + Math.floor(this.floorNum / 3);
    var relicReward = null;
    var isBoss = this.tier === 'boss' || this.floorNum >= TOTAL_FLOORS;

    if (this.tier === 'elite') {
      goldReward = 32 + this.floorNum * 2 + randInt(0, 8);
      baseFrag = 12 + Math.floor(this.floorNum / 2);
      relicReward = this.gm.data.getRandomRelic(this.gm.relics);
    } else if (isBoss) {
      goldReward = 80;
      baseFrag = 35;
    }

    var fragReward = Math.max(1, Math.round(baseFrag * (1 + bonusPct / 100)));
    var cardChoices = isBoss ? [] : this.gm.data.getRandomCards(3, '', true);

    return {
      gold: goldReward,
      fragments: fragReward,
      bonus_pct: bonusPct,
      relic: relicReward,
      card_choices: cardChoices,
      is_boss: isBoss,
      tier: this.tier,
      floor: this.floorNum
    };
  };

  var api = {
    TOTAL_FLOORS: TOTAL_FLOORS,
    DataStore: DataStore,
    GameManager: GameManager,
    CombatEngine: CombatEngine,
    EnemyInstance: EnemyInstance,
    SummonInstance: SummonInstance,
    generateAct1Map: generateAct1Map
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.GajiCombat = api;
  }
})(typeof window !== 'undefined' ? window : globalThis);
