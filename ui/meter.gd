class_name Meter
extends Control
## Ten chunky steps. "after" shows what an action would do before you choose it.

var value := 50.0
var after := -1.0
var color := Kit.GOLD

static func make(v: float, c: Color, w := 170.0, h := 18.0) -> Meter:
	var m := Meter.new()
	m.value = v
	m.color = c
	m.custom_minimum_size = Vector2(w, h)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m

func show_value(v: float, next := -1.0) -> void:
	value = v
	after = next
	queue_redraw()

func _draw() -> void:
	var gap := 3.0
	var w := (size.x - gap * 9.0) / 10.0
	var nxt := value if after < 0.0 else after
	for i in 10:
		var x := i * (w + gap)
		var r := Rect2(x, 0, w, size.y)
		draw_rect(r, Kit.DIM)
		var full := clampf(value / 10.0 - i, 0.0, 1.0)
		var then := clampf(nxt / 10.0 - i, 0.0, 1.0)
		var keep := minf(full, then)
		draw_rect(Rect2(x, 0, w * keep, size.y), color)
		if then > full:
			draw_rect(Rect2(x + w * full, 0, w * (then - full), size.y), Kit.CREAM)
		elif full > then:
			draw_rect(Rect2(x + w * then, 0, w * (full - then), size.y), Kit.RED)
