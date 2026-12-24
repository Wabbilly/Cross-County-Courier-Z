#!/usr/bin/env python3
"""Makes the app icon (default, dark, tinted, and one marked TEST for the test app) and the launch image, into assets/app/.

    python3 tools/ios/make_icons.py --godot <path to Godot 4.6>        renders the car from the game, then paints
    python3 tools/ios/make_icons.py                                    paints again from the last renders

Switches:
    --paint=2d6aa3          another colour for the car (default: the paint a new game starts with)
    --look=gun:3,roof:4     other parts on it (front, plate, win, roof, engine, rim, gun, headgun, fuel, stance)
    --turn=50               how far the machine gun is swung out, degrees
    --z=ffe9bf --rays=d8371f,f0672a      colours of the Z and of the sunburst
    --work=<folder>         where the renders go (default: a folder in the system's temp folder)
    --out=<folder>          where the pictures go (default: assets/app)

The car, the zombies' hands and the launch image come out of the game itself (tools/ios/app_art.gd; cameras and lamps in app_art.json).
Needs: pip install opencv-python-headless numpy cairocffi fonttools brotli. On a computer with no screen also xvfb-run. No stock or generated art.
"""
import json, math, os, shutil, subprocess, sys, tempfile
import cv2, numpy as np, cairocffi as cairo
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ARGS = {}
_rest = sys.argv[1:]
while _rest:
    a = _rest.pop(0)
    if a in ("-h", "--help"): print(__doc__); sys.exit()
    k, _, v = a.lstrip("-").partition("=")
    ARGS[k] = v if v else (_rest.pop(0) if _rest and not _rest[0].startswith("--") else "")
WORK = ARGS.get("work") or os.path.join(tempfile.gettempdir(), "courier_app_art")
OUT = ARGS.get("out") or os.path.join(ROOT, "assets", "app")
S = 2048                       # painted at twice the size, then halved
INK = "140b12"                 # outlines
Z = ARGS.get("z", "ffe9bf")
RAYS = ARGS.get("rays", "d8371f,f0672a").split(",")
GROUND = "2a1622"
FONT = TTFont(os.path.join(ROOT, "assets", "fonts", "saira-stencil-one-latin-400-normal.woff"))      # the title screen's own

# ---------- the renders
def render(godot):
    shots = json.load(open(os.path.join(HERE, "app_art.json")))
    car = shots[0]
    if "paint" in ARGS: car["look"]["paint"] = "#" + ARGS["paint"].lstrip("#")
    if "turn" in ARGS: car["gun"] = float(ARGS["turn"])
    for pair in filter(None, ARGS.get("look", "").split(",")):
        k, v = pair.split(":"); car["look"][k] = int(v)
    os.makedirs(WORK, exist_ok=True)
    todo = os.path.join(WORK, "shots.json")
    json.dump(shots, open(todo, "w"))
    cmd = [godot, "--path", ROOT, "--rendering-driver", "opengl3", "--resolution", "%dx%d" % (S, S), "res://tools/ios/app_art.tscn", "--", "--shots=" + todo, "--out=" + WORK]
    if sys.platform.startswith("linux") and shutil.which("xvfb-run"): cmd = ["xvfb-run", "-a", "-s", "-screen 0 %dx%dx24" % (S, S)] + cmd
    with tempfile.TemporaryDirectory() as home:
        log = subprocess.run(cmd, env=dict(os.environ, XDG_DATA_HOME=home), capture_output=True, text=True)
    if log.stdout.count("SHOT") != len(shots): sys.exit("The game did not render every picture:\n" + (log.stdout + log.stderr)[-3000:])

def load(name): return cv2.imread(os.path.join(WORK, name + ".png"), -1).astype(np.float32) / 255

# ---------- painting. Pictures are BGR, 0 to 1; layers have a fourth channel and are already multiplied by it.
def bgr(h): return np.array([int(h[i:i + 2], 16) for i in (4, 2, 0)], np.float32) / 255
def rgb(h): return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
YY, XX = np.mgrid[0:S, 0:S].astype(np.float32) / S

def draw(paint):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    c = cairo.Context(s); c.scale(S, S); paint(c)
    return np.frombuffer(s.get_data(), np.uint8).reshape(S, S, 4).astype(np.float32) / 255

def over(img, layer): return layer[..., :3] + img * (1 - layer[..., 3:])
def place(scale, dx, dy, turn=0):
    m = cv2.getRotationMatrix2D((S / 2, S / 2), turn, scale); m[:, 2] += (dx * S, dy * S); return m
def warp(a, m): return cv2.warpAffine(a, m, (S, S), flags=cv2.INTER_LINEAR)
def soft(m, s=3.0): return np.clip((cv2.GaussianBlur(m.astype(np.float32), (0, 0), s) - .5) * s * 1.6 + .5, 0, 1)      # a clean drawn edge
def fat(m, r): return cv2.dilate(m.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1)))
def blur(a, s):
    q = cv2.GaussianBlur(cv2.resize(a, (S // 4, S // 4), interpolation=cv2.INTER_AREA), (0, 0), s / 4)
    return cv2.resize(q, (S, S), interpolation=cv2.INTER_LINEAR)

def text(c, word, cx, cy, h, turn=0, wide=1.0):      # the outline of a word, as a path, its capitals h high
    glyphs, cmap = FONT.getGlyphSet(), FONT.getBestCmap()
    runs, at = [], 0
    for ch in word:
        pen = DecomposingRecordingPen(glyphs); glyphs[cmap[ord(ch)]].draw(pen)
        runs.append((at, pen.value)); at += glyphs[cmap[ord(ch)]].width
    pts = [(x + o, y) for o, v in runs for _, a in v for x, y in a]
    x0, x1, y0, y1 = min(p[0] for p in pts), max(p[0] for p in pts), min(p[1] for p in pts), max(p[1] for p in pts)
    k = h / (y1 - y0)
    c.save(); c.translate(cx, cy); c.rotate(math.radians(turn)); c.scale(k * wide, -k); c.translate(-(x0 + x1) / 2, -(y0 + y1) / 2)
    for o, v in runs:
        cur = (0, 0)
        for op, a in v:
            a = [(x + o, y) for x, y in a]
            if op == "moveTo": c.move_to(*a[0])
            elif op == "lineTo": c.line_to(*a[0])
            elif op == "curveTo": c.curve_to(*a[0], *a[1], *a[2])
            elif op == "qCurveTo":
                for i in range(len(a) - 1):
                    m, e = a[i], a[i + 1] if i == len(a) - 2 else ((a[i][0] + a[i + 1][0]) / 2, (a[i][1] + a[i + 1][1]) / 2)
                    c.curve_to(cur[0] + 2 / 3 * (m[0] - cur[0]), cur[1] + 2 / 3 * (m[1] - cur[1]), e[0] + 2 / 3 * (m[0] - e[0]), e[1] + 2 / 3 * (m[1] - e[1]), *e); cur = e
            elif op == "closePath": c.close_path()
            if a: cur = a[-1]
    c.restore()

def sunburst(c):
    c.set_source_rgb(*rgb(RAYS[0])); c.paint(); c.set_source_rgb(*rgb(RAYS[1]))
    n, cx, cy = 11, .55, .62
    for i in range(n):
        a = 2 * math.pi * i / n - .1; b = a + math.pi / n
        c.move_to(cx, cy); c.line_to(cx + 1.7 * math.cos(a), cy + 1.7 * math.sin(a)); c.line_to(cx + 1.7 * math.cos(b), cy + 1.7 * math.sin(b)); c.close_path(); c.fill()

def big_z(c):
    c.set_line_join(cairo.LINE_JOIN_MITER); c.set_source_rgb(*rgb(INK)); c.set_line_width(.05)
    text(c, "Z", .553, .360, .54, -6, 1.25); c.stroke_preserve(); c.fill()      # its shadow, a block of ink
    text(c, "Z", .535, .342, .54, -6, 1.25); c.stroke()
    text(c, "Z", .535, .342, .54, -6, 1.25); c.set_source_rgb(*rgb(Z)); c.fill()

def ground(c):
    c.set_source_rgb(*rgb(GROUND)); c.move_to(0, .80); c.line_to(1, .74); c.line_to(1, 1); c.line_to(0, 1); c.fill()

def car_layer(ring):
    a, kind, n = load("car_beauty"), load("car_id"), load("car_normal")
    kind = np.rint(kind[..., 2] * 255 / 16).astype(np.int32) * (kind[..., 3] > .5)      # what is what: the KINDS in app_art.gd
    solid = (kind > 0).astype(np.uint8)
    solid &= cv2.dilate(cv2.morphologyEx(solid, cv2.MORPH_OPEN, np.ones((9, 9), np.uint8)), np.ones((5, 5), np.uint8))      # without the aerial, a hair at this size
    n = n[..., 2::-1] * 2 - 1
    up = np.clip(n[..., 1], -1, 1)
    col = a[..., :3].copy()
    # more depth: the top catches the sky, the flanks and the belly fall away
    shade = .70 + .42 * np.clip(up * .5 + .5, 0, 1) + .12 * np.clip(n[..., 0], -.6, 1)
    paint = kind == 1
    col[paint] *= np.clip(shade, .4, 1.25)[paint][:, None]
    metal = np.isin(kind, (2, 14)); col[metal] = np.clip((col[metal] - .40) * 1.45 + .50, 0, 1)
    arms = np.isin(kind, (11, 13)); col[arms] = np.clip(col[arms] * 1.12, 0, 1)
    dark = np.isin(kind, (8, 15)); col[dark] = np.clip(col[dark] - .12, 0, 1) * .42 + bgr("0e1a38") * .62
    grey = col.mean(2, keepdims=True); col = np.clip(grey + (col - grey) * 1.18, 0, 1)
    steel = (kind == 13) & (col.max(2) - col.min(2) < .30); col[steel] = col[steel].mean(1, keepdims=True) * bgr("e6eef6") * .98      # bare steel, not pink
    plate = kind == 7; col[plate] = bgr("efe3c4") * (.78 + .22 * up[plate][:, None])      # no words on it: too small to read, and the old name
    lamp = kind == 4; col[lamp] = np.maximum(col[lamp], bgr("fff6d8"))
    edge = np.clip(1 - n[..., 2], 0, 1) ** 2 * np.clip(up + .1, 0, 1); col += (edge * ~lamp)[..., None] * bgr("ffb868") * .28
    m = soft(solid, 1.6)[..., None]
    o = soft(fat(solid, ring), 4)
    return np.dstack([(np.clip(col, 0, 1) * m + bgr(INK) * (1 - m)) * o[..., None], o]), lamp.astype(np.float32), solid

def hand_layer(name, ring):      # a zombie's own arms, gone green
    a = load(name + "_beauty"); m = a[..., 3] > .5
    l = np.clip(a[..., :3].max(2) * 1.15, 0, 1)[..., None]
    col = bgr("4a7a2c") * (1 - l) + bgr("d6f58a") * l
    o = soft(fat(m, ring), 3); k = soft(m, 1.6)[..., None]
    return np.dstack([(col * k + bgr(INK) * (1 - k)) * o[..., None], o])

def icon(dark=False):
    img = over(np.zeros((S, S, 3), np.float32), draw(sunburst))
    if dark:      # the same picture with the sunburst turned down
        g = img.mean(2, keepdims=True); img = (img * .85 + g * .15) * .30 + bgr("0c1024") * .22
    else:
        d = np.hypot(XX - .55, YY - .62)[..., None]; img = img * (1.10 - .20 * np.clip(d, 0, 1))
    img = over(img, draw(ground))
    img = over(img, draw(big_z))
    m = place(1.07, 0, .21)
    layer, lamp, solid = car_layer(20)
    s = blur(np.roll(warp(solid.astype(np.float32), m), int(.03 * S), 0), 20) * np.clip((YY - .70) * 6, 0, 1)
    img = img * (1 - .8 * s[..., None])
    img = over(img, warp(layer, m))
    g = np.clip(blur(warp(lamp, m), 16) * .9 + blur(warp(lamp, m), 50) * 1.7, 0, .9)[..., None]
    img = img + (1 - img) * g * bgr("ffe2a0")
    for name, k, x, y, t in (("hand_l", 1.6, -.36, .80, -10), ("hand_r", 1.75, .20, .83, 10)): img = over(img, warp(hand_layer(name, 11), place(k, x, y, t)))
    return np.clip(img, 0, 1)

def tinted(img):      # iOS wants grey and puts the owner's colour over it
    g = img.max(2) * .6 + img @ np.array([.114, .587, .299], np.float32) * .55
    return np.dstack([np.clip((g - .10) * 1.18, 0, 1)] * 3)

def test_band(c):      # so that the test app is never taken for the game
    c.set_source_rgb(*rgb(INK)); c.rectangle(0, .715, 1, .285); c.fill()
    c.set_source_rgb(*rgb("ffcf24")); c.rectangle(0, .74, 1, .26); c.fill()
    c.set_source_rgb(*rgb(INK)); text(c, "TEST", .5, .855, .155, 0, 1.12); c.fill()

def save(name, img):
    small = cv2.resize(img, (1024, 1024), interpolation=cv2.INTER_AREA) if img.shape[0] == S else img
    assert small.shape[2] == 3      # no transparency: the App Store refuses it
    cv2.imwrite(os.path.join(OUT, name), (np.clip(small, 0, 1) * 255 + .5).astype(np.uint8))
    print(name, "%d x %d" % (small.shape[1], small.shape[0]))

if __name__ == "__main__":
    if ARGS.get("godot"): render(ARGS["godot"])
    if not os.path.exists(os.path.join(WORK, "car_beauty.png")): sys.exit("No renders yet: run it once with --godot <path to Godot 4.6>")
    os.makedirs(OUT, exist_ok=True)
    day, night = icon(), icon(True)
    save("icon_1024.png", day)
    save("icon_1024_dark.png", night)
    save("icon_1024_tinted.png", tinted(night))
    save("icon_test_1024.png", over(day, draw(test_band)))
    save("splash.png", load("dusk")[..., :3])
