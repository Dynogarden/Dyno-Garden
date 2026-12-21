// Funky Dino World's service worker: what lets the game be installed as an
// app. It never keeps a copy of the game (the newest build always comes
// from the server); it only shows offline.html when the game can't be
// reached, instead of the browser's own error page.
const OFFLINE = 'offline.html';
const CACHE = 'fdw-offline-v1';

self.addEventListener('install', (event) => {
	event.waitUntil(caches.open(CACHE).then((cache) => cache.add(OFFLINE)));
	self.skipWaiting();
});

self.addEventListener('activate', (event) => {
	event.waitUntil(self.clients.claim());
});

self.addEventListener('fetch', (event) => {
	if (event.request.mode !== 'navigate') {
		return;   // everything else goes to the server as usual
	}
	event.respondWith(fetch(event.request).catch(() => caches.match(OFFLINE)));
});
