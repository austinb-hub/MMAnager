class_name HeavyBag
extends Node3D
## A heavy bag that really hangs: one rigid body on a chain, pushed by whatever fists and feet
## touch it. Looks (size, colours) come from the model; everything below is the feel.

signal struck(power: float)           ## 0 for a tap, 1 for a full kick

const HOOK := 3.3                     ## height of the ceiling hook
const STEP := 1.0 / 480.0             ## fixed, so the swing is the same on slow PCs
const DENTS := 8                      ## same as in bag.gdshader

# ---- feel
const MASS := 125.0
const STIFF := 15000.0                ## N per metre the filling pushes back
const SOAK := 220.0                   ## N per m/s, the thud. Higher feels deader
const GRIP := 0.45                    ## glove friction, twists the bag on hooks
const AIR := 1.5                     ## how fast swinging dies, per second
const CREAK := 3.2                    ## how fast tilting and twisting dies, per second
const UNTWIST := 3.0                  ## chain winding back, Nm per radian
const BELLY := 26.0                   ## how fast the filling wobbles, rad/s
const BELLY_DAMP := 0.28
const BELLY_MASS := 45.0
const KEEP := 0.5                     ## part of a dent the leather holds on to
const FILL_FAST := 0.07               ## seconds
const FILL_SLOW := 0.9

const SINK := 0.082                   ## how deep a strike goes at its deepest

## Parts that can hit: bone, offset from the bone, radius, most force in N.
const PARTS := [
	["hand_l", Vector3(0, 0.090, -0.008), 0.052, 1300.0],      # closed fist
	["hand_r", Vector3(0, 0.090, -0.008), 0.052, 1300.0],
	["foot_r", Vector3(0, -0.035, 0.115), 0.045, 2600.0],      # ball of the foot
	["foot_r", Vector3(0, -0.015, 0.030), 0.045, 2600.0],      # instep
	["shin2_r", Vector3(0, 0.090, -0.010), 0.050, 2600.0],     # lower shin
	["foot_l", Vector3(0, -0.035, 0.115), 0.045, 600.0],      # the front kick is thrown with the left
	["foot_l", Vector3(0, -0.015, 0.030), 0.045, 600.0],
]
## When a strike gets to the bag, where that is not the hit time of the clip: this foot is out
## early and waits there for a man to walk onto it.
const LANDS := {"front_kick": 0.37}
static var _reach := {}               ## what reach() has measured so far

var radius: float
var half: float                       ## half the height of the leather part
var hitter: Actor:
	set(v):
		if v == hitter:
			return
		_last.clear()
		if is_instance_valid(hitter):
			hitter.layer.modification_processed.disconnect(_feel)
		hitter = v
		if v:
			v.layer.modification_processed.connect(_feel)

var _body := Node3D.new()
var _chain := Node3D.new()
var _mat := ShaderMaterial.new()
var _apex: float                      ## where the straps meet, above the centre
var _rope: float
var _home: Vector3
var _p: Vector3
var _v := Vector3.ZERO
var _r := Basis.IDENTITY
var _w := Vector3.ZERO
var _inertia: Vector3
var _bend := Vector3.ZERO
var _bend_v := Vector3.ZERO
var _left := 0.0
var _last := {}                       ## part -> where it was last frame
var _touch := {}                      ## part -> dent it is making
var _dents: Array[Dictionary] = []
var _next := 0

static func make(model: String) -> HeavyBag:
	var b := HeavyBag.new()
	b._build(load("res://assets/models/%s.glb" % model).instantiate())
	return b

func _build(m: Node3D) -> void:
	add_child(_body)
	add_child(_chain)
	var parts := {}
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		parts[String(n.name)] = n
	var leather: MeshInstance3D = parts["x"]
	var box := leather.mesh.get_aabb().size
	radius = box.x * 0.5
	half = box.y * 0.5
	_home = leather.position
	_p = _home
	_apex = parts["x_003"].position.y - _home.y
	_rope = HOOK - _home.y - _apex
	_inertia = Vector3.ONE * MASS * (3.0 * radius * radius + 4.0 * half * half) / 12.0
	_inertia.y = MASS * radius * radius * 0.5
	for id in ["c", "c_001", "c_002", "c_003", "x_003"]:
		var n: MeshInstance3D = parts[id]
		n.owner = null
		n.reparent(_body, false)
		n.position -= _home
	var skin := MeshInstance3D.new()
	skin.mesh = _leather_mesh()
	skin.material_override = _mat
	skin.extra_cull_margin = 0.1
	_body.add_child(skin)
	_mat.shader = preload("res://gym/bag.gdshader")
	_mat.set_shader_parameter("color", _color(leather))
	_mat.set_shader_parameter("rough", leather.mesh.surface_get_material(0).roughness)
	_mat.set_shader_parameter("band_color", _color(parts["x_001"]))
	_mat.set_shader_parameter("band_y", _home.y - parts["x_001"].position.y)
	_mat.set_shader_parameter("half_height", half)
	if parts.has("x_004"):
		_mat.set_shader_parameter("stripe", parts["x_004"].mesh.get_aabb().size.y * 0.5)
		_mat.set_shader_parameter("stripe_color", _color(parts["x_004"]))
	_links(parts["x_003"].mesh.surface_get_material(0))
	m.free()
	for i in DENTS:
		_dents.append({"at": Vector3.ZERO, "push": Vector3.ZERO, "now": 0.0, "kept": 0.0, "crease": 0.0, "size": 0.08})
	_show()

func _color(n: MeshInstance3D) -> Color:
	return (n.mesh.surface_get_material(0) as BaseMaterial3D).albedo_color

## A barrel with enough points for a dent to have a shape.
func _leather_mesh() -> ArrayMesh:
	const AROUND := 72
	const CORNER := 0.035
	var ring: Array[Vector3] = [Vector3(0.0, half, 0.0)]       # radius, height, tilt of the normal
	for i in 6:
		var a := i / 5.0 * PI / 2.0
		ring.append(Vector3(radius - CORNER + CORNER * sin(a), half - CORNER + CORNER * cos(a), PI / 2.0 - a))
	ring[0].z = PI / 2.0
	var rows := int((half - CORNER) * 2.0 / 0.015)
	for i in range(1, rows):
		ring.append(Vector3(radius, lerpf(half - CORNER, CORNER - half, float(i) / rows), 0.0))
	for i in range(6, -1, -1):
		ring.append(Vector3(ring[i].x, -ring[i].y, -ring[i].z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ring:
		for k in AROUND + 1:
			var d := Vector3(cos(TAU * k / AROUND), 0.0, sin(TAU * k / AROUND))
			st.set_normal(d * cos(r.z) + Vector3.UP * sin(r.z))
			st.add_vertex(d * r.x + Vector3.UP * r.y)
	for j in ring.size() - 1:
		for k in AROUND:
			var a := j * (AROUND + 1) + k
			var b := a + AROUND + 1
			for i in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(i)
	return st.commit()

func _links(metal: Material) -> void:
	const PITCH := 0.036
	var t := TorusMesh.new()
	t.inner_radius = 0.009
	t.outer_radius = 0.017
	t.rings = 14
	t.ring_segments = 8
	t.material = metal
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = t
	mm.instance_count = int(_rope / PITCH) + 1
	for i in mm.instance_count:
		# The ring lies flat: stand it up, stretch it, and turn every other one.
		var b := Basis(Vector3.UP, PI / 2.0 * (i % 2)) * Basis.from_scale(Vector3(1.0, 1.55, 1.0)) * Basis(Vector3.RIGHT, PI / 2.0)
		mm.set_instance_transform(i, Transform3D(b, Vector3(0.0, -PITCH * (i + 0.5), 0.0)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	_chain.add_child(n)

static func lands(a: Actor, move: String) -> float:
	return LANDS.get(move, a.hit_time(move))

func touched() -> bool:
	return not _touch.is_empty()

## Where this strike lands for this fighter: x is how far from the middle of the
## bag to stand, y how high it lands. Read from the animation, so new models and moves just work.
func reach(a: Actor, move: String) -> Vector2:
	var key := [move, radius]
	if not _reach.has(key):
		var best := Vector2.ZERO
		var hit := lands(a, move)
		a.play(move, 0.0)
		# only around the moment it lands: a kick reaches further on its way down, but that is not the hit
		for i in 9:
			a.anim.seek(clampf(hit + (i - 4) * 0.01, 0.0, a.length(move) - 0.001), true)
			for part in PARTS:
				var at := a.skeleton.get_bone_global_pose(a.skeleton.find_bone(part[0])) * Vector3(part[1])
				var gap: float = radius + part[2] - SINK
				if absf(at.x) < gap and absf(at.y - _home.y) < half:
					var d := at.z + sqrt(gap * gap - at.x * at.x)
					if d > best.x:
						best = Vector2(d, at.y)
		_reach[key] = best
	return _reach[key] * a.skeleton.global_basis.get_scale().y

## Middle of the bag at this height, in the world.
func centre_at(height: float) -> Vector3:
	var up := _r.y
	return to_global(_p + up * ((height - _p.y) / up.y))

func _process(delta: float) -> void:
	if hitter == null or not hitter.is_visible_in_tree():
		_last.clear()
		advance(minf(delta, 0.1), [])
		_show()

## Called when the hitter's pose for this frame is final: blended, stepped and aimed, as it will be seen.
func _feel() -> void:
	if not hitter.is_visible_in_tree():
		return
	var touching := []
	var sk := hitter.skeleton
	for i in PARTS.size():
		var at := to_local(sk.global_transform * (sk.get_bone_global_pose(sk.find_bone(PARTS[i][0])) * Vector3(PARTS[i][1])))
		touching.append({"id": i, "from": _last.get(i, at), "to": at, "r": PARTS[i][2], "max": PARTS[i][3]})
		_last[i] = at
	advance(minf(get_process_delta_time(), 0.1), touching)
	_show()

## Moves the bag on by `delta` while each part travels from `from` to `to`.
func advance(delta: float, parts: Array) -> void:
	_left += delta
	var steps := int(_left / STEP)
	if steps == 0:
		return
	_left -= steps * STEP
	for s in steps:
		var force := Vector3(0.0, -9.81 * MASS, 0.0)
		var torque := _r.y * (-UNTWIST * atan2(-_r.x.z, _r.x.x))
		var belly := Vector3.ZERO
		for part in parts:
			var v: Vector3 = (part.to - part.from) / delta
			var f := _press(part, part.from.lerp(part.to, (s + 1.0) / steps), v)
			if f != Vector3.ZERO:
				var arm: Vector3 = part.from.lerp(part.to, (s + 1.0) / steps) - _p
				force += f
				torque += arm.cross(f)
				belly += _r.inverse() * f
		_bend_v += (belly / BELLY_MASS - _bend * BELLY * BELLY - _bend_v * 2.0 * BELLY_DAMP * BELLY) * STEP
		_bend_v.y = 0.0
		_bend += _bend_v * STEP
		_v += force / MASS * STEP
		_w += _spin(torque) * STEP
		_hang()
		_v *= 1.0 - AIR * STEP
		_w *= 1.0 - CREAK * STEP
		_p += _v * STEP
		if _w.length_squared() > 1e-12:
			_r = (Basis(_w.normalized(), _w.length() * STEP) * _r).orthonormalized()
	for id in _touch.keys():
		if _touch[id].fresh:
			_touch[id].fresh = false
		else:
			_touch.erase(id)
	var held := _touch.values().map(func(t: Dictionary) -> int: return t.dent)
	for i in DENTS:
		var d := _dents[i]
		if i in held:
			d.crease = move_toward(d.crease, 0.35, delta * 5.0)
			continue
		d.now *= exp(-delta / FILL_FAST)
		d.kept *= exp(-delta / FILL_SLOW)
		# Leather bunches up as the fist leaves, then smooths out.
		d.crease = lerpf(d.crease, clampf(d.kept / 0.032, 0.0, 1.0), 1.0 - exp(-delta / 0.05))

func _spin(torque: Vector3) -> Vector3:
	return _r * ((_r.inverse() * torque) / _inertia)

## The chain can go slack but never longer.
func _hang() -> void:
	var arm := _r.y * _apex
	var line := _p + arm - Vector3(0.0, HOOK, 0.0)
	var n := line.normalized()
	var speed := (_v + _w.cross(arm)).dot(n) + 0.15 * (line.length() - _rope) / STEP
	if speed <= 0.0:
		return
	var turn := arm.cross(n)
	var pull := -speed / (1.0 / MASS + turn.dot(_spin(turn)))
	_v += n * pull / MASS
	_w += _spin(turn * pull)

## Force from one fist or foot at `at`, moving at `v`. Zero when it is not touching.
func _press(part: Dictionary, at: Vector3, v: Vector3) -> Vector3:
	var q := _r.inverse() * (at - _p)
	var y := q.y / half
	if absf(y) > 1.0:
		return Vector3.ZERO
	var flat := Vector3(q.x, 0.0, q.z) - _bend * (1.0 - y * y)
	var away := flat.length()
	var deep: float = radius + part.r - away
	if deep <= 0.0 or away < 0.001:
		return Vector3.ZERO
	var inward := -flat / away
	var dir := _r * inward
	var rel := v - (_v + _w.cross(at - _p))
	var closing := rel.dot(dir)
	var push := clampf(STIFF * deep + SOAK * closing, 0.0, part.max)
	var slide := rel - dir * closing
	var rub := slide.normalized() * minf(GRIP * push, slide.length() * 200.0)
	_mark(part, Vector3(-inward.x * radius, q.y, -inward.z * radius), inward, deep, closing)
	return dir * push + rub

func _mark(part: Dictionary, at: Vector3, inward: Vector3, deep: float, closing: float) -> void:
	if not _touch.has(part.id):
		_touch[part.id] = {"dent": _next, "fresh": true}
		_dents[_next].kept = 0.0
		_dents[_next].crease = 0.0
		_next = (_next + 1) % DENTS
		# A kick lands with foot and shin together, but it is one thud.
		if closing > 0.8 and _touch.size() == 1:
			struck.emit(clampf(closing / 10.0, 0.0, 1.0))
	_touch[part.id].fresh = true
	var d := _dents[_touch[part.id].dent]
	d.at = at
	d.push = inward
	d.now = deep
	d.kept = maxf(d.kept, minf(deep, 0.07) * KEEP)
	d.size = part.r * 1.75

func _show() -> void:
	_body.transform = Transform3D(_r, _p)
	var top := _p + _r.y * _apex
	var hook := Vector3(0.0, HOOK, 0.0)
	var up := (hook - top).normalized()
	_chain.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), hook)
	var at := PackedVector4Array()
	var push := PackedVector4Array()
	var crease := PackedFloat32Array()
	for d in _dents:
		at.append(Vector4(d.at.x, d.at.y, d.at.z, d.size))
		push.append(Vector4(d.push.x, d.push.y, d.push.z, maxf(d.now, d.kept)))
		crease.append(d.crease)
	_mat.set_shader_parameter("dent_at", at)
	_mat.set_shader_parameter("dent_push", push)
	_mat.set_shader_parameter("dent_crease", crease)
	_mat.set_shader_parameter("bend", _bend)
