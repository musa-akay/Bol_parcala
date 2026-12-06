class_name EffectsManager
extends Node2D
## Kısa ömürlü efektler: sıçrama, halka, puan yazısı, hız izi ve ekran sarsıntısı.

const RING_TIME := 0.42

const POPUP_TIME := 0.8
const SHAKE_DECAY := 70.0   ## Sarsıntının sönme hızı (px/sn)
const SCROLL := 260.0       ## İz ve lekeler akışla birlikte aşağı kayar

var shake_offset := Vector2.ZERO
var _shake := 0.0
var _dots: Array[Dictionary] = []

var _rings: Array[Dictionary] = []
var _popups: Array[Dictionary] = []


## Yukarı süzülüp kaybolan puan yazısı.
func popup(text: String, at: Vector2, color: Color) -> void:
	_popups.append({"text": text, "at": at, "color": color, "age": 0.0})


func clear() -> void:
	_rings.clear()
	_popups.clear()
	_dots.clear()
	_shake = 0.0
	shake_offset = Vector2.ZERO
	for child in get_children():
		child.queue_free()
	queue_redraw()


func burst(at: Vector2, color: Color, amount: int, power: float) -> void:
	var particles := CPUParticles2D.new()
	particles.position = at
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = amount
	particles.lifetime = 0.5
	particles.spread = 180.0
	particles.gravity = Vector2(0, 700)
	particles.initial_velocity_min = power * 0.45
	particles.initial_velocity_max = power
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.95))
	fade.set_color(1, Color(color, 0.0))
	particles.color_ramp = fade
	particles.texture = _dot_texture()
	particles.scale_amount_min = 0.25
	particles.scale_amount_max = 0.75
	particles.finished.connect(particles.queue_free)
	add_child(particles)
	particles.emitting = true


func ring(at: Vector2, color: Color, start_radius: float) -> void:
	_rings.append({"at": at, "color": color, "radius": start_radius, "age": 0.0})


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


## Hızlı giden damlanın arkasında kalan kısa ömürlü damlacık.
func trail(at: Vector2, color: Color, radius: float) -> void:
	var spread := Vector2(randf_range(-0.4, 0.4), randf_range(0.2, 0.7)) * radius
	_dots.append({"at": at + spread, "color": color, "size": radius * randf_range(0.12, 0.24),
		"age": 0.0, "life": 0.28})


## Çarpılan yerde kalan ve akışla uzaklaşan lekeler.
func splash(at: Vector2, color: Color, radius: float) -> void:
	for i in 12:
		var offset := Vector2.from_angle(randf() * TAU) * radius * randf_range(0.3, 1.8)
		_dots.append({"at": at + offset, "color": color, "size": randf_range(6.0, 18.0),
			"age": 0.0, "life": 1.2})


func _process(delta: float) -> void:
	var was_shaking := _shake > 0.0
	_shake = maxf(_shake - SHAKE_DECAY * delta, 0.0)
	shake_offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	if _rings.is_empty() and _popups.is_empty() and _dots.is_empty() and not was_shaking:
		return
	for i in range(_dots.size() - 1, -1, -1):
		_dots[i].age += delta
		_dots[i].at.y += SCROLL * delta
		if _dots[i].age >= _dots[i].life:
			_dots.remove_at(i)
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].age += delta
		if _rings[i].age >= RING_TIME:
			_rings.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i].age += delta
		if _popups[i].age >= POPUP_TIME:
			_popups.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for item in _dots:
		var left: float = 1.0 - item.age / item.life
		draw_circle(item.at, item.size * (0.4 + 0.6 * left), Color(item.color, 0.55 * left))
	for item in _rings:
		var t: float = item.age / RING_TIME
		var eased := 1.0 - pow(1.0 - t, 3.0)
		var color: Color = item.color
		color.a = (1.0 - t) * 0.7
		draw_arc(item.at, item.radius * (1.0 + eased * 1.5), 0.0, TAU, 48,
			color, 9.0 * (1.0 - t) + 1.0, true)
	for item in _popups:
		var t: float = item.age / POPUP_TIME
		var color: Color = item.color
		color.a = 1.0 - t * t
		draw_string(ThemeDB.fallback_font, item.at + Vector2(-200, -70.0 * t), item.text,
			HORIZONTAL_ALIGNMENT_CENTER, 400, 34, color)


static var _dot: GradientTexture2D

static func _dot_texture() -> GradientTexture2D:
	if _dot == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.65, Color.WHITE)
		_dot = GradientTexture2D.new()
		_dot.gradient = gradient
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.width = 24
		_dot.height = 24
	return _dot
