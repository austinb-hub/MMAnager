class_name FightHud
extends CanvasLayer
## Names, clock, buffs and the towel. No numbers about how the fight is going.

signal towel
signal speed_changed(v: float)

const LINES := {
	"fresh": ["Good round. Same again.", "He's got nothing for you.", "Beautiful. Keep your feet moving."],
	"tired": ["Big breaths. In through the nose.", "Slow it down. Make him chase.", "Don't sit on the fence, circle."],
	"hurt": ["Look at me. You're still in this.", "Hands high. Win the first minute.", "He's hurt too. Breathe."],
	"cut": ["Hold still. I've got it.", "It's just a scratch. Eyes on me."],
}

var root: Control
var _clock: Label
var _round: Label
var _say: Label
var _say_box: Slab
var _big: Label
var _black: ColorRect
var _buffs: VBoxContainer
var _shown := {}
var _sim: FightSim
var _clock_now := FightSim.ROUND_SECS
var _stopped := false
var _towel_btn: Slab
var _towel_fill: ColorRect
var _holding := false
var _hold := 0.0
var _speed := 1.0
var _talk: Slab

func setup(fighters: Array[Fighter], sim: FightSim, info: Dictionary) -> void:
	_sim = sim
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var left := Slab.new(Kit.RED)
	root.add_child(Kit.at(left, 330, 26, 372, 74))
	var l := Kit.label(fighters[0].last_name, 46, "title")
	left.add_child(Kit.at(l, 34, 10, 310, 54))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var right := Slab.new(Color("1F4E96"))
	root.add_child(Kit.at(right, 898, 26, 372, 74))
	right.add_child(Kit.at(Kit.label(fighters[1].last_name, 46, "title"), 36, 10, 310, 54))
	var mid := Slab.new(Kit.INK)
	root.add_child(Kit.at(mid, 690, 16, 220, 94))
	_clock = Kit.label("5:00", 62, "title", Kit.GOLD)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(Kit.at(_clock, 0, 0, 220, 64))
	_round = Kit.label("Round 1", 20, "bold")
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(Kit.at(_round, 0, 62, 212, 26))
	_say_box = Slab.new(Color(Kit.INK, 0.86))
	_say = Kit.label("", 26, "bold")
	_say.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_say_box.add_child(Kit.at(_say, 30, 0, 700, 54))
	root.add_child(Kit.at(_say_box, 40, 806, 760, 54))
	_say_box.modulate.a = 0.0
	_buffs = Kit.vbox(10)
	root.add_child(Kit.at(_buffs, 40, 150))
	_towel_btn = Slab.new(Kit.CREAM)
	_towel_btn.clickable = true
	_towel_btn.shadow = 6.0
	root.add_child(Kit.at(_towel_btn, 1228, 780, 332, 84))
	_towel_fill = ColorRect.new()
	_towel_fill.color = Color(Kit.RED, 0.85)
	_towel_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_towel_btn.add_child(Kit.at(_towel_fill, 16, 72, 0, 7))
	var tl := Kit.label("Throw in the towel", 30, "title", Kit.INK)
	_towel_btn.add_child(Kit.at(tl, 34, 10))
	_towel_btn.add_child(Kit.at(Kit.label("Hold to stop the fight", 19, "bold", Kit.INK), 28, 44))
	_towel_btn.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_holding = e.pressed)
	var sp := Slab.button("1x", 28)
	root.add_child(Kit.at(sp, 1474, 30, 86, 56))
	sp.pressed.connect(func() -> void:
		_speed = 2.0 if _speed == 1.0 else 1.0
		sp.set_text("2x" if _speed == 2.0 else "1x")
		speed_changed.emit(_speed))
	_big = Kit.label("", 150, "title")
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_big.add_theme_constant_override("shadow_offset_y", 8)
	_big.modulate.a = 0.0
	root.add_child(_big)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)
	create_tween().tween_property(_black, "color:a", 0.0, 0.6)
	for b in fighters[0].fight_buffs():
		buff(b, true)

func _process(delta: float) -> void:
	if _sim == null:
		return
	if not _stopped:
		_clock_now = maxf(_sim.clock, _clock_now - delta * _speed) if _clock_now >= _sim.clock else _sim.clock
		var t := int(ceil(clampf(_clock_now, 0.0, FightSim.ROUND_SECS) / FightSim.ROUND_SECS * 300.0))
		_clock.text = "%d:%02d" % [t / 60, t % 60]
	_hold = clampf(_hold + (delta / maxf(0.01, Engine.time_scale) if _holding else -delta * 3.0), 0.0, 1.0)
	_towel_fill.size.x = 262.0 * _hold
	if _hold >= 1.0 and _towel_btn.visible:
		_towel_btn.visible = false
		towel.emit()
	for id in _shown.keys():
		if not _sim.sides[0].has_buff(id):
			var c: Control = _shown[id]
			_shown.erase(id)
			var tw := create_tween()
			tw.tween_property(c, "modulate:a", 0.0, 0.4)
			tw.tween_callback(c.queue_free)

func aim_clock(_s: FightSim) -> void:
	pass

func stop_clock() -> void:
	_stopped = true
	_towel_btn.visible = false
	if _sim.result.has("time"):
		var p: PackedStringArray = String(_sim.result.time).split(":")
		var left := 300 - int(p[0]) * 60 - int(p[1])
		_clock.text = "%d:%02d" % [left / 60, left % 60]

func round_label(n: int) -> void:
	_round.text = "Round %d of %d" % [n, _sim.rounds]
	_clock_now = FightSim.ROUND_SECS
	_stopped = false

func say(text: String) -> void:
	_say.text = text
	var w := Kit.font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	_say_box.size.x = w + 66
	_say_box.custom_minimum_size.x = w + 66
	_say_box.queue_redraw()
	var t := create_tween()
	t.tween_property(_say_box, "modulate:a", 1.0, 0.08)
	t.tween_interval(2.4)
	t.tween_property(_say_box, "modulate:a", 0.0, 0.4)

func big(text: String, secs: float) -> void:
	_big.text = text.to_upper()
	_big.pivot_offset = Vector2(800, 450)
	var t := create_tween()
	t.tween_property(_big, "modulate:a", 1.0, 0.10)
	t.parallel().tween_property(_big, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(secs - 0.4)
	t.tween_property(_big, "modulate:a", 0.0, 0.2)

func buff(id: String, quiet := false) -> void:
	if _shown.has(id):
		return
	var b: Dictionary = Data.buffs[id]
	var s := Slab.new(Kit.GOLD if b.good else Kit.RED)
	var ink := Kit.INK if b.good else Kit.CREAM
	var w := Kit.font("title").get_string_size(String(b.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 108
	s.custom_minimum_size = Vector2(w, 58)
	s.size = s.custom_minimum_size
	s.shadow = 5.0
	s.add_child(Kit.at(Icon.make(b.icon, ink, 34), 26, 12))
	s.add_child(Kit.at(Kit.label(b.name, 32, "title", ink), 72, 11))
	_buffs.add_child(s)
	_shown[id] = s
	s.pivot_offset = Vector2(0, 29)
	create_tween().tween_property(s, "scale", Vector2.ONE, 0.35).from(Vector2(0.2, 0.7)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not quiet:
		Sfx.play("good" if b.good else "bad", -8.0)

func fade(to_black: bool, secs: float) -> void:
	var t := create_tween()
	t.tween_property(_black, "color:a", 1.0 if to_black else 0.0, secs)
	await t.finished

func corner_talk(sim: FightSim, who_id: String) -> void:
	_say_box.modulate.a = 0.0
	var s := sim.sides[0]
	var kind := "cut" if s.cut > 0.2 else ("hurt" if sim.hurt_level(0) > 0.45 else ("tired" if s.stamina < 60.0 else "fresh"))
	var who: String = Data.staff[who_id].name if who_id != "" else "Your corner"
	_talk = Slab.new(Color(Kit.INK, 0.92))
	root.add_child(Kit.at(_talk, 40, 690, 700, 168))
	_talk.add_child(Kit.at(Kit.label(who, 26, "bold", Kit.GOLD), 58, 18))
	var line: String = LINES[kind][randi() % LINES[kind].size()]
	_talk.add_child(Kit.at(Kit.wrap(Kit.label(line, 44, "title"), 600), 46, 54, 610, 100))
	root.move_child(_black, -1)

func corner_done() -> void:
	if _talk:
		_talk.queue_free()
		_talk = null
