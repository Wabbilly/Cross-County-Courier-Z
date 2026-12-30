#!/usr/bin/env python3
"""Judges what phone_view.sh took: phone_view.py <folder>, or phone_view.py --log <log> for the messages alone. Exit code 1 if something is wrong."""
import collections, json, os, re, sys

ALWAYS = ("V-Sync", "leaked N bytes", "still in use at exit", "leaked at exit")      # said on every computer without a screen, and about closing the program
APART = 14          # a pixel counts as different when one of its colours is so much apart (0 to 255) ...
MOST = 0.6          # ... and so many percent of a picture may be
GLOW = 0.001         # and so much of it brighter than what is there and than the haze, because of the haze (now 0.0002 at most, with the engine's own haze up to 0.02)
COAL = 0.0001       # so much of a picture may be black because of smoke, dust or fire
UNEVEN = 1.6        # from one picture to the next the road may change at most so much more or less than before
STROKES = 1000      # in so many pieces at most the map's glow goes to the graphics chip (it was 11,500, and the map took a fifth of a second to open)


def messages(path):
    said = collections.Counter()
    where = ""
    for line in open(path, errors="replace"):
        line = re.sub(r"\x1b\[[0-9;]*m", "", line).strip()
        if line.startswith("VIEW "): where = line[5:]
        if re.match(r"(SCRIPT |USER |SHADER )?ERROR|Parse Error", line) or "not supported by hardware" in line:
            if not any(a in re.sub(r"\d+", "N", line) for a in ALWAYS): said[(where, re.sub(r"\d+", "N", line)[:170])] += 1
    for (at, what), n in said.most_common(12): print("  %6d times%s: %s" % (n, " in " + at if at else "", what))
    return sum(said.values())


def main():
    if sys.argv[1] == "--log": return 1 if messages(sys.argv[2]) else 0
    import numpy as np
    from PIL import Image, ImageDraw
    out = sys.argv[1]
    bad = []
    for who in ("phone", "computer"):
        n = messages("%s/%s.log" % (out, who))
        if n: bad.append("%d errors or conversions in the %s's log" % (n, who))
    phone, computer = [json.load(open("%s/%s/views.json" % (out, w))) for w in ("phone", "computer")]
    names = list(computer)
    sheet = Image.new("RGB", (len(names) * 200, 2 * 433 + 60), "white")
    draw = ImageDraw.Draw(sheet)
    print("%-15s %9s %9s %9s %7s %7s" % ("picture", "different", "ground", "computer", "draws", "ktris"))
    for i, id in enumerate(names):
        a, b = [Image.open("%s/%s/%s.png" % (out, w, id)).convert("RGB") for w in ("phone", "computer")]
        apart = float((np.abs(np.asarray(a, int) - np.asarray(b, int)).max(2) > APART).mean() * 100)
        p, c = phone[id], computer[id]
        print("%-15s %8.2f%% %9s %9s %7d %7d" % (id, apart, "%.1f%%" % (100 * p["ground"]) if "ground" in p else "", "%.1f%%" % (100 * c["ground"]) if "ground" in c else "", p["draws"], p["tris"] / 1000))
        if apart > MOST: bad.append("%s: %.1f%% of the phone's picture is not the computer's" % (id, apart))
        for who, q in (("phone", p), ("computer", c)):
            if "ground" in q and q["ground"] < q["wants"]: bad.append("%s: only %.1f%% of the %s's picture is ground, it should be %.0f%% at least" % (id, 100 * q["ground"], who, 100 * q["wants"]))
            if q.get("coal", 0) > COAL: bad.append("%s: %.2f%% of the %s's picture is black, and it is smoke, dust or fire that does it" % (id, 100 * q["coal"], who))
            if q.get("glow", 0) > GLOW: bad.append("%s: the haze makes %.1f%% of the %s's picture brighter than the things there and than itself (scripts/haze.gdshaderinc)" % (id, 100 * q["glow"], who))
            if q.get("strokes", 0) > STROKES: bad.append("%s: the map's glow goes to the %s's graphics chip in %d pieces" % (id, who, q["strokes"]))
            if q.get("even", 0) > UNEVEN: bad.append("%s: on the %s the road runs in jerks (one step %.1f times the next)" % (id, who, q["even"]))
        for row, im in ((0, a), (1, b)): sheet.paste(im.resize((198, 429)), (i * 200 + 1, 30 + row * 463))
        draw.text((i * 200 + 4, 10), id + "  PHONE", fill="black")
        draw.text((i * 200 + 4, 473), id + "  COMPUTER", fill="black")
    sheet.save(out + "/sheet.jpg", quality=88)
    print("side by side: %s/sheet.jpg (the phone's above)" % out)
    for b in bad: print("WRONG " + b)
    return 1 if bad else 0


sys.exit(main())
