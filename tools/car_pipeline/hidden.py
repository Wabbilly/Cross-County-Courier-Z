"""Finds the triangles of a part that can never be seen, because the part itself lies on them: the back of a rivet, the end of a bar that stands on a plate.
From many points on every triangle, rays go out to all sides (from both sides of it, if it is drawn from both). If not one gets away, nobody can see it. Needs `pip install embreex`."""
import numpy as np
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh

RAYS = 128
_i = np.arange(RAYS) + 0.5; _z = 0.03 + 0.97 * _i / RAYS; _a = _i * np.pi * (3 - np.sqrt(5)); _r = np.sqrt(1 - _z * _z)
HALF = np.stack([_r * np.cos(_a), _r * np.sin(_a), _z], 1)      # even over half a ball, a little off the ground
SPOTS = np.array([[1 / 3, 1 / 3, 1 / 3], [.9, .05, .05], [.05, .9, .05], [.05, .05, .9], [.48, .48, .04], [.48, .04, .48], [.04, .48, .48], [.6, .2, .2], [.2, .6, .2], [.2, .2, .6]])
OFF = 0.0004      # metres above the surface
LARGE = 0.0025      # square metres: from here on a spot every square centimetre more

def hidden(T, two):
    """T: triangles (n x 3 x 3), two: which of them are drawn from both sides. Returns which of them nobody can see."""
    e = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(e, axis=1); ok = area > 1e-12; nrm = np.where(ok[:, None], e / np.maximum(area, 1e-12)[:, None], [[0.0, 1.0, 0.0]]); area = area / 2
    scene = rtcs.EmbreeScene(); TriangleMesh(scene, T.astype(np.float32))
    seen = np.zeros(len(T), bool); rng = np.random.default_rng(1)
    for side in (1, -1):
        todo = np.ones(len(T), bool) if side == 1 else np.asarray(two, bool).copy()
        n = nrm * side; a = np.where(np.abs(n[:, :1]) > 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]]); t = np.cross(n, a); t /= np.linalg.norm(t, axis=1, keepdims=True); u = np.cross(n, t)
        def shut(i, p):      # triangles, a point on each: does no ray get away from there?
            d = HALF[None, :, 0, None] * t[i][:, None] + HALF[None, :, 1, None] * u[i][:, None] + HALF[None, :, 2, None] * n[i][:, None]
            hit = scene.run(np.repeat(p + n[i] * OFF, RAYS, 0).astype(np.float32), d.reshape(-1, 3).astype(np.float32), query="OCCLUDED")      # 0: something in the way, -1: free
            return (np.asarray(hit).reshape(len(i), RAYS) == 0).all(1)
        for w in SPOTS:
            i = np.where(todo & ~seen)[0]
            if len(i): seen[i[~shut(i, (T[i] * w[None, :, None]).sum(1))]] = True
        for i in np.where(todo & ~seen & (area > LARGE))[0]:
            k = int(min(400, area[i] / 0.0001)); r1 = np.sqrt(rng.random(k)); r2 = rng.random(k)
            if not shut(np.full(k, i), (1 - r1)[:, None] * T[i, 0] + (r1 * (1 - r2))[:, None] * T[i, 1] + (r1 * r2)[:, None] * T[i, 2]).all(): seen[i] = True
    return ~seen
