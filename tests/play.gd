extends Node
## Plays the real game, screens and all, with nobody watching. Catches crashes and dead ends.
## godot --headless --path . --fixed-fps 12 res://tests/play.tscn -- <fights>

var main: Node
var fights := 2
var moods := {}

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		fights = int(a[0])
	seed(9)
	DirAccess.remove_absolute(Game.SAVE_PATH)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	_press_first("SIGN HIM")
	await _wait(0.5)
	assert(Game.roster.size() == 1)
	_press_first("HIRE")
	await _wait(0.3)
	var guard := 0
	var seen := {}
	while Game.active and Game.fights_total < fights and guard < 4000:
		guard += 1
		await _wait(0.15)
		if main.fight != null:
			if not seen.has(main.fight):
				seen[main.fight] = true
				print("  fight night, day ", Game.day())
			await _wait(1.0)
			continue
		if _tap_screen():
			continue
		if _press_first("BACK TO THE GYM"):
			print("  result seen, record ", Game.current().record())
			continue
		if main._filming:
			main._skip = true
			continue
		var f := Game.current()
		if f == null:
			break
		if not f.request.is_empty():
			print("  asked: ", f.request.name)
			var special: bool = f.request.kind != "dayoff" and (guard % 2 == 0 or f.request.get("required", false))
			main.desk._answer(guard % 2 == 0 or special)
			await _wait(0.2)
			if special:
				for i in 3:
					var answers: Array = main.layer.get_children()[-1].find_children("*", "Slab", true, false).filter(func(n: Slab) -> bool: return n.clickable and not n.is_queued_for_deletion())
					answers[i]._press()
					await _wait(0.2)
			continue
		if not f.invite.is_empty():
			print("  call: ", f.invite.name)
			main.open_menu("phone")
			await _wait(0.2)
			_press_first("ACCEPT")
			await _wait(0.2)
			assert(f.dates.size() > 0)
			main.menu.close()
			await _wait(0.2)
		if not main.menu and f.booking.is_empty():
			main.open_menu("phone")
			await _wait(0.3)
			_press_first("TAKE IT")
			await _wait(0.2)
			if main.menu: main.menu.close()
			await _wait(0.2)
			if not f.booking.is_empty():
				print("  booked ", f.booking.opponent.full_name())
				main.open_menu("camp")
				await _wait(0.2)
				_press_first("HIRE")
				await _wait(0.2)
				print("  camp ", f.camp)
				main.menu.close()
				await _wait(0.2)
		for m in ["gym", "corner", "money", "fighter", "scout", "food"]:
			if not moods.has(m):
				moods[m] = true
				main.open_menu(m)
				await _wait(0.3)
				if m == "gym":
					_press_first("BUY")
					await _wait(0.2)
				main.menu.close()
				await _wait(0.2)
		if Game.fights_total > 0 and f.used == 0:       # the second camp runs on the calendar
			if not moods.has("calendar"):
				moods["calendar"] = true
				await _paint_by_hand(f)
			main._play_days()
			while main.menu is CalendarMenu and main.menu.playing:
				await _wait(0.5)
			var why := Game.stop()
			print("  planned to day %d, stopped for %s" % [Game.day(), why.get("kind", "nothing")])
			if main.menu is CalendarMenu:
				main._deal_with(why.kind, why.fighter)
				await _wait(0.3)
				if main.menu: main.menu.close()
				await _wait(0.2)
				if why.kind == "call": main._finish_day()
				if why.kind == "date":
					for i in 3:
						var answers: Array = main.layer.get_children()[-1].find_children("*", "Slab", true, false).filter(func(n: Slab) -> bool: return n.clickable and not n.is_queued_for_deletion())
						answers[i]._press()
						await _wait(0.2)
			continue
		var done := false
		var order := [["life", "cook"], ["life", "nap"]] if f.energy < 40.0 else [["life", "cook"], ["scout", "tape"]]
		if f.energy >= 40.0:
			var t := Game.trainings(f)
			order.append(["train", t[guard % t.size()]])
		order.append_array([["life", "stream"], ["life", "class"], ["life", "social"], ["life", "physio"], ["life", "nap"]])
		for o in order:
			if Game.blocked(f, o[1]) == "":
				main.open_menu(o[0])
				await _wait(0.2)
				main._do(o[1])
				done = true
				break
		if not done:
			main._end_day()
		await _wait(0.4)
	print("PLAYED %d fights by day %d, $%d, %s, upgrades %s" % [Game.fights_total, Game.day(), Game.cash, "still going" if Game.active else "run over", Game.upgrades])
	get_tree().quit(0 if Game.fights_total >= fights else 1)

## Real mouse events: pick Rest, then drag across the first two days of next week.
func _paint_by_hand(f: Fighter) -> void:
	main.open_menu("calendar")
	await _wait(0.3)
	var m: CalendarMenu = main.menu
	m._monday += 7
	m._fill()
	_press_first("REST")
	await _wait(0.2)
	Game.paint(f, m._monday, "hard")
	Game.paint(f, m._monday + 1, "hard")
	for step in [[0, "down"], [1, "move"], [1, "up"]]:
		var e: InputEventMouse = InputEventMouseMotion.new() if step[1] == "move" else InputEventMouseButton.new()
		e.position = Vector2(CalendarMenu.LEFT + (step[0] + 0.5) * CalendarMenu.CELL, CalendarMenu.TOP + 60.0)
		if e is InputEventMouseButton:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = step[1] == "down"
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	print("  dragged Rest: ", [Game.stamp_for(f, m._monday), Game.stamp_for(f, m._monday + 1)])
	assert(Game.stamp_for(f, m._monday) == "rest" and Game.stamp_for(f, m._monday + 1) == "rest")
	m.close()
	await _wait(0.2)

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _press_first(text: String) -> bool:
	for n in main.layer.find_children("*", "Slab", true, false) + main.layer.find_children("*", "Control", true, false):
		if n is Slab and n.clickable and not n.disabled:
			for l in n.find_children("*", "Label", true, false):
				if l.text == text:
					n._press()
					return true
	return false

## Carries on past a report card.
func _tap_screen() -> bool:
	for c in main.layer.get_children():
		for l in c.find_children("*", "Label", true, false):
			if l.text == "Tap to carry on" and not c.is_queued_for_deletion():
				var e := InputEventMouseButton.new()
				e.pressed = true
				e.button_index = MOUSE_BUTTON_LEFT
				c.gui_input.emit(e)
				return true
	return false
