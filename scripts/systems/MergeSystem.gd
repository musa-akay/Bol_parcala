class_name MergeSystem
extends Node
## Yaklaşan iki damlayı kütleyi koruyarak birleştirir.
## Akış: arm (bölünmeden sonra) -> temas -> kısa birleşme animasyonu -> tek damla.

signal merge_started(a: PlayerDrop, b: PlayerDrop)
signal merge_finished(survivor: PlayerDrop, absorbed: PlayerDrop)

@export var merge_distance_factor := 0.95  ## Temas: mesafe <= (r1 + r2) * bu değer
@export var rearm_distance_factor := 1.20  ## Bu kadar uzaklaşınca birleşme açılır
@export var min_delay := 0.35              ## Bölündükten hemen sonra geri yapışmasın
@export var force_arm_delay := 1.1
@export var duration := 0.18

var _armed := false
var _since_split := 0.0
var _a: PlayerDrop
var _b: PlayerDrop
var _from_a := Vector2.ZERO
var _from_b := Vector2.ZERO
var _progress := 0.0


func is_merging() -> bool:
	return _a != null


func is_armed() -> bool:
	return _armed


func reset_after_split() -> void:
	_armed = false
	_since_split = 0.0


func cancel() -> void:
	_a = null
	_b = null


## Her fizik adımında, damlalar ayrıkken GameManager tarafından çağrılır.
func update_pair(a: PlayerDrop, b: PlayerDrop, delta: float) -> void:
	if is_merging():
		_animate(delta)
		return

	_since_split += delta
	var radius_sum := a.radius() + b.radius()
	var distance := a.position.distance_to(b.position)

	if not _armed:
		var moved_apart := distance >= radius_sum * rearm_distance_factor
		if _since_split >= min_delay and (moved_apart or _since_split >= force_arm_delay):
			_armed = true
		return

	if distance <= radius_sum * merge_distance_factor:
		_begin(a, b)


func _begin(a: PlayerDrop, b: PlayerDrop) -> void:
	_a = a
	_b = b
	_from_a = a.position
	_from_b = b.position
	_progress = 0.0
	a.controllable = false
	b.controllable = false
	merge_started.emit(a, b)


func _animate(delta: float) -> void:
	_progress = minf(_progress + delta / duration, 1.0)
	var eased := _progress * _progress * (3.0 - 2.0 * _progress)
	var total := _a.mass + _b.mass
	var center := (_from_a * _a.mass + _from_b * _b.mass) / total
	_a.position = _from_a.lerp(center, eased)
	_b.position = _from_b.lerp(center, eased)
	_a.velocity = Vector2.ZERO
	_b.velocity = Vector2.ZERO
	if _progress >= 1.0:
		_finish(total, center)


func _finish(total_mass: float, center: Vector2) -> void:
	var survivor := _a
	var absorbed := _b
	_a = null
	_b = null
	survivor.mass = total_mass
	survivor.controllable = true
	survivor.position = survivor.clamp_to_bounds(center)
	survivor.target = survivor.position
	survivor.add_wobble(0.20)
	merge_finished.emit(survivor, absorbed)
