class_name GameManager
extends Node
## Oyun durumu ve döngü. Sistemleri birbirine bağlar; fizik sırasını belirler:
## damlaları ilerlet -> sol/sağ sırasını koru -> birleşme -> engeller -> çarpışma.

signal state_changed(state: int)
signal phase_changed(phase: int)
signal pause_changed(paused: bool)

enum State { SINGLE, SPLIT, MERGING }   ## Damla durumu
enum Phase { MENU, PLAYING, GAME_OVER } ## Oyun akışı

const COLOR_SINGLE := Color(0.20, 0.78, 1.00)
const COLOR_LEFT := Color(0.16, 0.92, 0.82)
const COLOR_RIGHT := Color(0.72, 0.48, 1.00)
const COLOR_LOSE := Color(1.00, 0.38, 0.42)
const NEAR_COLOR := Color(1.00, 0.90, 0.35)
const DROP_SCENE := preload("res://scenes/PlayerDrop.tscn")

const HIT_FACTOR := 0.85       ## Çarpışma yarıçapı görselden biraz küçük (affedici)
const PASS_POINTS := 10
const SPLIT_PASS_POINTS := 5   ## Bölünmüşken geçilen sıra için ek puan
const MERGE_POINTS := 25       ## Bölünmüş geçişten sonra birleşme ödülü
const PICKUP_POINTS := 5
const BREAK_POINTS := 20       ## Çatlak duvarı kırma ödülü
const NEAR_POINTS := 15        ## Kıl payı geçiş ödülü
const NEAR_MARGIN := 14.0      ## Bu kadar yakından geçmek kıl payı sayılır (px)
const SLOW_TIME := 0.35        ## Kıl payı ağır çekiminin gerçek süresi
const SLOW_SCALE := 0.45
const COMBO_MAX := 5
const COMBO_ROWS := 6          ## Bu kadar sıra içinde yenilenmezse kombo biter
const LOSE_FREEZE := 0.12      ## Çarpma anındaki kısa donma (sn)
const BREAK_FREEZE := 0.05
const TRAIL_SPEED := 450.0     ## Bundan hızlı giden damla iz bırakır

@export var drag_sensitivity := 1.35    ## Parmak 1 px -> hedef 1.35 px
@export var menu_scroll_speed := 150.0
@export var split_cooldown := 0.25      ## Birleşmeden sonra yeniden bölme bekleme süresi

@export var drops_root: Node2D
@export var split_system: SplitSystem
@export var merge_system: MergeSystem
@export var input: MobileInput
@export var background: Background
@export var liquid: LiquidRenderer
@export var effects: EffectsManager
@export var sfx: SfxPlayer
@export var ui: UIManager
@export var spawner: ObstacleSpawner
@export var score: ScoreManager

var phase: int = Phase.MENU
var state: int = State.SINGLE
var drops: Array[PlayerDrop] = []   ## SPLIT iken [sol, sağ]
var distance_travelled := 0.0
var rows_passed := 0
var paused := false
var combo := 1             ## Puan çarpanı
var combo_rows_left := 0   ## Kombonun bitmesine kalan sıra

var _split_wait := 0.0
var _freeze := 0.0
var _slow := 0.0
var _split_passes := 0   ## Son bölünmeden beri iki parçayla geçilen sıra


func _ready() -> void:
	input.dragged.connect(_on_dragged)
	input.tapped.connect(_on_tapped)
	input.hold_released.connect(_on_hold_released)
	split_system.split_performed.connect(_on_split_performed)
	merge_system.merge_started.connect(_on_merge_started)
	merge_system.merge_finished.connect(_on_merge_finished)
	spawner.obstacle_passed.connect(_on_obstacle_passed)
	get_viewport().size_changed.connect(_update_bounds)

	sfx.enabled = score.sound_enabled
	liquid.drops = drops
	ui.bind(self)
	open_menu()


func start_game() -> void:
	_reset_world(0.70)
	score.reset()
	distance_travelled = 0.0
	rows_passed = 0
	_set_phase(Phase.PLAYING)


func open_menu() -> void:
	if phase == Phase.PLAYING:
		score.finish()  # Yarıda bırakılan oyunda da rekor kaybolmasın.
	_reset_world(0.53)
	_set_phase(Phase.MENU)


func set_sound(on: bool) -> void:
	score.sound_enabled = on
	sfx.enabled = on
	score.save_data()


func set_vibration(on: bool) -> void:
	score.vibration_enabled = on
	score.save_data()
	_vibrate(30)


func set_paused(on: bool) -> void:
	if on == paused or (on and phase != Phase.PLAYING):
		return
	paused = on
	input.reset()
	for drop in drops:
		drop.hold()
	effects.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if on:
		background.speed = 0.0
	pause_changed.emit(paused)


func _physics_process(delta: float) -> void:
	if paused:
		return
	if _freeze > 0.0:
		_freeze -= delta
		for drop in drops:
			drop.hold()
		return
	if _slow > 0.0:
		_slow -= delta
		delta *= SLOW_SCALE
	_split_wait = maxf(_split_wait - delta, 0.0)
	for drop in drops:
		drop.pull = _pull_at(drop.position)
		drop.step(delta)
	if drops.size() == 2:
		if not merge_system.is_merging():
			_keep_order(drops[0], drops[1])
		merge_system.update_pair(drops[0], drops[1], delta)
	_leave_trails()

	if phase != Phase.PLAYING:
		background.speed = menu_scroll_speed if phase == Phase.MENU else 40.0
		return

	var speed := spawner.current_speed()
	background.speed = speed
	distance_travelled += speed * delta
	score.add_distance(speed * delta)

	var lowest := 0.0
	for drop in drops:
		lowest = maxf(lowest, drop.position.y + drop.radius())
	spawner.step(delta, lowest, total_mass() < PlayerDrop.BASE_MASS - 0.5)
	_check_collisions()
	if phase == Phase.PLAYING:
		_check_pickups()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.is_action("ui_cancel"):
		_go_back()
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_SPACE \
			and phase == Phase.GAME_OVER and ui.is_result_shown():
		start_game()
		# MobileInput aynı basışı yeni oyunda bölme olarak saymasın.
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Android geri tuşu: oyunda duraklat/sürdür, oyun sonunda menü, menüde çıkış.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if phase != Phase.MENU:
			_go_back()
		elif not ui.close_settings():
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and input != null:
		set_paused(true)   # uygulama arka plana geçti


func _go_back() -> void:
	if phase == Phase.PLAYING:
		set_paused(not paused)
	elif phase == Phase.GAME_OVER:
		open_menu()


func total_mass() -> float:
	var total := 0.0
	for drop in drops:
		total += drop.mass
	return total


func try_split(ratio: float = 0.5) -> bool:
	if paused or phase != Phase.PLAYING or state != State.SINGLE or _split_wait > 0.0:
		return false
	if not split_system.can_split(drops[0], ratio):
		return false
	var right := _create_drop()
	if not split_system.split(drops[0], right, ratio):
		right.queue_free()
		return false
	return true


## Basılı tutarak oran seçiliyorsa bırakınca olacak bölünme; değilse boş sözlük.
func charge_preview() -> Dictionary:
	if paused or phase != Phase.PLAYING or state != State.SINGLE or _split_wait > 0.0:
		return {}
	var charge := input.charge()
	if charge.is_empty():
		return {}
	var ratio := _hold_ratio(charge.zone, charge.seconds)
	if not split_system.can_split(drops[0], ratio):
		return {}
	var result := split_system.plan(drops[0], ratio)
	result.ratio = ratio
	return result


func _hold_ratio(zone: int, seconds: float) -> float:
	var ratio := SplitSystem.ratio_for_hold(seconds, zone == MobileInput.Zone.LEFT)
	return SplitSystem.clamp_ratio(drops[0].mass, ratio)


## Dikene değen parça yok olur; diğeri yaşamaya devam eder.
func lose_drop(drop: PlayerDrop) -> void:
	var zone := drops.find(drop)
	if zone < 0:
		return
	var was_pair := drops.size() == 2
	effects.burst(drop.position, COLOR_LOSE, 40, 520.0)
	effects.ring(drop.position, COLOR_LOSE, drop.radius())
	effects.splash(drop.position, COLOR_LOSE, drop.radius())
	effects.shake(16.0)
	_freeze = LOSE_FREEZE
	combo = 1
	combo_rows_left = 0
	sfx.play_lose()
	_vibrate(70)
	merge_system.cancel()
	drops.remove_at(zone)
	drop.queue_free()
	_split_passes = 0

	if drops.is_empty():
		_end_game()
		return
	var survivor := drops[0]
	survivor.controllable = true
	survivor.target = survivor.clamp_to_bounds(survivor.position)
	survivor.target_color = COLOR_SINGLE
	_split_wait = split_cooldown
	input.cancel_pending_taps()
	if was_pair:
		# Kalan parçayı süren parmak kontrolü hemen devralsın.
		input.promote_zone(1 - zone)
	_set_state(State.SINGLE)


func _end_game() -> void:
	score.finish()
	_set_phase(Phase.GAME_OVER)


func _reset_world(height_ratio: float) -> void:
	merge_system.cancel()
	for drop in drops:
		drop.queue_free()
	drops.clear()
	spawner.reset()
	effects.clear()
	input.reset()
	_split_wait = 0.0
	_split_passes = 0
	_freeze = 0.0
	_slow = 0.0
	combo = 1
	combo_rows_left = 0
	set_paused(false)

	var view := get_viewport().get_visible_rect().size
	var drop := _create_drop()
	drop.bounds = _play_bounds()
	drop.setup(PlayerDrop.BASE_MASS, Vector2(view.x * 0.5, view.y * height_ratio), COLOR_SINGLE)
	drops.append(drop)
	_set_state(State.SINGLE)


func _process(_delta: float) -> void:
	var offset := effects.shake_offset
	spawner.position = offset
	liquid.position = offset
	effects.position = offset


func _leave_trails() -> void:
	for drop in drops:
		if drop.velocity.length() > TRAIL_SPEED:
			effects.trail(drop.position, drop.color, drop.radius())


func _pull_at(at: Vector2) -> Vector2:
	var total := Vector2.ZERO
	if phase == Phase.PLAYING:
		for obstacle in spawner.obstacles:
			total += obstacle.pull(at)
	return total


func _check_collisions() -> void:
	for drop in drops.duplicate():
		for obstacle in spawner.obstacles:
			var reach: float = drop.radius() * HIT_FACTOR
			if obstacle.try_break(drop.position, reach, drop.mass):
				_on_wall_broken(drop)
			if obstacle.hits(drop.position, reach):
				lose_drop(drop)
				break
			if not obstacle.passed:
				obstacle.closest = minf(obstacle.closest, obstacle.clearance(drop.position, reach))
		if phase != Phase.PLAYING:
			return


func _on_wall_broken(drop: PlayerDrop) -> void:
	var at := drop.position - Vector2(0, drop.radius())
	var points := _award(BREAK_POINTS)
	effects.shake(11.0)
	_freeze = BREAK_FREEZE
	drop.add_wobble(0.18)
	effects.burst(at, CrackedWall.PANEL_COLOR, 36, 520.0)
	effects.ring(at, CrackedWall.PANEL_COLOR, drop.radius() * 0.7)
	effects.popup("KIRDIN +%d" % points, at - Vector2(0, 60), CrackedWall.PANEL_COLOR)
	sfx.play_break()
	_vibrate(45)


func _check_pickups() -> void:
	if state == State.MERGING:
		return
	for pickup in spawner.pickups.duplicate():
		for drop in drops:
			if pickup.touches(drop.position, drop.radius()):
				var gain := minf(MassPickup.VALUE, PlayerDrop.BASE_MASS - total_mass())
				if gain > 0.0:
					drop.mass += gain
					drop.add_wobble(0.12)
				score.add(PICKUP_POINTS)
				effects.burst(pickup.position, MassPickup.TONE, 14, 240.0)
				effects.popup("+%d" % PICKUP_POINTS, pickup.position, MassPickup.TONE)
				sfx.play_pickup()
				spawner.take_pickup(pickup)
				break


## Puanı kombo çarpanıyla ekler, eklenen miktarı döndürür.
func _award(base: int) -> int:
	var points := base * combo
	score.add(points)
	return points


func _on_obstacle_passed(obstacle: ObstacleBase) -> void:
	rows_passed += 1
	var points := PASS_POINTS
	if drops.size() == 2:
		points += SPLIT_PASS_POINTS
		_split_passes += 1
	points = _award(points)
	var at := drops[0].position - Vector2(0, drops[0].radius() + 24.0)
	effects.popup("+%d" % points, at, Color.WHITE)
	if obstacle != null and obstacle.closest < NEAR_MARGIN:
		_on_near_miss(at)
	if combo > 1:
		combo_rows_left -= 1
		if combo_rows_left <= 0:
			combo = 1


func _on_near_miss(at: Vector2) -> void:
	var points := _award(NEAR_POINTS)
	effects.popup("KIL PAYI +%d" % points, at - Vector2(0, 46), NEAR_COLOR)
	_slow = SLOW_TIME
	sfx.play_near()
	_vibrate(20)


func _on_dragged(zone: int, delta: Vector2, is_zone_leader: bool, is_first_finger: bool) -> void:
	if paused or phase != Phase.PLAYING:
		return
	var move := delta * drag_sensitivity
	match state:
		State.SINGLE:
			if is_first_finger:
				drops[0].add_drag(move)
		State.SPLIT:
			if is_zone_leader:
				drops[0 if zone == MobileInput.Zone.LEFT else 1].add_drag(move)


func _on_tapped(_at: Vector2) -> void:
	try_split()


func _on_hold_released(zone: int, seconds: float) -> void:
	if phase == Phase.PLAYING and state == State.SINGLE:
		try_split(_hold_ratio(zone, seconds))


func _on_split_performed(left: PlayerDrop, right: PlayerDrop) -> void:
	drops.append(right)
	left.target_color = COLOR_LEFT
	right.target_color = COLOR_RIGHT
	_split_passes = 0
	merge_system.reset_after_split()
	input.cancel_pending_taps()
	effects.burst((left.position + right.position) * 0.5, COLOR_SINGLE, 18, 260.0)
	sfx.play_split()
	_set_state(State.SPLIT)


func _on_merge_started(_a: PlayerDrop, _b: PlayerDrop) -> void:
	input.cancel_pending_taps()
	_set_state(State.MERGING)


func _on_merge_finished(survivor: PlayerDrop, absorbed: PlayerDrop) -> void:
	drops.erase(absorbed)
	absorbed.queue_free()
	survivor.target_color = COLOR_SINGLE
	_split_wait = split_cooldown
	input.cancel_pending_taps()
	effects.burst(survivor.position, COLOR_SINGLE, 34, 420.0)
	effects.ring(survivor.position, COLOR_SINGLE, survivor.radius())
	sfx.play_merge()
	_vibrate(25)
	effects.shake(5.0)
	if phase == Phase.PLAYING and _split_passes > 0:
		var points := _award(MERGE_POINTS)
		combo = mini(combo + 1, COMBO_MAX)
		combo_rows_left = COMBO_ROWS
		effects.popup("BİRLEŞME +%d" % points,
			survivor.position - Vector2(0, survivor.radius() + 56.0), MassPickup.TONE)
	_split_passes = 0
	_set_state(State.SINGLE)


func _vibrate(milliseconds: int) -> void:
	if score.vibration_enabled:
		Input.vibrate_handheld(milliseconds)


## Sol damla sağ damlanın sağına geçemez; aksi halde kontrol tarafları karışır.
func _keep_order(left: PlayerDrop, right: PlayerDrop) -> void:
	if left.position.x > right.position.x:
		var middle := (left.position.x + right.position.x) * 0.5
		left.position.x = middle
		right.position.x = middle
		left.velocity.x = 0.0
		right.velocity.x = 0.0
	if left.target.x > right.target.x:
		var middle_target := (left.target.x + right.target.x) * 0.5
		left.target.x = middle_target
		right.target.x = middle_target


func _create_drop() -> PlayerDrop:
	var drop: PlayerDrop = DROP_SCENE.instantiate()
	drops_root.add_child(drop)
	return drop


## Damlalar ekranın alt bölümünde gezer; üst kısım yaklaşan engelleri görmek için boş kalır.
func _play_bounds() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	return Rect2(12.0, view.y * 0.42, view.x - 24.0, view.y * 0.46)


func _update_bounds() -> void:
	var play := _play_bounds()
	for drop in drops:
		drop.bounds = play


func _set_state(next: int) -> void:
	state = next
	state_changed.emit(state)


func _set_phase(next: int) -> void:
	phase = next
	phase_changed.emit(phase)
