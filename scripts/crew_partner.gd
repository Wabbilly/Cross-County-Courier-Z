class_name CrewPartner
extends CrewRig
# The people in a car whose partner stands in it with a rifle in his hands: a gun of the kind "partner" (the convertible).
# The driver is the one every car has (CrewRig). It is an open car, so his handgun needs no window wound down: it goes from his hip straight out over the door.
# His partner is not a gunner behind a mount: PartnerRig poses him, and scripts/run_partner.gd says what he does. Everything CrewRig does to a gunner in a seat goes to a stand-in nobody sees.

# what this car does not have, and CrewRig cannot do without: empty places, off the screen
const NOT_HERE := ["Gun_Pitch", "Gun_Yaw", "Seat_Gunner_Track", "Window_Crank_FL"]

var him := PartnerRig.new()
var his: Node3D                  # his figure: hidden while he is not in the car
var sways := 0.0                 # a hard turn throws him about, -1 to 1 (+ = to his own side), while he has nothing to shoot at
var busy := false                # he is shooting, or you are: then a turn does not make him let go of the rifle
var brace_on := false            # something big is about to hit: he gets down and holds on

func setup(car: CarRig, find: Callable) -> bool:
    var stand_in := {}
    for id in NOT_HERE:
        stand_in[id] = Node3D.new()
        stand_in[id].name = "No_" + id
        car.add_child(stand_in[id])
    var its_body: Node3D = find.call("Body")
    if its_body and not find.call("Boost_Button"):      # (where the driver's right hand punches the bottle on, on this dash)
        stand_in["Boost_Button"] = Node3D.new()
        stand_in["Boost_Button"].name = "Boost_Place"
        its_body.add_child(stand_in["Boost_Button"])
        stand_in["Boost_Button"].position = car.car.crew.driver.get("boost", Vector3(0.12, 0.8, -0.1))
    if not super(car, func(id): return stand_in[id] if stand_in.has(id) else find.call(id)): return false
    ok = him.setup(G, String(rig.car.id), find)
    his = find.call("Crew_Gunner")
    GN = _nobody()
    crew = [DR]
    return ok

func _nobody() -> Dictionary:
    var p := {"u0": Vector3.ZERO, "up0": Vector3.ZERO, "h0": Vector3.ZERO, "arms": [], "shades": null}
    for k in ["P", "U", "H"]:
        p[k] = Node3D.new()
        p[k].name = "Nobody_" + k
        rig.add_child(p[k])
    return p

# What is on the car says how low he can aim: what is fitted, what is torn off, and what it tows (0 nothing, 1 a low load on a flatbed, 2 something taller).
var towing := 0
var _seen := []
func wears() -> void:
    var now := [rig.look, Game.zone_torn("lid"), Game.zone_torn("hood"), towing]
    if not _seen.is_empty() and is_same(_seen[0], now[0]) and _seen[1] == now[1] and _seen[2] == now[2] and _seen[3] == now[3]: return
    _seen = now
    var look: Dictionary = rig.look
    him.wears({"gun": clampi(int(look.get("gun", 1)), 1, 4) - 1, "cage": int(look.get("roof", 0)), "win": int(look.get("win", 0)), "wing": 0 if now[1] else int(look.get("wing", 0)),
        "engine": 1 if now[2] else int(look.get("engine", 1)), "tow": towing, "stance": int(look.get("stance", 1))})

# ---------- his partner
func mg_shot(kick := 1.0) -> void:
    fired_v = 0.0
    flash_mg_t = 0.045
    him.shot(kick)
    if flash_mg:
        flash_mg.scale = Vector3.ONE * (0.75 + 0.25 * kick)
        flash_mg.rotation.x = randf() * TAU

func _gunner(dt: float) -> void:
    wears()
    if not his.visible: return him.park()
    him.gloves = has_gloves
    him.shades = has_shades
    him.sway = clampf(sways, -1.0, 1.0)
    him.hard = 0.0 if busy else (sways if absf(sways) > 0.05 else (0.06 if br > 0.3 or brace_on else 0.0))
    him.update(dt)
    torso(DR, 0.13 * him.hunch, -0.06 * sways, 0.0)      # he fires over the driver, who pulls his head in
    head(DR, 0.26 * him.hunch, 0.0, 0.0)
    flash_mg_t -= dt
    if flash_mg: flash_mg.visible = flash_mg_t > 0.0

func hit(side: float, front: bool, amount: float) -> void:
    super(side, front, amount)
    if hit_v <= 0.0: him.jolt(hit_sz, hit_m)

func gunner_gun(_at: Vector3) -> bool: return him.pistol_ready()      # (he turns to whoever it is by himself, scripts/run_partner.gd)
func mg_tip() -> Vector3: return body.global_transform * him.muzzle().origin
func head_at() -> Vector3: return to_body * (him._head.global_transform * Vector3(0.0, 0.1, 0.0)) if ok else Vector3.ZERO

# Out of rifle ammo the rifle hangs on his back and he has a handgun out (him.pistol). The model's handgun goes where his hand is.
func _solve(dt: float) -> void:
    var gun = guns.get("gunner")
    if gun:
        gun.node.visible = him.pistol_out()
        gun.arm = {"wrist": him.right_hand()[0], "hdw": him.right_hand()[1]} if gun.node.visible else null
        him.pistol_kick = float(gun.k)
    super(dt)

# ---------- the driver's handgun: no window in the way
func _dg_times() -> Array:      # (the first beat is his right hand sliding up the wheel to drive alone)
    var c: Dictionary = Game.CFG.crew.driver_gun
    var hip: float = 0.14 + float(c.to_holster)
    return [0.0, 0.12, 0.14, hip, hip + 0.14 + float(c.draw)]

func _driver_pose(it: Dictionary, k: int, th: float) -> Vector3: return super(it, 0 if k == 1 else k, th)
