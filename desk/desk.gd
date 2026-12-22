class_name Desk
extends Control
## The desk itself. A painted picture with a real hole for the window, so the live gym shows through.
## Object positions come from desk/spots.json, written by the same script that renders the picture.

signal opened(what: String)
signal end_day
signal play_days
signal finish_day
signal answered(yes: bool)
signal pick_fighter

const LABELS := {"training": "Train", "phone": "Phone", "cal": "", "recovery": "Life", "money": "Money", "scouting": "Scout", "team": "Corner", "gym": "Gym"}
const CALENDAR := Rect2(150, 0, 265, 265)      ## the wall calendar in the picture

var _spots := {}
var _wall: WallCalendar
var _tags := {}
var _hud: Hud
var _fight: Slab
var _fight_n: Label
var _fight_t: Label
var _date: Slab                   ## the next special day he has agreed to
var _bubble: Control
var _bubble_text: Label
var _tour: Control                ## the head coach, pointing at the calendar
var _tour_text: Label
var _yes: Slab
var _no: Slab
var _end: Slab
var _play: Slab
var _roster: Control
var _toast_y := 0
var _glow: TextureRect
var _tv: ColorRect
var _t := 0.0
var _badge: Label
var _ring := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://desk/spots.json"))
	_spots = d
	var img := TextureRect.new()
	img.texture = preload("res://assets/ui/desk.png")
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(img)
	_wall = WallCalendar.new()
	add_child(_wall)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = TextureRect.new()
	_glow.texture = preload("res://assets/textures/soft.png")
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.material = add
	_glow.modulate = Color(0.55, 0.32, 0.14, 0.35)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lp: Array = _spots.lamp
	add_child(Kit.at(_glow, lp[0] - 260, lp[1] - 190, 520, 420))
	_tv = ColorRect.new()
	_tv.material = add
	_tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv: Array = _spots.areas.tv
	add_child(Kit.at(_tv, tv[0], tv[1], tv[2], tv[3]))
	_spots.areas["calendar"] = [CALENDAR.position.x, CALENDAR.position.y, CALENDAR.size.x, CALENDAR.size.y]
	_spots["calendar"] = [150, 296]
	for k in LABELS.keys() + ["calendar"]:
		_make_spot(k)
	_make_bubble()
	_make_tour()
	_fight = Slab.new(Kit.RED)
	_fight.clickable = true
	_fight.shadow = 6.0
	add_child(Kit.at(_fight, -30, 436, 330, 98))
	_fight_n = Kit.label("25", 86, "title")
	_fight.add_child(Kit.at(_fight_n, 58, 6))
	_fight_t = Kit.label("", 30, "title")
	_fight.add_child(Kit.at(_fight_t, 168, 24))
	_fight.pressed.connect(func() -> void: opened.emit("phone"))
	_date = Slab.new(Kit.INK)
	_date.shadow = 6.0
	add_child(Kit.at(_date, -30, 546, 330, 46))
	_date.add_child(Kit.at(Kit.label("", 22, "bold"), 58, 9))
	_roster = Control.new()
	_roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_roster)
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup()
	_play = Slab.button("Finish day", 30, Kit.GOLD, Kit.INK)
	add_child(Kit.at(_play, 868, 754, 206, 64))
	_play.pressed.connect(func() -> void:
		if _by_hand(): finish_day.emit()
		else: play_days.emit())
	_end = Slab.button("End day", 30)
	add_child(Kit.at(_end, 868, 826, 196, 64))
	_end.pressed.connect(func() -> void: end_day.emit())

func _make_spot(k: String) -> void:
	var r: Array = _spots.areas[k]
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	add_child(Kit.at(b, r[0], r[1], r[2], r[3]))
	b.pressed.connect(func() -> void: _open(k))
	var a: Array = _spots[k]
	var t := Slab.button("Calendar" if k == "calendar" else (LABELS[k] if LABELS[k] != "" else "Fighter"), 29, Kit.RED if k == "training" else Kit.INK)
	t.shadow = 6.0
	add_child(t)
	t.position = Vector2(a[0], a[1]) - t.size / 2.0
	t.pressed.connect(func() -> void: _open(k))
	_tags[k] = t
	if k == "phone":
		var bd := Slab.new(Kit.CREAM)
		_badge = Kit.label("3", 24, "title", Kit.RED)
		_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bd.add_child(Kit.at(_badge, 0, 2, 38, 30))
		t.add_child(Kit.at(bd, t.size.x - 20, -14, 40, 34))

func _open(k: String) -> void:
	Sfx.play("ui_tap", -8.0)
	opened.emit({"training": "train", "recovery": "life", "cal": "fighter", "scouting": "scout", "team": "corner"}.get(k, k))

func _make_bubble() -> void:
	_bubble = Control.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.visible = false
	add_child(Kit.at(_bubble, 498, 92))
	var s := Slab.new(Kit.CREAM)
	s.slant = 0.0
	s.shadow = 5.0
	_bubble.add_child(Kit.at(s, 0, 0, 206, 186))
	var tail := Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(204, 40), Vector2(240, 34), Vector2(204, 74)])
	tail.color = Kit.CREAM
	_bubble.add_child(tail)
	_bubble_text = Kit.wrap(Kit.label("", 21, "bold", Kit.INK), 180)
	s.add_child(Kit.at(_bubble_text, 14, 10))
	_yes = Slab.button("Go on", 25, Kit.GREEN)
	s.add_child(Kit.at(_yes, 6, 126, 104, 50))
	_yes.pressed.connect(func() -> void: _answer(true))
	_no = Slab.button("No", 25, Kit.RED)
	s.add_child(Kit.at(_no, 110, 126, 88, 50))
	_no.pressed.connect(func() -> void: _answer(false))

func _make_tour() -> void:
	_tour = Control.new()
	_tour.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Kit.at(_tour, 452, 60))
	var s := Slab.new(Kit.CREAM)
	s.slant = 0.0
	s.shadow = 5.0
	_tour.add_child(Kit.at(s, 0, 0, 350, 190))
	var tail := Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(2, 50), Vector2(-40, 66), Vector2(2, 86)])
	tail.color = Kit.CREAM
	_tour.add_child(tail)
	_tour_text = Kit.wrap(Kit.label("", 21, "bold", Kit.INK), 298)
	s.add_child(Kit.at(_tour_text, 16, 10))
	var show := Slab.button("Show me", 25, Kit.GREEN)
	s.add_child(Kit.at(show, 12, 130, 150, 50))
	show.pressed.connect(func() -> void: _open("calendar"))
	var no := Slab.button("No thanks", 25, Kit.RED)
	s.add_child(Kit.at(no, 168, 130, 150, 50))
	no.pressed.connect(func() -> void:
		Game.end_tour()
		refresh())

## He has started his day, or today is stamped as yours, so the plan only offers to finish it.
func _by_hand() -> bool:
	var f := Game.current()
	return f.used > 0 or Game.stamp_for(f, Game.day()) == "call"

func _answer(yes: bool) -> void:
	_bubble.visible = false
	answered.emit(yes)

func refresh() -> void:
	var f := Game.current()
	if f == null:
		return
	_hud.refresh()
	var name_tag: Slab = _tags.cal
	name_tag.set_text(f.first_name)
	_bubble.visible = not f.request.is_empty()
	if _bubble.visible:
		_bubble_text.text = f.request.text
		_no.visible = not f.request.get("required", false)
	_wall.queue_redraw()
	_tour.visible = Game.offers_tour() and not _bubble.visible
	_tour_text.text = "%s says: “Let me run the week. Set it on the calendar, and I'll call you when something comes up.”" % Game.head_name()
	_end.visible = not _bubble.visible and not f.day_over
	_play.visible = _end.visible
	_play.set_text("Finish day" if _by_hand() else "Play days")
	var calls := Game.offers.filter(func(o: Dictionary) -> bool: return o.fighter == f.id).size()
	if not f.booking.is_empty(): calls = 0
	if not f.invite.is_empty(): calls += 1
	_badge.text = str(calls)
	_badge.get_parent().visible = calls > 0
	_date.visible = not f.dates.is_empty()
	if _date.visible:
		var ahead := int(f.dates[0].day) - Game.day()
		var l: Label = _date.get_child(0)
		l.text = "%s %s" % [f.dates[0].name, "tomorrow" if ahead == 1 else "in %d days" % ahead]
		_date.size.x = 96 + Kit.font("bold").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_date.queue_redraw()
	var d := Game.days_to_fight(f)
	if f.booking.is_empty():
		_fight_n.text = "0"
		_fight_n.visible = false
		_fight_t.text = "NO FIGHT\nBOOKED"
		_fight_t.position.x = 66
		_fight.size.x = 250
	else:
		_fight_n.visible = true
		_fight_n.text = str(d) if d > 0 else "FIGHT"
		var w := Kit.font("title").get_string_size(_fight_n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 86).x
		_fight_t.text = ("DAYS TO\n" if d != 1 else "DAY TO\n") + String(f.booking.opponent.last_name).to_upper() if d > 0 else "TONIGHT\nv " + String(f.booking.opponent.last_name).to_upper()
		_fight_t.position.x = 74 + w
		_fight.size.x = 74 + w + maxf(130.0, Kit.font("title").get_string_size(_fight_t.text.split("\n")[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x) + 40
	_fight.queue_redraw()
	_draw_roster()

func _draw_roster() -> void:
	for c in _roster.get_children():
		c.queue_free()
	if Game.roster.size() < 2 and Game.roster_cap() < 2:
		return
	var x := 1586.0
	var y := 300.0
	for i in Game.roster.size():
		var f := Game.roster[i]
		var on := i == Game.selected
		var free := not f.day_over
		var s := Slab.new(Kit.GOLD if on else Kit.INK)
		s.clickable = true
		s.disabled = not free
		var ink := Kit.INK if on else Kit.CREAM
		_roster.add_child(Kit.at(s, x - 250, y, 250, 62))
		s.add_child(Kit.at(Kit.label(f.last_name, 28, "title", ink), 26, 6))
		var status := "%d%% of day left" % f.left() if free else "Done for today"
		s.add_child(Kit.at(Kit.label(status, 18, "bold", ink), 20, 35))
		s.pressed.connect(func() -> void: Game.select(f))
		y += 70.0
	if Game.roster.size() < Game.roster_cap():
		var b := Slab.button("+ Sign a fighter", 24, Kit.RED)
		_roster.add_child(Kit.at(b, x - 236, y, 230, 50))
		b.pressed.connect(func() -> void: pick_fighter.emit())

func toast(text: String, good: bool) -> void:
	var s := Slab.new(Kit.GREEN if good else Color("8a2a20"))
	s.shadow = 6.0
	var w := Kit.font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	add_child(Kit.at(s, 800 - w / 2.0 - 34, 700 - _toast_y * 62, w + 68, 54))
	s.add_child(Kit.at(Kit.label(text, 25, "bold"), 34, 11))
	_toast_y = (_toast_y + 1) % 4
	Sfx.play("good" if good else "bad", -10.0)
	var t := create_tween()
	t.tween_property(s, "modulate:a", 1.0, 0.15).from(0.0)
	t.tween_interval(3.6)
	t.tween_property(s, "modulate:a", 0.0, 0.4)
	t.tween_callback(func() -> void:
		s.queue_free()
		_toast_y = 0)

func _process(delta: float) -> void:
	_t += delta
	_glow.modulate.a = 0.34 + 0.025 * sin(_t * 2.1) + 0.012 * sin(_t * 17.0)
	_tv.color = Color(0.30, 0.38, 0.5, 1.0) * (0.10 + 0.05 * sin(_t * 9.0) + 0.03 * sin(_t * 23.0))
	if visible and _badge.get_parent().visible:
		_ring -= delta
		if _ring <= 0.0:
			_ring = 14.0
			var p: Slab = _tags.phone
			var tw := create_tween()
			for i in 6:
				tw.tween_property(p, "rotation", 0.05 if i % 2 == 0 else -0.05, 0.05)
			tw.tween_property(p, "rotation", 0.0, 0.05)
			Sfx.play("phone", -16.0)
