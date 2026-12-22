class_name BodyLayer
extends SkeletonModifier3D
## Works on the pose after the animation, every frame:
## - hands one move over to the next without a cut, carrying the speed the body already had
## - keeps planted feet planted when the fighter moves or turns, and makes him step when they are left behind
## - bends a punch or kick onto the spot it is meant to land on
## - turns the head toward something
## - lets a blow run through the neck and spine on top of whatever he is doing

const SKIP := ["jaw", "eye_l", "eye_r"]
const LEGS := [["thigh_r", "thigh2_r", "shin_r", "shin2_r", "foot_r"], ["thigh_l", "thigh2_l", "shin_l", "shin2_l", "foot_l"]]
const ARMS := [["uarm_r", "uarm2_r", "farm_r", "farm2_r", "hand_r"], ["uarm_l", "uarm2_l", "farm_l", "farm2_l", "hand_l"]]
const SPINE := ["spine2", "chest", "neck", "head"]
const JOLT := [0.25, 0.45, 0.9, 1.0]
const STEP_AT := 0.15            ## how far a foot may be left behind before he steps
const STEP_TIME := 0.17
const LOW := 0.145               ## an ankle under this height is on the floor

var feet := false                ## keep the feet planted
var look := Vector3.INF          ## world position to look at, INF for none
var look_reach := 1.2            ## how far the head turns, radians
var aim_bone := ""               ## limb being steered
var aim_at := 0.0                ## time in the clip when it lands
var aim_shift := Vector3.ZERO    ## world distance from where the clip lands to where it should land
var actor: Node3D

var _names: PackedStringArray = []
var _ids: PackedInt32Array = []
var _off: PackedVector3Array = []
var _vel: PackedVector3Array = []
var _was: Array[Quaternion] = []
var _was2: Array[Quaternion] = []
var _hip := -1
var _hip_was := Transform3D.IDENTITY
var _hip_was2 := Transform3D.IDENTITY
var _hip_off := Vector3.ZERO
var _hip_vel := Vector3.ZERO
var _fresh := false
var _half := 0.05
var _dt := 0.016
var _ready_once := false
var _jolt: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _jolt_vel: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _spine: PackedInt32Array = []
var _legs := []
var _arms := []
var _lock := 0.0
var _foot := [{}, {}]
var _look_w := 0.0
var _look_dir := Vector3.FORWARD
var _seen := {}                  ## bone name -> where it ended up, in the world

func setup(a: Node3D, sk: Skeleton3D) -> void:
	actor = a
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n in SKIP:
			continue
		if n == "hips":
			_hip = _ids.size()
		_names.append(n)
		_ids.append(i)
		_off.append(Vector3.ZERO)
		_vel.append(Vector3.ZERO)
		_was.append(Quaternion.IDENTITY)
		_was2.append(Quaternion.IDENTITY)
	for s in SPINE:
		_spine.append(sk.find_bone(s))
	for i in 2:
		_legs.append(PackedInt32Array(LEGS[i].map(func(b: String) -> int: return sk.find_bone(b))))
		_arms.append(PackedInt32Array(ARMS[i].map(func(b: String) -> int: return sk.find_bone(b))))
		_foot[i] = {"on": false, "at": Vector3.ZERO, "t": 1.0, "from": Vector3.ZERO, "last": Vector3.ZERO, "out": Vector3.ZERO, "new": true}

## A new clip starts: whatever the body was doing fades into it.
func hand_over(blend: float) -> void:
	_fresh = _ready_once and blend > 0.0
	_half = clampf(blend * 0.42, 0.028, 0.30)
	if blend <= 0.0:
		_off.fill(Vector3.ZERO)
		_vel.fill(Vector3.ZERO)
		_hip_off = Vector3.ZERO
		_hip_vel = Vector3.ZERO
		_ready_once = false
	aim_bone = ""

## Forget where the feet were, after he has been put somewhere else.
func replant() -> void:
	for f in _foot:
		f.new = true

## A blow. dir: the way it pushes him, in the world. strength about 1 for a solid punch.
func jolt(dir: Vector3, strength: float) -> void:
	var sk := get_skeleton()
	var d := (sk.global_basis.inverse() * dir).normalized()
	var turn := Vector3.UP.cross(d) * strength * 9.0
	for i in 4:
		_jolt_vel[i] += turn * JOLT[i]

func seen(bone: String, off := Vector3.ZERO) -> Vector3:
	if _seen.has(bone):
		return _seen[bone] * off
	var sk := get_skeleton()
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)) * off

static func _vec(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var a := q.get_angle()
	return Vector3.ZERO if a < 1e-5 else q.get_axis() * a

static func _quat(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion.IDENTITY if a < 1e-6 else Quaternion(v / a, a)

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _ids.is_empty():
		return
	var world := sk.global_transform
	delta = clampf(delta, 0.0, 0.1)
	_blend(sk, world, delta)
	_shake(sk, delta)
	_turn_head(sk, world, delta)
	_steer(sk, world)
	_plant(sk, world, delta)
	for n in ["head", "chest", "hips", "shin_l", "shin_r", "hand_l", "hand_r", "foot_l", "foot_r"]:
		_seen[n] = world * sk.get_bone_global_pose(sk.find_bone(n))

# ------------------------------------------------------------------ one move into the next

func _blend(sk: Skeleton3D, world: Transform3D, delta: float) -> void:
	var y := 1.386 / maxf(_half, 0.001)
	var e := exp(-y * delta)
	var inv := world.affine_inverse()
	var hip_id := _ids[_hip]
	var hip_pos := sk.get_bone_pose_position(hip_id)
	if _fresh:
		var old := inv * _hip_was
		var older := inv * _hip_was2
		_hip_off = old.origin - hip_pos
		_hip_vel = ((old.origin - older.origin) / maxf(_dt, 0.004)).limit_length(4.0) * 0.7
	for k in _ids.size():
		var id := _ids[k]
		var q := sk.get_bone_pose_rotation(id)
		if _fresh:
			var a := _was[k]
			var b := _was2[k]
			if k == _hip:
				a = (inv.basis.orthonormalized() * _hip_was.basis.orthonormalized()).get_rotation_quaternion()
				b = (inv.basis.orthonormalized() * _hip_was2.basis.orthonormalized()).get_rotation_quaternion()
			_off[k] = _vec(a * q.inverse())
			_vel[k] = (_vec(a * b.inverse()) / maxf(_dt, 0.004)).limit_length(14.0) * 0.7
		elif _off[k] != Vector3.ZERO or _vel[k] != Vector3.ZERO:
			var j := _vel[k] + _off[k] * y
			_off[k] = e * (_off[k] + j * delta)
			_vel[k] = e * (_vel[k] - j * y * delta)
			if _off[k].length_squared() < 1e-7 and _vel[k].length_squared() < 1e-5:
				_off[k] = Vector3.ZERO
				_vel[k] = Vector3.ZERO
		if _off[k] != Vector3.ZERO:
			q = (_quat(_off[k]) * q).normalized()
			sk.set_bone_pose_rotation(id, q)
		_was2[k] = _was[k]
		_was[k] = q
	if not _fresh:
		var j := _hip_vel + _hip_off * y
		_hip_off = e * (_hip_off + j * delta)
		_hip_vel = e * (_hip_vel - j * y * delta)
	if _hip_off.length_squared() > 1e-8:
		hip_pos += _hip_off
		sk.set_bone_pose_position(hip_id, hip_pos)
	_hip_was2 = _hip_was
	_hip_was = world * Transform3D(Basis(_was[_hip]), hip_pos)
	if not _ready_once:
		_hip_was2 = _hip_was
		_was2 = _was.duplicate()
	_ready_once = true
	_fresh = false
	if delta > 0.0:
		_dt = delta

# ------------------------------------------------------------------ blows and looking

func _shake(sk: Skeleton3D, delta: float) -> void:
	var y := 1.386 / 0.075
	var e := exp(-y * delta)
	for i in 4:
		if _jolt[i] == Vector3.ZERO and _jolt_vel[i] == Vector3.ZERO:
			continue
		var j := _jolt_vel[i] + _jolt[i] * y
		_jolt[i] = e * (_jolt[i] + j * delta)
		_jolt_vel[i] = e * (_jolt_vel[i] - j * y * delta)
		if _jolt[i].length_squared() < 1e-6 and _jolt_vel[i].length_squared() < 1e-4:
			_jolt[i] = Vector3.ZERO
			_jolt_vel[i] = Vector3.ZERO
			continue
		_rotate(sk, _spine[i], Basis(_quat(_jolt[i].limit_length(0.8))))

func _turn_head(sk: Skeleton3D, world: Transform3D, delta: float) -> void:
	var head := sk.get_bone_global_pose(_spine[3])
	var want := 0.0
	if look != Vector3.INF:
		var to := (world.affine_inverse() * look - head.origin).normalized()
		var chest := sk.get_bone_global_pose(_spine[1]).basis.orthonormalized()
		var ahead := chest.z
		var angle := ahead.angle_to(to)
		if angle > look_reach:
			to = ahead.slerp(to, look_reach / angle)
		if angle < 2.6:
			want = 1.0
			_look_dir = _look_dir.slerp(to, 1.0 - exp(-delta * 7.0)).normalized() if _look_w > 0.02 else to
	_look_w = move_toward(_look_w, want, delta * 3.5)
	if _look_w < 0.01:
		return
	var now := head.basis.orthonormalized().z
	var axis := now.cross(_look_dir)
	if axis.length() < 1e-4:
		return
	var full := now.angle_to(_look_dir) * _look_w
	axis = axis.normalized()
	for p in [[1, 0.14], [2, 0.36], [3, 0.50]]:
		_rotate(sk, _spine[p[0]], Basis(axis, full * p[1]))

## Turns a bone, and everything on it, in skeleton space.
func _rotate(sk: Skeleton3D, id: int, by: Basis) -> void:
	var g := sk.get_bone_global_pose(id).basis.orthonormalized()
	_set_global(sk, id, by * g)

func _set_global(sk: Skeleton3D, id: int, b: Basis) -> void:
	var p := sk.get_bone_parent(id)
	var up := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(id, (up.inverse() * b).get_rotation_quaternion())

# ------------------------------------------------------------------ limbs

## Moves the end of a two-part limb to a point (skeleton space), keeping the way it bends and how the end is held.
func _reach(sk: Skeleton3D, limb: PackedInt32Array, to: Vector3) -> void:
	var a := sk.get_bone_global_pose(limb[0])
	var b := sk.get_bone_global_pose(limb[2])
	var c := sk.get_bone_global_pose(limb[4])
	var end := c.basis.orthonormalized()
	var l1 := a.origin.distance_to(b.origin)
	var l2 := b.origin.distance_to(c.origin)
	var d := to - a.origin
	var far := d.length()
	if far < 0.05:
		return
	var n := d / far
	far = clampf(far, absf(l1 - l2) + 0.03, (l1 + l2) * 0.997)
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var pole := b.origin - a.origin
	pole -= n * pole.dot(n)
	if pole.length() < 0.004:
		pole = a.basis.z - n * a.basis.z.dot(n)
	var knee := a.origin + n * x + pole.normalized() * h
	var tip := a.origin + n * far
	_set_global(sk, limb[0], Basis(_arc(b.origin - a.origin, knee - a.origin)) * a.basis.orthonormalized())
	b = sk.get_bone_global_pose(limb[2])
	c = sk.get_bone_global_pose(limb[4])
	_set_global(sk, limb[2], Basis(_arc(c.origin - b.origin, tip - b.origin)) * b.basis.orthonormalized())
	_set_global(sk, limb[4], end)

static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var f := from.normalized()
	var t := to.normalized()
	return Quaternion.IDENTITY if f.dot(t) > 0.999999 else Quaternion(f, t)

func _steer(sk: Skeleton3D, world: Transform3D) -> void:
	if aim_bone == "" or aim_shift == Vector3.ZERO:
		return
	var t: float = actor.at_time()
	var w := smoothstep(aim_at - 0.16, aim_at - 0.01, t) * (1.0 - smoothstep(aim_at + 0.04, aim_at + 0.20, t))
	if w <= 0.0:
		return
	var right := aim_bone.ends_with("_r")
	var limb: PackedInt32Array = (_legs if aim_bone.begins_with("foot") or aim_bone.begins_with("shin") else _arms)[0 if right else 1]
	var now := sk.get_bone_global_pose(limb[4]).origin
	_reach(sk, limb, now + world.basis.inverse() * aim_shift * w)

func _plant(sk: Skeleton3D, world: Transform3D, delta: float) -> void:
	_lock = move_toward(_lock, 1.0 if feet else 0.0, delta * (9.0 if feet else 12.0))
	var inv := world.affine_inverse()
	var floor_y := actor.global_position.y
	for i in 2:
		var limb: PackedInt32Array = _legs[i]
		var f: Dictionary = _foot[i]
		var at := world * sk.get_bone_global_pose(limb[4]).origin
		if f.new:
			f.new = false
			f.last = at
			f.on = false
			f.t = 1.0
			f.out = at
		var speed: float = (at - f.last).length() / maxf(delta, 0.004)
		f.last = at
		var low := at.y - floor_y < LOW
		var flat := Vector3(at.x, 0, at.z)
		var other: Dictionary = _foot[1 - i]
		if f.on:
			var gone: float = flat.distance_to(Vector3(f.at.x, 0, f.at.z))
			if not low:
				f.on = false
				f.t = 0.0
				f.from = f.out
			elif gone > STEP_AT and (other.on or other.t > 0.55 or gone > STEP_AT * 1.9):
				f.on = false
				f.t = 0.0
				f.from = f.out
		elif low and f.t >= 1.0 and speed < 0.75:
			f.on = true
			f.at = f.out
		var out := at
		if f.on:
			out = Vector3(f.at.x, at.y, f.at.z)
		elif f.t < 1.0:
			f.t = minf(1.0, f.t + delta / STEP_TIME)
			var k: float = f.t * f.t * (3.0 - 2.0 * f.t)
			var base: Vector3 = f.from
			out = base.lerp(at, k)
			if low:
				out.y = maxf(at.y, out.y) + sin(f.t * PI) * minf(0.055, 0.02 + 0.12 * flat.distance_to(Vector3(base.x, 0, base.z)))
		f.out = out
		if _lock > 0.0:
			out = at.lerp(out, _lock)
			if out.distance_to(at) > 0.002:
				_reach(sk, limb, inv * out)
