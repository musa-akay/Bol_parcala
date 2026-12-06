class_name SplitSystem
extends Node
## Bir damlayı toplam kütleyi koruyarak ikiye böler.

signal split_performed(left: PlayerDrop, right: PlayerDrop)

const MIN_PIECE_MASS := 10.0
## Basılı tutarken büyük parçanın payı bu sırayla döner (gidip gelir).
const HOLD_SHARES: Array[float] = [0.6, 0.7, 0.8, 0.9, 0.8, 0.7]
const HOLD_STEP := 0.4   ## Her oranın ekranda kalma süresi (sn)

@export var separation_factor := 1.9    ## Parça merkezleri arası mesafe / (r1 + r2)
@export var burst_speed := 620.0        ## Bölünme anındaki ayrılma hızı


func can_split(drop: PlayerDrop, ratio: float = 0.5) -> bool:
	return drop != null and drop.controllable \
		and drop.mass * minf(ratio, 1.0 - ratio) >= MIN_PIECE_MASS - 0.001


## Basılı tutma süresinden sol parçanın payı. Büyük parça tutulan tarafta olur.
static func ratio_for_hold(seconds: float, big_on_left: bool) -> float:
	var share := HOLD_SHARES[int(maxf(seconds, 0.0) / HOLD_STEP) % HOLD_SHARES.size()]
	return share if big_on_left else 1.0 - share


## Oranı, iki parça da en az MIN_PIECE_MASS olacak şekilde sınırlar.
static func clamp_ratio(mass: float, ratio: float) -> float:
	var smallest := minf(MIN_PIECE_MASS / maxf(mass, 0.001), 0.5)
	return clampf(ratio, smallest, 1.0 - smallest)


## Bölünmenin sonucu. Hem split() hem de ekrandaki önizleme bunu kullanır.
func plan(source: PlayerDrop, ratio: float) -> Dictionary:
	var left_mass := source.mass * ratio
	var right_mass := source.mass - left_mass
	var left_r := PlayerDrop.radius_for_mass(left_mass)
	var right_r := PlayerDrop.radius_for_mass(right_mass)
	var distance := (left_r + right_r) * separation_factor

	# Ağır parça daha az, hafif parça daha çok uzaklaşır.
	var left_x := source.position.x - distance * (1.0 - ratio)
	# Kenara yakın bölünmede çifti ekran içine kaydır.
	var min_left := source.bounds.position.x + left_r
	var max_left := source.bounds.end.x - right_r - distance
	left_x = clampf(left_x, min_left, maxf(min_left, max_left))
	return {
		"left_mass": left_mass, "right_mass": right_mass,
		"left_radius": left_r, "right_radius": right_r,
		"left_x": left_x, "right_x": left_x + distance,
	}


## ratio = sol parçanın kütle payı.
## `source` sol parça olarak yaşamaya devam eder, `right` yeni oluşturulan düğümdür.
func split(source: PlayerDrop, right: PlayerDrop, ratio: float = 0.5) -> bool:
	if not can_split(source, ratio):
		return false

	var result := plan(source, ratio)
	var origin := source.position
	var inherited := source.velocity

	source.mass = result.left_mass
	right.bounds = source.bounds
	right.setup(result.right_mass, origin, source.color)
	source.target = source.clamp_to_bounds(Vector2(result.left_x, origin.y))
	right.target = right.clamp_to_bounds(Vector2(result.right_x, origin.y))

	source.velocity = inherited + Vector2(-burst_speed * 2.0 * (1.0 - ratio), 0.0)
	right.velocity = inherited + Vector2(burst_speed * 2.0 * ratio, 0.0)
	right.stretch = source.stretch
	right.stretch_axis = source.stretch_axis
	right.visual_radius = source.visual_radius * 0.8
	source.visual_radius *= 0.8
	source.add_wobble(0.16)
	right.add_wobble(0.16)
	right.wobble_phase = PI

	split_performed.emit(source, right)
	return true
