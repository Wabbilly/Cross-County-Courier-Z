class_name EnemyParts
extends RefCounted
# Taking an enemy apart piece by piece. Its models draw merged (see "Looks" in assets/enemies/README.md); these switch one vehicle over to
# its loose parts when something comes off outside the three damage states.
#   EnemyParts.knock_off(rig, "Headlight", run, v)   one part flies off, the rest stays as it was. False if it is already gone.
#   EnemyParts.unseat(rig, "Crew_Rider")             swaps a seated person's one-piece lower body for loose pelvis, legs and feet
#   EnemyParts.refresh(rig)                          call after rig.set_state() on a vehicle that already lost a part this way

static func knock_off(r: EnemyRig, piece: String, debris_parent: Node = null, drift := 0.0) -> bool:
    var n := r.part(piece)
    if n == null or not n.visible:
        return false
    loosen(r, piece)
    for b in r.def.breakables:
        if b.node == piece:
            r._drop(n, b, debris_parent, drift)
            return true
    return false

# Switches whatever the part rides on from one merged mesh to its loose parts. Looks the same, costs a draw call per part.
static func loosen(r: EnemyRig, piece: String) -> void:
    for e in r.def.looks:
        for l in e.get("loose", []):
            if l.piece == piece:
                var on: Dictionary = r.get_meta("loose", {})
                on[e.node] = true
                r.set_meta("loose", on)
    refresh(r)

static func refresh(r: EnemyRig) -> void:
    var on: Dictionary = r.get_meta("loose", {})
    for e in r.def.looks:
        if not on.has(e.node):
            continue
        for k in e.whole:
            r.part(e.whole[k]).visible = false
        r.part(e.core).visible = true
        for l in e.loose:
            r.part(l.ok).visible = r.state == "ok"
            r.part(l.damaged).visible = r.state != "ok"

static func unseat(r: EnemyRig, who: String) -> void:
    for c in r.def.crew:
        if c.node == who and c.has("seated"):
            r.part(c.seated.node).visible = false
            for n in c.seated.instead_of:
                r.part(n).visible = true
