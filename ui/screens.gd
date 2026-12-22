class_name Screens
extends RefCounted
## Full-screen moments that are not menus: choosing a fighter, what just happened, results, the end.

## Three prospects side by side. Calls on_pick(index), or on_back if given.
static func prospects(parent: Control, on_pick: Callable, on_continue: Callable = Callable(), on_back: Callable = Callable()) -> Control:
	var root := _backdrop(parent, 0.80)
	var t := Slab.new(Kit.RED)
	root.add_child(Kit.at(t, -60, 0, 1120, 132))
	t.add_child(Kit.at(Kit.label("Pick your fighter", 108, "title"), 112, 8))
	if on_continue.is_valid():
		var c := Slab.button("Continue last run", 38, Kit.GOLD, Kit.INK)
		root.add_child(Kit.at(c, 1180, 30, 380, 76))
		c.pressed.connect(func() -> void: on_continue.call())
	if on_back.is_valid():
		var b := Slab.button("Back", 34)
		root.add_child(Kit.at(b, 1416, 34, 144, 70))
		b.pressed.connect(func() -> void:
			root.queue_free()
			on_back.call())
	for i in Game.prospects.size():
		var f := Game.prospects[i]
		var x := 40.0 + i * 508.0
		var card := Slab.new(Color("251c17"))
		card.shadow = 12.0
		root.add_child(Kit.at(card, x, 166, 560, 704))
		var st := Studio.make(f.look, 430, 560)
		card.add_child(Kit.at(st, 92, -14))
		st.actor.rotation.y = [0.45, 0.0, -0.45][i % 3]
		var bar := Slab.new(Color(Kit.INK, 0.95))
		card.add_child(Kit.at(bar, 0, 430, 560 - 430 * Kit.SLANT, 274))
		bar.add_child(Kit.at(Kit.label(f.full_name(), 42 if f.full_name().length() < 15 else 35, "title", Kit.GOLD), 58, 12))
		bar.add_child(Kit.at(Kit.label("%s, %d" % [f.style.capitalize(), f.age], 24, "bold"), 50, 58))
		var best: Array = Data.STAT_IDS.duplicate()
		best.sort_custom(func(a: String, b: String) -> bool: return f.stats[a] > f.stats[b])
		var y := 92.0
		for k in best.slice(0, 2):
			bar.add_child(Kit.at(Kit.label("%s %d" % [Data.stat_name(k), roundi(f.stats[k])], 22, "bold"), 44 - (y - 92) * 0.16, y))
			y += 28.0
		var yy := 92.0
		for tr in f.traits:
			var d: Dictionary = Data.people.traits[tr]
			bar.add_child(Kit.at(Kit.label(d.name, 23, "bold", Color("8FD0C0") if d.good else Color("FF9A8A")), 262 - (yy - 92) * 0.16, yy))
			yy += 28.0
		var go := Slab.button("Sign him", 42, Kit.GOLD, Kit.INK)
		bar.add_child(Kit.at(go, 20, 178, 420, 76))
		go.pressed.connect(func() -> void:
			root.queue_free()
			on_pick.call(i))
	return root

static func _backdrop(parent: Control, dark: float) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	root.add_child(copy)
	var c := ColorRect.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/blur.gdshader")
	m.set_shader_parameter("tint", Color(0.05, 0.035, 0.03, dark))
	c.material = m
	root.add_child(c)
	return root

## What an action did. Tap anywhere to carry on.
static func report(parent: Control, f: Fighter, r: Dictionary, done: Callable) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var a: Dictionary = Data.actions[r.action]
	var lines := []
	for k in r.gains:
		lines.append(["%s +%.1f" % [Data.stat_name(k), r.gains[k]], Kit.CREAM])
	if r.has("scouted"):
		lines.append(["%s studied %d%%" % [f.booking.opponent.last_name if not f.booking.is_empty() else "Opponent", roundi(r.scouted)], Kit.CREAM])
	for k in ["energy", "health", "mood", "trust"]:
		if absf(float(r[k])) >= 1.0 and (r.gains.is_empty() or k in ["energy", "health"]):
			lines.append(["%s %+d" % [String(k).capitalize(), roundi(r[k])], Kit.METERS[k]])
	for n in r.notes:
		lines.append([n.text, Color("8FD0C0") if n.good else Color("FF9A8A")])
	if r.has("buff"):
		lines.append(["Camp buff earned: %s" % Data.buffs[r.buff].name, Kit.GOLD])
	return _card(root, a.name, lines, r.notes.any(func(n: Dictionary) -> bool: return not n.good), done)

## The whole day on one card.
static func day_report(parent: Control, f: Fighter, r: Dictionary, done: Callable) -> Control:
	var root := _backdrop(parent, 0.45)
	var lines := [[", ".join(r.picks) if not r.picks.is_empty() else "He took it easy", Kit.CREAM]]
	var got: Array = r.gains.keys()
	got.sort_custom(func(a: String, b: String) -> bool: return r.gains[a] > r.gains[b])
	for i in range(0, mini(got.size(), 6), 2):
		lines.append([",  ".join(got.slice(i, i + 2).map(func(k: String) -> String: return "%s +%.1f" % [Data.stat_name(k), r.gains[k]])), Kit.GOLD])
	var extra := []
	if r.cash != 0: extra.append("%s%s" % ["+" if r.cash > 0 else "", Kit.money(r.cash)])
	if r.fans != 0: extra.append("%+d fans" % r.fans)
	extra.append("%s food" % r.nutrition)
	lines.append([",  ".join(extra), Kit.CREAM])
	for n in r.notes:
		lines.append([n.text, Color("8FD0C0") if n.good else Color("FF9A8A")])
	for k in ["energy", "health", "mood", "trust"]:
		lines.append(["%s  %d to %d" % [String(k).capitalize(), roundi(r.from[k]), roundi(r.to[k])], Kit.METERS[k]])
	return _card(root, Game.date_text(r.day), lines, false, done)

static func _card(root: Control, title: String, lines: Array, bad: bool, done: Callable) -> Control:
	var h := 104.0 + lines.size() * 38.0
	var card := Slab.new(Kit.INK)
	card.shadow = 10.0
	root.add_child(Kit.at(card, 60, 748 - h, 820, h))
	card.add_child(Kit.at(Kit.label(title, 56, "title", Kit.GOLD), h * Kit.SLANT + 24, 14))
	var y := 82.0
	for l in lines:
		var px := 27
		while px > 17 and Kit.font("bold").get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 780.0 - h * Kit.SLANT:
			px -= 1
		card.add_child(Kit.at(Kit.label(l[0], px, "bold", l[1]), (h - y) * Kit.SLANT + 28, y))
		y += 38.0
	root.add_child(Kit.at(Kit.label("Tap to carry on", 24, "bold"), 78, 764))
	card.position.x = -860
	card.create_tween().tween_property(card, "position:x", 60.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Sfx.play("bad" if bad else "good", -9.0)
	root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			root.queue_free()
			done.call())
	return root

## Three coaches to build the gym around. on_pick gets a staff id.
static func head_coach(parent: Control, f: Fighter, on_pick: Callable) -> Control:
	var root := _backdrop(parent, 0.80)
	var t := Slab.new(Kit.RED)
	root.add_child(Kit.at(t, -60, 0, 1120, 132))
	t.add_child(Kit.at(Kit.label("Pick a head coach", 100, "title"), 112, 12))
	root.add_child(Kit.at(Kit.wrap(Kit.label("%s is a %s. The head coach trains one art for free and leads the corner. Other arts need camp coaches." % [f.first_name, f.style], 22, "bold"), 480), 1080, 22))
	var ids := Data.staff_order.filter(func(id: String) -> bool: return Data.staff[id].get("first", false))
	for i in ids.size():
		var s: Dictionary = Data.staff[ids[i]]
		var card := Slab.new(Color("251c17"))
		card.shadow = 12.0
		card.picture = Kit.pic("staff_" + ids[i])
		card.picture_focus = Vector2(0.5, 0.1)
		root.add_child(Kit.at(card, 40.0 + i * 508.0, 166, 560, 704))
		var bar := Slab.new(Color(Kit.INK, 0.95))
		card.add_child(Kit.at(bar, 0, 430, 560 - 430 * Kit.SLANT, 274))
		bar.add_child(Kit.at(Kit.label(s.name, 42, "title", Kit.GOLD), 58, 12))
		var a: Dictionary = Data.actions[s.skill]
		bar.add_child(Kit.at(Kit.label("Trains %s for free" % String(a.name).to_lower(), 25, "bold"), 49, 62))
		var y := 96.0
		for k in a.gains:
			bar.add_child(Kit.at(Kit.label("%s, %s has %d" % [Data.stat_name(k), f.first_name, roundi(f.stats[k])], 22, "bold"), 44 - (y - 92) * 0.16, y))
			y += 27.0
		bar.add_child(Kit.at(Kit.label("%s a week" % Kit.money(int(s.wage)), 22, "bold", Color("8FD0C0")), 36, y))
		var go := Slab.button("Hire", 42, Kit.GOLD, Kit.INK)
		bar.add_child(Kit.at(go, 20, 184, 420, 72))
		go.pressed.connect(func() -> void:
			root.queue_free()
			on_pick.call(ids[i]))
	return root

## A special day: three questions, one after another. done gets the chosen answers.
static func special_day(parent: Control, f: Fighter, done: Callable) -> Control:
	var root := _backdrop(parent, 0.74)
	var r := f.request
	var t := Slab.new(Kit.RED)
	var tw := Kit.font("title").get_string_size(String(r.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	root.add_child(Kit.at(t, -60, 0, tw + 170, 132))
	t.add_child(Kit.at(Kit.label(r.name, 96, "title"), 112, 12))
	if int(r.cash) > 0:
		root.add_child(Kit.at(Kit.label("Pays %s" % Kit.money(int(r.cash)), 40, "title", Kit.GOLD), tw + 150, 44))
	root.add_child(Kit.at(Studio.make(f.look, 520, 700), 10, 170))
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	_ask(root, box, f, Game.event_questions(r), [], done)
	return root

static func _ask(root: Control, box: Control, f: Fighter, questions: Array, chosen: Array, done: Callable) -> void:
	for c in box.get_children():
		c.queue_free()
	if chosen.size() >= questions.size():
		root.queue_free()
		done.call(chosen)
		return
	var q: Dictionary = questions[chosen.size()]
	var card := Slab.new(Kit.CREAM)
	card.shadow = 8.0
	box.add_child(Kit.at(card, 520, 176, 1030, 150))
	card.add_child(Kit.at(Kit.label("%d of %d" % [chosen.size() + 1, questions.size()], 22, "bold", Kit.RED), 46, 14))
	card.add_child(Kit.at(Kit.wrap(Kit.label(q.q, 34, "bold", Kit.INK), 900), 44, 44))
	var y := 352.0
	for a: Dictionary in q.answers:
		var s := Slab.new(Kit.INK)
		s.clickable = true
		s.shadow = 6.0
		box.add_child(Kit.at(s, 500 - (y - 352.0) * Kit.SLANT, y, 1050, 140))
		s.add_child(Kit.at(Kit.label(a.tone, 24, "title", Kit.GOLD), 50, 14))
		s.add_child(Kit.at(Kit.label(a.text, 30, "bold"), 46, 48))
		var x := 40.0
		var e := Game.answer_effects(f, a)
		for k in e:
			var good: bool = float(e[k]) >= 0.0
			var text: String = "%s%s" % ["+" if good else "", Kit.money(int(e[k]))] if k == "cash" else "%s %+d" % [String(k).capitalize(), roundi(e[k])]
			s.add_child(Kit.at(Kit.label(text, 23, "bold", Color("8FD0C0") if good else Color("FF9A8A")), x, 96))
			x += Kit.font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 28.0
		s.pressed.connect(func() -> void: _ask(root, box, f, questions, chosen + [a], done))
		y += 156.0

static func fight_result(parent: Control, f: Fighter, o: Dictionary, done: Callable) -> Control:
	var root := _backdrop(parent, 0.72)
	var won: bool = o.won
	var t := Slab.new(Kit.GOLD if won else Color("8a2a20"))
	root.add_child(Kit.at(t, -60, 0, 1040, 176))
	t.add_child(Kit.at(Kit.label("%s wins" % f.last_name if won else "%s loses" % f.last_name, 130, "title", Kit.INK if won else Kit.CREAM), 116, 12))
	var how := String(o.entry.method)
	root.add_child(Kit.at(Kit.label("%s, round %d, %s" % [{"KO": "Knockout", "TKO": "Stopped on the ground", "Submission": "Submission", "Decision": ("Split" if o.res.get("split", false) else "Unanimous") + " decision", "Towel": "You threw in the towel"}[how], o.entry.round, o.entry.time], 34, "bold"), 1000, 40))
	root.add_child(Kit.at(Kit.label("%s, now %s" % [o.entry.opponent + " beaten" if won else "Beaten by " + o.entry.opponent, f.record()], 28, "text"), 1000, 88))
	var st := Studio.make(f.look, 480, 640, false, "celebrate" if won else "dejected")
	root.add_child(Kit.at(st, 20, 180))
	var s: Array = o.res.stats
	st.actor.set_marks(0.9, clampf((s[0].head - 8.0) / 42.0, 0.0, 1.0), 0.0, clampf(s[0].body / 32.0, 0.0, 1.0), clampf(s[0].legs / 24.0, 0.0, 1.0))
	var card := Slab.new(Color(Kit.INK, 0.95))
	root.add_child(Kit.at(card, 450, 204, 640, 556))
	var k := 556.0 * Kit.SLANT
	card.add_child(Kit.at(Kit.label(f.last_name, 30, "title", Kit.GOLD), k + 10, 18))
	var on := Kit.label(o.entry.opponent.split(" ")[-1], 30, "title")
	on.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(Kit.at(on, 340, 18, 266, 36))
	var y := 74.0
	for r in [["Strikes landed", "%d of %d" % [s[0].landed, s[0].thrown], "%d of %d" % [s[1].landed, s[1].thrown]], ["Knockdowns", s[0].knockdowns, s[1].knockdowns], ["Takedowns", "%d of %d" % [s[0].takedowns, s[0].shots], "%d of %d" % [s[1].takedowns, s[1].shots]],
		["Time on top", _mmss(s[0].control), _mmss(s[1].control)], ["Damage taken", roundi(s[0].damage_taken), roundi(s[1].damage_taken)], ["Judges", _cards(s[0], how), _cards(s[1], how)]]:
		var x := (556.0 - y) * Kit.SLANT + 24.0
		var line := ColorRect.new()
		line.color = Kit.DIM
		card.add_child(Kit.at(line, x, y - 8, 520, 2))
		card.add_child(Kit.at(Kit.label(str(r[1]), 27, "bold", Kit.GOLD), x, y + 24))
		card.add_child(Kit.at(Kit.label(r[0], 21, "text"), x, y - 2))
		var v := Kit.label(str(r[2]), 27, "bold")
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(Kit.at(v, x + 270, y + 24, 250, 34))
		y += 78.0
	# what the other man brought with him. Until now nobody told you
	var his: Array = s[1].get("buffs", [])
	root.add_child(Kit.at(Kit.label("%s had" % o.entry.opponent.split(" ")[-1] if not his.is_empty() else "%s had no buffs" % o.entry.opponent.split(" ")[-1], 24, "bold"), 462, 786))
	for i in his.size():
		root.add_child(Kit.at(Badge.make(his[i], 50.0), 460 + i * 58, 820))
	var side := Slab.new(Color(Kit.INK, 0.95))
	root.add_child(Kit.at(side, 1040, 204, 520, 556))
	var rows := [["Gym's cut", Kit.money(o.money), Kit.GOLD], ["Health", "%d of 100" % roundi(o.health), Kit.METERS.health], ["Fans", "%+d" % o.fans, Kit.METERS.trust]]
	var got: Array = o.learned.keys()
	got.sort_custom(func(a: String, b: String) -> bool: return o.learned[a] > o.learned[b])
	for g in got.slice(0, 3):
		rows.append([Data.stat_name(g), "+%.1f" % o.learned[g], Kit.CREAM])
	y = 28.0
	for r in rows:
		var x := (556.0 - y) * Kit.SLANT + 26.0
		side.add_child(Kit.at(Kit.label(r[0], 23, "text"), x, y))
		side.add_child(Kit.at(Kit.label(r[1], 46, "title", r[2]), x, y + 24))
		y += 86.0
	var go := Slab.new(Kit.GOLD)
	go.clickable = true
	root.add_child(Kit.at(go, 1056, 788, 580, 112))
	go.add_child(Kit.at(Kit.label("Back to the gym", 60, "title", Kit.INK), 52, 24))
	go.pressed.connect(func() -> void:
		root.queue_free()
		done.call())
	Sfx.play("good" if won else "bad", -6.0)
	return root

static func _cards(s: Dictionary, how: String) -> String:
	return "%d, %d, %d" % s.cards if how == "Decision" else "–"

static func _mmss(n: int) -> String:
	return "%d:%02d" % [n / 60, n % 60]

static func run_over(parent: Control, reason: String, won: bool, again: Callable) -> Control:
	var root := _backdrop(parent, 0.86)
	var t := Slab.new(Kit.GOLD if won else Kit.RED)
	root.add_child(Kit.at(t, -60, 90, 1180, 230))
	t.add_child(Kit.at(Kit.label("World champion" if won else "Run over", 170, "title", Kit.INK if won else Kit.CREAM), 116, 18))
	root.add_child(Kit.at(Kit.label(reason, 44, "bold"), 100, 350))
	var y := 450.0
	for r in [["Days in charge", str(Game.day())], ["Fights", str(Game.fights_total)], ["Gym", String(Game.gym_level().name)], ["Cash", Kit.money(Game.cash)]]:
		root.add_child(Kit.at(Kit.label(r[0], 32, "text"), 100, y))
		root.add_child(Kit.at(Kit.label(r[1], 44, "title", Kit.GOLD), 420, y - 8))
		y += 62.0
	var go := Slab.button("New run" if not won else "Keep going", 64, Kit.GOLD, Kit.INK)
	root.add_child(Kit.at(go, 1100, 740, 420, 110))
	go.pressed.connect(func() -> void:
		root.queue_free()
		again.call())
	return root
