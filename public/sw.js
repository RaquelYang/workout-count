const CACHE_NAME = "rest-countdown-shell-v6";
const BASE_PATH = new URL("./", self.location).pathname.replace(/\/$/, "");
const withBasePath = (path) => `${BASE_PATH}${path}`;
const APP_SHELL = [withBasePath("/"), withBasePath("/manifest.webmanifest"), withBasePath("/icon.svg")];

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(APP_SHELL)));
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key)))),
  );
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  if (event.request.method !== "GET") return;
  event.respondWith(
    caches.match(event.request).then((cached) => cached || fetch(event.request).then((response) => {
      if (event.request.url.startsWith(self.location.origin)) {
        const copy = response.clone();
        void caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
      }
      return response;
    }).catch(() => caches.match(withBasePath("/")))),
  );
});
