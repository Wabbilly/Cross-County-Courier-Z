class_name Debris
extends Node3D
# A part that has been torn off the car: it flies free, tumbles, bounces and settles flat.
# In a run the road carries it away behind the car (drift = how fast the world is moving past).

var vel := Vector3.ZERO
var spin := Vector3.ZERO
var drift := 0.0
var age := 0.0
var landed := 0.0
var life := 12.0

func _process(dt: float) -> void:
    life -= dt
    age += dt
    position.z += drift * (1.0 - exp(-age * 1.6)) * dt      # it leaves at the car's speed, then the air takes it
    if landed < 1.0:
        vel.y -= 9.8 * dt
        position += vel * dt
        if spin.length() > 0.01:
            rotate(spin.normalized(), spin.length() * dt)
        if position.y < 0.12:
            position.y = 0.12
            if vel.y < 0.0:
                vel.y *= -0.28
            vel.x *= 0.55
            vel.z *= 0.55
            spin *= 0.5
            if vel.length() < 0.6:
                landed += dt * 1.5
    if life <= 0.0 or position.z > 60.0:
        queue_free()
