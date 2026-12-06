class_name UIManager
extends Control
## Ana menü, ayarlar, oyun içi gösterge, duraklatma ve oyun sonu ekranı.
## Düğmeler kodla kurulur; oyun içi gösterge _draw ile çizilir.

const HINT_SINGLE := "Sürükle: yönlendir  •  Dokun: böl  •  Basılı tut: oran seç"
const HINT_SPLIT := "İki başparmakla sürükle   •   Yaklaştır: birleştir"
const HINT_ROWS := 4           ## İpucu yalnızca ilk sıralarda görünür
const RESULT_DELAY := 0.8      ## Yanlışlıkla basılmasın diye sonuç ekranı gecikir

var _game: GameManager
var _zone_alpha := 0.0
var _result_wait := -1.0

var _menu: Control
var _settings: Control
var _result: Control
var _pause: Control
var _pause_button: Button
var _menu_best: Label
var _result_score: Label
var _result_best: Label
var _result_record: Label
var _sound_button: Button
var _vibration_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_menu()
	_build_settings()
	_build_result()
	_build_pause()


func bind(game: GameManager) -> void:
	_game = game
	game.phase_changed.connect(_on_phase_changed)
	game.pause_changed.connect(func(_paused: bool): _refresh_pause())
	resized.connect(_place_pause_button)
	_place_pause_button()


## Oyun sonu ekranı görünür mü? (Gecikme bitmeden yeniden başlatılamaz.)
func is_result_shown() -> bool:
	return _result.visible


## Ayarlar açıksa kapatıp true döner (Android geri tuşu için).
func close_settings() -> bool:
	if not _settings.visible:
		return false
	_settings.hide()
	_menu.show()
	return true


func _open_settings() -> void:
	_refresh_settings()
	_menu.hide()
	_settings.show()


func _on_phase_changed(phase: int) -> void:
	_settings.hide()
	_result.hide()
	_menu.visible = phase == GameManager.Phase.MENU
	_menu_best.text = "EN YÜKSEK SKOR: %d" % _game.score.best
	_result_wait = RESULT_DELAY if phase == GameManager.Phase.GAME_OVER else -1.0
	_refresh_pause()


func _refresh_pause() -> void:
	var playing := _game.phase == GameManager.Phase.PLAYING
	_pause.visible = playing and _game.paused
	_pause_button.visible = playing and not _game.paused
	# Gizliyken o köşeye basmak normal oyun dokunuşudur.
	_game.input.blocked_area = _pause_button.get_rect().grow(10.0) \
		if _pause_button.visible else Rect2()


func _place_pause_button() -> void:
	_pause_button.position = Vector2(size.x - 100.0, 36.0)
	if _game != null:
		_refresh_pause()


func _build_pause() -> void:
	_pause = _screen(0.76)
	var column := _column(_pause, 0.30, 0.85, 24)
	column.add_child(_label("DURAKLATILDI", 60, Color.WHITE))
	column.add_child(_button("DEVAM ET", true, func(): _game.set_paused(false)))
	column.add_child(_button("ANA MENÜ", false, func(): _game.open_menu()))

	_pause_button = _button("II", false, func(): _game.set_paused(true))
	_pause_button.custom_minimum_size = Vector2(72, 72)
	_pause_button.size = Vector2(72, 72)
	_pause_button.hide()
	add_child(_pause_button)


func _show_result() -> void:
	_result_score.text = str(_game.score.score)
	_result_best.text = "EN YÜKSEK SKOR: %d" % _game.score.best
	_result_record.visible = _game.score.is_new_record()
	_result.show()


func _refresh_settings() -> void:
	_sound_button.text = "SES: %s" % ("AÇIK" if _game.score.sound_enabled else "KAPALI")
	_vibration_button.text = "TİTREŞİM: %s" % ("AÇIK" if _game.score.vibration_enabled else "KAPALI")


# ------------------------------------------------------------------ Ekran kurulumu

func _build_menu() -> void:
	_menu = _screen(0.0)
	var title := _column(_menu, 0.09, 0.42, 0)
	title.add_child(_label("BÖL", 150, Color(0.30, 0.92, 1.0)))
	title.add_child(_label("parçala", 86, Color(0.74, 0.54, 1.0)))
	title.add_child(_label("Dikenlerden kaç • Dar kapılarda bölün\nAğırken duvar kır • Rekorunu kır",
		26, Color(0.75, 0.84, 1.0, 0.75)))

	var buttons := _column(_menu, 0.64, 0.97, 22)
	buttons.add_child(_button("OYNA", true, func(): _game.start_game()))
	buttons.add_child(_button("AYARLAR", false, _open_settings))
	_menu_best = _label("", 30, Color(1, 1, 1, 0.8))
	buttons.add_child(_menu_best)


func _build_settings() -> void:
	_settings = _screen(0.82)
	var column := _column(_settings, 0.22, 0.85, 24)
	column.add_child(_label("AYARLAR", 64, Color.WHITE))
	_sound_button = _button("", false, func():
		_game.set_sound(not _game.score.sound_enabled)
		_refresh_settings())
	column.add_child(_sound_button)
	_vibration_button = _button("", false, func():
		_game.set_vibration(not _game.score.vibration_enabled)
		_refresh_settings())
	column.add_child(_vibration_button)
	column.add_child(_button("GERİ", true, func(): close_settings()))


func _build_result() -> void:
	_result = _screen(0.76)
	var column := _column(_result, 0.17, 0.90, 20)
	column.add_child(_label("OYUN BİTTİ", 66, Color(1.0, 0.45, 0.50)))
	column.add_child(_label("SKOR", 28, Color(1, 1, 1, 0.6)))
	_result_score = _label("0", 120, Color.WHITE)
	column.add_child(_result_score)
	_result_record = _label("YENİ REKOR!", 40, MassPickup.TONE)
	column.add_child(_result_record)
	_result_best = _label("", 30, Color(1, 1, 1, 0.8))
	column.add_child(_result_best)
	column.add_child(_button("TEKRAR OYNA", true, func(): _game.start_game()))
	column.add_child(_button("ANA MENÜ", false, func(): _game.open_menu()))


func _screen(dim: float) -> Control:
	var screen := ColorRect.new()
	screen.color = Color(0.02, 0.03, 0.07, dim)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.hide()
	return screen


func _column(parent: Control, top: float, bottom: float, spacing: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", spacing)
	parent.add_child(column)
	column.anchor_left = 0.0
	column.anchor_right = 1.0
	column.anchor_top = top
	column.anchor_bottom = bottom
	return column


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, primary: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(440, 104 if primary else 84)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 42 if primary else 32)
	var fill := Color(0.14, 0.66, 0.92) if primary else Color(1, 1, 1, 0.09)
	var ink := Color(0.02, 0.06, 0.12) if primary else Color.WHITE
	for state_name in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = fill.darkened(0.2) if state_name == "pressed" else fill
		box.set_corner_radius_all(52)
		box.set_border_width_all(2)
		box.border_color = Color(0.55, 0.90, 1.0, 0.55)
		button.add_theme_stylebox_override(state_name, box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(color_name, ink)
	button.pressed.connect(action)
	return button


# ------------------------------------------------------------------ Oyun içi gösterge

func _process(delta: float) -> void:
	if _game == null:
		return
	if _result_wait >= 0.0:
		_result_wait -= delta
		if _result_wait < 0.0:
			_show_result()
	var split := _game.phase == GameManager.Phase.PLAYING \
		and _game.state != GameManager.State.SINGLE
	_zone_alpha = move_toward(_zone_alpha, 1.0 if split else 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if _game == null or _game.phase != GameManager.Phase.PLAYING or _game.paused:
		return
	var view := size
	var font := get_theme_default_font()

	if _zone_alpha > 0.01:
		_draw_zones(view, font)

	for drop in _game.drops:
		if not drop.controllable:
			continue
		_text(font, drop.render_position() + Vector2(-60, 9), str(roundi(drop.mass)), 120, 26,
			Color(1, 1, 1, 0.9))

	_draw_score(view, font)
	_draw_combo(view, font)
	_draw_split_warning(view, font)
	_draw_charge(view, font)

	if _game.rows_passed < HINT_ROWS:
		var hint := HINT_SINGLE if _game.state == GameManager.State.SINGLE else HINT_SPLIT
		_text(font, Vector2(0, view.y - 36), hint, view.x, 22, Color(0.75, 0.84, 1.0, 0.6))


func _draw_score(view: Vector2, font: Font) -> void:
	var goal := _game.score.goal()
	_text(font, Vector2(0, 96), str(_game.score.score), view.x, 72, Color.WHITE)
	var bar := Rect2(view.x * 0.5 - 160, 118, 320, 10)
	draw_rect(bar, Color(1, 1, 1, 0.14))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(goal.progress, 0.0, 1.0), bar.size.y)),
		MassPickup.TONE)
	_text(font, Vector2(0, 160), goal.text, view.x, 22, Color(1, 1, 1, 0.65))


## Kombo çarpanı ve bitmesine kalan sıraları gösteren noktalar.
func _draw_combo(view: Vector2, font: Font) -> void:
	if _game.combo <= 1:
		return
	_text(font, Vector2(0, 208), "KOMBO x%d" % _game.combo, view.x, 38, GameManager.NEAR_COLOR)
	var first := view.x * 0.5 - (GameManager.COMBO_ROWS - 1) * 11.0
	for i in GameManager.COMBO_ROWS:
		var tone := GameManager.NEAR_COLOR if i < _game.combo_rows_left else Color(1, 1, 1, 0.18)
		draw_circle(Vector2(first + i * 22.0, 232.0), 6.0, tone)


## Dar kapı yaklaşırken damla sığmıyorsa uyar.
func _draw_split_warning(view: Vector2, font: Font) -> void:
	if _game.state != GameManager.State.SINGLE or _game.drops.is_empty():
		return
	var drop := _game.drops[0]
	for obstacle in _game.spawner.obstacles:
		if not obstacle.passed and obstacle.position.y > 0.0 \
				and obstacle.position.y < drop.position.y \
				and obstacle.is_too_wide(drop.radius() * GameManager.HIT_FACTOR, drop.mass):
			var pulse := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.012)
			_text(font, Vector2(0, view.y * 0.33), "BÖL!", view.x, 76, Color(TwinGate.GATE_COLOR, pulse))
			return


## Basılı tutarken: oran ve parçaların nereye, hangi boyutta gideceği.
func _draw_charge(view: Vector2, font: Font) -> void:
	var preview := _game.charge_preview()
	if preview.is_empty():
		return
	var y := _game.drops[0].render_position().y
	var pieces := [
		[preview.left_x, preview.left_radius, preview.left_mass, GameManager.COLOR_LEFT],
		[preview.right_x, preview.right_radius, preview.right_mass, GameManager.COLOR_RIGHT]]
	for piece in pieces:
		var at := Vector2(piece[0], y)
		var heavy := CrackedWall.can_break(piece[2])
		var tone: Color = CrackedWall.PANEL_COLOR if heavy else piece[3]
		draw_circle(at, piece[1], Color(tone, 0.12))
		draw_arc(at, piece[1], 0.0, TAU, 40, Color(tone, 0.9), 3.0, true)
		if heavy:
			_text(font, at + Vector2(-80, -piece[1] - 14.0), "KIRAR", 160, 24, tone)
	var label := "%d / %d" % [roundi(preview.left_mass), roundi(preview.right_mass)]
	_text(font, Vector2(0, y - 150.0), label, view.x, 58, Color.WHITE)


func _text(font: Font,at: Vector2, text: String, width: float, font_size: int, color: Color) -> void:
	draw_string(font, at + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size,
		Color(0, 0, 0, 0.45 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _draw_zones(view: Vector2, font: Font) -> void:
	var half := view.x * 0.5
	var top := view.y * 0.42
	var colors := [GameManager.COLOR_LEFT, GameManager.COLOR_RIGHT]
	var names := ["SOL", "SAĞ"]
	for zone in 2:
		var pressed := _game.input.is_zone_pressed(zone)
		var strong := Color(colors[zone], (0.15 if pressed else 0.07) * _zone_alpha)
		var clear := Color(colors[zone], 0.0)
		var x := half * zone
		draw_polygon(
			PackedVector2Array([Vector2(x, top), Vector2(x + half, top),
				Vector2(x + half, view.y), Vector2(x, view.y)]),
			PackedColorArray([clear, clear, strong, strong]))
		draw_string(font, Vector2(x, view.y - 80), names[zone], HORIZONTAL_ALIGNMENT_CENTER,
			half, 24, Color(colors[zone], 0.55 * _zone_alpha))
	draw_dashed_line(Vector2(half, top), Vector2(half, view.y - 66),
		Color(1, 1, 1, 0.14 * _zone_alpha), 2.0, 10.0)
