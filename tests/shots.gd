extends Node
## Drives the real game and saves pictures of it, for checking looks without a screen.
## godot --path . res://tests/shots.tscn -- <folder> <scene>

var out := "/tmp"
var main: Node

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	seed(4)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	await call("_" + a[1])
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)

func _begin(s := 5) -> Fighter:
	for c in main.layer.get_children():
		c.queue_free()
	Game.new_run(s)
	var f := Game.sign_prospect(0)
	main._refresh()
	main._fade.visible = false
	return f

func _pick() -> void:
	await _frames(20)
	main._fade.color.a = 0.0
	await _frames(2)
	await _snap("pick")

func _desk() -> void:
	_begin()
	await _frames(24)
	await _snap("desk")

func _menus() -> void:
	var f := _begin()
	for m in ["train", "life", "food", "phone", "gym", "corner", "money"]:
		main.open_menu(m)
		await _frames(26)
		await _snap("menu_" + m)
		main.menu.close()
		await _frames(2)
	Game.accept_offer(Game.offers[1])
	f.scouted = 40.0
	f.camp_buffs = ["clear_head", "strong_hips"]
	Game.hire_camp(f, "duda")
	Game.hire_camp(f, "cho")
	f.picks = ["boxing", "cook"]
	f.used = 40
	for m in ["camp", "train", "life", "fighter", "scout", "phone"]:
		main.open_menu(m)
		await _frames(26)
		await _snap("menu2_" + m)
		main.menu.close()
		await _frames(2)

func _calendar() -> void:
	var f := _begin(6)
	await _frames(4)
	main.open_menu("calendar")
	await _frames(26)
	await _snap("cal_one")
	main.menu.close()
	await _frames(2)
	Game.cash = 99999
	for id in Data.upgrade_order:
		Game.buy_upgrade(id)
	while Game.roster.size() < Game.roster_cap():
		Game.make_prospects(3)
		Game.sign_prospect(0)
	Game.accept_offer(Game.offers.filter(func(o: Dictionary) -> bool: return o.fighter == f.id)[2])
	Game.use_week(Game.roster[1], "push")
	Game.use_week(Game.roster[2], "fame")
	Game.set_focus(Game.roster[1], "wrestling")
	for i in 4:
		for x in Game.roster: x.request = {}
		Game.play_day()
	main._reports.clear()
	Game.roster[2].dates = [Game._make_event(Game.roster[2], "podcast", 6)]
	main._refresh()
	await _frames(20)
	await _snap("cal_desk")
	main.open_menu("calendar")
	var m: CalendarMenu = main.menu
	m._brush = "hard"
	m._paint(Vector2i(5, 3))
	m._brush = "rest"
	m._paint(Vector2i(5, 2))
	m._paint(Vector2i(6, 3))
	m._brush = "fame"
	m._paint(Vector2i(6, 3))
	await _frames(26)
	await _snap("cal_four")
	m._show(Vector2i(5, 1))
	await _frames(4)
	await _snap("cal_hold")
	m._clear_info()
	m._choose("week", Game.roster[1])
	await _frames(4)
	await _snap("cal_week")
	m._choose("focus", Game.roster[1])
	await _frames(4)
	await _snap("cal_focus")
	m._monday += 7
	m._pick = {}
	m._fill()
	await _frames(4)
	await _snap("cal_next")
	m.play()
	await get_tree().create_timer(1.0).timeout
	await _snap("cal_play")
	while m.playing:
		await _frames(5)
	await _frames(5)
	await _snap("cal_stop")

func _wall() -> void:
	var f := _begin(6)
	for i in 3:
		f.request = {}
		Game.end_day(f)
	f.request = {}
	main._reports.clear()
	main._refresh()
	await get_tree().create_timer(5.0).timeout
	await _snap("wall_tour")
	for i in 9:
		f.request = {}
		Game.end_day(f)
	Game.end_tour()
	f.request = {}
	Game.accept_offer(Game.offers[0])
	f.dates = [Game._make_event(f, "podcast", Game.day() + 3)]
	main._reports.clear()
	main._refresh()
	await get_tree().create_timer(5.0).timeout
	await _snap("wall_fight")

func _gym() -> void:
	_begin()
	Game.cash = 99999
	for id in Data.upgrade_order:
		Game.buy_upgrade(id)
	main.desk.visible = false
	main.gym.office.visible = false
	main.gym.rebuild()
	await _frames(20)
	await _snap("gym_full")

func _fight() -> void:
	var f := _begin()
	Game.accept_offer(Game.offers[1])
	f.camp_buffs = ["battle_tested"]
	main._fight_night(f)
	await _frames(10)
	Engine.time_scale = 1.0
	var n := int(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 else 14
	var every := float(OS.get_cmdline_user_args()[3]) if OS.get_cmdline_user_args().size() > 3 else 1.5
	for i in n:
		await get_tree().create_timer(every).timeout
		await _snap("fight_%02d" % i)

func _moments() -> void:
	var f := _begin(6)
	Game.accept_offer(Game.offers[1])
	f.camp_buffs = ["battle_tested", "homework"]
	main.desk.visible = false
	main.remove_child(main.gym)
	var sim := Game.make_fight(f)
	var x := Fight.new()
	add_child(x)
	x.setup(f, f.booking.opponent, sim, f.booking)
	x.at = [Vector3(-0.7999999999999999, 0, 0), Vector3(0.7999999999999999, 0, 0)]
	x._cam_mode = "side"
	await _frames(12)
	await _snap("m0_stance")
	x._strikes({"side": 0, "seq": [{"move": "jab", "res": "block", "heavy": false}, {"move": "cross", "res": "hit", "heavy": true, "target": "head"}]})
	await _frames(7)
	await _snap("m1_cross")
	await _frames(12)
	x._strikes({"side": 1, "seq": [{"move": "head_kick", "res": "block", "heavy": false}]})
	await _frames(6)
	await _snap("m2_kick")
	await _frames(14)
	sim.sides[1].cut = 0.7
	sim.sides[1].head = 40.0
	x._takedown({"side": 0, "ok": true})
	await _frames(8)
	await _snap("m3_shot")
	await _frames(12)
	x._ground_strikes({"side": 0, "seq": [{"move": "mount_punch_r", "res": "hit", "heavy": true}, {"move": "mount_elbow", "res": "hit", "heavy": true}]})
	await _frames(4)
	await _snap("m4_ground")
	await _frames(14)
	sim.sides[0].cut = 0.8
	sim.sides[0].head = 30.0
	x._break({"round": 1, "dur": 7.0, "type": "break"})
	await _frames(14)
	await _snap("m5_corner")
	await _frames(130)
	x._ground = false
	x._strikes({"side": 0, "seq": [{"move": "hook", "res": "ko", "heavy": true}]})
	await _frames(11)
	await _snap("m6_ko")
	await _frames(20)
	x._celebrate(0)
	await _frames(16)
	await _snap("m7_win")

## The knockout, frame by frame, and both faces after a hard fight.
func _ko() -> void:
	var f := _begin(6)
	Game.accept_offer(Game.offers[1])
	main.desk.visible = false
	main.remove_child(main.gym)
	var sim := Game.make_fight(f)
	var x := Fight.new()
	add_child(x)
	x.setup(f, f.booking.opponent, sim, f.booking)
	x.at = [Vector3(-0.7, 0, 0), Vector3(0.7, 0, 0)]
	x._cam_mode = "side"
	x.hud.visible = false
	sim.sides[1].cut = 0.7
	sim.sides[1].head = 40.0
	sim.sides[0].head = 30.0
	sim.sides[0].body = 25.0
	await _frames(8)
	x._strikes({"side": 0, "seq": [{"move": "head_kick", "res": "ko", "heavy": true}]})
	for i in 7:
		await _frames(3 if i < 5 else 7)
		await _snap("k%d" % i)
	x._celebrate(0)
	await _frames(30)
	await _snap("k8_win")

## Every frame of a short exchange that ends in a knockout, for making a video.
func _reel() -> void:
	var f := _begin(6)
	Game.accept_offer(Game.offers[1])
	main.desk.visible = false
	main.remove_child(main.gym)
	var sim := Game.make_fight(f)
	var x := Fight.new()
	add_child(x)
	x.setup(f, f.booking.opponent, sim, f.booking)
	x.at = [Vector3(-0.75, 0, 0), Vector3(0.75, 0, 0)]
	x._cam_mode = "side"
	x.hud.visible = false
	await _frames(6)
	var acts := {4: [0, "jab", "hit", false, "cross", "hit", true], 34: [1, "low_kick", "block", false, "hook", "miss", false], 66: [0, "body_kick", "hit", false], 96: [0, "head_kick", "ko", true]}
	for i in 132:
		if acts.has(i):
			var a: Array = acts[i]
			var seq := []
			for k in range(1, a.size(), 3):
				seq.append({"move": a[k], "res": a[k + 1], "heavy": a[k + 2]})
			x._strikes({"side": a[0], "seq": seq})
		await _snap("r%03d" % i)

func _screens() -> void:
	await _frames(14)
	main._fade.color.a = 0.0
	await _frames(1)
	await _snap("s0_pick")
	var f := _begin(6)
	Game.accept_offer(Game.offers[1])
	for c in ["spar", "run"]:
		main.desk.visible = false
		var stop := [false]
		main.gym.film(f, c, func() -> bool: return stop[0])
		await _frames(9)
		await _snap("s1_" + c)
		stop[0] = true
		await _frames(6)
	main._refresh()
	f.invite = Game._make_event(f, "sponsor_gloves", 3)
	main.open_menu("phone")
	await _frames(26)
	await _snap("s2_call")
	main.menu.close()
	Game.answer_invite(f, true)
	f.request = f.dates[0].duplicate()
	f.request.text = "Glove advert today. It's in the diary."
	f.request.required = true
	main._refresh()
	await _frames(4)
	await _snap("s2_ask")
	f.request = {}
	main._refresh()
	await _frames(4)
	await _snap("s2_diary")
	f.request = f.dates[0]
	Screens.special_day(main.layer, f, func(_a: Array) -> void: pass)
	await _frames(12)
	await _snap("s2b_event")
	for c in main.layer.get_children(): c.queue_free()
	Screens.head_coach(main.layer, f, func(_a: String) -> void: pass)
	await _frames(12)
	await _snap("s2c_head")
	for c in main.layer.get_children(): c.queue_free()
	f.request = {}
	main._refresh()
	Screens.report(main.layer, f, {"action": "boxing", "gains": {"boxing": 2.1, "kicking": 1.0, "defence": 1.2}, "energy": -32.0, "health": -5.0, "mood": 1.0, "trust": 0.0, "notes": [{"text": "Breakthrough! It finally clicked.", "good": true}], "buff": "battle_tested", "planned": false}, func() -> void: pass)
	await _frames(6)
	await _snap("s3_report")
	for c in main.layer.get_children(): c.queue_free()
	for id in ["boxing", "cook", "open", "stream"]: Game._perform(f, id)
	main._reports.clear()
	f.today.notes.append({"text": "Camp buff earned: Slick", "good": true})
	f.today.merge({"day": 0, "nutrition": "OK", "to": {"energy": 72.0, "health": 98.0, "mood": 64.0, "trust": 61.0}})
	Screens.day_report(main.layer, f, f.today, func() -> void: pass)
	await _frames(12)
	await _snap("s3b_day")
	for c in main.layer.get_children(): c.queue_free()
	var out2 := Game.finish_fight(f, Game.make_fight(f).run_to_end())
	Screens.fight_result(main.layer, f, out2, func() -> void: pass)
	await _frames(12)
	await _snap("s4_result")
	for c in main.layer.get_children(): c.queue_free()
	Game.cash = 99999
	for id in Data.upgrade_order:
		Game.buy_upgrade(id)
	Game.make_prospects(3)
	Game.sign_prospect(1)
	main._refresh()
	await _frames(12)
	await _snap("s5_big_gym")
	Game.hire("rosa")
	main.open_menu("corner")
	await _frames(12)
	await _snap("s6_corner")
	main.menu.close()

func _clips() -> void:
	var f := _begin(6)
	main.desk.visible = false
	for c in ["wrestle", "run", "rest"]:
		var stop := [false]
		main.gym.film(f, c, func() -> bool: return stop[0])
		await _frames(13)
		await _snap("c_" + c)
		stop[0] = true
		await _frames(6)

## Use with --write-movie to record the start of a fight.
func _record() -> void:
	var f := _begin(6)
	Game.accept_offer(Game.offers[1])
	main._fight_night(f)
	await get_tree().create_timer(float(OS.get_cmdline_user_args()[2])).timeout

## Offers with their risk, held open for the numbers, then the results screen after a decision.
func _risk() -> void:
	var f := _begin()
	main.open_menu("phone")
	await _frames(20)
	await _snap("risk_offers")
	var row: Node = main.menu.body.get_children().filter(func(c: Node) -> bool: return c is TileRow)[0]
	row._on_held(true, 1)
	await _frames(6)
	await _snap("risk_numbers")
	main.menu.close()
	Game.accept_offer(Game.offers[2])
	main.open_menu("phone")
	await _frames(20)
	await _snap("risk_booked")
	main.menu.close()
	var res := {}
	for i in 60:
		f.booking.opponent.camp_buffs = ["slick", "deep_tank"]
		res = Game.make_fight(f).run_to_end()
		if res.method == "Decision":
			break
	Screens.fight_result(main.layer, f, Game.finish_fight(f, res), func() -> void: pass)
	await _frames(20)
	await _snap("risk_result")
