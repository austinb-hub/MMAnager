extends Node
## Moves the player between the desk, menus, clips and fights.

var gym: GymView
var desk: Desk
var ui: CanvasLayer
var layer: Control            ## menus and screens go in here
var fight: Fight
var menu: Menu
var _skip := false
var _filming := false
var _reports: Array = []      ## [fighter, report, whole day?], shown one at a time
var _fade: ColorRect

func _ready() -> void:
	gym = GymView.new()
	add_child(gym)
	gym.add_office()
	ui = CanvasLayer.new()
	add_child(ui)
	desk = Desk.new()
	desk.gym = gym
	ui.add_child(desk)
	desk.opened.connect(open_menu)
	desk.pick_fighter.connect(_sign_another)
	desk.end_day.connect(_end_day)
	desk.play_days.connect(_play_days)
	desk.finish_day.connect(_finish_day)
	desk.answered.connect(_answer)
	layer = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(layer)
	var top := CanvasLayer.new()
	top.layer = 20
	add_child(top)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)
	Game.changed.connect(_refresh)
	Game.action_done.connect(_report.bind(false))
	Game.day_done.connect(_report.bind(true))
	Game.message.connect(func(t: String, good: bool) -> void: desk.toast(t, good))
	Game.run_over.connect(func(why: String) -> void: _over.call_deferred(why, false))
	Sfx.loop("room", -22.0)
	_new_run_screen()
	fade_to(0.0, 0.7)

## The calendar shows its own results while it plays days.
func _report(f: Fighter, r: Dictionary, whole_day: bool) -> void:
	if not (menu is CalendarMenu):
		_reports.append([f, r, whole_day])

func fade_to(a: float, secs: float) -> void:
	var t := create_tween()
	t.tween_property(_fade, "color:a", a, secs)
	await t.finished

func _refresh() -> void:
	if not Game.active or Game.roster.is_empty():
		return
	desk.visible = not _filming and fight == null
	desk.refresh()
	if fight == null and not _filming:
		gym.rebuild()
		gym.update_people()
		gym.office.refresh()

func _new_run_screen() -> void:
	_reports.clear()
	desk.visible = false
	var can := Game.has_save()
	Game.new_run()
	var scr := [null]
	var cont := func() -> void:
		scr[0].queue_free()
		if Game.load_run():
			_carry_on()
		else:
			_new_run_screen()
	scr[0] = Screens.prospects(layer, func(i: int) -> void:
		var f := Game.sign_prospect(i)
		Screens.head_coach(layer, f, func(id: String) -> void:
			Game.set_head(id, true)
			_refresh()
			desk.toast("Pick up the phone to book a fight", true)), cont if can else Callable())

func _sign_another() -> void:
	if menu:
		menu.close()
		menu = null
	Game.make_prospects(3, 37.0 + 3.0 * Game.roster.size())
	desk.visible = false
	Screens.prospects(layer, func(i: int) -> void:
		var f := Game.sign_prospect(i)
		_refresh()
		if f: desk.toast("%s joins the gym" % f.full_name(), true), Callable(), _refresh)

# ------------------------------------------------------------------ menus

func open_menu(what: String) -> void:
	if menu != null or _filming or fight != null or Game.current() == null:
		return
	var f := Game.current()
	match what:
		"train":
			var m := ActionMenu.new()
			m.menu = "train"
			menu = m
			layer.add_child(m)
			m.open("Train", Kit.RED, _advice(f), "Hold a picture for the full numbers." if not f.booking.is_empty() else "Book a fight to bring in camp coaches.")
			m.start.connect(_do)
		"life":
			var m := ActionMenu.new()
			m.menu = "life"
			menu = m
			layer.add_child(m)
			m.open("Life", Color("2f7f78"), "Nutrition: %s. %s" % [f.nutrition_word(), "%d day%s of home cooking left." % [f.meals, "" if f.meals == 1 else "s"] if f.food == "cook" else "On %s." % String(Data.food[f.food].name).to_lower()], "Hold a picture for the full numbers.")
			m.start.connect(_do)
			m.food.connect(_swap_menu.bind("food"))
		"food":
			menu = FoodMenu.new()
			layer.add_child(menu)
			menu.open("Food", Kit.GREEN, "Good food means better sleep, faster healing and better training.")
		"camp":
			menu = CampMenu.new()
			layer.add_child(menu)
			menu.open("Camp", Kit.RED, "%s is a %s. Pick up to three coaches for this fight." % [f.booking.opponent.last_name, f.booking.opponent.style], "One fee each. %s trains him for free." % Data.staff[Game.head].name)
		"phone":
			var m := PhoneMenu.new()
			menu = m
			layer.add_child(m)
			m.camp.connect(_swap_menu.bind("camp"))
			if not f.invite.is_empty():
				menu.open("Phone", Kit.RED, "Someone wants %s." % f.first_name)
			else:
				menu.open("Phone", Kit.RED, "" if not f.booking.is_empty() else "%d calls for %s." % [Game.offers.filter(func(o: Dictionary) -> bool: return o.fighter == f.id).size(), f.first_name], "" if not f.booking.is_empty() else "Hold a picture for the details.")
		"scout":
			var m := ScoutMenu.new()
			menu = m
			layer.add_child(m)
			m.open("Scout", Color("1F4E96"), "Know 60% of him to earn a camp buff.")
			m.start.connect(_do)
		"fighter":
			var m := FighterMenu.new()
			menu = m
			layer.add_child(m)
			m.open(f.last_name, Kit.RED)
		"corner":
			var m := CornerMenu.new()
			menu = m
			layer.add_child(m)
			m.open("Corner", Kit.RED, "They work on their own once the bell goes.")
			m.hire.connect(func() -> void:
				_swap_menu("gym")
				(menu as GymMenu).tab = "staff"
				menu.rebuild())
		"calendar":
			Game.end_tour()
			var m := CalendarMenu.new()
			menu = m
			layer.add_child(m)
			m.open("Calendar", Kit.RED)
			m.act.connect(_deal_with)
		"gym":
			var m := GymMenu.new()
			menu = m
			layer.add_child(m)
			m.open("Your gym", Color("1c4274"))
			m.sign_fighter.connect(_sign_another)
		"money":
			menu = MoneyMenu.new()
			layer.add_child(menu)
			menu.open("Money", Kit.GREEN)
	if menu:
		menu.closed.connect(func() -> void:
			menu = null
			_refresh())

func _swap_menu(what: String) -> void:
	menu.queue_free()
	menu = null
	open_menu(what)

func _advice(f: Fighter) -> String:
	var who := Game.head_name()
	if f.energy < 30.0: return "%s says: “He's running on fumes. Let him rest.”" % who
	if f.health < 50.0: return "%s says: “He's banged up. Look after him.”" % who
	var d := Game.days_to_fight(f)
	if d >= 0 and d <= 2: return "%s says: “Too late to get better. Get him fresh.”" % who
	if f.sharp < 35.0: return "%s says: “He's rusty. Get him some rounds.”" % who
	if f.energy > 70.0: return "%s says: “He's fresh. Push him today.”" % who
	return "%s says: “Steady work. No heroes.”" % who

# ------------------------------------------------------------------ actions

func _do(id: String) -> void:
	var f := Game.current()
	if _filming or not Game.blocked(f, id).is_empty():
		return
	if menu:
		menu.queue_free()
		menu = null
	_filming = true
	desk.visible = false
	var clips: Array = Data.actions[id].get("clips", [])
	if id == "physio" and not Game.upgrades.has("ice_bath"):
		clips = ["rest"]
	if not clips.is_empty():
		_skip = false
		var tap := _tap_catcher(f, id)
		await fade_to(0.0, 0.01)
		await gym.film(f, clips[randi() % clips.size()], func() -> bool: return _skip)
		tap.queue_free()
	else:
		await fade_to(1.0, 0.2)
		fade_to(0.0, 0.3)
	_filming = false
	Game.start_action(f, id)
	_carry_on()

func _end_day() -> void:
	if menu != null or _filming or fight != null or Game.current() == null:
		return
	Game.end_day(Game.current())
	_carry_on()

func _finish_day() -> void:
	if menu != null or _filming or fight != null or Game.current() == null:
		return
	Game.finish_day(Game.current())
	_carry_on()

func _play_days() -> void:
	open_menu("calendar")
	if menu is CalendarMenu:
		(menu as CalendarMenu).play()

## Goes to whatever stopped the planned days.
func _deal_with(kind: String, f: Fighter) -> void:
	menu.queue_free()
	menu = null
	if Game.roster.has(f):
		Game.select(f)
	if not kind in ["fight", "dayoff", "date", "call"]:
		Game.notices.pop_front()
	_refresh()
	match kind:
		"fight": _carry_on()
		"date": _answer(true)
		"invite", "ready": open_menu("phone")
		"hurt", "quitting": open_menu("life")
		"cash": open_menu("money")

func _answer(yes: bool) -> void:
	var f := Game.current()
	if not yes:
		Game.decline(f)
		_carry_on()
	elif f.request.kind == "dayoff":
		Game.take_special_day(f)
		_carry_on()
	else:
		Screens.special_day(layer, f, func(answers: Array) -> void:
			Game.take_special_day(f, answers)
			_carry_on())

func _tap_catcher(f: Fighter, id: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(c)
	var s := Slab.new(Kit.RED)
	c.add_child(Kit.at(s, -30, 790, 90 + Kit.font("title").get_string_size(String(Data.actions[id].name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x + 40, 84))
	s.add_child(Kit.at(Kit.label(Data.actions[id].name, 58, "title"), 66, 10))
	var coach := Game.coach_for(f, id)
	c.add_child(Kit.at(Kit.label("%s%s. Tap to skip" % [f.first_name, " with " + Data.staff[coach].name if coach != "" else ""], 24, "bold"), s.size.x + 4, 822))
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_skip = true)
	return c

## Shows what happened, then the next thing that needs you: a report, a fight, or the desk.
## Ordinary sessions only pop up on the desk. Injuries, breakthroughs and buffs stop you.
func _carry_on() -> void:
	_refresh()
	if fight != null or not Game.active:
		return
	while not _reports.is_empty():
		var r: Array = _reports.pop_front()
		if r[2]:
			if r[1].has("fight"):
				continue
			if r[1].get("planned", false):
				desk.toast("%s: %s" % [r[0].first_name, ", ".join(r[1].picks)], true)
				continue
			Screens.day_report(layer, r[0], r[1], _carry_on)
			return
		if r[1].planned:
			continue
		if not r[1].notes.is_empty() or r[1].has("buff"):
			Screens.report(layer, r[0], r[1], _carry_on)
			return
		if _reports.is_empty():
			desk.toast(_summary(r[1]), true)
	var due := Game.due_fighter()
	if due:
		_fight_night(due)

func _summary(r: Dictionary) -> String:
	var parts := []
	for k in r.gains:
		parts.append("%s +%.1f" % [Data.stat_name(k), r.gains[k]])
	if r.has("scouted"): parts.append("%d%% known" % roundi(r.scouted))
	if r.fans != 0: parts.append("%+d fans" % r.fans)
	if r.cash != 0: parts.append(("+" if r.cash > 0 else "") + Kit.money(r.cash))
	if parts.is_empty() or r.gains.is_empty():
		for k in ["health", "trust", "mood", "energy"]:
			if absf(r[k]) >= 1.0 and parts.size() < 3: parts.append("%s %+d" % [String(k).capitalize(), roundi(r[k])])
	return ",  ".join(parts)

# ------------------------------------------------------------------ fight night

func _fight_night(f: Fighter) -> void:
	if fight != null:
		return
	if menu:
		menu.queue_free()
		menu = null
	for c in layer.get_children():
		c.queue_free()
	_reports.clear()
	await fade_to(1.0, 0.5)
	desk.visible = false
	remove_child(gym)
	fight = Fight.new()
	add_child(fight)
	fight.setup(f, f.booking.opponent, Game.make_fight(f), f.booking)
	fight.finished.connect(func(res: Dictionary) -> void: _fight_done(f, res))
	await get_tree().process_frame
	fade_to(0.0, 0.5)
	fight.start()

func _fight_done(f: Fighter, res: Dictionary) -> void:
	await fade_to(1.0, 0.5)
	fight.queue_free()
	fight = null
	add_child(gym)
	move_child(gym, 0)
	gym.window_camera()
	var out := Game.finish_fight(f, res)
	_refresh()
	fade_to(0.0, 0.5)
	if not Game.active:
		return
	Screens.fight_result(layer, f, out, func() -> void:
		if Game.champion and out.title:
			_over("%s is champion of the world." % f.full_name(), true)
		else:
			_carry_on())

func _over(why: String, won: bool) -> void:
	if fight != null:
		return
	if menu:
		menu.queue_free()
		menu = null
	Screens.run_over(layer, why, won, func() -> void:
		if won:
			_carry_on()
		else:
			_new_run_screen())
