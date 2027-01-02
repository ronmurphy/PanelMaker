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
var about := "Layouts"  ## what that page shows: Layouts, Lines or Paper
var throwing := false  ## a tap on a kept panel throws it away
var sure := false  ## asked once whether the page may go
static var _none: Texture2D
var signs: Array[Button] = []  ## on the chosen frame: Change scene, Words, Show all

func _init(m: Control) -> void:
	desk = m
	for t: String in ["Change scene", "Words", "Show all"]:
		var b: Button = desk._button("", show_all if t == "Show all" else change.bind("Words" if t == "Words" else "Pose"), true)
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

## The buttons stand low in the chosen frame, inside its lines and off its balloons: with their names where there is room, else only the signs.
func _place_signs() -> void:
	var on: bool = not view.page.is_empty() and not throwing and not view.tool in ["Cut", "Join"]
	var f := Comic.frame(view.page, view.chosen) if on else {}
	signs[0].visible = on and Comic.about(f.pic).has("state")
	signs[1].visible = signs[0].visible
	signs[2].visible = on and (view.cut_off(view.chosen) or _all_shown(f))
	signs[2].tooltip_text = "Closer" if on and _all_shown(f) else "Show all"
	var there := signs.filter(func(b: Button) -> bool: return b.visible)
	if there.is_empty():
		return
	var line := view.outline(view.chosen)
	var b := Comic.box(line)
	var talk := view.balloons(view.chosen).map(func(w: Array) -> Rect2: return Rect2(w[1] - w[2], w[2] * 2))
	_place_these(there, line, b, talk)

func _place_these(there: Array, line: PackedVector2Array, b: Rect2, talk: Array) -> void:
	var names := false
	var n := there.size()
	var long: Array = there.map(func(s: Button) -> float: return {"Change scene": 156.0, "Words": 110.0, "Show all": 122.0, "Closer": 108.0}[s.tooltip_text])
	var wide: float = long.reduce(func(sum: float, l: float) -> float: return sum + l + 8, -8.0)
	var at := Rect2(b.get_center() - Vector2(21 * n - 2, 19), Vector2(42 * n - 4, 38))
	for s: Vector2 in [Vector2(wide, 44), Vector2(52 * n - 8, 44), Vector2(42 * n - 4, 38), Vector2(42 * n - 4, 38.25)]:  # the last: a very small frame, on a balloon if need be
		var said := s.x == wide
		if said and (desk.upright or b.size.x < wide + 66):
			continue
		if s.y == 38.25 and n == 3:  # no room for three: Show all is behind the three dots too
			signs[2].hide()
			_place_these(there.slice(0, 2), line, b, talk)
			return
		var spot := _free_spot(line, b, s, talk if s.y != 38.25 else [])
		if spot.has_area():
			at = spot
			names = said
			break
	var high := roundf(at.size.y)
	var x := at.position.x
	for i in n:
		there[i].text = there[i].tooltip_text if names else ""
		there[i].position = Vector2(x, at.position.y)
		there[i].size = Vector2(long[i] if names else high, high)
		there[i].queue_redraw()
		x += (long[i] + 8) if names else high + (8 if high > 40 else 4)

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
	elif b == signs[2]:  # an arrow to each side, or from each side
		var k := 1.0 if b.tooltip_text == "Show all" else -1.0
		for side: float in [-1.0, 1.0]:
			var tip := c + Vector2(side * (10.0 if k > 0 else 2.0), 0)
			b.draw_line(c + Vector2(side * 2.5, 0), c + Vector2(side * 9.0, 0), desk.DARK, 3.0, true)
			b.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * k * 6.5, -6), tip + Vector2(-side * k * 6.5, 6)]), desk.DARK)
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
	view.tool = {Layouts = "Move", Lines = tool}.get(about, "") if tab == "Layout" else ""
	view.queue_redraw()
	if tab != "Pictures":
		throwing = false
	if tab != "Pages":
		sure = false
	var f := Comic.frame(view.page, view.chosen)
	match tab:
		"Layout":
			desk._lines.add_child(Slim.row([Slim.line(desk, {Layouts = "Layouts", Lines = "Lines", Paper = "Paper"}, about, func(h: String) -> void:
				about = h
				desk._tray.scroll_vertical = 0
				desk.show_tab("Layout")), Slim.dots(desk, _rare.bind(tab))]))
			match about:
				"Lines":
					_row(["Move", "Cut", "Join"].map(func(n: String) -> Array: return [n, use.bind(n), tool == n]))
					desk._note({Move = "Drag a gold dot to slant a line, or the line itself to move it.", Cut = "Draw a line across a frame to cut it in two.", Join = "Tap a gold line: the two frames beside it become one."}[tool])
					desk._list.add_child(desk._button("Keep as my own layout", keep_layout))
				"Paper":
					desk._head("Paper")
					_row(Comic.PAPERS.keys().map(func(n: String) -> Array: return [n, set_paper.bind(n), view.page.paper == n]))
					desk._head("Read from")
					_row([["Left to right", set_rtl.bind(false), not view.page.rtl], ["Right to left", set_rtl.bind(true), view.page.rtl]])
				_:  # the user's own ones first
					_cards(own().map(func(o: Dictionary) -> String: return o.name) + Comic.LAYOUTS.keys(), view.page.layout, set_layout, func(b: Button, n: String) -> void:
						var h := b.size.x - 14
						Comic.sketch(b, Rect2((b.size.x - h / Comic.HIGH) * 0.5, 7, h / Comic.HIGH, h), Comic.LAYOUTS[n] if Comic.LAYOUTS.has(n) else _own(n).get("cuts", []), view.page.rtl))
		"Pictures":
			var all := Comic.kept_panels()
			if throwing:
				var done: Button = desk._button("Done", throw_some.bind(false), true)
				done.custom_minimum_size = Vector2(84, Slim.HIGH)
				desk._lines.add_child(Slim.row([Slim.title(desk, "Tap one to throw it away"), done]))
			else:
				var line := [Slim.title(desk, ("Frame %d" if desk._tray_w < 300 else "Picture for frame %d") % (view.chosen + 1)), Slim.dots(desk, _rare.bind(tab))]
				if f.pic != "":
					line.insert(1, Slim.button(desk, "Take it out", put.bind("")))
				desk._lines.add_child(Slim.row(line))
			if all.is_empty():
				desk._note("Every panel you save from now on waits here. Make one under Panel, or open a picture.")
			else:
				_cards(all, f.pic, _tapped, Callable())
			desk._list.add_child(desk._button("Open a picture", pick))
			desk._note("On the page: tap a frame to choose it. Drag its picture to slide it, pinch to zoom, drag a balloon to move it." if DisplayServer.is_touchscreen_available()
				else "On the page: click a frame to choose it. Drag its picture to slide it, wheel to zoom, drag a balloon to move it.")
		"Edges":
			desk._lines.add_child(Slim.row([Slim.title(desk, "Edge of frame %d" % (view.chosen + 1)), Slim.button(desk, "Use for all", edge_for_all)]))
			_cards(Comic.EDGES, f.edge, set_edge, func(b: Button, n: String) -> void:
				var r := Rect2(9, 9, b.size.x - 18, b.size.x - 18)
				var p := Comic.edged(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), n, r.size.x / 30, 3)
				b.draw_colored_polygon(p, Color("b9afd0"))
				p.append(p[0])
				if n != "No line":
					b.draw_polyline(p, Comic.INK, 5.0 if n == "Heavy ink" else 2.0, true))
		"Pages":
			keep()
			var ids := Comic.kept_pages()
			if sure:
				var yes: Button = desk._button("Throw away", throw_page)
				for s in [["normal", desk.RED], ["hover", desk.RED.lightened(0.1)]]:
					yes.add_theme_stylebox_override(s[0], desk._flat(s[1]))
				yes.custom_minimum_size = Vector2(104, Slim.HIGH)
				desk._lines.add_child(Slim.row([Slim.title(desk, "Page %d?" % (ids.find(view.page.id) + 1)), yes, Slim.button(desk, "No", func() -> void:
					sure = false
					desk.show_tab("Pages"))]))
			else:
				var line := [Slim.button(desk, "New page", new_page, -1), Slim.button(desk, "Game night" if desk._tray_w < 300 else "From a game night", desk.open_tale, -1)]
				for i in 2:
					line[i].size_flags_horizontal = Control.SIZE_EXPAND_FILL
					line[i].size_flags_stretch_ratio = [1.0, 1.55][i]
				desk._lines.add_child(Slim.row(line + [Slim.dots(desk, _rare.bind(tab))]))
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
			desk._note("Save puts the page you see in Pictures. The pages themselves are kept here by themselves.")

## What the three dots open: what one rarely needs.
func _rare(tab: String) -> Array:
	var all := []
	match tab:
		"Layout":
			all.append(["Keep as my own layout", "", keep_layout])
			if not _own(view.page.layout).is_empty():
				all.append(["Throw %s away" % view.page.layout, "", throw_layout])
		"Pictures":
			var f := Comic.frame(view.page, view.chosen)
			if Comic.about(f.pic).has("state"):
				all.append(["Change scene", "", change])
			if view.cut_off(view.chosen):
				all.append(["Show all of it", "", show_all])
			if f.pic != "":
				all.append(["Take it out", "", put.bind("")])
			all.append(["Open a picture", "", pick])
			if Comic.kept_panels():
				all.append(["Throw pictures away", "", throw_some.bind(true)])
		"Pages":
			all.append(["Throw this page away", "", throw_page])
	return all

func throw_some(on: bool) -> void:
	throwing = on
	desk._tray.scroll_vertical = 0
	desk.show_tab.call_deferred("Pictures")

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
	about = "Lines"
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

## The chosen frame shows its whole panel, side to side (a gatefold has things at its sides), or its people again.
func show_all() -> void:
	var f := Comic.frame(view.page, view.chosen)
	var back_to := _all_shown(f)
	remember()
	f.zoom = 1.0 if back_to else _whole(f)
	f.move = Vector2.ZERO
	_changed()

func _whole(f: Dictionary) -> float:
	var b := Comic.box(view.outline(view.chosen)).size
	return view.zoom_for_all(Comic.about(f.pic), b.x / b.y)

## It was made smaller by Show all, and not touched since.
func _all_shown(f: Dictionary) -> bool:
	return f.pic != "" and not Comic.about(f.pic).is_empty() and f.zoom < 0.99 and f.move.length() < 0.001 and absf(f.zoom - _whole(f)) < 0.002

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
