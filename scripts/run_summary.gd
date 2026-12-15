class_name RunSummary
extends ColorRect
# What the player sees when a run is over: arrived, wrecked or out of gas. run.gd adds it and calls open(), which also
# settles the run (pay, tow, damage, save) through Game.finish_run.

func open(run: Node3D) -> void:
    var over: String = run.over
    Sfx.stop_engine()
    run.race._hide_banner()
    var sum: Dictionary = Game.finish_run(over, {"driven": minf(run.prog, run.miles), "kills": run.kills, "lost": run.lost, "events": run.events, "cash0": run.cash0})
    Store.run_ended(sum)
    if over == "arrive" and not sum.delivered.is_empty():
        Sfx.play("cash")
    color = Color(0, 0, 0, 0.62)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var p := UI.panel(UI.PAN, 16, 16)
    p.custom_minimum_size = Vector2(330, 0)
    center.add_child(p)
    var v := UI.vbox(8)
    p.add_child(v)
    var town: String = Game.towns[sum.at].name
    v.add_child(UI.label("Arrived in %s" % town if over == "arrive" else ("Wrecked" if over == "wreck" else "Out of gas"), 24, UI.GOOD if over == "arrive" else UI.BAD))
    v.add_child(UI.label("%d of %d mi · %s to %s" % [int(sum.driven), int(sum.miles), UI.day(sum.day0), UI.day(Game.state.day)], 13, UI.MUT))
    if over == "wreck":
        v.add_child(UI.label("Towed to %s. Cargo is lost. Tow fee %s." % [town, UI.money(Game.CFG.tow_fee)], 14))
    elif over == "gas":
        v.add_child(UI.label("Towed back to %s. Your cargo is still on board. Tow fee %s." % [town, UI.money(Game.CFG.tow_fee)], 14))
    if float(run.run.get("gas_paid", 0.0)) > 0.5:
        v.add_child(UI.label("Gas bought before leaving: %s" % UI.money(float(run.run.gas_paid)), 13, UI.MUT))
    for e in sum.events:
        v.add_child(UI.label(e, 14, UI.WARN))
    if float(run.taken.gas) > 0.05 or float(run.taken.ammo) > 0.5:
        v.add_child(UI.label("Picked up on the road: %.1f gal of gas, %d rounds" % [float(run.taken.gas), int(run.taken.ammo)], 13, UI.MUT))
    var body: Array = Game.damage_report()
    if not body.is_empty():
        v.add_child(UI.label("Body: " + "; ".join(body) + ".", 13, UI.MUT))
    for e in sum.earned:
        v.add_child(UI.label("New livery earned: %s. Fit it in the garage." % e, 15, UI.GOOD))
    for d in sum.delivered:
        v.add_child(UI.label("%s delivered: +%s%s" % [d.name, UI.money(d.net), "" if d.late <= 0.0 else " (%d day late)" % int(d.late)], 15, UI.GOOD))
    for l in sum.lost:
        v.add_child(UI.label("%s: %s" % [l.name, l.why], 14, UI.BAD))
    if over == "arrive" and sum.delivered.is_empty() and sum.lost.is_empty():
        v.add_child(UI.label("Nothing was due here.", 14, UI.MUT))
    var net: float = float(Game.state.cash) - float(sum.cash0)
    v.add_child(UI.label("Cash %s (%s%s) · zombies put down %d" % [UI.money(Game.state.cash), "+" if net >= 0.0 else "", UI.money(net), run.kills], 14))
    var b := UI.button("Continue in %s" % town, true, 18)
    b.custom_minimum_size = Vector2(0, 54)
    b.pressed.connect(func(): run.get_parent().go("garage"))
    v.add_child(b)
