extends Node
# Sound. Autoloaded as "Sfx". Every sound is a generated WAV in assets/sfx (see tools/make_sounds.py);
# volumes live in Game.SOUND. Sounds can be switched off in the save (Game.state.settings.sound).

const DIR := "res://assets/sfx/"
const VOICES := 10
const GROANS := ["groan1", "groan2", "groan3"]

var streams := {}
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var engine_player: AudioStreamPlayer
var last_played := {}      # sound -> time, so a burst of the same sound does not pile up
var rng := RandomNumberGenerator.new()      # its own dice, so sound never changes how a run plays out

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for i in range(VOICES):
        var p := AudioStreamPlayer.new()
        add_child(p)
        voices.append(p)
    engine_player = AudioStreamPlayer.new()
    add_child(engine_player)

func _stream(id: String) -> AudioStream:
    if not streams.has(id):
        var path := DIR + id + ".wav"
        streams[id] = load(path) if ResourceLoader.exists(path) else null
    return streams[id]

func on() -> bool:
    return bool(Game.state.get("settings", {}).get("sound", true))

# Play a one-shot. vary = random pitch spread (0.1 = plus or minus 10%); gap = shortest time between two plays of this sound.
func play(id: String, vary := 0.06, gap := 0.0, pitch := 1.0) -> void:
    if not on():
        return
    var now := Time.get_ticks_msec() / 1000.0
    if gap > 0.0 and now - float(last_played.get(id, -99.0)) < gap:
        return
    last_played[id] = now
    var s := _stream(id)
    if s == null:
        return
    var p := voices[next_voice]
    next_voice = (next_voice + 1) % VOICES
    p.stream = s
    p.volume_db = float(Game.SOUND.get(id.rstrip("0123456789"), -10.0))
    p.pitch_scale = maxf(0.05, pitch * rng.randf_range(1.0 - vary, 1.0 + vary))
    p.play()

func groan() -> void:
    play(GROANS[rng.randi() % GROANS.size()], 0.15, 0.9)

# The engine loop: call every frame of a run with how hard the engine is working (0..1.3), and stop() when leaving.
func engine(load: float) -> void:
    if not on():
        stop_engine()
        return
    if not engine_player.playing:
        var s := _stream("engine")
        if s == null:
            return
        if s is AudioStreamWAV:
            s.loop_mode = AudioStreamWAV.LOOP_FORWARD
            s.loop_end = int(s.get_length() * s.mix_rate)
        engine_player.stream = s
        engine_player.volume_db = float(Game.SOUND.engine)
        engine_player.play()
    engine_player.pitch_scale = lerpf(engine_player.pitch_scale, 0.75 + 0.75 * clampf(load, 0.0, 1.4), 0.08)

func stop_engine() -> void:
    if engine_player.playing:
        engine_player.stop()

func set_on(v: bool) -> void:
    Game.state.settings.sound = v
    Game.save_game()
    if not v:
        stop_engine()
