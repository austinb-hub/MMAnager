extends Node
## Clicks through the real game with real mouse events: from the first screen into the office, then every tag and every
## thing in the 3D office. Checks that each opens its own menu and that the phone rings. Saves pictures.
## godot --path . res://tests/desk.tscn -- <folder>   Set APPDATA to a temp folder first, it saves the game.

const OPENS := {"training": "Train", "phone": "Phone", "recovery": "Life", "money": "Money", "scouting": "Scout", "team": "Corner", "gym": "Your gym", "calendar": "Calendar"}
## A mesh of each thing that nothing covers from the camera.
const THINGS := {"glove_left_mitt": "Train", "clipboard_sheet": "Train", "phone_keys": "Phone", "pills_bottle": "Life", "cash_tin": "Money", "tv_screen": "Scout", "tape_1": "Scout", "calendar_page": "Calendar", "blueprint_sheet": "Your gym", "photo_0_face": "Corner"}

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

	# somebody calls: the badge, the light and the ring that shakes the tag
	if not main.desk._badge.get_parent().visible or not office.phone_ringing: bad.append("phone does not ring for the first offers")
	var rings := [0]
	office.rang.connect(func() -> void: rings[0] += 1)
	office._rung = Office.RING_GAP
	var shook := false
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		shook = shook or main.desk._tags.phone.rotation != 0.0
	if rings[0] != 1 or not shook: bad.append("the phone tag does not shake with the ring (%d rings)" % rings[0])
	await get_tree().create_timer(4.5).timeout      # the toast goes
	await _point(size / 2.0)
	await _snap("1_office")

	for k: String in OPENS:
		var tag: Slab = main.desk._tags[k]
		if tag.get_global_rect().get_center().distance_to(office.tag_at(cam, k)) > 3.0: bad.append(k + " tag is not on its thing")
		await _opens(k + " tag", tag.get_global_rect().get_center(), OPENS[k])
	await _opens("name tag", main.desk._name_tag.get_global_rect().get_center(), Game.current().last_name)
	for n: String in THINGS:
		var m := office.find_child(n, true, false) as MeshInstance3D
		if m == null:
			bad.append("no " + n)
			continue
		await _opens(n, _bare_point(m), THINGS[n])
	await _opens("window", cam.unproject_position(Vector3(-0.35, 1.55, -1.02)), "Your gym")
	await _click(Vector2(size.x * 0.5, size.y * 0.80))
	if main.menu: bad.append("the desk opens something")

	# the camera leans to the cursor, and the tags go with it
	for side: Array in [["2_lean_left", Vector2(2, 300)], ["3_lean_right", Vector2(size.x - 2, 700)]]:
		await _point(side[1])
		if absf(main.gym._leaned.x) < 0.9 or (main.gym._leaned.x < 0.0) != (side[0] == "2_lean_left"): bad.append("the camera does not follow the cursor")
		for k: String in OPENS:
			if not Rect2(Vector2.ZERO, size).encloses(main.desk._tags[k].get_global_rect()): bad.append("%s tag off screen in %s" % [k, side[0]])
		await _snap(side[0])
	print("desk ok" if bad.is_empty() else "desk FAILED: %s" % ", ".join(bad))
	get_tree().quit(0 if bad.is_empty() else 1)

func _opens(what: String, at: Vector2, title: String) -> void:
	await _click(at)
	if main.menu == null:
		bad.append("%s opens nothing" % what)
		return
	if _labelled(main.menu, title.to_upper()) == Vector2.ZERO: bad.append("%s does not open %s" % [what, title])
	if what == "calendar tag": await _snap("4_calendar")
	main.menu.close()
	await get_tree().create_timer(0.3).timeout

## A point of the thing with no tag, chip or bubble over it.
func _bare_point(m: MeshInstance3D) -> Vector2:
	var box := m.get_aabb()
	var cam: Camera3D = main.gym.cam
	for y in range(1, 10):
		for x in range(1, 10):
			var at := cam.unproject_position(m.global_transform * (box.position + box.size * Vector3(x / 10.0, y / 10.0 if box.size.y > 0.02 else 0.5, y / 10.0)))
			if main.gym.office.pick(cam, at) == main.gym.office._spot_of(m) and not _covered(at):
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
