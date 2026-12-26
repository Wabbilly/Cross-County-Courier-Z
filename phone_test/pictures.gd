extends RefCounted
# Pictures of what is really on the screen, and how much of it is ground (note N50). For the test app on the phone and for tools/playtest/phone_view.gd on a computer.
# "Ground" is measured, not guessed: the same moment is drawn with the land, without it, and with it again. What differs between the first two is ground, less
# what moves anyway (snow, rain, leaves: what differs between the first and the last). The land that never reached the phone until Dec 26 shows as 0%.

const SMALL := Vector2i(98, 212)      # what the two are compared at
const DIFFERENT := 0.05               # so much apart (0 to 3, the three colours together) counts

static func can() -> bool: return DisplayServer.get_name() != "headless"      # (the trip test draws nothing)

static func now(vp: Viewport) -> Image:
    await RenderingServer.frame_post_draw
    var img := vp.get_texture().get_image()
    if img and img.get_format() != Image.FORMAT_RGB8: img.convert(Image.FORMAT_RGB8)
    return img

# How much of the picture is ground, 0 to 1. The run stands still meanwhile. -1 if there is nothing to measure.
static func ground(vp: Viewport, run: Node) -> float:
    if not can() or not is_instance_valid(run) or run.scenery == null or run.scenery.land == null: return -1.0
    var tree := vp.get_tree()
    var was := tree.paused
    tree.paused = true
    var land: MeshInstance3D = run.scenery.land.ground
    var three := []
    for shown in [true, false, true]:
        land.visible = shown
        await tree.process_frame      # (whatever was already on its way to the screen)
        var img := await now(vp)
        img.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_BILINEAR)
        three.append(img.get_data())
        if not is_instance_valid(land): break
    if is_instance_valid(land): land.visible = true
    tree.paused = was
    if three.size() < 3: return -1.0
    return maxf(0.0, _apart(three[0], three[1]) - _apart(three[0], three[2]))

static func _apart(a: PackedByteArray, b: PackedByteArray) -> float:
    var n := 0
    for i in range(0, a.size(), 3):
        if absi(a[i] - b[i]) + absi(a[i + 1] - b[i + 1]) + absi(a[i + 2] - b[i + 2]) > DIFFERENT * 255.0: n += 1
    return float(n) / (SMALL.x * SMALL.y)
