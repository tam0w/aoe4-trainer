// Start both downloads during HTML parsing. Godot consumes these same responses.
// The engine and the project change independently across releases.
window.practiceAsset = (() => {
    'use strict';
    const hashes = /*HASHES*/;
    const pending = new Map();
    const storage = (async () => {
        try { return await caches.open('aoe4-practice-assets-v1'); }
        catch { return null; } // Disabled storage or a non-secure origin.
    })();

    async function remember(cache, key, expected, copy) {
        try {
            // A deployment can change files between fetching HTML and downloading
            // the engine. Never save a different release under the expected key.
            const bytes = await copy.arrayBuffer();
            const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
            if (Array.from(digest, b => b.toString(16).padStart(2,'0')).join('') !== expected) return;
            const headers = {'Content-Type':copy.headers.get('Content-Type')};
            await cache.put(key, new Response(bytes, {headers}));
            for (const req of await cache.keys()) {
                if (req.url !== key.href && req.url.split('?')[0] === key.href.split('?')[0]) {
                    await cache.delete(req);
                }
            }
        } catch { /* A full cache must not interrupt play. */ }
    }

    async function load(file) {
        const cache = await storage;
        const key = new URL(file, document.baseURI);
        key.searchParams.set('sha256', hashes[file]);
        if (cache) {
            try {
                const hit = await cache.match(key);
                if (hit) return hit;
            } catch { /* Fall back to the HTTP cache. */ }
        }
        const response = await fetch(file);
        if (cache && response.ok) void remember(cache, key, hashes[file], response.clone());
        return response;
    }

    for (const file of Object.keys(hashes)) {
        const request = load(file);
        request.catch(() => {}); // Godot may start after the first attempt fails.
        pending.set(file, request);
    }
    return file => {
        const request = pending.get(file);
        pending.delete(file);
        return request || fetch(file); // Godot retries and optional files.
    };
})();
