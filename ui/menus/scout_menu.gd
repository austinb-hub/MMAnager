class_name ScoutMenu
extends Menu
## What you know about the next opponent. Studying him narrows every bar.

signal start(id: String)

func build() -> void:
	var f := Game.current()
	if f.booking.is_empty():
		body.add_child(Kit.at(Kit.label("No fight booked. Pick up the phone.", 48, "title"), 110, 380))
		return
	var opp: Fighter = f.booking.opponent
	body.add_child(Kit.at(Studio.make(opp.look, 520, 620, false, "stand", true), 40, 176))
	var card := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(card, 500, 178, 1060, 584))
	card.add_child(Kit.at(Kit.label(opp.last_name, 76, "title", Kit.GOLD), 120, 20))
	card.add_child(Kit.at(Kit.label("%s, %s, %d" % [opp.record(), opp.style, opp.age], 27, "bold"), 132 + Kit.font("title").get_string_size(opp.last_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 76).x + 14, 54))
	var y := 126.0
	var spread := lerpf(21.0, 1.5, f.scouted / 100.0)
	for i in Data.STAT_IDS.size():
		var k: String = Data.STAT_IDS[i]
		var x := (584.0 - y) * Kit.SLANT + 26.0
		var off := sin(float(opp.stats[k]) * 7.0) * spread * 0.5
		var lo := clampf(opp.stats[k] + off - spread, 2.0, 98.0)
		var hi := clampf(opp.stats[k] + off + spread, 4.0, 99.0)
		card.add_child(Kit.at(Kit.label(Data.stat_name(k), 25, "bold"), x, y))
		var b := RangeBar.new()
		b.lo = lo
		b.hi = hi
		b.mine = f.stats[k]
		card.add_child(Kit.at(b, x + 230, y + 4, 640, 24))
		y += 48.0
	card.add_child(Kit.at(Kit.label("His range in gold. White line: %s." % f.first_name, 21, "text"), 36, 534))
	var why := Game.blocked(f, "tape")
	var p := Game.preview(f, "tape")
	hud.preview(p)
	go_button("Study him", "%d%% known\n" % roundi(f.scouted) + (why if why != "" else "%d%% of the day" % p.share), func() -> void: start.emit("tape"), why != "")

class RangeBar extends Control:
	var lo := 0.0
	var hi := 100.0
	var mine := 50.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Kit.DIM)
		draw_rect(Rect2(size.x * lo / 100.0, 0, size.x * (hi - lo) / 100.0, size.y), Kit.GOLD)
		draw_rect(Rect2(size.x * mine / 100.0 - 2.0, -5, 5, size.y + 10), Kit.CREAM)
