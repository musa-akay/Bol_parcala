extends SceneTree
## Aşama 1 uçtan uca testi: gerçek dokunuş olayları gönderir.
## Çalıştırma:
##   godot --fixed-fps 60 --path . -s res://tests/test_stage1.gd
## (--headless da çalışır, ancak o modda ekran dikey değil karedir ve shader derlenmez.)

var _game: GameManager
var _failures := 0
var _passes := 0
var _positions: Dictionary = {}
var _completed := false


func _initialize() -> void:
	root.close_requested.connect(func(): print("\nPencere kapatma isteği geldi."))
	_run()


## Test bitmeden süreç kapanırsa (ör. pencere kapatılırsa) başarılı sayılmasın.
func _finalize() -> void:
	if not _completed:
		print("\nTEST YARIDA KESİLDİ: %d kontrol geçmişti, sonuç geçersiz." % _passes)
		quit(2)


func _run() -> void:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	main.get_node("ScoreManager").save_path = "user://test_save.cfg"
	root.add_child(main)
	await _frames(5)
	_game = main.get_node("GameManager")
	# Bu test yalnızca damla mekaniklerini ölçer: oyunu engelsiz başlat.
	_game.start_game()
	_game.spawner.enabled = false
	var view := root.get_visible_rect().size
	var left_pad := Vector2(view.x * 0.25, view.y * 0.9)
	var right_pad := Vector2(view.x * 0.75, view.y * 0.9)
	print("Viewport: ", view)

	print("\n[Başlangıç]")
	_check(_game.drops.size() == 1, "tek damla ile başlar")
	_check(is_equal_approx(_game.total_mass(), 100.0), "başlangıç kütlesi 100")

	print("\n[Hareket]")
	var start := _game.drops[0].position
	_touch(0, right_pad, true)
	await _swipe({0: Vector2(100, -60)}, 10)
	_touch(0, _positions[0], false)
	await _frames(60)
	var moved := _game.drops[0].position - start
	_check(moved.x > 100.0 and moved.y < -60.0, "sürükleme damlayı o yöne götürür %s" % moved)
	_check(_game.drops.size() == 1, "sürükleme bölme yapmaz")
	_check(_game.distance_travelled > 300.0, "otomatik ilerleme çalışır")
	await _drag_once(left_pad, Vector2(-3000, 3000))
	await _frames(90)
	_check(_all_inside(), "damla oyun alanının dışına çıkamaz")
	await _recenter()

	print("\n[Basılı tutma]")
	_touch(0, left_pad, true)
	await _frames(40)
	await _swipe({0: Vector2(0, -50)}, 4)
	_touch(0, _positions[0], false)
	await _frames(3)
	_check(_game.drops.size() == 1, "basılı tutup sürüklemek bölmeden vazgeçirir")

	print("\n[Bölünme]")
	await _tap(left_pad)
	_check(_game.drops.size() == 2, "kısa dokunuş böler")
	_check(_game.state == GameManager.State.SPLIT, "durum SPLIT")
	_check(is_equal_approx(_game.total_mass(), 100.0), "toplam kütle korunur")
	_check(is_equal_approx(_game.drops[0].mass, 50.0) and is_equal_approx(_game.drops[1].mass, 50.0), "50 / 50")
	_check(absf(_game.drops[0].radius() - 70.0 / sqrt(2.0)) < 0.01, "yarıçap kütle (alan) ile orantılı")
	await _frames(150)
	_check(_game.drops.size() == 2, "dokunulmazsa kendiliğinden geri birleşmez")
	_check(_game.merge_system.is_armed(), "ayrıldıktan sonra birleşme hazır")
	await _tap(right_pad)
	_check(_game.drops.size() == 2, "bölünmüşken dokunuş yeni parça üretmez")

	print("\n[Bağımsız kontrol]")
	var l0 := _game.drops[0].position
	var r0 := _game.drops[1].position
	_touch(0, left_pad, true)
	_touch(1, right_pad, true)
	await _swipe({0: Vector2(-60, -150), 1: Vector2(70, 80)}, 12)
	await _frames(60)
	var dl := _game.drops[0].position - l0
	var dr := _game.drops[1].position - r0
	_check(dl.x < -30 and dl.y < -150, "sol parmak sol damlayı sürer %s" % dl)
	_check(dr.x > 30 and dr.y > 60, "aynı anda sağ parmak sağ damlayı sürer %s" % dr)
	_touch(1, _positions[1], false)

	var right_target := _game.drops[1].target
	var left_target := _game.drops[0].target
	await _swipe({0: Vector2(view.x * 0.6, 0)}, 1)
	_check(_game.drops[1].target.x >= _game.drops[0].target.x, "damlalar yer değiştiremez")
	await _swipe({0: Vector2(-view.x * 0.6, 0)}, 1)
	_touch(0, _positions[0], false)
	await _frames(30)

	await _separate(left_pad, right_pad)
	left_target = _game.drops[0].target
	right_target = _game.drops[1].target
	_touch(0, left_pad, true)
	await _swipe({0: Vector2(view.x * 0.55, 0)}, 1)
	_check(_positions[0].x > view.x * 0.5 and _game.drops[0].target.x > left_target.x,
		"sol parmak orta çizgiyi geçse de sol damlada kalır")
	_touch(0, _positions[0], false)
	await _separate(left_pad, right_pad)

	left_target = _game.drops[0].target
	_touch(0, left_pad, true)
	_touch(1, left_pad + Vector2(40, -40), true)
	await _swipe({1: Vector2(0, -80)}, 4)
	_check(_game.drops[0].target.is_equal_approx(left_target), "aynı yarıdaki ikinci parmak hızı ikiye katlamaz")
	_touch(0, left_pad, false)
	_touch(1, _positions[1], false)
	await _frames(30)

	print("\n[Birleşme]")
	var started := [0]
	var finished := [0]
	_game.merge_system.merge_started.connect(func(_a, _b): started[0] += 1)
	_game.merge_system.merge_finished.connect(func(_a, _b): finished[0] += 1)
	await _separate(left_pad, right_pad)
	_touch(0, left_pad, true)
	_touch(1, right_pad, true)
	var guard := 0
	while _game.state != GameManager.State.SINGLE and guard < 200:
		var gap := _game.drops[1].position - _game.drops[0].position if _game.drops.size() == 2 else Vector2.ZERO
		await _swipe({0: gap.limit_length(12.0), 1: -gap.limit_length(12.0)}, 1)
		guard += 1
	_check(_game.drops.size() == 1, "yaklaştırınca birleşir (%d adım)" % guard)
	_check(started[0] == 1 and finished[0] == 1, "birleşme bir kez tetiklenir")
	_check(is_equal_approx(_game.total_mass(), 100.0), "birleşmede kütle korunur")
	_touch(0, _positions[0], false)
	_touch(1, _positions[1], false)
	await _frames(40)
	_check(_game.drops.size() == 1, "birleşme sonrası parmak kaldırmak yeniden bölmez")
	_check(_game.drops_root.get_child_count() == 1, "fazla damla düğümü silinir")
	_check(_game.drops[0].controllable, "birleşen damla tekrar kontrol edilir")
	_check(absf(_game.drops[0].visual_radius - 70.0) < 1.0, "görsel boyut büyük damlaya oturur")

	print("\n[Kenarda bölünme]")
	for side in [-1.0, 1.0]:
		await _drag_once(left_pad, Vector2(3000.0 * side, 0))
		await _frames(90)
		await _tap(left_pad)
		await _frames(90)
		_check(_game.drops.size() == 2 and _all_inside(), "kenarda (%d) iki parça da ekranda" % int(side))
		await _force_merge()
		_check(_game.drops.size() == 1, "kenar sonrası birleşir")
	await _recenter()

	print("\n[Dayanıklılık: 40 bölme-birleşme]")
	var cycles := 0
	for i in 40:
		await _frames(20)
		await _tap(left_pad)
		if _game.drops.size() != 2:
			break
		await _frames(45)
		await _force_merge()
		if _game.drops.size() != 1 or absf(_game.total_mass() - 100.0) > 0.001:
			break
		cycles += 1
	_check(cycles == 40, "40 döngü hatasız (%d), kütle %.4f" % [cycles, _game.total_mass()])

	print("\n[Kütle oranı sınırı]")
	await _frames(30)
	_check(not _game.try_split(0.95), "10 birimden küçük parça reddedilir")
	_check(_game.try_split(0.7), "SplitSystem 70/30 oranını kabul eder")
	_check(is_equal_approx(_game.total_mass(), 100.0), "70/30'da kütle korunur")

	_completed = true
	print("\nSONUÇ: %d geçti, %d kaldı" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, text: String) -> void:
	if ok:
		_passes += 1
	else:
		_failures += 1
	print("  %s  %s" % ["GEÇTİ" if ok else "KALDI", text])


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	_positions[index] = at
	root.push_input(event, true)


## moves: parmak -> toplam yer değiştirme; `steps` kareye yayılır, parmaklar aynı anda hareket eder.
func _swipe(moves: Dictionary, steps: int) -> void:
	for s in steps:
		for index in moves:
			var event := InputEventScreenDrag.new()
			event.index = index
			event.relative = moves[index] / float(steps)
			_positions[index] += event.relative
			event.position = _positions[index]
			root.push_input(event, true)
		await physics_frame


func _drag_once(from: Vector2, by: Vector2) -> void:
	_touch(0, from, true)
	await _swipe({0: by}, 2)
	_touch(0, _positions[0], false)


func _tap(at: Vector2) -> void:
	_touch(0, at, true)
	await physics_frame
	_touch(0, at, false)
	await _frames(2)


func _recenter() -> void:
	var view := root.get_visible_rect().size
	_game.drops[0].teleport(Vector2(view.x * 0.5, view.y * 0.65))
	await _frames(3)


func _separate(left_pad: Vector2, right_pad: Vector2) -> void:
	_touch(0, left_pad, true)
	_touch(1, right_pad, true)
	await _swipe({0: Vector2(-110, 0), 1: Vector2(110, 0)}, 8)
	_touch(0, _positions[0], false)
	_touch(1, _positions[1], false)
	await _frames(40)


func _force_merge() -> void:
	var guard := 0
	while _game.state != GameManager.State.SINGLE and guard < 300:
		if _game.drops.size() == 2 and not _game.merge_system.is_merging():
			var middle := (_game.drops[0].position + _game.drops[1].position) * 0.5
			_game.drops[0].target = middle
			_game.drops[1].target = middle
		await physics_frame
		guard += 1


func _all_inside() -> bool:
	for drop in _game.drops:
		var allowed := drop.bounds.grow(-drop.radius() + 0.5)
		if not allowed.has_point(drop.position):
			return false
	return true
