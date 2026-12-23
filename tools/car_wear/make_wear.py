#!/usr/bin/env python3
"""Draws the two pictures of a worn car seen from close by (scripts/car_wear.gd). Everything here is noise and strokes made in this file, nothing is taken from anywhere.
    python3 tools/car_wear/make_wear.py assets/garage
scuff.webp  512 x 512, four different scrapes in a 2 x 2 grid: bare steel in the middle, primer round it, paint chipped at the edge, scratches running one way. Clear outside.
grime.webp  512 x 512, repeats: soot and road dirt, how much of it is in the alpha."""
import sys
import cv2
import numpy as np

rng = np.random.default_rng(46)


def noise(n, cells, octaves=4, wrap=False):
    out = np.zeros((n, n), np.float32)
    amp = total = 1.0
    total = 0.0
    for _ in range(octaves):
        g = rng.random((cells, cells), np.float32)
        if wrap:
            g = np.pad(g, 2, mode="wrap")
            k = n // cells
            big = cv2.resize(g, ((cells + 4) * k,) * 2, interpolation=cv2.INTER_CUBIC)[2 * k:2 * k + n, 2 * k:2 * k + n]
        else:
            big = cv2.resize(g, (n, n), interpolation=cv2.INTER_CUBIC)
        out += big * amp
        total += amp
        amp *= 0.55
        cells *= 2
    out /= total
    return (out - out.min()) / (out.max() - out.min())


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def scrape(n, seed_turn):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n * 2 - 1
    ragged = noise(n, 5, 5)
    r = np.sqrt((x * 0.86) ** 2 + (y * 1.25) ** 2) + (ragged - 0.5) * 0.95
    chip = 1 - step(0.52, 0.56, r)                    # where the paint is gone
    steel = 1 - step(0.24, 0.40, r + (noise(n, 9, 4) - 0.5) * 0.5)      # and the primer too
    lines = np.zeros((n, n), np.float32)              # scratches, mostly along the car
    for _ in range(46):
        cy = rng.normal(0, 0.30)
        cx = rng.normal(0, 0.25)
        half = rng.uniform(0.12, 0.55)
        tilt = rng.normal(0, 0.10)
        a = ((cx - half + 1) / 2 * n, (cy - half * tilt + 1) / 2 * n)
        b = ((cx + half + 1) / 2 * n, (cy + half * tilt + 1) / 2 * n)
        layer = np.zeros((n, n), np.uint8)
        cv2.line(layer, (int(a[0] * 16), int(a[1] * 16)), (int(b[0] * 16), int(b[1] * 16)), 255, rng.integers(1, 3), cv2.LINE_AA, 4)
        lines = np.maximum(lines, layer.astype(np.float32) / 255 * rng.uniform(0.35, 1.0))
    primer = np.array([0.36, 0.25, 0.20], np.float32)
    metal = np.array([0.60, 0.59, 0.57], np.float32)
    tone = 0.78 + 0.34 * noise(n, 14, 4)
    brushed = cv2.resize(rng.random((n, 10), np.float32), (n, n), interpolation=cv2.INTER_LINEAR)
    m = np.maximum(steel, lines * 0.9)[..., None]
    rgb = primer * (1 - m) + metal * (0.82 + 0.3 * brushed[..., None]) * m
    rust = (step(0.55, 0.8, noise(n, 7, 5)) * steel * 0.55)[..., None]
    rgb = rgb * (1 - rust) + np.array([0.34, 0.17, 0.08], np.float32) * rust
    rgb *= tone[..., None]
    rim = np.clip(1 - np.abs(r - 0.54) / 0.035, 0, 1)[..., None]
    rgb *= 1 - 0.45 * rim                             # the edge of the paint throws a thin shadow
    a = np.maximum(chip, lines * 0.8)
    a *= 1 - step(0.86, 0.97, np.maximum(np.abs(x), np.abs(y)))      # clear at the cell's edge
    return np.dstack([np.clip(rgb, 0, 1), a])


def save(path, img):
    b = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(path, cv2.cvtColor(b, cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_WEBP_QUALITY, 92])


out = sys.argv[1] if len(sys.argv) > 1 else "assets/garage"
cells = [scrape(256, i) for i in range(4)]
save(out + "/scuff.webp", np.vstack([np.hstack(cells[:2]), np.hstack(cells[2:])]))

n = 512
blot = noise(n, 4, 5, True)
fine = noise(n, 32, 3, True)
smear = noise(n, 8, 5, True)
a = np.clip(0.16 + 0.95 * step(0.42, 0.78, blot) * (0.55 + 0.45 * fine) + 0.35 * step(0.55, 0.85, smear), 0, 0.92)
dust = step(0.35, 0.8, smear)[..., None]
rgb = np.array([0.055, 0.05, 0.045], np.float32) * (1 - dust) + np.array([0.20, 0.165, 0.125], np.float32) * dust
save(out + "/grime.webp", np.dstack([rgb * (0.85 + 0.3 * fine[..., None]), a]))
