#!/usr/bin/env python3
"""Records the raiders' moves from the real run for the Dev Tool's Enemies tab.
    python3 tools/playtest/record_clips.py <godot> <raider_clips.json>
Each line of CLIPS is a scene of film.gd, cut from `pre` seconds before something happens for `secs` seconds. Publish the result as
data/raider_clips.json in the Dev Tool after any change to how raiders move (the page shows which build it was recorded from)."""
import json, os, subprocess, sys, tempfile

# id, scene, extra arguments, what to cut at, seconds before it, length
CLIPS = [(f"pack_{n}", "pack", [f"--pack={n}"], "start", 0, 24) for n in range(1, 6)] + [
    ("pincer", "pack_pincer", ["--pack=3"], "begin", 1, 7),
    ("caltrops", "pack_ahead_caltrops", ["--pack=2"], "begin", .5, 7),
    ("oil", "pack_ahead_oil", ["--pack=2"], "begin", .5, 7),
    ("bottle_back", "pack_ahead_bottle", ["--pack=2"], "begin", .5, 7),
    ("leap", "pack_leap", ["--pack=3"], "begin", .5, 8),
    ("hit_run", "pack_hit_run", ["--pack=3"], "begin", .5, 11),
    ("bats", "pack_bats", ["--pack=2"], "begin", 0, 8),
    ("smg", "pack_smg", ["--pack=2"], "begin", 0, 8),
    ("ram_side", "bike_side", [], "wreck", 1.2, 4),
    ("ram_rear", "bike_rear", [], "wreck", 1.2, 4),
    ("ram_head", "bike_head", [], "wreck", 1.2, 4),
    ("ram_tail", "bike_tail", [], "wreck", 1.2, 4),
    ("kill_bike_pillion", "bike_pillion", [], "gone", 1.2, 10),
    ("kill_bike_rider", "bike_rider", [], "gone", 1.2, 4.5),
    ("kill_smg_pillion", "smg_pillion", [], "gone", 1.2, 10),
    ("kill_smg_rider", "smg_rider", [], "gone", 1.2, 4.5),
    ("kill_technical_gunner", "technical_gunner", [], "gone", 1.2, 13),
    ("kill_technical_driver", "technical_driver", [], "gone", 1.2, 5),
    ("flatbed_fight", "flatbed", [], "start", 2.5, 11),
    ("kill_flatbed_men", "flatbed_men", [], "gone", 1.2, 15),
    ("kill_flatbed_driver", "flatbed_driver", [], "gone", 1.2, 5),
    ("kill_rammer_driver", "rammer_driver", [], "gone", 1.2, 5),
    ("rammer_swipe", "rammer_swipe", [], "start", 5, 10),
    ("rammer_block", "rammer_block", [], "start", 5, 10),
    ("rammer_push", "rammer_push", [], "start", 5, 10),
    ("rammer_rear", "rammer_rear", [], "start", 2, 10),
    ("rammer_front", "rammer_front", [], "start", 2, 11)]
FPS = 15


def cut(d, a, b):
    """Frames a up to b, counted from 0 again."""
    b = min(b, len(d["speed"]))
    o = {"n": b - a, "car": d["car"][a * 4:b * 4], "speed": sorted(d["speed"][a:b])[(b - a) // 2], "cast": [], "dolls": [], "things": [], "ev": [[e[0] - a] + e[1:] for e in d["ev"] if a <= e[0] < b and e[1] != "mark"]}
    says = []      # a message that is said again every frame is one message: [frame, "say", text, seconds it stays]
    for e in o["ev"]:
        if e[1] == "say" and says and says[-1][2] == e[2] and e[0] <= says[-1][0] + says[-1][3] * FPS + 1: says[-1][3] = round((e[0] - says[-1][0]) / FPS + e[3], 1); e[1] = ""
        elif e[1] == "say": says.append(e)
    o["ev"] = [e for e in o["ev"] if e[1]]
    remap = {}

    def span(e, key, size):
        s, t = max(a, e["from"]), min(b - 1, e["to"])
        return (s - a, t - a, e[key][(s - e["from"]) * size:(t + 1 - e["from"]) * size]) if t >= s else None
    for i, e in enumerate(d["cast"]):
        s = span(e, "at", 7)
        if not s: continue
        remap[i] = len(o["cast"])
        skip = max(a, e["from"]) - e["from"]

        def track(rows, keyed=0):      # changes: the last one before the cut holds at its start
            out, last = [], {}
            for r in rows:
                k = tuple(r[1:1 + keyed])
                if r[0] <= skip: last[k] = [0] + r[1:]
                elif r[0] + e["from"] < b: out.append([r[0] - skip] + r[1:])
            return list(last.values()) + out
        j = {}
        for k, v in e["j"].items():
            rows = track([v[q:q + 4] for q in range(0, len(v), 4)])
            j[k] = [x for r in rows for x in r]
        o["cast"].append({"kind": e["kind"], "from": s[0], "to": s[1], "at": s[2], "body": span(e, "body", 3)[2], "j": j, "off": track(e["off"], 1), "gone": track(e["gone"], 1), "state": track(e["state"]),
                          "pose": track(e["pose"], 1), "held": track(e["held"]), "side": track(e["side"], 1 if e["side"] and isinstance(e["side"][0][1], str) else 0)})
    for e in d["dolls"]:
        s = span(e, "m", 77)
        if s and e["cast"] in remap: o["dolls"].append({"who": e["who"].split(" ")[1], "cast": remap[e["cast"]], "from": s[0], "to": s[1], "m": s[2]})
    for e in d["things"]:
        s = span(e, "p", 3)
        if s: o["things"].append({"kind": e["kind"], "from": s[0], "to": s[1], "p": s[2]})
    return o


def main():
    godot, target = sys.argv[1:3]
    repo = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    only = sys.argv[3:]
    clips = json.load(open(target))["clips"] if only and os.path.exists(target) else {}
    for id, scene, args, at, pre, secs in CLIPS:
        if only and id not in only: continue
        with tempfile.TemporaryDirectory() as tmp:
            f = os.path.join(tmp, "r.json")
            subprocess.run([godot, "--headless", "--path", repo, "--fixed-fps", "30", "res://tools/playtest/film.tscn", "--", "--flat", f"--scene={scene}", f"--record={f}"] + args,
                           env={**os.environ, "XDG_DATA_HOME": tmp}, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=300)
            d = json.load(open(f))
            kinds = d["kinds"]
        when = {"start": [0], "begin": [e[0] for e in d["ev"] if e[1] == "mark"],
                "wreck": [e[0] for e in d["ev"] if e[1] == "say" and "WRECKED" in e[2]],
                "gone": [c["from"] + g[0] for c in d["cast"] for g in c["gone"]]}[at]
        a = max(0, min(when) + int(round((pre if at == "start" else -pre) * FPS)))
        clips[id] = cut(d, a, a + int(secs * FPS))
        print(id, clips[id]["n"], "frames,", len(clips[id]["cast"]), "vehicles,", len(clips[id]["dolls"]), "bodies,", len(json.dumps(clips[id], separators=(",", ":"))) // 1024, "KB")
    out = {"kinds": kinds, "build": open(os.path.join(repo, "build.txt")).read().strip(), "fps": FPS, "clips": clips}
    open(target, "w").write(json.dumps(out, separators=(",", ":")))
    print(os.path.getsize(target) // 1024, "KB in all")


main()
