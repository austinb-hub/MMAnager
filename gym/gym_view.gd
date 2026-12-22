class_name GymView
extends Node3D
## The gym seen through the office window. Upgrades appear here as you buy them,
## fighters do what they are really doing, and clips are filmed here.

const WINDOW_CAM := {"pos": Vector3(0.02, 1.70, 1.16), "look": Vector3(0.02, 1.045, -0.62), "fov": 43.3}
## Where each station is, where the fighter stands, and which way he faces.
const SPOTS := {
	"bag": {"at": Vector3(0.0, 0, -2.85), "yaw": PI / 2.0, "cam": Vector3(-0.95, 1.40, -0.75), "look": Vector3(0.30, 1.22, -2.85), "fov": 38.0},
	"bag2": {"at": Vector3(-2.6, 0, -4.6), "yaw": PI / 2.0, "cam": Vector3(-3.4, 1.35, -2.5), "look": Vector3(-2.35, 1.12, -4.6), "fov": 42.0},
	"run": {"at": Vector3(-3.6, 0.19, -3.0), "yaw": 0.6, "cam": Vector3(-0.75, 1.25, -3.75), "look": Vector3(-3.45, 1.08, -2.85), "fov": 42.0},
	"spar": {"at": Vector3(2.45, 0.06, -4.6), "yaw": PI / 2.0, "cam": Vector3(1.75, 1.35, -1.75), "look": Vector3(3.0, 1.05, -4.6), "fov": 42.0},
	"wrestle": {"at": Vector3(2.0, 0.06, -4.6), "yaw": PI / 2.0, "cam": Vector3(1.45, 1.35, -2.15), "look": Vector3(3.15, 0.55, -4.6), "fov": 42.0},
	"rest": {"at": Vector3(-1.05, 0.0, -5.9), "yaw": PI / 2.0, "cam": Vector3(0.0, 1.35, -3.7), "look": Vector3(-1.15, 0.45, -5.9), "fov": 42.0},
	"ice": {"at": Vector3(4.6, 0.02, -2.5), "yaw": -PI / 2.0, "cam": Vector3(2.7, 1.35, -1.6), "look": Vector3(4.5, 0.85, -2.5), "fov": 42.0},
}

const BAG_GUARD := 0.85                ## how far from the face of the bag he waits between combos
const EARLY := 0.06                    ## a strike is on the leather this long before it is at its deepest: the step is done by then
const RECOIL := 0.85                   ## how fast a kick comes back off the bag, against how fast it went in
const PUNCHES := [["jab", "cross"], ["jab", "cross", "hook"], ["jab", "jab", "cross"], ["cross", "hook", "cross"], ["jab", "body_cross", "hook"]]
const KICKS := [["body_kick"], ["jab", "cross", "body_kick"], ["front_kick"], ["head_kick"]]

var cam: Camera3D
var env: Environment
var _props: Node3D
var _lights: Node3D
var _people := {}                     ## fighter id -> {actor, clip}
var _extra: Array[Node3D] = []
var _seen_upgrades := []
var _level := -1
var _bags := {}                       ## spot -> HeavyBag
var _workers := {}                    ## spot -> who is hitting that bag, and how far along he is
var _t := 0.0                     ## game time, so slow PCs still see whole clips

func _ready() -> void:
	cam = Camera3D.new()
	add_child(cam)
	_room()
	_props = Node3D.new()
	add_child(_props)
	_lights = Node3D.new()
	add_child(_lights)
	_environment()
	window_camera()
	rebuild()

func _process(delta: float) -> void:
	_t += delta
	for spot in _workers:
		_work(_workers[spot], _bags[spot], delta)

func window_camera() -> void:
	cam.fov = WINDOW_CAM.fov
	cam.look_at_from_position(WINDOW_CAM.pos, WINDOW_CAM.look)
	cam.make_current()

# ------------------------------------------------------------------ building

func _mat(tex: String, normal: String, scale_uv: float, tint := Color.WHITE, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s.png" % normal)
	m.normal_scale = 0.9
	m.roughness = rough
	m.metallic_specular = 0.3
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _box(pos: Vector3, dims: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = dims
	var m := MeshInstance3D.new()
	m.mesh = b
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m

func _room() -> void:
	var brick := _mat("brick", "brick_n", 0.5)
	var rubber := _mat("rubber", "rubber_n", 0.5, Color(1.5, 1.55, 1.65), 0.8)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("191c21")
	dark.roughness = 0.9
	_box(Vector3(0, -0.05, -4), Vector3(13, 0.1, 9.4), rubber)
	_box(Vector3(0, 1.8, -7.3), Vector3(13, 3.7, 0.2), brick)
	_box(Vector3(-6.1, 1.8, -4), Vector3(0.2, 3.7, 9.4), brick)
	_box(Vector3(6.1, 1.8, -4), Vector3(0.2, 3.7, 9.4), brick)
	_box(Vector3(0, 3.6, -4), Vector3(13, 0.1, 9.4), dark)
	_box(Vector3(0, 0.18, -7.17), Vector3(12, 0.36, 0.08), dark)
	for i in 5:
		_box(Vector3(-5 + i * 2.5, 3.42, -4), Vector3(0.12, 0.24, 9.4), dark)
	var sign_text := Label3D.new()
	sign_text.text = "TOLLIVER'S GYM"
	sign_text.font = Kit.font("title")
	sign_text.font_size = 300
	sign_text.pixel_size = 0.0040
	sign_text.modulate = Color("e6dcc4")
	sign_text.shaded = true
	sign_text.outline_size = 0
	sign_text.position = Vector3(0, 2.25, -7.17)
	sign_text.name = "Sign"
	add_child(sign_text)

func _put(model: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = load("res://assets/models/%s.glb" % model).instantiate()
	n.position = pos
	n.rotation.y = yaw
	_props.add_child(n)
	return n

func _hang_bag(spot: String, model: String, pos: Vector3) -> void:
	var b := HeavyBag.make(model)
	b.position = pos
	_props.add_child(b)
	_bags[spot] = b
	if _workers.has(spot):
		b.hitter = _workers[spot].actor

## Reads the owned upgrades and dresses the room to match.
func rebuild() -> void:
	var u: Array = Game.upgrades
	var level := int(Game.gym_level().level)
	if _level >= 0 and u == _seen_upgrades:
		return
	_seen_upgrades = u.duplicate()
	_level = level
	for c in _props.get_children():
		c.queue_free()
	for c in _lights.get_children():
		c.queue_free()
	_hang_bag("bag", "bag_pro" if u.has("bag_pro") else "bag_old", Vector3(0.66, 0, -2.85))
	_hang_bag("bag2", "bag_old", Vector3(-1.94, 0, -5.6))
	_put("treadmill", Vector3(-3.6, 0, -3.0), 0.6 + PI)
	if u.has("treadmill_pro"):
		_put("treadmill", Vector3(-4.8, 0, -3.5), 0.6 + PI)
	_put("bench", Vector3(-1.4, 0, -6.6))
	if u.has("mats"):
		_put("mats", Vector3(3.0, 0, -4.6))
	else:
		var old := StandardMaterial3D.new()
		old.albedo_color = Color("3b4038")
		old.roughness = 0.95
		for i in 3:
			_box(Vector3(1.75 + i * 1.22, 0.02, -4.6 + (i % 2) * 0.05), Vector3(1.18, 0.04, 2.5), old, _props)
	if u.has("weights"):
		_put("dumbbells", Vector3(1.0, 0, -6.7))
	if u.has("ice_bath"):
		_put("ice_bath", Vector3(4.6, 0, -2.5))
	if u.has("cage"):
		_put("cage_corner", Vector3(3.7, 0, -6.3))
	if u.has("mirrors"):
		_put("mirror", Vector3(-3.9, 0, -7.12))
	if u.has("lease"):
		_put("speed_bag", Vector3(-0.2, 0, -6.9))
		_put("bag_old", Vector3(-3.2, 0, -5.9))
	var bright := 1.0 if not u.has("lights") else 1.7
	var warm := Color("ffd2a0") if not u.has("lights") else Color("fff1de")
	for p in [Vector3(-3.4, 3.35, -3.4), Vector3(0.2, 3.35, -3.6), Vector3(3.2, 3.35, -4.4)]:
		var l := SpotLight3D.new()
		l.position = p
		l.rotation.x = -PI / 2.0
		l.spot_angle = 62.0
		l.spot_range = 6.5
		l.light_energy = 4.6 * bright
		l.light_color = warm
		l.shadow_enabled = true
		l.shadow_blur = 1.4
		l.light_volumetric_fog_energy = 0.6
		_lights.add_child(l)
		var tube := StandardMaterial3D.new()
		tube.emission_enabled = true
		tube.emission = warm
		tube.emission_energy_multiplier = 5.0 * bright
		_box(p + Vector3(0, 0.06, 0), Vector3(1.4, 0.05, 0.12), tube, _lights)
	var rim := OmniLight3D.new()
	rim.position = Vector3(1.8, 2.5, -5.8)
	rim.light_color = Color("9cc4ff")
	rim.light_energy = 2.4 * bright
	rim.omni_range = 6.0
	_lights.add_child(rim)
	var key := SpotLight3D.new()
	key.light_color = Color("ffe2c0")
	key.light_energy = 5.0
	key.spot_angle = 40.0
	key.spot_range = 7.0
	_lights.add_child(key)
	key.look_at_from_position(Vector3(-1.4, 2.8, -0.5), Vector3(0.2, 1.1, -2.9))
	var s: Label3D = get_node("Sign")
	if u.has("sign"):
		s.shaded = false
		s.modulate = Color("ff5a48") * 1.6
		var g := OmniLight3D.new()
		g.position = Vector3(0, 2.3, -6.6)
		g.light_color = Color("ff5a48")
		g.light_energy = 3.0
		g.omni_range = 5.0
		_lights.add_child(g)

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.60, 0.72)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.ssao_enabled = true
	env.ssao_intensity = 2.4
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.010
	env.volumetric_fog_length = 16.0
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)

# ------------------------------------------------------------------ people

func _spot_for(f: Fighter) -> String:
	if f.action == "":
		return "bag" if f == Game.current() else "rest"
	var clips: Array = Data.actions[f.action].get("clips", ["rest"])
	var clip: String = clips[0]
	return {"bag": "bag", "kicks": "bag", "spar": "spar", "wrestle": "wrestle", "run": "run", "rest": "rest", "ice": "ice"}.get(clip, "")

## Puts every fighter where he should be right now.
func update_people() -> void:
	var taken := {}
	var ids := Game.roster.map(func(f: Fighter) -> int: return f.id)
	for id in _people.keys():
		if not ids.has(id):
			_pose(_people[id].actor, "", "")
			_people[id].actor.queue_free()
			_people.erase(id)
	var order: Array = Game.roster.duplicate()
	order.sort_custom(func(a: Fighter, _b: Fighter) -> bool: return a == Game.current())
	for f in order:
		if not _people.has(f.id):
			var a := Actor.fighter(f.look)
			add_child(a)
			_people[f.id] = {"actor": a, "clip": ""}
		var spot := _spot_for(f)
		if spot == "bag" and taken.has("bag"):
			spot = "bag2"
		if spot != "" and taken.has(spot):
			spot = ""
		taken[spot] = true
		_pose(_people[f.id].actor, spot, f.action)

func _pose(a: Actor, spot: String, action: String) -> void:
	a.visible = spot != ""
	for id in _workers.keys():
		if _workers[id].actor == a and id != spot:
			_stop_work(id)
	if spot == "":
		return
	if _bags.has(spot):
		if not _workers.has(spot) or _workers[spot].actor != a:
			_start_work(a, spot, KICKS if action == "kicking" else PUNCHES)
		else:
			_workers[spot].combos = KICKS if action == "kicking" else PUNCHES
		return
	var s: Dictionary = SPOTS[spot]
	a.position = s.at
	a.rotation.y = s.yaw
	var clip: String = {"run": "run", "spar": "idle", "wrestle": "mount_top_idle", "rest": "sit", "ice": "ice"}[spot]
	if a.current != clip:
		a.play(clip, 0.0, 1.0, randf() * 0.4)
	if spot == "rest":
		a.position = Vector3(-1.4, 0.0, -6.45)
		a.rotation.y = 0.0
	if spot == "ice":
		a.position.y = 0.12

# ------------------------------------------------------------------ bag work

func _start_work(a: Actor, spot: String, combos: Array) -> void:
	var bag: HeavyBag = _bags[spot]
	bag.hitter = a
	_workers[spot] = {"actor": a, "combos": combos, "queue": [], "move": "", "t": 0.0, "back": false, "middle": bag.position, "rest": randf_range(0.1, 0.5)}
	a.position = bag.position - Vector3(BAG_GUARD + bag.radius, 0, 0)
	a.rotation.y = PI / 2.0
	for combo in PUNCHES + KICKS:
		for move in combo:
			bag.reach(a, move)            # measured here, once, so it never interrupts a combo
	a.plant = true
	a.layer.replant()
	a.play("idle", 0.0)

func _stop_work(spot: String) -> void:
	_bags[spot].hitter = null
	_workers[spot].actor.plant = false
	_workers.erase(spot)

## Throws combos, stepping in so each strike meets the bag where it is now, not where it hung.
func _work(w: Dictionary, bag: HeavyBag, delta: float) -> void:
	var a: Actor = w.actor
	w.t += delta
	if w.move == "":
		if w.queue.is_empty():
			w.queue = w.combos.pick_random().duplicate()
		var middle := bag.centre_at(1.3)
		# A long kick is thrown from further out, so he does not back off while throwing it.
		_stand(a, middle, maxf(BAG_GUARD + bag.radius, bag.reach(a, w.queue[0]).x), delta * 5.0)
		# Lets a big swing come back before he goes again.
		if w.t < w.rest or (middle.x - bag.position.x > 0.10 and w.t < w.rest + 1.2):
			return
	else:
		var hit := HeavyBag.lands(a, w.move)
		var over := a.length(w.move)
		if w.move.ends_with("_kick"):
			over = hit + hit / RECOIL
			if w.t >= hit and not w.back:
				# The clip swings on through where a man would be. A bag sends the leg back the way it came.
				w.back = true
				a.play(w.move, 0.05, -RECOIL, hit)
		if w.t < hit:
			var reach := bag.reach(a, w.move)
			# Once it lands he does not chase the bag he is pushing away.
			if not bag.touched():
				w.middle = bag.centre_at(reach.y)
			_stand(a, w.middle, reach.x, delta / maxf(hit - EARLY - w.t + delta, delta))
		# The next strike starts on the way back from this one.
		if w.t < (over - 0.10 if not w.queue.is_empty() else over):
			return
	w.t = 0.0
	w.back = false
	if w.queue.is_empty():
		w.move = ""
		w.rest = randf_range(0.25, 0.7)
		a.play("idle", 0.15)
		return
	w.move = w.queue.pop_front()
	a.play(w.move, 0.08)

func _stand(a: Actor, middle: Vector3, distance: float, k: float) -> void:
	var goal := Vector3(middle.x - distance, 0.0, middle.z)
	a.position = a.position.lerp(goal, clampf(k, 0.0, 1.0))

# ------------------------------------------------------------------ clips

## Films about three seconds of the action. Returns early when skipped.
func film(f: Fighter, clip: String, skip: Callable) -> void:
	for p in _people.values():
		p.actor.visible = false
	for id in _workers.keys():
		_stop_work(id)
	var me := Actor.fighter(f.look)
	add_child(me)
	_extra.append(me)
	var spot: String = {"kicks": "bag", "rest": "rest"}.get(clip, clip)
	if not SPOTS.has(spot):
		spot = "bag"
	var s: Dictionary = SPOTS[spot]
	me.position = s.at
	me.rotation.y = s.yaw
	me.set_marks(0.55, 0.0, 0.0, 0.0, 0.0)
	var from: Vector3 = s.cam
	cam.fov = s.fov
	cam.look_at_from_position(from, s.look)
	cam.make_current()
	var key := SpotLight3D.new()
	key.light_color = Color("ffe2c0")
	key.light_energy = 3.6
	key.spot_angle = 38.0
	key.spot_range = 7.0
	add_child(key)
	_extra.append(key)
	key.look_at_from_position(from + Vector3(0.5, 1.5, 0.3), s.look)
	var drift := create_tween()
	var side := (Vector3(s.look) - from).cross(Vector3.UP).normalized()
	drift.tween_method(func(k: float) -> void:
		cam.look_at_from_position(from + side * k * 0.55 + (Vector3(s.look) - from) * k * 0.08, s.look), -0.35, 0.35, 3.4)
	var end := _t + 3.0
	match clip:
		"spar":
			await _film_spar(me, s, end, skip)
		"wrestle":
			await _film_wrestle(me, s, end, skip)
		"run":
			me.play("run", 0.0)
			while _t < end and not skip.call():
				await _tick(0.31, skip)
				Sfx.play("block", -24.0, 0.6)
		"rest", "ice":
			me.play("ice" if clip == "ice" else "sit", 0.0)
			if clip == "rest":
				me.position = Vector3(-1.4, 0.0, -6.45)
				me.rotation.y = 0.0
			else:
				me.position.y = 0.12
			while _t < end - 0.8 and not skip.call():
				await _tick(0.2, skip)
		_:
			var bag: HeavyBag = _bags["bag"]
			bag.struck.connect(_thud)
			_start_work(me, "bag", KICKS if clip == "kicks" else PUNCHES)
			while _t < end and not skip.call():
				await _tick(0.1, skip)
			_stop_work("bag")
			bag.struck.disconnect(_thud)
	drift.kill()
	for x in _extra:
		x.queue_free()
	_extra.clear()
	window_camera()
	update_people()

func _thud(power: float) -> void:
	Sfx.play("body", lerpf(-16.0, -5.0, power), randf_range(1.08, 1.18) - 0.25 * power)

func _tick(t: float, skip: Callable) -> void:
	var left := t
	while left > 0.0 and not skip.call():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _partner() -> Actor:
	var p := Actor.fighter({"skin": "a8714c", "hair": "1a1210", "beard": 0.4, "shorts": "1b1c20"})
	add_child(p)
	_extra.append(p)
	return p

func _film_spar(me: Actor, s: Dictionary, end: float, skip: Callable) -> void:
	var p := _partner()
	p.position = s.at + Vector3(1.3, 0, 0)
	p.rotation.y = -PI / 2.0
	p.play("idle", 0.0)
	me.play("idle", 0.0)
	var seq := [[0, "jab", "block"], [0, "cross", "hit_cross"], [1, "jab", "slip"], [1, "low_kick", "check"], [0, "hook", "block"], [1, "cross", "block"], [0, "body_cross", "hit_body"]]
	var i := 0
	while _t < end and not skip.call():
		var e: Array = seq[i % seq.size()]
		i += 1
		var a: Actor = [me, p][e[0]]
		var b: Actor = [me, p][1 - e[0]]
		var g := float(Data.moves[e[1]].range)
		me.plant = true
		p.plant = true
		create_tween().tween_property(p, "position:x", s.at.x + g, 0.12)
		a.play(e[1], 0.08)
		await _tick(a.hit_time(e[1]) - 0.06, skip)
		b.play(e[2], 0.05)
		await _tick(0.06, skip)
		if e[2] != "slip":
			Sfx.play("block" if e[2] in ["block", "check"] else "hit_1", -12.0, randf_range(0.9, 1.1))
		await _tick(0.42, skip)

func _film_wrestle(me: Actor, s: Dictionary, end: float, skip: Callable) -> void:
	var p := _partner()
	p.position = s.at + Vector3(Fight.PAIR, 0, 0)
	p.rotation.y = -PI / 2.0
	while _t < end and not skip.call():
		me.play("takedown_att", 0.1)
		p.play("takedown_def", 0.1)
		await _tick(me.hit_time("takedown_att"), skip)
		Sfx.play("slam", -10.0)
		await _tick(0.54, skip)
		me.play("mount_top_idle", 0.12)
		p.play("mount_bottom_idle", 0.12)
		await _tick(1.1, skip)
		me.play("standup_top", 0.15)
		p.play("standup_bottom", 0.15)
		await _tick(1.8, skip)
