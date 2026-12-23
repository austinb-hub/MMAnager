class_name Fight
extends Node3D
## Plays a FightSim on screen. The sim decides, this shows it: moves, camera, marks, sound.

signal finished(result: Dictionary)

const PAIR := 1.05            ## distance the wrestling moves are made for
const IMPACT_SECS := 0.15     ## how long a knockdown freezes on its picture
const APART := 1.66            ## where they stand when nobody is throwing
const RUSH := 1.18             ## how close the referee gets when he jumps in

var sim: FightSim
var fighters: Array[Fighter] = []
var arena: Arena
var actors: Array[Actor] = []
var ref: Actor
var _crew := {}                  ## corner staff who have been in the cage
var props: Node3D
var cam: Camera3D
var hud: FightHud
var speed := 1.0

var at: Array[Vector3] = [Vector3(-0.95, 0, 0), Vector3(0.95, 0, 0)]  ## where each of them stands
var angle := 0.0                 ## direction from side 0 to side 1
var _go := [{}, {}]              ## the step each of them is taking: from, to, t, dur
var _stance := {}                ## where the parts of a man in his stance are, in his own frame
var _ground := false
var _top := 0
var _shake := 0.0
var _cam_mode := "side"
var _cam_pos := Vector3(0, 1.4, 4)
var _cam_look := Vector3(0, 1.1, 0)
var _cam_fov := 40.0
var _t := 0.0
var _busy := false
var _towel := false
var _orbit := 0.0                ## how far the camera has swung round for a hold on the ground
var _orbit_to := 0.0
var _down := -1                  ## who the referee is protecting
var _ref_job := "watch"          ## watch, rush, stop, raise
var _ref_vel := Vector3.ZERO
var _sparks: Array[GPUParticles3D] = []
var _info := {}
var _held := 0.0                 ## how long the camera has been on this shot

func setup(f: Fighter, opponent: Fighter, s: FightSim, info: Dictionary) -> void:
	sim = s
	fighters = [f, opponent]
	arena = Arena.new()
	arena.title = info.get("title", false)
	arena.org = Game.org_named(info.get("org", ""))
	_info = info
	add_child(arena)
	for i in 2:
		var look: Dictionary = fighters[i].look.duplicate()
		look["shorts"] = "8f1410" if i == 0 else "0f3a86"
		var a := Actor.fighter(look)
		add_child(a)
		a.corner(Lamps.RED if i == 0 else Lamps.BLUE)
		a.plant = true
		actors.append(a)
	for b in ["head", "chest", "shin_l"]:
		_stance[b] = actors[0].stance_point(b)
	ref = Actor.referee({"skin": "b98566", "hair": "3a3230", "beard": 0.35, "style": 1, "eyes": "3a2110", "face": {"square": 0.6, "old": 0.55, "brow": 0.4}})
	add_child(ref)
	ref.plant = true
	ref.position = Vector3(0, 0, -2.3)
	props = Node3D.new()
	add_child(props)
	var stool: Node3D = preload("res://assets/models/stool.glb").instantiate()
	props.add_child(stool)
	var bucket: Node3D = preload("res://assets/models/bucket.glb").instantiate()
	bucket.position = Vector3(0.85, 0, 0.25)
	props.add_child(bucket)
	Arena.print_flat(props)
	props.visible = false
	cam = Camera3D.new()
	cam.near = 0.06
	add_child(cam)
	cam.make_current()
	for i in 4:
		_sparks.append(_make_spray())
	hud = FightHud.new()
	add_child(hud)
	hud.setup(fighters, sim, info)
	hud.towel.connect(_on_towel)
	hud.speed_changed.connect(func(v: float) -> void: speed = v)
	_place(0.0)
	_aim_camera(1000.0)
	actors[0].play("idle", 0.0)
	actors[1].play("idle", 0.0, 1.0, 0.6)
	ref.play("ref_idle", 0.0)
	Sfx.loop("crowd", -14.0)

func start() -> void:
	_run()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Sfx.stop_loop("crowd")

# ------------------------------------------------------------------ main loop

func _run() -> void:
	await _intro()
	while true:
		if _towel:
			sim.throw_towel()
			await _show_towel()
			break
		var ev := sim.next()
		if ev.type == "end":
			break
		await _show(ev)
		if ev.type in ["strikes", "ground_strikes"] and ev.seq[-1].res == "ko":
			await _show_stoppage(ev.side)
			break
		if ev.type == "submission" and ev.ok:
			await _show_tap(ev.side)
			break
		_marks()
	await wait(1.6)
	finished.emit(sim.result)

func wait(t: float) -> void:
	if t > 0.0:
		await get_tree().create_timer(t / speed, false).timeout

func _intro() -> void:
	_cam_mode = "intro"
	at = [Vector3(-1.5, 0, 0), Vector3(1.5, 0, 0)]
	arena.set_excitement(0.8)
	Sfx.play("roar", -8.0)
	var men: Array[Actor] = [actors[0], actors[1], ref]
	for m in men:
		m.visible = false            # they are on the tale of the tape
	await hud.tale(fighters, _info)
	for m in men:
		m.visible = true
	_cut("side")

func _show(ev: Dictionary) -> void:
	_pick_shot()
	match String(ev.type):
		"round_start":
			_stand_them_up()
			hud.round_label(ev.round)
			hud.announcer.call_out("round_start")
			_ref_job = "watch"
			ref.play("ref_go", 0.25)
			await wait(0.6)
			Sfx.play("bell", -6.0)
			_close_to(APART + 0.1, 0.8)
			await wait(maxf(0.0, float(ev.dur) - 0.6))
			_idle(0.2)
		"circle":
			await _circle(ev)
		"strikes":
			await _strikes(ev)
		"takedown":
			await _takedown(ev)
		"ground_strikes":
			await _ground_strikes(ev)
		"hold":
			await wait(ev.dur)
		"standup":
			_orbit_to = 0.0          # back round to the side where your man is on the left, like his name
			_orbit = 0.0
			_cut("side")
			actors[_top].play("standup_top", 0.15)
			actors[1 - _top].play("standup_bottom", 0.15)
			hud.announcer.call_out("standup", fighters[ev.side].last_name)
			await wait(1.75)
			_ground = false
			_step(_top, _off(1 - _top, APART), 0.35)
			await wait(0.3)
			_idle(0.2)
		"submission":
			await _submission(ev)
		"knockdown_wait":
			var up := "get_up_body" if actors[1 - ev.side].current == "ko_body" else "get_up"
			_step(ev.side, _off(1 - ev.side, APART + 0.25), 0.5)
			await wait(0.35)
			_idle(0.2, ev.side)
			actors[1 - ev.side].play(up, 0.15, 1.12)
			hud.announcer.call_out("getup", fighters[ev.side].last_name, fighters[1 - ev.side].last_name)
			await wait(actors[1 - ev.side].length(up) / 1.12)
			_down = -1
			_idle(0.2)
			_cut("close")
		"buff":
			if ev.side == 0:         # the other man's are his secret until the results
				hud.buff(ev.buff)
		"round_end":
			Sfx.play("bell", -4.0)
			hud.announcer.call_out("round_end")
			arena.set_excitement(0.6)
			await wait(1.8)
		"break":
			await _break(ev)
		"decision":
			await _decision(ev)

func _idle(blend := 0.2, only := -1) -> void:
	for i in 2:
		if only >= 0 and i != only:
			continue
		var s := sim.sides[i]
		var clip := "idle"
		if s.hurt > 0.0: clip = "idle_hurt"
		elif s.stamina < 38.0: clip = "idle_tired"
		if actors[i].current != clip:
			actors[i].play(clip, blend, randf_range(0.92, 1.08))

# ------------------------------------------------------------------ striking

## Circling: each of them takes small steps around the other, one leads and one gives ground.
func _circle(ev: Dictionary) -> void:
	var left := float(ev.dur)
	var turn := float(ev.dir)
	while left > 0.05:
		var t := minf(left, randf_range(0.55, 0.8))
		var m := (at[0] + at[1]) * 0.5
		var d := (at[1] - at[0]).normalized().rotated(Vector3.UP, turn * randf_range(0.16, 0.30))
		var g := clampf(at[0].distance_to(at[1]) + randf_range(-0.22, 0.22), APART - 0.12, APART + 0.28)
		m = (m * 0.9 + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))).limit_length(1.5)
		var lead := randi() % 2
		var late := randf_range(0.0, 0.12)
		_step(lead, m + d * g * (-0.5 if lead == 0 else 0.5), t)
		_later(late, func() -> void: _step(1 - lead, m + d * g * (0.5 if lead == 0 else -0.5), t - late))
		await wait(t)
		left -= t
	_idle(0.18)

func _strikes(ev: Dictionary) -> void:
	var s: int = ev.side
	var me := actors[s]
	var him := actors[1 - s]
	for i in ev.seq.size():
		var hit: Dictionary = ev.seq[i]
		var m: Dictionary = Data.moves[hit.move]
		var land := me.hit_time(hit.move)
		var far := at[s].distance_to(at[1 - s]) - float(m.range)
		if i == 0 and far > 0.16:
			# close the distance first, on his feet
			var t := clampf(far / 2.6, 0.14, 0.30)
			_step(s, _off(1 - s, float(m.range) + 0.06), t)
			await wait(t * 0.8)
			far = 0.06
		var after_kick: bool = i > 0 and _is_kick(ev.seq[i - 1].move)
		me.play(hit.move, 0.24 if after_kick else 0.09)
		_step(s, _off(1 - s, float(m.range)), land * 0.85, false)
		var kind := _answer(s, hit, m, land)
		if kind == "":
			me.aim(hit.move, Vector3.ZERO)
		_aiming = [s, hit.move, m] if kind != "miss" else []
		_later(land - 0.10, func() -> void: Sfx.play("whoosh", -16.0, randf_range(0.9, 1.2)))
		await wait(land)
		_aiming = []
		_impact(s, hit, m)
		if hit.res in ["down", "ko"]:
			await _impact_frame(him.bone_position({"head": "head", "body": "chest", "legs": "shin_l"}[m.target]))
			await _drop(1 - s, hit, m)
			return
		var rest := me.length(hit.move) - land
		await wait(rest * 0.62 if i == ev.seq.size() - 1 else (rest * 0.5 if _is_kick(hit.move) else 0.15))
	_step(s, _off(1 - s, APART + randf_range(-0.05, 0.12)), 0.36)
	await wait(0.16)
	if him.current != "idle":
		await wait(maxf(0.0, minf(0.3, him.length(him.current) - him.at_time() - 0.1)))
	_idle(0.22, 1 - s)
	await wait(0.12)
	_idle(0.2)

var _aiming := []

func _is_kick(move: String) -> bool:
	return String(Data.clips[move].get("limb", "")).begins_with("foot") or move == "knee"

## What the other man does about a strike that is on its way.
func _answer(s: int, hit: Dictionary, m: Dictionary, land: float) -> String:
	var o := 1 - s
	var him := actors[o]
	if hit.res == "miss":
		var how: String = m.evade[randi() % m.evade.size()]
		if how == "back":
			var away := _off(s, float(m.range) + 0.45)
			_later(land - 0.20, func() -> void: _step(o, away, 0.24))
		else:
			_later(land - 0.21, func() -> void: him.play(how, 0.07, 1.15))
		return "miss"
	if hit.res == "block":
		var how: String = {"legs": "check", "body": "block_body", "head": "block"}[m.target]
		_later(land - 0.17, func() -> void: him.play(how, 0.07))
		return "block"
	return "hit"

func _impact(side: int, hit: Dictionary, m: Dictionary) -> void:
	var o := 1 - side
	var him := actors[o]
	var where := him.bone_position({"head": "head", "body": "chest", "legs": "shin_l"}[m.target])
	var dir := (at[o] - at[side]).normalized()
	match String(hit.res):
		"miss":
			return
		"block":
			Sfx.play("block", -8.0, randf_range(0.9, 1.1))
			_shake = maxf(_shake, 0.12)
			_step(o, at[o] + dir * float(m.push) * 0.45, 0.2, false)
			return
	if hit.res == "hit":
		var big := 1.0 if hit.heavy else 0.8
		him.play(m.react, 0.07, 1.0 if hit.heavy else 1.12)
		if m.target == "head":
			him.layer.jolt(dir + Vector3(0, 0.1, 0), 0.7 if hit.heavy else 0.3)
		_step(o, at[o] + dir * float(m.push) * big, 0.30, false)
	if m.target == "head":
		Sfx.hit(hit.heavy or hit.res != "hit")
	else:
		Sfx.play("body", -3.0 if hit.heavy else -7.0, randf_range(0.9, 1.1))
	_spray(where, dir, hit.heavy or hit.res != "hit", sim.sides[o].cut > 0.2)
	_shake = maxf(_shake, 0.75 if hit.heavy else 0.3)
	if hit.heavy:
		arena.set_excitement(0.65)
		Sfx.play("ooh", -11.0, randf_range(0.95, 1.05))
		if hit.res == "hit":
			hud.announcer.call_out("hurt" if sim.sides[o].hurt > 0.0 else "heavy", fighters[side].last_name, fighters[o].last_name, m.name)
		if hit.res == "hit":      # a knockdown gets the impact frame instead
			_hit_stop(0.05)
	_marks()

func _drop(side: int, hit: Dictionary, m: Dictionary) -> void:
	var a := actors[side]
	var clip := String(m.fall)
	if hit.res == "down" and clip != "ko_body":
		clip = "ko_flash"
	_down = side
	if hit.res == "ko":
		_ref_job = "rush"
	a.play(clip, 0.05)
	arena.set_excitement(1.0)
	Sfx.play("roar", -3.0)
	if hit.res == "down":
		hud.announcer.call_out("knockdown", fighters[1 - side].last_name, fighters[side].last_name)
	_slow(0.32, 0.75)
	_cut("drop")                   # the printed picture of the blow hides the cut
	_later(0.62, func() -> void:
		Sfx.play("slam", -4.0)
		_shake = maxf(_shake, 0.6))
	_later(0.35, func() -> void: _step(1 - side, _off(side, APART + 0.15), 0.6))
	await wait(1.35)
	_idle(0.25, 1 - side)

# ------------------------------------------------------------------ grappling

func _takedown(ev: Dictionary) -> void:
	var s: int = ev.side
	var me := actors[s]
	var him := actors[1 - s]
	_step(s, _off(1 - s, PAIR), 0.2)
	await wait(0.2)
	at[s] = _off(1 - s, PAIR)
	_go[0] = {}
	_go[1] = {}
	if ev.ok:
		me.play("takedown_att", 0.12)
		him.play("takedown_def", 0.12)
		_later(0.75, func() -> void:
			_ground = true
			_top = s)
		await wait(me.hit_time("takedown_att"))
		Sfx.play("slam", -2.0)
		_shake = maxf(_shake, 0.7)
		arena.set_excitement(0.6)
		hud.announcer.call_out("takedown", fighters[s].last_name, fighters[1 - s].last_name)
		await wait(me.length("takedown_att") - me.hit_time("takedown_att") - 0.02)
		me.play("mount_top_idle", 0.12)
		him.play("mount_bottom_idle", 0.12)
		_cut("ground")
	else:
		me.play("sprawl_att", 0.12)
		him.play("sprawl_def", 0.12)
		hud.announcer.call_out("stuffed", fighters[s].last_name, fighters[1 - s].last_name)
		await wait(me.length("sprawl_att") - 0.08)
		_step(s, _off(1 - s, APART), 0.4)
		await wait(0.25)
		_idle(0.2)

func _ground_strikes(ev: Dictionary) -> void:
	var me := actors[ev.side]
	var him := actors[1 - ev.side]
	for hit in ev.seq:
		me.play(hit.move, 0.08)
		if hit.res == "block":
			_later(me.hit_time(hit.move) - 0.18, func() -> void: him.play("mount_bottom_cover", 0.08))
		await wait(me.hit_time(hit.move))
		if hit.res == "block":
			Sfx.play("block", -8.0)
		elif hit.res != "miss":
			him.play("mount_bottom_out" if hit.res == "ko" else ("mount_bottom_hit_l" if hit.move == "mount_punch_l" else "mount_bottom_hit"), 0.05)
			Sfx.hit(hit.heavy)
			_spray(him.bone_position("head"), Vector3.UP * 0.4, hit.heavy, sim.sides[1 - ev.side].cut > 0.2)
			_shake = maxf(_shake, 0.55 if hit.heavy else 0.25)
			if hit.heavy:
				hud.announcer.call_out("ground_heavy", fighters[ev.side].last_name, fighters[1 - ev.side].last_name)
				arena.set_excitement(0.5)
		_marks()
		if hit.res == "ko":
			await _impact_frame(him.bone_position("head"))
			arena.set_excitement(1.0)
			Sfx.play("roar", -3.0)
			_slow(0.4, 0.5)
			_down = 1 - ev.side
			_ref_job = "rush"
			await wait(0.6)
			return
		await wait(0.16)
	await wait(0.22)
	me.play("mount_top_idle", 0.2)
	him.play("mount_bottom_idle", 0.2)

func _submission(ev: Dictionary) -> void:
	var s: int = ev.side
	var me := actors[s]
	var him := actors[1 - s]
	var hold: String = ev.get("hold", "rnc")
	var end := "" if ev.ok else "_esc"
	me.play(hold + "_top" + end, 0.15)
	him.play(hold + "_bottom" + end, 0.15)
	arena.set_excitement(0.8)
	_cam_mode = "tight"
	_orbit_to = 0.0 if s == 0 else PI
	if ev.ok:
		await wait(1.75)
		hud.announcer.call_out(hold, fighters[s].last_name, fighters[1 - s].last_name)
		_ref_job = "low"
		await wait(me.hit_time(hold + "_top") - 1.75)
		for i in 3:
			_later(0.2 * i, func() -> void: Sfx.play("block", -10.0, 0.8))
		_down = 1 - s
		_ref_job = "rush"
		await wait(0.55)
		return
	_later(0.9, func() -> void: hud.announcer.call_out(hold, fighters[s].last_name, fighters[1 - s].last_name))
	await wait(2.1)
	hud.announcer.call_out("escape", fighters[s].last_name, fighters[1 - s].last_name)
	await wait(me.length(hold + "_top_esc") - 2.1)
	me.play("mount_top_idle", 0.15)
	him.play("mount_bottom_idle", 0.15)
	_cam_mode = "ground"

# ------------------------------------------------------------------ endings and breaks

## The winner gets off the man he has beaten and walks away from him.
func _rise(winner: int, clip: String) -> void:
	var a := actors[winner]
	a.play(clip, 0.2)
	await wait(a.length(clip))
	var r: Array = Data.clips[clip].root
	var f := Vector3(sin(a.rotation.y), 0, cos(a.rotation.y))
	var right := f.cross(Vector3.UP)
	a.set_meta("free", true)
	at[winner] = a.position + (f * float(r[0]) + right * float(r[1])) * a.scale.x
	a.position = at[winner]
	_ground = false

func _show_stoppage(winner: int) -> void:
	hud.stop_clock()
	_cam_mode = "drop"
	await wait(0.7)
	hud.announcer.call_out(String(sim.result.method).to_lower(), fighters[winner].last_name, fighters[1 - winner].last_name)
	if _ground:
		await _rise(winner, "mount_up")
	else:
		await wait(0.5)
	_celebrate(winner)
	await wait(2.8)

func _show_tap(winner: int) -> void:
	hud.stop_clock()
	Sfx.play("roar", -3.0)
	arena.set_excitement(1.0)
	hud.announcer.call_out("tap", fighters[winner].last_name, fighters[1 - winner].last_name)
	await wait(0.7)
	_cam_mode = "drop"
	await _rise(winner, String(sim.result.get("hold", "rnc")) + "_up")
	_celebrate(winner)
	await wait(2.4)

func _show_towel() -> void:
	hud.stop_clock()
	Sfx.play("bell", -4.0)
	hud.announcer.call_out("towel", fighters[1].last_name, fighters[0].last_name)
	_down = 0
	_ref_job = "rush"
	if _ground and _top == 1:
		await _rise(1, "mount_up")
	elif not _ground:
		actors[0].play("dejected", 0.4)
		await wait(1.5)
	_celebrate(1)
	await wait(1.6)

## He reads the three cards the way they do it for real: just the numbers, then how, and the name last.
func _decision(ev: Dictionary) -> void:
	hud.stop_clock()
	_stand_them_up()
	_line_up()
	_cut("front")
	hud.announcer.call_out("judges")
	await wait(2.7)
	var w: int = ev.winner
	var mine: Array = sim.sides[0].cards
	var his: Array = sim.sides[1].cards
	for j in 3:
		hud.announcer.say("%s%d–%d%s" % ["and " if j == 2 else "", maxi(mine[j], his[j]), mini(mine[j], his[j]), "" if j == 2 else ","], 1.35 / speed)
		await wait(1.35)
	hud.announcer.say_in_two("Winner by %s decision: " % ("split" if sim.result.get("split", false) else "unanimous"), fighters[w].last_name + "!", 1.5 / speed, 3.0 / speed)
	await wait(1.5)
	hud.bar.finish("DECISION", 1 - w)
	ref.play("ref_raise" if w == 0 else "ref_raise_l", 0.3)
	actors[w].play("raised_r" if w == 1 else "raised", 0.3)
	Sfx.play("roar", -4.0)
	arena.set_excitement(1.0)
	actors[1 - w].play("dejected", 0.5)
	await wait(3.0)

## Everyone faces the cameras for the verdict, the referee between them.
func _line_up() -> void:
	_ref_job = "line"
	_down = -1
	ref.layer.look = Vector3.INF
	var side := angle - PI / 2.0
	var out := Vector3(cos(side), 0, -sin(side))
	var right := Vector3.UP.cross(out)
	var c := ((at[0] + at[1]) * 0.5).limit_length(1.0)
	for i in 2:
		var a := actors[i]
		a.set_meta("free", true)
		at[i] = c + right * (-0.62 if i == 0 else 0.62)
		a.play("stand", 0.4)
		var tw := create_tween().set_parallel().set_speed_scale(speed)
		tw.tween_property(a, "position", at[i], 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(a, "rotation:y", a.rotation.y + angle_difference(a.rotation.y, atan2(out.x, out.z)), 0.8).set_trans(Tween.TRANS_SINE)
	ref.play("stand", 0.4)
	var tw := create_tween().set_parallel().set_speed_scale(speed)
	tw.tween_property(ref, "position", c - out * 0.10, 1.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ref, "rotation:y", ref.rotation.y + angle_difference(ref.rotation.y, atan2(out.x, out.z)), 0.8).set_trans(Tween.TRANS_SINE)

## He walks off with his arms up, then turns to the crowd.
func _celebrate(who: int) -> void:
	arena.set_excitement(1.0)
	var a := actors[who]
	a.set_meta("free", true)
	a.play("win_walk", 0.4)
	# to whichever spot near him is clearest of the man on the floor, with room for the camera in front of it
	var fallen := actors[1 - who].bone_position("chest") * Vector3(1, 0, 1)
	var to := a.position
	var best := -INF
	for k in 12:
		var p := (a.position + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0) * 1.5).limit_length(2.0)
		var clear := minf(p.distance_to(fallen), 2.0) + 0.6 * minf(p.distance_to(a.position), 1.5)
		if clear > best:
			best = clear
			to = p
	var d := to - a.position
	# the camera waits by the fence where he is going, and he comes to it
	var in_front := d.normalized().rotated(Vector3.UP, 0.38)
	var b := to.dot(in_front)
	_cam_pos = to + in_front * minf(3.2, -b + sqrt(b * b + 4.2 * 4.2 - to.length_squared())) + Vector3.UP * 1.25
	_cut("winner%d" % who)
	var secs := d.length() / 1.35
	var tw := create_tween().set_parallel().set_speed_scale(speed)
	tw.tween_property(a, "rotation:y", a.rotation.y + angle_difference(a.rotation.y, atan2(d.x, d.z)), 0.35)
	tw.tween_property(a, "position", to, secs)
	await wait(secs)
	if is_instance_valid(a) and a.current == "win_walk":
		a.play("celebrate", 0.3)

func _break(ev: Dictionary) -> void:
	await hud.fade(true, 0.25)
	_stand_them_up()
	var c := Vector3(-3.35, 0, 1.55)
	var to_mid := (Vector3.ZERO - c).normalized()
	props.visible = true
	props.position = c
	props.rotation.y = atan2(to_mid.x, to_mid.z)
	actors[0].set_meta("free", true)
	actors[0].position = c
	actors[0].rotation.y = props.rotation.y
	actors[0].play("sit", 0.0)
	var who := _speaker()
	var man := _corner_man(who)
	man.visible = true
	man.position = c + to_mid * 0.98 + to_mid.cross(Vector3.UP) * 0.10
	man.face(c)
	man.play("kneel_treat" if sim.sides[0].cut > 0.2 or sim.sides[0].head > 22.0 else "kneel_talk", 0.0)
	var far := -c
	actors[1].set_meta("free", true)
	actors[1].position = far
	actors[1].rotation.y = atan2(-far.x, -far.z)
	actors[1].play("stand", 0.0)
	ref.visible = false
	_cam_mode = "corner"
	_cam_pos = c + to_mid * 1.9 + to_mid.cross(Vector3.UP) * 1.65 + Vector3.UP * 1.35
	_cam_look = c + to_mid * 0.35 + Vector3.UP * 0.92
	_marks()
	_aim_camera(1000.0)
	await get_tree().process_frame
	hud.corner_talk(sim, cam.unproject_position(man.bone_position("head") + cam.global_basis.x * 0.15))
	await hud.fade(false, 0.25)
	var left := float(ev.dur) - 0.9
	while left > 0.0 and not _towel:
		await wait(0.25)
		left -= 0.25
	await hud.fade(true, 0.2)
	for a in actors:
		a.remove_meta("free")
	man.visible = false
	props.visible = false
	ref.visible = true
	at = [Vector3(-1.3, 0, 0), Vector3(1.3, 0, 0)]
	ref.position = Vector3(0, 0, -2.3)
	ref.layer.replant()
	ref.play("ref_idle", 0.0)
	_ref_vel = Vector3.ZERO
	_cam_mode = "side"
	_place(0.0)
	_cut("side")
	_idle(0.0)
	hud.corner_done()
	hud.fade(false, 0.25)

## The cutman if he's bleeding, otherwise the first man in the corner.
func _speaker() -> String:
	if Game.corner.is_empty():
		return ""
	if sim.sides[0].cut > 0.2:
		for id in Game.corner:
			if int(Data.staff[id].med) >= 4:
				return id
	return Game.corner[0]

func _corner_man(id: String) -> Actor:
	if not _crew.has(id):
		_crew[id] = Actor.crew(Data.staff[id].look if id != "" else {}, Color("a3231a"), Color("22242a"))
		add_child(_crew[id])
		_crew[id].corner(Lamps.RED)
	return _crew[id]

func _stand_them_up() -> void:
	_ground = false
	_down = -1
	_orbit_to = 0.0
	for a in actors:
		a.remove_meta("free")
	_idle(0.3)

func _on_towel() -> void:
	_towel = true

# ------------------------------------------------------------------ motion, camera, effects

## A spot `g` metres from side `o`, on the line to the other man.
func _off(o: int, g: float) -> Vector3:
	var d := (at[1 - o] - at[o]) * Vector3(1, 0, 1)
	return at[o] + (d.normalized() if d.length() > 0.01 else Vector3.RIGHT) * g

func _close_to(g: float, t: float) -> void:
	var m := ((at[0] + at[1]) * 0.5).limit_length(1.4)
	var d := (at[1] - at[0]).normalized()
	_step(0, m - d * g * 0.5, t)
	_step(1, m + d * g * 0.5, t)

## Moves one of them, on his own feet when `walk` is on: the footwork is picked by direction and timed to the distance.
func _step(i: int, to: Vector3, t: float, walk := true) -> void:
	to = to.limit_length(3.35)
	var d := (to - at[i]) * Vector3(1, 0, 1)
	_go[i] = {"from": at[i], "to": to, "t": 0.0, "dur": maxf(t, 0.05)}
	if not walk or d.length() < 0.07:
		return
	var f := (at[1 - i] - at[i]).normalized()
	var ahead := d.dot(f)
	var right := d.dot(f.cross(Vector3.UP))
	var quick := d.length() / t > 1.15
	var clip := ("dash_fwd" if quick else "step_fwd") if ahead > 0.0 else ("dash_back" if quick else "step_back")
	if absf(right) > absf(ahead) * 1.2:
		clip = "step_right" if right > 0.0 else "step_left"
	var r: Array = Data.clips[clip].root
	var stride := Vector2(r[0], r[1]).length()
	var pace := clampf(d.length() / stride * actors[i].length(clip) / t, 0.75, 1.9)
	if actors[i].current != clip:
		actors[i].play(clip, 0.12, pace)

func _later(t: float, what: Callable) -> void:
	get_tree().create_timer(maxf(0.01, t / speed), false).timeout.connect(what)

func _slow(rate: float, secs: float) -> void:
	Engine.time_scale = rate
	get_tree().create_timer(secs, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)

func _hit_stop(secs: float) -> void:
	if Engine.time_scale == 1.0:
		_slow(0.08, secs)

## A knockdown stops on one printed picture before the fall. Held in real time, at any fight speed.
func _impact_frame(where: Vector3) -> void:
	var fov := cam.fov
	var shake := _shake
	_shake = 0.0
	cam.fov = fov * 0.8
	ref.visible = false
	hud.visible = false
	arena.impact(cam.unproject_position(where) / get_viewport().get_visible_rect().size)
	Engine.time_scale = 0.0
	await get_tree().create_timer(IMPACT_SECS, true, false, true).timeout
	Engine.time_scale = 1.0
	arena.impact_off()
	hud.visible = true
	ref.visible = true
	cam.fov = fov
	_shake = shake

func _place(delta: float) -> void:
	for i in 2:
		var g: Dictionary = _go[i]
		if not g.is_empty():
			g.t = minf(1.0, g.t + delta * speed / float(g.dur))
			at[i] = (g.from as Vector3).lerp(g.to, 1.0 - pow(1.0 - float(g.t), 1.7))
			if g.t >= 1.0:
				_go[i] = {}
	var d := (at[1] - at[0]) * Vector3(1, 0, 1)
	d = d.normalized() if d.length() > 0.02 else Vector3.RIGHT
	angle = atan2(-d.z, d.x)
	for i in 2:
		var a := actors[i]
		if a.has_meta("free"):
			continue
		a.position = at[i]
		var want := atan2(d.x, d.z) if i == 0 else atan2(-d.x, -d.z)
		a.rotation.y = lerp_angle(a.rotation.y, want, 1.0 if delta <= 0.0 or not a.layer.feet else 1.0 - exp(-delta * 14.0))

func _process(delta: float) -> void:
	if sim == null:
		return
	_t += delta
	for a in actors:
		a.anim.speed_scale = speed
	ref.anim.speed_scale = speed
	_place(delta)
	_aim_strike()
	_move_ref(delta)
	_aim_camera(delta)
	for i in 2:
		actors[i].gaze.target = actors[1 - i].bone_position("head")

## Keeps a strike on the man it is thrown at, wherever he is now.
func _aim_strike() -> void:
	if _aiming.is_empty():
		return
	var s: int = _aiming[0]
	var m: Dictionary = _aiming[2]
	var bone: String = {"head": "head", "body": "chest", "legs": "shin_l"}[m.target]
	var me := actors[s]
	var p: Vector3 = _stance[bone]
	var f := (at[1 - s] - at[s]).normalized()
	# where the clip expects that part of him: a man in his stance, `range` away, facing back
	var back := Basis(Vector3.UP, atan2(-f.x, -f.z))
	var there := at[s] + f * float(m.range) + back * p
	var now := actors[1 - s].bone_position(bone)
	var d := now - there
	me.aim(_aiming[1], d.limit_length(0.24))

func _focus() -> Vector3:
	if _ground:
		return at[_top] + (at[1 - _top] - at[_top]).normalized() * 1.5
	var m := (at[0] + at[1]) * 0.5
	if _down >= 0:
		m = m.lerp(actors[_down].bone_position("chest") * Vector3(1, 0, 1), 0.55)
	return m

## The referee walks where he has to be, faces the fight, bends down when it is on the floor and jumps in when it is over.
func _move_ref(delta: float) -> void:
	if not ref.visible or _ref_job in ["line"]:
		return
	var f := _focus()
	var side := angle + PI / 2.0 + 0.5 * sin(_t * 0.23) + _orbit
	var out := Vector3(cos(side), 0, -sin(side))
	var want := f + out * (2.05 if _ground else 2.15)
	var eyes := f + Vector3.UP * (0.4 if _ground else 1.25)
	var top := 1.5
	if _ref_job in ["rush", "stop"] and _down >= 0:
		var body := actors[_down].bone_position("chest") * Vector3(1, 0, 1)
		want = body + (ref.position - body).normalized() * (0.95 if not _ground else RUSH)
		eyes = body + Vector3.UP * 0.3
		top = 3.6
	elif _ref_job == "low":
		want = f + out * 1.75
		eyes = f + Vector3.UP * 0.25
	want = want.limit_length(3.7)
	ref.layer.look = eyes
	if _ref_job == "stop":
		return
	var d := (want - ref.position) * Vector3(1, 0, 1)
	var moving := ref.current in ["ref_walk", "ref_back", "ref_run"]
	var goal := Vector3.ZERO
	if d.length() > (0.12 if moving else 0.42):
		goal = d.normalized() * minf(top, d.length() * 2.2 + 0.25)
	elif _ref_job == "rush":
		_ref_job = "stop"
		_ref_vel = Vector3.ZERO
		ref.play("ref_stop", 0.15)
		_face_ref(eyes, 1.0)
		return
	_ref_vel = _ref_vel.move_toward(goal, delta * (9.0 if _ref_job == "rush" else 3.0))
	ref.position += _ref_vel * delta * speed
	var fight := (eyes - ref.position) * Vector3(1, 0, 1)
	var v := _ref_vel.length()
	if v < 0.22:
		var rest := "ref_low" if _ground else "ref_idle"
		if ref.current != rest and not (ref.current == "ref_go" and ref.at_time() < ref.length("ref_go") - 0.05):
			ref.play(rest, 0.4)
		_face_ref(eyes, 1.0 - exp(-delta * 5.0))
		return
	# backing away from them he walks backwards, otherwise he walks the way he is going with his eyes on them
	var back := _ref_vel.normalized().dot(fight.normalized()) < -0.45
	var clip := "ref_back" if back else ("ref_run" if v > 2.3 else "ref_walk")
	if ref.current != clip:
		ref.play(clip, 0.25)
	var r: Array = Data.clips[clip].root
	ref.anim.speed_scale = speed * clampf(v / (absf(float(r[0])) / ref.length(clip)), 0.55, 1.6)
	_face_ref(ref.position + _ref_vel * (-1.0 if back else 1.0), 1.0 - exp(-delta * 6.0))

func _face_ref(p: Vector3, k: float) -> void:
	var d := p - ref.position
	ref.rotation.y = lerp_angle(ref.rotation.y, atan2(d.x, d.z), k)

## Goes straight to another camera, the way a broadcast does.
func _cut(mode: String) -> void:
	_cam_mode = mode
	_held = 0.0
	_aim_camera(1000.0)

## Between exchanges only, so no strike is ever cut in half: the high camera, or the low one inside when somebody is hurt.
func _pick_shot() -> void:
	if _ground or not _cam_mode in ["side", "close"] or _held < 2.2:
		return
	var want := "close" if sim.sides[0].hurt > 0.0 or sim.sides[1].hurt > 0.0 else "side"
	if want != _cam_mode:
		_cut(want)

func _aim_camera(delta: float) -> void:
	_held += minf(delta, 0.1)
	var f := _focus()
	_orbit = lerpf(_orbit, _orbit_to, 1.0 - exp(-delta * 1.5))
	var side := angle - PI / 2.0 + 0.20 * sin(_t * 0.17) + _orbit
	var out := Vector3(cos(side), 0, -sin(side))
	var pos := _cam_pos
	var look := _cam_look
	var fov := 38.0
	var rate := 3.2
	match _cam_mode:
		"side":
			# the main camera: outside the cage, up over the fence
			pos = out * 5.7 + f * 0.35 + Vector3.UP * 2.75
			look = f + Vector3.UP * (0.42 if _ground else 0.90)
			var wide := maxf(2.66, at[0].distance_to(at[1]) * 1.05)
			fov = rad_to_deg(2.0 * atan(wide * 0.5 / pos.distance_to(look)))
			rate = 1.8
		"close":
			pos = f + out * (2.75 + at[0].distance_to(at[1]) * 0.45) + Vector3.UP * 1.34
			look = f + Vector3.UP * 0.86
			fov = 40.0
		"ground":
			pos = f + out * 2.6 + Vector3.UP * 1.2
			look = f + Vector3.UP * 0.34
			fov = 41.0
		"tight":
			pos = f + out.rotated(Vector3.UP, 0.25) * 2.45 + Vector3.UP * 1.22
			look = f + Vector3.UP * 0.40
			fov = 37.0
			rate = 2.2
		"drop":
			pos = f + out.rotated(Vector3.UP, 0.30) * 3.3 + Vector3.UP * 0.85
			look = f + Vector3.UP * 0.72
			fov = 45.0
			rate = 2.6
		"front":
			pos = f + out * 3.1 + Vector3.UP * 1.25
			look = f + Vector3.UP * 1.19
			fov = 38.0
		"intro":
			var a := _t * 0.35 + 0.7
			pos = Vector3(cos(a), 0, sin(a)) * 4.0 + Vector3.UP * 2.1
			look = Vector3.UP * 1.0
			fov = 48.0
			rate = 8.0
		"winner0", "winner1":
			var a := actors[int(_cam_mode.right(1))]
			pos = _cam_pos
			look = a.position + Vector3.UP * 1.14
			fov = clampf(rad_to_deg(2.0 * atan(1.34 / maxf(pos.distance_to(look), 0.1))), 34.0, 64.0)
			rate = 2.4
		"corner":
			look += Vector3(sin(_t * 0.5) * 0.02, 0, 0)
			rate = 60.0
			fov = 42.0
	if _cam_mode != "side":
		var flat := Vector2(pos.x, pos.z).limit_length(4.25)
		pos = Vector3(flat.x, pos.y, flat.y)
	var k := 1.0 - exp(-delta * rate)
	cam.position = cam.position.lerp(pos, k)
	if _cam_mode != "corner":
		# it goes around people, not through them
		for a: Node3D in [actors[0], actors[1], ref]:
			var away := (cam.position - a.global_position) * Vector3(1, 0, 1)
			if a.visible and away.length() < 1.45 and cam.position.y < 2.2:
				cam.position += away.normalized() * (1.45 - away.length()) * (1.0 - exp(-delta * 12.0))
	_smooth_look = _smooth_look.lerp(look, 1.0 - exp(-delta * rate * 1.5))
	_shake = maxf(0.0, _shake - delta * 2.6)
	var j := _shake * _shake * 0.05
	var n := Vector3(sin(_t * 1.1) * 0.012, sin(_t * 1.7 + 1.0) * 0.010, 0.0)
	cam.look_at(_smooth_look + n + Vector3(randf_range(-j, j), randf_range(-j, j), randf_range(-j, j)))
	cam.fov = lerpf(cam.fov, fov, k)

var _smooth_look := Vector3(0, 1.1, 0)

func _marks() -> void:
	for i in 2:
		var s := sim.sides[i]
		var used := clampf(1.0 - s.stamina / 100.0, 0.0, 1.0)
		var worked := clampf((sim.round_no - 1) * 0.28 + (1.0 - sim.clock / FightSim.ROUND_SECS) * 0.28, 0.0, 0.7)
		actors[i].set_marks(0.15 + worked + used * 0.35, clampf((s.head - 8.0) / 42.0, 0.0, 1.0), s.cut, clampf(s.body / 32.0, 0.0, 1.0), clampf(s.legs / 24.0, 0.0, 1.0))

func _make_spray() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 1.0
	p.lifetime = 0.55
	p.amount = 26
	var m := ParticleProcessMaterial.new()
	m.spread = 38.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 3.6
	m.gravity = Vector3(0, -6.5, 0)
	m.scale_min = 0.4
	m.scale_max = 1.3
	p.process_material = m
	m.particle_flag_align_y = true
	var q := SphereMesh.new()      # long drops, pointing the way they fly
	q.radius = 0.006
	q.height = 0.045
	q.radial_segments = 6
	q.rings = 3
	var mat := Crowd.flat()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # drawn after the ink lines, or they would swallow it
	mat.render_priority = 11
	q.material = mat
	p.draw_pass_1 = q
	add_child(p)
	return p

func _spray(at: Vector3, dir: Vector3, heavy: bool, blood: bool) -> void:
	var p: GPUParticles3D = _sparks.pop_front()
	_sparks.append(p)
	p.position = at
	(p.process_material as ParticleProcessMaterial).direction = (dir + Vector3.UP * 0.5).normalized()
	p.amount_ratio = 1.0 if heavy else 0.4
	((p.draw_pass_1 as SphereMesh).material as StandardMaterial3D).albedo_color = Color("c4120f") if blood else Crowd.PAPER
	p.restart()
