extends SceneTree
## Aşama 2 testi: basılı tutarak oran seçme, dengesiz bölünme, kütleye bağlı
## boyut/hız ve çatlak duvar. Gerçek dokunuş olayları gönderir.
## Çalıştırma:
##   godot --fixed-fps 60 --disable-vsync --path . -s res://tests/test_stage2.gd

var _game: GameManager
var _failures := 0
var _passes := 0
var _completed := false
var _positions: Dictionary = {}
var _left_pad: Vector2
var _right_pad: Vector2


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
	var view := root.get_visible_rect().size
	_left_pad = Vector2(view.x * 0.2, view.y * 0.92)
	_right_pad = Vector2(view.x * 0.8, view.y * 0.92)
	print("Viewport: ", view)

	print("\n[Basılı tutarak oran seçme]")
	# [tutma süresi (kare), beklenen büyük parça]
	for case in [[27, 60], [51, 70], [75, 80], [99, 90], [123, 80]]:
		for side in 2:
			await _fresh()
			var pad := _left_pad if side == 0 else _right_pad
			_touch(0, pad, true)
			await _frames(case[0])
			var preview := _game.charge_preview()
			_touch(0, pad, false)
			await _frames(2)
			var big: float = case[1]
			var expected := [big, 100.0 - big] if side == 0 else [100.0 - big, big]
			var ok := _game.drops.size() == 2 and not preview.is_empty() \
				and absf(_game.drops[0].mass - expected[0]) < 0.01 \
				and absf(_game.drops[1].mass - expected[1]) < 0.01 \
				and absf(preview.left_mass - expected[0]) < 0.01 \
				and absf(_game.total_mass() - 100.0) < 0.001
			_check(ok, "%s yarı, %d kare: %d / %d (önizleme aynı, kütle korunur)" \
				% [["sol", "sağ"][side], case[0], expected[0], expected[1]])

	await _fresh()
	await _tap(_right_pad)
	_check(_game.drops.size() == 2 and is_equal_approx(_game.drops[0].mass, 50.0), "kısa dokunuş hâlâ 50 / 50")

	await _fresh()
	_touch(0, _left_pad, true)
	await _frames(10)
	_check(_game.charge_preview().is_empty(), "kısa basışta oran göstergesi çıkmaz")
	await _frames(40)
	_check(not _game.charge_preview().is_empty() and _game.drops.size() == 1, "parmak basılıyken bölünmez, gösterge çıkar")
	await _swipe({0: Vector2(0, -60)}, 4)
	_check(_game.charge_preview().is_empty(), "sürükleyince vazgeçilir")
	_touch(0, _positions[0], false)
	await _frames(3)
	_check(_game.drops.size() == 1, "vazgeçince bölünmez")

	await _fresh()
	var start := _game.drops[0].target
	_touch(0, _left_pad, true)
	await _swipe({0: Vector2(60, 0)}, 4)
	await _frames(40)
	_check(_game.charge_preview().is_empty(), "yönlendiren parmak dursa da oran seçmez")
	_touch(1, _right_pad, true)
	await _frames(51)
	_touch(1, _right_pad, false)
	await _frames(2)
	_check(_game.drops.size() == 2 and is_equal_approx(_game.drops[1].mass, 70.0),
		"bir parmak yönlendirirken diğeri oran seçip böler")
	_touch(0, _positions[0], false)

	print("\n[Önizleme gerçek sonuçla aynı]")
	await _fresh()
	_touch(0, _left_pad, true)
	await _frames(99)
	var plan := _game.charge_preview()
	_touch(0, _left_pad, false)
	_check(is_equal_approx(_game.drops[0].target.x, plan.left_x) \
		and is_equal_approx(_game.drops[1].target.x, plan.right_x), "parçalar gösterilen yere gider")
	_check(absf(_game.drops[0].radius() - 70.0 * sqrt(0.9)) < 0.01 \
		and absf(_game.drops[1].radius() - 70.0 * sqrt(0.1)) < 0.01, "90 / 10: boyut kütleyle orantılı")
	await _frames(90)
	_check(_game.drops.size() == 2, "dengesiz parçalar hemen geri yapışmaz")
	await _force_merge()
	_check(_game.drops.size() == 1 and absf(_game.total_mass() - 100.0) < 0.001, "90 / 10 birleşince 100")

	print("\n[Küçük kütle sınırları]")
	await _fresh()
	_game.drops[0].mass = 50.0
	_touch(0, _left_pad, true)
	await _frames(99)
	_touch(0, _left_pad, false)
	await _frames(2)
	_check(_game.drops.size() == 2 and is_equal_approx(_game.drops[0].mass, 40.0) \
		and is_equal_approx(_game.drops[1].mass, 10.0), "50 kütlede en uç oran 40 / 10 ile sınırlanır")
	await _fresh()
	_game.drops[0].mass = 19.0
	_touch(0, _left_pad, true)
	await _frames(40)
	_check(_game.charge_preview().is_empty(), "20 altında gösterge çıkmaz")
	_touch(0, _left_pad, false)
	await _frames(2)
	_check(_game.drops.size() == 1, "20 altında bölünmez")

	print("\n[Kütleye bağlı hız]")
	var times: Array[int] = []
	for mass in [100.0, 70.0, 50.0, 10.0]:
		await _fresh()
		var drop := _game.drops[0]
		drop.mass = mass
		drop.teleport(Vector2(150.0, view.y * 0.65))
		drop.target = Vector2(450.0, view.y * 0.65)
		var frames := 0
		while drop.position.x < 420.0 and frames < 200:
			await physics_frame
			frames += 1
		times.append(frames)
	print("    300 px'in %%90'ı için kare: 100->%d, 70->%d, 50->%d, 10->%d" % times)
	_check(times[0] > times[1] and times[1] > times[2] and times[2] > times[3], "ağır damla daha yavaş, küçük daha hızlı")

	print("\n[Çatlak duvar]")
	var middle := view.x * 0.5
	for mass in [100.0, 70.0]:
		await _fresh()
		_game.drops[0].mass = mass
		var wall := _wall_at(_game.drops[0], middle)
		var before := _game.score.score
		await _frames(3)
		_check(_game.phase == GameManager.Phase.PLAYING and wall.broken and _game.drops.size() == 1,
			"%d kütle duvarı kırar ve yaşar" % int(mass))
		_check(_game.score.score - before >= GameManager.BREAK_POINTS, "kırma puanı verilir")

	await _fresh()
	_game.drops[0].mass = 69.0
	var solid := _wall_at(_game.drops[0], middle)
	await _frames(3)
	_check(_game.phase == GameManager.Phase.GAME_OVER and not solid.broken, "69 kütle kıramaz, yok olur")

	await _fresh()
	_game.drops[0].mass = 100.0
	_wall_at(_game.drops[0], view.x * 0.04)
	await _frames(3)
	_check(_game.phase == GameManager.Phase.GAME_OVER, "ağır damla da panel dışındaki dikene ölür")

	var probe := CrackedWall.new()
	probe.build(view.x)
	var fits_all := true
	for mass in range(10, 101):
		var reach := PlayerDrop.radius_for_mass(mass) * GameManager.HIT_FACTOR
		var through_door := not probe.hits(Vector2(probe.safe_xs[0], 0), reach)
		fits_all = fits_all and (through_door or CrackedWall.can_break(mass))
	_check(fits_all, "10-100 arası her kütlenin bir yolu var")
	_check(not probe.is_too_wide(70.0 * GameManager.HIT_FACTOR, 100.0), "kırabilen damlaya BÖL uyarısı çıkmaz")
	probe.free()

	await _fresh()
	_touch(0, _left_pad, true)
	await _frames(51)
	_touch(0, _left_pad, false)
	await _frames(70)
	var pair_wall := CrackedWall.new()
	pair_wall.build(view.x)
	pair_wall.position = Vector2(0, _game.drops[0].position.y)
	_game.drops[0].teleport(Vector2(middle, pair_wall.position.y))
	_game.drops[1].teleport(Vector2(pair_wall.safe_xs[1], pair_wall.position.y))
	_game.spawner.add_child(pair_wall)
	_game.spawner.obstacles.append(pair_wall)
	await _frames(2)
	_check(_game.drops.size() == 2 and pair_wall.broken, "70 ortadan kırar, 30 yan kapıdan geçer")

	print("\n[Menüde oran seçilemez]")
	_game.open_menu()
	_touch(0, _left_pad, true)
	await _frames(60)
	_check(_game.charge_preview().is_empty(), "menüde gösterge yok")
	_touch(0, _left_pad, false)
	await _frames(2)
	_check(_game.drops.size() == 1, "menüde bölünmez")

	DirAccess.remove_absolute("user://test_save.cfg")
	_completed = true
	print("\nSONUÇ: %d geçti, %d kaldı" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)


# ------------------------------------------------------------------ Yardımcılar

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


## Damlayı x'e taşıyıp tam üstüne çatlak duvar koyar.
func _wall_at(drop: PlayerDrop, x: float) -> CrackedWall:
	var wall := CrackedWall.new()
	wall.build(root.get_visible_rect().size.x)
	wall.position = Vector2(0, drop.position.y)
	drop.bounds.position.x = -100.0
	drop.bounds.size.x = 1000.0
	drop.teleport(Vector2(x, drop.position.y))
	_game.spawner.add_child(wall)
	_game.spawner.obstacles.append(wall)
	return wall


func _force_merge() -> void:
	var guard := 0
	while _game.state != GameManager.State.SINGLE and guard < 300:
		if _game.drops.size() == 2 and not _game.merge_system.is_merging():
			var middle := (_game.drops[0].position + _game.drops[1].position) * 0.5
			_game.drops[0].target = middle
			_game.drops[1].target = middle
		await physics_frame
		guard += 1


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	_positions[index] = at
	root.push_input(event, true)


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


func _tap(at: Vector2) -> void:
	_touch(0, at, true)
	await physics_frame
	_touch(0, at, false)
	await _frames(2)
