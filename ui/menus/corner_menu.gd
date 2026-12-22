class_name CornerMenu
extends Menu
## Three seats on fight night. Three stats, and who gets on with whom.

func build() -> void:
	var st := Game.corner_stats()
	var x := 70.0
	var n := Game.staff.size()
	var w := minf(260.0, (1430.0 - 16.0 * (n - 1)) / maxf(1.0, n))
	for i in Game.staff.size():
		var id: String = Game.staff[i]
		var s: Dictionary = Data.staff[id]
		var on := Game.corner.has(id)
		var t := Slab.new(Color("2a211c"))
		t.clickable = true
		t.shadow = 10.0
		t.picture = Kit.pic("staff_" + id)
		t.picture_dim = 1.0 if on else 0.5
		t.picture_focus = Vector2(0.5, 0.1)
		t.outline = Kit.GOLD if on else Color.TRANSPARENT
		body.add_child(Kit.at(t, x, 184, w + 380 * Kit.SLANT, 380))
		var bar := Slab.new(Kit.GOLD if on else Color(Kit.INK, 0.94))
		var ink := Kit.INK if on else Kit.CREAM
		t.add_child(Kit.at(bar, 0, 236, w + 380 * Kit.SLANT - 236 * Kit.SLANT, 144))
		bar.add_child(Kit.at(Kit.label(String(s.name).split(" ")[-1], 38 if w > 210.0 else 29, "title", ink), 36, 8))
		var yy := 54.0
		for k in [["iq", "Fight IQ", "IQ"], ["insp", "Inspiration", "Insp."], ["med", "Medical", "Med."]]:
			bar.add_child(Kit.at(Kit.label(k[1] if w > 230.0 else k[2], 20, "bold", ink), 14 + (144 - yy) * Kit.SLANT, yy))
			var d := Dots.new()
			d.n = int(s[k[0]])
			d.color = ink
			bar.add_child(Kit.at(d, w - 122 + (144 - yy) * Kit.SLANT, yy + 5, 110, 16))
			yy += 28.0
		t.pressed.connect(func() -> void:
			if not on and Game.corner.size() >= Game.MAX_SEATS:
				Sfx.play("ui_no", -6.0)
				return
			Game.toggle_corner(id)
			rebuild())
		x += w + 16.0
	var card := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(card, 60, 588, 760, 196))
	var y := 18.0
	for k in [["iq", "Fight IQ", "Buffs against his style", "eye"], ["insp", "Inspiration", "Energy and heart", "flame"], ["med", "Medical", "Heals between rounds", "cross"]]:
		var ox := (196.0 - y) * Kit.SLANT + 14.0
		card.add_child(Kit.at(Icon.make(k[3], Kit.GOLD, 28), ox, y + 6))
		card.add_child(Kit.at(Kit.label(k[1], 25, "bold"), ox + 42, y + 4))
		card.add_child(Kit.at(Kit.label(k[2], 21, "text"), ox + 200, y + 7))
		card.add_child(Kit.at(Kit.label(str(st[k[0]]), 40, "title", Kit.GOLD), ox + 640, y - 4))
		y += 56.0
	var chem := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(chem, 810, 588, 750, 196))
	var cy := 18.0
	if st.good.is_empty() and st.bad.is_empty():
		chem.add_child(Kit.at(Kit.label("No friends, no fights", 27, "bold"), 50, cy + 4))
	for g in st.good:
		var ox := (196.0 - cy) * Kit.SLANT + 14.0
		chem.add_child(Kit.at(Icon.make("heart", Color("8FD0C0"), 26), ox, cy + 4))
		chem.add_child(Kit.at(Kit.label("%s and %s click: +1 to everything" % [_short(g[0]), _short(g[1])], 24, "bold"), ox + 40, cy + 2))
		cy += 42.0
	for g in st.bad:
		var ox := (196.0 - cy) * Kit.SLANT + 14.0
		chem.add_child(Kit.at(Icon.make("drop", Kit.RED, 26), ox, cy + 4))
		chem.add_child(Kit.at(Kit.label("%s and %s clash: mixed messages" % [_short(g[0]), _short(g[1])], 24, "bold"), ox + 40, cy + 2))
		cy += 42.0

func _short(id: String) -> String:
	return String(Data.staff[id].name).split(" ")[-1]

class Dots extends Control:
	var n := 0
	var color := Kit.CREAM
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 5:
			var r := Rect2(i * 21, 0, 16, 16)
			if i < n: draw_rect(r, color)
			else: draw_rect(r.grow(-1.5), Color(color, 0.45), false, 2.0)
