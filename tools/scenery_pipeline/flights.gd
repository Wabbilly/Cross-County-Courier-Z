extends Node
# Writes every road's country down as the game lays it out, for the Dev Tool's scenery page: the land, everything that stands beside the road, its bends.
#   godot --headless --path . res://tools/scenery_pipeline/flights.tscn -- --out=<folder> [--roads=A:B,A:B]      then   python3 pack_flights.py <folder> <repo> <tool folder>
# Left out: exit ramps (the land is whole where they would be) and the small grass at the road's edge (the page scatters its own).
const VERGE := ["grass_dry", "grass_green", "weeds", "litter"]
var out := "/tmp/flights"
var only := []
func go(_to: String) -> void: pass
func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--roads="): only = Array(a.trim_prefix("--roads=").split(","))
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

func _go() -> void:
    RunRamps.none = true
    var S: Dictionary = Game.CFG.scenery
    var shapes: Array = RunScenery.models().keys()
    var index := {"shapes": shapes, "models": RunScenery.models(), "looks": {}, "roads": [], "layers": Game.SCENERY_LAYERS, "road": S.road, "half": RunLand.HALF, "row": S.row, "white": S.white, "blend": 0.0, "ahead": [S.see_ahead_verge, S.see_ahead_near, S.see_ahead], "thin": S.thin_from, "sun_turn": S.sun_angle[1], "stamp": FileAccess.get_file_as_string("res://build.txt").strip_edges(), "speed": Game.CFG.world_speed}
    for look in S.looks:
        var L: Dictionary = S.looks[look]
        var keep := {}
        for k in ["name", "ground", "shoulder", "sky_top", "sky_middle", "sky_horizon", "fog", "fog_density", "sun", "sun_energy", "sun_high", "shade", "ambient", "glow", "cloud_light", "cloud_dark", "clouds", "horizon", "road", "weather"]:
            if L.has(k): keep[k] = L[k]
        keep.verge = L.base.filter(func(p): return VERGE.has(p.shape)).map(func(p): return {"shape": p.shape, "n": p.n, "x": p.x, "size": p.size, "tint": p.tint})
        index.looks[look] = keep
    for r in Game.roads:
        var id := "%s-%s" % [r.a, r.b]
        if not only.is_empty() and not only.has("%s:%s" % [r.a, r.b]): continue
        Game.new_game(r.a)
        Game.state.at = r.a
        Game.pending_run = Game.route(r.a, r.b)
        if Game.pending_run.legs.size() != 1: continue
        var run = load("res://tools/playtest/probe_run.gd").new()
        add_child(run)
        run.set_process(false)
        var sc: RunScenery = run.scenery
        var mpm := sc.metres_per_mile
        var length: float = run.miles * mpm
        sc.note = []
        run.prog = 0.0
        sc.jump()
        var f := FileAccess.open("%s/%s.bin" % [out, id], FileAccess.WRITE)
        var rows := int((length + float(S.see_ahead)) / float(S.row))
        var cols: int = sc.land.cols.size()
        var land := PackedByteArray()
        var done := 0
        f.store_32(0x31464343)
        var upto := 0.0
        while done < rows:      # the car drives on, and every row of land is written down once it is laid
            while done < sc.land.laid and done < rows:
                var slot := done % sc.land.rows
                for q in range(cols):
                    var a: Color = sc.land.shape.get_pixel(q, slot)
                    var b: Color = sc.land.paint.get_pixel(q, slot)
                    var c: Color = sc.land.kinds.get_pixel(q, slot)
                    var at := land.size()
                    land.resize(at + 10)
                    land.encode_s16(at, clampi(int(roundf(a.r * 50.0)), -32000, 32000))
                    land.encode_s16(at + 2, clampi(int(roundf(a.g * 100.0)), -32000, 32000))
                    land[at + 4] = b.r8; land[at + 5] = b.g8; land[at + 6] = b.b8
                    land[at + 7] = (c.r8 >> 4) << 4 | (c.g8 >> 4)
                    land[at + 8] = (c.b8 >> 4) << 4 | (c.a8 >> 4)
                    land[at + 9] = int(clampf(a.b, 0, 1) * 15.0) << 4 | int(clampf(a.a, 0, 1) * 15.0)
                done += 1
            upto += 40.0
            run.prog = upto / mpm
            sc.tick(0.0)
        f.store_32(rows)
        f.store_32(cols)
        f.store_float(sc.land.row0)
        f.store_32(land.size())
        f.store_buffer(land)
        var things: Array = sc.note.filter(func(n): return not (int(n[1]) == 0 and VERGE.has(n[0])) and float(n[6]) < length + float(S.see_ahead))
        f.store_32(things.size())
        for n in things:
            var t: Transform3D = n[2]
            var size := t.basis.get_scale()
            var b := t.basis.orthonormalized()
            var flip := 0
            if t.basis.determinant() < 0.0: flip = 1
            f.store_8(shapes.find(n[0]))
            f.store_8(int(n[1]) | flip << 2)
            for v in [b.x * size.x, b.y * size.y, b.z * size.z]:
                for k in range(3): f.store_16(clampi(int(roundf(v[k] * 8000.0)), -32767, 32767) & 0xffff)
            f.store_16(clampi(int(roundf(t.origin.x * 64.0)), -32000, 32000) & 0xffff)
            f.store_16(clampi(int(roundf(t.origin.y * 256.0)), -32000, 32000) & 0xffff)
            f.store_float(-t.origin.z)
            var c: Color = n[3]
            f.store_8(c.r8); f.store_8(c.g8); f.store_8(c.b8)
            f.store_8(int(n[4])); f.store_8(int(n[5]))
        var bend: RunBend = run.bend
        var count := int((length + 1000.0) / 6.0)
        f.store_32(count)
        for i in range(count):
            f.store_float(bend._look(bend.turn, i * 6.0))
            f.store_float(bend._look(bend.slope, i * 6.0))
        f.close()
        index.roads.append({"id": id, "a": r.a, "b": r.b, "from": Game.towns[r.a].name, "to": Game.towns[r.b].name, "hwy": r.hwy, "miles": r.miles, "mpm": mpm, "looks": run.track.looks, "blend": run.track.blend,
            "marks": run.track.landmarks.map(func(m): return [m.name, m.at]), "hour": [sc.hour.sun, sc.hour.warm, sc.hour.tone]})
        print("FLIGHT %s %d rows, %d things" % [id, rows, things.size()])
        run.free()
        await get_tree().process_frame
    var j := FileAccess.open(out + "/index.json", FileAccess.WRITE)
    j.store_string(JSON.stringify(index))
    j.close()
    get_tree().quit()
