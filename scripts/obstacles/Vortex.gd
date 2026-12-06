class_name Vortex
extends ObstacleBase
## Damlayı döndürerek içine çeken girdap. Yalnızca ortadaki çekirdek öldürür.

const CORE := 44.0
const REACH := 270.0
const PULL := 100.0      ## Merkeze çekim (px sapma)
const SWIRL := 60.0      ## Teğet yönde sürükleme (px sapma)
const AT := 0.30         ## Merkez: solda %30, sağda %70
const TONE := Color(0.65, 0.35, 1.0)

var on_left := true
var core := Vector2.ZERO
var _time := 0.0


func build(width: float) -> void:
	thickness = CORE * 2.0
	core = Vector2(width * (AT if on_left else 1.0 - AT), 0.0)
	safe_xs = [width * (0.76 if on_left else 0.24)]


func hits(center: Vector2, radius: float) -> bool:
	return center.distance_to(position + core) < radius + CORE


func clearance(center: Vector2, radius: float) -> float:
	return center.distance_to(position + core) - radius - CORE


func pull(center: Vector2) -> Vector2:
	var toward := position + core - center
	var distance := toward.length()
	if distance >= REACH or distance < 0.001:
		return Vector2.ZERO
	var inward := toward / distance
	var spin := 1.0 if on_left else -1.0
	return (inward * PULL + inward.orthogonal() * SWIRL * spin) * (1.0 - distance / REACH)


func advance(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var spin := 1.0 if on_left else -1.0
	draw_circle(core, REACH, Color(TONE, 0.06))
	for i in 5:
		for ring in [0.35, 0.6, 0.85]:
			var start: float = _time * 2.4 * spin + i * TAU / 5.0 + ring * 3.0 * spin
			draw_arc(core, REACH * ring, start, start + 0.7, 16,
				Color(TONE, 0.55 * (1.0 - ring) + 0.1), 5.0, true)
	draw_circle(core, CORE + 10.0, Color(EDGE, 0.25))
	draw_circle(core, CORE, BODY)
	draw_arc(core, CORE, 0.0, TAU, 48, EDGE, 4.0, true)
