extends Node
## Clicks through the real game with real mouse events: from the first screen into the office, then every
## thing in the 3D office. Checks that each lights up under the cursor and opens its own menu and that the phone rings. Saves pictures.
## godot --path . res://tests/desk.tscn -- <folder>   Set APPDATA to a temp folder first, it saves the game.

## A mesh of each thing that nothing covers from the camera.
const THINGS := {"glove_left_mitt": "Train", "clipboard_sheet": "", "phone_keys": "Phone", "pills_bottle": "Life", "cash_tin": "Money", "tv_screen": "Scout", "tape_1": "Scout", "calendar_page": "Calendar", "blueprint_sheet": "Your gym", "photo_0_face": "Corner"}

var main: Node
var out := ""
var bad := []

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	DirAccess.remove_absolute(Game.SAVE_PATH)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.2).timeout
	await _snap("0_first_screen")
	await _click(_labelled(main.layer, "SIGN HIM"))
	await _click(_labelled(main.layer, "HIRE"))
	await get_tree().create_timer(0.5).timeout
	var office: Office = main.gym.office
	var cam: Camera3D = main.gym.cam
	var size := get_viewport().get_visible_rect().size

	if not office.phone_ringing: bad.append("phone does not ring for the first offers")
	await get_tree().create_timer(4.5).timeout      # the toast goes
	await _point(size / 2.0)
	await _snap("1_office")

	for n: String in THINGS:
		var m := office.find_child(n, true, false) as MeshInstance3D
		if m == null:
			bad.append("no " + n)
			continue
		await _point(_bare_point(m))
		var at := _bare_point(m)      # the camera leaned, so the thing has moved on the screen
		await _point(at)
		if office.hovered != office._spot_of(m) or m.get_instance_shader_parameter("hover") != 1.0: bad.append(n + " does not light up")
		await _snap("hover_" + n)
		await _opens(n, at, THINGS[n] if THINGS[n] != "" else Game.current().last_name)
		if n == "phone_keys":
			main.open_menu("phone")
			await _point(at)
			if office.hovered != "": bad.append("things light up behind a menu")
			main.menu.close()
			await get_tree().create_timer(0.3).timeout
	await _point(cam.unproject_position(Vector3(-0.35, 1.55, -1.02)))
	await _snap("hover_window")
	await _opens("window", cam.unproject_position(Vector3(-0.35, 1.55, -1.02)), "Your gym")
	await _click(Vector2(size.x * 0.5, size.y * 0.80))
	if main.menu: bad.append("the desk opens something")

	# the camera leans to the cursor
	for side: Array in [["2_lean_left", Vector2(2, 300)], ["3_lean_right", Vector2(size.x - 2, 700)]]:
		await _point(side[1])
		if absf(main.gym._leaned.x) < 0.9 or (main.gym._leaned.x < 0.0) != (side[0] == "2_lean_left"): bad.append("the camera does not follow the cursor")
		await _snap(side[0])
	print("desk ok" if bad.is_empty() else "desk FAILED: %s" % ", ".join(bad))
	get_tree().quit(0 if bad.is_empty() else 1)

func _opens(what: String, at: Vector2, title: String) -> void:
	await _click(at)
	if main.menu == null:
		bad.append("%s opens nothing" % what)
		return
	if _labelled(main.menu, title.to_upper()) == Vector2.ZERO: bad.append("%s does not open %s" % [what, title])
	if what == "calendar_page": await _snap("4_calendar")
	main.menu.close()
	await get_tree().create_timer(0.3).timeout

## A point of the thing with no chip or bubble over it.
func _bare_point(m: MeshInstance3D) -> Vector2:
	var box := m.get_aabb()
	var cam: Camera3D = main.gym.cam
	for y in range(1, 10):
		for x in range(1, 10):
			var at := cam.unproject_position(m.global_transform * (box.position + box.size * Vector3(x / 10.0, y / 10.0 if box.size.y > 0.02 else 0.5, y / 10.0)))
			var near := [Vector2.ZERO, Vector2(8, 0), Vector2(-8, 0), Vector2(0, 8), Vector2(0, -8)]      # not at the very edge, the camera moves
			if not _covered(at) and near.all(func(d: Vector2) -> bool: return main.gym.office.pick(cam, at + d) == main.gym.office._spot_of(m)):
				return at
	bad.append("%s is covered" % m.name)
	return Vector2.ZERO

func _covered(at: Vector2) -> bool:
	return main.desk.find_children("*", "Slab", true, false).any(func(s: Slab) -> bool: return s.is_visible_in_tree() and s.get_global_rect().has_point(at))

## Rests the cursor there until the camera has settled.
func _point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)
	await get_tree().create_timer(1.5).timeout

func _click(at: Vector2) -> void:
	for step: String in ["move", "down", "up"]:
		var e: InputEventMouse = InputEventMouseMotion.new() if step == "move" else InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		if e is InputEventMouseButton:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = step == "down"
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout

func _labelled(under: Node, text: String) -> Vector2:
	for l: Label in under.find_children("*", "Label", true, false):
		if l.text.to_upper() == text and l.is_visible_in_tree():
			return l.get_global_rect().get_center()
	return Vector2.ZERO

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
