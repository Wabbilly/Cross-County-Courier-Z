class_name CarSize
extends RefCounted
# How big the car is on the road (note N58). Everything that a run measures against it goes by this: half its width, half its length and what follows from the two. They are in the car's
# file ("size"), with the few things that do not follow. Metres from the middle of the car; along the road the front is minus, as everywhere in a run.
# The numbers in CFG that say how far from the car's middle something keeps or reaches (the raiders' gap and contact, a pickup's reach) are for a car as wide as the first one: add extra.

const FIRST_WIDE := 1.0

var wide := 1.0              # half its width
var long := 2.9              # half its length, bumper to bumper
var solid := 2.6             # half its length for something hard: a bumper gives way that much before it is felt
var extra := 0.0             # how much further out (+) or in (-) its side is than the first car's
var aside := 1.2             # where one stands who is about to grab its side
var hang := 1.22             # and where he hangs then
var ram := -2.1              # what came from further ahead than this goes under the bumper; the rest gets hold of the side
var hold := [-2.2, 2.4]      # the stretch of its side one can hang on to
var sides: Array             # along that side: where the front fender ends, the front door, the rear door
var ball := 3.12             # its tow ball, behind the middle
var out := 0.84              # its tires: how far from the middle, and where the front and the rear ones stand
var front := -1.5
var rear := 1.45

func _init(car: Dictionary) -> void:
    var S: Dictionary = car.size
    wide = S.wide
    long = S.long
    solid = long - 0.3
    extra = wide - FIRST_WIDE
    aside = wide + 0.2
    hang = wide + 0.22
    ram = 0.8 - long
    hold = [0.7 - long, long - 0.5]
    sides = S.sides
    ball = S.ball
    out = S.tires[0]
    front = S.tires[1]
    rear = S.tires[2]

# The spot on its nose nearest to something x across the road, this high: where sparks fly when it is hit head on.
func nose(car_x: float, x: float, high: float) -> Vector3: return Vector3(clampf(x, car_x - wide + 0.2, car_x + wide - 0.2), high, 0.2 - solid)

# Which stretch of its side something along there touches (a source in CFG.damage).
func side_source(along: float) -> String:
    if along < float(sides[0]): return "side_front"
    if along < float(sides[1]): return "side_mid_front"
    if along < float(sides[2]): return "side_mid_rear"
    return "side_rear"
