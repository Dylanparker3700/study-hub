const CACHE='studyhub-static-v28-20261216-ranks-shop-graph01';
const STATIC=['./','./index.html','./style.css','./app.js','./scale-factors.js','./enhancements.js','./scale-factors-extra.js','./bank.json','./config.js','./favicon.svg','./manifest.webmanifest','./icon-192.png','./icon-512.png','./icon-180.png','./diagrams/ana.svg','./diagrams/chain.svg','./diagrams/chromosome.svg','./diagrams/meta.svg','./diagrams/pyramid.svg','./diagrams/population-level-off.svg'];
const urls=new Set(STATIC.map(x=>new URL(x,self.registration.scope).href));
self.addEventListener('install',e=>e.waitUntil(caches.open(CACHE).then(c=>c.addAll(STATIC)).then(()=>self.skipWaiting())));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith('studyhub-static-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{const req=e.request;if(req.method!=='GET'||!urls.has(req.url))return;e.respondWith(fetch(req).then(async r=>{if(r.ok){const c=await caches.open(CACHE);await c.put(req,r.clone())}return r}).catch(async()=>await caches.match(req)||Response.error()))});
