class_name LaserGate
extends ObstacleBase
## Ekranı boydan boya kesen lazer. Üzerindeki açıklık sağa sola kayar;
## 100 kütlelik damla da sığar. Açıklığı takip etmek yeterlidir.

const GAP := 250.0
const SWING := 0.25      ## Açıklık merkezinin salınımı (genişliğin oranı)
const RATE := 1.5        ## Salınım hızı (rad/sn)
const BEAM := 18.0
const TONE := Color(1.0, 0.25, 0.75)

var phase := 0.0
var _width := 720.0


func build(width: float) -> void:
	_width = width
	thickness = BEAM
	_place()


func advance(delta: float) -> void:
	phase += delta * RATE
	_place()
	queue_redraw()


func _place() -> void:
	var middle := _width * 0.5 + minf(_width, 720.0) * SWING * sin(phase)
	safe_xs = [middle]
	solids.clear()
	add_solid(-40.0, middle - GAP * 0.5)
	add_solid(middle + GAP * 0.5, _width + 40.0)


func _draw() -> void:
	for solid in solids:
		draw_rect(solid.grow(9.0), Color(TONE, 0.16))
		draw_rect(solid, Color(TONE, 0.85))
		draw_rect(solid.grow(-6.0), Color.WHITE)
	for side in [-0.5, 0.5]:
		var x: float = safe_xs[0] + GAP * side
		draw_circle(Vector2(x, 0.0), 17.0, TONE)
		draw_circle(Vector2(x, 0.0), 7.0, Color.WHITE)
