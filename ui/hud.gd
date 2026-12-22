class_name Hud
extends Control
## The strip along the bottom: how he feels, how much of the day is left, and the money.

var _meters := {}
var _left: Label
var _day: DayBar
var _date: Label
var _cash: Label
var _right: Control

func setup(with_day := true) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Slab.new(Kit.INK)
	add_child(Kit.at(s, -30, 816, 896, 84))
	var x := 66.0
	for k in ["energy", "health", "mood", "trust"]:
		s.add_child(Kit.at(Icon.make(k, Kit.METERS[k], 26), x, 12))
		s.add_child(Kit.at(Kit.label(String(k).capitalize(), 21, "bold"), x + 34, 11))
		var m := Meter.make(50.0, Kit.METERS[k], 172, 18)
		s.add_child(Kit.at(m, x, 48, 172, 18))
		_meters[k] = m
		x += 196.0
	_right = Control.new()
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_right)
	var c := Slab.new(Kit.INK)
	_right.add_child(Kit.at(c, 1066, 816, 360, 84))
	_date = Kit.label("", 21, "bold")
	c.add_child(Kit.at(_date, 40, 11))
	_left = Kit.label("", 21, "bold", Kit.GOLD)
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(Kit.at(_left, 180, 11, 156, 28))
	_day = DayBar.new()
	c.add_child(Kit.at(_day, 34, 48, 298, 20))
	var g := Slab.new(Kit.GREEN)
	_right.add_child(Kit.at(g, 1412, 816, 230, 84))
	_cash = Kit.label("", 42, "title")
	g.add_child(Kit.at(_cash, 34, 18))
	_right.visible = with_day
	refresh()

func refresh() -> void:
	var f := Game.current()
	_date.text = Game.date_text()
	_cash.text = Kit.money(Game.cash)
	if f:
		_left.text = "%d%% of day left" % f.left()
		_day.shares = f.picks.map(func(id: String) -> int: return int(Data.actions[id].share))
		_day.queue_redraw()
		for k in _meters:
			_meters[k].show_value(f.get(k))

func preview(p: Dictionary) -> void:
	var f := Game.current()
	for k in _meters:
		var v := float(f.get(k))
		_meters[k].show_value(v, clampf(v + float(p.get(k, 0.0)), 0.0, 100.0))

## The day as one bar. Each thing he did is a gold block, "next" is the one you are looking at.
class DayBar extends Control:
	var shares: Array = []
	var next := 0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Kit.DIM)
		var x := 0.0
		for s in shares:
			var w := size.x * float(s) / 100.0
			draw_rect(Rect2(x, 0, w - 3.0, size.y), Kit.GOLD)
			x += w
		if next > 0:
			draw_rect(Rect2(x, 0, size.x * next / 100.0 - 3.0, size.y), Kit.CREAM)
