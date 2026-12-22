class_name Arena
extends Node3D
## Cage, canvas, crowd, lights and the poster print over them. set_excitement() makes the crowd react.
## Everything outside the cage is printed in one ink; a title fight blacks it out and adds beams.

const RADIUS := 4.6
const SIDES := 10

var env: Environment
var title := false            ## set before adding to the scene
var org := {}                 ## the promotion, from data/orgs.json. Set before adding too
var crowd := Crowd.new()
var _excite := 0.15
var _target := 0.15
var _hit: MeshInstance3D

func _ready() -> void:
	_cage()
	_floor()
	_fence()
	crowd.title = title
	add_child(crowd)
	_backdrop()
	_lights()
	_environment()
	_print()

func _process(delta: float) -> void:
	_excite = lerpf(_excite, _target, 1.0 - exp(-delta * 3.0))
	_target = lerpf(_target, 0.15, 1.0 - exp(-delta * 0.5))
	crowd.set_excite(_excite)

func set_excitement(v: float) -> void:
	_target = maxf(_target, v)

## Swaps the picture for the impact frame, burst at that point of the screen (0 to 1), until impact_off().
func impact(at: Vector2) -> void:
	var mat := _hit.material_override as ShaderMaterial
	mat.set_shader_parameter("at", at)
	mat.set_shader_parameter("turn", randf() * TAU)
	_hit.visible = true

func impact_off() -> void:
	_hit.visible = false

func _corner(i: float) -> Vector3:
	var a := (i + 0.5) * TAU / SIDES
	var r := RADIUS / cos(PI / SIDES)
	return Vector3(cos(a) * r, 0, -sin(a) * r)

## The cage, with its red and blue post pads reprinted in the arena's one ink.
func _cage() -> void:
	var cage: Node3D = preload("res://assets/models/arena_cage.glb").instantiate()
	add_child(cage)
	print_flat(cage)
	var pad := ink(Color("3a3029") if title else Color("8c2a1c"))
	for m: MeshInstance3D in cage.find_children("*", "MeshInstance3D", true, false):
		if (m.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.s > 0.7:
			m.set_surface_override_material(0, pad)

static func ink(c: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://fight/prop.gdshader")
	mat.set_shader_parameter("color", c)
	return mat

## Reprints a model in flat ink, keeping its own colours.
static func print_flat(model: Node) -> void:
	var all := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		all.append(model)
	for m: MeshInstance3D in all:
		for i in m.mesh.get_surface_count():
			var was := m.mesh.surface_get_material(i) as StandardMaterial3D
			m.set_surface_override_material(i, ink(was.albedo_color if was and was.albedo_color.get_luminance() > 0.12 else Crowd.tone(1.0)))

func _floor() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		for p in [Vector3.ZERO, _corner(i + 1), _corner(i)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x, p.z) / 9.9 + Vector2(0.5, 0.5))
			st.add_vertex(p)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://fight/canvas.gdshader")
	var look: Dictionary = org.get("mat", Data.orgs[1].mat)
	mat.set_shader_parameter("art", load("res://assets/textures/mats/%s.png" % org.get("id", "ironworks")))
	mat.set_shader_parameter("paper", Color(String(look.paper)).darkened(0.05 if title else 0.0))
	mat.set_shader_parameter("first", Color(String(look.ink)))
	mat.set_shader_parameter("second", Color(String(look.second)))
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
	mat.set_shader_parameter("wire", Color("3a3029") if title else Crowd.tone(1.0))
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
	lamp.albedo_color = Color("e2a832")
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

## One light, only for cast shadows. The shaders do the rest, see poster.gdshaderinc.
func _lights() -> void:
	var l := DirectionalLight3D.new()
	l.shadow_enabled = true
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = 14.0
	l.shadow_blur = 0.6
	add_child(l)
	l.look_at_from_position(Vector3(1.6, 7.4, 2.6), Vector3.ZERO)
	for i in 3:
		var t: Node3D = preload("res://assets/models/truss.glb").instantiate()
		t.position = Vector3(0, 7.6, -4.2 + i * 4.2)
		add_child(t)
		print_flat(t)
		for m: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## No tonemapping, glow or fog, so every ink comes out exactly as it was mixed.
func _environment() -> void:
	env = flat_environment(Crowd.tone(1.0))
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)

static func flat_environment(ground: Color) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = ground
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	return e

## A sheet over the whole picture, drawn after everything in it.
static func overlay(shader: Shader, order: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("ink", Crowd.tone(1.0))
	mat.render_priority = order
	var m := MeshInstance3D.new()
	m.mesh = QuadMesh.new()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 16384.0
	return m

## The black lines round everything.
static func lines() -> MeshInstance3D:
	return overlay(preload("res://fight/outline.gdshader"), 10)

## Paper and press marks, under the interface.
static func press_sheet(specks := 0.35) -> CanvasLayer:
	var sheet := ColorRect.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.material = ShaderMaterial.new()
	(sheet.material as ShaderMaterial).shader = preload("res://fight/press.gdshader")
	(sheet.material as ShaderMaterial).set_shader_parameter("specks", specks)
	var under := CanvasLayer.new()
	under.layer = -1
	under.add_child(sheet)
	return under

func _print() -> void:
	add_child(lines())
	_hit = overlay(preload("res://fight/impact.gdshader"), 9)        # under the lines
	(_hit.material_override as ShaderMaterial).set_shader_parameter("paper", Crowd.PAPER)
	(_hit.material_override as ShaderMaterial).set_shader_parameter("blood", Color("c4120f"))
	_hit.visible = false
	add_child(_hit)
	add_child(press_sheet())
