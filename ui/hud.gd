class_name Hud
extends Control
## The strip along the bottom: how he feels, the clock and the money.

var _meters := {}
var _clock: Label
var _date: Label
var _cash: Label
var _right: Control

func setup(with_clock := true) -> void:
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
	_right.add_child(Kit.at(c, 1096, 816, 330, 84))
	_clock = Kit.label("9:00", 48, "title")
	c.add_child(Kit.at(_clock, 40, 14))
	_date = Kit.label("", 22, "bold")
	c.add_child(Kit.at(_date, 176, 30))
	var g := Slab.new(Kit.GREEN)
	_right.add_child(Kit.at(g, 1412, 816, 230, 84))
	_cash = Kit.label("", 42, "title")
	g.add_child(Kit.at(_cash, 34, 18))
	_right.visible = with_clock
	refresh()

func refresh() -> void:
	var f := Game.current()
	_clock.text = Game.clock_text()
	_date.text = Game.date_text()
	_cash.text = Kit.money(Game.cash)
	if f:
		for k in _meters:
			_meters[k].show_value(f.get(k))

func preview(p: Dictionary) -> void:
	var f := Game.current()
	for k in _meters:
		var v := float(f.get(k))
		_meters[k].show_value(v, clampf(v + float(p.get(k, 0.0)), 0.0, 100.0))
