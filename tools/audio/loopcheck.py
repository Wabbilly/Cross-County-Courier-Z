"""Plays every loop twice in a row and looks at the join: a click shows as a jump, a hole or a bump as a step in level, against what the loop does elsewhere."""
import sys, os, glob; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import *
from recipes import LOOPS
bad = 0
for f in sorted(glob.glob(sys.argv[1] + '/*')):
    n = os.path.basename(f).split('.')[0]
    if n.split('/')[-1] not in LOOPS: continue
    x, _ = sf.read(f); y = np.concatenate([x, x]); m = len(x); d = np.abs(np.diff(y, 2)); j = d[m - 4:m + 4].max() / np.percentile(d, 99.9); a = db(d[m - 4:m + 4].max() / x.std())
    e = db(env(y, 40)); w = int(.06 * SR); step = e[m - w:m + w]; mid = np.median(e); sp = e[w:m - w]; lo, hi = step.min() - mid, step.max() - mid
    ok = (j < 3 or a < -36) and lo > min(sp.min() - mid, -3) - 1.5 and hi < max(sp.max() - mid, 3) + 1.5; bad += not ok
    print(f"{n:18s} {m / SR:5.2f}s  jump {j:4.2f} ({a:4.0f} dB)  level at the join {lo:5.1f} to {hi:4.1f} dB, elsewhere {sp.min() - mid:5.1f} to {sp.max() - mid:4.1f}  {'ok' if ok else 'LOOK'}")
sys.exit(bad > 0)
