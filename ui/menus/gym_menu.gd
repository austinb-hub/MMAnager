class_name GymMenu
extends Menu
## Spend money: equipment, the building, and people.

signal sign_fighter

var tab := "equipment"
var _sel := 0
var _ids: Array = []

func build() -> void:
	var x := 660.0
	for t in [["equipment", "Equipment"], ["facility", "Building"], ["staff", "Hire"]]:
		var b := Slab.button(t[1], 32, Kit.GOLD if tab == t[0] else Kit.INK, Kit.INK if tab == t[0] else Kit.CREAM)
		body.add_child(Kit.at(b, x, 28))
		b.pressed.connect(func() -> void:
			tab = t[0]
			_sel = 0
			rebuild())
		x += b.size.x - 2.0
	var lvl := Game.gym_level()
	var nxt := Game.next_gym_level()
	var info := "%s, room for %d" % [lvl.name, int(lvl.roster)]
	if not nxt.is_empty():
		info += ".  %d more upgrade point%s to become a %s" % [int(nxt.points) - Game.gym_points(), "" if int(nxt.points) - Game.gym_points() == 1 else "s", String(nxt.name).to_lower()]
		if int(nxt.roster) > int(lvl.roster): info += " (room for %d)" % int(nxt.roster)
	body.add_child(Kit.at(Kit.label(info, 23, "bold"), 660, 100))
	var items := []
	_ids = []
	if tab == "staff":
		for id in Data.staff_order:
			var s: Dictionary = Data.staff[id]
			_ids.append(id)
			var hired := Game.corner.has(id)
			items.append({"title": String(s.name).split(" ")[-1], "picture": Kit.pic("staff_" + id), "owned": hired, "locked": ("Head coach" if id == Game.head else "In your corner") if hired else "",
				"facts": [s.role, "%s a week" % Kit.money(int(s.wage))],
				"rows": [["Name", s.name], ["Job", "Head coach, " + String(s.role).to_lower() if s.skill != "" else s.role], ["Skill level", "%d of 5" % int(s.level) if s.skill != "" else "Not a trainer"], ["Fight IQ", str(int(s.iq))], ["Inspiration", str(int(s.insp))], ["Medical", str(int(s.med))], ["Gets on with", _names(s.likes)], ["Clashes with", _names(s.clashes)]]})
	else:
		for id in Data.upgrade_order:
			var u: Dictionary = Data.upgrades[id]
			if u.kind != tab:
				continue
			_ids.append(id)
			var own := Game.upgrades.has(id)
			var why := Game.upgrade_blocked(id)
			items.append({"title": u.name, "picture": Kit.pic("up_" + id), "owned": own, "locked": "Owned" if own else (why if why.begins_with("Needs") else ""),
				"facts": [Kit.money(int(u.cost)), u.text], "rows": [["Cost", Kit.money(int(u.cost))], ["Effect", u.text], ["Gym points", str(int(u.points))]]})
	_sel = clampi(_sel, 0, items.size() - 1)
	var row := TileRow.new()
	body.add_child(Kit.at(row, 40, 206))
	row.setup(items, _sel, 1500.0)
	row.chosen.connect(_on_chosen)
	_on_chosen.call_deferred(_sel)
	if Game.roster.size() < Game.roster_cap():
		var sg := Slab.button("Sign a fighter", 34, Kit.RED)
		body.add_child(Kit.at(sg, 880, 822))
		sg.position.x = 866
		sg.pressed.connect(func() -> void: sign_fighter.emit())

func _names(ids: Array) -> String:
	return ", ".join(ids.map(func(i: String) -> String: return String(Data.staff[i].name).split(" ")[-1])) if not ids.is_empty() else "Nobody"

func _on_chosen(i: int) -> void:
	_sel = i
	var id: String = _ids[i]
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var b: Slab
	if tab == "staff":
		var s: Dictionary = Data.staff[id]
		if s.skill != "":
			var no := Game.head_blocked(id)
			b = go_button("Head coach", "%s a week\nReplaces %s" % [Kit.money(int(s.wage)), String(Data.staff[Game.head].name).split(" ")[-1]] if no == "" else no, func() -> void:
				if Game.set_head(id):
					Sfx.play("cash", -6.0)
					rebuild(), no != "")
		elif Game.staff.has(id):
			b = go_button("Let go", s.name, func() -> void:
				Game.release(id)
				rebuild())
		else:
			b = go_button("Hire", "%s a week\nYou have %s" % [Kit.money(int(s.wage)), Kit.money(Game.cash)], func() -> void:
				if Game.hire(id):
					Sfx.play("cash", -6.0)
					rebuild(), Game.cash < int(s.wage))
	else:
		var why := Game.upgrade_blocked(id)
		b = go_button("Buy", "%s\nYou have %s" % [Kit.money(int(Data.upgrades[id].cost)), Kit.money(Game.cash)] if why == "" else why, func() -> void:
			if Game.buy_upgrade(id):
				Sfx.play("cash", -6.0)
				rebuild(), why != "")
	b.name = "Go"
