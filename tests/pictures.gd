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
	var cool := n in ["act_sleep"]
	gym._lights.visible = not cool
	var key := SpotLight3D.new()
	key.light_color = Color("ffe2c0") if not cool else Color("7f9fe0")
	key.light_energy = 3.2 if not cool else 4.2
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

func _frames(k: int) -> void:
	for _i in k:
		await RenderingServer.frame_post_draw
