extends Node
## The whole run: days, money, gym, staff and roster. No visuals in here.
## Every fighter has 100% of a day to spend. Night falls when all of them are done.

signal changed                                  ## anything the screens show has changed
signal action_done(fighter: Fighter, report: Dictionary)
signal day_done(fighter: Fighter, report: Dictionary)
signal message(text: String, good: bool)
signal run_over(reason: String)

const SAVE_PATH := "user://run.json"
const SAVE_VERSION := 2          ## older saves are from the hour-by-hour game
const MAX_CAMP := 3
const START_CASH := 4200

var rng := RandomNumberGenerator.new()
var active := false
var today := 0                   ## days since Monday 4 January
var cash := 0
var ledger: Array = []
var upgrades: Array = []
var head := "hank"               ## staff id: trains his own art for free and leads the corner
var staff: Array = []            ## hired corner staff ids
var corner: Array:               ## who stands in the corner on fight night
	get: return [head] + staff
var food_bill := 0               ## eaten since the last weekly bill
var roster: Array[Fighter] = []
var selected := 0                ## index in roster
var offers: Array = []
var prospects: Array[Fighter] = []
var next_id := 1
var fights_total := 0
var champion := false
var refused_offers := 0

# ------------------------------------------------------------------ run

func new_run(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	active = true
	today = 0
	cash = START_CASH
	ledger = [{"day": 0, "text": "Savings", "amount": START_CASH}]
	upgrades = []
	head = "hank"
	staff = []
	food_bill = 0
	roster = []
	selected = 0
	offers = []
	next_id = 1
	fights_total = 0
	champion = false
	refused_offers = 0
	for id in Data.staff_order:
		if Data.staff[id].get("start", false):
			staff.append(id)
	make_prospects(3)

func make_prospects(n: int, target := 37.0) -> void:
	prospects = []
	var good := ["heavy_hands", "iron_chin", "gas_tank", "natural", "loyal"]
	var bad := ["party", "glass", "hothead", "lazy"]
	var styles := Fighter.STYLES.duplicate()
	var used := roster.map(func(f: Fighter) -> String: return f.last_name)
	for i in n:
		var st: String = styles.pop_at(rng.randi() % styles.size())
		var f := Fighter.generate(rng, target + rng.randf_range(-2.0, 2.0), st, used)
		used.append(f.last_name)
		f.age = rng.randi_range(19, 24)
		f.sharp = 45.0
		f.add_trait(good.pop_at(rng.randi() % good.size()))
		f.add_trait(bad.pop_at(rng.randi() % bad.size()))
		f.trust = 55.0 + rng.randf_range(-5.0, 8.0)
		f.remember_stats()
		prospects.append(f)

func sign_prospect(i: int) -> Fighter:
	if roster.size() >= roster_cap():
		return null
	var f := prospects[i]
	f.id = next_id
	next_id += 1
	_begin_report(f)
	roster.append(f)
	prospects = []
	selected = roster.size() - 1
	refresh_offers()
	changed.emit()
	return f

func current() -> Fighter:
	return roster[clampi(selected, 0, roster.size() - 1)] if not roster.is_empty() else null

func select(f: Fighter) -> void:
	selected = maxi(0, roster.find(f))
	changed.emit()

# ------------------------------------------------------------------ time

func day() -> int:
	return today

func date_text(d := -1) -> String:
	var names := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
	var months := [["Jan", 31], ["Feb", 28], ["Mar", 31], ["Apr", 30], ["May", 31], ["Jun", 30], ["Jul", 31], ["Aug", 31], ["Sep", 30], ["Oct", 31], ["Nov", 30], ["Dec", 31]]
	var dd := day() if d < 0 else d
	var n := posmod(dd + 3, 365)
	for m in months:
		if n < m[1]:
			return "%s %d %s" % [names[posmod(dd, 7)], n + 1, m[0]]
		n -= m[1]
	return ""

func days_to_fight(f: Fighter) -> int:
	return int(f.booking.day) - day() if not f.booking.is_empty() else -1

## The fighter who walks out tonight, or null. His fight comes before anyone's training.
func due_fighter() -> Fighter:
	for f in roster:
		if not f.booking.is_empty() and days_to_fight(f) <= 0:
			return f
	return null

# ------------------------------------------------------------------ actions

## The staff id who teaches this to him, or "" when nobody does.
func coach_for(f: Fighter, id: String) -> String:
	for s in [head] + f.camp:
		if Data.staff[s].skill == id:
			return s
	return ""

## What he can train today: one entry per coach, plus the open gym.
func trainings(f: Fighter) -> Array:
	var out := []
	for s in [head] + f.camp:
		out.append(Data.staff[s].skill)
	return out + Data.actions_for("train").filter(func(id: String) -> bool: return Data.actions[id].has("open"))

## Why an action cannot start now, or "" when it can.
func blocked(f: Fighter, id: String) -> String:
	var a: Dictionary = Data.actions[id]
	if not f.request.is_empty():
		return "Answer him first"
	if f.auto:
		return Data.staff[head].name + " picks"
	return _blocked(f, a)

func _blocked(f: Fighter, a: Dictionary) -> String:
	if days_to_fight(f) == 0:
		return "Fight night"
	if f.left() < int(a.share):
		return "No time left today"
	if a.menu == "train":
		if not a.has("open") and coach_for(f, a.id) == "":
			return "Needs a coach"
		if f.health < 25.0:
			return "Too hurt"
	elif f.picks.has(a.id):
		return "Done today"
	if f.energy < -float(a.get("energy", 0)):
		return "Too tired"
	if a.has("cash") and cash < -int(a.cash):
		return "Costs $%d" % -int(a.cash)
	if a.has("scout"):
		if f.booking.is_empty():
			return "No fight booked"
		if f.scouted >= 100.0:
			return "Seen it all"
	if a.has("meals"):
		if Data.food[f.food].id in ["delivery", "nutritionist"]:
			return "Meals are sorted"
		if f.meals >= 2:
			return "Fridge is full"
	return ""

## One word for how much a session is worth right now.
func form(f: Fighter, id: String) -> String:
	if f.picks.has(id):
		return "Repeat"
	return "Exhausted" if f.energy < 28.0 else ("Tired" if f.energy < 50.0 else "Fresh")

## Everything the player can know before choosing. The result uses the same numbers.
func preview(f: Fighter, id: String) -> Dictionary:
	var a: Dictionary = Data.actions[id]
	var c := coach_for(f, id)
	var risk := float(a.get("risk", 0))
	var mult := 1.0
	if a.menu == "train":
		mult *= 0.8 + 0.14 * float(Data.staff[c].level) if c != "" else 1.0
		if c != "" and clash(c):
			mult *= 0.8
		mult *= [1.0, 0.65, 0.4, 0.3][mini(3, f.picks.count(id))]
		mult *= lerpf(0.55, 1.0, clampf((f.energy - 12.0) / 38.0, 0.0, 1.0))
		mult *= 0.75 + 0.25 * clampf(f.mood / 70.0, 0.4, 1.2)
		mult *= [0.9, 1.0, 1.08, 1.15][f.nutrition_level()]
		mult *= f.trait_mult("learn")
		if f.auto:
			mult *= 0.88
	var by_stat := {}
	for u in upgrades:
		mult *= float(Data.upgrades[u].get("boost", {}).get(id, 1.0))
		for k in Data.upgrades[u].get("boost_stat", {}):
			by_stat[k] = float(by_stat.get(k, 1.0)) * float(Data.upgrades[u].boost_stat[k])
	var gains := {}
	for k in a.get("gains", {}):
		var room := clampf((f.potential[k] - f.stats[k]) / 22.0, 0.05, 1.25)
		gains[k] = float(a.gains[k]) * mult * room * float(by_stat.get(k, 1.0))
	if risk > 0.0:
		risk *= f.trait_mult("risk") * (1.0 + clampf((50.0 - f.energy) / 38.0, 0.0, 1.0) * 1.6)
		risk *= 1.0 + clampf((60.0 - f.health) / 60.0, 0.0, 1.0)
		if coach_for(f, "fitness") != "":
			risk *= 0.7
	var heal := float(a.get("health", 0))
	if heal > 0.0:
		for u in upgrades:
			heal *= float(Data.upgrades[u].get("physio", 1.0))
	var earns := int(a.get("cash", 0))
	var fans := 0
	if a.has("fans"):
		fans = fan_gain(f, float(a.fans) * (0.7 + 0.3 * f.mood / 60.0))
		earns += 8 + int(f.fans * 0.01)
	return {
		"share": int(a.share), "gains": gains, "risk": risk, "coach": Data.staff[c].name if c != "" else "", "fans": fans,
		"energy": float(a.get("energy", 0)), "health": heal, "mood": float(a.get("mood", 0)),
		"trust": float(a.get("trust", 0)), "sharp": float(a.get("sharp", 0)), "scout": _scout_gain(a), "cash": earns,
	}

func clash(id: String) -> bool:
	return id != head and (Data.staff[id].clashes.has(head) or Data.staff[head].clashes.has(id))

## Bigger names win bigger crowds from the same effort.
func fan_gain(f: Fighter, points: float) -> int:
	return roundi(points * (5.0 + 0.35 * pow(f.fans, 0.55)))

func _scout_gain(a: Dictionary) -> float:
	var g := float(a.get("scout", 0))
	for id in corner:
		g *= float(Data.staff[id].get("scout", 1.0))
	return g

## Does one thing now. When nothing else fits, his day ends by itself.
func start_action(f: Fighter, id: String) -> bool:
	if blocked(f, id) != "":
		return false
	_perform(f, id)
	if not Data.actions.keys().any(func(x: String) -> bool: return _blocked(f, Data.actions[x]) == ""):
		f.day_over = true
	_advance()
	return true

func end_day(f: Fighter) -> void:
	if not f.request.is_empty():
		return
	f.day_over = true
	_advance()

func _begin_report(f: Fighter) -> void:
	f.today = {"gains": {}, "notes": [], "picks": [], "cash": 0, "fans": 0, "from": {"energy": f.energy, "health": f.health, "mood": f.mood, "trust": f.trust}}

func _perform(f: Fighter, id: String) -> void:
	var a: Dictionary = Data.actions[id]
	var p := preview(f, id)
	var report := {"action": id, "gains": {}, "energy": p.energy, "health": p.health, "mood": p.mood, "trust": p.trust, "cash": p.cash, "fans": p.fans, "notes": [], "auto": f.auto}
	var lucky: bool = rng.randf() < 0.07 and not p.gains.is_empty()
	for k in p.gains:
		var g: float = p.gains[k] * (2.2 if lucky else rng.randf_range(0.85, 1.15))
		f.stats[k] = minf(f.potential[k], f.stats[k] + g)
		report.gains[k] = g
	if lucky:
		report.notes.append({"text": "Breakthrough! It finally clicked.", "good": true})
		report.mood += 6.0
	if rng.randf() * 100.0 < p.risk:
		report.health -= rng.randf_range(10.0, 26.0)
		report.notes.append({"text": ["Tweaked his knee.", "Jammed his shoulder.", "Rolled an ankle.", "Took one on the nose."][rng.randi() % 4], "good": false})
	if p.cash != 0:
		pay(String(a.name), p.cash)
	_apply(f, report)
	f.sharp = clampf(f.sharp + p.sharp, 0.0, 100.0)
	f.picks.append(id)
	f.used += p.share
	f.action = id
	if a.menu == "train":
		f.remember_stats()
	if a.has("meals"):
		f.food = "cook"
		f.meals = int(a.meals)
	if p.scout > 0.0:
		f.scouted = minf(100.0, f.scouted + p.scout)
		report["scouted"] = f.scouted
	if not f.booking.is_empty():
		_count_camp(f, a, report)
	for k in report.gains:
		f.today.gains[k] = float(f.today.gains.get(k, 0.0)) + report.gains[k]
	f.today.picks.append(a.name)
	f.today.notes.append_array(report.notes)
	action_done.emit(f, report)

func _apply(f: Fighter, r: Dictionary) -> void:
	f.energy = clampf(f.energy + float(r.get("energy", 0)), 0.0, 100.0)
	f.health = clampf(f.health + float(r.get("health", 0)), 1.0, 100.0)
	var m := float(r.get("mood", 0))
	f.mood = clampf(f.mood + (m * f.trait_mult("mood_loss") if m < 0.0 else m), 0.0, 100.0)
	change_trust(f, float(r.get("trust", 0)))
	f.fans = maxf(0.0, f.fans + float(r.get("fans", 0)))
	f.today.cash += int(r.get("cash", 0))
	f.today.fans += int(r.get("fans", 0))

func _count_camp(f: Fighter, a: Dictionary, report: Dictionary) -> void:
	var earned := ""
	var b := String(a.get("camp", ""))
	var c := coach_for(f, a.id)
	if f.camp.has(c):
		b = Data.staff[c].signature
	if b != "":
		f.camp_counts[b] = int(f.camp_counts.get(b, 0)) + 1
		if int(f.camp_counts[b]) >= int(Data.buffs[b].need) and not f.camp_buffs.has(b):
			earned = b
	if a.has("camp_at") and f.scouted >= float(a.camp_at.scout) and not f.camp_buffs.has(a.camp_at.buff):
		earned = a.camp_at.buff
	if earned != "":
		f.camp_buffs.append(earned)
		report["buff"] = earned
		f.today.notes.append({"text": "Camp buff earned: " + String(Data.buffs[earned].name), "good": true})

func change_trust(f: Fighter, amount: float) -> void:
	if amount < 0.0:
		amount *= f.trait_mult("trust_loss")
	f.trust = clampf(f.trust + amount, 0.0, 100.0)

# ------------------------------------------------------------------ days

## Hands over to the next fighter with time left, or turns the page when there is none.
func _advance() -> void:
	if not active:
		return
	if _waiting().is_empty():
		_night()
	var waiting := _waiting()
	if not waiting.is_empty() and not waiting.has(current()):
		selected = roster.find(waiting[0])
	if active:
		save_run()
		changed.emit()

## Fighters who need you: time left and nobody else in charge, or a question to answer.
func _waiting() -> Array:
	return roster.filter(func(f: Fighter) -> bool: return not f.day_over and (not f.auto or not f.request.is_empty()))

func _night() -> void:
	for f in roster:
		if f.auto and not f.day_over:
			_coach_day(f)
		_sleep(f)
	today += 1
	_new_day()

## The head coach fills a whole day for a fighter you handed over.
func _coach_day(f: Fighter) -> void:
	var sessions := 0
	while sessions < 9:
		sessions += 1
		var trained := f.picks.filter(func(x: String) -> bool: return Data.actions[x].menu == "train").size()
		var order := []
		if f.health < 60.0: order.append("physio")
		if f.food == "cook" and f.meals < 1: order.append("cook")
		if f.energy < 45.0: order.append("nap")
		if trained < (3 if f.energy > 75.0 else 2) and f.energy > 32.0 and f.health > 45.0:
			var t := trainings(f)
			t.sort_custom(func(x: String, y: String) -> bool: return f.picks.count(x) < f.picks.count(y))
			order.append_array(t)
		if f.scouted < 60.0: order.append("tape")
		if f.mood < 55.0: order.append("social")
		order.append_array(["stream", "nap"])
		var ok := order.filter(func(x: String) -> bool: return _blocked(f, Data.actions[x]) == "")
		if ok.is_empty():
			break
		_perform(f, ok[0])
	change_trust(f, -0.8)

## Overnight: food, sleep and healing. Then the day's report goes out.
func _sleep(f: Fighter) -> void:
	var slept := 100.0 - f.used
	var plan: Dictionary = Data.food[f.food]
	var target := float(plan.target)
	if f.food == "cook":
		if f.meals > 0: f.meals -= 1
		else: target = float(Data.food.takeaway.target)
	food_bill += int(plan.day)
	f.nutrition = move_toward(f.nutrition, target, 11.0)
	var n := f.nutrition_level()
	f.energy = clampf(f.energy + 44.0 + slept * 0.35 + [-8.0, 0.0, 5.0, 10.0][n], 0.0, 100.0)
	f.health = clampf(f.health + 4.0 * [0.5, 1.0, 1.4, 1.8][n], 1.0, 100.0)
	var trained := f.picks.any(func(x: String) -> bool: return Data.actions[x].menu == "train")
	f.idle_days = 0 if trained else f.idle_days + 1
	if not days_to_fight(f) in [1, 2]:       # easing off just before a fight costs nothing
		f.sharp = maxf(0.0, f.sharp - (3.0 if f.idle_days < 2 else 6.0))
	f.mood = clampf(f.mood + (60.0 - f.mood) * 0.05 + _mood_bonus(), 0.0, 100.0)
	if roster.size() > 1 and not f.auto and f.idle_days > 3:
		change_trust(f, -3.0)
	change_trust(f, -0.6)
	var r := f.today
	r["day"] = today
	r["auto"] = f.auto
	r["slept"] = slept
	r["nutrition"] = f.nutrition_word()
	r["to"] = {"energy": f.energy, "health": f.health, "mood": f.mood, "trust": f.trust}
	day_done.emit(f, r)
	_fresh_day(f)

func _fresh_day(f: Fighter) -> void:
	f.used = 0
	f.day_over = false
	f.action = ""
	f.picks = []
	_begin_report(f)

func _new_day() -> void:
	for f in roster:
		if f.food == "cook" and f.meals < 1 and not f.auto:
			message.emit("%s's fridge is empty" % f.first_name, false)
		f.request = _morning_request(f)
		_ring(f)
	if posmod(today, 7) == 0:
		_weekly_bills()
	if posmod(today, 3) == 0:
		refresh_offers()
	for f in roster.duplicate():
		if f.trust <= 0.0:
			lose_fighter(f, "%s has fired you." % f.full_name())
	if cash < -1500:
		end_run("You ran out of money.")
	elif cash < 0:
		message.emit("You're in the red. The bank stops at −$1,500.", false)

# ------------------------------------------------------------------ special days

## What he needs answered this morning: a day you agreed to, or a day off he would like.
func _morning_request(f: Fighter) -> Dictionary:
	for e in f.dates:
		if int(e.day) <= today:
			f.dates.erase(e)
			e.text = "%s today. It's in the diary." % e.name
			e.required = true
			return e
	if today < 3 or days_to_fight(f) in [0, 1] or today - f.last_event < 4:
		return {}
	if rng.randf() < 0.05 * f.trait_mult("asks") * (1.6 if f.mood < 45.0 else 1.0):
		var r: Array = Data.people.requests
		return {"kind": "dayoff", "name": "Day off", "text": r[rng.randi() % r.size()].text}
	return {}

## Press and sponsors call a few days ahead. A call you ignore lapses the day before.
func _ring(f: Fighter) -> void:
	if not f.invite.is_empty():
		if int(f.invite.day) - today <= 1:
			f.invite = {}
			f.last_event = today
		return
	if today < 3 or today - f.last_event < 4 or f.dates.any(func(e: Dictionary) -> bool: return e.id != "press_conference"):
		return
	var when := today + rng.randi_range(2, 4)
	if not f.booking.is_empty() and when > int(f.booking.day) - 3:
		return
	if rng.randf() < 0.08 + 0.10 * f.fame():
		var bag := []
		for id in Data.events:
			for i in int(Data.events[id].chance):
				bag.append(id)
		f.invite = _make_event(f, bag[rng.randi() % bag.size()], when)
		message.emit("The phone is ringing for %s: %s" % [f.first_name, String(f.invite.name).to_lower()], true)

func answer_invite(f: Fighter, yes: bool) -> void:
	if f.invite.is_empty():
		return
	if yes:
		_add_date(f, f.invite)
	else:
		f.last_event = today
	f.invite = {}
	save_run()
	changed.emit()

func _add_date(f: Fighter, e: Dictionary) -> void:
	f.dates.append(e)
	f.dates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.day) < int(b.day))

func _make_event(f: Fighter, id: String, when := today) -> Dictionary:
	var e: Dictionary = Data.events[id]
	var pay_day := int(snappedf(float(e.get("cash", 0)) * (1.0 + 7.0 * f.fame()), 10.0))
	var pool: Array = range(Data.questions[e.questions].size())
	var picked := []
	for i in 3:
		picked.append(pool.pop_at(rng.randi() % pool.size()))
	return {"kind": e.kind, "id": id, "name": e.name, "day": when, "text": e.text, "cash": pay_day, "required": e.get("required", false), "questions": picked}

## The three questions of a special day, ready to show.
func event_questions(r: Dictionary) -> Array:
	var pool: Array = Data.questions[Data.events[r.id].questions]
	return r.questions.map(func(i: Variant) -> Dictionary: return pool[int(i)])

func decline(f: Fighter) -> void:
	if f.request.is_empty() or f.request.get("required", false):
		return
	if f.request.kind == "dayoff":
		change_trust(f, -9.0)
		_apply(f, {"mood": -10.0})
	f.last_event = today
	f.request = {}
	_advance()

## What one answer is worth to him, in real numbers.
func answer_effects(f: Fighter, answer: Dictionary) -> Dictionary:
	var out := {}
	for k in ["energy", "health", "mood", "trust"]:
		if answer.has(k): out[k] = float(answer[k])
	if answer.has("fans"): out["fans"] = fan_gain(f, float(answer.fans))
	if answer.has("cash"): out["cash"] = int(snappedf(float(answer.cash) * (1.0 + 7.0 * f.fame()), 10.0))
	return out

## Spends the whole day on the request. answers holds one chosen answer per question.
func take_special_day(f: Fighter, answers: Array = []) -> void:
	var r := f.request
	if r.is_empty():
		return
	var effects := []
	if r.kind == "dayoff":
		effects = [{"mood": 22.0, "trust": 7.0, "energy": 16.0, "health": 4.0}]
	else:
		effects = [{"cash": int(r.cash), "energy": -12.0, "fans": fan_gain(f, 4.0)}]
		for a in answers:
			effects.append(answer_effects(f, a))
	var earned := 0
	for e in effects:
		_apply(f, e)
		earned += int(e.get("cash", 0))
	if earned != 0:
		pay(r.name, earned)
	f.today.picks.append(r.name)
	f.used = 100
	f.action = "social"
	f.request = {}
	f.last_event = today
	f.day_over = true
	_advance()

func _mood_bonus() -> float:
	var m := 0.0
	for u in upgrades:
		m += float(Data.upgrades[u].get("mood_day", 0.0))
	return m

func weekly_income() -> int:
	var n := 280
	for u in upgrades:
		n += int(Data.upgrades[u].get("members", 0))
	return n

func weekly_wages() -> int:
	var n := 0
	for id in corner:
		n += int(Data.staff[id].wage)
	return n

func weekly_rent() -> int:
	return 220 + (180 if upgrades.has("lease") else 0)

func weekly_food() -> int:
	var n := 0
	for f in roster:
		n += int(Data.food[f.food].day) * 7
	return n

func _weekly_bills() -> void:
	pay("Gym members", weekly_income())
	pay("Staff wages", -weekly_wages())
	pay("Rent", -weekly_rent())
	pay("Food", -food_bill)
	food_bill = 0

func pay(text: String, amount: int) -> void:
	cash += amount
	ledger.append({"day": day(), "text": text, "amount": amount})
	if ledger.size() > 60:
		ledger.pop_front()

func lose_fighter(f: Fighter, why: String) -> void:
	roster.erase(f)
	selected = clampi(selected, 0, maxi(0, roster.size() - 1))
	message.emit(why, false)
	if roster.is_empty():
		end_run(why)

func end_run(reason: String) -> void:
	if not active:
		return
	active = false
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	run_over.emit(reason)

# ------------------------------------------------------------------ gym and staff

func gym_points() -> int:
	var n := 0
	for u in upgrades:
		n += int(Data.upgrades[u].points)
	return n

func gym_level() -> Dictionary:
	var best: Dictionary = Data.gym_levels[0]
	for l in Data.gym_levels:
		if gym_points() >= int(l.points):
			best = l
	return best

func next_gym_level() -> Dictionary:
	for l in Data.gym_levels:
		if gym_points() < int(l.points):
			return l
	return {}

func roster_cap() -> int:
	return int(gym_level().roster)

func upgrade_blocked(id: String) -> String:
	if upgrades.has(id):
		return "Owned"
	var u: Dictionary = Data.upgrades[id]
	for r in u.get("requires", []):
		if not upgrades.has(r):
			return "Needs " + String(Data.upgrades[r].name).to_lower()
	if cash < int(u.cost):
		return "Not enough cash"
	return ""

func buy_upgrade(id: String) -> bool:
	if upgrade_blocked(id) != "":
		return false
	var before := gym_level()
	pay(String(Data.upgrades[id].name), -int(Data.upgrades[id].cost))
	upgrades.append(id)
	var after := gym_level()
	if int(after.level) > int(before.level):
		var extra := " You can sign another fighter." if int(after.roster) > int(before.roster) else ""
		message.emit("Your gym is now a %s.%s" % [String(after.name).to_lower(), extra], true)
	save_run()
	changed.emit()
	return true

func hire(id: String) -> bool:
	if staff.has(id) or Data.staff[id].skill != "" or cash < int(Data.staff[id].wage):
		return false
	pay("Signed " + String(Data.staff[id].name), -int(Data.staff[id].wage))
	staff.append(id)
	save_run()
	changed.emit()
	return true

func release(id: String) -> void:
	staff.erase(id)
	save_run()
	changed.emit()

func head_blocked(id: String) -> String:
	if id == head:
		return "Your head coach"
	if roster.any(func(f: Fighter) -> bool: return f.camp.has(id)):
		return "Busy in a camp"
	if cash < int(Data.staff[id].wage):
		return "Not enough cash"
	return ""

func set_head(id: String, free := false) -> bool:
	if not free:
		if head_blocked(id) != "":
			return false
		pay("Signed " + String(Data.staff[id].name), -int(Data.staff[id].wage))
	head = id
	save_run()
	changed.emit()
	return true

func set_auto(f: Fighter, on: bool) -> void:
	f.auto = on
	save_run()
	changed.emit()

func set_food(f: Fighter, id: String) -> void:
	f.food = id
	save_run()
	changed.emit()

func camp_fee(f: Fighter, id: String) -> int:
	return int(snappedf(float(Data.staff[id].wage) * float(Data.orgs[int(f.booking.tier)].camp_fee), 5.0))

func camp_blocked(f: Fighter, id: String) -> String:
	if f.camp.has(id):
		return "In camp"
	if f.camp.size() >= MAX_CAMP:
		return "Camp is full"
	if cash < camp_fee(f, id):
		return "Not enough cash"
	return ""

func hire_camp(f: Fighter, id: String) -> bool:
	if f.booking.is_empty() or id == head or camp_blocked(f, id) != "":
		return false
	pay("%s, camp fee" % Data.staff[id].name, -camp_fee(f, id))
	f.camp.append(id)
	save_run()
	changed.emit()
	return true

## Three stats plus chemistry. This is what the corner brings to the fight.
func corner_stats(ids: Array = corner) -> Dictionary:
	var out := {"iq": 0, "insp": 0, "med": 0, "good": [], "bad": []}
	for id in ids:
		var s: Dictionary = Data.staff[id]
		out.iq += int(s.iq)
		out.insp += int(s.insp)
		out.med += int(s.med)
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Dictionary = Data.staff[ids[i]]
			var b: Dictionary = Data.staff[ids[j]]
			if a.clashes.has(b.id) or b.clashes.has(a.id):
				out.bad.append([a.id, b.id])
			elif a.likes.has(b.id) or b.likes.has(a.id):
				out.good.append([a.id, b.id])
	var bonus: int = out.good.size() - out.bad.size()
	for k in ["iq", "insp", "med"]:
		out[k] = maxi(0, out[k] + bonus)
	return out

# ------------------------------------------------------------------ fights

func org_for(f: Fighter) -> Dictionary:
	var best: Dictionary = Data.orgs[0]
	for o in Data.orgs:
		if f.wins >= int(o.wins):
			best = o
	return best

func refresh_offers() -> void:
	offers = offers.filter(func(o: Dictionary) -> bool: return int(o.day) - day() >= 4 and roster.any(func(f: Fighter) -> bool: return f.id == o.fighter and f.booking.is_empty()))
	for f in roster:
		if not f.booking.is_empty():
			continue
		var mine := offers.filter(func(o: Dictionary) -> bool: return o.fighter == f.id).size()
		while mine < 3:
			offers.append(_make_offer(f, mine))
			mine += 1

func _make_offer(f: Fighter, slot: int) -> Dictionary:
	var org: Dictionary = org_for(f)
	var base := f.rating()
	var target: float = base + [-5.0, 0.5, 6.0][slot % 3] + rng.randf_range(-1.5, 1.5)
	target = clampf(target, float(org.rating[0]) - 6.0, float(org.rating[1]) + 4.0)
	var opp := Fighter.generate(rng, target, "", [f.last_name])
	opp.age = rng.randi_range(22, 34)
	opp.wins = maxi(0, f.wins + rng.randi_range(-1, 4) + slot)
	opp.losses = rng.randi_range(0, 2 + opp.wins / 3)
	var hard := inverse_lerp(-6.0, 7.0, target - base)
	var purse := int(snappedf(lerpf(float(org.purse[0]), float(org.purse[1]), clampf(hard, 0.0, 1.0)), 50.0))
	purse = int(snappedf(purse * (1.0 + 0.6 * f.fame()), 50.0))
	var title := int(org.tier) >= 1 and slot == 2 and f.wins >= int(org.wins) + 3
	var est := estimate(f, opp)
	return {"fighter": f.id, "opponent": opp, "org": org.name, "tier": org.tier, "rounds": 5 if title else int(org.rounds),
		"day": day() + [9, 12, 8][slot % 3] + rng.randi_range(0, 3), "purse": purse * (2 if title else 1), "bonus": int(purse * float(org.win_bonus)), "title": title, "estimate": est}

## Your team's guess, from quick simulated fights. Scouting is what makes it sharper.
func estimate(f: Fighter, opp: Fighter, n := 24) -> float:
	var won := 0
	for i in n:
		var sim := FightSim.new(f, opp, 3, {}, rng.randi())
		if sim.run_to_end().winner == 0:
			won += 1
	return float(won) / n

func estimate_range(f: Fighter, est: float) -> Array:
	var spread := lerpf(0.17, 0.05, f.scouted / 100.0)
	return [int(clampf(est - spread, 0.03, 0.9) * 100), int(clampf(est + spread, 0.1, 0.97) * 100)]

func accept_offer(o: Dictionary) -> void:
	var f := fighter_by_id(int(o.fighter))
	f.booking = o
	f.scouted = 0.0
	f.camp = []
	f.camp_counts = {}
	f.camp_buffs = []
	# the days just before a fight are kept clear
	for e in f.dates.filter(func(x: Dictionary) -> bool: return int(x.day) > int(o.day) - 3):
		f.dates.erase(e)
		message.emit("%s is called off. Too close to the fight." % e.name, false)
	if not f.invite.is_empty() and int(f.invite.day) > int(o.day) - 3:
		f.invite = {}
	if int(o.tier) >= 1:
		_add_date(f, _make_event(f, "press_conference", int(o.day) - 2))
	offers = offers.filter(func(x: Dictionary) -> bool: return x.fighter != o.fighter)
	save_run()
	changed.emit()

func fighter_by_id(id: int) -> Fighter:
	for f in roster:
		if f.id == id:
			return f
	return null

func make_fight(f: Fighter) -> FightSim:
	var b := f.booking
	return FightSim.new(f, b.opponent, int(b.rounds), corner_stats(), rng.randi())

## Applies the result and returns what the results screen shows.
func finish_fight(f: Fighter, res: Dictionary) -> Dictionary:
	var b := f.booking
	var won: bool = res.winner == 0
	var opp: Fighter = b.opponent
	fights_total += 1
	if won: f.wins += 1
	else: f.losses += 1
	var purse := int(b.purse) + (int(b.bonus) if won else 0)
	var before := cash
	pay("%s v %s" % [f.last_name, opp.last_name], int(purse * 0.3) + 0)
	pay("Gym share of the gate", int(purse * 0.25) + 120)
	var cutman := 0
	for id in corner:
		cutman += 40
	pay("Corner pay", -cutman)
	var learned := {}
	for k in ["boxing", "kicking", "wrestling", "defence", "ground", "cardio"]:
		var g := rng.randf_range(0.3, 1.1) * (1.0 if won else 1.35)
		f.stats[k] = minf(f.potential[k], f.stats[k] + g)
		learned[k] = g
	var took: float = res.stats[0].damage_taken
	var crowd := fan_gain(f, (8.0 if won else 2.0) * (1.5 if won and res.method in ["KO", "TKO", "Submission"] else 1.0) * (1.0 + int(b.tier)))
	f.fans += crowd
	f.health = clampf(f.health - took * 0.62, 5.0, 100.0)
	f.energy = 22.0
	f.sharp = clampf(f.sharp + 10.0, 0.0, 100.0)
	if res.method in ["KO", "TKO"] and not won:
		f.stats.chin = maxf(5.0, f.stats.chin - rng.randf_range(1.0, 3.0))
	var trust := 8.0 if won else -4.0
	if res.method == "Towel":
		trust = 3.0 if res.stats[0].hurt_level > 0.72 else -14.0
	change_trust(f, trust)
	f.mood = clampf(f.mood + (18.0 if won else -16.0), 0.0, 100.0)
	f.remember_stats()
	var entry := {"opponent": opp.full_name(), "won": won, "method": res.method, "round": res.round, "time": res.time, "org": b.org, "day": day()}
	f.log.append(entry)
	var out := {"won": won, "entry": entry, "money": cash - before, "purse": purse, "trust": trust, "learned": learned, "health": f.health, "fans": crowd, "title": b.title and won, "res": res}
	if b.title and won and int(b.tier) >= 3:
		champion = true
	f.booking = {}
	f.scouted = 0.0
	f.camp_buffs = []
	f.camp_counts = {}
	f.camp = []
	f.request = {}
	f.idle_days = 0
	_fresh_day(f)
	f.today["fight"] = true
	f.day_over = true
	f.used = 100
	if active:
		if f.trust <= 0.0:
			lose_fighter(f, "%s has fired you." % f.full_name())
		refresh_offers()
		if due_fighter() == null:
			_advance()
		else:
			save_run()
	changed.emit()
	return out

# ------------------------------------------------------------------ save

func save_run() -> void:
	if not active or roster.is_empty():
		return
	var pack := func(o: Dictionary) -> Dictionary:
		var c := o.duplicate()
		if c.has("opponent") and c.opponent is Fighter:
			c.opponent = c.opponent.to_dict()
		return c
	var fs := []
	for f in roster:
		var d := f.to_dict()
		d.booking = pack.call(f.booking)
		fs.append(d)
	var data := {"version": SAVE_VERSION, "today": today, "cash": cash, "ledger": ledger, "upgrades": upgrades, "staff": staff, "head": head, "food_bill": food_bill, "roster": fs, "selected": selected,
		"offers": offers.map(pack), "next_id": next_id, "fights_total": fights_total, "champion": champion}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func has_save() -> bool:
	return not _read_save().is_empty()

func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return d if d is Dictionary and int(d.get("version", 0)) == SAVE_VERSION else {}

func load_run() -> bool:
	var d := _read_save()
	if d.is_empty():
		return false
	rng.randomize()
	var unpack := func(o: Dictionary) -> Dictionary:
		if o.has("opponent"):
			o.opponent = Fighter.from_dict(o.opponent)
			for k in ["fighter", "day", "purse", "bonus", "rounds", "tier"]:
				o[k] = int(o[k])
		return o
	today = int(d.today); cash = int(d.cash); ledger = d.ledger; upgrades = d.upgrades; staff = d.staff; head = d.head; food_bill = int(d.food_bill)
	next_id = int(d.next_id); fights_total = int(d.fights_total); champion = d.champion
	roster = []
	for x in d.roster:
		var f := Fighter.from_dict(x)
		f.booking = unpack.call(f.booking)
		roster.append(f)
	offers = d.offers.map(unpack)
	selected = int(d.selected)
	active = true
	changed.emit()
	return true
