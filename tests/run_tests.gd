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
	_test_day()
	_test_multi()
	_test_gym()
	_test_camp()
	_test_food()
	_test_special()
	_test_corner()
	_test_fights()
	_test_save()
	_test_long_run()
	_test_bag()
	print("\n%s" % ("ALL PASSED" if failed == 0 else "%d FAILED" % failed))
	get_tree().quit(failed)

func _test_day() -> void:
	print("A day")
	G.new_run(7)
	check(G.prospects.size() == 3, "three prospects to choose from")
	var f: Fighter = G.sign_prospect(0)
	G.set_head("hank", true)
	check(G.roster.size() == 1 and G.offers.size() == 3, "signed, with three offers waiting")
	var box: float = f.stats.boxing
	var fresh: float = G.preview(f, "boxing").gains.boxing
	check(G.trainings(f) == ["boxing", "open"], "the head coach's art and the open gym, nothing else")
	check(G.blocked(f, "wrestling") == "Needs a coach", "no wrestling without a coach")
	check(G.start_action(f, "boxing") and f.left() == 75, "a session takes a quarter of the day")
	check(f.stats.boxing > box, "boxing went up")
	check(G.form(f, "boxing") == "Repeat" and G.preview(f, "boxing").gains.boxing < fresh * 0.75, "the same coach again gives less")
	check(G.start_action(f, "cook") and G.blocked(f, "cook") == "Done today", "everyday things once a day")
	G.start_action(f, "open")
	G.start_action(f, "nap")
	check(f.left() == 20 and G.blocked(f, "open") == "No time left today", "cannot overspend the day")
	var d: int = G.day()
	G.start_action(f, "stream")
	check(G.day() == d + 1 and f.left() == 100 and f.picks.is_empty(), "the day ends by itself when nothing fits")
	f.energy = 5.0
	G.end_day(f)
	var long: float = f.energy
	f.energy = 5.0
	f.request = {}
	f.used = 85
	G.end_day(f)
	check(long > f.energy + 20.0, "an early night is worth more sleep")
	f.request = {}
	f.energy = 15.0
	check(G.blocked(f, "boxing") == "Too tired", "too tired to train")

func _test_multi() -> void:
	print("Two fighters")
	G.new_run(8)
	G.sign_prospect(0)
	check(G.roster_cap() == 1, "a back room only holds one fighter")
	G.cash = 99999
	for id in ["bag_pro", "mats", "lights", "mirrors", "ice_bath", "weights"]:
		G.buy_upgrade(id)
	check(G.roster_cap() == 2, "a fight gym holds two")
	G.make_prospects(3)
	var b: Fighter = G.sign_prospect(1)
	var a: Fighter = G.roster[0]
	G.select(a)
	var d: int = G.day()
	G.end_day(a)
	check(G.day() == d and G.current() == b, "the night waits for the second fighter")
	G.end_day(b)
	check(G.day() == d + 1, "then the day turns")
	G.set_auto(a, true)
	var got := []
	var cb := func(x: Fighter, r: Dictionary) -> void: got.append([x, r])
	G.day_done.connect(cb)
	G.select(b)
	G.end_day(b)
	G.day_done.disconnect(cb)
	check(G.day() == d + 2 and got[0][0] == a and got[0][1].picks.size() >= 3, "the head coach fills a day on his own")

func _test_gym() -> void:
	print("Gym")
	G.new_run(9)
	G.sign_prospect(0)
	var f: Fighter = G.current()
	var before: Dictionary = G.preview(f, "boxing").gains
	check(G.upgrade_blocked("cage") == "Needs new mats", "cage needs mats first")
	check(G.buy_upgrade("bag_pro"), "bought a bag")
	check(G.preview(f, "boxing").gains.boxing > before.boxing * 1.2, "better bag, better boxing")
	check(G.cash == G.START_CASH - 650, "money left the account")
	G.buy_upgrade("weights")
	check(G.preview(f, "boxing").gains.power > before.power * 1.6, "weights build power")
	check(not G.hire("duda") and G.hire("rosa"), "only corner staff are hired for the corner")
	check(G.set_head("duda") and G.trainings(f) == ["wrestling", "open"], "a new head coach brings his own art")

func _test_camp() -> void:
	print("Camp")
	G.new_run(12)
	G.sign_prospect(0)
	G.set_head("hank", true)
	var f: Fighter = G.current()
	check(not G.hire_camp(f, "duda"), "no camp without a fight")
	G.accept_offer(G.offers[0])
	var cash: int = G.cash
	check(G.hire_camp(f, "duda") and G.cash == cash - G.camp_fee(f, "duda"), "a camp coach costs one fee")
	check(not G.hire_camp(f, "hank"), "the head coach is already there")
	G.hire_camp(f, "amado")
	G.hire_camp(f, "cho")
	check(G.camp_blocked(f, "marsh") == "Camp is full", "three at most")
	check(G.clash("duda") and not G.clash("amado"), "Duda clashes with Hank")
	f.booking.day = G.day() + 20
	for i in 6:
		f.request = {}
		f.energy = 100.0
		f.health = 100.0
		f.used = 0
		f.day_over = false
		G.start_action(f, "wrestling")
	check(f.camp_buffs.has("strong_hips"), "six sessions earn the coach's buff")
	G.finish_fight(f, G.make_fight(f).run_to_end())
	check(f.camp.is_empty() and G.trainings(f) == ["boxing", "open"], "camp breaks up after the fight")

func _test_food() -> void:
	print("Food")
	G.new_run(13)
	var f: Fighter = G.sign_prospect(0)
	var out := {}
	for id in D.food_order:
		f.food = id
		f.nutrition = 50.0
		f.meals = 0
		for i in 8:
			if id == "cook" and f.meals == 0:
				f.request = {}
				G.start_action(f, "cook")
			f.request = {}
			G.end_day(f)
		out[id] = f.nutrition_word()
	check(out == {"takeaway": "Poor", "cook": "Good", "delivery": "Good", "nutritionist": "Great"}, "each plan settles where it should %s" % out)
	check(G.ledger.any(func(e: Dictionary) -> bool: return e.text == "Food" and e.amount < 0), "food is on the weekly bill")

func _test_special() -> void:
	print("Special days")
	G.new_run(14)
	var f: Fighter = G.sign_prospect(0)
	for id in D.events:
		f.request = G._make_event(f, id)
		var qs: Array = G.event_questions(f.request)
		check(qs.size() == 3 and qs[0] != qs[1] and qs.all(func(q: Dictionary) -> bool: return q.answers.size() == 3), id + " asks three different things")
	f.request = G._make_event(f, "sponsor_gloves")
	check(G.blocked(f, "boxing") == "Answer him first", "answer before planning the day")
	var d: int = G.day()
	var cash: int = G.cash
	G.take_special_day(f, G.event_questions(f.request).map(func(q: Dictionary) -> Dictionary: return q.answers[0]))
	check(G.day() == d + 1 and G.cash > cash, "a sponsor day pays and takes the whole day")
	f.request = {"kind": "dayoff", "name": "Day off", "text": ""}
	var trust: float = f.trust
	G.decline(f)
	check(f.trust < trust and f.left() == 100, "saying no costs trust, not time")
	f.dates = []
	f.request = {}
	f.invite = G._make_event(f, "podcast", G.day() + 2)
	G.answer_invite(f, true)
	check(f.invite.is_empty() and f.dates.size() == 1 and f.left() == 100, "saying yes on the phone only fills the diary")
	G.end_day(f)
	f.request = {}
	G.end_day(f)
	check(f.request.get("id") == "podcast" and f.dates.is_empty(), "and the day comes round")
	G.decline(f)
	check(not f.request.is_empty(), "a promise cannot be broken")
	f.request = {}
	f.last_event = G.day()
	f.invite = G._make_event(f, "paper", G.day() + 2)
	G.end_day(f)
	check(f.invite.is_empty(), "an ignored call lapses the day before")
	f.dates = [G._make_event(f, "paper", G.day() + 7)]
	var o: Dictionary = G.offers.filter(func(x: Dictionary) -> bool: return x.fighter == f.id)[0]
	o.tier = 1
	o.day = G.day() + 8
	G.accept_offer(o)
	check(f.dates.size() == 1 and f.dates[0].id == "press_conference" and f.dates[0].day == o.day - 2, "a pro fight books its press conference and clears the days before it")
	f.dates = []
	f.sharp = 80.0
	f.request = {}
	o.day = G.day() + 3
	G.end_day(f)
	check(f.sharp < 80.0, "rest costs sharpness")
	f.sharp = 80.0
	for i in 2:
		f.request = {}
		G.end_day(f)
	check(f.sharp == 80.0, "but not in the last two days before a fight")
	check(G.due_fighter() == f and G.blocked(f, "boxing") == "Fight night", "fight day goes straight to the fight")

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
	G.set_head("amado", true)
	G.hire_camp(f, "marsh")
	G.start_action(f, "kicking")
	f.request = G._make_event(f, "podcast")
	f.dates = [G._make_event(f, "paper", G.day() + 3)]
	var snap := [G.head, f.camp, f.left(), f.picks, G.day(), G.cash, f.full_name(), f.booking.opponent.full_name(), snappedf(f.stats.boxing, 0.01)]
	G.save_run()
	check(G.load_run(), "loads")
	f = G.current()
	check(G.event_questions(f.request).size() == 3, "a waiting question survives")
	check(int(f.dates[0].day) == G.day() + 3 and G.event_questions(f.dates[0]).size() == 3, "and so does the diary")
	check(snap == [G.head, f.camp, f.left(), f.picks, G.day(), G.cash, f.full_name(), f.booking.opponent.full_name(), snappedf(f.stats.boxing, 0.01)], "comes back the same")
	check(G.make_fight(f).run_to_end().has("winner"), "saved fight still works")

## Plays full runs with a simple routine, to catch dead ends and broken balance.
func _test_long_run() -> void:
	print("Long runs")
	var summary := []
	for n in 9:
		G.new_run(100 + n)
		var f: Fighter = G.sign_prospect(n % 3)
		G.set_head(["hank", "duda", "amado"][n % 3], true)
		var days := {}
		var steps := 0
		var asked := 0
		while G.active and steps < 1500 and f.wins + f.losses < 8:
			steps += 1
			if G.due_fighter():
				G.finish_fight(f, G.make_fight(f).run_to_end())
				continue
			if not f.request.is_empty():
				asked += 1
				G.take_special_day(f, G.event_questions(f.request).map(func(q: Dictionary) -> Dictionary: return q.answers[steps % 3]) if f.request.kind != "dayoff" else [])
				continue
			if not f.invite.is_empty():
				G.answer_invite(f, true)
			if f.booking.is_empty() and f.health > 70.0 and not G.offers.is_empty():
				G.accept_offer(G.offers[0])
				for id in ["duda", "hank", "cho"].slice(0, 1 if int(f.booking.tier) == 0 else 3):
					G.hire_camp(f, id)
			var order: Array = ["cook"]
			if f.health < 65.0: order.append("physio")
			if f.energy > 45.0 and f.picks.size() < 4:
				var t: Array = G.trainings(f)
				t.sort_custom(func(x: String, y: String) -> bool: return f.picks.count(x) < f.picks.count(y))
				order.append_array(t)
			order.append_array(["tape", "stream", "nap", "class", "social"])
			var did := false
			var today: int = G.day()
			for id in order:
				if G.blocked(f, id) == "":
					did = G.start_action(f, id)
					days[today] = int(days.get(today, 0)) + 1
					break
			if not did:
				G.end_day(f)
		var picks := 0
		for d in days: picks += days[d]
		summary.append("%s, day %d, $%d, rating %.0f, trust %.0f, %d fans, %.1f picks a day, %d special days" % [f.record(), G.day(), G.cash, f.rating(), f.trust, f.fans, float(picks) / days.size(), asked])
		check(f.wins + f.losses >= 8 or not G.active, "run %d reaches eight fights or ends (%d steps)" % [n, steps])
	for s in summary:
		print("        " + s)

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
