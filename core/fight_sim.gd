class_name FightSim
extends RefCounted
## Decides what happens in a fight, one exchange at a time. It knows nothing about 3D.
## Call next() for the next event, or run_to_end() to finish without watching.
## Side 0 is your fighter. A round lasts ROUND_SECS on screen and stands for five minutes.

const ROUND_SECS := 30.0
const BREAK_SECS := 7.0
const JUDGE_EYE := 7.0               ## how differently three judges can see the same round
## Each one has clips named <hold>_top, <hold>_bottom, both again with _esc, and <hold>_up.
const SUBMISSIONS := ["rnc", "armbar", "triangle"]

class Fighting extends RefCounted:
	var f: Fighter
	var s := {}                       ## stats, 0..1
	var stamina := 100.0
	var max_stamina := 100.0
	var head := 0.0
	var body := 0.0
	var legs := 0.0
	var hurt := 0.0                   ## seconds left rocked
	var cut := 0.0
	var downs := 0
	var buffs := []                   ## [{id, left}]  left < 0 lasts all fight
	var had := []                     ## every buff he has had tonight, in order
	var landed := 0
	var thrown := 0
	var knockdowns := 0
	var takedowns := 0
	var shots := 0
	var control := 0.0
	var damage_taken := 0.0
	var round_score := 0.0
	var cards := [0, 0, 0]            ## one total from each judge

	func mod(key: String) -> float:
		var m := 1.0
		for b in buffs:
			m *= float(Data.buffs[b.id].get("mods", {}).get(key, 1.0))
		return m

	func gas() -> float:
		return clampf(stamina / 100.0, 0.0, 1.0)

	func has_buff(id: String) -> bool:
		return buffs.any(func(b: Dictionary) -> bool: return b.id == id)

var rng := RandomNumberGenerator.new()
var sides: Array[Fighting] = []
var corners := [{}, {}]              ## what each corner brings: iq, insp, med, good, bad. {} for nobody
var rounds := 3
var round_no := 1
var clock := ROUND_SECS
var ground := false
var top := 0
var ground_time := 0.0
var over := false
var result := {}
var _queue: Array = []
var _next_corner_roll := 7.0
var _in_break := false
var _scored := []                   ## each round so far: for each judge, what side 0 and side 1 got

func _init(a: Fighter, b: Fighter, n_rounds: int, corner_stats: Dictionary, seed_value: int, their_corner := {}) -> void:
	rng.seed = seed_value
	rounds = n_rounds
	corners = [corner_stats, their_corner]
	for f in [a, b]:
		var s := Fighting.new()
		s.f = f
		for k in Data.STAT_IDS:
			s.s[k] = clampf(f.stats[k] / 100.0, 0.05, 1.0)
		s.max_stamina = 100.0
		s.stamina = lerpf(78.0, 100.0, clampf(f.energy / 80.0, 0.0, 1.0))
		s.head = clampf((70.0 - f.health) * 0.35, 0.0, 22.0)
		for b_id in f.fight_buffs():
			s.buffs.append({"id": b_id, "left": -1.0})
			s.had.append(b_id)
		sides.append(s)
	_queue.append({"type": "round_start", "round": 1, "dur": 2.2, "clock": clock})
	_corner_round_start()

# ------------------------------------------------------------------ public

func next() -> Dictionary:
	if not _queue.is_empty():
		return _queue.pop_front()
	if over:
		return {"type": "end", "result": result, "dur": 0.0}
	if _in_break:
		_in_break = false
		round_no += 1
		clock = ROUND_SECS
		ground = false
		_next_corner_roll = 7.0
		_queue.append({"type": "round_start", "round": round_no, "dur": 1.6})
		_corner_round_start()
		return _queue.pop_front()
	if clock <= 0.0:
		_end_round()
		return _queue.pop_front()
	var ev := _ground_exchange() if ground else _standing_exchange()
	_spend(float(ev.dur))
	ev["clock"] = clock
	if not over and clock <= _next_corner_roll_at():
		_mid_round_corner()
	return ev

func run_to_end() -> Dictionary:
	var guard := 0
	while not over and guard < 2000:
		next()
		guard += 1
	return result

## You stop it. Better than a knockout, worse than a win.
func throw_towel() -> void:
	if not over:
		_queue.clear()
		_finish(1, "Towel")

func display_clock() -> String:
	var t := int(ceil(clampf(clock, 0.0, ROUND_SECS) / ROUND_SECS * 300.0))
	return "%d:%02d" % [t / 60, t % 60]

## 0 fresh .. 1 finished. For body language, not for showing as a number.
func hurt_level(i: int) -> float:
	var a := sides[i]
	return clampf((a.head * 1.0 + a.body * 0.35 + a.legs * 0.25) / (62.0 + 50.0 * a.s.chin), 0.0, 1.0)

# ------------------------------------------------------------------ corner

func _next_corner_roll_at() -> float:
	return ROUND_SECS - _next_corner_roll

func _corner_round_start() -> void:
	for i in 2:
		var corner: Dictionary = corners[i]
		if corner.is_empty():
			continue
		var bad: Array = corner.get("bad", [])
		if not bad.is_empty() and rng.randf() < 0.30 * bad.size():
			_give(i, "mixed_messages")
		if rng.randf() < 0.14 * float(corner.iq):
			_give(i, _pick_buff("iq", i))
		if round_no > 1 and float(corner.med) >= 4.0:
			_give(i, "patched_up" if sides[i].head > 14.0 else "ice_cold")

func _mid_round_corner() -> void:
	_next_corner_roll += 8.0
	for i in 2:
		var corner: Dictionary = corners[i]
		if corner.is_empty():
			continue
		var me := sides[i]
		if (me.hurt > 0.0 or hurt_level(i) > 0.6) and rng.randf() < 0.11 * float(corner.insp):
			_give(i, "dig_deep")
		elif me.stamina < 52.0 and rng.randf() < 0.10 * float(corner.insp):
			_give(i, "second_wind")
		elif rng.randf() < 0.055 * float(corner.insp):
			_give(i, "fired_up")
		elif rng.randf() < 0.075 * float(corner.iq):
			_give(i, _pick_buff("iq", i))

func _pick_buff(source: String, i: int) -> String:
	var pool := []
	for id in Data.buffs:
		var b: Dictionary = Data.buffs[id]
		if b.source != source or b.has("when"):
			continue
		if b.has("vs"):
			if b.vs.has(sides[1 - i].f.style):
				pool.append(id)
				pool.append(id)
		else:
			pool.append(id)
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else ""

func _give(i: int, id: String) -> void:
	if id == "" or sides[i].has_buff(id):
		return
	sides[i].buffs.append({"id": id, "left": float(Data.buffs[id].get("secs", 12))})
	if not sides[i].had.has(id):
		sides[i].had.append(id)
	_queue.append({"type": "buff", "side": i, "buff": id, "dur": 0.0})

func _spend(dur: float) -> void:
	clock -= dur
	for i in 2:
		var a := sides[i]
		a.hurt = maxf(0.0, a.hurt - dur)
		var regen: float = (0.55 + 1.35 * a.s.cardio) * a.mod("stamina_regen") * (1.0 - clampf(a.body / 130.0, 0.0, 0.5))
		a.stamina = clampf(a.stamina + regen * dur, 0.0, a.max_stamina)
		for b in a.buffs.duplicate():
			if b.left >= 0.0:
				b.left -= dur
				if b.left <= 0.0:
					a.buffs.erase(b)
	if ground:
		ground_time += dur
		sides[top].control += dur
		sides[top].round_score += dur * 0.55

func _end_round() -> void:
	var a := sides[0]
	var b := sides[1]
	var diff := a.round_score - b.round_score
	var seen := []
	for j in 3:
		# three seats round the cage, so a close round can look different from each
		var d := diff + rng.randfn(0.0, JUDGE_EYE)
		var loser := 8 if absf(diff) > 48.0 else 9
		seen.append([10, loser] if d >= 0.0 else [loser, 10])
	_scored.append(seen)
	a.round_score = 0.0
	b.round_score = 0.0
	_queue.append({"type": "round_end", "round": round_no, "dur": 1.6, "ground": ground, "top": top})
	if round_no >= rounds:
		over = true
		_judge()
		return
	for i in 2:
		var s := sides[i]
		var insp := float(corners[i].get("insp", 3))
		var med := float(corners[i].get("med", 2))
		s.stamina = clampf(s.stamina + 15.0 + 14.0 * s.s.cardio + insp * 1.3, 0.0, s.max_stamina)
		s.max_stamina = maxf(55.0, s.max_stamina - 5.0 - s.body * 0.10)
		s.head = maxf(0.0, s.head - 2.5 - med * 0.9)
		s.cut = maxf(0.0, s.cut - med * 0.12)
		s.hurt = 0.0
	_queue.append({"type": "break", "round": round_no, "dur": BREAK_SECS, "ground": ground})
	_in_break = true

## Adds up the three cards. Two of the three decide it. There are no draws: with an odd number of rounds a card can only be
## level because of a 10-8, and then that judge calls it 10-9.
func _judge() -> void:
	var won := [0, 0]
	for j in 3:
		var total := [0, 0]
		for r in _scored:
			for i in 2:
				total[i] += int(r[j][i])
		if total[0] == total[1]:
			total = [0, 0]
			for r in _scored:
				for i in 2:
					total[i] += maxi(9, int(r[j][i]))
		for i in 2:
			sides[i].cards[j] = total[i]
		won[0 if total[0] > total[1] else 1] += 1
	var w := 0 if won[0] > won[1] else 1
	_set_result(w, "Decision", ROUND_SECS)
	result["split"] = won[1 - w] > 0
	_queue.append({"type": "decision", "winner": w, "dur": 3.0})

# ------------------------------------------------------------------ standing

func _aggression(a: Fighting) -> float:
	return (0.55 + 0.5 * a.gas()) * a.mod("aggression") * (0.35 if a.hurt > 0.0 else 1.0)

func _standing_exchange() -> Dictionary:
	var a := sides[0]
	var b := sides[1]
	if rng.randf() < 0.22 + 0.16 * (1.0 - (a.gas() + b.gas()) * 0.5):
		return {"type": "circle", "dur": rng.randf_range(0.7, 1.4), "dir": -1 if rng.randf() < 0.5 else 1}
	var w0 := _aggression(a) * (0.7 + 0.6 * _striking(a)) * (1.7 if b.hurt > 0.0 else 1.0)
	var w1 := _aggression(b) * (0.7 + 0.6 * _striking(b)) * (1.7 if a.hurt > 0.0 else 1.0)
	var who := 0 if rng.randf() * (w0 + w1) < w0 else 1
	var me := sides[who]
	var him := sides[1 - who]
	var shoot: float = 0.05 + 0.24 * me.s.wrestling * me.s.wrestling
	match me.f.style:
		"wrestler": shoot += 0.13
		"grappler": shoot += 0.10
		"boxer", "kickboxer": shoot -= 0.07
	shoot += clampf(me.s.ground - him.s.ground, -0.1, 0.2) * 0.4
	if him.hurt > 0.0:
		shoot *= 0.5
	if me.gas() < 0.2:
		shoot *= 0.3
	if rng.randf() < shoot:
		return _takedown(who)
	return _strikes(who)

func _striking(a: Fighting) -> float:
	return maxf(a.s.boxing, a.s.kicking) * 0.7 + (a.s.boxing + a.s.kicking) * 0.15

func _pick_move(me: Fighting, on_ground: bool) -> String:
	var pool := {}
	var total := 0.0
	for id in Data.moves:
		var m: Dictionary = Data.moves[id]
		if bool(m.get("ground", false)) != on_ground:
			continue
		var w: float = float(m.weight) * (0.35 + 1.3 * me.s[m.stat] * me.s[m.stat] * 1.6)
		if m.stat == "kicking" and me.f.style == "kickboxer": w *= 1.7
		if m.stat == "boxing" and me.f.style in ["boxer", "brawler"]: w *= 1.5
		if float(m.cost) > 2.5 and me.gas() < 0.35: w *= 0.35
		pool[id] = w
		total += w
	var r := rng.randf() * total
	for id in pool:
		r -= pool[id]
		if r <= 0.0:
			return id
	return pool.keys()[0]

func _strikes(who: int) -> Dictionary:
	var me := sides[who]
	var him := sides[1 - who]
	var n := 1
	var chain := 0.30 + 0.35 * me.gas() + (0.25 if him.hurt > 0.0 else 0.0)
	while n < (5 if him.hurt > 0.0 else 3) and rng.randf() < chain:
		n += 1
	var seq := []
	var dur := 0.35
	for i in n:
		var id := _pick_move(me, false)
		if i == 0 and n > 1 and rng.randf() < 0.55:
			id = "jab"
		var hit := _resolve(who, id)
		seq.append(hit)
		dur += _strike_time(id)
		if hit.res in ["down", "ko"]:
			dur += 1.6
			break
	var ev := {"type": "strikes", "side": who, "seq": seq, "dur": dur}
	var last: Dictionary = seq[-1]
	if last.res == "ko":
		_finish(who, "KO", clock - dur)
	elif last.res == "down":
		_queue.append(_after_knockdown(who))
	return ev

func _strike_time(id: String) -> float:
	return float(Data.clips[id].hit) + 0.14

## One strike. Works out if it lands and what it does.
func _resolve(who: int, id: String) -> Dictionary:
	var me := sides[who]
	var him := sides[1 - who]
	var m: Dictionary = Data.moves[id]
	me.thrown += 1
	var skill: float = me.s[m.stat]
	var guard: float = (him.s.boxing * 0.6 + him.s.kicking * 0.4) if not m.get("ground", false) else him.s.ground
	var tired := 0.62 + 0.38 * me.gas()
	var acc := float(m.acc) * (0.72 + 0.62 * skill) * tired * me.mod("accuracy") * (0.5 + 0.5 * me.mod("speed"))
	acc *= _length(me.f, him.f, m)
	acc *= 1.0 - 0.42 * guard * (0.6 + 0.4 * him.gas()) * him.mod("defence")
	if him.hurt > 0.0:
		acc *= 1.42 / him.mod("composure")
	me.stamina = maxf(0.0, me.stamina - float(m.cost) * (1.35 - 0.6 * me.s.cardio))
	var roll := rng.randf()
	if roll > acc:
		var res := "block" if rng.randf() < 0.55 or m.get("ground", false) else "miss"
		if res == "block":
			him.damage_taken += float(m.dmg) * 0.08
			him.stamina = maxf(0.0, him.stamina - float(m.dmg) * 0.12)
		return {"move": id, "res": res, "heavy": false}
	me.landed += 1
	var power: float = (0.55 + 0.75 * me.s.power) * tired * me.mod("power")
	var crisp := rng.randf()
	var dmg: float = float(m.dmg) * power * (0.65 + 0.7 * crisp)
	var clean := crisp > 0.86
	if clean:
		dmg *= 1.55
	me.round_score += dmg * 1.15 + 0.6
	him.damage_taken += dmg
	var heavy: bool = dmg > 7.0 or clean and dmg > 4.5
	var res := "hit"
	match String(m.target):
		"body":
			him.body += dmg
			him.stamina = maxf(0.0, him.stamina - dmg * 0.9)
		"legs":
			him.legs += dmg
		"head":
			him.head += dmg
			if rng.randf() < float(m.get("cut", 0.05)) * (1.6 if heavy else 0.6):
				him.cut = minf(1.0, him.cut + 0.35)
			var chin: float = (24.0 + 46.0 * him.s.chin) * him.mod("chin") * (0.72 + 0.28 * him.gas()) * (1.0 - clampf(him.head / 260.0, 0.0, 0.45))
			var jolt: float = dmg * (1.0 + him.head / 62.0) * (1.35 if him.hurt > 0.0 else 1.0)
			var danger: float = jolt / chin
			if bool(m.get("ground", false)):
				if danger > 0.62 and rng.randf() < danger * 0.42:
					res = "ko"
			elif danger > 0.30:
				if rng.randf() < pow(danger, 1.7) * 0.62:
					res = "ko" if rng.randf() < clampf(danger - 0.05, 0.12, 0.8) else "down"
				elif rng.randf() < danger * 1.1:
					him.hurt = rng.randf_range(3.0, 5.5) / him.mod("composure")
					heavy = true
	if res == "down":
		him.downs += 1
		me.knockdowns += 1
		me.round_score += 16.0
		him.hurt = 5.0
		him.head += 4.0
		if him.downs >= 4:
			res = "ko"
	return {"move": id, "res": res, "heavy": heavy, "target": m.target, "cut": him.cut}

## Long arms land better from range and long legs help a kick. Up close the shorter man has the angle.
static func _length(me: Fighter, him: Fighter, m: Dictionary) -> float:
	if m.get("ground", false):
		return 1.0
	var longer := float(me.reach - him.reach) if m.stat == "boxing" else float(me.height - him.height)
	var far := clampf((float(m.range) - 0.92) / 0.18, -1.0, 1.0)      # -1 in close, 1 at range
	return 1.0 + clampf(longer * 0.014 * far, -0.10, 0.10)

func _after_knockdown(who: int) -> Dictionary:
	# Follow him down, or let him up.
	var me := sides[who]
	if rng.randf() < 0.35 + 0.5 * me.s.ground:
		return {"type": "knockdown_wait", "side": who, "dur": 2.6, "follow": false}
	return {"type": "knockdown_wait", "side": who, "dur": 2.6, "follow": false}

# ------------------------------------------------------------------ grappling

func _takedown(who: int) -> Dictionary:
	var me := sides[who]
	var him := sides[1 - who]
	me.shots += 1
	var off: float = me.s.wrestling * (0.6 + 0.4 * me.gas()) * me.mod("td_off")
	var def: float = him.s.defence * (0.6 + 0.4 * him.gas()) * him.mod("td_def") * (0.7 if him.hurt > 0.0 else 1.0)
	var ok := rng.randf() < clampf(0.40 + (off - def) * 1.25, 0.06, 0.92)
	me.stamina = maxf(0.0, me.stamina - 7.0)
	him.stamina = maxf(0.0, him.stamina - (6.0 if ok else 4.0))
	if ok:
		me.takedowns += 1
		me.round_score += 7.0
		ground = true
		top = who
		ground_time = 0.0
	else:
		him.round_score += 1.5
	return {"type": "takedown", "side": who, "ok": ok, "dur": 1.8 if ok else 1.9}

func _ground_exchange() -> Dictionary:
	var me := sides[top]
	var him := sides[1 - top]
	var esc: float = 0.10 + 0.32 * him.s.ground * him.gas() * him.mod("getup") - 0.20 * me.s.ground * me.gas()
	esc += ground_time * 0.028
	if ground_time > 2.5 and rng.randf() < clampf(esc, 0.04, 0.65):
		ground = false
		him.stamina = maxf(0.0, him.stamina - 4.0)
		return {"type": "standup", "side": 1 - top, "dur": 2.0}
	var sub: float = 0.03 + 0.24 * clampf(me.s.ground - him.s.ground * 0.72, 0.0, 1.0) + (0.05 if me.f.style == "grappler" else 0.0)
	if ground_time > 2.0 and rng.randf() < sub:
		var tap := clampf(0.22 + (me.s.ground - him.s.ground) * 1.0 + (1.0 - him.gas()) * 0.42 + hurt_level(1 - top) * 0.25, 0.04, 0.88) / him.mod("composure")
		me.stamina = maxf(0.0, me.stamina - 7.0)
		var hold: String = SUBMISSIONS[rng.randi() % SUBMISSIONS.size()]
		if rng.randf() < tap:
			_finish(top, "Submission", clock - 3.0)
			result["hold"] = hold
			return {"type": "submission", "side": top, "ok": true, "hold": hold, "dur": 3.4}
		me.round_score += 4.0
		return {"type": "submission", "side": top, "ok": false, "hold": hold, "dur": 3.3}
	if rng.randf() < 0.24 + 0.2 * (1.0 - me.gas()):
		return {"type": "hold", "side": top, "dur": rng.randf_range(0.7, 1.2)}
	var n := 1
	while n < 4 and rng.randf() < 0.42 + 0.25 * me.gas():
		n += 1
	var seq := []
	var dur := 0.2
	for i in n:
		var hit := _resolve(top, _pick_move(me, true))
		seq.append(hit)
		dur += _strike_time(hit.move)
		if hit.res == "ko":
			dur += 1.0
			_finish(top, "TKO", clock - dur)
			break
	return {"type": "ground_strikes", "side": top, "seq": seq, "dur": dur}

# ------------------------------------------------------------------ ending

func _finish(winner: int, method: String, at := -1.0) -> void:
	over = true
	_set_result(winner, method, ROUND_SECS - maxf(0.0, clock if at < 0.0 else at))

func _set_result(winner: int, method: String, used: float) -> void:
	var secs := int(clampf(used / ROUND_SECS * 300.0, 1.0, 300.0))
	var st := []
	for i in 2:
		var a := sides[i]
		st.append({"landed": a.landed, "thrown": a.thrown, "knockdowns": a.knockdowns, "takedowns": a.takedowns, "shots": a.shots,
			"control": int(a.control / ROUND_SECS * 300.0), "damage_taken": a.damage_taken, "cards": a.cards, "buffs": a.had, "hurt_level": hurt_level(i), "head": a.head, "body": a.body, "legs": a.legs})
	result = {"winner": winner, "method": method, "round": round_no, "time": "%d:%02d" % [secs / 60, secs % 60], "stats": st}
