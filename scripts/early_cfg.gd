class_name EarlyCfg
extends RefCounted
# Tuning for the first hours (Game.CFG.early; note N49). What reads it: scripts/early.gd, Game.refresh_board, Game.finish_run and Depot.

const DATA := {
    # Short jobs: every board has at least so many loads that any car can finish in one drive: on one tank, without a trailer, into no tougher country than the
    # depot's own. By the danger tier of the depot. miles: how far at most; where nothing lies that near, as far as the tank goes. pay: times the normal pay.
    # swing: luck on top. The long haul still pays the most on the board (CFG.jobs.lead).
    "short": {"jobs": [3, 2, 2, 2], "miles": 350.0, "pay": 1.2, "swing": [0.95, 1.2]},
    # Until so many upgrades are owned, the load that is picked when Jobs opens is the best paid one of those. After that it goes by pay, as it always did.
    "lead_until": 5,
    # Part pay: up to this share of a load's pay comes on the way, by how much closer each depot is to its drop than where it was taken on. The rest is paid there.
    "part_pay": 0.4,
    # The upgrade named after a run leaves this much in hand after Service, for the next stop.
    "keep": 150.0}
