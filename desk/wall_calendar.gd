class_name WallCalendar
extends Control
## The page on the wall calendar: last week, this week and the next three. Drawn over the poster picture, or into
## a texture for the page of the 3D calendar (see page_viewport).
## Past days are crossed off, today is marked and fights are circled.

## The empty page in the picture, below its red band: top left, top right, bottom right, bottom left.
const PAGE := [Vector2(150.4, 17.8), Vector2(403.2, 17.9), Vector2(431.1, 264.6), Vector2(196.2, 265.8)]
const PEN := Color("a3231a")
const PRINT := Color("17120f")
const ROWS := 5
const SHEET := Vector2(832, 784)                  ## pixels of the 3D page, same shape as calendar_page in office.blend
const GRID := Rect2(0.06, 0.13, 0.88, 0.83)       ## the squares, as a share of the page

var corners := PAGE
var print_scale := 1.0      ## size of the letters
var pen_scale := 1.0        ## width of the lines

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## A calendar that draws flat into a viewport, for the 3D page. Add the viewport to the tree; call refresh() on the
## calendar in it when the days change.
static func page_viewport() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = SHEET
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paper := ColorRect.new()
	paper.color = Color("f0e3c4")
	paper.size = SHEET
	vp.add_child(paper)
	var cal := WallCalendar.new()
	cal.name = "calendar"
	cal.corners = [Vector2.ZERO, Vector2(SHEET.x, 0), SHEET, Vector2(0, SHEET.y)]
	cal.print_scale = 4.6      # the wall is seen from the side, so bigger and thicker than on the poster
	cal.pen_scale = 4.0
	vp.add_child(cal)
	return vp

func refresh() -> void:
	queue_redraw()
	var vp := get_viewport() as SubViewport
	if vp:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE

static func first_day() -> int:
	return maxi(0, Game.day() - posmod(Game.day(), 7) - 7)

## A point on the page, from shares of its width and height.
func _at(p: Vector2) -> Vector2:
	return (corners[0] as Vector2).lerp(corners[1], p.x).lerp((corners[3] as Vector2).lerp(corners[2], p.x), p.y)

## A point in the square of a day, from shares of the square.
func _in(i: int, x: float, y: float) -> Vector2:
	return _at(GRID.position + Vector2(i % 7 + x, i / 7 + y) * GRID.size / Vector2(7, ROWS))

func _write(text: String, i: int, x: float, y: float, px: int, color: Color) -> void:
	var down := (_in(i, x, y + 0.5) - _in(i, x, y)).normalized()
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, down, _in(i, x, y)))
	draw_string(Kit.font("bold"), Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * print_scale), color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw() -> void:
	if Game.current() == null:
		return
	for c in 7:
		_write("MTWTFSS"[c], c, 0.34, -0.2, 17, PRINT)
	for r in ROWS + 1:
		draw_line(_in(r * 7, 0, 0), _at(Vector2(GRID.end.x, GRID.position.y + GRID.size.y * r / ROWS)), Color(PRINT, 0.45), pen_scale, true)
	for c in 8:
		var x := GRID.position.x + GRID.size.x * c / 7.0
		draw_line(_at(Vector2(x, GRID.position.y)), _at(Vector2(x, GRID.end.y)), Color(PRINT, 0.45), pen_scale, true)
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
			draw_line(_in(i, 0.14, 0.14), _in(i, 0.86, 0.88), PEN, 3.5 * pen_scale, true)
			draw_line(_in(i, 0.8, 0.12), _in(i, 0.2, 0.9), PEN, 3.5 * pen_scale, true)
		elif fights.has(d):
			var ring := PackedVector2Array()
			for k in 25:
				var a := TAU * k / 24.0
				ring.append(_in(i, 0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
			draw_polyline(ring, PEN, (4.0 if fights[d] else 2.0) * pen_scale, true)
