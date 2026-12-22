class_name Arena
extends Node3D
## Cage, canvas, crowd and lights. set_excitement() makes the crowd react.
## Everything outside the cage is printed in one ink; a title fight blacks it out and adds beams.

const RADIUS := 4.6
const SIDES := 10

var env: Environment
var title := false            ## set before adding to the scene
var crowd := Crowd.new()
var _excite := 0.15
var _target := 0.15

func _ready() -> void:
	_cage()
	_floor()
	_fence()
	crowd.title = title
	add_child(crowd)
	_backdrop()
	_lights()
	_environment()

func _process(delta: float) -> void:
	_excite = lerpf(_excite, _target, 1.0 - exp(-delta * 3.0))
	_target = lerpf(_target, 0.15, 1.0 - exp(-delta * 0.5))
	crowd.set_excite(_excite)

func set_excitement(v: float) -> void:
	_target = maxf(_target, v)

func _corner(i: float) -> Vector3:
	var a := (i + 0.5) * TAU / SIDES
	var r := RADIUS / cos(PI / SIDES)
	return Vector3(cos(a) * r, 0, -sin(a) * r)

## The cage, with its red and blue post pads reprinted in the arena's one ink.
func _cage() -> void:
	var cage: Node3D = preload("res://assets/models/arena_cage.glb").instantiate()
	add_child(cage)
	var pad := StandardMaterial3D.new()
	pad.albedo_color = Color("3a3029") if title else Color("8c2a1c")
	pad.roughness = 0.6
	for m: MeshInstance3D in cage.find_children("*", "MeshInstance3D", true, false):
		if (m.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.s > 0.7:
			m.material_override = pad

func _floor() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		for p in [Vector3.ZERO, _corner(i + 1), _corner(i)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x, p.z) / 9.9 + Vector2(0.5, 0.5))
			st.add_vertex(p)
	st.generate_tangents()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/textures/canvas.png")
	mat.albedo_color = Color(0.50, 0.51, 0.53)
	mat.normal_enabled = true
	mat.normal_texture = preload("res://assets/textures/rubber_n.png")
	mat.normal_scale = 0.35
	mat.roughness = 0.72
	mat.metallic_specular = 0.3
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	add_child(m)

func _fence() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a := _corner(i)
		var b := _corner(i + 1)
		var w := a.distance_to(b)
		var n := -(a + b).normalized()
		for v in [[a, 0.0, 0.0], [b, w, 0.0], [b, w, 1.8], [a, 0.0, 0.0], [b, w, 1.8], [a, 0.0, 1.8]]:
			st.set_normal(n)
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0] + Vector3.UP * v[2])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://fight/fence.gdshader")
	mat.set_shader_parameter("wire", Color("544938") if title else Crowd.tone(1.0))
	mat.set_shader_parameter("wash", Crowd.tone(1.0 if title else 0.65))
	mat.render_priority = 1        # in front of the beams
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

## The wall behind the stands, and the lamps' beams on a title night.
func _backdrop() -> void:
	var wall := CylinderMesh.new()
	wall.top_radius = 22.0
	wall.bottom_radius = 22.0
	wall.height = 30.0
	wall.cap_top = false
	wall.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://fight/backdrop.gdshader")
	mat.set_shader_parameter("ground", Crowd.tone(1.0 if title else 0.0))
	mat.set_shader_parameter("ink", Crowd.tone(1.0))
	mat.set_shader_parameter("strength", 0.0 if title else 1.0)
	_flat(wall, mat).position.y = 12.0
	if not title:
		return
	# Bright against the dark, thinning out so the people in it still show.
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.22, 0.32, 0.5]
	fade.colors = [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0)]
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill_to = Vector2(0, 1)
	var lamp := Crowd.flat()
	lamp.albedo_color = Color("cd9034")
	lamp.albedo_texture = tex
	lamp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lamp.cull_mode = BaseMaterial3D.CULL_BACK
	for i in 7:
		var a := TAU * i / 7.0
		var from := Vector3(cos(a) * 15.0, 10.5, sin(a) * 15.0)
		var to := Vector3(cos(a + 0.22) * 7.0, -0.6, sin(a + 0.22) * 7.0)
		var beam := CylinderMesh.new()
		beam.top_radius = 0.25
		beam.bottom_radius = 1.5
		beam.height = from.distance_to(to)
		beam.cap_top = false
		beam.cap_bottom = false
		var m := _flat(beam, lamp)
		m.position = (from + to) * 0.5
		m.quaternion = Quaternion(Vector3.UP, (from - to).normalized())

func _flat(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func spot(pos: Vector3, to: Vector3, color: Color, energy: float, angle: float, shadow := false, fog := 1.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.spot_angle = angle
	l.spot_range = 18.0
	l.spot_attenuation = 0.7
	l.shadow_enabled = shadow
	l.shadow_blur = 1.6
	l.light_size = 0.35
	l.light_volumetric_fog_energy = fog
	add_child(l)
	l.look_at_from_position(pos, to, Vector3.RIGHT if absf((to - pos).normalized().y) > 0.98 else Vector3.UP)
	return l

func _lights() -> void:
	spot(Vector3(1.2, 7.4, 4.6), Vector3(0, 0.6, 0), Color("fff0dc"), 6.4, 34.0, true, 0.7)
	spot(Vector3(-4.8, 6.8, -3.2), Vector3(0, 0.9, 0), Color("a9c4ff"), 6.2, 34.0, true, 0.9)
	spot(Vector3(4.8, 6.6, -3.8), Vector3(0, 0.9, 0), Color("ffc49a"), 5.6, 34.0, false, 0.9)
	spot(Vector3(0, 7.8, 0), Vector3(0, 0, 0), Color("ffffff"), 2.2, 42.0, false, 0.5)
	for i in 3:
		var t: Node3D = preload("res://assets/models/truss.glb").instantiate()
		t.position = Vector3(0, 7.6, -4.2 + i * 4.2)
		add_child(t)

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.007, 0.011)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.56, 0.70)
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 5.0
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = true
	env.ssil_intensity = 0.7
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.35
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.75, 0.80, 0.90)
	env.volumetric_fog_length = 26.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.06
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)
