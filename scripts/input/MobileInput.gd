class_name MobileInput
extends Node
## Çoklu dokunuş: her parmak ayrı izlenir.
## Parmağın bölgesi (sol/sağ) İLK dokunduğu yere göre belirlenir ve kaldırılana kadar
## değişmez; sürüklerken orta çizgiyi geçmek kontrolü diğer damlaya kaydırmaz.

signal dragged(zone: int, delta: Vector2, is_zone_leader: bool, is_first_finger: bool)
signal tapped(at: Vector2)
## Kıpırdamadan basılı tutulan parmak kalkınca. seconds: dokunma süresi aşıldıktan sonrası.
signal hold_released(zone: int, seconds: float)

enum Zone { LEFT, RIGHT }

const SPACE_TOUCH := -1   ## Boşluk tuşu sanal bir parmak gibi davranır

@export var tap_max_duration := 0.25   ## saniye
@export var tap_max_travel := 22.0     ## viewport pikseli
@export var keyboard_speed := 620.0    ## yalnızca bilgisayarda test için

## index -> { zone, start, travel, held, can_tap, order }
var _touches: Dictionary = {}
var _next_order := 0
## Bu alana basan parmak oyun parmağı sayılmaz (duraklat düğmesi).
var blocked_area := Rect2()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.canceled:
			_touches.erase(event.index)
		elif event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.relative)
	elif event is InputEventKey and not event.echo and event.physical_keycode == KEY_SPACE:
		# Boşluk: dokun / basılı tut. Shift ile büyük parça sağda olur.
		if event.pressed:
			var view := get_viewport().get_visible_rect().size
			_press(SPACE_TOUCH, Vector2(view.x * (0.75 if event.shift_pressed else 0.25), view.y * 0.5))
		else:
			_release(SPACE_TOUCH)


func _notification(what: int) -> void:
	# Uygulama arka plana geçerse "bırakıldı" olayı gelmeyebilir.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_touches.clear()


## Oyun durumu değiştiğinde (ör. birleşme) basılı parmaklar yanlışlıkla bölme yapmasın.
func cancel_pending_taps() -> void:
	for touch in _touches.values():
		touch.can_tap = false


## Yeni oyun / menü: önceki ekrandan kalan parmakları unut.
func reset() -> void:
	_touches.clear()


## Bu bölgedeki parmağı "ilk parmak" yapar (diğer damla kaybolunca kullanılır).
func promote_zone(zone: int) -> void:
	var order := 0
	for touch in _touches.values():
		if touch.zone == zone:
			order -= 1
			touch.order = order


## Şu an oran seçen parmak: { zone, seconds }. Yoksa boş sözlük.
func charge() -> Dictionary:
	var leader: Dictionary = {}
	for touch in _touches.values():
		if touch.can_tap and touch.held > tap_max_duration \
				and (leader.is_empty() or touch.order < leader.order):
			leader = touch
	if leader.is_empty():
		return {}
	return {"zone": leader.zone, "seconds": leader.held - tap_max_duration}


func zone_for(at: Vector2) -> int:
	var half := get_viewport().get_visible_rect().size.x * 0.5
	return Zone.LEFT if at.x < half else Zone.RIGHT


func is_zone_pressed(zone: int) -> bool:
	for touch in _touches.values():
		if touch.zone == zone:
			return true
	return false


func _press(index: int, at: Vector2) -> void:
	if blocked_area.has_point(at):
		return
	_next_order += 1
	_touches[index] = {
		"zone": zone_for(at),
		"start": at,
		"travel": 0.0,
		"held": 0.0,
		"can_tap": true,
		"order": _next_order,
	}


func _drag(index: int, relative: Vector2) -> void:
	if not _touches.has(index):
		return
	var touch: Dictionary = _touches[index]
	touch.travel += relative.length()
	if touch.travel > tap_max_travel:
		touch.can_tap = false
	var zone_leader := true
	var first_finger := true
	for other in _touches.values():
		if other.order < touch.order:
			first_finger = false
			if other.zone == touch.zone:
				zone_leader = false
	dragged.emit(touch.zone, relative, zone_leader, first_finger)


func _release(index: int) -> void:
	if not _touches.has(index):
		return
	var touch: Dictionary = _touches[index]
	_touches.erase(index)
	if not touch.can_tap:
		return
	if touch.held <= tap_max_duration:
		tapped.emit(touch.start)
	else:
		hold_released.emit(touch.zone, touch.held - tap_max_duration)


func _physics_process(delta: float) -> void:
	# Süre oyun zamanıyla sayılır: uygulama duraklayınca oran da durur.
	for touch in _touches.values():
		touch.held += delta
	if OS.has_feature("mobile"):
		return
	# Bilgisayarda iki damlayı aynı anda denemek için: WASD = sol, ok tuşları = sağ.
	_emit_keys(Zone.LEFT, KEY_A, KEY_D, KEY_W, KEY_S, delta)
	_emit_keys(Zone.RIGHT, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, delta)


func _emit_keys(zone: int, left: Key, right: Key, up: Key, down: Key, delta: float) -> void:
	var direction := Vector2(
		float(Input.is_physical_key_pressed(right)) - float(Input.is_physical_key_pressed(left)),
		float(Input.is_physical_key_pressed(down)) - float(Input.is_physical_key_pressed(up)))
	if direction != Vector2.ZERO:
		dragged.emit(zone, direction.normalized() * keyboard_speed * delta, true, true)
