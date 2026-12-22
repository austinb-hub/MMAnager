class_name FighterReport
extends Control
## The report on the clipboard: who the current fighter is and how good he is. Drawn into a texture for the
## sheet of the 3D clipboard (see page_viewport). It lies flat and small in the shot, so the print is big. Fighters have no photo, so the portrait is a silhouette.

const SHEET := Vector2(816, 1086)       ## pixels, same shape as clipboard_sheet in office.blend
const PAPER := Color("f0e3c4")
const PRINT := Color("17120f")
const TAN := Color("b8a884")
const TRACK := Color("cdbd97")
const RED := Color("c8321f")
const PEN := Color("2a62a8")
const STATS: Array[String] = ["boxing", "wrestling", "cardio", "chin"]
const LEFT := 36.0
const RIGHT := 780.0
const BARS := Rect2(372, 372, 408, 48)  ## the first bar; the others are ROW apart
const ROW := 122.0

## A viewport with the report in it. Add it to the tree; call refresh() on the report when the fighter changes.
static func page_viewport() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = SHEET
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var report := FighterReport.new()
	report.name = "report"
	vp.add_child(report)
	return vp

func refresh() -> void:
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func _write(text: String, x: float, y: float, width: float, px: int, color: Color, kind := "bold", align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var wide := Kit.font(kind).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if wide > width:      # long names shrink to fit
		px = int(px * width / wide)
	draw_string(Kit.font(kind), Vector2(x, y), text, align, width, px, color)

func _draw() -> void:
	var f := Game.current()
	draw_rect(Rect2(Vector2.ZERO, SHEET), PAPER)
	draw_rect(Rect2(LEFT, 40, RIGHT - LEFT, 134), PRINT)
	_write("FIGHTER REPORT", LEFT + 16, 142, RIGHT - LEFT - 32, 104, PAPER, "title", HORIZONTAL_ALIGNMENT_CENTER)
	_write(f.full_name().to_upper() if f else "NO FIGHTER", LEFT, 270, 540, 92, PRINT)
	if f:
		_write(f.record(), 590, 270, RIGHT - 590, 92, RED, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
	# head and shoulders
	draw_rect(Rect2(LEFT, 312, 300, 474), TAN)
	draw_circle(Vector2(186, 474), 84, PRINT)
	draw_colored_polygon(PackedVector2Array([Vector2(50, 786), Vector2(62, 666), Vector2(94, 624), Vector2(152, 600), Vector2(156, 540),
		Vector2(216, 540), Vector2(220, 600), Vector2(278, 624), Vector2(310, 666), Vector2(322, 786)]), PRINT)
	for i in STATS.size():
		var bar := Rect2(BARS.position + Vector2(0, i * ROW), BARS.size)
		_write(STATS[i].to_upper(), bar.position.x, bar.position.y - 8, bar.size.x, 66, PRINT)
		draw_rect(bar, TRACK)
		if f:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(f.stats[STATS[i]] / 100.0, 0.0, 1.0), bar.size.y)), RED)
	if f:
		_notes()

## Three lines of handwriting that say nothing, the same every time.
func _notes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for j in 3:
		var x := LEFT + 6.0
		var y := 866.0 + j * 84.0
		var end := rng.randf_range(560.0, 740.0)
		while x < end:
			var word := PackedVector2Array()
			for i in rng.randi_range(4, 9):
				word.append(Vector2(x, y - [-14.0, -6.0, 6.0, 14.0, 22.0][rng.randi() % 5]))
				x += 13.0
			draw_polyline(word, PEN, 9.0, true)
			x += 24.0
