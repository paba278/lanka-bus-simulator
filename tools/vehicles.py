"""Turns real vehicle models (.glb, CC BY 4.0, see README) into the game's own files in assets/veh.
python -I tools/vehicles.py GLB_FOLDER TEMP_FOLDER [name ...]"""
import json, os, subprocess, sys, zlib, struct
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from glb import Glb
# Roles: P paint, G glass, K black trim, C chrome, T tyre, R rim, H head lamp, L tail lamp, B blinker, I inside, N number plate, X left out, (r,g,b) a colour, None: the colour of the model itself.
BODY, BUMPER, REAR, BONNET, ML, MR, EXTRA, BOOT, W0, W1, W2, W3, SCREEN, RSCREEN, GL, GR = range(16)
def rng(a, b): return list(range(a, b + 1))
def roles(**k): return {i: r for r, v in k.items() for i in v}
Q = lambda f: f  # rules work on (material, centre, normal, component) with the vehicle 4 long, middle at x = z = 0, wheels on y = 0
def prius(m, c, n, r): r[(m == 7) & (c[:, 2] < -1.05) & (c[:, 1] < .93)] = 'H'; r[(m == 7) & (c[:, 2] > 1.45) & (c[:, 1] < 1.05) & (abs(c[:, 0]) > .5)] = 'L'
def batta(m, c, n, r): r[(m == 4) & (c[:, 1] > 1.13)] = 'G'; r[(m == 29) & (c[:, 2] < -1.55)] = 'C'
def e70(m, c, n, r): r[(m == 8) & (c[:, 2] > 0)] = 'L'; r[(m == 8) & (c[:, 2] < 0)] = 'H'
def jeep(m, c, n, r): r[(m == 2) & (c[:, 1] > .95) & (abs(c[:, 0]) < .84) & (c[:, 2] > -1.1)] = 'G'
def pulsar(m, c, n, r): r[(m == 6) & (c[:, 2] < 0)] = 'B'; r[(m == 4) & (c[:, 1] > 1.9)] = 'C'
M = dict(
 tuk=dict(f='51e82b', L=2.68, n=11000, r=roles(P=[3], H=[4], T=[5], K=[1, 6, 7, 9], C=[2], X=[8]), bike=1),
 pulsar=dict(f='accbf2', L=1.98, n=7500, r=roles(C=[0], K=[1, 2], T=[3], K2=[4], P=[5], L=[6]), rule=pulsar, rad=.3, bike=1),
 cb400=dict(f='f209de', L=2.02, n=8000, r=roles(P=[3], C=[2]), blue=1, rad=.3, bike=1),
 dio=dict(f='ef6060', L=1.72, n=6000, front='-x', r={}, dio=1, bike=1),
 vespa=dict(f='d8d002', L=1.72, n=7000, r={}, rad=.215, bike=1),
 wagonr=dict(f='e6a639', L=3.6, n=17000, front='+z', r=roles(P=[0, 1, 2, 6, 13, 14], K=[3, 4, 5, 16], N=[7], H=[11], L=[12], T=[15], R=[17], G=[18], C=[8, 9, 10])),
 swift=dict(f='218c3c', L=3.84, n=17000, front='+z', r=roles(P=[19], G=[13], X=[11, 2, 27, 12, 24, 28, 26, 30, 7], H=[22, 32], L=[25, 29, 31, 33], B=[17], I=[9], R=[4, 5, 6], K=[1, 3, 8, 10, 14, 15, 20, 21], C=[0, 16, 18, 23, 34], N=[35]), rad=.305),
 swift05=dict(f='3b872d', L=3.7, n=16000, r=roles(P=rng(34, 42), G=rng(48, 54), X=[0, 43, 60], R=[59], L=[47], B=[6], C=[44, 45, 46], I=rng(14, 25) + [55, 56], N=[57, 58]), rad=.292),
 prius=dict(f='aa599d', L=4.42, n=17000, front='-x', r=roles(P=[1], G=[7], K=[2, 3], R=[13], T=[24], X=[22, 21, 19], I=[0, 15, 17, 20, 14], C=[4, 5, 8, 9, 10, 12, 18], L=[16, 23], B=[11]), rule=prius),
 corolla=dict(f='2b30fa', L=4.2, n=15000, front='+z', r=roles(P=[3], C=[0, 9], K=[1, 7], B=[2], G=[4], H=[5], L=[6], X=[8], I=[10], R=[11], T=[12]), saloon=1, wheels='corolla80'),
 corolla80=dict(f='c4d66d', L=4.15, n=15000, r=roles(T=[0], P=[1], K=[2, 9], H=[3], C=[4, 6], B=[5], G=[7]), rule=e70, saloon=1),
 hiace=dict(f='bb0b91', L=4.62, n=14000, front='+z', r=roles(P=[0], G=[1]), hiace=1),
 batta=dict(f='71e499', L=3.9, n=13000, r=roles(P=[2], T=[35], R=[36], K=[1, 32], H=[30, 31], L=[34], I=[29, 33], C=[4], X=rng(5, 28), N=[0]) | {3: (.62, .64, .66)}, rule=batta),
 jeep=dict(f='374e85', L=4.9, n=16000, front='+z', r=roles(P=[5], G=[23], K=[1, 2, 3, 31], C=[4, 6, 7, 8, 9, 10, 12, 13, 17, 20, 27, 29, 30, 32, 34], L=[16, 18, 24, 25, 28], X=[0, 14, 15, 19, 35, 36], B=[33], I=[21], N=[11]), rad=.39, rule=jeep, wheels='swift'))
LOOK = dict(P=((1, 1, 1), .24, .22, 0), G=((.045, .065, .08), .05, .3, 0), K=((.105, .11, .115), .55, 0, 0), K2=((.05, .05, .055), .12, .2, 0), C=((.74, .755, .765), .2, .85, 0), T=((.085, .085, .095), .9, 0, 0), R=((.6, .61, .63), .35, .6, 0),
            H=((.74, .78, .82), .08, .45, 4), L=((.72, .045, .04), .2, 0, 8), B=((.93, .47, .08), .25, 0, 9), I=((.13, .13, .14), .8, 0, 0), S=((1, 1, 1), .24, .22, 0), S2=((1, 1, 1), .24, .22, 0), Y=((.6, .59, .55), .8, 0, 0), N=((.93, .78, .2), .5, 0, 0))
ROT = {'-z': np.eye(3), '+z': np.diag([-1., 1, -1]), '-x': np.array([[0, 0, -1.], [0, 1, 0], [1, 0, 0]])}
srgb = lambda x: np.clip(x, 0, 1) ** (1 / 2.2)


def parts_of(name, o, G):
    T = o; g = Glb(f"{G}/{T['f']}.glb"); R = ROT[T.get('front', '-z')]; V, N, M_, C = [], [], [], []
    from PIL import Image
    for _, m, P, Nn, uv, tri, vc in g.parts():
        role = T['r'].get(m, '')
        if role == 'X': continue
        V.append((P @ R.T)[tri]); N.append((Nn @ R.T)[tri]); M_.append(np.full(len(tri), m)); mt = g.j['materials'][m] if m >= 0 else {}; pb = mt.get('pbrMetallicRoughness', {}); c = np.ones((len(tri), 3, 3)) * np.array(pb.get('baseColorFactor', [1] * 4)[:3])
        tx = pb.get('baseColorTexture')
        if tx and role in ('', 'None'):
            im = g.image(tx['index']).convert('RGB'); im = np.asarray(im.resize((512, 512), Image.BOX), dtype=float) / 255; q = uv[tri]; c = c * im[(q[..., 1] % 1 * 511.9).astype(int), (q[..., 0] % 1 * 511.9).astype(int)] ** 2.2
        C.append(srgb(c))
    V, N, m, C = map(np.concatenate, (V, N, M_, C)); f = V.reshape(-1, 3); lo, hi = np.percentile(f, .03, 0), np.percentile(f, 99.97, 0); s = 4 / (hi[2] - lo[2]); V = (V - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) * s
    bad = (np.linalg.norm(np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]), axis=1) < 1e-12); V, N, m, C = V[~bad], np.nan_to_num(N[~bad]), m[~bad], C[~bad]
    return V, N, m, C


def comps(V):
    _, i = np.unique(np.round(V.reshape(-1, 3), 4), axis=0, return_inverse=True); T = i.reshape(-1, 3); n = i.max() + 1
    return connected_components(coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (n, n)), False)[1][T[:, 0]]


def build(name, G, TMP):
    o = M[name]; V, N, m, C = parts_of(name, o, G); c = V.mean(1); fn = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-15
    # Normals in the file decide which side is out.
    if name not in ('vespa',) : flip = (N.sum(1) * fn).sum(1) < -.2; fn[flip] *= -1; V[flip] = V[flip][:, ::-1]; N[flip] = N[flip][:, ::-1]; C[flip] = C[flip][:, ::-1]
    if name == 'batta':
        # Its windscreen leans out of the frame: set it back in.
        q = (m == 4) & (c[:, 1] > 1.13) & (c[:, 2] < -.9) & (V[..., 0].max(1) < .76) & (V[..., 0].min(1) > -.76) & (abs(c[:, 0]) < .74); w = V[q]; w[..., 1] = 1.29 + (w[..., 1] - 1.36) * 1.24; w[..., 2] = -1.52 + .71 * (w[..., 1] - 1.39) - .09 * (1 - (w[..., 0] / .75) ** 2); V[q] = w; c = V.mean(1)
    r = np.array([o['r'].get(k, '') if isinstance(o['r'].get(k, ''), str) else '=%d' % k for k in m], dtype=object); extra = []
    for k, v in o['r'].items():
        if not isinstance(v, str): C[m == k] = v; r[m == k] = ''
    if 'rule' in o: o['rule'](m, c, fn, r)
    if o.get('blue'): mean = C.mean(1); r[(mean[:, 2] > .35) & (mean[:, 2] > 1.7 * mean[:, 0]) & (mean[:, 2] > 1.7 * mean[:, 1])] = 'P'
    if o.get('hiace') or o.get('dio'):
        k = comps(V); n = np.bincount(k); lo = np.array([np.inf] * 3)[None].repeat(len(n), 0); hi = -lo; [np.minimum.at(lo, k, V[:, i]) for i in range(3)]; [np.maximum.at(hi, k, V[:, i]) for i in range(3)]; d = (hi - lo)[k]; mid = ((hi + lo) / 2)[k]; big = n[k]; near = lambda a, b, e=.06: abs(a - b) < e; is_ = lambda v: abs(big - v) < v * .035
    if o.get('hiace'):
        wheel = near(d[:, 1], .63, .03) & near(d[:, 2], .62, .04); r[wheel] = 'T'; r[near(d[:, 1], .4, .02) & near(d[:, 2], .38, .03) & (d[:, 0] < .22)] = 'R'; small = (big < 3000) & (r == 'P') & (d.max(1) < .5); r[small & (abs(mid[:, 0]) > .5) & (mid[:, 1] < .45)] = 'R'
        r[is_(4826)] = 'H'; r[is_(2144)] = 'L'; q = r == 'L'; b = V[q]
        for sd in (-1, 1): t = b[b[..., 0].mean(1) * sd > 0].reshape(-1, 3); a0, a1 = t.min(0) - .01, t.max(0) + .01; r[(r == 'P') & (V >= a0).all((1, 2)) & (V <= a1).all((1, 2))] = 'L'
        r[is_(4680)] = 'K'; r[is_(2244)] = 'K'; r[is_(1232)] = 'G'; r[small & (r == 'P') & (d.max(1) < .1)] = 'X'; r[small & (r == 'P') & (mid[:, 1] > .8) & (abs(mid[:, 0]) > .6)] = 'K'
    if o.get('dio'):
        r[:] = 'P'; ax = [(-1.485, .505), (1.335, .495)]
        for z, h in ax: w = (big > 1000) & (big < 1310) & near(mid[:, 2], z, .08); rad = np.hypot(c[:, 1] - h, c[:, 2] - z); r[w] = 'R'; r[w & (rad > .34)] = 'T'
        r[(big < 1200) & (r == 'P')] = 'K'; r[(big == 480) | (big == 240)] = 'K'; r[(big == 528)] = 'C'; main = big > 5000; r[main & (c[:, 2] > .2) & (c[:, 2] < 1.5) & (c[:, 1] > 1.36) & (fn[:, 1] > .25)] = 'K'; r[main & (c[:, 1] < .72)] = 'K'
        r[main & (c[:, 1] > .7) & (c[:, 1] < 1.0) & (abs(c[:, 2]) < .55) & (fn[:, 1] > .6)] = 'K'; r[main & (c[:, 2] > 1.8) & (c[:, 1] > 1.35) & (abs(c[:, 0]) < .2)] = 'L'; r[main & (c[:, 2] < -.75) & (c[:, 1] > 1.98) & (c[:, 1] < 2.22) & (abs(c[:, 0]) < .2)] = 'H'
    if name == 'vespa':
        for z, s in ((-1.5, 0), (1.35, 0)): pass
    if (r == 'N').any(): s_ = o['L'] / 4; print(name, 'plates', [np.round(V[(r == 'N') & (c[:, 2] * e > 0)].reshape(-1, 3).mean(0) * s_, 3).tolist() for e in (-1, 1) if ((r == 'N') & (c[:, 2] * e > 0)).any()]); r[r == 'N'] = 'X'
    keep = r != 'X'; V, N, C, r, fn, c = V[keep], N[keep], C[keep], r[keep], fn[keep], c[keep]
    for t in extra: q = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); q /= np.linalg.norm(q, axis=1, keepdims=True); V = np.concatenate([V, t]); N = np.concatenate([N, q[:, None].repeat(3, 1)]); C = np.concatenate([C, np.ones_like(t)]); r = np.concatenate([r, np.array(['G'] * len(t), dtype=object)]); fn = np.concatenate([fn, q]); c = np.concatenate([c, t.mean(1)])
    S = o['L'] / 4; V = V * S; c = c * S; bike = o.get('bike'); part = np.zeros(len(V), int); axle = np.zeros((len(V), 3))
    # Wheels: what is black and touches the ground, front and back, left and right.
    y = V[..., 1].min(1); info = []
    for front in (1, 0):
        for sd in ((-1, 1) if not bike or (name == 'tuk' and not front) else (0,)):
            q = ((c[:, 2] < 0) == bool(front)) & ((c[:, 0] * sd > .15) if sd else True)
            if name == 'vespa': q &= abs(c[:, 2]) > .45
            q &= y < y[q].min() + .035
            z = np.median(c[q][:, 2]); x = np.median(c[q][:, 0]) if sd else 0.
            tyre = (r == 'T') & (abs(c[:, 2] - z) < .5) & ((abs(c[:, 0] - x) < .3) if sd else True)
            if tyre.sum() > 50 and 'rad' not in o: v = V[tyre].reshape(-1, 3); lo, hi = np.percentile(v, 1, 0), np.percentile(v, 99, 0); R_ = (hi[2] - lo[2]) / 2; z = (hi[2] + lo[2]) / 2; w0, w1 = lo[0], hi[0]; h = R_ + max(0, v[:, 1].min())
            else: R_ = o.get('rad', .215); h = R_; w0, w1 = x - .09, x + .09
            rad = np.hypot(V[..., 1] - h, V[..., 2] - z).max(1); a = V[..., 0].min(1) > w0 - (.012 if bike else .035); b = V[..., 0].max(1) < w1 + (.012 if bike else .035); on = (rad < R_ * 1.035) & a & b & (r != 'P' if not o.get('blue') else True) & (r != 'I'); on |= tyre & (rad < R_ * 1.3)
            if 'rad' in o: r[on & (np.hypot(c[:, 1] - h, c[:, 2] - z) > R_ * (.76 if bike else .7)) ] = 'T'
            k = (W0 if front else W2) + (1 if sd > 0 else 0); part[on] = k; axle[on] = (h, z, 3 + (w0 + w1) / 2 if front else 1); info.append((round((w0 + w1) / 2, 3), round(h, 3), round(z, 3), round(R_, 3), int(on.sum())))
    if not bike:
        spot = lambda i: np.array([info[i][0], info[i][1], info[i][2]])
        if 'wheels' in o:
            # Wheels that do not survive thinning out come from a sister model, fitted to size.
            d = np.load(f"{TMP}/{o['wheels']}_wheels.npz", allow_pickle=True); keep = part < W0
            for x_, h_, z_, R2, _ in info: keep &= ~((np.hypot(V[..., 1] - h_, V[..., 2] - z_).max(1) < R2 * 1.02) & (c[:, 0] * np.sign(x_) > abs(x_) - .12) & (r != 'P'))
            V, N, C, r, fn, c, part, axle = (a[keep] for a in (V, N, C, r, fn, c, part, axle))
            for i in range(4):
                v = d[f'V{i}'] * info[i][3] + spot(i); q = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); q /= np.linalg.norm(q, axis=1, keepdims=True) + 1e-15; n_ = len(v)
                V, N, C, r, fn, c = (np.concatenate(z) for z in ((V, v), (N, d[f'N{i}']), (C, d[f'C{i}']), (r, d[f'r{i}']), (fn, q), (c, v.mean(1)))); part = np.r_[part, np.full(n_, W0 + i)]; axle = np.r_[axle, np.tile((info[i][1], info[i][2], 3 + info[i][0] if i < 2 else 1), (n_, 1))]
        else: np.savez(f'{TMP}/{name}_wheels.npz', **{k + str(i): v for i in range(4) for q in [part == W0 + i] for k, v in (('V', (V[q] - spot(i)) / info[i][3]), ('N', N[q]), ('C', C[q]), ('r', r[q]))})
    H = V[..., 1].max(); body = part == 0; W = np.percentile(abs(V[body & (r == 'P')][..., 0]), 99.5) if (r == 'P').any() else .4
    if not bike:
        zf, zr = info[0][2] - info[0][3] - .03, info[2][2] + info[2][3] + .03; g = r == 'G'; wind = g & (fn[:, 2] < -.25) & (abs(fn[:, 0]) < .6) & (c[:, 2] < .3) ; back = g & (fn[:, 2] > .2) & (abs(fn[:, 0]) < .6) & (c[:, 2] > -.6); part[g & (c[:, 0] < 0)] = GL; part[g & (c[:, 0] >= 0)] = GR; part[wind] = SCREEN; part[back] = RSCREEN
        solid = body & np.isin(r, ['P', 'K', 'C', 'N', '']); base = c[wind][:, 2].min() if wind.any() else -.9; belt = .58 if name not in ('batta', 'jeep', 'hiace') else (.72 if name == 'jeep' else .6)
        if name != 'batta': part[solid & (V[..., 2].max(1) > zr) & (c[:, 2] > zr) & (c[:, 1] < belt)] = REAR
        part[solid & (c[:, 2] < zf) & (c[:, 1] < belt)] = BUMPER; lid = body & (r == 'P') & (fn[:, 1] > .5) & (c[:, 1] > belt)
        if name not in ('hiace', 'batta'): part[lid & (c[:, 2] < base + .02)] = BONNET
        if o.get('saloon'): part[lid & (c[:, 2] > c[back][:, 2].max() - .02)] = BOOT
        side = np.percentile(abs(V[body & (r == 'P') & (c[:, 1] < .75)][..., 0]), 99.7); mir = solid & (abs(V[..., 0]).max(1) > side + .035) & (c[:, 1] > .75) & (c[:, 2] < .1); part[mir & (c[:, 0] < 0)] = ML; part[mir & (c[:, 0] > 0)] = MR
    elif name == 'tuk': part[(part == 0) & (r == 'K') & (c[:, 1] > 1.05)] = EXTRA
    finish(name, V, N, C, r, fn, part, axle, o['n'], TMP, bike)


def shade(P, N, V, step, turns=110):
    """How open to the sky each point is (0 to 1), from depth pictures of the triangles V taken from many sides."""
    rng = np.random.default_rng(5); e1, e2 = V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]; area = np.linalg.norm(np.cross(e1, e2), axis=1) / 2; k = np.repeat(np.arange(len(V)), np.ceil(area / step ** 2 * 2.2).astype(int) + 1); a, b = rng.random((2, len(k))); f = a + b > 1; a[f], b[f] = 1 - a[f], 1 - b[f]
    S = V[k, 0] + e1[k] * a[:, None] + e2[k] * b[:, None]; top, tot = np.zeros(len(P)), np.zeros(len(P)); Q = P + N * step * 1.6
    for i in range(turns):
        y = 1 - (i + .5) / turns * 1.35; h = np.sqrt(max(0, 1 - y * y)); t = i * 2.399963; d = np.array([np.cos(t) * h, y, np.sin(t) * h]); u = np.cross(d, [0, 1, 0]); u /= np.linalg.norm(u); v = np.cross(u, d); w = np.clip(N @ d, 0, 1) * (1 if y > 0 else .45)
        sx, sy = S @ u, S @ v; x0, y0 = sx.min() - .5, sy.min() - .5; W = int((sx.max() - x0) / step) + 30; H = int((sy.max() - y0) / step) + 30; m = np.full(W * H, -1e9); np.maximum.at(m, ((sy - y0) / step).astype(int) * W + ((sx - x0) / step).astype(int), S @ d)
        ix = np.clip(((Q @ v - y0) / step).astype(int), 0, H - 1) * W + np.clip(((Q @ u - x0) / step).astype(int), 0, W - 1); top += w * (Q @ d >= m[ix] - step * .9); tot += w
    return top / np.maximum(tot, 1e-6)


def finish(name, V, N, C, r, fn, part, axle, count, TMP, bike=False, U=None, pics=(), step=.02, whole=()):
    """Thins the mesh out, welds it, bakes the soft shading and writes the file. Roles A0, A1 ... keep every triangle and use picture 0, 1 ..."""
    c = V.mean(1); U = np.zeros(V.shape[:2] + (2,)) if U is None else U
    # Groups that must not be merged: another role, another part.
    names = sorted(set(r)); rid = np.array([names.index(q) for q in r]); key = rid * 32 + part; groups = np.unique(key); size = {k: (key == k).sum() for k in groups}; jobs, stash = [], {}
    area = np.linalg.norm(np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]), axis=1) / 2; weight = {}
    for k in groups:
        q = key == k; w = area[q].sum() ** .6 * {'I': .15, 'G': .7, 'T': .8, 'R': 1.5, 'K': .8, 'K2': .8}.get(names[k // 32], 1.); weight[k] = w * (1 if size[k] > 40 else .5)
    want0 = {k: size[k] for k in groups if names[k // 32][:1] == 'A' or names[k // 32] in whole}
    left, want = float(count), dict(want0)
    for turn in range(6):
        rest = [k for k in groups if k not in want]; tot = sum(weight[k] for k in rest)
        for k in rest:
            if left * weight[k] / max(tot, 1e-9) >= size[k]: want[k] = size[k]
        left = count + sum(want0.values()) - sum(want.values())
    rest = [k for k in groups if k not in want]; tot = sum(weight[k] for k in rest)
    for k in rest: want[k] = max(12, int(left * weight[k] / tot))
    thin = [k for k in groups if k not in want0]
    for k in thin:
        q = V[key == k].reshape(-1, 3); u, first, inv = np.unique(np.round(q, 5), axis=0, return_index=True, return_inverse=True); b = f'{TMP}/{name}_{k}'; u.astype('<f4').tofile(b + '.pos'); inv.reshape(-1).astype('<u4').tofile(b + '.idx'); stash[k] = (u, inv.reshape(-1), N[key == k].reshape(-1, 3), C[key == k].reshape(-1, 3)); jobs.append(dict(pos=b + '.pos', idx=b + '.idx', out=b + '.out', target=int(want[k]), error=.05))
    def run(jobs, tag): p = f'{TMP}/{name}_{tag}.json'; json.dump(jobs, open(p, 'w')); return subprocess.run(['node', HERE + '/simplify.mjs', p], check=True, capture_output=True, text=True).stdout
    run(jobs, 'a'); out = []
    for k in want0:
        q = key == k; role = names[k // 32]; look = LOOK.get(role, (0, .8, 0, 0))
        n = N[q]; bad = np.linalg.norm(n, axis=2) < .5; n[bad] = np.broadcast_to(fn[q][:, None], n.shape)[bad]; away = (n * fn[q][:, None]).sum(2) < 0; n[away] *= -1
        out.append((role, V[q], n, np.broadcast_to(np.array(look[0]), V[q].shape) if role == 'Y' else C[q], *look[1:], k % 32, axle[q][0], U[q]))
    for k in thin:
        u, inv, n0, c0 = stash[k]; T = np.fromfile(f'{TMP}/{name}_{k}.out', '<u4').reshape(-1, 3).astype(int); T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
        if not len(T): continue
        P = u[T]; f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); f /= np.linalg.norm(f, axis=1, keepdims=True) + 1e-15; order = np.argsort(inv, kind='stable'); start = np.searchsorted(inv[order], np.arange(len(u) + 1)); role = names[k // 32]; mean = np.zeros((len(u), 3)); np.add.at(mean, inv, c0); mean /= np.bincount(inv, minlength=len(u))[:, None]
        NN = np.zeros_like(P)
        for i, t in enumerate(T):
            for j in range(3): s = order[start[t[j]]:start[t[j] + 1]]; q = n0[s]; w = q @ f[i]; best = q[w >= min(max(.55, w.max() - .12), w.max())] if w.max() > .3 else f[i][None]; NN[i, j] = best.mean(0)
        if role in ('P', 'S', 'S2', 'G', 'Y') and not bike:
            # Big flat panels keep their own direction; only soft bends are smoothed, the larger face counting for more.
            w = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1); at = [[] for _ in u]; [at[v].append(i) for i, t in enumerate(T) for v in t]
            for i, t in enumerate(T):
                for j in range(3): a = np.array(at[t[j]]); a = a[f[a] @ f[i] > .8]; NN[i, j] = (f[a] * w[a, None]).sum(0)
        NN /= np.linalg.norm(NN, axis=2, keepdims=True) + 1e-12; look = LOOK.get(role); col = np.broadcast_to(np.array(look[0]), P.shape) if look else mean[T]; lum = col.mean(); rough, metal, grp = look[1:] if look else (.5, .1, 0); ax = axle[key == k][0]
        out.append((role, P, NN, col, rough, metal, grp, k % 32, ax, None))
    order = {'P': 0, 'S': 1, 'S2': 2}; out.sort(key=lambda q: order.get(q[0], 3)); buf = {}; idx = []; vs = []; paints = [0, 0, 0]
    for role, P, NN, col, rough, metal, grp, pt, ax, uv in out:
        lay = int(role[1:]) + 1 if role[:1] == 'A' else 0
        for i in range(len(P)):
            for j in range(3):
                p = P[i, j]; t = tuple(uv[i, j]) if lay else (p[2], p[1]); g = grp + (1 if grp == 9 and p[0] > 0 else 0); h = (role, *np.round(p, 4), *np.round(NN[i, j] * 12), *np.round(col[i, j] * 24), rough, metal, g, pt, *ax, *(np.round(t, 4) if lay else ())); q = buf.get(h)
                if q is None:
                    q = buf[h] = len(vs); vs.append((p, NN[i, j], col[i, j], lay | int(rough * 255) << 8 | int(metal * 255) << 16 | g << 24, ax, pt, t))
                    if role in order: paints[order[role]] += 1
                idx.append(q)
    P = np.array([v[0] for v in vs], '<f4'); idx = np.array(idx, '<u4'); b = f'{TMP}/{name}_all'; P.tofile(b + '.pos'); idx.tofile(b + '.idx')
    lods = [idx]; log = run([dict(pos=b + '.pos', idx=b + '.idx', out=b + f'.l{i}', target=t, error=e) for i, t, e in ((1, len(idx) // 3 * .3, .06), (2, len(idx) // 3 * .09, .15))], 'b')
    for i in (1, 2): lods.append(np.fromfile(b + f'.l{i}', '<u4'))
    Nn = np.array([v[1] for v in vs], '<f4'); tan = np.cross(Nn, [0, 1, 0]); tan[np.linalg.norm(tan, axis=1) < .1] = [1, 0, 0]; tan /= np.linalg.norm(tan, axis=1, keepdims=True); tan = np.c_[tan, np.ones(len(tan))]; ao = .22 + .78 * shade(P, Nn / (np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9), P[idx.reshape(-1, 3).astype(int)], step) ** .8; col = np.c_[np.array([v[2] for v in vs]), ao]
    cus = np.c_[np.array([v[4] for v in vs], float), np.array([v[5] for v in vs], float)]; pts = {int(k): [*map(float, P[cus[:, 3] == k].min(0)), *map(float, P[cus[:, 3] == k].max(0))] for k in np.unique(cus[:, 3]) if k}
    head = json.dumps(dict(nv=len(P), paint=int(paints[0]), paint2=int(sum(paints[:2])), paint3=int(sum(paints)), pics=list(pics), lods=[len(l) for l in lods], parts=pts, size=[float(x) for x in P.max(0) - P.min(0)])).encode()
    raw = struct.pack('<I', len(head)) + head + b' ' * (-len(head) % 4) + b''.join(a.astype(t).tobytes() for a, t in ((P, '<f4'), (Nn, '<f4'), (tan, '<f4'), (np.array([v[6] for v in vs]), '<f4'), (col, '<f4'), (np.array([v[3] for v in vs]), '<i4'), (cus, '<f4'), *((l.reshape(-1, 3)[:, ::-1], '<i4') for l in lods)))
    z = zlib.compress(raw, 9); open(HERE + f'/../assets/veh/{name}.bin', 'wb').write(struct.pack('<I', len(raw)) + z)
    print(f"{name}: {len(V)} -> {[len(l) // 3 for l in lods]} tris, {len(P)} verts ({paints} paint), size {np.round(P.max(0) - P.min(0), 2)}, parts {sorted(pts)}, {len(z) >> 10} KB", flush=True)


if __name__ == '__main__':
    for n in sys.argv[3:] or list(M): build(n, sys.argv[1], sys.argv[2])
