// Keeps the whole app on the phone, so it opens without internet.
// tool/build_web.py fills in each file's fingerprint. A new version is
// downloaded in the background and used the next time the app is opened.
const FILES = __FILES__;
const PREFIX = 'omnicalc-app-';
const CACHE = PREFIX + Object.values(FILES).join('').split('')
  .reduce((h, c) => (Math.imul(h, 31) + c.charCodeAt(0)) >>> 0, 7).toString(16);
const here = (path) => new URL(path, self.registration.scope).href;

self.addEventListener('install', (event) => event.waitUntil((async () => {
  const cache = await caches.open(CACHE);
  const old = [];
  for (const name of await caches.keys()) {
    if (name.startsWith(PREFIX) && name !== CACHE) old.push(await caches.open(name));
  }
  await Promise.all(Object.entries(FILES).map(async ([path, mark]) => {
    // Unchanged files are copied instead of downloaded again.
    const key = here(path) + '?v=' + mark;
    for (const c of old) {
      const same = await c.match(key);
      if (same) return cache.put(key, same);
    }
    const reply = await fetch(here(path), { cache: 'no-cache' });
    if (!reply.ok) throw new Error(path);
    await cache.put(key, reply);
  }));
})()));

self.addEventListener('activate', (event) => event.waitUntil((async () => {
  for (const name of await caches.keys()) {
    if (name.startsWith(PREFIX) && name !== CACHE) await caches.delete(name);
  }
  await self.clients.claim();
})()));

self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);
  // Exchange rates and other sites go straight to the internet.
  if (event.request.method !== 'GET' || !url.href.startsWith(self.registration.scope)) return;
  let path = decodeURI(url.href.slice(self.registration.scope.length)).replace(/[?#].*$/, '');
  if (event.request.mode === 'navigate') path = 'index.html';
  const mark = FILES[path];
  if (!mark) return;
  event.respondWith((async () =>
    (await (await caches.open(CACHE)).match(here(path) + '?v=' + mark)) || fetch(event.request))());
});
