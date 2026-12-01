// Ağdan geçirir; önbelleğe almaz, böylece her açılışta en güncel sürüm gelir.
self.addEventListener('install', e => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', e => {});
