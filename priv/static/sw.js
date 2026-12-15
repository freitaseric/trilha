const CACHE = "trilha-v1";
const STATIC = ["/assets/", "/images/"];

self.addEventListener("install", () => {
	self.skipWaiting();
});

self.addEventListener("activate", (event) => {
	event.waitUntil(
		caches
			.keys()
			.then((keys) =>
				Promise.all(
					keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)),
				),
			),
	);
	self.clients.claim();
});

self.addEventListener("fetch", (event) => {
	if (self.location.hostname === "localhost") return;

	const req = event.request;
	const url = new URL(req.url);

	if (req.method !== "GET" || url.origin !== self.location.origin) return;
	if (!STATIC.some((p) => url.pathname.startsWith(p))) return;

	event.respondWith(
		caches.open(CACHE).then(async (cache) => {
			const cached = await cache.match(req);
			if (cached) return cached;

			const res = await fetch(req);
			if (res.ok) cache.put(req, res.clone());
			return res;
		}),
	);
});
