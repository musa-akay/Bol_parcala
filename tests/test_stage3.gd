extends SceneTree
## Aşama 3 testi: lazer, dar tünel, mıknatıs, girdap.
## Çalıştırma:
##   godot --headless --fixed-fps 60 --path . -s res://tests/test_stage3.gd

var _game: GameManager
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
	var view := root.get_visible_rect().size
	var full := PlayerDrop.radius_for_mass(100.0) * GameManager.HIT_FACTOR
	var half := PlayerDrop.radius_for_mass(50.0) * GameManager.HIT_FACTOR

	print("\n[Lazer]")
	var laser := LaserGate.new()
	laser.build(view.x)
	var lowest := view.x
	var highest := 0.0
	var always_open := true
	for i in 300:
		laser.advance(1.0 / 60.0)
		var x: float = laser.safe_xs[0]
		lowest = minf(lowest, x)
		highest = maxf(highest, x)
		always_open = always_open and not laser.hits(Vector2(x, 0), full)
	_check(always_open, "açıklık her an 100 kütleyi geçirir")
	_check(highest - lowest > 300.0, "açıklık sağa sola kayar (%d px)" % int(highest - lowest))
	_check(laser.hits(Vector2(laser.safe_xs[0] + LaserGate.GAP, 0), half), "ışın öldürür")
	laser.free()

	await _fresh()
	var live := LaserGate.new()
	var drop := _game.drops[0]
	_place(live, view.x, Vector2(0, drop.position.y - 500.0))
	var guard := 0
	# Sırayı oyunun kendisi aşağı akıtır; test yalnızca damlayı yönlendirir.
	while _game.phase == GameManager.Phase.PLAYING and not live.passed and guard < 300:
		drop.target = Vector2(live.safe_xs[0], view.y * 0.7)
		await physics_frame
		guard += 1
	_check(_game.phase == GameManager.Phase.PLAYING, "açıklığı takip eden damla geçer")

	print("\n[Dar tünel]")
	var all_centers := true
	for ratio in Tunnel.CENTERS:
		var tunnel := Tunnel.new()
		tunnel.center_ratio = ratio
		tunnel.build(view.x)
		var middle: float = tunnel.safe_xs[0]
		all_centers = all_centers and not tunnel.hits(Vector2(middle, 0), full) \
			and not tunnel.hits(Vector2(middle - 45.0, 0), half) \
			and not tunnel.hits(Vector2(middle + 45.0, 0), half) \
			and tunnel.hits(Vector2(middle + Tunnel.WIDTH * 0.5, 0), half)
		tunnel.free()
	_check(all_centers, "100 kütle ve yan yana iki 50 sığar; duvar öldürür")

	print("\n[Mıknatıs]")
	for left in [true, false]:
		await _fresh()
		drop = _game.drops[0]
		var magnet := MagnetSpikes.new()
		magnet.from_left = left
		magnet.build(view.x)
		var side := -1.0 if left else 1.0
		var at := Vector2(view.x * 0.5 - side * 100.0, drop.position.y)
		_check(signf(magnet.pull(Vector2(magnet.magnet.x - side * 150.0, 0)).x) == side,
			"%s mıknatıs dikenlere doğru çeker" % ("sol" if left else "sağ"))
		magnet.free()
		drop.teleport(Vector2(at.x, drop.position.y))
		var start_x := drop.position.x
		var pulling := MagnetSpikes.new()
		pulling.from_left = left
		_place(pulling, view.x, Vector2(0, drop.position.y - 190.0))
		await _frames(15)
		_check(_game.phase == GameManager.Phase.PLAYING and (drop.position.x - start_x) * side > 5.0, "parmak sabitken damla kayar")
		_game.open_menu()
		await _frames(2)
		_check(_game.drops[0].pull == Vector2.ZERO, "menüde çekim yok")

	var free_side := MagnetSpikes.new()
	free_side.build(view.x)
	var safe := Vector2(free_side.safe_xs[0], 0)
	_check(not free_side.hits(safe + free_side.pull(safe), full * 0.7), "güvenli noktada çekim yenilebilir")
	free_side.free()

	print("\n[Girdap]")
	for left in [true, false]:
		var vortex := Vortex.new()
		vortex.on_left = left
		vortex.build(view.x)
		var spot := Vector2(vortex.safe_xs[0], 0)
		_check(not vortex.hits(spot, full) and vortex.pull(spot) == Vector2.ZERO,
			"%s girdapta karşı taraf güvenli" % ("sol" if left else "sağ"))
		_check(vortex.hits(vortex.core, half), "çekirdek öldürür")
		var near: Vector2 = vortex.core + Vector2(0, 150)
		var force := vortex.pull(near)
		_check(force.y < 0.0 and absf(force.x) > 5.0, "içeri çeker ve döndürür")
		vortex.free()

	print("\n[Üretici]")
	_game.start_game()
	_check(ObstacleSpawner.TUTORIAL.size() == 9 and ObstacleSpawner.Kind.size() == 8, "sekiz tür, dokuz öğretici sıra")
	var bottoms_ok := true
	var spawner := _game.spawner
	for kind in ObstacleSpawner.Kind.values():
		spawner.reset()
		spawner._next_kind = kind
		spawner._spawn_row(view.x, false)
		var row: ObstacleBase = spawner.obstacles.back()
		var bottom := row.position.y + row.thickness * 0.5
		bottoms_ok = bottoms_ok and bottom <= ObstacleSpawner.SPAWN_Y + 44.1
	_check(bottoms_ok, "her sıra ekranın üstünden girer")

	DirAccess.remove_absolute("user://test_save.cfg")
	_completed = true
	print("\nSONUÇ: %d geçti, %d kaldı" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)


func _place(obstacle: ObstacleBase, width: float, at: Vector2) -> void:
	obstacle.build(width)
	obstacle.position = at
	_game.spawner.add_child(obstacle)
	_game.spawner.obstacles.append(obstacle)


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
