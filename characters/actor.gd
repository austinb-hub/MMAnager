class_name Actor
extends Node3D
## A person in the world. The model faces +Z. Models and animations come from tools/characters.
##
## look keys: skin, hair, shorts, eyes (hex), bald, style 0..10 (0 shaved, 1 buzz, 2 crop, 3 curls, 4 mohawk, 5 swept back,
## 6 tied back, 7 cornrows, 8 afro, 9 side quiff, 10 high knot), recede -1..1 (how high the hairline is), brow (how heavy),
## beard 0..1 (under 0.5 is stubble), beard_cut 0..4 (full, goatee, no moustache, moustache, long),
## age (years; the older, the more wrinkles), height, bulk, arm (length), design 0..3 (shorts pattern), face {shape key: weight}. Anything missing is filled in
## from the rest, so the same look always gives the same person.

const FIGHTER := "res://assets/characters/fighter.glb"
const CREW_M := "res://assets/characters/crew_m.glb"
const CREW_F := "res://assets/characters/crew_f.glb"
const REFEREE := "res://assets/characters/ref.glb"
const TEX := "res://assets/characters/"
## where the eyes are on the models that are not as tall as the fighter, and how much bigger he is, see painted.gdshaderinc
const FACES := {REFEREE: [Vector3(0, 1.7067, 0.152), Vector3(0.986, 0.986, 0.986)], CREW_F: [Vector3(0, 1.502, 0.127), Vector3(1.12, 1.064, 1.064)]}
const HAIR := "res://assets/hair/"
const STUBBLE := ["s0", "s1", "s0", "s1", "s0"]
const BEARD := ["b2", "b4", "b6", "b5", "b3"]
## where the middle of a body part is, measured from its bone
const ANCHOR := {"head": Vector3(0, 0.085, 0.03), "chest": Vector3(0, 0.12, 0.05), "shin_l": Vector3(0, 0.12, 0)}
## what the face does during a clip: [start, end, {shape: weight}]
const EFFORT := {"angry": 1.0, "grit": 0.75}
const SHOUT := {"angry": 0.9, "open": 0.5}
const OUCH := {"blink": 0.9, "grit": 0.65, "angry": 0.4}
const WINDED := {"blink": 0.5, "open": 0.9, "angry": 0.7}
const OUT := {"blink": 1.0, "open": 0.7}
const FACE := {
	"jab": [0.0, 0.8, EFFORT], "cross": [0.0, 0.8, EFFORT], "hook": [0.0, 0.8, EFFORT], "uppercut": [0.0, 0.8, EFFORT],
	"body_cross": [0.0, 0.8, EFFORT], "body_hook": [0.0, 0.8, EFFORT], "elbow": [0.0, 0.8, EFFORT], "knee": [0.0, 0.8, EFFORT],
	"low_kick": [0.0, 0.7, SHOUT], "body_kick": [0.0, 0.7, SHOUT], "head_kick": [0.0, 0.7, SHOUT], "front_kick": [0.0, 0.7, SHOUT],
	"block": [0.0, 1.0, {"blink": 0.75, "grit": 0.5, "angry": 0.6}], "block_body": [0.0, 1.0, {"blink": 0.4, "grit": 0.7, "angry": 0.6}],
	"slip": [0.0, 1.0, {"angry": 0.6}], "slip_r": [0.0, 1.0, {"angry": 0.6}], "duck": [0.0, 1.0, {"angry": 0.6}], "check": [0.0, 1.0, {"angry": 0.6, "grit": 0.4}],
	"hit_jab": [0.0, 0.7, OUCH], "hit_cross": [0.0, 0.8, {"blink": 0.8, "open": 0.8}], "hit_hook": [0.0, 0.8, {"blink": 0.8, "open": 0.8}],
	"hit_uppercut": [0.0, 0.8, {"blink": 0.9, "open": 0.5}], "hit_head_kick": [0.0, 0.9, {"blink": 0.8, "open": 0.8}],
	"hit_body": [0.0, 1.0, WINDED], "hit_body_side": [0.0, 1.0, WINDED], "hit_body_kick": [0.0, 1.0, WINDED], "hit_push": [0.0, 0.7, WINDED],
	"hit_leg": [0.0, 1.0, {"blink": 0.4, "grit": 0.9, "angry": 0.6}],
	"ko_cross": [0.02, 9.0, OUT], "ko_hook": [0.02, 9.0, OUT], "ko_uppercut": [0.02, 9.0, OUT], "ko_head_kick": [0.02, 9.0, OUT],
	"ko_body": [0.0, 9.0, {"blink": 0.75, "open": 0.7, "grit": 0.5, "angry": 0.8}], "ko_flash": [0.02, 9.0, {"blink": 0.75, "open": 0.7}],
	"get_up": [0.0, 1.0, {"blink": 0.35, "open": 0.5}], "get_up_body": [0.0, 1.0, {"blink": 0.4, "open": 0.7, "angry": 0.4}],
	"idle": [0.0, 1.0, {"angry": 0.25}], "idle_tired": [0.0, 1.0, {"open": 0.65, "blink": 0.15}], "idle_hurt": [0.0, 1.0, {"open": 0.45, "blink": 0.35, "angry": 0.3}],
	"takedown_att": [0.0, 1.0, EFFORT], "takedown_def": [0.0, 1.0, {"grit": 0.6, "open": 0.2}],
	"sprawl_att": [0.0, 1.0, EFFORT], "sprawl_def": [0.0, 1.0, EFFORT],
	"mount_punch_r": [0.0, 0.8, EFFORT], "mount_punch_l": [0.0, 0.8, EFFORT], "mount_elbow": [0.0, 0.8, EFFORT],
	"mount_bottom_cover": [0.0, 1.0, {"blink": 0.8, "grit": 0.7}], "mount_bottom_hit": [0.0, 1.0, {"blink": 1.0, "open": 0.4}],
	"mount_bottom_hit_l": [0.0, 1.0, {"blink": 1.0, "open": 0.4}], "mount_bottom_out": [0.0, 9.0, OUT],
	"mount_bottom_idle": [0.0, 1.0, {"grit": 0.4, "angry": 0.4}], "mount_top_idle": [0.0, 1.0, {"angry": 0.8}],
	"rnc_top": [0.2, 1.0, EFFORT], "armbar_top": [0.3, 1.0, EFFORT], "triangle_top": [0.2, 1.0, EFFORT],
	"rnc_bottom": [0.35, 1.0, {"grit": 1.0, "blink": 0.7, "angry": 0.6}], "armbar_bottom": [0.4, 1.0, {"open": 0.8, "blink": 0.7, "angry": 1.0}], "triangle_bottom": [0.3, 1.0, {"grit": 1.0, "blink": 0.8, "angry": 0.6}],
	"rnc_top_esc": [0.2, 0.8, EFFORT], "armbar_top_esc": [0.3, 0.8, EFFORT], "triangle_top_esc": [0.2, 0.8, EFFORT],
	"rnc_bottom_esc": [0.3, 1.0, {"grit": 1.0, "blink": 0.4, "angry": 0.9}], "armbar_bottom_esc": [0.3, 1.0, {"grit": 1.0, "blink": 0.4, "angry": 0.9}], "triangle_bottom_esc": [0.3, 1.0, {"grit": 1.0, "blink": 0.5, "angry": 0.9}],
	"celebrate": [0.0, 1.0, {"open": 1.0, "blink": 0.2}], "win_walk": [0.0, 1.0, {"open": 1.0, "blink": 0.2}], "raised": [0.0, 1.0, {"open": 0.35}],
	"dejected": [0.0, 1.0, {"blink": 0.35}], "run": [0.0, 1.0, {"open": 0.45}], "bag_combo": [0.0, 1.0, {"angry": 0.8, "grit": 0.35}],
	"rest": [0.0, 1.0, {"blink": 0.75}], "sit": [0.0, 1.0, {"open": 0.55}], "ice": [0.0, 1.0, {"grit": 0.55, "blink": 0.25}],
	"ref_stop": [0.0, 1.0, {"open": 0.7, "angry": 0.4}], "ref_go": [0.3, 0.7, {"open": 0.8, "angry": 0.2}], "kneel_talk": [0.0, 1.0, {"open": 0.35}],
}
## clips in which the feet belong to the wrestling, the fall or the furniture, not to the floor under them
const LOOSE := ["mount", "takedown", "sprawl", "standup", "rnc", "armbar", "triangle", "ko_", "get_up", "sit", "ice", "rest", "run", "kneel"]


## what a face does when nothing happens: lids a little down, a hint of a frown
const REST := {"blink": 0.04, "angry": 0.12}

var anim: AnimationPlayer
var skeleton: Skeleton3D
var skins: Array[ShaderMaterial] = []
var layer: BodyLayer
var gaze: Gaze
var plant := false            ## keep his feet planted while he stands and moves
var current := ""
var _model: Node3D
var _head: MeshInstance3D
var _face: ShaderMaterial
var _expr := {}          ## shape name -> [index, weight now]
var _swell := 0.0
var _blink := 0.0
var _next_blink := 1.0
var _talk := 0.0

static func fighter(look: Dictionary) -> Actor:
	var a := Actor.new()
	a._build(load(FIGHTER), look, {})
	return a

## The man in the middle.
static func referee(look: Dictionary) -> Actor:
	var a := Actor.new()
	a._build(load(REFEREE), look, {"shirt": Color("0d0e11"), "pants": Color("131419"), "ref": true})
	return a

static func crew(look: Dictionary, shirt := Color("23262d"), pants := Color("2c2f36"), striped := false) -> Actor:
	var a := Actor.new()
	a._build(load(CREW_F if look.get("woman", false) else CREW_M), look, {"shirt": shirt, "pants": pants, "striped": striped})
	return a

## Fills in what a look leaves out.
static func complete(look: Dictionary) -> Dictionary:
	var l := look.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %s %s %s" % [l.get("skin", ""), l.get("hair", ""), l.get("beard", 0), l.get("height", 1)])
	var skin := Color(String(l.get("skin", "c08a64")))
	var dark := clampf((0.62 - skin.get_luminance()) / 0.30, 0.0, 1.0)
	var hue := Color(String(l.get("hair", "1a1210")))
	if dark > 0.35 and hue.s > 0.35 and hue.get_luminance() > 0.12:
		l["hair"] = "1a1210"        # no ginger or fair hair on dark skin
	if not l.has("style"):
		l["style"] = 0 if l.get("bald", false) else ([1, 1, 3, 3, 7, 8, 2][r.randi() % 7] if dark > 0.6 else [1, 2, 2, 5, 9, 9, 4, 6][r.randi() % 8])
	if not l.has("eyes"):
		l["eyes"] = "2a160b" if dark > 0.4 else ["3a2110", "5b6b70", "4c5a34", "2a160b"][r.randi() % 4]
	if not l.has("design"):
		l["design"] = r.randi() % 4
	if not l.has("recede"):
		l["recede"] = r.randf_range(-0.7, 0.7)
	if not l.has("brow"):
		l["brow"] = r.randf_range(1.0, 1.4)
	if not l.has("beard_cut"):
		l["beard_cut"] = [0, 0, 0, 1, 1, 2, 3, 4][r.randi() % 8]
	if not l.has("face"):
		var f := {}
		if dark > 0.55:
			f["african"] = r.randf_range(0.55, 1.0)
		elif r.randf() < 0.3:
			f["asian"] = r.randf_range(0.6, 1.0)
		# a jaw, one strong feature and a weaker one, so no two faces are alike
		f[["square", "long", "round"][r.randi() % 3]] = r.randf_range(0.35, 0.90)
		var marks := ["broken", "brow", "nose", "lips"]
		f[marks.pop_at(r.randi() % marks.size())] = r.randf_range(0.40, 0.85)
		f[marks[r.randi() % marks.size()]] = r.randf_range(0.10, 0.45)
		f["old"] = minf(wear(float(l.get("age", 24))) * r.randf_range(0.8, 1.2), 1.0)      # some men carry their years better
		l["face"] = f
	return l

## How much the years show in a face, 0..1. Nothing at twenty, a little at thirty, a lot at forty: fighters age early.
static func wear(age: float) -> float:
	return pow(clampf((age - 20.0) / 30.0, 0.0, 1.0), 1.2)

func _tex(n: String) -> Texture2D:
	return load(TEX + n + ".png")

func _shader(n: String) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://characters/shaders/%s.gdshader" % n)
	return s

func _build(scene: PackedScene, given: Dictionary, clothes: Dictionary) -> void:
	var look := complete(given)
	_model = scene.instantiate()
	add_child(_model)
	anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_lengthen_arms(float(look.get("arm", 1.0)))
	layer = BodyLayer.new()
	skeleton.add_child(layer)
	layer.setup(self, skeleton)
	gaze = Gaze.new()
	skeleton.add_child(gaze)
	for id in anim.get_animation_list():
		if Data.clips.has(id):
			anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR if Data.clips[id].loop else Animation.LOOP_NONE
	var hair := Color(String(look.get("hair", "1a1210")))
	var crew_model := not clothes.is_empty()
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 2.0
		if mesh.name.begins_with("head"):
			_head = mesh
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED      # hair and jaw throw one whole shadow
		for i in mesh.mesh.get_surface_count():
			var mat := _material(mesh.mesh.surface_get_material(i).resource_name, look, hair, clothes, crew_model)
			mesh.set_surface_override_material(i, mat)
			if FACES.has(scene.resource_path):
				for m: ShaderMaterial in [mat, mat.next_pass]:
					if m != null:
						m.set_shader_parameter("eyes_at", FACES[scene.resource_path][0])
						m.set_shader_parameter("to_fighter", FACES[scene.resource_path][1])
	var h := float(look.get("height", 1.0))
	var b := float(look.get("bulk", 1.0))
	_model.scale = Vector3.ONE * h
	if crew_model:
		_model.position.y = 0.017 * h # shoe soles
	shape("heavy", clampf((b - 1.0) * 14.0, 0.0, 1.0))
	shape("lean", clampf((1.0 - b) * 14.0, 0.0, 1.0))
	shape("other", float(hash(str(look.face)) % 2))      # his shirt folds the other way
	for k in look.face:
		shape(k, float(look.face[k]))
	for k in ["blink", "angry", "grit", "open", "swell"]:
		var i := _head.find_blend_shape_by_name(k)
		if i >= 0:
			_expr[k] = [i, 0.0]
	_next_blink = randf_range(0.4, 3.0)
	corner(Lamps.STAFF if crew_model else Lamps.RED)

## Which edge light he stands in, see Lamps.
func corner(which: int) -> void:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = which

## The clips only turn bones, so a longer arm stays longer in every move.
func _lengthen_arms(k: float) -> void:
	if k == 1.0:
		return
	for b in ["uarm2", "farm", "farm2", "hand"]:
		for side in ["_l", "_r"]:
			var i := skeleton.find_bone(b + side)
			var r := skeleton.get_bone_rest(i)
			r.origin *= k
			skeleton.set_bone_rest(i, r)
			skeleton.set_bone_pose_position(i, r.origin)

func _material(n: String, look: Dictionary, hair: Color, clothes: Dictionary, crew_model: bool) -> ShaderMaterial:
	var s: ShaderMaterial
	match n:
		"skin_head", "skin_body", "skin_hands":
			var part := "head" if n == "skin_head" else "body"
			s = _shader("skin")
			s.set_shader_parameter("head", part == "head")
			s.set_shader_parameter("woman", look.get("woman", false))
			s.set_shader_parameter("hand", part == "body")
			s.set_shader_parameter("skin", Color(String(look.get("skin", "c08a64"))))
			s.set_shader_parameter("hair", hair)
			s.set_shader_parameter("brow", 0.80 if look.get("woman", false) else float(look.brow))
			s.set_shader_parameter("definition", 0.55 if crew_model else 1.0 if part == "head" else clampf(1.0 + (1.0 - float(look.get("bulk", 1.0))) * 7.0, 0.65, 1.2))       # lean men are cut, heavy ones smooth
			var who: Dictionary = look.face.duplicate()
			who.erase("old")      # or the marks would move as he ages
			var own := hash(str(who))
			s.set_shader_parameter("seed", float(own % 97))        # his own moles
			s.set_shader_parameter("worn", 0.05 + (0.6 if look.get("woman", false) else 1.4) * float(look.face.get("old", 0.0)))
			s.set_shader_parameter("map_face", _tex("face_%d" % (own / 97 % 4)))
			s.set_shader_parameter("map_pores", _tex("pores"))
			for m in ["n", "d", "h"]:
				s.set_shader_parameter("map_" + m, _tex(part + "_" + m))
			if part == "head":
				_face = s
				s.set_shader_parameter("map_soft", _tex("head_soft"))
				s.next_pass = _barber(s, look, hair)
			skins.append(s)
		"lashes":
			s = _shader("lashes")
			s.set_shader_parameter("hair", hair.darkened(0.6))
			s.set_shader_parameter("woman", look.get("woman", false))
		"hair", "bun":
			s = _shader("hidden")
		"eyes":
			s = _shader("eyes")
			s.set_shader_parameter("iris", Color(String(look.eyes)))
			gaze.eyes = s
		"teeth", "guard":
			s = _shader("teeth")
			if n == "guard" and not crew_model:
				s.set_shader_parameter("color", Color(String(look.get("guard", ["e8e6e0", "101114", "8f1410", "0f3a86"][int(look.design)]))))
		"latex":
			s = _shader("latex")
		"gloves":
			s = _shader("gloves")
			s.set_shader_parameter("trim", Color(String(look.get("corner", look.get("shorts", "8f1410")))))
		_:
			s = _shader("cloth")
			s.set_shader_parameter("folds", _tex("folds_n"))
			var c := Color("16171b")
			if n == "shorts":
				c = Color(String(look.get("shorts", "8f1410")))
				s.set_shader_parameter("kind", 1)
				s.set_shader_parameter("design", int(look.design))
				s.set_shader_parameter("trim", Color(String(look.get("trim", "d9d5cc" if c.get_luminance() < 0.4 else "17181c"))))
			elif n == "shirt":
				c = clothes.get("shirt", c)
				s.set_shader_parameter("tee", true)
				s.set_shader_parameter("kind", 4 if clothes.has("ref") else (2 if clothes.get("striped", false) else 0))
				if clothes.has("ref"):
					s.set_shader_parameter("badge", _tex("ref_back"))
			elif n == "pants":
				c = clothes.get("pants", c)
			elif n == "shoes":
				s.set_shader_parameter("kind", 3)
				s.set_shader_parameter("fold", 0.15)
			s.set_shader_parameter("color", c)
	return s

## Gives a head its haircut and beard: the dark under them on the skin, and the hair itself, which is returned.
func _barber(under: ShaderMaterial, look: Dictionary, hair: Color) -> ShaderMaterial:
	var mane := _shader("mane")
	var style := int(look.style)
	var much := float(look.get("beard", 0.0))
	var kind := int(look.beard_cut)
	var high := maxf(0.0, float(look.recede)) * 0.012
	var warm := hair.lerp(Color(hair.r * 1.25, hair.g * 1.02, hair.b * 0.85), 0.35)      # beards run a little warmer
	for m: ShaderMaterial in [under, mane]:
		m.set_shader_parameter("recede", high)
		m.set_shader_parameter("beard_hair", warm)
	under.set_shader_parameter("scalp_d", load(HAIR + "h%d_d.exr" % maxi(style, 1)))
	under.set_shader_parameter("scalp_n", load(HAIR + "h%d_n.png" % maxi(style, 1)))
	under.set_shader_parameter("shaved", 0.45 if style == 0 else 1.0)
	mane.set_shader_parameter("hair", hair)
	mane.set_shader_parameter("skin", Color(String(look.get("skin", "c08a64"))))
	if style > 0:
		mane.set_shader_parameter("scalp_d", load(HAIR + "h%d_d.exr" % style))
		mane.set_shader_parameter("scalp_n", load(HAIR + "h%d_n.png" % style))
	if much >= 0.5:
		var cut: String = "b1" if kind == 0 and much < 0.8 else BEARD[kind]
		mane.set_shader_parameter("beard_d", load(HAIR + cut + "_d.exr"))
		mane.set_shader_parameter("beard_n", load(HAIR + cut + "_n.png"))
		under.set_shader_parameter("beard_n", load(HAIR + cut + "_n.png"))
	elif much >= 0.1:
		under.set_shader_parameter("beard_n", load(HAIR + STUBBLE[kind] + "_n.png"))
	return mane

## Sets a body or face shape on every mesh that has it.
func shape(key: String, w: float) -> void:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var i := mesh.find_blend_shape_by_name(key)
		if i >= 0:
			mesh.set_blend_shape_value(i, w)

func play(clip: String, blend := 0.12, clip_speed := 1.0, from := 0.0) -> void:
	if not anim.has_animation(clip):
		return
	current = clip
	layer.hand_over(blend)
	layer.feet = plant and not LOOSE.any(func(l: String) -> bool: return clip.begins_with(l))
	if anim.current_animation == clip:
		anim.stop(true)
	anim.play(clip, 0.0, clip_speed, clip_speed < 0.0)
	anim.seek(from, true)

## Seconds into the clip he is in.
func at_time() -> float:
	return anim.current_animation_position if anim.is_playing() else length(current)

## Bends a strike so that it lands `shift` metres away from where the clip lands it.
func aim(clip: String, shift: Vector3) -> void:
	var c: Dictionary = Data.clips[clip]
	if c.has("limb") and c.hit != null:
		layer.aim_bone = c.limb
		layer.aim_at = float(c.hit)
		layer.aim_shift = shift

func _process(delta: float) -> void:
	if _head == null:
		return
	var want := {}
	if FACE.has(current) and Data.clips.has(current):
		var f: Array = FACE[current]
		var at := anim.current_animation_position / maxf(length(current), 0.01) if anim.is_playing() else 1.0
		if at >= float(f[0]) and at <= float(f[1]):
			want = f[2]
	_next_blink -= delta
	if _next_blink < 0.0:
		_blink = 1.0
		_next_blink = randf_range(1.4, 4.5)
	_blink = maxf(0.0, _blink - delta * 7.0)
	_talk += delta
	for k in _expr:
		var e: Array = _expr[k]
		var t := float(want.get(k, REST.get(k, 0.0)))
		if k == "swell":
			t = _swell
		elif k == "open" and current == "kneel_talk":
			t = 0.45 * absf(sin(_talk * 9.0)) * (0.4 + 0.6 * absf(sin(_talk * 2.3)))
		e[1] = lerpf(float(e[1]), t, 1.0 - exp(-delta * 16.0))
		var v := float(e[1])
		if k == "blink":
			v = maxf(v, sin(minf(_blink, 1.0) * PI))
			gaze.eyes.set_shader_parameter("shut", v)
			_face.set_shader_parameter("shut", v)
		_head.set_blend_shape_value(int(e[0]), v)
	var strain := func(k: String) -> float: return smoothstep(0.3, 1.0, float(_expr[k][1])) if _expr.has(k) else 0.0
	_face.set_shader_parameter("pull", Vector2(strain.call("angry"), strain.call("grit")))

## Where a part of the body is in his stance, in his own frame.
func stance_point(bone: String) -> Vector3:
	anim.play("idle")
	anim.seek(0.0, true)
	var i := skeleton.find_bone(bone)
	return _model.transform * (_model.global_transform.affine_inverse() * skeleton.global_transform * (skeleton.get_bone_global_pose(i) * Vector3(ANCHOR.get(bone, Vector3.ZERO))))

func length(clip: String) -> float:
	return float(Data.clips[clip].len)

func hit_time(clip: String) -> float:
	var h: Variant = Data.clips[clip].hit
	return float(h) if h != null else 0.0

func face(target: Vector3) -> void:
	var d := target - global_position
	rotation.y = atan2(d.x, d.z)

func bone_position(bone: String) -> Vector3:
	return layer.seen(bone, ANCHOR.get(bone, Vector3.ZERO))

func set_marks(sweat: float, bruise: float, cut: float, body: float, legs: float) -> void:
	_swell = clampf(bruise * 1.3 - 0.35, 0.0, 0.85)
	for skin in skins:
		skin.set_shader_parameter("sweat", clampf(sweat, 0.0, 1.0))
		skin.set_shader_parameter("bruise", clampf(bruise, 0.0, 1.0))
		skin.set_shader_parameter("cut", clampf(cut, 0.0, 1.0))
		skin.set_shader_parameter("body_red", clampf(body, 0.0, 1.0))
		skin.set_shader_parameter("leg_red", clampf(legs, 0.0, 1.0))
