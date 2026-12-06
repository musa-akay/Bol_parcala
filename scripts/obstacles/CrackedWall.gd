class_name CrackedWall
extends TwinGate
## Ortasında çatlak panel olan çift kapılı duvar.
## - 70 ve üstü kütle paneli kırıp ortadan geçer.
## - Hafif damla panele değerse yok olur; yan kapılardan geçmelidir.
## Yan kapılar yaklaşık 87 kütleye kadar sığdırdığı için her kütlenin bir yolu vardır.

const BREAK_MASS := 70.0
const PANEL_COLOR := Color(1.0, 0.68, 0.20)

var panel := Rect2()
var broken := false


func build(width: float) -> void:
	var left := width * GAP_AT
	var right := width * (1.0 - GAP_AT)
	safe_xs = [left, right]
	add_solid(-40.0, left - GAP * 0.5)
	add_solid(right + GAP * 0.5, width + 40.0)
	panel = Rect2(left + GAP * 0.5, -thickness * 0.5, right - left - GAP, thickness)


static func can_break(mass: float) -> bool:
	return mass >= BREAK_MASS - 0.001


func is_too_wide(hit_radius: float, mass: float = 0.0) -> bool:
	return not broken and not can_break(mass) and super(hit_radius)


func hits(center: Vector2, radius: float) -> bool:
	return super(center, radius) or (not broken and _overlaps_panel(center, radius))


func clearance(center: Vector2, radius: float) -> float:
	var gap := super(center, radius)
	if not broken:
		gap = minf(gap, rect_distance(center - position, panel) - radius)
	return gap


func try_break(center: Vector2, radius: float, mass: float) -> bool:
	if broken or not can_break(mass) or not _overlaps_panel(center, radius):
		return false
	broken = true
	queue_redraw()
	return true


func _overlaps_panel(center: Vector2, radius: float) -> bool:
	var local := center - position
	var nearest := local.clamp(panel.position, panel.end)
	return local.distance_squared_to(nearest) < radius * radius


func _draw() -> void:
	super()
	if broken:
		return
	draw_rect(panel.grow(-3.0), Color(PANEL_COLOR, 0.34))
	draw_rect(panel.grow(-3.0), PANEL_COLOR, false, 3.0)
	# Çatlak çizgileri
	var width := panel.size.x
	for crack in [[0.14, 0.34, 0.22], [0.70, 0.62, 0.86]]:
		var x: float = panel.position.x
		draw_polyline(PackedVector2Array([
			Vector2(x + width * crack[0], panel.position.y + 4.0),
			Vector2(x + width * crack[1], panel.position.y + panel.size.y * 0.55),
			Vector2(x + width * crack[2], panel.end.y - 4.0)]), PANEL_COLOR, 3.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(panel.position.x, 10.0),
		"%d+ KIRAR" % int(BREAK_MASS), HORIZONTAL_ALIGNMENT_CENTER, width, 28, Color.WHITE)
