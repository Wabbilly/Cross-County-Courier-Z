class_name StudioIntro
extends CanvasLayer
# The Wabbilly studio intro: a short video, then its logo standing still until the game is ready. It knows nothing of the game it opens, so this folder
# can be copied into any Godot 4 project. How to use it and how to swap the video: README.md in this folder.
#
#   var intro := StudioIntro.new()
#   intro.sound = true                       the game's own sound switch
#   intro.still.connect(build_the_title)     the logo stands still and the sound is over: now a long frame does no harm
#   add_child(intro)
#   intro.leave()                            when what comes next is ready: the logo fades into it, and the node goes
#
# The first time it plays through. From then on a tap or a key skips to the logo. That is kept in a small file of its own, not in the game's save.

signal still                   # the logo stands still (the video is over, was skipped, or could not be played)
signal gone                    # it has faded out

const HERE := "res://studio_intro/"
const SEEN := "user://studio_intro.cfg"
const SHAPE := 9.0 / 16.0      # the video's shape, width by height

# What belongs to this one video, in seconds. A new cut of the video needs these looked at again.
const PULL_TALL := [4.2, 4.65]       # while the letters pull back, the picture goes from filling the screen to showing whole: on a screen taller than the video
const PULL_WIDE := [4.5, 4.95]       # and on a wider one (an iPad)
const WHOLE := [[1.03, 1.135], [3.53, 3.7], [3.77, 3.9]]      # cuts with a name from edge to edge: on a taller screen shown whole, their pattern carried on above and below (from a picture early: the player's clock is up to one picture off)
const TOP := [[0.7, 1.06]]          # cuts where the top matters most, on a wider screen

const START := Color8(13, 14, 19)      # #0D0E13, what the launch image shows and the logo stands on: the intro opens on it and ends on it
const OPEN := 0.25             # the first scene and its sound come up out of it in this time (0 for a video that does this itself)
const LEAVE := [0.28, 0.45]    # the logo sinks into its dark background, then that fades into what comes next
const SKIP := 0.12             # and the fade to the logo after a tap
const STUCK := [0.8, 2.0]      # a video is given up on when it has shown nothing for this long, or stands still in the middle for this long

const CODE := "shader_type canvas_item;
uniform sampler2D pic : filter_linear, repeat_disable;
uniform sampler2D logo : filter_linear, repeat_disable;
uniform vec2 zoom = vec2(1.0);
uniform float up = 0.0;
uniform float mirror = 0.0;
uniform float to_logo = 0.0;
uniform vec3 start = vec3(0.0);
uniform float opened = 0.0;
uniform float sunk = 0.0;
uniform float seen = 1.0;
void fragment() {
    vec2 at = (UV - 0.5) * zoom + 0.5 - vec2(0.0, up);
    if (mirror > 0.5) at = 1.0 - abs(1.0 - mod(at, 2.0));
    at = clamp(at, vec2(0.003), vec2(0.997));      // beyond the picture its edge goes on: the background's own colour, row by row
    vec3 c = mix(mix(start, texture(pic, at).rgb, opened), texture(logo, at).rgb, to_logo);
    COLOR = vec4(mix(c, texture(logo, vec2(0.003, at.y)).rgb, sunk), seen);
}"

var from := HERE               # the folder of the video and the logo
var sound := true
var can_skip := false
var length := 0.0
var is_still := false          # no more video
var rested := false            # and still has been sent
var leaving := false
var player: VideoStreamPlayer
var face: ColorRect
var mat := ShaderMaterial.new()
var last_at := -1.0
var stood := 0.0
var ticks := 0                 # how it went, for told(): when the last frame was, ...
var frames := 0
var late := 0                  # frames so long that a picture of the video was left out
var longest := 0.0             # ms
var began := 0                 # ms since the app's start: the first picture, the logo standing still, and leave()
var stood_at := 0
var left_at := 0

static func was_seen() -> bool:
    var c := ConfigFile.new()
    return c.load(SEEN) == OK and bool(c.get_value("intro", "seen", false))

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 120
    can_skip = was_seen()
    var sh := Shader.new()
    sh.code = CODE
    mat.shader = sh
    var dark := Image.create(4, 4, false, Image.FORMAT_RGB8)      # until the first picture of the video, and in place of a logo that is not there
    dark.fill(START)
    for what in ["pic", "logo"]: mat.set_shader_parameter(what, ImageTexture.create_from_image(dark))
    mat.set_shader_parameter("start", Vector3(START.r, START.g, START.b))
    if ResourceLoader.exists(from + "logo.png"): mat.set_shader_parameter("logo", load(from + "logo.png"))
    face = ColorRect.new()
    face.material = mat
    face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    face.mouse_filter = Control.MOUSE_FILTER_STOP      # no tap reaches what is under it
    add_child(face)
    _fit(0.0)
    var film = load(from + "intro.ogv") if ResourceLoader.exists(from + "intro.ogv") else null
    if not film is VideoStream:
        _stand.call_deferred()
        return
    player = VideoStreamPlayer.new()
    player.stream = film
    player.volume_db = -60.0 if sound and OPEN > 0.0 else 0.0 if sound else -80.0
    player.size = Vector2.ONE
    player.modulate.a = 0.0      # only its texture is wanted
    player.finished.connect(_stand)
    add_child(player)
    player.play()
    length = player.get_stream_length()      # (0: not known)

func _process(dt: float) -> void:
    if is_still or player == null: return
    var at := player.stream_position
    var tex := player.get_video_texture()
    var now := Time.get_ticks_usec()
    if frames > 0:
        longest = maxf(longest, (now - ticks) / 1000.0)
        if now - ticks > 45000: late += 1
    elif at > 0.0: began = now / 1000
    if at > 0.0: frames += 1
    ticks = now
    if tex and tex.get_width() > 0 and at > 0.0: mat.set_shader_parameter("pic", tex)
    var opened := smoothstep(0.0, OPEN, at) if OPEN > 0.0 else 1.0
    mat.set_shader_parameter("opened", opened)
    if sound: player.volume_db = linear_to_db(maxf(opened, 0.001))
    _fit(at)
    stood = stood + minf(dt, 0.1) if at <= last_at else 0.0
    last_at = maxf(last_at, at)
    var over := length > 0.0 and at > length + 0.1      # (the player itself waits for its last sound to be fetched, which never comes when the phone's sound is stuck)
    if over or not player.is_playing() or stood > float(STUCK[0 if last_at <= 0.0 else 1]): _stand()

# How much of the video is seen. The cuts fill the screen, whatever its shape; the logo is always whole.
func _fit(at: float) -> void:
    var s := face.get_viewport_rect().size
    var r := s.x / maxf(1.0, s.y) / SHAPE      # under 1: a screen taller than the video
    var pull: Array = PULL_TALL if r < 1.0 else PULL_WIDE
    var k := smoothstep(float(pull[0]), float(pull[1]), at)
    var whole := r < 1.0 and _within(WHOLE, at)
    if whole: k = 1.0
    var fill := Vector2(r, 1.0) if r < 1.0 else Vector2(1.0, 1.0 / r)
    var all := Vector2(1.0, 1.0 / r) if r < 1.0 else Vector2(r, 1.0)
    mat.set_shader_parameter("zoom", fill * pow(all.x / fill.x, k))      # (both sides by the same factor, so nothing is ever stretched)
    mat.set_shader_parameter("mirror", 1.0 if whole else 0.0)
    mat.set_shader_parameter("up", (1.0 - fill.y) / 2.0 if _within(TOP, at) else 0.0)

func _within(spans: Array, at: float) -> bool: return spans.any(func(q): return at >= float(q[0]) and at < float(q[1]))

func _input(ev: InputEvent) -> void:
    var tap: bool = (ev is InputEventScreenTouch or ev is InputEventMouseButton or ev is InputEventKey) and ev.is_pressed() and not ev.is_echo()
    if ev is InputEventKey: get_viewport().set_input_as_handled()
    if tap and can_skip and not is_still: skip()

func skip() -> void:
    if is_still: return
    is_still = true
    var t := create_tween().set_parallel()
    t.tween_method(func(v: float): mat.set_shader_parameter("to_logo", v), 0.0, 1.0, SKIP)
    _fit(100.0)
    if player and sound: t.tween_property(player, "volume_db", -60.0, SKIP)
    t.chain().tween_callback(_rest)

func _stand() -> void:      # the video is over
    if is_still: return
    is_still = true
    _rest()

func _rest() -> void:
    _fit(100.0)
    mat.set_shader_parameter("to_logo", 1.0)
    if player: player.stop()
    var c := ConfigFile.new()
    c.set_value("intro", "seen", true)
    c.save(SEEN)
    for i in range(2): await get_tree().process_frame      # the logo is on the screen before anything heavy starts
    rested = true
    stood_at = Time.get_ticks_msec()
    still.emit()

# How it went, in a line for a log.
func told() -> String:
    return "studio intro: first picture %.2f s after the app's start, %d frames, %d of them too long for the video, the longest %.0f ms, the logo waited %.2f s for the game, ready at %.2f s%s" % [
        began / 1000.0, frames, late, longest, (left_at - stood_at) / 1000.0, left_at / 1000.0, ", could be skipped" if can_skip else ""]

func leave() -> void:
    if leaving: return
    leaving = true
    left_at = Time.get_ticks_msec()
    for i in range(2): await get_tree().process_frame      # (the long frame that got the game ready must not eat the fade)
    var t := create_tween()
    t.tween_method(func(v: float): mat.set_shader_parameter("sunk", v), 0.0, 1.0, float(LEAVE[0]))
    t.tween_method(func(v: float): mat.set_shader_parameter("seen", v), 1.0, 0.0, float(LEAVE[1])).set_trans(Tween.TRANS_SINE)
    t.tween_callback(func():
        gone.emit()
        queue_free())
