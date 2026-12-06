class_name MagnetSpikes
extends ObstacleBase
## Bir yanı dikenli sıra; diken ucundaki mıknatıs damlayı kendine çeker.
## Parmağı ters yöne sürükleyerek karşı konur.

const COVER := 0.40
const REACH := 330.0
const PULL := 120.0      ## Mıknatısın dibinde hedeften en fazla sapma (px)
const TONE := Color(0.45, 0.65, 1.0)

var from_left := true
var magnet := Vector2.ZERO   ## Düğüme göre
var _time := 0.0


func build(width: float) -> void:
	if from_left:
		add_solid(-40.0, width * COVER)
		magnet = Vector2(width * COVER, 0.0)
		safe_xs = [width * (1.0 + COVER) * 0.5]
	else:
		add_solid(width * (1.0 - COVER), width + 40.0)
		magnet = Vector2(width * (1.0 - COVER), 0.0)
		safe_xs = [width * (1.0 - COVER) * 0.5]


func pull(center: Vector2) -> Vector2:
	var toward := position + magnet - center
	var distance := toward.length()
	if distance >= REACH or distance < 0.001:
		return Vector2.ZERO
	return toward / distance * PULL * (1.0 - distance / REACH)


func advance(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# İçe doğru daralan halkalar çekim alanını gösterir.
	for i in 3:
		var t := fposmod(_time * 0.7 + i / 3.0, 1.0)
		draw_arc(magnet, REACH * (1.0 - t), 0.0, TAU, 64, Color(TONE, 0.35 * t), 3.0, true)
	super()
	draw_circle(magnet, 30.0, TONE)
	draw_circle(magnet, 12.0, Color.WHITE)
