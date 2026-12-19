#!/usr/bin/env python3
"""Writes data/world.json in its standard layout: one town and one road per line, so two chats can change different roads and
git can still merge them. The Dev Tool's Map tab writes the same layout (worldText() in index.html).

  python3 tools/world/format.py            rewrite data/world.json in place
  python3 tools/world/format.py --check    only say whether it is in that layout already (exit code 1 if not)
"""
import json, os, sys

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "world.json")


def one(v):
    return json.dumps(v, ensure_ascii=False, separators=(",", ":"))


def world_text(w):
    out = []
    for key, v in w.items():
        if key == "towns":
            out.append('"towns":{\n' + ",\n".join(one(k) + ":" + one(t) for k, t in v.items()) + "\n}")
        elif key == "roads":
            out.append('"roads":[\n' + ",\n".join(one(r) for r in v) + "\n]")
        else:
            out.append(one(key) + ":" + one(v))
    return "{\n" + ",\n".join(out) + "\n}\n"


if __name__ == "__main__":
    old = open(PATH, encoding="utf-8").read()
    new = world_text(json.loads(old))
    if "--check" in sys.argv:
        print("data/world.json is %sin the one-line-per-item layout" % ("" if old == new else "NOT "))
        sys.exit(0 if old == new else 1)
    open(PATH, "w", encoding="utf-8").write(new)
    print("data/world.json written: %d lines" % new.count("\n"))
