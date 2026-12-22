class_name TileRow
extends Control
## A row of leaning picture tiles. One is selected and bigger. Hold any for the full numbers.
## item: {id, title, facts:[...], picture:Texture2D, look:{}, locked:"", rows:[[k, v]], graph:[...], graph_name:"", owned:bool}

signal chosen(index: int)

const H_BIG := 560.0
const H_SMALL := 486.0
const GAP := 14.0

var items: Array = []
var selected := 0
var _tiles: Array[Slab] = []
var _width := 1480.0

func setup(list: Array, start := 0, width := 1480.0) -> void:
	items = list
	selected = clampi(start, 0, maxi(0, list.size() - 1))
	_width = width
	size = Vector2(width, H_BIG)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build(true)

func select(i: int) -> void:
	if i == selected:
		return
	selected = i
	_build(false)
	chosen.emit(i)

func _layout(i: int) -> Rect2:
	var n := items.size()
	var small := minf(330.0, (_width - 380.0 - GAP * (n - 1) - H_BIG * Kit.SLANT) / maxf(1.0, n - 1)) if n > 1 else 0.0
	var big := minf(430.0, _width - (small + GAP) * (n - 1) - H_BIG * Kit.SLANT)
	var x := 0.0
	for j in i:
		x += (big if j == selected else small) + GAP
	var on := i == selected
	var h := H_BIG if on else H_SMALL
	return Rect2(x, H_BIG - h, (big if on else small) + h * Kit.SLANT, h)

func _build(first: bool) -> void:
	for t in _tiles:
		t.queue_free()
	_tiles.clear()
	for i in items.size():
		var it: Dictionary = items[i]
		var r := _layout(i)
		var on := i == selected
		var t := Slab.new(Color("2a211c"))
		t.clickable = true
		t.shadow = 12.0
		t.outline = Kit.GOLD if on else Color.TRANSPARENT
		t.picture = it.get("picture")
		t.picture_dim = (1.0 if on else 0.72) * (0.45 if it.get("locked", "") != "" and not it.get("owned", false) else 1.0)
		add_child(Kit.at(t, r.position.x, r.position.y, r.size.x, r.size.y))
		_tiles.append(t)
		if it.has("look"):
			var st := Studio.make(it.look, r.size.x - 40.0, r.size.y - 110.0, true)
			t.add_child(Kit.at(st, 34, 8))
		_caption(t, it, r.size, on)
		t.pressed.connect(select.bind(i))
		t.held.connect(_on_held.bind(i))
		if first:
			t.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(0.03 * i)
			tw.tween_property(t, "modulate:a", 1.0, 0.10)
			tw.parallel().tween_property(t, "position:x", r.position.x, 0.22).from(r.position.x + 90.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _caption(t: Slab, it: Dictionary, dims: Vector2, on: bool) -> void:
	var inner := dims.x - dims.y * Kit.SLANT
	var ink := Kit.INK if on else Kit.CREAM
	var px := 54
	if not on:
		px = 38
	var title := String(it.title).to_upper()
	while px > 22 and Kit.font("title").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > inner - 46.0:
		px -= 2
	var facts: Array = it.get("facts", [])
	var locked: String = it.get("locked", "")
	var lines := facts.size() if not on else ceili(facts.size() / 2.0)
	if locked != "":
		lines = 1
	var h := px * 1.12 + 26.0 + lines * 27.0
	var bar := Slab.new(Kit.GOLD if on else Color(Kit.INK, 0.94))
	t.add_child(Kit.at(bar, 0, dims.y - h, dims.x - (dims.y - h) * Kit.SLANT, h))
	bar.add_child(Kit.at(Kit.label(it.title, px, "title", ink), h * Kit.SLANT + 14.0, 8))
	var y := 14.0 + px * 1.08
	if locked != "":
		bar.add_child(Kit.at(Icon.make("lock" if not it.get("owned", false) else "bolt", ink, 20), 26, y + 2))
		bar.add_child(_fit(Kit.label(locked, 21 if on else 19, "bold", ink), 52, y, inner - 44.0))
		return
	if on:
		var x := 28.0
		for i in facts.size():
			var l := Kit.label(String(facts[i]), 23, "bold", ink)
			bar.add_child(Kit.at(l, x, y))
			x += maxf((inner - 40.0) / 2.0, 120.0)
			if i % 2 == 1:
				x = 24.0
				y += 27.0
	else:
		for f in facts:
			bar.add_child(_fit(Kit.label(String(f), 20, "bold", ink), 28.0, y, inner - 24.0))
			y += 27.0

## Shrinks a line until it fits its tile.
func _fit(l: Label, x: float, y: float, w: float) -> Label:
	var px := l.get_theme_font_size("font_size")
	while px > 13 and Kit.font("bold").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	return Kit.at(l, x, y) as Label

func _on_held(on: bool, i: int) -> void:
	if not on:
		_build(false)
		return
	if i != selected:
		selected = i
		_build(false)
		chosen.emit(i)
	var it: Dictionary = items[i]
	var t := _tiles[i]
	# keep listening for the release on the new tile
	t._down = true
	t._is_held = true
	var cover := Slab.new(Color("1f1815"))
	cover.outline = Kit.GOLD
	t.add_child(Kit.at(cover, 0, 0, t.size.x, t.size.y))
	var k := t.size.y * Kit.SLANT
	cover.add_child(Kit.at(Kit.label(it.title, 40, "title", Kit.GOLD), k + 16, 20))
	var y := 78.0
	for r in it.get("rows", []):
		var x := (t.size.y - y) * Kit.SLANT + 18.0
		var w := t.size.x - k - 44.0
		var line := ColorRect.new()
		line.color = Kit.DIM
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(Kit.at(line, x, y, w, 2))
		cover.add_child(Kit.at(Kit.label(String(r[0]), 21, "text"), x, y + 6))
		var v := Kit.label(String(r[1]), 21, "bold")
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cover.add_child(Kit.at(v, x, y + 6, w, 28))
		y += 39.0
	if it.has("graph") and it.graph.size() > 1:
		var g := Graph.make(it.graph, Kit.GOLD, t.size.x - k - 60.0, minf(110.0, t.size.y - y - 56.0))
		cover.add_child(Kit.at(Kit.label(String(it.get("graph_name", "")), 18, "text"), (t.size.y - y) * Kit.SLANT + 10, y + 8))
		cover.add_child(Kit.at(g, 34, y + 38))
