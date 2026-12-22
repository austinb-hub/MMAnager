class_name GymPlan
extends Control
## The blueprint of the gym on the desk. What the player owns is solid, what he can still get is dashed. Drawn into a
## texture for the sheet of the 3D blueprint (see page_viewport). It lies flat and small in the shot, so the lines are thick.

const SHEET := Vector2(1380, 885)       ## pixels, same shape as blueprint_sheet in office.blend
const BLUE := Color("2a62a8")
const LINE := Color("d9e6ea")
const PLANNED := Color("8fb1d8")
const OWNED := Color("5f90c6")          ## fill of the equipment he owns
const THICK := 16.0
const NAME := 560.0                     ## room for the gym level's name; long ones shrink to fit
const HALL := Rect2(100, 60, 900, 600)  ## the first room, with the equipment
const WING := Rect2(1000, 60, 280, 150) ## the room that gym level 2 adds; each later level adds one below it
## Where each piece of equipment in data/upgrades.json stands.
const PLACES := {
	"mats": Rect2(140, 105, 270, 230),
	"treadmill_pro": Rect2(460, 105, 130, 230),
	"cage": Rect2(645, 95, 310, 310),
	"bag_pro": Rect2(330, 450, 110, 110),
	"weights": Rect2(490, 430, 190, 150),
	"ice_bath": Rect2(735, 450, 220, 130),
}

## A viewport with the plan in it. Add it to the tree; call refresh() on the plan when an upgrade is bought.
static func page_viewport() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = SHEET
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var plan := GymPlan.new()
	plan.name = "blueprint"
	vp.add_child(plan)
	return vp

func refresh() -> void:
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SHEET), BLUE)
	var level: Dictionary = Game.gym_level()
	# rooms still to come first, so that the walls that stand cover their dashes
	for built: bool in [false, true]:
		for i in Data.gym_levels.size() - 1:
			if (int(level.level) >= i + 2) == built:
				var room := _corners(Rect2(WING.position + Vector2(0, i * WING.size.y), WING.size))
				if built:
					_shape(room, true)
				else:      # the room above draws the wall between them
					_dashes(room if i == 0 else room.slice(1))
	_shape(_corners(HALL), true)
	for x in [170, 260]:      # the two old bags that every gym has
		draw_arc(Vector2(x, 505), 32, 0, TAU, 32, LINE, THICK, true)
	for id: String in PLACES:
		_equipment(id, PLACES[id], Game.upgrades.has(id))
	draw_string(Kit.font("title"), Vector2(100, 832), "THE GYM", HORIZONTAL_ALIGNMENT_LEFT, -1, 150, LINE)
	var called := String(level.name).to_upper()
	var wide := Kit.font("bold").get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x
	draw_string(Kit.font("bold"), Vector2(1280 - NAME, 830), called, HORIZONTAL_ALIGNMENT_RIGHT, NAME, int(84 * minf(1.0, NAME / wide)), LINE)

func _equipment(id: String, r: Rect2, owned: bool) -> void:
	var c := r.get_center()
	match id:
		"cage":
			_shape(_round(c, r.size.x / 2, 8), owned, OWNED)
		"bag_pro":
			_shape(_round(c, r.size.x / 2, 24), owned, OWNED)
		"weights":      # a barbell from above
			if owned:
				_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y))
			else:
				_dashes([Vector2(r.position.x, c.y), Vector2(r.end.x, c.y)])
			for x: float in [r.position.x + 20, r.end.x - 60]:
				_shape(_corners(Rect2(x, r.position.y, 40, r.size.y)), owned, OWNED)
		_:
			_shape(_corners(r), owned, OWNED)
	if not owned:
		return
	match id:
		"mats":
			_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y))
			_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y))
		"treadmill_pro":
			_line(r.position + Vector2(0, 50), Vector2(r.end.x, r.position.y + 50))
		"ice_bath":
			draw_rect(r.grow(-34), LINE)

func _corners(r: Rect2) -> PackedVector2Array:
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]

func _round(c: Vector2, radius: float, sides: int) -> PackedVector2Array:
	return range(sides).map(func(i: int) -> Vector2: return c + Vector2.from_angle((i + 0.5) * TAU / sides) * radius)

func _shape(pts: PackedVector2Array, solid: bool, fill := BLUE) -> void:
	if solid and fill != BLUE:
		draw_colored_polygon(pts, fill)
	if solid:
		pts.append_array([pts[0], pts[1]])      # one corner more, or the first one stays open
		draw_polyline(pts, LINE, THICK, true)
	else:
		pts.append(pts[0])
		_dashes(pts)

## A dashed line along these points; the dashes run on around the corners.
func _dashes(pts: PackedVector2Array) -> void:
	var walked := 0.0
	for i in pts.size() - 1:
		var long := pts[i].distance_to(pts[i + 1])
		var at := -fmod(walked, 44.0)
		while at < long:
			if at + 26.0 > 0.0:
				draw_line(pts[i].lerp(pts[i + 1], maxf(at, 0.0) / long), pts[i].lerp(pts[i + 1], minf(at + 26.0, long) / long), PLANNED, 10.0, true)
			at += 44.0
		walked += long

func _line(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, LINE, THICK, true)
