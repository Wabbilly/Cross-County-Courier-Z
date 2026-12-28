class_name HintsCfg
extends RefCounted
# Every first-time hint (Game.CFG.hints; note N37): what it says, its sign, and how much driving a save must have behind it to count as knowing it
# already. The rules that show them are in scripts/hints.gd, the triggers of a run in scripts/run_hints.gd, those of the menus beside each menu.

const DATA := {
    "show": 5.0,                   # seconds a hint stays up during a run
    "read": 2.2,                   # after this long on screen it counts as seen
    "did": 1.0,                    # how long it stays once you have done what it says
    "gap": 1.6,                    # seconds between two hints
    "fade": 0.18,
    "size": [20, 30.0],            # letters and height of the card on the road
    "below": 5.0,                  # on the road it stands right under the gauges, and the messages this far below it
    # any danger that is up sends a hint away, but for these: it may stand beside a warning (by its sign) that is about the same thing
    "beside": {"rocket": ["warn", "barrier", "bike", "truck"], "raider": ["bike", "truck"], "gas": ["pump"], "ammo": ["shell"], "exit": ["pump", "exit"], "roadblock": ["barrier"], "mine": ["mine"], "trailer": ["trailer"]},
    "start": 1.0,                  # seconds into a run before the first one
    "tell": 6.0,                   # how long something that just happened may wait for its turn
    "turned": 0.5, "braked": 0.4, "pushed": 0.7, "fired": 0.5,      # seconds of steering, braking, going faster and firing that count as having got it
    "fire_from": [-75.0, -14.0],   # how far ahead a zombie on the road brings up the one about FIRE, metres
    "fire_by": 14.0,               # and without one it comes after this many seconds
    "tow_after": 8.0,              # seconds into the first run with a trailer
    "closed_from": 230.0,          # metres before a blocked exit
    "roadblock_ahead": 11.0,       # seconds before a roadblock
    "tuck": -4.0,                  # metres behind the roadster
    # on the road, the most pressing first. text = on a phone, keys = on a computer (where it differs).
    # miles: a save that has driven this far when hints arrive in it counts as knowing it already; -1 = never (it is new, or may well not have been seen)
    "road": [
        {"id": "grab", "icon": "hand", "text": "Swerve hard to shake it off", "miles": 1},
        {"id": "steer", "icon": "wheel", "text": "Drag the wheel to steer", "keys": "Steer: arrow keys, or drag the wheel", "miles": 1},
        {"id": "swap", "icon": "aim", "text": "Drag to aim, hold FIRE", "keys": "Drag to aim, hold FIRE or space", "miles": 1},
        {"id": "mine", "icon": "mine", "text": "Red ring: a mine lands there", "miles": -1},
        {"id": "rocket", "icon": "rocket", "text": "Yellow ring: a rocket lands there", "miles": -1},
        {"id": "roadblock", "icon": "barrier", "text": "Roadblock ahead: one lane is open", "miles": 600},
        {"id": "raider", "icon": "bike", "text": "Raiders: shoot them, ram the bikes", "miles": 300},
        {"id": "fire", "icon": "shell", "text": "Hold FIRE to shoot what is ahead", "keys": "Hold FIRE or space to shoot ahead", "miles": 1},
        {"id": "gas", "icon": "pump", "text": "Low gas: grab cans or take an exit", "miles": 1},
        {"id": "ammo", "icon": "shell", "text": "Low ammo: packs lie on the road", "miles": 1},
        {"id": "exit", "icon": "exit", "text": "Steer into the exit lane to stop here", "miles": 600},
        {"id": "sway", "icon": "trunk", "text": "Hard swerving hurts your load", "miles": 1},
        {"id": "bet", "icon": "flag", "text": "First to the banner wins the bet", "miles": 600},
        {"id": "tuck", "icon": "flag", "text": "Tuck in behind it, pass late", "miles": -1},
        {"id": "nitro", "icon": "bolt", "text": "Nitrous is sold under Engine", "miles": 600},
        {"id": "launcher", "icon": "rocket", "text": "Launchers are sold under Rockets", "miles": -1},
        {"id": "trailer", "icon": "trailer", "text": "A trailer turns slower, burns more gas", "miles": 600},
        {"id": "closed", "icon": "noexit", "text": "Blocked exit: just drive on", "miles": -1},
        {"id": "brake", "icon": "wheelback", "text": "Pull the wheel back to brake", "keys": "Brake: down key, or pull the wheel back", "miles": 1},
        {"id": "push", "icon": "wheelup", "text": "Push the wheel forward to go faster", "keys": "Faster: up key, or push the wheel forward", "miles": -1}],
    # in the menus: one line on top of the drawer. %d is filled in by Hints.text().
    # always: said once to everybody, also with the hints switched off, because it is about something the game does by itself
    "menu": [
        {"id": "auto", "icon": "bulb", "text": "Jobs are picked for you. Switch it off below", "miles": -1, "always": true},
        {"id": "job", "icon": "trunk", "text": "Pick a load, then drive it to its town", "miles": 1},
        {"id": "late", "icon": "clock", "text": "Each day late takes %d%% off the pay", "miles": 1},
        {"id": "brass", "icon": "star", "text": "Brass tag: a local load, it pays more", "miles": 600},
        {"id": "damaged", "icon": "trunk", "text": "Under %d%% a load pays less, at zero nothing", "miles": -1},
        {"id": "health", "icon": "heart", "text": "At zero health you lose the load", "miles": 1},
        {"id": "handgun", "icon": "shell", "text": "Out of rounds, only handguns are left", "miles": 1},
        {"id": "topup", "icon": "pump", "text": "Setting off also buys the gas you need", "miles": 1},
        {"id": "owe", "icon": "coin", "text": "Broke? You can still drive, on the tab", "miles": 600},
        {"id": "parts", "icon": "spanner", "text": "Parts stay yours and swap for free", "miles": 1},
        {"id": "pin", "icon": "pin", "text": "Pin a part to save up for it", "miles": -1},
        {"id": "exclusive", "icon": "star", "text": "Once yours, it fits at any depot", "miles": 600},
        {"id": "map", "icon": "flag", "text": "Tap any depot to drive there", "miles": 1},
        {"id": "towing", "icon": "trailer", "text": "A trailer shortens your range: drop it first", "miles": 600},
        {"id": "gate", "icon": "gate", "text": "Beat him once and the road stays open", "miles": -1}]}
