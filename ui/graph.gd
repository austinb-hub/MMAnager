class_name Graph
extends Control
## A small line graph of recent values, first and last labelled.

var values: Array = []
var color := Kit.GOLD

static func make(v: Array, c: Color, w: float, h: float) -> Graph:
	var g := Graph.new()
	g.values = v
	g.color = c
	g.custom_minimum_size = Vector2(w, h)
	g.size = g.custom_minimum_size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g

func _draw() -> void:
	if values.size() < 2:
		return
	var lo := float(values.min()) - 1.0
	var hi := float(values.max()) + 1.0
	var p := PackedVector2Array()
	var area := Rect2(4, 22, size.x - 52, size.y - 30)
	for i in values.size():
		p.append(area.position + Vector2(area.size.x * i / (values.size() - 1), area.size.y * (1.0 - (float(values[i]) - lo) / (hi - lo))))
	draw_line(area.position + Vector2(0, area.size.y), area.end, Kit.DIM, 2.0)
	draw_polyline(p, color, 4.0, true)
	draw_circle(p[-1], 6.0, color)
	draw_string(Kit.font("bold"), p[-1] + Vector2(10, 7), "%d" % roundi(values[-1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Kit.CREAM)
	draw_string(Kit.font("text"), p[0] + Vector2(0, -8), "%d" % roundi(values[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.CREAM)
