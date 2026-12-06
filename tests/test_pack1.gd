extends SceneTree
## Duraklatma, kıl payı, kombo ve efekt testi.
## Çalıştırma:
##   godot --headless --fixed-fps 60 --path . -s res://tests/test_pack1.gd

var _game: GameManager
var _ui: UIManager
var _failures := 0
var _passes := 0
var _completed := false


func _initialize() -> void:
	_run()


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
	_ui = main.get_node("UI/UIManager")
	var view := root.get_visible_rect().size

	print("\n[Duraklatma]")
	_game.set_paused(true)
	_check(not _game.paused, "menüde duraklatılamaz")
	_game.start_game()
	await _frames(150)
	_check(_ui._pause_button.visible and not _ui._pause.visible, "oyunda duraklat düğmesi görünür")
	_check(_game.input.blocked_area.has_point(_ui._pause_button.get_rect().get_center()),
		"düğme alanı oyun dokunuşu sayılmaz")
	var corner := _ui._pause_button.get_rect().get_center()
	_touch(corner, true)
	await _frames(2)
	_touch(corner, false)
	await _frames(3)
	_check(_game.drops.size() == 1, "düğmenin üstüne basmak damlayı bölmez")
	_game.set_paused(true)
	var score := _game.score.score
	var row_y: float = _game.spawner.obstacles[0].position.y
	var at := _game.drops[0].position
	await _frames(120)
	_check(_game.score.score == score and _game.spawner.obstacles[0].position.y == row_y
		and _game.drops[0].position == at, "duraklayınca skor, engel ve damla durur")
	_check(_ui._pause.visible and not _ui._pause_button.visible, "duraklatma ekranı açılır")
	_check(not _game.try_split(), "duraklamada bölünemez")
	_game._go_back()
	await _frames(20)
	_check(not _game.paused and _game.spawner.obstacles[0].position.y > row_y, "geri tuşu oyunu sürdürür")
	_game._go_back()
	_check(_game.paused, "oyunda geri tuşu duraklatır")
	_game.score.add(900)
	_game.open_menu()
	_check(not _game.paused and _game.phase == GameManager.Phase.MENU and not _ui._pause.visible
		and _game.score.best >= 900, "duraklamadan menüye dönülür, rekor kaydedilir")

	print("\n[Kombo]")
	await _fresh()
	_game._on_obstacle_passed(null)
	_check(_game.combo == 1, "başlangıçta çarpan x1")
	for expected in [2, 3, 4, 5, 5]:
		await _split_pass_merge()
		_check(_game.combo == expected, "bölün-geç-birleş sonrası x%d" % expected)
	var before := _game.score.score
	_game._on_obstacle_passed(null)
	_check(_game.score.score - before == GameManager.PASS_POINTS * 5, "sıra puanı çarpanla gelir")
	for i in GameManager.COMBO_ROWS - 1:
		_game._on_obstacle_passed(null)
	_check(_game.combo == 1, "%d sıra yenilenmezse kombo biter" % GameManager.COMBO_ROWS)

	await _fresh()
	await _split_pass_merge()
	await _frames(30)
	_game.try_split()
	await _frames(40)
	_game.lose_drop(_game.drops[1])
	_check(_game.combo == 1, "parça kaybedince kombo sıfırlanır")

	await _fresh()
	_game.try_split()
	await _frames(70)
	await _merge()
	_check(_game.combo == 1, "sıra geçmeden birleşmek kombo vermez")

	print("\n[Kıl payı]")
	for case in [[6.0, true], [40.0, false]]:
		await _fresh()
		var drop := _game.drops[0]
		var reach := drop.radius() * GameManager.HIT_FACTOR
		var row := ObstacleBase.new()
		var edge: float = drop.position.x - reach - case[0]
		row.add_solid(edge - 200.0, edge)
		row.position = Vector2(0, drop.position.y - 260.0)
		_game.spawner.add_child(row)
		_game.spawner.obstacles.append(row)
		before = _game.score.score
		var travelled := _game.distance_travelled
		var slowed := false
		var guard := 0
		while not row.passed and guard < 200:
			await physics_frame
			slowed = slowed or _game._slow > 0.0
			guard += 1
		var gained := _game.score.score - before \
			- int((_game.distance_travelled - travelled) / ScoreManager.PIXELS_PER_POINT)
		var wanted: int = GameManager.PASS_POINTS + (GameManager.NEAR_POINTS if case[1] else 0)
		_check(row.passed and absi(gained - wanted) <= 1 and slowed == case[1],
			"%d px yakından geçiş: kıl payı %s (+%d)" % [int(case[0]), "var" if case[1] else "yok", gained])

	var cracked := CrackedWall.new()
	cracked.build(view.x)
	var in_middle := Vector2(view.x * 0.5, 100.0)
	var whole := cracked.clearance(in_middle, 20.0)
	cracked.broken = true
	_check(whole < cracked.clearance(in_middle, 20.0), "kırık panel yakınlık sayılmaz")
	cracked.free()

	print("\n[Efektler]")
	await _fresh()
	_game.try_split()
	await _frames(60)
	_game.lose_drop(_game.drops[1])
	var frozen_at := _game.drops[0].position
	_game.drops[0].target += Vector2(80, 0)
	await physics_frame
	await process_frame
	_check(_game.drops[0].position == frozen_at, "çarpınca kısa donma")
	_check(_game.effects._shake > 0.0 and not _game.effects._dots.is_empty(), "sarsıntı ve leke oluşur")
	await _frames(60)
	_check(_game.drops[0].position != frozen_at and _game.effects._shake == 0.0
		and _game.spawner.position == Vector2.ZERO, "donma biter, sarsıntı söner")

	print("\n[Boşlukla yeniden başlatma]")
	await _fresh()
	_game.lose_drop(_game.drops[0])
	await _space()
	_check(_game.phase == GameManager.Phase.GAME_OVER, "sonuç ekranı gelmeden boşluk başlatmaz")
	for i in 90:
		await process_frame
	await _space()
	await _frames(20)
	_check(_game.phase == GameManager.Phase.PLAYING and _game.drops.size() == 1,
		"sonuç ekranında boşluk yeni oyun başlatır, damla bölünmez")
	await _space()
	await _frames(20)
	_check(_game.drops.size() == 2, "oyunda boşluk yine böler")

	DirAccess.remove_absolute("user://test_save.cfg")
	_completed = true
	print("\nSONUÇ: %d geçti, %d kaldı" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)


func _split_pass_merge() -> void:
	await _frames(30)
	_game.try_split()
	await _frames(70)
	_game._on_obstacle_passed(null)
	await _merge()


func _merge() -> void:
	var guard := 0
	while _game.state != GameManager.State.SINGLE and guard < 400:
		if _game.drops.size() == 2 and not _game.merge_system.is_merging():
			var middle := (_game.drops[0].position + _game.drops[1].position) * 0.5
			_game.drops[0].target = middle
			_game.drops[1].target = middle
		await physics_frame
		guard += 1


func _space() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_SPACE
		event.keycode = KEY_SPACE
		event.pressed = pressed
		root.push_input(event, true)
		await physics_frame


func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _check(ok: bool, text: String) -> void:
	if ok:
		_passes += 1
	else:
		_failures += 1
	print("  %s  %s" % ["GEÇTİ" if ok else "KALDI", text])


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _fresh() -> void:
	_game.start_game()
	_game.spawner.enabled = false
	await _frames(5)
