class_name WallCalendar
extends Control
## The page on the painted wall calendar: last week, this week and the next three, drawn over the picture.
## Past days are crossed off, today is marked and fights are circled.

## The page in the picture: top left, top right, bottom right, bottom left.
const PAGE := [Vector2(149.5, 13), Vector2(386.5, 13), Vector2(416, 264.5), Vector2(196, 266)]
const PAPER := [Color("8b9093"), Color("94999b"), Color("938a89"), Color("827e80")]
const PEN := Color("7d1d19")
const PRINT := Color("26282b")
const ROWS := 5
const GRID := Rect2(0.06, 0.13, 0.88, 0.83)       ## the squares, as a share of the page

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func first_day() -> int:
	return maxi(0, Game.day() - posmod(Game.day(), 7) - 7)

## A point on the page, from shares of its width and height.
func _at(p: Vector2) -> Vector2:
	return (PAGE[0] as Vector2).lerp(PAGE[1], p.x).lerp((PAGE[3] as Vector2).lerp(PAGE[2], p.x), p.y)

## A point in the square of a day, from shares of the square.
func _in(i: int, x: float, y: float) -> Vector2:
	return _at(GRID.position + Vector2(i % 7 + x, i / 7 + y) * GRID.size / Vector2(7, ROWS))

func _write(text: String, i: int, x: float, y: float, px: int, color: Color) -> void:
	var down := (_in(i, x, y + 0.5) - _in(i, x, y)).normalized()
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, down, _in(i, x, y)))
	draw_string(Kit.font("bold"), Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw() -> void:
	if Game.current() == null:
		return
	draw_polygon(PackedVector2Array(PAGE), PackedColorArray(PAPER))
	for c in 7:
		_write("MTWTFSS"[c], c, 0.34, -0.2, 17, PRINT)
	for r in ROWS + 1:
		draw_line(_in(r * 7, 0, 0), _at(Vector2(GRID.end.x, GRID.position.y + GRID.size.y * r / ROWS)), Color(PRINT, 0.45), 1.0, true)
	for c in 8:
		var x := GRID.position.x + GRID.size.x * c / 7.0
		draw_line(_at(Vector2(x, GRID.position.y)), _at(Vector2(x, GRID.end.y)), Color(PRINT, 0.45), 1.0, true)
	var first := first_day()
	var fights := {}
	for f in Game.roster:
		if not f.booking.is_empty():
			fights[int(f.booking.day)] = fights.get(int(f.booking.day), false) or f == Game.current()
	for i in ROWS * 7:
		var d := first + i
		if d == Game.day():
			draw_colored_polygon(PackedVector2Array([_in(i, 0, 0), _in(i, 1, 0), _in(i, 1, 1), _in(i, 0, 1)]), Color(Kit.GOLD, 0.75))
		_write(Game.date_text(d).split(" ")[1], i, 0.1, 0.42, 13, PRINT)
		if d < Game.day():
			draw_line(_in(i, 0.14, 0.14), _in(i, 0.86, 0.88), PEN, 3.5, true)
			draw_line(_in(i, 0.8, 0.12), _in(i, 0.2, 0.9), PEN, 3.5, true)
		elif fights.has(d):
			var ring := PackedVector2Array()
			for k in 25:
				var a := TAU * k / 24.0
				ring.append(_in(i, 0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
			draw_polyline(ring, PEN, 4.0 if fights[d] else 2.0, true)
