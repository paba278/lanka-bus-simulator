// Cuts triangles from meshes with meshoptimizer. node simplify.mjs JOBFILE   jobs: [{pos,idx,out,target,error,weld}] (raw float32 / uint32 files)
import fs from 'fs'; import { pathToFileURL } from 'url';
const { MeshoptSimplifier: S } = await import(pathToFileURL(process.env.MESHOPT || 'D:/IOT/sri-lanka-bus-simulator/node_modules/meshoptimizer/index.js')); await S.ready;
const f = p => { const b = fs.readFileSync(p); return b.buffer.slice(b.byteOffset, b.byteOffset + b.length); };
for (const j of JSON.parse(fs.readFileSync(process.argv[2]))) {
  const P = new Float32Array(f(j.pos)); let I = new Uint32Array(f(j.idx)); const n = 3 * Math.max(1, Math.floor(Math.min(j.target, I.length / 3)));
  let e = 0; if (n < I.length) { [I, e] = S.simplify(I, P, 3, n, j.error, ['LockBorder'].slice(j.lock ? 0 : 1)); if (I.length > n * 1.6) [I, e] = S.simplifySloppy(I, P, 3, null, n, 1); }
  fs.writeFileSync(j.out, Buffer.from(I.buffer, I.byteOffset, I.byteLength)); console.log(j.out.split(/[\\/]/).pop(), I.length / 3, e.toFixed(4)); }
