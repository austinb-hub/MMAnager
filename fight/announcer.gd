class_name Announcer
extends Control
## The man at the desk. He calls the fight in speech bubbles from the top left corner. What he can say is in data/announcer.json:
## "big" lines come in a gold burst and cut in on anything, "always" lines are never skipped, and of the ordinary
## "comment" lines he makes one to three a round.

const FACE := Rect2(36, 36, 96, 96)
const NUMBERS := ["zero", "one", "two", "three", "four", "five"]
const GAP := 5.0                 ## seconds between two ordinary comments

var _face: TextureRect
var _shut: Texture2D = preload("res://assets/ui/announcer.svg")
var _open: Texture2D = preload("res://assets/ui/announcer_talk.svg")
var _bubble: Bubble
var _left := 0.0                 ## how long this line stays
var _words := 0.0                ## how long his mouth moves
var _t := 0.0
var _rank := 0                   ## 0 quiet, 1 a comment, 2 always, 3 big
var _next: Array = []            ## a line that had to wait
var late := false                ## the round is running out, so if he has said nothing yet the next thing will do
var _budget := 2
var _said := 0
var _round := 0
var _rest := 0.0
var _decks := {}
var _fade: Tween

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face = TextureRect.new()
	_face.texture = _shut
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.modulate.a = 0.0
	add_child(Kit.at(_face, FACE.position.x, FACE.position.y, FACE.size.x, FACE.size.y))

func new_round(n: int) -> void:
	_round = n
	_budget = randi_range(1, 3)
	_rest = 0.0
	_said = 0
	late = false

## a did it, b had it done to him.
func call_out(event: String, a := "", b := "", move := "") -> void:
	var e: Dictionary = Data.announcer[event]
	if e.kind == "comment":
		if _rank > 0 or _budget <= 0 or _rest > 0.0 or (randf() > float(e.chance) and not (late and _said == 0)):
			return
		_budget -= 1
		_said += 1
		_rest = GAP
	var line := _deal(event).format({"a": a, "b": b, "move": move, "n": NUMBERS[clampi(_round, 0, 5)]})
	say(line.left(1).to_upper() + line.substr(1), 0.0, {"comment": 1, "always": 2, "big": 3}[e.kind])

## Says exactly this. secs 0 is long enough to read it.
func say(text: String, secs := 0.0, rank := 2) -> void:
	if _rank == 3 and rank < 3:
		_next = [text, secs, rank]
		return
	_next = []
	_clear()
	_rank = rank
	_words = 0.25 + text.length() * 0.035
	_left = secs if secs > 0.0 else 1.25 + text.length() * 0.045
	var mouth := Vector2(FACE.end.x + 4.0, FACE.get_center().y + 6.0)
	_bubble = Bubble.make(text, mouth, rank == 3, 52 if rank == 3 and text.length() < 12 else 44)
	_bubble.place(mouth, 40.0)
	add_child(_bubble)
	_bubble.pop()
	_show_face(1.0, 0.08)

## The first part, a pause, then the rest of the sentence.
func say_in_two(first: String, second: String, pause: float, secs: float) -> void:
	say(first + second, pause + secs)
	var b := _bubble
	b.hold_back(first)
	get_tree().create_timer(pause, false).timeout.connect(func() -> void:
		if is_instance_valid(b):
			b.finish()
			b.pop())

func hush() -> void:
	_next = []
	_clear()
	_rank = 0
	_show_face(0.0, 0.05)

func talking() -> bool:
	return _rank > 0

## Goes through every version of a line before any comes round again.
func _deal(event: String) -> String:
	var deck: Array = _decks.get(event, [])
	if deck.is_empty():
		deck = (Data.announcer[event].lines as Array).duplicate()
		deck.shuffle()
		_decks[event] = deck
	return deck.pop_back()

func _clear() -> void:
	if is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null

func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)      # slow motion does not slow him down
	_t += delta
	_rest -= delta
	if _rank == 0:
		return
	_left -= delta
	_words -= delta
	_face.texture = _open if _words > 0.0 and fmod(_t, 0.2) < 0.12 else _shut
	if _left > 0.0:
		return
	_rank = 0
	if not _next.is_empty():
		var n := _next
		say(n[0], n[1], n[2])
		return
	var b := _bubble
	_bubble = null
	_show_face(0.0, 0.25)
	if is_instance_valid(b):
		var tw := create_tween()
		tw.tween_property(b, "modulate:a", 0.0, 0.2)
		tw.tween_callback(b.queue_free)

func _show_face(a: float, secs: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_face, "modulate:a", a, secs)
