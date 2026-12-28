/* 茄芷袋尖塔 Mobile Web PWA Service Worker (v3 手繪水彩版)
 * 同時相容 GitHub Pages 子路徑（./data/*.json）與本機伺服器（../data/*.json），
 * 完整預先快取全部 44 張手繪水彩 PNG 素材，支援 iPhone / Android 離線暢玩。
 */

const CACHE_NAME = 'gaji-spire-pwa-v3';

const APP_SHELL_ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './icon.svg',
  './apple-touch-icon.png',
  './icon-192.png',
  './icon-512.png',
  './css/mobile.css',
  './js/icons.js',
  './js/sfx.js',
  './js/combat.js',
  './js/app.js',
  './assets/sprites/sprite_manifest.json'
];

const SPRITE_FILES = [
  'amulet.png',
  'beef_noodle.png',
  'bg_kitchen.png',
  'bg_lantern_alley.png',
  'bg_old_street.png',
  'bg_shop.png',
  'bg_yushan_azalea.png',
  'black_bear.png',
  'black_cat.png',
  'blue_white_slipper.png',
  'boba_tea.png',
  'border_gaji_strip.png',
  'drunkard.png',
  'fanny_pack.png',
  'fortune_sticks.png',
  'fried_chicken.png',
  'gaji_bag.png',
  'glove_puppet.png',
  'karen_customer.png',
  'kuai_kuai.png',
  'mango_ice.png',
  'mazu_pouch.png',
  'mikado_pheasant.png',
  'oyster_omelette.png',
  'paper_effigy.png',
  'red_stool.png',
  'rice_bowl.png',
  'rice_cooker.png',
  'scallion_pancake.png',
  'stinky_tofu.png',
  'swallowtail.png',
  'temple_parade.png',
  'tiger_tooth.png',
  'title_spire_temple.png',
  'tudigong_staff.png',
  'ui_card_frame.png',
  'ui_energy.png',
  'ui_fragment.png',
  'ui_heart.png',
  'ui_shield.png',
  'ui_tag_1.png',
  'ui_tag_2.png',
  'wanjie_boss.png',
  'window_grille.png'
];

const DATA_FILES = [
  'cards_food.json',
  'cards_animal.json',
  'cards_plant.json',
  'cards_item.json',
  'relics.json',
  'enemies.json',
  'events.json',
  'meta_upgrades.json'
];

async function resolveDataPrefix() {
  try {
    const res = await fetch('./data/meta_upgrades.json', { cache: 'no-cache' });
    if (res && res.ok) return './data/';
  } catch (_) {}
  return '../data/';
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      const dataPrefix = await resolveDataPrefix();
      const assets = APP_SHELL_ASSETS
        .concat(SPRITE_FILES.map((f) => './assets/sprites/' + f))
        .concat(DATA_FILES.map((f) => dataPrefix + f));
      await Promise.all(
        assets.map((url) =>
          cache.add(new Request(url, { cache: 'reload' })).catch(() => null)
        )
      );
    }).then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((key) => key !== CACHE_NAME)
          .map((key) => caches.delete(key))
      )
    ).then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;

  const url = new URL(event.request.url);
  if (url.origin !== self.location.origin) return;

  if (event.request.mode === 'navigate') {
    event.respondWith(
      fetch(event.request)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put('./index.html', copy));
          }
          return res;
        })
        .catch(() => caches.match('./index.html'))
    );
    return;
  }

  const isDataOrHtml =
    url.pathname.endsWith('.json') ||
    url.pathname.endsWith('.html') ||
    url.pathname.endsWith('/');

  if (isDataOrHtml) {
    event.respondWith(
      fetch(event.request)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
          }
          return res;
        })
        .catch(() => caches.match(event.request))
    );
    return;
  }

  event.respondWith(
    caches.match(event.request).then((cached) => {
      const networkFetch = fetch(event.request)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
          }
          return res;
        })
        .catch(() => cached);

      return cached || networkFetch;
    })
  );
});
