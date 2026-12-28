# The depot's floor was baked with the muscle car standing on it (room.py), so its shadow is part of the picture. This takes it out again, for when another car stands there or one is still rolling in
# (scripts/garage_floor.gd):   python3 tools/menu_art/floor_bare.py assets/garage
#   floor_bare.webp    that piece of the floor without the shadow, soft at its edges: laid over the floor
#   floor_shadow.webp  the shadow alone, black, as see-through as it was light: laid over that, under the car, as long and as wide as the car is
# Run it again after the room has been baked again, then import.
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt

folder = sys.argv[1] if len(sys.argv) > 1 else "assets/garage"
src = np.asarray(Image.open(folder + "/depot_floor.webp").convert("RGB")).astype(np.float32) / 255.0
PX = 93.18                                                      # pixels a metre; the floor's corner at x -5.4, z -5.2 is at 1008.5, 854.6
def at(x, z): return int(round(1008.5 + (x + 5.4) * PX)), int(round(854.6 + (z + 5.2) * PX))
WIDE, FROM, TO = 1.7, -3.6, 3.3                                 # the piece: x -1.7 to 1.7, z -3.6 to 3.3 (REACH in garage_floor.gd)
x0, y0 = at(-WIDE, FROM)
x1, y1 = at(WIDE, TO)
piece = src[y0:y1, x0:x1]
h, w = piece.shape[:2]
hole = np.zeros((h, w), bool)                                   # where the shadow is
a, b = at(-1.42, -3.30), at(1.42, 2.99)
hole[a[1] - y0:b[1] - y0, a[0] - x0:b[0] - x0] = True

# the light on it, from what is round the hole: relaxed until it is smooth
low = gaussian_filter(np.where(hole[..., None], 0, piece), (9, 9, 0)) / np.maximum(gaussian_filter((~hole).astype(np.float32), 9), 1e-4)[..., None]
idx = distance_transform_edt(hole, return_distances=False, return_indices=True)
low = np.where(hole[..., None], low[idx[0], idx[1]], low)
for step in (24, 12, 6, 3, 1):
    for _ in range(400):
        soft = gaussian_filter(low, (step, step, 0), mode="nearest")
        low = np.where(hole[..., None], soft, low)

# the concrete itself, from the free floor behind the car, there and back again; without its stains and cracks, or they would be there twice
sx0, sy0 = at(-WIDE, 3.35)
free = src[sy0:sy0 + int(3.45 * PX), sx0:sx0 + w]
grain = free / np.maximum(gaussian_filter(free, (22, 22, 0), mode="nearest"), 1e-3)
grain = np.concatenate([grain[::-1], grain, grain[::-1]])[:h]
grain = np.where(gaussian_filter((np.abs(grain.mean(2) - 1.0) > 0.16).astype(np.float32), 5)[..., None] > 0.04, 1.0 + (grain - gaussian_filter(grain, (4, 4, 0))) * 0.5, grain)
bare = np.clip(low * np.clip(grain, 0.86, 1.14), 0, 1)
edge = np.clip(1.0 - distance_transform_edt(~hole) / 11.0, 0, 1)      # soft at the edges
Image.fromarray((np.dstack([bare, edge]) * 255 + 0.5).astype(np.uint8), "RGBA").resize((320, 640), Image.LANCZOS).save(folder + "/floor_bare.webp", quality=88, method=6)

light = gaussian_filter(piece.mean(2), 2.2) / np.maximum(gaussian_filter((low * 1.0).mean(2), 2.2), 1e-3)
dark = np.where(hole, np.clip(1.0 - light, 0, 1), 0)
inner = np.clip(distance_transform_edt(hole) / 9.0, 0, 1)
dark = gaussian_filter(np.clip((dark - 0.10) / 0.90, 0, 1) * inner, 1.0)
ink = np.zeros((h, w, 4), np.uint8)
ink[..., 3] = (np.clip(dark, 0, 1) * 255 + 0.5).astype(np.uint8)
Image.fromarray(ink, "RGBA").resize((160, 320), Image.LANCZOS).save(folder + "/floor_shadow.webp", quality=90, method=6)
print("floor_bare.webp 320 x 640, floor_shadow.webp 160 x 320")

if len(sys.argv) > 2:                                           # a look at it: the floor without the shadow, and with it laid back on
    whole = src.copy()
    whole[y0:y1, x0:x1] = piece * (1 - edge[..., None]) + bare * edge[..., None]
    again = whole.copy()
    s = np.asarray(Image.fromarray(ink[..., 3]).convert("L")).astype(np.float32) / 255.0
    again[y0:y1, x0:x1] *= (1 - s)[..., None]
    cut = (slice(854, 2047), slice(1009, 2014))
    Image.fromarray((np.concatenate([src[cut], whole[cut], again[cut]], 1) * 255).astype(np.uint8)).save(sys.argv[2], quality=88)
