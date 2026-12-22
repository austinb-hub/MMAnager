extends Node
## Drives the real game and saves pictures of it, for checking looks without a screen.
## godot --path . res://tests/shots.tscn -- <folder> <scene>

var out := "/tmp"
var main: Node

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	seed(4)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	await call("_" + a[1])
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)

func _begin(s := 5) -> Fighter:
	for c in main.layer.get_children():
		c.queue_free()
	Game.new_run(s)
	var f := Game.sign_prospect(0)
	main._refresh()
	main._fade.color.a = 0.0
	return f

func _pick() -> void:
	await _frames(20)
	main._fade.color.a = 0.0
	await _frames(2)
	await _snap("pick")

func _desk() -> void:
	_begin()
	await _frames(24)
	await _snap("desk")

func _menus() -> void:
	var f := _begin()
	for m in ["train", "recover", "phone", "gym", "corner", "money"]:
		main.open_menu(m)
		await _frames(26)
		await _snap("menu_" + m)
		main.menu.close()
		await _frames(2)
	Game.accept_offer(Game.offers[1])
	f.scouted = 40.0
	f.camp_buffs = ["clear_head", "strong_hips"]
	for m in ["fighter", "scout", "phone"]:
		main.open_menu(m)
		await _frames(26)
		await _snap("menu2_" + m)
		main.menu.close()
		await _frames(2)

func _gym() -> void:
	_begin()
	Game.cash = 99999
	for id in Data.upgrade_order:
		Game.buy_upgrade(id)
	main.desk.visible = false
	main.gym.rebuild()
	await _frames(20)
	await _snap("gym_full")

func _fight() -> void:
	var f := _begin()
	Game.accept_offer(Game.offers[1])
	f.camp_buffs = ["battle_tested"]
	main._fight_night(f)
	await _frames(10)
	Engine.time_scale = 1.0
	var n := int(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 else 14
	var every := float(OS.get_cmdline_user_args()[3]) if OS.get_cmdline_user_args().size() > 3 else 1.5
	for i in n:
		await get_tree().create_timer(every).timeout
		await _snap("fight_%02d" % i)

func _moments() -> void:
	var f := _begin(6)
	Game.accept_offer(Game.offers[1])
	f.camp_buffs = ["battle_tested", "homework"]
	main.desk.visible = false
	main.remove_child(main.gym)
	var sim := Game.make_fight(f)
	var x := Fight.new()
	add_child(x)
	x.setup(f, f.booking.opponent, sim, f.booking)
	x.gap = 1.4
	x._cam_mode = "side"
	await _frames(12)
	await _snap("m0_stance")
	x._strikes({"side": 0, "seq": [{"move": "jab", "res": "block", "heavy": false}, {"move": "cross", "res": "hit", "heavy": true, "target": "head"}]})
	await _frames(7)
	await _snap("m1_cross")
	await _frames(12)
	x._strikes({"side": 1, "seq": [{"move": "head_kick", "res": "block", "heavy": false}]})
	await _frames(6)
	await _snap("m2_kick")
	await _frames(14)
	sim.sides[1].cut = 0.7
	sim.sides[1].head = 40.0
	x._takedown({"side": 0, "ok": true})
	await _frames(8)
	await _snap("m3_shot")
	await _frames(12)
	x._ground_strikes({"side": 0, "seq": [{"move": "mount_punch_r", "res": "hit", "heavy": true}, {"move": "mount_elbow", "res": "hit", "heavy": true}]})
	await _frames(4)
	await _snap("m4_ground")
	await _frames(14)
	sim.sides[0].cut = 0.8
	sim.sides[0].head = 30.0
	x._break({"round": 1, "dur": 7.0, "type": "break"})
	await _frames(14)
	await _snap("m5_corner")
	await _frames(80)
	x._ground = false
	x._strikes({"side": 0, "seq": [{"move": "hook", "res": "ko", "heavy": true}]})
	await _frames(11)
	await _snap("m6_ko")
	await _frames(20)
	x._celebrate(0)
	await _frames(16)
	await _snap("m7_win")
