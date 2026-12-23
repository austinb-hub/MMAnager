class_name Studio
extends SubViewportContainer
## A small stage for showing one fighter in 3D inside a menu.

var actor: Actor
var _vp: SubViewport
var _cam: Camera3D

static func make(look: Dictionary, w: float, h: float, close := false, clip := "stand", rival := false) -> Studio:
	var s := Studio.new()
	s.stretch = true
	s.custom_minimum_size = Vector2(w, h)
	s.size = Vector2(w, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._setup(look, close, clip)
	if rival:
		s.actor.corner(Lamps.BLUE)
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
	var we := WorldEnvironment.new()
	we.environment = Arena.flat_environment(Color(0, 0, 0, 0))
	_vp.add_child(we)
	var lamps := Lamps.new()
	lamps.detail = 4096
	lamps.cone = 13.0
	lamps.middle.y = 1.05
	_vp.add_child(lamps)
	_vp.add_child(Arena.lines())
	ready.connect(func() -> void: actor.play(clip, 0.0, 1.0, randf() * 0.5))
