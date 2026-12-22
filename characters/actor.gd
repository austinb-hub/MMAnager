class_name Actor
extends Node3D
## A person in the world. The model faces +Z. Animations come from tools/characters.

const FIGHTER := preload("res://assets/characters/fighter.glb")
const CREW := preload("res://assets/characters/crew.glb")

var anim: AnimationPlayer
var skeleton: Skeleton3D
var skin: ShaderMaterial
var current := ""
var speed := 1.0
var _loop_set := false

static func fighter(look: Dictionary) -> Actor:
	var a := Actor.new()
	a._build(FIGHTER, look, {})
	return a

static func crew(look: Dictionary, shirt := Color("23262d"), pants := Color("2c2f36"), striped := false) -> Actor:
	var a := Actor.new()
	a._build(CREW, look, {"shirt": shirt, "pants": pants, "striped": striped})
	return a

func _build(scene: PackedScene, look: Dictionary, clothes: Dictionary) -> void:
	var m := scene.instantiate()
	add_child(m)
	anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = m.find_children("*", "Skeleton3D", true, false)[0]
	for id in anim.get_animation_list():
		if Data.clips.has(id):
			anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR if Data.clips[id].loop else Animation.LOOP_NONE
	var mesh: MeshInstance3D = m.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 2.0
	var hair := Color(String(look.get("hair", "1a1210")))
	for i in mesh.mesh.get_surface_count():
		var n := mesh.mesh.surface_get_material(i).resource_name
		var s := ShaderMaterial.new()
		match n:
			"skin":
				s.shader = preload("res://characters/shaders/skin.gdshader")
				s.set_shader_parameter("skin", Color(String(look.get("skin", "c08a64"))))
				s.set_shader_parameter("hair", hair)
				s.set_shader_parameter("beard", float(look.get("beard", 0.0)))
				s.set_shader_parameter("bald", 1.0 if look.get("bald", false) else 0.0)
				s.set_shader_parameter("pores", preload("res://assets/textures/skin_n.png"))
				s.set_shader_parameter("drops", preload("res://assets/textures/sweat.png"))
				skin = s
			"gloves":
				s.shader = preload("res://characters/shaders/gloves.gdshader")
			"eyes":
				s.shader = preload("res://characters/shaders/eyes.gdshader")
			_:
				s.shader = preload("res://characters/shaders/cloth.gdshader")
				s.set_shader_parameter("weave", preload("res://assets/textures/cloth_n.png"))
				var c := Color("16171b")
				if n == "shorts":
					c = Color(String(look.get("shorts", "8f1410")))
					s.set_shader_parameter("shorts", 1.0)
				elif n == "shirt":
					c = clothes.get("shirt", c)
					s.set_shader_parameter("stripes", 1.0 if clothes.get("striped", false) else 0.0)
				elif n == "pants":
					c = clothes.get("pants", c)
				s.set_shader_parameter("color", c)
		mesh.set_surface_override_material(i, s)
	var h := float(look.get("height", 1.0))
	var b := float(look.get("bulk", 1.0))
	m.scale = Vector3(h * b, h, h * b)

func play(clip: String, blend := 0.12, clip_speed := 1.0, from := 0.0) -> void:
	if not anim.has_animation(clip):
		return
	current = clip
	if anim.current_animation == clip:
		anim.stop(true)
	anim.play(clip, blend, clip_speed * speed)
	if from > 0.0:
		anim.seek(from, true)

func length(clip: String) -> float:
	return float(Data.clips[clip].len)

func hit_time(clip: String) -> float:
	var h: Variant = Data.clips[clip].hit
	return float(h) if h != null else 0.0

func face(target: Vector3) -> void:
	var d := target - global_position
	rotation.y = atan2(d.x, d.z)

func bone_position(bone: String) -> Vector3:
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin

func set_marks(sweat: float, bruise: float, cut: float, body: float, legs: float) -> void:
	skin.set_shader_parameter("sweat", clampf(sweat, 0.0, 1.0))
	skin.set_shader_parameter("bruise", clampf(bruise, 0.0, 1.0))
	skin.set_shader_parameter("cut", clampf(cut, 0.0, 1.0))
	skin.set_shader_parameter("body_red", clampf(body, 0.0, 1.0))
	skin.set_shader_parameter("leg_red", clampf(legs, 0.0, 1.0))
