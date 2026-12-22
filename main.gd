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
var _reports: Array = []
var _fade: ColorRect

func _ready() -> void:
	gym = GymView.new()
	add_child(gym)
	ui = CanvasLayer.new()
	add_child(ui)
	desk = Desk.new()
	ui.add_child(desk)
	desk.opened.connect(open_menu)
	desk.pick_fighter.connect(_sign_another)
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
	Game.action_done.connect(func(f: Fighter, r: Dictionary) -> void: _reports.append([f, r]))
	Game.message.connect(func(t: String, good: bool) -> void: desk.toast(t, good))
	Game.fight_due.connect(func(f: Fighter) -> void: _fight_night.call_deferred(f))
	Game.run_over.connect(func(why: String) -> void: _over.call_deferred(why, false))
	Sfx.loop("room", -22.0)
	_new_run_screen()
	fade_to(0.0, 0.7)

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

func _new_run_screen() -> void:
	desk.visible = false
	var can := Game.has_save()
	Game.new_run()
	var scr := [null]
	var cont := func() -> void:
		scr[0].queue_free()
		if Game.load_run():
			_refresh()
			Game.advance()
		else:
			_new_run_screen()
	scr[0] = Screens.prospects(layer, func(i: int) -> void:
		Game.sign_prospect(i)
		_refresh()
		desk.toast("Pick up the phone to book a fight", true), cont if can else Callable())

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
			m.open("Train", Kit.RED, _advice(f), "Hold a picture for the full numbers.")
			m.start.connect(_do)
		"recover":
			var m := ActionMenu.new()
			m.menu = "recover"
			menu = m
			layer.add_child(m)
			m.open("Recover", Color("2f7f78"), _advice(f), "Hold a picture for the full numbers.")
			m.start.connect(_do)
		"phone":
			var m := PhoneMenu.new()
			menu = m
			layer.add_child(m)
			m.start.connect(_do)
			menu.open("Phone", Kit.RED, "" if not f.booking.is_empty() else "%d calls for %s. The hard ones pay." % [Game.offers.filter(func(o: Dictionary) -> bool: return o.fighter == f.id).size(), f.first_name], "" if not f.booking.is_empty() else "Hold a picture for the details.")
		"scout":
			var m := ScoutMenu.new()
			menu = m
			layer.add_child(m)
			m.open("Scout", Color("1F4E96"), "Study 60% of his tape to earn a camp buff.")
			m.start.connect(_do)
		"fighter":
			var m := FighterMenu.new()
			menu = m
			layer.add_child(m)
			m.open(f.last_name, Kit.RED)
			m.start.connect(_do)
		"corner":
			menu = CornerMenu.new()
			layer.add_child(menu)
			menu.open("Corner", Kit.RED, "Pick three for fight night. They work on their own once the bell goes.")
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

func _advice(f: Fighter) -> String:
	var who := "Hank" if Game.staff.has("hank") else f.first_name
	if f.energy < 30.0: return "%s says: “He's running on fumes. Put him to bed.”" % who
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
	_reports.clear()
	desk.visible = false
	var clip: String = Data.actions[id].get("clip", "")
	if clip in ["bag", "kicks", "spar", "wrestle", "run", "rest", "ice"]:
		_skip = false
		var tap := _tap_catcher(f, id)
		await fade_to(0.0, 0.01)
		await gym.film(f, clip, func() -> bool: return _skip)
		tap.queue_free()
	else:
		await fade_to(1.0, 0.25)
		fade_to(0.0, 0.35)
	_filming = false
	Game.start_action(f, id)
	_show_reports()

func _tap_catcher(f: Fighter, id: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(c)
	var s := Slab.new(Kit.RED)
	c.add_child(Kit.at(s, -30, 790, 90 + Kit.font("title").get_string_size(String(Data.actions[id].name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x + 40, 84))
	s.add_child(Kit.at(Kit.label(Data.actions[id].name, 58, "title"), 66, 10))
	c.add_child(Kit.at(Kit.label("%s, %s to %s. Tap to skip" % [f.first_name, Game.clock_text(), Game.clock_text(Game.now + Game.action_minutes(Data.actions[id]))], 24, "bold"), s.size.x + 4, 822))
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_skip = true)
	return c

## Shows results one at a time. Coach-run sessions only get a small note.
func _show_reports() -> void:
	_refresh()
	if fight != null or not Game.active:
		return
	while not _reports.is_empty():
		var r: Array = _reports.pop_front()
		if r[1].auto:
			desk.toast("%s: %s done" % [r[0].first_name, Data.actions[r[1].action].name], true)
			continue
		Screens.report(layer, r[0], r[1], _show_reports)
		return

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
			Game.advance()
			_refresh())

func _over(why: String, won: bool) -> void:
	if fight != null:
		return
	if menu:
		menu.queue_free()
		menu = null
	Screens.run_over(layer, why, won, func() -> void:
		if won:
			Game.advance()
			_refresh()
		else:
			_new_run_screen())
