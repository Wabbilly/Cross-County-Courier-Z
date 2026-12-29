extends RefCounted
# The trip test's checks of the wheel as a throttle (Billy, Dec 27): pushed forward the car goes a little faster than its engine cruises at, in the middle it
# cruises, pulled back it brakes.
#   -- --trip-test --only=push      or one of them:  --only=push_wheel  _speed  _road  _chase  _race  _boss

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["wheel", "speed", "road", "chase", "race", "boss"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        Input.action_release("ui_up")
        Input.action_release("ui_down")
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "push, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _drag(index: int, at: Vector2) -> void:      # a finger that moves, as the screen reports it
    var ev := InputEventScreenDrag.new()
    ev.index = index
    ev.position = at
    Input.parse_input_event(ev)

# ----- the thumb: forward, back, a middle you can rest in, and nothing left over when it lifts
func _wheel() -> String:
    var r: Node = await t._stage()
    var h: RunHud = r.hud_ctl
    var H: Dictionary = Game.CFG.hud
    var held := {"w": "wheel", "p0": h._c_wheel(), "p": h._c_wheel()}
    h.press("wheel", true)
    for px in [-300.0, -float(H.push_reach), -40.0, -float(H.wheel_rest), -4.0, 0.0, 4.0, float(H.wheel_rest), 40.0, float(H.brake_pull), 300.0]:
        h.drag(held, Vector2(0, px))
        if absf(px) <= maxf(6.0, float(H.wheel_rest)) and (r.push != 0.0 or r.brake != 0.0): return "a thumb %d px off is not in the middle any more (push %.2f, brake %.2f)" % [int(px), r.push, r.brake]
        if px <= -float(H.push_reach) and r.push < 0.999: return "the wheel all the way forward is only %.2f" % r.push
        if px >= float(H.brake_pull) and r.brake < 0.999: return "the wheel all the way back brakes only %.2f" % r.brake
        if px == -40.0 and (r.push < 0.3 or r.push > 0.7): return "half way forward is %.2f" % r.push
        if r.push > 0.0 and r.brake > 0.0: return "the wheel goes forward and back at once"
    h.press("wheel", false)
    if r.push != 0.0 or r.brake != 0.0: return "the wheel does not go back to the middle when the thumb lifts"
    # real fingers: one pushes and steers, the other holds FIRE
    var xf: Transform2D = t.get_viewport().get_final_transform()
    var x0: float = r.car_tx
    t._touch(0, xf * h._c_wheel(), true)
    t._touch(1, xf * h._c_fire(), true)
    await t._frames(2)
    _drag(0, xf * (h._c_wheel() + Vector2(24, -float(H.push_reach) - 5.0)))
    await t._frames(8)
    if r.push < 0.99 or r.car_tx <= x0 or not r.fire_held: return "one thumb cannot push and steer while the other fires (push %.2f)" % r.push
    if h.wheel_lean > -0.9: return "the wheel on the dash does not move forward (%.2f)" % h.wheel_lean
    # the pause menu, and the other seat, let go of it
    r._pause()
    if r.push != 0.0: return "the throttle stays open behind the pause menu"
    r._resume()
    await t._frames(2)
    t._touch(1, xf * h._c_fire(), false)
    t._touch(0, xf * h._c_wheel(), false)
    await t._frames(2)
    h.press("wheel", true)
    h.drag(held, Vector2(0, -300))
    h.tap("swap")
    if r.push != 0.0 or r.pushing() != 0.0: return "the throttle stays open after changing seats"
    h.tap("swap")
    # the keys on a computer
    Input.action_press("ui_up")
    if r.pushing() < 1.0 or r._keys().y != -1.0: return "the up key does not push the wheel forward"
    Input.action_press("ui_down")
    if r.pushing() != 0.0: return "up and down together are not the middle"
    Input.action_release("ui_up")
    if r._keys().y != 1.0 or r.pushing() != 0.0: return "the down key does not brake any more"
    Input.action_release("ui_down")
    print("TRIP wheel: %d px either way is the middle, %d px forward is flat out, %d px back is full brake; it springs back, and the up key does the same" % [int(H.wheel_rest), int(H.push_reach), int(H.brake_pull)])
    return ""

# ----- the speed: the middle is what the engine cruises at, forward is a little more, on every engine and on top of nitrous
func _speed() -> String:
    var C: Dictionary = Game.CFG.run
    var said := []
    for tier in range(Game.CFG.slots.engine.parts.size()):
        for i in range(1, tier + 1): Game.buy_part("engine", i)
        Game.fit_part("engine", tier)
        Game.buy_part("boost", 1)
        Game.fit_part("boost", 1)
        var r: Node = await t._stage()
        var top := Game.top_speed()
        await t._frames(30)
        if absf(r.speed - top) > 0.002: return "with the wheel in the middle the car does %.3f, its engine cruises at %.3f" % [r.speed, top]
        var fov: float = r.cam.fov
        r.push = 0.5
        await t._frames(45)
        if absf(r.speed - top * (1.0 + float(C.push_power) * 0.5)) > 0.002: return "half way forward it does %.3f of %.3f" % [r.speed, top]
        r.push = 0.0
        await t._frames(30)
        r.push = 1.0
        var secs := 0.0
        while r.speed < top * Game.flat_out() - 0.002 and secs < 5.0:
            await t._frames(1)
            secs += 1.0 / 30.0
        if secs > float(C.push_secs) + 0.4: return "it takes %.1f s to get flat out" % secs
        await t._frames(45)
        if absf(r.speed - top * Game.flat_out()) > 0.002: return "flat out it does %.3f, not %.3f" % [r.speed, top * Game.flat_out()]
        if r.cam.fov <= fov: return "the view does not open up at speed"
        said.append("%d and %d" % [int(top * 67.1), int(r.speed * 67.1)])
        # nitrous goes on top, and still gives its whole kick
        r.boost_cool = 0.0
        r._boost()
        await t._frames(50)
        var want: float = top * (Game.flat_out() + float(Game.part("boost").power))
        if r.boost_t <= 0.0 or absf(r.speed - want) > 0.01: return "flat out on nitrous it does %.3f, not %.3f" % [r.speed, want]
        r.boost_t = 0.0
        # something hanging on still slows it, and the brake still wins
        var z: Dictionary = t._put(r, false, "L", r.car_x - 1.3, 0.0)
        r._grab(z, Game.CFG.small, -1.0)
        z.grip = 1e9
        await t._frames(40)
        if absf(r.speed - top * Game.flat_out() * (1.0 - float(C.grab_drag.small))) > 0.004: return "with one hanging on it does %.3f flat out" % r.speed
        r.zs.clear()
        r.push = 0.0
        r.brake = 1.0
        await t._frames(45)
        if absf(r.speed - top * float(C.brake_min)) > 0.002: return "pulled back from flat out it does %.3f" % r.speed
        r.brake = 0.0
        await t._frames(80)
        r.push = 1.0
        await t._frames(40)
        r.push = 0.0
        secs = 0.0
        while r.speed > top + 0.002 and secs < 5.0:
            await t._frames(1)
            secs += 1.0 / 30.0
        if secs > float(C.push_ease) + 0.3: return "it takes %.1f s to ease off" % secs
        # on the gun the crew cruises, whatever the keys say
        r._swap_seat()
        r.push = 1.0
        Input.action_press("ui_up")
        await t._frames(30)
        Input.action_release("ui_up")
        if absf(r.speed - top) > 0.002: return "from the gunner's seat the car does %.3f of %.3f" % [r.speed, top]
    print("TRIP push: cruising and flat out, mph on the dial: %s; nitrous on top, zombies still slow it, the brake still wins" % ", ".join(said))
    return ""

# ----- a trip holds as many zombies and pickups however fast it is driven: their clocks run as much quicker
func _road() -> String:
    var per := []
    var was: bool = Game.CFG.director.on
    Game.CFG.director.on = false      # (it would bring some of them forward)
    for push in [0.0, 1.0]:
        var r: Node = await t._stage()
        r.calm = false
        for i in range(60):
            r.push = push
            r.spawn_small = 1e6
            r.spawn_big = 1e6
            await t._frames(1)
        for k in r.pickups.timers: r.pickups.timers[k] = 1e6
        r.spawn_small = 1e6
        r.spawn_big = 1e6
        var from: float = r.prog
        await t._frames(90)
        var miles: float = r.prog - from
        per.append([(1e6 - r.spawn_small) / miles, (1e6 - r.spawn_big) / miles, (1e6 - float(r.pickups.timers.gas)) / miles])
    Game.CFG.director.on = was
    for i in range(3):
        if per[0][i] <= 0.0 or absf(per[1][i] / per[0][i] - 1.0) > 0.03: return "flat out a mile holds %.2f times as many %s" % [per[1][i] / per[0][i], ["small zombies", "big zombies", "pickups"][i]]
    print("TRIP road and the wheel: a mile holds as many zombies and pickups flat out as cruising")
    return ""

# ----- whoever is after the car floors it as well: pushing alone shakes nobody off, nitrous still loses the rammer
func _chase() -> String:
    var said := []
    Game.state.at = "FLG"      # a long road: from Santa Fe it is so short that they break off before the depot, which is not being outrun
    for slot in ["gun", "ammo", "sight", "belt", "headgun"]: Game.fit_part(slot, 0)
    for tier in [0, 3]:
        for i in range(1, tier + 1): Game.buy_part("engine", i)
        Game.fit_part("engine", tier)
        for kind in ["technical", "flatbed", "bike"]:
            var got: Array = await t._raider_ready(kind)
            var r: Node = got[0]
            var e: Raider = got[1]
            if e == null: return "no %s turned up" % kind
            for n in r.raiders.cars: n.tg.hp = 1e6
            var far := 0.0
            for i in range(240):
                Game.state.health = Game.max_health()
                r.push = 1.0
                r.car_tx = 1.85
                await t._frames(1)
                if e.gone: break
                if i > 90: far = maxf(far, absf(e.z))
            if not e.gone and far > 26.0: return "pushing the wheel leaves the %s %.0f m behind (engine %d)" % [kind, far, tier + 1]
            if kind != "bike": said.append("%s %.0f m" % [kind, far])
        # the rammer between two moves, where it can only go as fast as it can drive. A strong engine loses it once it is no longer fresh, as it always did, so
        # then only the stock car is held to it
        for tired in ([false, true] if tier == 0 else [false]):
            var r: Node = await t._stage()
            r.raiders.test_dir = "rear"
            r.raiders.force("rammer")
            await t._frames(2)
            var e: RaiderRammer = r.raiders.first()
            for i in range(900):
                Game.state.health = Game.max_health()
                r.car_tx = 1.85
                await t._frames(1)
                if e.seen_t > 4.5 and e.st == "station" and r.speed > Game.top_speed() * 0.98: break
            for i in range(30 * 14):
                Game.state.health = Game.max_health()
                e.at = 9.0
                e.t = float(e.c.fresh) + 5.0 if tired else 6.0
                r.push = 1.0
                r.car_tx = 1.85
                await t._frames(1)
                if e.gone and tired and float(Game.car().share.speed) > 1.0: break      # (a car faster than the first one may)
                if e.gone: return "pushing the wheel alone outruns the %s rammer (engine %d)" % ["tired" if tired else "fresh", tier + 1]
            if tier > 0: continue
            Game.buy_part("boost", 1)
            Game.fit_part("boost", 1)
            r.boost_cool = 0.0
            r._boost()
            for i in range(300):
                Game.state.health = Game.max_health()
                r.push = 1.0
                r.car_tx = 1.85
                await t._frames(1)
                if e.gone: break
            if not e.gone: return "flat out, nitrous does not shake the %s rammer off (%.0f m back)" % ["tired" if tired else "fresh", e.z]
    print("TRIP chase: flat out they stay with the car (%s at most), the rammer too, until the nitrous" % ", ".join(said))
    return ""

# ----- the street race: cruising is told to floor it and loses by more than flat out does; on the gun the crew floors it
func _race() -> String:
    var fight = load("res://scripts/trip_test_fight.gd").new(t)
    Game.state.at = "FLG"      # (on a short road the depot ends the race early, and cruising loses it by next to nothing)
    Game.fit_part("boost", 0)
    var flat: Array = await fight._drive_race("hold")
    var slow: Array = await fight._drive_race("cruise")
    if flat[1] < -900.0 or slow[1] < -900.0: return "a race never ended"
    if flat[0] or slow[0]: return "holding the lane wins a race (flat out %s, cruising %s)" % [str(flat), str(slow)]
    if slow[1] > flat[1] - 15.0: return "cruising loses the race by %.0f m, flat out by %.0f" % [-slow[1], -flat[1]]
    var said := []
    for push in [0.0, 1.0]:
        var r: Node = await t._stage()
        r.race.at_miles = r.prog
        r.race.stake = 10.0
        await t._frames(20)
        r.race.accept()
        var told := false
        for i in range(260):
            r.push = push
            await t._frames(1)
            told = told or r.hud.msg.text.contains("FLOOR IT")
            if r.race.state == "leaving": break
        said.append(told)
        if push > 0.0:      # the other seat, in the middle of it
            r._swap_seat()
            await t._frames(40)
            if r.race.state != "racing" or r.throttle < 0.99: return "with you on the gun the crew does not floor it in a race (%s, %.2f)" % [r.race.state, r.throttle]
    if said != [true, false]: return "the run says to floor it when cruising: %s, when flat out: %s" % said
    print("TRIP race and the wheel: cruising loses by %.0f m, flat out in one lane by %.0f; the run says to floor it, and the crew does" % [-slow[1], -flat[1]])
    return ""

# ----- the fastest car there is, flat out for as long as a boss lasts, does not run out of road
func _boss() -> String:
    var region := ""
    for id in Game.regions.guarded():
        if region == "" or int(Game.regions.by_id[id].tier) > int(Game.regions.by_id[region].tier): region = id
    for slot in Game.slots():
        for i in range(1, Game.CFG.slots[slot].parts.size()): Game.buy_part(slot, i)
        Game.fit_part(slot, Game.CFG.slots[slot].parts.size() - 1)
    Game.state.extras_on = ["sidepipes"]
    Game.pending_run = BossBot.stage(region)
    if Game.pending_run.is_empty(): return "no way to a boss"
    var trip := RunBoss.widen(Game.pending_run)
    var g: Dictionary = trip.gate
    var most: float = Game.CFG.boss.patience[int(Game.regions.by_id[region].tier) - 1]
    var B: Dictionary = Game.part("boost")
    var nitrous: float = float(B.power) * float(B.seconds) / (float(B.seconds) + float(B.cooldown))      # every time it is ready
    var far: float = float(Game.CFG.world_speed) * Game.top_speed() * (Game.flat_out() + nitrous) * most
    var road: float = float(g.pad1) * float(trip.mpm) - float(g.fight)
    if road - far < 500.0: return "flat out for %d s the fastest car goes %d m, the road for the fight is %d m" % [int(most), int(far), int(road)]
    print("TRIP boss road: %d m for the fight; the fastest car flat out goes %d in the %d s he lasts" % [int(road), int(far), int(most)])
    return ""
