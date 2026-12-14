#!/usr/bin/env python3
"""Traces the side view of the game's car into data/hud_car.json, for the run HUD's damage picture.

    pip install trimesh opencv-python-headless numpy
    python3 tools/hud/make_hud_car.py

It loads assets/car/road_runner_z.glb, leaves out everything car_rig.json starts hidden (plus the crew, the
tow hitch and effects), draws the car from the gun side onto a mask and traces three zones (rear, cabin,
front), the gun, the gun-side window and the wheels. Units in the JSON: 20 per metre, y down, nose to the right.
Re-run it whenever the car model changes shape.
"""
import json, re, os
import numpy as np, cv2, trimesh

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
CAR = os.path.join(ROOT, "assets", "car")
rig = json.load(open(os.path.join(CAR, "car_rig.json")))
hidden = set(rig["hidden"])
sc = trimesh.load(os.path.join(CAR, "road_runner_z.glb"))
g = sc.graph
par = g.transforms.parents
SKIP = ("Flash_", "FX_", "Window_", "Crew_", "Seat_Gunner", "Steering_Wheel", "Shifter", "Boost_Button", "TowHitch")

def chain(n):
    out = []
    while n and n != g.base_frame:
        out.append(n)
        n = par.get(n)
    return out

def is_hidden(c):
    return any((a in hidden or re.sub(r"_\d+$", "", a) in hidden or a.startswith(SKIP)) for a in c)

S = 300.0                      # pixels per metre while tracing
X0, Y0 = -3.3, -0.15
W, H = int(6.6 * S), int(2.0 * S)
body = np.zeros((H, W), np.uint8)
gun = np.zeros((H, W), np.uint8)
wheel_pts = {}
for n in g.nodes_geometry:
    c = chain(n)
    T, gn = g.get(n)
    m = sc.geometry[gn]
    v = trimesh.transform_points(m.vertices, T)
    if "Wheels" in c:
        for a in c:
            if a in ("Wheel_FR", "Wheel_RR"):
                wheel_pts.setdefault(a, []).append(v)
        continue
    if is_hidden(c) or v[:, 1].min() < 0.05:      # glass that rides at floor level in the file is left out
        continue
    p = np.stack([(v[:, 0] - X0) * S, (H - (v[:, 1] - Y0) * S)], 1)
    cv2.fillPoly(gun if any(a.startswith("Gun_") for a in c) else body, list(p[m.faces].astype(np.int32)), 255)

def px(x, y):
    return int((x - X0) * S), int(H - (y - Y0) * S)

cs, _ = cv2.findContours(cv2.morphologyEx(body, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8)), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
solid = np.zeros_like(body)
cv2.drawContours(solid, cs, -1, 255, -1)
solid = cv2.morphologyEx(solid, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))   # drops the antenna
wheels = []
for k in ("Wheel_FR", "Wheel_RR"):
    v = np.vstack(wheel_pts[k])
    cx, cy = float((v[:, 0].min() + v[:, 0].max()) / 2), float((v[:, 1].min() + v[:, 1].max()) / 2)
    r = float((v[:, 1].max() - v[:, 1].min()) / 2)
    wheels.append((cx, cy, r))
    cv2.circle(solid, px(cx, cy), int(r * S), 255, -1)

SC = 20.0
LEFT, TOP = 3.2, 1.52          # metres: where the picture's left and top edges sit

def pts_of(cnt, eps):
    ap = cv2.approxPolyDP(cnt, eps, True)[:, 0, :]
    return [[round((x / S + X0 + LEFT) * SC, 1), round((TOP - ((H - y) / S + Y0)) * SC, 1)] for x, y in ap]

def zone(xa, xb, eps=2.4):
    m = solid.copy()
    m[:, :max(int((xa - X0) * S), 0)] = 0
    m[:, int((xb - X0) * S):] = 0
    cs, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    return [pts_of(c, eps) for c in cs if cv2.contourArea(c) > 400]

out = {"rear": zone(-3.3, -1.02), "cabin": zone(-0.97, 0.92), "front": zone(0.97, 3.0)}
gs, _ = cv2.findContours(cv2.morphologyEx(gun, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
out["gun"] = [pts_of(c, 2.0) for c in gs if cv2.contourArea(c) > 300]
out["glass"] = [[[round((p[0] + LEFT) * SC, 1), round((TOP - p[1]) * SC, 1)] for p in rig["win"]["pl"]["p"]]]
out["wheels"] = [[round((x + LEFT) * SC, 1), round((TOP - y) * SC, 1), round(r * SC, 1)] for x, y, r in wheels]
ys, xs = np.nonzero(solid)
out["w"] = round((xs.max() / S + X0 + LEFT) * SC + 0.6, 1)
out["h"] = round(TOP * SC + 0.4, 1)
path = os.path.join(ROOT, "data", "hud_car.json")
json.dump(out, open(path, "w"), separators=(",", ":"))
print("wrote", os.path.normpath(path), {k: (sum(len(p) for p in v) if k not in ("wheels", "w", "h") else v) for k, v in out.items()})
