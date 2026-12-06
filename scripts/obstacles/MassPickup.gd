class_name MassPickup
extends Node2D
## Toplanınca kaybedilen kütleyi geri veren küçük damlacık.

const RADIUS := 20.0
const VALUE := 25.0
const TONE := Color(0.45, 1.0, 0.65)

var _age := 0.0


func touches(center: Vector2, radius: float) -> bool:
	return position.distance_to(center) < radius + RADIUS


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + 0.12 * sin(_age * 7.0)
	draw_circle(Vector2.ZERO, RADIUS * 1.7 * pulse, Color(TONE, 0.14))
	draw_circle(Vector2.ZERO, RADIUS * pulse, Color(TONE, 0.85))
	draw_circle(Vector2(-6, -7), 5.0, Color(1, 1, 1, 0.9))
