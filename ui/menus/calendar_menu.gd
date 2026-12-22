class_name CalendarMenu
extends Menu
## Everyone's week at a glance. Pick a stamp, tap or drag across days, then play until something comes up.

signal act(kind: String, fighter: Fighter)   ## the player wants to deal with what stopped the days

const LEFT := 340.0
const CELL := 134.0
const TOP := 226.0
const FAR := 28                    ## days ahead you can plan
const DAY_SECS := 1.5              ## how long each day shows while playing
const STOPS := {
	"fight": ["Fight night for %s", "To the fight"], "dayoff": ["%s has something to ask", "Hear him"], "date": ["%s has a special day", "Go"],
	"call": ["Today is your call for %s", "Play it"], "invite": ["Someone is calling for %s", "Phone"], "ready": ["%s is ready for a fight", "Phone"],
	"hurt": ["%s got hurt", "Look after him"], "quitting": ["%s is close to leaving", "Talk to him"], "cash": ["The next bills will put you in the red", "Money"], "left": ["%s has left the gym", "OK"]}

var playing := false
var _halt := false
var _monday := 0
var _brush := ""
var _pick := {}                    ## what the bottom bar chooses: {} for stamps, or {"what", "fighter"}
var _row := 0.0
var _days: Control
var _info: Control
var _cells: Array = []             ## per fighter, seven slabs
var _side: Array = []              ## per fighter, his line, focus and week controls
var _seen := {}                    ## fighter id -> forecast
var _lines := {}                   ## fighter id -> how his last day went
var _down := Vector2i(-1, -1)      ## the square under the finger: day, fighter
var _hold := 0.0
var _painting := false
var _held := false

func build() -> void:
	hud.visible = false
	_monday = Game.today - posmod(Game.today, 7)
	_layout()

func _layout() -> void:
	for c in body.get_children():
		c.queue_free()
	_side.clear()
	var n := Game.roster.size()
	_row = minf(134.0, 536.0 / maxi(1, n))
	for i in n:
		_make_side(Game.roster[i], TOP + i * _row)
	var grid := Control.new()
	grid.mouse_filter = Control.MOUSE_FILTER_STOP
	grid.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	grid.gui_input.connect(_grid_input)
	body.add_child(Kit.at(grid, LEFT, TOP, CELL * 7 + 20.0, _row * n))
	_days = Control.new()
	_days.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_days)
	for c in ["Bar", "Top"]:
		var h := Control.new()
		h.name = c
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(h)
	_info = Control.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_info)
	_fill()

func _make_side(f: Fighter, y: float) -> void:
	var s := Slab.new(Color(Kit.INK, 0.94))
	body.add_child(Kit.at(s, 20, y, LEFT - 16, _row - 8))
	s.add_child(Kit.at(Studio.make(f.look, 96, _row - 10, true), 20, 0))
	s.add_child(Kit.at(Kit.label(f.last_name, 30, "title"), 122, 8))
	var line := Kit.label("", 18, "bold", Kit.GOLD)
	line.clip_text = true
	s.add_child(Kit.at(line, 116, 44, 196, 24))
	var focus := Slab.button("", 20, Kit.DIM)
	s.add_child(Kit.at(focus, 104, _row - 54, 190, 38))
	focus.pressed.connect(_choose.bind("focus", f))
	var week := Slab.button("", 20, Kit.DIM)
	body.add_child(Kit.at(week, LEFT + CELL * 7 + 28, y, 268, 50))
	week.pressed.connect(_choose.bind("week", f))
	var again := Slab.button("Repeat every week", 20, Kit.GOLD, Kit.INK)
	body.add_child(Kit.at(again, LEFT + CELL * 7 + 18, y + 58, 264, 50))
	again.pressed.connect(func() -> void:
		Game.repeat_week(f, _monday)
		_fill())
	_side.append({"line": line, "focus": focus, "week": week, "again": again})

# ------------------------------------------------------------------ drawing

func _fill() -> void:
	_seen.clear()
	for f in Game.roster:
		_seen[f.id] = Game.forecast(f, maxi(1, _monday + 7 - Game.today))
	for c in _days.get_children():
		c.queue_free()
	_head()
	_cells.clear()
	for i in Game.roster.size():
		var f := Game.roster[i]
		var row := []
		for d in 7:
			row.append(_square(f, _monday + d, LEFT + d * CELL, TOP + i * _row))
		_cells.append(row)
		_fill_side(f, _side[i])
	_bar()
	_top()

func _head() -> void:
	for d in 7:
		var on := _monday + d == Game.today
		var l := Kit.label(Game.date_text(_monday + d).trim_suffix(" " + Game.date_text(_monday + d).split(" ")[2]), 23, "bold", Kit.GOLD if on else Kit.CREAM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_days.add_child(Kit.at(l, LEFT + d * CELL + 12, TOP - 34, CELL - 8, 28))
	var weeks := (_monday - (Game.today - posmod(Game.today, 7))) / 7
	var name_of: String = {-1: "Last week", 0: "This week", 1: "Next week"}.get(weeks, "In %d weeks" % weeks)
	_days.add_child(Kit.at(Kit.label(name_of, 28, "title"), 86, TOP - 44))
	for b in [["<", 24.0, -7, weeks > -1], [">", 262.0, 7, _monday + 7 <= Game.today + FAR]]:
		var s := Slab.button(b[0], 28, Kit.RED if b[3] else Kit.DIM)
		s.disabled = not b[3] or playing
		_days.add_child(Kit.at(s, b[1], TOP - 54, 56, 48))
		s.pressed.connect(func() -> void:
			_monday += b[2]
			_fill())

func _square(f: Fighter, d: int, x: float, y: float) -> Slab:
	var past := d < Game.today
	var lock := Game.locked_day(f, d)
	var was: Dictionary = f.diary.get(str(d), {})
	var empty := past and was.is_empty()          # before he joined
	var st: Dictionary = Data.stamps[was.get("stamp", "rest") if past else Game.stamp_for(f, d)]
	var s := Slab.new(Kit.DIM if empty else (Kit.INK if lock != "" else Color(String(st.color))))
	_days.add_child(Kit.at(s, x, y, CELL + 12, _row - 8))
	if d == Game.today:
		s.outline = Kit.CREAM
	elif lock != "":
		s.outline = Kit.RED
	if empty:
		s.modulate.a = 0.45
		return s
	var h := _row - 8
	s.add_child(Kit.at(Icon.make("lock" if lock != "" else st.icon, Kit.GOLD if lock != "" else Kit.CREAM, 34), CELL / 2.0 - 8, 14))
	var l := Kit.label(lock if lock != "" else st.name, 21 if lock == "" else 18, "bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if lock != "":
		Kit.wrap(l, CELL - 36)
	s.add_child(Kit.at(l, 20 if lock != "" else 10, h - 58 if past and lock == "" else 52, CELL - 36 if lock != "" else CELL - 8, 44))
	if past:
		s.modulate = Color(0.66, 0.62, 0.59)
		if lock == "":
			s.add_child(Kit.at(Icon.make("x", Color("ff6a55"), 60), CELL / 2.0 - 21, 3))
		if not was.why.is_empty():
			_flag(s)
	elif lock == "":
		var p: Dictionary = _seen[f.id][d - Game.today]
		var m := EnergyBar.new()
		m.value = p.energy
		m.low = not p.why.is_empty()
		s.add_child(Kit.at(m, 18, h - 26, CELL - 36, 11))
		if m.low:
			_flag(s)
	return s

## Something changes on the day. Tap the square to read why.
func _flag(s: Slab) -> void:
	var b := Slab.new(Kit.GOLD)
	s.add_child(Kit.at(b, CELL - 26, 6, 28, 28))
	b.add_child(Kit.at(Kit.label("!", 22, "title", Kit.INK), 9, 1))

func _fill_side(f: Fighter, c: Dictionary) -> void:
	var d := Game.days_to_fight(f)
	c.line.text = _lines.get(f.id, "No fight booked" if d < 0 else ("Fight tonight" if d == 0 else "Fight in %d day%s" % [d, "" if d == 1 else "s"]))
	c.focus.set_text("Focus: " + _art(f.focus))
	(c.focus.get_node("Text") as Label).modulate.a = 1.0 if f.focus == "" or Game.trainings(f).has(f.focus) else 0.45
	var own := "Own week"
	for id in Data.week_order:
		if f.week == Data.weeks[id].days:
			own = Data.weeks[id].name
	c.week.set_text("Week: " + own)
	c.again.visible = not playing and Game.week_as_usual(f, _monday) != f.week and _monday + 7 > Game.today

func _art(id: String) -> String:
	return "Balanced" if id == "" else String(Data.actions[id].name)

# ------------------------------------------------------------------ bottom bar

func _choose(what: String, f: Fighter) -> void:
	if playing:
		return
	_pick = {} if _pick.get("what") == what and _pick.get("fighter") == f else {"what": what, "fighter": f}
	_bar()

func _bar() -> void:
	var box := body.get_node("Bar")
	for c in box.get_children():
		c.queue_free()
	var items := []      # [title, sub, colour, icon, chosen, action]
	var line := "Pick a stamp, then tap or drag across days. Hold a day to see the plan."
	if _pick.is_empty():
		for id in Data.stamp_order:
			var s: Dictionary = Data.stamps[id]
			items.append([s.name, s.text, Color(String(s.color)), s.icon, _brush == id, func() -> void: _brush = "" if _brush == id else id])
	else:
		var f: Fighter = _pick.fighter
		if _pick.what == "week":
			line = "%s's usual week. This clears the days you painted." % f.first_name
			for id in Data.week_order:
				var w: Dictionary = Data.weeks[id]
				items.append([w.name, "%d Hard, %d Rest" % [w.days.count("hard"), w.days.count("rest")], Kit.DIM, "", f.week == w.days, func() -> void: Game.use_week(f, id)])
		else:
			line = "%s trains this every training day. Without a fight, only %s and Open gym are open to him." % [f.first_name, String(Data.actions[Data.staff[Game.head].skill].name)]
			for id in [""] + Data.actions_for("train").filter(func(x: String) -> bool: return not Data.actions[x].has("open")):
				items.append([_art(id), "", Kit.DIM, "", f.focus == id, func() -> void: Game.set_focus(f, id)])
	box.add_child(Kit.at(Kit.label(line, 20, "text"), 58, 768))
	var w := (1010.0 - 10.0 * (items.size() - 1)) / items.size()
	for i in items.size():
		var it: Array = items[i]
		var s := Slab.new(it[2])
		s.clickable = true
		s.disabled = playing
		s.outline = Kit.CREAM if it[4] else Color.TRANSPARENT
		box.add_child(Kit.at(s, 36 + i * (w + 10.0), 800, w + 12, 84))
		var x := 26.0
		if it[3] != "":
			s.add_child(Kit.at(Icon.make(it[3], Kit.CREAM, 34), 26, 24))
			x = 68.0
		var px := 27
		while px > 15 and Kit.font("title").get_string_size(String(it[0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - x - 10.0:
			px -= 1
		s.add_child(Kit.at(Kit.label(it[0], px, "title"), x, 16 if it[1] != "" else 26))
		if it[1] != "":
			s.add_child(Kit.at(Kit.label(it[1], 18, "text"), x - 5, 48))
		s.pressed.connect(func() -> void:
			it[5].call()
			_pick = {}
			_fill())

## The play button, and what stopped the days last time.
func _top() -> void:
	var box := body.get_node("Top")
	for c in box.get_children():
		c.queue_free()
	var old := body.get_node_or_null("Go")
	if old:
		old.free()
	var must := Game._must_answer()
	var b := go_button("Stop" if playing else "Play days", ("Halting" if _halt else "After this day") if playing else ("Answer first" if not must.is_empty() else "Until something\nneeds you"), func() -> void:
		if not playing:
			play(), not playing and not must.is_empty())
	b.name = "Go"
	if playing:
		return
	var all: Array = ([must] if not must.is_empty() else []) + Game.notices
	if all.is_empty():
		return
	var s: Dictionary = all[0]
	var f: Fighter = s.fighter
	var card := Slab.new(Kit.CREAM)
	card.shadow = 6.0
	box.add_child(Kit.at(card, 640, 20, 750, 104))
	var say := func(x: Dictionary) -> String:
		var t: String = STOPS[x.kind][0]
		return t % x.fighter.last_name if t.contains("%s") else t
	card.add_child(Kit.at(Kit.label(say.call(s), 29, "bold", Kit.INK), 40, 14 if all.size() > 1 else 32))
	if all.size() > 1:
		var rest := all.slice(1)
		var free: Array = rest.filter(func(x: Dictionary) -> bool: return x.kind == "ready").map(func(x: Dictionary) -> String: return x.fighter.last_name)
		var also: Array = rest.filter(func(x: Dictionary) -> bool: return x.kind != "ready").map(func(x: Dictionary) -> String: return say.call(x))
		if not free.is_empty():
			also.append("ready to fight: " + ", ".join(free))
		var more := Kit.label("Also " + "; ".join(also), 19, "text", Kit.INK)
		more.clip_text = true
		card.add_child(Kit.at(more, 34, 60, 470, 28))
	var go := Slab.button(STOPS[s.kind][1], 26, Kit.RED)
	card.add_child(Kit.at(go, 524, 22, 206, 60))
	go.pressed.connect(func() -> void: act.emit(s.kind, f))

# ------------------------------------------------------------------ painting

func _cell(p: Vector2) -> Vector2i:
	var r := floori(p.y / _row)
	var x := p.x - (_row - 8 - fposmod(p.y, _row)) * Kit.SLANT     # squares lean
	var c := floori(x / CELL)
	return Vector2i(c, r) if c >= 0 and c < 7 and r >= 0 and r < Game.roster.size() else Vector2i(-1, -1)

func _grid_input(e: InputEvent) -> void:
	if playing:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_clear_info()
			_down = _cell(e.position)
			_hold = 0.0
			_painting = false
			_held = false
		else:
			if _down.x >= 0 and not _painting and not _held and not _paint(_down):
				_show(_down)
			elif _held:
				_clear_info()
			_down = Vector2i(-1, -1)
	elif e is InputEventMouseMotion and _down.x >= 0 and not _held:
		var c := _cell(e.position)
		if c.x >= 0 and c != _down and _brush != "":
			if not _painting:
				_painting = true
				_paint(_down)
			_down = c
			_paint(c)

## A tap anywhere stops the days after this one.
func _input(e: InputEvent) -> void:
	if playing and not _halt and e is InputEventMouseButton and e.pressed:
		_halt = true
		_top.call_deferred()

func _process(delta: float) -> void:
	if _down.x >= 0 and not _painting and not _held:
		_hold += delta
		if _hold > 0.32:
			_held = true
			_show(_down)

## False when there is nothing to paint here, so the tap shows the day instead.
func _paint(c: Vector2i) -> bool:
	if _brush == "" or not Game.paint(Game.roster[c.y], _monday + c.x, _brush):
		return false
	Sfx.play("ui_tap", -14.0)
	_pick = {}
	_fill()
	return true

func _clear_info() -> void:
	for c in _info.get_children():
		c.queue_free()

func _show(c: Vector2i) -> void:
	_clear_info()
	var f := Game.roster[c.y]
	var d := _monday + c.x
	var lock := Game.locked_day(f, d)
	var past := d < Game.today
	var e: Dictionary = f.diary.get(str(d), {}) if past else _seen[f.id][d - Game.today]
	if e.is_empty():
		return
	var lines := []
	if lock != "" and not past:
		lines = [["It takes the whole day.", Kit.CREAM]]
	else:
		if not past and Game.stamp_for(f, d) == "call":
			lines.append(["You play this day by hand. If you leave it to the plan:", Kit.CREAM])
		lines.append([", ".join(e.picks) if not e.picks.is_empty() else "Nothing but sleep", Kit.CREAM])
		if not past:
			lines.append(["Wakes with about %d energy" % roundi(e.energy), Kit.METERS.energy])
	for w in e.why:
		lines.append([w, Color("FF9A8A")])
	var card := Slab.new(Kit.INK)
	card.outline = Kit.GOLD
	card.slant = 0.0
	card.shadow = 8.0
	var v := Kit.vbox(4)
	v.add_child(Kit.label("%s, %s" % [Game.date_text(d), lock if lock != "" else String(Data.stamps[e.stamp if past else Game.stamp_for(f, d)].name)], 28, "title", Kit.GOLD))
	for l in lines:
		v.add_child(Kit.wrap(Kit.label(l[0], 21, "bold", l[1]), 380))
	_info.add_child(card)
	card.add_child(v)
	v.position = Vector2(22, 14)
	v.reset_size()
	var h := v.get_combined_minimum_size().y + 32.0
	var y := TOP + (c.y + 1) * _row
	if y + h > 780.0:
		y = maxf(150.0, TOP + c.y * _row - h - 8.0)
	Kit.at(card, clampf(LEFT + c.x * CELL - 130.0, 20.0, 1150.0), y, 424, h)

# ------------------------------------------------------------------ playing days

func play() -> void:
	if playing:
		return
	playing = true
	_halt = false
	_brush = ""
	_pick = {}
	_clear_info()
	Game.day_done.connect(_on_day)
	while not _halt and Game.play_day():
		if not Game.active:
			break
		_monday = Game.today - posmod(Game.today, 7)
		if _side.size() != Game.roster.size():
			_layout()
		else:
			_fill()
		Sfx.play("ui_tap", -12.0)
		if not Game.stop().is_empty():
			break
		await get_tree().create_timer(DAY_SECS).timeout
	Game.day_done.disconnect(_on_day)
	playing = false
	_halt = false
	if Game.active:
		_fill()

func _on_day(f: Fighter, r: Dictionary) -> void:
	var bad: Array = r.notes.filter(func(n: Dictionary) -> bool: return not n.good)
	var got: Array = r.gains.keys()
	got.sort_custom(func(a: String, b: String) -> bool: return r.gains[a] > r.gains[b])
	if not bad.is_empty():
		_lines[f.id] = bad[0].text
	elif not got.is_empty():
		_lines[f.id] = ", ".join(got.slice(0, 2).map(func(k: String) -> String: return "%s +%.1f" % [Data.stat_short(k), r.gains[k]]))
	else:
		_lines[f.id] = r.get("locked", "Rested, %d energy" % roundi(r.to.energy))

func close() -> void:
	if not playing:
		super()

## Energy he should wake with. Red when the plan will have to ease off.
class EnergyBar extends Control:
	var value := 50.0
	var low := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2(-2, -2), size + Vector2(4, 4)), Kit.INK)
		draw_rect(Rect2(0, 0, size.x * value / 100.0, size.y), Color("FF4B3A") if low else Kit.CREAM)
