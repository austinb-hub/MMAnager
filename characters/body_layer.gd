class_name BodyLayer
extends SkeletonModifier3D
## Works on the pose after the animation, every frame:
## - hands one move over to the next without a cut
## - keeps planted feet planted when the fighter moves or turns, and makes him step when they are left behind
## - bends a punch or kick onto the spot it is meant to land on
## - turns the head toward something
## - lets a blow run through the neck and spine on top of whatever he is doing
##
## Arms and legs are never blended bone by bone, because that folds knees and elbows sideways. Each limb is reduced to
## where it ends, which way the knee or elbow points and how the hand or foot is held. Those are blended, moved and kept
## within what a joint can do, and then the bones are worked out from them. A knee can only ever bend like a knee.

## The trunk is blended bone by bone: these joints can turn any way.
const TRUNK := ["hips", "spine", "spine2", "chest", "neck", "head", "clav_l", "clav_r"]
const LEGS := [["thigh_r", "thigh2_r", "shin_r", "shin2_r", "foot_r"], ["thigh_l", "thigh2_l", "shin_l", "shin2_l", "foot_l"]]
const ARMS := [["uarm_r", "uarm2_r", "farm_r", "farm2_r", "hand_r"], ["uarm_l", "uarm2_l", "farm_l", "farm2_l", "hand_l"]]
const SPINE := ["spine2", "chest", "neck", "head"]
const JOLT := [0.25, 0.45, 0.9, 1.0]
const STEP_AT := 0.15            ## how far a foot may be left behind before he steps
const STEP_TIME := 0.17
const LOW := 0.145               ## an ankle under this height is on the floor
## Limits in radians away from the way the body was modelled. The same ones as LIM in tools/characters/solve.py.
const HAND := [-2.23, 0.79]
const HIP := [-0.73, 0.91]
const ANKLE_TURN := [-0.59, 0.73]
const ANKLE_TIP := [-0.96, 0.77]
const ANKLE_ROLL := [-0.45, 0.45]
const TURN_RATE := 20.0          ## radians a second a knee, elbow, wrist or ankle can swing round: nothing flips over

var feet := false                ## keep the feet planted
var look := Vector3.INF          ## world position to look at, INF for none
var look_reach := 1.2            ## how far the head turns, radians
var aim_bone := ""               ## limb being steered
var aim_at := 0.0                ## time in the clip when it lands
var aim_shift := Vector3.ZERO    ## world distance from where the clip lands to where it should land
var actor: Node3D
var cut := false                 ## he was put into this pose at once, not moved into it

var _ids: PackedInt32Array = []
var _off: PackedVector3Array = []
var _was: Array[Quaternion] = []
var _hip_was := Transform3D.IDENTITY
var _hip_was2 := Transform3D.IDENTITY
var _hip_off := Vector3.ZERO
var _hip_vel := Vector3.ZERO
var _fresh := false
var _half := 0.05
var _dt := 0.016
var _step_time := 0.016
var _ready_once := false
var _jolt: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _jolt_vel: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _spine: PackedInt32Array = []
var _limbs: Array[Dictionary] = []   ## right leg, left leg, right arm, left arm
var _lock := 0.0
var _foot := [{}, {}]
var _look_w := 0.0
var _look_dir := Vector3.FORWARD
var _seen := {}                  ## bone name -> where it ended up, in the world

func setup(a: Node3D, sk: Skeleton3D) -> void:
	actor = a
	for n in TRUNK:
		_ids.append(sk.find_bone(n))
		_off.append(Vector3.ZERO)
		_was.append(Quaternion.IDENTITY)
	for n in SPINE:
		_spine.append(sk.find_bone(n))
	for i in 4:
		var ids := PackedInt32Array((LEGS + ARMS)[i].map(func(b: String) -> int: return sk.find_bone(b)))
		var g := func(k: int) -> Transform3D: return sk.get_bone_global_rest(ids[k])
		var up := sk.get_bone_parent(ids[0])
		_limbs.append({
			"ids": ids, "leg": i < 2, "side": -1.0 if i % 2 == 0 else 1.0, "root": 0 if i < 2 else 3, "parent": up,
			"l1": (g.call(0) as Transform3D).origin.distance_to((g.call(2) as Transform3D).origin),
			"l2": (g.call(2) as Transform3D).origin.distance_to((g.call(4) as Transform3D).origin),
			"base": sk.get_bone_global_rest(up).basis.orthonormalized().inverse() * (g.call(0) as Transform3D).basis.orthonormalized(),
			# from the lower bone to the hand or foot as modelled
			"rest": (g.call(2) as Transform3D).basis.orthonormalized().inverse() * (g.call(4) as Transform3D).basis.orthonormalized(),
			"end": Vector3.ZERO, "pole": Vector3.ZERO, "hold": Basis.IDENTITY, "twist": 0.0,      # what the clip asks for, this frame
			"d_end": Vector3.ZERO, "v_end": Vector3.ZERO, "d_pole": 0.0, "d_hold": Vector3.ZERO, "d_twist": 0.0,   # still fading out from the move before
			"w_end": Vector3.ZERO, "w_end2": Vector3.ZERO, "w_pole": Vector3.ZERO, "w_hold": Basis.IDENTITY, "w_twist": 0.0, "w_ankle": Quaternion.IDENTITY,  # how it ended up last frame
		})
	for i in 2:
		_foot[i] = {"on": false, "at": Vector3.ZERO, "t": 1.0, "from": Vector3.ZERO, "last": Vector3.ZERO, "out": Vector3.ZERO, "new": true}

## A new clip starts: whatever the body was doing fades into it.
func hand_over(blend: float) -> void:
	_fresh = _ready_once and blend > 0.0
	_half = clampf(blend * 0.5, 0.045, 0.30)
	if blend <= 0.0:
		_off.fill(Vector3.ZERO)
		_hip_off = Vector3.ZERO
		_hip_vel = Vector3.ZERO
		for l in _limbs:
			l.d_end = Vector3.ZERO
			l.v_end = Vector3.ZERO
			l.d_pole = 0.0
			l.d_hold = Vector3.ZERO
			l.d_twist = 0.0
		_ready_once = false
	cut = not _fresh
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
	_step_time = delta * maxf(actor.anim.speed_scale, 1.0)
	for l in _limbs:
		_read(sk, l)
	_blend_trunk(sk, world, delta)
	_shake(sk, delta)
	_turn_head(sk, world, delta)
	for l in _limbs:
		_blend_limb(sk, world, l, delta)
	_steer(world)
	_plant(world, delta)
	_sink(sk)
	for l in _limbs:
		_solve(sk, world, l)
	_ready_once = true
	_fresh = false
	if delta > 0.0:
		_dt = delta
	for n in ["head", "chest", "hips", "shin_l", "shin_r", "hand_l", "hand_r", "foot_l", "foot_r"]:
		_seen[n] = world * sk.get_bone_global_pose(sk.find_bone(n))

# ------------------------------------------------------------------ one move into the next

## Something that starts at x with speed v and settles to nothing, without swinging past.
static func _settle(x: Vector3, v: Vector3, half: float, delta: float) -> Array[Vector3]:
	var y := 1.386 / maxf(half, 0.001)
	var e := exp(-y * delta)
	var j := v + x * y
	return [e * (x + j * delta), e * (v - j * y * delta)]

func _blend_trunk(sk: Skeleton3D, world: Transform3D, delta: float) -> void:
	var inv := world.affine_inverse()
	var pos := sk.get_bone_pose_position(_ids[0])
	if _fresh:
		var old := inv * _hip_was
		_hip_off = old.origin - pos
		_hip_vel = ((old.origin - (inv * _hip_was2).origin) / maxf(_dt, 0.004)).limit_length(3.0) * 0.6
	else:
		var r := _settle(_hip_off, _hip_vel, _half, delta)
		_hip_off = r[0]
		_hip_vel = r[1]
	for k in _ids.size():
		var q := sk.get_bone_pose_rotation(_ids[k])
		if _fresh:
			var a := _was[k]
			if k == 0:
				a = (inv.basis.orthonormalized() * _hip_was.basis.orthonormalized()).get_rotation_quaternion()
			_off[k] = _vec(a * q.inverse())
		elif _off[k] != Vector3.ZERO:
			_off[k] = _settle(_off[k], Vector3.ZERO, _half, delta)[0]
			if _off[k].length_squared() < 1e-7:
				_off[k] = Vector3.ZERO
		if _off[k] != Vector3.ZERO:
			q = (_quat(_off[k]) * q).normalized()
			sk.set_bone_pose_rotation(_ids[k], q)
		_was[k] = q
	pos += _hip_off
	sk.set_bone_pose_position(_ids[0], pos)
	_hip_was2 = _hip_was if _ready_once else world * Transform3D(Basis(_was[0]), pos)
	_hip_was = world * Transform3D(Basis(_was[0]), pos)

## Takes from the clip where a limb ends, where its knee or elbow points and how the end is held.
## Arms are measured from the chest, so they go with it. Legs are measured from the ground.
func _read(sk: Skeleton3D, l: Dictionary) -> void:
	var ids: PackedInt32Array = l.ids
	var upper := sk.get_bone_global_pose(ids[1]).basis.orthonormalized()
	var lower := sk.get_bone_global_pose(ids[2]).basis.orthonormalized()
	var end := sk.get_bone_global_pose(ids[4])
	if l.leg:
		l.end = end.origin
		l.pole = upper.z
		l.hold = end.basis.orthonormalized()
	else:
		var c := sk.get_bone_global_pose(_ids[3])
		l.end = c.affine_inverse() * end.origin
		l.pole = c.basis.orthonormalized().inverse() * -upper.z
		l.twist = _about(lower.inverse() * end.basis.orthonormalized() * (l.rest as Basis).inverse())

## Turn about the length of the bone.
static func _about(b: Basis) -> float:
	var q := b.get_rotation_quaternion()
	return 0.0 if absf(q.y) + absf(q.w) < 1e-5 else wrapf(2.0 * atan2(q.y, q.w), -PI, PI)

func _blend_limb(sk: Skeleton3D, world: Transform3D, l: Dictionary, delta: float) -> void:
	var from := world if l.leg else world * sk.get_bone_global_pose(_ids[3])
	var inv := from.affine_inverse()
	var turn := inv.basis.orthonormalized()
	if _fresh:
		# legs carry on from where they were in the world, arms from where they were on the body
		l.d_end = (inv * (l.w_end as Vector3) if l.leg else l.w_end) - l.end
		var v: Vector3 = (l.w_end - l.w_end2) / maxf(_dt, 0.004)
		l.v_end = (turn * v if l.leg else v).limit_length(3.5) * 0.6
		if l.leg:
			l.d_hold = _vec(((turn * (l.w_hold as Basis)) * (l.hold as Basis).inverse()).get_rotation_quaternion())
		else:
			l.d_twist = _in_hand(l.w_twist, l) - _in_hand(l.twist, l)
	else:
		var r := _settle(l.d_end, l.v_end, _half, delta)
		l.d_end = r[0]
		l.v_end = r[1]
		l.d_pole = _settle(Vector3(l.d_pole, 0, 0), Vector3.ZERO, _half, delta)[0].x
		l.d_hold = _settle(l.d_hold, Vector3.ZERO, _half, delta)[0]
		l.d_twist = _settle(Vector3(l.d_twist, 0, 0), Vector3.ZERO, _half, delta)[0].x
	l.end += l.d_end
	var n := _along(sk, l)
	if _fresh:
		l.d_pole = _round(l.pole, turn * (l.w_pole as Vector3) if l.leg else l.w_pole, n)
	if absf(l.d_pole) > 0.001:
		l.pole = (l.pole as Vector3).rotated(n, l.d_pole)
	if l.leg:
		if (l.d_hold as Vector3).length_squared() > 1e-7:
			l.hold = Basis(_quat(l.d_hold)) * (l.hold as Basis)
	else:
		l.twist = _in_hand(l.twist, l) + l.d_twist
		# from here on in the skeleton's own space, like the legs
		var c := sk.get_bone_global_pose(_ids[3])
		l.end = c * (l.end as Vector3)
		l.pole = c.basis.orthonormalized() * (l.pole as Vector3)

## The line from the shoulder or hip to the end of the limb, in the space the limb is blended in.
func _along(sk: Skeleton3D, l: Dictionary) -> Vector3:
	var top := sk.get_bone_global_pose(l.ids[0]).origin
	if not l.leg:
		top = sk.get_bone_global_pose(_ids[3]).affine_inverse() * top
	var d: Vector3 = l.end - top
	return d.normalized() if d.length() > 0.02 else Vector3.DOWN

## How far to turn a about n to face the way b does.
static func _round(a: Vector3, b: Vector3, n: Vector3) -> float:
	var p := a - n * a.dot(n)
	var q := b - n * b.dot(n)
	return 0.0 if p.length() < 0.05 or q.length() < 0.05 else p.signed_angle_to(q, n)

## The turn of a hand, counted so that going from one to another never runs through a broken wrist.
static func _in_hand(t: float, l: Dictionary) -> float:
	var g: float = l.side
	var middle: float = (HAND[0] + HAND[1]) * 0.5
	return g * (middle + wrapf(g * t - middle, -PI, PI))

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

static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var f := from.normalized()
	var t := to.normalized()
	return Quaternion.IDENTITY if f.dot(t) > 0.999999 else Quaternion(f, t)

## Bone axes from the way it points and the way its front faces.
static func _frame(front: Vector3, along: Vector3) -> Basis:
	var y := along.normalized()
	var x := y.cross(front).normalized()
	return Basis(x, y, x.cross(y))

## A limit that is eased into rather than hit.
static func _within(v: float, lim: Array) -> float:
	const EASE := 0.14
	if v > (lim[0] + lim[1]) * 0.5:
		return v if v < lim[1] - EASE else lim[1] - EASE * exp(-(v - lim[1] + EASE) / EASE)
	return v if v > lim[0] + EASE else lim[0] + EASE * exp((v - lim[0] - EASE) / EASE)

func _steer(world: Transform3D) -> void:
	if aim_bone == "" or aim_shift == Vector3.ZERO:
		return
	var t: float = actor.at_time()
	var w := smoothstep(aim_at - 0.16, aim_at - 0.01, t) * (1.0 - smoothstep(aim_at + 0.04, aim_at + 0.20, t))
	if w > 0.0:
		var i := (0 if aim_bone.begins_with("foot") or aim_bone.begins_with("shin") else 2) + (0 if aim_bone.ends_with("_r") else 1)
		_limbs[i].end += world.basis.inverse() * aim_shift * w

func _plant(world: Transform3D, delta: float) -> void:
	if not _ready_once:
		_lock = 1.0 if feet else 0.0
		replant()
	_lock = move_toward(_lock, 1.0 if feet else 0.0, delta * (9.0 if feet else 12.0))
	var inv := world.affine_inverse()
	var floor_y := actor.global_position.y
	for i in 2:
		var l := _limbs[i]
		var f: Dictionary = _foot[i]
		var at: Vector3 = world * (l.end as Vector3)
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
			l.end = inv * at.lerp(out, _lock)

## Both feet have to be within reach: the hips come down for a long stance instead of a leg being pulled off the floor.
func _sink(sk: Skeleton3D) -> void:
	if _lock <= 0.0:
		return
	var down := 0.0
	for i in 2:
		var l := _limbs[i]
		var d: Vector3 = l.end - sk.get_bone_global_pose(l.ids[0]).origin
		var most: float = (l.l1 + l.l2) * 0.992
		var flat := Vector2(d.x, d.z).length()
		if l.end.y < 0.2 and d.length() > most and flat < most:
			down = maxf(down, -d.y - sqrt(most * most - flat * flat))
	if down > 0.0:
		sk.set_bone_pose_position(_ids[0], sk.get_bone_pose_position(_ids[0]) - Vector3(0, minf(down, 0.14) * _lock, 0))
		for i in [2, 3]:
			_limbs[i].end.y -= minf(down, 0.14) * _lock

## Works out every bone of a limb.
func _solve(sk: Skeleton3D, world: Transform3D, l: Dictionary) -> void:
	var ids: PackedInt32Array = l.ids
	var body := sk.get_bone_global_pose(l.parent).basis.orthonormalized()
	var top := sk.get_bone_global_pose(ids[0]).origin
	var d: Vector3 = l.end - top
	if not l.leg and d.length() < 0.19:
		# a fist cannot go through its own shoulder
		d += sk.get_bone_global_pose(_ids[3]).basis.z.normalized() * (0.19 - d.length()) * 1.6
	var n := d.normalized() if d.length() > 0.02 else -body.y
	# the last few centimetres of reach come slowly, so a limb never snaps straight
	var most: float = (l.l1 + l.l2) * 0.998
	var give := 0.012 if l.leg else 0.035
	var far := d.length()
	if far > most - give:
		far = most - give * exp(-(far - most + give) / give)
	far = maxf(far, absf(l.l1 - l.l2) + 0.06)
	var x: float = (l.l1 * l.l1 - l.l2 * l.l2 + far * far) / (2.0 * far)
	var h := sqrt(maxf(l.l1 * l.l1 - x * x, 0.0))
	var pole: Vector3 = l.pole
	pole -= n * pole.dot(n)
	pole = pole.normalized() if pole.length() > 0.03 else (body.z if l.leg else -body.z).slide(n).normalized()
	if _ready_once:
		var before: Vector3 = world.basis.orthonormalized().inverse() * (l.w_pole as Vector3) if l.leg else sk.get_bone_global_pose(_ids[3]).basis.orthonormalized() * (l.w_pole as Vector3)
		before -= n * before.dot(n)
		if before.length() > 0.1:
			var a := before.signed_angle_to(pole, n)
			if absf(a) > TURN_RATE * _step_time:
				pole = before.normalized().rotated(n, signf(a) * TURN_RATE * _step_time)
	var straight := body * (l.base as Basis)
	var upper := Basis.IDENTITY
	var swung := Basis.IDENTITY
	for k in 4:
		var u := n * x + pole * h
		upper = _frame(pole if l.leg else -pole, u)
		swung = Basis(_arc(straight.y, upper.y)) * straight
		if not l.leg:
			break
		# a hip lets the knee point out or in only so far
		var t := swung.z.signed_angle_to(upper.z, upper.y)
		var ok: float = l.side * _within(l.side * t, HIP)
		if absf(ok - t) < 0.002 or k == 3:
			break
		pole = pole.rotated(n, ok - t)
	var joint := top + n * x + pole * h
	var tip := top + n * far
	var lower := _frame(pole if l.leg else -pole, tip - joint)
	var end := Basis.IDENTITY
	var half := lower
	if l.leg:
		end = _ankle(l, lower)
		var on_shin := (lower.inverse() * end).get_rotation_quaternion()
		if _ready_once:
			var a := on_shin.angle_to(l.w_ankle)
			if a > TURN_RATE * _step_time:
				on_shin = (l.w_ankle as Quaternion).slerp(on_shin, TURN_RATE * _step_time / a)
				end = lower * Basis(on_shin)
		l.w_ankle = on_shin
	else:
		var t: float = l.side * _within(l.side * _in_hand(l.twist, l), HAND)
		if _ready_once:
			t = move_toward(l.w_twist, t, TURN_RATE * _step_time)
		end = lower * Basis(Vector3.UP, t) * (l.rest as Basis)
		half = Basis(lower.get_rotation_quaternion().slerp(_frame(end.z, lower.y).get_rotation_quaternion(), 0.55))
		l.twist = t
	_set_global(sk, ids[0], Basis(swung.get_rotation_quaternion().slerp(upper.get_rotation_quaternion(), 0.5 if l.leg else 0.45)))
	_set_global(sk, ids[1], upper)
	_set_global(sk, ids[2], lower)
	_set_global(sk, ids[3], half)
	_set_global(sk, ids[4], end)
	# remembered for the next hand-over
	if l.leg:
		var now := world * tip
		l.w_end2 = l.w_end if _ready_once else now
		l.w_end = now
		l.w_pole = world.basis.orthonormalized() * pole
		l.w_hold = world.basis.orthonormalized() * end
	else:
		var c := sk.get_bone_global_pose(_ids[3]).affine_inverse()
		var now := c * tip
		l.w_end2 = l.w_end if _ready_once else now
		l.w_end = now
		l.w_pole = c.basis.orthonormalized() * pole
		l.w_twist = l.twist

## Keeps the foot where an ankle can put it on this shin.
func _ankle(l: Dictionary, shin: Basis) -> Basis:
	var rest: Basis = l.rest
	var q := (shin.inverse() * (l.hold as Basis) * rest.inverse()).get_rotation_quaternion()
	var g: float = l.side
	var t := _about(Basis(q))
	var v := _vec(q * Quaternion(Vector3.UP, t).inverse())
	t = g * _within(g * t, ANKLE_TURN)
	v = Vector3(_within(v.x, ANKLE_TIP), clampf(v.y, -0.35, 0.35), g * _within(g * v.z, ANKLE_ROLL))
	return shin * Basis(_quat(v)) * Basis(Vector3.UP, t) * rest
