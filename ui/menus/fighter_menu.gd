class_name FighterMenu
extends Menu
## The fighter: skills, traits, camp buffs, and who is in charge of him.

signal start(id: String)

func build() -> void:
	var f := Game.current()
	body.add_child(Kit.at(Studio.make(f.look, 520, 640), 20, 166))
	var card := Slab.new(Color(Kit.INK, 0.94))
	card.clickable = true
	body.add_child(Kit.at(card, 460, 178, 640, 584))
	_stats(card, f, false)
	card.held.connect(func(on: bool) -> void: _stats(card, f, on))
	var x := 1090.0
	var y := 178.0
	for t in f.traits:
		var tr: Dictionary = Data.people.traits[t]
		var s := Slab.new(Kit.GREEN if tr.good else Color("8a2a20"))
		body.add_child(Kit.at(s, x, y, 470, 82))
		s.add_child(Kit.at(Kit.label(tr.name, 34, "title"), 40, 9))
		s.add_child(Kit.at(Kit.label(tr.text, 20, "text"), 32, 47))
		y += 92.0
		x -= 92.0 * Kit.SLANT
	var camp := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(camp, x - 6, y + 4, 470, 148))
	camp.add_child(Kit.at(Kit.label("Camp buffs", 24, "bold", Kit.GOLD), 44, 12))
	var names := f.fight_buffs().map(func(b: String) -> String: return Data.buffs[b].name)
	camp.add_child(Kit.at(Kit.wrap(Kit.label(", ".join(names) if not names.is_empty() else ("Earn some before the fight" if not f.booking.is_empty() else "Start when a fight is booked"), 24, "bold"), 400), 38, 46))
	y += 162.0
	x -= 162.0 * Kit.SLANT
	var who := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(who, x - 6, y + 4, 470, 168))
	who.add_child(Kit.at(Kit.label("In charge", 24, "bold", Kit.GOLD), 46, 12))
	var c := Slab.button("You" if f.coach == "" else Data.staff[f.coach].name, 30, Kit.DIM)
	who.add_child(Kit.at(c, 30, 48, 400, 54))
	c.pressed.connect(func() -> void:
		var ids: Array = [""] + Game.staff
		var nxt: String = ids[(ids.find(f.coach) + 1) % ids.size()]
		Game.set_coach(f, nxt, false)
		rebuild())
	who.add_child(Kit.at(Kit.wrap(Kit.label("You pick every session. Tap to hand him to a coach." if f.coach == "" else "He picks the sessions. Weaker results, and the bond is theirs.", 20, "text"), 390), 24, 110))
	var why := Game.blocked(f, "talk")
	if f.coach != "":
		go_button("Hand over", "Until you take him back", func() -> void:
			close()
			Game.set_coach(f, f.coach, not f.auto), Game.roster.size() < 2 and not f.auto)
		if Game.roster.size() < 2:
			var g: Slab = body.get_child(-1)
			(g.get_child(1) as Label).text = "Needs a second fighter"
	else:
		go_button("Have a talk", "Trust +4, 1 hr" if why == "" else why, func() -> void: start.emit("talk"), why != "")

func _stats(card: Slab, f: Fighter, full: bool) -> void:
	for c in card.get_children():
		c.queue_free()
	card.add_child(Kit.at(Kit.label("%s  %s" % [f.record(), f.style], 40, "title", Kit.GOLD), 104, 18))
	var y := 78.0
	for k in Data.STAT_IDS:
		var x := (584.0 - y) * Kit.SLANT + 24.0
		card.add_child(Kit.at(Kit.label(Data.stat_name(k), 23, "bold"), x, y))
		if full:
			var h: Array = f.history.get(k, [])
			card.add_child(Kit.at(Graph.make(h, Kit.GOLD, 270, 58), x + 210, y - 18))
		else:
			var b := StatBar.new()
			b.value = f.stats[k]
			b.top = f.potential[k]
			card.add_child(Kit.at(b, x + 210, y + 2, 230, 24))
			card.add_child(Kit.at(Kit.label("%d" % roundi(f.stats[k]), 27, "title"), x + 452, y - 3))
		y += 58.0
	card.add_child(Kit.at(Kit.label("Pale bar is his ceiling. Hold for history." if not full else "Last %d sessions" % f.history.get("boxing", []).size(), 20, "text"), 34, 544))

class StatBar extends Control:
	var value := 50.0
	var top := 80.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Kit.DIM)
		draw_rect(Rect2(0, 0, size.x * top / 100.0, size.y), Color("8a7566"))
		draw_rect(Rect2(0, 0, size.x * value / 100.0, size.y), Kit.GOLD)
