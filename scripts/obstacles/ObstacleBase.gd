class_name ObstacleBase
extends Node2D
## Aşağı akan bir engel sırasının temel sınıfı.
## Yeni engel eklemek için: bu sınıfı genişlet, build() içinde `solids` ve
## `safe_xs` doldur, ardından ObstacleSpawner.create() içine ekle.

const SPIKE := 13.0
const BODY := Color(0.36, 0.08, 0.14)
const EDGE := Color(1.0, 0.30, 0.36)

var thickness := 56.0
var solids: Array[Rect2] = []   ## Düğüme göre katı dikdörtgenler (çarpışma alanı)
var safe_xs: Array[float] = []  ## Geçiş boşluklarının merkez x değerleri
var passed := false
var closest := INF   ## Geçerken bir damlanın en çok yaklaştığı mesafe (px)


## Alt sınıflar ekran genişliğine göre doldurur.
func build(_width: float) -> void:
	pass


## true ise bu genişlikte bir damla hiçbir yoldan geçemez.
func is_too_wide(_hit_radius: float, _mass: float = 0.0) -> bool:
	return false


## Kırılabilir engeller için: bu temas engelin bir parçasını kırdıysa true döner.
func try_break(_center: Vector2, _radius: float, _mass: float) -> bool:
	return false


## Hareketli engeller için her fizik adımında çağrılır.
func advance(_delta: float) -> void:
	pass


## Bu konumdaki damlayı hedefinden saptıran çekim (px). Çoğu engelde yoktur.
func pull(_center: Vector2) -> Vector2:
	return Vector2.ZERO


func add_solid(from_x: float, to_x: float) -> void:
	solids.append(Rect2(from_x, -thickness * 0.5, to_x - from_x, thickness))


func hits(center: Vector2, radius: float) -> bool:
	var local := center - position
	for solid in solids:
		var nearest := local.clamp(solid.position, solid.end)
		if local.distance_squared_to(nearest) < radius * radius:
			return true
	return false


## Çarpışma yarıçapıyla en yakın tehlike arasındaki boşluk (kıl payı ölçümü).
func clearance(center: Vector2, radius: float) -> float:
	var best := INF
	for solid in solids:
		best = minf(best, rect_distance(center - position, solid))
	return best - radius


static func rect_distance(local: Vector2, rect: Rect2) -> float:
	return local.distance_to(local.clamp(rect.position, rect.end))


func top_edge() -> float:
	return position.y - thickness * 0.5


func _draw() -> void:
	for solid in solids:
		draw_rect(solid.grow(7.0), Color(EDGE, 0.10))
		draw_rect(solid, BODY)
		var count := maxi(1, int(solid.size.x / 24.0))
		var step := solid.size.x / count
		# Üst ve alt kenara diken dişleri
		for i in count:
			var x := solid.position.x + step * i
			for side in [-1.0, 1.0]:
				var base: float = solid.position.y if side < 0.0 else solid.end.y
				draw_colored_polygon(PackedVector2Array([
					Vector2(x, base),
					Vector2(x + step * 0.5, base + side * SPIKE),
					Vector2(x + step, base)]), EDGE)
		draw_rect(solid, EDGE, false, 3.0)
