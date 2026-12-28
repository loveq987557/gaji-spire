/* 茄芷袋尖塔 — 台灣懷舊 inline SVG 插圖庫
 * 涵蓋所有卡牌、阿嬤舊物、敵人、渡口事件圖示，並提供茄芷袋花磚預設樣式。
 */
(function (root) {
  'use strict';

  function wrap(body, bg, stroke) {
    var fillBg = bg || '#271e2c';
    var border = stroke || '#f0c878';
    return (
      '<svg viewBox="0 0 64 64" width="100%" height="100%" xmlns="http://www.w3.org/2000/svg">' +
      '<rect x="3" y="3" width="58" height="58" rx="14" fill="' + fillBg + '" stroke="' + border + '" stroke-width="2.2"/>' +
      body +
      '</svg>'
    );
  }

  // 經典紅綠藍茄芷袋（多處共用）
  var GAJI_BAG_SVG = wrap(
    '<path d="M22 24 C22 12 42 12 42 24" fill="none" stroke="#d94542" stroke-width="4" stroke-linecap="round"/>' +
    '<clipPath id="gb"><path d="M13 24 H51 L48 53 Q47 56 44 56 H20 Q17 56 16 53 Z"/></clipPath>' +
    '<g clip-path="url(#gb)">' +
    '<rect x="12" y="23" width="8" height="35" fill="#c83e3b"/>' +
    '<rect x="20" y="23" width="8" height="35" fill="#2d7d46"/>' +
    '<rect x="28" y="23" width="8" height="35" fill="#1f5c99"/>' +
    '<rect x="36" y="23" width="8" height="35" fill="#c83e3b"/>' +
    '<rect x="44" y="23" width="8" height="35" fill="#2d7d46"/>' +
    '<path d="M12 31 H52 M12 39 H52 M12 47 H52" stroke="rgba(255,255,255,0.22)" stroke-width="1.2"/>' +
    '</g>' +
    '<path d="M13 24 H51 L48 53 Q47 56 44 56 H20 Q17 56 16 53 Z" fill="none" stroke="#ffd87a" stroke-width="2"/>' +
    '<rect x="12" y="22" width="40" height="5" rx="2.5" fill="#c83e3b"/>',
    '#221720', '#ffd87a'
  );

  // 精細台灣元素插圖對照表
  var ICONS = {
    gaji_bag: GAJI_BAG_SVG,

    // ===== 料理系 Food =====
    rice_bowl: wrap(
      '<path d="M13 33 H51 Q50 51 32 51 Q14 51 13 33 Z" fill="#f3ead8" stroke="#c9b497" stroke-width="2"/>' +
      '<path d="M16 33 Q22 22 32 23 Q42 22 48 33 Z" fill="#fffaf0"/>' +
      '<path d="M21 29 Q28 24 36 27 Q43 26 45 32 H19 Z" fill="#8f451e"/>' +
      '<circle cx="28" cy="28" r="2.2" fill="#d48a40"/><circle cx="37" cy="29" r="2.2" fill="#5e2a10"/>' +
      '<rect x="22" y="51" width="20" height="4" rx="2" fill="#d9534f"/>' +
      '<path d="M25 18 Q23 13 26 10 M33 17 Q31 12 34 9 M41 18 Q39 13 42 10" fill="none" stroke="#ffe7b3" stroke-width="1.8" stroke-linecap="round"/>',
      '#3a1e1d', '#f08a7a'
    ),
    oyster_omelette: wrap(
      '<ellipse cx="32" cy="36" rx="22" ry="15" fill="#f2c96b" stroke="#c88c2b" stroke-width="2"/>' +
      '<path d="M18 35 Q25 27 34 32 Q42 28 46 37 Q37 44 24 41 Z" fill="#d94b3d" opacity="0.88"/>' +
      '<circle cx="25" cy="34" r="3" fill="#e8e2d5"/><circle cx="38" cy="36" r="3.2" fill="#e8e2d5"/>' +
      '<path d="M28 26 Q32 22 36 27" fill="#3a9e55"/><path d="M40 28 Q45 25 46 31" fill="#3a9e55"/>',
      '#3b211a', '#f2b866'
    ),
    boba_tea: wrap(
      '<path d="M35 10 L39 10 L36 26 L32 26 Z" fill="#ff6b6b"/>' +
      '<path d="M19 23 H45 L41 54 H23 Z" fill="#e3b778" stroke="#fff0d4" stroke-width="2"/>' +
      '<rect x="17" y="20" width="30" height="5" rx="2.5" fill="#fff3d6"/>' +
      '<circle cx="27" cy="48" r="2.6" fill="#2c1912"/><circle cx="33" cy="49" r="2.6" fill="#2c1912"/>' +
      '<circle cx="38" cy="47" r="2.6" fill="#2c1912"/><circle cx="30" cy="43" r="2.5" fill="#2c1912"/>' +
      '<circle cx="36" cy="42" r="2.5" fill="#2c1912"/>',
      '#3a241c', '#f5c787'
    ),
    stinky_tofu: wrap(
      '<rect x="15" y="26" width="16" height="16" rx="3" fill="#d9a043" stroke="#8a5617" stroke-width="2"/>' +
      '<rect x="33" y="28" width="16" height="16" rx="3" fill="#e2ae52" stroke="#8a5617" stroke-width="2"/>' +
      '<circle cx="23" cy="34" r="3.5" fill="#5e3214"/><circle cx="41" cy="36" r="3.5" fill="#5e3214"/>' +
      '<path d="M22 46 Q32 52 43 46" fill="none" stroke="#82d98e" stroke-width="4" stroke-linecap="round"/>' +
      '<path d="M20 20 Q17 14 22 11 M34 19 Q31 13 36 10 M46 21 Q43 15 48 12" fill="none" stroke="#8bf5a8" stroke-width="2" stroke-linecap="round"/>',
      '#2c2718', '#90d97c'
    ),
    fried_chicken: wrap(
      '<path d="M14 34 Q18 16 38 18 Q52 22 49 38 Q44 50 28 49 Q14 48 14 34 Z" fill="#d97b29" stroke="#ffcf7d" stroke-width="2"/>' +
      '<circle cx="25" cy="30" r="2.2" fill="#9c4610"/><circle cx="36" cy="27" r="2.5" fill="#9c4610"/>' +
      '<circle cx="40" cy="37" r="2.2" fill="#9c4610"/><circle cx="27" cy="40" r="2" fill="#9c4610"/>' +
      '<path d="M20 44 L15 53 L28 50 Z" fill="#f7eedc"/>',
      '#3c2017', '#f7a552'
    ),
    scallion_pancake: wrap(
      '<circle cx="32" cy="33" r="19" fill="#e5b157" stroke="#9e621c" stroke-width="2.2"/>' +
      '<path d="M20 30 Q32 22 44 31 M22 39 Q32 45 43 38" fill="none" stroke="#b56c1b" stroke-width="2"/>' +
      '<circle cx="26" cy="28" r="2" fill="#2e9948"/><circle cx="38" cy="33" r="2" fill="#2e9948"/>' +
      '<circle cx="30" cy="40" r="2" fill="#2e9948"/><circle cx="35" cy="25" r="1.8" fill="#2e9948"/>' +
      '<circle cx="33" cy="34" r="5" fill="#fff7dc"/><circle cx="33" cy="34" r="2.5" fill="#f5a623"/>',
      '#332619', '#e8c468'
    ),
    pig_blood_cake: wrap(
      '<line x1="32" y1="45" x2="32" y2="57" stroke="#e5c896" stroke-width="4" stroke-linecap="round"/>' +
      '<rect x="20" y="13" width="24" height="34" rx="4" fill="#3a282c" stroke="#c89246" stroke-width="2"/>' +
      '<rect x="20" y="13" width="24" height="17" rx="4" fill="#d9a554" opacity="0.88"/>' +
      '<circle cx="26" cy="20" r="2.2" fill="#2e9948"/><circle cx="36" cy="22" r="2.2" fill="#2e9948"/>' +
      '<circle cx="31" cy="26" r="2" fill="#2e9948"/>',
      '#2d1d22', '#d9a554'
    ),
    salty_chicken: wrap(
      '<path d="M16 32 H48 L43 54 H21 Z" fill="#e8dcc8" stroke="#c83e3b" stroke-width="2"/>' +
      '<circle cx="25" cy="27" r="6" fill="#d98732"/><circle cx="35" cy="24" r="6.5" fill="#c96f24"/>' +
      '<circle cx="41" cy="29" r="5.5" fill="#e09b3e"/>' +
      '<path d="M22 18 Q28 13 31 20 M38 16 Q44 13 45 20" fill="#2fa857"/>',
      '#38211b', '#ef9c52'
    ),
    beef_noodle: wrap(
      '<path d="M11 32 H53 Q51 53 32 53 Q13 53 11 32 Z" fill="#243a5e" stroke="#f0c878" stroke-width="2"/>' +
      '<ellipse cx="32" cy="32" rx="20" ry="6" fill="#8f3618"/>' +
      '<path d="M18 32 Q25 27 32 32 Q39 36 46 31" fill="none" stroke="#f7e2a8" stroke-width="2.4"/>' +
      '<rect x="21" y="25" width="10" height="7" rx="2" fill="#5c2110"/>' +
      '<rect x="33" y="24" width="10" height="7" rx="2" fill="#6b2814"/>' +
      '<circle cx="32" cy="29" r="2.2" fill="#43b560"/>',
      '#341d1c', '#e68c54'
    ),
    ginger_duck: wrap(
      '<path d="M13 31 H51 V44 Q51 53 32 53 Q13 53 13 44 Z" fill="#4f3328" stroke="#e68a4c" stroke-width="2"/>' +
      '<ellipse cx="32" cy="31" rx="19" ry="5" fill="#b84a20"/>' +
      '<path d="M20 55 Q24 49 28 55 Q32 48 36 55 Q40 49 44 55" fill="#ff7043"/>' +
      '<path d="M24 22 Q21 15 26 11 M33 21 Q30 14 35 10 M42 22 Q39 15 44 11" fill="none" stroke="#ffd8a8" stroke-width="2" stroke-linecap="round"/>',
      '#3a1b16', '#ff8c52'
    ),
    xiaolongbao: wrap(
      '<ellipse cx="32" cy="40" rx="21" ry="12" fill="#c9975b" stroke="#855a29" stroke-width="2"/>' +
      '<circle cx="24" cy="36" r="7" fill="#fff6e6" stroke="#d9c6a5" stroke-width="1.5"/>' +
      '<circle cx="39" cy="36" r="7" fill="#fff6e6" stroke="#d9c6a5" stroke-width="1.5"/>' +
      '<circle cx="32" cy="28" r="7.5" fill="#fffaf0" stroke="#d9c6a5" stroke-width="1.5"/>' +
      '<circle cx="32" cy="24" r="2" fill="#e6cfa8"/>',
      '#34261c', '#f0cf99'
    ),
    mango_ice: wrap(
      '<path d="M16 42 H48 L43 54 H21 Z" fill="#5dade2" stroke="#d6eeff" stroke-width="2"/>' +
      '<path d="M18 42 Q32 14 46 42 Z" fill="#fff6d6"/>' +
      '<rect x="23" y="29" width="7" height="7" rx="1.5" fill="#ffb822"/>' +
      '<rect x="33" y="31" width="7" height="7" rx="1.5" fill="#ff9f1a"/>' +
      '<rect x="28" y="21" width="7" height="7" rx="1.5" fill="#ffc933"/>' +
      '<circle cx="32" cy="17" r="4" fill="#fff"/>',
      '#1e2d3b', '#ffd15c'
    ),
    meatball: wrap(
      '<ellipse cx="32" cy="39" rx="20" ry="12" fill="#f0e4d2" stroke="#c89a65" stroke-width="2"/>' +
      '<circle cx="32" cy="34" r="13" fill="#e3c598" stroke="#a66f33" stroke-width="2"/>' +
      '<path d="M22 33 Q32 26 42 34 Q34 42 23 38 Z" fill="#d94e3f" opacity="0.88"/>' +
      '<circle cx="29" cy="31" r="2" fill="#3bb55d"/><circle cx="36" cy="35" r="2" fill="#3bb55d"/>',
      '#38221c', '#ebaa67'
    ),
    banquet_feast: wrap(
      '<circle cx="32" cy="34" r="21" fill="#c83e3b" stroke="#ffd87a" stroke-width="2.5"/>' +
      '<circle cx="32" cy="34" r="14" fill="#fff4df"/>' +
      '<circle cx="32" cy="34" r="7" fill="#e68a2e"/>' +
      '<circle cx="21" cy="24" r="3" fill="#ffd87a"/><circle cx="43" cy="24" r="3" fill="#ffd87a"/>' +
      '<circle cx="21" cy="44" r="3" fill="#ffd87a"/><circle cx="43" cy="44" r="3" fill="#ffd87a"/>',
      '#3c171a', '#ffd87a'
    ),
    buddha_jumps_wall: wrap(
      '<path d="M20 24 H44 L48 48 Q47 55 32 55 Q17 55 16 48 Z" fill="#8f3c26" stroke="#ffd87a" stroke-width="2.2"/>' +
      '<ellipse cx="32" cy="24" rx="13" ry="4" fill="#c95b36" stroke="#ffd87a" stroke-width="1.8"/>' +
      '<path d="M25 17 Q24 11 28 9 M32 16 Q31 10 35 8 M39 17 Q38 11 42 9" fill="none" stroke="#ffe7a6" stroke-width="2" stroke-linecap="round"/>' +
      '<circle cx="32" cy="39" r="6" fill="#ffd87a" opacity="0.9"/>',
      '#381b16', '#ffd87a'
    ),

    // ===== 動物系 Animal =====
    formosan_dog: wrap(
      '<path d="M18 22 L24 12 L29 22 Z M46 22 L40 12 L35 22 Z" fill="#2d262c" stroke="#f0c878" stroke-width="1.5"/>' +
      '<circle cx="32" cy="35" r="16" fill="#2d262c" stroke="#d9a554" stroke-width="2"/>' +
      '<circle cx="26" cy="32" r="2.4" fill="#ffe6a6"/><circle cx="38" cy="32" r="2.4" fill="#ffe6a6"/>' +
      '<ellipse cx="32" cy="40" rx="5" ry="3.5" fill="#4f434a"/>' +
      '<circle cx="32" cy="38.5" r="2" fill="#111"/>' +
      '<path d="M20 46 Q32 53 44 46" fill="none" stroke="#d94542" stroke-width="4" stroke-linecap="round"/>',
      '#332318', '#f0a654'
    ),
    macaque: wrap(
      '<circle cx="15" cy="32" r="5" fill="#9c734c"/><circle cx="49" cy="32" r="5" fill="#9c734c"/>' +
      '<circle cx="32" cy="33" r="16" fill="#9c734c" stroke="#e6c091" stroke-width="2"/>' +
      '<ellipse cx="32" cy="36" rx="11" ry="9" fill="#f0c6b1"/>' +
      '<circle cx="27" cy="31" r="2.3" fill="#241812"/><circle cx="37" cy="31" r="2.3" fill="#241812"/>' +
      '<path d="M28 40 Q32 43 36 40" fill="none" stroke="#7d3e2d" stroke-width="2" stroke-linecap="round"/>',
      '#362418', '#e6a866'
    ),
    black_bear: wrap(
      '<circle cx="19" cy="18" r="6" fill="#211d24" stroke="#ffd87a" stroke-width="1.6"/>' +
      '<circle cx="45" cy="18" r="6" fill="#211d24" stroke="#ffd87a" stroke-width="1.6"/>' +
      '<circle cx="32" cy="32" r="15" fill="#211d24" stroke="#c89a5c" stroke-width="2"/>' +
      '<ellipse cx="32" cy="36" rx="6" ry="4.5" fill="#9c7b5c"/>' +
      '<circle cx="26" cy="29" r="2.2" fill="#fff"/><circle cx="38" cy="29" r="2.2" fill="#fff"/>' +
      '<path d="M22 47 L32 55 L42 47" fill="none" stroke="#fff8e8" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>',
      '#261c1a', '#ffd87a'
    ),
    blue_magpie: wrap(
      '<path d="M16 48 Q26 36 46 16" fill="none" stroke="#2d7dd2" stroke-width="6" stroke-linecap="round"/>' +
      '<path d="M14 52 L22 44" stroke="#ffffff" stroke-width="4" stroke-linecap="round"/>' +
      '<ellipse cx="34" cy="32" rx="12" ry="9" fill="#1f5c99"/>' +
      '<circle cx="42" cy="24" r="7" fill="#1e1b24"/>' +
      '<polygon points="48,23 56,26 48,28" fill="#e64545"/>' +
      '<circle cx="43" cy="23" r="1.8" fill="#ffd87a"/>',
      '#1a283c', '#5fa8f0'
    ),
    leopard_cat: wrap(
      '<path d="M17 24 L21 12 L28 21 Z M47 24 L43 12 L36 21 Z" fill="#d9a14a"/>' +
      '<circle cx="32" cy="35" r="15" fill="#e0ab53" stroke="#7a4c17" stroke-width="2"/>' +
      '<path d="M27 22 V30 M37 22 V30" stroke="#fff7e6" stroke-width="2.5" stroke-linecap="round"/>' +
      '<circle cx="26" cy="34" r="2.3" fill="#241812"/><circle cx="38" cy="34" r="2.3" fill="#241812"/>' +
      '<circle cx="22" cy="40" r="1.8" fill="#6b3e12"/><circle cx="42" cy="40" r="1.8" fill="#6b3e12"/>',
      '#342616', '#f2bd66'
    ),
    pangolin: wrap(
      '<circle cx="32" cy="34" r="18" fill="#8f6845" stroke="#e0b882" stroke-width="2.2"/>' +
      '<path d="M20 28 Q32 20 44 28 M17 36 Q32 28 47 36 M20 44 Q32 37 44 44" fill="none" stroke="#4f331d" stroke-width="2.2"/>' +
      '<circle cx="38" cy="34" r="2.2" fill="#ffe7b3"/>',
      '#2c221b', '#d9ad73'
    ),
    sika_deer: wrap(
      '<path d="M24 22 L19 10 M21 15 L15 14 M40 22 L45 10 M43 15 L49 14" stroke="#e6c48c" stroke-width="2.6" stroke-linecap="round"/>' +
      '<ellipse cx="32" cy="36" rx="14" ry="15" fill="#c98544" stroke="#f5d198" stroke-width="2"/>' +
      '<circle cx="26" cy="34" r="2.2" fill="#1e1510"/><circle cx="38" cy="34" r="2.2" fill="#1e1510"/>' +
      '<circle cx="24" cy="44" r="1.8" fill="#fff5e0"/><circle cx="40" cy="44" r="1.8" fill="#fff5e0"/>' +
      '<circle cx="32" cy="42" r="2.5" fill="#2b1910"/>',
      '#332318', '#f0b673'
    ),
    tree_frog: wrap(
      '<circle cx="23" cy="24" r="6" fill="#52c46d"/><circle cx="41" cy="24" r="6" fill="#52c46d"/>' +
      '<circle cx="23" cy="24" r="3" fill="#ffe266"/><circle cx="41" cy="24" r="3" fill="#ffe266"/>' +
      '<circle cx="23" cy="24" r="1.4" fill="#111"/><circle cx="41" cy="24" r="1.4" fill="#111"/>' +
      '<ellipse cx="32" cy="38" rx="18" ry="13" fill="#46b360" stroke="#b6f5c4" stroke-width="2"/>' +
      '<path d="M22 40 Q32 46 42 40" fill="none" stroke="#1c5c2e" stroke-width="2.2" stroke-linecap="round"/>',
      '#1a3022', '#7be092'
    ),
    salmon: wrap(
      '<path d="M12 34 Q24 18 46 28 Q52 32 54 34 Q46 44 26 44 Q18 42 12 34 Z" fill="#f0828f" stroke="#ffd4da" stroke-width="2"/>' +
      '<polygon points="15,34 8,25 10,43" fill="#d95f70"/>' +
      '<circle cx="43" cy="32" r="2.2" fill="#1e1520"/>' +
      '<circle cx="26" cy="32" r="2" fill="#4f3b4a"/><circle cx="33" cy="35" r="2" fill="#4f3b4a"/>',
      '#1d2a3a', '#ff99a8'
    ),
    sea_turtle: wrap(
      '<ellipse cx="18" cy="26" rx="7" ry="4" fill="#3a9e68" transform="rotate(-25 18 26)"/>' +
      '<ellipse cx="46" cy="26" rx="7" ry="4" fill="#3a9e68" transform="rotate(25 46 26)"/>' +
      '<circle cx="32" cy="16" r="6" fill="#43b577"/>' +
      '<ellipse cx="32" cy="36" rx="14" ry="16" fill="#24734a" stroke="#9be8b4" stroke-width="2"/>' +
      '<polygon points="32,25 40,32 37,43 27,43 24,32" fill="#3aa66b"/>',
      '#162d36', '#6ad99b'
    ),
    fiddler_crab: wrap(
      '<circle cx="24" cy="25" r="11" fill="#e65339" stroke="#ffb399" stroke-width="2"/>' +
      '<path d="M22 14 L32 24 L18 26 Z" fill="#2c1816"/>' +
      '<ellipse cx="38" cy="39" rx="13" ry="9" fill="#d94532" stroke="#ffd2a6" stroke-width="2"/>' +
      '<circle cx="34" cy="34" r="2" fill="#fff"/><circle cx="42" cy="34" r="2" fill="#fff"/>',
      '#341d1a', '#ff8266'
    ),
    masked_civet: wrap(
      '<ellipse cx="32" cy="35" rx="16" ry="14" fill="#6b5d57" stroke="#d9cfc7" stroke-width="2"/>' +
      '<rect x="29" y="21" width="6" height="22" rx="3" fill="#fffaf2"/>' +
      '<circle cx="25" cy="34" r="2.3" fill="#1c1518"/><circle cx="39" cy="34" r="2.3" fill="#1c1518"/>',
      '#2a242c', '#d4c3b6'
    ),
    orange_cat: wrap(
      '<path d="M16 25 L20 12 L29 21 Z M48 25 L44 12 L35 21 Z" fill="#f08c32"/>' +
      '<ellipse cx="32" cy="37" rx="19" ry="16" fill="#f59b3d" stroke="#ffe0a3" stroke-width="2"/>' +
      '<path d="M26 23 V28 M32 22 V28 M38 23 V28" stroke="#b85610" stroke-width="2.5" stroke-linecap="round"/>' +
      '<circle cx="25" cy="35" r="2.4" fill="#26170d"/><circle cx="39" cy="35" r="2.4" fill="#26170d"/>' +
      '<path d="M29 41 Q32 44 35 41" fill="none" stroke="#7d3708" stroke-width="2"/>',
      '#3a2416', '#ffc266'
    ),
    mikado_pheasant: wrap(
      '<path d="M12 46 Q28 42 52 24" fill="none" stroke="#2d5cb8" stroke-width="5" stroke-linecap="round"/>' +
      '<ellipse cx="30" cy="36" rx="13" ry="10" fill="#1b346b" stroke="#ffd87a" stroke-width="2"/>' +
      '<circle cx="39" cy="24" r="7" fill="#1b346b"/>' +
      '<circle cx="40" cy="23" r="3" fill="#e63946"/>' +
      '<polygon points="45,23 53,25 45,27" fill="#ffd87a"/>',
      '#1a223b', '#ffd87a'
    ),
    swallowtail: wrap(
      '<path d="M32 32 C16 14 8 24 14 38 C16 44 26 42 32 34 Z" fill="#24202b" stroke="#ff6b6b" stroke-width="2"/>' +
      '<path d="M32 32 C48 14 56 24 50 38 C48 44 38 42 32 34 Z" fill="#24202b" stroke="#ff6b6b" stroke-width="2"/>' +
      '<circle cx="20" cy="34" r="3" fill="#ff595e"/><circle cx="44" cy="34" r="3" fill="#ff595e"/>' +
      '<rect x="30" y="20" width="4" height="26" rx="2" fill="#ffd87a"/>',
      '#281c30', '#ff8b8b'
    ),

    // ===== 植物系 Plant =====
    banyan_tree: wrap(
      '<path d="M26 36 V54 H38 V36" fill="#7a5233"/>' +
      '<path d="M22 36 V51 M42 36 V51" stroke="#9e6d47" stroke-width="2"/>' +
      '<circle cx="32" cy="25" r="15" fill="#2e8b57"/><circle cx="20" cy="30" r="10" fill="#267347"/>' +
      '<circle cx="44" cy="30" r="10" fill="#267347"/>',
      '#192e22', '#6ad48b'
    ),
    stinging_nettle: wrap(
      '<path d="M32 12 L46 28 L41 30 L49 44 L36 44 L36 55 H28 V44 L15 44 L23 30 L18 28 Z" fill="#32a852" stroke="#b9f582" stroke-width="2"/>' +
      '<circle cx="24" cy="20" r="2.2" fill="#b4ff66"/><circle cx="44" cy="20" r="2.2" fill="#b4ff66"/>',
      '#192f1e', '#9ef06e'
    ),
    bamboo: wrap(
      '<rect x="20" y="12" width="8" height="42" rx="3" fill="#4caf50" stroke="#a5e8a8" stroke-width="1.5"/>' +
      '<rect x="36" y="16" width="8" height="38" rx="3" fill="#388e3c" stroke="#a5e8a8" stroke-width="1.5"/>' +
      '<path d="M20 26 H28 M20 40 H28 M36 30 H44 M36 44 H44" stroke="#e8f5e9" stroke-width="2"/>' +
      '<path d="M28 20 Q36 14 38 22 M44 24 Q52 20 50 28" fill="#81c784"/>',
      '#172c1e', '#7fe089'
    ),
    giant_taro: wrap(
      '<path d="M32 14 C16 14 14 36 32 52 C50 36 48 14 32 14 Z" fill="#2e9650" stroke="#9be8b4" stroke-width="2"/>' +
      '<path d="M32 18 V48 M32 28 L22 24 M32 28 L42 24 M32 37 L23 35 M32 37 L41 35" stroke="#c8f7d6" stroke-width="1.8"/>',
      '#192e24', '#6ee093'
    ),
    betel_nut: wrap(
      '<ellipse cx="32" cy="34" rx="15" ry="19" fill="#389c4d" stroke="#a3e8b0" stroke-width="2"/>' +
      '<ellipse cx="32" cy="34" rx="7" ry="10" fill="#7fd973"/>' +
      '<circle cx="32" cy="34" r="3" fill="#e64545"/>',
      '#1b2f22', '#7be08f'
    ),
    taiwan_lily: wrap(
      '<path d="M32 38 V55" stroke="#45b363" stroke-width="3.5" stroke-linecap="round"/>' +
      '<path d="M32 14 C22 18 16 30 24 38 L32 34 L40 38 C48 30 42 18 32 14 Z" fill="#fffaf2" stroke="#f0d9b5" stroke-width="2"/>' +
      '<circle cx="32" cy="27" r="3.5" fill="#ffd15c"/>',
      '#1b2d24', '#fff2d6'
    ),
    prickly_ash: wrap(
      '<path d="M32 12 V54" stroke="#4da85b" stroke-width="3"/>' +
      '<polygon points="32,20 15,24 32,28" fill="#389c4d"/><polygon points="32,20 49,24 32,28" fill="#389c4d"/>' +
      '<polygon points="32,34 14,38 32,42" fill="#2c823e"/><polygon points="32,34 50,38 32,42" fill="#2c823e"/>' +
      '<circle cx="20" cy="18" r="2.2" fill="#c7ff66"/><circle cx="44" cy="31" r="2.2" fill="#c7ff66"/>',
      '#192b1e', '#8ce673'
    ),
    aiyu_jelly: wrap(
      '<path d="M14 30 H50 Q48 52 32 52 Q16 52 14 30 Z" fill="#e8f6ff" stroke="#7cc4ff" stroke-width="2"/>' +
      '<rect x="20" y="27" width="11" height="10" rx="3" fill="#f5c647" opacity="0.9"/>' +
      '<rect x="33" y="29" width="11" height="10" rx="3" fill="#ffd966" opacity="0.9"/>' +
      '<circle cx="42" cy="24" r="6" fill="#9be053" stroke="#fff7c2" stroke-width="1.6"/>',
      '#1a2d36', '#a8e67e'
    ),
    cypress_tree: wrap(
      '<rect x="24" y="20" width="16" height="35" rx="3" fill="#8f4b2b" stroke="#e0a272" stroke-width="2"/>' +
      '<path d="M14 26 L32 10 L50 26 Z" fill="#287a45" stroke="#8de0a8" stroke-width="1.8"/>' +
      '<path d="M29 28 V48 M35 32 V50" stroke="#5c2c16" stroke-width="2"/>',
      '#242019', '#94d99b'
    ),
    shell_ginger: wrap(
      '<ellipse cx="32" cy="36" rx="17" ry="13" fill="#2e8f4e" stroke="#a6ebb9" stroke-width="2"/>' +
      '<circle cx="26" cy="24" r="5" fill="#fff2e6"/><circle cx="36" cy="22" r="5" fill="#ff9eb5"/>' +
      '<circle cx="32" cy="29" r="4" fill="#ffd15c"/>',
      '#1a2d24', '#8ce0a3'
    ),
    basil: wrap(
      '<ellipse cx="24" cy="34" rx="10" ry="14" fill="#2ea852" transform="rotate(-24 24 34)"/>' +
      '<ellipse cx="40" cy="34" rx="10" ry="14" fill="#238c43" transform="rotate(24 40 34)"/>' +
      '<circle cx="32" cy="22" r="6" fill="#9ef06e"/>' +
      '<path d="M32 14 L34 20 L40 22 L34 24 L32 30 L30 24 L24 22 L30 20 Z" fill="#fff7b2"/>',
      '#192e1e', '#82f078'
    ),
    orchid: wrap(
      '<circle cx="23" cy="29" r="9" fill="#f7a8d8"/><circle cx="41" cy="29" r="9" fill="#f7a8d8"/>' +
      '<circle cx="32" cy="21" r="8" fill="#ffc4e6"/><circle cx="32" cy="38" r="8" fill="#e879bd"/>' +
      '<circle cx="32" cy="30" r="5" fill="#ffd866"/>',
      '#2e1c2b', '#ffaddb'
    ),
    acacia_tree: wrap(
      '<path d="M26 36 V54 H38 V36 Z" fill="#5e3a24"/>' +
      '<circle cx="32" cy="25" r="14" fill="#ff8f33" opacity="0.9"/>' +
      '<circle cx="24" cy="28" r="8" fill="#ffd15c"/><circle cx="40" cy="28" r="8" fill="#ff5733"/>',
      '#331e16', '#ffa352'
    ),
    azalea: wrap(
      '<circle cx="32" cy="20" r="8" fill="#ff9ec4"/><circle cx="21" cy="31" r="8" fill="#ff85b3"/>' +
      '<circle cx="43" cy="31" r="8" fill="#ff85b3"/><circle cx="26" cy="43" r="8" fill="#f26b9e"/>' +
      '<circle cx="38" cy="43" r="8" fill="#f26b9e"/><circle cx="32" cy="32" r="5" fill="#fff3b0"/>',
      '#2f1c28', '#ffa8c9'
    ),
    incense_cedar: wrap(
      '<polygon points="32,10 50,36 14,36" fill="#2e8f52" stroke="#ffd87a" stroke-width="2"/>' +
      '<polygon points="32,22 52,46 12,46" fill="#227340" stroke="#ffd87a" stroke-width="1.8"/>' +
      '<rect x="27" y="46" width="10" height="9" fill="#8a522a"/>',
      '#1b2d22', '#ffd87a'
    ),

    // ===== 生活用品系 Item & 阿嬤舊物 Relics =====
    blue_white_slipper: wrap(
      '<rect x="20" y="11" width="24" height="42" rx="12" fill="#f7fbff" stroke="#2d74c4" stroke-width="3"/>' +
      '<path d="M19 26 Q32 20 45 26 V36 Q32 30 19 36 Z" fill="#2d74c4"/>' +
      '<rect x="23" y="42" width="18" height="4" rx="2" fill="#2d74c4"/>',
      '#1a283b', '#74b9ff'
    ),
    red_stool: wrap(
      '<ellipse cx="32" cy="22" rx="18" ry="8" fill="#e0433f" stroke="#ffb3ad" stroke-width="2"/>' +
      '<circle cx="32" cy="22" r="3.5" fill="#2b171b"/>' +
      '<path d="M18 27 L15 53 M46 27 L49 53 M28 29 L27 54 M36 29 L37 54" stroke="#c8322e" stroke-width="4" stroke-linecap="round"/>',
      '#361c1d', '#ff8c82'
    ),
    green_oil: wrap(
      '<rect x="26" y="12" width="12" height="7" rx="2" fill="#f7f5ed"/>' +
      '<rect x="20" y="19" width="24" height="34" rx="6" fill="#27994c" stroke="#a6f0ba" stroke-width="2"/>' +
      '<rect x="24" y="27" width="16" height="16" rx="3" fill="#fff9e6"/>' +
      '<circle cx="32" cy="35" r="4" fill="#27994c"/>',
      '#193022', '#7be095'
    ),
    mosquito_coil: wrap(
      '<path d="M32 32 m-2 0 a2 2 0 1 0 4 0 a5 5 0 1 0 -10 0 a9 9 0 1 0 18 0 a13 13 0 1 0 -26 0 a17 17 0 1 0 34 0" fill="none" stroke="#45b363" stroke-width="3.2" stroke-linecap="round"/>' +
      '<circle cx="49" cy="32" r="3.2" fill="#ff6b35"/>',
      '#1b2d22', '#82e09b'
    ),
    easycard: wrap(
      '<rect x="11" y="18" width="42" height="28" rx="6" fill="#f5f7fa" stroke="#5fa8f0" stroke-width="2"/>' +
      '<circle cx="24" cy="30" r="6" fill="#e64545"/><circle cx="33" cy="27" r="6" fill="#32a852"/>' +
      '<circle cx="31" cy="36" r="6" fill="#2d74c4"/><circle cx="23" cy="37" r="5" fill="#f5b82e"/>' +
      '<rect x="41" y="25" width="7" height="14" rx="2" fill="#ffd87a"/>',
      '#1b283b', '#7ec0ff'
    ),
    plastic_bag: wrap(
      '<path d="M18 16 H25 V24 H39 V16 H46 L48 52 H16 Z" fill="#fff5f5" stroke="#e0433f" stroke-width="2"/>' +
      '<path d="M22 25 V51 M30 25 V51 M38 25 V51" stroke="#e0433f" stroke-width="3.5"/>',
      '#341d22', '#ff8b8b'
    ),
    electric_fan: wrap(
      '<circle cx="32" cy="28" r="16" fill="#21354a" stroke="#94d4ff" stroke-width="2.2"/>' +
      '<path d="M32 28 L25 16 Q32 14 36 20 Z M32 28 L44 25 Q45 33 38 35 Z M32 28 L24 38 Q18 33 23 26 Z" fill="#5dade2"/>' +
      '<circle cx="32" cy="28" r="4" fill="#ffd87a"/>' +
      '<path d="M32 44 V53 M22 53 H42" stroke="#94d4ff" stroke-width="3.5" stroke-linecap="round"/>',
      '#1a2838', '#85c8ff'
    ),
    florida_water: wrap(
      '<rect x="27" y="10" width="10" height="7" rx="2" fill="#ffd87a"/>' +
      '<path d="M23 18 H41 L44 53 H20 Z" fill="#227a48" stroke="#9be8b4" stroke-width="2"/>' +
      '<rect x="24" y="27" width="16" height="17" rx="3" fill="#fff5e0"/>' +
      '<circle cx="32" cy="35" r="4.5" fill="#e65c8a"/>',
      '#182d22', '#82e0a3'
    ),
    rice_cooker: wrap(
      '<rect x="27" y="13" width="10" height="5" rx="2" fill="#222"/>' +
      '<path d="M15 24 Q32 15 49 24 Z" fill="#dce3eb" stroke="#a6b4c4" stroke-width="1.5"/>' +
      '<rect x="14" y="24" width="36" height="26" rx="5" fill="#2d8a4e" stroke="#a6e8ba" stroke-width="2"/>' +
      '<circle cx="32" cy="39" r="3.5" fill="#ff5733"/><rect x="25" y="45" width="14" height="3" rx="1.5" fill="#ffd87a"/>' +
      '<path d="M18 50 L16 55 M46 50 L48 55" stroke="#222" stroke-width="3" stroke-linecap="round"/>',
      '#1a2e23', '#84e0a0'
    ),
    kuai_kuai: wrap(
      '<rect x="16" y="13" width="32" height="38" rx="5" fill="#2e9e4c" stroke="#b3f5c0" stroke-width="2"/>' +
      '<circle cx="32" cy="29" r="10" fill="#ffe6a3"/>' +
      '<circle cx="29" cy="28" r="1.8" fill="#222"/><circle cx="35" cy="28" r="1.8" fill="#222"/>' +
      '<path d="M28 33 Q32 36 36 33" fill="none" stroke="#c83e3b" stroke-width="2"/>' +
      '<rect x="21" y="42" width="22" height="5" rx="2" fill="#ffd84d"/>',
      '#173020', '#7be892'
    ),
    abacus: wrap(
      '<rect x="12" y="16" width="40" height="32" rx="4" fill="#6b3e20" stroke="#e6b873" stroke-width="2.4"/>' +
      '<line x1="14" y1="26" x2="50" y2="26" stroke="#e6b873" stroke-width="2.5"/>' +
      '<line x1="22" y1="18" x2="22" y2="46" stroke="#d9c6a5" stroke-width="1.5"/>' +
      '<line x1="32" y1="18" x2="32" y2="46" stroke="#d9c6a5" stroke-width="1.5"/>' +
      '<line x1="42" y1="18" x2="42" y2="46" stroke="#d9c6a5" stroke-width="1.5"/>' +
      '<ellipse cx="22" cy="21" rx="4" ry="2.5" fill="#ffd87a"/><ellipse cx="32" cy="34" rx="4" ry="2.5" fill="#ffd87a"/>' +
      '<ellipse cx="42" cy="41" rx="4" ry="2.5" fill="#ffd87a"/><ellipse cx="22" cy="38" rx="4" ry="2.5" fill="#ffd87a"/>',
      '#302018', '#e6b873'
    ),
    beer_glass: wrap(
      '<path d="M20 18 H44 L41 53 H23 Z" fill="#f5b82e" stroke="#fff4d6" stroke-width="2"/>' +
      '<path d="M19 18 Q24 11 32 14 Q40 11 45 18 V24 H19 Z" fill="#ffffff"/>' +
      '<rect x="24" y="31" width="16" height="12" rx="2" fill="#2d7d46"/>',
      '#332618', '#ffd87a'
    ),
    fanny_pack: wrap(
      '<path d="M10 31 H54" stroke="#222" stroke-width="6"/>' +
      '<path d="M16 25 H48 L45 45 Q32 49 19 45 Z" fill="#c83e3b" stroke="#ffd87a" stroke-width="2"/>' +
      '<line x1="22" y1="32" x2="42" y2="32" stroke="#ffd87a" stroke-width="2.5"/>',
      '#331d22', '#f2a666'
    ),
    tiffin_box: wrap(
      '<path d="M19 20 C19 11 45 11 45 20" fill="none" stroke="#dce3eb" stroke-width="3"/>' +
      '<rect x="18" y="21" width="28" height="10" rx="3" fill="#cfd8e3" stroke="#7d8c9e" stroke-width="1.6"/>' +
      '<rect x="18" y="31" width="28" height="10" rx="3" fill="#b8c4d1" stroke="#7d8c9e" stroke-width="1.6"/>' +
      '<rect x="18" y="41" width="28" height="11" rx="3" fill="#cfd8e3" stroke="#7d8c9e" stroke-width="1.6"/>',
      '#222834', '#dce3eb'
    ),
    sewing_tin: wrap(
      '<circle cx="32" cy="34" r="19" fill="#1f5c99" stroke="#ffd87a" stroke-width="2.4"/>' +
      '<circle cx="32" cy="34" r="13" fill="none" stroke="#a6d4ff" stroke-width="1.5" stroke-dasharray="4 3"/>' +
      '<line x1="22" y1="42" x2="42" y2="24" stroke="#fff" stroke-width="2.5"/>' +
      '<circle cx="27" cy="27" r="4" fill="#e64545"/><circle cx="38" cy="40" r="4" fill="#ffd87a"/>',
      '#18263b', '#8ac4ff'
    ),
    tea_kettle: wrap(
      '<path d="M22 25 C22 14 42 14 42 25" fill="none" stroke="#cfd8e3" stroke-width="3"/>' +
      '<ellipse cx="32" cy="39" rx="16" ry="13" fill="#b8c4d1" stroke="#eef4fa" stroke-width="2"/>' +
      '<path d="M46 35 L54 27" stroke="#cfd8e3" stroke-width="4" stroke-linecap="round"/>' +
      '<circle cx="32" cy="39" r="5" fill="#2e9948"/>',
      '#1d2a2a', '#9be8b4'
    ),
    amulet: wrap(
      '<path d="M32 10 V20" stroke="#ffd87a" stroke-width="2.5"/>' +
      '<polygon points="32,18 46,24 44,50 20,50 18,24" fill="#c83e3b" stroke="#ffd87a" stroke-width="2.2"/>' +
      '<circle cx="32" cy="34" r="7" fill="#ffd87a"/><text x="32" y="38" text-anchor="middle" font-size="10" font-weight="900" fill="#8a1c1a">安</text>',
      '#3a1818', '#ffd87a'
    ),
    straw_hat: wrap(
      '<polygon points="32,16 55,44 9,44" fill="#e6bf73" stroke="#9e6d24" stroke-width="2.2"/>' +
      '<path d="M22 30 H42 M16 38 H48" stroke="#b88435" stroke-width="1.8"/>',
      '#302619', '#f2cf88'
    ),
    piggy_bank: wrap(
      '<ellipse cx="32" cy="36" rx="18" ry="14" fill="#e64552" stroke="#ffb3ba" stroke-width="2"/>' +
      '<ellipse cx="48" cy="36" rx="4" ry="6" fill="#ff7a85"/>' +
      '<rect x="27" y="22" width="10" height="3" rx="1.5" fill="#ffd87a"/>' +
      '<circle cx="40" cy="32" r="2.2" fill="#222"/>',
      '#3a1a20', '#ff99a3'
    ),
    soup_bowl: wrap(
      '<path d="M13 31 H51 Q49 52 32 52 Q15 52 13 31 Z" fill="#f7f2e8" stroke="#5fa8f0" stroke-width="2.2"/>' +
      '<ellipse cx="32" cy="31" rx="18" ry="5" fill="#e8cfa0"/>' +
      '<circle cx="27" cy="31" r="2.5" fill="#fff"/><circle cx="36" cy="31" r="2.5" fill="#fff"/>' +
      '<path d="M26 21 Q24 15 28 11 M36 21 Q34 15 38 11" fill="none" stroke="#ffe7b3" stroke-width="2" stroke-linecap="round"/>',
      '#24202c', '#ffd88a'
    ),
    almanac: wrap(
      '<rect x="16" y="13" width="32" height="38" rx="4" fill="#c83e3b" stroke="#ffd87a" stroke-width="2.2"/>' +
      '<rect x="22" y="18" width="20" height="28" rx="2" fill="#fff2cc"/>' +
      '<text x="32" y="37" text-anchor="middle" font-size="14" font-weight="900" fill="#a82422">吉</text>',
      '#381a1a', '#ffd87a'
    ),
    candy_jar: wrap(
      '<rect x="22" y="12" width="20" height="7" rx="2" fill="#c83e3b"/>' +
      '<rect x="16" y="19" width="32" height="34" rx="8" fill="rgba(180,225,255,0.28)" stroke="#d6eeff" stroke-width="2"/>' +
      '<circle cx="25" cy="43" r="5" fill="#ff7a59"/><circle cx="36" cy="44" r="5" fill="#ffd15c"/>' +
      '<circle cx="31" cy="34" r="5" fill="#ff5983"/><circle cx="40" cy="34" r="4.5" fill="#6ad48b"/>',
      '#232436', '#ffd88a'
    ),
    hairpin: wrap(
      '<line x1="16" y1="48" x2="46" y2="18" stroke="#ffd87a" stroke-width="3.5" stroke-linecap="round"/>' +
      '<circle cx="44" cy="20" r="8" fill="#2ecc71" stroke="#d5f5e3" stroke-width="2"/>' +
      '<circle cx="42" cy="18" r="2.5" fill="#fff"/>',
      '#1b2d26', '#82f0a8'
    ),
    old_photo: wrap(
      '<rect x="13" y="15" width="38" height="34" rx="4" fill="#f2e4c9" stroke="#c89a5c" stroke-width="2"/>' +
      '<rect x="17" y="19" width="30" height="23" fill="#9c7a54"/>' +
      '<circle cx="27" cy="28" r="4.5" fill="#f2d6b3"/><circle cx="37" cy="30" r="3.5" fill="#f2d6b3"/>' +
      '<path d="M21 42 Q27 33 33 42 M33 42 Q37 35 42 42" fill="#5e3d24"/>',
      '#2e231a', '#e8c488'
    ),

    // ===== 敵人 Enemies =====
    cockroach: wrap(
      '<ellipse cx="32" cy="36" rx="11" ry="16" fill="#6b3a1e" stroke="#d99a66" stroke-width="2"/>' +
      '<path d="M28 21 Q20 10 14 14 M36 21 Q44 10 50 14" fill="none" stroke="#d99a66" stroke-width="2"/>' +
      '<path d="M21 30 L12 26 M21 38 L12 42 M43 30 L52 26 M43 38 L52 42" stroke="#a6643a" stroke-width="2.2"/>',
      '#2c1c16', '#c9885b'
    ),
    mosquito: wrap(
      '<ellipse cx="22" cy="26" rx="10" ry="4" fill="#c8d6e5" opacity="0.7" transform="rotate(-25 22 26)"/>' +
      '<ellipse cx="42" cy="26" rx="10" ry="4" fill="#c8d6e5" opacity="0.7" transform="rotate(25 42 26)"/>' +
      '<ellipse cx="32" cy="35" rx="6" ry="12" fill="#2d2d3a" stroke="#a4b0be" stroke-width="1.8"/>' +
      '<line x1="32" y1="47" x2="32" y2="57" stroke="#ff6b6b" stroke-width="2.2"/>',
      '#222230', '#a4b0be'
    ),
    phone_ghost: wrap(
      '<rect x="20" y="13" width="24" height="38" rx="5" fill="#2f3640" stroke="#74b9ff" stroke-width="2"/>' +
      '<rect x="23" y="18" width="18" height="25" fill="#1b2838"/>' +
      '<circle cx="28" cy="28" r="2.5" fill="#ff6b6b"/><circle cx="36" cy="28" r="2.5" fill="#ff6b6b"/>' +
      '<path d="M27 36 Q32 32 37 36" fill="none" stroke="#ff6b6b" stroke-width="2"/>',
      '#1e2430', '#74b9ff'
    ),
    slipper: wrap(
      '<rect x="20" y="11" width="24" height="42" rx="12" fill="#eaf4ff" stroke="#ff6b6b" stroke-width="2.5"/>' +
      '<path d="M19 26 Q32 20 45 26 V36 Q32 30 19 36 Z" fill="#2d74c4"/>' +
      '<path d="M10 18 L18 22 M54 18 L46 22" stroke="#ffd87a" stroke-width="2.5" stroke-linecap="round"/>',
      '#1d2638', '#ff8b8b'
    ),
    modem: wrap(
      '<rect x="12" y="24" width="40" height="22" rx="4" fill="#2c5364" stroke="#7fe0d8" stroke-width="2"/>' +
      '<circle cx="20" cy="35" r="3" fill="#ff5252"/><circle cx="29" cy="35" r="3" fill="#ffd84d"/>' +
      '<circle cx="38" cy="35" r="3" fill="#55efc4"/>' +
      '<path d="M22 18 Q32 10 42 18" fill="none" stroke="#7fe0d8" stroke-width="2.2"/>',
      '#182b30', '#7fe0d8'
    ),
    old_tv: wrap(
      '<path d="M24 18 L18 10 M40 18 L46 10" stroke="#cbd5e1" stroke-width="2.4" stroke-linecap="round"/>' +
      '<rect x="13" y="18" width="38" height="32" rx="6" fill="#4a3768" stroke="#c4a6ff" stroke-width="2"/>' +
      '<rect x="18" y="23" width="24" height="22" rx="3" fill="#8b9bb4"/>' +
      '<circle cx="46" cy="28" r="2.2" fill="#ffd87a"/><circle cx="46" cy="36" r="2.2" fill="#ffd87a"/>',
      '#261c36', '#c4a6ff'
    ),
    bicycle: wrap(
      '<circle cx="20" cy="42" r="9" fill="none" stroke="#e68a4c" stroke-width="3"/>' +
      '<circle cx="44" cy="42" r="9" fill="none" stroke="#e68a4c" stroke-width="3"/>' +
      '<path d="M20 42 L30 28 H42 L44 42 M30 28 L33 42 M26 24 H34" fill="none" stroke="#ffd2a6" stroke-width="2.6"/>',
      '#301e18', '#e68a4c'
    ),
    umbrella: wrap(
      '<path d="M12 22 Q32 42 52 22 Z" fill="#2d74c4" stroke="#94d4ff" stroke-width="2"/>' +
      '<path d="M32 22 V48 Q32 54 38 52" fill="none" stroke="#ffd87a" stroke-width="3" stroke-linecap="round"/>',
      '#1a2638', '#8ac4ff'
    ),
    moth: wrap(
      '<ellipse cx="21" cy="32" rx="11" ry="14" fill="#9e7442" transform="rotate(-22 21 32)"/>' +
      '<ellipse cx="43" cy="32" rx="11" ry="14" fill="#9e7442" transform="rotate(22 43 32)"/>' +
      '<ellipse cx="32" cy="34" rx="4" ry="13" fill="#4f331c"/>' +
      '<circle cx="21" cy="30" r="3" fill="#ffd87a"/><circle cx="43" cy="30" r="3" fill="#ffd87a"/>',
      '#2c2016', '#d9ad73'
    ),
    microphone: wrap(
      '<circle cx="32" cy="23" r="11" fill="#d9e2ec" stroke="#ff7675" stroke-width="2.2"/>' +
      '<line x1="22" y1="23" x2="42" y2="23" stroke="#4a5568" stroke-width="2"/>' +
      '<rect x="28" y="34" width="8" height="20" rx="3" fill="#2d3436"/>',
      '#381a22', '#ff8b8b'
    ),
    lion_dance: wrap(
      '<circle cx="32" cy="34" r="19" fill="#d63031" stroke="#ffd87a" stroke-width="2.5"/>' +
      '<circle cx="25" cy="30" r="5" fill="#fff"/><circle cx="39" cy="30" r="5" fill="#fff"/>' +
      '<circle cx="25" cy="30" r="2.5" fill="#111"/><circle cx="39" cy="30" r="2.5" fill="#111"/>' +
      '<path d="M22 42 H42" stroke="#ffd87a" stroke-width="4" stroke-linecap="round"/>' +
      '<circle cx="32" cy="18" r="4" fill="#ffd87a"/>',
      '#3c1618', '#ffd87a'
    ),
    fog_clock: wrap(
      '<circle cx="32" cy="32" r="19" fill="#2d2246" stroke="#b39ddb" stroke-width="2.5"/>' +
      '<path d="M32 20 V32 L41 37" fill="none" stroke="#ffd87a" stroke-width="3" stroke-linecap="round"/>',
      '#221936', '#b39ddb'
    ),
    wanjie_boss: wrap(
      '<path d="M16 26 L12 10 L24 19 L32 8 L40 19 L52 10 L48 26 Z" fill="#ffd87a"/>' +
      '<circle cx="32" cy="36" r="17" fill="#4a1573" stroke="#e056fd" stroke-width="2.6"/>' +
      '<polygon points="22,33 29,31 27,37" fill="#ff5252"/>' +
      '<polygon points="42,33 35,31 37,37" fill="#ff5252"/>' +
      '<path d="M24 44 Q32 49 40 44" fill="none" stroke="#ffd87a" stroke-width="2.4"/>',
      '#2a103d', '#e056fd'
    ),

    // ===== 渡口事件 Events =====
    ferry: wrap(
      '<path d="M12 38 H52 L45 48 H19 Z" fill="#a6643a" stroke="#ffd87a" stroke-width="2"/>' +
      '<polygon points="32,14 45,35 32,35" fill="#fff5e0"/>' +
      '<path d="M10 52 Q20 48 32 52 Q44 56 54 52" fill="none" stroke="#74b9ff" stroke-width="3" stroke-linecap="round"/>',
      '#182b3d', '#74b9ff'
    ),
    shaved_ice: wrap(
      '<path d="M16 41 H48 L43 53 H21 Z" fill="#e65353"/>' +
      '<path d="M18 41 Q32 14 46 41 Z" fill="#fff7e6"/>' +
      '<path d="M22 33 Q32 24 42 33" fill="none" stroke="#ff9f1a" stroke-width="5" stroke-linecap="round"/>',
      '#202b3a', '#ffd15c'
    ),
    lantern: wrap(
      '<rect x="27" y="11" width="10" height="5" fill="#ffd87a"/>' +
      '<ellipse cx="32" cy="32" rx="15" ry="17" fill="#d93b38" stroke="#ffd87a" stroke-width="2.2"/>' +
      '<line x1="32" y1="49" x2="32" y2="57" stroke="#ffd87a" stroke-width="3"/>',
      '#34191b', '#ffd87a'
    ),
    tea_cup: wrap(
      '<path d="M17 28 H45 V39 Q45 51 31 51 Q17 51 17 39 Z" fill="#e8dcc8" stroke="#c89a5c" stroke-width="2"/>' +
      '<path d="M45 31 Q52 31 52 37 Q52 43 45 43" fill="none" stroke="#e8dcc8" stroke-width="3"/>' +
      '<path d="M26 22 Q24 15 28 11 M36 22 Q34 15 38 11" fill="none" stroke="#9be8b4" stroke-width="2" stroke-linecap="round"/>',
      '#24261d', '#a6e09b'
    ),
    craft: wrap(
      '<circle cx="25" cy="36" r="10" fill="#ff7675"/><circle cx="39" cy="36" r="10" fill="#ffd15c"/>' +
      '<circle cx="32" cy="24" r="10" fill="#74b9ff"/>',
      '#282032', '#ffd87a'
    ),
    fishing: wrap(
      '<path d="M16 52 Q24 22 46 16" fill="none" stroke="#e6b873" stroke-width="3.2" stroke-linecap="round"/>' +
      '<line x1="46" y1="16" x2="46" y2="42" stroke="#d6eeff" stroke-width="1.6"/>' +
      '<path d="M46 42 Q46 49 40 47" fill="none" stroke="#ffd87a" stroke-width="2.5" stroke-linecap="round"/>',
      '#18293b', '#85c8ff'
    ),
    ship: wrap(
      '<rect x="24" y="19" width="16" height="14" rx="2" fill="#f5f5f5"/>' +
      '<rect x="29" y="12" width="6" height="7" fill="#c83e3b"/>' +
      '<path d="M11 33 H53 L47 47 H17 Z" fill="#1f5c99" stroke="#ffd87a" stroke-width="2"/>',
      '#17283b', '#7ec0ff'
    ),
    shell: wrap(
      '<path d="M32 50 C14 48 12 24 32 16 C52 24 50 48 32 50 Z" fill="#ffe0e9" stroke="#f09bb5" stroke-width="2"/>' +
      '<path d="M32 50 L22 22 M32 50 L32 17 M32 50 L42 22" stroke="#f09bb5" stroke-width="1.6"/>',
      '#2b1f2d', '#ffc2d4'
    ),
    feather: wrap(
      '<path d="M18 50 Q24 24 48 14 Q44 38 18 50 Z" fill="#55efc4" stroke="#fff4d6" stroke-width="2"/>' +
      '<path d="M16 52 L44 20" stroke="#ffe7a6" stroke-width="2.2" stroke-linecap="round"/>',
      '#192f29', '#7ef0c8'
    ),
    spirit_lantern: wrap(
      '<ellipse cx="32" cy="32" rx="14" ry="16" fill="#ff9f43" stroke="#fff3c4" stroke-width="2.2"/>' +
      '<circle cx="32" cy="32" r="7" fill="#fff8d6"/>' +
      '<line x1="32" y1="10" x2="32" y2="16" stroke="#a6d4ff" stroke-width="3"/>',
      '#182038', '#ffc670'
    )
  };

  function getFallbackTile(key) {
    var label = (key && String(key).slice(0, 2).toUpperCase()) || '台';
    return wrap(
      '<rect x="9" y="9" width="15" height="46" rx="4" fill="#c83e3b" opacity="0.82"/>' +
      '<rect x="24.5" y="9" width="15" height="46" rx="4" fill="#2d7d46" opacity="0.82"/>' +
      '<rect x="40" y="9" width="15" height="46" rx="4" fill="#1f5c99" opacity="0.82"/>' +
      '<circle cx="32" cy="32" r="14" fill="#1e151c" stroke="#ffd87a" stroke-width="2"/>' +
      '<text x="32" y="37" text-anchor="middle" font-size="13" font-weight="900" fill="#ffe6a6">' + label + '</text>',
      '#1c151d', '#ffd87a'
    );
  }

  function getSvg(iconKey) {
    if (iconKey && Object.prototype.hasOwnProperty.call(ICONS, iconKey)) {
      return ICONS[iconKey];
    }
    return getFallbackTile(iconKey);
  }

  var api = {
    getSvg: getSvg,
    hasIcon: function (key) {
      return Boolean(key && Object.prototype.hasOwnProperty.call(ICONS, key));
    },
    listKeys: function () {
      return Object.keys(ICONS);
    }
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.GajiIcons = api;
  }
})(typeof window !== 'undefined' ? window : globalThis);
