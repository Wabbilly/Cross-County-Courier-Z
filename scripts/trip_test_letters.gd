extends RefCounted
# The trip test's check that no letter is made while the game runs (batch B14, Dec 29, tools/fonts/letters.gd). Godot makes a letter anew for every size it is drawn in, and sends that size's whole page to
# the graphics chip again for each: opening the garage for the first time was 450 MB of it on a large iPhone. The menus and the dash draw every size from one ready page now.
#   -- --trip-test --only=smooth_letters

const SPELL := "Los Angeles, 860 miles"

var t: Node

func _init(test: Node) -> void: t = test

func run() -> String:
    var words := _words()
    if words.size() < 1500: return "only %d words found in the scripts" % words.size()
    var ts := TextServerManager.get_primary_interface()
    var ready := 0
    for id in UI.FONTS:
        var f := UI.font(id) as FontFile
        if f == null or not f.multichannel_signed_distance_field: return "the letters of \"%s\" are not the ready ones" % id
        var at := Vector2i(f.msdf_size, 0)
        var made := f.get_glyph_list(0, at)
        for word in words:      # written the way the menus write it: a font can have a sign of its own for fi, fl or --
            var line := ts.create_shaped_text()
            ts.shaped_text_add_string(line, word, f.get_rids(), f.msdf_size)
            ts.shaped_text_shape(line)
            for g in ts.shaped_text_get_glyphs(line):
                if g.index != 0 and g.font_rid.is_valid() and not made.has(g.index): return "\"%s\" is written with a letter that is not among the ready ones of \"%s\", its sign %d (tools/fonts/letters.gd, MORE)" % [word, id, g.index]
            ts.free_rid(line)
        if f.get_texture_count(0, at) != 1 or f.get_texture_image(0, at, 0).get_format() != Image.FORMAT_L8: return "the ready letters of \"%s\" are %d pages, or not plain distances" % [id, f.get_texture_count(0, at)]
        # as large and as wide as the font says. (Godot 4.6 draws such letters a fifteenth too large, and they are made smaller for it. If a later one does not any more, this is where it shows.)
        var plain := FontFile.new()
        plain.data = FileAccess.get_file_as_bytes("res://assets/fonts/" + String(UI.FONTS[id]))
        if plain.data.is_empty(): return "the font \"%s\" is made from is not there" % id
        plain.hinting = TextServer.HINTING_NONE
        plain.render_range(0, Vector2i(700, 0), 72, 72)
        var tall: float = plain.get_glyph_size(0, Vector2i(700, 0), plain.get_glyph_index(700, 72, 0)).y / 700.0
        var is_tall: float = (f.get_glyph_size(0, at, f.get_glyph_index(f.msdf_size, 72, 0)).y - 2.0 - 2.0 * f.msdf_pixel_range) / f.msdf_size
        if absf(tall - is_tall) > 0.02: return "an H of \"%s\" is %.3f of its size and should be %.3f" % [id, is_tall, tall]
        for px in [14, 20, 30]:
            var w := [plain.get_string_size(SPELL, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, f.get_string_size(SPELL, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x]
            if absf(w[0] - w[1]) > px * 0.12: return "\"%s\" in \"%s\" is %.1f wide instead of %.1f" % [SPELL, id, w[1], w[0]]
        ready += made.size()
    # and now a look round the menus and a run in which everything speaks up
    var before := _count()
    var room: GarageRoom
    for tab in ScreenFrame.TABS:
        if tab[0] == "map": continue
        t.main.go("garage", {"tab": tab[0]})
        await t._frames(4)
        room = t.main.current.room
    t.main.go("map")
    await t._frames(4)
    for to in ["FLG", "TUS"]:
        t.main.current._select(to)
        await t._frames(4)
    var run: Node = await t._stage()
    var M: RunMsg = run.hud.msg
    var speaks := 0
    for says in RunMsg.LOOK:
        M.say(String(says[0]) if says is Array else String(says), 0.6)
        speaks += 1
        await t._frames(3)
    run.prog = float(run.ramps.list.filter(func(r): return r.kind == "off" and r.depot)[-1].from) / run.ramps.mpm - 3.0
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    await t._frames(20)
    run._swap_seat()      # the word under the gunner's sight
    for i in range(90): if not run.shots.sight.visible: await t._frames(1)
    run.cool = 0.5
    await t._frames(5)
    var after := _count()
    for id in after: if after[id] != before.get(id, [1, 0]): return "letters of \"%s\" were made while the game ran: %s, before %s (sizes, letters)" % [id, after[id], before.get(id, [1, 0])]
    var error := late()
    if error != "": return error
    # the words in the 3D picture: each letter made before it is drawn, all in one go
    var l := RunPickups.word("QUARTZ")
    RunWarm.spell(l)
    var f: FontFile = ThemeDB.fallback_font
    for edge in [0, l.outline_size]:
        var made := f.get_glyph_list(0, Vector2i(l.font_size, edge))
        for c in "QUARTZ": if not made.has(f.get_glyph_index(l.font_size, c.unicode_at(0), 0)): return "a letter over a pickup is made only when it is drawn (%s, outline %d)" % [c, edge]
    l.free()
    t.main.go("garage")
    await t._frames(3)
    room = t.main.current.room
    var made := (room.signs[0].font as FontFile).get_glyph_list(0, Vector2i(room.signs[0].font_size, 0))
    for c in "BCDFGHJKQVWXYZ": if not made.has(room.signs[0].font.get_glyph_index(room.signs[0].font_size, c.unicode_at(0), 0)): return "the garage has to make letters for the next town's sign (%s)" % c
    print("TRIP smooth: %d ready letters in %d fonts, one page each, as large and as wide as the fonts say, enough for %d words; none had to be made for %d pages of the menus, %d messages and an exit's card" % [ready, UI.FONTS.size(), words.size(), ScreenFrame.TABS.size() + 2, speaks])
    return ""

# At the end of the whole test, and after the look round above: whatever was not among the ready letters stands on a page of its own.
static func late() -> String:
    for id in UI.FONTS:
        var f := UI.font(id) as FontFile
        var at := Vector2i(f.msdf_size, 0)
        for i in range(f.get_cache_count()):      # (a FontVariation of it is one more. It shares the letters if all but its spacing is the same)
            if f.get_transform(i) != f.get_transform(0): return "something writes with a kind of \"%s\" that has to make letters of its own (a FontVariation needs its variation_transform, as in map_screen.gd)" % id
            for size in f.get_size_cache_list(i): if size != at: return "letters of \"%s\" were made in another size: %s" % [id, size]
            for n in f.get_glyph_list(i, at):
                if f.get_glyph_texture_idx(i, at, n) > 0: return "a letter had to be made for \"%s\" while the game ran: %s, sign %d (tools/fonts/letters.gd)" % [id, char(maxi(32, f.get_char_from_glyph_index(f.msdf_size, n))), n]
    var l := RunPickups.word("X")      # only the words over the pickups are in Godot's own lettering. (And every label goes through it for a moment when it is put on a page, 16 large, but is never drawn so)
    for size in (ThemeDB.fallback_font as FontFile).get_size_cache_list(0):
        if not size in [Vector2i(l.font_size, 0), Vector2i(l.font_size, l.outline_size), Vector2i(ThemeDB.fallback_font_size, 0)] and (ThemeDB.fallback_font as FontFile).get_glyph_list(0, size).size() > 0: return "something is written in Godot's own lettering, %d large, and has to make every letter of it. UI.font() has ready ones" % size.x
    l.free()
    return ""

# How many sizes and letters every one of them holds now.
static func _count() -> Dictionary:
    var out := {}
    for id in UI.FONTS:
        var n := [0, 0]
        for r in UI.font(id).get_rids():
            for i in TextServerManager.get_primary_interface().font_get_size_cache_info(r):
                n[0] += 1
                n[1] += int(i.glyphs)
        out[id] = n
    return out

# Everything that stands between quotes in a script, and in the names of the world.
static func _words() -> Array:
    var out := {"…": true}      # (words that find no room end in it)
    var between := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
    for dir in ["res://scripts", "res://scripts/cars", "res://data"]:
        for file in DirAccess.get_files_at(dir):
            if not file.get_extension() in ["gd", "json"] or file.begins_with("trip_test"): continue
            for m in between.search_all(FileAccess.get_file_as_string(dir.path_join(file))):
                var s := m.get_string(1)
                if s.length() < 200 and not s.contains("://"): out[s] = true
    return out.keys()
