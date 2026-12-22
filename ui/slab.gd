class_name Slab
extends Control
## A slanted block, optionally with a picture, that can be pressed or held.

signal pressed
signal held(on: bool)

var fill := Kit.INK:
	set(v):
		fill = v
		queue_redraw()
var outline := Color.TRANSPARENT:
	set(v):
		outline = v
		queue_redraw()
var picture: Texture2D:
	set(v):
		picture = v
		queue_redraw()
var picture_focus := Vector2(0.5, 0.35)
var picture_dim := 1.0:
	set(v):
		picture_dim = v
		queue_redraw()
var picture_until := 1.0          ## share of the height the picture covers
var shadow := 0.0
var slant := Kit.SLANT
var clickable := false:
	set(v):
		clickable = v
		mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_ALL if v else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
var disabled := false
var _down := false
var _hold := 0.0
var _is_held := false

func _init(color := Kit.INK) -> void:
	fill = color
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func button(text: String, size_px := 34, color := Kit.INK, text_color := Kit.CREAM) -> Slab:
	var s := Slab.new(color)
	s.clickable = true
	var l := Kit.label(text, size_px, "title", text_color)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.name = "Text"
	s.add_child(l)
	var w := Kit.font("title").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	s.custom_minimum_size = Vector2(w + size_px * 1.6, maxf(48.0, size_px * 1.75))
	s.size = s.custom_minimum_size
	return s

func set_text(t: String) -> void:
	(get_node("Text") as Label).text = t.to_upper()

func corners(inset := 0.0) -> PackedVector2Array:
	var k := size.y * slant
	return PackedVector2Array([Vector2(k + inset, inset), Vector2(size.x - inset, inset), Vector2(size.x - k - inset, size.y - inset), Vector2(inset, size.y - inset)])

func _draw() -> void:
	var p := corners()
	if shadow > 0.0:
		var q := p.duplicate()
		for i in 4:
			q[i] += Vector2(0, shadow)
		draw_colored_polygon(q, Color(0, 0, 0, 0.42))
	draw_colored_polygon(p, fill)
	if picture:
		var h := size.y * picture_until
		var k := size.y * slant
		var k2 := (size.y - h) * slant
		var q := PackedVector2Array([Vector2(k, 0), Vector2(size.x, 0), Vector2(size.x - k + k2, h), Vector2(k2, h)])
		var ts := picture.get_size()
		var sc := maxf(size.x / ts.x, h / ts.y)
		var span := Vector2(size.x, h) / (ts * sc)
		var o := (Vector2.ONE - span) * picture_focus
		var uv := PackedVector2Array()
		for v in q:
			uv.append(o + Vector2(v.x / size.x, v.y / h) * span)
		draw_colored_polygon(q, Color(picture_dim, picture_dim, picture_dim), uv, picture)
	if outline.a > 0.0:
		var o := corners(3.0)
		o.append(o[0])
		draw_polyline(o, outline, 6.0, true)
	if has_focus() and clickable:
		var o := corners(-5.0)
		o.append(o[0])
		draw_polyline(o, Kit.CREAM, 2.5, true)

func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, corners())

func _process(delta: float) -> void:
	if _down and not _is_held:
		_hold += delta
		if _hold > 0.32:
			_is_held = true
			held.emit(true)

func _gui_input(e: InputEvent) -> void:
	if not clickable:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_hold = 0.0
			pivot_offset = size / 2.0
			create_tween().tween_property(self, "scale", Vector2.ONE * 0.97, 0.05)
		else:
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var was := _is_held
			_down = false
			if was:
				_is_held = false
				held.emit(false)
			elif _has_point(e.position):
				_press()
		accept_event()
	elif e.is_action_pressed("ui_accept"):
		_press()
		accept_event()

func _press() -> void:
	if disabled:
		Sfx.play("ui_no", -8.0)
		create_tween().tween_property(self, "rotation", 0.0, 0.18).from(0.012).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	Sfx.play("ui_tap", -8.0)
	pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _down and _is_held:
		_down = false
		_is_held = false
		held.emit(false)
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_RESIZED]:
		queue_redraw()
