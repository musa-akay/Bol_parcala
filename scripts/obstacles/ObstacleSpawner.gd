class_name ObstacleSpawner
extends Node2D
## Sonsuz engel akışı. Rastgele ama adil:
## - ilk dokuz sıra sabit ve öğretici,
## - zor sıralar (dar/çatlak duvar, lazer, tünel) art arda gelmez;
##   öncesinde/sonrasında ek süre bırakılır,
## - aynı tür üç kez üst üste gelmez.

signal obstacle_passed(obstacle: ObstacleBase)

enum Kind { SIDE, CENTER, TWIN, CRACKED, LASER, TUNNEL, MAGNET, VORTEX }

const SPAWN_Y := -90.0
const START_SPEED := 340.0
const MAX_SPEED := 560.0
const TWIN_EXTRA := 1.3
const TUTORIAL: Array[int] = [Kind.SIDE, Kind.CENTER, Kind.TWIN, Kind.SIDE, Kind.CRACKED,
	Kind.MAGNET, Kind.LASER, Kind.VORTEX, Kind.TUNNEL]
const BASE_THICKNESS := 56.0

var enabled := true
var spawned := 0
var rng := RandomNumberGenerator.new()
var obstacles: Array[ObstacleBase] = []
var pickups: Array[MassPickup] = []

var _next_kind: int = Kind.SIDE
var _previous: Array[int] = []
var _until_next := 0.0      ## Sonraki sıraya kalan yol (px)
var _pickup_at := -1.0      ## _until_next bu değere inince damlacık üretilir
var _side_left := true


func _ready() -> void:
	rng.randomize()
	reset()


func reset() -> void:
	for node in obstacles:
		node.queue_free()
	for node in pickups:
		node.queue_free()
	obstacles.clear()
	pickups.clear()
	_previous.clear()
	spawned = 0
	_pickup_at = -1.0
	_next_kind = TUTORIAL[0]
	_until_next = 220.0


## Akış hızı ilerledikçe artar.
func current_speed() -> float:
	return minf(START_SPEED + spawned * 7.0, MAX_SPEED)


## İki sıra arasındaki süre ilerledikçe kısalır (saniye).
func current_interval() -> float:
	return lerpf(2.2, 1.55, clampf(spawned / 30.0, 0.0, 1.0))


func create(kind: int) -> ObstacleBase:
	match kind:
		Kind.CENTER:
			return CenterSpikes.new()
		Kind.TWIN:
			return TwinGate.new()
		Kind.CRACKED:
			return CrackedWall.new()
		Kind.LASER:
			var laser := LaserGate.new()
			laser.phase = rng.randf_range(0.0, TAU)
			return laser
		Kind.TUNNEL:
			var tunnel := Tunnel.new()
			tunnel.center_ratio = Tunnel.CENTERS[rng.randi_range(0, Tunnel.CENTERS.size() - 1)]
			return tunnel
		Kind.MAGNET:
			var magnet := MagnetSpikes.new()
			magnet.from_left = rng.randf() < 0.5
			return magnet
		Kind.VORTEX:
			var vortex := Vortex.new()
			vortex.on_left = rng.randf() < 0.5
			return vortex
	var side := SideSpikes.new()
	_side_left = rng.randf() < 0.5
	side.from_left = _side_left
	return side


## lowest_drop_edge: en alttaki damlanın alt kenarı. need_mass: kütle eksik mi.
func step(delta: float, lowest_drop_edge: float, need_mass: bool) -> void:
	var view := get_viewport_rect().size
	var travel := current_speed() * delta

	for i in range(obstacles.size() - 1, -1, -1):
		var obstacle := obstacles[i]
		obstacle.position.y += travel
		obstacle.advance(delta)
		if not obstacle.passed and obstacle.top_edge() > lowest_drop_edge:
			obstacle.passed = true
			obstacle_passed.emit(obstacle)
		if obstacle.top_edge() > view.y + 340.0:  # girdap halkaları da ekrandan çıksın
			obstacles.remove_at(i)
			obstacle.queue_free()

	for i in range(pickups.size() - 1, -1, -1):
		var pickup := pickups[i]
		pickup.position.y += travel
		if pickup.position.y > view.y + 100.0:
			pickups.remove_at(i)
			pickup.queue_free()

	if not enabled:
		return
	_until_next -= travel
	if _pickup_at >= 0.0 and _until_next <= _pickup_at:
		_pickup_at = -1.0
		if need_mass:
			_spawn_pickup(view.x)
	if _until_next <= 0.0:
		_spawn_row(view.x, need_mass)


func take_pickup(pickup: MassPickup) -> void:
	pickups.erase(pickup)
	pickup.queue_free()


func _spawn_row(width: float, need_mass: bool) -> void:
	var kind := _next_kind
	var obstacle := create(kind)
	obstacle.build(width)
	# Uzun sıraların alt kenarı diğerleriyle aynı yerden başlasın diye daha yukarıda doğar.
	var extra := maxf(obstacle.thickness - BASE_THICKNESS, 0.0)
	obstacle.position = Vector2(0.0, SPAWN_Y - extra * 0.5)
	add_child(obstacle)
	obstacles.append(obstacle)
	spawned += 1
	_previous.append(kind)
	if _previous.size() > 2:
		_previous.pop_front()

	_next_kind = _pick_kind()
	var gap := current_speed() * current_interval()
	if _is_gate(kind) or _is_gate(_next_kind):
		gap *= TWIN_EXTRA
	_until_next = gap + extra
	_pickup_at = gap * 0.5 if need_mass and rng.randf() < 0.75 else -1.0


func _pick_kind() -> int:
	if spawned < TUTORIAL.size():
		return TUTORIAL[spawned]
	var choices: Array[int] = []
	choices.assign(Kind.values())
	if _is_gate(_previous.back()):
		choices.assign(choices.filter(func(k): return not _is_gate(k)))
	if _previous.size() == 2 and _previous[0] == _previous[1]:
		choices.erase(_previous[0])
	return choices[rng.randi_range(0, choices.size() - 1)]


## Hazırlanmak için daha çok süre isteyen sıralar.
func _is_gate(kind: int) -> bool:
	return kind in [Kind.TWIN, Kind.CRACKED, Kind.LASER, Kind.TUNNEL]


func _spawn_pickup(width: float) -> void:
	var pickup := MassPickup.new()
	pickup.position = Vector2(rng.randf_range(90.0, width - 90.0), SPAWN_Y)
	add_child(pickup)
	pickups.append(pickup)
