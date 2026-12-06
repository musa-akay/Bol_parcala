class_name SfxPlayer
extends Node
## Ses dosyası olmadan, açılışta üretilen sıvı efektleri.

const RATE := 22050

var enabled := true

var _split_player: AudioStreamPlayer
var _merge_player: AudioStreamPlayer
var _pickup_player: AudioStreamPlayer
var _lose_player: AudioStreamPlayer
var _break_player: AudioStreamPlayer
var _near_player: AudioStreamPlayer


func _ready() -> void:
	_split_player = _make_player(_make_blop(520.0, 190.0, 0.14, 0.0))
	_merge_player = _make_player(_make_blop(210.0, 640.0, 0.26, 0.35))
	_pickup_player = _make_player(_make_blop(700.0, 1250.0, 0.11, 0.2))
	_lose_player = _make_player(_make_blop(260.0, 55.0, 0.38, 0.5))
	_break_player = _make_player(_make_blop(150.0, 90.0, 0.2, 0.9))
	_near_player = _make_player(_make_blop(900.0, 1600.0, 0.09, 0.15))


func play_near() -> void:
	_play(_near_player)


func play_break() -> void:
	_play(_break_player)


func play_split() -> void:
	_play(_split_player)


func play_merge() -> void:
	_play(_merge_player)


func play_pickup() -> void:
	_play(_pickup_player)


func play_lose() -> void:
	_play(_lose_player)


func _play(player: AudioStreamPlayer) -> void:
	if enabled:
		player.pitch_scale = randf_range(0.96, 1.04)
		player.play()


func _make_player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -6.0
	add_child(player)
	return player


## Frekansı kayan sinüs ("blop"); harmonic > 0 ise parlak bir üst ton ekler.
func _make_blop(from_hz: float, to_hz: float, seconds: float, harmonic: float) -> AudioStreamWAV:
	var count := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, sqrt(t)) / RATE
		var envelope := minf(t * 25.0, 1.0) * pow(1.0 - t, 2.0)
		var sample := (sin(phase) + harmonic * sin(phase * 2.0)) / (1.0 + harmonic)
		data.encode_s16(i * 2, int(sample * envelope * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
