class_name PhoneMenu
extends Menu
## Fight offers, or the fight you already took.

signal camp

var _sel := 0
var _mine: Array = []

func build() -> void:
	var f := Game.current()
	if not f.booking.is_empty():
		_booked(f)
		return
	_mine = Game.offers.filter(func(o: Dictionary) -> bool: return o.fighter == f.id)
	var items := []
	for o in _mine:
		var opp: Fighter = o.opponent
		var r: Array = Game.estimate_range(f, o.estimate)
		items.append({"title": opp.last_name, "look": opp.look, "picture": Kit.pic("up_lights"),
			"facts": ["Win %d–%d%%" % r, Kit.money(o.purse), "%d days" % (int(o.day) - Game.day()), "Title fight" if o.title else opp.style.capitalize()],
			"rows": [["Record", opp.record()], ["Style", opp.style.capitalize()], ["Age", str(opp.age)], ["Promotion", o.org], ["Date", Game.date_text(o.day)], ["Rounds", str(o.rounds)], ["Purse", Kit.money(o.purse)], ["Win bonus", Kit.money(o.bonus)], ["Bonus for fans", "+%d%%" % roundi(60.0 * f.fame())], ["Your chance", "%d–%d%%" % r]]})
	if items.is_empty():
		body.add_child(Kit.at(Kit.label("No calls yet. Give it a day or two.", 44, "title"), 110, 380))
		return
	_sel = clampi(_sel, 0, items.size() - 1)
	var row := TileRow.new()
	body.add_child(Kit.at(row, 90, 206))
	row.setup(items, _sel, 1420.0)
	row.chosen.connect(_on_chosen)
	_on_chosen.call_deferred(_sel)

func _on_chosen(i: int) -> void:
	_sel = i
	var o: Dictionary = _mine[i]
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var b := go_button("Take it", "%s, %s" % [o.opponent.last_name, Game.date_text(o.day)], func() -> void:
		Game.accept_offer(o)
		Sfx.play("good", -6.0)
		camp.emit())
	b.name = "Go"

func _booked(f: Fighter) -> void:
	var o: Dictionary = f.booking
	var opp: Fighter = o.opponent
	body.add_child(Kit.at(Studio.make(f.look, 520, 600), 60, 190))
	body.add_child(Kit.at(Studio.make(opp.look, 520, 600), 1000, 190))
	var mid := Slab.new(Kit.INK)
	body.add_child(Kit.at(mid, 520, 230, 560, 470))
	var d := Game.days_to_fight(f)
	mid.add_child(Kit.at(Kit.label("%d day%s" % [d, "" if d == 1 else "s"] if d > 0 else "Tonight", 110, "title", Kit.GOLD), 96, 22))
	var y := 168.0
	for t in ["%s v %s" % [f.last_name, opp.last_name], o.org, "%s, 7 pm" % Game.date_text(o.day), "%d rounds, %s" % [o.rounds, Kit.money(o.purse)]]:
		mid.add_child(Kit.at(Kit.label(t, 31, "bold"), 74, y))
		y += 46.0
	var r: Array = Game.estimate_range(f, o.estimate)
	mid.add_child(Kit.at(Kit.label("Chance to win %d–%d%%" % r, 31, "bold", Kit.GOLD), 74, y))
	mid.add_child(Kit.at(Kit.label("Study him to sharpen this", 22, "text"), 62, y + 44))
	go_button("Camp", "%d of %d coaches hired\nAdd another" % [f.camp.size(), Game.MAX_CAMP], func() -> void: camp.emit(), f.camp.size() >= Game.MAX_CAMP)
