class_name Again
extends Import
## The app opens and there is a panel from last time: resume it, or start a new one? Nobody is read before the answer, so twelve people
## one doesn't want any more cost no time. A new panel asks how wide it is, and for its place. "resume" after "--" opens the last one unasked.

signal answered(new: Dictionary)  ## {} resumes, else {street, gate}

const LOOK := "user://panel.webp"  ## how the kept panel looked (main.gd keeps both)

var _state: Dictionary
var _look: Texture2D
var _faces := []  ## who is in it, when there is no such picture yet
var _view := Control.new()
var _ratio := 1.0
var _page: Control  ## the second one: how wide, and where
var _grids := []
var _wide := false
var _left := -1000

func _init(desk_: Control, state: Dictionary) -> void:
	super(desk_)
	_state = state

static func wanted(s: Dictionary) -> bool:
	return not (s.get("people", []).is_empty() and s.get("things", []).is_empty()) and not "resume" in OS.get_cmdline_user_args()

func ask() -> void:
	step = "asking"
	_clear("Welcome back!")
	var img := Image.load_from_file(LOOK) if FileAccess.file_exists(LOOK) else null
	if img and not img.is_empty():
		_look = ImageTexture.create_from_image(img)
		_ratio = float(img.get_width()) / img.get_height()
	else:  # kept by an app that made no picture of it: the place, and who was there
		_look = desk.stage.card_of(_state.street)
		_ratio = 2.0
		_faces = _state.people.map(func(p: Dictionary) -> Texture2D: return desk._face_of(p.key))
	_view.draw.connect(_draw_view)
	_said.add_child(_view)
	_small("Resume this panel, or start a new one?")
	_choice("Resume", _answer.bind({}), true)
	_choice("New panel", _ask_where)
	place()

func _draw_view() -> void:
	var s := _view.size
	if not _faces:
		var k := minf(s.x / _ratio, s.y)
		_view.draw_texture_rect(_look, Rect2(Vector2((s.x - k * _ratio) / 2, 0), Vector2(k * _ratio, k)), false)
		return
	var t := _look.get_size()
	var high := t.x * s.y / s.x
	_view.draw_texture_rect_region(_look, Rect2(Vector2.ZERO, s), Rect2(0, clampf(t.y * 0.45 - high / 2, 0, maxf(0, t.y - high)), t.x, high))
	var rows := 1 if _faces.size() <= 6 else 2
	var each := ceili(float(_faces.size()) / rows)
	var r := minf(30, minf(s.x / each, s.y / rows) / 2 - 3)
	for i in _faces.size():
		var row := i / each
		var many := mini(each, _faces.size() - row * each)
		StageMap.draw_portrait(_view, _faces[i], Vector2(s.x / 2 + (i % each - (many - 1) / 2.0) * (r * 2 + 6), s.y / 2 + (row - (rows - 1) / 2.0) * (r * 2 + 8)), r, desk.INK)

func place() -> void:
	var r: Rect2 = desk._safe()
	var under := r.size.y >= 480
	var w := (minf(r.size.x - 24, 440) - 28) if under else (minf(r.size.x - 24, 640) - 42) / 2
	_view.custom_minimum_size.y = floorf(minf(w / _ratio, r.size.y * (0.5 if under else 0.62)))
	super()
	if _page:
		_place_page()

# ---- a new one

func _ask_where() -> void:
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = desk.BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var title := Label.new()
	title.name = "Title"
	title.text = "New panel"
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	var back: Button = desk._button("Back", leave)
	back.name = "Back"
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 10
	var list := VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for c: Control in [bg, title, back, scroll]:
		_page.add_child(c)
	list.add_child(_line_of("How wide?"))
	var both := HBoxContainer.new()
	both.name = "Wide"
	both.add_theme_constant_override("separation", 8)
	for n: String in ["Normal", "Gatefold"]:
		var b: Button = desk._button(n, func() -> void: _set_wide(n == "Gatefold"))
		b.name = n
		b.toggle_mode = true
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		both.add_child(b)
	list.add_child(both)
	var about := _line_of("")
	about.name = "About"
	list.add_child(about)
	list.add_child(_line_of("Where is it? Tap a place to start."))
	var where := VBoxContainer.new()
	where.name = "Where"
	where.add_theme_constant_override("separation", 10)
	list.add_child(where)
	add_child(_page)
	_set_wide(_wide)
	_fill()

## The places: those that are here, and in gray those of the app's page. A tap on one of these gets it, and the panel starts there.
func _fill() -> void:
	var where := _page.get_node("Scroll/List/Where") as VBoxContainer
	for c in where.get_children():
		where.remove_child(c)
		c.queue_free()
	_grids = []
	_places(where, Stage.PLACES.keys() + Mine.ours("place"))
	if Mine.of("place"):
		where.add_child(_line_of("Your Models"))
		_places(where, Mine.of("place"))
	if not desk.web.waiting("place").is_empty():
		where.add_child(_line_of("More to get"))
		var g: GridContainer = desk.far_cards(desk.web.waiting("place"), _fetch)
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		where.add_child(g)
		_grids.append(g)
	for b: Button in _page.get_node("Scroll/List").find_children("*", "Button", true, false):
		b.mouse_filter = MOUSE_FILTER_PASS  # a thumb that starts on a button can still scroll
	_place_page()

func _fetch(who: String) -> void:
	desk.web.starts_in = who  # the last one tapped
	if not desk.web.over.is_connected(_came):
		desk.web.over.connect(_came)
	desk.web.want(who, false)

func _came(who: String, wrong: String) -> void:
	if wrong != "":
		desk.web.starts_in = ""
	elif who == desk.web.starts_in and _page:
		_answer({street = Mine.key_of_ours(who), gate = _wide})

## Another list, or a place arrived.
func far_changed() -> void:
	if _page:
		_fill()

func _line_of(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", desk.DIM)
	return l

func _places(list: VBoxContainer, names: Array) -> void:
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for n: String in names:
		var b: Button = desk.picture_card(Mine.title(n) if n.begins_with("+") else n, desk.stage.card_of(n))
		b.pressed.connect(func() -> void: _answer({street = n, gate = _wide}))
		g.add_child(b)
	list.add_child(g)
	_grids.append(g)

func _set_wide(on: bool) -> void:
	_wide = on
	var list := _page.get_node("Scroll/List")
	list.get_node("Wide/Normal").set_pressed_no_signal(not on)
	list.get_node("Wide/Gatefold").set_pressed_no_signal(on)
	list.get_node("About").text = "As wide as two panels, with room for twelve." if on else "One panel, with room for six."

func _place_page() -> void:
	var r: Rect2 = desk._safe()
	var w := minf(r.size.x - 28, 720)
	var x := r.position.x + (r.size.x - w) * 0.5
	var title := _page.get_node("Title") as Label
	title.position = Vector2(x + 2, r.position.y + 8)
	title.size = Vector2(w - 100, 46)
	var back := _page.get_node("Back") as Button
	back.position = Vector2(x + w - 86, r.position.y + 8)
	back.size = Vector2(86, 46)
	var scroll := _page.get_node("Scroll") as ScrollContainer
	scroll.position = Vector2(x, r.position.y + 66)
	scroll.size = Vector2(w, r.size.y - 74)
	for g: GridContainer in _grids:
		g.columns = 3 if w < 480 else 4 if w < 640 else 5
		var each := floorf((w - 10 - (g.columns - 1) * 8) / g.columns)
		for b: Button in g.get_children():
			b.custom_minimum_size = Vector2(each, each + 22 + desk.fit_name(b, each - 10, 15))

# ----

func _answer(new: Dictionary) -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	answered.emit(new)

## Back: from the places to the question, from there out of the app, as it was kept. Android tells of one press twice.
func leave() -> void:
	if Time.get_ticks_msec() - _left < 500:
		return
	_left = Time.get_ticks_msec()
	if _page:
		_page.queue_free()
		_page = null
		desk.web.starts_in = ""
	elif OS.has_feature("android"):
		get_tree().quit()
