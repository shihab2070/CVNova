// CVNova service worker — fast repeat visits on slow Android phones.
// A page the visitor already opened is shown at once from the cache, then
// refreshed in the background. That removes the "old page stays on screen"
// wait that a network-first page load leaves on a slow phone.
// CSS, JS and icons are served from cache and refreshed in the background.
// Bump CACHE when you deploy, so every phone drops the old pages.
const CACHE = 'cvnova-v59';
// Change this when css/phone.css changes: the new file then loads at once,
// even when the CDN still holds the old copy under the plain URL.
const PHONE_CSS = 'css/phone.css?v=54';
// Same reason for the injected scripts: a versioned URL skips the CDN cache.
const ASSET_V = '?v=55';
const CORE = [
    './',
    'manifest.json',
    'css/styles.css',
    'css/performance.css',
    'css/professional.css',
    'css/home-gallery-pro.css',
    'css/phone.css',
    'css/phone-tools.css',
    'css/page-fast.css',
    'css/sidebar.css',
    'css/access.css',
    'js/main.js',
    'js/polish.js'
];

self.addEventListener('install', (e) => {
    e.waitUntil(
        caches.open(CACHE).then((cache) =>
            Promise.all(CORE.map((url) => cache.add(url).catch(() => {})))
        ).then(() => self.skipWaiting())
    );
});

self.addEventListener('activate', (e) => {
    e.waitUntil(
        caches.keys()
            .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
            .then(() => self.clients.claim())
    );
});

// Add the site-wide scripts and styles to a page, then return the new response.
async function addSiteFiles(res, url) {
    const type = res.headers.get('content-type') || '';
    if (!type.includes('text/html')) return res;

    let html = await res.clone().text();
    // Skip drawing off-screen blocks: lighter pages on phones.
    if (!html.includes('css/page-fast.css')) {
        html = html.replace('</head>', '<link rel="stylesheet" href="css/page-fast.css"></head>');
    }
    // Shared professional UI layer (including builder pages without main.js).
    if (!html.includes('css/professional.css')) {
        html = html.replace('</head>', '<link rel="stylesheet" href="css/professional.css"></head>');
    }
    // Phone app shell: the page fits every phone size.
    if (!html.includes('css/phone.css')) {
        html = html.replace('</head>', '<link rel="stylesheet" href="' + PHONE_CSS + '"></head>');
    }
    // Phone view of the builders: no note cards, bigger colour and style tools.
    if (!html.includes('css/phone-tools.css')) {
        html = html.replace('</head>', '<link rel="stylesheet" href="css/phone-tools.css' + ASSET_V + '"></head>');
    }
    // App-style shortcut tiles on the landing page (phones only).
    if (!html.includes('js/app-home.js')) {
        html = html.replace('</body>', '<script src="js/app-home.js' + ASSET_V + '" defer></script></body>');
    }
    // One page part at a time on the marketing pages.
    if (!html.includes('js/marketing-tabs.js')) {
        html = html.replace('</body>', '<script src="js/marketing-tabs.js' + ASSET_V + '" defer></script></body>');
    }
    return new Response(html, {
        status: res.status,
        statusText: res.statusText,
        headers: res.headers
    });
}

self.addEventListener('fetch', (e) => {
    const req = e.request;
    const url = new URL(req.url);
    if (req.method !== 'GET' || url.origin !== self.location.origin) return;

    if (req.mode === 'navigate') {
        e.respondWith((async () => {
            const cached = await caches.match(req);
            const network = fetch(req).then(async response => {
                if (response && response.ok) {
                    const cache = await caches.open(CACHE);
                    cache.put(req, response.clone());
                }
                return addSiteFiles(response, url);
            });
            if (cached) {
                e.waitUntil(network.catch(() => {}));
                return cached;
            }
            try { return await network; }
            catch { return new Response('You are offline. Please reconnect and try again.', { status: 503, headers: { 'Content-Type': 'text/plain' } }); }
        })());
        return;
    }

    e.respondWith((async () => {
        const cached = await caches.match(req);
        const network = fetch(req).then(async response => {
            if (response && response.ok) {
                const cache = await caches.open(CACHE);
                cache.put(req, response.clone());
            }
            return response;
        });
        if (cached) {
            e.waitUntil(network.catch(() => {}));
            return cached;
        }
        return network;
    })());
});
