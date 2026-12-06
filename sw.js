// BÖL parçala: çevrimdışı oynama.
// Oyun sayfası önce internetten istenir (güncellemeler hemen gelsin), yoksa kayıtlı kopya açılır.
// Simgeler ve yazı tipleri kayıttan verilir.
const CACHE = 'bol-parcala-v1';
const SHELL = ['/', '/web/manifest.webmanifest', '/web/icon-192.png', '/web/icon-512.png', '/web/apple-touch-icon.png'];

self.addEventListener('install', event => {
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', event => {
  event.waitUntil(caches.keys()
    .then(keys => Promise.all(keys.filter(key => key !== CACHE).map(key => caches.delete(key))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  const fonts = url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com';
  if (url.origin !== location.origin && !fonts) return;

  if (request.mode === 'navigate') {
    event.respondWith(fetch(request)
      .then(response => {
        const copy = response.clone();
        caches.open(CACHE).then(cache => cache.put('/', copy));
        return response;
      })
      .catch(() => caches.match('/')));
    return;
  }

  event.respondWith(caches.match(request).then(hit => hit || fetch(request).then(response => {
    if (response.ok || response.type === 'opaque') {
      const copy = response.clone();
      caches.open(CACHE).then(cache => cache.put(request, copy));
    }
    return response;
  })));
});
