class_name Desk
extends Control
## What lies flat over the 3D office: tags on the things you can open, the HUD, messages and buttons.
## The things themselves are clicked in the scene, see Office.pick and docs/office_3d.md.

signal opened(what: String)
signal end_day
signal play_days
signal finish_day
signal answered(yes: bool)
signal pick_fighter

const LABELS := {"training": "Train", "phone": "Phone", "recovery": "Life", "money": "Money", "scouting": "Scout", "team": "Corner", "gym": "Gym", "calendar": "Calendar"}
const TAG_PX := 22
const TAG_HEIGHT := 36.0          ## small enough to leave the things in view
const NAME_TAG := Vector2(0, 112)     ## the fighter's own tag from the Train tag, clear of the report between them

var gym: GymView                  ## set before adding to the scene, with its office
var _tags := {}                   ## Office spot -> Slab
var _name_tag: Slab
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
var _badge: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := Control.new()      # under everything else, so it gets the clicks nothing flat has taken
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.gui_input.connect(_on_view_input.bind(view))
	add_child(view)
	for k in LABELS:
		_make_tag(k)
	_name_tag = _tag("Fighter", Kit.INK, "fighter")
	gym.office.rang.connect(_shake_phone)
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

func _on_view_input(e: InputEvent, view: Control) -> void:
	if not e is InputEventMouse:
		return
	var k := gym.office.pick(gym.cam, e.position)
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if k != "" else Control.CURSOR_ARROW
	if k != "" and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		Sfx.play("ui_tap", -8.0)
		_open(k)

func _tag(text: String, color: Color, what: String) -> Slab:
	var t := Slab.button(text, TAG_PX, color)
	t.custom_minimum_size.y = TAG_HEIGHT
	t.size = t.custom_minimum_size
	t.shadow = 4.0
	add_child(t)
	t.pressed.connect(_open.bind(what))
	return t

func _make_tag(k: String) -> void:
	var t := _tag(LABELS[k], Kit.RED if k == "training" else Kit.INK, k)
	_tags[k] = t
	if k == "phone":
		var bd := Slab.new(Kit.CREAM)
		_badge = Kit.label("3", 24, "title", Kit.RED)
		_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bd.add_child(Kit.at(_badge, 0, 2, 38, 30))
		t.add_child(Kit.at(bd, t.size.x - 16, -20, 40, 34))

func _open(k: String) -> void:
	opened.emit({"training": "train", "recovery": "life", "scouting": "scout", "team": "corner"}.get(k, k))

func _make_bubble() -> void:
	_bubble = Control.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.visible = false
	add_child(Kit.at(_bubble, 476, 130))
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
	add_child(Kit.at(_tour, 268, 60))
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
	_name_tag.set_text(f.first_name)
	_bubble.visible = not f.request.is_empty()
	if _bubble.visible:
		_bubble_text.text = f.request.text
		_no.visible = not f.request.get("required", false)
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
	gym.office.phone_ringing = calls > 0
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
	var y := 436.0      # under the corkboard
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

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		gym.lean = (e.position / size * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)

## The tags stay on their things while the camera leans toward the cursor.
func _process(_delta: float) -> void:
	if not visible:
		return
	for k: String in _tags:
		_tags[k].position = gym.office.tag_at(gym.cam, k) - _tags[k].size / 2.0
		_tags[k].position.x = clampf(_tags[k].position.x, 6.0, size.x - _tags[k].size.x - 6.0)      # the side walls can lean out of the frame
	_name_tag.position = _tags.training.position + _tags.training.size / 2.0 + NAME_TAG - _name_tag.size / 2.0

## In step with the handset, which rattles in its cradle.
func _shake_phone() -> void:
	if not is_visible_in_tree():
		return
	var tw := create_tween()
	for i in 6:
		tw.tween_property(_tags.phone, "rotation", 0.05 if i % 2 == 0 else -0.05, 0.05)
	tw.tween_property(_tags.phone, "rotation", 0.0, 0.05)
	Sfx.play("phone", -16.0)
