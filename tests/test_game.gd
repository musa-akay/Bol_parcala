extends SceneTree
## Menü, oyun amacı (engel, skor, kayıp, oyun sonu) ve engel adaleti testi.
## Çalıştırma:
##   godot --fixed-fps 60 --disable-vsync --path . -s res://tests/test_game.gd

const SAVE := "user://test_save.cfg"
const BOT_RUNS := 4   ## Her oyun pencerede ~50 sn sürer; daha geniş tarama için artır.
const BOT_ROWS := 45

var _main: Node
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


func _load_main() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	_main.get_node("ScoreManager").save_path = SAVE  # gerçek rekora dokunma
	root.add_child(_main)
	await _frames(10)
	_game = _main.get_node("GameManager")
	_ui = _main.get_node("UI/UIManager")


func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	await _load_main()
	var view := root.get_visible_rect().size
	print("Viewport: ", view)

	print("\n[Ana menü]")
	_check(_game.phase == GameManager.Phase.MENU, "oyun ana menüde açılır")
	_check(_find_button("OYNA") != null and _find_button("AYARLAR") != null, "OYNA ve AYARLAR görünür")
	await _frames(240)
	_check(_game.spawner.obstacles.is_empty() and _game.score.score == 0, "menüde engel ve skor yok")
	_check(not _game.try_split(), "menüde bölme yapılamaz")

	print("\n[Ayarlar]")
	await _press("AYARLAR")
	_check(_find_button("GERİ") != null and _find_button("OYNA") == null, "ayarlar ekranı açılır")
	await _press("SES: AÇIK")
	_check(not _game.score.sound_enabled and not _game.sfx.enabled, "ses kapatılır")
	var saved := ConfigFile.new()
	saved.load(SAVE)
	_check(saved.get_value("settings", "sound", true) == false, "ses ayarı kaydedilir")
	await _press("TİTREŞİM: AÇIK")
	_check(not _game.score.vibration_enabled, "titreşim kapatılır")
	await _press("GERİ")
	_check(_find_button("OYNA") != null, "GERİ menüye döner")

	print("\n[Oyun başlangıcı]")
	await _press("OYNA")
	_check(_game.phase == GameManager.Phase.PLAYING, "OYNA oyunu başlatır")
	_check(_game.drops.size() == 1, "düğmeye dokunmak damlayı bölmez")
	await _frames(200)
	_check(_game.spawner.obstacles.size() > 0, "engeller gelmeye başlar")
	_check(_game.score.score > 0, "ilerledikçe skor artar")

	print("\n[Dikene çarpma ve oyun sonu]")
	_game.start_game()
	_game.spawner.enabled = false
	await _frames(30)
	_game.score.add(37)
	_wall_over(_game.drops[0])
	await _frames(3)
	_check(_game.phase == GameManager.Phase.GAME_OVER and _game.drops.is_empty(), "tek damla çarpınca oyun biter")
	var final_score := _game.score.score
	_check(_find_button("TEKRAR OYNA") == null, "sonuç düğmeleri hemen çıkmaz")
	await _wait_seconds(1.2)
	_check(_find_button("TEKRAR OYNA") != null and _find_button("ANA MENÜ") != null, "oyun sonu ekranı gelir")
	_check(_game.score.score == final_score and _game.score.best == final_score, "skor donar, en yüksek skor olur")
	saved = ConfigFile.new()
	saved.load(SAVE)
	_check(int(saved.get_value("score", "best", 0)) == final_score, "rekor diske yazılır")
	await _press("TEKRAR OYNA")
	_check(_game.phase == GameManager.Phase.PLAYING and _game.drops.size() == 1 \
		and is_equal_approx(_game.total_mass(), 100.0) and _game.score.score < 5 \
		and _game.spawner.obstacles.is_empty(), "TEKRAR OYNA temiz başlatır")
	_wall_over(_game.drops[0])
	await _wait_seconds(1.2)
	await _press("ANA MENÜ")
	_check(_game.phase == GameManager.Phase.MENU and _game.drops.size() == 1, "ANA MENÜ döner")

	print("\n[Kayıt kalıcılığı]")
	var best_before := _game.score.best
	_main.queue_free()
	await _frames(5)
	await _load_main()
	_check(_game.score.best == best_before and not _game.score.sound_enabled, "yeniden açılışta rekor ve ayar korunur")

	print("\n[Bir parça kaybolunca]")
	for lost in [0, 1]:
		await _fresh_game()
		_game.try_split()
		await _frames(60)
		var keeper: PlayerDrop = _game.drops[1 - lost]
		# Önce kaybolacak tarafın parmağı, sonra kalanın parmağı basılır.
		var pads := [Vector2(view.x * 0.25, view.y * 0.9), Vector2(view.x * 0.75, view.y * 0.9)]
		_touch(lost, pads[lost], true)
		_touch(1 - lost, pads[1 - lost], true)
		_game.lose_drop(_game.drops[lost])
		await _frames(3)
		_check(_game.phase == GameManager.Phase.PLAYING and _game.drops.size() == 1 \
			and _game.drops[0] == keeper and _game.state == GameManager.State.SINGLE,
			"%s parça kaybolunca diğeri yaşar" % ["sol", "sağ"][lost])
		_check(is_equal_approx(_game.total_mass(), 50.0), "kalan kütle 50")
		var before := keeper.target
		_drag(1 - lost, pads[1 - lost], Vector2(0, -60))
		_check(keeper.target.y < before.y - 40.0, "kalan parçanın parmağı kontrolü sürdürür")
		_touch(0, pads[0], false)
		_touch(1, pads[1], false)

	print("\n[Birleşme sırasında kayıp]")
	await _fresh_game()
	_game.try_split()
	await _frames(70)
	var middle := (_game.drops[0].position + _game.drops[1].position) * 0.5
	var guard := 0
	while _game.state != GameManager.State.MERGING and guard < 200:
		for drop in _game.drops:
			drop.target = middle
		await physics_frame
		guard += 1
	_game.lose_drop(_game.drops[1])
	await _frames(40)
	_check(_game.drops.size() == 1 and _game.drops[0].controllable and not _game.merge_system.is_merging(),
		"birleşme güvenle iptal olur")

	print("\n[Dar kapı]")
	var gate := TwinGate.new()
	gate.build(view.x)
	var big := PlayerDrop.radius_for_mass(100.0) * GameManager.HIT_FACTOR
	var half := PlayerDrop.radius_for_mass(50.0) * GameManager.HIT_FACTOR
	var door := Vector2(gate.safe_xs[0], 0.0)
	_check(gate.hits(door, big) and gate.is_too_wide(big), "100 kütle kapıya sığmaz")
	_check(not gate.hits(door, half) and not gate.is_too_wide(half), "50 kütle kapıdan geçer")
	_check(gate.hits(Vector2(view.x * 0.5, 0.0), half), "kapılar dışındaki duvar öldürür")
	gate.free()

	print("\n[Puanlama]")
	await _fresh_game()
	var base := _game.score.score
	_game._on_obstacle_passed(null)
	_check(_game.score.score - base == 10, "tek damlayla sıra geçmek +10")
	_game.try_split()
	await _frames(70)
	base = _game.score.score
	_game._on_obstacle_passed(null)
	var gained := _game.score.score - base
	_check(gained == 15, "bölünmüş geçiş +15 (%d)" % gained)
	var merge_points := [0]
	_game.merge_system.merge_finished.connect(func(_a, _b): merge_points[0] += 1)
	base = _game.score.score
	var distance_before := _game.distance_travelled
	await _force_merge()
	var from_distance := int((_game.distance_travelled - distance_before) / ScoreManager.PIXELS_PER_POINT)
	gained = _game.score.score - base
	_check(merge_points[0] == 1 and gained >= 25 + from_distance and gained <= 26 + from_distance,
		"geçiş sonrası birleşme +25")

	print("\n[Kütle damlacığı]")
	await _fresh_game()
	_game.try_split()
	await _frames(60)
	_game.lose_drop(_game.drops[1])
	await _frames(15)  # çarpma donması bitsin
	for expected in [75.0, 100.0, 100.0]:
		var pickup := MassPickup.new()
		pickup.position = _game.drops[0].position
		_game.spawner.add_child(pickup)
		_game.spawner.pickups.append(pickup)
		await _frames(3)
		_check(is_equal_approx(_game.total_mass(), expected), "damlacık sonrası kütle %d" % int(expected))

	print("\n[Menüye dönüş]")
	_game.score.add(5000)
	_game.open_menu()
	_check(_game.score.best >= 5000, "yarıda bırakılan oyunun rekoru kaydedilir")

	await _bot_test()

	DirAccess.remove_absolute(SAVE)
	_completed = true
	print("\nSONUÇ: %d geçti, %d kaldı" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)


## Kusursuz bilgiye sahip basit bot: rastgele üretilen sıralar her zaman geçilebilir mi?
func _bot_test() -> void:
	print("\n[Engel adaleti: %d rastgele oyun, %d'er sıra]" % [BOT_RUNS, BOT_ROWS])
	var cleared := 0
	var twin_repeat := false
	var triple := false
	_game.spawner.enabled = true
	var runs := BOT_RUNS
	for argument in OS.get_cmdline_user_args():  # ör. -- --bot=20
		if argument.begins_with("--bot="):
			runs = int(argument.trim_prefix("--bot="))
	for run in runs:
		var started := Time.get_ticks_msec()
		_game.start_game()
		_game.spawner.rng.seed = 1000 + run
		var kinds: Array = []
		var counted := 0
		var steps := 0
		while _game.phase == GameManager.Phase.PLAYING and _game.rows_passed < BOT_ROWS and steps < 12000:
			if _game.spawner.spawned > counted:
				counted = _game.spawner.spawned
				kinds.append(_game.spawner.obstacles.back().get_script())
			_bot_step()
			await physics_frame
			steps += 1
		for i in range(1, kinds.size()):
			var gates := [TwinGate, CrackedWall, LaserGate, Tunnel]
			twin_repeat = twin_repeat or (kinds[i] in gates and kinds[i - 1] in gates)
			if i >= 2:
				triple = triple or (kinds[i] == kinds[i - 1] and kinds[i] == kinds[i - 2])
		if _game.rows_passed >= BOT_ROWS:
			cleared += 1
			print("    oyun %d tamam: skor %d, %d kare, %.1f sn" % [run, _game.score.score, steps,
				(Time.get_ticks_msec() - started) / 1000.0])
		else:
			print("    oyun %d: %d. sırada kaldı" % [run, _game.rows_passed])
	_check(cleared == runs, "bot %d/%d oyunda %d sırayı geçti" % [cleared, runs, BOT_ROWS])
	_check(not twin_repeat, "iki kapılı duvar art arda gelmez")
	_check(not triple, "aynı tür üç kez üst üste gelmez")


func _bot_step() -> void:
	var next: ObstacleBase = null
	for obstacle in _game.spawner.obstacles:
		if not obstacle.passed:
			next = obstacle
			break
	if next == null:
		return
	var height := root.get_visible_rect().size.y * 0.70
	var drops := _game.drops
	# Tek ve ağır damla çatlak panelin ortasından geçer.
	if next is CrackedWall and drops.size() == 1 and CrackedWall.can_break(drops[0].mass):
		drops[0].target = Vector2(root.get_visible_rect().size.x * 0.5, height)
		return
	if next is TwinGate:
		if drops.size() == 1 and next.is_too_wide(drops[0].radius() * GameManager.HIT_FACTOR, drops[0].mass):
			_game.try_split()
			return
		if drops.size() == 2:
			for i in 2:
				drops[i].target = Vector2(next.safe_xs[i], height)
			return
	# Tek boşluğa yönel; ikiliyse aynı noktada birleşirler.
	var goal: float = next.safe_xs[0]
	if drops.size() == 1:
		for x in next.safe_xs:
			if absf(x - drops[0].position.x) < absf(goal - drops[0].position.x):
				goal = x
	for drop in drops:
		drop.target = Vector2(goal, height)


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


## Arayüz zamanlayıcıları kare süresiyle ilerler; sabit 60 FPS varsayılır.
func _wait_seconds(seconds: float) -> void:
	for i in int(seconds * 60):
		await process_frame


func _fresh_game() -> void:
	_game.start_game()
	_game.spawner.enabled = false
	await _frames(5)


## Damlanın tam üstüne bir diken duvarı koyar.
func _wall_over(drop: PlayerDrop) -> void:
	var wall := ObstacleBase.new()
	wall.add_solid(drop.position.x - 20.0, drop.position.x + 20.0)
	wall.position = Vector2(0, drop.position.y)
	_game.spawner.add_child(wall)
	_game.spawner.obstacles.append(wall)


func _force_merge() -> void:
	var guard := 0
	while _game.state != GameManager.State.SINGLE and guard < 300:
		if _game.drops.size() == 2 and not _game.merge_system.is_merging():
			var middle := (_game.drops[0].position + _game.drops[1].position) * 0.5
			_game.drops[0].target = middle
			_game.drops[1].target = middle
		await physics_frame
		guard += 1


func _find_button(text: String, node: Node = null) -> Button:
	if node == null:
		node = _ui
	if node is Button and node.text == text and node.is_visible_in_tree():
		return node
	for child in node.get_children():
		var found := _find_button(text, child)
		if found != null:
			return found
	return null


## Düğmeye gerçek dokunuş: Input -> fare taklidi -> arayüz.
func _press(text: String) -> void:
	await _wait_seconds(0.1)
	var button := _find_button(text)
	if button == null:
		_check(false, "düğme bulunamadı: " + text)
		return
	var at := root.get_final_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
	await _wait_seconds(0.1)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, from: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = from + by
	event.relative = by
	root.push_input(event, true)
