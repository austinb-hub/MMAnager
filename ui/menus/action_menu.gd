class_name ActionMenu
extends Menu
## Train and Life. Train shows one tile per coach, Life shows data/actions.json.

signal start(id: String)
signal food

var menu := "train"
var _row: TileRow
var _ids: Array = []
var _sel := 0
var _day: Hud.DayBar
var _left: Label

func build() -> void:
	var f := Game.current()
	_ids = Game.trainings(f) if menu == "train" else Data.actions_for(menu)
	var items := []
	for id in _ids:
		items.append(_item(f, id))
	_sel = clampi(_sel, 0, _ids.size() - 1)
	if Game.blocked(f, _ids[_sel]) != "":
		for i in _ids.size():
			if Game.blocked(f, _ids[i]) == "":
				_sel = i
				break
	_row = TileRow.new()
	body.add_child(Kit.at(_row, 40, 206))
	_row.setup(items, _sel, 1500.0)
	_row.chosen.connect(_on_chosen)
	_day = Hud.DayBar.new()
	_day.shares = f.picks.map(func(id: String) -> int: return int(Data.actions[id].share))
	body.add_child(Kit.at(_day, 1066, 156, 460, 22))
	_left = Kit.label("%d%% of the day left" % f.left(), 23, "bold", Kit.GOLD)
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.add_child(Kit.at(_left, 1066, 122, 460, 30))
	if menu == "life":
		var b := Slab.button("Food plan", 30, Kit.GREEN)
		body.add_child(Kit.at(b, 868, 826))
		b.pressed.connect(func() -> void: food.emit())
	_on_chosen.call_deferred(_sel)

func _item(f: Fighter, id: String) -> Dictionary:
	var a: Dictionary = Data.actions[id]
	var p := Game.preview(f, id)
	var c := Game.coach_for(f, id) if menu == "train" else ""
	var rows := [["Takes", "%d%% of the day" % p.share]]
	var facts := []
	var best := ""
	for k in p.gains:
		if best == "" or p.gains[k] > p.gains[best]:
			best = k
		rows.append([Data.stat_name(k), "%.1f  +%.1f" % [f.stats[k], p.gains[k]]])
	if menu == "train":
		facts = ["%s +%.1f" % [Data.stat_short(best), p.gains[best]], Game.form(f, id), "Risk %d%%" % ceili(p.risk)]
		rows.append(["Condition", Game.form(f, id)])
		rows.append(["Injury risk", "%.1f%%" % p.risk])
		if c != "" and c == Game.head: rows.append(["Head coach", "Free"])
		if f.camp.has(c):
			var b: Dictionary = Data.buffs[Data.staff[c].signature]
			rows.append([b.name, "%d of %d" % [mini(int(b.need), int(f.camp_counts.get(Data.staff[c].signature, 0))), int(b.need)]])
			if Game.clash(c): rows.append(["Clashes with", String(Data.staff[Game.head].name).split(" ")[-1]])
	if p.fans != 0: facts.append("+%d fans" % p.fans)
	if p.cash != 0: facts.append(Kit.money(p.cash) if p.cash < 0 else "+" + Kit.money(p.cash))
	if a.has("meals"): facts.append("%d days of food" % int(a.meals))
	for k in ["health", "trust", "mood", "energy"]:
		if absf(p[k]) >= 1.0:
			if menu != "train" and facts.size() < 3: facts.append("%s %+d" % [String(k).capitalize(), roundi(p[k])])
			rows.append([String(k).capitalize(), "%+d" % roundi(p[k])])
	if absf(p.sharp) > 0.0: rows.append(["Sharpness", "%+d" % roundi(p.sharp)])
	if a.has("camp") and not f.booking.is_empty():
		var b: Dictionary = Data.buffs[a.camp]
		rows.append([b.name, "%d of %d" % [mini(int(b.need), int(f.camp_counts.get(a.camp, 0))), int(b.need)]])
	facts.append("%d%% of day" % p.share)
	var it := {"id": id, "title": a.name, "facts": facts, "rows": rows, "locked": Game.blocked(f, id), "picture": Kit.pic("staff_" + c) if c != "" else Kit.pic("act_" + String(a.image))}
	if best != "" and f.history.has(best):
		it["graph"] = f.history[best]
		it["graph_name"] = Data.stat_name(best) + " lately"
	return it

func _on_chosen(i: int) -> void:
	_sel = i
	var id: String = _ids[i]
	var f := Game.current()
	var p := Game.preview(f, id)
	var why := Game.blocked(f, id)
	hud.preview(p)
	_day.next = p.share if why == "" else 0
	_day.queue_redraw()
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var sub: String = Data.actions[id].name if p.coach == "" else "%s with\n%s" % [Data.actions[id].name, p.coach]
	var b := go_button("Go", sub if why == "" else why, func() -> void: _go(id), why != "")
	b.name = "Go"

func _go(id: String) -> void:
	start.emit(id)
