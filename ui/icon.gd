class_name Icon
extends Control
## Simple drawn icons, so they stay sharp and take any colour.

var kind := "bolt"
var color := Kit.GOLD

static func make(k: String, c := Kit.GOLD, px := 30.0) -> Icon:
	var i := Icon.new()
	i.kind = k
	i.color = c
	i.custom_minimum_size = Vector2(px, px)
	i.size = i.custom_minimum_size
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i

func _poly(pts: Array, c := color) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(Vector2(q[0], q[1]) / 24.0 * size)
	draw_colored_polygon(p, c)

func _draw() -> void:
	var s := size.x / 24.0
	var c := size / 2.0
	match kind:
		"energy", "bolt":
			_poly([[13, 2], [4, 14], [10, 14], [9, 22], [18, 10], [12, 10]])
		"health", "cross":
			_poly([[9, 3], [15, 3], [15, 21], [9, 21]])
			_poly([[3, 9], [21, 9], [21, 15], [3, 15]])
		"mood", "calm":
			draw_circle(c, 10.5 * s, color)
			for x in [-3.6, 3.6]:
				draw_circle(c + Vector2(x, -2.8) * s, 1.6 * s, Kit.INK)
			draw_arc(c + Vector2(0, 0.6) * s, 5.0 * s, 0.35, PI - 0.35, 14, Kit.INK, 2.2 * s, true)
		"trust", "heart":
			draw_circle(c + Vector2(-4.4, -3.0) * s, 5.1 * s, color)
			draw_circle(c + Vector2(4.4, -3.0) * s, 5.1 * s, color)
			_poly([[2.9, 11.2], [12, 9], [21.1, 11.2], [12, 21.5]])
		"fist":
			_poly([[4, 8], [18, 6], [21, 10], [20, 17], [8, 19], [4, 15]])
			for x in [8.0, 12.0, 16.0]:
				draw_line(Vector2(x, 6.6) * s, Vector2(x + 0.6, 11.0) * s, Kit.INK, 1.5 * s)
		"shield":
			_poly([[12, 2], [21, 5], [20, 14], [12, 22], [4, 14], [3, 5]])
		"eye":
			_poly([[1, 12], [7, 6], [12, 4.6], [17, 6], [23, 12], [17, 18], [12, 19.4], [7, 18]])
			draw_circle(c, 4.4 * s, Kit.INK)
			draw_circle(c, 1.9 * s, color)
		"cage":
			for i in 3:
				draw_line(Vector2(3, 5 + i * 7) * s, Vector2(21, 5 + i * 7) * s, color, 2.2 * s)
				draw_line(Vector2(5 + i * 7, 3) * s, Vector2(5 + i * 7, 21) * s, color, 2.2 * s)
		"flame":
			_poly([[12, 1], [17, 8], [20, 14], [17, 21], [12, 23], [7, 21], [4, 14], [8, 10], [9, 13]])
			_poly([[12, 12], [15, 17], [12, 21], [9, 17]], Kit.INK)
		"drop":
			_poly([[12, 21], [3, 8], [9, 8], [9, 3], [15, 3], [15, 8], [21, 8]])
		"lock":
			draw_arc(c + Vector2(0, -2) * s, 4.8 * s, PI, TAU, 12, color, 2.6 * s)
			_poly([[4, 11], [20, 11], [20, 21], [4, 21]])
		"moon":
			var p := PackedVector2Array()
			for i in 21:       # round the outside, then back along the bite
				p.append(c + Vector2.from_angle(lerpf(1.015, TAU - 1.015, i / 20.0) - 0.5) * 10.0 * s)
			for i in range(1, 16):
				p.append(c + (Vector2(5.0, 0) + Vector2.from_angle(lerpf(TAU - 1.538, 1.538, i / 16.0)) * 8.5).rotated(-0.5) * s)
			draw_colored_polygon(p, color)
		"star":
			var p := PackedVector2Array()
			for i in 10:
				p.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (11.0 if i % 2 == 0 else 4.7) * s)
			draw_colored_polygon(p, color)
		"x":
			draw_line(Vector2(4, 4) * s, Vector2(20, 20) * s, color, 2.4 * s, true)
			draw_line(Vector2(20, 4) * s, Vector2(4, 20) * s, color, 2.4 * s, true)
		"clock":
			draw_arc(c, 9.0 * s, 0, TAU, 28, color, 2.6 * s, true)
			draw_line(c, c + Vector2(0, -5.5) * s, color, 2.4 * s)
			draw_line(c, c + Vector2(4.2, 1.6) * s, color, 2.4 * s)
		_:
			draw_circle(c, 9.0 * s, color)
