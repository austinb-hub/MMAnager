class_name Fight
extends Node3D
## Plays a FightSim on screen. The sim decides, this shows it: moves, camera, marks, sound.

signal finished(result: Dictionary)

const PAIR := 1.05            ## distance the wrestling moves are made for
const APART := 1.42
const IMPACT_SECS := 0.15     ## how long a knockdown freezes on its picture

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

var mid := Vector3.ZERO          ## point between them
var angle := 0.0                 ## direction from side 0 to side 1
var gap := 1.9
var _mid_to := Vector3.ZERO
var _angle_to := 0.0
var _gap_tw: Tween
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
var _ref_angle := 0.0
var _sparks: Array[GPUParticles3D] = []

func setup(f: Fighter, opponent: Fighter, s: FightSim, info: Dictionary) -> void:
	sim = s
	Actor.poster = true
	fighters = [f, opponent]
	arena = Arena.new()
	arena.title = info.get("title", false)
	add_child(arena)
	for i in 2:
		var look: Dictionary = fighters[i].look.duplicate()
		look["shorts"] = "8f1410" if i == 0 else "0f3a86"
		var a := Actor.fighter(look)
		add_child(a)
		actors.append(a)
	ref = Actor.crew({"skin": "c08a64", "hair": "2b1a12", "bald": true}, Color("17181c"), Color("1c1d22"))
	add_child(ref)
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
	_place(true)
	for a in actors:
		a.play("idle", 0.0)
	ref.play("ref_idle", 0.0)
	Sfx.loop("crowd", -14.0)

func start() -> void:
	_run()

func _exit_tree() -> void:
	Actor.poster = false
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
		hud.aim_clock(sim)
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
	gap = 3.0
	hud.big("%s\nv\n%s" % [fighters[0].last_name, fighters[1].last_name], 2.2)
	arena.set_excitement(0.8)
	Sfx.play("roar", -8.0)
	await wait(2.6)
	_cam_mode = "side"

func _show(ev: Dictionary) -> void:
	match String(ev.type):
		"round_start":
			_stand_them_up()
			hud.round_label(ev.round)
			hud.big("Round %d" % ev.round, 1.1)
			_set_gap(APART + 0.25, 0.9)
			await wait(0.9)
			Sfx.play("bell", -6.0)
			await wait(maxf(0.0, float(ev.dur) - 0.9))
		"circle":
			_angle_to += float(ev.dir) * randf_range(0.25, 0.55)
			_mid_to = _clamp_mid(_mid_to + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)))
			for i in 2:
				actors[i].play("step_left" if ev.dir > 0 else "step_right", 0.18, 0.9)
			_set_gap(APART + randf_range(-0.05, 0.22), 0.4)
			await wait(ev.dur)
			_idle(0.18)
		"strikes":
			await _strikes(ev)
		"takedown":
			await _takedown(ev)
		"ground_strikes":
			await _ground_strikes(ev)
		"hold":
			await wait(ev.dur)
		"standup":
			actors[_top].play("standup_top", 0.15)
			actors[1 - _top].play("standup_bottom", 0.15)
			hud.say("%s gets back up!" % fighters[ev.side].last_name)
			await wait(1.45)
			_ground = false
			_idle(0.15)
			_set_gap(APART + 0.2, 0.4)
			await wait(0.25)
		"submission":
			await _submission(ev)
		"knockdown_wait":
			await wait(0.2)
			_idle(0.2, ev.side)
			actors[1 - ev.side].play("get_up", 0.2, 1.05)
			hud.say("%s is up on shaky legs" % fighters[1 - ev.side].last_name)
			await wait(1.5)
			_idle(0.2)
		"buff":
			hud.buff(ev.buff)
		"round_end":
			Sfx.play("bell", -4.0)
			hud.big("End of round %d" % ev.round, 1.2)
			arena.set_excitement(0.6)
			await wait(1.3)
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

func _strikes(ev: Dictionary) -> void:
	var me := actors[ev.side]
	var him := actors[1 - ev.side]
	var first: Dictionary = Data.moves[ev.seq[0].move]
	me.play("step_fwd", 0.1, 1.5)
	_set_gap(float(first.range) + 0.02, 0.20)
	await wait(0.18)
	for i in ev.seq.size():
		var hit: Dictionary = ev.seq[i]
		var m: Dictionary = Data.moves[hit.move]
		_set_gap(float(m.range), 0.12)
		me.play(hit.move, 0.07)
		if hit.res == "miss":
			_later(me.hit_time(hit.move) - 0.12, func() -> void:
				him.play("slip" if m.target == "head" else "step_back", 0.06, 1.1))
		if hit.res == "block":
			_later(me.hit_time(hit.move) - 0.09, func() -> void:
				him.play("check" if m.target == "legs" else "block", 0.05))
		_later(me.hit_time(hit.move) - 0.10, func() -> void: Sfx.play("whoosh", -16.0, randf_range(0.9, 1.2)))
		await wait(me.hit_time(hit.move))
		_impact(ev.side, hit, m)
		if hit.res in ["down", "ko"]:
			await _impact_frame(him.bone_position({"head": "head", "body": "chest", "legs": "shin_l"}[m.target]))
			await _drop(1 - ev.side, hit)
			return
		await wait(0.14)
	await wait(0.10)
	_set_gap(APART + randf_range(0.0, 0.15), 0.34)
	await wait(0.16)
	_idle(0.22)

func _impact(side: int, hit: Dictionary, m: Dictionary) -> void:
	var him := actors[1 - side]
	var where: Vector3 = him.bone_position({"head": "head", "body": "chest", "legs": "shin_l"}[m.target])
	match String(hit.res):
		"miss":
			return
		"block":
			Sfx.play("block", -8.0, randf_range(0.9, 1.1))
			_shake = maxf(_shake, 0.12)
			return
	if hit.res in ["hit"]:
		him.play({"head": "hit_heavy" if hit.heavy else "hit_head", "body": "hit_body", "legs": "hit_leg"}[m.target], 0.04)
	if m.target == "head":
		Sfx.hit(hit.heavy or hit.res != "hit")
	else:
		Sfx.play("body", -3.0 if hit.heavy else -7.0, randf_range(0.9, 1.1))
	_spray(where, (him.global_position - actors[side].global_position).normalized(), hit.heavy or hit.res != "hit", sim.sides[1 - side].cut > 0.2)
	_shake = maxf(_shake, 0.75 if hit.heavy else 0.3)
	if hit.heavy:
		arena.set_excitement(0.65)
		Sfx.play("ooh", -11.0, randf_range(0.95, 1.05))
		hud.say(_call(side, m, hit))
		if hit.res == "hit":      # a knockdown gets the impact frame instead
			_hit_stop(0.05)
	_marks()

func _call(side: int, m: Dictionary, hit: Dictionary) -> String:
	var a := fighters[side].last_name
	var b := fighters[1 - side].last_name
	if hit.res == "down":
		return "%s goes down!" % b
	if sim.sides[1 - side].hurt > 0.0:
		return "%s is hurt by the %s!" % [b, m.name]
	return ["Big %s from %s" % [m.name, a], "%s lands a hard %s" % [a, m.name], "%s felt that %s" % [b, m.name]][randi() % 3]

func _drop(side: int, hit: Dictionary) -> void:
	var a := actors[side]
	var clip := "ko_front" if randf() < 0.32 else "ko_back"
	if hit.move in ["head_kick", "uppercut", "front_kick"]:
		clip = "ko_back"
	a.play(clip, 0.05)
	arena.set_excitement(1.0)
	Sfx.play("roar", -3.0)
	if hit.res == "down":
		hud.say("%s goes down!" % fighters[side].last_name)
	_slow(0.32, 0.75)
	_cam_mode = "drop"
	_later(0.62, func() -> void:
		Sfx.play("slam", -4.0)
		_shake = maxf(_shake, 0.6))
	await wait(1.25)
	if hit.res == "down":
		_cam_mode = "side"

# ------------------------------------------------------------------ grappling

func _takedown(ev: Dictionary) -> void:
	var me := actors[ev.side]
	var him := actors[1 - ev.side]
	_set_gap(PAIR, 0.16)
	await wait(0.12)
	if ev.ok:
		me.play("takedown_att", 0.1)
		him.play("takedown_def", 0.1)
		hud.say("%s shoots..." % fighters[ev.side].last_name)
		await wait(1.08)
		Sfx.play("slam", -2.0)
		_shake = maxf(_shake, 0.7)
		arena.set_excitement(0.6)
		hud.say("%s gets the takedown!" % fighters[ev.side].last_name)
		_ground = true
		_top = ev.side
		await wait(0.32)
		me.play("mount_top_idle", 0.12)
		him.play("mount_bottom_idle", 0.12)
	else:
		me.play("sprawl_att", 0.1)
		him.play("sprawl_def", 0.1)
		hud.say("%s stuffs it" % fighters[1 - ev.side].last_name)
		await wait(1.45)
		_idle(0.15)
		_set_gap(APART, 0.3)

func _ground_strikes(ev: Dictionary) -> void:
	var me := actors[ev.side]
	var him := actors[1 - ev.side]
	for hit in ev.seq:
		me.play(hit.move, 0.08)
		if hit.res == "block":
			_later(me.hit_time(hit.move) - 0.14, func() -> void: him.play("mount_bottom_cover", 0.07))
		await wait(me.hit_time(hit.move))
		if hit.res == "block":
			Sfx.play("block", -8.0)
		elif hit.res != "miss":
			him.play("mount_bottom_hit", 0.03)
			Sfx.hit(hit.heavy)
			_spray(him.bone_position("head"), Vector3.UP * 0.4, hit.heavy, sim.sides[1 - ev.side].cut > 0.2)
			_shake = maxf(_shake, 0.55 if hit.heavy else 0.25)
			if hit.heavy:
				hud.say(["Heavy shots from the top", "%s is raining punches" % fighters[ev.side].last_name][randi() % 2])
				arena.set_excitement(0.5)
		_marks()
		if hit.res == "ko":
			await _impact_frame(him.bone_position("head"))
			arena.set_excitement(1.0)
			Sfx.play("roar", -3.0)
			_slow(0.4, 0.5)
			await wait(0.5)
			return
		await wait(0.14)
	await wait(0.2)
	me.play("mount_top_idle", 0.2)
	him.play("mount_bottom_idle", 0.2)

func _submission(ev: Dictionary) -> void:
	actors[ev.side].play("choke_top", 0.15)
	actors[1 - ev.side].play("choke_bottom", 0.15)
	hud.say("%s goes for the choke!" % fighters[ev.side].last_name)
	arena.set_excitement(0.8)
	_cam_mode = "tight"
	if ev.ok:
		await wait(2.4)
		return
	await wait(1.25)
	actors[ev.side].play("mount_top_idle", 0.3)
	actors[1 - ev.side].play("mount_bottom_idle", 0.3)
	hud.say("%s survives it" % fighters[1 - ev.side].last_name)
	await wait(0.6)
	_cam_mode = "side"

# ------------------------------------------------------------------ endings and breaks

func _show_stoppage(winner: int) -> void:
	hud.stop_clock()
	ref.play("ref_stop", 0.2)
	_cam_mode = "drop"
	await wait(0.7)
	hud.big("%s!" % sim.result.method, 2.4)
	if _ground:
		actors[winner].play("standup_top", 0.2)
		await wait(1.4)
	_celebrate(winner)
	await wait(2.6)

func _show_tap(winner: int) -> void:
	hud.stop_clock()
	ref.play("ref_stop", 0.2)
	Sfx.play("roar", -3.0)
	arena.set_excitement(1.0)
	hud.big("He taps!", 2.0)
	await wait(1.2)
	actors[winner].play("standup_top", 0.25)
	await wait(1.4)
	_celebrate(winner)
	await wait(2.2)

func _show_towel() -> void:
	hud.stop_clock()
	Sfx.play("bell", -4.0)
	hud.big("Towel!", 2.0)
	hud.say("%s's corner has seen enough" % fighters[0].last_name)
	ref.play("ref_stop", 0.2)
	if _ground and _top == 1:
		actors[1].play("standup_top", 0.25)
	elif not _ground:
		actors[0].play("dejected", 0.4)
	await wait(1.5)
	_celebrate(1)
	await wait(1.6)

func _decision(ev: Dictionary) -> void:
	hud.stop_clock()
	_stand_them_up()
	_set_gap(1.5, 0.8)
	for a in actors:
		a.play("stand", 0.4)
	_cam_mode = "front"
	hud.big("Judges' decision", 1.8)
	await wait(2.2)
	Sfx.play("roar", -4.0)
	arena.set_excitement(1.0)
	hud.big("%s wins" % fighters[ev.winner].last_name, 2.2)
	_celebrate(ev.winner)
	actors[1 - ev.winner].play("dejected", 0.5)
	await wait(2.4)

func _celebrate(who: int) -> void:
	_cam_mode = "winner%d" % who
	actors[who].play("celebrate", 0.35)
	arena.set_excitement(1.0)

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
	hud.corner_talk(sim, who)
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
	gap = 2.6
	mid = Vector3.ZERO
	_mid_to = Vector3.ZERO
	_cam_mode = "side"
	_place(true)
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
	return _crew[id]

func _stand_them_up() -> void:
	_ground = false
	_idle(0.3)

func _on_towel() -> void:
	_towel = true

# ------------------------------------------------------------------ motion, camera, effects

func _clamp_mid(p: Vector3) -> Vector3:
	return p.limit_length(1.25)

func _set_gap(g: float, t: float) -> void:
	if _gap_tw:
		_gap_tw.kill()
	_gap_tw = create_tween().set_speed_scale(speed)
	_gap_tw.tween_property(self, "gap", g, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _later(t: float, what: Callable) -> void:
	get_tree().create_timer(maxf(0.01, t / speed), false).timeout.connect(what)

func _slow(rate: float, secs: float) -> void:
	Engine.time_scale = rate
	get_tree().create_timer(secs, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)

func _hit_stop(secs: float) -> void:
	if Engine.time_scale == 1.0:
		_slow(0.08, secs)

## A knockdown stops on one printed picture before the fall. Held in real time, at any fight speed.
func _impact_frame(at: Vector3) -> void:
	var fov := cam.fov
	var shake := _shake
	_shake = 0.0
	cam.fov = fov * 0.8
	ref.visible = false
	hud.visible = false
	arena.impact(cam.unproject_position(at) / get_viewport().get_visible_rect().size)
	Engine.time_scale = 0.0
	await get_tree().create_timer(IMPACT_SECS, true, false, true).timeout
	Engine.time_scale = 1.0
	arena.impact_off()
	hud.visible = true
	ref.visible = true
	cam.fov = fov
	_shake = shake

func _place(now := false) -> void:
	var d := Vector3(cos(angle), 0, -sin(angle))
	for i in 2:
		var a := actors[i]
		if a.has_meta("free"):
			continue
		var s := -1.0 if i == 0 else 1.0
		a.position = mid + d * s * gap * 0.5
		a.rotation.y = atan2(-d.x * s, -d.z * s)
	if now:
		_aim_camera(1000.0)

func _process(delta: float) -> void:
	if sim == null:
		return
	_t += delta
	for a in actors:
		a.anim.speed_scale = speed
	mid = mid.lerp(_mid_to, 1.0 - exp(-delta * 1.6))
	if not _ground:
		angle = lerp_angle(angle, _angle_to, 1.0 - exp(-delta * 1.8))
	_place()
	_move_ref(delta)
	_aim_camera(delta)

func _focus() -> Vector3:
	if _ground:
		var d := (actors[1 - _top].position - actors[_top].position).normalized()
		return actors[_top].position + d * 1.42
	return mid

func _move_ref(delta: float) -> void:
	if not ref.visible:
		return
	var f := _focus()
	var side := angle + PI / 2.0 + 0.55 * sin(_t * 0.23)
	var r := 1.75 if ref.current == "ref_stop" else 2.35
	var want := f + Vector3(cos(side), 0, -sin(side)) * r
	want = want.limit_length(3.9)
	ref.position = ref.position.lerp(want, 1.0 - exp(-delta * 1.7))
	ref.face(f)

func _aim_camera(delta: float) -> void:
	var f := _focus()
	var side := angle - PI / 2.0 + 0.20 * sin(_t * 0.17)
	var out := Vector3(cos(side), 0, -sin(side))
	var pos := _cam_pos
	var look := _cam_look
	var fov := 38.0
	var rate := 3.2
	match _cam_mode:
		"side":
			if _ground:
				pos = f + out * 2.55 + Vector3.UP * 1.12
				look = f + Vector3.UP * 0.46
				fov = 40.0
			else:
				pos = f + out * (2.75 + gap * 0.45) + Vector3.UP * 1.34
				look = f + Vector3.UP * 1.08
				fov = 37.0
		"tight":
			pos = f + out * 1.75 + Vector3.UP * 0.85
			look = f + Vector3.UP * 0.36
			fov = 36.0
			rate = 2.2
		"drop":
			pos = f + out.rotated(Vector3.UP, 0.30) * 3.3 + Vector3.UP * 0.85
			look = f + Vector3.UP * 0.86
			fov = 45.0
			rate = 2.6
		"front":
			pos = f + out * 3.1 + Vector3.UP * 1.25
			look = f + Vector3.UP * 1.12
			fov = 36.0
		"intro":
			var a := _t * 0.35 + 0.7
			pos = Vector3(cos(a), 0, sin(a)) * 4.0 + Vector3.UP * 2.1
			look = Vector3.UP * 1.0
			fov = 48.0
			rate = 8.0
		"winner0", "winner1":
			var a := actors[int(_cam_mode.right(1))]
			var fw := a.global_basis.z
			pos = a.position + fw.rotated(Vector3.UP, 0.45 + 0.25 * sin(_t * 0.4)) * 3.0 + Vector3.UP * 1.0
			look = a.position + Vector3.UP * 1.30
			fov = 45.0
			rate = 2.4
		"corner":
			look += Vector3(sin(_t * 0.5) * 0.02, 0, 0)
			rate = 60.0
			fov = 42.0
	var flat := Vector2(pos.x, pos.z).limit_length(4.25)
	pos = Vector3(flat.x, pos.y, flat.y)
	var k := 1.0 - exp(-delta * rate)
	cam.position = cam.position.lerp(pos, k)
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
