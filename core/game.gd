extends Node
## The whole run: clock, money, gym, staff and roster. No visuals in here.
## Time only moves when every fighter is busy, so you always choose for whoever is free next.

signal changed                                  ## anything the screens show has changed
signal action_done(fighter: Fighter, report: Dictionary)
signal fight_due(fighter: Fighter)
signal message(text: String, good: bool)
signal run_over(reason: String)

const SAVE_PATH := "user://run.json"
const DAY := 1440
const OPEN_FROM := 6
const OPEN_TO := 22
const FIGHT_HOUR := 19
const MAX_SEATS := 3
const START_CASH := 4200
const FIRST_DAY := 0             ## Monday 4 January

var rng := RandomNumberGenerator.new()
var active := false
var now := 0                     ## minutes since the run began
var cash := 0
var ledger: Array = []
var upgrades: Array = []
var staff: Array = []            ## hired staff ids
var corner: Array = []           ## staff ids in the corner on fight night
var roster: Array[Fighter] = []
var selected := 0                ## index in roster
var offers: Array = []
var prospects: Array[Fighter] = []
var next_id := 1
var fights_total := 0
var champion := false
var refused_offers := 0
var last_day := 0

# ------------------------------------------------------------------ run

func new_run(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	active = true
	now = FIRST_DAY * DAY + 9 * 60
	cash = START_CASH
	ledger = [{"day": 0, "text": "Savings", "amount": START_CASH}]
	upgrades = []
	staff = []
	corner = []
	roster = []
	selected = 0
	offers = []
	next_id = 1
	fights_total = 0
	champion = false
	refused_offers = 0
	last_day = day()
	for id in Data.staff_order:
		if Data.staff[id].get("start", false):
			staff.append(id)
			corner.append(id)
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
	f.busy_until = now
	f.last_trained = now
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
	return int(floor(float(now) / DAY))

func hour() -> float:
	return fmod(now, DAY) / 60.0

func clock_text(t := -1) -> String:
	var m := posmod(now if t < 0 else t, DAY)
	return "%d:%02d" % [m / 60, m % 60]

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

func fight_time(f: Fighter) -> int:
	return int(f.booking.day) * DAY + FIGHT_HOUR * 60 if not f.booking.is_empty() else -1

func days_to_fight(f: Fighter) -> int:
	return int(f.booking.day) - day() if not f.booking.is_empty() else -1

## Minutes an action takes if it starts now.
func action_minutes(a: Dictionary) -> int:
	if a.has("until"):
		var target := int(a.until) * 60
		var t := posmod(now, DAY)
		return target - t if t < target else DAY - t + target
	return int(float(a.hours) * 60.0)

# ------------------------------------------------------------------ actions

## Why an action cannot start now, or "" when it can.
func blocked(f: Fighter, id: String) -> String:
	var a: Dictionary = Data.actions[id]
	if a.has("needs") and not upgrades.has(a.needs):
		return "Needs " + String(Data.upgrades[a.needs].name).to_lower()
	if not f.is_free(now):
		return "Busy until " + clock_text(f.busy_until)
	if a.has("to_fight") and days_to_fight(f) != 0:
		return "Not today"
	var mins := action_minutes(a) if not a.has("to_fight") else fight_time(f) - now
	var h := hour()
	if a.has("from") and h < float(a.from) and h >= float(a.until):
		return "From %d:00" % int(a.from)
	if a.menu == "train":
		if h < OPEN_FROM or h + mins / 60.0 > OPEN_TO:
			return "Gym closes at %d:00" % OPEN_TO
		if f.energy < 12.0 - float(a.get("energy", 0)) * 0.6:
			return "Too tired"
		if f.health < 25.0:
			return "Too hurt"
	if a.has("cash") and cash < -int(a.cash):
		return "Costs $%d" % -int(a.cash)
	if a.has("scout"):
		if f.booking.is_empty():
			return "No fight booked"
		if f.scouted >= 100.0:
			return "Seen it all"
	var ft := fight_time(f)
	if ft > 0 and now + mins > ft:
		return "Fight night"
	var free := station_free(String(a.get("station", "")), f)
	if not free:
		return "In use"
	return ""

func station_capacity(station: String) -> int:
	var n := 1
	for u in upgrades:
		n += int(Data.upgrades[u].get("station", {}).get(station, 0))
	return n

func station_free(station: String, who: Fighter) -> bool:
	if station == "" or station == "floor":
		return true
	var used := 0
	for f in roster:
		if f != who and not f.is_free(now) and Data.actions[f.action].get("station", "") == station:
			used += 1
	return used < station_capacity(station)

## Best hired coach for a skill, or {}.
func coach_for(skill: String) -> Dictionary:
	var best := {}
	for id in staff:
		var s: Dictionary = Data.staff[id]
		if s.skill == skill and (best.is_empty() or s.level > best.level):
			best = s
	return best

func _coach_share(skill: String, who: Fighter) -> float:
	for f in roster:
		if f != who and not f.is_free(now) and Data.actions[f.action].get("skill", "-") == skill:
			return 0.75
	return 1.0

## Everything the player can know before choosing. The result uses the same numbers.
func preview(f: Fighter, id: String) -> Dictionary:
	var a: Dictionary = Data.actions[id]
	var boost := 1.0
	var risk := float(a.get("risk", 0))
	for u in upgrades:
		boost *= float(Data.upgrades[u].get("boost", {}).get(id, 1.0))
		risk += float(Data.upgrades[u].get("risk", {}).get(id, 0.0))
	var c := coach_for(String(a.get("skill", "-")))
	var teach := 0.8 + (0.14 * float(c.level) if not c.is_empty() else 0.0)
	teach *= _coach_share(String(a.get("skill", "-")), f)
	var feel := 0.75 + 0.25 * clampf(f.mood / 70.0, 0.4, 1.2)
	if f.auto:
		feel *= 0.88
	var gains := {}
	for k in a.get("gains", {}):
		var room := clampf((f.potential[k] - f.stats[k]) / 22.0, 0.05, 1.25)
		gains[k] = float(a.gains[k]) * boost * teach * feel * room * f.trait_mult("learn")
	if risk > 0.0:
		risk = maxf(0.5, risk * f.trait_mult("risk") * (1.0 + clampf((45.0 - f.energy + absf(minf(0.0, float(a.get("energy", 0))))) / 45.0, 0.0, 1.6)))
		risk *= 1.0 + clampf((60.0 - f.health) / 60.0, 0.0, 1.0)
	var heal := float(a.get("health", 0))
	if heal > 0.0:
		var med := coach_for("fitness")
		heal *= 1.0 + (0.08 * float(med.level) if not med.is_empty() else 0.0)
	return {
		"minutes": action_minutes(a), "gains": gains, "risk": risk, "coach": c.get("name", ""),
		"energy": float(a.get("energy", 0)), "health": heal, "mood": float(a.get("mood", 0)),
		"trust": float(a.get("trust", 0)), "sharp": float(a.get("sharp", 0)), "scout": _scout_gain(a),
		"end": now + action_minutes(a), "cash": int(a.get("cash", 0)),
	}

func _scout_gain(a: Dictionary) -> float:
	var g := float(a.get("scout", 0))
	for id in staff:
		g *= float(Data.staff[id].get("scout", 1.0))
	return g

func start_action(f: Fighter, id: String) -> bool:
	if blocked(f, id) != "":
		return false
	var a: Dictionary = Data.actions[id]
	f.action = id
	f.action_from = now
	f.busy_until = fight_time(f) if a.has("to_fight") else now + action_minutes(a)
	if a.has("cash"):
		pay(String(a.name), int(a.cash))
	advance()
	return true

## Moves the clock on until someone needs a decision or a fight is due.
func advance() -> void:
	var guard := 0
	while active and guard < 400:
		guard += 1
		for f in roster:
			var ft := fight_time(f)
			if ft >= 0 and now >= ft:
				changed.emit()
				fight_due.emit(f)
				return
		var free := roster.filter(func(q: Fighter) -> bool: return q.action == "")
		var waiting := false
		for f in free:
			if f.auto and f.request.is_empty():
				if not _coach_picks(f):
					waiting = true
			else:
				waiting = true
				selected = roster.find(f)
		if waiting or roster.is_empty():
			break
		var soonest := 1 << 60
		for f in roster:
			if f.action != "":
				soonest = mini(soonest, f.busy_until)
			var ft := fight_time(f)
			if ft >= 0:
				soonest = mini(soonest, ft)
		_move_clock(soonest)
		for f in roster.duplicate():
			if f.action != "" and f.busy_until <= now:
				_finish_action(f)
	if active:
		save_run()
		changed.emit()

func _coach_picks(f: Fighter) -> bool:
	var order: Array
	if f.energy < 38.0 or hour() >= 20.0:
		order = ["sleep", "nap"]
	elif f.health < 55.0:
		order = ["ice", "physio", "nap"]
	else:
		var skill: String = Data.staff[f.coach].skill if f.coach != "" else "boxing"
		order = Data.actions_for("train")
		order.sort_custom(func(x: String, y: String) -> bool:
			var ax := 2.0 if Data.actions[x].skill == skill else 0.0
			var ay := 2.0 if Data.actions[y].skill == skill else 0.0
			return ax + rng.randf() * 2.4 > ay + rng.randf() * 2.4)
		order.append_array(["nap", "sleep"])
	for id in order:
		if blocked(f, id) == "":
			f.action = id
			f.action_from = now
			f.busy_until = now + action_minutes(Data.actions[id])
			if Data.actions[id].has("cash"):
				pay(String(Data.actions[id].name), int(Data.actions[id].cash))
			return true
	return false

func _finish_action(f: Fighter) -> void:
	var id := f.action
	var a: Dictionary = Data.actions[id]
	f.action = ""
	if a.has("to_fight"):
		return
	var p := preview(f, id)
	var report := {"action": id, "gains": {}, "energy": p.energy, "health": p.health, "mood": p.mood, "trust": p.trust, "notes": [], "auto": f.auto}
	var lucky: bool = rng.randf() < 0.07 and not p.gains.is_empty()
	for k in p.gains:
		var g: float = p.gains[k] * (2.2 if lucky else rng.randf_range(0.85, 1.15))
		f.stats[k] = minf(f.potential[k], f.stats[k] + g)
		report.gains[k] = g
	if lucky:
		report.notes.append({"text": "Breakthrough! It finally clicked.", "good": true})
		f.mood = minf(100.0, f.mood + 6.0)
	if rng.randf() * 100.0 < p.risk:
		var dmg := rng.randf_range(10.0, 26.0)
		report.health -= dmg
		report.notes.append({"text": ["Tweaked his knee.", "Jammed his shoulder.", "Rolled an ankle.", "Took one on the nose."][rng.randi() % 4], "good": false})
	f.energy = clampf(f.energy + report.energy, 0.0, 100.0)
	f.health = clampf(f.health + report.health, 1.0, 100.0)
	var m: float = report.mood
	if m < 0.0:
		m *= f.trait_mult("mood_loss")
	f.mood = clampf(f.mood + m, 0.0, 100.0)
	change_trust(f, report.trust)
	f.sharp = clampf(f.sharp + p.sharp, 0.0, 100.0)
	if a.menu == "train":
		f.last_trained = now
		f.remember_stats()
	if p.scout > 0.0:
		f.scouted = minf(100.0, f.scouted + p.scout)
		report["scouted"] = f.scouted
	if not f.booking.is_empty():
		_count_camp(f, a, report)
	if f.auto and f.coach != "":
		change_trust(f, -0.4)
	action_done.emit(f, report)

func _count_camp(f: Fighter, a: Dictionary, report: Dictionary) -> void:
	var earned := ""
	if a.has("camp"):
		var b: String = a.camp
		f.camp_counts[b] = int(f.camp_counts.get(b, 0)) + 1
		if int(f.camp_counts[b]) >= int(Data.buffs[b].need) and not f.camp_buffs.has(b):
			earned = b
	if a.has("camp_at") and f.scouted >= float(a.camp_at.scout) and not f.camp_buffs.has(a.camp_at.buff):
		earned = a.camp_at.buff
	if earned != "":
		f.camp_buffs.append(earned)
		report["buff"] = earned

func change_trust(f: Fighter, amount: float) -> void:
	if amount < 0.0:
		amount *= f.trait_mult("trust_loss")
	f.trust = clampf(f.trust + amount, 0.0, 100.0)

# ------------------------------------------------------------------ days

func _move_clock(to: int) -> void:
	now = maxi(now, to)
	while last_day < day():
		last_day += 1
		_new_day()

func _new_day() -> void:
	var d := last_day
	for f in roster:
		if now - f.last_trained > DAY * 3 / 2:
			f.sharp = maxf(0.0, f.sharp - 6.0)
		f.mood = clampf(f.mood + (60.0 - f.mood) * 0.05 + _mood_bonus(), 0.0, 100.0)
		if roster.size() > 1 and not f.auto and now - f.last_trained > DAY * 3:
			change_trust(f, -3.0)
		change_trust(f, -0.6)
		if f.request.is_empty() and d > 2 and rng.randf() < 0.10 * f.trait_mult("asks") * (1.6 if f.mood < 45.0 else 1.0):
			var r: Array = Data.people.requests
			f.request = r[rng.randi() % r.size()].duplicate()
			f.request["day"] = d
		elif not f.request.is_empty() and d - int(f.request.day) >= 2:
			f.request = {}
			change_trust(f, -7.0)
			message.emit(f.first_name + " gave up asking for time off.", false)
	if posmod(d, 7) == 0:
		_weekly_bills()
	if posmod(d, 3) == 0:
		refresh_offers()
	for f in roster.duplicate():
		if f.trust <= 0.0:
			lose_fighter(f, "%s has fired you." % f.full_name())
	if cash < 0:
		if cash < -1500:
			end_run("You ran out of money.")
		else:
			message.emit("You're in the red. The bank stops at −$1,500.", false)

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
	for id in staff:
		n += int(Data.staff[id].wage)
	return n

func weekly_rent() -> int:
	return 220 + (180 if upgrades.has("lease") else 0)

func _weekly_bills() -> void:
	pay("Gym members", weekly_income())
	pay("Staff wages", -weekly_wages())
	pay("Rent", -weekly_rent())

func pay(text: String, amount: int) -> void:
	cash += amount
	ledger.append({"day": day(), "text": text, "amount": amount})
	if ledger.size() > 60:
		ledger.pop_front()

func answer_request(f: Fighter, yes: bool) -> void:
	if f.request.is_empty():
		return
	f.request = {}
	if yes:
		change_trust(f, 5.0)
		if blocked(f, "day_off") == "":
			start_action(f, "day_off")
			return
		message.emit("No time today, but he appreciates it.", true)
	else:
		change_trust(f, -9.0)
		f.mood = maxf(0.0, f.mood - 10.0 * f.trait_mult("mood_loss"))
	save_run()
	changed.emit()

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
	if staff.has(id) or cash < int(Data.staff[id].wage):
		return false
	pay("Signed " + String(Data.staff[id].name), -int(Data.staff[id].wage))
	staff.append(id)
	if corner.size() < MAX_SEATS:
		corner.append(id)
	save_run()
	changed.emit()
	return true

func release(id: String) -> void:
	staff.erase(id)
	corner.erase(id)
	for f in roster:
		if f.coach == id:
			f.coach = ""
			f.auto = false
	save_run()
	changed.emit()

func set_coach(f: Fighter, id: String, auto: bool) -> void:
	f.coach = id
	f.auto = auto and id != ""
	save_run()
	changed.emit()
	if f.auto:
		advance()

func toggle_corner(id: String) -> void:
	if corner.has(id):
		corner.erase(id)
	elif corner.size() < MAX_SEATS:
		corner.append(id)
	save_run()
	changed.emit()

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
	f.camp_counts = {}
	f.camp_buffs = []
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
	var out := {"won": won, "entry": entry, "money": cash - before, "purse": purse, "trust": trust, "learned": learned, "health": f.health, "title": b.title and won, "res": res}
	if b.title and won and int(b.tier) >= 3:
		champion = true
	f.booking = {}
	f.scouted = 0.0
	f.camp_buffs = []
	f.camp_counts = {}
	f.action = ""
	f.request = {}
	_move_clock((day() + 1) * DAY + 10 * 60)
	f.busy_until = now
	f.last_trained = now
	if active:
		if f.trust <= 0.0:
			lose_fighter(f, "%s has fired you." % f.full_name())
		refresh_offers()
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
	var data := {"version": 1, "now": now, "cash": cash, "ledger": ledger, "upgrades": upgrades, "staff": staff, "corner": corner, "roster": fs, "selected": selected,
		"offers": offers.map(pack), "next_id": next_id, "fights_total": fights_total, "champion": champion, "last_day": last_day}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_run() -> bool:
	if not has_save():
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not d is Dictionary or int(d.get("version", 0)) != 1:
		return false
	rng.randomize()
	var unpack := func(o: Dictionary) -> Dictionary:
		if o.has("opponent"):
			o.opponent = Fighter.from_dict(o.opponent)
			for k in ["fighter", "day", "purse", "bonus", "rounds", "tier"]:
				o[k] = int(o[k])
		return o
	now = int(d.now); cash = int(d.cash); ledger = d.ledger; upgrades = d.upgrades; staff = d.staff; corner = d.corner
	next_id = int(d.next_id); fights_total = int(d.fights_total); champion = d.champion; last_day = int(d.last_day)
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
