class_name Badge
extends Control
## A buff as one small picture. Hover or tap it for its name and what it does. A rim that runs down is time left.

const WARN := Color("FF8A78")

var id := ""
var left := 1.0:                 ## share of its time still to go
	set(v):
		left = v
		queue_redraw()
var more: Array = []             ## the buffs behind a "+2" badge
var _pic: Texture2D

static func make(buff: String, px := 44.0) -> Badge:
	var b := Badge.new()
	b.id = buff
	b._pic = load("res://assets/ui/buffs/%s.svg" % buff)
	b.custom_minimum_size = Vector2(px, px)
	b.size = b.custom_minimum_size
	b.pivot_offset = b.size / 2.0
	Tip.attach(b, b.lines)
	return b

## One badge standing in for the ones there is no room for.
static func rest(ids: Array, px := 44.0) -> Badge:
	var b := Badge.new()
	b.more = ids
	b.custom_minimum_size = Vector2(px, px)
	b.size = b.custom_minimum_size
	b.pivot_offset = b.size / 2.0
	Tip.attach(b, b.lines)
	return b

func lines() -> Array:
	return (more if id == "" else [id]).map(func(k: String) -> Array:
		var b: Dictionary = Data.buffs[k]
		return [b.name, b.effect, Kit.GOLD if b.good else WARN])

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	var c := size / 2.0
	var k := size.x / 48.0
	if id == "":
		draw_circle(c, 22.5 * k, Kit.INK, true, -1.0, true)
		draw_arc(c, 21.0 * k, 0.0, TAU, 48, Kit.GOLD, 1.5 * k, true)
		var t := "+%d" % more.size()
		var px := int(21 * k)
		var w := Kit.font("bold").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		draw_string(Kit.font("bold"), c + Vector2(-w.x / 2.0, px * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Kit.GOLD)
		return
	draw_texture_rect(_pic, Rect2(Vector2.ZERO, size), false)
	var b: Dictionary = Data.buffs[id]
	var timed: bool = b.has("secs")
	var wide := (3.0 if timed else 1.5) * k
	if b.good:
		if timed:
			draw_arc(c, 21.0 * k, 0.0, TAU, 48, Color(Kit.GOLD, 0.28), wide, true)
		draw_arc(c, 21.0 * k, -PI / 2.0, -PI / 2.0 + TAU * left, 48, Kit.GOLD, wide, true)
		return
	var p := PackedVector2Array()
	for i in 9:
		p.append(c + Vector2.from_angle(-PI / 2.0 - PI / 8.0 + i * PI / 4.0) * 21.5 * k)
	if timed:
		draw_polyline(p, Color(Kit.CREAM, 0.3), wide, true)
	var run := left * 8.0
	var q := PackedVector2Array([p[0]])
	for i in 8:
		if run <= 0.0:
			break
		q.append(p[i].lerp(p[i + 1], minf(run, 1.0)))
		run -= 1.0
	if q.size() > 1:
		draw_polyline(q, Kit.CREAM, wide, true)
