extends Node3D
## Plays whole fights without a picture and measures the bodies: limbs must not jump and standing feet must not slide.
## godot --headless --path . --fixed-fps 60 res://tests/smooth.tscn -- [fights]

const PARTS := ["head", "hips", "hand_l", "hand_r", "foot_l", "foot_r"]
const JUMP := 0.34                ## metres in a sixtieth of a second, a fast kick makes about 0.25
var x: Fight
var was := {}
var jumps := {}
var slide := 0.0
var planted := 0
var frames := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var fights := int(a[0]) if a.size() > 0 else 3
	for i in fights:
		seed(i)
		Game.new_run(20 + i)
		var f := Game.sign_prospect(0)
		Game.accept_offer(Game.offers[1])
		x = Fight.new()
		add_child(x)
		x.setup(f, f.booking.opponent, Game.make_fight(f), f.booking)
		x.start()
		var r: Dictionary = await x.finished
		print("fight %d: %s round %d" % [i, r.method, r.round])
		x.queue_free()
		x = null
		was.clear()
		await get_tree().process_frame
	print("%d frames, feet on the floor slide %.1f cm a second" % [frames, slide / maxf(planted / 60.0, 0.01) * 100.0])
	var n := 0
	for k in jumps:
		n += jumps[k][0]
		print("jump %s x%d, worst %.2f m" % [k, jumps[k][0], jumps[k][1]])
	print("SMOOTH" if n == 0 else "%d JUMPS" % n)
	get_tree().quit()

func _process(_d: float) -> void:
	if x == null or Engine.time_scale != 1.0 or x._t < 0.2:
		was.clear()
		return
	frames += 1
	for w in 3:
		var a: Actor = [x.actors[0], x.actors[1], x.ref][w]
		if x._cam_mode == "corner" or x.hud == null:
			was.clear()
			return
		for p in PARTS:
			var at := a.layer.seen(p)
			var k := "%d%s" % [w, p]
			if was.has(k):
				var d: float = at.distance_to(was[k])
				if d > JUMP:
					var id := "%s %s" % [["red", "blue", "ref"][w], a.current]
					var j: Array = jumps.get(id, [0, 0.0])
					jumps[id] = [j[0] + 1, maxf(j[1], d)]
				if p.begins_with("foot") and a.layer.feet and at.y - a.global_position.y < 0.10 and (was[k] as Vector3).y - a.global_position.y < 0.10:
					slide += Vector2(at.x - was[k].x, at.z - was[k].z).length()
					planted += 1
			was[k] = at
