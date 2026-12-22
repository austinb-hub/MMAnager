class_name Menu
extends Control
## Base for everything that opens over the desk: blurred desk, big title, back button, meters.

signal closed

var body: Control
var hud: Hud
var _title: Slab

func open(title: String, color := Kit.RED, line := "", hint := "") -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/blur.gdshader")
	blur.material = m
	add_child(blur)
	_title = Slab.new(color)
	var tw := Kit.font("title").get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 122).x
	add_child(Kit.at(_title, -60, 0, tw + 170, 142))
	_title.add_child(Kit.at(Kit.label(title, 122, "title"), 112, 4))
	if line != "":
		add_child(Kit.at(Kit.wrap(Kit.label(line, 24, "bold"), 620), tw + 150, 34))
	if hint != "":
		add_child(Kit.at(Kit.label(hint, 21, "text"), tw + 150, 92 if line.length() > 62 else 68))
	var back := Slab.button("Back", 34)
	add_child(Kit.at(back, 1416, 34, 144, 70))
	back.pressed.connect(close)
	body = Control.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	hud = Hud.new()
	add_child(hud)
	hud.setup(false)
	build()
	Sfx.play("ui_open", -10.0)
	blur.modulate.a = 0.0
	create_tween().tween_property(blur, "modulate:a", 1.0, 0.12)
	create_tween().tween_property(_title, "position:x", -60.0, 0.24).from(-tw - 200.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func build() -> void:
	pass

func rebuild() -> void:
	for c in body.get_children():
		c.queue_free()
	build()
	hud.refresh()

func go_button(text: String, sub: String, on_press: Callable, disabled := false) -> Slab:
	var b := Slab.new(Kit.GOLD if not disabled else Kit.DIM)
	b.clickable = true
	b.disabled = disabled
	var ink := Kit.INK if not disabled else Kit.CREAM
	body.add_child(Kit.at(b, 1056, 788, 580, 112))
	var px := 66 if text.length() < 8 else 46
	var l := Kit.label(text, px, "title", ink)
	b.add_child(Kit.at(l, 54 if px > 50 else 48, 20 if px > 50 else 32))
	var w := Kit.font("title").get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var s := Kit.label(sub, 25 if px > 50 else 22, "bold", ink)
	s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(Kit.at(s, 74 + w, 0, 480 - w, 112))
	b.pressed.connect(on_press)
	return b

func close() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
