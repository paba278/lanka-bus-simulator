"""Turns the real bus and lorry models (.glb, CC BY 4.0, see README) into the game's files in assets/veh. Each bus is written three times:
NAME for the traffic (closed, dark windows), NAME_o to drive (open doorways, lined inside, no glass) and NAME_g, the glass that goes with it.
python -I tools/buses.py GLB_FOLDER TEMP_FOLDER [tata|coach|rosa|truck ...]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from glb import Glb
from vehicles import comps, finish, shade, ROT, LOOK, srgb, BODY, BUMPER, REAR, ML, MR, W0

# front: which way the file points; L: length in metres; x, y: how much narrower and lower than drawn; roles by material, as in vehicles.py.
# doors: [from, to] along the bus; top: height of the doorway; axle: places of the axles; r: wheel radius in the file and in the game; belt, head: bottom and top of the windows.
BUS = dict(
 tata=dict(f='511514', front='-x', L=10.6, body=[7, 8], x=.955, y=.94, doors=[(-3.70, -2.63), (2.84, 3.86)], top=2.72, axle=(-4.29, 1.6), r=(.61, .525), belt=1.88, head=2.70, n=(9000, 16000)),
 coach=dict(f='fda128', front='+z', L=12.0, body=[5], x=1.02, y=.95, cut=(-1.32, .18), doors=[(-4.72, -3.78), (2.76, 3.57)], top=2.92, axle=(-2.80, 1.68), r=(.5, .49), belt=2.09, head=2.97, n=(12000, 26000)),
 rosa=dict(f='5c095b', front='-z', L=7.7, body=[13, 15], flip=1, x=.935, y=.945, doors=[(-2.24, -1.33)], top=2.24, axle=(-2.85, 1.59), r=(.43, .40), belt=1.40, head=2.30, n=(11000, 24000)))


class Soup:
    """Loose triangles with whatever belongs to each corner (V, N, C) and each triangle (m, r, part)."""
    def __init__(s, V, N, C, m): s.V, s.N, s.C, s.m = V, N, C, m; s.r = np.full(len(V), '', dtype=object); s.part = np.zeros(len(V), int); s.axle = np.zeros((len(V), 3))
    def of(s, k): o = Soup.__new__(Soup); [setattr(o, a, getattr(s, a)[k].copy()) for a in ('V', 'N', 'C', 'm', 'r', 'part', 'axle')]; return o
    def __add__(s, t): o = Soup.__new__(Soup); [setattr(o, a, np.concatenate([getattr(s, a), getattr(t, a)])) for a in ('V', 'N', 'C', 'm', 'r', 'part', 'axle')]; return o
    @property
    def c(s): return s.V.mean(1)
    @property
    def fn(s): n = np.cross(s.V[:, 1] - s.V[:, 0], s.V[:, 2] - s.V[:, 0]); return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-15)
    def split(s, n, d, only=None):
        """Cuts every triangle that crosses the plane n.p = d."""
        n = np.asarray(n, float); h = s.V @ n - d; up = h > 0; k = up.sum(1); mix = (k == 1) | (k == 2)
        if only is not None: mix &= only
        if not mix.any(): return s
        t = s.of(mix); h, up, k = h[mix], up[mix], k[mix]; lone = np.where(k == 1, up.argmax(1), (~up).argmax(1)); i = (lone[:, None] + [0, 1, 2]) % 3; row = np.arange(len(t.V))[:, None]
        h = h[row, i]; a = (h[:, 0] / (h[:, 0] - h[:, 1]))[:, None]; b = (h[:, 0] / (h[:, 0] - h[:, 2]))[:, None]; new = [t.of(slice(None)) for _ in range(3)]
        for q in ('V', 'N', 'C'):
            X = getattr(t, q)[row, i]; p, r = X[:, 0] + (X[:, 1] - X[:, 0]) * a, X[:, 0] + (X[:, 2] - X[:, 0]) * b
            for o, z in zip(new, ((X[:, 0], p, r), (p, X[:, 1], X[:, 2]), (p, X[:, 2], r))): setattr(o, q, np.stack(z, 1))
        return s.of(~mix) + new[0] + new[1] + new[2]


def read(f, front):
    V, N, M = [], [], []; R = ROT[front]
    for _, m, P, n, uv, t, vc in Glb(f).parts(): V.append((P @ R.T)[t]); N.append((n @ R.T)[t]); M.append(np.full(len(t), m))
    V, N, M = map(np.concatenate, (V, N, M)); ok = np.linalg.norm(np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]), axis=1) > 1e-10
    return Soup(V[ok], np.nan_to_num(N[ok]), np.ones_like(V[ok]), M[ok])


def one_side(s, step=.03):
    """Many sheets are drawn twice, once for each side. Keeps the side that sees more sky; returns that and the inner one."""
    q = np.round(s.V, 3); o = np.lexsort((q[..., 2], q[..., 1], q[..., 0]), axis=1); key = q[np.arange(len(q))[:, None], o].reshape(len(q), 9); _, k, n = np.unique(key, axis=0, return_inverse=True, return_counts=True); k = k.reshape(-1)
    c, f = s.c, s.fn; a = np.mean([shade(np.einsum('nij,i->nj', s.V, w), f, s.V, step, 60) for w in ((.34, .33, .33), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8))], 0); rank = np.lexsort((-a, k)); first = np.ones(len(rank), bool); first[1:] = k[rank][1:] != k[rank][:-1]; keep = np.zeros(len(rank), bool); keep[rank[first]] = True
    return keep | ((n[k] > 1) & (a > .34)), a


def make(name, G, TMP):
    o = BUS[name]; s = read(f"{G}/{o['f']}.glb", o['front'])
    if name == 'tata': s = s.of(s.m != 0)
    if name == 'coach': s = s.of((s.m != 4) & (s.m != 0))
    if o.get('flip'):
        s.V[..., 0] *= -1; s.N[..., 0] *= -1; s.V, s.N = s.V[:, ::-1], s.N[:, ::-1]
        # The badge has to stay readable.
        q = s.m == 4; V, N = s.V[q], s.N[q]; x = V.mean(1)[:, 0]
        for g in (x < -.8, x > .8):
            if g.any(): e = V[g][..., 0]; V[g, :, 0] = e.min() + e.max() - e; N[g, :, 0] *= -1; V[g], N[g] = V[g][:, ::-1], N[g][:, ::-1]
        s.V[q], s.N[q] = V, N
    b = s.V[np.isin(s.m, o['body'])].reshape(-1, 3); lo, hi = b.min(0), b.max(0); k = o['L'] / (hi[2] - lo[2]); s.V = (s.V - [(lo[0] + hi[0]) / 2, s.V[..., 1].min(), (lo[2] + hi[2]) / 2]) * k
    if 'cut' in o:
        # One window bay shorter, to fit the stands and the lanes.
        a, b = o['cut']; s = s.split((0, 0, 1), a).split((0, 0, 1), b); z = s.c[:, 2]; s = s.of((z < a) | (z > b)); f = s.c[:, 2] < (a + b) / 2; s.V[f, :, 2] += (b - a) / 2; s.V[~f, :, 2] -= (b - a) / 2
    s.V *= [o['x'], o['y'], 1]; n = s.N / [o['x'], o['y'], 1]; s.N = n / (np.linalg.norm(n, axis=2, keepdims=True) + 1e-12)
    # Which side is out: as the file says, and for sheets drawn twice the one in the open.
    f = s.fn; w = (s.N.sum(1) * f).sum(1) < -.2; s.V[w] = s.V[w][:, ::-1]; s.N[w] = s.N[w][:, ::-1]
    HL = (o['L'] - (o['cut'][1] - o['cut'][0] if 'cut' in o else 0)) / 2; r0, R = o['r']; c = s.c; m = s.m; r = s.r
    print(name, 'half length', round(HL, 3), 'triangles', len(m))
    # Wheels.
    wheel = np.zeros(len(m), bool)
    for i, z in enumerate(o['axle']):
        ry = r0 * o['y']; d = np.hypot((s.V[..., 1] - ry) / o['y'], s.V[..., 2] - z).max(1); on = (d < r0 * 1.03) & (abs(c[:, 0]) > (.98 if name == 'tata' and i == 0 else .62))
        for sd in (0, 1):
            q = on & ((c[:, 0] > 0) == bool(sd)); V = s.V[q]; far = np.hypot((c[q][:, 1] - ry) / o['y'], c[q][:, 2] - z); r[np.flatnonzero(q)] = np.where(far > r0 * .60, 'T', 'R')
            V[..., 1] = (V[..., 1] - ry) / o['y'] * R / r0 + R; V[..., 2] = (V[..., 2] - z) * R / r0 + z; x = V[..., 0]; mid = (x.min() + x.max()) / 2; s.V[q] = V; s.part[q] = W0 + i * 2 + sd; s.axle[q] = (R, z, 3 + mid if i == 0 else 1); wheel |= q
            print('  wheel', i, sd, 'x', np.round([x.min(), x.max()], 3), 'z', z, int(q.sum()))
    put = lambda role, *ms: r.__setitem__(np.isin(m, ms) & ~wheel, role)
    if name == 'tata':
        put('K', 3, 11, 12, 16, 17, 20, 21, 25, 26, 34, 41, 44, 43); put('S', 7, 6, 42); put('S2', 1, 2); put('P', 8); r[(m == 8) & ~wheel & ((c[:, 1] < .74) | (abs(c[:, 0]) < .55) & (abs(c[:, 2]) < 5.0))] = 'K'; put('C', 9, 13, 19, 22, 23, 30, 35, 36, 37, 39, 40); put('G', 10, 14); put('B', 24); put('H', 4); put('L', 32, 31, 5); put('X', 18, 38, 15, 27, 28, 29, 33)
        r[(m == 12) & ~wheel & (c[:, 1] < .97) & (c[:, 2] < -5)] = 'C'; r[np.isin(m, (4,)) & (c[:, 2] > 0)] = 'L'; r[np.isin(m, (1, 2, 6)) & (c[:, 1] < 1.55)] = 'P'; r[np.isin(m, (1, 2, 3, 26, 30)) & ~wheel & (c[:, 1] < .72)] = 'K'
        # Its own names and number plates come off: KSRTC, KL-15 4086.
        r[np.isin(m, (5, 13, 25, 43, 1)) & (abs(c[:, 2]) > 4.95) & (s.V.max(1) - s.V.min(1) < .5).all(1)] = 'X'; r[s.V[..., 1].max(1) > 3.125] = 'X'; r[~np.isin(m, (6, 7, 8, 12, 41)) & (c[:, 2] > 5.2) & (c[:, 1] < 1.75)] = 'X'; r[(m == 3) & (c[:, 1] > .9)] = 'X'
        r[np.isin(m, (1, 2)) & (abs(c[:, 0]) < 1.0) & (c[:, 1] > 1.0) & (c[:, 1] < 2.75) & (abs(c[:, 2]) < 4.95)] = 'X'; r[~wheel & (s.V[..., 1].min(1) < np.where(abs(c[:, 2] + 4.3) < 1.1, .5, .3))] = 'X'; inside = (abs(s.V[..., 0]) < 1.09).all(1) & (s.V[..., 1] > 1.0).all(1) & (s.V[..., 1] < 2.95).all(1) & (s.V[..., 2] > -4.88).all(1) & (s.V[..., 2] < 5.02).all(1); r[inside] = 'X'; r[np.isin(m, (17, 21, 26, 30, 20)) & (c[:, 1] > 1.0) & (abs(c[:, 2]) < 5.0)] = 'X'
    elif name == 'coach':
        put('K', 1, 6); put('P', 5); put('C', 2); put('G', 7); put('H', 3); r[(m == 3) & (c[:, 2] > 0)] = 'L'; side = abs(c[:, 2]) < HL - .55; r[(m == 3) & side] = 'B'; r[(m == 5) & (abs(c[:, 0]) > 1.27) & (c[:, 2] < -HL + .9) & (c[:, 1] > 1.6)] = 'K'
    else:
        put('K', 0, 14); put('G', 1); put('P', 15); put('S', 13); put('C', 3, 4, 7); put('H', 5, 11); put('B', 6, 8, 10); put('L', 12); r[(m == 12) & (c[:, 2] < 3.6)] = 'Y'; r[(m == 13) & (c[:, 1] > .86)] = 'Y'; r[(r == 'B') & (c[:, 1] > .95)] = 'Y'; put('X', 2, 9); r[~np.isin(m, (13, 15, 1)) & (abs(s.V[..., 0]).max(1) < np.where(m == 0, .80, .93)) & (s.V[..., 1] > .6).all(1) & (s.V[..., 2] > -3.3).all(1) & (s.V[..., 2] < 3.66).all(1)] = 'X'; r[(m == 7) & ~wheel & (c[:, 1] > .5)] = 'X'
    if name == 'tata': w = (r == 'K') & (c[:, 2] < -5.1) & (c[:, 1] > .98) & (c[:, 1] < 1.7) & ((s.V.max(1) - s.V.min(1)).max(1) > .3); s.V[w, :, 2] += .04
    s = s.of(r != 'X'); g = s.r == 'G'; c, n = s.c, s.fn; w = g & np.where(abs(n[:, 0]) > .7, n[:, 0] * c[:, 0] < 0, n[:, 2] * c[:, 2] < 0); s.V[w] = s.V[w][:, ::-1]; s.N[w] = -s.N[w][:, ::-1]
    keep, open_ = one_side(s)
    # The other side of the walls lines the bus from within; everything else that was doubled goes.
    wall = np.isin(s.r, ['P', 'S', 'K']) & (s.part == 0); inner = s.of(~keep & wall) if name == 'tata' else None; s = s.of(keep)
    # Two-colour paint, cut along straight lines.
    if name == 'coach':
        for n, d in (((0, 1, 0), 2.2), ((0, 1, 0), 2.9), ((1, 0, 0), -.96), ((1, 0, 0), .96)): s = s.split(n, d, (s.r == 'P') & (s.c[:, 2] > HL - .4))
        c = s.c; s.r[(s.r == 'P') & (c[:, 2] > HL - .4) & (abs(c[:, 0]) < .96) & (c[:, 1] > 2.2) & (c[:, 1] < 2.9) & (s.fn[:, 2] > .5)] = 'G'
        side = np.isin(s.r, ['P']) & (abs(s.c[:, 0]) > 1.12); lines = [((0, 1, -.36), .62), ((0, 1, -.36), .88), ((0, 1, -.36), .96), ((0, 1, 0), 1.98)]
        for n, d in lines: s = s.split(n, d, np.isin(s.r, ['P']) & (abs(s.c[:, 0]) > 1.12))
        c = s.c; q = (s.r == 'P') & (abs(c[:, 0]) > 1.12) & (abs(s.fn[:, 0]) > .5) & (c[:, 1] < 1.98); h = c[:, 1] - .36 * c[:, 2]; s.r[q & (h < .62)] = 'S'; s.r[q & (h > .88) & (h < .96)] = 'S2'; s.r[q & (h > .62) & (h < .88)] = 'P'
    c = s.c; body = s.part == 0
    solid = body & (s.r != 'G'); s.part[solid & (c[:, 2] < -HL + .55) & (c[:, 1] < (.97 if name == 'tata' else .62))] = BUMPER; s.part[solid & (c[:, 2] > HL - .3) & (c[:, 1] < .62)] = REAR
    wide = {'tata': 1.29, 'coach': 1.27, 'rosa': 1.05}[name]; mir = solid & (abs(s.V[..., 0]).max(1) > wide) & (c[:, 1] > 1.3) & (c[:, 2] < -HL + 1.2)
    if name != 'tata':
        k = comps(s.V); mir = solid & np.isin(k, np.unique(k[mir])) & (abs(s.V[..., 0]).min(1) > .8) & (c[:, 2] < -HL + .9) & (c[:, 1] > 1.2)
    s.part[mir & (c[:, 0] < 0)] = ML; s.part[mir & (c[:, 0] > 0)] = MR
    for a in (ML, MR):
        q = s.V[s.part == a].reshape(-1, 3)
        if len(q): h = q[q[:, 1] < q[:, 1].min() + .3]; print('   head', np.round(h.min(0), 2), np.round(h.max(0), 2))
        if len(q): print('  mirror', a, np.round(q.min(0), 2), np.round(q.max(0), 2))
    # Glass: 12, 13 the windscreen, 14 the back, 15 to 18 the left side, 19 to 23 the right one, as in BusModel.
    g = s.of(s.r == 'G'); s = s.of(s.r != 'G')
    if name == 'tata':   # open bays: sliding panes are put in
        X = lambda y: 1.14 - (y - 1.88) * .09; y0, y1 = o['belt'], o['head']; P = []
        for sd in (-1, 1): P += [np.array([[sd * X(y0), y0, a], [sd * X(y0), y0, b], [sd * X(y1), y1, b], [sd * X(y1), y1, a]])[:: (1 if sd < 0 else -1)] for a, b in [(-4.86, 4.98)]]
        P = np.array(P); t = np.concatenate([P[:, [0, 1, 2]], P[:, [0, 2, 3]]]); h = Soup(t, np.zeros_like(t), np.ones_like(t), np.full(len(t), 99)); h.r[:] = 'G'; h.N = h.fn[:, None].repeat(3, 1); g = g + h
    n = g.fn; c = g.c; sideways = abs(n[:, 0]) > .7; f, b = -HL + .3, HL - .3
    for i in range(1, 5): g = g.split((0, 0, 1), f + (b - f) * i / 5, abs(g.fn[:, 0]) > .7)
    g = g.split((1, 0, 0), 0, g.c[:, 2] < -HL + 1); c = g.c; n = g.fn; sideways = abs(n[:, 0]) > .7; u = np.clip((c[:, 2] - f) / (b - f), 0, .999)
    g.part[:] = np.where(sideways, np.where(c[:, 0] < 0, 15 + (u * 4).astype(int), 19 + (u * 5).astype(int)), np.where(c[:, 2] > 0, 14, np.where(c[:, 0] < 0, 12, 13)))
    s = s + g
    w = np.abs(s.V[(s.part == 0) & np.isin(s.r, ['P', 'S'])][..., 0]).max(); print('  half width', round(float(w), 3), 'height', round(float(s.V[..., 1].max()), 3), 'windscreen', np.round(g.V[np.isin(g.part, (12, 13))].reshape(-1, 3).min(0), 2), np.round(g.V[np.isin(g.part, (12, 13))].reshape(-1, 3).max(0), 2), 'back', np.round(g.V[g.part == 14].reshape(-1, 3).min(0), 2) if (g.part == 14).any() else '', np.round(g.V[g.part == 14].reshape(-1, 3).max(0), 2) if (g.part == 14).any() else '')
    for y in np.arange(.6, 3.1, .3): q = s.V[(s.part == 0) & np.isin(s.r, ['P', 'S'])]; q = q[(q[..., 1].min(1) < y) & (q[..., 1].max(1) > y)]; len(q) and print('  at %.1f: x to %.2f, z %.2f to %.2f' % (y, abs(q[..., 0]).max(), q[..., 2].min(), q[..., 2].max()), end='')
    print()
    finish(name, s.V, s.N, s.C, s.r, s.fn, s.part, s.axle, o['n'][0], TMP, step=.04, whole=('P', 'S') if name == 'tata' else ())
    # To drive: doorways cut out, the walls seen from inside as well, and the glass apart.
    p = s
    for a, b in o['doors']:
        for n, d in (((0, 0, 1), a), ((0, 0, 1), b), ((0, 1, 0), o['top'])): p = p.split(n, d, (p.c[:, 0] < -.8) & (p.part < W0))
        c = p.c; p = p.of(~((c[:, 0] < -.8) & (c[:, 2] > a) & (c[:, 2] < b) & (c[:, 1] < o['top']) & ~((p.part >= W0) & (p.part < 12))))
    g = p.of(p.r == 'G'); p = p.of(p.r != 'G')
    if inner is None:
        c = p.c; q = np.isin(p.r, ['P', 'S', 'S2', 'K']) & (p.part == 0) & (c[:, 1] > .9); inner = p.of(q); inner.V = inner.V[:, ::-1] - inner.N[:, ::-1] * .012; inner.N = -inner.N[:, ::-1]; inner.r[inner.r != 'K'] = 'Y'
    else:
        for a, b in o['doors']:
            for n, d in (((0, 0, 1), a), ((0, 0, 1), b), ((0, 1, 0), o['top'])): inner = inner.split(n, d, inner.c[:, 0] < -.8)
            c = inner.c; inner = inner.of(~((c[:, 0] < -.8) & (c[:, 2] > a) & (c[:, 2] < b) & (c[:, 1] < o['top'])))
        inner = inner.of(inner.c[:, 1] > 1.0); inner.r[inner.r != 'K'] = 'Y'
    p = p + inner
    finish(name + '_o', p.V, p.N, p.C, p.r, p.fn, p.part, p.axle, o['n'][1], TMP, step=.04, whole=('P', 'S', 'Y') if name == 'tata' else ())
    finish(name + '_g', g.V, g.N, g.C, g.r, g.fn, g.part, g.axle, 1500, TMP, step=.1)


def truck(G, TMP):
    """TATA 2515 with its hand-painted boards: two pictures, tools/atlas.py puts them in the texture array."""
    from PIL import Image, ImageDraw
    g = Glb(f'{G}/be4e08.glb'); V, N, U, M = [], [], [], []
    for _, m, P, n, uv, t, vc in g.parts(): V.append(P[t]); N.append(n[t]); U.append(uv[t]); M.append(np.full(len(t), m))
    V, N, U, M = map(np.concatenate, (V, N, U, M))
    # It stands askew in the file: turn it along its longest side, cab to the front.
    q = V[M == 3].reshape(-1, 3)[:, [0, 2]]; a = np.linalg.svd(q - q.mean(0), full_matrices=False)[2][0]; cab = V[M == 1].reshape(-1, 3)[:, [0, 2]].mean(0) if (M == 1).any() else q.mean(0)
    if (cab - q.mean(0)) @ a < 0: a = -a
    z = np.array([-a[0], 0, -a[1]]); x = np.cross([0, 1, 0], z); R = np.stack([x, [0, 1, 0], z]); V, N = V @ R.T, N @ R.T
    f = V.reshape(-1, 3); lo, hi = np.percentile(f, .02, 0), np.percentile(f, 99.98, 0); s = 7.6 / (hi[2] - lo[2]); V = (V - [(lo[0] + hi[0]) / 2, f[:, 1].min(), (lo[2] + hi[2]) / 2]) * s
    keep = M != 2; V, N, U, M = V[keep], N[keep], U[keep], M[keep]; print('truck', np.round(V.reshape(-1, 3).min(0), 2), np.round(V.reshape(-1, 3).max(0), 2)); c = V.mean(1)
    fn = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); L = np.linalg.norm(fn, axis=1); ok = L > 1e-9; V, N, U, M, c, fn = V[ok], N[ok], U[ok], M[ok], c[ok], fn[ok] / L[ok, None]; w = (N.sum(1) * fn).sum(1) < 0; V[w], N[w], U[w] = V[w][:, ::-1], N[w][:, ::-1], U[w][:, ::-1]; fn[w] *= -1
    part, axle = np.zeros(len(V), int), np.zeros((len(V), 3)); wheel = M == 4; k = comps(V); zs = c[wheel][:, 2]
    from scipy.cluster.vq import kmeans; np.random.seed(1); at = np.sort(kmeans(zs, np.array([zs.min() + .4, zs.max() - 1.4, zs.max() - .4]))[0])
    for i, z in enumerate(at):
        q = wheel & (abs(c[:, 2] - z) < .62); v = V[q].reshape(-1, 3); z0, h = (np.percentile(v[:, 2], .5) + np.percentile(v[:, 2], 99.5)) / 2, (np.percentile(v[:, 1], .5) + np.percentile(v[:, 1], 99.5)) / 2
        for sd in (0, 1): e = q & ((c[:, 0] > 0) == bool(sd)); x = V[e][..., 0]; part[e] = W0 + (0 if i == 0 else 2) + sd; axle[e] = (h, z0, 3 + (x.min() + x.max()) / 2 if i == 0 else 1); print('  axle', round(z0, 3), 'height', round(h, 3), 'x', np.round([x.min(), x.max()], 2), int(e.sum()))
    r = np.full(len(V), 'A0', dtype=object); r[M == 0] = 'A1'; r[M == 4] = 'A1'; r[M == 1] = 'G'
    U = U.copy(); q = M == 0; U[q, :, 0] = np.clip(U[q, :, 0], 0, 1) * .744 + .003; q = M == 4; U[q, :, 0] = .753 + np.clip(U[q, :, 0], 0, 1) * .244
    solid = M == 3; part[solid & (c[:, 1] < 1.0) & (c[:, 2] < -3.3)] = BUMPER; glass = r == 'G'; part[glass] = np.where(abs(fn[glass][:, 2]) > .6, 12, np.where(c[glass][:, 0] < 0, 14, 15))
    im = g.image(3).convert('RGB').resize((1024, 1024)); d = ImageDraw.Draw(im)
    for box, col in (((728, 518, 904, 636), (168, 62, 12)), ((370, 846, 530, 872), (168, 62, 12)), ((400, 52, 452, 152), (182, 176, 160)), ((464, 52, 528, 152), (182, 176, 160))): d.rectangle(box, fill=col)
    im.point(lambda v: min(255, int(v * 1.12))).save(HERE + '/../assets/gen/truck0.png')
    two = Image.new('RGB', (1024, 1024)); two.paste(g.image(0).convert('RGB').resize((768, 1024), Image.LANCZOS), (0, 0)); two.paste(g.image(4).convert('RGB').resize((256, 1024), Image.LANCZOS), (768, 0)); two.point(lambda v: min(255, int(v * 1.12))).save(HERE + '/../assets/gen/truck1.png')
    finish('truck', V, N, np.ones_like(V), r, fn, part, axle, len(V), TMP, U=U, pics=('truck0', 'truck1'), step=.03)


if __name__ == '__main__':
    for n in sys.argv[3:] or [*BUS, 'truck']: truck(*sys.argv[1:3]) if n == 'truck' else make(n, *sys.argv[1:3])
