class_name FightHud
extends CanvasLayer
## What you see over a fight: the bar with names and clock, your fighter's buffs, the announcer and the towel.
## No numbers about how the fight is going.

signal towel
signal speed_changed(v: float)

const LINES := {
	"fresh": ["Good round. Same again.", "He's got nothing for you.", "Beautiful. Keep your feet moving."],
	"tired": ["Big breaths. In through the nose.", "Slow it down. Make him chase.", "Don't sit on the fence, circle."],
	"hurt": ["Look at me. You're still in this.", "Hands high. Win the first minute.", "He's hurt too. Breathe."],
	"cut": ["Hold still. I've got it.", "It's just a scratch. Eyes on me."],
}
const BAR_AT := Vector2(516, 826)
const ROOM := 6                  ## badges shown before the rest fold into one

var root: Control
var bar: ScoreBar
var announcer: Announcer
var _black: ColorRect
var _badges: Control
var _shown: Array[Badge] = []
var _order: Array = []           ## buff ids, the newest last
var _sim: FightSim
var _clock_now := FightSim.ROUND_SECS
var _stopped := false
var _towel_btn: TowelButton
var _speed := 1.0
var _talk: Bubble

func setup(fighters: Array[Fighter], sim: FightSim, info: Dictionary) -> void:
	_sim = sim
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	bar = ScoreBar.make([fighters[0].last_name, fighters[1].last_name], sim.rounds, Game.org_named(info.get("org", "")))
	root.add_child(Kit.at(bar, BAR_AT.x, BAR_AT.y))
	_badges = Control.new()
	_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_badges)
	_towel_btn = TowelButton.new()
	_towel_btn.used.connect(func() -> void:
		_towel_btn.visible = false
		towel.emit())
	root.add_child(Kit.at(_towel_btn, 1506, 812, 58, 58))
	var sp := Button.new()
	sp.text = "1x"
	sp.focus_mode = Control.FOCUS_NONE
	sp.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sp.add_theme_font_override("font", Kit.font("bold"))
	sp.add_theme_font_size_override("font_size", 20)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		sp.add_theme_color_override(c, Kit.CREAM if c == "font_color" else Kit.GOLD)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Kit.INK
	plate.set_corner_radius_all(4)
	for c in ["normal", "hover", "pressed"]:
		sp.add_theme_stylebox_override(c, plate)
	root.add_child(Kit.at(sp, 1516, 36, 48, 44))
	sp.pressed.connect(func() -> void:
		_speed = 2.0 if _speed == 1.0 else 1.0
		sp.text = "2x" if _speed == 2.0 else "1x"
		Sfx.play("ui_tap", -8.0)
		speed_changed.emit(_speed))
	announcer = Announcer.new()
	root.add_child(announcer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)
	create_tween().tween_property(_black, "color:a", 0.0, 0.6)
	for b in fighters[0].fight_buffs():
		buff(b, true)

## Both men and their numbers. Comes back when it has been read or skipped.
func tale(fighters: Array[Fighter], info: Dictionary) -> void:
	var t := Tale.make(fighters, info, Game.org_named(info.get("org", "")))
	add_child(t)
	root.visible = false
	await t.done
	root.visible = true
	_black.color.a = 0.0
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.25)

func _process(delta: float) -> void:
	if _sim == null:
		return
	if not _stopped:
		_clock_now = maxf(_sim.clock, _clock_now - delta * _speed) if _clock_now >= _sim.clock else _sim.clock
		var t := int(ceil(clampf(_clock_now, 0.0, FightSim.ROUND_SECS) / FightSim.ROUND_SECS * 300.0))
		bar.clock = "%d:%02d" % [t / 60, t % 60]
		announcer.late = _clock_now < FightSim.ROUND_SECS * 0.45
	var mine := _sim.sides[0]
	for id: String in _order.duplicate():
		if not mine.has_buff(id):
			_order.erase(id)
			_lay_out()
	for b in _shown:
		for x in mine.buffs:
			if x.id == b.id and float(x.left) >= 0.0:
				b.left = clampf(float(x.left) / float(Data.buffs[b.id].secs), 0.0, 1.0)

## The result takes the clock's place.
func stop_clock() -> void:
	_stopped = true
	_towel_btn.visible = false
	var r := _sim.result
	if r.has("winner") and r.has("time") and r.method != "Decision":
		bar.finish("%s %s" % [{"Submission": "SUB", "Towel": "TOWEL"}.get(r.method, r.method), r.time], 1 - int(r.winner))
	elif r.get("method", "") == "Decision":
		bar.clock = "0:00"

func round_label(n: int) -> void:
	bar.round_now = n
	_clock_now = FightSim.ROUND_SECS
	_stopped = false
	announcer.new_round(n)

func buff(id: String, quiet := false) -> void:
	if _order.has(id):
		return
	_order.append(id)
	_lay_out(id)
	if not quiet:
		Sfx.play("good" if Data.buffs[id].good else "bad", -8.0)

## Badges run left from his name: the ones on a timer first, then the newest. The oldest fold away when it gets crowded.
func _lay_out(fresh := "") -> void:
	for b in _shown:
		b.queue_free()
	_shown = []
	var ids := _order.duplicate()
	ids.reverse()
	var timed := ids.filter(func(k: String) -> bool: return Data.buffs[k].has("secs"))
	ids = timed + ids.filter(func(k: String) -> bool: return not timed.has(k))
	var x := BAR_AT.x - 16.0
	for k: String in ids.slice(0, ROOM):
		var b := Badge.make(k)
		x -= 44.0
		_badges.add_child(Kit.at(b, x, BAR_AT.y))
		_shown.append(b)
		x -= 8.0
		if k == fresh:
			create_tween().tween_property(b, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if ids.size() > ROOM:
		var b := Badge.rest(ids.slice(ROOM))
		_badges.add_child(Kit.at(b, x - 44.0, BAR_AT.y))
		_shown.append(b)

func fade(to_black: bool, secs: float) -> void:
	var t := create_tween()
	t.tween_property(_black, "color:a", 1.0 if to_black else 0.0, secs)
	await t.finished

## Your man's advice, from his own mouth. at: where his head is on the screen.
func corner_talk(sim: FightSim, at: Vector2) -> void:
	announcer.hush()
	var s := sim.sides[0]
	var kind := "cut" if s.cut > 0.2 else ("hurt" if sim.hurt_level(0) > 0.45 else ("tired" if s.stamina < 60.0 else "fresh"))
	corner_done()
	_talk = Bubble.make(LINES[kind][randi() % LINES[kind].size()], at, false, 44, 380.0)
	_talk.place(at, 70.0)
	root.add_child(_talk)
	root.move_child(_black, -1)
	_talk.pop()

func corner_done() -> void:
	if is_instance_valid(_talk):
		_talk.queue_free()
	_talk = null

## A towel on a rope. Hold it for a second and the fight stops.
class TowelButton extends Control:
	signal used
	var _hold := 0.0
	var _holding := false
	var _pic: Texture2D = preload("res://assets/ui/towel.svg")
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Tip.attach(self, func() -> Array: return [["Throw in the towel", "Hold to stop the fight.", Kit.GOLD]])
		mouse_exited.connect(func() -> void: _holding = false)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_holding = e.pressed
	func _process(delta: float) -> void:
		var was := _hold
		_hold = clampf(_hold + (delta / maxf(0.01, Engine.time_scale) if _holding else -delta * 3.0), 0.0, 1.0)
		if _hold != was:
			queue_redraw()
		if _hold >= 1.0 and visible:
			_holding = false
			used.emit()
	func _draw() -> void:
		draw_texture_rect(_pic, Rect2(Vector2.ZERO, size), false)
		if _hold > 0.0:
			draw_arc(size / 2.0, 26.5, -PI / 2.0, -PI / 2.0 + TAU * _hold, 48, Kit.RED, 5.0, true)
