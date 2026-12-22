class_name Bubble
extends Control
## A comic speech bubble that fits its words and points at whoever is talking. burst is the spiky gold one for big moments.

const LINE := 5.0
const LEAN := -0.026

var burst := false
var point := Vector2.ZERO        ## where the tail goes, from the top left of the bubble
var _label: Label
var _shape := PackedVector2Array()

## wide: the widest a line may be. at: where the tail points, on the screen.
static func make(text: String, at: Vector2, is_burst := false, px := 44, wide := 340.0) -> Bubble:
	var b := Bubble.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.burst = is_burst
	b.rotation = LEAN
	var font := Kit.font("comic")
	var tall := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide, px).y
	# the narrowest box with the same number of lines, so no word is left alone on the last one
	var w := wide
	var one := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if one <= wide:
		w = one + 4.0
	else:
		while w > 90.0 and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, w - 8.0, px).y <= tall:
			w -= 8.0
	var pad := Vector2(74, 50) if is_burst else Vector2(40, 22)
	b.size = Vector2(maxf(w, 90.0), tall) + pad * 2.0
	b._label = Kit.label(text, px, "comic", Kit.INK)
	b._label.autowrap_mode = TextServer.AUTOWRAP_WORD
	b._label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b._label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(Kit.at(b._label, pad.x - 2.0, pad.y, b.size.x - pad.x * 2.0 + 4.0, tall))
	b.aim(at)
	return b

## Puts the bubble beside the point: to its right, or to its left when there is no room.
func place(at: Vector2, gap := 56.0) -> void:
	var right := at.x + gap + size.x < 1570.0
	position = Vector2(at.x + gap if right else at.x - gap - size.x, clampf(at.y - size.y * 0.55, 16.0, 800.0 - size.y))
	aim(at)

func aim(at: Vector2) -> void:
	point = (at - position).rotated(-LEAN)
	pivot_offset = Vector2(clampf(point.x, 0.0, size.x), clampf(point.y, 0.0, size.y))
	_make_shape()
	queue_redraw()

## Shows only the first words, to finish the sentence later.
func hold_back(after: String) -> void:
	_label.visible_characters = after.length()

func finish() -> void:
	_label.visible_characters = -1

func pop() -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * (0.2 if burst else 0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _make_shape() -> void:
	_shape.clear()
	var c := size / 2.0
	var r := c - Vector2.ONE * LINE
	var to := point - c
	var toward := (to / r).angle()
	if burst:
		var n := maxi(13, int((size.x + size.y) / 34.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(_label.text)
		for i in n * 2:
			var a := toward + PI * i / n
			var k := rng.randf_range(0.93, 1.06) if i % 2 == 0 else 0.79
			_shape.append(point if i == 0 else c + Vector2.from_angle(a) * r * k)
		return
	var n := 72
	var half := 0.13 if absf(cos(toward)) > 0.6 else 0.2
	for i in n:
		var a := toward + half + (TAU - 2.0 * half) * i / (n - 1.0)
		var u := Vector2.from_angle(a)
		_shape.append(c + Vector2(signf(u.x) * pow(absf(u.x), 0.52), signf(u.y) * pow(absf(u.y), 0.62)) * r)
	_shape.append(point)

func _draw() -> void:
	if _shape.size() < 3:
		return
	var under := PackedVector2Array()
	for p in _shape:
		under.append(p + Vector2(6, 7))
	draw_colored_polygon(under, Kit.INK)
	draw_colored_polygon(_shape, Kit.GOLD if burst else Color("FFFBF0"))
	var edge := _shape.duplicate()
	edge.append(_shape[0])
	edge.append(_shape[1])
	draw_polyline(edge, Kit.INK, LINE, true)
