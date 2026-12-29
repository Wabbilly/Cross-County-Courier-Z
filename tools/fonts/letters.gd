extends SceneTree
# Makes the letters of the menus and the dash ready once and for all: assets/fonts/letters/<name>.res, one for each of UI.FONTS (scripts/ui.gd loads those). Run it again when a font there changes:
#   godot --headless --path . -s tools/fonts/letters.gd
# Why (batch B14, Dec 29): Godot draws a letter of every size anew, and for each new one it sends that size's whole page to the graphics chip again, up to 2 MB on a large iPhone. Opening the garage for
# the first time sent 450 MB that way, a message with new letters 20 to 40, and that was most of what still stuttered after every start of the app.
# How: each letter once, as a picture that says how far every point is from the letter's edge ("distance field"). The chip draws any size and any outline from that one page, 1 MB for a font.
# Godot can make these by itself while the game runs. Here they are made beforehand, and four things of it are put right:
#   - it draws them 64/60 as large as the font says (ft_point2() in Godot 4.6's text server), so they are made that much smaller
#   - it lets each stand up to one pixel of its page too high (rasterize_msdf() rounds the height down and counts from below), so no two letters stood on quite the same line
#   - it keeps the distance to three sorts of edges, for sharp corners. Between two of them there can be specks. The plain distance (its fourth channel) has none, and takes a quarter of the memory
#   - where an outline turns back on itself for a hair's breadth, inside and outside are mixed up (the 2 of the heaviest cut had a thorn). Which is which is asked of the ordinary drawing

const SIZE := 70          # how large they are drawn, in pixels. Over 64 a page is 1024 wide, and a whole font fits on one: words are drawn in one go then
const EDGE := 18          # how far the distance goes, half of it outwards: an outline of 7 round letters of 16 needs 16 of it (Godot counts an outline in quarters)
const FINE := 6           # the ordinary drawing is so many times larger
const MORE := "·×›‹…’‘“”–°"      # besides the ASCII letters. Whatever else turns up is made while the game runs, as before
const JOIN := "fijlt1234567890/T"      # up to three of these in a row are tried as well as any two letters: many a font has a sign of its own for fi, fl, ffi or --
const TO := "res://assets/fonts/letters"
const ROUND: Array[Vector2] = [Vector2.ZERO, Vector2(0.9, 0.0), Vector2(-0.9, 0.0), Vector2(0.0, 0.9), Vector2(0.0, -0.9), Vector2(0.64, 0.64), Vector2(-0.64, 0.64), Vector2(0.64, -0.64), Vector2(-0.64, -0.64)]

func _initialize() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
    var bad := false
    var ui: GDScript = load("res://scripts/ui.gd")
    for id in ui.get_script_constant_map().FONTS:
        var file := "res://assets/fonts/" + String(ui.get_script_constant_map().FONTS[id])
        var f := _font(file)
        f.multichannel_signed_distance_field = true
        f.msdf_size = SIZE
        f.msdf_pixel_range = EDGE
        f.set_transform(0, Transform2D(0.0, Vector2.ONE * 60.0 / 64.0, 0.0, Vector2.ZERO))
        var at := Vector2i(SIZE, 0)
        var signs := _signs(f)
        for n in signs: f.render_glyph(0, at, n)
        if f.get_texture_count(0, at) != 1: bad = true
        var pages := []
        for i in range(f.get_texture_count(0, at)):
            var im: Image = f.get_texture_image(0, at, i)
            var all := im.get_data()
            var one := PackedByteArray()
            one.resize(all.size() / 4)
            for k in range(one.size()): one[k] = all[k * 4 + 3]
            pages.append([im.get_size(), one])
        var mended := _mend(f, at, pages, file, signs)
        for i in range(pages.size()): f.set_texture_image(0, at, i, Image.create_from_data(pages[i][0].x, pages[i][0].y, false, Image.FORMAT_L8, pages[i][1]))
        var err := ResourceSaver.save(f, "%s/%s.res" % [TO, id], ResourceSaver.FLAG_COMPRESS)
        if err != OK: bad = true
        print("LETTERS %s: %d of them, %d page(s) of %s, put right: %s, %s" % [id, f.get_glyph_list(0, at).size(), pages.size(), pages[0][0], mended if mended != "" else "none", error_string(err)])
    quit(1 if bad else 0)

static func _font(file: String) -> FontFile:
    var f := FontFile.new()
    f.data = FileAccess.get_file_as_bytes(file)
    f.hinting = TextServer.HINTING_NONE
    f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
    return f

# The number of every sign that words are written with in this font: its letters, and what it puts for some of them that stand together.
static func _signs(f: FontFile) -> Array:
    var out := {}
    for c in Array(range(32, 127)) + Array(range(MORE.length())).map(func(i): return MORE.unicode_at(i)): out[f.get_glyph_index(SIZE, c, 0)] = true
    var ts := TextServerManager.get_primary_interface()
    var words := []
    for a in range(33, 127): for b in range(33, 127): words.append(char(a) + char(b))
    for a in JOIN: for b in JOIN: for c in JOIN: words.append(a + b + c)
    for word in words:
        var w := ts.create_shaped_text()
        ts.shaped_text_add_string(w, word, f.get_rids(), SIZE)
        ts.shaped_text_shape(w)
        for g in ts.shaped_text_get_glyphs(w): out[int(g.index)] = true
        ts.free_rid(w)
    out.erase(0)      # (the empty box for what a font does not have)
    return out.keys()

# Two things in one go for every letter. Returns which had something of the second kind.
#   - how far it stands too high: its exact height, less the whole pixels that it got
#   - inside or outside, asked of the same letter drawn the ordinary way and FINE times as large. Where that is sure for a whole pixel round about and the distance says otherwise, its sign is wrong
func _mend(f: FontFile, at: Vector2i, pages: Array, file: String, signs: Array) -> String:
    var plain := _font(file)
    var big := Vector2i(SIZE * FINE, 0)
    var out := ""
    for n in signs:
        if f.get_glyph_texture_idx(0, at, n) < 0: continue
        var tall := _height(plain, n) * SIZE + 2.0 * EDGE      # (its picture has another pixel round it for safety)
        var here := f.get_glyph_offset(0, at, n) + Vector2(0.0, tall - (f.get_glyph_uv_rect(0, at, n).size.y - 2.0))
        f.set_glyph_offset(0, at, n, here)
        plain.render_glyph(0, big, n)
        var ink := plain.get_texture_image(0, big, plain.get_glyph_texture_idx(0, big, n))
        var from := plain.get_glyph_uv_rect(0, big, n)
        var off := plain.get_glyph_offset(0, big, n)
        var r := f.get_glyph_uv_rect(0, at, n)
        var page: Array = pages[f.get_glyph_texture_idx(0, at, n)]
        var wrong := 0
        for y in range(int(r.size.y)):
            for x in range(int(r.size.x)):
                var k: int = (int(r.position.y) + y) * page[0].x + int(r.position.x) + x
                var d: int = page[1][k]
                if absi(d - 128) < 6: continue
                var inside := 0
                for q: Vector2 in ROUND:
                    var p := (here + Vector2(x + 0.5, y + 0.5) + q) * FINE - off
                    if Rect2(Vector2.ONE, from.size - Vector2.ONE * 2.0).has_point(p) and ink.get_pixelv(Vector2i(from.position + p)).a > 0.5: inside += 1
                if inside != 0 and inside != ROUND.size(): continue
                if (d > 128) == (inside > 0): continue
                page[1][k] = clampi(256 - d, 0, 255)
                wrong += 1
        if wrong > 0: out += " %s %d" % [char(f.get_char_from_glyph_index(SIZE, n)) if f.get_char_from_glyph_index(SIZE, n) > 0 else "#%d" % n, wrong]
    return out.strip_edges()

# From its lowest to its highest point, along the curves of its outline, for a letter one pixel large. (Asked at a size where rounding does not count: Godot gives the outline as the font wants it on a
# coarse screen.)
func _height(f: FontFile, n: int) -> float:
    var o := TextServerManager.get_primary_interface().font_get_glyph_contours(f.get_rids()[0], 1000, n)
    var low := INF
    var high := -INF
    var from := 0
    for end in o.contours:
        var pts := []
        for i in range(from, end + 1): pts.append(o.points[i])
        from = end + 1
        var all := []      # with the points in the middle of two that only pull, which a font leaves out
        for i in range(pts.size()):
            var a: Vector3 = pts[i]
            var b: Vector3 = pts[(i + 1) % pts.size()]
            all.append(a)
            if a.z == TextServer.CONTOUR_CURVE_TAG_OFF_CONIC and b.z == a.z: all.append(Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, TextServer.CONTOUR_CURVE_TAG_ON))
        for i in range(all.size()):
            var a: Vector3 = all[i]
            if a.z == TextServer.CONTOUR_CURVE_TAG_ON:
                low = minf(low, a.y)
                high = maxf(high, a.y)
                continue
            var was: Vector3 = all[i - 1]
            var then: Vector3 = all[(i + 1) % all.size()]
            for t in range(1, 32):
                var u := t / 32.0
                var y := was.y * (1.0 - u) * (1.0 - u) + 2.0 * a.y * u * (1.0 - u) + then.y * u * u
                low = minf(low, y)
                high = maxf(high, y)
    return (high - low) / 1000.0
