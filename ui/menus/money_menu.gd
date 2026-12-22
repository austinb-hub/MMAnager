class_name MoneyMenu
extends Menu
## Where it comes from and where it goes.

func build() -> void:
	body.add_child(Kit.at(Kit.label(Kit.money(Game.cash), 180, "title", Kit.GOLD if Game.cash >= 0 else Kit.RED), 110, 190))
	var inc := Game.weekly_income()
	var wages := Game.weekly_wages()
	var rent := Game.weekly_rent()
	var food := Game.weekly_food()
	var net := inc - wages - rent - food
	var y := 396.0
	for r in [["Gym members", inc], ["Staff wages", -wages], ["Rent", -rent], ["Food", -food], ["Each week", net]]:
		var last: bool = r[0] == "Each week"
		var s := Slab.new(Kit.INK if not last else (Kit.GREEN if net >= 0 else Color("8a2a20")))
		body.add_child(Kit.at(s, 100 + (760 - y) * Kit.SLANT, y, 560, 66))
		s.add_child(Kit.at(Kit.label(r[0], 28, "bold"), 36, 15))
		var v := Kit.label(Kit.money(r[1]), 36, "title")
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s.add_child(Kit.at(v, 280, 11, 240, 44))
		y += 74.0
	if net < 0:
		body.add_child(Kit.at(Kit.label("Broke in %d weeks without a fight" % maxi(0, floori(float(Game.cash) / -net)), 26, "bold"), 112, y + 10))
	var card := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(card, 800, 184, 760, 600))
	card.add_child(Kit.at(Kit.label("Lately", 30, "bold", Kit.GOLD), 116, 18))
	var yy := 64.0
	for i in mini(11, Game.ledger.size()):
		var e: Dictionary = Game.ledger[-1 - i]
		var x := (600.0 - yy) * Kit.SLANT + 24.0
		card.add_child(Kit.at(Kit.label(Game.date_text(int(e.day)), 21, "text"), x, yy))
		card.add_child(Kit.at(Kit.label(e.text, 23, "bold"), x + 130, yy - 1))
		var v := Kit.label(Kit.money(int(e.amount)), 25, "bold", Color("8FD0C0") if e.amount >= 0 else Color("FF9A8A"))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(Kit.at(v, x + 420, yy - 2, 200, 30))
		yy += 47.0
