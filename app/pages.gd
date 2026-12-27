class_name Pages
extends RefCounted
## The choices beside a comic page: its layout, the pictures, the edges, and the pages made so far.

const TABS := ["Layout", "Pictures", "Edges", "Pages"]
const OWN := "user://layouts.dat"  ## the user's own layouts: [{name, cuts, edges}]
const NOW := "user://page.dat"  ## which page was open

var desk: Control  ## main.gd: its buttons and its list
var view := Comic.new()
var back: Array[Dictionary] = []
var tool := "Move"  ## of the page Layout
var throwing := false  ## a tap on a kept panel throws it away
var sure := false  ## asked once whether the page may go
static var _none: Texture2D
var signs: Array[Button] = []  ## on the chosen frame: Change scene, Words

func _init(m: Control) -> void:
	desk = m
	for t: String in ["Change scene", "Words"]:
		var b: Button = desk._button("", change.bind("Words" if t == "Words" else "Pose"), true)
		b.tooltip_text = t
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.custom_minimum_size = Vector2(38, 38)
		for s in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(s).content_margin_right = 15
		b.draw.connect(_draw_sign.bind(b))
		signs.append(b)
		view.add_child(b)
	view.draw.connect(_place_signs, CONNECT_DEFERRED)  # whatever changes on the page draws it again
	view.grabbed.connect(remember)
	view.recut.connect(func(why_not: String) -> void:
		view.chosen = mini(view.chosen, view.count() - 1)
		if why_not:
			desk.tell(why_not)
		_changed())
	view.picked.connect(func(_i: int) -> void: desk.show_tab(desk.tab))  # the same page, now about that frame: all the edges first, or all the pictures

## The two buttons stand low in the chosen frame, inside its lines and off its balloons: with their names where there is room, else only the signs.
func _place_signs() -> void:
	var on: bool = not view.page.is_empty() and Comic.about(Comic.frame(view.page, view.chosen).pic).has("state") and not throwing and not view.tool in ["Cut", "Join"]
	for b in signs:
		b.visible = on
	if not on:
		return
	var line := view.outline(view.chosen)
	var b := Comic.box(line)
	var talk := view.balloons(view.chosen).map(func(w: Array) -> Rect2: return Rect2(w[1] - w[2], w[2] * 2))
	var names := false
	var at := Rect2(b.get_center() - Vector2(40, 19), Vector2(80, 38))
	for s: Vector2 in [Vector2(274, 44), Vector2(96, 44), Vector2(80, 38), Vector2(80, 38.01)]:  # the last: a very small frame, on a balloon if need be
		if s.x > 100 and (desk.upright or b.size.x < 340):
			continue
		var spot := _free_spot(line, b, s, talk if s.y != 38.01 else [])
		if spot.has_area():
			at = spot
			names = s.x > 100
			break
	var high := roundf(at.size.y)
	for i in 2:
		signs[i].text = signs[i].tooltip_text if names else ""
		signs[i].position = at.position + Vector2((164.0 if names else at.size.x - high) * i, 0)
		signs[i].size = Vector2(([156, 110][i] if names else high), high)

func _free_spot(line: PackedVector2Array, b: Rect2, s: Vector2, talk: Array) -> Rect2:
	var edge := 8.0 if s.y > 40 else 3.0
	for low in range(12, -1, -1):
		for x: float in [0.0, 1.0, 0.25, 0.75, 0.5]:
			var r := Rect2(b.position + Vector2.ONE * edge + (b.size - s - Vector2.ONE * edge * 2) * Vector2(x, low / 12.0), s)
			var g := r.grow(edge * 0.6)
			if [g.position, g.end, Vector2(g.end.x, g.position.y), Vector2(g.position.x, g.end.y)].all(func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, line)) \
					and not talk.any(func(t: Rect2) -> bool: return t.intersects(r)):
				return r
	return Rect2()

func _draw_sign(b: Button) -> void:
	var c := Vector2.ONE * b.size.y / 2
	if b == signs[0]:  # a pencil
		b.draw_line(c + Vector2(-4.5, 4.5), c + Vector2(6.5, -6.5), desk.DARK, 5.5, true)
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 9), c + Vector2(-7.5, 3), c + Vector2(-3, 7.5)]), desk.DARK)
	else:  # a balloon
		var p := PackedVector2Array()
		for i in 24:
			p.append(c + Vector2(0, -2) + Vector2.from_angle(TAU * i / 24.0) * Vector2(10, 7.5))
		b.draw_colored_polygon(p, desk.DARK)
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 2), c + Vector2(0, 5), c + Vector2(-8, 10)]), desk.DARK)

## The page as it was left, or a fresh one.
func open() -> void:
	if not view.page.is_empty():
		return
	var f := FileAccess.open(NOW, FileAccess.READ)
	var p := Comic.read_page(f.get_as_text()) if f else {}
	var all := Comic.kept_pages()
	if p.is_empty() and not all.is_empty():
		p = Comic.read_page(all.back())
	view.page = p if not p.is_empty() else Comic.fresh()

func keep() -> void:
	if view.page.is_empty():
		return
	Comic.keep_page(view.page)
	var f := FileAccess.open(NOW, FileAccess.WRITE)
	if f:
		f.store_string(view.page.id)

func remember() -> void:
	if back.is_empty() or back.back() != view.page:
		back.append(view.page.duplicate(true))
		if back.size() > 100:
			back.pop_front()
	desk.can_undo()

func undo() -> void:
	while not back.is_empty() and back.back() == view.page:
		back.pop_back()
	if not back.is_empty():
		view.page = back.pop_back()
		view.chosen = mini(view.chosen, view.count() - 1)

func _changed() -> void:
	view.queue_redraw()
	keep()
	(func() -> void: desk.show_tab(desk.tab)).call_deferred()  # the tab it is on then: another one may be asked for before that

# ---- the choices

func fill(tab: String) -> void:
	view.tool = tool if tab == "Layout" else ""
	view.queue_redraw()
	if tab != "Pictures":
		throwing = false
	if tab != "Pages":
		sure = false
	var f := Comic.frame(view.page, view.chosen)
	match tab:
		"Layout":
			desk._head("Change the lines")
			_row(["Move", "Cut", "Join"].map(func(n: String) -> Array: return [n, use.bind(n), tool == n]))
			desk._note({Move = "Drag a gold dot to slant a line, or the line itself to move it.", Cut = "Draw a line across a frame to cut it in two.", Join = "Tap a gold line: the two frames beside it become one."}[tool])
			desk._list.add_child(desk._button("Keep as my own layout", keep_layout))
			var mine := own()
			if not mine.is_empty():
				desk._head("Your own layouts")
				_cards(mine.map(func(o: Dictionary) -> String: return o.name), view.page.layout, set_layout, func(b: Button, n: String) -> void:
					var h := b.size.x - 14
					Comic.sketch(b, Rect2((b.size.x - h / Comic.HIGH) * 0.5, 7, h / Comic.HIGH, h), _own(n).get("cuts", []), view.page.rtl))
				if not _own(view.page.layout).is_empty():
					desk._list.add_child(desk._button("Throw %s away" % view.page.layout, throw_layout))
			desk._head("Pick a layout")
			_cards(Comic.LAYOUTS.keys(), view.page.layout, set_layout, func(b: Button, n: String) -> void:
				var h := b.size.x - 14
				Comic.sketch(b, Rect2((b.size.x - h / Comic.HIGH) * 0.5, 7, h / Comic.HIGH, h), Comic.LAYOUTS[n], view.page.rtl))
			desk._head("Read from")
			_row([["Left to right", set_rtl.bind(false), not view.page.rtl], ["Right to left", set_rtl.bind(true), view.page.rtl]])
			desk._head("Paper")
			_row(Comic.PAPERS.keys().map(func(n: String) -> Array: return [n, set_paper.bind(n), view.page.paper == n]))
		"Pictures":
			desk._head("Picture for frame %d" % (view.chosen + 1))
			var all := Comic.kept_panels()
			if f.pic != "":
				var a := Comic.about(f.pic)
				_row([["Change scene", change, false], ["Take it out", put.bind(""), false]] if a.has("state") else [["Take it out", put.bind(""), false]])
			if all.is_empty():
				desk._note("Every panel you save from now on waits here. Make one under Panel, or open a picture.")
			else:
				if throwing:
					desk._note("Tap a picture to throw it away.")
				_cards(all, f.pic, _tapped, Callable())
			desk._list.add_child(desk._button("Open a picture", pick))
			if not all.is_empty():
				desk._list.add_child(desk._button("Done throwing away" if throwing else "Throw pictures away", func() -> void:
					throwing = not throwing
					desk.show_tab.call_deferred("Pictures")))
			desk._note("On the page: tap a frame to choose it. Drag its picture to slide it, pinch to zoom, drag a balloon to move it." if DisplayServer.is_touchscreen_available()
				else "On the page: click a frame to choose it. Drag its picture to slide it, wheel to zoom, drag a balloon to move it.")
		"Edges":
			desk._head("Edge of frame %d" % (view.chosen + 1))
			_cards(Comic.EDGES, f.edge, set_edge, func(b: Button, n: String) -> void:
				var r := Rect2(9, 9, b.size.x - 18, b.size.x - 18)
				var p := Comic.edged(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), n, r.size.x / 30, 3)
				b.draw_colored_polygon(p, Color("b9afd0"))
				p.append(p[0])
				if n != "No line":
					b.draw_polyline(p, Comic.INK, 5.0 if n == "Heavy ink" else 2.0, true))
			_row([["Use it for every frame", edge_for_all, false]])
		"Pages":
			keep()
			desk._head("Your pages")
			var ids := Comic.kept_pages()
			_cards(ids, view.page.id, go, func(b: Button, id: String) -> void:
				if b.get_child_count() == 0:
					var c := Comic.new()
					c.quiet = true
					c.small = true
					c.mouse_filter = Control.MOUSE_FILTER_IGNORE
					c.page = view.page if id == view.page.id else Comic.read_page(id)
					var h := b.size.x - 14
					c.position = Vector2((b.size.x - h / Comic.HIGH) * 0.5, 7)
					c.size = Vector2(h / Comic.HIGH, h)
					b.add_child.call_deferred(c),
				ids.map(func(id: String) -> String: return "Page %d" % (ids.find(id) + 1)))
			desk._list.add_child(desk._button("New page", new_page))
			desk._list.add_child(desk._button("Comic from a game night", desk.open_tale))
			desk._list.add_child(desk._button("Yes, throw page %d away" % (ids.find(view.page.id) + 1) if sure else "Throw this page away", throw_page))
			desk._note("Save puts the page you see in Pictures. The pages themselves are kept here by themselves.")

## Picture buttons, three to a line. paint draws on a button; without it a kept panel's small picture is shown.
func _cards(names: Array, now: String, do: Callable, paint: Callable, labels := []) -> void:
	if _none == null:
		_none = ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8))
	var g := GridContainer.new()
	g.name = "Grid"
	for i in names.size():
		var n: String = names[i]
		var b: Button = desk._button(labels[i] if labels else n if paint.is_valid() else str(Comic.about(n).get("who", "")), do.bind(n))
		b.toggle_mode = true
		b.set_pressed_no_signal(n == now)
		b.icon = _none if paint.is_valid() else Comic.little(n)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_size_override("font_size", 13)
		b.set_meta("picture", true)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, desk._flat(desk.GOLD if "pressed" in s else desk.CARD, 12, 5))
		if paint.is_valid():
			b.draw.connect(func() -> void: paint.call(b, n))
		g.add_child(b)
	desk._list.add_child(g)

func _row(what: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for w: Array in what:
		var b: Button = desk._button(w[0], w[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		if w[2]:
			b.toggle_mode = true
			b.set_pressed_no_signal(true)
		b.resized.connect(_shrink.bind(b))
		h.add_child(b)
	desk._list.add_child(h)

## Smaller letters until the words fit their button (the choices are narrow on a tablet).
func _shrink(b: Button) -> void:
	b.remove_theme_font_size_override("font_size")
	var s := b.get_theme_font_size("font_size")
	while s > 10 and b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > b.size.x - 14:
		s -= 1
	b.add_theme_font_size_override("font_size", s)

# ---- what they do

func use(n: String) -> void:
	tool = n
	desk.show_tab.call_deferred("Layout")

func own() -> Array:
	var f := FileAccess.open(OWN, FileAccess.READ)
	var v: Variant = f.get_var() if f else null
	return v if v is Array else []

func _own(n: String) -> Dictionary:
	for o: Dictionary in own():
		if o.name == n:
			return o
	return {}

func _keep_own(all: Array) -> bool:
	var f := FileAccess.open(OWN, FileAccess.WRITE)
	return f != null and f.store_var(all)

## The page's lines and edges, without its pictures, as a layout to pick again.
func keep_layout() -> void:
	var all := own()
	var k := 1
	while all.any(func(o: Dictionary) -> bool: return o.name == "Mine %d" % k):
		k += 1
	all.append({name = "Mine %d" % k, cuts = view.page.cuts.duplicate(true), edges = range(view.count()).map(func(i: int) -> String: return Comic.frame(view.page, i).edge)})
	if _keep_own(all):
		view.page.layout = "Mine %d" % k
		desk.tell("Kept as Mine %d, with its edges." % k)
	else:
		desk.tell("It couldn't be kept. Is there room left?", 5)
	_changed()

func throw_layout() -> void:  # pages made with it stay as they are
	_keep_own(own().filter(func(o: Dictionary) -> bool: return o.name != view.page.layout))
	_changed()

func set_layout(n: String) -> void:
	remember()
	var mine := _own(n)
	view.page.layout = n
	view.page.cuts = (mine.cuts if mine else Comic.LAYOUTS[n]).duplicate(true)
	if mine:
		for i in mine.edges.size():
			Comic.frame(view.page, i).edge = mine.edges[i]
	view.chosen = mini(view.chosen, view.count() - 1)
	for f: Dictionary in view.page.frames:  # another shape: everyone in sight again
		f.move = Vector2.ZERO
		f.zoom = 1.0
		f.words = {}
	_changed()

func set_rtl(on: bool) -> void:
	remember()
	view.page.rtl = on
	_changed()

func set_paper(n: String) -> void:
	remember()
	view.page.paper = n
	_changed()

func set_edge(n: String) -> void:
	remember()
	Comic.frame(view.page, view.chosen).edge = n
	_changed()

func edge_for_all() -> void:
	remember()
	for i in view.count():
		Comic.frame(view.page, i).edge = Comic.frame(view.page, view.chosen).edge
	_changed()

func _tapped(id: String) -> void:
	if not throwing:
		put(id)
		return
	var on := Comic.kept_pages().filter(func(p: String) -> bool:
		if p == view.page.id:
			return false
		var other := Comic.read_page(p)
		return not other.is_empty() and Comic.shows(other, id))
	if not on.is_empty() or Comic.shows(view.page, id):
		desk.tell("That one is on a page. Take it out there first.", 5)
	else:
		for old: Dictionary in back + [view.page]:  # Undo can't bring it back either
			for f: Dictionary in old.frames:
				if f.pic == id:
					f.pic = ""
		Comic.throw_panel(id)
	desk.show_tab.call_deferred("Pictures")

## A picture into the chosen frame; then the next empty one is chosen, so a page fills with one tap for each.
## like: how the frame's picture lay before, for one that was only changed.
func put(id: String, at := -1, like := {}) -> void:
	remember()
	var i := at if at >= 0 else view.chosen
	var f := Comic.frame(view.page, i)
	var was: String = f.pic
	f.pic = id
	f.move = Vector2.ZERO
	f.zoom = 1.0
	f.words = {}
	f.merge(like, true)
	if at < 0 and id != "" and was == "":
		for k in range(1, view.count()):
			var next := (view.chosen + k) % view.count()
			if Comic.frame(view.page, next).pic == "":
				view.chosen = next
				break
	_changed()

## The chosen frame's scene, alive under Panel, to change and put back.
func change(to := "Pose") -> void:
	var line := view.outline(view.chosen)
	var b := Comic.box(line)
	var shape := PackedVector2Array()
	for p in line:
		shape.append((p - b.position) / b.size)
	keep()
	desk.change_panel(Comic.about(Comic.frame(view.page, view.chosen).pic).state, view.page.id, view.chosen, {shape = shape, wide = b.size.x / b.size.y, was = Comic.about(Comic.frame(view.page, view.chosen).pic).shape}, to)

func pick() -> void:
	desk.ask_file("Open a picture", PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Pictures;image/png,image/jpeg,image/webp"]), open_picture)

func open_picture(path: String) -> void:
	var id := Comic.keep_picture(FileAccess.get_file_as_bytes(path))
	if id == "":
		desk.tell("That picture couldn't be read. Pick a PNG, JPG or WebP.", 6)
	else:
		put(id)

func go(id: String) -> void:
	keep()
	var p := Comic.read_page(id)
	if p.is_empty():
		return
	view.page = p
	view.chosen = 0
	back.clear()
	desk.can_undo()
	_changed()

func new_page() -> void:
	keep()
	var p := Comic.fresh()
	p.rtl = view.page.rtl  # the whole comic reads one way
	p.paper = view.page.paper
	view.page = p
	view.chosen = 0
	back.clear()
	desk.can_undo()
	keep()
	desk.show_tab.call_deferred("Layout")

func throw_page() -> void:
	if not sure:
		sure = true
		desk.show_tab.call_deferred("Pages")
		return
	sure = false
	DirAccess.remove_absolute(Comic.PAGES.path_join(view.page.id + ".dat"))
	var all := Comic.kept_pages()
	view.page = Comic.read_page(all.back()) if not all.is_empty() else {}
	if view.page.is_empty():
		view.page = Comic.fresh()
	view.chosen = 0
	back.clear()
	desk.can_undo()
	_changed()
