class_name Tip
extends Control
## The small box that names a thing while the mouse is on it, or after a tap until you tap somewhere else.

const PAD := Vector2(16, 11)
const WIDE := 420.0

var _over: Control
var _h := 0.0
var _x := 0.0                    ## where the pointer is, along the box
var _below := false

## lines: gives [[name, text, colour], …] when it opens.
static func attach(over: Control, lines: Callable) -> void:
	over.mouse_filter = Control.MOUSE_FILTER_STOP
	var open := func() -> void: _open(over, lines.call())
	var close := func() -> void: _close(over)
	over.mouse_entered.connect(open)
	over.mouse_exited.connect(close)
	over.tree_exiting.connect(close)
	over.hidden.connect(close)
	over.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			open.call())

static func _close(over: Control) -> void:
	if over.has_meta("tip"):
		var t: Variant = over.get_meta("tip")
		over.remove_meta("tip")
		if is_instance_valid(t):
			t.queue_free()

static func _open(over: Control, lines: Array) -> void:
	if over.has_meta("tip") or not over.is_inside_tree():
		return
	var t := Tip.new()
	t._over = over
	over.set_meta("tip", t)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.top_level = true
	t.z_index = 50
	over.add_child(t)
	t._fill(lines)

func _fill(lines: Array) -> void:
	var y := PAD.y
	var w := 0.0
	for l in lines:
		var name_label := Kit.label(l[0], 22, "bold", l[2])
		add_child(Kit.at(name_label, PAD.x, y))
		w = maxf(w, Kit.font("bold").get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
		var text := Kit.label(l[1], 19, "text")
		var s := Kit.font("text").get_multiline_string_size(l[1], HORIZONTAL_ALIGNMENT_LEFT, WIDE, 19)
		add_child(Kit.at(Kit.wrap(text, s.x + 2.0), PAD.x, y + 26.0))
		w = maxf(w, s.x)
		y += 30.0 + s.y + 8.0
	size = Vector2(w + PAD.x * 2.0 + 2.0, y - 8.0 + PAD.y)
	var box := _over.get_global_rect()
	_below = box.position.y - size.y - 14.0 < 8.0
	position.y = box.end.y + 12.0 if _below else box.position.y - size.y - 12.0
	position.x = clampf(box.position.x, 12.0, 1588.0 - size.x)
	_x = clampf(box.get_center().x - position.x, 16.0, size.x - 16.0)
	queue_redraw()

func _draw() -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Kit.INK
	s.set_corner_radius_all(4)
	draw_style_box(s, Rect2(Vector2.ZERO, size))
	var y := 0.5 if _below else size.y - 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(_x - 10, y), Vector2(_x + 10, y), Vector2(_x, y + (-10.0 if _below else 10.0))]), Kit.INK)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not _over.get_global_rect().has_point(_over.get_global_mouse_position()):
		_close(_over)
