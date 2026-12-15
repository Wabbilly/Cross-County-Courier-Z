#!/usr/bin/env python3
"""Refreshes the arm channels of the Dev Tool's baked clip numbers (data/crew_anims.json).

    python3 clip_arms.py path/to/garage.html path/to/crew_anims.json out.json [--data crew_seated.json]

Run it after changing how a hand reaches, turns, opens or closes in garage.html (palm(), grip(), onWheel, onGrip, solveArm,
reach, the driver's torso assist in solveAll).

Everything a hand change cannot touch (the gunner's and passengers' torso and head, every node channel) is kept from the file
as it is. The arms (shoulder, elbow, wrist, handDir, palm, grip) and the driver's torso, hips and head (he turns and leans a
little when a hand on the wheel is out of reach) are sampled again with window.__rrz.sample(id, 12).

A clip's first frames carry a little of whatever the page was doing before it, so each clip is sampled twice, straight after
the clip before it and from rest, and the sampling that best reproduces the kept channels is the one used. The script prints
any clip where even that one differs from the kept channels by more than 0.012.
"""
import sys, os, json, numpy as np
import common
src, oldp, outp = sys.argv[1:4]; old = json.load(open(oldp))
DATA = sys.argv[sys.argv.index('--data') + 1] if '--data' in sys.argv else None
ARM = ('.shoulder', '.elbow', '.wrist', '.handDir', '.palm', '.grip')
fresh = lambda k: k.endswith(ARM) or k in ('driver.torso', 'driver.hips', 'driver.head')

def run(settle):
    common.prep(src, 'garage.html', hook=True, data=DATA); s = common.Session('garage.html', 'window.__rrz')
    js = "id=>{const R=__rrz;%sreturn R.sample(id,12)}" % ("R.startClip('none');for(let i=0;i<120;i++)R.frame(.05,true);" if settle else "")
    out = [s.ev(js, oc['id']) for oc in old['clips']]; errs = list(s.errs); s.close(); return out, errs

A, e1 = run(False); B, e2 = run(True); print('page errors', e1[:2], e2[:2])

def miss(oc, c):
    w = 0
    for part in ('tracks', 'fixed'):
        for k, v in oc[part].items():
            if fresh(k): continue
            nv = c['tracks'].get(k, c['fixed'].get(k)); x = np.array(v, float); y = np.array(nv, float)
            if x.size != y.size: x = np.resize(x, max(x.size, y.size)); y = np.resize(y, x.size)
            w = max(w, float(np.abs(x - y).max()))
    return w

worst = 0; n = 0
for oc, a, b in zip(old['clips'], A, B):
    assert oc['id'] == a['id'] and oc['frames'] == a['frames'] == b['frames'], oc['id']
    ma, mb = miss(oc, a), miss(oc, b); c = a if ma <= mb else b; worst = max(worst, min(ma, mb))
    if min(ma, mb) > .012: print('  %-8s kept channels differ from the sampling used by %.3f (after the last clip %.3f, from rest %.3f)' % (oc['id'], min(ma, mb), ma, mb))
    for part in ('tracks', 'fixed'):
        for k in [k for k in oc[part] if fresh(k)]: del oc[part][k]
    for part in ('tracks', 'fixed'):
        for k, v in c[part].items():
            if fresh(k): oc[part][k] = v; n += 1
print('channels refreshed', n, '| kept channels against the sampling used: largest difference', round(worst, 3))
ch = {}
for k, v in old['channels'].items():
    if k.endswith(('.palm', '.grip')): continue
    ch[k] = v
    if k.endswith('handDir'):
        ch['<person>.L|R.palm'] = "3: unit vector out of the palm, at right angles to handDir. A hand piece is laid with its Y along handDir and its X along this, so a hand on the wheel, a gun grip or a pistol closes round it"
        ch['<person>.L|R.grip'] = "1: 1 while the hand is closed on something (the wheel, a gun grip, a pistol, a fist), 0 while it is open. The baked leads show their closed or their open hand mesh by this"
old['channels'] = ch
json.dump(old, open(outp, 'w'), separators=(',', ':')); print('bytes', os.path.getsize(outp), 'was', os.path.getsize(oldp))
