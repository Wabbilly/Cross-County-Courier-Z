"""Packs the sounds for the Dev Tool: python3 sheets.py <folder with the runners-up (what build_sounds.py --alt= wrote)> <output folder>
One MP3 per group for single sounds, one WAV per group for loops (so they close without a gap; browsers cannot all play Ogg). data/sounds.json says where in which sheet each one is.
Publish the output folder's data/ and assets/ to the Dev Tool as they are."""
import json, os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from dsp import *
alt, out = sys.argv[1:3]; os.makedirs(out + '/assets/audio', exist_ok=True); os.makedirs(out + '/data', exist_ok=True)
subprocess.run([sys.executable, HERE + '/credits.py', out + '/data'], check=True); D = json.load(open(out + '/data/sounds.json')); GAME = os.path.dirname(os.path.dirname(HERE)) + '/assets/audio/'
W = 32000
for g in D['groups']:
    key = g['n'].lower().split()[0]; pack = {True: [np.zeros(W // 10)], False: [np.zeros(SR // 10)]}; at = {True: W // 10, False: SR // 10}
    for s in g['s']:
        L = s['loop']; r = W if L else SR
        for k, where in (('f', GAME), ('b', os.path.dirname(alt.rstrip('/')) + '/')):
            res = []
            for f in s[k]:
                x, _ = sf.read(where + f)
                if L: n = round(len(x) * W / SR); x = S.resample(x, n)      # (a loop is resampled as a ring)
                res.append([key + ('.wav' if L else '.mp3'), round(at[L] / r, 5), round(len(x) / r, 5)]); pack[L] += [x, np.zeros(r // 10)]; at[L] += len(x) + r // 10
            s[k] = res
    for L in (True, False):
        if len(pack[L]) < 2: continue
        x = np.concatenate(pack[L]); p = f'{out}/assets/audio/{key}'
        if L: sf.write(p + '.wav', x, W, subtype='PCM_16')
        else:
            with tempfile.NamedTemporaryFile(suffix='.wav') as t: sf.write(t.name, x, SR); subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', t.name, '-c:a', 'libmp3lame', '-b:a', '128k', p + '.mp3'], check=True)
json.dump(D, open(out + '/data/sounds.json', 'w'), ensure_ascii=False, separators=(',', ':'))
