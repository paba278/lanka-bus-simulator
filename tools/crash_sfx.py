"""Builds the crash, skid and street-panic sounds from CC0 recordings (OpenGameArt, see README) and synthesis.
Usage: python -I crash_sfx.py FOLDER_WITH_UNPACKED_SOUNDS"""
import glob, os, sys, wave
import numpy as np, soundfile as sf
from scipy.signal import fftconvolve, resample_poly
R = 44100; SRC = sys.argv[1]; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); O = ROOT + '/assets/sfx/'
rng = np.random.default_rng(5); cache = {}


def load(n, rate=1.0):
    if n not in cache:
        f = glob.glob(f'{SRC}/*/{n}.*')[0]; x, r = sf.read(f, always_2d=True); x = x.mean(1)
        if r != R: x = resample_poly(x, R, r)
        cache[n] = x / (abs(x).max() + 1e-9)
    x = cache[n]
    return x if rate == 1 else np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)


def lay(d, x, at, gain):
    i = int(at * R); n = min(len(x), len(d) - i)
    if n > 0: d[i:i + n] += x[:n] * gain


def noise(n, lo, hi):
    f = np.fft.rfft(rng.standard_normal(n)); q = np.fft.rfftfreq(n, 1 / R); f *= np.exp(-(np.log(np.maximum(q, 1) / np.sqrt(lo * hi)) / np.log(hi / lo) * 1.6) ** 2); x = np.fft.irfft(f, n); return x / x.std()


def save(n, x, peak=.92, loop=False):
    if not loop: x = x * np.minimum(1, (len(x) - np.arange(len(x))) / 1500)
    x = x / abs(x).max() * peak
    with wave.open(O + n + '.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())


street = np.concatenate([[1], np.zeros(int(.031 * R)), .22 * rng.standard_normal(int(.7 * R)) * np.exp(-np.arange(int(.7 * R)) / R * 7)]) * 1.0
def out(x, drive=1.6): x = x / abs(x).max(); x = np.tanh(x * drive); w = fftconvolve(x, street)[:len(x)] * .05 + x; return w


def boom(d, at, f0, f1, k, g):
    t = np.arange(int(.6 * R)) / R; f = f1 + (f0 - f1) * np.exp(-t * 18); lay(d, np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t * k) * np.minimum(1, t / .002) + .35 * noise(len(t), 50, 240) * np.exp(-t * k * 1.6), at, g)


SHEET = ['metal_sheet_03', 'metal_sheet_06', 'metal_sheet_01', 'metal_sheet_04', 'metal_slam_01', 'metal_05', 'metal_08', 'metal_12', 'bfh1_metal_hit_03']
HARD = ['metal_slam_01', 'metal_07', 'metal_10', 'slam_02', 'slam_03', 'bfh1_hit_02', 'bfh1_hit_06']
GLASS = [f'bfh1_glass_breaking_0{i}' for i in range(1, 7)]; FALL = [f'bfh1_glass_falling_0{i}' for i in range(1, 5)] + ['glass_04', 'glass_05']
BITS = ['metal_falling_01', 'metal_falling_02', 'bfh1_metal_falling_01', 'bfh1_metal_falling_02', 'bfh1_metal_falling_03', 'bfh1_falling_04', 'bfh1_falling_07']
P = lambda a: a[rng.integers(len(a))]


def crash(length, heavy, grains, glass, bits):
    d = np.zeros(int(length * R)); boom(d, 0, 120, 34 + 14 * (1 - heavy), 7 + 6 * (1 - heavy), 1.5 * heavy + .5)
    if heavy > .7: lay(d, load('explosion', .72), 0, .55)
    for i in range(2 + int(heavy * 3)): lay(d, load(P(HARD), rng.uniform(.55, .85)), rng.uniform(0, .05), rng.uniform(.5, .9))
    for i in range(grains):   # metal folding up
        t = rng.beta(1.1, 3.2) * (.25 + .5 * heavy); lay(d, load(P(SHEET), rng.uniform(.5, 1.15)), t, rng.uniform(.2, .6) * (1 - t * .9))
    for i in range(glass): lay(d, load(P(GLASS), rng.uniform(.8, 1.1)), rng.uniform(.03, .16), rng.uniform(.4, .7))
    for i in range(glass * 3): lay(d, load(P(FALL), rng.uniform(.85, 1.25)), .2 + rng.beta(1, 2.5) * (length - .9), rng.uniform(.1, .3))
    for i in range(bits): lay(d, load(P(BITS), rng.uniform(.7, 1.1)), .3 + rng.random() * (length - 1.3), rng.uniform(.12, .35))
    return out(d, 1.5 + heavy)


save('crash_big1', crash(2.8, 1.0, 26, 3, 4)); save('crash_big2', crash(2.6, .9, 22, 2, 5)); save('crash_big3', crash(3.0, 1.0, 30, 4, 3))
save('crash_mid1', crash(1.7, .55, 12, 1, 2)); save('crash_mid2', crash(1.6, .5, 14, 1, 1)); save('crash_small1', crash(.8, .15, 4, 0, 0), .8); save('crash_small2', crash(.8, .2, 5, 0, 0), .8)
for k in (1, 2, 3):
    d = np.zeros(int(1.3 * R)); lay(d, load(GLASS[k * 2 - 1]), 0, .9); lay(d, load(GLASS[k * 2 - 2], .92), .02, .7)
    for i in range(8): lay(d, load(P(FALL), rng.uniform(.9, 1.3)), .12 + rng.random() * .7, rng.uniform(.12, .35))
    save(f'glass{k}', out(d, 1.2), .8)
    d = np.zeros(int(1.6 * R))
    for i in range(3): lay(d, load(P(BITS), rng.uniform(.75, 1.05)), i * rng.uniform(.15, .4), .8 / (i + 1))
    save(f'debris{k}', out(d, 1.2), .8)
    # Body against the front of the bus, then the road.
    d = np.zeros(int(.7 * R)); boom(d, 0, 110, 52, 16, 1.0); lay(d, load(['bfh1_hit_01', 'bfh1_hit_04', 'hit_04'][k - 1], .62), 0, .8); lay(d, load('slam_02', .8), .004, .35); n = int(.12 * R); lay(d, noise(n, 200, 1400) * np.exp(-np.arange(n) / R * 40), .002, .16)
    save(f'thud{k}', out(d, 1.6))
    d = np.zeros(int(.5 * R)); n = int(.3 * R); t = np.arange(n) / R; lay(d, noise(n, 300, 2600) * np.exp(-t * 26) * (1 + .6 * np.sin(2 * np.pi * 31 * t)), 0, .4); lay(d, load(['splash_02', 'splash_01', 'plop_02'][k - 1], .8), .01, .5); boom(d, 0, 90, 55, 26, .5)
    save(f'splat{k}', out(d, 1.2), .7)
d = np.zeros(int(1.3 * R)); lay(d, load('metal_12', .5), 0, .9); lay(d, load('gong_02', .45), .02, .35); lay(d, load('metal_falling_01', .6), .45, .7); boom(d, .5, 80, 40, 9, .6); save('pole', out(d))
for k, n in enumerate(['sfx100v2_footstep_01', 'sfx100v2_footstep_02']): save(f'step{k + 1}', load(n), .6)


def loop(x, fade=.25):
    n = int(fade * R); a = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a); return y


# Metal dragged along: gritty noise with a few wandering resonances.
n = int(2.3 * R); t = np.arange(n) / R; g = .55 + .45 * np.clip(noise(n, 6, 40), -1.5, 1.5) / 1.5; x = noise(n, 500, 5200) * g * .5 + noise(n, 90, 420) * .35
for f in (412, 731, 1180, 1873, 2710): ph = np.cumsum(f * (1 + .012 * np.interp(t, np.linspace(0, t[-1], 60), rng.standard_normal(60)))) / R; x += np.sin(2 * np.pi * ph) * np.clip(noise(n, 4, 25), 0, 2) * .28
save('scrape', loop(np.tanh(x * .9)), .8, True)
# Tyres sliding: several squealing notes close together, over a rush of rubber.
n = int(2.0 * R); t = np.arange(n) / R; x = noise(n, 700, 4200) * .35
for f, a in ((742, 1), (768, .8), (1015, .7), (1057, .45), (1490, .35), (2050, .18)):
    ph = np.cumsum(f * (1 + .02 * np.interp(t, np.linspace(0, t[-1], 40), rng.standard_normal(40)))) / R; s = np.sin(2 * np.pi * ph + 1.2 * np.sin(2 * np.pi * ph * .5)); x += np.tanh(s * 2) * a * (.7 + .3 * np.interp(t, np.linspace(0, t[-1], 50), rng.standard_normal(50).clip(-1, 1)))
save('skid', loop(np.tanh(x * .55)), .7, True)
# People shouting over each other after an accident.
n = int(7.0 * R); d = np.zeros(n + R * 3)
for i, k in enumerate(['by_scream', 'sc_god', 'by_run', 'sc_near', 'by_blood', 'con_amb', 'by_scream', 'by_police', 'by_hit', 'sc_kill', 'by_mad2', 'sc_god', 'by_hit2', 'ow_help', 'by_scream', 'by_blood']):
    x, r = sf.read(f'{ROOT}/assets/voice/{k}.wav'); x = np.interp(np.arange(0, len(x) - 1, r / R * rng.uniform(.93, 1.07)), np.arange(len(x)), x); lay(d, x, i * .43 + rng.random() * .3, rng.uniform(.25, .7))
d[:R * 3] += d[n:]; d = d[:n]; far = np.convolve(d, np.ones(5) / 5, 'same'); save('panic', np.tanh(fftconvolve(np.concatenate([far, far]), street)[n:2 * n] * .16 + far * .8), .8, True)
for f in sorted(glob.glob(O + '*.wav')):
    if any(k in f for k in ('crash_', 'glass', 'debris', 'thud', 'splat', 'pole', 'scrape', 'skid', 'panic', 'step')):
        x, r = sf.read(f); print(os.path.basename(f), f'{len(x) / r:.1f}s rms {np.sqrt((x * x).mean()):.2f}', end=' | ')
