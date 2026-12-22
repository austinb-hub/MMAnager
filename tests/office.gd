extends Node3D
## The 3D office over the live gym, seen from the office camera. Checks the clickable spots and the lamp, saves pictures.
## godot --path . res://tests/office.tscn -- <folder>

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var gym := GymView.new()
	add_child(gym)
	Game.new_run(5)       # nothing here may call save_run(), it would overwrite the real save
	var f := Game.sign_prospect(0)
	gym.add_office()
	var office := gym.office
	for i in 4:
		await get_tree().physics_frame
	var size := get_viewport().get_visible_rect().size
	var window := gym.cam.unproject_position(Vector3(-0.35, 1.55, -1.02))
	var bad := []
	var plan := _spot_at(office, gym.cam, "gym")
	if not Rect2(0, 90, size.x, size.y - 210).has_point(plan): bad.append("gym under the HUD or off screen")
	if plan.distance_to(gym.cam.unproject_position(Vector3(0.057, 0.80, -0.791))) > 2.0: bad.append("gym spot is not on the blueprint")
	if office.pick(gym.cam, gym.cam.unproject_position(Vector3(0.075, 0.763, -0.645))) != "gym": bad.append("blueprint does not open the gym")
	if office.pick(gym.cam, window) != "gym-window": bad.append("window does not open the gym")
	if office.pick(gym.cam, Vector2(size.x * 0.5, size.y * 0.92)) != "": bad.append("desk opens something")
	if office.pick(gym.cam, Vector2(size.x * 0.1, size.y * 0.62)) != "": bad.append("wall opens something")
	var desk_edge := gym.cam.unproject_position(Vector3(0, 0.714, 0.15)).y      # under the front of the desk top
	var chair := office.find_children("chair_*", "MeshInstance3D", true, false)
	if chair.is_empty(): bad.append("no chair")
	for m: MeshInstance3D in chair:
		for v in m.mesh.get_faces():
			if gym.cam.unproject_position(m.global_transform * v).y < desk_edge:
				bad.append(m.name + " covers the desk top")
				break
		if office._spot_of(m) != "": bad.append(m.name + " opens something")
	var cal := _spot_at(office, gym.cam, "calendar")
	if not Rect2(0, 90, size.x, size.y - 210).has_point(cal): bad.append("calendar under the HUD or off screen")
	if office.pick(gym.cam, cal + Vector2(0, 60)) != "calendar": bad.append("calendar does not open")
	var team := _spot_at(office, gym.cam, "team")
	if not Rect2(0, 90, size.x, size.y - 210).has_point(team): bad.append("corkboard under the HUD or off screen")
	if office.pick(gym.cam, team + Vector2(0, 60)) != "team": bad.append("corkboard does not open the corner")
	var phone := _spot_at(office, gym.cam, "phone")
	if not Rect2(0, 90, size.x, size.y - 210).has_point(phone): bad.append("phone under the HUD or off screen")
	if office.pick(gym.cam, phone + Vector2(20, 30)) != "phone": bad.append("phone does not open")
	var training := _spot_at(office, gym.cam, "training")
	if not Rect2(0, 90, size.x, size.y - 210).has_point(training): bad.append("clipboard under the HUD or off screen")
	if office.pick(gym.cam, gym.cam.unproject_position(Vector3(-0.03, 0.77, -0.10))) != "training": bad.append("clipboard is not clicked")
	for part: String in ["glove_left_mitt", "glove_right_mitt", "glove_right_thumb", "sports_tape_0_roll"]:
		var mesh := office.find_child(part, true, false) as MeshInstance3D
		var middle := gym.cam.unproject_position(mesh.global_transform * mesh.get_aabb().get_center())
		if not Rect2(0, 90, size.x, size.y - 210).has_point(middle): bad.append(part + " under the HUD or off screen")
		if office.pick(gym.cam, middle) != "training-gloves": bad.append(part + " does not open training")
	var scouting := _spot_at(office, gym.cam, "scouting")
	if not Rect2(0, 90, size.x, size.y - 210).has_point(scouting): bad.append("TV under the HUD or off screen")
	for part: String in ["tv_screen", "tape_1"]:
		var m := office.find_child(part, true, false) as MeshInstance3D
		if office.pick(gym.cam, gym.cam.unproject_position(m.global_transform * m.get_aabb().get_center())) != "scouting": bad.append(part + " does not open scouting")
	for part: String in ["pills_bottle", "pills_cap", "kit_tape_roll", "ice_pack", "cash_tin", "cash_lid", "cash_bill_0", "mug_cup"]:
		var m := office.find_child(part, true, false) as MeshInstance3D
		var opens := "" if part.begins_with("mug") else ("money" if part.begins_with("cash") else "recovery")
		var middle := gym.cam.unproject_position(m.global_transform * m.get_aabb().get_center())
		if part == "kit_tape_roll": middle.y += 14      # its middle is a hole
		if office.pick(gym.cam, middle) != opens: bad.append(part + " opens '%s'" % office.pick(gym.cam, middle))
	for key: String in ["recovery", "money"]:
		if not Rect2(0, 90, size.x, size.y - 210).has_point(_spot_at(office, gym.cam, key)): bad.append(key + " under the HUD or off screen")
	# the bills follow the cash
	var cash_now := Game.cash
	for want: Array in [[-300, 0], [0, 0], [499, 1], [500, 3], [4200, 6], [50000, 12]]:
		Game.cash = want[0]
		office.refresh()
		var bills := range(12).filter(func(i: int) -> bool: return (office.find_child("cash_bill_%d" % i, true, false) as Node3D).visible).size()
		if bills != want[1]: bad.append("$%d shows %d bundles" % [want[0], bills])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/office_cash_%d.png" % want[1])
	Game.cash = cash_now
	# the photos follow the team
	Game.staff = []
	office.refresh()
	if _photos(office) != 1: bad.append("corkboard shows more than the head coach when he is alone")
	Game.staff = ["duda", "lou", "rosa", "cho", "amado", "marsh"]
	office.refresh()
	if _photos(office) != Office.PHOTOS: bad.append("a big team does not fill the corkboard")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/office_full_team.png")
	Game.staff = ["duda", "lou"]
	office.refresh()
	if _photos(office) != 3: bad.append("corkboard keeps photos of people who left")
	# the page follows the days: day 9 is a Wednesday, second row; a fight on day 24, fourth row, Thursday
	await RenderingServer.frame_post_draw
	var before := office.prints.calendar.get_image() as Image
	Game.today = 9
	f.booking = {"day": 24}
	office.refresh()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var after := office.prints.calendar.get_image() as Image
	if not _has(before, 0, Kit.GOLD): bad.append("calendar does not mark the first day")
	if not _has(after, 9, Kit.GOLD): bad.append("calendar does not mark today")
	if not _has(after, 8, WallCalendar.PEN): bad.append("calendar does not cross off yesterday")
	if not _has(after, 24, WallCalendar.PEN): bad.append("calendar does not circle the fight")
	if _has(after, 20, WallCalendar.PEN): bad.append("calendar marks an empty day")
	# the report follows the fighter: a full bar, an empty one, and nothing filled in when there is nobody
	f.stats.boxing = 100.0
	f.stats.chin = 0.0
	if not await _bar_ends_red(office, 0): bad.append("report does not show a full boxing bar")
	if await _bar_ends_red(office, 3): bad.append("report fills the chin bar of a fighter with none")
	var team_now := Game.roster
	Game.roster = []
	if await _bar_ends_red(office, 0): bad.append("report shows stats with no fighter")
	(office.prints.report.get_image() as Image).save_png(out + "/report_nobody.png")
	Game.roster = team_now
	f.stats.boxing = 62.0
	f.stats.chin = 71.0
	await _bar_ends_red(office, 0)
	(office.prints.report.get_image() as Image).save_png(out + "/report.png")
	# the blueprint follows the gym: a new gym has only planned equipment and rooms, a full one has all of it
	for all: bool in [false, true]:
		Game.upgrades = Data.upgrades.keys() if all else []
		office.refresh()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		var drawn := office.prints.blueprint.get_image() as Image
		drawn.save_png(out + ("/blueprint_full.png" if all else "/blueprint_new.png"))
		var cage: Rect2 = GymPlan.PLACES.cage
		if drawn.get_pixelv(Vector2i(cage.get_center())).is_equal_approx(GymPlan.OWNED) != all: bad.append("blueprint shows the wrong cage")
		var last := GymPlan.WING.end + Vector2(-2, 3 * GymPlan.WING.size.y - 75)      # outer wall of the last room
		if range(-30, 30).all(func(y: int) -> bool: return drawn.get_pixelv(Vector2i(last) + Vector2i(0, y)).is_equal_approx(GymPlan.LINE)) != all: bad.append("blueprint shows the wrong rooms")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/office_full_gym.png")
	Game.upgrades = ["mats", "bag_pro", "weights"] as Array
	office.refresh()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	# a call: the light blinks and the handset rattles, then lies still again until the next ring
	var handset := office.find_child("phone_handset", true, false) as Node3D
	var light := office.find_child("phone_light", true, false) as MeshInstance3D
	if light.material_override: bad.append("phone light is on with nobody calling")
	office.phone_ringing = true
	var lifted := false
	var blinked := false
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 1200:
		await get_tree().process_frame
		lifted = lifted or handset.rotation.x < -0.01
		blinked = blinked or (light.material_override == null and Time.get_ticks_msec() - t > 300)
	if not lifted: bad.append("handset does not rattle")
	if not blinked or not light.material_override: bad.append("phone light does not blink")
	if not is_zero_approx(handset.rotation.x): bad.append("handset does not settle")
	await RenderingServer.frame_post_draw
	var on := get_viewport().get_texture().get_image()
	on.save_png(out + "/office.png")
	# the desk lamp's pool prints the desk top in full; off, it is night like the rest
	office.lamp_on = false
	office.phone_ringing = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var off := get_viewport().get_texture().get_image()
	off.save_png(out + "/office_lamp_off.png")
	if light.material_override: bad.append("phone light stays on after the call")
	var screen := office.find_child("tv_screen", true, false) as MeshInstance3D
	var lit := Vector2i(gym.cam.unproject_position(screen.global_transform * screen.get_aabb().get_center()) * Vector2(on.get_size()) / size)
	if absf(on.get_pixelv(lit).get_luminance() - off.get_pixelv(lit).get_luminance()) > 0.05: bad.append("TV screen changes with the desk lamp")
	var under := Vector2i(gym.cam.unproject_position(Vector3(-0.55, 0.76, -0.39)) * Vector2(on.get_size()) / size)
	if on.get_pixelv(under).get_luminance() < off.get_pixelv(under).get_luminance() * 1.1: bad.append("lamp does not light the desk")
	print("office ok" if bad.is_empty() else "office FAILED: %s" % ", ".join(bad))
	get_tree().quit(0 if bad.is_empty() else 1)

func _photos(office: Office) -> int:
	return range(Office.PHOTOS).filter(func(i: int) -> bool: return (office.find_child("photo_%d" % i, true, false) as Node3D).visible).size()

## Draws the report again and looks at the right end of a stat's bar.
func _bar_ends_red(office: Office, i: int) -> bool:
	office.refresh()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var at := FighterReport.BARS.position + Vector2(FighterReport.BARS.size.x - 6, i * FighterReport.ROW + FighterReport.BARS.size.y / 2)
	return (office.prints.report.get_image() as Image).get_pixelv(Vector2i(at)).is_equal_approx(FighterReport.RED)

## Is this colour printed in a day's square? Only while the page starts at day 0.
func _has(page: Image, d: int, color: Color) -> bool:
	var cell := WallCalendar.GRID.size * WallCalendar.SHEET / Vector2(7, WallCalendar.ROWS)
	var from := WallCalendar.GRID.position * WallCalendar.SHEET + Vector2(d % 7, d / 7) * cell
	for y in range(0, int(cell.y), 2):
		for x in range(0, int(cell.x), 2):
			var c := page.get_pixelv(Vector2i(from) + Vector2i(x, y))
			if Vector3(c.r - color.r, c.g - color.g, c.b - color.b).length() < 0.3:
				return true
	return false

func _spot_at(office: Office, cam: Camera3D, key: String) -> Vector2:
	return cam.unproject_position((office.find_child("spot_" + key, true, false) as Node3D).global_position)
