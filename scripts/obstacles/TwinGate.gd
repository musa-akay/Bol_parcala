class_name TwinGate
extends ObstacleBase
## İki dar kapılı diken duvarı. 100 kütlelik damla sığmaz; bölünmek gerekir.
## (50 kütlelik parça sığar, böylece tek parça kalan oyuncu da geçebilir.)

const GAP := 112.0
const GAP_AT := 0.27   ## Kapı merkezleri: genişliğin %27 ve %73'ü

const GATE_COLOR := Color(0.35, 1.0, 0.75)


func build(width: float) -> void:
	var left := width * GAP_AT
	var right := width * (1.0 - GAP_AT)
	safe_xs = [left, right]
	add_solid(-40.0, left - GAP * 0.5)
	add_solid(left + GAP * 0.5, right - GAP * 0.5)
	add_solid(right + GAP * 0.5, width + 40.0)


func is_too_wide(hit_radius: float, _mass: float = 0.0) -> bool:
	return hit_radius * 2.0 >= GAP


func _draw() -> void:
	super()
	# Geçilebilir kapıları yeşil dikmelerle belirt.
	for x in safe_xs:
		for side in [-0.5, 0.5]:
			var edge: float = x + GAP * side
			draw_line(Vector2(edge, -thickness * 0.5 - SPIKE), Vector2(edge, thickness * 0.5 + SPIKE),
				GATE_COLOR, 4.0, true)
