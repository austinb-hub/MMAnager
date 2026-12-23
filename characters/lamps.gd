class_name Lamps
extends Node3D
## The lamps on people, and on nothing else: a white key, and an edge light in the colour of each man's corner.
## They hang round `middle` as the camera sees it, so the light is good from every side and after every cut.

## Render layers of people. Actor.corner() puts somebody on one; only that corner's edge light reaches him.
const RED := 1 << 4
const BLUE := 1 << 5
const STAFF := 1 << 6
const PEOPLE := RED | BLUE | STAFF
## who a lamp lights, its colour, and where it hangs: right, up, toward the camera
const HANG := [
	[PEOPLE, "fff0dc", Vector3(-4.4, 4.5, 2.5)],
	[RED, "ff3414", Vector3(-3.6, 2.3, -5.0)],
	[BLUE, "2f74ff", Vector3(3.6, 2.3, -5.0)],
	[STAFF, "ffa028", Vector3(2.4, 2.7, -5.0)],
]

var middle := Vector3(0, 0.9, 0)
var cone := 34.0             ## half the width of the light, degrees. Wider reaches more people with coarser shadows
var detail := 8192           ## size of the shadow picture all four share

func _ready() -> void:
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	get_viewport().positional_shadow_atlas_size = maxi(get_viewport().positional_shadow_atlas_size, detail)
	for q in 3:                              # a quarter of the picture for each of three lamps, the rest share the last
		get_viewport().set_positional_shadow_atlas_quadrant_subdiv(q, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	get_viewport().set_positional_shadow_atlas_quadrant_subdiv(3, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	for h in HANG:
		var s := SpotLight3D.new()
		s.light_color = Color(String(h[1]))
		s.light_energy = 10.0
		s.light_cull_mask = h[0]
		s.shadow_caster_mask = PEOPLE        # walls and the cage do not shade anybody
		s.spot_range = 24.0
		s.spot_angle = cone
		s.spot_attenuation = 0.2
		s.spot_angle_attenuation = 0.1
		s.light_size = 0.16
		s.shadow_enabled = true
		# far enough off the skin that he does not shade himself in ragged patches: that is left to the shape
		s.shadow_bias = 0.10
		s.shadow_normal_bias = 1.0
		s.shadow_blur = 3.0
		add_child(s)
	_hang()

func _process(_delta: float) -> void:
	_hang()

func _hang() -> void:
	var cam := get_viewport().get_camera_3d()
	var right := Vector3.RIGHT
	if cam:
		right = Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
	var near := right.cross(Vector3.UP)
	for i in get_child_count():
		var h: Vector3 = HANG[i][2]
		(get_child(i) as Node3D).look_at_from_position(middle + right * h.x + Vector3.UP * h.y + near * h.z, middle)
