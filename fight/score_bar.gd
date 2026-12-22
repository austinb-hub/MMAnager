class_name ScoreBar
extends Control
## The bar at the foot of the picture: names, corners, clock and rounds. When the fight is over the result takes the clock's place.

const SIZE := Vector2(568, 44)
const NAME_W := 188.0
const BLUE := Color("2A62BD")

var names := ["", ""]
var clock := "5:00":
	set(v):
		if v != clock:
			clock = v
			queue_redraw()
var round_now := 1:
	set(v):
		round_now = v
		queue_redraw()
var rounds := 3
var loser := -1                  ## his name goes dim
var accent := Kit.GOLD
var panel := Color("382C25")
var mark: Texture2D
var _dim := 0.0

static func make(who: Array, n_rounds: int, org: Dictionary) -> ScoreBar:
	var b := ScoreBar.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.names = who.map(func(s: String) -> String: return s.to_upper())
	b.rounds = n_rounds
	b.accent = Color(String(org.accent))
	b.panel = Color(String(org.panel))
	b.mark = load("res://assets/ui/orgs/%s.svg" % org.id)
	b.size = SIZE
	b.custom_minimum_size = SIZE
	return b

## text: "KO 1:12"
func finish(text: String, loses: int) -> void:
	clock = text
	loser = loses
	create_tween().tween_method(func(v: float) -> void:
		_dim = v
		queue_redraw(), 0.0, 1.0, 0.5)

func _draw() -> void:
	var h := SIZE.y
	var mid := SIZE.x - NAME_W * 2.0
	draw_rect(Rect2(Vector2.ZERO, SIZE), Kit.INK)
	draw_rect(Rect2(NAME_W, 0, mid, h), panel)
	draw_rect(Rect2(NAME_W, 0, h, h), accent)
	draw_texture_rect(mark, Rect2(NAME_W, 0, h, h), false)
	for i in 2:
		var fade := 1.0 - 0.62 * _dim if i == loser else 1.0
		draw_rect(Rect2(0.0 if i == 0 else SIZE.x - 12.0, 0, 12, h), Color(Kit.RED if i == 0 else BLUE, 1.0 if fade == 1.0 else fade))
		var px := 27
		while Kit.font("bold").get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > NAME_W - 38.0:
			px -= 1
		draw_string(Kit.font("bold"), Vector2(26.0 if i == 0 else SIZE.x - NAME_W, h / 2.0 + px * 0.355), names[i], HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, NAME_W - 26.0, px, Color(Kit.CREAM, fade))
	var room := mid - h - 12.0
	var px := 31
	while Kit.font("bold").get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	draw_string(Kit.font("bold"), Vector2(NAME_W + h + 6.0, h / 2.0 + px * 0.355), clock, HORIZONTAL_ALIGNMENT_CENTER, room, px, Kit.CREAM)
	# one marker a round: done, now, still to come
	var w := 24.0
	var full := rounds * w + (rounds - 1) * 6.0
	var x := (SIZE.x - full) / 2.0
	draw_rect(Rect2(x - 10.0, h, full + 20.0, 13), Kit.INK)
	for r in rounds:
		draw_rect(Rect2(x + r * (w + 6.0), h + 2.0, w, 6), Kit.CREAM if r + 1 < round_now else (Kit.GOLD if r + 1 == round_now else Color("6B5A4C")))
