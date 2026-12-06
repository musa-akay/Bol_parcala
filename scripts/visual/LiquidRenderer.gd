class_name LiquidRenderer
extends Node2D
## Damlaları tek shader ile çizer. Yalnızca damlaları çevreleyen dikdörtgen boyanır;
## tam ekran geçişi yapılmadığı için düşük cihazlarda ucuzdur.

const MARGIN := 80.0
const BLEND_K := 42.0

var drops: Array[PlayerDrop] = []
var _rect := Rect2()
var _clock := 0.0


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, 1000.0)
	var shader_material := material as ShaderMaterial
	if drops.is_empty() or shader_material == null:
		_rect = Rect2()
		queue_redraw()
		return

	shader_material.set_shader_parameter("blob_count", mini(drops.size(), 2))
	shader_material.set_shader_parameter("clock", _clock)
	shader_material.set_shader_parameter("blend_k", BLEND_K)
	var first := true
	for i in mini(drops.size(), 2):
		var drop := drops[i]
		var suffix := "_a" if i == 0 else "_b"
		var at := drop.render_position()
		shader_material.set_shader_parameter("center" + suffix, at)
		shader_material.set_shader_parameter("radius" + suffix, drop.visual_radius)
		shader_material.set_shader_parameter("axis" + suffix, drop.stretch_axis)
		shader_material.set_shader_parameter("stretch" + suffix, drop.stretch)
		shader_material.set_shader_parameter("wobble" + suffix, drop.wobble)
		shader_material.set_shader_parameter("phase" + suffix, drop.wobble_phase)
		shader_material.set_shader_parameter("color" + suffix, drop.color)
		var extent := Vector2.ONE * (drop.visual_radius * 1.6 + MARGIN)
		var box := Rect2(at - extent, extent * 2.0)
		_rect = box if first else _rect.merge(box)
		first = false
	queue_redraw()


func _draw() -> void:
	if _rect.has_area():
		draw_rect(_rect, Color.WHITE)
