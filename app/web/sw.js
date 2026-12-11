// Capybara Tower web service worker.
// Everything is fetched network-first (past the browser's HTTP cache), so a new release
// shows up on the next normal load. The cache is only the offline fallback.
// The deploy workflow stamps BUILD with the commit, so each release also tells open
// copies of the game to offer a one-tap refresh.
const BUILD = '__BUILD__';
const CACHE = 'capytower-' + BUILD;

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE)
    .then(c => c.addAll(['./', './flutter_bootstrap.js', './main.dart.js', './manifest.json'].map(u => new Request(u, {cache: 'reload'}))))
    .catch(() => {})
    .then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys()
    .then(keys => Promise.all(keys.filter(k => k.startsWith('capytower') && k !== CACHE).map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== self.location.origin) return;
  e.respondWith((async () => {
    const c = await caches.open(CACHE);
    try {
      const r = await fetch(req, {cache: 'no-cache'});
      if (r && r.ok) c.put(req, r.clone());
      return r;
    } catch (err) {
      const hit = await c.match(req, {ignoreSearch: true});
      if (hit) return hit;
      if (req.mode === 'navigate') return (await c.match('./')) || Response.error();
      return Response.error();
    }
  })());
});
