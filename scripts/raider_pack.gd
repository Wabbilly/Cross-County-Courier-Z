class_name RaiderPack
extends RefCounted
# A pack of 1 to 5 raider bikes: one event, one plan. The pack decides who rides where and what they try; each bike (raider_bike.gd) does
# the riding. It changes its mind every few seconds, so a fight never runs the same way twice. Numbers: CFG.raiders.pack.
#   harass    riders pace both sides and take turns: bat, fire bottle, or a burst from a machine pistol
#   pincer    the pack splits and strikes from both sides at the same moment (a lone bike swaps sides instead)
#   ahead     one gets in front and drops caltrops or oil, or throws a bottle back; the rest keep pace
#   leap      one tailgates and its pillion jumps onto the car
#   hit_run   they drop back and come past one by one, strike and peel off; some turn round ahead and come back head-on

var ev: RunRaiders
var run: Node
var C: Dictionary
var bikes: Array[RaiderBike] = []
var size := 1
var t := 0.0
var tactic := "harass"
var since := 0.0
var lasts := 8.0
var last := ""
var next := 1.5                # seconds until somebody strikes
var done := 0                  # what this tactic set out to do has been done this many times
var turn := 0
var used := {}                 # tactics tried so far (tests)
var leaving := false

func setup(owner: RunRaiders, count: int, opts: Dictionary) -> void:
    ev = owner
    run = owner.run
    C = owner.C.pack
    size = clampi(count, 1, 5)
    var miles: float = float(Game.state.stats.miles)
    var smg: float = owner._tier(C.smg_share, run.prog) if miles >= float(owner.C.kinds.bike_smg.from_miles) else 0.0
    for i in range(size):
        var kind: String = opts.get("kinds", [])[i] if opts.has("kinds") else ("bike_smg" if randf() < smg else "bike")
        var o := opts.duplicate()
        o.quiet = i > 0 or bool(opts.get("quiet", false))
        o.pack = self
        o.side = float(opts.get("side", -1.0 if randf() < float(C.left) else 1.0))
        if size > 1 and i == size - 1 and bikes.all(func(b): return b.side == o.side): o.side = -o.side      # never all on one side
        if opts.has("z"): o.z = float(opts.z) + i * 3.0
        o.late = i
        var b: RaiderBike = owner._add(kind, o)
        if size > 1: b.bounty = maxf(5.0, roundf(b.bounty * float(C.bounty) / 5.0) * 5.0)
        bikes.append(b)
    _rows()
    next = float(C.first)
    lasts = randf_range(float(C.lasts[0]), float(C.lasts[1]))
    last = "harass"
    used.harass = true
    if not opts.get("quiet", false):
        run._say("RAIDER BIKE · %s" % _side_name(bikes[0].side) if size == 1 else "%d RAIDER BIKES" % size, 2.4)
        for b in bikes: ev.warn.show_side("L" if b.side < 0.0 else "R", 2.2)

func _side_name(s: float) -> String: return run.guns.side_name(s)

func tick(dt: float, _v: float) -> void:
    t += dt
    since += dt
    bikes = bikes.filter(func(b): return not b.gone)
    if bikes.is_empty(): return
    next -= dt
    if t > float(C.stay) + size * float(C.stay_each) and not leaving:
        leaving = true
        var only := bikes.size() == 1
        for b in bikes.duplicate(): b.leave(("Outlasted a raider bike" if only else "The bikes broke off") if b == bikes[0] else "")
        return
    var free := ready_bikes()
    if since > lasts and not free.is_empty() and free.size() == bikes.filter(func(b): return not b.fury).size(): _change(free)
    _rows()
    _apart(dt)
    match tactic:
        "harass": _harass(free)
        "pincer": _pincer(free)
        "ahead": _special(free, func(b): return b.can_drop(), func(b): b.ride_ahead(), 2 if size >= 4 else 1)
        "leap": _special(free, func(b): return b.can_leap(), func(b): b.tailgate(), 1)
        "hit_run": _hit_run(free)

# Two bikes about to touch lean away from each other, whatever they are doing.
func _apart(dt: float) -> void:
    var R: Array = C.room
    for i in range(bikes.size()):
        for j in range(i + 1, bikes.size()):
            var a := bikes[i]
            var b := bikes[j]
            var dx: float = a.x - b.x
            var dz: float = a.z - b.z
            if absf(dx) > float(R[0]) or absf(dz) > float(R[1]) or a.own < 0.0 or b.own < 0.0: continue
            var k := (1.0 - absf(dx) / float(R[0])) * float(R[2]) * dt
            var held := 1.0
            var out := signf(dx) if absf(dx) > 0.05 else (1.0 if i % 2 == 0 else -1.0)
            if a.side != b.side: out = signf(a.side - b.side)      # they are changing places: each toward his own side, or they would block each other for good
            for pair in [[a, out], [b, -out]]:      # the car is as solid as ever: whoever has it on that side stays put. So does who has a rail or a wreck there
                var to: float = pair[0].x + pair[1] * k
                if absf(to) > absf(pair[0].x) and absf(pair[0].squeezed(to)) < absf(to):
                    held = float(R[3])
                    continue
                if absf(to - run.car_x) > float(pair[0].c.contact) + 0.1 or absf(pair[0].z) > run.size.solid + 1.5: pair[0].x = to
            var back := (1.0 - absf(dz) / float(R[1])) * float(R[2]) * dt * held * (1.0 if dz > 0.0 else -1.0)
            a.z += back
            b.z -= back

# Bikes with nothing on their hands.
func ready_bikes() -> Array:
    return bikes.filter(func(b): return b.st == "pace")

# ---------- who rides where. Every side has three places: beside the car, further out and back, and close behind that.
func _rows() -> void:
    var rows := {-1.0: 0, 1.0: 0}
    for b in bikes:      # a rider who is kicking the car has the place beside it
        if b.fury and b.st in ["return", "rest", "cut"]: rows[b.side] += 1
    var all := bikes.filter(func(b): return not b.fury)
    all.sort_custom(func(a, b): return a.row < b.row if a.row != b.row else a.number < b.number)
    for b in all:
        var k: int = rows[b.side]
        rows[b.side] += 1
        b.row = mini(k, 2)

func _swap_rows(b: RaiderBike) -> void:      # the next one on that side moves up after a strike
    for o in bikes:
        if o != b and o.side == b.side and not o.fury: o.row = maxi(0, o.row - 1)
    b.row = 2

# ---------- what they try
func _change(free: Array) -> void:
    var W: Dictionary = C.tactics
    var can := {}
    var total := 0.0
    for k in W:
        if k == tactic or float(W[k]) <= 0.0: continue
        if k == "ahead" and not free.any(func(b): return b.can_drop()): continue
        if k == "leap" and not free.any(func(b): return b.can_leap()): continue
        can[k] = float(W[k]) * (0.4 if k == last else 1.0)
        total += can[k]
    if can.is_empty(): return
    var roll := randf() * total
    for k in can:
        roll -= can[k]
        if roll <= 0.0:
            begin(k)
            return

func begin(k: String) -> void:
    last = tactic
    tactic = k
    used[k] = true
    since = 0.0
    done = 0
    turn = 0
    lasts = randf_range(float(C.lasts[0]), float(C.lasts[1]))
    next = float(C.pause)
    var free := ready_bikes()
    if run.mode == "gun" and not free.is_empty():      # with you on the gun there is always something to shoot at: half of them or more on your side
        var mine := bikes.filter(func(b): return b.side > 0.0).size()
        var others := free.filter(func(b): return b.side < 0.0)
        while mine * 2 < bikes.size() and not others.is_empty():
            others.pop_back().side = 1.0
            mine += 1
    elif bikes.size() > 2 and bikes.all(func(b): return b.side == bikes[0].side) and not free.is_empty(): free[0].side = -free[0].side      # they never all stay on one side
    match k:
        "pincer":
            if free.size() == 1: free[0].side = -free[0].side if run.mode != "gun" else 1.0
            else: _even_out(free)
            _telegraph(["L", "R"] if free.size() > 1 else [("L" if free[0].side < 0.0 else "R") if free.size() > 0 else "L"], "BIKES ON BOTH SIDES" if free.size() > 1 else "BIKE CHANGING SIDES")
        "hit_run":
            _even_out(free)
            _telegraph(["B"], "BIKES DROPPING BACK" if free.size() > 1 else "BIKE DROPPING BACK")
        "harass":
            if run.mode != "gun" and randf() < float(C.swap) and free.size() > 0: free.pick_random().side *= -1.0

# As many on one side as on the other, with as few bikes as possible changing sides.
func _even_out(free: Array) -> void:
    for i in range(free.size()):
        var left := free.filter(func(b): return b.side < 0.0)
        var right := free.filter(func(b): return b.side > 0.0)
        if absi(left.size() - right.size()) < 2: return
        var more := left if left.size() > right.size() else right
        more.sort_custom(func(a, b): return a.z > b.z)
        more[0].side = -more[0].side

func _telegraph(sides: Array, text := "") -> void:
    for s in sides: ev.warn.show_side(s, 2.0)
    if text != "": run._say(text, 1.8)
    if bikes.size() > 0: Sfx.play("bike_rev", 0.08, 0.6, 1.1, Vector3(bikes[0].x, 0.8, bikes[0].z))

func _every() -> float:      # a big pack strikes more often, but never all at once
    return float(C.every) / sqrt(float(maxi(1, bikes.size()))) * randf_range(0.8, 1.25)

func _harass(free: Array) -> void:
    if next > 0.0: return
    var close := free.filter(func(b): return b.row == 0 and b.in_place())
    if close.is_empty(): return
    var b: RaiderBike = close.pick_random()
    b.strike()
    _swap_rows(b)
    next = _every()

func _pincer(free: Array) -> void:
    if next > 0.0: return
    var left := free.filter(func(b): return b.side < 0.0 and b.row == 0 and b.in_place())
    var right := free.filter(func(b): return b.side > 0.0 and b.row == 0 and b.in_place())
    var both: bool = free.any(func(b): return b.side < 0.0) and free.any(func(b): return b.side > 0.0)
    if both and (left.is_empty() or right.is_empty()): return
    if left.is_empty() and right.is_empty(): return
    if both: _telegraph(["L", "R"], "BOTH SIDES AT ONCE")
    for b in left.slice(0, 1) + right.slice(0, 1):
        b.strike()
        _swap_rows(b)
    done += 1
    next = _every() * 1.5

# One or two bikes go off and do something; the others keep pace and now and then take a swing.
func _special(free: Array, can: Callable, send: Callable, most: int) -> void:
    if done < most and next <= 0.0:
        var fit := free.filter(can)
        if not fit.is_empty():
            fit.sort_custom(func(a, b): return a.row > b.row)
            send.call(fit[0])
            done += 1
            next = float(C.gap_between)
            return
        done = most
    elif done >= most and next <= 0.0: _harass(free.filter(func(b): return b.row == 0))

func _hit_run(free: Array) -> void:
    for b in free: b.waiting = true
    if next > 0.0: return
    var back := free.filter(func(b): return b.z > b.back_of_car() + 3.0)
    if back.is_empty(): return
    back.sort_custom(func(a, b): return a.z < b.z)
    var b: RaiderBike = back[0]
    b.side = -b.side if turn % 2 == 1 and back.size() == 1 else b.side
    turn += 1
    b.make_a_run()
    ev.warn.show_side("L" if b.side < 0.0 else "R", 1.2)
    next = float(C.run_gap) * randf_range(0.8, 1.3)
