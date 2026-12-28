/* 茄芷袋尖塔 — Mobile Web PWA 主應用程式控制器（手繪台灣水彩版）
 * 完整涵蓋 15 層 Act 1 爬塔流程與手繪水彩場景、透明角色/卡牌/舊物圖示、UI 數值圖示。
 */
(function () {
  'use strict';

  var appEl = document.getElementById('app');
  var modalRoot = document.getElementById('modal-root');
  var toastRoot = document.getElementById('toast-root');

  var Icons = window.GajiIcons;
  var Sfx = window.GajiSfx;
  var Core = window.GajiCombat;

  var dataStore = new Core.DataStore();
  var gm = null;
  var combat = null;

  var state = {
    screen: 'loading',
    metaTab: 'upgrades',
    selectedHandIdx: -1,
    targetEnemyIdx: 0,
    enemyAnimating: false,
    battleRewardClaimed: false,
    currentEvent: null,
    eventOutcome: null,
    restResult: null,
    shopData: null,
    endingSummary: null
  };

  var CATEGORY_META = {
    food: { label: '料理', color: '#c83e3b' },
    animal: { label: '神獸', color: '#cc7420' },
    plant: { label: '植物', color: '#2d7d46' },
    item: { label: '生活', color: '#1f5c99' }
  };

  var NODE_META = {
    battle: { icon: 'battle', label: '遭遇戰' },
    elite: { icon: 'elite', label: '菁英戰' },
    event: { icon: 'event', label: '渡口奇遇' },
    rest: { icon: 'rest', label: '阿嬤灶腳' },
    shop: { icon: 'shop', label: '柑仔店' },
    boss: { icon: 'boss', label: '萬界魔王' }
  };

  function esc(str) {
    return String(str == null ? '' : str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function showToast(msg) {
    if (!toastRoot || !msg) return;
    var el = document.createElement('div');
    el.className = 'toast-msg';
    el.textContent = msg;
    toastRoot.appendChild(el);
    setTimeout(function () {
      if (el.parentNode) el.parentNode.removeChild(el);
    }, 2300);
  }

  function closeModal() {
    if (modalRoot) modalRoot.innerHTML = '';
  }

  function openModal(title, bodyHtml, footerHtml, onMount) {
    closeModal();
    var backdrop = document.createElement('div');
    backdrop.className = 'modal-backdrop';
    backdrop.innerHTML =
      '<div class="modal-sheet" role="dialog" aria-modal="true">' +
      '  <div class="modal-header">' +
      '    <h2 class="modal-title">' + esc(title) + '</h2>' +
      '    <button type="button" class="btn btn-dark btn-sm" data-modal-close>✕ 關閉</button>' +
      '  </div>' +
      '  <div class="modal-body">' + bodyHtml + '</div>' +
      (footerHtml ? '  <div class="modal-footer">' + footerHtml + '</div>' : '') +
      '</div>';

    backdrop.addEventListener('click', function (e) {
      if (e.target === backdrop || e.target.closest('[data-modal-close]')) {
        Sfx.play('click');
        closeModal();
      }
    });
    modalRoot.appendChild(backdrop);
    if (typeof onMount === 'function') onMount(backdrop);
  }

  function muteBtnHtml() {
    return '<button type="button" class="btn btn-dark btn-icon" data-toggle-mute aria-label="切換靜音">' +
      (Sfx.isMuted() ? '🔇' : '🔊') + '</button>';
  }

  function bindGlobalHudEvents(rootEl) {
    var muteBtn = rootEl.querySelector('[data-toggle-mute]');
    if (muteBtn) {
      muteBtn.addEventListener('click', function () {
        Sfx.toggleMute();
        muteBtn.textContent = Sfx.isMuted() ? '🔇' : '🔊';
        showToast(Sfx.isMuted() ? '已靜音' : '已開啟音效');
      });
    }
    var deckBtn = rootEl.querySelector('[data-open-deck]');
    if (deckBtn) {
      deckBtn.addEventListener('click', function () {
        Sfx.play('click');
        openDeckModal('目前茄芷袋牌組（' + gm.deck.length + ' 張）', gm.deck);
      });
    }
    var relicBtn = rootEl.querySelector('[data-open-relics]');
    if (relicBtn) {
      relicBtn.addEventListener('click', function () {
        Sfx.play('click');
        openRelicsModal();
      });
    }
  }

  function buildMiniHudHtml(extraLeft) {
    return (
      '<div class="hud-bar">' +
      '  <div class="hud-stats">' +
      (extraLeft || '') +
      '    <span class="hud-pill hp">' + Icons.getUiImg('heart') + ' ' + gm.hp + '/' + gm.maxHp + '</span>' +
      '    <span class="hud-pill gold">🪙 ' + gm.gold + '</span>' +
      '    <span class="hud-pill frag">' + Icons.getUiImg('fragment') + ' ' + gm.runFragments + '</span>' +
      '  </div>' +
      '  <div class="hud-actions">' +
      '    <button type="button" class="btn btn-blue btn-sm" data-open-deck>牌組(' + gm.deck.length + ')</button>' +
      '    <button type="button" class="btn btn-green btn-sm" data-open-relics>舊物(' + gm.relics.length + ')</button>' +
      '    ' + muteBtnHtml() +
      '  </div>' +
      '</div>'
    );
  }

  function renderSceneBanner(sceneKey, title, sub) {
    return (
      '<div class="scene-banner">' +
      '  <img class="scene-banner-img" src="' + esc(Icons.getSceneUrl(sceneKey)) + '" alt="' + esc(title) + '" decoding="async" />' +
      '  <div class="scene-banner-overlay">' +
      '    <div class="scene-banner-title">' + esc(title) + '</div>' +
      (sub ? '    <div class="scene-banner-sub">' + esc(sub) + '</div>' : '') +
      '  </div>' +
      '</div>'
    );
  }

  // ==================== 共用彈窗（牌組 / 牌堆 / 舊物 / 選牌器） ====================
  function renderCardRowHtml(card, extraNote, clickableUid) {
    var cat = CATEGORY_META[card.category] || CATEGORY_META.item;
    var effCost = card.cost_reduction ? Math.max(0, card.cost - card.cost_reduction) : card.cost;
    return (
      '<div class="deck-card-row cat-' + esc(card.category) + (clickableUid ? ' clickable' : '') + '"' +
      (clickableUid ? ' data-pick-uid="' + esc(clickableUid) + '"' : '') + '>' +
      '  <div class="shop-offer-icon">' + Icons.getImg(card.icon, card.name) + '</div>' +
      '  <div style="flex:1;min-width:0;">' +
      '    <div style="display:flex;align-items:center;justify-content:space-between;gap:6px;">' +
      '      <strong style="font-size:14px;color:' + (card.upgraded ? '#1c6b36' : '#2e1e14') + ';">' +
      '        [' + effCost + '費] ' + esc(card.name) + '</strong>' +
      '      <span style="font-size:11px;color:' + cat.color + ';font-weight:800;">' + cat.label + '</span>' +
      '    </div>' +
      '    <div style="font-size:12.5px;color:#4a3324;margin-top:3px;line-height:1.4;font-weight:600;">' + esc(card.description) + '</div>' +
      (card.flavor ? '<div style="font-size:11px;color:#7e6552;margin-top:2px;">' + esc(card.flavor) + '</div>' : '') +
      (extraNote ? '<div class="upgrade-preview-note">' + esc(extraNote) + '</div>' : '') +
      '  </div>' +
      '</div>'
    );
  }

  function openDeckModal(title, cards) {
    var html = cards.length === 0
      ? '<p style="text-align:center;color:#7e6552;">目前沒有卡牌。</p>'
      : cards.map(function (c) { return renderCardRowHtml(c, '', ''); }).join('');
    openModal(title, html, '');
  }

  function openRelicsModal() {
    var owned = gm.relics || [];
    var html = owned.length === 0
      ? '<p style="text-align:center;color:#7e6552;">尚未收集任何阿嬤舊物。</p>'
      : owned.map(function (rid) {
          var rel = dataStore.getRelic(rid);
          if (!rel) return '';
          return (
            '<div class="glass-panel relic-story-card">' +
            '  <div class="relic-icon-wrap">' + Icons.getImg(rel.icon, rel.name) + '</div>' +
            '  <div class="relic-story-body">' +
            '    <div class="relic-name">' + esc(rel.name) + '</div>' +
            '    <div class="relic-eff">' + esc(rel.effect_text) + '</div>' +
            '    <div class="relic-story-text">' + esc(rel.story) + '</div>' +
            '  </div>' +
            '</div>'
          );
        }).join('');
    openModal('🎒 隨身阿嬤舊物（' + owned.length + ' 件）', html, '');
  }

  function openCardPickerModal(title, subtitle, cards, onPick) {
    var body = '<div style="font-size:13px;font-weight:800;color:#8f3c16;margin-bottom:4px;">' + esc(subtitle) + '</div>' +
      cards.map(function (c) {
        return renderCardRowHtml(c, c.preview_text || '', c.uid);
      }).join('');
    openModal(title, body, '', function (backdrop) {
      backdrop.querySelectorAll('[data-pick-uid]').forEach(function (row) {
        row.addEventListener('click', function () {
          var uid = row.getAttribute('data-pick-uid');
          closeModal();
          if (typeof onPick === 'function') onPick(uid);
        });
      });
    });
  }

  // ==================== 1. 標題畫面 ====================
  function renderTitleScreen() {
    state.screen = 'title';
    var saved = gm.getSavedRunPreview();
    var unlockedCnt = (gm.unlockedRelicStories || []).length;
    var totalRelics = dataStore.relicsOrdered.length || 14;

    appEl.innerHTML =
      '<div class="screen title-screen">' +
      '  <div class="title-top-row">' +
      '    <span class="gaji-ribbon">' +
      '      <span class="gaji-dots">' +
      '        <span style="background:#c83e3b;"></span>' +
      '        <span style="background:#2d7d46;"></span>' +
      '        <span style="background:#1f5c99;"></span>' +
      '      </span>' +
      '      台灣手繪水彩版・15層完整收錄' +
      '    </span>' +
      '    ' + muteBtnHtml() +
      '  </div>' +
      '  <div class="title-hero">' +
      '    <div class="hero-scene-card">' +
      '      <img class="hero-scene-img" src="' + esc(Icons.getSceneUrl('title')) + '" alt="茄芷袋尖塔手繪主視覺" />' +
      '    </div>' +
      '    <h1 class="title-main">茄芷袋尖塔</h1>' +
      '    <div class="title-en">GAJI SPIRE</div>' +
      '    <p class="title-narrative">深夜床邊的紅綠藍茄芷袋突然敞開微光。鑽進袋口、穿越 2024 到 1955 的十五個台灣年代，打敗袋底萬界魔王，再見阿嬤最後一面。</p>' +
      '    <div class="title-meta-strip">' +
      '      <div class="meta-stat-box">' +
      '        <div class="meta-stat-val">' + Icons.getUiImg('fragment') + ' ' + gm.totalFragments + '</div>' +
      '        <div class="meta-stat-lbl">記憶碎片</div>' +
      '      </div>' +
      '      <div class="meta-stat-box">' +
      '        <div class="meta-stat-val">' + gm.victories + ' / ' + gm.runsPlayed + '</div>' +
      '        <div class="meta-stat-lbl">重逢 / 爬塔</div>' +
      '      </div>' +
      '      <div class="meta-stat-box">' +
      '        <div class="meta-stat-val">' + unlockedCnt + ' / ' + totalRelics + '</div>' +
      '        <div class="meta-stat-lbl">阿嬤舊物誌</div>' +
      '      </div>' +
      '    </div>' +
      '  </div>' +
      '  <div class="title-actions">' +
      (saved
        ? '<button type="button" class="btn btn-green btn-lg btn-block" id="btn-continue-run">▶ 繼續爬塔（第 ' + Math.max(1, saved.floor) + ' 層・HP ' + saved.hp + '/' + saved.maxHp + '）</button>'
        : '') +
      '    <button type="button" class="btn btn-red btn-lg btn-block" id="btn-start-run">進入茄芷袋（開始爬塔）</button>' +
      '    <button type="button" class="btn btn-blue btn-lg btn-block" id="btn-meta-hub">阿嬤房間・記憶碎片升級</button>' +
      '  </div>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    var contBtn = document.getElementById('btn-continue-run');
    if (contBtn) {
      contBtn.addEventListener('click', function () {
        Sfx.play('bag_swallow');
        if (gm.loadSavedRun()) {
          renderMapScreen();
        } else {
          showToast('找不到可繼續的進度，請重新開始爬塔');
          renderTitleScreen();
        }
      });
    }

    document.getElementById('btn-start-run').addEventListener('click', function () {
      Sfx.play('bag_swallow');
      gm.startNewRun();
      renderMapScreen();
    });

    document.getElementById('btn-meta-hub').addEventListener('click', function () {
      Sfx.play('click');
      renderMetaHubScreen();
    });
  }

  // ==================== 2. 阿嬤房間（永久升級 + 舊物故事館） ====================
  function renderMetaHubScreen() {
    state.screen = 'meta_hub';
    var upgrades = dataStore.getMetaUpgrades();
    var relics = dataStore.getAllRelics();
    var unlocked = gm.unlockedRelicStories || [];

    var contentHtml = '';
    if (state.metaTab === 'upgrades') {
      contentHtml = upgrades.map(function (up) {
        var lvl = gm.getMetaLevel(up.id);
        var maxLvl = Number(up.max_level || 1);
        var cost = gm.getMetaCost(up.id);
        var isMax = lvl >= maxLvl || cost < 0;
        var canAfford = !isMax && gm.totalFragments >= cost;
        var pips = '';
        for (var i = 0; i < maxLvl; i++) {
          pips += '<span class="level-pip' + (i < lvl ? ' filled' : '') + '"></span>';
        }
        var totalVal = lvl * Number(up.value_per_level || 0);
        var unit = up.stat === 'fragment_bonus' ? '%' : '';
        return (
          '<div class="glass-panel upgrade-card">' +
          '  <div class="upgrade-head">' +
          '    <div class="upgrade-name">' + esc(up.name) + '</div>' +
          '    <span class="upgrade-lvl">Lv.' + lvl + ' / ' + maxLvl + (lvl > 0 ? '（+' + totalVal + unit + '）' : '') + '</span>' +
          '  </div>' +
          '  <div class="upgrade-desc">' + esc(up.description) + '</div>' +
          '  <div class="level-pips">' + pips + '</div>' +
          '  <button type="button" class="btn ' + (isMax ? 'btn-dark' : (canAfford ? 'btn-amber' : 'btn-dark')) + ' btn-block"' +
          '    data-buy-upgrade="' + esc(up.id) + '"' + (canAfford ? '' : ' disabled') + '>' +
          (isMax ? '已滿級' : (canAfford ? '升級・消耗 ' + cost + ' 記憶碎片' : '記憶碎片不足（需 ' + cost + '）')) +
          '  </button>' +
          '</div>'
        );
      }).join('');
    } else {
      contentHtml =
        '<div class="glass-panel warm" style="font-size:13px;color:#4a3324;">' +
        '  已收錄 <strong>' + unlocked.length + ' / ' + relics.length + '</strong> 件阿嬤的珍藏舊物。在爬塔途中撿到或購買舊物即可解鎖完整故事。' +
        '</div>' +
        relics.map(function (rel) {
          var isUnlocked = unlocked.indexOf(rel.id) >= 0;
          return (
            '<div class="glass-panel relic-story-card' + (isUnlocked ? '' : ' locked') + '">' +
            '  <div class="relic-icon-wrap">' + Icons.getImg(rel.icon, rel.name) + '</div>' +
            '  <div class="relic-story-body">' +
            '    <div class="relic-name">' + esc(rel.name) + (isUnlocked ? '' : ' 🔒') + '</div>' +
            '    <div class="relic-eff">' + esc(rel.effect_text) + '</div>' +
            '    <div class="relic-story-text">' +
            (isUnlocked ? esc(rel.story) : '尚未在茄芷袋中遇見這件舊物，繼續深入袋底探索吧！') +
            '    </div>' +
            '  </div>' +
            '</div>'
          );
        }).join('');
    }

    appEl.innerHTML =
      '<div class="screen">' +
      '  <div class="hud-bar">' +
      '    <div class="hud-stats">' +
      '      <span class="hud-pill floor">🏠 阿嬤的房間</span>' +
      '      <span class="hud-pill frag">' + Icons.getUiImg('fragment') + ' 記憶碎片：' + gm.totalFragments + '</span>' +
      '    </div>' +
      '    <div class="hud-actions">' + muteBtnHtml() + '</div>' +
      '  </div>' +
      '  <div class="tab-bar">' +
      '    <button type="button" class="tab-btn' + (state.metaTab === 'upgrades' ? ' active' : '') + '" data-tab="upgrades">記憶碎片升級</button>' +
      '    <button type="button" class="tab-btn' + (state.metaTab === 'stories' ? ' active' : '') + '" data-tab="stories">阿嬤舊物故事館</button>' +
      '  </div>' +
      '  <div class="scroll-area">' + contentHtml + '</div>' +
      '  <button type="button" class="btn btn-red btn-lg btn-block" id="btn-meta-back">返回標題畫面</button>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    appEl.querySelectorAll('[data-tab]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        Sfx.play('click');
        state.metaTab = btn.getAttribute('data-tab');
        renderMetaHubScreen();
      });
    });

    appEl.querySelectorAll('[data-buy-upgrade]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var uid = btn.getAttribute('data-buy-upgrade');
        if (gm.buyMetaUpgrade(uid)) {
          Sfx.play('upgrade');
          showToast('記憶更清晰了！永久強化已生效');
          renderMetaHubScreen();
        }
      });
    });

    document.getElementById('btn-meta-back').addEventListener('click', function () {
      Sfx.play('click');
      renderTitleScreen();
    });
  }

  // ==================== 3. 15 層分支地圖 ====================
  function renderMapScreen() {
    state.screen = 'map';
    if (!gm.mapData) gm.mapData = Core.generateAct1Map(dataStore);
    gm.saveRun();

    var nextFloor = Math.min(Core.TOTAL_FLOORS, Math.max(1, gm.currentFloor + 1));
    var era = dataStore.getEra(nextFloor);
    var reachable = gm.getReachableNodeIds();
    var visitedSet = {};
    gm.visitedNodes.forEach(function (id) { visitedSet[id] = true; });
    var reachableSet = {};
    reachable.forEach(function (id) { reachableSet[id] = true; });

    var rowHeight = 88;
    var topPad = 48;
    var bottomPad = 64;
    var totalHeight = topPad + (Core.TOTAL_FLOORS - 1) * rowHeight + bottomPad;

    var posMap = {};
    var floors = gm.mapData.floors;
    for (var fi = 0; fi < floors.length; fi++) {
      var y = topPad + fi * rowHeight;
      var nodes = floors[fi].nodes;
      for (var ni = 0; ni < nodes.length; ni++) {
        var nd = nodes[ni];
        var xPct = 24 + nd.x_ratio * 66;
        posMap[nd.id] = { xPct: xPct, y: y, node: nd };
      }
    }

    var svgLines = '';
    for (var i = 0; i < floors.length; i++) {
      var rowNodes = floors[i].nodes;
      for (var j = 0; j < rowNodes.length; j++) {
        var parent = rowNodes[j];
        var p1 = posMap[parent.id];
        for (var k = 0; k < parent.next.length; k++) {
          var childId = parent.next[k];
          var p2 = posMap[childId];
          if (!p2) continue;
          var isTaken = visitedSet[parent.id] && visitedSet[childId];
          var isNextPath = (gm.currentNodeId === parent.id && reachableSet[childId]);
          var x1 = (p1.xPct * 10).toFixed(1);
          var y1 = p1.y.toFixed(1);
          var x2 = (p2.xPct * 10).toFixed(1);
          var y2 = p2.y.toFixed(1);
          var midY = ((p1.y + p2.y) / 2).toFixed(1);
          var strokeColor = isNextPath
            ? '#c83e3b'
            : (isTaken ? '#2d7d46' : 'rgba(110,74,42,0.42)');
          var strokeW = isNextPath ? 5.5 : (isTaken ? 4.5 : 2.8);
          var dash = isNextPath ? 'stroke-dasharray="10 6"' : '';
          svgLines +=
            '<path d="M ' + x1 + ' ' + y1 + ' C ' + x1 + ' ' + midY + ', ' + x2 + ' ' + midY + ', ' + x2 + ' ' + y2 + '"' +
            ' fill="none" stroke="' + strokeColor + '" stroke-width="' + strokeW + '" ' + dash + ' stroke-linecap="round"/>';
        }
      }
    }

    var floorLabelsHtml = '';
    var nodesHtml = '';
    for (var fIdx = 0; fIdx < floors.length; fIdx++) {
      var fl = floors[fIdx];
      var fy = topPad + fIdx * rowHeight;
      var yearStr = fl.era && fl.era.year ? fl.era.year : '';
      floorLabelsHtml +=
        '<div class="map-floor-row" style="top:' + (fy - 11) + 'px;">' +
        '  <span class="map-floor-label">F' + fl.floor + '・' + esc(yearStr) + '</span>' +
        '</div>';

      for (var nIdx = 0; nIdx < fl.nodes.length; nIdx++) {
        var node = fl.nodes[nIdx];
        var p = posMap[node.id];
        var meta = NODE_META[node.type] || NODE_META.battle;
        var isVisited = Boolean(visitedSet[node.id]);
        var isCurrent = gm.currentNodeId === node.id;
        var isReach = Boolean(reachableSet[node.id]);
        var cls = 'map-node type-' + node.type + (node.type === 'boss' ? ' boss' : '');
        if (isCurrent) cls += ' current';
        else if (isReach) cls += ' reachable';
        else if (isVisited) cls += ' visited';
        else cls += ' locked';

        nodesHtml +=
          '<button type="button" class="' + cls + '" style="left:' + p.xPct.toFixed(2) + '%;top:' + p.y + 'px;"' +
          ' data-node-id="' + esc(node.id) + '" ' + (isReach ? '' : 'disabled') + '>' +
          '  <span class="map-node-icon">' + (isVisited && !isCurrent ? '<strong style="font-size:20px;color:#2d7d46;">✓</strong>' : Icons.getImg(meta.icon, meta.label)) + '</span>' +
          '  <span class="map-node-lbl">' + esc(meta.label) + '</span>' +
          '</button>';
      }
    }

    appEl.innerHTML =
      '<div class="screen">' +
      buildMiniHudHtml('<span class="hud-pill floor">F' + gm.currentFloor + '/15</span>') +
      '  <div class="glass-panel warm era-banner">' +
      '    <div class="era-banner-top">' +
      '      <span class="era-title">袋口 ➔ 袋底：第 ' + nextFloor + ' 層（' + esc(era.year) + '）</span>' +
      '      <span class="era-tag">' + (gm.currentFloor === 0 ? '選擇入口路線' : '選擇下一層') + '</span>' +
      '    </div>' +
      '    <div class="era-sub"><strong>' + esc(era.title) + '</strong> — ' + esc(era.subtitle) + '</div>' +
      '  </div>' +
      '  <div class="map-viewport" id="map-viewport">' +
      '    <div class="map-canvas" style="height:' + totalHeight + 'px;">' +
      '      <svg class="map-svg" viewBox="0 0 1000 ' + totalHeight + '" preserveAspectRatio="none">' + svgLines + '</svg>' +
      floorLabelsHtml +
      nodesHtml +
      '    </div>' +
      '  </div>' +
      '  <div class="map-legend">' +
      '    <span>遭遇戰</span><span>菁英戰</span><span>渡口奇遇</span><span>阿嬤灶腳</span><span>柑仔店</span><span>萬界魔王</span>' +
      '    <button type="button" class="btn btn-dark btn-sm" id="btn-map-title" style="min-height:28px;padding:2px 9px;font-size:11px;">回標題</button>' +
      '  </div>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    document.getElementById('btn-map-title').addEventListener('click', function () {
      Sfx.play('click');
      gm.saveRun();
      renderTitleScreen();
    });

    appEl.querySelectorAll('[data-node-id].reachable').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var nodeId = btn.getAttribute('data-node-id');
        enterMapNode(nodeId);
      });
    });

    var viewport = document.getElementById('map-viewport');
    if (viewport) {
      var targetY = topPad + (nextFloor - 1) * rowHeight - viewport.clientHeight * 0.42;
      viewport.scrollTop = Math.max(0, targetY);
    }
  }

  function enterMapNode(nodeId) {
    var node = gm.visitNode(nodeId);
    if (!node) return;
    Sfx.play('click');
    switch (node.type) {
      case 'battle':
        startBattle('normal', node.floor);
        break;
      case 'elite':
        startBattle('elite', node.floor);
        break;
      case 'boss':
        startBattle('boss', node.floor);
        break;
      case 'event':
        startEventScreen(node.floor);
        break;
      case 'rest':
        startRestScreen(node.floor);
        break;
      case 'shop':
        startShopScreen();
        break;
      default:
        startBattle('normal', node.floor);
        break;
    }
  }

  // ==================== 4. 手機觸控戰鬥畫面 ====================
  function spawnFloatingText(targetKey, text, color) {
    var anchor = null;
    if (targetKey === 'player') {
      anchor = document.getElementById('battle-player-bar');
    } else if (targetKey && targetKey.indexOf('summon_') === 0) {
      anchor = document.querySelector('[data-summon-key="' + targetKey + '"]');
    } else {
      anchor = document.querySelector('[data-enemy-uid="' + targetKey + '"]');
    }
    var rect = anchor ? anchor.getBoundingClientRect() : { left: window.innerWidth / 2, top: window.innerHeight * 0.35, width: 0, height: 0 };
    var el = document.createElement('div');
    el.className = 'floating-num';
    el.style.color = color || '#b85a00';
    el.style.left = (rect.left + rect.width * 0.5 + (Math.random() * 24 - 12)) + 'px';
    el.style.top = (rect.top + Math.min(36, rect.height * 0.4)) + 'px';
    el.textContent = text;
    document.body.appendChild(el);
    setTimeout(function () {
      if (el.parentNode) el.parentNode.removeChild(el);
    }, 980);
  }

  function triggerHitFx(targetKey, kind) {
    var el = targetKey === 'player'
      ? document.getElementById('battle-player-bar')
      : document.querySelector('[data-enemy-uid="' + targetKey + '"]');
    if (!el) return;
    var cls = kind === 'damage' ? 'hit-shake' : (kind === 'block' ? 'hit-flash-block' : (kind === 'heal' ? 'hit-flash-heal' : ''));
    if (!cls) return;
    el.classList.remove(cls);
    void el.offsetWidth;
    el.classList.add(cls);
    setTimeout(function () { el.classList.remove(cls); }, 360);
  }

  function startBattle(tier, floorNum) {
    state.screen = 'battle';
    state.selectedHandIdx = -1;
    state.targetEnemyIdx = 0;
    state.enemyAnimating = false;
    state.battleRewardClaimed = false;

    combat = new Core.CombatEngine(gm, {
      onSfx: function (name) { Sfx.play(name); },
      onFloat: function (key, text, color) { spawnFloatingText(key, text, color); },
      onHitFx: function (key, kind) { triggerHitFx(key, kind); },
      onLog: function () {},
      onBattleWon: function (rewards) {
        setTimeout(function () { showBattleVictory(rewards); }, 360);
      },
      onBattleLost: function () {
        setTimeout(function () { showEndingScreen(false); }, 550);
      }
    });

    combat.startCombat(tier, floorNum);
    renderBattleScreen();
  }

  function mapIntentColorForLightBg(rawColor) {
    var map = {
      '#ff7675': '#b52b27',
      '#ff5252': '#9c1c1c',
      '#74b9ff': '#1b558c',
      '#ffa552': '#a8520c',
      '#ff6b81': '#a8223d',
      '#55efc4': '#1d6b3c',
      '#ffe066': '#8c5d05'
    };
    return map[rawColor] || '#4a3324';
  }

  function renderBattleScreen() {
    if (!combat) return;
    var era = dataStore.getEra(combat.floorNum);
    if (state.targetEnemyIdx < 0 || state.targetEnemyIdx >= combat.enemies.length || !combat.enemies[state.targetEnemyIdx].isAlive()) {
      state.targetEnemyIdx = Math.max(0, combat.getFirstAliveEnemyIndex());
    }
    if (state.selectedHandIdx >= combat.hand.length) {
      state.selectedHandIdx = -1;
    }

    var relicStripHtml = (gm.relics || []).map(function (rid) {
      var rel = dataStore.getRelic(rid);
      if (!rel) return '';
      return '<button type="button" class="battle-relic-chip" data-open-relics>' + Icons.getImg(rel.icon, rel.name) + '<span>' + esc(rel.name) + '</span></button>';
    }).join('');

    var enemiesHtml = combat.enemies.map(function (en, idx) {
      var alive = en.isAlive();
      var targeted = alive && idx === state.targetEnemyIdx;
      var intent = en.getIntentSummary(combat.playerVulnerable);
      var intentColor = mapIntentColorForLightBg(intent.color);
      var hpPct = Math.max(0, Math.min(100, Math.round((en.hp / en.maxHp) * 100)));
      var badges = '';
      if (en.block > 0) badges += '<span class="status-badge badge-block">' + Icons.getUiImg('shield') + ' ' + en.block + '</span>';
      if (en.strength !== 0) badges += '<span class="status-badge badge-str">力 ' + (en.strength > 0 ? '+' : '') + en.strength + '</span>';
      if (en.poison > 0) badges += '<span class="status-badge badge-poison">毒 ' + en.poison + '</span>';
      if (en.weak > 0) badges += '<span class="status-badge badge-weak">虛弱 ' + en.weak + '</span>';
      if (en.vulnerable > 0) badges += '<span class="status-badge badge-vuln">易傷 ' + en.vulnerable + '</span>';

      return (
        '<div class="enemy-card' + (targeted ? ' targeted' : '') + (alive ? '' : ' dead') + (en.tier === 'boss' ? ' boss-card' : '') + '"' +
        ' data-enemy-idx="' + idx + '" data-enemy-uid="' + esc(en.uid) + '">' +
        '  <div class="enemy-intent" style="color:' + intentColor + ';">' + esc(intent.detail) + '</div>' +
        '  <div class="enemy-visual">' + Icons.getImg(en.icon, en.name) + '</div>' +
        '  <div class="enemy-name-row">' + (targeted ? '🎯 ' : '') + esc(en.name) + '</div>' +
        (combat.turnNumber === 1 && en.taunt ? '<div class="enemy-taunt">' + esc(en.taunt) + '</div>' : '') +
        '  <div class="hp-bar-wrap">' +
        '    <div class="hp-bar-fill" style="width:' + hpPct + '%;"></div>' +
        '    <div class="hp-bar-text">' + en.hp + ' / ' + en.maxHp + '</div>' +
        '  </div>' +
        '  <div class="status-badges">' + badges + '</div>' +
        '</div>'
      );
    }).join('');

    var summonsHtml = '';
    for (var s = 0; s < 3; s++) {
      var sum = combat.summons[s];
      if (sum) {
        summonsHtml +=
          '<div class="summon-slot active" data-summon-key="summon_' + s + '">' +
          '  <span class="summon-dur">' + sum.duration + '回</span>' +
          '  <div class="summon-icon">' + Icons.getImg(sum.icon, sum.name) + '</div>' +
          '  <div class="summon-info">' +
          '    <div class="summon-name">' + esc(sum.name) + (sum.level > 1 ? ' Lv.' + sum.level : '') + '</div>' +
          '    <div class="summon-meta">' + esc(sum.getEffectSummary()) + '</div>' +
          '  </div>' +
          '</div>';
      } else {
        summonsHtml += '<div class="summon-slot empty" data-summon-key="summon_' + s + '">神獸格 ' + (s + 1) + '</div>';
      }
    }

    var playerHpPct = Math.max(0, Math.min(100, Math.round((combat.playerHp / combat.playerMaxHp) * 100)));
    var pBadges = '';
    if (combat.playerBlock > 0) pBadges += '<span class="status-badge badge-block">' + Icons.getUiImg('shield') + ' ' + combat.playerBlock + '</span>';
    if (combat.playerStrength !== 0) pBadges += '<span class="status-badge badge-str">力量 ' + (combat.playerStrength > 0 ? '+' : '') + combat.playerStrength + '</span>';
    if (combat.playerThorns > 0) pBadges += '<span class="status-badge badge-thorns">反傷 ' + combat.playerThorns + '</span>';
    if (combat.doubleNextCard > 0) pBadges += '<span class="status-badge badge-double">雙倍×' + combat.doubleNextCard + '</span>';
    if (combat.playerWeak > 0) pBadges += '<span class="status-badge badge-weak">虛弱 ' + combat.playerWeak + '</span>';
    if (combat.playerVulnerable > 0) pBadges += '<span class="status-badge badge-vuln">易傷 ' + combat.playerVulnerable + '</span>';
    if (combat.playerPoison > 0) pBadges += '<span class="status-badge badge-poison">毒 ' + combat.playerPoison + '</span>';

    var previewHtml = '';
    if (state.selectedHandIdx >= 0 && state.selectedHandIdx < combat.hand.length) {
      var selCard = combat.hand[state.selectedHandIdx];
      var selCost = combat.getCardEffectiveCost(selCard);
      var canPlaySel = combat.canPlayCard(state.selectedHandIdx, state.targetEnemyIdx);
      previewHtml =
        '<div class="selected-preview">' +
        '  <div class="selected-preview-info">' +
        '    <div class="selected-preview-title">[' + selCost + '費] ' + esc(selCard.name) + (selCard.exhaust ? '（消耗）' : '') + '</div>' +
        '    <div class="selected-preview-desc">' + esc(selCard.description) + '</div>' +
        (selCard.flavor ? '<div class="selected-preview-flavor">' + esc(selCard.flavor) + '</div>' : '') +
        '  </div>' +
        '  <div class="selected-preview-actions">' +
        '    <button type="button" class="btn btn-green btn-sm" id="btn-play-selected"' + (canPlaySel ? '' : ' disabled') + '>打出此牌</button>' +
        '    <button type="button" class="btn btn-dark btn-sm" id="btn-cancel-selected">取消</button>' +
        '  </div>' +
        '</div>';
    }

    var handHtml = combat.hand.map(function (card, idx) {
      var effCost = combat.getCardEffectiveCost(card);
      var reduced = effCost < Number(card.cost || 0);
      var playable = combat.canPlayCard(idx, state.targetEnemyIdx);
      var selected = idx === state.selectedHandIdx;
      var cat = CATEGORY_META[card.category] || CATEGORY_META.item;
      return (
        '<div class="hand-card cat-' + esc(card.category) + (playable ? ' playable' : ' unplayable') + (selected ? ' selected' : '') + '"' +
        ' data-hand-idx="' + idx + '">' +
        '  <span class="card-cost-orb' + (reduced ? ' reduced' : '') + '">' + effCost + '</span>' +
        '  <span class="card-cat-tag">' + cat.label + '</span>' +
        '  <div class="card-art">' + Icons.getImg(card.icon, card.name) + '</div>' +
        '  <div class="card-title' + (card.upgraded ? ' upgraded' : '') + '">' + esc(card.name) + '</div>' +
        '  <div class="card-desc">' + esc(card.description) + '</div>' +
        '</div>'
      );
    }).join('');

    if (combat.hand.length === 0) {
      handHtml = '<div style="width:100%;text-align:center;color:#7e6552;font-size:13px;font-weight:700;align-self:center;">手牌已打完，請點擊「結束回合」</div>';
    }

    var tierLabel = combat.tier === 'boss' ? '萬界魔王' : (combat.tier === 'elite' ? '菁英戰' : '遭遇戰');
    var arenaBg = combat.tier === 'boss' ? Icons.getSceneUrl('yushan') : Icons.getSceneUrl('lantern_alley');

    appEl.innerHTML =
      '<div class="screen battle-screen">' +
      '  <div class="hud-bar">' +
      '    <div class="hud-stats">' +
      '      <span class="hud-pill floor">' + tierLabel + '・F' + combat.floorNum + '（' + esc(era.year) + '）</span>' +
      '      <span class="hud-pill gold">第 ' + combat.turnNumber + ' 回合</span>' +
      '    </div>' +
      '    <div class="hud-actions">' +
      '      <button type="button" class="btn btn-dark btn-sm" id="btn-battle-deck">牌組</button>' +
      '      ' + muteBtnHtml() +
      '    </div>' +
      '  </div>' +
      (relicStripHtml ? '<div class="battle-relic-strip">' + relicStripHtml + '</div>' : '') +
      '  <div class="enemy-arena" style="background-image:linear-gradient(rgba(244,235,220,0.68), rgba(244,235,220,0.78)), url(\'' + esc(arenaBg) + '\');">' + enemiesHtml + '</div>' +
      '  <div class="summon-bar">' + summonsHtml + '</div>' +
      '  <div class="player-bar" id="battle-player-bar">' +
      '    <div class="energy-orb"><span class="e-num">' + Icons.getUiImg('energy') + combat.energy + '/' + combat.maxEnergy + '</span><span class="e-lbl">氣力</span></div>' +
      '    <div class="player-mid">' +
      '      <div class="hp-bar-wrap" style="margin-top:0;">' +
      '        <div class="hp-bar-fill ' + (playerHpPct <= 30 ? 'low-hp' : 'player-hp') + '" style="width:' + playerHpPct + '%;"></div>' +
      '        <div class="hp-bar-text">HP ' + combat.playerHp + ' / ' + combat.playerMaxHp + '</div>' +
      '      </div>' +
      '      <div class="status-badges" style="justify-content:flex-start;">' + (pBadges || '<span style="font-size:11px;color:#7e6552;font-weight:700;">輕點卡牌預覽，再點一下或上滑出牌</span>') + '</div>' +
      '    </div>' +
      '    <div class="player-piles">' +
      '      <button type="button" class="pile-btn" id="btn-draw-pile">抽牌 ' + combat.drawPile.length + '</button>' +
      '      <button type="button" class="pile-btn" id="btn-discard-pile">棄牌 ' + combat.discardPile.length + '</button>' +
      '    </div>' +
      '  </div>' +
      previewHtml +
      '  <div class="hand-strip" id="hand-strip">' + handHtml + '</div>' +
      '  <div class="battle-footer">' +
      '    <div class="battle-log-pill">' + esc(combat.lastLog || '輪到你的回合！') + '</div>' +
      '    <button type="button" class="btn btn-amber end-turn-btn" id="btn-end-turn"' + (combat.playerTurnActive && !state.enemyAnimating ? '' : ' disabled') + '>結束回合</button>' +
      '  </div>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    document.getElementById('btn-battle-deck').addEventListener('click', function () {
      Sfx.play('click');
      openDeckModal('完整牌組（' + gm.deck.length + ' 張）', gm.deck);
    });
    document.getElementById('btn-draw-pile').addEventListener('click', function () {
      Sfx.play('click');
      openDeckModal('抽牌堆（' + combat.drawPile.length + ' 張）', combat.drawPile);
    });
    document.getElementById('btn-discard-pile').addEventListener('click', function () {
      Sfx.play('click');
      openDeckModal('棄牌堆（' + combat.discardPile.length + ' 張）', combat.discardPile);
    });

    appEl.querySelectorAll('[data-enemy-idx]').forEach(function (cardEl) {
      cardEl.addEventListener('click', function () {
        var idx = Number(cardEl.getAttribute('data-enemy-idx'));
        if (combat.enemies[idx] && combat.enemies[idx].isAlive()) {
          state.targetEnemyIdx = idx;
          Sfx.play('click');
          renderBattleScreen();
        }
      });
    });

    var playSelBtn = document.getElementById('btn-play-selected');
    if (playSelBtn) {
      playSelBtn.addEventListener('click', function () {
        attemptPlayHandCard(state.selectedHandIdx);
      });
    }
    var cancelSelBtn = document.getElementById('btn-cancel-selected');
    if (cancelSelBtn) {
      cancelSelBtn.addEventListener('click', function () {
        Sfx.play('click');
        state.selectedHandIdx = -1;
        renderBattleScreen();
      });
    }

    bindHandCardInteractions();

    document.getElementById('btn-end-turn').addEventListener('click', function () {
      handleEndTurn();
    });
  }

  function attemptPlayHandCard(handIdx) {
    if (!combat || !combat.playerTurnActive || state.enemyAnimating) return;
    if (handIdx < 0 || handIdx >= combat.hand.length) return;
    if (!combat.canPlayCard(handIdx, state.targetEnemyIdx)) {
      showToast('氣力不足，無法打出這張牌！');
      return;
    }
    state.selectedHandIdx = -1;
    combat.playCard(handIdx, state.targetEnemyIdx);
    renderBattleScreen();
  }

  function bindHandCardInteractions() {
    var cards = appEl.querySelectorAll('[data-hand-idx]');
    cards.forEach(function (cardEl) {
      var idx = Number(cardEl.getAttribute('data-hand-idx'));
      var startX = 0;
      var startY = 0;
      var draggingVertical = false;
      var moved = false;

      cardEl.addEventListener('touchstart', function (e) {
        if (!e.touches || e.touches.length !== 1) return;
        startX = e.touches[0].clientX;
        startY = e.touches[0].clientY;
        draggingVertical = false;
        moved = false;
      }, { passive: true });

      cardEl.addEventListener('touchmove', function (e) {
        if (!e.touches || e.touches.length !== 1) return;
        var dx = e.touches[0].clientX - startX;
        var dy = e.touches[0].clientY - startY;
        if (Math.abs(dx) > 10 || Math.abs(dy) > 10) moved = true;

        if (!draggingVertical && dy < -18 && Math.abs(dy) > Math.abs(dx) * 1.3) {
          draggingVertical = true;
          cardEl.classList.add('swiping');
        }
        if (draggingVertical) {
          e.preventDefault();
          var lift = Math.max(-110, Math.min(0, dy));
          cardEl.style.transform = 'translateY(' + lift + 'px) scale(1.05)';
        }
      }, { passive: false });

      cardEl.addEventListener('touchend', function (e) {
        if (draggingVertical) {
          var endY = (e.changedTouches && e.changedTouches[0]) ? e.changedTouches[0].clientY : startY;
          var dy = endY - startY;
          cardEl.classList.remove('swiping');
          cardEl.style.transform = '';
          draggingVertical = false;
          if (dy < -60) {
            attemptPlayHandCard(idx);
          }
        }
      });

      cardEl.addEventListener('click', function () {
        if (moved && draggingVertical) return;
        if (!combat || !combat.playerTurnActive || state.enemyAnimating) return;
        if (state.selectedHandIdx === idx) {
          attemptPlayHandCard(idx);
        } else {
          Sfx.play('click');
          state.selectedHandIdx = idx;
          renderBattleScreen();
        }
      });
    });
  }

  function handleEndTurn() {
    if (!combat || !combat.playerTurnActive || state.enemyAnimating || combat.isBattleOver) return;
    state.selectedHandIdx = -1;
    state.enemyAnimating = true;
    combat.resolvePlayerTurnEnd();
    renderBattleScreen();

    if (combat.isBattleOver) {
      state.enemyAnimating = false;
      return;
    }

    var enemyStep = 0;
    function runNextEnemy() {
      if (!combat || combat.isBattleOver) {
        state.enemyAnimating = false;
        return;
      }
      while (enemyStep < combat.enemies.length && !combat.enemies[enemyStep].isAlive()) {
        enemyStep++;
      }
      if (enemyStep < combat.enemies.length) {
        combat.resolveSingleEnemyTurn(enemyStep);
        enemyStep++;
        renderBattleScreen();
        setTimeout(runNextEnemy, 380);
      } else {
        if (!combat.isBattleOver) {
          combat.startNextPlayerTurn();
        }
        state.enemyAnimating = false;
        renderBattleScreen();
      }
    }

    setTimeout(runNextEnemy, 320);
  }

  function showBattleVictory(rewards) {
    if (state.battleRewardClaimed) return;
    state.battleRewardClaimed = true;

    gm.changeGold(rewards.gold);
    gm.addFragments(rewards.fragments);
    if (rewards.relic && rewards.relic.id) {
      gm.addRelic(rewards.relic.id);
    }

    if (rewards.is_boss) {
      showEndingScreen(true);
      return;
    }

    gm.saveRun();

    var bonusNote = rewards.bonus_pct > 0 ? '（含記憶加成 +' + rewards.bonus_pct + '%）' : '';
    var relicHtml = rewards.relic
      ? '<div class="glass-panel warm relic-story-card">' +
        '  <div class="relic-icon-wrap">' + Icons.getImg(rewards.relic.icon, rewards.relic.name) + '</div>' +
        '  <div class="relic-story-body">' +
        '    <div class="relic-name">獲得阿嬤舊物：' + esc(rewards.relic.name) + '</div>' +
        '    <div class="relic-eff">' + esc(rewards.relic.effect_text) + '</div>' +
        '  </div>' +
        '</div>'
      : '';

    var cardsHtml = (rewards.card_choices || []).map(function (c) {
      return renderCardRowHtml(c, '點擊加入茄芷袋牌組', c.id);
    }).join('');

    var body =
      '<div class="glass-panel green" style="text-align:center;">' +
      '  <div style="font-size:15.5px;font-weight:900;color:#1d5e34;">🪙 +' + rewards.gold + ' 銅板　｜　' + Icons.getUiImg('fragment') + ' +' + rewards.fragments + ' 記憶碎片</div>' +
      (bonusNote ? '<div style="font-size:12px;color:#2d7d46;margin-top:3px;font-weight:700;">' + esc(bonusNote) + '</div>' : '') +
      '</div>' +
      relicHtml +
      '<div style="font-size:14px;font-weight:900;color:#8f3c16;">選擇 1 張戰利品卡牌加入牌組：</div>' +
      cardsHtml;

    var footer = '<button type="button" class="btn btn-dark btn-block" id="btn-skip-reward">跳過選牌，繼續深入袋底</button>';

    openModal('🎉 戰鬥勝利！戰利品結算', body, footer, function (backdrop) {
      var closeBtn = backdrop.querySelector('[data-modal-close]');
      if (closeBtn) closeBtn.style.display = 'none';

      backdrop.querySelectorAll('[data-pick-uid]').forEach(function (row) {
        row.addEventListener('click', function () {
          var cid = row.getAttribute('data-pick-uid');
          var added = gm.addCard(cid, false);
          gm.saveRun();
          Sfx.play('upgrade');
          if (added) showToast('已將《' + added.name + '》收進茄芷袋！');
          closeModal();
          renderMapScreen();
        });
      });

      var skipBtn = backdrop.querySelector('#btn-skip-reward');
      if (skipBtn) {
        skipBtn.addEventListener('click', function () {
          Sfx.play('click');
          gm.saveRun();
          closeModal();
          renderMapScreen();
        });
      }
    });
  }

  // ==================== 5. 渡口 NPC 事件畫面 ====================
  function startEventScreen(floorNum) {
    state.screen = 'event';
    state.eventOutcome = null;
    var ev = dataStore.getRandomEvent(gm.seenEvents);
    if (!ev) {
      ev = {
        id: 'fallback_ferry',
        npc_name: '霧中擺渡阿伯',
        location: '懷舊古渡口',
        icon: 'ferry',
        description: '薄霧散開，擺渡阿伯遞來一碗熱薑茶：「少年仔，路還長，先暖暖身子再走！」',
        choices: [
          { label: '道謝喝下熱薑茶', hint: '回復 15 生命', outcomes: [{ type: 'heal', value: 15 }], result_text: '熱薑茶暖進心坎裡！' },
          { label: '打聽阿嬤的消息', hint: '獲得 10 記憶碎片', outcomes: [{ type: 'fragments', value: 10 }], result_text: '「一直往袋底走，聞到滷肉香就到了！」' }
        ]
      };
    } else if (ev.id && gm.seenEvents.indexOf(ev.id) < 0) {
      gm.seenEvents.push(ev.id);
    }
    state.currentEvent = { data: ev, floor: floorNum };
    renderEventScreen();
  }

  function renderEventScreen() {
    var ev = state.currentEvent.data;
    var floorNum = state.currentEvent.floor;
    var era = dataStore.getEra(floorNum);

    var lowerHtml = '';
    if (!state.eventOutcome) {
      lowerHtml = (ev.choices || []).map(function (ch, idx) {
        var minGold = ch.condition && ch.condition.min_gold ? Number(ch.condition.min_gold) : 0;
        var ok = gm.gold >= minGold;
        var hint = String(ch.hint || '') + (ok ? '' : '（銅板不足，需 ' + minGold + ' 銅板）');
        return (
          '<button type="button" class="choice-card" data-event-choice="' + idx + '"' + (ok ? '' : ' disabled') + '>' +
          '  <span class="choice-title">' + esc(ch.label) + '</span>' +
          '  <span class="choice-hint">' + esc(hint) + '</span>' +
          '</button>'
        );
      }).join('');
    } else {
      var res = state.eventOutcome;
      lowerHtml =
        '<div class="glass-panel green">' +
        '  <div style="font-size:14.5px;line-height:1.65;color:#2e1e14;font-weight:600;">' + esc(res.resultText) + '</div>' +
        (res.summaries.length > 0
          ? '<div style="margin-top:10px;padding:9px 11px;border-radius:10px;background:rgba(45,125,70,0.12);border:1px solid rgba(45,125,70,0.35);color:#1a5930;font-size:13.5px;font-weight:800;line-height:1.6;">' +
            res.summaries.map(esc).join('<br/>') + '</div>'
          : '') +
        '</div>' +
        '<button type="button" class="btn ' + (res.died ? 'btn-red' : 'btn-green') + ' btn-lg btn-block" id="btn-event-next">' +
        (res.died ? '意識漸漸模糊……' : '繼續深入袋底') +
        '</button>';
    }

    appEl.innerHTML =
      '<div class="screen">' +
      buildMiniHudHtml('') +
      '  <div class="scroll-area">' +
      renderSceneBanner('lantern_alley', ev.location + '・第 ' + floorNum + ' 層（' + era.year + '）', ev.npc_name) +
      '    <div class="glass-panel" style="display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center;">' +
      '      <div style="width:78px;height:78px;">' + Icons.getImg(ev.icon || 'ferry', ev.npc_name) + '</div>' +
      '      <div style="font-size:19px;font-weight:900;color:#5c2e14;">' + esc(ev.npc_name) + '</div>' +
      '      <div style="font-size:14.5px;line-height:1.65;color:#2e1e14;text-align:left;">' + esc(ev.description) + '</div>' +
      '    </div>' +
      lowerHtml +
      '  </div>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    appEl.querySelectorAll('[data-event-choice]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var idx = Number(btn.getAttribute('data-event-choice'));
        var choice = ev.choices[idx];
        if (!choice) return;
        var out = gm.executeEventChoice(choice);
        Sfx.play(out.sfx);
        state.eventOutcome = out;
        renderEventScreen();
      });
    });

    var nextBtn = document.getElementById('btn-event-next');
    if (nextBtn) {
      nextBtn.addEventListener('click', function () {
        Sfx.play('click');
        if (state.eventOutcome && state.eventOutcome.died) {
          showEndingScreen(false);
        } else {
          renderMapScreen();
        }
      });
    }
  }

  // ==================== 6. 阿嬤的灶腳（休息點） ====================
  function startRestScreen(floorNum) {
    state.screen = 'rest';
    state.restResult = null;
    renderRestScreen(floorNum);
  }

  function renderRestScreen(floorNum) {
    var healAmt = Math.max(1, Math.round(gm.maxHp * 0.35));
    var upgradable = gm.deck.filter(function (c) { return !c.upgraded; }).map(function (c) {
      var copy = JSON.parse(JSON.stringify(c));
      var up = dataStore.getCard(c.id, true);
      if (up) {
        var costNote = up.cost !== c.cost ? '（費用 ' + c.cost + ' → ' + up.cost + '）' : '';
        copy.preview_text = '⬆ 升級後' + costNote + '：' + up.description;
      }
      return copy;
    });

    var bodyHtml = '';
    if (!state.restResult) {
      bodyHtml =
        '<button type="button" class="choice-card green" id="btn-rest-heal">' +
        '  <span class="choice-title">🍲 喝碗熱湯歇口氣</span>' +
        '  <span class="choice-hint">回復 35% 最大生命（+' + healAmt + ' 生命，目前 ' + gm.hp + '/' + gm.maxHp + '）</span>' +
        '</button>' +
        '<button type="button" class="choice-card amber" id="btn-rest-upgrade"' + (upgradable.length > 0 ? '' : ' disabled') + '>' +
        '  <span class="choice-title">✨ 在灶邊擦亮回憶（升級 1 張卡牌）</span>' +
        '  <span class="choice-hint">' + (upgradable.length > 0 ? '挑選 1 張尚未升級的卡牌進行強化（可升級 ' + upgradable.length + ' 張）' : '所有卡牌皆已升級至最高狀態！') + '</span>' +
        '</button>' +
        '<button type="button" class="choice-card" id="btn-rest-frag">' +
        '  <span class="choice-title">🔎 翻找袋縫（獲得 12 記憶碎片）</span>' +
        '  <span class="choice-hint">拾回散落袋縫的 12 枚記憶碎片（跨局永久保留）</span>' +
        '</button>';
    } else {
      bodyHtml =
        '<div class="glass-panel green" style="text-align:center;">' +
        '  <div style="font-size:15px;color:#2e1e14;line-height:1.6;font-weight:600;">' + esc(state.restResult.warmMsg) + '</div>' +
        '  <div style="font-size:14.5px;font-weight:900;color:#1d5e34;margin-top:8px;">' + esc(state.restResult.summary) + '</div>' +
        '</div>' +
        '<button type="button" class="btn btn-red btn-lg btn-block" id="btn-rest-continue">繼續旅程</button>';
    }

    appEl.innerHTML =
      '<div class="screen">' +
      buildMiniHudHtml('') +
      '  <div class="scroll-area">' +
      renderSceneBanner('kitchen', '🔥 阿嬤的灶腳', '紅磚大灶冒著溫熱白煙，鍋裡燉著阿嬤最拿手的排骨湯。') +
      '    <div class="glass-panel warm" style="text-align:center;font-size:14px;color:#4a3324;line-height:1.55;">' +
      '      「走累了吧？先在灶邊歇一下再繼續找阿嬤喔。」' +
      '    </div>' +
      bodyHtml +
      '  </div>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    var healBtn = document.getElementById('btn-rest-heal');
    if (healBtn) {
      healBtn.addEventListener('click', function () {
        var actual = gm.healPlayer(healAmt);
        gm.saveRun();
        Sfx.play('heal');
        state.restResult = {
          warmMsg: '熱騰騰的湯暖進胃裡，整個人重新充滿氣力！',
          summary: '回復 ' + actual + ' 點生命（目前 ' + gm.hp + ' / ' + gm.maxHp + '）'
        };
        renderRestScreen(floorNum);
      });
    }

    var upBtn = document.getElementById('btn-rest-upgrade');
    if (upBtn) {
      upBtn.addEventListener('click', function () {
        Sfx.play('click');
        openCardPickerModal('選擇要擦亮的回憶卡牌', '點選任一張卡牌立即升級強化', upgradable, function (uid) {
          var target = gm.deck.find(function (c) { return c.uid === uid; });
          var oldName = target ? target.name : '回憶卡牌';
          if (gm.upgradeCardByUid(uid)) {
            gm.saveRun();
            Sfx.play('upgrade');
            state.restResult = {
              warmMsg: '灶火映照在回憶上，這張牌變得更加清晰動人！',
              summary: '⬆ 已將《' + oldName + '》升級為《' + oldName + '+》！'
            };
            renderRestScreen(floorNum);
          }
        });
      });
    }

    var fragBtn = document.getElementById('btn-rest-frag');
    if (fragBtn) {
      fragBtn.addEventListener('click', function () {
        gm.addFragments(12);
        gm.saveRun();
        Sfx.play('coin');
        state.restResult = {
          warmMsg: '你在茄芷袋的角落摸到閃閃發亮的記憶光點，輕輕收進口袋。',
          summary: '獲得 12 記憶碎片（本輪累積：' + gm.runFragments + '）'
        };
        renderRestScreen(floorNum);
      });
    }

    var contBtn = document.getElementById('btn-rest-continue');
    if (contBtn) {
      contBtn.addEventListener('click', function () {
        Sfx.play('click');
        renderMapScreen();
      });
    }
  }

  // ==================== 7. 阿嬤的柑仔店（商店） ====================
  function cardPrice(rarity) {
    if (rarity === 'rare') return 80 + Math.floor(Math.random() * 11);
    if (rarity === 'uncommon') return 62 + Math.floor(Math.random() * 15);
    return 45 + Math.floor(Math.random() * 14);
  }

  function startShopScreen() {
    state.screen = 'shop';
    var usedIds = {};
    var cardOffers = [];
    ['food', 'animal', 'plant', 'item'].forEach(function (cat) {
      var picks = dataStore.getRandomCards(1, cat, true);
      if (picks.length === 0) picks = dataStore.getRandomCards(1, '', true);
      if (picks.length > 0 && !usedIds[picks[0].id]) {
        usedIds[picks[0].id] = true;
        cardOffers.push({ card: picks[0], price: cardPrice(picks[0].rarity), sold: false });
      }
    });
    var guard = 0;
    while (cardOffers.length < 4 && guard < 12) {
      guard++;
      var ex = dataStore.getRandomCards(1, '', true);
      if (ex.length > 0 && !usedIds[ex[0].id]) {
        usedIds[ex[0].id] = true;
        cardOffers.push({ card: ex[0], price: cardPrice(ex[0].rarity), sold: false });
      }
    }

    var exclRelics = gm.relics.slice();
    var relicOffers = [];
    for (var i = 0; i < 2; i++) {
      var rel = dataStore.getRandomRelic(exclRelics);
      if (!rel) break;
      exclRelics.push(rel.id);
      relicOffers.push({ relic: rel, price: 110 + Math.floor(Math.random() * 41), sold: false });
    }

    state.shopData = {
      cards: cardOffers,
      relics: relicOffers,
      removeUsed: false,
      removePrice: 60,
      banner: '「來喔來喔！銅板拿出來，古早味好貨隨你挑，俗擱大碗啦！」'
    };
    renderShopScreen();
  }

  function renderShopScreen() {
    var shop = state.shopData;

    var cardsHtml = shop.cards.map(function (offer, idx) {
      var c = offer.card;
      var cat = CATEGORY_META[c.category] || CATEGORY_META.item;
      var canBuy = !offer.sold && gm.gold >= offer.price;
      return (
        '<div class="glass-panel shop-offer" style="border-color:' + cat.color + ';">' +
        '  <div class="shop-offer-top">' +
        '    <div class="shop-offer-icon">' + Icons.getImg(c.icon, c.name) + '</div>' +
        '    <div style="flex:1;min-width:0;">' +
        '      <div style="font-size:15px;font-weight:900;color:#2e1e14;">[' + c.cost + '費] ' + esc(c.name) + '（' + cat.label + '）</div>' +
        '      <div style="font-size:12.5px;color:#594131;margin-top:2px;font-weight:600;">' + esc(c.description) + '</div>' +
        '    </div>' +
        '  </div>' +
        '  <button type="button" class="btn ' + (canBuy ? 'btn-green' : 'btn-dark') + ' btn-block" data-buy-card="' + idx + '"' + (canBuy ? '' : ' disabled') + '>' +
        (offer.sold ? '已售出' : (canBuy ? '購買・🪙 ' + offer.price + ' 銅板' : '銅板不足（需 ' + offer.price + ' 銅板）')) +
        '  </button>' +
        '</div>'
      );
    }).join('');

    var relicsHtml = shop.relics.length === 0
      ? '<div class="glass-panel" style="text-align:center;color:#7e6552;font-size:13px;">架上的阿嬤舊物都已經收進袋子裡囉！</div>'
      : shop.relics.map(function (offer, idx) {
          var r = offer.relic;
          var canBuy = !offer.sold && gm.gold >= offer.price;
          return (
            '<div class="glass-panel warm shop-offer">' +
            '  <div class="shop-offer-top">' +
            '    <div class="shop-offer-icon">' + Icons.getImg(r.icon, r.name) + '</div>' +
            '    <div style="flex:1;min-width:0;">' +
            '      <div style="font-size:15px;font-weight:900;color:#5c2e14;">' + esc(r.name) + '</div>' +
            '      <div style="font-size:12.5px;color:#1f6b3a;margin-top:2px;font-weight:700;">' + esc(r.effect_text) + '</div>' +
            '    </div>' +
            '  </div>' +
            '  <button type="button" class="btn ' + (canBuy ? 'btn-amber' : 'btn-dark') + ' btn-block" data-buy-relic="' + idx + '"' + (canBuy ? '' : ' disabled') + '>' +
            (offer.sold ? '已售出' : (canBuy ? '收藏舊物・🪙 ' + offer.price + ' 銅板' : '銅板不足（需 ' + offer.price + ' 銅板）')) +
            '  </button>' +
            '</div>'
          );
        }).join('');

    var canRemove = !shop.removeUsed && gm.gold >= shop.removePrice && gm.deck.length > 1;
    var removeBtnText = shop.removeUsed
      ? '已售出（本次已整理）'
      : (gm.deck.length <= 1 ? '至少需保留 1 張牌' : (gm.gold < shop.removePrice ? '銅板不足（需 ' + shop.removePrice + ' 銅板）' : '整理茄芷袋・🪙 ' + shop.removePrice + ' 銅板'));

    appEl.innerHTML =
      '<div class="screen">' +
      buildMiniHudHtml('') +
      '  <div class="scroll-area">' +
      renderSceneBanner('shop', '🏪 阿嬤的柑仔店', shop.banner) +
      '    <div style="font-size:14px;font-weight:900;color:#5c2e14;">古早味精選卡牌</div>' +
      cardsHtml +
      '    <div style="font-size:14px;font-weight:900;color:#5c2e14;">阿嬤珍藏舊物</div>' +
      relicsHtml +
      '    <div style="font-size:14px;font-weight:900;color:#5c2e14;">柑仔店整理服務</div>' +
      '    <div class="glass-panel cool shop-offer">' +
      '      <div style="font-size:15px;font-weight:900;color:#164473;">整理茄芷袋（移除 1 張牌，' + shop.removePrice + ' 銅板）</div>' +
      '      <div style="font-size:12.5px;color:#3d566e;font-weight:600;">清掉 1 張不需要的牌，讓抽牌更俐落（每次造訪限用 1 次）。</div>' +
      '      <button type="button" class="btn ' + (canRemove ? 'btn-blue' : 'btn-dark') + ' btn-block" id="btn-shop-remove"' + (canRemove ? '' : ' disabled') + '>' + esc(removeBtnText) + '</button>' +
      '    </div>' +
      '  </div>' +
      '  <button type="button" class="btn btn-red btn-lg btn-block" id="btn-shop-leave">離開柑仔店</button>' +
      '</div>';

    bindGlobalHudEvents(appEl);

    appEl.querySelectorAll('[data-buy-card]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var idx = Number(btn.getAttribute('data-buy-card'));
        var offer = shop.cards[idx];
        if (!offer || offer.sold || gm.gold < offer.price) return;
        gm.changeGold(-offer.price);
        gm.addCard(offer.card.id, false);
        offer.sold = true;
        shop.banner = '「多謝惠顧！《' + offer.card.name + '》已經幫你裝進茄芷袋囉！」';
        gm.saveRun();
        Sfx.play('coin');
        renderShopScreen();
      });
    });

    appEl.querySelectorAll('[data-buy-relic]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var idx = Number(btn.getAttribute('data-buy-relic'));
        var offer = shop.relics[idx];
        if (!offer || offer.sold || gm.gold < offer.price) return;
        gm.changeGold(-offer.price);
        gm.addRelic(offer.relic.id);
        offer.sold = true;
        shop.banner = '「這件《' + offer.relic.name + '》可是阿嬤的寶貝，故事館也同步解鎖囉！」';
        gm.saveRun();
        Sfx.play('upgrade');
        renderShopScreen();
      });
    });

    var remBtn = document.getElementById('btn-shop-remove');
    if (remBtn) {
      remBtn.addEventListener('click', function () {
        if (shop.removeUsed || gm.gold < shop.removePrice || gm.deck.length <= 1) return;
        Sfx.play('click');
        openCardPickerModal('選擇要移出茄芷袋的卡牌', '花費 ' + shop.removePrice + ' 銅板移除 1 張牌', gm.deck, function (uid) {
          var target = gm.deck.find(function (c) { return c.uid === uid; });
          var name = target ? target.name : '卡牌';
          if (gm.removeCardByUid(uid)) {
            gm.changeGold(-shop.removePrice);
            shop.removeUsed = true;
            shop.banner = '「袋子清清爽爽！已經把《' + name + '》整理出來囉。」';
            gm.saveRun();
            Sfx.play('coin');
            renderShopScreen();
          }
        });
      });
    }

    document.getElementById('btn-shop-leave').addEventListener('click', function () {
      Sfx.play('click');
      gm.saveRun();
      renderMapScreen();
    });
  }

  // ==================== 8. 結局與結算畫面 ====================
  function showEndingScreen(victory) {
    state.screen = 'ending';
    var summary = gm.endRun(victory);
    state.endingSummary = summary;
    Sfx.play(victory ? 'victory' : 'defeat');

    var floorReached = Math.max(1, summary.floor_reached || 1);
    var era = dataStore.getEra(floorReached);
    var stats = summary.stats || {};

    var storyText = victory
      ? '萬界魔王在最後一道溫熱的光裡散成滿天星塵。\n\n紅磚灶腳灑進 1955 年金黃色的午後陽光，阿嬤轉過身，臉上還是記憶裡最溫柔的笑容，手裡端著一碗冒著白煙的滷肉飯：\n\n「憨孫仔，爬這麼多層一定餓壞了吧？這碗先呷飽，以後別再半夜偷哭囉——阿嬤一直都在你心裡，好好的。」\n\n你笑著流下眼淚，把這份暖意連同紅綠藍茄芷袋的氣味，緊緊收進清晨醒來的掌心。'
      : '一陣天旋地轉後，你猛然在深夜的床上坐起身。\n\n床邊那只紅綠藍茄芷袋安靜地垂在椅背上，而你緊握的掌心裡，正散發著溫暖微光——這趟走到第 ' + floorReached + ' 層（' + era.year + '・' + era.title + '）所收集到的記憶碎片，全都完整留在現實世界裡！\n\n耳邊彷彿傳來阿嬤輕輕的笑聲：\n「別氣餒啦，先把記憶補好，明晚再進來找阿嬤喔！」';

    var actionsHtml = victory
      ? '<button type="button" class="btn btn-green btn-lg btn-block" id="btn-end-hub">回房間升級記憶（現有 ' + summary.total_fragments + ' 碎片）</button>' +
        '<button type="button" class="btn btn-blue btn-lg btn-block" id="btn-end-title">返回標題畫面</button>'
      : '<button type="button" class="btn btn-blue btn-lg btn-block" id="btn-end-hub">前往記憶碎片升級（現有 ' + summary.total_fragments + ' 碎片）</button>' +
        '<button type="button" class="btn btn-red btn-lg btn-block" id="btn-end-retry">立刻再挑戰</button>' +
        '<button type="button" class="btn btn-dark btn-block" id="btn-end-title">返回標題畫面</button>';

    appEl.innerHTML =
      '<div class="screen">' +
      '  <div class="scroll-area">' +
      renderSceneBanner(victory ? 'yushan' : 'title', victory ? '終於見到阿嬤了' : '被茄芷袋吐出來了！', victory ? '第 15 層・1955 紅磚灶腳・袋底重逢' : '記憶碎片已完整帶回現實') +
      '    <div class="glass-panel ' + (victory ? 'warm' : 'cool') + '">' +
      '      <div class="ending-story">' + esc(storyText) + '</div>' +
      '    </div>' +
      '    <div class="glass-panel">' +
      '      <div style="font-size:15px;font-weight:900;color:#5c2e14;margin-bottom:6px;">📊 本輪探索結算</div>' +
      '      <div style="font-size:13.5px;line-height:1.7;color:#2e1e14;font-weight:600;">' +
      '        • 抵達深度：第 ' + floorReached + ' / 15 層' + (victory ? '（成功抵達袋底！）' : '') + '<br/>' +
      '        • 擊敗敵人：' + (stats.enemies_defeated || 0) + ' 名 ｜ 牌組：' + summary.deck_size + ' 張 ｜ 舊物：' + summary.relic_count + ' 件<br/>' +
      '        • 本次帶回記憶碎片：<strong>+' + summary.total_earned + '</strong>（旅途 ' + summary.run_fragments + ' + 結算獎勵 ' + summary.bonus_fragments + '）<br/>' +
      '        • 現實房間累積記憶碎片：<strong>' + summary.total_fragments + '</strong>' +
      '      </div>' +
      '    </div>' +
      '  </div>' +
      '  <div style="display:flex;flex-direction:column;gap:8px;flex-shrink:0;">' + actionsHtml + '</div>' +
      '</div>';

    document.getElementById('btn-end-hub').addEventListener('click', function () {
      Sfx.play('click');
      state.metaTab = 'upgrades';
      renderMetaHubScreen();
    });
    var retryBtn = document.getElementById('btn-end-retry');
    if (retryBtn) {
      retryBtn.addEventListener('click', function () {
        Sfx.play('bag_swallow');
        gm.startNewRun();
        renderMapScreen();
      });
    }
    document.getElementById('btn-end-title').addEventListener('click', function () {
      Sfx.play('click');
      renderTitleScreen();
    });
  }

  // ==================== 啟動載入素材清單與遊戲資料 ====================
  function boot() {
    Promise.all([
      Icons.loadManifest(),
      dataStore.fetchAll('./data').catch(function () {
        return dataStore.fetchAll('../data');
      })
    ]).then(function () {
      gm = new Core.GameManager(dataStore);
      renderTitleScreen();
    }).catch(function (err) {
      appEl.innerHTML =
        '<div class="loading-screen">' +
        '  <div class="loading-bag" style="width:84px;height:84px;">' + Icons.getImg('gaji_bag', '茄芷袋') + '</div>' +
        '  <h1 class="loading-title">無法讀取遊戲資料</h1>' +
        '  <p class="loading-sub">' + esc(err && err.message ? err.message : '請透過本機伺服器開啟本網頁。') + '<br/><br/>請執行專案根目錄的 <strong>start-mobile.bat</strong> 啟動手機伺服器，再透過手機瀏覽器連線遊玩！</p>' +
        '  <button type="button" class="btn btn-red" id="btn-retry-boot">重新載入</button>' +
        '</div>';
      var r = document.getElementById('btn-retry-boot');
      if (r) r.addEventListener('click', boot);
    });
  }

  window.GajiApp = {
    boot: boot,
    getGameManager: function () { return gm; },
    getCombat: function () { return combat; }
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
