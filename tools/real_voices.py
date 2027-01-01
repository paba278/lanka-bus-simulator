"""Cuts the recordings of a real conductor (freesound.org, "edranil", CC0: sounds 338167 to 338171) into lines for the game.
Usage: python -I tools/real_voices.py FOLDER_WITH_MP3 OUT_FOLDER"""
import sys, wave
import numpy as np, soundfile as sf
from scipy.signal import resample_poly
R = 24000
# line: file, [from, to] seconds, joined with a short breath
CUT = dict(con_real1=('c167', [(0, 3.15)]), con_real2=('c167', [(3.85, 7.15)]), con_real3=('c168', [(.45, 3.2)]), con_real4=('c168', [(3.4, 4.65), (5.55, 6.8)]),
           con_real5=('c169', [(.4, 2.7), (3.4, 4.5)]), con_real6=('c169', [(9.0, 12.4)]), con_real7=('c169', [(5.55, 7.2), (12.7, 14.45)]),
           con_real_kadawatha=('c170', [(0, 2.5)]), con_real_money=('c171', [(.35, 1.4)]))


def load(p):
    x, r = sf.read(p); x = x.mean(1) if x.ndim > 1 else x
    return resample_poly(x, R, r)


def clean(x):
    """Takes the drone of the bus away: what is always there, frequency by frequency, is turned down."""
    n, h = 1024, 256; w = np.hanning(n + 1)[:-1]; x = np.concatenate([np.zeros(n), x, np.zeros(n)])
    F = np.array([np.fft.rfft(x[i:i + n] * w) for i in range(0, len(x) - n, h)]); P = abs(F) ** 2
    noise = np.percentile(P[4:-4], 22, axis=0) * 1.9
    g = np.clip(1 - 1.5 * noise / (P + 1e-12), .07, 1)
    # Smoothed over time and frequency, or it would tinkle.
    k = np.array([1, 2, 3, 2, 1]) / 9; g = np.apply_along_axis(lambda v: np.convolve(v, k, 'same'), 0, g); g = np.apply_along_axis(lambda v: np.convolve(v, k, 'same'), 1, g)
    q = np.fft.rfftfreq(n, 1 / R); g = g / (1 + (170 / np.maximum(q, 1)) ** 6) / (1 + (q / 7500) ** 8) * (1 + .5 * np.exp(-(np.log(np.maximum(q, 1) / 2600) / .6) ** 2))
    y = np.zeros(len(x)); s = np.zeros(len(x))
    for j, i in enumerate(range(0, len(x) - n, h)): y[i:i + n] += np.fft.irfft(F[j] * g[j], n) * w; s[i:i + n] += w * w
    return (y / np.maximum(s, .1))[n:-n]


if __name__ == '__main__':
    kept = {}
    for k, (f, cuts) in CUT.items():
        if f not in kept: kept[f] = clean(load(f'{sys.argv[1]}/{f}.mp3'))
        parts = []
        for a, b in cuts:
            s = kept[f][int(a * R):int(b * R)].copy(); m = len(s); s *= np.minimum(1, np.minimum(np.arange(m) / 400, (m - np.arange(m)) / 1500)); parts += [s, np.zeros(int(.12 * R))]
        x = np.concatenate(parts[:-1]); e = np.sqrt(np.convolve(x * x, np.ones(720) / 720, 'same')) + 1e-5; ref = np.percentile(e, 90)
        x = x * np.clip(e / ref, .05, None) ** (-.3 * np.clip(e / ref * 4, 0, 1))
        a = abs(x); r = np.sqrt((x[a > .1 * a.max()] ** 2).mean()); x = np.tanh(x / r * .2 * 1.1) * .97
        on = np.flatnonzero(abs(x) > .05); x = x[max(0, on[0] - 700):on[-1] + 2400]
        v = np.sqrt(np.convolve(x * x, np.ones(480) / 480, 'same')); db = lambda q: 20 * np.log10(np.percentile(v, q) + 1e-6)
        print(f'{k} {len(x) / R:.1f}s  speech {db(90):.0f} dB, quiet {db(8):.0f} dB, peak {abs(x).max():.2f}')
        with wave.open(f'{sys.argv[2]}/{k}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
