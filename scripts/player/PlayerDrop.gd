class_name PlayerDrop
extends Node2D
## Tek bir sıvı damlası: kütle, yay-sönüm hareketi ve şekil bozulması.
## Çizim yapmaz; görünümü LiquidRenderer okur.
## Fizik adımını GameManager çağırır (sıra belli olsun ve test edilebilsin diye).

const BASE_MASS := 100.0
const BASE_RADIUS := 70.0

@export var stiffness := 220.0       ## Hedefe çeken yay kuvveti
@export var damping := 24.0          ## Sönüm; düşürülürse daha "jöle" olur
@export var max_speed := 1800.0
@export var min_agility := 0.75      ## En ağır damlanın hız çarpanı
@export var max_agility := 1.8       ## En hafif damlanın hız çarpanı

var mass := BASE_MASS
var velocity := Vector2.ZERO
var target := Vector2.ZERO
var bounds := Rect2(0, 0, 720, 1280)  ## Damla merkezinin gezebileceği alan (yarıçap hariç)
var controllable := true
var pull := Vector2.ZERO   ## Mıknatıs/girdap: hedeften sapma (px)
var color := Color(0.25, 0.80, 1.0)
var target_color := Color(0.25, 0.80, 1.0)

# Görsel durum
var visual_radius := BASE_RADIUS
var stretch := 1.0
var stretch_axis := Vector2.UP
var wobble := 0.0
var wobble_phase := 0.0

var _radius_velocity := 0.0
var _previous_position := Vector2.ZERO


static func radius_for_mass(value: float) -> float:
	# Alan kütleyle orantılı: yarıçap karekökle büyür.
	return BASE_RADIUS * sqrt(maxf(value, 0.0) / BASE_MASS)


func radius() -> float:
	return radius_for_mass(mass)


## Hız çarpanı: 50 kütle = 1.0; ağır damla yavaş, hafif damla çevik.
func agility() -> float:
	return clampf(sqrt(BASE_MASS * 0.5 / maxf(mass, 0.001)), min_agility, max_agility)


func setup(start_mass: float, start_position: Vector2, start_color: Color) -> void:
	mass = start_mass
	teleport(start_position)
	color = start_color
	target_color = start_color
	visual_radius = radius()


func teleport(to: Vector2) -> void:
	position = to
	target = to
	_previous_position = to
	velocity = Vector2.ZERO


func add_drag(delta_position: Vector2) -> void:
	if controllable:
		target = clamp_to_bounds(target + delta_position)


func clamp_to_bounds(point: Vector2) -> Vector2:
	var r := radius()
	return Vector2(
		clampf(point.x, bounds.position.x + r, bounds.end.x - r),
		clampf(point.y, bounds.position.y + r, bounds.end.y - r))


func add_wobble(amount: float) -> void:
	wobble = minf(wobble + amount, 0.22)


func step(delta: float) -> void:
	_previous_position = position
	var old_velocity := velocity
	if controllable:
		target = clamp_to_bounds(target)
		# Yay sertliği çarpanın karesiyle, sönüm kendisiyle ölçeklenir:
		# "jöle" hissi aynı kalır, yalnızca tepki hızı değişir.
		var quick := agility()
		velocity += ((target + pull - position) * stiffness * quick * quick
			- velocity * damping * quick) * delta
		velocity = velocity.limit_length(max_speed * quick)
		position += velocity * delta
		var clamped := clamp_to_bounds(position)
		if not is_equal_approx(clamped.x, position.x):
			velocity.x = 0.0
		if not is_equal_approx(clamped.y, position.y):
			velocity.y = 0.0
		position = clamped
	_update_shape(delta, old_velocity)


## Oyun donduğunda ara değerleme damlayı titretmesin.
func hold() -> void:
	_previous_position = position


func render_position() -> Vector2:
	# Fizik 60 Hz; 90/120 Hz ekranlarda titreme olmaması için ara değer.
	return _previous_position.lerp(position, Engine.get_physics_interpolation_fraction())


func _update_shape(delta: float, old_velocity: Vector2) -> void:
	var speed := velocity.length()
	# Dururken bile ileri gidiş hissi için hafif dikey uzama.
	var wanted_stretch := 1.05 + minf(speed / 2400.0, 0.38)
	var wanted_axis := Vector2.UP
	if speed > 60.0:
		wanted_axis = velocity / speed
		# Elipsin yönü simetrik: ters eksene dönüp takla atmasın.
		if wanted_axis.dot(stretch_axis) < 0.0:
			wanted_axis = -wanted_axis
	var blend := 1.0 - exp(-14.0 * delta)
	stretch = lerpf(stretch, wanted_stretch, blend)
	var axis := stretch_axis.lerp(wanted_axis, blend)
	if axis.length_squared() > 0.0001:
		stretch_axis = axis.normalized()

	# Ani hız değişimi sıvıyı sallar.
	var jolt := (velocity - old_velocity).length()
	if jolt > 90.0:
		add_wobble(jolt * 0.00006)
	wobble *= exp(-3.2 * delta)
	wobble_phase += delta * 17.0

	# Yarıçap da yaylı: birleşmede "pat" diye büyüme hissi verir.
	_radius_velocity += ((radius() - visual_radius) * 320.0 - _radius_velocity * 17.0) * delta
	visual_radius += _radius_velocity * delta

	color = color.lerp(target_color, 1.0 - exp(-8.0 * delta))
