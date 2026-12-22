class_name CampMenu
extends Menu
## Coaches hired for one fight. Up to three, each with a fee and a buff to earn.

var _sel := 0
var _ids: Array = []

func build() -> void:
	var f := Game.current()
	_ids = Data.staff_order.filter(func(id: String) -> bool: return Data.staff[id].skill != "" and id != Game.head)
	var items := []
	for id in _ids:
		var s: Dictionary = Data.staff[id]
		var b: Dictionary = Data.buffs[s.signature]
		var a: Dictionary = Data.actions[s.skill]
		var clash := Game.clash(id)
		var hired := f.camp.has(id)
		var facts := [a.name, Kit.money(Game.camp_fee(f, id)), b.name]
		if clash: facts.append("Clashes")
		var rows := [["Name", s.name], ["Teaches", a.name], ["Skill level", "%d of 5" % int(s.level)]]
		for k in a.gains:
			rows.append([Data.stat_name(k), "%d now" % roundi(f.stats[k])])
		rows.append(["Fee for this camp", Kit.money(Game.camp_fee(f, id))])
		rows.append(["After %d sessions" % int(b.need), b.name])
		if clash: rows.append(["Clashes with %s" % String(Data.staff[Game.head].name).split(" ")[-1], "−20%"])
		items.append({"title": String(s.name).split(" ")[-1], "picture": Kit.pic("staff_" + id), "owned": hired, "locked": "In camp" if hired else "", "facts": facts, "rows": rows})
	_sel = clampi(_sel, 0, items.size() - 1)
	var row := TileRow.new()
	body.add_child(Kit.at(row, 90, 206))
	row.setup(items, _sel, 1420.0)
	row.chosen.connect(_on_chosen)
	var done := Slab.button("Done", 34, Kit.GREEN)
	body.add_child(Kit.at(done, 880, 822, 160, 64))
	done.pressed.connect(close)
	_on_chosen.call_deferred(_sel)

func _on_chosen(i: int) -> void:
	_sel = i
	var f := Game.current()
	var id: String = _ids[i]
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var why := Game.camp_blocked(f, id)
	var b := go_button("Hire", "%s, you have %s\n%d of %d in camp" % [Kit.money(Game.camp_fee(f, id)), Kit.money(Game.cash), f.camp.size(), Game.MAX_CAMP] if why == "" else why, func() -> void:
		if Game.hire_camp(f, id):
			Sfx.play("cash", -6.0)
			rebuild(), why != "")
	b.name = "Go"
