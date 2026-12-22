extends Node3D
## The 3D office over the live gym, seen from the office camera. Checks the clickable spots and saves a picture.
## godot --path . res://tests/office.tscn -- <folder>

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var gym := GymView.new()
	add_child(gym)
	var office := Office.new()
	add_child(office)
	gym.cam.fov = GymView.OFFICE_CAM.fov
	gym.cam.look_at_from_position(GymView.OFFICE_CAM.pos, GymView.OFFICE_CAM.look)
	for i in 4:
		await get_tree().physics_frame
	var size := get_viewport().get_visible_rect().size
	var window := office.tag_at(gym.cam, "gym") - Vector2(0, 80)
	var bad := []
	if not Rect2(Vector2.ZERO, size).has_point(window): bad.append("gym tag off screen")
	if office.pick(gym.cam, window) != "gym": bad.append("window does not open the gym")
	if office.pick(gym.cam, Vector2(size.x * 0.5, size.y * 0.92)) != "": bad.append("desk opens something")
	if office.pick(gym.cam, Vector2(size.x * 0.1, size.y * 0.3)) != "": bad.append("wall opens something")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/office.png")
	print("office ok" if bad.is_empty() else "office FAILED: %s" % ", ".join(bad))
	get_tree().quit(0 if bad.is_empty() else 1)
