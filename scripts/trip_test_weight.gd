extends RefCounted
# The trip test: how much of a car a phone may have to draw at once. Counted is what is seen of it from outside in a run, everybody on board, before the engine leaves anything out for the distance.
const PIECES := 210            # what the first car costs, and no other may cost more: surfaces
const TRIANGLES := 55000       # and triangles

# The most there can be of it: the heaviest part in every slot, every load, every bullet hole, cracks in all the glass, and one panel or another gone.
#   {"bare": [pieces, triangles] as it comes, "most": the same, "at": what was on it then, "fit": the heaviest part of every slot}
static func most(rig: CarRig) -> Dictionary:
    var known := {}
    var weigh := func() -> Array:
        rig.apply(Game.look())
        var out := [0, 0]
        for m in rig.find_children("*", "MeshInstance3D", true, false):
            if m.mesh == null or not m.is_visible_in_tree() or String(m.name).begins_with("Cabin_"): continue
            if not known.has(m.mesh): known[m.mesh] = m.mesh.get_faces().size() / 3
            out[0] += m.mesh.get_surface_count()
            out[1] += known[m.mesh]
        return out
    var got := {"bare": weigh.call(), "most": [0, 0], "at": "", "fit": {}}
    for slot in Game.slots():
        var top := -1
        for i in range(Game.CFG.slots[slot].parts.size()):
            Game.state.fit[slot] = i
            Game.state.health = Game.max_health()      # (or the bullet holes of a worn car are weighed along with a heavy part)
            var w: int = weigh.call()[1]
            if w > top:
                top = w
                got.fit[slot] = i
        Game.state.fit[slot] = 0
    Game.state.fit.merge(got.fit, true)
    Game.state.health = Game.max_health() * 0.1
    for k in rig.car.panes: Game.state.glass[k] = 0.7
    var spots: Array = rig.car.spots.filter(func(s): return s.id != "trailer")
    var loads := [["", ""]]
    for s in spots: for kind in s.shows: loads.append([s.id, kind])
    for load in loads:
        Game.state.cargo = [] if load[0] == "" else [{"id": 5, "name": "Load", "slot": load[0], "trailer": "", "person": "" if load[1] == "item" else load[1], "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 330.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]
        for gone in [[], ["hood"], ["hood", "lid"], ["fenL"], ["fenL", "fenR"], ["hood", "fenL", "fenR"], ["bumpF"], ["bumpF", "hood", "fenL", "fenR"], rig.car.zones.keys()]:
            Game.state.dmg = {}
            for z in gone: Game.state.dmg[z] = 1.0
            var w: Array = weigh.call()
            if w[1] > got.most[1]: got.at = "%s on board, %s gone" % ["nothing" if load[0] == "" else load[1], "nothing" if gone.is_empty() else ", ".join(gone)]
            got.most = [maxi(got.most[0], w[0]), maxi(got.most[1], w[1])]
    Game.state.dmg = {}
    Game.state.glass = {}
    Game.state.cargo = []
    return got

static func check(rig: CarRig, who: String) -> String:
    var w := most(rig)
    if w.most[0] > PIECES or w.most[1] > TRIANGLES: return "it takes %d pieces and %d triangles at once (%s, %s), the limit is %d and %d" % [w.most[0], w.most[1], str(w.fit), w.at, PIECES, TRIANGLES]
    print("TRIP %s, light: %d pieces and %d triangles bare, at most %d and %d with the heaviest of everything (%s)" % [who, w.bare[0], w.bare[1], w.most[0], w.most[1], w.at])
    return ""
