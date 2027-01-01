// Draws the 16 shop fronts: each one an open room behind its sign, filled with what that shop sells.
// Every cell is 512 x 512: the sign on top (150 high), the shop below it (16..496 across, 160..512 down).
const L = 16, R = 496, T = 160, B = 512, bl = 104, br = 408, bt = 206, bb = 420;       // the opening, and the back wall seen through it
const hsl = (h, s, l, a = 1) => `hsla(${h},${s * .84}%,${l}%,${a})`;
const ramp = (g, x0, y0, x1, y1, ...c) => { const q = g.createLinearGradient(x0, y0, x1, y1); c.forEach((k, i) => q.addColorStop(i / (c.length - 1), k)); return q; };
const poly = (g, f, ...p) => { g.fillStyle = f; g.beginPath(); p.forEach(([x, y], i) => i ? g.lineTo(x, y) : g.moveTo(x, y)); g.closePath(); g.fill(); };
const dot = (g, x, y, rx, ry, f) => { g.fillStyle = f; g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, 7); g.fill(); };
// Something round, lit from above left.
const ball = (g, x, y, a, h, s, l) => { const q = g.createRadialGradient(x - a * .35, y - a * .4, a * .1, x, y, a); q.addColorStop(0, hsl(h, s, Math.min(92, l + 24))); q.addColorStop(.55, hsl(h, s, l)); q.addColorStop(1, hsl(h, s, l * .45)); dot(g, x, y, a, a * .94, q); };
const can = (g, x, y, w, h, hue, s, l) => { g.fillStyle = ramp(g, x, 0, x + w, 0, hsl(hue, s, l * .55), hsl(hue, s, l * 1.25), hsl(hue, s, l), hsl(hue, s, l * .45)); g.fillRect(x, y - h, w, h); };
const pack = (g, x, y, w, h, hue, s, l, r) => { g.fillStyle = ramp(g, x, y - h, x + w, y, hsl(hue, s, l * 1.15), hsl(hue, s, l * .7)); g.fillRect(x, y - h, w, h); g.fillStyle = hsl((hue + 40 + r() * 80) % 360, 60, 78, .85); g.fillRect(x + w * .14, y - h * (.72 - r() * .2), w * .72, h * .26); g.fillStyle = 'rgba(0,0,0,.35)'; g.fillRect(x + w - 1.2, y - h, 1.2, h); };

function room(g, wall, side, floor, ceil = '#cfc9bb', lamps = 2) {
  g.fillStyle = ramp(g, 0, bt, 0, bb, wall[0], wall[1]); g.fillRect(bl, bt, br - bl, bb - bt);
  poly(g, ramp(g, L, 0, bl, 0, side[1], side[0]), [L, T], [bl, bt], [bl, bb], [L, B]); poly(g, ramp(g, br, 0, R, 0, side[0], side[1]), [R, T], [br, bt], [br, bb], [R, B]);
  poly(g, ramp(g, 0, T, 0, bt, '#6e6a60', ceil), [L, T], [R, T], [br, bt], [bl, bt]);
  poly(g, ramp(g, 0, bb, 0, B, floor[1], floor[0]), [bl, bb], [br, bb], [R, B], [L, B]);
  g.strokeStyle = 'rgba(0,0,0,.16)'; g.lineWidth = 1.5;
  for (let k = 0; k <= 8; k++) { g.beginPath(); g.moveTo(bl + (br - bl) * k / 8, bb); g.lineTo(L + (R - L) * k / 8, B); g.stroke(); }
  for (let k = 1; k < 5; k++) { const t = (k / 5) ** 1.5, y = bb + (B - bb) * t; g.beginPath(); g.moveTo(bl + (L - bl) * t, y); g.lineTo(br + (R - br) * t, y); g.stroke(); }
  for (let k = 0; k < lamps; k++) { const x = 256 + (k - (lamps - 1) / 2) * 150; g.shadowColor = '#fffbe0'; g.shadowBlur = 26; poly(g, '#fffef2', [x - 44, 180], [x + 44, 180], [x + 40, 186], [x - 40, 186]); g.shadowBlur = 0; }
  g.shadowColor = 'transparent';
}
const shade = (g) => { g.fillStyle = ramp(g, 0, T, 0, T + 34, 'rgba(0,0,0,.6)', 'rgba(0,0,0,0)'); g.fillRect(L, T, R - L, 34); g.fillStyle = ramp(g, L, 0, L + 26, 0, 'rgba(0,0,0,.45)', 'rgba(0,0,0,0)'); g.fillRect(L, T, 26, B - T); g.fillStyle = ramp(g, R - 26, 0, R, 0, 'rgba(0,0,0,0)', 'rgba(0,0,0,.45)'); g.fillRect(R - 26, T, 26, B - T); };
// Shelves along the back wall and up both side walls. item(x, y, room above, scale) draws one thing and gives its width.
function shelves(g, rows, wood, item, sides = true) {
  const gap = (bb - 34 - bt - 14) / rows;
  for (let s = 1; s <= rows; s++) {
    const y = bt + 12 + s * gap; g.fillStyle = 'rgba(0,0,0,.30)'; g.fillRect(bl + 4, y - gap + 5, br - bl - 8, gap - 5);
    for (let x = bl + 8; x < br - 14;) x += item(x, y, gap - 8, 1) + 1.5;
    g.fillStyle = wood; g.fillRect(bl + 2, y, br - bl - 4, 4.5); g.fillStyle = 'rgba(255,255,255,.22)'; g.fillRect(bl + 2, y, br - bl - 4, 1.2);
    if (sides) for (const m of [0, 1]) {      // the side walls, drawn squeezed so they run away from the viewer
      g.save(); g.beginPath(); m ? (g.moveTo(R, T), g.lineTo(br, bt), g.lineTo(br, bb), g.lineTo(R, B)) : (g.moveTo(L, T), g.lineTo(bl, bt), g.lineTo(bl, bb), g.lineTo(L, B)); g.clip();
      for (let k = 0; k < 9; k++) { const t = 1 - (k / 9) ** .8, z = 1 + t * .62, x = m ? br + (R - br) * t : bl + (L - bl) * t, yy = 304 + (y - 304) * (1 + t * .5); g.save(); g.translate(x - (m ? 11 : 0) * z * .5, yy); g.scale(.5 * z, z); item(0, 0, gap - 8, 1); g.restore(); }
      g.strokeStyle = wood; g.lineWidth = 5; g.beginPath(); g.moveTo(m ? br : bl, y + 2); g.lineTo(m ? R : L, 304 + (y - 304) * 1.5 + 3); g.stroke(); g.restore();
    }
  }
}
function counter(g, x0, x1, y0, front, top, glass, fill) {
  g.fillStyle = 'rgba(0,0,0,.4)'; g.fillRect(x0 + 4, B - 12, x1 - x0, 12);
  g.fillStyle = front; g.fillRect(x0, y0, x1 - x0, B - y0 - 5);
  if (glass) { g.fillStyle = '#e9e2cd'; g.fillRect(x0 + 5, y0 + 8, x1 - x0 - 10, glass); g.save(); g.beginPath(); g.rect(x0 + 5, y0 + 8, x1 - x0 - 10, glass); g.clip(); fill(x0 + 8, y0 + 8 + glass, x1 - x0 - 16, glass); g.restore(); g.fillStyle = ramp(g, x0, y0, x1, y0 + glass, 'rgba(255,255,255,.38)', 'rgba(255,255,255,.04)', 'rgba(255,255,255,.18)', 'rgba(255,255,255,.02)'); g.fillRect(x0 + 5, y0 + 8, x1 - x0 - 10, glass); g.strokeStyle = '#8d9296'; g.lineWidth = 2.5; g.strokeRect(x0 + 5, y0 + 8, x1 - x0 - 10, glass); }
  g.fillStyle = top; g.fillRect(x0 - 5, y0 - 5, x1 - x0 + 10, 10); g.fillStyle = 'rgba(255,255,255,.35)'; g.fillRect(x0 - 5, y0 - 5, x1 - x0 + 10, 2);
}
const keeper = (g, x, y, shirt, hair = '#17110d') => { dot(g, x, y - 66, 11, 14, '#7a4f33'); dot(g, x, y - 74, 12, 9, hair); g.fillStyle = ramp(g, x - 24, 0, x + 24, 0, shirt, shirt); g.beginPath(); g.moveTo(x - 24, y); g.quadraticCurveTo(x - 26, y - 46, x - 9, y - 51); g.lineTo(x + 9, y - 51); g.quadraticCurveTo(x + 26, y - 46, x + 24, y); g.fill(); g.fillStyle = 'rgba(0,0,0,.18)'; g.fillRect(x + 6, y - 46, 17, 46); };
const bananas = (g, x, y, r, green) => { g.strokeStyle = '#4a3a20'; g.lineWidth = 2; g.beginPath(); g.moveTo(x, T); g.lineTo(x, y); g.stroke(); for (let k = 0; k < 5; k++) for (let j = -4; j <= 4; j++) { g.save(); g.translate(x + j * 5.2, y + k * 13); g.rotate(-j * .13); g.fillStyle = green ? hsl(78 + r() * 12, 55, 34 + r() * 14) : hsl(48 + r() * 6, 85, 46 + r() * 14); g.beginPath(); g.ellipse(0, 5, 3.4, 10, 0, 0, 7); g.fill(); g.restore(); } };
const sack = (g, x, y, w, h, top, l = 62) => { g.fillStyle = ramp(g, x, 0, x + w, 0, hsl(36, 28, l * .6), hsl(36, 30, l), hsl(36, 26, l * .5)); g.beginPath(); g.moveTo(x + 3, y); g.quadraticCurveTo(x - 5, y - h * .5, x + 3, y - h); g.lineTo(x + w - 3, y - h); g.quadraticCurveTo(x + w + 5, y - h * .5, x + w - 3, y); g.fill(); dot(g, x + w / 2, y - h, w / 2 - 1, h * .16, hsl(36, 26, l * .8)); dot(g, x + w / 2, y - h - 1, w / 2 - 5, h * .12, top); };
const strips = (g, r, x0, x1, n) => { for (let i = 0; i < n; i++) { const x = x0 + (x1 - x0) * (i + .5) / n, h = r() * 360; for (let k = 0; k < 4; k++) pack(g, x - 8, T + 34 + k * 21, 16, 19, h, 75, 48, r); } };
const mannequin = (g, x, y, h, s, l, gold, r) => {        // a saree on a stand
  g.fillStyle = ramp(g, x - 26, 0, x + 26, 0, hsl(h, s, l * .55), hsl(h, s, l * 1.2), hsl(h, s, l * .6)); g.beginPath(); g.moveTo(x - 13, y - 176); g.quadraticCurveTo(x - 21, y - 128, x - 13, y - 108); g.lineTo(x - 31, y); g.lineTo(x + 31, y); g.lineTo(x + 14, y - 108); g.quadraticCurveTo(x + 21, y - 130, x + 13, y - 176); g.fill();
  g.strokeStyle = gold; g.lineWidth = 6; g.beginPath(); g.moveTo(x - 14, y - 172); g.quadraticCurveTo(x + 10, y - 128, x + 24, y - 60); g.stroke(); g.lineWidth = 5; g.beginPath(); g.moveTo(x - 30, y - 5); g.lineTo(x + 30, y - 5); g.stroke();
  g.strokeStyle = 'rgba(0,0,0,.22)'; g.lineWidth = 2; for (let k = -3; k < 4; k++) { g.beginPath(); g.moveTo(x + k * 4, y - 100); g.lineTo(x + k * 9, y - 8); g.stroke(); }
  dot(g, x, y - 196, 9, 12, '#c9a383'); g.fillStyle = '#c9a383'; g.fillRect(x - 4, y - 186, 8, 12); };

const KINDS = [
  (g, r) => {          // Saman Stores: groceries
    room(g, ['#d9caa0', '#a08a5c'], ['#8f7b52', '#4a3d26'], ['#8c7f6c', '#6b604f']); shelves(g, 4, '#7d5a34', (x, y, h) => { const w = 9 + r() * 12; r() < .45 ? can(g, x, y, w, h * (.6 + r() * .3), r() * 360, 62, 42) : pack(g, x, y, w, h * (.62 + r() * .36), r() * 360, 66, 44, r); return w; });
    keeper(g, 330, 440, '#e8e4da'); counter(g, 190, 420, 432, '#6b4a2a', '#c9a878', 0); for (let k = 0; k < 6; k++) { can(g, 200 + k * 25, 427, 19, 30, 24 + k * 14, 60, 48); g.fillStyle = '#b3261e'; g.fillRect(200 + k * 25, 393, 19, 6); }
    sack(g, 30, 508, 62, 78, '#f3eedd'); sack(g, 98, 510, 60, 66, '#b5651d'); sack(g, 430, 510, 58, 74, '#e6d9b0'); bananas(g, 66, 196, r, false); bananas(g, 122, 188, r, true); strips(g, r, 330, 480, 5); },
  (g, r) => {          // Perera Bakery
    room(g, ['#f3dfae', '#c79f5d'], ['#c09a5c', '#6d4c25'], ['#b8a183', '#8d775a'], '#e8dcc0'); shelves(g, 4, '#a8723a', (x, y, h) => { const w = 20 + r() * 10; g.fillStyle = ramp(g, 0, y - h * .62, 0, y, '#e2a552', '#b06c26', '#7c4416'); g.beginPath(); g.ellipse(x + w / 2, y - h * .3, w / 2, h * .34, 0, 0, 7); g.fill(); g.strokeStyle = 'rgba(255,228,170,.55)'; g.lineWidth = 1.6; for (let k = 0; k < 3; k++) { g.beginPath(); g.moveTo(x + w * (.25 + k * .22), y - h * .52); g.lineTo(x + w * (.34 + k * .22), y - h * .28); g.stroke(); } return w; });
    keeper(g, 180, 418, '#fdfdfb', '#f5f5f2'); counter(g, 40, 472, 396, '#7b4e25', '#e2c9a0', 78, (x, y, w, h) => { for (let s = 0; s < 2; s++) { const yy = y - s * 38 - 2; for (let k = 0; k < 17; k++) { const cx = x + 12 + k * 25; [() => ball(g, cx, yy - 10, 11, 32, 70, 48), () => { can(g, cx - 9, yy - 1, 18, 17, 345, 60, 62); dot(g, cx, yy - 19, 9, 5, '#fff6f2'); dot(g, cx, yy - 24, 3, 3, '#c4162a'); }, () => pack(g, cx - 10, yy - 1, 20, 14, 28, 70, 46, r), () => ball(g, cx, yy - 9, 10, 40, 75, 58)][(k >> 2) % 4](); } g.fillStyle = 'rgba(140,150,155,.8)'; g.fillRect(x - 5, yy, w + 10, 2.5); } });
    for (let k = 0; k < 3; k++) { can(g, 330 + k * 34, 391, 28, 20, 30 + k * 150, 45, 74); dot(g, 344 + k * 34, 371, 14, 4, '#fff'); } },
  (g, r) => {          // Nimal Textiles
    room(g, ['#efe7da', '#b7ab98'], ['#a89d8c', '#5c5348'], ['#a79a86', '#7d725f']); shelves(g, 5, '#8a6a44', (x, y, h) => { const w = 26 + r() * 8; for (let k = 0; k < 4; k++) { g.fillStyle = hsl(r() * 360, 62, 40 + r() * 26); g.fillRect(x, y - (k + 1) * h * .22, w, h * .2); g.fillStyle = 'rgba(255,255,255,.18)'; g.fillRect(x, y - (k + 1) * h * .22, w, 1.5); } return w; });
    for (let k = 0; k < 13; k++) { const x = 180 + k * 17, h = 74 + r() * 26; can(g, x, 508, 14, h, r() * 360, 65, 44); dot(g, x + 7, 508 - h, 7, 2.6, '#e9e2d2'); }
    keeper(g, 300, 428, '#3a6ea5'); mannequin(g, 66, 506, 330, 70, 45, '#e8c15a', r); mannequin(g, 132, 508, 196, 75, 34, '#e8c15a', r); mannequin(g, 446, 506, 18, 82, 48, '#f3dc8a', r); },
  (g, r, F) => {       // Lanka Hotel: rice and curry
    room(g, ['#e9f0e4', '#a9b89f'], ['#93a58c', '#4b5947'], ['#a8573f', '#7c3c2a'], '#dfe5d8'); g.strokeStyle = 'rgba(70,95,70,.25)'; g.lineWidth = 1; for (let y = bt + 100; y < bb; y += 14) { g.beginPath(); g.moveTo(bl, y); g.lineTo(br, y); g.stroke(); }
    g.fillStyle = '#17301f'; g.fillRect(132, 222, 150, 76); g.fillStyle = '#f4efd8'; g.textAlign = 'left'; g.font = `bold 15px ${F}`; ['බත් සහ කරි  350', 'කොත්තු  450', 'ආප්ප  40', 'තේ  60'].forEach((t, k) => g.fillText(t, 142, 240 + k * 17)); g.textAlign = 'center';
    for (const [x, c] of [[312, '#b3202a'], [352, '#1f5b8f']]) { g.fillStyle = c; g.fillRect(x, 226, 32, 44); g.fillStyle = 'rgba(255,255,255,.75)'; g.fillRect(x + 4, 232, 24, 8); }
    for (const [x, y, z] of [[180, 440, .8], [330, 446, .86]]) { g.fillStyle = '#2f6b45'; g.fillRect(x - 46 * z, y - 40 * z, 92 * z, 8 * z); g.fillStyle = '#6b6f70'; g.fillRect(x - 38 * z, y - 32 * z, 4, 34 * z); g.fillRect(x + 34 * z, y - 32 * z, 4, 34 * z); keeper(g, x - 24 * z, y - 38 * z, hsl(r() * 360, 40, 50)); dot(g, x + 14 * z, y - 43 * z, 13, 4, '#f7f4ea'); }
    counter(g, 36, 238, 404, '#8c2f22', '#d8d3c4', 74, (x, y, w) => { for (let s = 0; s < 2; s++) for (let k = 0; k < 8; k++) { const cx = x + 12 + k * 25, yy = y - s * 36 - 6; [() => ball(g, cx, yy - 7, 10, 28, 72, 44), () => pack(g, cx - 10, yy, 20, 12, 36, 78, 52, r), () => { can(g, cx - 11, yy, 22, 10, 210, 5, 66); dot(g, cx, yy - 10, 10, 4, hsl(20 + r() * 40, 80, 40)); }][(k + s) % 3](); } });
    for (let k = 0; k < 3; k++) { can(g, 300 + k * 60, 508, 48, 44, 215, 8, 62 - k * 6); dot(g, 324 + k * 60, 464, 24, 7, '#8b9094'); dot(g, 324 + k * 60, 463, 19, 5, ['#f3efe2', '#b9651a', '#c0341a'][k]); } bananas(g, 460, 190, r, false); },
  (g, r) => {          // City Pharmacy
    room(g, ['#fbfdfe', '#cfdde4'], ['#c2d3dc', '#7a909c'], ['#dfe6e8', '#b6c2c7'], '#f4f8fa', 3); shelves(g, 6, '#e9eff2', (x, y, h) => { const w = 7 + r() * 11, t = r(); t < .55 ? pack(g, x, y, w, h * (.5 + r() * .42), [205, 150, 355, 220][r() * 4 | 0], 40 + r() * 30, 66 + r() * 18, r) : can(g, x, y, w * .8, h * (.6 + r() * .3), r() < .5 ? 30 : 200, 45, 60); return w; });
    keeper(g, 210, 424, '#ffffff'); g.fillStyle = '#0fae5c'; g.fillRect(300, 214, 18, 54); g.fillRect(282, 232, 54, 18); counter(g, 40, 472, 418, '#dfe8ec', '#ffffff', 58, (x, y, w) => { for (let k = 0; k < 24; k++) pack(g, x + 4 + k * 17.4, y - 2, 14, 18 + r() * 30, [205, 0, 140, 45, 280][r() * 5 | 0], 55, 62, r); }); g.fillStyle = '#0a6fb0'; g.fillRect(40, 488, 432, 8); },
  (g, r) => {          // Murugan Stores: spices, flowers and brass
    room(g, ['#f0c98a', '#a86f35'], ['#96632f', '#4c2f14'], ['#8a745c', '#65523f']); shelves(g, 4, '#6d4522', (x, y, h) => { const w = 13 + r() * 9; if (r() < .5) { can(g, x, y, w, h * .8, 40, 12, 72); g.fillStyle = hsl([18, 42, 8, 95, 30][r() * 5 | 0], 78, 42); g.fillRect(x + 1.5, y - h * .55, w - 3, h * .55); } else pack(g, x, y, w, h * .86, r() * 360, 72, 46, r); return w; });
    keeper(g, 256, 430, '#f6f1e4'); counter(g, 150, 372, 430, '#5e3a1c', '#b98a52', 0);
    [['#c8501a', 34], ['#e0a11b', 100], ['#7d2414', 366], ['#8a7a2c', 430]].forEach(([c, x], k) => { sack(g, x, 510, 60, 64 + k % 2 * 8, c); dot(g, x + 30, 510 - 68 - k % 2 * 8, 21, 9, c); dot(g, x + 27, 510 - 71 - k % 2 * 8, 12, 4, 'rgba(255,255,255,.14)'); });
    for (let k = 0; k < 9; k++) { const x = 44 + k * 53, h = 38 + r() * 34; for (let j = 0; j < h; j += 6) ball(g, x + Math.sin(j) * 2, T + 26 + j, 5.2, k % 3 === 1 ? 45 : k % 3 ? 350 : 32, k % 3 === 2 ? 20 : 90, k % 3 === 2 ? 88 : 52); }
    for (let k = 0; k < 4; k++) { ball(g, 186 + k * 48, 415, 13, 44, 75, 46); g.fillStyle = '#8a6414'; g.fillRect(178 + k * 48, 404, 16, 4); } },
  (g, r, F) => {       // Kottu Kade
    room(g, ['#d8452e', '#7f1d12'], ['#8d2417', '#3d0d08'], ['#8b7a68', '#63564a'], '#b8a894'); g.fillStyle = '#f7e9c6'; g.fillRect(122, 220, 268, 88); g.fillStyle = '#7f1512'; g.textAlign = 'center'; g.font = `bold 30px ${F}`; g.fillText('කොත්තු රොටි', 256, 252); g.font = `bold 19px ${F}`; g.fillText('බිත්තර 450 · චිකන් 650 · චීස් 850', 256, 280, 250); g.font = `bold 15px ${F}`; g.fillText('HOPPERS · STRING HOPPERS', 256, 300);
    keeper(g, 200, 424, '#f4f4f0', '#f4f4f0'); keeper(g, 318, 424, '#22262a'); counter(g, 60, 452, 420, '#9aa0a3', '#d4d8da', 0); g.fillStyle = '#26282a'; g.fillRect(120, 408, 190, 10); for (let k = 0; k < 60; k++) { g.fillStyle = [`#e8b04a`, '#d98a2b', '#6fae3a', '#c9402a', '#f3dca4'][r() * 5 | 0]; g.fillRect(140 + r() * 130, 399 + r() * 9, 8, 3.4); }
    for (let k = 0; k < 9; k++) dot(g, 372, 412 - k * 4.4, 32, 5, k % 2 ? '#e9c98a' : '#cfa25c'); g.fillStyle = ramp(g, 0, 330, 0, 404, 'rgba(255,255,255,0)', 'rgba(255,255,255,.30)'); g.fillRect(150, 320, 130, 84);
    g.fillStyle = 'rgba(0,0,0,.18)'; for (let k = 0; k < 6; k++) g.fillRect(64 + k * 65, 430, 2, 76); for (const x of [90, 256, 422]) { g.strokeStyle = '#222'; g.lineWidth = 2; g.beginPath(); g.moveTo(x, T); g.lineTo(x, 196); g.stroke(); g.shadowColor = '#ffd27a'; g.shadowBlur = 30; dot(g, x, 202, 8, 9, '#fff3cf'); g.shadowBlur = 0; g.shadowColor = 'transparent'; }
    for (const x of [34, 470]) { g.fillStyle = '#b3202a'; g.fillRect(x - 14, 470, 28, 5); g.fillRect(x - 12, 475, 4, 34); g.fillRect(x + 8, 475, 4, 34); } },
  (g, r) => {          // Sri Jewellers
    room(g, ['#5c1020', '#2a060e'], ['#3a0a14', '#150306'], ['#d8cbb0', '#a89878'], '#f0e2c0', 3); for (let j = 0; j < 2; j++) for (let k = 0; k < 6; k++) { const x = 130 + k * 50, y = 236 + j * 82; g.fillStyle = '#120509'; g.beginPath(); g.moveTo(x - 17, y + 48); g.lineTo(x - 11, y); g.lineTo(x + 11, y); g.lineTo(x + 17, y + 48); g.fill(); g.strokeStyle = '#ffd24a'; for (let q = 0; q < 3; q++) { g.lineWidth = 2.4 - q * .4; g.beginPath(); g.ellipse(x, y + 3, 7 + q * 2.4, 15 + q * 10, 0, 0, Math.PI); g.stroke(); } g.shadowColor = '#ffe9a0'; g.shadowBlur = 9; dot(g, x, y + 40, 3.6, 4.6, '#fff0b0'); g.shadowBlur = 0; g.shadowColor = 'transparent'; }
    keeper(g, 256, 436, '#f3ead8'); counter(g, 34, 478, 420, '#3a0a14', '#d9b65a', 58, (x, y, w, h) => { g.fillStyle = '#3d0713'; g.fillRect(x - 5, y - h, w + 10, h); for (let k = 0; k < 40; k++) { const cx = x + 8 + k * 10.6; g.strokeStyle = hsl(44 + r() * 8, 95, 58); g.lineWidth = 2.4; g.beginPath(); g.ellipse(cx, y - 13 - (k % 3) * 14, 4, 5, 0, 0, 7); g.stroke(); dot(g, cx, y - 19 - (k % 3) * 14, 1.7, 1.7, '#fff'); } }); },
  (g, r, F) => {       // Supun Mobile
    room(g, ['#1c4fa8', '#0c2350'], ['#12367a', '#06142e'], ['#c8ced6', '#97a0ac'], '#e8f0fa', 3); for (let j = 0; j < 4; j++) for (let k = 0; k < 11; k++) { const x = 118 + k * 25.5, y = 224 + j * 38; g.fillStyle = '#0a0c10'; g.fillRect(x, y, 17, 31); g.fillStyle = ramp(g, x, y, x + 14, y + 27, hsl(r() * 360, 85, 62), hsl(r() * 360, 85, 40)); g.fillRect(x + 1.6, y + 2.4, 13.8, 25); }
    for (const [x, c, t] of [[30, '#e4002b', '4G'], [440, '#00a3e0', '5G']]) { g.fillStyle = c; g.fillRect(x, 224, 42, 108); g.fillStyle = '#fff'; g.font = `bold 26px ${F}`; g.textAlign = 'center'; g.fillText(t, x + 21, 262); g.fillStyle = '#0a0c10'; g.fillRect(x + 11, 276, 20, 44); }
    keeper(g, 330, 428, '#111d33'); counter(g, 40, 472, 418, '#e9edf2', '#ffffff', 56, (x, y, w) => { for (let k = 0; k < 22; k++) { g.fillStyle = '#0b0d11'; g.fillRect(x + 3 + k * 19.3, y - 36, 15, 27); g.fillStyle = ramp(g, 0, y - 34, 0, y - 12, hsl(r() * 360, 90, 65), hsl(r() * 360, 80, 45)); g.fillRect(x + 4.6 + k * 19.3, y - 34, 11.8, 23); } }); g.fillStyle = '#113c8c'; g.fillRect(40, 486, 432, 10); },
  (g, r) => {          // Ceylon Tea Shop
    room(g, ['#b98a52', '#6d4823'], ['#6b4522', '#33200f'], ['#7c5a38', '#54391f'], '#c9ab7c'); shelves(g, 4, '#4c2f15', (x, y, h) => { const w = 15 + r() * 6; const hue = [120, 44, 8, 150, 28][r() * 5 | 0]; can(g, x, y, w, h * .78, hue, 50, 36); g.fillStyle = '#e6c25a'; g.fillRect(x, y - h * .78, w, 4); g.fillRect(x + w * .2, y - h * .5, w * .6, h * .2); return w; });
    keeper(g, 356, 430, '#2c5a3a'); counter(g, 170, 474, 426, '#5a3819', '#a87a45', 0); for (let k = 0; k < 7; k++) { can(g, 184 + k * 36, 421, 24, 30, 30, 20, 78); g.fillStyle = hsl(24 + k * 4, 60, 16 + k * 2); g.fillRect(186 + k * 36, 398, 20, 22); }
    for (const [x, y] of [[30, 510], [94, 510], [62, 456]]) { g.fillStyle = ramp(g, x, 0, x + 62, 0, '#8d6636', '#c69a5c', '#7c5628'); g.fillRect(x, y - 52, 62, 52); g.strokeStyle = '#4d3215'; g.lineWidth = 3; g.strokeRect(x + 1.5, y - 50.5, 59, 49); g.fillStyle = '#2f1d0c'; g.font = 'bold 13px sans-serif'; g.textAlign = 'center'; g.fillText('CEYLON', x + 31, y - 29); g.fillText('TEA', x + 31, y - 14); } },
  (g, r, F, grime) => { // Ruwan Motors: shutter down for the day
    for (let k = 0; k < 24; k++) { const y = 162 + k * 14.6; g.fillStyle = ramp(g, 0, y, 0, y + 14.6, '#9aa0a2', '#747b7e', '#565c60'); g.fillRect(L, y, R - L, 14.6); } g.fillStyle = '#3a3d3f'; g.fillRect(230, 490, 52, 10); grime(g, L, 162, 480, 340, r, 26, .35);
    g.fillStyle = '#e8b400'; g.fillRect(60, 250, 120, 86); g.fillStyle = '#1b1b1b'; g.font = `bold 24px ${F}`; g.textAlign = 'center'; g.fillText('ටයර්', 120, 284); g.fillText('ඔයිල්', 120, 316); g.fillStyle = 'rgba(255,255,255,.85)'; g.fillRect(350, 268, 92, 60); g.fillStyle = '#b3202a'; g.font = `bold 16px ${F}`; g.fillText('වසා ඇත', 396, 293); g.fillText('CLOSED', 396, 315); },
  (g, r) => {          // New Book Shop
    room(g, ['#e6dcc4', '#a8997a'], ['#93846a', '#4b4232'], ['#8f8067', '#6c5f4a']); shelves(g, 5, '#7a5530', (x, y, h) => { const w = 4 + r() * 7; can(g, x, y, w, h * (.7 + r() * .28), r() * 360, 55, 42); g.fillStyle = 'rgba(255,235,180,.7)'; g.fillRect(x + 1, y - h * .55, w - 2, 1.6); return w - 1; });
    keeper(g, 350, 430, '#5b7f96'); counter(g, 60, 452, 432, '#6b4a2a', '#b98f5c', 0); for (let k = 0; k < 12; k++) { const n = 2 + r() * 5 | 0; for (let j = 0; j < n; j++) { g.fillStyle = hsl(r() * 360, 55, 48); g.fillRect(70 + k * 31 + r() * 3, 427 - (j + 1) * 5.5, 25, 4.8); g.fillStyle = '#f4efe2'; g.fillRect(72 + k * 31, 427 - (j + 1) * 5.5 + 3.6, 22, 1.2); } }
    for (const x of [24, 456]) for (let k = 0; k < 5; k++) { g.fillStyle = hsl(r() * 360, 75, 55); g.fillRect(x, 262 + k * 42, 32, 38); g.fillStyle = 'rgba(255,255,255,.85)'; g.fillRect(x + 4, 266 + k * 42, 24, 8); dot(g, x + 16, 288 + k * 42, 8, 8, hsl(r() * 360, 60, 75)); } },
  (g, r) => {          // Colombo Silks
    room(g, ['#f7e6ef', '#c793ad'], ['#b27c98', '#5f2f48'], ['#c4a9a0', '#94786f'], '#fbeef4', 3); for (let k = 0; k < 9; k++) { const x = 116 + k * 32, h = r() * 360; g.fillStyle = ramp(g, x, 0, x + 28, 0, hsl(h, 70, 28), hsl(h, 78, 52), hsl(h, 70, 30)); g.fillRect(x, 222, 28, 176); g.fillStyle = '#e8c15a'; g.fillRect(x, 384, 28, 9); g.fillRect(x + 4, 222, 2.5, 176); }
    [[62, 300, 70, 42], [140, 350, 82, 46], [256, 45, 90, 48], [372, 150, 70, 32], [450, 215, 76, 44]].forEach(([x, h, s, l], k) => mannequin(g, x, 508 - k % 2 * 6, h, s, l, '#f1d27a', r)); g.fillStyle = ramp(g, L, T, R, B, 'rgba(255,255,255,.16)', 'rgba(255,255,255,0)', 'rgba(255,255,255,.12)', 'rgba(255,255,255,0)'); g.fillRect(L, T, R - L, B - T); },
  (g, r) => {          // Fresh Vegetables
    room(g, ['#cfc9a8', '#8c8762'], ['#77734f', '#3a3825'], ['#7d7565', '#59523f']); keeper(g, 256, 390, '#c96f1c'); for (const x of [150, 206, 316, 366]) bananas(g, x, 200, r, x > 300); for (let k = 0; k < 4; k++) for (let j = 0; j < 3; j++) ball(g, 46 + j * 17, 214 + k * 15, 10, 90, 45, 34); for (let k = 0; k < 4; k++) for (let j = 0; j < 3; j++) ball(g, 432 + j * 17, 214 + k * 15, 10, 36, 80, 50);
    const veg = [[8, 82, 46], [24, 90, 50], [100, 48, 30], [50, 85, 52], [278, 45, 28], [88, 55, 42], [30, 45, 40], [0, 70, 38], [120, 45, 26], [16, 75, 44]]; for (let j = 0; j < 2; j++) for (let k = 0; k < 5; k++) { const z = 1 + j * .16, x = 256 + (k - 2.5) * 88 * z + 2, w = 84 * z, y = 392 + j * 58, [h, s, l] = veg[j * 5 + k]; poly(g, ramp(g, 0, y, 0, y + 58, '#9a7440', '#5d4122'), [x, y], [x + w, y], [x + w, y + 60], [x, y + 60]); g.fillStyle = 'rgba(0,0,0,.5)'; g.fillRect(x + 4, y + 3, w - 8, 40); for (let n = 0; n < 46; n++) ball(g, x + 9 + r() * (w - 18), y + 2 + (n / 46) * 38, (k === 2 ? 11 : 7.5) * z, h + r() * 10 - 5, s, l + r() * 8); g.fillStyle = ramp(g, 0, y + 42, 0, y + 60, '#b98c50', '#7a5730'); g.fillRect(x, y + 43, w, 17); g.fillStyle = '#fff'; g.fillRect(x + w * .34, y + 38, w * .32, 14); g.fillStyle = '#b3202a'; g.fillRect(x + w * .39, y + 42, w * .22, 6); } },
  (g, r, F) => {       // Salon Nadee
    room(g, ['#fbdbe8', '#d597b2'], ['#c884a2', '#6d3a52'], ['#e4dcd8', '#b8aca8'], '#fff2f7', 3); for (let k = 0; k < 3; k++) { const x = 128 + k * 92; g.fillStyle = '#f4f0ea'; g.fillRect(x - 4, 222, 76, 106); g.fillStyle = ramp(g, x, 226, x + 68, 324, '#dfeaf0', '#9fb3bf', '#c9d8e0'); g.fillRect(x, 226, 68, 98); for (let j = 0; j < 5; j++) dot(g, x + 34, 0, 0, 0, '#fff'), dot(g, x - 4 + j * 19, 219, 3.4, 3.4, '#fffbe0'); g.fillStyle = '#9b5f79'; g.fillRect(x - 6, 336, 80, 8); for (let j = 0; j < 6; j++) can(g, x + 2 + j * 11, 336, 7, 10 + r() * 12, r() * 360, 50, 60); g.fillStyle = '#1e1d20'; g.beginPath(); g.moveTo(x + 14, 356); g.lineTo(x + 56, 356); g.lineTo(x + 60, 412); g.lineTo(x + 10, 412); g.fill(); g.fillRect(x + 4, 408, 62, 12); g.fillStyle = '#9ba0a4'; g.fillRect(x + 31, 420, 8, 22); dot(g, x + 35, 444, 20, 5, '#83888c'); }
    keeper(g, 312, 420, '#7d2f55'); for (const x of [30, 440]) { g.fillStyle = '#a0307a'; g.fillRect(x, 232, 44, 130); dot(g, x + 22, 278, 13, 17, '#c99474'); dot(g, x + 22, 266, 17, 14, '#1d120e'); g.fillRect(x + 6, 268, 6, 36); g.fillStyle = '#fff'; g.font = `bold 13px ${F}`; g.textAlign = 'center'; g.fillText('BRIDAL', x + 22, 330); } },
  (g, r) => {          // Jaya Hardware
    room(g, ['#cfc4ae', '#8f8268'], ['#7f735b', '#3f3829'], ['#8d8779', '#69645a']); shelves(g, 4, '#5f5a50', (x, y, h) => { const w = 15 + r() * 7; can(g, x, y, w, h * .72, [355, 210, 45, 130, 25][r() * 5 | 0], 68, 46); g.fillStyle = '#d8dadb'; g.fillRect(x, y - h * .74, w, 3.6); g.fillStyle = 'rgba(255,255,255,.8)'; g.fillRect(x + 2, y - h * .5, w - 4, h * .2); return w; });
    keeper(g, 300, 432, '#a85b00'); counter(g, 176, 400, 432, '#6d6a62', '#a39e92', 0); for (let k = 0; k < 9; k++) { g.save(); g.translate(34 + k * 10.5, 510); g.rotate(.02 * (k - 4)); g.fillStyle = ramp(g, 0, 0, 9, 0, '#9da3a6', k % 3 ? '#eef0f1' : '#f2a63c', '#7d8285'); g.fillRect(0, -306 + k * 5, 9, 306); g.restore(); }
    for (let k = 0; k < 4; k++) { g.strokeStyle = ['#d0342c', '#1f7a3f', '#e0b020', '#2b5fae'][k]; g.lineWidth = 9; g.beginPath(); g.ellipse(180 + k * 56, 214, 19, 21, 0, 0, 7); g.stroke(); }
    for (let k = 0; k < 4; k++) can(g, 414 + k % 2 * 36, 510 - (k >> 1) * 44, 33, 41, [205, 0, 130, 45][k], 70, 45); for (let k = 0; k < 3; k++) sack(g, 190 + k * 66, 511, 58, 34, '#b8b2a6', 56); },
];

function drawShops(save, mk, rng, FONT, grime, SHOPS) {
  const [c, g] = mk(2048, 2048), [ec, eg] = mk(2048, 2048); eg.fillStyle = '#000'; eg.fillRect(0, 0, 2048, 2048);
  SHOPS.forEach(([a, b, col], i) => {
    const X = i % 4 * 512, Y = (i >> 2) * 512, r = rng(90 + i * 7); g.save(); g.translate(X, Y); g.beginPath(); g.rect(0, 0, 512, 512); g.clip();
    // The sign.
    g.fillStyle = col; g.fillRect(0, 0, 512, 150); g.fillStyle = ramp(g, 0, 0, 0, 150, 'rgba(255,255,255,.18)', 'rgba(0,0,0,.25)'); g.fillRect(0, 0, 512, 150); g.strokeStyle = 'rgba(255,235,180,.8)'; g.lineWidth = 4; g.strokeRect(7, 7, 498, 136);
    g.textAlign = 'center'; g.fillStyle = '#fff'; g.shadowColor = 'rgba(0,0,0,.5)'; g.shadowBlur = 5; g.shadowOffsetY = 3; g.font = `bold 62px ${FONT}`; g.fillText(a, 256, 78, 450); g.fillStyle = '#ffe27a'; g.font = `bold 31px ${FONT}`; g.fillText(b, 256, 126, 450); g.shadowColor = 'transparent'; g.shadowBlur = 0; g.shadowOffsetY = 0;
    // The room.
    g.fillStyle = '#35302a'; g.fillRect(0, 150, 512, 362); g.save(); g.beginPath(); g.rect(L, T, R - L, B - T); g.clip(); KINDS[i](g, r, FONT, grime); if (i !== 10) shade(g); g.restore();
    g.strokeStyle = '#4a4e50'; g.lineWidth = 6; g.strokeRect(L, T - 2, R - L, B - T + 8); g.fillStyle = '#5b6063'; g.fillRect(L, 152, R - L, 9);
    grime(g, 0, 0, 512, 150, r, 10, .2); g.restore();
    eg.globalAlpha = .9; eg.drawImage(c, X, Y, 512, 150, X, Y, 512, 150); if (i !== 10) { eg.globalAlpha = .7; eg.drawImage(c, X + 16, Y + 160, 480, 352, X + 16, Y + 160, 480, 352); } eg.globalAlpha = 1;
  });
  save('shops_d', c); save('shops_e', ec);
}
