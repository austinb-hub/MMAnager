extends Node3D
## Retakes the menu pictures of people with the models that are in the game now.
## godot res://tests/pictures.tscn -- <folder> [name ...]

const HERO := {"skin": "c08a64", "hair": "2b1a12", "shorts": "8f1410", "beard": 0.35, "style": 2, "design": 0, "eyes": "3a2110", "face": {"square": 0.45, "brow": 0.4, "broken": 0.3}}
const RIVAL := {"skin": "6b4029", "hair": "0d0b0b", "shorts": "1b1c20", "beard": 0.0, "style": 3, "design": 1, "face": {"african": 0.8, "long": 0.3}}
const SHIRTS := {"hank": "a3231a", "lou": "2c5f73", "duda": "2a2c31", "rosa": "2f5a36", "amado": "b9b3a6", "cho": "8fa3ad", "marsh": "4a2857"}

var gym: GymView
var out := ""
var _made: Array[Node] = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Game.upgrades = ["weights", "ice_bath", "mats", "mirrors"]
	gym = GymView.new()
	add_child(gym)
	await _frames(3)
	var bag := Vector3(0.0, 0, -2.85)
	var mid := Vector3(1.6, 0, -4.4)
	var e := PI / 2.0
	var shots := {
		"act_bag": [[["hero", bag, e, "cross", 0.20]], Vector3(-1.1, 1.35, -0.35), Vector3(0.12, 1.16, -2.85), 44.0],
		"act_kicks": [[["hero", bag + Vector3(-0.30, 0, 0), e, "body_kick", 0.37]], Vector3(-0.75, 1.30, 0.15), Vector3(0.05, 1.05, -2.85), 42.0],
		"act_spar": [[["hero", mid, e, "jab", 0.20], ["rival", mid + Vector3(0.98, 0, 0), -e, "block", 0.12]], Vector3(1.4, 1.35, -1.0), Vector3(2.05, 1.05, -4.4), 38.0],
		"act_wrestle": [[["hero", mid, e, "takedown_att", 0.62], ["rival", mid + Vector3(1.05, 0, 0), -e, "takedown_def", 0.62]], Vector3(1.5, 1.2, -1.1), Vector3(2.25, 0.95, -4.4), 38.0],
		"act_run": [[["hero", Vector3(-3.6, 0.19, -3.0), 0.6, "run", 0.12]], Vector3(-0.75, 1.35, -3.9), Vector3(-3.35, 1.10, -2.85), 40.0],
		"act_ice": [[["hero", Vector3(4.6, 0.12, -2.5), -e, "ice", 0.3]], Vector3(2.6, 1.65, -0.9), Vector3(4.45, 0.85, -2.5), 38.0],
		"act_dayoff": [[["hero", mid, 0.25, "stand", 1.0]], Vector3(1.9, 1.45, -1.9), Vector3(1.6, 1.02, -4.4), 40.0],
		"act_nap": [[["hero", mid, 0.9, "rest", 0.5]], Vector3(2.9, 1.7, -2.5), Vector3(1.25, 0.05, -4.75), 40.0],
		"act_sleep": [[["hero", mid + Vector3(1.0, 0, 0), -0.8, "rest", 0.5]], Vector3(1.6, 1.6, -2.4), Vector3(2.9, 0.05, -4.75), 40.0],
		"act_physio": [[["hero", Vector3(1.55, 0, -4.4), 0.9, "sit", 0.2], ["cho", Vector3(2.30, 0, -3.72), 0.9 + PI, "kneel_talk", 0.4]], Vector3(1.0, 1.35, -1.3), Vector3(1.95, 0.85, -4.1), 38.0],
		"act_talk": [[["hero", mid, 1.2, "stand", 1.2], ["hank", mid + Vector3(1.0, 0, 0.25), -1.7, "stand", 2.4]], Vector3(1.9, 1.5, -1.5), Vector3(2.1, 1.12, -4.4), 40.0],
		# the mirror picture is put together from these: room with him, room without, and his side seen from behind the glass
		"mirror_a": [[["hero", Vector3(-3.75, 0, -5.6), PI + 0.35, "idle", 0.3]], Vector3(-2.7, 1.5, -2.7), Vector3(-3.55, 1.08, -6.6), 38.0],
		"mirror_b": [[], Vector3(-2.7, 1.5, -2.7), Vector3(-3.55, 1.08, -6.6), 38.0],
		"mirror_c": [[["hero", Vector3(-3.75, 0, -5.6), PI + 0.35, "idle", 0.3]], Vector3(-2.7, 1.5, -11.5), Vector3(-3.55, 1.08, -7.6), 38.0],
		"tv": [[["hero", mid, e, "cross", 0.20], ["rival", mid + Vector3(0.95, 0, 0), -e, "hit_head", 0.06]], Vector3(2.0, 1.35, -1.0), Vector3(2.05, 1.05, -4.4), 40.0],
	}
	for id in SHIRTS:
		var f: float = float(Actor.complete(Data.staff[id].look).get("height", 1.0)) * (0.955 if Data.staff[id].look.get("woman", false) else 1.0)
		shots["staff_" + id] = [[[id, mid, 0.18, "stand", 1.0]], Vector3(1.78, 1.52 * f, -2.75), Vector3(1.6, 1.36 * f, -4.4), 32.0]
	# everyday life: the same people with a few plain props, built in _dress()
	var front := Vector3(1.6, 0, -4.4)
	shots["act_cook"] = [[["hero", front, 0.15, "stand", 1.0]], Vector3(1.95, 1.75, -2.35), Vector3(1.62, 1.12, -4.2), 40.0]
	shots["act_stream"] = [[["hero", front, -0.25, "stand", 1.6]], Vector3(1.75, 1.5, -2.2), Vector3(1.50, 1.32, -4.3), 40.0]
	shots["act_class"] = [[["hero", mid, 0.0, "idle", 0.3], ["marsh", mid + Vector3(-0.42, 0, 0.95), PI, "stand", 0.6], ["cho", mid + Vector3(0.62, 0, 0.85), PI, "stand", 1.9]], Vector3(1.75, 1.9, -0.75), Vector3(1.7, 1.02, -4.2), 42.0]
	for n in ["food_noodles", "food_delivery"]:
		shots[n] = [[], Vector3(1.55, 1.72, -2.85), Vector3(1.55, 0.99, -4.05), 34.0]
	shots["food_nutritionist"] = [[["cho", front, 0.2, "stand", 1.0]], Vector3(1.85, 1.65, -2.6), Vector3(1.62, 1.18, -4.2), 38.0]
	var want := args.slice(1)
	for n in shots:
		if want.is_empty() or want.has(n) or (want.has("staff") and n.begins_with("staff")):
			await _take(n, shots[n])
	get_tree().quit()

func _take(n: String, s: Array) -> void:
	for p: Array in s[0]:
		var a: Actor
		match String(p[0]):
			"hero": a = Actor.fighter(HERO)
			"rival": a = Actor.fighter(RIVAL)
			_: a = Actor.crew(Data.staff[p[0]].look, Color(String(SHIRTS[p[0]])), Color("22242a"))
		add_child(a)
		_made.append(a)
		a.position = p[1]
		a.rotation.y = p[2]
		a.set_marks(0.45 if p[0] in ["hero", "rival"] else 0.05, 0, 0, 0, 0)
		a.play(p[3], 0.0)
		a.anim.seek(p[4], true)
		a.anim.pause()
		a._next_blink = 99.0
		for _k in 20:
			a._process(0.05)
	_dress(n)
	var cool := n in ["act_sleep"]
	gym._lights.visible = not cool
	var key := SpotLight3D.new()
	key.light_color = Color("ffe2c0") if not cool else Color("7f9fe0")
	key.light_energy = 3.2 if not cool else 4.2
	if n.begins_with("food"):
		key.light_energy = 1.1
	key.spot_angle = 40.0
	key.spot_range = 8.0
	key.shadow_enabled = true
	add_child(key)
	_made.append(key)
	key.look_at_from_position(Vector3(s[1]) + Vector3(-1.3, 1.3, 0.2) if n != "mirror_c" else Vector3(-4.0, 2.8, -2.5), s[2])
	gym.cam.fov = s[3]
	gym.cam.look_at_from_position(s[1], s[2])
	for c in gym.get_children() + gym._props.get_children():
		if c is Node3D and c.position.z < -7.05:
			c.visible = n != "mirror_c"
	gym.cam.make_current()
	await _frames(4)
	var img := get_viewport().get_texture().get_image()
	var h := img.get_height()
	var w := h * 2 / 3
	if n == "tv":
		w = mini(img.get_width(), h * 4 / 3)
	img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
	img.save_png("%s/%s.png" % [out, n])
	print("picture ", n)
	for m in _made:
		m.queue_free()
	_made.clear()

func _prop(mesh: Mesh, pos: Vector3, color: Color, glow := 0.0, turn := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = turn
	add_child(m)
	_made.append(m)

func _block(pos: Vector3, dims: Vector3, color: Color, glow := 0.0, turn := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = dims
	_prop(b, pos, color, glow, turn)

func _can(pos: Vector3, top: float, bottom: float, h: float, color: Color, turn := Vector3.ZERO) -> void:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	_prop(c, pos, color, 0.0, turn)

func _ball(pos: Vector3, r: float, color: Color, squash := 1.0) -> void:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0 * squash
	_prop(b, pos, color)

func _counter() -> void:
	_block(Vector3(1.6, 0.86, -4.02), Vector3(2.4, 0.06, 0.62), Color("6a4326"))
	_block(Vector3(1.6, 0.42, -4.05), Vector3(2.4, 0.84, 0.5), Color("24343a"))

func _greens(at: Vector3) -> void:
	for i in 9:
		_ball(at + Vector3(sin(i * 2.4) * 0.07, 0.02 * (i % 3), cos(i * 2.4) * 0.05), 0.035, Color("3f8a3a") if i % 3 else Color("d8412e"), 0.7)

func _dress(n: String) -> void:
	match n:
		"act_cook":
			_counter()
			_can(Vector3(1.45, 0.95, -3.98), 0.15, 0.12, 0.08, Color("22242a"))
			_block(Vector3(1.22, 0.97, -3.86), Vector3(0.24, 0.025, 0.035), Color("3a2a20"), 0.0, Vector3(0, 0.45, 0))
			_greens(Vector3(1.45, 0.99, -3.98))
			_block(Vector3(1.95, 0.905, -3.96), Vector3(0.40, 0.03, 0.26), Color("c89a5c"))
			for i in 5: _can(Vector3(1.84 + i * 0.05, 0.935, -3.94), 0.03, 0.03, 0.02, Color("e8842c"))
			_ball(Vector3(2.08, 0.96, -4.0), 0.045, Color("d8412e"))
		"act_stream":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.19
			ring.outer_radius = 0.235
			_prop(ring, Vector3(1.44, 1.10, -3.45), Color("fff0d8"), 1.6, Vector3(PI / 2.0, 0, 0))
			_block(Vector3(1.44, 1.10, -3.45), Vector3(0.10, 0.19, 0.012), Color("15171b"))
			_can(Vector3(1.44, 0.45, -3.45), 0.012, 0.012, 0.9, Color("15171b"))
			var l := OmniLight3D.new()
			l.light_color = Color("fff0d8")
			l.light_energy = 1.6
			l.omni_range = 2.5
			add_child(l)
			l.position = Vector3(1.3, 1.45, -3.5)
			_made.append(l)
		"food_noodles":
			_counter()
			_can(Vector3(1.48, 0.98, -3.98), 0.10, 0.07, 0.18, Color("d8362a"))
			_can(Vector3(1.48, 1.072, -3.98), 0.092, 0.092, 0.01, Color("e9c36a"))
			for i in 2: _can(Vector3(1.53 + i * 0.03, 1.15, -3.98), 0.005, 0.004, 0.28, Color("caa06a"), Vector3(0.15, 0, -0.55 + i * 0.1))
			_block(Vector3(1.78, 0.93, -4.02), Vector3(0.32, 0.05, 0.32), Color("c9a77a"), 0.0, Vector3(0, 0.3, 0))
			_can(Vector3(1.70, 0.96, -3.80), 0.033, 0.033, 0.13, Color("2f6bb0"))
		"food_delivery":
			_counter()
			for i in 3:
				_block(Vector3(1.60, 0.925 + i * 0.075, -3.98), Vector3(0.36, 0.06, 0.25), Color("22242a"), 0.0, Vector3(0, 0.12 * (i - 1), 0))
				_block(Vector3(1.60, 0.957 + i * 0.075, -3.98), Vector3(0.365, 0.012, 0.255), Color("FFC65C"), 0.0, Vector3(0, 0.12 * (i - 1), 0))
			_block(Vector3(1.24, 0.92, -3.92), Vector3(0.26, 0.05, 0.2), Color("22242a"))
			_greens(Vector3(1.24, 0.955, -3.92))
		"food_nutritionist":
			_counter()
			_can(Vector3(1.40, 0.93, -3.92), 0.17, 0.11, 0.07, Color("f3ead8"))
			_greens(Vector3(1.40, 0.975, -3.92))
			_can(Vector3(1.88, 0.99, -3.95), 0.045, 0.038, 0.2, Color("7fae3c"))
			_block(Vector3(1.66, 0.90, -3.80), Vector3(0.18, 0.015, 0.24), Color("fff3dc"), 0.0, Vector3(0, 0.2, 0))

func _frames(k: int) -> void:
	for _i in k:
		await RenderingServer.frame_post_draw
