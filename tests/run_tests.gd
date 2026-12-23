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
	_test_calendar()
	_test_plan()
	_test_stops()
	_test_corner()
	_test_fights()
	_test_clips()
	await _test_broadcast()
	_test_save()
	_test_old_save()
	_test_long_run()
	_test_bag()
	_test_age()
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
	for f in G.roster: _quiet(f)
	var got := []
	var cb := func(x: Fighter, r: Dictionary) -> void: got.append([x, r])
	G.day_done.connect(cb)
	G.start_action(b, "stream")
	G.end_day(b)
	check(G.day() == d + 1 and G.play_day(), "one played by hand, the other on the plan")
	G.day_done.disconnect(cb)
	check(G.day() == d + 2 and got[0][0] == a and got[0][1].picks.size() >= 2 and got[1][1].picks == ["Stream"], "and the night comes for both")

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
	G.last_ask = G.day()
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

func _quiet(f: Fighter) -> void:
	f.request = {}
	f.invite = {}
	G.last_ask = G.day()

func _test_calendar() -> void:
	print("Calendar")
	G.new_run(20)
	var f: Fighter = G.sign_prospect(0)
	check(range(7).map(func(d: int) -> String: return G.stamp_for(f, d)) == D.weeks.balanced.days, "everyone starts on Balanced")
	G.paint(f, 8, "fame")
	check(G.stamp_for(f, 8) == "fame" and G.stamp_for(f, 1) == "hard" and G.stamp_for(f, 15) == "hard", "painting changes one date only")
	G.repeat_week(f, 7)
	check(G.stamp_for(f, 15) == "fame", "repeating makes it the usual week")
	check(D.weeks.balanced.days[1] == "hard", "and leaves the ready-made week alone")
	var o: Dictionary = G.offers[0]
	o.tier = 1
	o.day = 11
	G.accept_offer(o)
	check([9, 10, 12, 13].all(func(d: int) -> bool: return G.stamp_for(f, d) == "rest"), "rest on both sides of a fight")
	check(G.locked_day(f, 11) == "Fight night" and G.locked_day(f, 9) == "Press conference", "the fight and its press conference are locked")
	check(not G.paint(f, 11, "hard") and G.paint(f, 10, "normal"), "locked days cannot be painted, rest can")
	G.use_week(f, "push")
	check(G.stamp_for(f, 8) == "hard" and G.stamp_for(f, 10) == "rest", "a ready-made week clears the paint, not the rest before a fight")
	G.save_run()
	G.load_run()
	f = G.current()
	check(G.stamp_for(f, 8) == "hard" and G.stamp_for(f, 12) == "rest", "stamps survive a save")
	G.new_run(20)
	f = G.sign_prospect(0)
	_quiet(f)
	G.play_day()
	var early := false
	for i in 3:
		_quiet(f)
		early = early or G.offers_tour()
		G.end_day(f)
	check(not early and G.offers_tour(), "the head coach offers the calendar after 3 days by hand, planned days do not count")
	G.save_run()
	G.load_run()
	check(G.offers_tour(), "his offer survives a save")
	G.end_tour()
	f = G.current()
	_quiet(f)
	G.end_day(f)
	G.load_run()
	check(not G.offers_tour(), "and he makes it once")

func _plan(f: Fighter, stamp: String) -> Array:
	_quiet(f)
	f.energy = 95.0
	f.picks = []
	f.used = 0
	f.day_over = false
	G._begin_report(f)
	f.marks[str(G.day())] = stamp
	G._plan_day(f)
	return f.picks

func _test_plan() -> void:
	print("Planned days")
	G.new_run(21)
	var f: Fighter = G.sign_prospect(0)
	var train := func(p: Array) -> int: return p.filter(func(x: String) -> bool: return D.actions[x].menu == "train").size()
	for id in ["hard", "normal", "fame", "rest"]:
		f.health = 100.0
		var p := _plan(f, id)
		check(train.call(p) == int(D.stamps[id].train), "%s trains %d times %s" % [id, D.stamps[id].train, p])
		if id == "fame":
			check(p.has("stream") and p.has("class"), "fame streams and teaches")
		if id == "rest":
			check(p.all(func(x: String) -> bool: return x in D.stamps.rest.only), "rest is only recovery and mood")
	f.health = 40.0
	check(train.call(_plan(f, "hard")) == 0 and f.today.why == ["Too hurt, skipped 3 sessions"], "too hurt means no training %s" % [f.today.why])
	f.health = 100.0
	f.food = "cook"
	f.meals = 0
	check(_plan(f, "hard")[0] == "cook", "an empty fridge gets filled")
	f.food = "takeaway"
	f.health = 60.0
	G.cash = 30
	check(not _plan(f, "rest").has("physio"), "no paid treatment when money is short")
	G.cash = 99999
	check(_plan(f, "rest").has("physio"), "but there is when it is not")
	f.health = 100.0
	G.accept_offer(G.offers[0])
	G.hire_camp(f, "duda")
	G.hire_camp(f, "amado")
	G.set_focus(f, "wrestling")
	var others := {}
	var every := true
	for i in 4:
		var p := _plan(f, "normal")
		every = every and p.count("wrestling") == 1
		for x in p:
			if D.actions[x].menu == "train" and x != "wrestling": others[x] = true
		G.today += 1
	check(every and others.size() == 2, "the focus every day, the other coaches in turn %s" % [others.keys()])
	G.set_focus(f, "kicking")
	_plan(f, "normal")
	check(f.today.why == ["No kicking coach in camp"], "a missing focus coach is explained")
	# same picks, same gain, whoever chose them
	G.new_run(22)
	f = G.sign_prospect(0)
	var hand: float = G.preview(f, "boxing").gains.boxing
	f.marks["0"] = "hard"
	var got := []
	var cb := func(_x: Fighter, r: Dictionary) -> void:
		if r.action == "boxing" and got.is_empty(): got.append(r.gains.boxing)
	G.action_done.connect(cb)
	G.play_day()
	G.action_done.disconnect(cb)
	check(got[0] >= hand * 0.84, "a planned session is worth as much as one you pick")
	check(f.diary["0"].stamp == "hard" and f.diary["0"].picks.size() >= 3 and G.day() == 1, "the day is written down")
	# part of the day by hand, the plan does the rest
	_quiet(f)
	f.energy = 95.0
	f.marks["1"] = "normal"
	G.start_action(f, "boxing")
	G.finish_day(f)
	check(G.day() == 2 and f.diary["1"].picks.count("Boxing") + f.diary["1"].picks.count("Open gym") == 2, "finishing the day counts what you already did")

	# the forecast leaves no trace, and comes close
	G.new_run(24)
	f = G.sign_prospect(0)
	var before := JSON.stringify(f.to_dict())
	var cash: int = G.cash
	var see: Array = G.forecast(f, 5)
	check(JSON.stringify(f.to_dict()) == before and G.cash == cash and G.day() == 0 and G.notices.is_empty(), "a forecast changes nothing")
	var off := 0.0
	for i in 5:
		_quiet(f)
		off = maxf(off, absf(f.energy - see[i].energy))
		G.play_day()
	check(off < 12.0, "and is close to what happens (%.1f energy off)" % off)

func _test_stops() -> void:
	print("When planned days stop")
	G.new_run(23)
	var f: Fighter = G.sign_prospect(0)
	f.ready_told = true
	G.paint(f, 1, "call")
	check(G.play_day() and G.day() == 1 and G.stop().kind == "call", "your own day waits for you")
	check(not G.play_day() and G.day() == 1, "and cannot be played over")
	_quiet(f)
	G.finish_day(f)
	check(G.day() == 2, "until you finish it")
	f.request = {"kind": "dayoff", "name": "Day off", "text": ""}
	check(G.stop().kind == "dayoff" and not G.play_day(), "a request waits")
	_quiet(f)
	G.notices = []
	f.trust = 15.2
	G.change_trust(f, -1.0)
	check(G.stop().kind == "quitting", "a fighter about to leave")
	f.trust = 60.0
	check(G.play_day() and G.day() == 3, "a notice stops play once")
	_quiet(f)
	G.notices = []
	f.ready_told = false
	f.ready_since = 3
	G.play_day()
	check(not G.notices.any(func(x: Dictionary) -> bool: return x.kind == "ready"), "a free fighter waits for a better reason to stop")
	for i in 2:
		_quiet(f)
		G.play_day()
	check(G.notices.any(func(x: Dictionary) -> bool: return x.kind == "ready"), "but not for more than three days")
	# a full gym on a plan for a third of a year
	var kinds := {}
	var days := 0
	var runs := 0
	var going := false
	var hard := {}
	var note := func(x: Fighter, _r: Dictionary) -> void:
		var e: Dictionary = x.diary[str(G.day())]
		if e.stamp == "hard" and e.locked == "":
			var w: Array = hard.get_or_add(x.week.count("hard"), [0, 0])
			w[0] += 1
			w[1] += 1 if not e.why.is_empty() else 0
	G.day_done.connect(note)
	for n in 6:
		G.new_run(300 + n)
		G.sign_prospect(0)
		G.cash = 200000
		for id in D.upgrade_order: G.buy_upgrade(id)
		while G.roster.size() < G.roster_cap():
			G.make_prospects(3)
			G.sign_prospect(0)
		for i in G.roster.size(): G.use_week(G.roster[i], D.week_order[i % 4])
		var steps := 0
		while G.active and G.day() < 120 and steps < 2000:
			steps += 1
			var s: Dictionary = G.stop()
			if not s.is_empty():
				going = false
				kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
				var x: Fighter = s.fighter
				match s.kind:
					"fight": G.finish_fight(x, G.make_fight(x).run_to_end())
					"dayoff": G.take_special_day(x)
					"date": G.take_special_day(x, G.event_questions(x.request).map(func(q: Dictionary) -> Dictionary: return q.answers[0]))
					"invite": G.answer_invite(x, true)
					"ready":
						for o in G.offers:
							if o.fighter == x.id:
								G.accept_offer(o)
								break
				if s.kind in ["fight", "dayoff", "date"]:
					continue
				G.notices.erase(s)
				continue
			runs += 0 if going else 1
			going = true
			G.play_day()
		check(G.day() >= 120, "a full gym runs for 120 days (%d steps, %d fighters left)" % [steps, G.roster.size()])
		days += G.day()
		for x in G.roster:
			print("        %s, rating %.0f, trust %.0f, mood %.0f, health %.0f, sharp %.0f" % [x.record(), x.rating(), x.trust, x.mood, x.health, x.sharp])
	G.day_done.disconnect(note)
	print("        one press plays %.1f days, Hard days that eased off by Hard days a week %s" % [float(days) / runs, hard])
	var surprises := 0
	for k in ["dayoff", "invite", "hurt", "quitting", "cash"]: surprises += int(kinds.get(k, 0))
	print("        stops %s, a surprise every %.1f days" % [kinds, float(days) / surprises])
	check(float(days) / surprises > 4.0, "surprises at least four days apart on average")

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
	_test_rivals(rng)
	var t := FightSim.new(Fighter.generate(rng, 50.0), Fighter.generate(rng, 50.0), 3, {}, 3)
	t.throw_towel()
	check(t.result.method == "Towel" and t.result.winner == 1, "towel ends it as a loss")

## The man across the cage has a camp, a condition and a corner of his own, and three judges watch.
func _test_rivals(rng: RandomNumberGenerator) -> void:
	var corners := [{"iq": 3, "insp": 4, "med": 0}, {"iq": 5, "insp": 6, "med": 4}, {"iq": 9, "insp": 6, "med": 4}, {"iq": 10, "insp": 8, "med": 5}]
	var even := []
	var had := []
	var split := 0
	var decided := 0
	var level := 0
	for t in 4:
		var org: Dictionary = D.orgs[t]
		var won := 0
		var n := 500
		var buffs := 0
		for i in n:
			var a := Fighter.generate(rng, 38.0 + 13.0 * t)
			var b := Fighter.generate(rng, 38.0 + 13.0 * t)
			a.camp_buffs = G._camp_for(a, [1, 1, 2, 3][t])
			b.camp_buffs = G._camp_for(b, rng.randi_range(org.buffs[0], org.buffs[1]))
			G._fight_day(b)
			var r := FightSim.new(a, b, int(org.rounds), corners[t], i, org.corner).run_to_end()
			won += 1 if r.winner == 0 else 0
			buffs += r.stats[1].buffs.size()
			if r.method == "Decision":
				decided += 1
				split += 1 if r.split else 0
				for j in 3:
					level += 1 if r.stats[0].cards[j] == r.stats[1].cards[j] else 0
		even.append(won * 100 / n)
		had.append(snappedf(float(buffs) / n, 0.1))
	print("        even fights won, by promotion %s, his buffs a fight %s, split decisions %d%%" % [even, had, split * 100 / decided])
	check(even.all(func(w: int) -> bool: return w >= 43 and w <= 58), "an even fight is close to a coin toss at every level")
	check(had[3] > had[0] + 1.5, "better promotions bring better prepared opponents")
	check(split > decided * 0.05 and split < decided * 0.35, "judges disagree now and then")
	check(level == 0, "no judge's card is level")
	var tall := Fighter.generate(rng, 50.0)
	var small := Fighter.generate(rng, 50.0)
	tall.reach = small.reach + 5
	check(FightSim._length(tall, small, D.moves.cross) > 1.0 and FightSim._length(tall, small, D.moves.hook) < 1.0, "reach helps at range and not in close")
	check(tall.height >= 68 and tall.height <= 73 and tall.weight <= 156.0 and tall.weight >= 153.0, "everyone is a lightweight")
	G.new_run(12)
	var f: Fighter = G.sign_prospect(0)
	var o: Dictionary = G.offers[0]
	check(o.risk in ["Low", "Medium", "High"], "an offer comes with a risk")
	G.accept_offer(o)
	f.camp_buffs = ["battle_tested", "slick"]
	G.end_day(f)
	check(f.booking.risk == o.risk, "and it does not move during camp")
	f.booking.opponent.camp_buffs = ["slick", "deep_tank"]
	check(FightSim.new(f, f.booking.opponent, 3, {}, 1).sides[1].had == ["slick", "deep_tank"], "his buffs are kept track of")

func _mouse(at: Vector2, down := -1) -> void:
	var e: InputEventMouse = InputEventMouseMotion.new() if down < 0 else InputEventMouseButton.new()
	if e is InputEventMouseButton:
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down == 1
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)

## The interface over a fight, worked with a real mouse.
func _test_broadcast() -> void:
	print("Broadcast")
	G.new_run(6)
	var f: Fighter = G.sign_prospect(0)
	G.accept_offer(G.offers[0])
	f.camp_buffs = ["battle_tested", "homework", "slick"]
	var men: Array[Fighter] = [f, f.booking.opponent]
	var sim: FightSim = G.make_fight(f)
	var hud := FightHud.new()
	add_child(hud)
	hud.setup(men, sim, f.booking)
	for b in ["read_him", "fired_up", "ice_cold", "wall_walker", "second_wind"]:
		sim._give(0, b)
		hud.buff(b, true)
	await get_tree().process_frame
	check(hud._shown.size() == 7 and hud._shown[-1].more.size() == hud._order.size() - 6, "six badges, and one for the rest")
	check(D.buffs[hud._shown[0].id].has("secs") and hud._shown[0].position.x > hud._shown[5].position.x, "the ones on a timer sit next to his name")
	_mouse(hud._shown[0].get_global_rect().get_center())
	await get_tree().process_frame
	check(hud._shown[0].has_meta("tip"), "hovering a badge says what it is")
	_mouse(Vector2(800, 300))
	await get_tree().process_frame
	check(not hud._shown[0].has_meta("tip"), "and moving off it hides that")
	_mouse(hud._shown[-1].get_global_rect().get_center(), 1)
	await get_tree().process_frame
	check(hud._shown[-1].has_meta("tip") and hud._shown[-1].lines().size() >= 2, "tapping the last one lists the rest")
	_mouse(Vector2(800, 300), 1)
	_mouse(Vector2(800, 300), 0)
	var thrown := [0]
	hud.towel.connect(func() -> void: thrown[0] += 1)
	var at := hud._towel_btn.get_global_rect().get_center()
	_mouse(at)
	_mouse(at, 1)
	for i in 5:
		hud._towel_btn._process(0.1)
	_mouse(at, 0)
	for i in 10:
		hud._towel_btn._process(0.1)
	check(thrown[0] == 0, "letting go of the towel early does nothing")
	_mouse(at, 1)
	for i in 11:
		hud._towel_btn._process(0.1)
	check(thrown[0] == 1, "holding it for a second throws it in")
	var a := hud.announcer
	var most := 0
	var least := 9
	for r in 60:
		a.hush()
		a.new_round(1)
		var n := 0
		for i in 300:                # thirty seconds with something happening all the time
			a.late = i > 165
			var was := a._said
			a.call_out(["heavy", "takedown", "stuffed", "standup"][i % 4], "Kesh", "Brandt", "left hook")
			n += a._said - was
			a._process(0.1)
		most = maxi(most, n)
		least = mini(least, n)
	check(least >= 1 and most <= 3, "one to three comments a round (%d to %d)" % [least, most])
	a.hush()
	a.call_out("knockdown", "Kesh", "Brandt")
	a.say("Something else.")
	check(a._rank == 3, "nothing talks over a big moment")
	var long := []
	for k in D.announcer:
		for l: String in D.announcer[k].lines:
			if l.format({"a": "Kesh", "b": "Brandt", "move": "hook to the body", "n": "one"}).split(" ").size() > 8:
				long.append(l)
	check(long.is_empty(), "he keeps it short %s" % [long])
	var plain: Array = D.announcer.values().filter(func(e: Dictionary) -> bool: return e.lines.size() < 5)
	check(plain.is_empty(), "five versions of everything")
	hud.queue_free()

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

## A save from before risk, height, reach and opponents' buffs has to open and fight.
func _test_old_save() -> void:
	G.new_run(13)
	var f: Fighter = G.sign_prospect(1)
	G.accept_offer(G.offers[0])
	G.save_run()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(G.SAVE_PATH))
	for x in d.roster + d.offers.map(func(o: Dictionary) -> Dictionary: return o.opponent) + [d.roster[0].booking.opponent]:
		for k in ["height", "reach", "weight"]:
			x.erase(k)
		x.look.erase("arm")
	d.roster[0].booking.erase("risk")
	d.roster[0].booking["estimate"] = 0.7
	var file := FileAccess.open(G.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(d))
	file.close()
	check(G.load_run(), "a save from the version before opens")
	f = G.current()
	check(f.height >= 68 and f.reach > 60 and f.booking.risk == "Low", "and gets what it was missing")
	check(G.make_fight(f).run_to_end().has("winner"), "and can fight")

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

## Wrinkles follow his real age, and nothing else about him changes with it.
func _test_age() -> void:
	print("Age")
	var f := Fighter.generate(RandomNumberGenerator.new(), 50.0)
	var worn := []
	var faces := []
	for years in [20, 27, 34, 45]:
		f.age = years
		var l := Actor.complete(f.look)
		worn.append(float(l.face.old))
		l.face.erase("old")
		faces.append(str(l.face))
	check(worn[0] == 0.0 and worn[1] < 0.22 and worn[1] < worn[2] and worn[2] < 0.5 and worn[2] < worn[3], "older men have deeper wrinkles %s" % [worn])
	check(faces.count(faces[0]) == 4, "it is the same man at any age")
	check(Fighter.from_dict(f.to_dict().duplicate(true)).look.age == 45, "a loaded fighter keeps his age in his face")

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
		var a := Actor.fighter({})
		add_child(a)
		for combo in GymView.PUNCHES + GymView.KICKS:
			for move in combo:
				if bag.reach(a, move).x < 0.6:
					check(false, "%s lands on the bag" % move)
		a.free()
		bag.free()
		slow.free()
