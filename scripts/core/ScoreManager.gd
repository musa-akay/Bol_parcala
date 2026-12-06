class_name ScoreManager
extends Node
## Skor, en yüksek skor ve kalıcı ayarlar.

const PIXELS_PER_POINT := 120.0
const MILESTONE := 100

@export var save_path := "user://save.cfg"

var score := 0
var best := 0
var best_at_start := 0
var sound_enabled := true
var vibration_enabled := true

var _distance_left := 0.0


func _ready() -> void:
	load_data()


func reset() -> void:
	score = 0
	_distance_left = 0.0
	best_at_start = best


func add(points: int) -> void:
	score += points


func add_distance(pixels: float) -> void:
	_distance_left += pixels
	while _distance_left >= PIXELS_PER_POINT:
		_distance_left -= PIXELS_PER_POINT
		score += 1


func is_new_record() -> bool:
	return score > best_at_start and best_at_start > 0


func finish() -> void:
	best = maxi(best, score)
	save_data()


## İlerleme çubuğu: önce rekora, rekor yoksa/geçildiyse sonraki 100'lüğe doğru.
func goal() -> Dictionary:
	if best_at_start > 0 and score <= best_at_start:
		return {"text": "HEDEF: REKOR %d" % best_at_start,
			"progress": float(score) / best_at_start}
	var next := (floori(score / float(MILESTONE)) + 1) * MILESTONE
	var prefix := "YENİ REKOR!  •  " if is_new_record() else ""
	return {"text": prefix + "HEDEF: %d" % next,
		"progress": float(score % MILESTONE) / MILESTONE}


func load_data() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		return
	best = int(file.get_value("score", "best", 0))
	sound_enabled = bool(file.get_value("settings", "sound", true))
	vibration_enabled = bool(file.get_value("settings", "vibration", true))


func save_data() -> void:
	var file := ConfigFile.new()
	file.set_value("score", "best", best)
	file.set_value("settings", "sound", sound_enabled)
	file.set_value("settings", "vibration", vibration_enabled)
	var error := file.save(save_path)
	if error != OK:
		push_warning("Kayıt yazılamadı: %s" % error_string(error))
