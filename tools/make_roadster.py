#!/usr/bin/env python3
"""Builds the street-race rival: an original small two-seat roadster (no real model copied, no badge).
Output: assets/vehicles/roadster.glb with nodes Roadster / Body, Glass, Driver, Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR.
The material named "roadster_paint" is the one the game recolours.   Run:  python3 tools/make_roadster.py
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from glb_util import Mesh, write_glb

L, AXLE, WR = 1.95, 1.13, 0.29                      # half length, axle distance from the middle, wheel radius
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def half_width(x): return 0.84 - 0.2 * smooth(1.3, L, x) ** 1.6 - 0.17 * smooth(-1.35, -L, x) ** 1.6 + 0.02 * np.exp(-((x + 1.1) / 0.3) ** 2)
def top(x):
    if x > 0.55: return 0.74 - 0.2 * smooth(0.55, L, x) ** 1.4          # hood falls to a low nose
    if x > -0.8: return 0.74                                              # door tops
    return 0.76 - 0.1 * smooth(-0.9, -L, x)                              # short rear deck
def bottom(x):
    b = 0.17 + 0.1 * smooth(1.6, L, x) + 0.08 * smooth(-1.65, -L, x)
    for ax in (AXLE, -AXLE):
        d = abs(x - ax)
        if d < 0.37: b = max(b, 0.17 + np.sqrt(0.37 ** 2 - d * d))
    return b
TUB = (-0.72, 0.42)                                  # the cockpit opening, back to front
def ring(x, tub):
    hw, t, b = half_width(x), top(x), min(bottom(x), top(x) - 0.08)
    r = min(0.11, (t - b) * 0.45); pts = []
    floor = 0.36 if tub else t; iw = min(0.6, hw - 0.14)
    for i in range(5):                               # rounded shoulder, from the top edge round to the side
        a = np.pi / 2 * i / 4; pts.append((hw - r + r * np.sin(a), t - r + r * np.cos(a)))
    side = [(hw, t - r - (t - 2 * r - b) * k / 2) for k in range(1, 3)]
    low = [(hw - r + r * np.cos(-np.pi / 2 * i / 3), b + r + r * np.sin(-np.pi / 2 * i / 3)) for i in range(4)]
    right = [(iw, floor), (iw, t), *[(z, y + 0.012 * (1 - (z / hw) ** 2)) for z, y in pts], *side, *low, (0.0, b)]
    left = [(-z, y) for z, y in reversed(right[:-1])]
    return [(0.0, floor), *right, *left]

body = Mesh()
xs = sorted(set(np.round(np.concatenate([np.linspace(-L, L, 41), [TUB[0], TUB[0] + 1e-3, TUB[1], TUB[1] - 1e-3, AXLE, -AXLE]]), 4)))
body.loft("roadster_paint", xs, lambda x: ring(x, TUB[0] < x < TUB[1]))
body.box("black", (-0.15, 0.37, 0), (1.1, 0.02, 1.16))                                   # cockpit floor
for s in (-1, 1):
    body.box("black", (-0.28, 0.52, s * 0.3), (0.42, 0.12, 0.4)); body.box("black", (-0.5, 0.72, s * 0.3), (0.1, 0.5, 0.4), rot_z=0.15)   # seats
    body.cylinder("chrome", (-0.66, 0.74, s * 0.45), (-0.66, 0.98, s * 0.45), 0.022, 8); body.cylinder("chrome", (-0.66, 0.74, s * 0.15), (-0.66, 0.98, s * 0.15), 0.022, 8)
    body.cylinder("chrome", (-0.66, 0.98, s * 0.15), (-0.66, 0.98, s * 0.45), 0.022, 8)                                                     # roll hoops
    body.cylinder("light", (L - 0.07, 0.5, s * 0.5), (L - 0.015, 0.49, s * 0.5), 0.085, 12)                                                 # round lamps
    body.box("tail", (-L + 0.01, 0.56, s * 0.42), (0.03, 0.09, 0.3))
    body.box("black", (0.5, 0.86, s * 0.66), (0.07, 0.06, 0.12))                                                                            # mirrors
    body.cylinder("white", (-0.1, 0.56, s * (half_width(-0.1) + 0.004)), (-0.1, 0.56, s * (half_width(-0.1) - 0.01)), 0.17, 16)             # blank number roundel
    body.cylinder("chrome", (0.44, 0.75, s * 0.62), (0.2, 1.06, s * 0.58), 0.018, 6)                                                       # windscreen posts
body.cylinder("chrome", (0.2, 1.06, -0.58), (0.2, 1.06, 0.58), 0.018, 6)
body.box("black", (L - 0.03, 0.36, 0), (0.05, 0.1, 0.62))                                 # grille mouth
body.box("black", (0.38, 0.66, -0.3), (0.2, 0.14, 0.5))                                   # dash
body.cylinder("black", (0.26, 0.7, -0.3), (0.3, 0.72, -0.3), 0.15, 12)                    # steering wheel
body.cylinder("chrome", (-L - 0.02, 0.25, 0.3), (-L + 0.25, 0.25, 0.3), 0.035, 8)         # exhaust
glass = Mesh()
glass.quad("glass", (0.44, 0.75, -0.62), (0.44, 0.75, 0.62), (0.2, 1.06, 0.58), (0.2, 1.06, -0.58))
driver = Mesh()
driver.box("jacket", (-0.36, 0.74, -0.3), (0.22, 0.42, 0.36))
driver.sphere("helmet", (-0.33, 1.06, -0.3), 0.125, 10, 6)
driver.box("visor", (-0.22, 1.07, -0.3), (0.04, 0.06, 0.18))
for s in (-1, 1):
    driver.cylinder("jacket", (-0.3, 0.86, -0.3 + s * 0.17), (0.2, 0.74, -0.3 + s * 0.1), 0.045, 6)
wheel = Mesh()
wheel.cylinder("tire", (0, 0, -0.1), (0, 0, 0.1), WR, 16)
wheel.cylinder("chrome", (0, 0, 0.1), (0, 0, 0.108), WR * 0.62, 10)
wheel.cylinder("chrome", (0, 0, -0.1), (0, 0, -0.108), WR * 0.62, 10)

nodes = [{"name": "Roadster"}, {"name": "Body", "mesh": body, "parent": 0}, {"name": "Glass", "mesh": glass, "parent": 0}, {"name": "Driver", "mesh": driver, "parent": 0}]
for nm, x, z in (("Wheel_FL", AXLE, -0.74), ("Wheel_FR", AXLE, 0.74), ("Wheel_RL", -AXLE, -0.74), ("Wheel_RR", -AXLE, 0.74)):
    nodes.append({"name": nm, "mesh": wheel, "translation": (x, WR, z), "parent": 0})
mats = {"roadster_paint": {"color": [0.45, 0.04, 0.03], "metallic": 0.2, "roughness": 0.45}, "black": {"color": [0.02, 0.02, 0.02], "roughness": 0.8},
        "chrome": {"color": [0.6, 0.6, 0.58], "metallic": 0.9, "roughness": 0.3}, "light": {"color": [0.9, 0.88, 0.8], "emissive": [0.5, 0.45, 0.35]},
        "tail": {"color": [0.4, 0.02, 0.02], "emissive": [0.4, 0.03, 0.03]}, "white": {"color": [0.85, 0.84, 0.8], "roughness": 0.7},
        "glass": {"color": [0.05, 0.07, 0.07], "alpha": 0.45, "roughness": 0.15, "double": True}, "jacket": {"color": [0.03, 0.03, 0.04], "roughness": 0.6},
        "helmet": {"color": [0.8, 0.8, 0.78], "roughness": 0.4}, "visor": {"color": [0.01, 0.01, 0.01], "roughness": 0.2}, "tire": {"color": [0.015, 0.015, 0.015], "roughness": 0.9}}
out = os.path.join(os.path.dirname(__file__), "..", "assets", "vehicles", "roadster.glb")
os.makedirs(os.path.dirname(out), exist_ok=True)
print("roadster:", write_glb(out, nodes, mats), "triangles,", os.path.getsize(out) // 1024, "KB")
