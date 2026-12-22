class_name Kit
extends RefCounted
## Shared look: slanted slabs, heavy italic type, five colours. Every screen is built from these.

const INK := Color("1B1512")
const CREAM := Color("FFF3DC")
const RED := Color("D8362A")
const GOLD := Color("FFC65C")
const GREEN := Color("2F6B45")
const DIM := Color("4A3C33")
const METERS := {"energy": Color("FFC65C"), "health": Color("FF6B57"), "mood": Color("8FD0C0"), "trust": Color("F3A6B8")}
const SLANT := 0.16          ## how far a slab leans, per pixel of height

static var _fonts := {}

static func font(kind := "title") -> Font:
	if _fonts.is_empty():
		_fonts = {
			"title": preload("res://assets/fonts/Archivo-CondensedBlackItalic.ttf"),
			"bold": preload("res://assets/fonts/Archivo-SemiCondensedBold.ttf"),
			"text": preload("res://assets/fonts/Archivo-SemiCondensedMedium.ttf"),
			"comic": preload("res://assets/fonts/Bangers-Regular.ttf"),
		}
	return _fonts[kind]

static func label(text: String, size := 22, kind := "bold", color := CREAM) -> Label:
	var l := Label.new()
	l.text = text.to_upper() if kind == "title" else text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if kind == "title":
		l.add_theme_constant_override("line_spacing", -int(size * 0.24))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

static func at(c: Control, x: float, y: float, w := -1.0, h := -1.0) -> Control:
	c.position = Vector2(x, y)
	if w >= 0.0 and h >= 0.0:
		c.size = Vector2(w, h)
		c.custom_minimum_size = Vector2(w, h)
	return c

static func hbox(sep := 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

static func vbox(sep := 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("−$" if n < 0 else "$") + s + out

static func pic(name: String) -> Texture2D:
	var p := "res://assets/ui/%s.jpg" % name
	return load(p) if ResourceLoader.exists(p) else null
