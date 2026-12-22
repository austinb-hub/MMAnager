class_name Arena
extends Node3D
## Cage, canvas, crowd and lights. set_excitement() makes the crowd react.

const RADIUS := 4.6
const SIDES := 10

var env: Environment
var _crowd_mats: Array[ShaderMaterial] = []
var _excite := 0.15
var _target := 0.15
var _flash: Array[OmniLight3D] = []

func _ready() -> void:
	add_child(preload("res://assets/models/arena_cage.glb").instantiate())
	_floor()
	_fence()
	_crowd()
	_lights()
	_environment()

func _process(delta: float) -> void:
	_excite = lerpf(_excite, _target, 1.0 - exp(-delta * 3.0))
	_target = lerpf(_target, 0.15, 1.0 - exp(-delta * 0.5))
	for m in _crowd_mats:
		m.set_shader_parameter("excite", _excite)
	for f in _flash:
		f.light_energy = maxf(0.0, f.light_energy - delta * 60.0)
		if randf() < delta * (0.10 + _excite * 1.6):
			f.light_energy = 7.0

func set_excitement(v: float) -> void:
	_target = maxf(_target, v)

func _corner(i: float) -> Vector3:
	var a := (i + 0.5) * TAU / SIDES
	var r := RADIUS / cos(PI / SIDES)
	return Vector3(cos(a) * r, 0, -sin(a) * r)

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
			st.set_uv(Vector2(v[1], v[2]) / 0.26)
			st.add_vertex(v[0] + Vector3.UP * v[2])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/textures/fence.png")
	mat.albedo_color = Color(0.55, 0.57, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.5
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func _crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var spots: Array[Transform3D] = []
	var cols: Array[Color] = []
	var clothes := ["2b2f3d", "3a2f33", "1d2436", "40342f", "263238", "4a2326", "22384a", "57504a", "15171c"]
	var skins := ["b98a68", "8a5a3e", "d0a488", "5a3a2a", "c79878"]
	var heads: Array[Color] = []
	for row in 13:
		var r := 7.4 + row * 0.95
		var y := -0.75 + row * 0.42
		var n := int(TAU * r / 0.68)
		for i in n:
			if rng.randf() < 0.07:
				continue
			var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / n
			var p := Vector3(cos(a) * r, y + rng.randf_range(-0.05, 0.07), sin(a) * r)
			spots.append(Transform3D(Basis(Vector3.UP, -a - PI / 2.0).scaled(Vector3.ONE * rng.randf_range(0.92, 1.06)), p))
			var phase := rng.randf()
			var c := Color(String(clothes[rng.randi() % clothes.size()]))
			cols.append(Color(c.r, c.g, c.b, phase))
			var s := Color(String(skins[rng.randi() % skins.size()]))
			heads.append(Color(s.r, s.g, s.b, phase))
	var body := CapsuleMesh.new()
	body.radius = 0.24
	body.height = 0.95
	body.radial_segments = 8
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.115
	head.height = 0.26
	head.radial_segments = 8
	head.rings = 5
	for part in [[body, cols, 0.55, 0.02], [head, heads, 1.17, 0.03]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = part[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i].translated_local(Vector3(0, part[2], 0)))
			mm.set_instance_custom_data(i, part[1][i])
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://fight/crowd.gdshader")
		mat.set_shader_parameter("glow", part[3])
		_crowd_mats.append(mat)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	for i in 5:
		var l := OmniLight3D.new()
		var a := rng.randf() * TAU
		l.position = Vector3(cos(a) * 10.0, 2.4, sin(a) * 10.0)
		l.omni_range = 3.5
		l.light_energy = 0.0
		l.light_color = Color(0.85, 0.92, 1.0)
		add_child(l)
		_flash.append(l)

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
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var c := Color("c4302b") if i % 2 == 0 else Color("2457b8")
		spot(Vector3(cos(a) * 7.0, 8.4, sin(a) * 7.0), Vector3(cos(a) * 12.5, 1.0, sin(a) * 12.5), c, 9.0, 26.0, false, 3.0)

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
