extends Node3D
## Films chosen moments of a fight up close, for checking the moves.
## godot res://tests/fight_shots.tscn -- <folder> <what> [every n-th frame]
## what: exchange, reactions, defence, tko, start, reel:<1..3>, ko:<move>, down, sub:<hold>, escape:<hold>, takedown, sprawl, ground, verdict, circle

var x: Fight
var out := ""
var every := 2
var n := 0
var filming := false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	every = int(a[2]) if a.size() > 2 else 2
	seed(11)
	Game.new_run(6)
	var f := Game.sign_prospect(0)
	Game.accept_offer(Game.offers[1])
	var sim := Game.make_fight(f)
	x = Fight.new()
	add_child(x)
	x.setup(f, f.booking.opponent, sim, f.booking)
	x.at = [Vector3(-0.83, 0, 0), Vector3(0.83, 0, 0)]
	x.hud.visible = false
	x._cam_mode = "side"
	x._place(0.0)
	x._aim_camera(1000.0)
	for i in 4:
		await get_tree().process_frame
	filming = true
	var w := String(a[1]).split(":")
	await call("_" + w[0], w[1] if w.size() > 1 else "")
	get_tree().quit()

func _process(_d: float) -> void:
	if not filming:
		return
	if n % every == 0:
		_snap(n)
	n += 1

func _snap(k: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [out, k])

func _hit(side: int, list: Array) -> void:
	var seq := []
	for e in list:
		seq.append({"move": e[0], "res": e[1], "heavy": e.size() > 2})
	await x._strikes({"side": side, "seq": seq})

func _exchange(_w: String) -> void:
	await _hit(0, [["jab", "hit"], ["cross", "hit", 1]])
	await x.wait(0.4)
	await _hit(1, [["low_kick", "hit"], ["hook", "miss"]])
	await x.wait(0.3)
	await _hit(0, [["body_hook", "hit"], ["hook", "hit", 1]])
	await x.wait(0.5)

func _reactions(_w: String) -> void:
	for m in ["head_kick", "body_kick", "front_kick", "uppercut", "body_cross", "knee", "elbow"]:
		await _hit(0, [[m, "hit", 1]])
		await x.wait(0.35)

func _defence(_w: String) -> void:
	for m in [["jab", "block"], ["cross", "miss"], ["hook", "miss"], ["low_kick", "block"], ["body_kick", "block"], ["head_kick", "miss"]]:
		await _hit(1, [m])
		await x.wait(0.3)

func _circle(_w: String) -> void:
	await x._circle({"dur": 1.4, "dir": 1})
	await x._circle({"dur": 1.4, "dir": -1})

func _ko(w: String) -> void:
	await _hit(0, [["jab", "hit"], [w, "ko", 1]])
	x.sim.result = {"method": "KO"}
	await x._show_stoppage(0)

func _down(_w: String) -> void:
	await _hit(0, [["cross", "down", 1]])
	await x._show({"type": "knockdown_wait", "side": 0})
	await x.wait(0.4)

func _takedown(_w: String) -> void:
	await x._takedown({"side": 0, "ok": true})
	await x.wait(0.3)

func _sprawl(_w: String) -> void:
	await x._takedown({"side": 1, "ok": false})
	await x.wait(0.4)

func _mount(top: int) -> void:
	x._top = top
	x._ground = true
	x.at[top] = x._off(1 - top, Fight.PAIR)
	x.actors[top].play("mount_top_idle", 0.0)
	x.actors[1 - top].play("mount_bottom_idle", 0.0)

func _ground(_w: String) -> void:
	_mount(0)
	await x.wait(0.4)
	await x._ground_strikes({"side": 0, "seq": [{"move": "mount_punch_r", "res": "hit", "heavy": true}, {"move": "mount_punch_l", "res": "block", "heavy": false}, {"move": "mount_elbow", "res": "hit", "heavy": true}]})
	await x._show({"type": "standup", "side": 1})
	await x.wait(0.3)

func _tko(_w: String) -> void:
	_mount(0)
	await x.wait(0.4)
	await x._ground_strikes({"side": 0, "seq": [{"move": "mount_punch_r", "res": "hit", "heavy": true}, {"move": "mount_punch_l", "res": "ko", "heavy": true}]})
	x.sim.result = {"method": "TKO"}
	await x._show_stoppage(0)

func _sub(w: String) -> void:
	var s := 1 if w.ends_with("2") else 0
	w = w.trim_suffix("2")
	_mount(s)
	await x.wait(0.3)
	await x._submission({"side": s, "ok": true, "hold": w})
	x.sim.result = {"method": "Submission", "hold": w}
	await x._show_tap(s)

func _escape(w: String) -> void:
	_mount(0)
	await x.wait(0.3)
	await x._submission({"side": 0, "ok": false, "hold": w})

func _verdict(_w: String) -> void:
	await x._decision({"winner": 0})

func _start(_w: String) -> void:
	await x._show({"type": "round_start", "round": 1, "dur": 2.0})
	await x._circle({"dur": 1.4, "dir": 1})

## Three short stretches of a fight for a video, filmed every frame.
func _reel(part: String) -> void:
	match part:
		"1":
			await x.wait(0.3)
			await _hit(0, [["jab", "block"], ["cross", "hit", 1]])
			await x.wait(0.25)
			await _hit(1, [["low_kick", "hit"], ["hook", "miss"]])
			await x._circle({"dur": 0.8, "dir": 1})
			await _hit(0, [["body_hook", "hit"], ["uppercut", "hit", 1]])
			await _hit(1, [["body_kick", "block"]])
			await x.wait(0.3)
		"2":
			await x._takedown({"side": 0, "ok": true})
			await x._ground_strikes({"side": 0, "seq": [{"move": "mount_punch_r", "res": "hit", "heavy": true}, {"move": "mount_elbow", "res": "block", "heavy": false}]})
			await x._submission({"side": 0, "ok": true, "hold": "armbar"})
			x.sim.result = {"method": "Submission", "hold": "armbar"}
			x._show_tap(0)
			await x.wait(2.4)
		"3":
			await _hit(1, [["jab", "miss"]])
			await _hit(0, [["cross", "hit"], ["head_kick", "ko", 1]])
			x.sim.result = {"method": "KO"}
			x._show_stoppage(0)
			await x.wait(1.9)
