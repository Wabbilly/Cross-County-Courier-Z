# Reads what first_draws.c wrote down and says what the run showed for the first time. See first_run.sh.
# Meshes are only counted in the 3D picture and its shadows: Godot sends the flat shapes of the dash anew for every picture, first run or not.
import json, os, sys, collections
out = sys.argv[1]; full = "--list" in sys.argv
most = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--most=")), None)
SMALL = 4096      # bytes: a mesh under this costs nothing (words over a pickup, for one). The dash sends twice as much for every single picture
names = json.load(open(out + "/names.json")) if os.path.exists(out + "/names.json") else {"sizes": {}, "pics": {}}
rows, marks, prog = [], [], {}
def flat(target): return not ("x2" in target or target.startswith("-"))
for line in open(out + "/draws.log", errors="replace"):
    w = line.rstrip("\n").split(" ")
    stage = w[0] in "PBT" and w[-1] == "stage"      # drawn on the small one that nobody sees, by scripts/draw_ahead.gd
    if stage: w.pop()
    if w[0] == "M": marks.append((int(w[1]), " ".join(w[2:])))
    elif w[0] == "N": prog[w[1]] = " ".join(w[2:])
    elif w[0] in "PT" or (w[0] == "B" and not flat(w[2])): rows.append((int(w[1]), w[0], w[2:], stage))
marks.sort(key=lambda m: m[0])
road = next((i for i, m in enumerate(marks) if m[1].startswith(("the road", "the page"))), len(marks))
last = next((i for i, m in enumerate(marks) if m[1] in ("over", "the end")), len(marks))      # (after "the end" comes the page about the run, in the garage's light)
begin = marks[road][0] if road < len(marks) else 1 << 60
def when(frame):
    at = -1
    for i, m in enumerate(marks):
        if m[0] <= frame: at = i
    return at
# what kind of first: P a shader, T a picture and s a mesh that were there before the road began; Tm and sm made or read on the road itself; l a simpler version of a mesh; i and d numbers
def kind(r):
    f, k, w, _ = r
    if r[3] and f >= begin: return "x" if k == "P" else "y"      # (got ready later on, while he looks at something else)
    if k == "P": return "P"
    if k == "T": return "Tm" if int(w[3]) >= begin else "T"
    return w[2] if w[2] != "s" or int(w[3]) < begin else "sm"
def size(r): return 0 if r[1] == "P" else int(r[2][1])
table = collections.OrderedDict((i, collections.Counter()) for i in range(-1, len(marks)))
for r in rows:
    t = table[when(r[0])]; k = kind(r); t[k] += 1; t[k + " bytes"] += size(r)
print("%-24s %6s | %7s %8s %7s %6s %7s | %8s %6s %7s %6s | %7s" % ("", "frame", "shaders", "pictures", "KB", "meshes", "KB", "made now", "KB", "pics", "KB", "simpler"))
def line(name, frame, t): print("%-24s %6s | %7d %8d %7d %6d %7d | %8d %6d %7d %6d | %7d" % (name, frame, t["P"], t["T"], t["T bytes"] // 1024, t["s"], t["s bytes"] // 1024, t["sm"], t["sm bytes"] // 1024, t["Tm"], t["Tm bytes"] // 1024, t["l"]))
for i, t in table.items():
    if 0 <= i <= last: line(marks[i][1], marks[i][0], t)
tot, before, after = collections.Counter(), collections.Counter(), collections.Counter()
for i in range(road, last): tot += table[i]
for i in range(-1, road): before += table[i]
for i in range(last, len(marks)): after += table[i]
line("before the road", "", before); line("ON THE ROAD", "", tot)
if last < len(marks) and marks[last][1] == "the end": line("AFTER IT, IN THE GARAGE", "", after)
if tot["x"] + after["x"]: print("got ready for nobody meanwhile: %d shaders" % (tot["x"] + after["x"]))
print("never drawn before the road: %d shaders, %d pictures, %d meshes. Made or read on the road itself: %d meshes (%d KB), %d pictures (%d KB). Simpler versions of a mesh: %d" % (tot["P"], tot["T"], tot["s"], tot["sm"], tot["sm bytes"] // 1024, tot["Tm"], tot["Tm bytes"] // 1024, tot["l"]))
def called(w):
    got = []
    for n in (w[4], w[1]): got += names["sizes"].get(n, [])
    return "; ".join(got[:3]) or "?"
if full:
    for r in rows:
        f, k, w, _ = r; i = when(f)
        if not road <= i or (i >= last and kind(r) != "P"): continue      # (after the run only what is slow)
        q = kind(r)
        if q in "xy": continue
        if k == "P": print("  %5d %-14s SHADER for %s, %s: %s" % (f, marks[i][1], w[0], w[3], prog.get(w[1], "?")))
        elif k == "T": print("  %5d %-14s %s %s, %d KB: %s" % (f, marks[i][1], "PICTURE" if q == "T" else "picture made now", w[2], int(w[1]) // 1024, "; ".join(names["pics"].get("x".join(w[2].split("x")[:2]), ["?"]))))
        elif q in ("s", "sm"): print("  %5d %-14s %s, %d bytes, of the frame %s: %s" % (f, marks[i][1], "MESH" if q == "s" else "mesh made now", int(w[1]), w[3], called(w)))
        elif q == "l": print("  %5d %-14s simpler, %d bytes: %s" % (f, marks[i][1], int(w[1]), called(w)))
if most is not None:
    bad = tot["P"] + tot["T"] + after["P"] + len([r for r in rows if road <= when(r[0]) < last and kind(r) == "s" and size(r) >= SMALL])
    print("FIRST RUN", "PASS" if bad <= most else "FAIL (%d new shaders, pictures and meshes on the road and after it)" % bad)
    sys.exit(0 if bad <= most else 1)
