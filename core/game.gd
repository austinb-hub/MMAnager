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
const SLEEP := 20.0              ## energy a normal night gives back, before food and early nights
const ASK_GAP := 4               ## days of peace for the whole gym after a request or a call
const TIRED := 32.0              ## planned days stop training below this energy
const HURT := 45.0               ## and below this health
const QUITTING := 15.0           ## trust that means he is about to leave
const FIGHT_FIT := 70.0          ## health that counts as recovered
const TOUR_AFTER := 3           ## days played by hand before the head coach shows you the calendar
const READY_WAIT := 3            ## days a free fighter waits for another stop before he makes one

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
var last_ask := 0                ## last day anyone asked for time off or got a call
var notices: Array = []          ## what planned days should stop for, cleared when they start again
var hand_days := 0               ## days played by hand, or -1 once you know the calendar
var _planning := false           ## a planned day is running, so nobody needs small reminders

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
	last_ask = 0
	hand_days = 0
	notices = []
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

func head_name() -> String:
	return String(Data.staff[head].name).trim_prefix("Dr. ").split(" ")[0]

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

func _perform(f: Fighter, id: String, planned := false) -> void:
	var a: Dictionary = Data.actions[id]
	var p := preview(f, id)
	var report := {"action": id, "gains": {}, "energy": p.energy, "health": p.health, "mood": p.mood, "trust": p.trust, "cash": p.cash, "fans": p.fans, "notes": [], "planned": planned}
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
		if f.health + report.health < HURT:
			_notice("hurt", f)
	if p.cash != 0:
		pay(String(a.name), p.cash)
	_apply(f, report)
	_note_pick(f, id, p)
	if a.menu == "train":
		f.remember_stats()
	if p.scout > 0.0:
		report["scouted"] = f.scouted
	if not f.booking.is_empty():
		_count_camp(f, a, report)
	for k in report.gains:
		f.today.gains[k] = float(f.today.gains.get(k, 0.0)) + report.gains[k]
	f.today.picks.append(a.name)
	f.today.notes.append_array(report.notes)
	action_done.emit(f, report)

## The part of a pick that has no luck in it. The forecast uses it too.
func _note_pick(f: Fighter, id: String, p: Dictionary) -> void:
	var a: Dictionary = Data.actions[id]
	f.sharp = clampf(f.sharp + p.sharp, 0.0, 100.0)
	f.picks.append(id)
	f.used += p.share
	f.action = id
	if a.menu == "train":
		f.sessions[id] = today
	if a.has("meals"):
		f.food = "cook"
		f.meals = int(a.meals)
	f.scouted = minf(100.0, f.scouted + p.scout)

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
	var before := f.trust
	f.trust = clampf(f.trust + amount, 0.0, 100.0)
	if before >= QUITTING and f.trust < QUITTING:
		_notice("quitting", f)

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

## Fighters who need you: they have time left.
func _waiting() -> Array:
	return roster.filter(func(f: Fighter) -> bool: return not f.day_over)

func _night() -> void:
	for f in roster:
		_sleep(f)
	if hand_days >= 0 and not _planning:
		hand_days += 1
	today += 1
	_new_day()

## Overnight: food, sleep and healing. Then the day's report goes out.
func _sleep(f: Fighter) -> void:
	food_bill += int(Data.food[f.food].day)
	var slept := _recover(f)
	var trained := f.picks.any(func(x: String) -> bool: return Data.actions[x].menu == "train")
	f.idle_days = 0 if trained else f.idle_days + 1
	if not days_to_fight(f) in [1, 2]:       # easing off just before a fight costs nothing
		f.sharp = maxf(0.0, f.sharp - (3.0 if f.idle_days < 2 else 6.0))
	f.mood = clampf(f.mood + (60.0 - f.mood) * 0.05 + _mood_bonus(), 0.0, 100.0)
	if roster.size() > 1 and f.idle_days > 3:
		change_trust(f, -3.0)
	change_trust(f, -0.6)
	var r := f.today
	r["day"] = today
	r["slept"] = slept
	r["nutrition"] = f.nutrition_word()
	r["to"] = {"energy": f.energy, "health": f.health, "mood": f.mood, "trust": f.trust}
	if not trained and not r.has("locked"):
		f.last_rest = today
	f.diary[str(today)] = {"stamp": stamp_for(f, today), "locked": r.get("locked", ""), "picks": r.picks, "why": r.get("why", [])}
	for old in [f.diary, f.marks]:
		for k in old.keys():
			if int(k) < today - 14:
				old.erase(k)
	day_done.emit(f, r)
	_fresh_day(f)

## A night's food, energy and healing. Returns the share of the day he slept in.
func _recover(f: Fighter) -> float:
	var slept := 100.0 - f.used
	var target := float(Data.food[f.food].target)
	if f.food == "cook":
		if f.meals > 0: f.meals -= 1
		else: target = float(Data.food.takeaway.target)
	f.nutrition = move_toward(f.nutrition, target, 11.0)
	var n := f.nutrition_level()
	f.energy = clampf(f.energy + SLEEP + slept * 0.35 + [-8.0, 0.0, 5.0, 10.0][n], 0.0, 100.0)
	f.health = clampf(f.health + 4.0 * [0.5, 1.0, 1.4, 1.8][n], 1.0, 100.0)
	return slept

func _fresh_day(f: Fighter) -> void:
	f.used = 0
	f.day_over = false
	f.action = ""
	f.picks = []
	_begin_report(f)

func _new_day() -> void:
	for f in roster:
		if f.food == "cook" and f.meals < 1 and not _planning:
			message.emit("%s's fridge is empty" % f.first_name, false)
		if f.ready_since < 0 and f.booking.is_empty() and f.health >= FIGHT_FIT:
			f.ready_since = today
	for i in roster.size():
		var f := roster[(i + today) % roster.size()]     # a different one gets to ask first each day
		f.request = _morning_request(f)
		_ring(f)
	if posmod(today, 7) == 0:
		_weekly_bills()
	elif posmod(today, 7) == 6 and cash + _week_ahead() < 0:
		_notice("cash")
	if posmod(today, 3) == 0:
		refresh_offers()
	for f in roster.duplicate():
		if f.trust <= 0.0:
			lose_fighter(f, "%s has fired you." % f.full_name())
	# a free fighter waits for another reason to stop, but not for ever
	var stopping := not stop().is_empty()
	for f in roster:
		if f.ready_since >= 0 and not f.ready_told and (stopping or today - f.ready_since >= READY_WAIT):
			f.ready_told = true
			_notice("ready", f)
	if cash < -1500:
		end_run("You ran out of money.")
	elif cash < 0:
		message.emit("You're in the red. The bank stops at −$1,500.", false)

# ------------------------------------------------------------------ calendar

## The head coach offers to run the week once, unless you found the calendar yourself.
func offers_tour() -> bool:
	return hand_days >= TOUR_AFTER

func end_tour() -> void:
	if hand_days >= 0:
		hand_days = -1
		save_run()

## The stamp on a date: painted for that day, or else from his usual week.
func stamp_for(f: Fighter, d: int) -> String:
	return f.marks.get(str(d), f.week[posmod(d, 7)])

## What fills the whole day whatever the stamp says, or "".
func locked_day(f: Fighter, d: int) -> String:
	if d < today:
		return f.diary.get(str(d), {}).get("locked", "")
	if d == today and f.request.get("required", false):
		return f.request.name
	if not f.booking.is_empty() and int(f.booking.day) == d:
		return "Fight night"
	for e in f.dates:
		if int(e.day) == d:
			return e.name
	return ""

func paint(f: Fighter, d: int, stamp: String) -> bool:
	if d < today or locked_day(f, d) != "":
		return false
	f.marks[str(d)] = stamp
	save_run()
	return true

## The week that starts on this Monday as a usual one: no special days, no rest around a fight.
func week_as_usual(f: Fighter, monday: int) -> Array:
	var out := f.week.duplicate()
	for i in 7:
		var s := stamp_for(f, monday + i)
		if locked_day(f, monday + i) == "" and not (s == "rest" and _near_fight(f, monday + i)):
			out[i] = s
	return out

func repeat_week(f: Fighter, monday: int) -> void:
	f.week = week_as_usual(f, monday)
	save_run()

func _near_fight(f: Fighter, d: int) -> bool:
	return (not f.booking.is_empty() and absi(int(f.booking.day) - d) <= 2) or (not f.log.is_empty() and absi(int(f.log[-1].day) - d) <= 2)

## Starts a ready-made week. It clears what you painted, but not the rest around a fight.
func use_week(f: Fighter, id: String) -> void:
	f.week = Data.weeks[id].days.duplicate()
	for k in f.marks.keys():
		if int(k) >= today:
			f.marks.erase(k)
	if not f.booking.is_empty():
		_rest_around(f, int(f.booking.day))
	if not f.log.is_empty():
		_rest_around(f, int(f.log[-1].day))
	save_run()

func set_focus(f: Fighter, id: String) -> void:
	f.focus = id
	save_run()

func _rest_around(f: Fighter, fight_day: int) -> void:
	for d in [-2, -1, 1, 2]:
		if fight_day + d >= today:
			f.marks[str(fight_day + d)] = "rest"

## Runs one planned day for everyone with time left. False when something needs you first.
## Keep calling it while stop() is empty to run until something comes up.
func play_day() -> bool:
	if not active or roster.is_empty() or not _must_answer().is_empty():
		return false
	notices = []
	for f in roster:
		if not f.day_over:
			_plan_day(f)
			f.day_over = true
	_planning = true
	_advance()
	_planning = false
	return true

## The plan uses up a day you started by hand.
func finish_day(f: Fighter) -> void:
	if f.day_over or not f.request.is_empty() or days_to_fight(f) == 0:
		return
	_plan_day(f)
	f.day_over = true
	_advance()

## Why planned days stop here: {"kind", "fighter"}, or {} when they can go on.
func stop() -> Dictionary:
	var must := _must_answer()
	return must if not must.is_empty() else ({} if notices.is_empty() else notices[0])

func _must_answer() -> Dictionary:
	if due_fighter() != null:
		return {"kind": "fight", "fighter": due_fighter()}
	for f in roster:
		if not f.request.is_empty():
			return {"kind": "dayoff" if f.request.kind == "dayoff" else "date", "fighter": f}
	for f in roster:
		if not f.day_over and stamp_for(f, today) == "call":
			return {"kind": "call", "fighter": f}
	return {}

func _notice(kind: String, f: Fighter = null) -> void:
	notices.append({"kind": kind, "fighter": f})

func _settled(kind: String, f: Fighter) -> void:
	notices = notices.filter(func(n: Dictionary) -> bool: return n.kind != kind or n.fighter != f)

## Fills the time he has left by his stamp. What had to change goes into the day's report.
func _plan_day(f: Fighter, act := _perform.bind(true)) -> void:
	if f.picks.is_empty():
		f.today["planned"] = true
	var s: Dictionary = Data.stamps[stamp_for(f, today)]
	var why := []
	if not f.booking.is_empty() and f.focus != "" and int(s.train) > 0 and not trainings(f).has(f.focus):
		why.append("No %s coach in camp" % String(Data.actions[f.focus].name).to_lower())
	var unfit := ""
	while true:
		if f.health <= HURT:
			f.today["hurt"] = true      # treatment today does not make him fit to train today
		if unfit == "":
			unfit = _unfit(f)
		var id := next_pick(f, s)
		if id == "":
			break
		act.call(f, id)
	var missed := int(s.train) - _trained(f)
	if missed > 0 and unfit != "":
		why.append("%s, skipped %d session%s" % [unfit, missed, "" if missed == 1 else "s"])
	f.today["why"] = why

## What the plan expects from today on, without luck: one {"energy", "picks", "why"} per day.
## It walks a copy of him through the same rules, then puts the calendar and the money back.
func forecast(f: Fighter, days: int) -> Array:
	var was := [today, cash, notices]
	notices = []
	var g := Fighter.from_dict(f.to_dict().duplicate(true))
	var expect := func(x: Fighter, id: String) -> void:
		var p := preview(x, id)
		_apply(x, p)
		cash += p.cash
		_note_pick(x, id, p)
	var out := []
	for i in days:
		var morning := g.energy
		if days_to_fight(g) == 0:
			g.booking = {}
			g.camp = []
			g.used = 100
			g.energy = 22.0
		elif locked_day(g, today) != "":
			g.request = {}
			g.used = 100
			g.energy = maxf(0.0, g.energy - 12.0)
		elif not g.day_over:
			_plan_day(g, expect)
		out.append({"energy": morning, "picks": g.picks.map(func(id: String) -> String: return Data.actions[id].name), "why": g.today.get("why", [])})
		_recover(g)
		_fresh_day(g)
		today += 1
	today = was[0]; cash = was[1]; notices = was[2]
	return out

func _trained(f: Fighter) -> int:
	return f.picks.filter(func(x: String) -> bool: return Data.actions[x].menu == "train").size()

func _unfit(f: Fighter) -> String:
	return "Too hurt" if f.health <= HURT or f.today.has("hurt") else ("Too tired" if f.energy < TIRED else "")

## The next thing a planned day does, or "" when the rest is better slept.
func next_pick(f: Fighter, s: Dictionary) -> String:
	var ok := func(id: String) -> bool:
		return _blocked(f, Data.actions[id]) == "" and (not s.has("only") or id in s.only)
	var to_train := maxi(0, int(s.train) - _trained(f)) if _unfit(f) == "" else 0
	# everyday things may only use time the training does not need
	if f.left() - 25 * to_train >= 15:
		if f.food == "cook" and f.meals < 1 and ok.call("cook"):
			return "cook"
		for id in s.get("first", []):
			if ok.call(id):
				return id
		if to_train > 0 and f.energy < 50.0 and ok.call("nap"):
			return "nap"
	if to_train > 0:
		for id in _by_turn(f):
			if ok.call(id):
				return id
	if ok.call("tape"):
		return "tape"
	var needs := _needs(f)
	var best := ""
	for id in needs:
		if needs[id] > 0.0 and ok.call(id) and (best == "" or needs[id] > needs[best]):
			best = id
	return best

## His focus first, then whoever has not had him for longest. Nobody twice while others wait.
func _by_turn(f: Fighter) -> Array:
	var rank := func(id: String) -> int:
		var r := f.picks.count(id) * 100000
		if Data.actions[id].has("open"): return r + 50000
		return r if id == f.focus else r + 1000 + int(f.sessions.get(id, -1))
	var t := trainings(f)
	t.sort_custom(func(x: String, y: String) -> bool: return rank.call(x) < rank.call(y))
	return t

## How much each everyday thing would help him now. Nothing here is worth doing at 0.
func _needs(f: Fighter) -> Dictionary:
	var spare := cash + mini(0, _week_ahead())
	return {
		"physio": (100.0 - f.health) / 90.0 if f.health < 88.0 and spare >= -int(Data.actions.physio.cash) else 0.0,
		"nap": (100.0 - f.energy) / 100.0 if f.energy < 82.0 else 0.0,
		"social": (85.0 - f.mood) / 85.0,
		"talk": (80.0 - f.trust) / 80.0,
		"stream": 0.15,
		"class": 0.7 if spare < 100 else 0.1,
	}

## Money in and out on the next weekly bill.
func _week_ahead() -> int:
	return weekly_income() - weekly_wages() - weekly_rent() - weekly_food()

# ------------------------------------------------------------------ special days

## What he needs answered this morning: a day you agreed to, or a day off he would like.
func _morning_request(f: Fighter) -> Dictionary:
	for e in f.dates:
		if int(e.day) <= today:
			f.dates.erase(e)
			e.text = "%s today. It's in the diary." % e.name
			e.required = true
			return e
	if today < 3 or days_to_fight(f) in [0, 1] or today - last_ask < ASK_GAP or today - f.last_rest <= 3:
		return {}
	if rng.randf() < 0.05 * f.trait_mult("asks") * (1.6 if f.mood < 45.0 else 1.0):
		var r: Array = Data.people.requests
		last_ask = today
		return {"kind": "dayoff", "name": "Day off", "text": r[rng.randi() % r.size()].text}
	return {}

## Press and sponsors call a few days ahead. A call you ignore lapses the day before.
func _ring(f: Fighter) -> void:
	if not f.invite.is_empty():
		if int(f.invite.day) - today <= 1:
			f.invite = {}
		return
	if today < 3 or today - last_ask < ASK_GAP or f.dates.any(func(e: Dictionary) -> bool: return e.id != "press_conference"):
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
		last_ask = today
		_notice("invite", f)
		message.emit("The phone is ringing for %s: %s" % [f.first_name, String(f.invite.name).to_lower()], true)

func answer_invite(f: Fighter, yes: bool) -> void:
	if f.invite.is_empty():
		return
	if yes:
		_add_date(f, f.invite)
	_settled("invite", f)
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
	if r.kind != "dayoff":
		f.today["locked"] = r.name
	f.used = 100
	f.action = "social"
	f.request = {}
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
	_notice("left", f)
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
	var few: int = org.buffs[0]
	opp.camp_buffs = _camp_for(opp, rng.randi_range(few, int(org.buffs[1])))
	return {"fighter": f.id, "opponent": opp, "org": org.name, "tier": org.tier, "rounds": 5 if title else int(org.rounds),
		"day": day() + [9, 12, 8][slot % 3] + rng.randi_range(0, 3), "purse": purse * (2 if title else 1), "bonus": int(purse * float(org.win_bonus)), "title": title, "risk": risk(f, opp, org)}

## What a man of his style gets out of a camp.
func _camp_for(opp: Fighter, n: int, have := []) -> Array:
	var pool := []
	for id in Data.buffs:
		if Data.buffs[id].get("styles", []).has(opp.style) and not have.has(id):
			pool.append(id)
	var out := []
	while out.size() < n and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out

## Your team's guess when the offer comes in, from quick simulated fights: both men healthy, your fighter with his head coach's
## camp behind him, the other with the camp he is expected to have. It is not worked out again, so it can't tell you how camp is going.
func risk(f: Fighter, opp: Fighter, org: Dictionary, n := 40) -> String:
	var me := Fighter.new()
	for k in ["last_name", "style", "stats", "height", "reach"]:
		me.set(k, f.get(k))
	me.sharp = 60.0
	if Data.staff[head].has("signature"):
		me.camp_buffs = [Data.staff[head].signature]
	var won := 0
	for i in n:
		if FightSim.new(me, opp, 3, corner_stats(), rng.randi(), org.corner).run_to_end().winner == 0:
			won += 1
	return risk_word(float(won) / n)

static func risk_word(chance: float) -> String:
	return "Low" if chance >= 0.6 else ("High" if chance <= 0.4 else "Medium")

func org_named(n: String) -> Dictionary:
	for o in Data.orgs:
		if o.name == n:
			return o
	return Data.orgs[0]

## Fight week never goes exactly to plan for the other man either. Nobody tells you until it is over.
func _fight_day(opp: Fighter) -> void:
	opp.camp_buffs = opp.camp_buffs.filter(func(_id: String) -> bool: return rng.randf() > 0.25)
	if rng.randf() < 0.25:
		opp.camp_buffs.append_array(_camp_for(opp, 1, opp.camp_buffs))
	opp.sharp = clampf(rng.randfn(56.0, 17.0), 5.0, 100.0)
	opp.energy = clampf(rng.randfn(82.0, 20.0), 20.0, 100.0)
	opp.health = clampf(rng.randfn(92.0, 20.0), 35.0, 100.0)
	opp.trust = clampf(rng.randfn(60.0, 15.0), 5.0, 100.0)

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
	_rest_around(f, int(o.day))
	_settled("ready", f)
	f.ready_since = -1
	f.ready_told = false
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
	_fight_day(b.opponent)
	return FightSim.new(f, b.opponent, int(b.rounds), corner_stats(), rng.randi(), org_named(b.org).corner)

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
	f.today["locked"] = "Fight night"
	f.ready_since = -1
	f.ready_told = false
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
		"offers": offers.map(pack), "next_id": next_id, "fights_total": fights_total, "champion": champion, "last_ask": last_ask, "hand_days": hand_days}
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
			if not o.has("risk"):        # a save from when offers had a win percentage
				o["risk"] = risk_word(float(o.get("estimate", 0.5)))
		return o
	today = int(d.today); cash = int(d.cash); ledger = d.ledger; upgrades = d.upgrades; staff = d.staff; head = d.head; food_bill = int(d.food_bill)
	next_id = int(d.next_id); fights_total = int(d.fights_total); champion = d.champion
	last_ask = int(d.get("last_ask", 0)); hand_days = int(d.get("hand_days", 0)); notices = []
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
