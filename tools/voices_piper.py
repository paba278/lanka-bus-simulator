"""Makes every voice with the Piper Sinhala voice (Google recordings, CC BY-SA 4.0). All its speakers are women; men are made by
lowering the throat (formants) a little and the pitch more, period by period, so the speech stays clean.
Usage: python voices_piper.py MODEL.onnx [line ...]"""
import concurrent.futures as cf, io, os, sys, wave
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from voices import L, OUT, REAL, finish
R = 22050
# speaker, size of the throat (below 1 is bigger), pitch in Hz (0 leaves it), pace (below 1 is quicker), how raised
V = dict(con=(3, .87, 158, .88, .6), pol=(5, .80, 112, .92, .55), drv=(2, .85, 128, .95, .3), a=(4, .83, 132, .9, .6), b=(6, .86, 142, .9, .6), c=(5, .82, 118, .94, .5), d=(2, .88, 156, .88, .6),
         w=(1, 1, 0, .92, .5), x=(0, .97, 0, .95, .4), y=(8, 1.02, 0, .9, .6),
         # Passengers: the same people, talking and not shouting.
         pw=(1, 1, 0, 1.03, .1), px=(0, .97, 0, 1.03, .1), py=(8, 1.02, 0, 1.0, .1), pb=(6, .86, 132, 1.0, .1), pc=(5, .82, 110, 1.02, .1), pd=(2, .88, 145, 1.0, .1))


def track(x):
    """Length of each voice period every 5 ms, 0 where there is no voice."""
    h, w = R // 200, int(R * .04); T = np.zeros(len(x) // h + 1); lo, hi = R // 420, R // 90; pw = np.sqrt((x ** 2).mean())
    for i in range(len(T)):
        s = x[max(0, i * h - w // 2):i * h + w // 2]
        if len(s) < w * .7 or np.sqrt((s ** 2).mean()) < pw * .12: continue
        s = s - s.mean(); n = len(s); a = np.fft.irfft(abs(np.fft.rfft(s * np.hanning(n), 4 * w)) ** 2)[:hi + 1]; a = a / (a[0] + 1e-9) / (1 - np.arange(hi + 1) / n * .8)
        k = lo + int(np.argmax(a[lo:hi])); first = next((j for j in range(lo + 1, k + 1) if a[j] > .88 * a[k] and a[j] >= a[j - 1] and a[j] >= a[min(hi, j + 1)]), k)
        if a[k] > .42: T[i] = first
    out = T.copy()      # single odd values are replaced by their neighbours'
    for i in range(2, len(T) - 2):
        q = T[i - 2:i + 3]; q = q[q > 0]
        if len(q) >= 3 and T[i]: out[i] = np.median(q)
    return out, h


def repitch(x, ratio):
    """Moves the pitch by ratio and leaves everything else (pitch-synchronous overlap and add)."""
    T, h = track(x); per = lambda t: T[min(len(T) - 1, int(t) // h)]
    marks, t = [], 200
    while t < len(x) - 400:
        p = per(t)
        if p:
            r = int(p * .22); a, b = max(0, int(t) - r), int(t) + r + 1; t = a + int(np.argmax(x[a:b])); marks.append((t, p, 1)); t += p
        else: marks.append((int(t), 160, 0)); t += 160
    at = np.array([m[0] for m in marks]); y = np.zeros(len(x) + 2000); g = np.zeros_like(y); t = float(at[0])
    while t < at[-1]:
        m, p, v = marks[int(np.argmin(abs(at - t)))]; p = int(p); a, b = m - p, m + p
        if a >= 0 and b < len(x):
            w = np.hanning(2 * p); o = int(t) - p
            if o >= 0: y[o:o + 2 * p] += x[a:b] * w; g[o:o + 2 * p] += w
        t += p / ratio if v else p
    return (y / np.maximum(g, .35))[:len(x)], T


def one(job):
    from piper import PiperVoice, SynthesisConfig
    model, ks = job; v = PiperVoice.load(model); r = []
    for k in ks:
        t, who = L[k]; sp, throat, hz, pace, up = V[who]; b = io.BytesIO()
        with wave.open(b, 'wb') as w: v.synthesize_wav(t, w, syn_config=SynthesisConfig(speaker_id=sp, length_scale=pace * throat, noise_scale=.62, noise_w_scale=.7))
        b.seek(0)
        with wave.open(b) as w: x = np.frombuffer(w.readframes(w.getnframes()), '<i2') / 32768
        n = int(len(x) / throat); x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
        if hz:
            T = track(x)[0]; f = R / np.median(T[T > 0]) if (T > 0).any() else hz; x = repitch(x, np.clip(hz / f, .5, 1.3))[0]
        x = finish(x, R, 1.0, up); T = track(x)[0]
        with wave.open(OUT + k + '.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
        r.append(f'{k} {len(x) / R:.1f}s {R / np.median(T[T > 0]) if (T > 0).any() else 0:.0f}Hz clip{(abs(x) > .96).mean() * 100:.1f}%')
    return r


if __name__ == '__main__':
    ks = sys.argv[2:] or [k for k in L if k not in REAL]
    with cf.ProcessPoolExecutor(4) as e: print(*sum(e.map(one, [(sys.argv[1], ks[i::4]) for i in range(4)]), []), sep=' | ')
