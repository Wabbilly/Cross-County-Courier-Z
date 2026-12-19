"""Measures a recorded minute of the game (tools/playtest/listen.tscn): python3 mixcheck.py /tmp/mix1.wav /tmp/mix1.json [picture.png]
For every stretch: how loud it is, on good speakers and on a phone's (nothing under 450 Hz), the highest peak, and how much of it the player's own warnings and guns stand above the engine."""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import *
x, sr = sf.read(sys.argv[1], always_2d=True); n = json.load(open(sys.argv[2])); m = n['marks'] + [[len(x) / sr, 'end']]
import collections
def L(y):
    from scipy.signal import resample_poly; g = np.gcd(sr, SR); return sum(10 ** (loud(resample_poly(y[:, c], SR // g, sr // g), None) / 10) for c in (0, 1))
print(f"{'':16s}{'from':>6s}{'LUFS':>7s}{'phone':>7s}{'peak':>7s}{'left':>7s}{'right':>7s}   sounds")
for (a, w), (b, _) in zip(m, m[1:]):
    y = x[int(a * sr):int(min(b, a + 9) * sr)]; h = np.stack([hp(y[:, c], 450, 4) for c in (0, 1)], 1); r = db(np.sqrt((y ** 2).mean(0)))
    c = collections.Counter(i for t, i, d in n['heard'] if a <= t < b); print(f"{w:16s}{a:6.1f}{10 * np.log10(L(y)):7.1f}{10 * np.log10(L(h)):7.1f}{db(np.abs(y).max()):7.1f}{r[0]:7.1f}{r[1]:7.1f}   {' '.join(f'{k}x{v}' for k, v in c.most_common(9))}")
print('whole: peak %.2f dB, samples at the ceiling %d, voices at most %d' % (db(np.abs(x).max()), (np.abs(x) > .998).sum(), n['voices']))
if len(sys.argv) > 3:
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    f, ax = plt.subplots(2, 1, figsize=(20, 8), height_ratios=(1, 2.4), sharex=True); t = np.arange(len(x)) / sr; ax[0].plot(t[::20], x[::20, 0], lw=.3); ax[0].plot(t[::20], x[::20, 1] - 1, lw=.3)
    ax[1].specgram(x.mean(1) + 1e-9 * np.random.randn(len(x)), NFFT=2048, Fs=sr, noverlap=1024, cmap='magma', vmin=-130, vmax=-40); ax[1].set_yscale('symlog', linthresh=800); ax[1].set_ylim(40, 18000)
    for a, w in m: [q.axvline(a, color='c', lw=.8) for q in ax]; ax[0].text(a, 1.05, w, fontsize=8)
    ax[0].set_xlim(0, t[-1]); plt.tight_layout(); plt.savefig(sys.argv[3], dpi=60)
