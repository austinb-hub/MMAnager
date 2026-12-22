class_name Crowd
extends Node3D
## The audience as cut paper: flat people in three tones, one sheet laid over the next.
## excite (0 to 1) makes them bounce, throw their arms up and take more photos.

const KINDS := 20              ## different people drawn
const ROWS := 13

## One warm ink, thin to solid. tone(0) is the bare backdrop, tone(1) is ink.
## These are mixed to come out right after the arena's tonemapping: on screen they
## read d9992b, b8671f, 74351a, 17120f, and the paper f0e3c4. Remix if that changes.
const RAMP := [[0.0, "c08433"], [0.35, "9e6431"], [0.65, "704631"], [1.0, "322d2b"]]
const PAPER := Color("fadea8")
## Front, middle and back rows for a normal night and for a title fight.
const TONES := {false: [0.97, 0.72, 0.44], true: [0.985, 0.86, 0.74]}

var title := false
var mat := ShaderMaterial.new()

static func tone(t: float) -> Color:
	for i in RAMP.size() - 1:
		if t <= RAMP[i + 1][0]:
			return Color(String(RAMP[i][1])).lerp(Color(String(RAMP[i + 1][1])), inverse_lerp(RAMP[i][0], RAMP[i + 1][0], t))
	return Color(String(RAMP[-1][1]))

func _ready() -> void:
	mat.shader = preload("res://fight/crowd.gdshader")
	mat.set_shader_parameter("paper", tone(0.0) if title else PAPER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var spots := []
	var fills := []
	var edges := []
	for k in KINDS:
		spots.append([])
		fills.append([])
		edges.append([])
	var steps := SurfaceTool.new()
	steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := -1
	for row in ROWS:
		var r := 7.4 + row * 0.95
		var y := -0.75 + row * 0.42
		var band := 0 if row < 3 else 1 if row < 7 else 2
		var base: float = TONES[title][band]
		_step(steps, r + 0.25, y, tone(lerpf(base, 1.0, 0.15)))
		var fill := tone(base - (row % 2) * (0.03 if title else 0.05))
		var edge := tone(base - (row % 2) * 0.04 - 0.17)
		var n := int(TAU * r / 0.68)
		for i in n:
			if rng.randf() < 0.05:
				continue
			var a := TAU * (i + rng.randf_range(-0.22, 0.22)) / n
			var q := r + (i % 2) * 0.16        # neighbours never share a depth
			var p := Vector3(cos(a) * q, y + rng.randf_range(-0.05, 0.05) + (0.13 if rng.randf() < 0.35 else 0.0), sin(a) * q)
			var k := rng.randi() % KINDS
			if k == last:
				k = (k + 1) % KINDS
			last = k
			var s := rng.randf_range(1.0, 1.12)
			var flip := -1.0 if rng.randf() < 0.5 else 1.0
			spots[k].append(Transform3D(Basis.from_scale(Vector3(s * flip, s, s)), p))
			fills[k].append(Color(fill, rng.randf()))
			edges[k].append(Color(edge, rng.randf()))
	for k in KINDS:
		_people(_person(rng, k), spots[k], fills[k], edges[k])
	var m := MeshInstance3D.new()
	m.mesh = steps.commit()
	m.material_override = flat()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func set_excite(v: float) -> void:
	mat.set_shader_parameter("excite", v)

## Unlit colour straight from the vertices.
static func flat() -> StandardMaterial3D:
	var f := StandardMaterial3D.new()
	f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f.vertex_color_use_as_albedo = true
	f.vertex_color_is_srgb = true
	f.disable_fog = true
	f.cull_mode = BaseMaterial3D.CULL_DISABLED
	return f

func _step(st: SurfaceTool, r: float, y: float, c: Color) -> void:
	st.set_color(c)
	for i in 64:
		var a := Vector3(cos(TAU * i / 64.0) * r, 0, sin(TAU * i / 64.0) * r)
		var b := Vector3(cos(TAU * (i + 1) / 64.0) * r, 0, sin(TAU * (i + 1) / 64.0) * r)
		for v in [a + Vector3.UP * (y - 0.5), b + Vector3.UP * (y - 0.5), b + Vector3.UP * (y + 0.52), a + Vector3.UP * (y - 0.5), b + Vector3.UP * (y + 0.52), a + Vector3.UP * (y + 0.52)]:
			st.add_vertex(v)

func _people(mesh: Mesh, at: Array, fill: Array, edge: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_color(i, fill[i])
		mm.set_instance_custom_data(i, edge[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

# ------------------------------------------------------------------ drawing one person, in centimetres
# UV.x says what a point belongs to: 0 lighter paper edge, 1 body, 2 phone screen, 3 camera flash.
# UV2 is how far it moves when the arms go up (or when the flash goes off).

enum {EDGE, BODY, SCREEN, FLASH}

func _person(rng: RandomNumberGenerator, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var woman := rng.randf() < 0.4
	var w := rng.randf_range(19.0, 26.0) * (0.86 if woman else 1.0)
	var lean := rng.randfn(0.0, 2.6)
	var sh := 93.0
	var head := Vector2(lean + rng.randfn(0.0, 1.0), 118.0 + rng.randf_range(-2, 3))
	var hair: String = ["long", "long", "pony", "bun", "bob", "curly"][rng.randi() % 6] if woman else ["crop", "crop", "bald", "quiff", "cap", "cap", "beanie", "afro", "hood", "cowboy"][rng.randi() % 10]
	var s := w * 0.98
	var body := _smooth([[lean - 7, sh + 8], [lean - s * 0.62, sh + 4.5], [lean - s, sh - 3], [lean - s * 1.12, sh - 16], [-w, sh - 48], [-w * 1.05, -25], [w * 1.05, -25], [w, sh - 48], [lean + s * 1.12, sh - 16], [lean + s, sh - 3], [lean + s * 0.62, sh + 4.5], [lean + 7, sh + 8]])
	var parts := [PackedVector2Array([Vector2(lean - 6, sh), Vector2(head.x - 5.6, head.y - 6), Vector2(head.x + 5.6, head.y - 6), Vector2(lean + 6, sh)]),
		_smooth([[-9.4, 3], [-8.8, -5], [-5.6, -11.5], [0, -13.6], [5.6, -11.5], [8.8, -5], [9.4, 3], [7.4, 10], [0, 13], [-7.4, 10]], head)]
	if hair in ["crop", "bald", "quiff", "cap", "cowboy"]:
		for q in [-9.6, 9.6]:
			parts.append(_ring(head + Vector2(q, -1), 2.6, 8))
	match hair:
		"crop":
			parts.append(_smooth([[-9.8, 2], [-9.4, 10], [-5, 14.8], [1, 15.8], [6, 14.2], [9.6, 10], [9.8, 2]], head))
		"quiff":
			parts.append(_smooth([[-10, 2], [-10.6, 11], [-6, 18], [2, 20.5], [9, 18], [11, 11], [10, 3]], head))
		"long":
			parts.append(_smooth([[-11, 5], [-13, -12], [-14, -29], [0, -31], [14, -28], [12.5, -10], [11, 5], [6, 14], [0, 16], [-6, 14]], head))
		"bob":
			parts.append(_smooth([[-11.6, 6], [-13, -6], [-11, -14], [0, -12], [11, -14], [13, -6], [11.6, 6], [6, 14.6], [0, 16], [-6, 14.6]], head))
		"bun":
			parts.append(_smooth([[-9.8, 2], [-9, 10], [0, 15.6], [9, 10], [9.8, 2]], head))
			parts.append(_ring(head + Vector2(1, 19), 5.6, 12))
		"pony":
			parts.append(_smooth([[-9.8, 2], [-9, 10], [0, 15.6], [9, 12], [16, 8], [18, -3], [15, -17], [11, -8], [9, 0]], head))
		"curly":
			for i in 9:
				parts.append(_ring(head + Vector2(13.5, 0).rotated(TAU * i / 9.0) + Vector2(0, -1), 6.6, 8))
		"afro":
			parts.append(_smooth([[-10, 0], [-14.5, 7], [-14, 15], [-9, 22], [0, 25], [9, 22], [14, 15], [14.5, 7], [10, 0]], head))
		"beanie":
			parts.append(_smooth([[-10.8, 4], [-10.6, 12], [-5, 18.5], [1, 20.5], [6, 18], [10.6, 12], [10.8, 4]], head))
		"cap":
			var q := 5.0 if rng.randf() < 0.5 else 0.0
			parts.append(_smooth([[-10.4, 4], [-10, 11], [-6, 16.6], [0, 18], [6, 16.6], [10, 11], [10.4 + q, 6], [11.6 + q * 1.6, 3], [0, 2.4]], head))
		"cowboy":
			parts.append(_smooth([[-22, 9], [-12, 5.4], [0, 5], [12, 5.4], [22, 9], [12, 10.5], [9.4, 12], [8, 21], [3, 19.4], [0, 20.6], [-3, 19.4], [-8, 21], [-9.4, 12], [-12, 10.5]], head))
		"hood":
			parts.append(_smooth([[-13, -16], [-13, -1], [-10, 11], [0, 17.5], [10, 11], [13, -1], [13, -16]], head))
	for p in parts:
		body = _join(body, p)
	_shape(st, body)
	# Arms: where they rest, and where they go when somebody gets dropped.
	var rest: String = "phone" if kind < 2 else ["down", "down", "down", "cross", "cross", "clap", "cup", "fist"][rng.randi() % 8]
	var cheer: String = ["fists", "fists", "open", "open", "one", "head"][rng.randi() % 6]
	var up := sh - 9.0
	for q in [-1.0, 1.0]:
		var a := Vector2(lean + q * s * 0.93, up)
		var low := [a + Vector2(q * 3, -26), a + Vector2(q * 2, -52)]
		match rest:
			"cross":
				low = [a + Vector2(q * 3, -26), Vector2(lean - q * 8, up - 25 - q * 2)]
			"clap":
				low = [a + Vector2(q * 5, -23), Vector2(lean + q * 3, up - 6)]
			"cup":
				low = [a + Vector2(q * 9, -6), head + Vector2(q * 10, -9)]
			"phone":
				if q > 0.0:
					low = [a + Vector2(9, 12), a + Vector2(3, 38)]
			"fist":
				if q > 0.0:
					low = [a + Vector2(8, 21), a + Vector2(5, 48)]
		var high := [a + Vector2(q * rng.randf_range(5, 11), 21), a + Vector2(q * rng.randf_range(1, 13), rng.randf_range(44, 54))]
		if rest == "phone" and q > 0.0:
			high = [a + Vector2(8, 18), a + Vector2(4, 46)]
		elif cheer == "head":
			high = [Vector2(a.x + q * 13, head.y - 4), head + Vector2(q * 8, 12)]
		elif cheer == "one" and q < 0.0:
			high = low
		_arm(st, a, low, high, cheer == "open" and rest != "phone")
		if rest == "phone" and q > 0.0:
			_phone(st, low[1], high[1])
	return st.commit()

func _smooth(pts: Array, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	var v: Array[Vector2] = []
	for p in pts:
		v.append(at + Vector2(p[0], p[1]))
	for i in v.size():
		for j in 3:
			out.append(v[i].cubic_interpolate(v[(i + 1) % v.size()], v[i - 1], v[(i + 2) % v.size()], j / 3.0))
	return out

func _ring(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2(r, 0).rotated(TAU * i / n))
	return out

## Joins two overlapping shapes into one outline.
func _join(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	for p: PackedVector2Array in [a, b]:
		if Geometry2D.is_polygon_clockwise(p):
			p.reverse()
	return _largest(Geometry2D.merge_polygons(a, b))

func _largest(polys: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := polys[0]
	for p in polys:
		if p.size() > best.size():
			best = p
	return best

func _shape(st: SurfaceTool, p: PackedVector2Array) -> void:
	_fill(st, _largest(Geometry2D.offset_polygon(p, 1.6)), PackedVector2Array(), EDGE)
	_fill(st, p, PackedVector2Array(), BODY)

func _fill(st: SurfaceTool, p: PackedVector2Array, to: PackedVector2Array, kind: int) -> void:
	for i in Geometry2D.triangulate_polygon(p):
		_point(st, p[i], to[i] if to else p[i], kind)

func _point(st: SurfaceTool, p: Vector2, to: Vector2, kind: int) -> void:
	st.set_uv(Vector2(kind, 0))
	st.set_uv2((to - p) * 0.01)
	st.add_vertex(Vector3(p.x, p.y, 0) * 0.01)

func _arm(st: SurfaceTool, a: Vector2, low: Array, high: Array, open: bool) -> void:
	for kind in [EDGE, BODY]:
		var g := 1.6 if kind == EDGE else 0.0
		var from := [a + Vector2(0, 3), low[0], low[1]]
		var to := [a + Vector2(0, 3), high[0], high[1]]
		var r := [7.4 + g, 6.0 + g, 4.9 + g]
		for i in 3:
			_fill(st, _ring(from[i], r[i], 10), _ring(to[i], r[i], 10), kind)
			if i:
				_fill(st, _bone(from[i - 1], from[i], r[i - 1], r[i] * 0.85), _bone(to[i - 1], to[i], r[i - 1], r[i] * 0.85), kind)
		if open:
			for f in [-0.75, -0.25, 0.2, 0.65]:
				var tip: Vector2 = to[2] + Vector2(0, 13).rotated(f)
				_fill(st, _bone(from[2], from[2] + Vector2(0, 3), 1.6 + g, 1.2 + g), _bone(to[2], tip, 1.6 + g, 1.4 + g), kind)

func _bone(a: Vector2, b: Vector2, ra: float, rb: float) -> PackedVector2Array:
	var n := (b - a).normalized().orthogonal()
	return PackedVector2Array([a + n * ra, a - n * ra, b - n * rb, b + n * rb])

func _phone(st: SurfaceTool, low: Vector2, high: Vector2) -> void:
	for part in [[5.2, 1.0, 17.0, BODY], [3.9, 2.8, 15.4, SCREEN]]:
		var q := PackedVector2Array([Vector2(-part[0], part[1]), Vector2(part[0], part[1]), Vector2(part[0], part[2]), Vector2(-part[0], part[2])])
		_fill(st, Transform2D(0, low) * q, Transform2D(0, high) * q, part[3])
	# A four-pointed star, shut until the flash fires.
	var c := high + Vector2(0, 15)
	for i in 8:
		for k in [c, c + Vector2(34 if i % 2 == 0 else 6, 0).rotated(TAU * i / 8.0), c + Vector2(34 if i % 2 else 6, 0).rotated(TAU * (i + 1) / 8.0)]:
			_point(st, c, k, FLASH)
