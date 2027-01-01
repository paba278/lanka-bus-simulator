"""Packs every surface picture into texture arrays, so the browser version can draw a whole city block in one go.
Also draws the damage and road-mark pictures. Writes assets/arr/*.png and src/atlas.gd."""
import glob, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, distance_transform_edt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/')
T, G, P, OUT = ROOT + '/assets/tex/', ROOT + '/assets/gen/', ROOT + '/assets/people/', ROOT + '/assets/arr/'
S = 1024
rng = np.random.default_rng(11)


def rgb(f, size=(S, S)): return np.asarray(Image.open(f).convert('RGB').resize(size, Image.LANCZOS))
def grey(f, size=(S, S)): return np.asarray(Image.open(f).convert('L').resize(size, Image.LANCZOS))


def grid(layers, cols, name):
    """Texture arrays are imported from one sheet of equal cells."""
    h, w, c = layers[0].shape
    rows = -(-len(layers) // cols)
    sheet = np.zeros((rows * h, cols * w, c), np.uint8)
    for i, l in enumerate(layers): sheet[i // cols * h:(i // cols + 1) * h, i % cols * w:(i % cols + 1) * w] = l
    Image.fromarray(sheet).save(OUT + name + '.png', compress_level=1)
    path = OUT + name + '.png.import'
    if not os.path.exists(path):
        open(path, 'w').write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://assets/arr/{name}.png"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal={cols}
slices/vertical={rows}
''')
    else:
        import re
        t = open(path).read()
        t = re.sub(r'slices/horizontal=\d+', f'slices/horizontal={cols}', re.sub(r'slices/vertical=\d+', f'slices/vertical={rows}', t))
        open(path, 'w').write(t)
    return rows * cols


def normals(h, k):
    dx, dy = np.roll(h, 1, 1) - np.roll(h, -1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)
    n = np.dstack([dx * k, dy * k, np.ones_like(h)])
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


# Two pictures a layer: colour + roughness, and normal x in alpha, normal y in green, glow in red.
def pair(col, rough=None, nrm=None, glow=None):
    a = np.dstack([col, np.full((S, S), 255, np.uint8) if rough is None else rough])
    n = np.zeros((S, S, 4), np.uint8)
    n[..., 0] = 0 if glow is None else glow
    n[..., 1], n[..., 3] = (128, 128) if nrm is None else (nrm[..., 1], nrm[..., 0])
    return a, n


def crumple():
    """Buckled sheet metal: random flat facets at two sizes, with sharp creases."""
    yy, xx = np.mgrid[0:S, 0:S] / S
    pts = np.dstack([xx, yy]).reshape(-1, 2)
    nx = np.zeros((S, S)); ny = np.zeros((S, S)); edge = np.zeros((S, S))
    for count, amp in ((38, .62), (150, .42), (520, .22)):
        c = rng.random((count, 2)); tilt = rng.normal(0, 1, (count, 2)) * amp
        t9 = np.concatenate([c + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)]); ids = np.tile(np.arange(count), 9)
        d, k = cKDTree(t9).query(pts, k=2)
        w = np.clip((d[:, 1] - d[:, 0]) * count ** .5 * 5, 0, 1)[:, None] * .5 + .5
        m = tilt[ids[k[:, 0]]] * w + tilt[ids[k[:, 1]]] * (1 - w)
        nx += m[:, 0].reshape(S, S); ny += m[:, 1].reshape(S, S)
        edge = np.maximum(edge, (1 - np.clip((d[:, 1] - d[:, 0]) * count ** .5 * 9, 0, 1)).reshape(S, S) * amp)
    n = np.dstack([nx, ny, np.ones((S, S))]); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    # Scratches: long thin streaks mostly along the car, plus chipped paint on the creases.
    im = Image.new('L', (S, S), 0); d = ImageDraw.Draw(im)
    for _ in range(900):
        x, y, l, a = rng.random() * S, rng.random() * S, rng.exponential(70) + 8, rng.normal(0, .22)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S): d.line((x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l), fill=int(rng.uniform(70, 255)), width=int(rng.choice([1, 1, 2, 3])))
    noise = sum(gaussian_filter(rng.standard_normal((S, S)), s, mode='wrap') * s for s in (3, 9, 27)); noise = (noise - noise.min()) / np.ptp(noise)
    chip = np.clip(np.asarray(im) / 255 * .8 + edge * 1.1 + np.clip((noise - .55) * 5, 0, 1) * .7, 0, 1)
    v = (chip * 255).astype(np.uint8)
    return pair(np.dstack([v, (noise * 255).astype(np.uint8), v]), None, ((n[..., :2] * .5 + .5) * 255).astype(np.uint8))


def crack():
    """Star-shaped cracks around a hit in the middle."""
    im = Image.new('L', (S * 2, S * 2), 0); d = ImageDraw.Draw(im); c = S; n = 19
    ang = np.sort((np.arange(n) + rng.uniform(-.32, .32, n)) / n * 2 * np.pi); rays = []
    for a in ang:
        p = [(c, c)]; r = 0; b = a
        while r < S * 1.45:
            r += rng.uniform(40, 120); b += rng.normal(0, .035); p.append((c + np.cos(b) * r, c + np.sin(b) * r))
        rays.append(p); d.line(p, fill=235, width=5)
    for k in range(1, 10):
        for i in range(n):
            if rng.random() < .25 + k * .055: continue
            p, q = rays[i], rays[(i + 1) % n]
            if k < len(p) and k < len(q): d.line((p[k], q[k]), fill=int(230 - k * 12), width=4)
    for _ in range(260):
        a, r = rng.random() * 2 * np.pi, abs(rng.normal(0, 90)); x, y = c + np.cos(a) * r, c + np.sin(a) * r
        d.polygon([(x + rng.normal(0, 13), y + rng.normal(0, 13)) for _ in range(3)], fill=int(rng.uniform(90, 255)))
    a = np.asarray(im.resize((S, S), Image.LANCZOS))
    return pair(np.dstack([a, a, a]))


def lamps():
    """Wheel, headlamp, tail lamp and grille, a quarter of a layer each."""
    H = S; tiles = [Image.new('RGB', (H, H), (20, 20, 22)) for _ in range(4)]; c = (H / 2, H / 2)
    def disc(d, o, r, col): d.ellipse((o[0] - r, o[1] - r, o[0] + r, o[1] + r), fill=col)
    d = ImageDraw.Draw(tiles[0])   # steel wheel with slots
    for r, col in ((.5, (24, 24, 26)), (.47, (150, 153, 156)), (.43, (92, 95, 98))): disc(d, c, H * r, col)
    for i in range(10): a = 2 * np.pi * i / 10; disc(d, (c[0] + np.cos(a) * H * .325, c[1] + np.sin(a) * H * .325), H * .062, (16, 16, 18))
    for r, col in ((.23, (165, 168, 171)), (.20, (120, 123, 126)), (.1, (178, 180, 183)), (.07, (70, 72, 75))): disc(d, c, H * r, col)
    for i in range(5): a = 2 * np.pi * i / 5 + .3; disc(d, (c[0] + np.cos(a) * H * .155, c[1] + np.sin(a) * H * .155), H * .017, (40, 41, 44))
    d = ImageDraw.Draw(tiles[1])   # headlamp: reflector rings, flutes and bulb
    for i in range(0, H, 6): k = i / H; v = int(150 + 45 * np.sin(k * 16) + k * 40); disc(d, c, H * .75 * (1 - k), (v, v, min(255, v + 6)))
    for x in range(0, H, 32): d.line((x, 0, x, H), fill=(205, 208, 212), width=4)
    disc(d, c, H * .12, (255, 252, 240))
    d = ImageDraw.Draw(tiles[2])   # tail lamp prisms: red, amber, clear
    for y in range(0, H, 48):
        for x in range(0, H, 48):
            col = (168, 20, 16) if y < H * .52 else ((205, 120, 20) if y < H * .78 else (208, 208, 210)); f = 1.1 if (x // 48 + y // 48) % 2 else .88
            d.rectangle((x, y, x + 45, y + 45), fill=tuple(min(255, int(q * f)) for q in col))
    d = ImageDraw.Draw(tiles[3]); d.rectangle((0, 0, H, H), fill=(13, 13, 15))
    for k in range(9): y = 60 + k * 104; d.rectangle((0, y, H, y + 34), fill=(166, 169, 172)); d.rectangle((0, y + 24, H, y + 34), fill=(84, 87, 90))
    im = Image.new('RGB', (S * 2, S * 2))
    for i, t in enumerate(tiles): im.paste(t, (i % 2 * H, i // 2 * H))
    a = np.asarray(im.resize((S, S), Image.LANCZOS))
    return pair(a, np.full((S, S), 110, np.uint8))


def boards(cells):
    """Signs and plates. cells: name -> (picture, box in pixels, background)."""
    im = Image.new('RGB', (S, S), (30, 30, 32))
    for pic, (x, y, w, h), bg in cells:
        p = (pic if isinstance(pic, Image.Image) else Image.open(G + pic + '.png')).convert('RGBA').resize((w, h), Image.LANCZOS)
        b = Image.new('RGBA', (w, h), bg or '#0b0b0c'); b.alpha_composite(p); im.paste(b.convert('RGB'), (x, y))
    return pair(np.asarray(im), np.full((S, S), 120, np.uint8))


def plate(text):
    im = Image.new('RGB', (512, 128), '#efc21d'); d = ImageDraw.Draw(im); f = ImageFont.truetype(ROOT + '/assets/font/Barlow-SemiBold.ttf', 78)
    d.rectangle((5, 5, 506, 122), outline='#111', width=5); d.text((256, 62), text, font=f, fill='#111', anchor='mm'); return im


def solid():
    L, at = [], {}
    def add(name, p): at[name] = (len(L), 0, 0, 1, 1); L.append(p)
    add('flat', pair(np.full((S, S, 3), 255, np.uint8), None, None, np.full((S, S), 255, np.uint8)))
    for n in ('concrete', 'pave', 'grass', 'ground', 'plaster', 'roof'): add(n, pair(rgb(T + n + '_d.jpg'), grey(T + n + '_r.jpg'), rgb(T + n + '_n.jpg')))
    for k in range(5):
        e = rgb(f'{G}facade{k}_e.png').astype(float); lum = e.max(-1) / 255; warm = e[..., 0] > e[..., 2]
        add(f'facade{k}', pair(rgb(f'{G}facade{k}_d.png'), grey(f'{G}facade{k}_r.png'), rgb(f'{G}facade{k}_n.png'), (np.where(lum < .1, 0, np.where(warm, .55 + lum * .45, .15 + lum * .35)) * 255).astype(np.uint8)))
    big, glow = Image.open(G + 'shops_d.png').convert('RGB'), Image.open(G + 'shops_e.png').convert('L')
    for q in range(4):
        b = (q % 2 * S, q // 2 * S, q % 2 * S + S, q // 2 * S + S)
        add(f'shops{q}', pair(np.asarray(big.crop(b)), np.full((S, S), 150, np.uint8), None, np.where(np.asarray(glow.crop(b)) > 8, 255, 0).astype(np.uint8)))
    def sheet(cells):
        i = len(L); L.append(boards([c[1:] for c in cells]))
        for n, _, (x, y, w, h), _ in cells: at[n] = (i, x / S, y / S, w / S, h / S)
    sheet([('ad0', 'ad0', (0, 0, 1024, 512), None), ('ad1', 'ad1', (0, 512, 1024, 512), None)])
    sheet([('ad2', 'ad2', (0, 0, 1024, 512), None), ('ad3', 'ad3', (0, 512, 1024, 512), None)])
    bodies = ('#a51218', '#efeee9', '#14532d', '#160608')
    sheet([('dest_front', 'dest_front', (0, 0, 1024, 200), None), ('dest_rear', 'dest_rear', (0, 204, 1024, 200), None)] + [(f'side{i}', f'side{i}', (0, 408 + i * 204, 1024, 200), bodies[i]) for i in range(3)])
    sheet([(f'wish{i}', f'wish{i}', (i % 2 * 514, 408 + i // 2 * 102, 510, 98), bodies[i]) for i in range(4)] + [('police_clear', 'police_clear', (0, 612, 1024, 200), '#f2f3f4'), ('plate_f', 'plate_f', (0, 820, 512, 128), None), ('plate_r', 'plate_r', (512, 820, 512, 128), None)])
    sheet([(f'stop{i}', f'stop{i}', (i % 2 * 512, i // 2 * 256, 512, 256), None) for i in range(8)])
    sheet([('stop8', 'stop8', (0, 0, 512, 256), None), ('police_check', 'police_check', (512, 0, 512, 256), None), ('dial_speed', 'dial_speed', (0, 256, 512, 512), '#17181a'), ('dial_rpm', 'dial_rpm', (512, 256, 512, 512), '#17181a'), ('plate0', plate('WP CAB-2071'), (0, 768, 512, 128), None), ('plate1', plate('WP KX-8354'), (512, 768, 512, 128), None), ('plate2', plate('SP CBF-1190'), (0, 896, 512, 128), None), ('plate3', plate('CP BGN-6627'), (512, 896, 512, 128), None)])
    i = len(L); L.append(lamps())
    for n, x, y in (('rim', 0, 0), ('headlamp', .5, 0), ('taillamp', 0, .5), ('grille', .5, .5)): at[n] = (i, x + .004, y + .004, .492, .492)
    add('crumple', crumple()); add('crack', crack())
    # Paintwork of the Leyland, taken from a photo of a real bus.
    sheet([(n, n, (0, y, 1024, h), None) for n, y, h in (('ley_front', 0, 560), ('ley_bumper', 564, 170), ('ley_top', 738, 200), ('ley_band', 942, 82))])
    sheet([('ley_side_f', 'ley_side_f', (0, 0, 1024, 440), None), ('ley_side_r', 'ley_side_r', (0, 440, 1024, 440), None), ('ley_rim', 'ley_rim', (0, 880, 144, 144), None)])
    # Signs for the other routes, the bus stand and the other makes of bus.
    signs = [f'stop_{k}_{j}' for k in range(1, 6) for j in range(1, 9)]
    sheet([(n, n, (j % 4 * 256, j // 4 * 128, 256, 128), None) for j, n in enumerate(signs[:32])])
    sheet([(n, n, (j % 4 * 256, j // 4 * 128, 256, 128), None) for j, n in enumerate(signs[32:])] + [(f'dest_{e}_{k}', f'dest_{e}_{k}', (x, 256 + (k - 1) * 100, 510, 98), None) for k in range(1, 6) for e, x in (('front', 0), ('rear', 512))] + [(f'bay{k}', f'bay{k}', (k * 170, 760, 168, 105), None) for k in range(6)] + [('garage', 'garage', (0, 870, 512, 96), None), ('timekeeper', 'timekeeper', (512, 870, 512, 96), None)])
    sheet([('stand', 'stand', (0, 0, 1024, 200), None), ('canteen', 'canteen', (0, 204, 1024, 192), None), ('yut_side', 'yut_side', (0, 400, 1024, 160), '#f1f2f3'), ('coa_side', 'coa_side', (0, 564, 1024, 160), '#ece3cf'), ('yutong', 'yutong', (0, 728, 510, 96), '#f1f2f3'), ('coaster', 'coaster', (514, 728, 510, 96), '#ece3cf')] + [(f'speed{v}', f'speed{v}', (j * 200, 828, 192, 192), '#ffffff') for j, v in enumerate((40, 50, 60, 70))])
    # The expressway bus.
    sheet([(f'stop_6_{j}', f'stop_6_{j}', ((j - 1) % 4 * 256, (j - 1) // 4 * 128, 256, 128), None) for j in range(1, 9)] + [('dest_front_6', 'dest_front_6', (0, 258, 510, 96), None), ('dest_rear_6', 'dest_rear_6', (512, 258, 510, 96), None), ('stand_6', 'stand_6', (0, 358, 1024, 200), None),
           ('speed80', 'speed80', (0, 562, 192, 192), '#ffffff'), ('speed100', 'speed100', (200, 562, 192, 192), '#ffffff'), ('bay6', 'bay6', (400, 562, 168, 105), None), ('toll', 'toll', (572, 562, 452, 96), None)])
    sheet([(f'ex{j}', f'ex{j}', (j % 2 * 512, j // 2 * 256, 512, 256), None) for j in range(4)])
    # Hand-painted boards of the TATA lorry (tools/buses.py).
    for n in ('truck0', 'truck1'): add(n, pair(rgb(G + n + '.png'), np.full((S, S), 165, np.uint8)))
    grid([a for a, _ in L], 5, 'solid_c'); grid([n for _, n in L], 5, 'solid_n')
    return at, len(L)


def splash():
    """Blood thrown towards the bottom of the picture: a wet middle, streaks that end in a drop, and spray. Drops that touch run together."""
    Z = 1024; im = Image.new('L', (Z, Z), 0); d = ImageDraw.Draw(im); px = lambda x, y: ((x * 1.34 + 1) * Z / 2, (y * 1.34 + 1.05) * Z / 2)
    def drop(x, y, a, w, l=1.0):      # a drop pointing along a, drawn out by l
        u = np.array([np.cos(a), np.sin(a)]); v = np.array([-u[1], u[0]]); t = np.linspace(0, 2 * np.pi, 26)
        x0 = np.cos(t) * w * np.where(np.cos(t) < 0, l, 1.0); y0 = np.sin(t) * w * np.where(np.cos(t) < 0, np.clip(1 + np.cos(t) * .55, .2, 1), 1.0)
        d.polygon([px(x + u[0] * p + v[0] * q, y + u[1] * p + v[1] * q) for p, q in zip(x0, y0)], fill=255)
    c = np.array([0.0, -.34])
    for _ in range(int(rng.integers(11, 16))): p = c + rng.normal(0, (.085, .115)); drop(p[0], p[1], np.pi / 2 + rng.normal(0, .5), rng.uniform(.04, .115), rng.uniform(1, 1.5))
    for _ in range(int(rng.integers(9, 15))):      # streaks
        a = np.pi / 2 + rng.normal(0, .55) + (np.pi if rng.random() < .14 else 0); u = np.array([np.cos(a), np.sin(a)]); s = rng.uniform(.10, .19); far = s + rng.gamma(2.0, .13); w0 = rng.uniform(.012, .034); bend = rng.normal(0, .10)
        for t in np.linspace(0, 1, 34):
            if t > .35 and rng.random() < .16: continue
            b = a + bend * t; p = c + np.array([np.cos(b), np.sin(b)]) * (s + (far - s) * t); drop(p[0], p[1], b, w0 * (1 - .72 * t) * rng.uniform(.75, 1.2), 1.7)
        p = c + np.array([np.cos(a + bend), np.sin(a + bend)]) * far; drop(p[0], p[1], a + bend, w0 * rng.uniform(.55, 1.0), rng.uniform(1.4, 2.6))
    for _ in range(int(rng.integers(230, 330))):   # spray: many tiny drops, a few big ones
        a = np.pi / 2 + rng.normal(0, .62) if rng.random() < .82 else rng.random() * 6.283; q = .16 + rng.gamma(2.2, .17); p = c + np.array([np.cos(a), np.sin(a)]) * q
        if max(abs(p)) < .71: drop(p[0], p[1], a, min(.0032 * rng.pareto(1.7) + .0026, .024), rng.uniform(1.0, 1.4 + q * 1.8))
    f = gaussian_filter(np.asarray(im, float) / 255, 3.4); m = f > .46     # surface tension rounds everything off
    thick = np.clip(distance_transform_edt(m) / 26, 0, 1); soft = np.clip((f - .36) / .2, 0, 1)
    return np.asarray(Image.fromarray(((soft * (.42 + .58 * thick ** .7)) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS)) / 255


def marks():
    """Shapes for the road: blood, skid marks, leaks, soft shadows and light pools. White is where the mark is strongest."""
    Z = 512; yy, xx = np.mgrid[0:Z, 0:Z] / Z * 2 - 1; r = np.hypot(xx, yy); th = np.arctan2(yy, xx); L = []
    def noise(s): n = gaussian_filter(rng.standard_normal((Z, Z)), s, mode='wrap'); return n / abs(n).max()
    edge = np.clip((1 - np.maximum(abs(xx), abs(yy))) * 12, 0, 1)
    for k in range(4): L.append(splash() * edge)
    for k in range(2):        # pools, stored as a slope so they can grow from the middle
        L.append(np.clip(1 - r * (1 + .16 * np.cos(th * 2 + k) + .1 * np.cos(th * 3 + 2 * k)) + noise(22) * .20 + noise(7) * .05, 0, 1) * edge)
    s = gaussian_filter(rng.standard_normal((Z, Z)), (60, 2.2), mode='wrap'); s = np.clip(s / s.std() * .45 + .45 - abs(xx) ** 2 * 1.1, 0, 1); L.append(s * np.clip((1 - abs(yy)) * 3, 0, 1) * edge)   # smear
    tr = np.clip((1 - abs(xx)) * 9, 0, 1) * (.72 + .28 * (np.sin(xx * 22) > -.5)) * (.8 + .4 * noise(5)) * (.9 + .1 * np.sin(yy * np.pi * 28)); L.append(np.clip(tr, 0, 1))   # tyre mark
    q = np.maximum(abs(xx) - .55, 0) ** 2 + np.maximum(abs(yy) - .72, 0) ** 2; L.append(np.clip(1 - np.sqrt(q) * 2.5, 0, 1) ** 1.6 * np.clip((1 - np.maximum(abs(xx), abs(yy))) * 8, 0, 1))   # soft shadow
    t = (yy + 1) / 2; w = .16 + .62 * (1 - t); L.append(np.exp(-(xx / w) ** 2 * 2.2) * np.clip(t * 1.4, 0, 1) ** 1.5 * np.clip((1 - t) * 14, 0, 1) * edge)   # headlamp pool, lamp at the bottom
    L.append(np.clip(np.exp(-r * r * 26) + .32 * np.exp(-r * r * 5), 0, 1) * np.clip((1 - r) * 5, 0, 1))   # halo
    im = Image.new('L', (Z * 2, Z * 2), 0); d = ImageDraw.Draw(im)
    for _ in range(420): c = rng.normal(0, .3, 2); a = (c + 1) * Z; w = rng.uniform(2, 9); d.polygon([tuple(a + rng.normal(0, w, 2)) for _ in range(3)], fill=int(rng.uniform(120, 255)))
    L.append(np.asarray(im.resize((Z, Z), Image.LANCZOS)) / 255 * edge)   # broken glass
    grid([np.dstack([(np.clip(a, 0, 1) * 255).astype(np.uint8)] * 3) for a in L], 4, 'marks')
    return {n: i for i, n in enumerate(('splat0', 'splat1', 'splat2', 'splat3', 'pool0', 'pool1', 'smear', 'tyre', 'shadow', 'beam', 'halo', 'glass'))}


def leaf():
    a = [np.asarray(Image.open(G + n + '.png').convert('RGBA').resize((512, 512), Image.LANCZOS)) for n in ('leaves', 'frond')]
    b = np.dstack([rgb(T + 'bark_d.jpg', (512, 512)), np.full((512, 512), 255, np.uint8)])
    grid(a + [b], 3, 'leaf'); return {'leaves': 0, 'frond': 1, 'bark': 2}


def people():
    fs = sorted(glob.glob(P + '*_color.*')); fs = [f.replace('\\', '/') for f in fs if not f.endswith('.import')]
    big, small, at = [], [], {}
    for f in fs: (small if 'opacity' in f or 'equipment' in f else big).append(f)
    L, N = [], []
    def nrm(n, size):
        f = P + n + '_normal.jpg'
        if not os.path.exists(f): z = np.zeros((size, size, 3), np.uint8); z[..., :2] = 128; return z
        return rgb(f, (size, size))
    def nn(a): o = np.zeros(a.shape[:2] + (4,), np.uint8); o[..., 1], o[..., 3] = a[..., 1], a[..., 0]; return o
    for f in big:
        n = os.path.basename(f).split('_color')[0]; at[n] = (len(L), 0, 0, 1, 1)
        L.append(np.dstack([rgb(f), np.full((S, S), 255, np.uint8)])); N.append(nn(nrm(n, 512)))
    for i in range(0, len(small), 4):
        a, b = np.zeros((S, S, 4), np.uint8), np.zeros((512, 512, 4), np.uint8); b[..., (1, 3)] = 128
        for k, f in enumerate(small[i:i + 4]):
            n = os.path.basename(f).split('_color')[0]; x, y = k % 2, k // 2; at[n] = (len(L), x / 2, y / 2, .5, .5)
            a[y * 512:y * 512 + 512, x * 512:x * 512 + 512] = np.asarray(Image.open(f).convert('RGBA').resize((512, 512), Image.LANCZOS)); b[y * 256:y * 256 + 256, x * 256:x * 256 + 256] = nn(nrm(n, 256))
        L.append(a); N.append(b)
    grid(L, 6, 'people_c'); grid(N, 6, 'people_n')
    return at


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        a, b, c, d = [ex.submit(f) for f in (solid, marks, leaf, people)]
        (cells, n), mk, lf, pp = a.result(), b.result(), c.result(), d.result()
    q = lambda t: '[' + ', '.join(f'{v:.5g}' for v in t) + ']'
    with open(ROOT + '/src/atlas.gd', 'w', encoding='utf8', newline='\n') as f:
        f.write('class_name Atlas\n## Written by tools/atlas.py: where each picture is in the texture arrays, as [layer, x, y, width, height].\n\n')
        for name, t in (('SOLID', cells), ('PEOPLE', pp)): f.write(f'const {name} := {{' + ', '.join(f'"{k}": {q(v)}' for k, v in t.items()) + '}\n')
        for name, t in (('MARK', mk), ('LEAF', lf)): f.write(f'const {name} := {{' + ', '.join(f'"{k}": {v}' for k, v in t.items()) + '}\n')
    print('solid layers', n, 'people', len(pp), {os.path.basename(x): os.path.getsize(x) // 1048576 for x in glob.glob(OUT + '*.png')})
