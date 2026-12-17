class_name SkinBox
extends StyleBox
# A panel or button face cut from a picture: the corners keep their size and the middle stretches.
# Unlike StyleBoxTexture it knows how many picture pixels make one layout unit, so sharp phone-sized art draws at the right size.

var tex: Texture2D
var px := 3.0                      # picture pixels per layout unit
var edge := Vector4(8, 8, 8, 8)    # left, top, right, bottom: how much keeps its size, in layout units
var tint := Color.WHITE

static func make(picture: Texture2D, pixels: float, keep: Vector4, pad: Vector4, colour := Color.WHITE) -> SkinBox:
    var s := SkinBox.new()
    s.tex = picture
    s.px = pixels
    s.edge = keep
    s.tint = colour
    s.content_margin_left = pad.x
    s.content_margin_top = pad.y
    s.content_margin_right = pad.z
    s.content_margin_bottom = pad.w
    return s

func _draw(item: RID, r: Rect2) -> void:
    if tex == null:
        return
    paint(item, r)

func paint(item: RID, r: Rect2) -> void:
    var size := tex.get_size()
    var k := minf(1.0, minf(r.size.x / maxf(1.0, edge.x + edge.z), r.size.y / maxf(1.0, edge.y + edge.w)))      # a box smaller than its corners
    var xs := [r.position.x, r.position.x + edge.x * k, r.end.x - edge.z * k, r.end.x]
    var ys := [r.position.y, r.position.y + edge.y * k, r.end.y - edge.w * k, r.end.y]
    var us := [0.0, edge.x * px, size.x - edge.z * px, size.x]
    var vs := [0.0, edge.y * px, size.y - edge.w * px, size.y]
    for i in range(3):
        for j in range(3):
            var to := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
            if to.size.x > 0.01 and to.size.y > 0.01:
                tex.draw_rect_region(item, to, Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j]), tint)
