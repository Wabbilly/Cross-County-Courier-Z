"""Builds assets/audio from the sources: python3 build_sounds.py <folder with the .ogg sources> [name ...]   (no names = everything)
Writes the game's files, the runners-up (--alt=<folder>), CREDITS.md and data/sounds.json. Sources are fetched with fetch.py."""
import sys, os, json, datetime
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); ROOT = os.path.dirname(os.path.dirname(HERE))
import recipes as R
from dsp import *
TARGET = {'shot': -14.0, 'loop': -18.0}      # loudest tenth of a second of a one-shot, and the whole of a loop, LUFS
LONG = {'groan', 'big_groan', 'win', 'lose', 'depart', 'arrive', 'exit_ramp', 'boss_horn', 'horn', 'rammer_roar'}      # these are levelled over 0.4 s, as long sounds are heard

def finish(name, x, loop):
    if not loop:      # no dead air before it: it starts when it is called
        x = hp(x, 30); e = env(x, 3); s = max(0, int(np.argmax(e > e.max() * .03)) - int(.004 * SR)); x = fade(x[s:], .0015, .01)
    else:      # a loop has no beginning: the file starts where the wave is calmest, so the encoder's edges cannot be heard
        q = env(np.tile(x, 3), 1.5)[len(x):2 * len(x)] + 4 * np.abs(x - np.roll(x, 1)) + np.abs(x); x = np.roll(x, -int(np.argmin(q)))
    return level(x, TARGET['loop'] if loop else TARGET['shot'], None if loop else (.4 if name in LONG else .1), -4.0 if loop else -2.5)
def write(path, x, q):
    if len(x) < SR * .16: path += '.wav'; sf.write(path, x, SR, subtype='PCM_16')
    else:
        path += '.ogg'
        with sf.SoundFile(path, 'w', SR, 1, format='OGG', subtype='VORBIS', compression_level=q) as f:
            for i in range(0, len(x), 8192): f.write(x[i:i + 8192])      # (in pieces: libsndfile overflows its stack on one long block)
    return path
if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]; opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--'))
    R.DIR = args[0]; only = args[1:]; out = opt.get('out', ROOT + '/assets/audio'); alt = opt.get('alt', ''); os.makedirs(out, exist_ok=True)
    book = os.path.join(HERE, 'built.json'); B = json.load(open(book)) if os.path.exists(book) else {}
    for kind, table, where in (('', R.SOUNDS, out), ('B', getattr(R, 'B', {}), alt)):
        if not where: continue
        os.makedirs(where, exist_ok=True)
        for name, takes in table.items():
            if only and name not in only: continue
            loop = name in R.LOOPS
            for f in os.listdir(where):
                if f.rsplit('.', 1)[0] in [name] + [f'{name}_{i}' for i in range(1, 10)] or f.split('.')[0] in [name] + [f'{name}_{i}' for i in range(1, 10)]: os.remove(f'{where}/{f}')
            for n, take in enumerate(takes, 1):
                R.USED.clear(); R.NOTES.clear(); x = finish(name, take(), loop)
                p = write(f'{where}/{name}' + (f'_{n}' if len(takes) > 1 else ''), x, R.QUALITY.get(name, .5)); y, _ = sf.read(p); up = S.resample_poly(y, 4, 1)
                w = None if loop else (.4 if name in LONG else .1)
                key = kind + ('/' if kind else '') + os.path.basename(p)
                B[key] = {'name': name, 'take': n, 'from': sorted(set(R.USED)), 's': round(len(y) / SR, 2), 'lufs': round(loud(y, w), 1), 'peak': round(float(db(np.abs(up).max())), 1), 'bytes': os.path.getsize(p), 'loop': loop, 'made': datetime.date.today().isoformat()}
                c = np.abs(np.fft.rfft(y)) ** 2; fr = np.fft.rfftfreq(len(y), 1 / SR); cen = (c * fr).sum() / c.sum()
                ph = loud(hp(y, 450, 4), w) - loud(y, w)
                print(f"{key:22s} {B[key]['s']:6.2f}s  {B[key]['lufs']:6.1f} LUFS  peak {B[key]['peak']:5.1f}  centre {cen:6.0f} Hz  phone {ph:5.1f}  {B[key]['bytes'] // 1024:4d} kB  {' '.join(B[key]['from'])}  {' '.join(R.NOTES)}")
    json.dump(dict(sorted(B.items())), open(book, 'w'), indent=1)
