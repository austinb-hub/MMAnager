class_name Gaze
extends SkeletonModifier3D
## Turns the eyes toward something, as far as eyes go. What is beside or behind him he does not look at: he looks ahead.
## The head is BodyLayer's.

const SIDE := 0.34
const UP := 0.22

var eyes: ShaderMaterial
var target := Vector3.INF        ## world position, INF for straight ahead

func _process_modification_with_delta(_delta: float) -> void:
	if target == Vector3.INF:
		eyes.set_shader_parameter("look", Vector3.BACK)
		return
	var sk := get_skeleton()
	for n in ["eye_l", "eye_r"]:
		var i := sk.find_bone(n)
		var rest := sk.get_bone_rest(i)
		var eye := sk.global_transform * sk.get_bone_global_pose(sk.get_bone_parent(i)) * rest
		var d := eye.basis.orthonormalized().inverse() * (target - eye.origin).normalized()
		var there := smoothstep(0.35, 0.70, d.z)
		d = Vector3(clampf(d.x, -SIDE, SIDE), clampf(d.y, -UP, UP), maxf(d.z, 0.5)).normalized()
		d = Vector3.BACK.slerp(d, there)
		eyes.set_shader_parameter("look", d)
		sk.set_bone_pose_rotation(i, rest.basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, d))
