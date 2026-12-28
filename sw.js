/* 茄芷袋尖塔 Mobile Web PWA Service Worker
 * 同時相容 GitHub Pages 子路徑（./data/*.json）與本機伺服器（../data/*.json），
 * 支援 iPhone / Android 加入主畫面後 100% 離線遊玩。
 */

const CACHE_NAME = 'gaji-spire-pwa-v2';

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
  './js/app.js'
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
      const assets = APP_SHELL_ASSETS.concat(DATA_FILES.map((f) => dataPrefix + f));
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

  // 頁面導覽優先走網路，離線自動回退至快取的 ./index.html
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

  // JSON 資料與 HTML 優先走網路以確保資料同步，離線時自動回退快取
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

  // 靜態資源採 Cache-First 並背景更新（Stale-While-Revalidate）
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
