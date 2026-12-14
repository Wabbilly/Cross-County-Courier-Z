#!/usr/bin/env python3
"""Adds the palm channel to the Dev Tool's baked clip numbers (data/crew_anims.json).

    python3 clip_palms.py path/to/garage.html path/to/crew_anims.json out.json [--data crew_seated.json] [--against previous_garage.html]

Every channel already in the file is kept exactly as it is. Only <person>.L|R.palm is added or refreshed, sampled the way the
file was made: window.__rrz.sample(id, 12) for each clip in turn. Run it after changing how a hand is turned in garage.html
(palm(), onWheel, onGrip, the pistol rule in solveArm). --against also plays a previous garage.html the same way and prints the
largest difference on every other channel, which should be 0: a hand's turn must not move a joint.
"""
import sys, os, json, numpy as np
import common
src, oldp, outp = sys.argv[1:4]; old = json.load(open(oldp))
DATA = sys.argv[sys.argv.index('--data') + 1] if '--data' in sys.argv else None
PREV = sys.argv[sys.argv.index('--against') + 1] if '--against' in sys.argv else None

def run(page):
    common.prep(page, 'garage.html', hook=True, data=DATA); s = common.Session('garage.html', 'window.__rrz')
    out = [s.ev("id=>__rrz.sample(id,12)", oc['id']) for oc in old['clips']]; errs = list(s.errs); s.close(); return out, errs

new, errs = run(src); print('page errors', errs[:3])
if PREV:
    prev, _ = run(PREV); worst = 0
    for a, b in zip(prev, new):
        for part in ('tracks', 'fixed'):
            for k, v in a[part].items():
                nv = b['tracks'].get(k, b['fixed'].get(k)); x = np.array(v, float); y = np.array(nv, float)
                if x.size != y.size: x = np.resize(x, max(x.size, y.size)); y = np.resize(y, x.size)
                worst = max(worst, float(np.abs(x - y).max()))
    print('against the previous page, every channel but palm: largest difference', worst)
added = 0
for oc, c in zip(old['clips'], new):
    assert oc['id'] == c['id'] and oc['frames'] == c['frames'] and oc['fps'] == c['fps'], oc['id']
    for part in ('tracks', 'fixed'):
        for k in [k for k in oc[part] if k.endswith('.palm')]: del oc[part][k]
    for part in ('tracks', 'fixed'):
        for k, v in c[part].items():
            if k.endswith('.palm'): oc[part][k] = v; added += 1
ch = {}
for k, v in old['channels'].items():
    if k.endswith('.palm'): continue
    ch[k] = v
    if k.endswith('handDir'): ch['<person>.L|R.palm'] = "3: unit vector out of the palm, at right angles to handDir. A hand piece is laid with its Y along handDir and its X along this, so a hand on the wheel, a gun grip or a pistol closes round it"
old['channels'] = ch
json.dump(old, open(outp, 'w'), separators=(',', ':')); print('palm channels', added, '| bytes', os.path.getsize(outp), 'was', os.path.getsize(oldp))
