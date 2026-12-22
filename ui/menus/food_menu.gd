class_name FoodMenu
extends Menu
## How he eats. Set it once: cheap plans cost time or health, dear ones cost money.

var _sel := 0
var _ids: Array = []

func build() -> void:
	var f := Game.current()
	_ids = Data.food_order
	_sel = _ids.find(f.food)
	var items := []
	for id in _ids:
		var p: Dictionary = Data.food[id]
		items.append({"title": p.name, "picture": Kit.pic(p.image), "facts": ["%s a week" % Kit.money(int(p.day) * 7), p.text] + (["His plan now"] if id == f.food else []),
			"rows": [["Each week", Kit.money(int(p.day) * 7)], ["Food", ["Poor", "OK", "Good", "Great"][0 if p.target < 35 else (2 if p.target < 85 else 3)]], ["Time", "One cook, 3 days" if id == "cook" else "None"]]})
	var row := TileRow.new()
	body.add_child(Kit.at(row, 90, 206))
	row.setup(items, _sel, 1420.0)
	row.chosen.connect(_on_chosen)
	_on_chosen.call_deferred(_sel)

func _on_chosen(i: int) -> void:
	_sel = i
	var f := Game.current()
	var id: String = _ids[i]
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var now: bool = id == f.food
	var b := go_button("Choose", "His plan now" if now else "Billed with the\nweekly wages", func() -> void:
		Game.set_food(f, id)
		Sfx.play("good", -8.0)
		close(), now)
	b.name = "Go"
