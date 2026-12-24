// Deja usar la web sin conexión: primero la red y, si falla o tarda demasiado,
// lo último que se guardó.
const CACHE = 'mi-plata';
const ESPERA_MS = 4000;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

// La página manda lo que ya cargó en la primera visita.
self.addEventListener('message', (e) => {
  e.waitUntil(caches.open(CACHE).then((cache) =>
    Promise.all(e.data.map((url) => cache.add(url).catch(() => {})))));
});

self.addEventListener('fetch', (e) => {
  const { request } = e;
  if (request.method !== 'GET' || !request.url.startsWith(self.location.origin)) {
    return;
  }
  const red = fetch(request).then(async (respuesta) => {
    if (respuesta.status === 200) {
      const cache = await caches.open(CACHE);
      await cache.put(request, respuesta.clone());
    }
    return respuesta;
  });
  const guardado = () => caches.match(request, { ignoreSearch: true });
  e.respondWith(new Promise((resolve, reject) => {
    const reloj = setTimeout(async () => {
      const copia = await guardado();
      if (copia) resolve(copia);
    }, ESPERA_MS);
    red.then(resolve, async (error) => {
      const copia = await guardado();
      copia ? resolve(copia) : reject(error);
    }).finally(() => clearTimeout(reloj));
  }));
  e.waitUntil(red.catch(() => {}));
});

// Al tocar un aviso se abre la app, o se trae al frente si ya estaba.
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window' }).then((abiertas) =>
    abiertas.length ? abiertas[0].focus() : self.clients.openWindow('./')));
});
