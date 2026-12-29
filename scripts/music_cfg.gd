class_name MusicCfg
# The music (note N64, scripts/music.gd): which piece belongs where, how loud, and how one goes over into the next. Seconds and dB. In the game it is Game.CFG.music.
# All the files are equally loud (-16 LUFS, the fight -15, the garage -18; the radio's have one channel, which comes out 3 dB louder on two speakers), so "db" is the mix: on a quiet road the engine and the wind are at about -24, a fight with
# its guns at -14.5. How the files were made: assets/music/README.md.

const DATA := {
    "dir": "res://assets/music/",
    # bar: one bar. phrase: it only comes in at the start of so many. pick_up: the roll before the first bar. loop: where it goes back to from its end (without it, it ends).
    # before: this long before the fight with a boss his piece starts, which is what it has without a beat. song: which one of the radio's it is made of.
    "pieces": {
        "title": {"file": "title.ogg", "song": "theme", "secs": 111.1111, "db": -2.0, "bar": 2.2222222, "loop": 4.4444444, "in": 0.05, "out": 0.9},
        "garage": {"file": "garage.ogg", "song": "october", "secs": 129.397, "db": -4.5, "bar": 2.5263158, "in": 1.2, "out": 0.8, "rest": [18.0, 30.0]},
        "drive": {"file": "drive.ogg", "song": "dust_devil", "secs": 176.393, "db": -5.5, "bar": 2.0689655, "phrase": 4, "bars": 84, "in": 1.6, "out": 1.2, "rest": [35.0, 60.0]},
        "fight": {"file": "fight.ogg", "song": "dust_devil", "secs": 66.7241, "db": -4.0, "bar": 2.0689655, "pick_up": 0.5172336, "loop": 0.5172336, "in": 0.0, "out": 1.6},
        "boss": {"file": "boss.ogg", "secs": 105.0, "db": -2.5, "bar": 1.875, "loop": 30.0, "before": 7.5, "in": 0.05, "out": 3.0},
    },
    "road": {
        "first": 1.2,              # this long after the car has come down its ramp the driving music starts
        "hold": 2.6,               # a fight has to be over for this long before the music calms down
        "beat": 0.52, "calm": [1.0, 1.25],      # into a fight the old one is gone within a beat; back out of it the calm one comes up and the hard one goes in these
        "least": 8,                # bars that have to be left of the driving music for it to go on where the fight cut in, else it starts over
        "ends": {"arrive": 2.5, "wreck": 0.35, "gas": 1.5, "quit": 1.5, "": 0.8},      # how quickly it goes when the run ends like this
        "summary": 1.4,            # the garage's piece comes this long after the summary is up
    },
    # the car's radio. The songs have a small car speaker already in them (one channel, 180 Hz to 5 kHz).
    # A station goes on playing while nobody listens, like a real one: it always comes in somewhere in a song. All 19 songs of the soundtrack are on it but the boss's (Billy, Dec 29).
    "radio": {
        "db": -6.5, "first": 0.42, "in": 0.35, "out": 0.12, "gap": 0.6, "least": 12.0,      # the dial's noise alone; coming in; going; between two songs; with less than this left of a song it comes in on the next
        "dir": "radio/",
        "stations": [
            {"id": "rock", "songs": [["doubleheader", "DOUBLEHEADER", 152.853], ["dust_devil", "DUST DEVIL", 174.389], ["rallycapz", "RALLYCAPZ", 128.279], ["glass_stadium", "GLASS STADIUM", 140.885]]},
            {"id": "disco", "songs": [["seventh_heaven", "SEVENTH HEAVEN", 168.787], ["theme", "THEME", 125.322], ["mrktcp", "MRKTCP", 129.918], ["80s_in_the_8th", "80S IN THE 8TH", 128.935]]},
            {"id": "hiphop", "songs": [["brass_knuckles", "BRASS KNUCKLES", 130.076], ["nior_post", "NIOR POST", 130.213], ["closer", "CLOSER", 144.521], ["october", "OCTOBER", 129.497]]},
            {"id": "synth", "songs": [["night_shift", "NIGHT SHIFT", 119.728], ["synth_of_dreams", "SYNTH OF DREAMS", 117.503], ["bannanas", "BANNANAS", 163.651]]},
            {"id": "soul", "songs": [["outro", "OUTRO", 146.961], ["away", "AWAY", 141.477], ["rain_delay", "RAIN DELAY", 133.026]]},
        ]},
    # the player's own music on his phone: ours goes in "out", comes back once his has been off for "wait", and after the app was away it waits "back" for the answer
    "yours": {"out": 0.4, "wait": 4.0, "back": 1.5},
    "duck_db": 6.0, "duck_in": 9.0, "duck_out": 2.2,      # quieter under a warning (SOUND_MIX.warnings), and how quickly it gets there and back (share a second)
    "far": -60.0,                  # as quiet as nothing
}
