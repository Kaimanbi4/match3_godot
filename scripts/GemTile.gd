extends Button
class_name GemTile

var gem_type: String = "ruby":
	set(value):
		gem_type = value
		queue_redraw()

var is_selected: bool = false:
	set(value):
		is_selected = value
		queue_redraw()


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	_draw_gem(rect.grow(-8.0))
	if is_selected:
		draw_rect(rect.grow(-3.0), Color(0.13, 0.83, 0.93), false, 3.0)


func _draw_gem(rect: Rect2) -> void:
	match gem_type:
		"ruby":
			_draw_circle_gem(rect, Color(0.92, 0.24, 0.27))
		"emerald":
			_draw_octagon_gem(rect, Color(0.14, 0.74, 0.36))
		"topaz":
			_draw_pear_gem(rect, Color(0.95, 0.62, 0.05))
		"amethyst":
			_draw_marquise_gem(rect, Color(0.63, 0.33, 0.95))
		"sapphire":
			_draw_diamond_gem(rect, Color(0.24, 0.50, 0.95))
		_:
			_draw_circle_gem(rect, Color.DIM_GRAY)


func _draw_circle_gem(rect: Rect2, color: Color) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.42
	draw_circle(c, r, color)
	draw_arc(c, r * 0.95, 0.0, TAU, 48, Color(0, 0, 0, 0.25), 1.6)
	draw_line(c + Vector2(-r * 0.7, 0), c + Vector2(r * 0.7, 0), Color(1, 1, 1, 0.12), 1.2)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.25))


func _draw_octagon_gem(rect: Rect2, color: Color) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var k := rect.size.x * 0.20
	var pts := PackedVector2Array([
		Vector2(x0 + k, y0),
		Vector2(x1 - k, y0),
		Vector2(x1, y0 + k),
		Vector2(x1, y1 - k),
		Vector2(x1 - k, y1),
		Vector2(x0 + k, y1),
		Vector2(x0, y1 - k),
		Vector2(x0, y0 + k),
	])
	draw_colored_polygon(pts, color)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.25), 2.0)
	draw_line(pts[0], pts[4], Color(1, 1, 1, 0.16), 1.2)
	draw_line(pts[1], pts[5], Color(1, 1, 1, 0.14), 1.2)


func _draw_pear_gem(rect: Rect2, color: Color) -> void:
	var cx := rect.get_center().x
	var top := rect.position.y
	var bottom := rect.end.y
	var left := rect.position.x
	var right := rect.end.x
	var pts := PackedVector2Array([
		Vector2(cx, top),
		Vector2(right - 6.0, rect.position.y + rect.size.y * 0.32),
		Vector2(right - 14.0, rect.position.y + rect.size.y * 0.62),
		Vector2(cx, bottom),
		Vector2(left + 14.0, rect.position.y + rect.size.y * 0.62),
		Vector2(left + 6.0, rect.position.y + rect.size.y * 0.32),
	])
	draw_colored_polygon(pts, color)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.25), 2.0)
	draw_line(pts[0], pts[3], Color(1, 1, 1, 0.16), 1.2)
	draw_line(pts[5], pts[1], Color(1, 1, 1, 0.12), 1.2)


func _draw_marquise_gem(rect: Rect2, color: Color) -> void:
	var c := rect.get_center()
	var pts := PackedVector2Array([
		Vector2(c.x, rect.position.y),
		Vector2(rect.end.x, c.y),
		Vector2(c.x, rect.end.y),
		Vector2(rect.position.x, c.y),
	])
	draw_colored_polygon(pts, color)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.25), 2.0)
	draw_line(pts[0], pts[2], Color(1, 1, 1, 0.16), 1.2)
	draw_line(pts[1], pts[3], Color(1, 1, 1, 0.16), 1.2)


func _draw_diamond_gem(rect: Rect2, color: Color) -> void:
	var c := rect.get_center()
	var pts := PackedVector2Array([
		Vector2(c.x, rect.position.y),
		Vector2(rect.end.x, c.y),
		Vector2(c.x, rect.end.y),
		Vector2(rect.position.x, c.y),
	])
	draw_colored_polygon(pts, color)
	draw_line(Vector2(c.x, rect.position.y), Vector2(c.x, rect.end.y), Color(1, 1, 1, 0.2), 1.5)
	draw_line(Vector2(rect.position.x, c.y), Vector2(rect.end.x, c.y), Color(1, 1, 1, 0.2), 1.5)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.25), 2.0)
