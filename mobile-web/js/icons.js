/* 茄芷袋尖塔 — 手繪台灣水彩 PNG 素材載入庫
 * 讀取 ./assets/sprites/sprite_manifest.json，全面以手繪透明 PNG 取代舊程序 SVG。
 * 同時支援瀏覽器（window.GajiIcons）與 Node.js（module.exports）驗證。
 */
(function (root) {
  'use strict';

  var SPRITE_BASE = './assets/sprites/';

  // 內建同步對應表（與 assets/sprites/sprite_manifest.json 完全一致，啟動時亦可熱載覆寫）
  var manifest = {
    icons: {
      rice_bowl: 'rice_bowl.png',
      scallion_pancake: 'scallion_pancake.png',
      fried_chicken: 'fried_chicken.png',
      boba_tea: 'boba_tea.png',
      bubble_tea: 'boba_tea.png',
      milk_tea: 'boba_tea.png',
      stinky_tofu: 'stinky_tofu.png',
      oyster_omelette: 'oyster_omelette.png',
      beef_noodle: 'beef_noodle.png',
      mango_ice: 'mango_ice.png',
      shaved_ice: 'mango_ice.png',
      salty_chicken: 'fried_chicken.png',
      pig_blood_cake: 'stinky_tofu.png',
      meatball: 'oyster_omelette.png',
      xiaolongbao: 'rice_bowl.png',
      ginger_duck: 'beef_noodle.png',
      buddha_jumps_wall: 'rice_cooker.png',
      banquet_feast: 'rice_bowl.png',
      blue_white_slipper: 'blue_white_slipper.png',
      slipper: 'blue_white_slipper.png',
      kuai_kuai: 'kuai_kuai.png',
      rice_cooker: 'rice_cooker.png',
      gaji_bag: 'gaji_bag.png',
      bag: 'gaji_bag.png',
      red_stool: 'red_stool.png',
      window_grille: 'window_grille.png',
      fanny_pack: 'fanny_pack.png',
      amulet: 'amulet.png',
      talisman: 'amulet.png',
      fortune_sticks: 'fortune_sticks.png',
      tiger_tooth: 'tiger_tooth.png',
      tudigong_staff: 'tudigong_staff.png',
      mazu_pouch: 'mazu_pouch.png',
      abacus: 'window_grille.png',
      beer_glass: 'boba_tea.png',
      easycard: 'ui_tag_1.png',
      electric_fan: 'window_grille.png',
      florida_water: 'mazu_pouch.png',
      green_oil: 'kuai_kuai.png',
      mosquito_coil: 'fortune_sticks.png',
      plastic_bag: 'gaji_bag.png',
      tiffin_box: 'rice_cooker.png',
      almanac: 'ui_card_frame.png',
      candy_jar: 'mazu_pouch.png',
      hairpin: 'tudigong_staff.png',
      old_photo: 'bg_old_street.png',
      piggy_bank: 'fanny_pack.png',
      sewing_tin: 'rice_cooker.png',
      soup_bowl: 'rice_bowl.png',
      straw_hat: 'tudigong_staff.png',
      tea_kettle: 'rice_cooker.png',
      black_cat: 'black_cat.png',
      orange_cat: 'black_cat.png',
      leopard_cat: 'black_cat.png',
      cat: 'black_cat.png',
      black_bear: 'black_bear.png',
      bear: 'black_bear.png',
      swallowtail: 'swallowtail.png',
      butterfly: 'swallowtail.png',
      mikado_pheasant: 'mikado_pheasant.png',
      blue_magpie: 'mikado_pheasant.png',
      magpie: 'mikado_pheasant.png',
      formosan_dog: 'black_bear.png',
      dog: 'black_bear.png',
      masked_civet: 'black_cat.png',
      macaque: 'black_bear.png',
      monkey: 'black_bear.png',
      pangolin: 'tiger_tooth.png',
      sika_deer: 'black_bear.png',
      deer: 'black_bear.png',
      fiddler_crab: 'tiger_tooth.png',
      crab: 'tiger_tooth.png',
      salmon: 'swallowtail.png',
      fish: 'swallowtail.png',
      sea_turtle: 'mikado_pheasant.png',
      turtle: 'mikado_pheasant.png',
      tree_frog: 'swallowtail.png',
      frog: 'swallowtail.png',
      azalea: 'bg_yushan_azalea.png',
      taiwan_lily: 'bg_yushan_azalea.png',
      orchid: 'bg_yushan_azalea.png',
      banyan_tree: 'tudigong_staff.png',
      cypress_tree: 'tudigong_staff.png',
      acacia_tree: 'tudigong_staff.png',
      incense_cedar: 'fortune_sticks.png',
      bamboo: 'fortune_sticks.png',
      tree: 'tudigong_staff.png',
      basil: 'kuai_kuai.png',
      betel_nut: 'kuai_kuai.png',
      aiyu_jelly: 'mango_ice.png',
      giant_taro: 'window_grille.png',
      prickly_ash: 'mazu_pouch.png',
      shell_ginger: 'mazu_pouch.png',
      stinging_nettle: 'window_grille.png',
      wanjie_boss: 'wanjie_boss.png',
      wanjie_demon_lord: 'wanjie_boss.png',
      lion_dance: 'temple_parade.png',
      temple_parade: 'temple_parade.png',
      paper_effigy: 'paper_effigy.png',
      glove_puppet: 'glove_puppet.png',
      karen_customer: 'karen_customer.png',
      drunkard: 'drunkard.png',
      phone_ghost: 'paper_effigy.png',
      fog_clock: 'paper_effigy.png',
      old_tv: 'karen_customer.png',
      modem: 'karen_customer.png',
      microphone: 'drunkard.png',
      bicycle: 'drunkard.png',
      umbrella: 'glove_puppet.png',
      cockroach: 'blue_white_slipper.png',
      mosquito: 'swallowtail.png',
      moth: 'swallowtail.png',
      craft: 'glove_puppet.png',
      feather: 'mikado_pheasant.png',
      ferry: 'bg_old_street.png',
      fishing: 'bg_yushan_azalea.png',
      lantern: 'bg_lantern_alley.png',
      shell: 'mazu_pouch.png',
      ship: 'bg_old_street.png',
      boat: 'bg_old_street.png',
      spirit_lantern: 'paper_effigy.png',
      tea_cup: 'bg_kitchen.png',
      heart: 'ui_heart.png',
      hp: 'ui_heart.png',
      shield: 'ui_shield.png',
      block: 'ui_shield.png',
      fragment: 'ui_fragment.png',
      crystal: 'ui_fragment.png',
      energy: 'ui_energy.png',
      lightning: 'ui_energy.png',
      battle: 'temple_parade.png',
      sword: 'tudigong_staff.png',
      elite: 'wanjie_boss.png',
      boss: 'wanjie_boss.png',
      skull: 'wanjie_boss.png',
      shop: 'bg_shop.png',
      store: 'bg_shop.png',
      rest: 'bg_kitchen.png',
      campfire: 'bg_kitchen.png',
      stove: 'bg_kitchen.png',
      event: 'bg_lantern_alley.png',
      question: 'fortune_sticks.png',
      relic: 'mazu_pouch.png',
      chest: 'fanny_pack.png',
      coin: 'fanny_pack.png',
      gold: 'fanny_pack.png',
      cards: 'ui_card_frame.png',
      deck: 'ui_card_frame.png',
      poison: 'stinky_tofu.png'
    },
    scenes: {
      title: 'title_spire_temple.png',
      yushan: 'bg_yushan_azalea.png',
      shop: 'bg_shop.png',
      kitchen: 'bg_kitchen.png',
      lantern_alley: 'bg_lantern_alley.png',
      old_street: 'bg_old_street.png',
      border_strip: 'border_gaji_strip.png'
    },
    ui: {
      heart: 'ui_heart.png',
      shield: 'ui_shield.png',
      fragment: 'ui_fragment.png',
      energy: 'ui_energy.png',
      card_frame: 'ui_card_frame.png',
      tag_1: 'ui_tag_1.png',
      tag_2: 'ui_tag_2.png'
    }
  };

  function escAttr(str) {
    return String(str == null ? '' : str)
      .replace(/&/g, '&amp;')
      .replace(/"/g, '&quot;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;');
  }

  function loadManifest() {
    if (typeof fetch !== 'function') return Promise.resolve(manifest);
    return fetch(SPRITE_BASE + 'sprite_manifest.json', { cache: 'no-cache' })
      .then(function (res) {
        if (!res.ok) return manifest;
        return res.json();
      })
      .then(function (json) {
        if (json && json.icons) manifest.icons = Object.assign({}, manifest.icons, json.icons);
        if (json && json.scenes) manifest.scenes = Object.assign({}, manifest.scenes, json.scenes);
        if (json && json.ui) manifest.ui = Object.assign({}, manifest.ui, json.ui);
        return manifest;
      })
      .catch(function () {
        return manifest;
      });
  }

  function getFileName(iconKey) {
    if (iconKey && Object.prototype.hasOwnProperty.call(manifest.icons, iconKey)) {
      return manifest.icons[iconKey];
    }
    return 'gaji_bag.png';
  }

  function getUrl(iconKey) {
    return SPRITE_BASE + getFileName(iconKey);
  }

  function getSceneUrl(sceneKey) {
    var file = (sceneKey && manifest.scenes[sceneKey]) ? manifest.scenes[sceneKey] : 'title_spire_temple.png';
    return SPRITE_BASE + file;
  }

  function getUiUrl(uiKey) {
    var file = (uiKey && manifest.ui[uiKey]) ? manifest.ui[uiKey] : 'ui_fragment.png';
    return SPRITE_BASE + file;
  }

  function getImg(iconKey, altText, extraClass) {
    var src = getUrl(iconKey);
    var cls = extraClass ? 'sprite-img ' + extraClass : 'sprite-img';
    return '<img class="' + escAttr(cls) + '" src="' + escAttr(src) + '" alt="' + escAttr(altText || iconKey || '素材') + '" decoding="async" draggable="false" />';
  }

  function getUiImg(uiKey, extraClass) {
    var src = getUiUrl(uiKey);
    var cls = extraClass ? 'ui-stat-icon ' + extraClass : 'ui-stat-icon';
    return '<img class="' + escAttr(cls) + '" src="' + escAttr(src) + '" alt="" aria-hidden="true" decoding="async" draggable="false" />';
  }

  function listFiles() {
    var seen = {};
    [manifest.icons, manifest.scenes, manifest.ui].forEach(function (group) {
      Object.keys(group).forEach(function (k) {
        seen[group[k]] = true;
      });
    });
    return Object.keys(seen).sort();
  }

  var api = {
    SPRITE_BASE: SPRITE_BASE,
    loadManifest: loadManifest,
    getImg: getImg,
    getSvg: getImg, // 保留舊方法名稱相容既有呼叫端
    getUrl: getUrl,
    getFileName: getFileName,
    getSceneUrl: getSceneUrl,
    getUiUrl: getUiUrl,
    getUiImg: getUiImg,
    hasIcon: function (key) {
      return Boolean(key && Object.prototype.hasOwnProperty.call(manifest.icons, key));
    },
    listKeys: function () {
      return Object.keys(manifest.icons);
    },
    listFiles: listFiles
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.GajiIcons = api;
  }
})(typeof window !== 'undefined' ? window : globalThis);
