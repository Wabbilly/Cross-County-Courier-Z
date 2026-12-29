"""What every sound is made from. Each entry of SOUNDS is a list of takes; a take is a function that returns one mono clip.
raw(id) loads a source (and notes it, so the credits write themselves). Ids are Freesound numbers; sources.json has author, licence and link.
"B" holds the runners-up for the listening list: they are not in the game, only in the Dev Tool."""
from dsp import *
from dsp import _sinc
USED = []
CACHE = {}
DIR = ''
def raw(i):
    i = str(i); USED.append(i)
    if i not in CACHE: CACHE[i] = load(f'{DIR}/{i}.ogg')
    return CACHE[i].copy()
def at(x, t, near=.06):
    """The exact start of a hit close to t seconds: where the level climbs the steepest, also out of the tail of the hit before."""
    a = max(0, int((t - near) * SR)); y = x[a:int((t + near) * SR)]; n = int(.0015 * SR); e = np.convolve(np.abs(hp(y, 500)) if len(y) > 60 else np.abs(y), np.ones(n) / n, 'full')[:len(y)]
    e = e + e.max() * .02; d = int(.003 * SR); r = np.log(e[d:] / e[:-d]) * np.sqrt(e[d:]); return a + max(0, int(np.argmax(r)) - n // 2)
def cut(i, t, n, a=.003, b=None, hi=None, lo=None, k=1.0, near=.06, pre=.003):
    """One hit: n seconds from its start near t. hi/lo = filters in Hz, k = pitch, b = fade out."""
    x = raw(i)
    if hi: x = hp(x, hi)
    s = max(0, at(x, t, near) - int(pre * SR)); y = x[s:s + int(n * SR)]
    if lo: y = lp(y, lo)
    return fade(pitch(y, k), a, b if b else n * .5)
def part(i, a, b, fa=.01, fb=.05, hi=None, lo=None, k=1.0):
    x = raw(i)[int(a * SR):int(b * SR)]
    if hi: x = hp(x, hi)
    if lo: x = lp(x, lo)
    return fade(pitch(x, k), fa, fb)
def mix(*parts):
    """(clip, delay in s, gain in dB) added up, each first brought to the same loudness."""
    n = max(len(c) + int(d * SR) for c, d, g in parts); o = np.zeros(n)
    for c, d, g in parts:
        c = c * 10 ** ((-20 - loud(c) + g) / 20); s = int(d * SR); o[s:s + len(c)] += c
    return o
def made(f, a=0., b=None, fa=.002, fb=.05, hi=None, lo=None, k=1.0):
    """A stretch of a sound the game already has, for one that is put together from those: no new recording, and what it was made from counts for this one as well."""
    import json, os
    here = os.path.dirname(os.path.abspath(__file__)); USED.extend(json.load(open(here + '/built.json'))[f]['from'])
    x = load(f'{here}/../../assets/audio/{f}')[int(a * SR):int(b * SR) if b else None]
    if hi: x = hp(x, hi)
    if lo: x = lp(x, lo)
    return fade(pitch(x, k), fa, fb)
def away(x, a, b, top=15000, low=900):
    """It flies off: from a to b seconds the high end goes out of it, from under top Hz to under low."""
    n = 1024; f, t, Z = S.stft(x, SR, nperseg=n, noverlap=n * 3 // 4); cut_ = top * (low / top) ** np.clip((t - a) / (b - a), 0, 1)
    return S.istft(Z / np.sqrt(1 + (f[:, None] / cut_[None, :]) ** 4), SR, nperseg=n, noverlap=n * 3 // 4)[1][:len(x)]
def _rocket(blast, k, throw): return lambda: fade(mix((made(blast, 0, .3, hi=110, fb=.22, k=1.45), 0, 0), (away(glide(made('boost.ogg', 0, 1.5, .002, .8, hi=260), 1.3 * k, .72 * k, .7), .12, 1.0), .012, 1), (made(throw, 0, .3, hi=500, fb=.2, k=1.3 * k), 0, -9)), .001, .5)
def body_tail(i, t, body, tail_at, tail, hi=70, k=1.0):
    """A shot out of a burst: its own start, then the tail the last shot of the burst was free to have."""
    x = hp(raw(i), hi); s = at(x, t, .03) - 120; e = at(x, tail_at, .03) - 120; n = int(body * SR); c = int(.02 * SR)
    s = max(s, 0); e = max(e, 0)
    a = x[s:s + n].copy(); z = x[e + n - c:e + int(tail * SR)].copy(); g = env(a[-c:], 5).mean() / max(env(z[:c], 5).mean(), 1e-6); z *= min(g, 1.6)
    w = np.sin(np.linspace(0, np.pi / 2, c)) ** 2; a[-c:] = a[-c:] * (1 - w) + z[:c] * w
    return fade(pitch(np.concatenate([a, z[c:]]), k), .0015, tail * .5)
def glide(x, k0, k1, bend=.5):
    """The pitch slides from k0 to k1: the falling whine of a round going past."""
    r = k0 * (k1 / k0) ** (np.linspace(0, 1, len(x)) ** bend); p = np.cumsum(r); return _sinc(x, p[p < len(x) - 1])
def motor(i, a, b, when, f, hi=45, lo=None, k=1.0, cross=.12, flat=1.0, trim=(.1, .1)):
    """An engine loop: a stretch of a recording held at one note (following the harmonic at f Hz at time 'when'), then closed up."""
    x = hp(raw(i), hi)[int(a * SR):int(b * SR)]; y, o = hold(x, when - a, f, flat); d = len(y) / SR
    y, rho = seam(y, trim[0] + cross, d - trim[1], cross, min(.25, d * .2)); NOTES.append(f'seam {rho:.2f}')
    if lo: y = ring(lambda z: lp(z, lo), y)
    return ringpitch(y, k)
def chain(i, segs, to, hi=45, lo=None, k=1.0, cross=.09):
    """An engine loop out of several short stretches, each held at the same note (to, in Hz) and laid on the last one where the beats line up."""
    src = hp(raw(i), hi); o = None; c = int(cross * SR)
    for a, b, when, f in segs:
        y, _ = hold(src[int(a * SR):int(b * SR)], when - a, f, 1.0, to); y = y[int(.02 * SR):-int(.02 * SR)]; y = y * 10 ** ((-20 - loud(y, None)) / 20)
        if o is None: o = y; continue
        w = y[:c + int(.03 * SR)]; r = S.correlate(w, o[-c:], 'valid', 'fft') / np.sqrt(np.convolve(w ** 2, np.ones(c), 'valid') + 1e-9); y = y[int(np.argmax(r)):]
        t = np.linspace(0, np.pi / 2, c); o = np.concatenate([o[:-c], o[-c:] * np.cos(t) + y[:c] * np.sin(t), y[c:]])
    y, rho = seam(even(o, 300), cross, len(o) / SR - .04, cross, .12); NOTES.append(f'seam {rho:.2f}')
    if lo: y = ring(lambda z: lp(z, lo), y)
    return ringpitch(y, k)
VETTE = [(6.1, 7.0, 6.35, 93), (7.42, 8.2, 7.6, 91), (5.02, 5.72, 5.25, 92), (3.05, 3.78, 3.3, 99), (1.6, 2.74, 2.0, 83)]
def noise_loop(i, a, b, hi=40, lo=None, k=1.0, cross=.5, flat=.8):
    x = hp(raw(i), hi)
    if lo: x = lp(x, lo)
    x = pitch(x, k); y, rho = seam(even(x[int(max(0, a - cross) / k * SR):int((b + .1) / k * SR)], 500, flat), cross / k, (b - max(0, a - cross)) / k, cross / k, .05); NOTES.append(f'seam {rho:.2f}')
    return y
def ring(f, x):
    """A filter run round and round a closed loop, so the join stays closed."""
    n = len(x); return f(np.tile(x, 3))[n:2 * n]
def ringpitch(x, k):
    n = int(round(len(x) / k)); return pitch(np.tile(x, 3), len(x) / n)[n:2 * n]
def grit(x, *a, **k): return ring(lambda y: _grit(y, *a, **k), x)
def _grit(x, drive=8, frm=60, to=420, gain=-6):
    """Overtones of the low end, added quietly: what lets a phone speaker, which plays nothing under 400 Hz, still tell there is a big engine."""
    b = lp(hp(x, frm), to); b = b / (np.abs(b).max() + 1e-9); h = hp(np.tanh(b * drive) + .3 * np.abs(b), 380, 3); h = lp(h, 3500)
    return x + h * (np.sqrt((x ** 2).mean()) / np.sqrt((h ** 2).mean())) * 10 ** (gain / 20)
def loops(*parts):
    """Several loops on top of each other: (loop, gain). Each is run on until the longest one ends, and that end is closed again."""
    n = max(len(c) for c, g in parts); c8 = int(.12 * SR); o = np.zeros(n + c8)
    for c, g in parts: c = c * 10 ** ((-20 - loud(c, None) + g) / 20); o += np.tile(c, (n + c8) // len(c) + 1)[:n + c8]
    t = np.linspace(0, 1, c8); o[:c8] = o[:c8] * np.sin(t * np.pi / 2) + o[n:] * np.cos(t * np.pi / 2); return o[:n]
def idle(i, a, b, hi=35, lo=None, k=1.0, cross=.1):
    """An engine that already holds its speed: only closed up, on the beat that fits best."""
    x = hp(raw(i), hi)
    if lo: x = lp(x, lo)
    y, rho = seam(x, a, b, cross, min(.4, (b - a) * .25)); NOTES.append(f'seam {rho:.2f}'); return ringpitch(y, k)
NOTES = []
def HAVE(i):
    import os
    return os.path.exists(f'{DIR}/{i}.ogg')

# ------------------------------------------------------------------ guns
MP40 = [0.0, .105, .215, .325, .435, .545]
def _mp40(t): return lambda: bell(body_tail(187534, t, .085, .655, .34), 2600, -2, .8)      # the last near shot rings out alone
def _scar(t): return lambda: shelf(cut(231245, t, .5, hi=60, b=.42), 130, 3, high=False)
def _fifty(t): return lambda: mix((body_tail(160355, t, .12, 2.28, .55, hi=45), 0, 0), (cut(49512, 3.12, .4, hi=40, lo=420, k=.72, b=.3), 0, 1), (cut(231245, .6, .22, hi=900, b=.18, k=.92), 0, -3))
def _twin(t, d): return lambda: shelf(mix((body_tail(239138, t, .12, 1.79, .6, hi=38), 0, 0), (body_tail(239138, t + .0, .1, 1.79, .5, hi=38, k=.93), d, -3), (cut(182429, .02, .35, hi=35, lo=240, b=.3), 0, -4), (cut(431831, 1.34, .3, hi=700, b=.25, k=.85), .002, 0), (cut(231245, 8.0, .25, hi=1100, b=.2, k=.8), d, -3)), 3000, 2)
def _rifle(t): return lambda: body_tail(148831, t, .13, .9, .42, hi=80)
def _smg(t): return lambda: bell(cut(257874, t, .19, hi=110, b=.1), 3200, 2, .8)
def _m240(t): return lambda: shelf(body_tail(67583, t, .07, .25, .17, hi=55, k=.96), 5000, -2)
SOUNDS = {
    'mg_t1': [_mp40(t) for t in (.0, .105, .215, .435, .545)],
    'mg_t2': [_scar(t) for t in (.6, 5.95, 8.0)] + [lambda: shelf(cut(231245, .6, .5, hi=60, b=.42, k=1.04), 130, 3, high=False), lambda: shelf(cut(231245, 5.95, .5, hi=60, b=.42, k=.965), 130, 3, high=False)],
    'mg_t3': [_fifty(t) for t in (.62, .78, .94, 1.26, 1.58)],
    'mg_t4': [_twin(t, d) for t, d in ((1.14, .021), (1.3, .026), (1.45, .018), (1.6, .024), (2.72, .02))],
    'headgun_t1': [lambda t=t: shelf(cut(159703, t, .22, hi=240, b=.18, k=k), 3000, 3) for t, k in ((.02, 1.12),)] + [lambda: shelf(cut(427592, .12, .22, hi=260, b=.19, k=1.22), 3000, 2), lambda: shelf(cut(427592, .12, .22, hi=260, b=.19, k=1.3), 3000, 2)],
    'headgun_t2': [_smg(t) for t in (.1, .3, .5, .9)],
    'headgun_t3': [_rifle(t) for t in (.18, .43, .67)],
    'headgun_t4': [lambda t=t: mix((body_tail(67583, t, .07, .25, .17, hi=50, k=.9), 0, 0), (cut(231245, .6, .3, hi=50, b=.25, k=.9), .012, -1)) for t in (.01, .09, .17, .245)],
    'raider_mg': [_m240(t) for t in (.012, .1, .185, .262)],
    'raider_smg': [lambda t=t: cut(257874, t, .18, hi=160, b=.1, k=1.13) for t in (1.1, 1.3, 1.5, 1.7)],
    'raider_rifle': [lambda t=t: bell(body_tail(148831, t, .16, 1.98 if t > 1 else .9, .45, hi=75, k=.9), 900, 3, .8) for t in (.18, .43, 1.78)],
    'pistol': [lambda: cut(346905, .48, .5, hi=70, b=.42), lambda: cut(346905, 2.37, .5, hi=70, b=.42), lambda: cut(346904, 2.99, .5, hi=70, b=.42), lambda: cut(346904, .285, .4, hi=70, b=.33), lambda: cut(346904, 1.326, .48, hi=70, b=.4)],
    'empty': [lambda: cut(159704, 3.03, .12, hi=300, b=.06), lambda: cut(159704, 3.03, .12, hi=300, b=.06, k=.92), lambda: cut(159704, 3.03, .12, hi=300, b=.06, k=1.07)],
    'gun_deploy': [lambda: mix((cut(386404, .03, .4, hi=60), .17, 0), (part(340606, .45, .68, hi=250), 0, -6), (cut(200974, .29, .4, hi=200), .02, -3))],
    'headgun_deploy': [lambda: mix((cut(399011, .03, .12, hi=250), 0, 0), (cut(14060, .01, .2, hi=200, k=.9), .16, -1))],
    'casing': [lambda t=t: cut(337233, t, .45, hi=900, b=.25, near=.1) for t in (3.4, 5.1, 7.6, 10.2, 19.0)],
    # -------------------------------------------------------------- what gets hit
    'ricochet': [lambda k=k, t=t: mix((cut(148837, t, .12, hi=700, b=.1, k=k), 0, -2), (glide(cut(386129, .005, .8, hi=2200, b=.65), k * 1.0, k * .5), .004, 1)) for k, t in ((1.0, .56), (1.16, 1.76), (.88, 2.95))],
    'bullet_metal': [lambda t=t: cut(340494, t, .2, hi=220, b=.15, k=1.18) for t in (.11, .49, .83, 1.17)] + [lambda: cut(14060, .008, .2, hi=250, b=.15)],
    'bullet_glass': [lambda: mix((cut(389804, .31, .3, hi=500, b=.2, k=1.2), 0, 0)), lambda: cut(389793, .13, .28, hi=400, b=.2, k=1.1), lambda: cut(389793, 1.8, .28, hi=400, b=.2, k=1.1)],
    'glass_crack': [lambda: cut(389793, .78, .34, hi=150, b=.25, k=1.15), lambda: cut(389793, 1.4, .34, hi=150, b=.25, k=1.15), lambda: cut(389804, .31, .4, hi=150, b=.3, k=1.1)],
    'glass_shatter': [lambda: cut(173560, .02, 1.5, hi=90, b=1.0), lambda: cut(173592, .02, 1.6, hi=90, b=1.1), lambda: cut(173559, .12, 1.4, hi=90, b=1.0)],
    'hit': [lambda t=t, g=g, k=k: mix((cut(g, t, .29, hi=45, b=.2, k=k), 0, 0), (cut(348244, .02, .12, hi=60, b=.06, k=.9), 0, -3), (cut(340494, .49, .2, hi=90, lo=1500, b=.15, k=.7), .004, -5)) for g, t, k in ((187136, .36, 1.0), (389665, .54, 1.0), (187136, .68, .9), (389665, .54, .86))],
    'big_hit': [lambda t=t, g=g, k=k: mix((cut(g, t, .29, hi=32, b=.2, k=k), 0, 0), (cut(400866, h, .5, hi=40, lo=1800, b=.35, k=.7), .003, -1), (cut(340494, .83, .3, hi=90, b=.2, k=.6), .01, -4)) for g, t, k, h in ((187136, .36, .7, .02), (389665, .54, .62, 1.7), (187136, .68, .66, 5.25))],
    'crash': [lambda h=h, g=g, k=k: mix((cut(400866, h, .7, hi=35, b=.4, k=.8), 0, 0), (part(340579, .12, .95, .002, .4, hi=90, k=k), .01, -1), (cut(406197, .32, 1.1, hi=50, b=.8, k=.85), 0, -2), (cut(g, .02 if g != 173559 else .12, 1.2, hi=400, b=.9), .05, -7)) for h, g, k in ((.02, 173592, .8), (1.7, 173559, .72), (5.25, 173560, .88))],
    'ram_metal': [lambda h=h, k=k, t=t: mix((cut(400866, h, .5, hi=45, b=.35, k=k), 0, 0), (cut(340494, t, .35, hi=120, b=.25, k=.75), .006, -1), (part(340579, .2, .7, .004, .3, hi=200, k=k), .02, -5)) for h, k, t in ((1.7, 1.0, .11), (3.5, .93, .83), (7.1, 1.05, 1.17), (5.25, .9, .49))],
    'panel_tear': [lambda a=a, b=b, k=k: mix((part(340608, a, b, .01, .25, hi=160, k=k), 0, 0), (cut(369924, 3.83, .5, hi=60, b=.35), .0, -1), (cut(334683, .8, .5, hi=120, b=.35, k=.85), .32, -3)) for a, b, k in ((2.05, 2.85, .9), (1.0, 1.8, .85), (2.2, 2.9, 1.05))],
    'body_thud': [lambda g=g, t=t, k=k: shelf(cut(g, t, .35, hi=40, b=.25, k=k), 2500, -7) for g, t, k in ((389665, .54, .9), (187136, .36, .82), (187136, .68, .95), (389665, .54, 1.08))],
    'grab': [lambda: mix((cut(386404, .03, .35, hi=70, b=.25, k=1.2), 0, 0), (cut(405651, .8, .25, hi=200, b=.15), .02, -5)), lambda: mix((cut(340494, .49, .3, hi=70, b=.2, k=.8), 0, 0), (cut(405651, 1.22, .2, hi=200, b=.15), .03, -5)), lambda: mix((cut(386404, .03, .35, hi=70, b=.25, k=1.05), 0, 0), (cut(340494, .83, .2, hi=200, b=.15), .04, -4))],
    'bat_hit': [lambda t=t, w=w, k=k: mix((cut(w, .005, .3, hi=90, b=.2, k=k), 0, 0), (cut(340583, t, .4, hi=120, b=.3, k=1.1), .001, 1), (part(60007, .02, .12, .01, .03, hi=150), -0.0, -8)) for t, w, k in ((.25, 406278, .8), (1.05, 406271, .9), (2.92, 406278, .72))],
    # -------------------------------------------------------------- fire, mines, oil
    'rocket_launch': [_rocket('mine_blast_1.ogg', 1.0, 'bottle_throw_1.ogg'), _rocket('mine_blast_2.ogg', 1.07, 'bottle_throw_2.ogg')],
    'rocket_load': [lambda: mix((made('gun_deploy.ogg', .0, .24, hi=200, fb=.06, k=.86), 0, -2), (made('headgun_deploy.ogg', .155, .38, hi=90, fb=.14, k=.72), .3, 0), (made('bat_hit_1.ogg', 0, .16, hi=60, lo=900, fb=.1, k=.8), .3, -4))],
    # the car's radio (note N64): a blip as between two channels, then the noise of a dial that is being turned
    'radio_tune': [lambda t=t, a=a: mix((cut(454259, t, .3, hi=200, lo=7000, b=.12), 0, -2), (part(552160, a, a + .8, .02, .4, hi=250, lo=6500), .06, 0)) for t, a in ((.1, 4.35), (3.25, 9.45), (6.68, 2.85))],
    'radio_off': [lambda: mix((made('click_2.wav'), 0, 0), (cut(454259, 8.42, .16, hi=300, lo=5000, b=.08), 0, -7))],
    'bottle_throw': [lambda: cut(60007, .03, .3, hi=90, b=.15, k=.8), lambda: cut(395265, .02, .3, hi=90, b=.15, k=.75)],
    'bottle_burst': [lambda g=g, t=t: mix((cut(g, t, .9, hi=150, b=.6), 0, 0), (cut(386163, .02, 1.7, hi=50, b=1.0, k=.8), .03, 0), (cut(386165, .02, 1.4, hi=50, b=.9, k=.75), .09, -3)) for g, t in ((401619, .06), (401619, 1.37), (273647, .59))],
    'mine_drop': [lambda: mix((cut(369924, 2.25, .5, hi=70, b=.35, k=1.1), 0, 0), (cut(386204, .03, .15, hi=300, b=.06), .34, -4))],
    'mine_blast': [lambda: mix((cut(182429, .01, 1.5, hi=28, b=1.0), 0, 0), (cut(162265, .01, 1.6, hi=60, b=1.0), 0, -3), (part(340579, .12, .95, .002, .4, hi=200, k=.8), .12, -9)), lambda: mix((cut(182429, .01, 1.4, hi=28, b=1.0, k=.88), 0, 0), (cut(392997, .04, 1.5, hi=40, b=1.0), 0, -4))],
    'caltrops': [lambda: mix(*[(cut(337234, t, .5, hi=500, b=.3, k=.62), d, g) for t, d, g in ((1.15, 0, 0), (1.85, .07, -1), (.63, .16, -3))], (cut(386213, .05, .8, hi=900, b=.5, k=1.2, near=.05) if HAVE(386213) else cut(390334, 10.0, .3, hi=800), .02, -4))],
    'tire_pop': [lambda: mix((cut(82110, .03, .5, hi=45, b=.35, k=.62), 0, 0), (part(182359, 10.2, 10.9, .004, .6, hi=700, k=.95), .03, -8)), lambda: mix((cut(82111, .03, .5, hi=45, b=.35, k=.6), 0, 0), (part(182359, 11.4, 12.1, .004, .6, hi=700, k=.88), .03, -8))],
    'oil': [lambda: mix((cut(404829, .04, .6, hi=80, b=.4, k=.6), 0, 0), (part(404437, 1.2, 2.2, .02, .4, hi=100, k=.8), .1, -4))],
    # -------------------------------------------------------------- zombies
    'groan': [lambda: part(196718, .22, 2.2, .05, .6, hi=70), lambda: part(196721, .33, 2.3, .06, .6, hi=70), lambda: part(196721, 1.9, 3.7, .12, .6, hi=70, k=.92), lambda: part(196723, .05, 2.1, .04, .5, hi=70, k=.9), lambda: part(377337, 1.0, 3.2, .1, .7, hi=90, k=.85), lambda: part(377337, 10.3, 12.4, .06, .5, hi=90, k=.8)],
    'big_groan': [lambda: part(196718, .22, 2.3, .05, .7, hi=40, k=.66), lambda: part(196721, .33, 2.2, .06, .6, hi=40, k=.62), lambda: mix((part(185069, 11.3, 13.7, .1, .7, hi=45, k=.8), 0, 0), (part(196723, .05, 1.8, .05, .5, hi=45, k=.6), .05, -2))],
    'zombie_attack': [lambda a=a, b=b, k=k, g=g: part(g, a, b, .015, .25, hi=90, k=k) for g, a, b, k in ((377337, 13.85, 14.2, .86), (427972, 6.65, 7.2, .72), (427972, 9.0, 9.6, .68), (326743, .3, 1.35, .95), (377337, 14.3, 15.1, .82))],
    # -------------------------------------------------------------- raiders, warnings
    'bike_rev': [lambda: grit(part(370340, 3.7, 5.55, .04, .35, hi=60), gain=-3), lambda: grit(part(338121, 1.35, 3.7, .06, .5, hi=55, k=1.05), gain=-2)],
    'rammer_roar': [lambda: mix((part(406194, 6.5, 8.6, .12, .6, hi=45, k=.95), 0, -2), (part(68999, .35, 1.95, .03, .4, hi=90, k=.62), .1, 0)), lambda: mix((part(340703, 1.3, 2.9, .1, .5, hi=45, k=.8), 0, 0), (part(68999, .35, 1.95, .03, .4, hi=90, k=.58), .12, 0))],
    'boss_horn': [lambda: mix((part(420716, .1, 2.6, .03, .7, hi=50), 0, 0), (part(68999, .35, 2.2, .04, .6, hi=80, k=.5), 0, -5))],
    'horn': [lambda: mix((part(331542, 4.4, 5.12, .004, .06, hi=110), 0, 0), (part(331542, 9.42, 10.2, .004, .1, hi=110), .78, 0))],
    'bike_crash': [lambda a=a, h=h, t=t: mix((cut(340494, t, .35, hi=100, b=.25, k=.95), 0, 0), (part(340579, .1, .98, .004, .3, hi=250, k=1.1), .03, -1), (part(340606, a, a + .9, .05, .4, hi=200, k=.95), .16, -3), (cut(h, .02, .8, hi=900, b=.6), .05, -8), (cut(348244, .02, .12, hi=70, b=.06), 0, -4)) for a, h, t in ((.4, 173592, .11), (.7, 173560, .83), (.5, 273647, 1.17))],
    'hatch_break': [lambda: mix((cut(334683, .8, .7, hi=50, b=.5, k=.72), 0, 0), (cut(400866, 1.7, .5, hi=45, b=.35, k=.8), .005, -1), (part(340608, 2.1, 2.9, .01, .3, hi=200, k=.8), .05, -3))],
    'ramp_drop': [lambda: mix((part(340608, 1.2, 1.9, .08, .1, hi=150, k=.8), 0, -6), (cut(400866, 5.25, .6, hi=35, b=.4, k=.66), .62, 2), (cut(369924, 3.83, .8, hi=50, b=.6, k=.75), .62, 1), (cut(400866, 3.5, .5, hi=45, b=.35, k=.85), .86, -5))],
    # -------------------------------------------------------------- travel
    'boost': [lambda: mix((part(182359, 9.5, 10.7, .004, .9, hi=250), 0, 0), (part(215447, 2.45, 4.6, .01, 1.2, hi=70, k=1.25), .02, 0), (cut(82110, .03, .35, hi=40, lo=700, b=.25, k=.6), 0, -3))],
    'gear': [lambda: mix((cut(386404, .03, .12, hi=150, b=.08, k=1.4), 0, 0), (cut(14060, .008, .1, hi=300, b=.07, k=.8), .03, -6))],
    'depart': [lambda: part(148628, 4.95, 8.9, .02, 1.2, hi=45)],
    'arrive': [lambda: mix((part(393663, .5, 1.6, .02, .6, hi=200), .55, -4), (part(97605, 4.0, 5.8, .25, .9, hi=60), 0, 0), (cut(200974, .3, .7, hi=200, b=.2), 1.5, -6))],
    'exit_ramp': [lambda: part(97605, 8.0, 9.6, .4, .8, hi=70, k=1.1)],
    'pickup': [lambda: mix((cut(405651, .8, .3, hi=150, b=.2), 0, 0), (cut(340494, .49, .2, hi=300, b=.15, k=1.4), .0, -3)), lambda: mix((cut(405651, 1.2, .3, hi=150, b=.2), 0, 0), (cut(340494, 1.17, .2, hi=300, b=.15, k=1.5), .0, -3)), lambda: mix((cut(405651, .11, .3, hi=150, b=.2), 0, 0), (cut(14060, .008, .2, hi=300, b=.15), .02, -4))],
    # -------------------------------------------------------------- menus
    'click': [lambda: cut(414763, .155, .09, hi=200, b=.06), lambda: cut(414763, .155, .09, hi=200, b=.06, k=1.05), lambda: cut(414763, .155, .09, hi=200, b=.06, k=.96)],
    'cash': [lambda: mix((cut(396467, 1.42, .55, hi=120, b=.15, k=1.1), 0, 0), (cut(393777, .08, .4, hi=500, b=.2), .42, -1), (cut(393910, .05, .4, hi=500, b=.2, k=1.05), .58, -2))],
    'buy': [lambda: mix((cut(393910, .05, .4, hi=500, b=.2), 0, 0), (cut(393777, .08, .45, hi=500, b=.25, k=.95), .12, -1))],
    'fit': [lambda: mix((cut(386321, .01, .3, hi=90, b=.15, k=.95), 0, 0), (cut(386321, .01, .3, hi=90, b=.15), .27, 0), (cut(340494, .11, .2, hi=200, b=.15, k=1.2), .5, -3)), lambda: mix((cut(399011, .03, .12, hi=150), 0, 0), (cut(386207, .01, .2, hi=150, b=.05), .16, 0), (cut(340494, .83, .2, hi=200, b=.15, k=1.2), .4, -3))],
    'load': [lambda: mix((cut(386404, .03, .5, hi=40, b=.35, k=.8), 0, 0), (cut(389665, .54, .35, hi=45, b=.25), .01, -2), (cut(340494, .49, .25, hi=100, b=.2, k=.8), .12, -7))],
    'error': [lambda: lp(mix((part(418898, .02, .15, .004, .02, hi=150, k=.6), 0, 0), (part(418898, .02, .2, .004, .03, hi=150, k=.6), .27, 0)), 3500)],
    'beep': [lambda: part(431841, 5.3, 5.62, .006, .1, hi=200, k=1.5)],
    'lose': [lambda: part(175409, .2, 4.7, .02, .5, hi=80)],
    'win': [lambda: mix((part(274510, .1, 1.85, .02, .25, hi=110), .05, 0), (part(331542, 5.85, 6.95, .004, .05, hi=130), .0, -7), (part(331542, 7.65, 8.25, .004, .15, hi=130), 1.15, -7))],
    # -------------------------------------------------------------- loops
    'engine_t1_idle': [lambda: grit(idle(119449, 2.0, 8.0, hi=35), gain=-8)],
    'engine_t1': [lambda: grit(motor(148628, 9.95, 12.0, 11.0, 240, hi=50, trim=(.15, .05)), gain=-5)],
    'engine_t1_off': [lambda: grit(motor(148628, 17.1, 19.3, 18.2, 262, hi=45, k=.94, lo=900), gain=-9)],
    'engine_t2_idle': [lambda: grit(motor(432638, 1.58, 2.78, 2.0, 85, hi=32, k=.74, cross=.1, trim=(.02, .03)), gain=-7)],
    'engine_t2': [lambda: grit(chain(432638, VETTE, 90, hi=42, k=1.28), gain=-7)],
    'engine_t2_off': [lambda: grit(loops((chain(432638, VETTE[:2], 90, hi=40, k=1.2, lo=1100), 0), (idle(433866, .15, 1.95, hi=45, k=1.5, lo=1500), -2)), gain=-9)],
    'engine_t3_idle': [lambda: grit(idle(157142, .3, 3.3, hi=40, lo=3800), gain=-8)],
    'engine_t3': [lambda: grit(loops((motor(339137, .06, 1.18, .7, 200, hi=45, k=.74, cross=.09, trim=(.02, .03)), 0), (chain(432638, VETTE, 90, hi=40, k=1.14), 0)), gain=-7)],
    'engine_t3_off': [lambda: grit(loops((chain(432638, VETTE[:2], 90, hi=40, k=1.08, lo=1000), 0), (idle(157142, .3, 3.3, hi=40, lo=1500, k=1.45), -1)), gain=-9)],
    'engine_t4_idle': [lambda: grit(idle(157142, .3, 3.3, hi=32, lo=3800, k=.86), gain=-6)],
    'engine_t4': [lambda: grit(loops((motor(127981, .3, 1.5, .75, 240, hi=36, k=.84, cross=.08, trim=(.05, .03)), 0), (motor(339137, .06, 1.18, .7, 200, hi=40, k=.62, cross=.09, trim=(.02, .03)), 0), (chain(432638, VETTE, 90, hi=34, k=.98), 0)), gain=-6)],
    'engine_t4_off': [lambda: grit(loops((chain(432638, VETTE[:2], 90, hi=34, k=.94, lo=1000), 0), (idle(157142, .3, 3.3, hi=34, lo=1600, k=1.25), 0)), gain=-8)],
    'skid': [lambda: noise_loop(71739, 5.2, 7.4, hi=300, cross=.3, flat=1.0)],
    'wind': [lambda: loops((noise_loop(50901, 9.8, 13.2, hi=70, lo=6000, cross=.5), 0), (noise_loop(425044, 1.7, 4.4, hi=60, lo=2500, cross=.4), -3))],
    'gravel': [lambda: noise_loop(97605, 15.2, 21.0, hi=90)],
    'blower': [lambda: shelf(idle(340832, .3, 3.0, hi=850, cross=.2), 5000, -3)],
    'boost_burn': [lambda: noise_loop(176724, 1.8, 6.2, hi=90, cross=.5)],
    'bike_scrape': [lambda: noise_loop(340606, .5, 1.6, hi=180, cross=.2, k=.9)],
    'bike_engine': [lambda: grit(motor(163596, .7, 3.5, 2.0, 285, hi=70), gain=-7)],
    'truck_engine': [lambda: grit(motor(406194, 9.0, 13.5, 11.0, 390, hi=45), gain=-7)],
    'rammer_engine': [lambda: grit(loops((chain(432638, VETTE, 90, hi=34, k=.62), 1), (idle(340640, .5, 4.9, hi=50, k=.8), 0), (idle(340681, 1.0, 2.7, hi=60, k=.9), -3)), gain=-4)],
    'boss_engine': [lambda: grit(loops((idle(328615, 2.0, 9.0, hi=28, k=.85), 1), (motor(406194, 9.0, 13.5, 11.0, 390, hi=40, k=.62), 0)), gain=-3)],
    'amb_swamp': [lambda: noise_loop(344118, 1.0, 11.5, hi=120)],
    'amb_desert': [lambda: loops((noise_loop(422859, 4.0, 6.1, hi=60, lo=2500, k=.78, cross=.45, flat=1.0), 0), (noise_loop(420322, .5, 2.15, hi=120, lo=3000, k=.6, cross=.4, flat=1.0), -5))],
    'amb_city': [lambda: noise_loop(184609, 9.5, 19.0, hi=60, lo=5000)],
    'amb_rain': [lambda: noise_loop(415236, .6, 9.3, hi=150)],
}
LOOPS = {'engine_t1', 'engine_t2', 'engine_t3', 'engine_t4', 'engine_t1_idle', 'engine_t2_idle', 'engine_t3_idle', 'engine_t4_idle', 'engine_t1_off', 'engine_t2_off', 'engine_t3_off', 'engine_t4_off',
    'blower', 'boost_burn', 'wind', 'skid', 'gravel', 'bike_engine', 'truck_engine', 'rammer_engine', 'boss_engine', 'bike_scrape', 'amb_desert', 'amb_rain', 'amb_swamp', 'amb_city'}
QUALITY = {}      # Vorbis compression per sound, 0 best to 1 smallest
# The runners-up for Billy's listening list. "use B" for a name = move its line from here into SOUNDS and build again (build_sounds.py <sources> <name>).
B = {
    'engine_t1': [lambda: grit(motor(152661, 16.6, 19.9, 18.5, 275, hi=50, k=.9), gain=-8)],
    'engine_t4': [lambda: grit(loops((chain(432638, VETTE, 90, hi=34, k=.9), 1), (motor(152661, 16.6, 19.9, 18.5, 275, hi=40, k=.6), 0)), gain=-5)],
    'mg_t1': [lambda t=t: shelf(mix((cut(257874, t, .19, hi=70, b=.1, k=.9), 0, 0), (cut(231245, .6, .35, hi=60, lo=1500, b=.28, k=1.1), .002, -4)), 120, 3, high=False) for t in (.1, .3, .5, .9)],
    'mg_t3': [lambda t=t: shelf(body_tail(239138, t, .12, 1.79, .55, hi=42, k=1.04), 2500, 3) for t in (1.14, 1.3, 1.45, 1.6)],
    'skid': [lambda: noise_loop(71740, 3.4, 5.45, hi=350, cross=.25, flat=1.0)],
    'hit': [lambda t=t, g=g: mix((cut(g, t, .3, hi=50, b=.2, k=.85), 0, 0), (cut(402402, .02, .3, hi=200, b=.2) if HAVE(402402) else cut(404829, .04, .25, hi=200, b=.15, k=.9), .01, -5), (cut(348244, .02, .12, hi=70, b=.06, k=.8), 0, 0)) for g, t in ((187136, .36), (389665, .54), (187136, .68))],
    'crash': [lambda h=h, k=k: mix((cut(400866, h, .6, hi=35, b=.4, k=.62), 0, 0), (cut(369924, 3.83, 1.0, hi=60, b=.7, k=.8), .004, -1), (cut(371786, .08, 1.3, hi=300, b=.9), .04, -4), (part(340608, 1.9, 2.9, .01, .4, hi=200, k=k), .05, -4)) for h, k in ((1.7, .9), (5.25, .82))],
    'glass_shatter': [lambda: cut(371786, .08, 1.5, hi=100, b=1.0), lambda: cut(371786, .08, 1.5, hi=100, b=1.0, k=1.1)],
    'groan': [lambda a=a, b=b: grit_shot(part(185069, a, b, .06, .4, hi=60)) for a, b in ((.2, 2.2), (3.9, 5.9), (7.5, 9.3), (11.3, 13.7))],
    'rammer_roar': [lambda: grit_shot(part(152661, 5.95, 8.35, .12, .7, hi=45, k=.62), -2)],
}
def grit_shot(x, gain=-6): return _grit(x, gain=gain)
# ------------------------------------------------------------------ what each sound is, for the credits and the Dev Tool: group, in plain words, where it is heard
ABOUT = [
    ('Car', [('engine_t1_idle', 'T1 engine, idle', 'rolling slowly'), ('engine_t1', 'T1 engine, pulling', 'driving'), ('engine_t1_off', 'T1 engine, easing off', 'braking, coasting'), ('engine_t2_idle', 'T2 engine, idle', 'rolling slowly'), ('engine_t2', 'T2 engine, pulling', 'driving; the street race rival, higher'), ('engine_t2_off', 'T2 engine, easing off', 'braking, coasting'),
        ('engine_t3_idle', 'T3 engine, idle', 'rolling slowly'), ('engine_t3', 'T3 engine, pulling', 'driving'), ('engine_t3_off', 'T3 engine, easing off', 'braking, coasting'), ('engine_t4_idle', 'T4 engine, idle', 'rolling slowly'), ('engine_t4', 'T4 engine, pulling', 'driving'), ('engine_t4_off', 'T4 engine, easing off', 'braking, coasting'), ('blower', 'Blower whine', 'on top of the T4 engine'),
        ('gear', 'Gear change', 'changing up'), ('boost', 'Nitrous hit', 'the NOS button'), ('boost_burn', 'Nitrous burning', 'while the boost lasts'), ('skid', 'Tire skid', 'hard swerves and hard braking'), ('gravel', 'Gravel', 'tires on the shoulder'), ('wind', 'Wind', 'louder with speed')]),
    ('Your guns', [('mg_t1', 'Machine gun T1', 'salvaged .30 cal'), ('mg_t2', 'Machine gun T2', 'rebuilt .30 cal'), ('mg_t3', 'Machine gun T3', 'heavy-barrel .50'), ('mg_t4', 'Machine gun T4', 'twin-feed .50'), ('headgun_t1', 'Headlight guns T1', 'front guns'), ('headgun_t2', 'Headlight guns T2', 'front guns'), ('headgun_t3', 'Headlight guns T3', 'front guns'), ('headgun_t4', 'Headlight guns T4', 'front guns'),
        ('headgun_deploy', 'Headlight guns come out', 'front guns'), ('gun_deploy', 'Main gun swings out', 'the gunner deploys or stows it'), ('pistol', 'Handgun', 'driver, gunner, armed passenger'), ('casing', 'Brass casing', 'after machine gun rounds'), ('empty', 'Dry fire', 'FIRE with no ammo'),
        ('rocket_launch', 'Rocket leaves its tube', 'the rocket button'), ('rocket_load', 'The next rocket goes in', 'just before the rocket button lights up again')]),
    ('Radio', [('radio_tune', 'Turning the dial', 'the radio button, every new station'), ('radio_off', 'Radio off', 'the radio button, after the last station')]),
    ('Impacts', [('hit', 'Car hits a zombie', 'small zombie'), ('big_hit', 'Car hits a big zombie', 'big zombie'), ('crash', 'Crash', 'roadblock, head-on, wreck'), ('ram_metal', 'Metal on metal', 'trading paint, rammed from behind'), ('panel_tear', 'Panel tears off', 'your car and raiders'), ('glass_crack', 'Glass cracks', 'a window cracks'), ('glass_shatter', 'Glass shatters', 'a window goes'), ('bullet_metal', 'Bullet on metal', 'hits on raiders and on you'), ('bullet_glass', 'Bullet on glass', 'waiting for a caller'), ('ricochet', 'Ricochet', 'raider gunfire'), ('body_thud', 'Body hits the road', 'ragdolls'),
        ('tire_pop', 'Tire goes', 'waiting for a caller'), ('caltrops', 'Caltrops', 'waiting for a caller'), ('oil', 'Oil spilled', 'waiting for a caller'), ('mine_drop', 'Mine dropped', 'boss'), ('mine_blast', 'Mine goes off', 'boss')]),
    ('Zombies', [('groan', 'Groan', 'zombies near the car'), ('big_groan', 'Big zombie groan', 'big ones near the car'), ('zombie_attack', 'Attack', 'grabs the car'), ('grab', 'Hands on the car', 'grabs car or trailer')]),
    ('Raiders', [('bike_engine', 'Bike engine', 'one per bike'), ('truck_engine', 'Truck engine', 'technical, flatbed'), ('rammer_engine', 'Rammer engine', 'rammer'), ('boss_engine', 'Boss hauler engine', 'boss'), ('bike_rev', 'Bike rev (warning)', 'a bike arrives'), ('rammer_roar', 'Rammer roar (warning)', 'before every charge'), ('horn', 'Car horn (warning)', 'technical, rival, roadblock'), ('boss_horn', 'Boss horn (warning)', 'boss'),
        ('raider_mg', 'Mounted gun', 'technical'), ('raider_smg', 'Machine pistol', 'SMG bike'), ('raider_rifle', 'Rifle', 'flatbed riflemen'), ('bottle_throw', 'Bottle thrown', 'bike'), ('bottle_burst', 'Fire bottle bursts', 'bike'), ('bat_hit', 'Bat on the car', 'bike'), ('bike_crash', 'Bike crash', 'a bike is wrecked'), ('bike_scrape', 'Bike scrapes along', 'waiting for a caller'), ('hatch_break', 'Hatch breaks', 'boss'), ('ramp_drop', 'Ramp drops', 'boss')]),
    ('Travel and menus', [('depart', 'Setting off', 'a run starts'), ('arrive', 'Pulling in', 'reaching the depot'), ('exit_ramp', 'Leaving by the ramp', 'waiting for a caller'), ('pickup', 'Pickup', 'gas, ammo, paint'), ('cash', 'Cash', 'pay, repairs'), ('buy', 'Bought', 'buying a part'), ('fit', 'Part fitted', 'fitting a part'), ('load', 'Cargo loaded', 'loading a job'), ('click', 'Tap', 'every button'), ('error', 'Not possible', 'no nitrous fitted'), ('beep', 'Race countdown', 'street race'), ('win', 'Won', 'street race'), ('lose', 'Lost', 'street race')]),
    ('Places', [('amb_desert', 'Desert wind', 'desert, high desert, plains'), ('amb_swamp', 'Swamp insects', 'swamp'), ('amb_city', 'City hum', 'city'), ('amb_rain', 'Rain', 'waiting for weather')]),
]
