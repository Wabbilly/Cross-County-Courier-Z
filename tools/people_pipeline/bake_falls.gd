extends Node3D
# Writes down how bodies fall, so that a blast can throw a hundred of them at once and none of it is physics (scripts/zombie_crowd.gd, blown()).
# Every fall is one of the game's own ragdolls (scripts/zombie_ragdoll.gd) let go on a road that stands still, and recorded: its pose as rows of the same kind
# of picture as the moves (assets/zombies/falls.res), and where its hips were (data/zombie_falls.json). All of them go toward +x; the game turns them.
#   godot --headless --fixed-fps 60 --path . res://tools/people_pipeline/bake_falls.tscn
# Run it again after bake_zombies.gd changed the bodies, or when fall, grip, bounce or stiff in CFG.zombies change.
# Pictures of them all: zombies.tscn with --falls (tools/playtest).

const FPS := 20
# kind, seconds, speed along, speed up, spin (about x, y and z), how it faces (0 = the way it is thrown, PI = its back to where it is going), the move it is in
const FALLS := [
    ["blown", 1.8, 6.5, 9.0, Vector3(0.5, 1.0, -7.5), PI, "run"],            # over backwards
    ["blown", 1.8, 9.5, 7.0, Vector3(-1.0, 2.5, -6.0), 2.8, "shamble"],      # far and flat
    ["blown", 1.8, 5.0, 11.0, Vector3(2.0, -3.0, -9.0), 3.6, "reach"],       # high, right round
    ["blown", 1.8, 8.0, 8.0, Vector3(7.0, 1.0, -2.0), 1.57, "idle"],         # a cartwheel
    ["blown", 1.8, 7.5, 5.5, Vector3(1.0, 6.0, -3.0), 4.4, "run"],           # low, spinning
    ["blown", 1.8, 10.5, 9.5, Vector3(-3.0, -2.0, 8.0), 0.2, "shamble"],     # headlong
    ["drop", 1.2, 1.6, 0.6, Vector3(0.0, 0.4, -1.6), PI, "shamble"],         # shot: it goes over backwards
    ["drop", 1.2, 0.8, 0.2, Vector3(0.4, -1.0, 1.2), 2.5, "run"],            # down where it stands
    ["drop", 1.2, 1.2, 0.4, Vector3(1.4, 1.2, -0.6), 4.1, "idle"]]           # sideways

func _ready() -> void:
    var kit := ZombieCrowd.load_kit()
    var C: Dictionary = Game.CFG.zombies
    var road := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = WorldBoundaryShape3D.new()
    road.add_child(shape)
    road.physics_material_override = PhysicsMaterial.new()
    road.physics_material_override.friction = float(C.grip)
    road.physics_material_override.bounce = float(C.bounce)
    add_child(road)
    var rng := RandomNumberGenerator.new()
    var rows: Array[Image] = []
    var out := {"made": "tools/people_pipeline/bake_falls.gd", "fps": FPS, "bodies": []}
    for b in range(2):
        var falls := []
        var doll := ZombieRagdoll.new()
        add_child(doll)
        doll.build(kit.bodies[b], b, C)
        var k := 0.8 if b == 1 else 1.0
        for i in range(FALLS.size()):
            var f: Array = FALLS[i]
            rng.seed = 77 + i * 13 + b
            var clip: Dictionary = kit.bodies[b].clips[f[6]]
            await get_tree().physics_frame
            doll.go(Transform3D(Basis(Vector3.UP, PI / 2.0 + float(f[5])), Vector3.ZERO), kit.poses, int(clip.start) + int(clip.frames) / 3, Vector3(float(f[2]) * k, float(f[3]) * k, 0.0), f[4] * k, Vector3.ZERO, 0, rng)
            var path := []
            var n := int(round(float(f[1]) * FPS))
            var land := -1.0
            for t in range(n):
                var img := Image.create(33, 1, false, Image.FORMAT_RGBAF)
                var at: Vector3 = doll.write(img, 0)
                rows.append(img)
                path.append([snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)])
                if land < 0.0 and t > 2 and _lowest(doll) < 0.14: land = float(t) / FPS
                for s in range(60 / FPS): await get_tree().physics_frame
            doll.stop()
            falls.append({"kind": f[0], "start": rows.size() - n, "frames": n, "path": path})
            print("FALL body %d %s: %.1f m along, %.1f high, down after %.2f s, ends %.2f high" % [b, f[0], path[-1][0], path.map(func(p): return p[1]).max(), land, path[-1][1]])
        out.bodies.append({"name": kit.bodies[b].name, "falls": falls})
        doll.queue_free()
    var all := Image.create(33, rows.size(), false, Image.FORMAT_RGBAH)
    for y in range(rows.size()): for x in range(33): all.set_pixel(x, y, rows[y].get_pixel(x, 0))
    ResourceSaver.save(all, "res://assets/zombies/falls.res", ResourceSaver.FLAG_COMPRESS)
    var file := FileAccess.open("res://data/zombie_falls.json", FileAccess.WRITE)
    file.store_string(JSON.stringify(out, "", false) + "\n")
    file.close()
    print("FALL baked %d rows" % rows.size())
    get_tree().quit()

func _lowest(d: ZombieRagdoll) -> float: return d.parts.map(func(p): return p.global_position.y).min()
