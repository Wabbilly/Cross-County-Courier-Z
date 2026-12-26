class_name GuideCfg
extends RefCounted
# Tuning and words of the guided start (Game.CFG.guide; note N51). The steps between runs are in scripts/guide.gd, those of the run in scripts/run_guide.gd.

const DATA := {
    # The guided run. Where a first-time hint says it already (CFG.hints), the guide shows that hint and it counts as seen; these are the ones it adds.
    "road": [
        {"id": "gun", "icon": "swap", "text": "Tap the lit button to take the gun", "keys": "Take the gun: Tab, or the lit button"},
        {"id": "back", "icon": "swap", "text": "Tap it again to drive", "keys": "Back to the wheel: Tab, or the lit button"},
        {"id": "own_exit", "icon": "exit", "text": "Your stop: the car takes the exit by itself"}],
    "order": ["steer", "fire", "gun", "swap", "back", "grab", "own_exit"],      # (swap is the hint about aiming)
    "stay": 8.0,             # seconds a step waits for the player before the next one comes anyway
    "did": 0.7,              # how long it stays up once he has done it
    "pause": 0.7,            # seconds between two steps
    "aimed": 1.2,            # seconds of firing on the gun that count as having got it
    "fire_by": 4.0,          # seconds a zombie may take to come into view before FIRE is explained without one
    "grab_wait": 9.0,        # seconds the one that was brought forward gets to take hold of the car
    "grab_tries": 2,         # and how many are brought forward at most
    "grab_from": -62.0,      # how far up the road it starts, metres
    "end": 8.5,              # seconds before the exit's lane opens: the line about the exit, whatever was still to come
    # What a part does, in a word. "engine" and "gun" are the ones that are offered when the cash is there; the others when only something smaller is.
    "does": {"engine": "faster", "boost": "a burst of speed", "trans": "back up to speed", "gun": "hits harder", "ammo": "hits harder", "sight": "hits more", "belt": "fires longer", "headgun": "shoots ahead"}}
