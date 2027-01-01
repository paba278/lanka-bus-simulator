// Makes build/pages from build/web: the game for GitHub Pages, packed and cut up because files there may have 100 MB at most.
// Usage: node tools/pages.mjs
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
const from = 'build/web', to = 'build/pages', PART = 7e6;
fs.rmSync(to, { recursive: true, force: true });
fs.mkdirSync(to + '/music', { recursive: true });
for (const f of fs.readdirSync(from)) if (!['index.pck', 'index.html'].includes(f)) fs.copyFileSync(path.join(from, f), path.join(to, f));
const pck = fs.readFileSync(from + '/index.pck'), gz = zlib.gzipSync(pck, { level: 9 }), parts = [];
for (let i = 0; i * PART < gz.length; i++) { parts.push(`game.${i}.bin`); fs.writeFileSync(`${to}/game.${i}.bin`, gz.subarray(i * PART, (i + 1) * PART)); }
const version = crypto.createHash('sha256').update(gz).digest('hex').slice(0, 12);
fs.writeFileSync(to + '/version.txt', version);
fs.writeFileSync(to + '/.nojekyll', '');
fs.copyFileSync('web/sw.js', to + '/sw.js');
const songs = fs.readdirSync('music').filter((f) => /\(original\)\.(mp3|m4a|ogg|wav)$/i.test(f));   // only our own songs are published
for (const f of songs) fs.copyFileSync('music/' + f, `${to}/music/${f}`);
fs.writeFileSync(to + '/music/index.html', JSON.stringify(songs));   // what the game gets when it asks for the folder

let page = fs.readFileSync(from + '/index.html', 'utf8');
const swap = (a, b) => { if (page.split(a).length !== 2) throw new Error('not found exactly once: ' + a); page = page.replace(a, () => b); };
swap("(async () => {\n  const missing", `// Threads need an isolated page: the service worker sees to that, after one reload.
async function isolate() {
  if (window.crossOriginIsolated || !navigator.serviceWorker) return;
  await navigator.serviceWorker.register('sw.js'); await navigator.serviceWorker.ready;
  if (sessionStorage.isolating) return;
  sessionStorage.isolating = 1; location.reload(); await new Promise(() => {});
}
// Several parts at once, each kept in the browser, so that a second visit or a broken connection does not start again.
async function unpack(tell) {
  const names = ${JSON.stringify(parts)}, packed = ${gz.length}, all = new Uint8Array(${pck.length}), have = names.map(() => 0);
  const name = 'lanka-${version}', box = await caches.open(name).catch(() => null);
  caches.keys().then((l) => l.forEach((k) => { if (k.startsWith('lanka-') && k !== name) caches.delete(k); })).catch(() => {});
  const count = () => tell(have.reduce((x, y) => x + y) / packed, packed);
  const get = async (i) => {
    const kept = await box?.match(names[i]).catch(() => null);
    if (kept) { const b = new Uint8Array(await kept.arrayBuffer()); have[i] = b.length; count(); return b; }
    for (let turn = 1; ; turn++) try {
      have[i] = 0;
      const r = await fetch(names[i] + '?${version}'); if (!r.ok) throw new Error(r.status);
      const bits = []; for (const s = r.body.getReader(); ;) { const { done, value } = await s.read(); if (done) break; bits.push(value); have[i] += value.length; count(); }
      const b = new Uint8Array(await new Blob(bits).arrayBuffer());
      if (b.length !== Math.min(${PART}, packed - i * ${PART})) throw new Error('cut short');
      box?.put(names[i], new Response(b)).catch(() => {});
      return b;
    } catch (e) {
      if (turn > 4) throw new Error('The game could not be downloaded. Check the connection and reload the page: what has arrived is kept.');
      await new Promise((r) => setTimeout(r, 1500 * turn));
    }
  };
  const jobs = names.map(() => { let ok, no; const p = new Promise((a, b) => { ok = a; no = b; }); p.catch(() => {}); return { p, ok, no }; });
  let next = 0; const worker = async () => { while (next < names.length) { const i = next++; await get(i).then(jobs[i].ok, jobs[i].no); } };
  for (let k = 0; k < 5; k++) worker();
  let i = 0, at = 0;
  const whole = new ReadableStream({ async pull(c) { if (i === jobs.length) c.close(); else { c.enqueue(await jobs[i].p); jobs[i++] = {}; } } }, { highWaterMark: 1 });
  for (let r = whole.pipeThrough(new DecompressionStream('gzip')).getReader(); ;) { const { done, value } = await r.read(); if (done) break; all.set(value, at); at += value.length; }
  if (at !== all.length) throw new Error('The download is incomplete. Reload the page to try again.');
  return all.buffer;
}
(async () => {
  await isolate();
  const missing`);
swap("config.onProgress = (now, all) => { if (all > 0) { part.files = now / all; update(); } };", '');
swap('engine.preloadFile(pack, pack)', 'unpack((k, size) => { part.files = Math.min(k, 0.999); part.size = size; update(); }).then((b) => { part.files = 1; update(); return engine.preloadFile(b, pack); })');
swap("fetch('index.pck', { method: 'HEAD', cache: 'no-store' }).then((r) => r.headers.get('etag'))", "fetch('version.txt', { cache: 'no-store' }).then((r) => (r.ok ? r.text() : null))");
swap("part.files < 1 ? 'Loading…'", "part.files < 1 ? `Downloading the game: ${Math.round(part.files * (part.size ?? 0) / 1e6)} of ${Math.round((part.size ?? 0) / 1e6)} MB. Next time it starts much faster.`");
swap(' url(loading.jpg) center / cover', '');
fs.writeFileSync(to + '/index.html', page);
console.log(version, parts.length, 'parts', gz.length, 'bytes');
