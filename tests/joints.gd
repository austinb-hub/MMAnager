extends Node3D
## Plays whole fights without a picture and measures every knee, ankle, hip, elbow and wrist against what a body can do.
## godot --headless --path . --fixed-fps 60 res://tests/joints.tscn -- [fights]

## degrees away from the way the body was modelled: least, most
const CAN := {
	"foot turn": [-45.0, 55.0], "foot tip": [-55.0, 60.0], "foot roll": [-45.0, 45.0],
	"knee bend": [-163.0, 12.0], "knee sideways": [0.0, 12.0],
	"hip turn": [-60.0, 70.0],
	"foot against hips": [0.0, 115.0], "joint whip": [0.0, 55.0],
	"hand turn": [-135.0, 60.0], "wrist bend": [0.0, 60.0], "elbow bend": [-45.0, 125.0], "elbow sideways": [0.0, 14.0],
}
var x: Fight
var bad := {}
var frames := 0
var rest := {}
var verbose := false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	verbose = a.size() > 1
	for i in (int(a[0]) if a.size() > 0 else 3):
		seed(i)
		Game.new_run(20 + i)
		var f := Game.sign_prospect(0)
		Game.accept_offer(Game.offers[1])
		x = Fight.new()
		add_child(x)
		x.setup(f, f.booking.opponent, Game.make_fight(f), f.booking)
		for w in 3:
			var who: Actor = [x.actors[0], x.actors[1], x.ref][w]
			who.skeleton.skeleton_updated.connect(_look.bind(who, w))
		x.start()
		var r: Dictionary = await x.finished
		print("fight %d: %s round %d" % [i, r.method, r.round])
		x.queue_free()
		x = null
		await get_tree().process_frame
	print("%d bodies measured" % frames)
	var ids := bad.keys()
	ids.sort_custom(func(p: String, q: String) -> bool: return bad[p][0] > bad[q][0])
	for id in ids:
		print("%-34s %5d frames  %.0f..%.0f  worst at %.2f s after %s" % [id, bad[id][0], bad[id][1], bad[id][2], bad[id][3], bad[id][4]])
	print("ALL JOINTS FINE" if bad.is_empty() else "%d KINDS OF BAD JOINT" % bad.size())
	get_tree().quit()

static func _split(b: Basis) -> Array:
	var q := b.get_rotation_quaternion()
	var t := Quaternion(0, q.y, 0, q.w)
	if t.length() < 0.0001:
		return [180.0, Vector3.ZERO]
	t = t.normalized()
	return [rad_to_deg(wrapf(2.0 * atan2(t.y, t.w), -PI, PI)), BodyLayer._vec(q * t.inverse()) * 180.0 / PI]

static func measure(sk: Skeleton3D) -> Dictionary:
	var o := {}
	var rel := func(a: String, b: String) -> Basis:
		var i := sk.find_bone(a)
		var j := sk.find_bone(b)
		var now := sk.get_bone_global_pose(i).basis.orthonormalized().inverse() * sk.get_bone_global_pose(j).basis.orthonormalized()
		var was := sk.get_bone_global_rest(i).basis.orthonormalized().inverse() * sk.get_bone_global_rest(j).basis.orthonormalized()
		return now * was.inverse()
	for k in ["r", "l"]:
		var g := -1.0 if k == "r" else 1.0
		var s := _split(rel.call("shin2_" + k, "foot_" + k))
		o["foot turn " + k] = s[0] * g
		o["foot tip " + k] = s[1].x
		o["foot roll " + k] = s[1].z * g
		var e: Vector3 = (rel.call("thigh2_" + k, "shin_" + k) as Basis).get_euler(EULER_ORDER_XYZ) * 180.0 / PI
		o["knee bend " + k] = e.x
		o["knee sideways " + k] = Vector2(e.y, e.z).length()
		s = _split(rel.call("hips", "thigh2_" + k))
		o["hip turn " + k] = s[0] * g
		s = _split(rel.call("farm_" + k, "hand_" + k))
		o["hand turn " + k] = s[0] * g
		o["wrist bend " + k] = s[1].length()
		e = (rel.call("uarm2_" + k, "farm_" + k) as Basis).get_euler(EULER_ORDER_XYZ) * 180.0 / PI
		o["elbow bend " + k] = e.x
		o["elbow sideways " + k] = Vector2(e.y, e.z).length()
	return o

func _look(a: Actor, w: int) -> void:
	if x == null or x._t < 0.2 or not a.visible or not is_instance_valid(a):
		return
	frames += 1
	if a.current != a.get_meta("cc", ""):
		a.set_meta("pc", a.get_meta("cc", ""))
		a.set_meta("cc", a.current)
	var m := measure(a.skeleton)
	var was: Dictionary = a.get_meta("turns", {})
	var now := {}
	for k in ["r", "l"]:
		for b in ["thigh2_", "shin_", "foot_", "uarm2_", "farm_", "hand_"]:
			var i := a.skeleton.find_bone(b + k)
			var up := a.skeleton.find_bone({"thigh2_": "hips", "shin_": "thigh2_" + k, "foot_": "shin2_" + k, "uarm2_": "chest", "farm_": "uarm2_" + k, "hand_": "farm_" + k}[b])
			now[b + k] = (a.skeleton.get_bone_global_pose(up).basis.orthonormalized().inverse() * a.skeleton.get_bone_global_pose(i).basis.orthonormalized()).get_rotation_quaternion()
			if was.has(b + k) and Engine.time_scale == 1.0 and not a.layer.cut:
				m["joint whip %s%s" % [b, k]] = rad_to_deg((now[b + k] as Quaternion).angle_to(was[b + k]))
		var hips := a.skeleton.get_bone_global_pose(a.skeleton.find_bone("hips")).basis
		var f := a.skeleton.get_bone_global_pose(a.skeleton.find_bone("foot_" + k)).basis.z * Vector3(1, 0, 1)
		var sole := a.skeleton.get_bone_global_pose(a.skeleton.find_bone("foot_" + k)).basis.y.normalized().y
		if hips.y.normalized().y > 0.7 and sole > 0.75:
			m["foot against hips " + k] = rad_to_deg((hips.z * Vector3(1, 0, 1)).angle_to(f))
	a.set_meta("turns", now)
	a.layer.cut = false
	for k: String in m:
		var kind := k.left(10) if k.begins_with("joint whip") else k.left(-2)
		var c: Array = CAN[kind]
		var v: float = m[k]
		if v < c[0] or v > c[1]:
			var id := "%s in %s" % [k.left(-2), a.current]
			var b: Array = bad.get(id, [0, 0.0, 0.0, 0.0, ""])
			var far := maxf(c[0] - v, v - c[1])
			if far > maxf(c[0] - b[1], b[2] - c[1]):
				b[3] = a.at_time()
				b[4] = a.get_meta("pc", "")
			bad[id] = [b[0] + 1, minf(b[1], v), maxf(b[2], v), b[3], b[4]]
