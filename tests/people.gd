extends Node3D
## Pictures of the character models for checking them.
## godot res://tests/people.tscn -- <folder> <shot> [shot ...]   shot = clip@time:view[:looks][:marks]

var cam := Camera3D.new()
const VIEWS := {
	"full": [Vector3(0, 1.15, 4.4), Vector3(0, 0.92, 0), 27.0], "back": [Vector3(0.6, 1.3, -4.4), Vector3(0, 0.92, 0), 27.0],
	"side": [Vector3(4.4, 1.15, 0.2), Vector3(0, 0.92, 0), 27.0], "three": [Vector3(2.6, 1.5, 3.5), Vector3(0, 0.92, 0), 27.0],
	"face": [Vector3(0.30, 1.70, 1.35), Vector3(0, 1.62, 0), 18.0], "front": [Vector3(0.0, 1.66, 1.35), Vector3(0, 1.645, 0), 15.0],
	"bust": [Vector3(0.7, 1.55, 1.9), Vector3(0, 1.38, 0), 26.0], "hands": [Vector3(0.9, 1.4, 1.2), Vector3(0.35, 1.1, 0.15), 24.0],
	"profile": [Vector3(1.4, 1.66, 0.1), Vector3(0, 1.64, 0.02), 17.0], "crowdline": [Vector3(0, 1.4, 6.6), Vector3(0, 0.95, 0), 30.0],
	"heads": [Vector3(0, 1.66, 4.2), Vector3(0, 1.62, 0), 21.0],
}
const SKINS := ["c08a64", "5a3424", "d3a78a", "8f5a3c", "e0b797", "3f241a", "a8714c"]
const HAIRS := ["2b1a12", "0d0b0b", "6b4022", "1a1210", "a5682f", "0d0b0b", "1a1210"]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	Actor.poster = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.72)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l in [[Vector3(-1.9, 3.0, 2.6), Color("ffe2c0"), 3.4], [Vector3(2.6, 2.4, -1.8), Color("9cc0ff"), 6.0], [Vector3(-2.6, 2.0, -1.6), Color("ffb48c"), 3.2], [Vector3(2.4, 1.6, 2.8), Color("aebfe0"), 0.8]]:
		var s := SpotLight3D.new()
		s.light_color = l[1]
		s.light_energy = l[2]
		s.spot_range = 9.0
		s.spot_angle = 42.0
		s.shadow_enabled = true
		add_child(s)
		s.look_at_from_position(l[0], Vector3(0, 1.0, 0))
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	fl.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.11, 0.115, 0.125)
	fl.material_override = mt
	add_child(fl)
	add_child(cam)
	var n := 0
	for shot in args.slice(1):
		var p := shot.split(":")
		var c := p[0].split("@")
		var who := p[2].split(",") if p.size() > 2 and p[2] != "" else PackedStringArray(["0"])
		var marks := p[3].split_floats(",") if p.size() > 3 else PackedFloat64Array([0.25, 0, 0, 0, 0])
		var people: Array[Actor] = []
		for i in who.size():
			people.append(_make(who[i]))
			add_child(people[i])
			people[i].position.x = (i - (who.size() - 1) * 0.5) * (0.42 if p[1] == "heads" else 0.95)
			people[i].set_marks(marks[0], marks[1], marks[2], marks[3], marks[4])
			people[i].play(c[0], 0.0)
			people[i].anim.seek(float(c[1]), true)
			people[i].anim.pause()
			people[i]._next_blink = 99.0
			for _k in 30:
				people[i]._process(0.05)
				people[i]._blink = 0.0
		var v: Array = VIEWS[p[1]]
		cam.fov = v[2]
		cam.look_at_from_position(v[0], v[1])
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/p%02d.png" % [out, n])
		n += 1
		for a in people:
			a.queue_free()
	get_tree().quit()

func _make(id: String) -> Actor:
	if id.begins_with("c"):
		return Actor.crew(Data.staff[id.substr(1)].look if Data.staff.has(id.substr(1)) else {"skin": "c08a64", "hair": "2b1a12"}, Color("a3231a"), Color("22242a"))
	var i := int(id)
	return Actor.fighter({"skin": SKINS[i % 7], "hair": HAIRS[i % 7], "shorts": ["8f1410", "0f2f6e", "1b1c20", "1f5a3a", "b07a14", "4b1f5e"][i % 6],
		"beard": [0.35, 0.0, 0.9, 0.5, 0.0, 0.7, 0.2][i % 7], "style": [2, 3, 5, 1, 4, 0, 6][i % 7], "bulk": [1.0, 1.05, 0.95, 1.02, 0.97, 1.08, 1.0][i % 7], "height": 1.0, "design": i % 4})
