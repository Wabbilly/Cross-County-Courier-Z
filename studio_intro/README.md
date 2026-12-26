# Studio intro

The Wabbilly intro, for any Godot 4 project. Copy this folder. It knows nothing of the game around it.

- `intro.ogv`: the video. `logo.png`: its very last picture, which stays up until the game is ready. `studio_intro.gd`: plays it (how to call it is at the top).
- The intro opens on START (#0D0E13) in `studio_intro.gd`. The launch image of the game has to be that same plain colour.

## A newer version of the video
1. `python3 studio_intro/make.py <portrait master, 1080 x 1920>`. It checks for flashes that are too fast and writes `intro.ogv` and `logo.png`. `--check` only looks.
2. Look at the times at the top of `studio_intro.gd` (OPEN, PULL_TALL, PULL_WIDE, WHOLE, TOP). They belong to one cut of the video.
