class_name Tale
extends Control
## The tale of the tape: both men side by side with their numbers, before the first bell. A tap skips it.

signal done

const SECS := 6.0

var _left := SECS
var _over := false

static func make(fighters: Array[Fighter], info: Dictionary, org: Dictionary) -> Tale:
	var t := Tale.new()
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t._build(fighters, info, org)
	return t

func _build(f: Array[Fighter], info: Dictionary, org: Dictionary) -> void:
	var accent := Color(String(org.accent))
	var panel := Color(String(org.panel))
	_box(0, 0, 1600, 900, Color(Kit.INK, 0.62))
	for i in 2:
		var look: Dictionary = f[i].look.duplicate()
		look["shorts"] = "8f1410" if i == 0 else "0f3a86"
		var s := Studio.make(look, 560, 700, false, "stand", i == 1)
		if i == 1:
			s.actor.rotation.y = -0.35
		add_child(Kit.at(s, 6 if i == 0 else 1034, 60))
		s.position.x += -160.0 if i == 0 else 160.0
		s.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(s, "modulate:a", 1.0, 0.3).set_delay(0.15)
		tw.tween_property(s, "position:x", 6.0 if i == 0 else 1034.0, 0.5).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# the promotion across the top
	_box(470, 56, 660, 66, Kit.INK)
	_box(470, 56, 66, 66, accent)
	var mark := TextureRect.new()
	mark.texture = load("res://assets/ui/orgs/%s.svg" % org.id)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(Kit.at(mark, 470, 56, 66, 66))
	_text(String(org.name).to_upper(), 30, "bold", Kit.CREAM, 556, 60, 560, HORIZONTAL_ALIGNMENT_LEFT)
	_text("%s, %d rounds at 155 lb" % ["Title fight" if info.get("title", false) else "Lightweight", int(info.get("rounds", 3))], 19, "text", Color(accent), 556, 93, 560, HORIZONTAL_ALIGNMENT_LEFT)
	var y := 152.0
	for r in rows(f[0], f[1]):
		var up: int = r[3]
		_box(530, y, 540, 84, Kit.INK)
		_box(714, y, 172, 84, panel)
		_text(r[0], 23, "bold", accent, 714, y + 27, 172)
		for i in 2:
			_text(r[1 + i], 37, "bold", Kit.GOLD if up == i else Kit.CREAM, 534 if i == 0 else 890, y + 19, 176)
		y += 92.0
	for i in 2:
		var x := 60.0 if i == 0 else 860.0
		_box(x, 742, 680, 84, Kit.INK)
		_box(x if i == 0 else x + 666.0, 742, 14, 84, Kit.RED if i == 0 else ScoreBar.BLUE)
		_text(f[i].first_name, 22, "text", Kit.CREAM, x + 34, 748, 612, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		_text(f[i].last_name.to_upper(), 44, "bold", Kit.CREAM, x + 34, 768, 612, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)

## [what, his, the other man's, who has the longer one or -1]
static func rows(a: Fighter, b: Fighter) -> Array:
	var more := func(x: float, y: float) -> int: return -1 if x == y else (0 if x > y else 1)
	return [
		["Record", a.record(), b.record(), -1],
		["Style", a.style.capitalize(), b.style.capitalize(), -1],
		["Age", str(a.age), str(b.age), -1],
		["Height", Fighter.feet(a.height), Fighter.feet(b.height), more.call(a.height, b.height)],
		["Reach", "%d\"" % a.reach, "%d\"" % b.reach, more.call(a.reach, b.reach)],
		["Weight", _pounds(a.weight), _pounds(b.weight), -1],
	]

static func _pounds(w: float) -> String:
	return ("%.1f lb" % w).replace(".0", "")

func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Kit.at(r, x, y, w, h))

func _text(t: String, px: int, kind: String, c: Color, x: float, y: float, w: float, side := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while Kit.font(kind).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 8.0:
		px -= 1
	var l := Kit.label(t, px, kind, c)
	l.horizontal_alignment = side
	add_child(Kit.at(l, x, y, w, px * 1.25))

func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_end()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_end()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed():
		_end()

func _end() -> void:
	if _over:
		return
	_over = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		done.emit()
		queue_free())
