# Draws the placeholder app icon and launch image into assets/app/. Plain shapes only: a road at dusk, the blue car from
# above, and a Z. Replace both files with real art before release (same names and sizes) or change this script.
#   python3 tools/ios/make_icons.py        needs: pip install cairocffi
import math, os
import cairocffi as cairo

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "app")

def rounded(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    c.close_path()

def scene(c, s, with_title):
    # dusk sky
    sky = cairo.LinearGradient(0, 0, 0, s)
    sky.add_color_stop_rgb(0.0, 0.16, 0.14, 0.20)
    sky.add_color_stop_rgb(0.45, 0.80, 0.42, 0.22)
    sky.add_color_stop_rgb(0.62, 0.93, 0.70, 0.36)
    c.set_source(sky); c.rectangle(0, 0, s, s); c.fill()
    # desert floor
    c.set_source_rgb(0.42, 0.33, 0.24); c.rectangle(0, s * 0.60, s, s * 0.40); c.fill()
    # the road, narrowing to the horizon
    hx, hy = s * 0.5, s * 0.60
    c.set_source_rgb(0.20, 0.21, 0.23)
    c.move_to(hx - s * 0.03, hy); c.line_to(hx + s * 0.03, hy); c.line_to(s * 0.98, s); c.line_to(s * 0.02, s); c.close_path(); c.fill()
    c.set_source_rgb(0.93, 0.90, 0.82)
    for i in range(6):                       # centre dashes
        a = i / 6.0; b = a + 0.09
        ya, yb = hy + (s - hy) * a ** 1.7, hy + (s - hy) * b ** 1.7
        wa, wb = s * 0.004 + s * 0.02 * a, s * 0.004 + s * 0.02 * b
        c.move_to(hx - wa, ya); c.line_to(hx + wa, ya); c.line_to(hx + wb, yb); c.line_to(hx - wb, yb); c.close_path(); c.fill()
    # the car from behind and above: body, glass, tail lights
    cx, cy, w, h = s * 0.5, s * 0.72, s * 0.34, s * 0.20
    c.set_source_rgba(0, 0, 0, 0.35); rounded(c, cx - w * 0.54, cy - h * 0.30, w * 1.08, h * 1.1, s * 0.03); c.fill()
    c.set_source_rgb(0.18, 0.42, 0.64); rounded(c, cx - w / 2, cy - h / 2, w, h, s * 0.035); c.fill()
    c.set_source_rgb(0.24, 0.52, 0.76); rounded(c, cx - w * 0.36, cy - h * 0.62, w * 0.72, h * 0.5, s * 0.03); c.fill()
    c.set_source_rgb(0.10, 0.13, 0.16); rounded(c, cx - w * 0.30, cy - h * 0.54, w * 0.60, h * 0.30, s * 0.018); c.fill()
    c.set_source_rgb(0.90, 0.20, 0.16)
    for side in (-1, 1):
        rounded(c, cx + side * w * 0.30 - w * 0.12, cy + h * 0.12, w * 0.24, h * 0.16, s * 0.008); c.fill()
    c.set_source_rgb(0.75, 0.76, 0.78); rounded(c, cx - w * 0.52, cy + h * 0.38, w * 1.04, h * 0.10, s * 0.008); c.fill()
    # the Z
    c.select_font_face("sans-serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(s * 0.36)
    ext = c.text_extents("Z")
    tx, ty = s * 0.5 - ext[2] / 2 - ext[0], s * 0.40
    c.set_source_rgba(0, 0, 0, 0.35); c.move_to(tx + s * 0.008, ty + s * 0.008); c.show_text("Z")
    c.set_source_rgb(0.91, 0.21, 0.17); c.move_to(tx, ty); c.show_text("Z")
    if with_title:
        c.set_font_size(s * 0.058)
        t = "CROSS COUNTRY COURIER"
        ext = c.text_extents(t)
        c.set_source_rgb(0.94, 0.93, 0.90); c.move_to(s * 0.5 - ext[2] / 2 - ext[0], s * 0.47); c.show_text(t)

def save(name, size, with_title):
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, size, size)      # no alpha: the App Store rejects icons with transparency
    scene(cairo.Context(surf), size, with_title)
    surf.write_to_png(os.path.join(OUT, name))
    print(name, size)

os.makedirs(OUT, exist_ok=True)
save("icon_1024.png", 1024, False)
save("splash.png", 1024, True)
