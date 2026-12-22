extends Node
## godot --headless --path . res://tests/tests.tscn

var failed := 0
var G: Node
var D: Node

func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		failed += 1

func _ready() -> void:
	G = Game
	D = Data
	_test_time()
	_test_multi()
	_test_gym()
	_test_corner()
	_test_fights()
	_test_clips()
	_test_save()
	_test_long_run()
	_test_bag()
	print("\n%s" % ("ALL PASSED" if failed == 0 else "%d FAILED" % failed))
	get_tree().quit(failed)

func _test_time() -> void:
	print("Time")
	G.new_run(7)
	check(G.prospects.size() == 3, "three prospects to choose from")
	var f: Fighter = G.sign_prospect(0)
	check(G.roster.size() == 1 and G.offers.size() == 3, "signed, with three offers waiting")
	var t: int = G.now
	var box: float = f.stats.boxing
	check(G.start_action(f, "bag"), "bag session starts")
	check(G.now == t + 120, "bag takes two hours")
	check(f.stats.boxing > box, "boxing went up")
	check(G.blocked(f, "sleep") != "", "no sleeping in the morning")
	check(G.blocked(f, "ice") == "Needs ice bath", "ice bath needs buying")
	G.now = G.day() * 1440 + 21 * 60
	check(G.blocked(f, "spar").begins_with("Gym closes"), "gym closes at night")
	check(G.blocked(f, "sleep") == "", "sleep allowed at night")

func _test_multi() -> void:
	print("Two fighters")
	G.new_run(8)
	G.sign_prospect(0)
	check(G.sign_prospect(0) == null, "a back room only holds one fighter") if not G.prospects.is_empty() else check(G.roster_cap() == 1, "a back room only holds one fighter")
	G.cash = 99999
	for id in ["bag_pro", "mats", "lights", "mirrors", "ice_bath", "weights"]:
		G.buy_upgrade(id)
	check(G.roster_cap() == 2, "a fight gym holds two")
	G.make_prospects(3)
	var b: Fighter = G.sign_prospect(1)
	var a: Fighter = G.roster[0]
	var t: int = G.now
	check(G.start_action(a, "spar"), "first fighter spars for three hours")
	check(G.now == t and G.current() == b, "clock waits for the second fighter")
	check(G.start_action(b, "run"), "second runs for one hour")
	check(G.now == t + 60 and G.current() == b and not a.is_free(G.now), "one hour later the runner is free first")
	check(G.start_action(b, "wrestle"), "runner wrestles")
	check(G.now == t + 180 and G.current() == a, "then the sparrer is free")
	G.start_action(a, "bag")
	check(G.current() == b or G.now > t + 180, "time keeps handing over")
	G.set_coach(a, "hank", true)
	G.set_coach(b, "hank", false)
	check(a.coach == "hank" and b.coach == "hank", "fighters can share a coach")
	check(a.auto and a.action != "", "a coach keeps his fighter busy on his own")

func _test_gym() -> void:
	print("Gym")
	G.new_run(9)
	G.sign_prospect(0)
	var f: Fighter = G.current()
	var before: float = G.preview(f, "bag").gains.boxing
	check(G.upgrade_blocked("cage") == "Needs new mats", "cage needs mats first")
	check(G.buy_upgrade("bag_pro"), "bought a bag")
	check(G.preview(f, "bag").gains.boxing > before * 1.2, "better bag, better sessions")
	check(G.cash == G.START_CASH - 650, "money left the account")
	check(G.hire("duda"), "hired a coach")
	check(G.preview(f, "wrestle").coach == "Pavel Duda", "he takes wrestling")

func _test_corner() -> void:
	print("Corner")
	var good: Dictionary = G.corner_stats(["hank", "rosa", "lou"])
	var bad: Dictionary = G.corner_stats(["hank", "duda", "marsh"])
	check(good.good.size() == 2 and good.bad.is_empty(), "friends give a bonus")
	check(bad.bad.size() == 2, "rivals clash")

func _test_fights() -> void:
	print("Fights")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var methods := {}
	var wins := 0
	var exch := 0
	var rounds := 0
	var n := 400
	for i in n:
		var a := Fighter.generate(rng, 50.0)
		var b := Fighter.generate(rng, 50.0)
		var s := FightSim.new(a, b, 3, {"iq": 5, "insp": 5, "med": 4, "good": [], "bad": []}, i)
		var guard := 0
		while guard < 1000:
			var e := s.next()
			guard += 1
			if e.type == "end":
				break
			exch += 1
		var r := s.result
		methods[r.method] = methods.get(r.method, 0) + 1
		wins += 1 if r.winner == 0 else 0
		rounds += r.round
	print("        methods %s, side 0 won %d%%, %.1f events and %.1f rounds a fight" % [methods, wins * 100 / n, float(exch) / n, float(rounds) / n])
	check(methods.size() >= 4, "fights end in different ways")
	check(methods.get("Decision", 0) > n * 0.2 and methods.get("Decision", 0) < n * 0.75, "a fair share go the distance")
	var strong := 0
	for i in 200:
		var s := FightSim.new(Fighter.generate(rng, 62.0), Fighter.generate(rng, 48.0), 3, {}, i)
		strong += 1 if s.run_to_end().winner == 0 else 0
	print("        much better fighter wins %d%%" % (strong / 2))
	check(strong > 140 and strong < 199, "the better man usually wins")
	var with := 0
	var without := 0
	for i in 400:
		var a := Fighter.generate(rng, 50.0)
		var b := Fighter.generate(rng, 50.0)
		with += 1 if FightSim.new(a, b, 3, {"iq": 10, "insp": 9, "med": 9, "good": [], "bad": []}, i).run_to_end().winner == 0 else 0
		without += 1 if FightSim.new(a, b, 3, {"iq": 1, "insp": 1, "med": 0, "good": [], "bad": []}, i).run_to_end().winner == 0 else 0
	print("        win rate with a great corner %d%%, a poor one %d%%" % [with / 4, without / 4])
	check(with > without + 15, "a good corner matters")
	var t := FightSim.new(Fighter.generate(rng, 50.0), Fighter.generate(rng, 50.0), 3, {}, 3)
	t.throw_towel()
	check(t.result.method == "Towel" and t.result.winner == 1, "towel ends it as a loss")

func _test_save() -> void:
	print("Saving")
	G.new_run(11)
	G.sign_prospect(2)
	G.accept_offer(G.offers[0])
	var f: Fighter = G.current()
	G.start_action(f, "bag")
	var snap := [G.now, G.cash, f.full_name(), f.booking.opponent.full_name(), snappedf(f.stats.boxing, 0.01)]
	G.save_run()
	check(G.load_run(), "loads")
	f = G.current()
	check(snap == [G.now, G.cash, f.full_name(), f.booking.opponent.full_name(), snappedf(f.stats.boxing, 0.01)], "comes back the same")
	check(G.make_fight(f).run_to_end().has("winner"), "saved fight still works")

## Plays full runs with a simple routine, to catch dead ends and broken balance.
func _test_long_run() -> void:
	print("Long runs")
	var summary := []
	for n in 6:
		G.new_run(100 + n)
		var f: Fighter = G.sign_prospect(n % 3)
		var due := []
		var cb := func(x: Fighter) -> void: due.append(x)
		G.fight_due.connect(cb)
		var steps := 0
		while G.active and steps < 1200 and f.wins + f.losses < 8:
			steps += 1
			if not due.is_empty():
				due.clear()
				G.finish_fight(f, G.make_fight(f).run_to_end())
				continue
			if f.booking.is_empty() and f.health > 70.0 and not G.offers.is_empty():
				G.accept_offer(G.offers[0])
			if not f.request.is_empty():
				G.answer_request(f, true)
				continue
			var order := ["sleep", "nap"] if f.energy < 45.0 else ["wrestle", "spar", "bag", "run", "nap", "sleep"]
			if f.health < 60.0:
				order = ["physio", "sleep", "nap"]
			var did := false
			for id in order:
				if G.blocked(f, id) == "":
					did = G.start_action(f, id)
					break
			if not did:
				G._move_clock(G.now + 60)
				f.energy = minf(100.0, f.energy + 3.0)
				G.advance()
		G.fight_due.disconnect(cb)
		summary.append("%s, day %d, $%d, rating %.0f, trust %.0f" % [f.record(), G.day(), G.cash, f.rating(), f.trust])
		check(f.wins + f.losses >= 8 or not G.active, "run %d reaches eight fights or ends (%d steps)" % [n, steps])
	for s in summary:
		print("        " + s)

## Every move, reaction and hold the fight can ask for has to be in the models, or it would silently not play.
func _test_clips() -> void:
	print("Moves")
	var need := ["idle", "idle_tired", "idle_hurt", "step_fwd", "step_back", "step_left", "step_right", "dash_fwd", "dash_back", "block", "block_body", "check",
		"ko_flash", "ko_body", "get_up", "get_up_body", "takedown_att", "takedown_def", "sprawl_att", "sprawl_def", "mount_top_idle", "mount_bottom_idle",
		"mount_bottom_cover", "mount_bottom_hit", "mount_bottom_hit_l", "mount_bottom_out", "mount_up", "standup_top", "standup_bottom", "win_walk", "celebrate",
		"stand", "raised", "raised_r", "dejected", "sit", "ice", "run", "bag_combo"]
	for id in Data.moves:
		var m: Dictionary = Data.moves[id]
		need.append(id)
		if not m.get("ground", false):
			need.append_array([m.react, m.fall])
			need.append_array(m.evade.filter(func(e: String) -> bool: return e != "back"))
	for h in FightSim.SUBMISSIONS:
		need.append_array([h + "_top", h + "_bottom", h + "_top_esc", h + "_bottom_esc", h + "_up"])
	var a := Actor.fighter({})
	var lost := need.filter(func(c: String) -> bool: return not a.anim.has_animation(c) or not Data.clips.has(c))
	check(lost.is_empty(), "every clip a fight asks for exists %s" % [lost])
	a.free()
	var r := Actor.referee({})
	lost = ["ref_idle", "ref_low", "ref_walk", "ref_back", "ref_run", "ref_stop", "ref_go", "ref_raise", "ref_raise_l", "stand"].filter(func(c: String) -> bool: return not r.anim.has_animation(c))
	check(lost.is_empty(), "the referee has all his moves %s" % [lost])
	r.free()

## One straight right at chest height, then hands off. Returns the furthest swing in metres.
func _punch(bag: HeavyBag, fps: float) -> float:
	var far := 0.0
	for i in int(fps * 0.2):
		var x := func(t: float) -> float: return lerpf(-0.6, -0.14, clampf(t / 0.1, 0.0, 1.0)) if t < 0.15 else lerpf(-0.14, -0.6, (t - 0.15) / 0.05)
		bag.advance(1.0 / fps, [{"id": 0, "from": Vector3(x.call(i / fps), 1.4, 0.0), "to": Vector3(x.call((i + 1) / fps), 1.4, 0.0), "r": 0.05, "max": 400.0}])
		far = maxf(far, bag._p.x)
	for i in int(fps):
		bag.advance(1.0 / fps, [])
		far = maxf(far, bag._p.x)
	return far

func _test_bag() -> void:
	print("Heavy bag")
	for model in ["bag_old", "bag_pro"]:
		var bag := HeavyBag.make(model)
		for i in 120:
			bag.advance(1.0 / 60.0, [])
		check(bag._p.distance_to(bag._home) < 0.005, "%s hangs still" % model)
		var far := _punch(bag, 60.0)
		check(far > 0.03 and far < 0.30, "a punch swings it %.0f cm" % (far * 100.0))
		check(bag._dents[0].kept > 0.002, "the leather holds the dent")
		for i in 60 * 12:
			bag.advance(1.0 / 60.0, [])
		check(bag._p.distance_to(bag._home) < 0.01 and bag._dents[0].kept < 0.001, "it settles and fills out")
		var slow := HeavyBag.make(model)
		var far_slow := _punch(slow, 20.0)
		check(absf(far_slow - far) < 0.25 * far, "same swing at 20 fps (%.0f cm)" % (far_slow * 100.0))
		bag.free()
		slow.free()
