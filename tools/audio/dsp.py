"""Small audio toolbox for build_sounds.py and look.py: load, cut, filter, limit, level, loop. numpy and scipy only."""
import numpy as np, soundfile as sf
from scipy import signal as S
SR = 44100

def load(path):
    x, sr = sf.read(path, always_2d=True, dtype='float64')
    m = x.mean(1)
    best = x[:, int(np.argmax((x ** 2).mean(0)))]
    if (m ** 2).mean() < 0.5 * (best ** 2).mean(): m = best      # the two sides cancel: take the louder one
    if sr != SR:
        g = np.gcd(sr, SR); m = S.resample_poly(m, SR // g, sr // g)
    return m - m.mean()

def db(v): return 20 * np.log10(np.maximum(np.abs(v), 1e-9))
def hp(x, f, o=2): return S.sosfiltfilt(S.butter(o, f, 'hp', fs=SR, output='sos'), x)
def lp(x, f, o=2): return S.sosfiltfilt(S.butter(o, min(f, SR * .49), 'lp', fs=SR, output='sos'), x)
def bell(x, f, gain, q=1.0):
    A = 10 ** (gain / 40); w = 2 * np.pi * f / SR; a = np.sin(w) / (2 * q); c = np.cos(w)
    b = np.array([1 + a * A, -2 * c, 1 - a * A]); d = np.array([1 + a / A, -2 * c, 1 - a / A])
    return S.lfilter(b / d[0], d / d[0], x)
def shelf(x, f, gain, high=True):
    A = 10 ** (gain / 40); w = 2 * np.pi * f / SR; c = np.cos(w); a = np.sin(w) / 2 * np.sqrt(2); r = 2 * np.sqrt(A) * a; s = 1 if high else -1
    b = np.array([A * ((A + 1) + s * (A - 1) * c + r), -s * 2 * A * ((A - 1) + s * (A + 1) * c), A * ((A + 1) + s * (A - 1) * c - r)])
    d = np.array([(A + 1) - s * (A - 1) * c + r, s * 2 * ((A - 1) - s * (A + 1) * c), (A + 1) - s * (A - 1) * c - r])
    return S.lfilter(b / d[0], d / d[0], x)
def pitch(x, k):
    """k > 1: faster and higher, like a tape."""
    if abs(k - 1) < 1e-4: return x
    n = int(len(x) / k); t = np.arange(n) * k
    if k > 1: x = lp(x, SR * .46 / k, 6)
    return np.interp(t, np.arange(len(x)), x) if k < 1 and False else _sinc(x, t)
def _sinc(x, t):
    up = S.resample_poly(x, 4, 1); return np.interp(t * 4, np.arange(len(up)), up)
def fade(x, a=.002, b=.02):
    x = x.copy(); i = min(len(x) // 2, int(a * SR)); j = min(len(x) // 2, int(b * SR))
    if i: x[:i] *= np.sin(np.linspace(0, np.pi / 2, i)) ** 2
    if j: x[-j:] *= np.cos(np.linspace(0, np.pi / 2, j)) ** 2
    return x
def env(x, ms=10):
    n = max(1, int(ms / 1000 * SR)); return np.sqrt(np.maximum(S.fftconvolve(x ** 2, np.ones(n) / n, 'same'), 1e-14))
def onsets(x, gap=.12, over=12):
    e = db(env(x, 6)); slow = db(env(x, 120)); n = int(.01 * SR); d = e[2 * n:] - e[:-2 * n]
    out = []; last = -1e9; floor = np.percentile(e, 10) + 10; top = e.max() - 26
    for i in np.where((d > over) & (e[2 * n:] > max(floor, top)))[0]:
        if i - last > gap * SR: out.append(i + n); 
        last = i if i - last > gap * SR else last
    return np.array(out) / SR
def clean(x, quiet, amount=12):
    """Takes steady hiss and hum down by up to amount dB, learned from the quiet stretch (start, end) in seconds."""
    n = 2048; f, t, Z = S.stft(x, SR, nperseg=n, noverlap=n * 3 // 4)
    q = x[int(quiet[0] * SR):int(quiet[1] * SR)]; _, _, Q = S.stft(q, SR, nperseg=n, noverlap=n * 3 // 4)
    noise = np.sqrt((np.abs(Q) ** 2).mean(1, keepdims=True)) * 1.6
    g = np.clip(1 - (noise / np.maximum(np.abs(Z), 1e-12)) ** 2, 10 ** (-amount / 20), 1)
    g = S.medfilt2d(g, (3, 5)) if g.shape[1] > 5 else g
    return S.istft(Z * g, SR, nperseg=n, noverlap=n * 3 // 4)[1][:len(x)]
def kweight(x):
    y = S.lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, .73248077421585], x)
    return S.lfilter([1, -2, 1], [1, -1.99004745483398, .99007225036621], y)
def loud(x, win=.1):
    """Loudness (LUFS scale). win = the loudest stretch that long; None = the whole thing."""
    k = kweight(np.concatenate([x, np.zeros(int(.1 * SR))]))
    if win is None: return -.691 + 10 * np.log10((kweight(x) ** 2).mean() + 1e-12)
    n = int(win * SR); c = np.cumsum(np.concatenate([[0], k ** 2])); return -.691 + 10 * np.log10(max((c[n:] - c[:-n]).max() / n, 1e-12))
def limit(x, ceil=-1.5, look=.0015, rel=.04):
    """Look-ahead limiter: peaks are held under ceil, the rest is untouched."""
    c = 10 ** (ceil / 20); n = int(look * SR) * 2 + 1
    need = np.minimum(1, c / np.maximum(np.abs(x), 1e-9))
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    g = minimum_filter1d(need, n); r = np.exp(-1 / (rel * SR)); o = np.empty_like(g); h = 1.
    for i, v in enumerate(g):
        h = v if v < h else 1 - (1 - h) * r if 1 - (1 - h) * r < v else v
        o[i] = h
    return np.clip(x * uniform_filter1d(o, n // 2), -c, c)
def level(x, target, win=.1, ceil=-1.5):
    """To one loudness. Where the peaks are in the way they are limited, at most 9 dB, so a shot keeps its crack."""
    for _ in range(4):
        x = x * 10 ** ((target - loud(x, win)) / 20)
        over = db(np.abs(x).max()) - ceil
        if over > 9: x = x * 10 ** (-(over - 9) / 20)
        if over > 0: x = limit(x, ceil)
        if abs(loud(x, win) - target) < .2 or over > 9: break
    return x
def seam(x, a, b, cross=.08, search=.06):
    """A loop from a to b seconds: the end is moved to where it best lines up with the start, then blended into it."""
    n = int(cross * SR); i = int(a * SR); ref = x[i - n:i] if i >= n else None
    if ref is None: i += n; ref = x[i - n:i]
    lo = int((b - search) * SR); hi = min(len(x), int((b + search) * SR)); best = (-9, hi)
    seg = x[lo - n:hi]; c = S.correlate(seg, ref, 'valid', 'fft'); p = np.cumsum(np.concatenate([[0], seg ** 2])); pw = np.sqrt((p[n:] - p[:-n]) * (ref ** 2).sum() + 1e-12)
    r = c / pw[:len(c)]; j = lo + int(np.argmax(r)); rho = float(r.max())
    y = x[i:j].copy(); t = np.linspace(0, 1, n); tail = y[-n:]
    g = 1 / np.sqrt(t ** 2 + (1 - t) ** 2 + 2 * max(0, rho) * t * (1 - t))      # no dip and no bump in the blend, however alike the two are
    y[-n:] = (tail * (1 - t) + ref * t) * g
    return y, rho
def even(x, ms=400, amount=1.0):
    """Takes slow swells out of a loop."""
    e = np.sqrt(S.savgol_filter(np.maximum(env(x, ms) ** 2, 1e-10), 2 * (int(.2 * SR) // 2) + 1, 1)); e = np.maximum(e, e.mean() * .15); return x * (e.mean() / e) ** amount
def ridge(x, at, f, hop=.01, win=None, wide=.05):
    """Follows one clear harmonic of an engine, given its frequency f at one moment. Returns its frequency per hop, as times and Hz."""
    win = win or max(.12, 26 / f)      # long enough to keep the neighbouring harmonics out
    n = int(win * SR); h = int(hop * SR); w = np.hanning(n); N = 1 << 16; k = np.fft.rfftfreq(N, 1 / SR); M = (len(x) - n) // h; o = np.zeros(M)
    m0 = int(np.clip((at * SR - n / 2) / h, 0, M - 1))
    for d in (1, -1):
        p = f; v = 0.; i = m0
        while 0 <= i < M:
            c = p + v * .6; a, b = np.searchsorted(k, [c * (1 - wide), c * (1 + wide)]); m = np.abs(np.fft.rfft(x[i * h:i * h + n] * w, N))[a:b]
            j = k[a:b]; g = m * np.exp(-((j - c) / (c * wide * .6)) ** 2); z = float(j[int(np.argmax(g))]); v = .7 * v + .3 * (z - p); p = z; o[i] = p; i += d
    o = S.medfilt(o, 5); o = S.savgol_filter(o, min(9, M // 2 * 2 - 1), 2)
    return (np.arange(M) * h + n / 2) / SR, o
def hold(x, at, f, flat=1.0, to=None):
    """A rev turned into one held note: the recording is played faster or slower against its own change of pitch, then swells are evened out."""
    t, o = ridge(x, at, f); mid = to or np.median(o); rate = np.interp(np.arange(len(x)) / SR, t, o / mid); pos = np.cumsum(rate) / SR
    want = np.arange(0, pos[-1], 1 / SR); y = _sinc(x, np.interp(want, pos, np.arange(len(x))))
    return (even(y, 300, flat) if flat else y), o
