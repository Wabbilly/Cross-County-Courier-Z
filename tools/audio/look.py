"""Contact sheet of sounds: waveform over spectrogram, with the numbers that matter. python3 look.py out.png file [file ...]"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import *
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
def sheet(out, files, cols=3, cap=None):
    rows = -(-len(files) // cols); fig, ax = plt.subplots(rows * 2, cols, figsize=(cols * 5.4, rows * 2.5), gridspec_kw={'height_ratios': [1, 1.5] * rows}, squeeze=False)
    for a in ax.flat: a.axis('off')
    for n, f in enumerate(files):
        x = load(f); r, c = divmod(n, cols); a, b = ax[2 * r][c], ax[2 * r + 1][c]; a.axis('on'); b.axis('on'); T = len(x) / SR
        if cap: x = x[:int(cap * SR)]
        t = np.arange(len(x)) / SR; s = max(1, len(x) // 4000); a.plot(t[::s], x[::s], lw=.4); a.set_xlim(0, t[-1]); a.set_yticks([]); a.tick_params(labelsize=6)
        clip = int((np.abs(x) > .985).sum()); on = onsets(x)
        a.set_title(f"{os.path.basename(f)} {T:.1f}s pk{db(np.abs(x).max()):.0f} L{loud(x):.0f}/{loud(x, None):.0f} fl{np.percentile(db(env(x, 50)), 5):.0f} clip{clip}", fontsize=7, pad=2)
        for o in on[:40]: a.axvline(o, color='r', lw=.4)
        b.specgram(x + 1e-9 * np.random.randn(len(x)), NFFT=1024, Fs=SR, noverlap=512, cmap='magma', vmin=-130, vmax=-30); b.set_yscale('symlog', linthresh=1000); b.set_ylim(40, 20000); b.tick_params(labelsize=5); b.set_xticks([])
    plt.tight_layout(pad=.3, h_pad=.2); plt.savefig(out, dpi=75); plt.close()
if __name__ == '__main__': sheet(sys.argv[1], sys.argv[2:])
