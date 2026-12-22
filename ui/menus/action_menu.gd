class_name ActionMenu
extends Menu
## Train and Recover. Shows every action for one menu from data/actions.json.

signal start(id: String)

var menu := "train"
var _row: TileRow
var _ids: Array = []
var _sel := 0

static func hours_text(mins: int) -> String:
	var h := roundi(mins / 60.0)
	return "%d hr%s" % [h, "" if h == 1 else "s"]

func build() -> void:
	var f := Game.current()
	_ids = Data.actions_for(menu)
	var items := []
	for id in _ids:
		var a: Dictionary = Data.actions[id]
		var p := Game.preview(f, id)
		var why := Game.blocked(f, id)
		var facts := [hours_text(p.minutes)]
		var rows := [["Takes", hours_text(p.minutes)], ["Done by", Game.clock_text(p.end)]]
		var best := ""
		for k in p.gains:
			if best == "" or p.gains[k] > p.gains[best]:
				best = k
			rows.append([Data.stat_name(k), "%.1f  +%.1f" % [f.stats[k], p.gains[k]]])
		if best != "":
			facts.append("%s +%.1f" % [Data.stat_short(best), p.gains[best]])
			facts.append("Risk %d%%" % ceili(p.risk))
			rows.append(["Injury risk", "%.1f%%" % p.risk])
			if p.coach != "": rows.append(["Coach", p.coach])
		else:
			if p.cash != 0: facts.append(Kit.money(p.cash))
			for k in ["energy", "health", "mood", "trust"]:
				if absf(p[k]) >= 1.0:
					if facts.size() < 3: facts.append("%s %+d" % [String(k).capitalize(), roundi(p[k])])
					rows.append([String(k).capitalize(), "%+d" % roundi(p[k])])
		if absf(p.sharp) > 0.0: rows.append(["Sharpness", "%+d" % roundi(p.sharp)])
		if a.has("camp"):
			var b: Dictionary = Data.buffs[a.camp]
			rows.append(["Camp buff", b.name + (" %d/%d" % [int(f.camp_counts.get(a.camp, 0)), int(b.need)] if not f.booking.is_empty() else "")])
		var it := {"id": id, "title": a.name, "facts": facts, "rows": rows, "locked": why, "picture": Kit.pic("act_" + String(a.image))}
		if best != "" and f.history.has(best):
			it["graph"] = f.history[best]
			it["graph_name"] = Data.stat_name(best) + " lately"
		items.append(it)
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
	_on_chosen.call_deferred(_sel)

func _on_chosen(i: int) -> void:
	_sel = i
	var id: String = _ids[i]
	var f := Game.current()
	var p := Game.preview(f, id)
	var why := Game.blocked(f, id)
	hud.preview(p)
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var b := go_button("Go", "%s\nDone by %s" % [Data.actions[id].name, Game.clock_text(p.end)] if why == "" else why, func() -> void: _go(id), why != "")
	b.name = "Go"

func _go(id: String) -> void:
	start.emit(id)
