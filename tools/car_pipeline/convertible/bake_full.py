#!/usr/bin/env python3
"""FULL-SIZE VARIANT of bake_crew.py, for the convertible. No roof, so nobody is shrunk: both leads at the People tab's own size.
The driver sits low with his legs stretched out. The partner's legs are one piece with bones in it (P_Rig: pelvis, then thigh, shin and foot, left and right),
so the page can bend them: it is kept standing straight, and every point says which bones it goes with. His stances are in convertible/app.js (STANCE).
Person space here: metres, soles at y 0, x forward, z to the right. The notes below are from the seated bake this grew out of.

Seated-crew bake for the Dev Tool's Car tab (garage.html) and the Godot car export.

Step 2 of 2. Step 1 (extract.py) builds the two leads in people.html and dumps their rest-pose meshes to raw/, plus their
gloved hands and sunglasses on their own. This script fits those meshes to the Car tab's seated rig and cuts them into the
rig's rigid pieces (node names as garage.html and tools/car_pipeline give them):

    <name>            pelvis, legs and boots (never move); the driver's wrench and the gunner's canteen ride here, at the hip
    <name>_Upper      torso, collar, neck (turns about the hips)
    <name>_Head       head and hair, and <name>_Sunglasses (hidden until the sunglasses upgrade is fitted)
    <name>_ArmL_Up / _ArmL_Lo     upper arm and forearm (and R), laid between the IK joints every frame
    <name>_ArmL_Hand              a node laid along the hand, holding <..>_Hand_Bare and <..>_Hand_Gloved (one shows)

    python3 bake_crew.py raw/ out/crew_seated.json [--report report.json]

The rig is fixed (the clips, data/crew_anims.json and the game's crew_rig.gd depend on it), and it is much shorter than a
real seated adult: the cabin has 0.55 m from seat to roof. So the look is fitted to the rig, not the other way round:
  * everything from the People tab is scaled to about 0.82
  * the torso is shortened between the jacket hem and the shoulders (CFG.hem_y -> CFG.hem_to, shoulders -> 1.05)
  * arms are stretched along their length to the rig's bones (0.30 and 0.28) and keep their thickness
  * legs are bent into a low seat by blending the pelvis, thigh, shin and foot (static)
  * each hand is shaped as a grip round a bar where the rig puts whatever it holds (HAND below): palm over the bar, fingers
    wrapped under it, thumb closing from the other side. The page turns the hand so the palm faces what it holds.
  * jeans wear (vertex colours in the People tab) is folded into a small texture, because the game's car pipeline keeps
    textures and drops vertex colours. The faces are done the same way.
All numbers that shape the fit are in CFG, HAND and WHO below. Car space: x forward, y up, z toward the gun side.
Character space (people.html): x the character's left, y up, z forward.
Hand piece space: Y along the hand (wrist to fingers), X out of the palm, Z toward the thumb on a left hand (away from it on a right).
"""
import os, sys, json, io, ctypes, hashlib, base64, datetime
import numpy as np
from PIL import Image
import meshoptimizer as mo
from meshoptimizer._loader import lib as _lib

RAW, OUT = sys.argv[1], sys.argv[2]
REPORT = sys.argv[sys.argv.index('--report') + 1] if '--report' in sys.argv else None

# ------------------------------------------------------------------ the rig (from garage.html person() and reach())
RIG = dict(hips=np.array([0., .95, 0.]), sh=np.array([0., 1.445, .185]), l1=.30, l2=.28, hand=.075)
SEGS = ['pelvis', 'chest', 'head', 'uarmL', 'farmL', 'uarmR', 'farmR', 'thighL', 'shinL', 'thighR', 'shinR']
A = np.array([[0, 0, 1.], [0, 1, 0], [-1, 0, 0]])            # car = A @ character

CFG = dict(
    S=1.,                # overall scale of the People character
    S_head=1.,
    S_arm=1., S_hand=1.,
    lat=(1., 1.),       # sideways scale of the trunk at the waist and at the shoulders (the rig's shoulders are 0.34 apart)
    dep=1.,              # front-to-back scale of the trunk
    hem_to=.80,           # where the bottom edge of the jacket ends up (the seat cushion's top is 0.79)
    hip=(.012, .93),     # hip joints, x and y in the person's space
    thigh=94., thigh_out=5., shin=75., shin_out=1., foot=6.,   # degrees: thigh and shin swing forward from hanging, knees apart, toes up
    # geometric error (mm) allowed when thinning each piece: the face keeps the most, the legs under the dash the least
    simplify_mm=dict(H=.4, U=1.4, P=1.9, Up=1.5, Lo=1.5, Hand=.55, Shades=.8),
    # ...and per material where a piece's own figure would wreck small shapes (eyes) or waste triangles (hair, padding)
    simplify_mat=dict(eyeHi=0, iris=0, irisG=0, iris7=0, lipG=0, lidG=.05, lid7=.05, eyeW=.15, browG=.1, hair7=.1, earG=.35, ear7=.35, inG=.5, in7=.5,
                      hairGs=.8, hair7s=.6, afro=1.6, gold=.4, brass=.4, shell=.4, padIn=2.5, pad=1.5, bandana=.7, metal=.6, strap=1.0),
    untextured=('metal', 'boot', 'boot7'),   # their textures add nothing at this size; a flat colour saves a draw call each in the game
)
# The hand. Everything the crew holds (wheel rim, spade grips, pistol grip) sits HAND['c'] along the hand from the rig's wrist point and is
# about HAND['r'] thick, so the hand is shaped as a grip round a bar there: palm over it, fingers wrapped under, thumb closing from the other side.
HAND = dict(c=.0547, r=.016, y0=-.0233,      # the palm's heel starts this far behind the rig's wrist point
            palm=.88,                     # palm length factor (a slightly shorter palm puts the bar nearer the base of the fingers)
            Rp=.0345, Rf=(.0298, .0270),   # how far the middle of the palm and of the fingers (knuckle, tip) stay from the bar's centre
            Rt=.0310, thumb_out=.0233,     # the same for the thumb, and how far it moves out past the index finger before it wraps
            open_R=.087, heel=.2, wrist_len=1.4, wrist_thick=1.36, thumb_in=.0081, thumb_root=.014, cuff=(-.016, .020))
GUARD = dict(HAND, c=.0600, r=.0245, Rp=.0430, Rf=(.0383, .0355), Rt=.0395)      # his left hand: closed round a rifle's front grip, which is thicker  # share of the palm's length that rounds off into the heel; where a glove's cuff sits along the hand, either side of the wrist
# legs: hip = middle of the pelvis; yaw, tilt = how the pelvis is turned (plus yaw = to the left) and tipped forward; per foot: ankle, where the knee points, toes out, toes up
WHO = {
    'Crew_Driver': dict(src='greaser', head_y=1.545, hem_y=.937, drop=[('metal', 'pelvis', lambda c: c[:, 2] < -.1)],       # the wrench in his back pocket would be inside the seat
                        legs={'P': dict(hip=(0., 0., 0.), yaw=0., tilt=-14., L=((.800, -.120, -.115), (.25, 1., -.12), 7., 24.), R=((.770, -.125, .125), (.25, 1., .10), 8., 26.))}),
    'Crew_Gunner': dict(src='seventies', head_y=1.545, hem_y=.90, left_hand=GUARD, drop=[(m, 'pelvis', lambda c: c[:, 0] > .05) for m in ('olive', 'canvas', 'metal')],      # the canteen would poke through the turning jacket
                        legs={'P_Rig': 'rig'}),
}
ROOF = 1.342              # headliner height in the cabin

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rotz(d):
    c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.]])
def roty(d):
    c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c.item() if hasattr(c, 'item') else c]])
def unit(v):
    return v / np.linalg.norm(v)

def jac_normals(f, p, n, h=1e-4):
    """Normals of a surface pushed through the warp f: n' = J^-T n, with J by central differences."""
    J = np.zeros((len(p), 3, 3))
    for k in range(3):
        d = np.zeros(3); d[k] = h
        J[:, :, k] = (f(p + d) - f(p - d)) / (2 * h)
    out = np.einsum('nij,nj->ni', np.linalg.inv(J).transpose(0, 2, 1), n)
    if np.linalg.det(J[0]) < 0: out = -out
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)

# ------------------------------------------------------------------ the fits. All take normalised character coordinates q = p / sc
def fit_trunk(q, w):
    hem, s = w['hem_y'], CFG['S']
    y = q[:, 1]
    k = (RIG['sh'][1] - CFG['hem_to']) / (1.445 - hem)
    Y = np.where(y < 1.445, CFG['hem_to'] + (y - hem) * k, RIG['sh'][1] + (y - 1.445) * s)
    lean = (RIG['sh'][0] - RIG['hips'][0]) / (RIG['sh'][1] - RIG['hips'][1])
    xa = RIG['hips'][0] + np.clip(Y - RIG['hips'][1], -.06, .30) * lean
    lat = CFG['lat'][0] + (CFG['lat'][1] - CFG['lat'][0]) * sstep(1.0, 1.40, y) * (1 - sstep(1.47, 1.52, y))
    return np.stack([xa + CFG['dep'] * (q[:, 2] + .012), Y, -lat * q[:, 0]], 1)

def fit_head(q, w):
    c0 = np.array([0, w['c0y'], -.005])
    out = CFG['S_head'] * (q - c0) @ A.T + np.array([.007, w['head_y'], 0])
    if w.get('roof'):                       # tall hair presses against the headliner: a low dome instead of a ball
        yk = w['crown'] - .035; cx = -.05 - .025
        f = sstep(yk, yk + .03, out[:, 1])
        out[:, 0] = cx + (out[:, 0] - cx) * (1 - .13 * f); out[:, 2] *= (1 - .13 * f)
        L = np.maximum(w['roof'] - 3.0 * ((out[:, 0] - cx) ** 2 + out[:, 2] ** 2) - yk, .012)
        out[:, 1] = np.where(out[:, 1] > yk, yk + L * np.tanh((out[:, 1] - yk) / L), out[:, 1])
        # ...and against the top of the seat back behind it (0.045 m of give, fading out above the seat's top edge at 1.19)
        xk = -.165; f = sstep(1.24, 1.205, out[:, 1]); xb = xk - .045 * np.tanh((xk - out[:, 0]) / .045)
        out[:, 0] = np.where(out[:, 0] < xk, out[:, 0] + (xb - out[:, 0]) * f, out[:, 0])
    return out - np.array([.007, w['head_y'], 0])          # in the head node's own space

def bone_frame(a, b):
    """Axes of an arm piece in character space: Y from a to b, X toward the character's back, Z = X x Y."""
    y = unit(b - a); x = np.array([0, 0, -1.]); x = unit(x - y * x.dot(y)); z = np.cross(x, y)
    return np.stack([x, y, z])              # rows: local = R @ (q - a)

def fit_arm(q, a, b, L):
    R = bone_frame(a, b); l = (q - a) @ R.T; n = np.linalg.norm(b - a); t = l[:, 1]; s = CFG['S_arm']
    along = np.where(t < 0, t * s, np.where(t > n, L + (t - n) * s, t * (L / n)))      # stretch between the joints only, so the rounded ends stay round
    return np.stack([l[:, 0] * s, along - L / 2, l[:, 2] * s], 1)

def hand_curve(H):
    """The line the middle of the palm and fingers follows, in the hand's own plane: a = out of the palm, s = along the hand from the rig's wrist.
    Straight from the heel to where it meets the bar, then round the bar. Returns sigma (distance along), points, tangents, normals (toward the bar)."""
    P0 = np.array([0, H['y0']]); C = np.array([H.get('ca', 0.), H['c']]); dist = np.linalg.norm(C - P0)
    th0 = np.arctan2(P0[1] - C[1], P0[0] - C[0]) - np.arccos(H['Rp'] / dist); Lt = np.sqrt(dist ** 2 - H['Rp'] ** 2)
    d = (C + H['Rp'] * np.array([np.cos(th0), np.sin(th0)]) - P0) / Lt
    sig = np.linspace(-.08, .24, 1601); sk = H['knuckle']
    rho = H['Rp'] + (H['Rf'][0] - H['Rp']) * sstep(sk - .006, sk + .010, sig) + (H['Rf'][1] - H['Rf'][0]) * np.clip((sig - sk - .01) / .075, 0, 1)
    on = sig > Lt; th = th0 - np.concatenate([[0], np.cumsum(np.where(on[1:], np.diff(sig) / rho[1:], 0))])
    G = np.where(on[:, None], C + rho[:, None] * np.stack([np.cos(th), np.sin(th)], 1), P0 + sig[:, None] * d)
    T = np.gradient(G, sig, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True)
    N = np.stack([T[:, 1], -T[:, 0]], 1)                     # toward the bar
    return sig, G, T, N

def open_hand():
    """Numbers for the second hand shape, the open hand: the same palm as the grip (so it lies over a wheel rim or a gun grip without cutting it),
    with the fingers arched loosely over instead of wrapped round, and the thumb lying beside the index finger. Shown whenever a hand is not holding."""
    H = dict(HAND); P0 = np.array([0, H['y0']]); C = np.array([0, H['c']]); dist = np.linalg.norm(C - P0)
    th0 = np.arctan2(P0[1] - C[1], P0[0] - C[0]) - np.arccos(H['Rp'] / dist); u = np.array([np.cos(th0), np.sin(th0)])
    R = H['open_R']; Co = C + (H['Rp'] - R) * u                # a bigger circle touching the palm's line at the same place
    H.update(ca=Co[0], c=Co[1], Rp=R, Rf=(R - .003, R - .007), thumb='along'); return H

def fit_hands(q, nrm0, uv, tris, wr, el, k, H=None):
    """Shape one hand (all its triangles, any materials) into the grip. k = +1 left, -1 right.
    Out: positions for every vertex used, in the hand piece's space (Y along the hand, X out of the palm, Z toward the thumb on the left hand), and normals."""
    S = CFG['S_hand']; H = dict(H or HAND)
    y = unit(wr - el); x = np.array([-k, 0, 0.]); x = unit(x - y * x.dot(y)); z = np.cross(x, y)
    vi = np.unique(tris); loc = {v: i for i, v in enumerate(vi)}; T = np.vectorize(loc.get)(tris)
    l = (q[vi] - wr) @ np.stack([x, y, z]).T * S
    a, s, w = l[:, 0], l[:, 1], l[:, 2] * k                  # w: toward the thumb on either hand
    H['knuckle'] = .0896 * S * H['palm']
    sig, G, Tn, Nn = hand_curve(H)
    at = lambda v: (np.stack([np.interp(v, sig, G[:, 0]), np.interp(v, sig, G[:, 1])], 1), np.stack([np.interp(v, sig, Tn[:, 0]), np.interp(v, sig, Tn[:, 1])], 1),
                    np.stack([np.interp(v, sig, Nn[:, 0]), np.interp(v, sig, Nn[:, 1])], 1))
    # connected pieces: the palm, a glove's cuff, the thumb, and four fingers (each in one or two pieces)
    par = np.arange(len(vi))
    def find(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for t in T:
        r0 = find(t[0])
        for j in (1, 2): par[find(t[j])] = r0
    root = np.array([find(i) for i in range(len(vi))]); comps = [np.nonzero(root == r)[0] for r in np.unique(root)]
    out = np.zeros((len(vi), 3)); kind = {}
    for ci, c in enumerate(comps):
        smin, smax, ww = s[c].min(), s[c].max(), np.ptp(w[c])
        kind[ci] = 'cuff' if smax < .03 * S / .86 else 'palm' if (smin < .012 * S / .86 and ww > .04 * S / .86) else 'finger' if smin > .05 * S / .86 else 'thumb'
    def rings(c):                                             # a finger is rings of vertices along its length: ring middles, and each vertex's ring
        r = np.round(uv[vi[c], 1] * 1000).astype(int); ids, inv = np.unique(r, return_inverse=True)
        mid = np.stack([np.array([a[c][inv == i].mean(), s[c][inv == i].mean(), w[c][inv == i].mean()]) for i in range(len(ids))])
        return mid, inv
    for ci in kind:                                           # the tip of a thumb built in two pieces starts as far along as a finger, but further out
        if kind[ci] == 'finger' and rings(comps[ci])[0][0, 2] > .04 * S / .86: kind[ci] = 'thumb'
    thumbs = sorted([ci for ci in kind if kind[ci] == 'thumb'], key=lambda ci: s[comps[ci]].min())
    fing = [ci for ci in kind if kind[ci] == 'finger']; first = sorted([ci for ci in fing if s[comps[ci]].min() < .09 * S / .86], key=lambda ci: -rings(comps[ci])[0][0, 2])
    assert len(first) == 4 and sum(v == 'thumb' for v in kind.values()) >= 1, ('hand pieces changed in people.html', kind)
    base_w = [rings(comps[ci])[0][0, 2] for ci in first]
    for ci, c in enumerate(comps):
        if kind[ci] == 'palm':                                # the heel end, open where it met the forearm, is closed into a rounded heel
            # and thickened into a wrist that runs back into the sleeve, so no separate filler shows where the wrist bends
            sm = s[c].min(); s0 = sm + .02; sg = np.where(s[c] > 0, s[c] * H['palm'], s[c]); sg = np.where(s[c] < s0, sg - (s0 - s[c]) * (H['wrist_len'] - 1), sg); g, t, n = at(sg)
            pu = uv[vi[c]]; pu = pu[:, int(abs(np.corrcoef(pu[:, 1], s[c])[0, 1]) > abs(np.corrcoef(pu[:, 0], s[c])[0, 1]))]      # the palm's own lengthwise coordinate
            pu = (pu - pu[np.argmin(s[c])]) / (pu[np.argmax(s[c])] - pu[np.argmin(s[c])])
            end = pu < 1e-4; a0, w0 = a[c][end].mean(), w[c][end].mean(); hz = 1 - sstep(sm + .008, sm + .05, s[c])
            f = np.sqrt(1 - (1 - np.clip(pu / H['heel'], 0, 1)) ** 2)
            out[c, :2] = g + (a0 + (a[c] - a0) * f * (1 + (H['wrist_thick'] - 1) * hz))[:, None] * n; out[c, 2] = w0 + (w[c] - w0) * f
        elif kind[ci] == 'cuff':                              # a glove's cuff stays round the wrist joint, over the heel of the hand and the end of the sleeve
            u = (s[c] - s[c].min()) / np.ptp(s[c]); g, t, n = at(H['cuff'][0] + (H['cuff'][1] - H['cuff'][0]) * u - H['y0'])
            out[c, :2] = g + a[c][:, None] * n; out[c, 2] = w[c]
        elif kind[ci] == 'finger':
            mid, inv = rings(c); f = first[int(np.argmin([abs(mid[0, 2] - b) for b in base_w]))]
            m1 = rings(comps[f])[0]; l1 = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(m1, axis=0), axis=1))])
            l0 = 0 if f == ci else l1[np.argmin(np.linalg.norm(m1 - mid[0], axis=1))]
            ln = l0 + np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))])
            tg = np.gradient(mid[:, :2], axis=0); tg /= np.maximum(np.linalg.norm(tg, axis=1, keepdims=True), 1e-9); nr = np.stack([tg[:, 1], -tg[:, 0]], 1)
            o = np.stack([a[c], s[c]], 1) - mid[inv, :2]
            g, t, n = at(m1[0, 1] * H['palm'] + ln[inv])
            out[c, :2] = g + (m1[0, 0] + (o * nr[inv]).sum(1))[:, None] * n + (o * tg[inv]).sum(1)[:, None] * t
            out[c, 2] = w[c]
        else:                                                 # thumb: out past the index finger, then round the bar from the heel side
            mid, inv = rings(c); ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))])
            m1 = rings(comps[thumbs[0]])[0]; l1 = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(m1, axis=0), axis=1))])
            if ci != thumbs[0]: ln = ln + l1[np.argmin(np.linalg.norm(m1 - mid[0], axis=1))]
            tg = np.gradient(mid, axis=0); tg /= np.linalg.norm(tg, axis=1, keepdims=True)
            bk = np.array([-1., 0, 0]) - tg * (-tg[:, :1]); bk /= np.linalg.norm(bk, axis=1, keepdims=True); cr = np.cross(tg, bk)
            o = np.stack([a[c], s[c], w[c]], 1) - mid[inv]; ot, ob, oc = (o * tg[inv]).sum(1), (o * bk[inv]).sum(1), (o * cr[inv]).sum(1)
            C = np.array([H.get('ca', 0.), H['c']]); g0, t0, n0 = at(np.array([m1[0, 1] * H['palm']])); E = g0[0] + m1[0, 0] * n0[0]
            # its middle line: straight from its root inside the palm to where it meets the bar, then round the bar the opposite way to the fingers
            dE = np.linalg.norm(E - C); phE = np.arctan2(E[1] - C[1], E[0] - C[0]); phT = phE + np.arccos(min(1, H['Rt'] / dE)); Lt = np.sqrt(max(dE ** 2 - H['Rt'] ** 2, 1e-8))
            Tp = C + H['Rt'] * np.array([np.cos(phT), np.sin(phT)]); E = E - (Tp - E) / Lt * H['thumb_in']; Lt += H['thumb_in']; L = np.linspace(0, (l1[-1] + .03) * 1.4 + .02, 600)
            ph = phT + np.maximum(L - Lt, 0) / H['Rt']
            c2d = np.where((L < Lt)[:, None], E + (Tp - E) * (L / Lt)[:, None], C + H['Rt'] * np.stack([np.cos(ph), np.sin(ph)], 1)); tout = H['thumb_out']
            if H.get('thumb') == 'along':                     # open hand: from its root out to the edge of the palm beside the first knuckle, then on along the index finger, in the palm's own plane so it stays clear of whatever the hand is over
                sq = H['knuckle'] - .012; gq, tq, nq = at(np.array([sq])); Q = gq[0] + .004 * nq[0]; E = g0[0] + m1[0, 0] * n0[0]; E = E - unit(Q - E) * H['thumb_in']; Lt = np.linalg.norm(Q - E)
                g2, t2, n2 = at(sq + np.maximum(L - Lt, 0)); c2d = np.where((L < Lt)[:, None], E + (Q - E) * (L / Lt)[:, None], g2 + .004 * n2); tout = H['thumb_out'] + .005
            ctr = np.concatenate([c2d, (m1[0, 2] + tout * sstep(0, Lt, L))[:, None]], 1)
            tn = np.gradient(ctr, axis=0); tn /= np.linalg.norm(tn, axis=1, keepdims=True)
            b2 = np.concatenate([ctr[:, :2] - C, np.zeros((len(L), 1))], 1); b2 -= tn * (b2 * tn).sum(1, keepdims=True); b2 /= np.linalg.norm(b2, axis=1, keepdims=True); c2 = np.cross(tn, b2)
            cl = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ctr, axis=0), axis=1))])           # true distance along the new thumb line
            ip = lambda arr: np.stack([np.interp(ln[inv], cl, arr[:, j]) for j in range(3)], 1)
            rf = np.sqrt(1 - (1 - np.clip(ln[inv] / H['thumb_root'], 0, 1)) ** 2)[:, None]                 # its open root is closed into a rounded end, like the ball of the thumb
            out[c] = ip(ctr) + ot[:, None] * ip(tn) + (ob[:, None] * ip(b2) + oc[:, None] * ip(c2)) * rf
    P = np.stack([out[:, 0], out[:, 1] - RIG['hand'] / 2, out[:, 2] * k], 1)
    # normals from the new shape (smooth across each piece's seam), pointing out of each piece
    key = np.round(P * 2e5).astype(np.int64); _, wi = np.unique(key, axis=0, return_inverse=True); wi = wi.reshape(-1)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); acc = np.zeros((wi.max() + 1, 3))
    for j in range(3): np.add.at(acc, wi[T[:, j]], fn)
    N = acc[wi]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    if os.environ.get('HAND_DEBUG'): np.savez(os.environ['HAND_DEBUG'] + ('L' if k > 0 else 'R') + '_%d.npz' % len(vi), P=P, T=T, root=root, kinds=np.array([kind[ci] for ci in range(len(comps))]), a=a, s=s, w=w, uv=uv[vi])
    l0 = (q[vi] - wr) @ np.stack([x, y, z]).T; n0 = nrm0[vi] @ np.stack([x, y, z]).T; f0 = np.cross(l0[T[:, 1]] - l0[T[:, 0]], l0[T[:, 2]] - l0[T[:, 0]])
    for c in comps:                                           # a piece whose triangles were wound inward keeps its normals outward
        tm = np.isin(T[:, 0], c)
        if (f0[tm] * n0[T[tm, 0]]).sum() < 0: N[c] = -N[c]
    return vi, P, N

def leg_bones(w):
    """Affine (M, t) per bone, in the person's space: p' = M @ q + t. Hips, ankles and the way the knees point are given (WHO), the knees follow."""
    s, g = CFG['S'], w['pose']; Mp = roty(g['yaw']) @ rotz(-g['tilt']) @ (s * A); Jp = np.array(g['hip']); out = {'pelvis': (Mp, Jp - Mp @ np.array([0, .93, 0.]))}
    T = lambda b, v: out[b][0] @ v + out[b][1]
    def frame(up, front):
        y = unit(up); f = unit(front - y * y.dot(front)); return np.stack([f, y, np.cross(f, y)], 1)
    for k, Ls in ((1, 'L'), (-1, 'R')):
        hip, knee, ank = np.array([k * .092, .93, 0]), np.array([k * .098, .51, .012]), np.array([k * .1, .085, -.02]); to, pole, toe, up = g[Ls]
        H = T('pelvis', hip); E = np.array(to, float); l1, l2 = s * np.linalg.norm(knee - hip), s * np.linalg.norm(ank - knee); d = E - H; L = np.linalg.norm(d); n = d / L
        if L > l1 + l2 - 1e-3: print('  leg', Ls, 'is %.3f short' % (L - l1 - l2)); L = l1 + l2 - 1e-3; E = H + n * L
        x = (l1 ** 2 - l2 ** 2 + L ** 2) / (2 * L); p = np.array(pole, float); p = unit(p - n * n.dot(p)); K = H + n * x + p * np.sqrt(l1 ** 2 - x ** 2)
        fr = np.array([1., 0, 0]); Mt = frame(H - K, p) @ frame(A @ (hip - knee), fr).T @ (s * A); Ms = frame(K - E, p) @ frame(A @ (knee - ank), fr).T @ (s * A); Mf = roty(k * toe) @ rotz(up) @ (s * A)
        out['thigh' + Ls] = (Mt, H - Mt @ hip); out['shin' + Ls] = (Ms, K - Ms @ knee); out['foot' + Ls] = (Mf, E - Mf @ ank)
    return out

BONES = ['pelvis', 'thighL', 'shinL', 'footL', 'thighR', 'shinR', 'footR']
def rest_legs(q, nrm, si, sw):
    """The legs as they are built, standing straight, turned into the person's space; and how much each point goes with each of the BONES."""
    W = np.zeros((len(q), 7)); name = {0: 0, 1: 0, 11: 0, 12: 0, 7: 1, 8: 2, 9: 4, 10: 5}
    for j in range(4):
        for b, k in name.items():
            m = (si[:, j] == b) & (sw[:, j] > 0); wt = sw[m, j].astype(np.float64)
            if k in (2, 5): f = sstep(.20, .06, q[m, 1]); W[m, k] += wt * (1 - f); W[m, k + 1] += wt * f      # the foot turns at the ankle: blend down the boot shaft
            else: W[m, k] += wt
    return q @ A.T, nrm @ A.T, W / W.sum(1, keepdims=True)

def fit_legs(q, nrm, si, sw, seg, w):
    B = leg_bones(w)
    P = np.zeros_like(q); Mb = np.zeros((len(q), 3, 3)); tot = np.zeros(len(q))
    name = {0: 'pelvis', 1: 'pelvis', 11: 'pelvis', 12: 'pelvis', 7: 'thighL', 8: 'shinL', 9: 'thighR', 10: 'shinR'}
    for j in range(4):
        for b, nm in name.items():
            m = (si[:, j] == b) & (sw[:, j] > 0)
            if not m.any(): continue
            wt = sw[m, j].astype(np.float64)
            if nm.startswith('shin'):           # the foot turns at the ankle: blend down the boot shaft
                f = sstep(.20, .06, q[m, 1]); Ls = nm[-1]
                for bn, ww in ((nm, wt * (1 - f)), ('foot' + Ls, wt * f)):
                    M, t = B[bn]; P[m] += ww[:, None] * (q[m] @ M.T + t); Mb[m] += ww[:, None, None] * M; tot[m] += ww
            else:
                M, t = B[nm]; P[m] += wt[:, None] * (q[m] @ M.T + t); Mb[m] += wt[:, None, None] * M; tot[m] += wt
    P /= tot[:, None]; Mb /= tot[:, None, None]
    N = np.einsum('nij,nj->ni', np.linalg.inv(Mb).transpose(0, 2, 1), nrm)
    return P, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)

# ------------------------------------------------------------------ helpers: spheres, simplify
def ellipsoid(c, r, nu=14, nv=10):
    u, v = np.meshgrid(np.linspace(0, 2 * np.pi, nu + 1), np.linspace(0, np.pi, nv + 1))
    n = np.stack([np.sin(v) * np.cos(u), np.cos(v), np.sin(v) * np.sin(u)], -1).reshape(-1, 3)
    P = np.asarray(c) + n * np.asarray(r); N = n / np.asarray(r); N /= np.linalg.norm(N, axis=1, keepdims=True)
    uv = np.stack([u / (2 * np.pi), v / np.pi], -1).reshape(-1, 2)
    idx = []
    for i in range(nv):
        for j in range(nu):
            a = i * (nu + 1) + j; b = a + 1; c2 = a + nu + 1; d = c2 + 1
            idx += [a, b, c2, b, d, c2]
    return P, N, uv, np.array(idx, np.uint32).reshape(-1, 3)

_u32p, _f32p = ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_float)
_simp = _lib.meshopt_simplifyWithAttributes
_simp.restype = ctypes.c_size_t
_simp.argtypes = [_u32p, _u32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.c_size_t, _f32p, ctypes.c_size_t, _f32p, ctypes.c_size_t,
                  ctypes.POINTER(ctypes.c_ubyte), ctypes.c_size_t, ctypes.c_float, ctypes.c_uint, _f32p]

def lid(ring, c0, y, n=24):
    """A shallow dome closing a sleeve's opening exactly: ring = the opening's vertices about its middle c0 (x, z); the lid sits at height y and bulges toward the hand."""
    ang = np.arctan2(ring[:, 1], ring[:, 0]); rad = np.linalg.norm(ring, axis=1); th = (np.arange(n) + .5) / n * 2 * np.pi - np.pi
    r = np.full(n, np.nan); b = np.floor((ang + np.pi) / (2 * np.pi) * n).astype(int).clip(0, n - 1)
    for j in range(n):
        if (b == j).any(): r[j] = rad[b == j].min()
    ok = ~np.isnan(r); r = np.interp(th, np.concatenate([th[ok] - 2 * np.pi, th[ok], th[ok] + 2 * np.pi]), np.tile(r[ok], 3)) - .0006
    cs = np.stack([np.cos(th), np.sin(th)], 1); P = [[c0[0], y + .008, c0[1]]]; N = [[0, 1, 0]]
    for f, h, ny in ((.62, .0055, .93), (1., 0., .7)):
        P += [[c0[0] + f * r[j] * cs[j, 0], y + h, c0[1] + f * r[j] * cs[j, 1]] for j in range(n)]; N += [[cs[j, 0] * np.sqrt(1 - ny * ny), ny, cs[j, 1] * np.sqrt(1 - ny * ny)] for j in range(n)]
    T = []
    for j in range(n):
        k = (j + 1) % n; T += [[0, 1 + k, 1 + j], [1 + j, 1 + k, 1 + n + k], [1 + j, 1 + n + k, 1 + n + j]]
    P = np.array(P); T = np.array(T, np.uint32); fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    if fn[:, 1].sum() < 0: T = T[:, [0, 2, 1]]
    return P, np.array(N, float), np.tile([.5, .5], (len(P), 1)), T

def simplify(P, N, UV, C, tri, err, use_uv, use_col, W=None):
    """Weld, thin to an absolute error in metres, compact. Returns P, N, UV, C, tri."""
    key = [np.round(P * 1e5).astype(np.int64), np.round(N * 30).astype(np.int64)]
    if use_uv: key.append(np.round(UV * 2048).astype(np.int64))
    if use_col: key.append(np.round(C * 64).astype(np.int64))
    if W is not None: key.append(np.round(W * 64).astype(np.int64))
    _, first, inv = np.unique(np.concatenate(key, 1), axis=0, return_index=True, return_inverse=True)
    P, N, UV, C = P[first], N[first], UV[first], C[first]
    if W is not None: W = W[first]
    idx = inv.reshape(-1)[tri.reshape(-1)].astype(np.uint32)
    t = idx.reshape(-1, 3); t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]; idx = np.ascontiguousarray(t.reshape(-1))
    if err > 0 and len(idx) > 60:
        at = [N]; wt = [.5, .5, .5]
        if use_uv: at.append(UV); wt += [.4, .4]
        if use_col: at.append(C); wt += [.3, .3, .3]
        if W is not None: at.append(W); wt += [.35] * 7
        attrs = np.ascontiguousarray(np.concatenate(at, 1), np.float32); wts = np.array(wt, np.float32)
        dest = np.zeros(len(idx), np.uint32); Pc = np.ascontiguousarray(P, np.float32)
        n = _simp(dest.ctypes.data_as(_u32p), idx.ctypes.data_as(_u32p), len(idx), Pc.ctypes.data_as(_f32p), len(Pc), 12,
                  attrs.ctypes.data_as(_f32p), attrs.shape[1] * 4, wts.ctypes.data_as(_f32p), len(wts), None, 0, float(err), mo.SIMPLIFY_ERROR_ABSOLUTE, None)
        idx = dest[:n].copy()
    used, inv = np.unique(idx, return_inverse=True)
    return P[used], N[used], UV[used], C[used], inv.reshape(-1, 3).astype(np.uint32), (None if W is None else W[used])

# ------------------------------------------------------------------ bake one person
def srgb(x):
    x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - .055)

class Pack:
    """Collects textures and materials shared by everyone."""
    def __init__(self): self.tex, self.mats, self.blob, self._t, self._m, self.tex_bytes = [], [], bytearray(), {}, {}, 0
    def add_blob(self, b):
        while len(self.blob) % 4: self.blob.append(0)
        off = len(self.blob); self.blob += b; return off, len(b)
    def texture(self, png, rep, srgb_enc=True):
        k = hashlib.sha1(png).hexdigest() + str(rep)
        if k not in self._t:
            im = Image.open(io.BytesIO(png)).convert('RGB'); b = io.BytesIO(); im.save(b, 'JPEG', quality=88); jpg = b.getvalue()
            data, mime = (jpg, 'image/jpeg') if len(jpg) < len(png) else (png, 'image/png')
            self.tex_bytes += len(data); self._t[k] = len(self.tex)
            self.tex.append(dict(uri='data:%s;base64,%s' % (mime, base64.b64encode(data).decode()), w=im.width, h=im.height, rep=rep, srgb=srgb_enc))
        return self._t[k]
    def material(self, **m):
        k = json.dumps(m, sort_keys=True)
        if k not in self._m: self._m[k] = len(self.mats); self.mats.append(m)
        return self._m[k]

def load(src):
    D = np.load(f'{RAW}/{src}.npz'); meta = json.load(open(f'{RAW}/{src}.json')); sc = meta['sc']; K = dict(src=src, meta=meta)
    K['q'] = D['pos'].astype(np.float64) / sc; K['nrm'] = D['nor'].astype(np.float64); K['uv'] = D['uv'].astype(np.float64); K['col'] = D['col'].astype(np.float64)
    K['seg'], K['si'], K['sw'], K['tri'] = D['seg'], D['si'], D['sw'], D['idx']
    K['mt'] = np.zeros(len(K['tri']), np.int32)
    for i, m in enumerate(meta['mats']): K['mt'][m['start'] // 3:(m['start'] + m['count']) // 3] = i
    K['mname'] = [m['name'] for m in meta['mats']]; K['tseg'] = K['seg'][K['tri'][:, 0]]; K['cen'] = K['q'][K['tri']].mean(1)
    K['R'] = {k: np.array(v) / sc for k, v in meta['rest'].items()}
    return K

def denim_fade(pack, base_png):
    """Jeans: the People tab paints the wear per vertex over a twill texture. The game's car pipeline keeps textures and drops vertex colours,
    so here the two are folded into one small texture: across it the twill's diagonal lines, up it the wear (dark seams at the bottom, faded at the top)."""
    W, Hh = 64, 128; x = (np.arange(W) + .5) % 8
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    row = np.tile(np.array([0x3a, 0x52, 0x72]) / 255., (W, 1))
    for off, wd, rgb, al in ((0, 1.4, (120, 142, 172), .32), (4, 1.0, (26, 38, 58), .30)):
        cov = np.clip(wd - np.minimum(np.abs(x - off - .5), 8 - np.abs(x - off - .5)) * 1.0, 0, 1)[:, None] * al
        row = row * (1 - cov) + np.array(rgb) / 255. * cov
    t = (1 - (np.arange(Hh) + .5) / Hh - .5) / .45; t = np.clip(t, -1, 1)[:, None, None]
    mult = np.where(t >= 0, 1 + np.array([.75, .56, .40]) * t, 1 + .5 * t)
    im = Image.fromarray((srgb(lin(row)[None] * mult) * 255 + .5).astype(np.uint8)); b = io.BytesIO(); im.save(b, 'PNG')
    return pack.texture(b.getvalue(), [1, 1])

def denim_uv(uv, col):
    """Texture coordinates for denim_fade(): u runs across the twill lines (as the People tab's denim texture has them), v is the wear."""
    B = col.mean(1); t = np.where(B >= 1, (B - 1) / .57, (B - 1) / .5)
    return np.stack([16 * uv[:, 0] + 13.2 * uv[:, 1], .5 + .45 * np.clip(t, -1, 1)], 1)

def bake(name, w, pack, report):
    K = load(w['src']); q, nrm, uv, col, tri, mt, mname, tseg, cen, R = (K[k] for k in ('q', 'nrm', 'uv', 'col', 'tri', 'mt', 'mname', 'tseg', 'cen', 'R'))
    face_i = [i for i, n in enumerate(mname) if n.startswith('face')][0]
    # head placement: the chin lands on w['chin'], the skull's crown is measured for the hair press
    hv = np.unique(tri[(tseg == 2) & (mt == face_i)])
    w = dict(w); w['chin'] = q[hv, 1].min(); w['c0y'] = q[hv, 1].min() + (w['head_y'] - w['chin']) / CFG['S_head']; w['crown'] = w['head_y'] + CFG['S_head'] * (q[hv, 1].max() - w['c0y'])

    piece = np.full(len(tri), '', object)
    piece[tseg == 2] = 'H'; piece[tseg == 1] = 'U'
    piece[tseg == 0] = np.where(cen[tseg == 0, 1] >= w['hem_y'] - 1e-3, 'U', 'P')
    legm = np.array([n in ('denim', 'denimIn', 'cord', 'stitch') for n in mname])[mt]
    piece[(tseg == 0) & legm] = 'P'          # the strip of trousers showing under the belt stays with the legs: one draw call fewer on the torso
    for s in (7, 8, 9, 10): piece[tseg == s] = 'P'
    for s, Ls in ((3, 'L'), (5, 'R')): piece[tseg == s] = 'Arm%s_Up' % Ls
    for s, Ls in ((4, 'L'), (6, 'R')):
        hand = (tseg == s) & ((mt == face_i) | np.array([mname[i].startswith('glove') for i in mt]))
        piece[(tseg == s) & hand] = 'Arm%s_Hand' % Ls; piece[(tseg == s) & ~hand] = 'Arm%s_Lo' % Ls
    for mn, sg, fn in w.get('drop', []): piece[(np.array(mname)[mt] == mn) & (tseg == SEGS.index(sg)) & fn(cen)] = ''
    placed = []                               # gear moved to where it shows when he sits: (triangles, target, turn)
    for mn, sg, fn, to, turn in w.get('place', []):
        m = np.isin(np.array(mname)[mt], [mn] if isinstance(mn, str) else list(mn)) & (tseg == SEGS.index(sg))
        if fn is not None: m &= fn(cen)
        piece[m] = 'placed'; placed.append((m, np.array(to), turn))

    fits = {'U': lambda p: fit_trunk(p, w), 'H': lambda p: fit_head(p, w), 'Shades': lambda p: fit_head(p, w)}
    for k, Ls in ((1, 'L'), (-1, 'R')):
        fits['Arm%s_Up' % Ls] = (lambda p, a=R['sh' + Ls], b=R['el' + Ls]: fit_arm(p, a, b, RIG['l1']))
        fits['Arm%s_Lo' % Ls] = (lambda p, a=R['el' + Ls], b=R['wr' + Ls]: fit_arm(p, a, b, RIG['l2']))
    fade_tex = [None]

    def mat_id(Kx, i, pc):
        """The Car tab material for one of the People tab's: (index, uses a texture, uses vertex colours, texture coordinates to use or None)."""
        m = Kx['meta']['mats'][i]; src = Kx['src']
        if m['name'].startswith('face') and pc == 'H':      # the face's painted vertex colours become a texture (the game's car pipeline keeps textures, not vertex colours)
            g = np.full((59, 77, 3), np.nan); fv = hv; u, v = uv[fv, 0], uv[fv, 1]
            iv = np.round((1 - v) * 58).astype(int); iu = np.where((iv == 0) | (iv == 58), np.floor(u * 76 + 1e-4), np.round(u * 76)).astype(int).clip(0, 76)
            g[iv, iu] = np.array(m['color']) * col[fv]
            for r in (0, 58): g[r] = np.nanmean(g[r], axis=0)          # the sphere's poles (at the ears) are single points
            assert not np.isnan(g).any(), 'face grid changed in people.html'
            im = Image.fromarray((srgb(g) * 255 + .5).astype(np.uint8)).resize((256, 256), Image.BICUBIC)
            b = io.BytesIO(); im.save(b, 'PNG'); t = pack.texture(b.getvalue(), [1, 1])
            return pack.material(name='face', color=[1, 1, 1], rough=m['rough'], metal=m['metal'], side=m['side'], vc=False, tex=t), True, False, None
        if m['name'] == 'denim':
            if fade_tex[0] is None: fade_tex[0] = denim_fade(pack, None)
            return pack.material(name='denim', color=[1, 1, 1], rough=m['rough'], metal=m['metal'], side=m['side'], vc=False, tex=fade_tex[0]), True, False, denim_uv
        t = -1
        if m['tex'] >= 0 and m['name'] in CFG['untextured']:       # fold the texture's average colour into the material
            px = np.asarray(Image.open(f"{RAW}/{src}_tex{m['tex']}.png").convert('RGB'), np.float64) / 255
            lin = np.where(px <= .04045, px / 12.92, ((px + .055) / 1.055) ** 2.4).reshape(-1, 3).mean(0)
            m = dict(m, color=(np.array(m['color']) * lin).tolist(), tex=-1)
        if m['tex'] >= 0:
            t = pack.texture(open(f"{RAW}/{src}_tex{m['tex']}.png", 'rb').read(), Kx['meta']['tex'][m['tex']]['rep'], Kx['meta']['tex'][m['tex']]['enc'] == 3001)
        rough = m['rough']
        if t < 0 and m['metal'] < .2:            # plain materials: two finishes only (wet for the eyes, matte for the rest), so the game's
            rough = .3 if (m['type'] == 'MeshBasicMaterial' or rough < .4) else .7      # pipeline can fold each piece's plain parts into two draws
        d = dict(name=m['name'] if t >= 0 else 'plain', color=[round(c, 5) for c in m['color']], rough=rough, metal=m['metal'], side=m['side'], vc=bool(m['vc']), tex=t)      # the name tells the game's car pipeline which textures to keep (tools/car_pipeline/optimize_car.py)
        return pack.material(**d), t >= 0, bool(m['vc']), None

    def build(Kx, pc, tmask, extra=(), pre=None):
        """One rigid piece from the triangles in tmask of character Kx. pre = (vertex ids, positions, normals) when the shape was worked out beforehand."""
        subs = []; qx, nx, ux, cx, tx, mtx, mn = (Kx[k] for k in ('q', 'nrm', 'uv', 'col', 'tri', 'mt', 'mname'))
        for i in range(len(mn)):
            tm = tmask & (mtx == i); add = [e for e in extra if e[0] == i and Kx is K]
            if not tm.any() and not add: continue
            Wn = np.zeros((0, 7)) if pc == 'P_Rig' else None; Pn = np.zeros((0, 3)); Nn = np.zeros((0, 3)); UVn = np.zeros((0, 2)); Cn = np.zeros((0, 3)); T = np.zeros((0, 3), np.uint32)
            mid, use_uv, use_col, uvf = mat_id(Kx, i, pc)
            if tm.any():
                vi, inv = np.unique(tx[tm], return_inverse=True); T = inv.reshape(-1, 3).astype(np.uint32)
                if pre is not None:
                    at = np.searchsorted(pre[0], vi); Pn, Nn = pre[1][at], pre[2][at]
                elif pc == 'P_Rig': Pn, Nn, Wn = rest_legs(qx[vi], nx[vi], Kx['si'][vi], Kx['sw'][vi])
                elif pc[0] == 'P': Pn, Nn = fit_legs(qx[vi], nx[vi], Kx['si'][vi], Kx['sw'][vi], Kx['seg'][vi], w)
                else: Pn = fits[pc](qx[vi]); Nn = jac_normals(fits[pc], qx[vi], nx[vi])
                UVn, Cn = (uvf(ux[vi], cx[vi]) if uvf else ux[vi]), cx[vi]
            for e in add:
                T = np.concatenate([T, e[4] + len(Pn)]); Pn = np.concatenate([Pn, e[1]]); Nn = np.concatenate([Nn, e[2]])
                UVn = np.concatenate([UVn, e[3] if len(e) > 5 else (np.tile([.5, .5], (len(e[1]), 1)) if uvf else e[3] * 2)]); Cn = np.concatenate([Cn, np.ones((len(e[1]), 3))])
                if Wn is not None: Wn = np.concatenate([Wn, np.tile(np.eye(7)[0], (len(e[1]), 1))])
            before = len(T); key = 'P' if pc[0] == 'P' else pc.split('_')[-1]; key = 'Hand' if key in ('Glove', 'Open', 'GloveOpen') else key
            Pn, Nn, UVn, Cn, T, Wn = simplify(Pn, Nn, UVn, Cn, T, CFG['simplify_mat'].get(mn[i], CFG['simplify_mm'][key]) / 1000, use_uv, use_col, Wn)
            if len(T) == 0: continue
            subs.append(dict(mat=mid, W=Wn, P=Pn, N=Nn, UV=UVn, C=Cn, T=T, uv=use_uv, col=use_col, name=mn[i], before=before))
        return subs

    pieces = {}; rep = {}
    names = list(w['legs']) + ['U', 'H'] + ['Arm%s_%s' % (s, p) for s in 'LR' for p in ('Up', 'Lo', 'Hand')]
    jac_mat = [i for i, n in enumerate(mname) if n in ('leather', 'suede')][0]
    leg_mat = [i for i, n in enumerate(mname) if n in ('denim', 'cord')][0]
    skin_mat = [i for i, n in enumerate(mname) if n.startswith('skin')][0]
    for pc in names:
        extra = []      # (material index, P, N, UV, tri): joints added so nothing opens up when a piece turns, and gear moved into view
        if pc == 'U':
            for s in (1, -1):
                extra.append((jac_mat,) + ellipsoid([RIG['sh'][0], RIG['sh'][1] - .004, s * (RIG['sh'][2] - .004)], [.053] * 3))
        if pc[0] == 'P':
            w['pose'] = w['legs'][pc] if pc != 'P_Rig' else dict(hip=(0., .93, 0.)); print(name, pc); extra.append((leg_mat,) + ellipsoid(np.array(w['pose']['hip']) + [.0, .022, 0], [.104, .076, .150], 18, 10))
            for m, to, turn in placed:
                c0 = q[np.unique(tri[m])].mean(0); M = rotz(turn) @ (CFG['S'] * A)
                for i in np.unique(mt[m]):
                    vi, inv = np.unique(tri[m & (mt == i)], return_inverse=True)
                    extra.append((i, (q[vi] - c0) @ M.T + to, nrm[vi] @ (rotz(turn) @ A).T, uv[vi], inv.reshape(-1, 3).astype(np.uint32), 'own uv'))
        pre = None
        if pc.endswith('Hand'):
            Ls = pc[3]
            pre = fit_hands(q, nrm, uv, tri[piece == pc], R['wr' + Ls], R['el' + Ls], 1 if Ls == 'L' else -1, w.get('left_hand') if Ls == 'L' else None)
        pieces[pc] = build(K, pc, piece == ('P' if pc[0] == 'P' else pc), extra, pre)
        if pc.endswith('Hand'):     # the same hand again, open
            po = 'Arm%s_Open' % pc[3]; pieces[po] = build(K, po, piece == pc, (), fit_hands(q, nrm, uv, tri[piece == pc], R['wr' + Ls], R['el' + Ls], 1 if Ls == 'L' else -1, open_hand()))
        if pc.endswith('_Lo'):      # the wrist: a rounded end in skin just inside the sleeve's opening, fixed to the forearm, that the hand's own wrist turns in
            Pa = np.concatenate([sb['P'] for sb in pieces[pc]]); top = Pa[:, 1].max(); ring = Pa[Pa[:, 1] > top - .006]; c0 = ring[:, [0, 2]].mean(0)
            e = lid(ring[:, [0, 2]] - c0, c0, top - .004)
            mid = mat_id(K, skin_mat, pc)[0]
            pieces[pc].append(dict(mat=mid, P=e[0], N=e[1], UV=e[2], C=np.ones((len(e[0]), 3)), T=e[3], uv=False, col=False, name='wrist', before=len(e[3])))
    # the gear upgrades, as pieces of their own that the game shows when owned: gloved hands (a whole hand each) and sunglasses
    try:
        G = load(w['src'] + '_gloves'); S2 = load(w['src'] + '_shades')
        for s, Ls in ((4, 'L'), (6, 'R')):
            tm = G['tseg'] == s; pc = 'Arm%s_Glove' % Ls; kk = 1 if Ls == 'L' else -1
            pieces[pc] = build(G, pc, tm, (), fit_hands(G['q'], G['nrm'], G['uv'], G['tri'][tm], R['wr' + Ls], R['el' + Ls], kk, w.get('left_hand') if Ls == 'L' else None))
            pieces[pc + 'Open'] = build(G, pc + 'Open', tm, (), fit_hands(G['q'], G['nrm'], G['uv'], G['tri'][tm], R['wr' + Ls], R['el' + Ls], kk, open_hand()))
        pieces['Shades'] = build(S2, 'Shades', S2['tseg'] == 2)
    except FileNotFoundError:
        print('  no gear files for', w['src'], '(run extract.py again): gloves and sunglasses left out')
    for pc, subs in pieces.items():
        rep[pc] = dict(tris=int(sum(len(s['T']) for s in subs)), before=int(sum(s['before'] for s in subs)), materials=len(subs), by={s['name']: [int(s['before']), int(len(s['T']))] for s in subs})
    base = [k for k in pieces if not k.endswith(('Glove', 'Open')) and k != 'Shades']
    report[name] = dict(source=w['src'], source_tris=int(len(tri)), tris=int(sum(rep[k]['tris'] for k in base)), gear_tris=int(sum(rep[k]['tris'] for k in pieces if k not in base)), pieces=rep,
                        head_top=float(max(s['P'][:, 1].max() for s in pieces['H']) + w['head_y']), crown=float(w['crown']))
    return pieces

def write(people, pack):
    out = {}
    for name, pieces in people.items():
        po = {}
        for pc, subs in pieces.items():
            P = np.concatenate([s['P'] for s in subs]); N = np.concatenate([s['N'] for s in subs]); UV = np.concatenate([s['UV'] if s['uv'] else np.zeros_like(s['UV']) for s in subs])
            has_col = any(s['col'] for s in subs); C = np.concatenate([s['C'] if s['col'] else np.ones_like(s['C']) for s in subs])
            assert len(P) < 65536, (name, pc, len(P))
            idx, groups, base, start = [], [], 0, 0
            for s in subs:
                idx.append(s['T'].reshape(-1) + base); groups.append([start, s['T'].size, s['mat']]); base += len(s['P']); start += s['T'].size
            idx = np.concatenate(idx).astype(np.uint16)
            mn, mx = P.min(0), P.max(0); ext = np.maximum(mx - mn, 1e-6)
            umn, umx = UV.min(0), UV.max(0); uext = np.maximum(umx - umn, 1e-6)
            d = dict(nv=len(P), ni=len(idx), groups=groups, pmin=mn.round(6).tolist(), pext=ext.round(6).tolist(), uvmin=umn.round(6).tolist(), uvext=uext.round(6).tolist())
            d['pos'] = pack.add_blob(np.round((P - mn) / ext * 65535).astype('<u2').tobytes())[0]
            d['nor'] = pack.add_blob(np.round(np.clip(N, -1, 1) * 127).astype(np.int8).tobytes())[0]
            d['uv'] = pack.add_blob(np.round((UV - umn) / uext * 65535).astype('<u2').tobytes())[0]
            if has_col: d['col'] = pack.add_blob(np.round(np.clip(C / 2, 0, 1) * 255).astype(np.uint8).tobytes())[0]
            d['idx'] = pack.add_blob(idx.astype('<u2').tobytes())[0]
            if pc == 'P_Rig':
                W = np.concatenate([s['W'] for s in subs]); o4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, o4, 1); w4 /= w4.sum(1, keepdims=True); q8 = np.floor(w4 * 255 + .5).astype(int); q8[:, 0] += 255 - q8.sum(1)
                d['bones'] = BONES; d['si'] = pack.add_blob(o4.astype(np.uint8).tobytes())[0]; d['sw'] = pack.add_blob(q8.astype(np.uint8).tobytes())[0]
            if pc.startswith('Arm'): d['L'] = {'Up': RIG['l1'], 'Lo': RIG['l2'], 'Hand': RIG['hand'], 'Glove': RIG['hand'], 'Open': RIG['hand'], 'GloveOpen': RIG['hand']}[pc.split('_')[1]]
            po[pc] = d
        out[name] = po
    head = dict(kind='ccz-seated-crew', version=1, variant='full size: the driver sits, the partner stands on legs with bones in them (P_Rig)', baked=datetime.date.today().isoformat(),
                note='The two leads fitted to the Car tab seated rig and cut into its rigid pieces. Baked from people.html by tools/crew_pipeline in the game repo (extract.py, bake_crew.py). Do not edit by hand: change CFG, HAND or WHO in bake_crew.py and bake again.',
                cfg=CFG, materials=pack.mats, people=out, textures=pack.tex, blob=base64.b64encode(bytes(pack.blob)).decode())
    return ('{\n' + ',\n'.join('%s:%s' % (json.dumps(k), json.dumps(v, separators=(',', ':'))) for k, v in head.items()) + '\n}\n').encode()

pack = Pack(); report = {}
people = {name: bake(name, w, pack, report) for name, w in WHO.items()}
data = write(people, pack)
open(OUT, 'wb').write(data)
report['bytes'] = len(data); report['textures'] = len(pack.tex); report['texture_bytes'] = pack.tex_bytes; report['materials'] = len(pack.mats)
if REPORT: json.dump(report, open(REPORT, 'w'), indent=1)
for n in WHO:
    r = report[n]; print(n, 'from', r['source'], r['source_tris'], '->', r['tris'], 'tris; head top %.3f (roof %.3f)' % (r['head_top'], ROOF))
    print('   ' + ', '.join('%s %d' % (k, v['tris']) for k, v in r['pieces'].items()), '| gear', r['gear_tris'])
print('file %.0f KB (textures %.0f KB), %d materials' % (len(data) / 1024, report['texture_bytes'] / 1024, len(pack.mats)))
