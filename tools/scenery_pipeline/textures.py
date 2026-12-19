#!/usr/bin/env python3
"""Makes the scenery's pictures from CC0 sources (Poly Haven, ambientCG) and drawn signs.
   python3 textures.py <source folder> <repo folder> [solid|leaf|ground|road|sky]
The source folder holds ph/<asset>/ and acg/<asset>/ as fetched by fetch_ph.py and described in README.md.
  solid.webp   a sheet of tiles, one per layer of a texture array: walls, rock, bark, metal, signs. Mid grey = "take the colour of the vertex".
  leaf.webp    the same for cut-outs (leaves, grass, fences) with transparency.
  ground.webp  four grey tiles in R, G, B, A: sand, grass, rock, litter.    road.webp  asphalt grain, cracks, stains, worn paint.
The order of the layers is SOLID and LEAF below; models.py and scripts/scenery_cfg.gd use the names through layers.json."""
import sys, os, json, math, random
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

SRC, REPO = sys.argv[1], sys.argv[2]
WHAT = sys.argv[3:] or ["solid", "leaf", "ground", "road"]
OUT = os.path.join(REPO, "assets/scenery")
FONTS = os.path.join(REPO, "assets/fonts")
os.makedirs(OUT, exist_ok=True)
N = 512
SOLID = ["plain", "strata", "rock", "rock2", "bark", "planks", "siding", "corrugated", "rustpaint", "rust", "concrete", "brick", "plaster", "roof", "block", "container",
         "palmbark", "fac_brick", "fac_brown", "fac_glass", "fac_bands", "fac_tower", "fac_dark", "paintmetal", "thatch", "carpaint", "trim_a", "trim_b",
         "ads_0", "ads_1", "ads_2", "ads_3", "ads_4", "ads_5", "tree_top", "spare"]
LEAF = ["fir", "pine", "broad", "fine", "bare", "sage", "creosote", "grass_dry", "grass_green", "weeds", "frond", "fan", "spike", "reeds", "moss", "cypress",
        "kudzu", "corn", "wheat", "chainlink", "lattice", "grove", "pinewall", "tumble"]
rnd = random.Random(7)
nrs = np.random.RandomState(7)

def blur(i, sd):      # a blur that goes round the edges, so tiles stay tiles
    q = min(i.shape[0], int(sd * 3) + 2); p = np.pad(i, ((q, q), (q, q)) + ((0, 0),) * (i.ndim - 2), mode="wrap")
    return cv2.GaussianBlur(p, (0, 0), sd)[q:-q, q:-q]

def rd(p, size=None):
    p = os.path.join(SRC, p)
    i = cv2.imread(p)
    if i is None: raise SystemExit("missing " + p)
    if size: i = cv2.resize(i, size, interpolation=cv2.INTER_AREA)
    return i[:, :, ::-1].astype(np.float32) / 255.0

def ph(a, m="Diffuse"):
    d = os.path.join(SRC, "ph", a)
    for e in ("jpg", "png"):
        if os.path.exists(f"{d}/{m}.{e}"): return rd(f"ph/{a}/{m}.{e}", (N, N))
    raise SystemExit("missing " + a + " " + m)

def noise(size, cells, octaves=4, seed=0, wrap=True):
    """Smooth noise that tiles, 0..1."""
    r = np.random.RandomState(seed); out = np.zeros((size, size), np.float32); amp = 1.0; tot = 0
    for o in range(octaves):
        c = cells * 2 ** o
        g = r.rand(c, c).astype(np.float32)
        g = np.pad(g, ((2, 2), (2, 2)), mode="wrap")
        k = size / c
        xs = (np.arange(size, dtype=np.float32) + .5) / k - .5 + 2
        mx, my = np.meshgrid(xs, xs)
        out += amp * cv2.remap(g, mx, my, cv2.INTER_CUBIC); tot += amp; amp *= .5
    out /= tot
    return np.clip((out - out.min()) / (out.max() - out.min()), 0, 1)

def neutral(i, keep=.35, contrast=1.0, dark=None):
    """Takes a photo's own colour out, so that the vertex colour decides: mean becomes mid grey. keep = how much of its colour variation stays."""
    m = i.reshape(-1, 3).mean(0)
    r = i / np.maximum(m, .03)
    g = r.mean(2, keepdims=True)
    r = g + (r - g) * keep
    low = blur(r, N / 5)      # no big blotches that show where it repeats
    r = r - (low - 1.0) * .6
    r = 1 + (r - 1) * contrast
    return np.clip(r * .5, .02, 1)

def sharpen(i, a=.6): return np.clip(i + (i - cv2.GaussianBlur(i, (0, 0), 1.2)) * a, 0, 1)

def font(name, px): return ImageFont.truetype(os.path.join(FONTS, name), px)
FB = next(f for f in os.listdir(FONTS) if "barlow" in f.lower() and "800" in f and f.endswith((".ttf", ".woff", ".woff2", ".otf")))
FS = next((f for f in os.listdir(FONTS) if "stencil" in f.lower() and f.endswith((".ttf", ".woff", ".woff2", ".otf"))), FB)
FK = next((f for f in os.listdir(FONTS) if "kalam" in f.lower() and f.endswith((".ttf", ".woff", ".woff2", ".otf"))), FB)
FO = next((f for f in os.listdir(FONTS) if "overpass" in f.lower() and "800" in f), FB)

def weather(img, rust=.5, seed=1, peel=.25, fade=.25):
    """Sun-bleached, streaked, peeling: for everything painted."""
    h, w = img.shape[:2]; s = max(h, w)
    n = noise(s, 5, 5, seed)[:h, :w]; n2 = noise(s, 24, 3, seed + 1)[:h, :w]
    g = img.mean(2, keepdims=True)
    img = img * (1 - fade) + (g * .5 + .36 * np.array([1.0, .95, .84])) * fade
    img = img * (.72 + .5 * n2[..., None])
    st = cv2.resize(nrs.rand(1, w // 5).astype(np.float32), (w, 1), interpolation=cv2.INTER_LINEAR)
    st = np.clip((st - .62) * 2.6, 0, 1) * np.linspace(1, .25, h, dtype=np.float32)[:, None]
    img = img * (1 - .5 * rust * st[..., None]) + np.array([.26, .13, .06]) * .5 * rust * st[..., None]
    bare = np.clip((n - (1 - peel)) * 9, 0, 1)[..., None]
    back = np.array([.46, .40, .32]) * (.65 + .6 * n2[..., None])
    return np.clip(img * (1 - bare) + back * bare, 0, 1)

def text(d, xy, s, f, fill, anchor="mm", squeeze=None): d.text(xy, s, font=f, fill=fill, anchor=anchor)

# ---------- billboards: made-up businesses only
def fit(d, s, name, px, wide):
    f = font(name, px)
    while d.textlength(s, font=f) > wide and px > 10:
        px -= 4; f = font(name, px)
    return f

def ad(k):
    W, H = 1024, 512
    im = Image.new("RGB", (W, H), "#d9cdb0"); d = ImageDraw.Draw(im)
    def big(y, s, c, px, n=FB, x=W // 2, wide=W - 80): d.text((x, y), s, font=fit(d, s, n, px, wide), fill=c, anchor="mm")
    if k == 0:      # motel
        d.rectangle([0, 0, W, H], fill="#1c4a55"); d.ellipse([650, -120, 1120, 340], fill="#d98a3a"); d.rectangle([0, 380, W, H], fill="#7c3524")
        big(150, "SUNDOWNER", "#f3e6c4", 190, x=380, wide=700); big(290, "MOTOR LODGE", "#f3e6c4", 110, x=380, wide=640); big(446, "POOL  ·  COLOR TV  ·  ICE", "#f3e6c4", 90)
    if k == 1:      # trading post
        d.rectangle([0, 0, W, H], fill="#d8b23a"); d.rectangle([0, 0, W, 130], fill="#8e2a1c"); big(66, "HERE IT IS!", "#f6ead0", 130)
        big(236, "RATTLESNAKE RAY'S", "#2a1a12", 150); big(360, "MOCCASINS · FOSSILS · CIDER", "#8e2a1c", 100); big(462, "NEXT EXIT", "#2a1a12", 90)
    if k == 2:      # dinosaur
        d.rectangle([0, 0, W, H], fill="#e7dcc0"); d.polygon([(40, 470), (90, 300), (70, 130), (150, 70), (210, 120), (150, 150), (190, 300), (330, 360), (420, 470), (330, 470), (300, 420), (200, 420), (180, 470)], fill="#4c6a34")
        big(130, "SEE THE", "#2a1a12", 100, x=700, wide=520); big(255, "DINOSAURS", "#8e2a1c", 170, x=690, wide=600); big(390, "41 MILES", "#2a1a12", 140, x=700, wide=520)
    if k == 3:      # lawyer
        d.rectangle([0, 0, W, H], fill="#16263f"); d.rectangle([0, 400, W, H], fill="#c9a227"); d.ellipse([70, 70, 270, 300], fill="#c79a78"); d.rectangle([40, 290, 300, 400], fill="#3a3a40"); d.rectangle([70, 60, 270, 120], fill="#4a3524"); d.rectangle([95, 170, 245, 196], fill="#111")
        big(130, "WRECKED?", "#f4ecd8", 190, x=660, wide=640); big(290, "CALL BIG EARL", "#f4ecd8", 130, x=660, wide=640); big(456, "HE DRIVES A HARD BARGAIN", "#16263f", 84)
    if k == 4:      # fireworks
        d.rectangle([0, 0, W, H], fill="#a01f1a"); 
        for i in range(24):
            a = i * math.tau / 24; d.line([(820 + math.cos(a) * 40, 200 + math.sin(a) * 40), (820 + math.cos(a) * 170, 200 + math.sin(a) * 170)], fill="#f2c53a", width=12)
        big(170, "FIREWORKS", "#f6ead0", 190, x=370, wide=680); big(320, "BUY ONE GET SIX", "#f2c53a", 120, x=370, wide=640); big(450, "OPEN TILL WE BLOW UP", "#f6ead0", 90)
    if k == 5:      # diner
        d.rectangle([0, 0, W, H], fill="#e9dec6"); d.rectangle([0, 330, W, H], fill="#2c7d78"); d.ellipse([60, 60, 330, 300], fill="#f5f0e2", outline="#2a1a12", width=10); d.ellipse([120, 110, 270, 250], fill="#e8a13a")
        big(110, "DOT'S DINER", "#a01f1a", 170, x=670, wide=620); big(245, "PIE ALL NIGHT", "#2a1a12", 120, x=670, wide=600); big(420, "EAT HERE GET GAS", "#f6ead0", 130)
    if k == 6:      # evacuation
        d.rectangle([0, 0, W, H], fill="#c8651b"); d.rectangle([24, 24, W - 24, H - 24], outline="#141414", width=14)
        big(130, "EVACUATION ROUTE", "#141414", 150, FS); big(270, "KEEP MOVING", "#141414", 170, FS); big(410, "DO NOT STOP FOR ANYONE", "#141414", 92, FS)
    if k == 7:      # painted over
        d.rectangle([0, 0, W, H], fill="#b9b09a"); big(150, "PEACE OF MIND", "#5a7a94", 130); big(260, "LIFE INSURANCE", "#5a7a94", 100)
        big(280, "TURN BACK", "#7c1410", 300, FK); big(450, "NOBODY LEFT", "#161616", 130, FK)
    if k == 8:      # casino
        d.rectangle([0, 0, W, H], fill="#3a1440"); d.ellipse([30, 40, 994, 400], outline="#e6b93c", width=18)
        big(170, "LUCKY COYOTE", "#f0d060", 190, wide=860); big(310, "CASINO & BUFFET", "#f6ead0", 110, wide=760); big(454, "LOOSEST SLOTS IN THE DESERT", "#e05a7a", 88)
    if k == 9:      # boots
        d.rectangle([0, 0, W, H], fill="#5a3420"); d.polygon([(90, 60), (250, 60), (240, 300), (400, 380), (400, 450), (80, 450)], fill="#c98a4a"); big(160, "BOOTS", "#f0e2c0", 230, x=700, wide=520); big(330, "LONE MULE WESTERN WEAR", "#f0e2c0", 90, x=700, wide=560); big(440, "10,000 PAIRS", "#e0b040", 90, x=700)
    if k == 10:     # peaches
        d.rectangle([0, 0, W, H], fill="#8fb0a0"); d.ellipse([70, 90, 370, 400], fill="#e58a4a"); d.ellipse([220, 40, 380, 130], fill="#3f6a30"); big(150, "PEACHES", "#7a2a14", 210, x=690, wide=580); big(300, "PECANS · PEANUTS", "#2a3a20", 110, x=690, wide=580); big(430, "MAMA JUNE'S FARM STAND", "#2a3a20", 84, x=690, wide=600)
    if k == 11:     # repent
        d.rectangle([0, 0, W, H], fill="#e4dcc8"); big(150, "ARE YOU READY?", "#141414", 170); big(310, "HE IS COMING", "#8e1c14", 190); big(450, "SO ARE THEY", "#141414", 120, FK)
    a = np.asarray(im).astype(np.float32) / 255
    a = cv2.resize(a, (N, N // 2), interpolation=cv2.INTER_AREA)
    for x in range(0, N, 102): a[:, x:x + 1] *= .6      # the sheets it is pasted from
    a = weather(a, .7, 40 + k, .2 if k != 7 else .3, .22)
    if k in (2, 9, 4):      # a sheet hanging off
        x0 = 102 * rnd.randint(0, 3); a[: rnd.randint(90, 200), x0:x0 + 102] = np.array([.33, .27, .2]) * (.7 + .5 * noise(N, 16, 3, k)[:1, :102, None])
    return a

def cell(sheet, c, r, w, h, draw, seed, rust=.4, peel=.1, fade=.12, q=128):
    W, H = w * q * 2, h * q * 2
    im = Image.new("RGB", (W, H), "#777"); draw(ImageDraw.Draw(im), W, H)
    a = cv2.resize(np.asarray(im).astype(np.float32) / 255, (w * q, h * q), interpolation=cv2.INTER_AREA)
    sheet[r * q:(r + h) * q, c * q:(c + w) * q] = weather(a, rust, seed, peel, fade)

def panes(d, W, H, nx, ny, frame, glass, broken=False, boards=False):
    d.rectangle([0, 0, W, H], fill=frame); m = W // 14 + 4; pw = (W - m) / nx; phh = (H - m) / ny
    for i in range(nx):
        for j in range(ny):
            b = [m + i * pw, m + j * phh, (i + 1) * pw, (j + 1) * phh]; d.rectangle(b, fill=glass)
            d.polygon([(b[0], b[1] + (b[3] - b[1]) * .7), (b[0] + (b[2] - b[0]) * .7, b[1]), (b[2], b[1]), (b[0], b[3])], fill=tuple(min(255, c + 16) for c in glass))
            if broken and (i + j) % 2 == 0:
                cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2; r = (b[2] - b[0]) * .42
                d.polygon([(cx + math.cos(k * .7) * r * (1 if k % 2 else .45), cy + math.sin(k * .7) * r * (1.2 if k % 2 else .5)) for k in range(9)], fill=(6, 6, 7))
    if boards:
        for k in range(4):
            y = H * (.08 + .24 * k); t = rnd.randint(-14, 14); d.polygon([(0, y + t), (W, y - t), (W, y - t + H * .17), (0, y + t + H * .17)], fill=(118 + 10 * (k % 3), 92, 62), outline=(50, 38, 26))

def trim_a():      # windows, doors, car glass and wheels: 4 x 4 cells
    s = np.full((N, N, 3), .5, np.float32); g = (26, 30, 33)
    cell(s, 0, 0, 1, 1, lambda d, W, H: panes(d, W, H, 2, 2, (186, 176, 156), g), 1)
    cell(s, 1, 0, 1, 1, lambda d, W, H: panes(d, W, H, 2, 2, (150, 140, 122), g, True), 2)
    cell(s, 2, 0, 1, 1, lambda d, W, H: panes(d, W, H, 2, 2, (150, 140, 122), g, False, True), 3)
    def door(d, W, H):
        d.rectangle([0, 0, W, H], fill="#6a4630"); d.rectangle([W * .16, H * .08, W * .84, H * .46], fill="#3a2a20"); d.rectangle([W * .16, H * .56, W * .84, H * .92], fill="#573a28"); d.ellipse([W * .84, H * .5, W * .93, H * .56], fill="#b09a60")
    cell(s, 3, 0, 1, 1, door, 4)
    cell(s, 0, 1, 2, 1, lambda d, W, H: panes(d, W, H, 4, 1, (92, 90, 86), g, True), 5)
    def roll(d, W, H):
        for k in range(16): d.rectangle([0, k * H / 16, W, (k + .8) * H / 16], fill="#8e8a80"); d.rectangle([0, (k + .8) * H / 16, W, (k + 1) * H / 16], fill="#4a4844")
    cell(s, 2, 1, 1, 1, roll, 6, .9, .16)
    def mdoor(d, W, H): d.rectangle([0, 0, W, H], fill="#5b6468"); d.rectangle([W * .08, H * .04, W * .92, H], fill="#70797c"); d.rectangle([W * .58, H * .16, W * .8, H * .4], fill="#1a1c1e"); d.rectangle([W * .14, H * .5, W * .22, H * .6], fill="#222")
    cell(s, 3, 1, 1, 1, mdoor, 7, .8, .16)
    def shield(d, W, H):
        d.rectangle([0, 0, W, H], fill="#15181a"); d.polygon([(0, H), (W * .5, 0), (W * .72, 0), (W * .25, H)], fill="#23282b")
        cx, cy = W * .32, H * .45
        for k in range(15): a = k * .42; d.line([(cx, cy), (cx + math.cos(a) * W * .26, cy + math.sin(a) * H * .5)], fill="#70787a", width=3)
        for r in (.07, .14): d.ellipse([cx - W * r, cy - W * r * .8, cx + W * r, cy + W * r * .8], outline="#5d6567", width=3)
    cell(s, 0, 2, 2, 1, shield, 8, .15, .03, .1)
    cell(s, 2, 2, 2, 1, lambda d, W, H: (d.rectangle([0, 0, W, H], fill="#15181a"), d.polygon([(0, H * .8), (W * .6, 0), (W * .9, 0), (W * .2, H)], fill="#22272a")), 9, .15, .03, .1)
    def wheel(d, W, H):
        d.rectangle([0, 0, W, H], fill="#121212"); d.ellipse([4, 4, W - 4, H - 4], fill="#1d1c1b"); d.ellipse([W * .2, H * .2, W * .8, H * .8], fill="#6f6a60"); d.ellipse([W * .27, H * .27, W * .73, H * .73], fill="#8a8476")
        for k in range(8): a = k * math.tau / 8; x, y = W / 2 + math.cos(a) * W * .16, H / 2 + math.sin(a) * H * .16; d.ellipse([x - 9, y - 9, x + 9, y + 9], fill="#2a2724")
        d.ellipse([W * .43, H * .43, W * .57, H * .57], fill="#4a453c")
    cell(s, 0, 3, 1, 1, wheel, 10, .2, .05, .05)
    def nose(d, W, H):
        d.rectangle([0, 0, W, H], fill="#1b1b1b")
        for k in range(8): d.rectangle([W * .22, H * (.12 + k * .1), W * .78, H * (.16 + k * .1)], fill="#7f7c74")
        for x in (.02, .81): d.rectangle([W * x, H * .14, W * (x + .17), H * .82], fill="#9c9a90"); d.ellipse([W * (x + .01), H * .24, W * (x + .16), H * .74], fill="#c8c6b4")
    cell(s, 1, 3, 2, 1, nose, 11, .3, .06)
    def tail(d, W, H): d.rectangle([0, 0, W, H], fill="#3a3a3a"); d.rectangle([W * .06, H * .1, W * .94, H * .9], fill="#7a1712"); d.rectangle([W * .06, H * .42, W * .94, H * .58], fill="#b0aea2")
    cell(s, 3, 3, 1, 1, tail, 12, .3, .05)
    return s

def trim_b():      # signs and odds and ends: 4 x 4 cells
    s = np.full((N, N, 3), .5, np.float32)
    def sign(bg, fg, lines, n=FB, edge=None):
        def f(d, W, H):
            d.rectangle([0, 0, W, H], fill=bg)
            if edge: d.rectangle([10, 10, W - 10, H - 10], outline=edge, width=10)
            for i, t in enumerate(lines):
                h = H / len(lines); d.text((W / 2, h * (i + .5)), t, font=fit(d, t, n, int(h * .92), W * .86), fill=fg, anchor="mm")
        return f
    cell(s, 0, 0, 1, 2, lambda d, W, H: (d.rectangle([0, 0, W, H], fill="#a2271c"), [d.text((W / 2, H * (.1 + .2 * i)), c, font=font(FB, int(H * .2)), fill="#f3e4c0", anchor="mm") for i, c in enumerate("MOTEL")]), 21, .7, .18)
    cell(s, 1, 0, 2, 1, sign("#1e5a62", "#f0e2c0", ["NO VACANCY"], FB, "#d98a3a"), 22, .7, .15)
    cell(s, 1, 1, 1, 1, sign("#e2b63a", "#8e1c14", ["EAT"], FB, "#8e1c14"), 23, .7, .15)
    cell(s, 2, 1, 1, 1, sign("#e8e0cc", "#a01f1a", ["GAS"], FB, "#a01f1a"), 24, .7, .15)
    def us66(d, W, H):
        d.rectangle([0, 0, W, H], fill="#3a3630"); d.polygon([(W * .1, H * .12), (W * .3, H * .18), (W * .5, H * .1), (W * .7, H * .18), (W * .9, H * .12), (W * .95, H * .45), (W * .78, H * .78), (W * .5, H * .95), (W * .22, H * .78), (W * .05, H * .45)], fill="#e4dfcf")
        d.text((W / 2, H * .3), "OLD ROAD", font=font(FB, int(H * .16)), fill="#141414", anchor="mm"); d.text((W / 2, H * .6), "66", font=font(FB, int(H * .5)), fill="#141414", anchor="mm")
    cell(s, 3, 0, 1, 1, us66, 25, .7, .14)
    def haz(d, W, H):
        d.rectangle([0, 0, W, H], fill="#c9962a")
        for k in range(-4, 9): d.polygon([(k * W / 4, H), (k * W / 4 + W / 8, H), (k * W / 4 + W / 8 + H * .7, 0), (k * W / 4 + H * .7, 0)], fill="#181818")
    cell(s, 3, 1, 1, 1, haz, 26, .6, .16)
    def pump(d, W, H): d.rectangle([0, 0, W, H], fill="#a2271c"); d.rectangle([W * .12, H * .06, W * .88, H * .36], fill="#e8e0cc"); d.text((W / 2, H * .21), "00.00", font=font(FB, int(H * .2)), fill="#222", anchor="mm"); d.rectangle([W * .2, H * .46, W * .8, H * .62], fill="#e2b63a"); d.rectangle([W * .7, H * .66, W * .92, H * .96], fill="#1a1a1a")
    cell(s, 0, 2, 1, 1, pump, 27, .7, .14)
    cell(s, 1, 2, 2, 1, sign("#8a3f22", "#f0dfb4", ["TRADING POST"], FB, "#e2b63a"), 28, .8, .18)
    cell(s, 3, 2, 1, 1, sign("#c8651b", "#141414", ["ROAD", "CLOSED"], FS, "#141414"), 29, .5, .12)
    cell(s, 0, 3, 2, 1, sign("#d8cfb8", "#7c1410", ["KEEP OUT"], FK), 30, .6, .2)
    cell(s, 2, 3, 1, 1, sign("#e6e0d0", "#1c3f6a", ["ICE"], FB, "#1c3f6a"), 31, .6, .12)
    cell(s, 3, 3, 1, 1, sign("#20242a", "#e6b93c", ["CASH", "LOANS"], FB), 32, .6, .12)
    return s

def solid():
    L = {}
    L["plain"] = neutral(ph("asphalt_04"), .1, .7)
    L["strata"] = sharpen(neutral(ph("cliff_side"), .5, 1.0))
    L["rock"] = sharpen(neutral(ph("rock_boulder_dry"), .3, .9))
    L["rock2"] = sharpen(neutral(ph("rock_face_03"), .4, 1.3))
    L["bark"] = sharpen(neutral(ph("pine_bark"), .45, 1.0))
    L["planks"] = sharpen(neutral(ph("weathered_planks"), .4, 1.0))
    L["siding"] = sharpen(neutral(ph("weathered_plank_siding"), .4, 1.0))
    L["corrugated"] = neutral(ph("worn_corrugated_iron"), .7, .9)
    r = ph("rusty_metal_02"); r = r / np.percentile(r, 85) * .56; gold = np.clip((r.max(-1) - r.min(-1)) * 3.2 - .35, 0, 1)[..., None]; g = r.mean(-1, keepdims=True); L["rustpaint"] = np.clip(g * 1.08 * (1 - gold) + (.35 + g) * np.array([.62, .37, .25]) * gold, .03, 1)      # (the photo's rust is golden: browner here)
    L["rust"] = neutral(ph("rust_coarse_01"), .6, .9)
    c = neutral(ph("concrete_wall_004"), .2, 1.0); n = noise(N, 4, 5, 3)[..., None]; L["concrete"] = np.clip(c * (.78 + .44 * n), 0, 1)
    L["brick"] = sharpen(neutral(ph("red_brick_03"), .5, 1.0))
    p = ph("cracked_concrete_wall"); L["plaster"] = np.clip(neutral(p, .35, .55) * 1.02, 0, 1)
    L["roof"] = neutral(ph("grey_roof_01"), .2, .8)
    L["block"] = neutral(ph("concrete_block_wall"), .2, 1.1)
    L["container"] = neutral(ph("container_side"), .1, 1.6) * (.8 + .4 * noise(N, 6, 4, 9)[..., None])
    L["palmbark"] = neutral(ph("palm_tree_bark"), .3, .9)
    def fac(a, k, size=1.0, seed=0):
        i = rd(f"acg/{a}/{a}_1K-JPG_Color.jpg"); s = int(1024 * size); i = cv2.resize(i[:s, :s], (N, N), interpolation=cv2.INTER_AREA) * k
        n = noise(N, 3, 5, seed); d = noise(N, 14, 2, seed + 1)
        i = i * (.6 + .6 * n[..., None])      # soot and dust
        return np.clip(i, 0, 1), d
    for nm, a, k, s in [("fac_brick", "Facade018A", 1.1, 1), ("fac_brown", "Facade020A", 1.15, 1), ("fac_glass", "Facade001", 1.5, 1), ("fac_bands", "Facade006", .85, 1), ("fac_tower", "Facade021A", 1.35, .5), ("fac_dark", "Facade025A", 1.6, .5)]:
        i, d = fac(a, k, s, 60 + len(L))
        g = 16 if nm != "fac_bands" else 14      # windows blown in here and there
        for gy in range(g):
            for gx in range(g):
                if rnd.random() < .16:
                    y, x = gy * N // g, gx * N // g; q = i[y:y + N // g, x:x + N // g]; m = (q.mean(2) < .34)[..., None]; q[:] = np.where(m, q * .3, q)
        L[nm] = i
    L["paintmetal"] = neutral(ph("rusty_painted_metal"), .5, .8)
    t = rd("ph/reed_roof_03/Diffuse.jpg")[360:1000]; L["thatch"] = neutral(cv2.resize(t, (N, N), interpolation=cv2.INTER_AREA), .4, 1.2)
    n, n2 = noise(N, 4, 6, 11), noise(N, 20, 4, 12); cp = np.full((N, N, 3), .5, np.float32) * (.82 + .36 * n2[..., None]); m = np.clip((n - .62) * 7, 0, 1)[..., None]
    L["carpaint"] = cp * (1 - m) + np.array([.36, .2, .12]) * (.7 + .7 * n2[..., None]) * m
    L["trim_a"] = trim_a(); L["trim_b"] = trim_b()
    for k in range(6): L[f"ads_{k}"] = np.vstack([ad(k * 2), ad(k * 2 + 1)])
    L["tree_top"] = neutral(ph("leafy_grass"), .4, 1.6)
    L["spare"] = np.full((N, N, 3), .5, np.float32)
    sheet(L, SOLID, "solid", 6)

def sheet(L, order, name, cols):
    rows = math.ceil(len(order) / cols); ch = L[order[0]].shape[2]
    s = np.zeros((rows * N, cols * N, ch), np.float32)
    for i, k in enumerate(order): s[i // cols * N:(i // cols + 1) * N, i % cols * N:(i % cols + 1) * N] = L[k]
    im = Image.fromarray((np.clip(s, 0, 1) * 255 + .5).astype(np.uint8), "RGBA" if ch == 4 else "RGB")
    im.save(f"{OUT}/{name}.webp", quality=90, method=5, exact=True)
    print(name, im.size, os.path.getsize(f"{OUT}/{name}.webp") // 1024, "KB")

# ---------- cut-outs: composed from single leaves, twigs and blades
class Sprite:
    def __init__(self, a, al, df, box, anchor=(.5, 1.0)):
        A = cv2.imread(os.path.join(SRC, "ph", a, al), 0).astype(np.float32) / 255
        d = next(p for p in (df + ".jpg", df + ".png", f"textures/{a}_{df}_1k.jpg", f"textures/{a}_diff_1k.jpg") if os.path.exists(os.path.join(SRC, "ph", a, p)))
        C = rd(f"ph/{a}/{d}"); x, y, w, h = box
        if A.shape != C.shape[:2]: C = cv2.resize(C, A.shape[::-1])
        self.c, self.a, self.p = C[y:y + h, x:x + w], A[y:y + h, x:x + w], (anchor[0] * w, anchor[1] * h)
        self.h, self.w = h, w

class Canvas:
    def __init__(self, s=1024): self.s = s; self.c = np.zeros((s, s, 3), np.float32); self.a = np.zeros((s, s), np.float32)
    def put(self, sp, x, y, ang, scale, tone=1.0, tint=(1, 1, 1), flip=False):      # ang: 0 = growing up, clockwise; x, y in 0..1 from the top left
        M = cv2.getRotationMatrix2D(sp.p, -math.degrees(ang), scale); fx = -1 if flip else 1
        if flip: M = M @ np.array([[-1, 0, 2 * sp.p[0]], [0, 1, 0], [0, 0, 1]], float)
        M[0, 2] += x * self.s - sp.p[0]; M[1, 2] += y * self.s - sp.p[1]
        cs = np.array([[0, 0, 1], [sp.w, 0, 1], [0, sp.h, 1], [sp.w, sp.h, 1]], float) @ M.T
        x0, y0 = np.maximum(np.floor(cs.min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(cs.max(0)).astype(int) + 1, self.s)
        if x1 <= x0 or y1 <= y0: return
        M[0, 2] -= x0; M[1, 2] -= y0; sz = (int(x1 - x0), int(y1 - y0)); fl = cv2.INTER_AREA if scale < .5 else cv2.INTER_LINEAR
        src_a, src_c = sp.a, sp.c
        if scale < .5:      # shrink first, or thin things break up
            k = scale; src_a = cv2.resize(sp.a, None, fx=k, fy=k, interpolation=cv2.INTER_AREA); src_c = cv2.resize(sp.c, None, fx=k, fy=k, interpolation=cv2.INTER_AREA); M = M.copy(); M[:, :2] /= k
        a = cv2.warpAffine(src_a, M, sz, flags=cv2.INTER_LINEAR); c = cv2.warpAffine(src_c, M, sz, flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        c = np.clip(c * tone * np.array(tint, np.float32), 0, 1); A = a[..., None]
        self.c[y0:y1, x0:x1] = self.c[y0:y1, x0:x1] * (1 - A) + c * A; self.a[y0:y1, x0:x1] = np.maximum(self.a[y0:y1, x0:x1], a)
    def line(self, pts, w0, w1, col):
        p = [(q[0] * self.s, q[1] * self.s) for q in pts]
        for i in range(len(p) - 1):
            t = i / max(1, len(p) - 2); w = max(1, int(round(w0 + (w1 - w0) * t)))
            g = .8 + .4 * rnd.random(); c = tuple(float(v) * g for v in col)
            a, b = tuple(int(v * 16) for v in p[i]), tuple(int(v * 16) for v in p[i + 1])
            cv2.line(self.c, a, b, c, w, cv2.LINE_AA, 4); cv2.line(self.a, a, b, 1.0, w, cv2.LINE_AA, 4)
    def done(self, norm=True, keep=.3, thick=1.0):
        a = cv2.resize(self.a, (N, N), interpolation=cv2.INTER_AREA); c = cv2.resize(self.c * self.a[..., None], (N, N), interpolation=cv2.INTER_AREA) / np.maximum(a, 1e-3)[..., None]
        a = np.clip(a * 1.35 * thick, 0, 1)
        on = a > .3
        if norm:
            m = c[on].mean(0); r = c / np.maximum(m, .02); g = r.mean(2, keepdims=True); c = np.clip((g + (r - g) * keep) * .5, 0, 1)
        # colour runs out under the clear parts, so no dark rim shows
        fill = c * on[..., None].astype(np.float32); w = on.astype(np.float32); acc = fill.copy(); aw = w.copy()
        for k in (2, 5, 12, 40):
            b = cv2.GaussianBlur(fill, (0, 0), k); bw = cv2.GaussianBlur(w, (0, 0), k); e = (aw < .5) & (bw > .004); acc[e] = b[e] / bw[e][..., None]; aw[e] = 1
        acc[aw < .5] = .45
        return np.dstack([np.where(on[..., None], c, acc), a])

def leaf():
    S = Sprite; L = {}
    fir = [S("fir_tree_01", "twig_alpha.png", "twig_diff", b, (.5, .98)) for b in [(313, 409, 347, 385), (649, 463, 331, 387), (668, 41, 292, 337), (194, 48, 245, 271)]]
    pin = [S("pine_tree_01", "twig_alpha.png", "twig_diff", (36, 45, 189, 408), (.55, .98)), S("pine_tree_01", "twig_alpha.png", "twig_diff", (667, 350, 292, 180), (.02, .8))]
    isl = [S("island_tree_01", "leaves_alpha.png", "leaves_diff", b) for b in [(711, 21, 124, 403), (370, 32, 124, 338), (222, 591, 141, 433), (433, 617, 142, 407), (18, 645, 168, 379)]]
    jac = [S("jacaranda_tree", "leaves_alpha.png", "leaves_diff", (165, 23, 847, 460), (.01, .45)), S("jacaranda_tree", "leaves_alpha.png", "leaves_diff", (250, 604, 774, 415), (.99, .5))]
    sh1 = [S("shrub_01", "Alpha.png", "Diffuse", b) for b in [(450, 0, 251, 473), (693, 404, 256, 383), (206, 419, 279, 405), (760, 132, 144, 225)]]
    sh3 = [S("shrub_03", "Alpha.png", "Diffuse", b) for b in [(325, 124, 202, 238), (32, 318, 286, 345), (489, 618, 278, 340)]]
    sh4 = [S("shrub_04", "Alpha.png", "Diffuse", b) for b in [(543, 79, 82, 314), (623, 396, 86, 200), (241, 657, 94, 280), (565, 701, 86, 200), (55, 739, 94, 225)]]
    g2 = [S("grass_medium_02", "Alpha.png", "Diffuse", b) for b in [(33, 17, 144, 971), (880, 24, 123, 999), (152, 169, 154, 826), (687, 176, 161, 739), (370, 238, 47, 505)]]
    g1 = [S("grass_medium_01", "Alpha.png", "Diffuse", b) for b in [(207, 760, 351, 166), (601, 775, 335, 110), (590, 883, 219, 141), (255, 911, 256, 113)]]
    ber = [S("grass_bermuda_01", "Alpha.png", "Diffuse", b) for b in [(365, 31, 117, 288), (287, 415, 184, 136), (552, 370, 181, 189), (715, 681, 170, 333), (236, 646, 158, 363)]]
    wed = [S("weed_plant_02", "Alpha.png", "Diffuse", b, an) for b, an in [((11, 0, 246, 592), (.35, .02)), ((768, 164, 243, 633), (.5, .99)), ((146, 500, 737, 297), (.98, .2))]]
    twg = [S("wild_rooibos_bush", "Alpha.png", "Diffuse", b, an) for b, an in [((22, 387, 236, 617), (.98, .99)), ((284, 503, 194, 506), (.2, .99)), ((192, 442, 372, 67), (.99, .7)), ((489, 679, 106, 328), (.6, .99))]]
    fern = [S("fern_02", "Alpha.png", "Diffuse", b) for b in [(321, 25, 145, 757), (520, 27, 154, 485), (90, 114, 151, 857)]]
    U = rnd.uniform
    # a fir bough seen from above: stem at the bottom middle, tip at the top
    c = Canvas()
    for q in range(2):
        for i in range(15):
            t = i / 14; y = .97 - .86 * t; w = (1 - t) * .95 + .12
            for s in (-1, 1): c.put(rnd.choice(fir), .5, y + .02 * q, s * U(.85, 1.2), (.62 * w + .22) * (1.25 if q == 0 else 1.0), .62 + .38 * q + .15 * t)
        c.put(fir[0], .5, .2, U(-.1, .1), .62, .75 + .3 * q)
    L["fir"] = c.done()
    # a clump of long pine needles
    c = Canvas(); c.line([(.5, 1), (.49, .7), (.52, .45), (.5, .2)], 16, 5, (.30, .22, .15))
    for q in range(3):
        for i in range(26): 
            a = U(-2.2, 2.2); t = U(.0, .75); c.put(pin[0], .5 + U(-.05, .05), .86 - t * .72, a * (1 - t * .5), U(.55, .95), .5 + .25 * q + U(-.08, .1), (1, 1.05, .9))
    L["pine"] = c.done()
    def spray(sprites, n, scale, reach=.40, stems=9, tone=(.45, 1.1), tint=(1, 1, 1), stem=(.26, .2, .14), cy=.5):      # a ball of leaves on twigs, ragged at the edge
        c = Canvas()
        for i in range(stems):
            a = i * math.tau / stems + U(-.2, .2); r = reach * U(.8, 1.05); c.line([(.5, cy), (.5 + math.sin(a) * r * .5 + U(-.03, .03), cy - math.cos(a) * r * .5), (.5 + math.sin(a) * r, cy - math.cos(a) * r)], 7, 2, stem)
        for i in range(n):
            t = i / n; a = U(0, math.tau); r = reach * math.sqrt(U(0.0, 1.0)) * (1.0 if rnd.random() < .8 else 1.12); lump = 1 + .16 * math.sin(a * 5 + 1) + .1 * math.sin(a * 9)
            c.put(rnd.choice(sprites), .5 + math.sin(a) * r * lump, cy - math.cos(a) * r * lump, a + U(-1.1, 1.1), scale * U(.75, 1.2), tone[0] + (tone[1] - tone[0]) * t * (.85 + .3 * (1 - (r * math.cos(a) + reach) / (2 * reach)) if False else 1) + .12 * math.cos(a) * r / reach, tint, rnd.random() < .5)
        return c.done()
    L["broad"] = spray(isl + sh1[:3], 900, .25, .41, tone=(.3, 1.15))
    L["fine"] = spray(isl + sh4, 1700, .17, .42, tone=(.3, 1.15))
    c = Canvas()
    def twig(x, y, a, l, w, depth):
        pts = [(x, y)]; b = a
        for k in range(4): b += U(-.22, .22); x += math.sin(b) * l / 4; y -= math.cos(b) * l / 4; pts.append((x, y))
        c.line(pts, w, max(1, w * .55), (.42, .36, .30))
        if depth:
            for k in range(1, 5):
                if rnd.random() < .85: twig(pts[k][0], pts[k][1], b + rnd.choice((-1, 1)) * U(.35, .95), l * U(.45, .68), max(1, w * .55), depth - 1)
    for a in (-.5, 0, .45): twig(.5, 1.0, a, .62, 13, 3)
    L["bare"] = c.done(thick=1.15)
    # low bushes: they stand on the bottom edge
    def bush(sprites, n, scale, high, wide, tone=(.4, 1.1), tint=(1, 1, 1), stem=(.34, .29, .23), stems=22, upright=.6, sw=6):
        c = Canvas()
        for i in range(stems):
            a = U(-1.25, 1.25); r = high * U(.7, 1.0); c.line([(.5 + U(-.05, .05), 1), (.5 + math.sin(a) * r * .45, 1 - math.cos(a) * r * .55), (.5 + math.sin(a) * r * wide / high * .9, 1 - math.cos(a) * r)], sw, 2, stem)
        for i in range(n):
            t = i / n; a = U(-1.5, 1.5); r = math.sqrt(U(.06, 1)); lump = 1 + .12 * math.sin(a * 6) + .07 * math.sin(a * 13)
            x, y = .5 + math.sin(a) * r * wide * lump, 1 - math.cos(a) * r * high * lump
            c.put(rnd.choice(sprites), x, y, a * upright + U(-.6, .6), scale * U(.7, 1.25), (tone[0] + (tone[1] - tone[0]) * t) * (.72 + .4 * (1 - y)), tint, rnd.random() < .5)
        return c.done()
    L["sage"] = bush(sh4 + ber[:3], 1900, .16, .84, .44, tone=(.3, 1.15))
    L["creosote"] = bush(sh4[1:], 1500, .11, .9, .45, tone=(.3, 1.15), stems=40, sw=5)
    def blades(sprites, n, high, spread, tint=(1, 1, 1), tone=(.45, 1.1), lean=.55, heads=None, k=1.0):
        c = Canvas()
        for i in range(n):
            t = i / n; x = .5 + U(-1, 1) * spread * .5; sp = rnd.choice(sprites); c.put(sp, x, 1.01, (x - .5) * 2 * lean + U(-.28, .28), high * U(.55, 1.08) * 1024 / sp.h * k, tone[0] + (tone[1] - tone[0]) * t, tint, rnd.random() < .5)
            if heads and rnd.random() < heads[0]: c.put(rnd.choice(heads[1]), x, 1 - high * U(.5, .9), (x - .5) * lean * 2, heads[2], 1.0, heads[3])
        return c
    L["grass_dry"] = blades(g2, 110, .8, .62, (1.1, 1.0, .74)).done(thick=1.25)
    c = blades(g2[:2] + g2[3:], 70, .72, .7, (.8, 1, .6))
    for i in range(16): c.put(rnd.choice(g1), U(.22, .78), 1.0, U(-.15, .15), U(.8, 1.35), U(.7, 1.05))
    L["grass_green"] = c.done(thick=1.2)
    c = blades(g2, 34, .62, .66, (1, 1, .7))
    for i in range(15): c.put(wed[1], U(.3, .7), 1.0, U(-1.1, 1.1), U(.45, .95), U(.6, 1.05))
    for i in range(10): c.put(rnd.choice(ber), U(.25, .75), 1.0, U(-.4, .4), U(.9, 1.6), U(.8, 1.1))
    L["weeds"] = c.done(thick=1.1)
    # a palm frond lying along the picture: stem at the bottom, tip at the top
    c = Canvas()
    for q in range(2):
        for i in range(44):
            t = i / 43; y = .97 - .9 * t; w = math.sin(min(1, t * 1.25 + .16) * math.pi * .86) ** .7
            for s in (-1, 1): sp = rnd.choice([g2[0], g2[1], g2[4]]); c.put(sp, .5, y, s * (1.25 - .75 * t) + U(-.1, .1), (.47 * w + .05) * 1024 / sp.h, (.6 + .35 * q) * U(.85, 1.1), (.85, 1, .6))
    c.line([(.5, 1), (.5, .5), (.5, .06)], 12, 3, (.5, .46, .28)); L["frond"] = c.done()
    c = Canvas(); c.line([(.5, 1), (.5, .5)], 12, 8, (.45, .4, .26))
    for q in range(2):
        for i in range(46): sp = rnd.choice([g2[0], g2[1], g2[4]]); a = (i / 45 - .5) * 5.0; c.put(sp, .5, .52, a, .46 * U(.85, 1.02) * 1024 / sp.h, (.55 + .4 * q) * U(.85, 1.1), (.85, 1, .62))
    L["fan"] = c.done()
    c = Canvas()
    for q in range(3):
        for i in range(44): sp = g2[4]; a = U(0, math.tau); c.put(sp, .5 + math.sin(a) * .03, .5 - math.cos(a) * .03, a, (.46 - .07 * q) * U(.8, 1.05) * 1024 / sp.h, .45 + .28 * q + U(-.05, .1), (.85, 1, .72))
    L["spike"] = c.done(thick=1.1)
    c = blades(g2[:3], 64, .86, .74, (.85, .95, .58), lean=.2)
    for i in range(11): x = U(.2, .8); h = U(.7, .93); c.line([(x, 1), (x + U(-.02, .02), 1 - h)], 5, 4, (.5, .45, .25)); c.line([(x, 1 - h), (x, 1 - h - .07)], 20, 18, (.30, .18, .10))
    L["reeds"] = c.done(thick=1.15)
    c = Canvas()      # spanish moss: hangs from the top edge
    for i in range(620):
        x = U(.06, .94); l = (.25 + .7 * (math.sin(x * 9) * .5 + .5) * (math.sin(x * 23 + 1) * .25 + .75)) * U(.45, 1.0); p = [(x, 0)]
        for k in range(1, 8): p.append((p[-1][0] + U(-.016, .016) + (.5 - x) * .004, l * k / 7))
        g = U(.55, 1.1); c.line(p, 4, 2, (.46 * g, .49 * g, .40 * g))
    L["moss"] = c.done(thick=1.1)
    L["cypress"] = spray(jac, 170, .3, .40, 7, tone=(.3, 1.1))
    c = Canvas()      # a sheet of vine, ragged along the top and sides
    for i in range(900):
        x = U(.02, .98); top = .16 + .12 * math.sin(x * 11) + .07 * math.sin(x * 27 + 2); y = U(top, 1.05); c.put(rnd.choice(sh3 + sh1[:2]), x, y, U(-2.6, 2.6), U(.18, .33), .4 + .75 * i / 900)
    L["kudzu"] = c.done(keep=.5)
    c = Canvas()
    for x in (.17, .38, .6, .83):
        c.line([(x, 1), (x + U(-.01, .01), .12)], 13, 6, (.45, .5, .24))
        for k in range(11): s = 1 if k % 2 else -1; sp = rnd.choice(g2[:2]); c.put(sp, x, .97 - k * .07, s * U(.25, .75), U(.2, .34) * 1024 / sp.h, .55 + .05 * k, (.85, 1, .55), s < 0)
        for k in range(5): c.put(g2[4], x, .16, U(-.5, .5), .2, 1.1, (1.2, 1.0, .6))
    L["corn"] = c.done(thick=1.15)
    c = blades([g2[4], g2[2]], 120, .66, .96, (1.2, 1.02, .62), lean=.12)
    for i in range(60): x = U(.03, .97); h = U(.62, .86); c.line([(x, 1), (x + U(-.02, .02), 1 - h)], 3, 3, (.7, .58, .3)); c.line([(x, 1 - h), (x + U(-.015, .015), 1 - h - .1)], 13, 7, (.80, .64, .32))
    L["wheat"] = c.done(thick=1.2)
    s = 1024; a = np.zeros((s, s), np.float32); q = 64      # chain link: tiles
    for k in range(-s, 2 * s, q): cv2.line(a, (k, 0), (k + s, s), 1.0, 5, cv2.LINE_AA); cv2.line(a, (k, s), (k + s, 0), 1.0, 5, cv2.LINE_AA)
    a = cv2.resize(a, (N, N), interpolation=cv2.INTER_AREA); L["chainlink"] = np.dstack([np.full((N, N, 3), .5, np.float32) * (.75 + .5 * noise(N, 8, 4, 5)[..., None]), np.clip(a * 1.3, 0, 1)])
    a = np.zeros((s, s), np.float32)      # steel lattice: tiles upwards
    for x in (26, s - 26): cv2.line(a, (x, 0), (x, s), 1.0, 52, cv2.LINE_AA)
    for k in range(2): y = k * s // 2; cv2.line(a, (0, y), (s, y + s // 2), 1.0, 30, cv2.LINE_AA); cv2.line(a, (s, y), (0, y + s // 2), 1.0, 30, cv2.LINE_AA)
    for y in (0, s // 2, s): cv2.line(a, (0, y), (s, y), 1.0, 34, cv2.LINE_AA)
    a = cv2.resize(a, (N, N), interpolation=cv2.INTER_AREA); L["lattice"] = np.dstack([np.full((N, N, 3), .5, np.float32) * (.7 + .6 * noise(N, 8, 4, 6)[..., None]), np.clip(a, 0, 1)])
    # whole edges of a wood, for far away: they tile sideways
    def wood(draw):
        c = Canvas(2048 // 2)
        draw(c); return c.done()
    class Made(Sprite):      # a cut-out made above, used as a sprite
        def __init__(self, i, anchor): self.c, self.a = i[:, :, :3].astype(np.float32), i[:, :, 3].astype(np.float32); self.h = self.w = N; self.p = (anchor[0] * N, anchor[1] * N)
    def around(c, sp, x, y, *a):
        for o in (-1, 0, 1):
            if -.3 < x + o < 1.3: c.put(sp, x + o, y, *a)
    def grove(c):
        b = [Made(L["broad"], (.5, .5)), Made(L["fine"], (.5, .5))]
        for q in range(4):
            for i in range(9):
                x = (i + U(-.3, .3)) / 9; top = .13 + .12 * q + U(0, .13); r = U(.07, .1)
                for k in range(16): a = U(0, math.tau); z = math.sqrt(U(0, 1)); around(c, b[k % 2], x + math.sin(a) * z * r, top + r - math.cos(a) * z * r + (U(0, .5) if k % 3 == 0 else 0), U(0, 6), U(.2, .3), (.42 + .2 * q) * (.85 + .45 * max(0, math.cos(a) * z)))
        h = c.s // 2; m = c.a[h:, :, None]; c.c[h:] = c.c[h:] * m + np.array([.12, .13, .12], np.float32) * (1 - m); c.a[h:] = 1
    L["grove"] = wood(grove)
    def pines(c):
        f = Made(L["fir"], (.5, 1.0))
        for q in range(4):
            for i in range(12): x = (i + U(-.4, .4)) / 12; around(c, f, x, 1.02 + .02 * q, U(-.03, .03), U(.85, 1.02) * (1.95 - .34 * q), .42 + .2 * q)
        h = int(.62 * c.s); m = c.a[h:, :, None]; c.c[h:] = c.c[h:] * m + np.array([.12, .13, .12], np.float32) * (1 - m); c.a[h:] = 1
    L["pinewall"] = wood(pines)
    c = Canvas()
    for i in range(240):
        a = U(0, math.tau); r = U(.2, .46); b = a + U(.5, 2.0); c.line([(.5 + math.sin(a) * r, .5 - math.cos(a) * r), (.5 + math.sin((a + b) / 2) * r * 1.05, .5 - math.cos((a + b) / 2) * r * 1.05), (.5 + math.sin(b) * r, .5 - math.cos(b) * r)], 5, 3, (.56, .44, .28))
    L["tumble"] = c.done()
    sheet(L, LEAF, "leaf", 6)

def grey(a, m="Diffuse", c=1.0, size=1024, crop=None):
    p = [f"ph/{a}/{m}.jpg", f"ph/{a}/{m}.png"]; i = rd(next(q for q in p if os.path.exists(os.path.join(SRC, q)))).mean(2)
    if crop: i = i[:crop, :crop]
    i = cv2.resize(i, (size, size), interpolation=cv2.INTER_AREA)
    i = i / np.maximum(blur(i, size / 9), .02)
    i = (i - i.mean()) / i.std(); return np.clip(.5 + i * .15 * c, 0, 1)

def ground():
    g = np.dstack([grey("dry_ground_rocks", c=.95), grey("withered_grass", c=.6) * .4 + grey("leafy_grass", c=1.3) * .6, grey("rock_face_03", c=1.1), grey("forest_leaves_02", c=1.05)])
    Image.fromarray((g * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/ground.webp", quality=88, method=5, exact=True)
    print("ground", os.path.getsize(f"{OUT}/ground.webp") // 1024, "KB")

def road():
    s = 1024
    grain = grey("asphalt_04", c=.55) * .45 + grey("worn_asphalt", c=1.1) * .55
    crack = np.zeros((s, s), np.float32)
    for k in range(10):      # cracks wander along the road; they tile
        x, y = ((k * .618) % 1) * s, ((k * .755 + .2) % 1) * s; a = rnd.choice((0, 0, 0, math.pi / 2)) + rnd.uniform(-.25, .25); w = rnd.choice((1, 2, 2, 3)); n = rnd.randint(20, 50)
        def walk(x, y, a, n, w):
            a0 = a
            for i in range(n):
                a += rnd.uniform(-.55, .55); a += (a0 - a) * .3; x2, y2 = x + math.sin(a) * 17, y + math.cos(a) * 17
                for ox in (-s, 0, s):
                    for oy in (-s, 0, s): cv2.line(crack, (int((x + ox) * 8), int((y + oy) * 8)), (int((x2 + ox) * 8), int((y2 + oy) * 8)), 1.0, max(1, int(w)), cv2.LINE_AA, 3)
                x, y = x2 % s, y2 % s
                if rnd.random() < .03 and n > 16: walk(x, y, a + rnd.choice((-1, 1)) * rnd.uniform(.6, 1.4), n // 3, max(1, w - 1))
        walk(x, y, a, n, w)
    crack = np.clip(crack + cv2.GaussianBlur(crack, (0, 0), 2) * .5, 0, 1)
    stain = noise(s, 5, 6, 21)
    paint = np.clip(.5 + (noise(s, 40, 4, 22) - .5) * 1.1 + (noise(s, 6, 3, 23) - .5) * .7, 0, 1)
    g = np.dstack([grain, crack, stain, paint])
    Image.fromarray((np.clip(g, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/road.webp", quality=88, method=5, exact=True)
    print("road", os.path.getsize(f"{OUT}/road.webp") // 1024, "KB")

json.dump({"solid": SOLID, "leaf": LEAF}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "layers.json"), "w"))
for w in WHAT: {"solid": solid, "leaf": leaf, "ground": ground, "road": road}[w]()
