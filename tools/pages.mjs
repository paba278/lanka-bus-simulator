// Makes build/pages from build/web: the game for GitHub Pages, packed and cut up because files there may have 100 MB at most.
// Usage: node tools/pages.mjs
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
const from = 'build/web', to = 'build/pages', PART = 40e6;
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
async function unpack(tell) {
  const names = ${JSON.stringify(parts)}, packed = ${gz.length}, all = new Uint8Array(${pck.length}); let got = 0, at = 0, i = 0, reader;
  const whole = new ReadableStream({ async pull(c) {
    for (;;) {
      if (!reader) { if (i === names.length) { c.close(); return; } const r = await fetch(names[i++] + '?${version}'); if (!r.ok) throw new Error('The game could not be downloaded. Reload the page to try again.'); reader = r.body.getReader(); }
      const { done, value } = await reader.read();
      if (done) { reader = null; continue; }
      got += value.length; tell(got / packed); c.enqueue(value); return;
    }
  } });
  for (let r = whole.pipeThrough(new DecompressionStream('gzip')).getReader(); ;) { const { done, value } = await r.read(); if (done) break; all.set(value, at); at += value.length; }
  if (at !== all.length) throw new Error('The download is incomplete. Reload the page to try again.');
  return all.buffer;
}
(async () => {
  await isolate();
  const missing`);
swap("config.onProgress = (now, all) => { if (all > 0) { part.files = now / all; update(); } };", '');
swap('engine.preloadFile(pack, pack)', 'unpack((k) => { part.files = k; update(); }).then((b) => engine.preloadFile(b, pack))');
swap("fetch('index.pck', { method: 'HEAD', cache: 'no-store' }).then((r) => r.headers.get('etag'))", "fetch('version.txt', { cache: 'no-store' }).then((r) => (r.ok ? r.text() : null))");
fs.writeFileSync(to + '/index.html', page);
console.log(version, parts.length, 'parts', gz.length, 'bytes');
