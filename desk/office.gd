class_name Office
extends Node3D
## The office in front of the gym window, in the same world as GymView: the window is a real hole.
## Loads every glb in assets/models/office as it is (they are exported in place). See docs/office_3d.md.

signal rang                   ## the handset rattles: once when somebody calls, then every RING_GAP

const DIR := "res://assets/models/office/"
const LAYER := 2              ## render and physics layer of the office; only the office sun lights it
const SUN := Vector3(0.50, -1.0, -0.42)    ## high, from the left behind the camera
const LAMP_CONE := 59.0       ## half the desk lamp's cone, in degrees
const PHOTOS := 6            ## photos on the corkboard, photo_0 to photo_5
const BILLS := {1: 1, 500: 3, 2000: 6, 6000: 12}    ## cash in dollars -> bundles in the tin from there up, cash_bill_0 to cash_bill_11
const LAMP_REACH := 2.2       ## metres; the pool ends on the desk, short of the side wall
const LIFT := Vector3(0, 0.03, 0)       ## metres a thing rises while the cursor is on it
const LIFTS := {"calendar": Vector3(0.04, 0, 0), "team": Vector3(-0.04, 0, 0), "gym-window": Vector3.ZERO}    ## off its wall, or not at all
const RING_GAP := 14.0        ## seconds between two rattles of the ringing phone
const RING_TILT := 2.5        ## degrees the handset lifts when it rattles
const RING_RED := Color("ff4a2e")    ## the phone's light while it is lit

var hovered := ""             ## the spot under the cursor, which lights up and rises; "" for none
var prints := {}              ## key -> Texture2D drawn over the materials named print_<hex>_<key>
var lamp_on := true:          ## the desk lamp and its pool; off, the whole office prints at night
	set(on):
		lamp_on = on
		_show_lamp()
var phone_ringing := false:   ## somebody is calling: the phone's light blinks and the handset rattles
	set(on):
		if on != phone_ringing:
			_rung = 0.0
		phone_ringing = on
var _rung := 0.0             ## seconds since it started ringing
var _phone_light: MeshInstance3D
var _phone_lit: ShaderMaterial
var _calendar: SubViewport
var _sheets := {}            ## key -> SubViewport of a sheet that lies on the desk, copied into prints[key]
var _printed := {}           ## key -> ShaderMaterial that prints it
var _things := {}            ## spot -> its meshes
var _raised := {}            ## spot -> how far it has risen, 0 to 1
var _pinned := {}            ## photo number -> staff id on it
var _lamp: SpotLight3D
var _inks: Array[ShaderMaterial] = []

func _ready() -> void:
	_calendar = WallCalendar.page_viewport()
	add_child(_calendar)
	prints["calendar"] = _calendar.get_texture()
	var tape := Kit.pic("tv_screen").get_image()
	tape.generate_mipmaps()      # as the photos
	prints["tv"] = ImageTexture.create_from_image(tape)
	_sheets = {"report": FighterReport.page_viewport(), "blueprint": GymPlan.page_viewport()}
	for key: String in _sheets:
		add_child(_sheets[key])
	for f in ResourceLoader.list_directory(DIR):
		if f.ends_with(".glb"):
			var n: Node = load(DIR + f).instantiate()
			add_child(n)
			_dress(n)
	var sun := DirectionalLight3D.new()
	sun.light_cull_mask = LAYER
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 4.0
	sun.shadow_blur = 0.6
	add_child(sun)
	sun.basis = Basis.looking_at(SUN)
	var at := find_child("lamp_light", true, false) as Node3D
	if at:
		_lamp = SpotLight3D.new()
		_lamp.light_cull_mask = LAYER
		_lamp.shadow_enabled = true
		_lamp.spot_range = LAMP_REACH * 1.5      # the light only draws cast shadows; reach is lamp_reach in the shader
		_lamp.spot_attenuation = 0.0
		_lamp.spot_angle = LAMP_CONE + 2.0
		_lamp.spot_angle_attenuation = 0.01
		add_child(_lamp)
		_lamp.global_transform = Transform3D(Basis.looking_at(-at.global_basis.y), at.global_position)    # Blender -Z is glTF -Y
	_show_lamp()
	_print_sheets()
	_pin_photos()
	_fill_tin()
	_phone_light = find_child("phone_light", true, false)
	_phone_lit = ShaderMaterial.new()      # not in _inks: it stays lit when the lamp is off
	_phone_lit.shader = preload("res://desk/office.gdshader")
	_phone_lit.set_shader_parameter("color", RING_RED)
	_phone_lit.set_shader_parameter("glow", true)
	_phone_lit.set_shader_parameter("lamp_on", true)

func _process(delta: float) -> void:
	for spot: String in _things:
		var k := move_toward(_raised.get(spot, 0.0), 1.0 if spot == hovered else 0.0, delta * 8.0)
		if k != _raised.get(spot, 0.0):
			_raised[spot] = k
			for m: MeshInstance3D in _things[spot]:      # only the drawing moves: colliders that rose would slip from under the cursor
				m.set_instance_shader_parameter("hover", smoothstep(0.0, 1.0, k))
	# the light is on for the first half of every second; it covers the dark ink, which stays underneath
	_phone_light.material_override = _phone_lit if phone_ringing and fmod(_rung, 1.0) < 0.5 else null
	if phone_ringing:
		if fmod(_rung, RING_GAP) < delta:
			_rattle()
			rang.emit()
		_rung += delta

## The handset hinges on its back edge, where its origin is, and knocks in the cradle for 0.35 s.
func _rattle() -> void:
	var handset := find_child("phone_handset", true, false) as Node3D
	var tw := create_tween()
	for i in 7:
		tw.tween_property(handset, "rotation:x", deg_to_rad(-RING_TILT) if i % 2 == 0 and i < 6 else 0.0, 0.05)

## Draw what changes with the days, the current fighter and the gym again, pin up the team as it is now, and count the cash.
func refresh() -> void:
	(_calendar.get_node("calendar") as WallCalendar).refresh()
	(_sheets.report.get_node("report") as FighterReport).refresh()
	(_sheets.blueprint.get_node("blueprint") as GymPlan).refresh()
	_print_sheets()
	_pin_photos()
	_fill_tin()

## Copies the flat sheets once they are drawn, with mipmaps: a viewport's own texture has none, and small print turns to noise.
func _print_sheets() -> void:
	await RenderingServer.frame_post_draw
	for key: String in _sheets:
		var pic: Image = _sheets[key].get_texture().get_image()
		pic.generate_mipmaps()
		prints[key] = ImageTexture.create_from_image(pic)
		_printed[key].set_shader_parameter("print", prints[key])

## The head coach on photo_0, then his staff in the order they were hired. Photos nobody needs are hidden.
func _pin_photos() -> void:
	for i in PHOTOS:
		var photo := find_child("photo_%d" % i, true, false) as Node3D
		photo.visible = i < Game.corner.size()
		if photo.visible and _pinned.get(i) != Game.corner[i]:      # a picture takes 5 ms, and refresh() is called a lot
			_pinned[i] = Game.corner[i]
			var pic := Kit.pic("staff_" + Game.corner[i]).get_image()
			pic.generate_mipmaps()       # it hangs far away; without them the faces turn to noise
			var key := "photo_%d" % i
			prints[key] = ImageTexture.create_from_image(pic)
			_printed[key].set_shader_parameter("print", prints[key])

## The bills in the cash tin follow the player's money; in debt it is empty.
func _fill_tin() -> void:
	var bills := 0
	for from: int in BILLS:
		if Game.cash >= from:
			bills = BILLS[from]
	for i: int in BILLS.values().max():
		(find_child("cash_bill_%d" % i, true, false) as Node3D).visible = i < bills

## Poster inks from material names (ink_<hex>, room_<hex>, grain_<hex>_<hex>, print_<hex>[_<key>], glow_<hex>, screen_<hex>_<key>), office layer, a collider on every mesh.
func _dress(root: Node) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.layers = LAYER
		if m.name.begins_with("photo_") and not m.name.ends_with("_pin"):
			m.set_instance_shader_parameter("id", 0.2)      # too flat on the cork for a line, unless it counts as another material
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, _ink(m.mesh.surface_get_material(i)))
		var first := m.mesh.surface_get_material(0).resource_name if m.mesh.surface_get_material(0) else ""
		if first.begins_with("room_") or first.begins_with("glow_") or first.begins_with("screen_"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # or the ceiling shades the whole room, the bulb blocks its own lamp
		var body := StaticBody3D.new()
		body.collision_layer = LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = m.mesh.create_trimesh_shape()
		body.add_child(shape)
		var spot := _spot_of(m)
		body.set_meta("spot", spot)
		if m.name == "window_frame":      # the window itself is a hole, so its frame lights up
			spot = "gym-window"
		if spot != "":
			_things.get_or_add(spot, []).append(m)
			m.set_instance_shader_parameter("lift", LIFTS.get(spot, LIFT))
		m.add_child(body)
		if m.name.begins_with("hit_"):
			m.visible = false

func _spot_of(n: Node) -> String:
	while n:
		if n.name.begins_with("spot_"):
			return n.name.trim_prefix("spot_")
		n = n.get_parent()
	return ""

func _ink(was: Material) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://desk/office.gdshader")
	var p := was.resource_name.split("_", true, 2) if was else PackedStringArray()
	if p.size() > 2 and p[0] == "screen":      # not in _inks: it gives its own light, with the desk lamp off too
		mat.set_shader_parameter("glow", true)
		mat.set_shader_parameter("lamp_on", true)
		mat.set_shader_parameter("print", prints.get(p[2]))
	else:
		_inks.append(mat)
	var c := Color(p[1]) if p.size() > 1 else (was as StandardMaterial3D).albedo_color
	mat.set_shader_parameter("color", c)
	if p.size() > 1 and p[0] == "room":
		mat.set_shader_parameter("shape", 0.6)
	if p.size() > 2 and p[0] == "grain":
		mat.set_shader_parameter("second", Color(p[2]))
		mat.set_shader_parameter("cover", 0.56)
	if p.size() > 1 and p[0] == "glow":
		mat.set_shader_parameter("glow", true)
	if p.size() > 1 and p[0] == "print":
		mat.set_shader_parameter("shape", 0.0)      # paper reads the same on every wall
		if p.size() > 2:
			_printed[p[2]] = mat
			mat.set_shader_parameter("print", prints.get(p[2]))
	return mat

func _show_lamp() -> void:
	if not _lamp:
		return
	_lamp.visible = lamp_on
	for mat in _inks:
		mat.set_shader_parameter("lamp_on", lamp_on)
		mat.set_shader_parameter("lamp_at", _lamp.global_position)
		mat.set_shader_parameter("lamp_dir", -_lamp.global_basis.z)
		mat.set_shader_parameter("lamp_cos", cos(deg_to_rad(LAMP_CONE)))
		mat.set_shader_parameter("lamp_reach", LAMP_REACH)

## Which spot is under this screen point, "" for none. Office meshes without a spot block the ray.
func pick(cam: Camera3D, at: Vector2) -> String:
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 20.0, LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.collider.get_meta("spot") if hit else ""
