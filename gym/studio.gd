class_name Studio
extends SubViewportContainer
## A small lit stage for showing one fighter in 3D inside a menu.

var actor: Actor
var _vp: SubViewport
var _cam: Camera3D

static func make(look: Dictionary, w: float, h: float, close := false, clip := "stand") -> Studio:
	var s := Studio.new()
	s.stretch = true
	s.custom_minimum_size = Vector2(w, h)
	s.size = Vector2(w, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._setup(look, close, clip)
	return s

func _setup(look: Dictionary, close: bool, clip: String) -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	actor = Actor.fighter(look)
	_vp.add_child(actor)
	actor.rotation.y = 0.35
	actor.set_marks(0.35, 0, 0, 0, 0)
	_cam = Camera3D.new()
	_vp.add_child(_cam)
	if close:
		_cam.fov = 24.0
		_cam.look_at_from_position(Vector3(0.10, 1.60, 1.75), Vector3(0.05, 1.50, 0))
	else:
		_cam.fov = 27.0 if clip != "celebrate" else 33.0
		_cam.look_at_from_position(Vector3(0.0, 1.10, 4.3), Vector3(0, 0.93, 0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.7)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for l in [[Vector3(-1.6, 2.6, 2.6), Color("ffd9ae"), 4.0, true], [Vector3(2.4, 2.2, -1.6), Color("8fb8ff"), 7.0, false], [Vector3(-2.6, 1.9, -1.4), Color("ff8a5c"), 4.0, false]]:
		var s := SpotLight3D.new()
		s.light_color = l[1]
		s.light_energy = l[2]
		s.spot_range = 8.0
		s.spot_angle = 40.0
		s.shadow_enabled = l[3]
		_vp.add_child(s)
		s.look_at_from_position(l[0], Vector3(0, 1.1, 0))
	ready.connect(func() -> void: actor.play(clip, 0.0, 1.0, randf() * 0.5))
