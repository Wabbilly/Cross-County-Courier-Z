# Music

All of it is ours. It comes from the soundtrack of Wabbaseball, another game of Wabbilly's, where every note is made by our own code: no samples, no recordings, no melody of anybody else. Nothing to license, nobody to credit.

What plays where, how loud, and how one goes over into the next: `scripts/music_cfg.gd` and `scripts/music.gd`.

## The game's own pieces (stereo, 44.1 kHz)

| File | Song | Where | What was done with it |
|---|---|---|---|
| title.ogg | Theme | the title | from its third bar to bar 52, then round and round from bar 4 |
| garage.ogg | October | garage and map, the summary after a run | nothing |
| drive.ogg | Dust Devil | the road | without its voices |
| fight.ogg | Dust Devil, made hard | raiders, packs, roadblocks, street races | made for this game: E minor, rock drums, power chords. A beat of snare, then 32 bars that go round |
| boss.ogg | Moneyball | a boss | to the end of its last part, then back to bar 16 |

`drive.ogg` and `fight.ogg` have the same speed (116 beats a minute), so one can go over into the other on any bar line.

## The car's radio (`radio/`, one channel, 22 kHz)

All 19 songs of the soundtrack but Moneyball, which belongs to the bosses. Whole songs, as they sound through a small speaker in a dash: 180 Hz to 5 kHz, a little overdriven, with the inside of a car round them.

| Station | Songs |
|---|---|
| rock | doubleheader.ogg, dust_devil.ogg, rallycapz.ogg, glass_stadium.ogg |
| disco and funk | seventh_heaven.ogg, theme.ogg, mrktcp.ogg, 80s_in_the_8th.ogg |
| hip-hop | brass_knuckles.ogg, nior_post.ogg, closer.ogg, october.ogg |
| synth | night_shift.ogg, synth_of_dreams.ogg, bannanas.ogg |
| soul | outro.ogg, away.ogg, rain_delay.ogg |

The noise of its dial is a real one: `radio_tune_*.ogg` and `radio_off.ogg` in `assets/audio`, credited there.

To hear or measure it all without playing: `tools/playtest/music.tscn` (see tools/playtest/README.md). To check it: `tools/trip_test.sh <godot> --only=music`.
