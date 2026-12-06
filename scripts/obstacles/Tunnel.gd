class_name Tunnel
extends ObstacleBase
## Uzun dar koridor. 100 kütlelik damla sığar; yan yana iki 50'lik parça da sığar.

const LENGTH := 420.0
const WIDTH := 200.0
const CENTERS: Array[float] = [0.30, 0.50, 0.70]

var center_ratio := 0.5   ## Spawner build() öncesinde rastgele seçer


func build(width: float) -> void:
	thickness = LENGTH
	var middle := width * center_ratio
	safe_xs = [middle]
	add_solid(-40.0, middle - WIDTH * 0.5)
	add_solid(middle + WIDTH * 0.5, width + 40.0)


func _draw() -> void:
	for solid in solids:
		draw_rect(solid, BODY)
		draw_rect(solid, EDGE, false, 3.0)
	# Dikenler koridora bakan kenarlarda.
	var count := int(LENGTH / 28.0)
	var step := LENGTH / count
	for side in [-1.0, 1.0]:
		var x: float = safe_xs[0] + side * WIDTH * 0.5
		for i in count:
			var y := -LENGTH * 0.5 + step * i
			draw_colored_polygon(PackedVector2Array([
				Vector2(x, y), Vector2(x - side * SPIKE, y + step * 0.5),
				Vector2(x, y + step)]), EDGE)
