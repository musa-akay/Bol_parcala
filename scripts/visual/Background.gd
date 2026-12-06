class_name Background
extends Node2D
## Koyu zemin ve aşağı akan iki katman ışık zerresi (ileri hareket hissi).

const TOP := Color(0.030, 0.040, 0.078)
const BOTTOM := Color(0.060, 0.078, 0.140)
const SPECK_COUNT := 46

var speed := 420.0
var _specks: Array[Dictionary] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in SPECK_COUNT:
		var depth := rng.randf_range(0.25, 1.0)
		_specks.append({"x": rng.randf(), "y": rng.randf(), "depth": depth})


func _process(delta: float) -> void:
	var height := get_viewport_rect().size.y
	for speck in _specks:
		speck.y = fposmod(speck.y + speed * speck.depth * delta / height, 1.0)
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(view.x, 0), view, Vector2(0, view.y)]),
		PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))
	for speck in _specks:
		var depth: float = speck.depth
		var at := Vector2(speck.x * view.x, speck.y * view.y)
		var tone := Color(0.45, 0.65, 1.0, 0.07 + depth * 0.17)
		draw_line(at, at + Vector2(0, 6.0 + depth * depth * 38.0), tone, 1.0 + depth * 2.0, true)
