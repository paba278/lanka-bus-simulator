// Serves the browser version of the game. Usage: node serve.mjs [port] [folder]
import http from 'node:http';
import { createReadStream, readdirSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const port = Number(process.argv[2] ?? 5378);
const root = path.resolve(process.argv[3] ?? path.join(path.dirname(fileURLToPath(import.meta.url)), 'build', 'web'));
const music = path.join(path.dirname(fileURLToPath(import.meta.url)), 'music'); // songs for the bus radio
const types = { '.mp3': 'audio/mpeg', '.m4a': 'audio/mp4', '.ogg': 'audio/ogg', '.wav': 'audio/wav', '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.ico': 'image/x-icon', '.json': 'application/json' };

const server = http.createServer((req, res) => {
  // The engine uses threads, which browsers only allow on isolated pages.
  res.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
  res.setHeader('Cross-Origin-Embedder-Policy', 'require-corp');
  res.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
  let name;
  try { name = decodeURIComponent(new URL(req.url, 'http://localhost').pathname); } catch { res.writeHead(400).end(); return; }
  if (name === '/music/') {
    let songs = [];
    try { songs = readdirSync(music).filter((f) => /\.(mp3|m4a|ogg|wav)$/i.test(f)); } catch { /* no folder: no songs */ }
    res.setHeader('Cache-Control', 'no-cache');
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' }).end(JSON.stringify(songs));
    return;
  }
  const song = name.startsWith('/music/'), home = song ? music : root;
  const file = song ? path.join(music, name.slice(7)) : path.join(root, name.endsWith('/') ? name + 'index.html' : name);
  let st;
  try { st = statSync(file); } catch { /* handled below */ }
  if (!file.startsWith(home + path.sep) || !st?.isFile()) { res.writeHead(404).end('Not found'); return; }
  const tag = `"${st.size.toString(36)}-${Math.round(st.mtimeMs).toString(36)}"`;
  res.setHeader('ETag', tag);
  res.setHeader('Cache-Control', 'no-cache'); // always check, so a rebuilt game shows up on reload
  if (req.headers['if-none-match'] === tag) { res.writeHead(304).end(); return; }
  res.writeHead(200, { 'Content-Type': types[path.extname(file).toLowerCase()] ?? 'application/octet-stream', 'Content-Length': st.size });
  if (req.method === 'HEAD') res.end();
  else createReadStream(file).on('error', () => res.destroy()).pipe(res);
});
server.on('error', (e) => { console.error(e.code === 'EADDRINUSE' ? `Port ${port} is already in use.` : e.message); process.exit(1); });
server.listen(port, 'localhost', () => console.log(`Lanka Bus Simulator: http://localhost:${port}`));
