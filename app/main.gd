extends Control
## Panel Maker's page. Upright phone: the panel on top, the choices under it, tabs at the bottom.
## Tablet, PC or a phone on its side: tools left, the panel in the middle, the choices right.
## The choices are the same on every page: slim lines on top (slim.gd), which stay, and under them the cards, which scroll.

const BACK := Color("211c2b")
const BAR := Color("2d2639")
const CARD := Color("3b3349")
const INK := Color("f6f0e6")
const DIM := Color("b9afc6")
const GOLD := Color("f2b544")
const DARK := Color("1c1622")
const RED := Color("b83a40")
const TABS := ["Place", "Pose", "Face", "Camera", "Words"]
const FACES := {  # eyes, brow, mouth
	Calm = ["open", "up", "flat"], Happy = ["happy", "glad", "grin"], Angry = ["narrow", "angry", "frown"],
	Shocked = ["wide", "up", "o"], Sad = ["down", "sad", "frown"], Asleep = ["shut", "normal", "flat"]}
const VIEWS := {
	# side, up, far, and what it looks at: across, high (a little beside him and over him: room for the words)
	"Whole": [14, 5, 3.7, 0.22, 0.78], "Half": [14, 4, 2.5, 0.18, 0.92], "Close-up": [8, 3, 1.7, 0.12, 1.0],
	"From below": [16, -4, 2.9, 0.18, 0.86], "From above": [14, 34, 3.5, 0.2, 0.72], "From the side": [-34, 5, 3.5, 0.2, 0.80]}
const HEROES := "user://heroes"
## A hero can have three bodies, each a file of its own. Every day keeps the plain name ("Goblin"), as before there were styles;
## the others add a mark ("Goblin@1"). Person.key is that file's name, so saved panels, pages and undo remember the style.
const STYLES := {1: "Joking", 2: "Every day", 3: "Boss fight"}
const KEPT := "user://panel.dat"  ## the panel being made, so nothing is lost when the app closes

var stage := Stage.new()
var tab := "Pose"
var pose: String:  ## the chosen one's
	get: return _who().pose if _who() else ""
	set(v): if _who(): _who().pose = v
var mood: String:
	get: return _who().mood if _who() else ""
	set(v): if _who(): _who().mood = v
var upright := true
var pics := {}  ## a hero file's name -> {"pose:Stand", "face:Calm" -> picture}
var small: Dictionary:  ## the chosen one's
	get: return pics.get(_who().key, {}) if _who() else {}
var _row := HFlowContainer.new()  ## everyone's face
var _map: StageMap
var _back: Array[Dictionary] = []
var _lights_open := false  ## on the page Place: the lights to pick from, instead of the places
var _light_pics := {}  ## the scene as it is now, small, in every light
var _light_of := {}  ## the scene those pictures show
var _view_pics := {}  ## and the scene from every view of the page Camera
var _view_of := {}
var _adding := "Characters"  ## on the page Add: "Characters" or "Objects" (Panel Friends), "Yours" (Your Models), or "Here" for what is in the scene
var _clones := ""  ## on the page Add: whose clones are shown, instead of everybody
var _clone: Control  ## the page Clone, or the one that greets a new model (hello.gd): only one is open
var _clone_shut := -1000
var _went_back := -1000  ## when Android's Back was last dealt with
var _back_frame := -10
var _tale: Tale  ## a comic from a game night
var _left := 0.0  ## when Android put the app aside
var _awake := false  ## the kept panel is back; before that there is nothing to keep
var _rail := Panel.new()
var _tabs := {}
var _undo: Button
var _save: Button
var _tray := ScrollContainer.new()
var _list := VBoxContainer.new()
var _lines := VBoxContainer.new()  ## the slim lines over them
var _bar := Slim.Bar.new()
var _pull := {Panel = 0.0, Page = 0.0}  ## so much more room have the choices than by themselves
var _pull_from := 0.0
var _pull_least := 0.0  ## as far as the bar goes
var _pull_most := 0.0
var _menu: Slim.Menu  ## what the three dots opened
var _sort := {character = Sorts.ALL, thing = Sorts.ALL}  ## on the page Add: the quiet word that is chosen
var _row_tall := 0.0  ## the room the faces have
var _laying := false
var _named := true  ## the faces have names under them
var _toast := Label.new()
var making := "Panel"  ## or "Page"
var pages: Pages
var _switch := {}  ## Panel | Page
var _switch_back := Panel.new()
var _goes_to := {}  ## the scene here belongs to a page: {page, frame, tab, shape, wide, first: as it was, mine: the panel that was here before}
var _aside := {}  ## that panel, waiting for Panel to be tapped again: {state, back}
var _look: Image  ## the panel's small picture (_keep_look)
var _asked := {}  ## Back was tapped with this scene, which isn't on the page
var _out: Button  ## back to the page, without a change
var _where := Label.new()  ## which frame it is
var _open := VBoxContainer.new()  ## nobody is known yet: a file or a folder
var _import: Import  ## the question while a folder comes in
var web: Web  ## characters that can be had from the internet
var _hello := Label.new()  ## nobody is known yet, but there are faces to tap
var _own_files := false  ## the first start: somebody has files of their own
var _words: TextEdit
var _keys := 0.0
var _busy := false
var _tray_w := 300.0
var _tray_all := Rect2()  ## the room of the choices, with their slim lines
var _high := PanelContainer.new()  ## Height, at the edge of the picture
var _up := VSlider.new()
var _high_left := false
var _lifting := false  ## a finger is on it, and what was before is remembered
var _lift_from := {}  ## the camera before somebody went up: {who, view, top, low, now}

func _ready() -> void:
	OS.low_processor_usage_mode = true
	Saver.begin()
	get_tree().quit_on_go_back = false  # _notification decides
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_window().content_scale_factor = _scale()
	theme = _theme()
	var bg := ColorRect.new()
	bg.color = BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_rail.add_theme_stylebox_override("panel", _flat(BAR, 0))
	add_child(_rail)
	stage.pixels = get_window().content_scale_factor
	add_child(stage)
	pages = Pages.new(self)
	pages.view.visible = false
	add_child(pages.view)
	for t: String in TABS + Pages.TABS:
		var b := _button(t, show_tab.bind(t))
		b.toggle_mode = true
		_tabs[t] = b
		add_child(b)
	_switch_back.add_theme_stylebox_override("panel", _flat(CARD))
	add_child(_switch_back)
	for t: String in ["Panel", "Page"]:
		var b := _button(t, make.bind(t))
		b.toggle_mode = true
		b.set_pressed_no_signal(t == making)
		b.add_theme_stylebox_override("normal", _flat(Color.TRANSPARENT))
		b.clip_text = true
		_switch[t] = b
		add_child(b)
	_undo = _button("Undo", undo)
	add_child(_undo)
	_save = _button("Save", save, true)
	add_child(_save)
	_out = _button("Back", leave_frame)
	add_child(_out)
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_where.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_where)
	stage.over.visible = false
	stage.over.draw.connect(_draw_shape)
	_tray.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE  # the cards are as wide with a scroll bar as without
	_tray.scroll_deadzone = 10  # a tap that trembles is still a tap
	add_child(_tray)
	_lines.add_theme_constant_override("separation", 0)
	add_child(_lines)
	_bar.taken.connect(func() -> void: _pull_from = clampf(_pull[making], _pull_least, _pull_most))
	_bar.pulled.connect(func(by: float) -> void:
		_pull[making] = clampf(_pull_from + by, _pull_least, _pull_most)
		_arrange())
	_bar.tapped.connect(func() -> void:
		_pull[making] = 0.0 if _pull[making] > 20 else _pull_most
		_arrange())
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	var edge := MarginContainer.new()  # with the scroll bar's own room this is 10, see _put_choices
	edge.size_flags_horizontal = SIZE_EXPAND_FILL
	edge.add_theme_constant_override("margin_right", 10 - int(_tray.get_v_scroll_bar().get_combined_minimum_size().x))
	edge.mouse_filter = MOUSE_FILTER_PASS
	edge.add_child(_list)
	_tray.add_child(edge)
	_make_high()
	stage.pinched_or_dragged.connect(_mark_view)
	_row.add_theme_constant_override("h_separation", 0)
	_row.add_theme_constant_override("v_separation", 0)
	add_child(_row)
	add_child(_bar)  # after the faces and the choices: it lies over their edges, for a thumb
	var retry := _button("Get characters", func() -> void:
		await web.look()
		if not web.here():
			tell("No internet? Try again in a moment."), true)
	retry.name = "Retry"
	_open.add_child(retry)
	_open.add_child(_button("Open hero files", pick_hero))
	_open.add_child(_button("Import a folder", pick_folder))
	add_child(_open)
	_hello.add_theme_stylebox_override("normal", _flat(BAR, 22, 14))
	_hello.add_theme_font_size_override("font_size", 18)
	_hello.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hello.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hello)
	web = Web.new(self)
	add_child(web)
	_toast.add_theme_stylebox_override("normal", _flat(DARK, 20, 12))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false
	add_child(_toast)
	stage.tapped.connect(_tapped)
	stage.grabbed.connect(remember)
	resized.connect(_arrange)
	_arrange()
	show_tab("Pose" if _known() or not web.here() else "Add")
	var last := ""
	for a in OS.get_cmdline_user_args():
		if a.ends_with(".glb") and not "=" in a:
			last = a
	if last != "":
		await open_hero(last)
	else:
		await _begin_with(_kept() if not _known().is_empty() else {})
	_awake = true
	if not Saver.told:
		var card := Saver.new(self)
		_import = card  # a newer version waits until this is answered
		add_child(card)
		card.ask()
	web.look()
	Update.look(self)

func _process(_d: float) -> void:
	if _awake and not _busy and making == "Panel" and stage.settled():
		stage.changed = 0
		_keep_look()
		keep()  # with its picture, so that the two always fit, even when the app is stopped the hard way
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var k := keyboard(DisplayServer.virtual_keyboard_get_height()) / get_window().content_scale_factor
	if not is_equal_approx(k, _keys):
		_keys = k
		_arrange()

## How much of the screen the keyboard takes. On Android its last height can stay behind when its way down is cut short, until one leaves the app and
## comes back (Godot.kt, onProgress), and everything stayed squeezed: so it counts only while somebody is in a text.
func keyboard(high: float) -> float:
	var f := get_viewport().gui_get_focus_owner()
	return high if f is LineEdit or f is TextEdit else 0.0

# ---- the page

## One unit is the same size on every screen, about a sixth of a millimetre. "scale=3" after "--" plays a phone on the PC.
func _scale() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("scale="):
			return float(a.trim_prefix("scale="))
	if OS.has_feature("mobile"):
		return maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	return maxf(1.0, DisplayServer.screen_get_scale())

func _safe() -> Rect2:
	var r := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var s := get_window().content_scale_factor
		var a := DisplayServer.get_display_safe_area()
		r = r.intersection(Rect2(Vector2(a.position) / s, Vector2(a.size) / s))
	r.size.y = minf(r.size.y, size.y - _keys - r.position.y)
	return r

func _arrange() -> void:
	if _undo == null or size.x < 2:
		return
	var r := _safe()
	var typing := _keys > 0.0
	upright = size.y > size.x and size.x < 600
	for n: Control in [_rail, _undo, _save, _bar] + _switch.values():
		n.visible = not typing
	var paging := making == "Page"
	var going := not paging and not _goes_to.is_empty()  # a frame's scene: back to its page, or into it
	for n: Control in [_switch_back] + _switch.values():
		n.visible = not typing and not going
	var tall := not upright and r.size.y >= 500
	_out.visible = going and not typing
	_out.text = "Back, change nothing" if tall else "Back"
	_where.visible = going and not typing and tall
	_where.text = "Frame %d" % (_goes_to.get("frame", 0) + 1)
	_save.text = "Save" if not going else "Put on page" if upright or not tall else "Put it on the page"
	if stage.over.visible != going:
		stage.over.visible = going
		stage.redraw()
	var tabs: Array = Pages.TABS if paging else TABS
	for t: String in _tabs:
		_tabs[t].visible = t in tabs and not typing
	stage.visible = not paging
	pages.view.visible = paging
	_row.visible = not typing and not paging
	_bar.upright = upright
	_named = upright or tall or stage.gate  # a phone on its side has room for the faces alone
	if upright:
		var y := r.position.y + 6
		_put_switch(r.position.x + 12, y, 144, 42)
		var gold := 124.0 if going else 76.0
		_put(_out, r.position.x + 12, y, 76, 42)
		_put(_undo, r.end.x - gold - 96, y, 76, 42)
		_put(_save, r.end.x - gold - 12, y, gold, 42)
		var foot := 0.0 if typing else 60.0
		y += 0.0 if typing else 50.0
		var wide := r.size.x - 24
		var row := 0.0 if typing or paging else _row_high(wide)
		var most := wide * (Comic.HIGH if paging else 0.5 if stage.gate else 1.0)  # as high as the picture can be
		var between := 4.0 + row + (4.0 if typing else 18.0)
		var room := r.end.y - foot - y - between
		var choices := _share(room - most, 106.0 if typing else 204.0, room - (230.0 if paging else 90.0 if stage.gate else 140.0), typing)
		var high := maxf(room - choices, 80)
		if paging:
			_put(pages.view, r.get_center().x - high / Comic.HIGH / 2, y, high / Comic.HIGH, high)
		var k := 2.0 if stage.gate else 1.0  # two panels wide
		if not paging:
			_put(stage, r.get_center().x - high * k / 2, y, high * k, high)
		_put(_row, r.position.x + 12, y + high + 4, wide, row)
		_put(_bar, r.get_center().x - 70, y + high + 4 + row - 4, 140, 24)
		_put_choices(Rect2(r.position.x + 12, y + high + between, wide, choices))
		_put(_rail, 0, r.end.y - foot, size.x, size.y - r.end.y + foot)
		var w := (r.size.x - 8) / tabs.size()
		for i in tabs.size():
			_put(_tabs[tabs[i]], r.position.x + 4 + w * i + 2, r.end.y - foot + 7, w - 4, 46)
	else:
		var rail := 0.0 if typing else 104.0
		var tray := _share(0, clampf(r.size.x * 0.24, 240, 320), r.size.x * 0.5, typing)
		var h := minf(52, (r.size.y - 16) / 6 - 6)
		_put_switch(r.position.x + 4, r.position.y + 8, 96, h)
		_put(_where, r.position.x + 4, r.position.y + 8, 96, h)
		_put(_rail, 0, 0, r.position.x + rail, size.y)
		for i in tabs.size():
			_put(_tabs[tabs[i]], r.position.x + 8, r.position.y + 8 + (i + 1) * (h + 6), 88, h)
		var mid := Rect2(r.position.x + rail + 10, r.position.y + 10, r.size.x - rail - tray - 36, r.size.y - 20)
		if not tall and stage.gate and mid.size.x < 38 * _cells():  # many: rather all on one line than names
			_named = false
		var s := mid.size
		s.x = minf(s.x, s.y * 1.6)
		s.y = minf(s.y, s.x * 1.25)
		var under := 0.0 if typing or paging or not stage.gate else _row_high(mid.size.x)  # a gatefold leaves room under it for the faces, and the choices need theirs
		if stage.gate:
			s = Vector2(2, 1) * minf(mid.size.y - under, mid.size.x * 0.5)
		_put(stage, mid.position.x + (mid.size.x - s.x) * 0.5, mid.position.y + (mid.size.y - under - s.y) * 0.5, s.x, s.y)
		var ph := minf(mid.size.y, mid.size.x * Comic.HIGH)
		_put(pages.view, mid.get_center().x - ph / Comic.HIGH / 2, mid.get_center().y - ph / 2, ph / Comic.HIGH, ph)
		var x := r.end.x - tray - 10
		var row := 0.0 if typing or paging or under > 0 else _row_high(tray) + 4
		if under > 0:
			_put(_row, mid.position.x, minf(stage.get_rect().end.y + 12, mid.end.y - under + 4), mid.size.x, under)
		else:
			_put(_row, x, r.position.y + 8, tray, maxf(0, row - 4))
		_put(_bar, x - 20, mid.get_center().y - 70, 24, 140)
		var low := r.end.y - 8  # where the choices end
		if not typing:
			var aside := 76.0 if going else (tray - 8) / 2
			_put(_undo, x, low - 46, aside, 46)
			_put(_save, x + aside + 8, low - 46, tray - aside - 8, 46)
			low -= 54
			if tall:
				_put(_out, x, low - 46, tray, 46)
				low -= 54 if going else 0
			else:
				_put(_out, r.position.x + 8, r.position.y + 8, 88, h)
		_put_choices(Rect2(x, r.position.y + 8 + row, tray, low - r.position.y - 8 - row))
	_row_tall = _row_high(_row.size.x)
	_laying = true
	_faces()
	_laying = false
	var c := stage.get_rect().get_center()
	var fresh := stage.hero == null and not _busy and not paging and _known().is_empty()
	_open.get_node("Retry").visible = web.on
	var high := _open.get_combined_minimum_size().y
	_put(_open, c.x - 90, c.y - high / 2, 180, high)
	_open.visible = fresh and not web.here() and not web.looking
	_hello.text = "Nobody is here yet!\nTap a face to get somebody" if web.here() else "Looking for characters..."
	_hello.size = Vector2.ZERO
	_put(_hello, c.x - _hello.get_combined_minimum_size().x / 2, c.y - _hello.get_combined_minimum_size().y / 2, 0, 0)
	_hello.visible = fresh and (web.here() or web.looking)
	_show_high()
	_place_toast()

func _put(n: Control, x: float, y: float, w: float, h: float) -> void:
	n.position = Vector2(x, y)
	n.size = Vector2(w, h)

## How big the choices are: by themselves, and so much bigger or smaller as the bar was pulled. rest: what the picture leaves when it is as big as it can be.
func _share(rest: float, own: float, most: float, typing: bool) -> float:
	own = maxf(own, rest)
	_pull_least = maxf(0.0 if not upright else -own, rest - own)
	_pull_most = maxf(0.0, most - own)
	return own if typing else own + clampf(_pull[making], _pull_least, _pull_most)

## The choices: their lines, and what scrolls under them. Its bar for a mouse stands beside the cards, in the margin.
func _put_choices(r: Rect2) -> void:
	_tray_all = r
	_tray_w = r.size.x + 10
	_columns()  # first: what is in it would keep it from getting narrower
	_fit_lines()

func _fit_lines() -> void:
	_lines.position = _tray_all.position
	_lines.size = Vector2(_tray_all.size.x, 0)
	var high := _lines.get_combined_minimum_size().y if _lines.get_child_count() > 0 else 0.0
	_lines.size = Vector2(_tray_all.size.x, high)
	high += 6 if high > 0 else 0
	_tray.position = _tray_all.position + Vector2(0, high)
	_tray.size = Vector2(_tray_w, maxf(40, _tray_all.size.y - high))

func _put_switch(x: float, y: float, w: float, h: float) -> void:
	_put(_switch_back, x, y, w, h)
	for t: String in _switch:
		_switch[t].add_theme_font_size_override("font_size", 15 if w > 100 else 13)
		_put(_switch[t], x + (0.0 if t == "Panel" else w / 2), y, w / 2, h)

## From making a panel to making a page, and back.
func make(what: String) -> void:
	for t: String in _switch:
		_switch[t].set_pressed_no_signal(t == what)
	if what == making or _busy:
		_switch[making].set_pressed_no_signal(true)
		_switch["Page" if making == "Panel" else "Panel"].set_pressed_no_signal(false)
		return
	keep()
	making = what
	if what == "Page":
		pages.open()
	_arrange()
	can_undo()
	show_tab(("Pictures" if Comic.kept_panels() else "Layout") if what == "Page" else "Pose")
	if what == "Panel" and _aside:
		_bring_back()

## The panel that was here before a frame's scene came in.
func _bring_back() -> void:
	var a := _aside
	_aside = {}
	var s: Dictionary = a.state.duplicate(true)
	s.people = _still_here(s.people)
	await _wear_state(s)
	_back.assign(a.back)
	can_undo()
	_arrange()
	show_tab(tab)

func can_undo() -> void:
	_undo.disabled = (pages.back if making == "Page" else _back).is_empty()

func _place_toast() -> void:
	var p := pages.view.get_rect() if making == "Page" else stage.get_rect()
	var w := minf(p.size.x - 20, 320)
	_toast.custom_minimum_size.x = w
	_toast.size = Vector2(w, 0)
	_toast.position = Vector2(p.get_center().x - w * 0.5, p.end.y - _toast.get_combined_minimum_size().y - 12)

func tell(t: String, seconds := 3.5) -> void:
	_toast.text = t
	_toast.visible = t != ""
	_place_toast()
	if t != "" and seconds > 0:
		await get_tree().create_timer(seconds).timeout
		if _toast.text == t:
			_toast.visible = false

# ---- the choices

func show_tab(t: String) -> void:
	if t != tab:
		_tray.scroll_vertical = 0  # the same page again (something was picked) stays where it was
		if _adding == "Here":
			_adding = "Characters"
		_lights_open = false
		_clones = ""
		_removing = false
	tab = t
	if (t != "Move" or making != "Panel") and stage.held >= 0:  # an object is only spoken of there
		stage.held = -1
		stage.redraw()
	for n: String in _tabs:
		(_tabs[n] as Button).set_pressed_no_signal(n == t)
	for within: Control in [_lines, _list]:
		for c in within.get_children():
			within.remove_child(c)
			c.queue_free()
	_words = null
	_map = null
	stage.stop_trying()
	if making == "Page":
		pages.fill(t)
	else:
		_faces()
	var nobody := stage.people.is_empty() and (not _known().is_empty() or web.here())
	if nobody and making == "Panel" and (t in ["Pose", "Face", "Words"] or t == "Move" and stage.things.is_empty()):
		_head("Nobody is in this scene")
		_list.add_child(_button("Add someone", show_tab.bind("Add")))
		_note("Or save it as it is: a picture of the place alone.")
		_columns()
		_show_high()
		_fit_lines()
		return
	if _removing and making == "Panel":  # the whole page is for that
		_remove_some("place" if t == "Place" else "thing" if _adding == "Objects" else "character")
	match t if making == "Panel" and not _removing else "":
		"Place":
			var gate := Slim.button(self, "Gatefold", func() -> void: set_gate(not stage.gate), 68 if _tray_w < 300 else 0)
			gate.name = "Wide"
			gate.toggle_mode = true
			gate.set_pressed_no_signal(stage.gate)
			_lines.add_child(Slim.row([Slim.line(self, {Places = "Places", Light = "Light"}, "Light" if _lights_open else "Places", func(h: String) -> void:
				_lights_open = h == "Light"
				_tray.scroll_vertical = 0
				show_tab("Place")), gate, Slim.dots(self, _rare)]))
			if _lights_open:
				_lights()
			else:
				_grid("place", ([Stage.ROOM] if stage.room else []) + Stage.PLACES.keys() + Mine.ours("place"), stage.place, set_place)
				_more("place")
				if Mine.of("place"):
					_head("Your Models")
					_grid("place", Mine.of("place"), stage.place, set_place)
		"Add":
			var many := stage.people.size() + stage.things.size()
			var first := many == 0 and _known().is_empty()  # the first start: somebody first
			if _adding == "Here" and many == 0 or _adding == "Objects" and first:
				_adding = "Characters"
			_lines.add_child(Slim.row([Slim.line(self, {Characters = "Characters"}.merged({} if first else {Objects = "Objects"}).merged({Yours = "Your Models"}), _adding, func(h: String) -> void:
				_adding = h
				_clones = ""
				_tray.scroll_vertical = 0
				show_tab("Add")), Slim.dots(self, _rare)]))
			match _adding:
				"Here": _everyone_here()
				"Objects": _objects()
				"Yours": _yours()
				_: _bring_in()
		"Move":
			_map = StageMap.new()
			_map.stage = stage
			_map.portrait = func(p: Stage.Person) -> Texture2D: return pics.get(p.key, {}).get("face:Calm")
			_map.grabbed.connect(remember)
			_map.changed.connect(_faces)
			if stage.people.is_empty() and stage.held < 0:
				stage.held = 0
				stage.redraw()
			_map.size_flags_horizontal = SIZE_SHRINK_CENTER
			_list.add_child(_map)
			var all := [_round("Turn left", "Left", turn.bind(-30.0)), _round("Turn right", "Right", turn.bind(30.0)), _round("Smaller", "Smaller", resize.bind(-1)), _round("Bigger", "Bigger", resize.bind(1)), _round("Take out", "Take out", _out_with_it)]
			var g := Slim.row(all, 0)
			g.name = "Rounds"
			_list.add_child(g)
			var fit := func() -> void:  # only an object has sizes
				for i in 2:
					all[2 + i].visible = stage.held >= 0
					all[2 + i].disabled = stage.held >= 0 and _other_size([-1, 1][i]) == stage.things[stage.held].size
					all[2 + i].modulate.a = 0.4 if all[2 + i].disabled else 1.0
			_map.changed.connect(fit)
			fit.call()
			_note("From above. Drag a face%s to move it, or its arrow to turn it. The light part is what the camera sees." % (" or an object" if stage.things else ""))
		"Pose":
			_styles()
			_grid("pose", Array(stage.hero.poses()) if stage.hero else [], pose, set_pose)
		"Face":
			_grid("face", _moods(stage.hero).keys() if stage.hero else [], mood, set_face)
		"Camera":
			_views()
			_note("On the picture: drag to turn, pinch to zoom, two fingers to slide." if DisplayServer.is_touchscreen_available()
				else "On the picture: drag to turn, wheel to zoom, right button to slide.")
		"Words":
			_words = TextEdit.new()
			_words.text = stage.balloon.text
			_words.placeholder_text = "What does %s say? Type here" % (stage.hero.hero_name if stage.hero else "the hero")
			_words.custom_minimum_size.y = 84
			_words.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			_words.focus_entered.connect(remember)
			_words.text_changed.connect(func() -> void:
				if stage.balloon.text == "" and stage.people.size() > 1:
					_over_head()
				stage.balloon.text = _words.text.strip_edges()
				stage.redraw())
			_list.add_child(_words)
			_note("Drag the balloon to move it. Leave this empty for no balloon.")
	_columns()
	_show_high()
	for b: Button in _list.find_children("*", "Button", true, false):
		b.mouse_filter = MOUSE_FILTER_PASS  # a thumb that starts on a button can still scroll
	_fit_lines()

## The slider at the edge of the picture, on the page Pose: how high the chosen one is. It starts where the pose has them; a small mark shows where that is.
func _make_high() -> void:
	_high.add_theme_stylebox_override("panel", _flat(Color(DARK, 0.62), 19, 4))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = "High"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 12)
	v.add_child(l)
	_up.size_flags_vertical = SIZE_EXPAND_FILL
	_up.size_flags_horizontal = SIZE_FILL
	_up.max_value = Stage.HIGHEST
	_up.step = 0.01
	_up.scrollable = false
	var dot := Hello._dot(GOLD)
	for i in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_up.add_theme_icon_override(i, dot)
	_up.add_theme_stylebox_override("slider", _flat(Color(INK, 0.28), 4, 4))
	for i in ["grabber_area", "grabber_area_highlight"]:
		_up.add_theme_stylebox_override(i, _flat(GOLD, 4, 4))
	_up.draw.connect(func() -> void:
		if _who():
			var own := _who().hero.aloft()
			if absf(_up.value - own) > 0.05:
				_up.draw_circle(Vector2(_up.size.x * 0.5, _up.size.y - 15 - (_up.size.y - 30) * (own - _up.min_value) / (_up.max_value - _up.min_value)), 3.5, DARK if own < _up.value else INK, true, -1, true))
	_up.drag_started.connect(func() -> void: _lifting = false)
	_up.drag_ended.connect(func(_c: bool) -> void: _lifting = false; _show_high())  # the knob rests where they do: on a table, not in it
	_up.value_changed.connect(set_high)
	v.add_child(_up)
	_high.add_child(v)
	add_child(_high)

## It is there for whoever isn't sitting or lying on something.
func _show_high() -> void:
	var p := _who()
	_high.visible = making == "Panel" and tab == "Pose" and p != null and p.on == null and _keys <= 0.0
	if not _high.visible:
		return
	var s := stage.get_rect()
	_high.size = Vector2(38, minf(s.size.y - 12, 270))
	if not _lifting:  # at the side where the chosen one isn't
		var them := stage.hero_rect()
		_high_left = them.end.x > s.size.x - 46 and them.position.x > 46
	_high.position = Vector2(s.position.x + 6 if _high_left else s.end.x - 44, s.position.y + 6)
	_up.min_value = 0.0
	_up.set_value_no_signal(Stage.high_of(p))
	_up.queue_redraw()

func set_high(v: float) -> void:
	var p := _who()
	if p == null:
		return
	if not _lifting:
		_lifting = true
		remember()
		if _lift_from.get("who") != p or _lift_from.now != stage.view:  # else the camera only followed, and goes back with them
			var r := stage.from_to(stage.chosen)
			_lift_from = {who = p, view = stage.view.duplicate(), top = minf(4, r.x), low = maxf(stage.size.y, r.y)}
	var own := p.hero.aloft()
	v = maxf(v, stage.under(p))
	p.lift = 0.0 if absf(v - own) < 0.03 else v - own  # the pose's own height is easy to find again
	stage.settle()
	stage.look(_lift_from.view)
	stage.keep_in(stage.chosen, _lift_from.top, _lift_from.low)
	_lift_from.now = stage.view.duplicate()
	_up.queue_redraw()

## What the three dots open on the pages Add and Place: what one rarely needs.
func _rare() -> Array:
	var all := []
	var kind := "place" if tab == "Place" else "thing" if _adding == "Objects" else "character"
	var yours := tab == "Add" and _adding == "Yours"
	if kind == "character" and _clonable():
		all.append(["Clone someone", "", open_clone])
	if not yours and web.waiting(kind):
		all.append(["Get all", _mb_of(kind), web.want_all.bind(kind)])
	if not yours and web.got(kind):
		all.append(["Remove downloads", "", func() -> void:
			_removing = true
			_doomed = ""
			_tray.scroll_vertical = 0
			show_tab(tab)])
	if yours:
		all.append(["Open hero files", "", pick_hero])
		all.append(["Import a folder", "", pick_folder])
		var last := Import.last()
		if not last.is_empty():
			all.append(["Scan again", last.name, scan.bind(last.folder)])
	var many := stage.people.size() + stage.things.size()
	if many > 0:
		all.append(["Who is in the scene", str(many), func() -> void:
			if tab != "Add":
				show_tab("Add")
			_adding = "Here"
			_tray.scroll_vertical = 0
			show_tab("Add")])
	all.append(["Saver Mode", "on" if Saver.on else "off", func() -> void:
		if not _busy:
			set_saver(not Saver.on)])
	if many > 0:
		all.append(["Start over", "", start_over])
	return all

func open_menu(items: Array, from: Rect2) -> void:
	if is_instance_valid(_menu):
		_menu.leave()
	_menu = Slim.Menu.new(self, items, from)
	_menu.tree_exiting.connect(func() -> void: _clone_shut = Time.get_ticks_msec())
	add_child(_menu)

func _mb_of(kind: String) -> String:
	return Web.mb(web.waiting(kind).reduce(func(sum: float, p: Dictionary) -> float: return sum + p.size, 0.0))

## What kind of character or object it is: one that is here, by its key.
func _sort_of(kind: String, key: String) -> String:
	var n := Mine.title(_body(key)) if key.begins_with("+") else _body(key)
	return Sorts.of(kind, n, web.listed(n))

## The quiet words: only those there is something for. Gives those of `here` that belong to the chosen word.
func _sorted(kind: String, here: Array) -> Array:
	var there := {}
	for k: String in here:
		there[_sort_of(kind, k)] = true
	for p: Dictionary in web.waiting(kind):
		there[Sorts.of(kind, p.name, p)] = true
	var words := Sorts.words(kind).filter(func(w: String) -> bool: return there.has(w))
	if not _sort[kind] in words or words.size() < 2:
		_sort[kind] = Sorts.ALL
	if words.size() > 1:
		_lines.add_child(Slim.words(self, [Sorts.ALL] + words, _sort[kind], func(w: String) -> void:
			_sort[kind] = w
			_tray.scroll_vertical = 0
			show_tab(tab)))
	return here if _sort[kind] == Sorts.ALL else here.filter(func(k: String) -> bool: return _sort_of(kind, k) == _sort[kind])

func _bring_in() -> void:
	var full := _is_full()
	if _clones != "" and Paint.clones_of(_clones).is_empty():
		_clones = ""
	if _clones != "":
		_clones_here(full)
		return
	if _known().is_empty() and not web.waiting("character").is_empty():
		if not _own_files:
			_sorted("character", [])
		var first := GridContainer.new()
		first.name = "Files"
		for b: Button in [_get_all("character"), _button("I have files", func() -> void: _own_files = not _own_files; show_tab.call_deferred("Add"))]:
			b.clip_text = true
			first.add_child(b)
		_list.add_child(first)
		if not _own_files:
			_far("character")
			return
	if _known().is_empty():
		_file_buttons("Files" if web.waiting("character").is_empty() else "Files2")
	var friends := _sorted("character", _friends())
	if friends:  # everybody opened once stays here to pick from, also when the panel is full
		_people(friends, full)
	if _known().is_empty():
		_far("character")
	else:
		_more("character", "More to get" if friends else "To get")

## Says so when nobody else fits in, with the way to more room.
func _is_full() -> bool:
	var full := stage.people.size() >= stage.most
	if full and not stage.gate:
		_note("Six is the most in a normal panel. For a big battle, open it up: twice as wide, with room for twelve.")
		var open := _button("Open the gatefold", set_gate.bind(true), true)
		open.name = "Gate"
		_list.add_child(open)
	elif full:
		_note("The gatefold is full: %d is the most. Take someone out first." % stage.most)
	return full

## Cards of characters to tap, each clone behind the arrow of its own.
func _people(who: Array, full: bool) -> void:
	var g := _grid("who", who, "", add)
	for i in who.size():
		if not Paint.clones_of(_body(who[i])).is_empty():
			_arrow(g.get_child(i), _body(who[i]))
	if full:
		_gray(g)

func _gray(g: GridContainer) -> void:
	for b: Button in g.get_children():
		b.disabled = true
		b.modulate.a = 0.45

func _file_buttons(name_: String) -> void:
	var g := GridContainer.new()
	g.name = name_
	for b: Button in [_button("Open files", pick_hero), _button("Import a folder", pick_folder)]:
		b.clip_text = true
		g.add_child(b)
	_list.add_child(g)
	var last := Import.last()
	if not last.is_empty():
		var again := _button("Scan again: " + last.name, scan.bind(last.folder))
		again.name = "Again"
		again.clip_text = true
		again.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_list.add_child(again)

## "Your Models": everything somebody brought in, characters, objects and places together.
func _yours() -> void:
	var g := GridContainer.new()
	g.name = "Files"
	var short := _tray_w < 300
	for new: Button in [_button("Paste" if short else "Paste one", paste), _button("Bring in" if short else "Bring one in", pick_model), _button("How to", how_to)]:
		if new.text != "How to":
			for s in [["normal", BACK], ["hover", CARD]]:
				var box := _flat(s[1])
				box.border_color = GOLD
				box.set_border_width_all(2)
				new.add_theme_stylebox_override(s[0], box)
			new.add_theme_color_override("font_color", GOLD)
		new.clip_text = true
		new.resized.connect(Slim.shrink.bind(new, 15, 14.0))
		g.add_child(new)
	_list.add_child(g)
	if _clones != "" and Paint.clones_of(_clones).is_empty():
		_clones = ""
	if _clones != "":
		_clones_here(_is_full())
		return
	var people := Mine.of("character") + _files_only()
	if people.is_empty() and Mine.none():
		_note("Your own characters, objects and places. Let an AI chat make one (tap How to), or bring in a .glb file from any 3D program, or a zip of them. They stay on this device.")
	if people:
		_head("Characters")
		var full := _is_full()
		_people(people, full)
	if Mine.of("thing"):
		_head("Objects")
		var many := stage.things.size() >= Stage.MOST_THINGS
		if many:
			_note("The scene is full: %d objects are the most. Take one out first." % Stage.MOST_THINGS)
		var things := _grid("thing", Mine.of("thing"), "", add_thing)
		if many:
			_gray(things)
	if Mine.of("place"):
		_head("Places")
		_grid("place", Mine.of("place"), stage.place, set_place)
	for grid in _list.get_children():
		if grid is GridContainer and grid.has_meta("keys"):
			for i in grid.get_child_count():
				if Mine.has(grid.get_meta("keys")[i]):
					_pencil(grid.get_child(i), grid.get_meta("keys")[i])

## The small pencil on the card of somebody's own model: its name, its size, or away with it.
func _pencil(card: Button, key: String) -> void:
	var b := Button.new()
	b.name = "Pencil"
	b.focus_mode = FOCUS_NONE
	b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	b.offset_left = -44
	b.offset_bottom = 44
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(change_model.bind(key))
	_asleep(card, b)
	b.draw.connect(func() -> void:
		var c := Vector2(b.size.x - 18, 18)
		b.draw_circle(c, 14, GOLD, true, -1, true)
		var d := Vector2(1, -1).normalized()
		var n := Vector2(1, 1).normalized() * 2.6
		b.draw_colored_polygon(PackedVector2Array([c + d * 7.5 + n, c + d * 7.5 - n, c - d * 3.5 - n, c - d * 7.5, c - d * 3.5 + n]), DARK))
	card.add_child(b)

## What else there is on the app's page: "character", "thing" or "place".
func _more(kind: String, head := "More to get") -> void:
	var some := _waiting(kind)
	if some.is_empty():
		return
	var all := Slim.button(self, "Get all, %s" % Web.mb(some.reduce(func(sum: float, p: Dictionary) -> float: return sum + p.size, 0.0)), func() -> void:
		for p: Dictionary in some:
			web.want(p.name, false))
	all.name = "All"
	_list.add_child(Slim.row([Slim.title(self, head), all]))
	_far(kind)

## What can be had of the word that is chosen over the cards.
func _waiting(kind: String) -> Array:
	return web.waiting(kind).filter(func(p: Dictionary) -> bool: return _sort.get(kind, Sorts.ALL) in [Sorts.ALL, Sorts.of(kind, p.name, p)])

## The same page, only with what can be removed: a tap asks, the next one does it.
func _remove_some(kind: String) -> void:
	var back := _button("Done", func() -> void:
		_removing = false
		_tray.scroll_vertical = 0
		show_tab.call_deferred(tab), true)
	back.name = "Done"
	back.custom_minimum_size = Vector2(84, Slim.HIGH)
	_lines.add_child(Slim.row([Slim.title(self, "Tap what to remove"), back]))
	var g := GridContainer.new()
	g.name = "Gone"
	for p: Dictionary in web.got(kind):
		var b := picture_card("Remove it?" if p.name == _doomed else p.name, web.faces[p.name][0])
		b.set_meta("picture", true)
		if p.name == _doomed:
			for s in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(s, _flat(RED, 12, 5))
		b.pressed.connect(func() -> void:
			if _doomed != p.name:
				_doomed = p.name
				show_tab.call_deferred(tab)
			else:
				throw_out.call_deferred(p))
		var x := Control.new()
		x.mouse_filter = MOUSE_FILTER_IGNORE
		x.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		x.draw.connect(func() -> void:
			var m := Vector2(x.size.x - 18, 18)
			x.draw_circle(m, 14, RED, true, -1, true)
			for d: Vector2 in [Vector2(5, 5), Vector2(5, -5)]:
				x.draw_line(m - d, m + d, INK, 3, true))
		b.add_child(x)
		g.add_child(b)
	_list.add_child(g)
	_note("You can get it again later.")

## Something from the app's page leaves this device, and the scene; it can be had again. A clone waits for its hero to come back.
func throw_out(p: Dictionary) -> void:
	if _busy or p.name == web.now or p.name in web.queue:
		return
	_doomed = ""
	var key := Mine.key_of_ours(p.name) if p.has("kind") else _key(p.name, 2)
	for q: Stage.Person in stage.people.filter(func(o: Stage.Person) -> bool: return _body(o.key) == key):
		stage.take_out(q)
	var was := stage.place
	if p.has("kind"):
		Mine.remove(key)
		Thing.forget(key)
	else:
		for s: int in STYLES:
			for f: String in [_file(key, s) + ".glb", _file(key, s) + ".png"]:
				DirAccess.remove_absolute(HEROES.path_join(f))
	for k: String in pics.keys():
		if _body(k) == key:
			pics.erase(k)
	web.forget(p.name)
	stage.put(stage.things.filter(func(t: Thing) -> bool: return Thing.there(t.kind)).map(func(t: Thing) -> Dictionary: return t.state()))
	if was == key:
		_go("Archway")
	for s: Dictionary in _back:  # Undo doesn't look for it any more
		s.people = s.people.filter(func(w: Dictionary) -> bool: return _body(w.key) != key)
		s.things = s.get("things", []).filter(func(w: Dictionary) -> bool: return w.kind != key)
		if s.street == key:
			s.street = "Archway"
	stage.redraw()
	_removing = _removing and not web.got(p.get("kind", "character")).is_empty()
	_arrange()
	show_tab(tab)
	tell("%s is removed." % p.name)

func _get_all(kind: String) -> Button:
	var b := _button("Get all (%s)" % _mb_of(kind), web.want_all.bind(kind), true)
	b.name = "All"
	return b

## The objects of clay: a tap puts one into the scene, and the map opens to move it.
func _objects() -> void:
	var full := stage.things.size() >= Stage.MOST_THINGS
	if full:
		_note("The scene is full: %d objects are the most. Take one out first." % Stage.MOST_THINGS)
	var some := _sorted("thing", Array(Thing.KINDS) + Mine.ours("thing"))
	if some:
		var g := _grid("thing", some, "", add_thing)
		if full:
			_gray(g)
	_more("thing")

func add_thing(kind: String) -> void:
	if _busy or stage.things.size() >= Stage.MOST_THINGS:
		return
	remember()
	var spot := stage.room_for(kind)
	stage.put(stage.things.map(func(t: Thing) -> Dictionary: return t.state()) + [{kind = kind, spot = spot, turn = Stage.facing(kind, spot)}])
	stage.held = stage.things.size() - 1
	stage.show_thing(stage.things[-1])
	_arrange()
	show_tab.call_deferred("Move")

## Take out, on the map: whatever it is about.
func _out_with_it() -> void:
	if stage.held >= 0:
		take_thing()
	else:
		take_out()

func _thing_names() -> Array[String]:
	var all: Array[String] = []
	var twice := {}
	for t in stage.things:
		twice[t.kind] = twice.get(t.kind, 0) + 1
		all.append(Thing.title(t.kind) + (" %d" % twice[t.kind] if twice[t.kind] > 1 else ""))
	return all

func take_thing(i := stage.held) -> void:
	if i < 0 or i >= stage.things.size() or _busy:
		return
	remember()
	var gone := _thing_names()[i]
	for p in stage.people:
		if p.on == stage.things[i] and p.pose == "Chair":
			_no_chair(p)
	var left := stage.things.map(func(t: Thing) -> Dictionary: return t.state())
	left.remove_at(i)
	stage.held = -1
	stage.put(left)
	_arrange()
	show_tab(tab)
	tell("%s is out. Undo brings it back." % gone)

## Who, or what, can be had from the internet: gray, with the size. A tap gets them, and they walk in; a place opens.
func _far(kind: String) -> void:
	if not _waiting(kind).is_empty():
		_list.add_child(far_cards(_waiting(kind), web.want))

func far_cards(those: Array, get_it: Callable) -> GridContainer:
	var g := GridContainer.new()
	g.name = "Far"
	for p: Dictionary in those:
		var b := _button(p.name, func() -> void: get_it.call(p.name))
		b.expand_icon = true
		b.icon = web.faces[p.name][1]
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.clip_text = true
		b.set_meta("picture", true)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, _flat(CARD, 12, 5))
		b.add_theme_color_override("font_pressed_color", INK)
		var over := Control.new()
		over.name = "Over"
		over.mouse_filter = MOUSE_FILTER_IGNORE
		over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		over.add_to_group("far")
		over.draw.connect(func() -> void:
			var bottom := over.size.x - 5.0  # of its picture
			b.icon = web.faces[p.name][0 if web.now == p.name else 1]
			if web.now == p.name:
				over.draw_style_box(_flat(DARK, 5, 0), Rect2(12, bottom - 12, over.size.x - 24, 10))
				over.draw_style_box(_flat(GOLD, 5, 0), Rect2(12, bottom - 12, maxf(10, (over.size.x - 24) * web.part), 10))
				return
			var t: String = "Waiting" if p.name in web.queue else ("New, " if web.newer(p) else "") + Web.mb(p.size)
			var f := over.get_theme_default_font()
			var s := 12 if over.size.x >= 100 else 11
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 12
			var high := s + 5.0
			over.draw_style_box(_flat(GOLD, int(high / 2), 0), Rect2(over.size.x - w - 6, bottom - high - 1, w, high))
			over.draw_string(f, Vector2(over.size.x - w, bottom - 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, DARK))
		b.add_child(over)
		g.add_child(b)
	return g

func far_moved() -> void:
	get_tree().call_group("far", "queue_redraw")

## Another list, or somebody arrived.
func far_changed() -> void:
	if is_instance_valid(_import) and _import is Again:
		(_import as Again).far_changed()
	_arrange()
	if making != "Panel" or _busy:
		return
	if tab in ["Add", "Place"]:
		show_tab(tab)
	elif _awake and stage.people.is_empty() and _known().is_empty() and web.here():
		show_tab("Add")

## Somebody or something just got from the internet may come in: nothing else was begun meanwhile.
func can_come(kind := "character") -> bool:
	if making != "Panel" or _busy or is_instance_valid(_import) or is_instance_valid(_clone) or is_instance_valid(_tale):
		return false
	match kind:
		"place": return tab == "Place"
		"thing": return tab == "Add" and _adding == "Objects" and stage.things.size() < Stage.MOST_THINGS
	return tab == "Add" and stage.people.size() < stage.most

## A hero with clones has a small down arrow on their card.
func _asleep(card: Button, b: Button) -> void:
	var off := [false]  # a touch goes on to the card under a small button, which would bring the hero in too: it sleeps meanwhile
	b.button_down.connect(func() -> void: off[0] = card.disabled; card.disabled = true)
	b.button_up.connect(func() -> void: card.set_deferred("disabled", off[0]))

func _arrow(card: Button, body: String) -> void:
	var b := Button.new()
	b.name = "Arrow"
	b.focus_mode = FOCUS_NONE
	b.tooltip_text = "Clones"
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void:
		_clones = body
		_tray.scroll_vertical = 0
		show_tab.call_deferred("Add"))
	_asleep(card, b)
	b.draw.connect(func() -> void:
		var mid := Vector2(b.size.x - 18, 18)
		b.draw_circle(mid, 14, GOLD, true, -1, true)
		b.draw_polyline(PackedVector2Array([mid + Vector2(-6, -3), mid + Vector2(0, 4), mid + Vector2(6, -3)]), DARK, 3, true))
	card.add_child(b)
	b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)  # larger than it looks, for a thumb
	b.offset_left = -46
	b.offset_bottom = 46

## Behind the arrow: the hero as made and every clone. A tap brings one in, Change opens its colours.
func _clones_here(full: bool) -> void:
	var back := _button("Back to everyone", func() -> void:
		_clones = ""
		show_tab.call_deferred("Add"))
	_list.add_child(back)
	_head(_title(_clones))
	for key: String in [_any_style(_clones, 2)] + Paint.clones_of(_clones).map(func(k: String) -> String: return _any_style(k, 2)):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var b := _button(_title(key), add.bind(key))
		b.name = "In"
		b.disabled = full
		b.icon = _face_of(key)
		b.add_theme_constant_override("icon_max_width", 52)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.y = 64
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(b)
		if "~" in key:
			var c := _button("Change", open_clone.bind(_base(key)))
			c.name = "Change"
			c.custom_minimum_size.x = 82
			h.add_child(c)
		_list.add_child(h)

## The page to make a clone, or to change one.
func open_clone(key := "") -> void:
	if _busy or is_instance_valid(_clone):
		return
	if key == "":
		var here := _body(_who().key) if _who() else ""
		key = here if here in _clonable().map(_body) else _body(_clonable()[0]) if _clonable() else ""
	if not _body(key) in _clonable().map(_body):
		return
	_clone = CloneMaker.new(self, key)
	_clone.tree_exiting.connect(func() -> void: _clone_shut = Time.get_ticks_msec())
	add_child(_clone)

## A comic from a game night: only when the player asks for it.
func open_tale() -> void:
	if _busy or is_instance_valid(_tale):
		return
	if _known().is_empty():
		tell("First get somebody to play in it: tap Panel, then Add.", 5)
		return
	keep()
	_tale = Tale.new(self)
	_tale.tree_exiting.connect(func() -> void: _clone_shut = Time.get_ticks_msec())
	add_child(_tale)

func cloned(key: String, gone := false) -> void:
	_busy = true
	if gone:
		for p: Stage.Person in stage.people.filter(func(q: Stage.Person) -> bool: return _base(q.key) == key):
			stage.take_out(p)
	else:
		await _renew_clones(_body(key), key)
	_busy = false
	_clones = _body(key)
	_adding = "Characters" if _is_friend(key) else "Yours"
	_arrange()
	show_tab("Add")
	_clones = _body(key)  # show_tab from another page shuts it
	show_tab("Add")
	tell("%s is ready. Tap to bring them in." % _title(key) if not gone else "The clone is gone.")

## Everybody in the scene, each with a way out, and all of them at once.
func _everyone_here() -> void:
	var people := stage.people.size()
	var names := _names() + _thing_names()
	_head("In the scene")
	_list.add_child(_saver_button())
	for i in names.size():
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", _flat(CARD, 24, 4))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var face := Control.new()
		face.custom_minimum_size = Vector2(42, 40)
		var pic: Texture2D = pics.get(stage.people[i].key, {}).get("face:Calm") if i < people else Thing.picture(stage.things[i - people].kind)
		face.draw.connect(func() -> void: StageMap.draw_portrait(face, pic, Vector2(22, 20), 17, INK))
		var l := Label.new()
		l.text = names[i]
		l.clip_text = true
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		var b := _button("Take out", func() -> void:
			if i < people:
				take_out.call_deferred(i)
			else:
				take_thing.call_deferred(i - people))
		b.name = "Out"
		b.custom_minimum_size = Vector2(86, 40)
		for s in [["normal", CARD.lightened(0.12)], ["hover", CARD.lightened(0.2)]]:
			b.add_theme_stylebox_override(s[0], _flat(s[1], 20))
		for c: Control in [face, l, b]:
			h.add_child(c)
		for c: Control in [line, h, face, l]:
			c.mouse_filter = MOUSE_FILTER_PASS  # a thumb can scroll from anywhere on it
		line.add_child(h)
		_list.add_child(line)
	var all := _button("Start over", func() -> void: start_over.call_deferred())
	for s in [["normal", RED], ["hover", RED.lightened(0.1)]]:
		all.add_theme_stylebox_override(s[0], _flat(s[1]))
	_list.add_child(all)
	_note("Start over takes everyone and everything out, with their words. The place stays, and Undo brings them back.")

func _saver_button() -> Button:
	var b := _button("", func() -> void:
		if not _busy:
			set_saver(not Saver.on))
	b.name = "Saver"
	b.custom_minimum_size.y = 58
	for s in [["normal", CARD], ["hover", CARD.lightened(0.12)], ["pressed", CARD.lightened(0.12)]]:
		b.add_theme_stylebox_override(s[0], _flat(s[1], 16))
	b.draw.connect(func() -> void:
		var f := b.get_theme_font("font")
		var mid := b.size.y / 2
		b.draw_string(f, Vector2(14, mid - 4), "Saver Mode", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
		for t: String in ["Lighter characters, less memory", "Lighter characters", "Less memory"]:  # what fits
			if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x < b.size.x - 84 or t == "Less memory":
				b.draw_string(f, Vector2(14, mid + 16), t, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 84, 13, DIM)
				break
		b.draw_style_box(_flat(GOLD if Saver.on else DIM.darkened(0.5), 14), Rect2(b.size.x - 62, mid - 14, 50, 28))
		b.draw_circle(Vector2(b.size.x - (26 if Saver.on else 48), mid), 10.5, DARK if Saver.on else INK, true, -1, true))
	return b

## Everybody here at once. Not a change to the panel: Undo doesn't know it.
func set_saver(on: bool) -> void:
	while _busy:
		await get_tree().process_frame
	_busy = true
	Saver.keep(on)
	if on:
		await _thin()
	else:
		await _sharpen(true)
	_busy = false
	stage.redraw()
	show_tab(tab)
	tell("Saver Mode is on: all characters are light." if on else "Saver Mode is off: %s." % ("all characters are full again" if stage.people.size() <= Stage.MOST else "the first six are full again"), 4)

## On the page Place, the word Light: this very scene in every light.
func _lights() -> void:
	var now := state()
	now.erase("light")
	for p: Dictionary in now.people:
		p.erase("text")
		p.erase("place")
	if now != _light_of:
		_light_of = now
		_light_pics.clear()
	var names: Array = [Stage.AS_MADE] + Stage.LIGHTS.keys()
	_grid("light", names, stage.lit, set_light)
	var g := _list.get_node("Grid")
	stage.try_lights(names.filter(func(n: String) -> bool: return not _light_pics.has(n)), func(n: String, pic: Texture2D) -> void:
		_light_pics[n] = pic
		if is_instance_valid(g):
			(g.get_child(names.find(n)) as Button).icon = pic)

## Until its picture is ready: the light's own sky.
func _sky_card(n: String) -> Texture2D:
	var i := Image.create(288, 208, false, Image.FORMAT_RGB8)
	i.fill(stage.sky_of(n))
	return ImageTexture.create_from_image(i)

## The page Camera: this scene from everywhere, small. Nobody is looked for in an empty place.
func _views() -> void:
	var views := {}
	if stage.hero:
		views["Everyone"] = stage.view_of_everyone()
	for v: String in VIEWS:
		views[v] = stage.held_in(view_to(v))
	var now := state()
	now.erase("view")
	now.who = stage.chosen
	now.shape = stage.size.x / maxf(stage.size.y, 1)
	if now != _view_of:
		_view_of = now
		_view_pics.clear()
	var g := _grid("view", views.keys(), "", set_view)
	for b: Button in g.get_children():
		b.set_meta("high", clampf(stage.size.y / maxf(stage.size.x, 1), 0.5, 1.0))
	g.set_meta("views", views)
	_mark_view()
	var left := {}
	for v: String in views:
		if not _view_pics.has(v):
			left[v] = views[v]
	stage.try_views(left, func(n: String, pic: Texture2D) -> void:
		_view_pics[n] = pic
		if is_instance_valid(g):
			(g.get_child(views.keys().find(n)) as Button).icon = pic)

## The view that is on is gold, until somebody turns the camera by hand.
func _mark_view() -> void:
	var g := _list.get_node_or_null("Grid")
	if tab != "Camera" or g == null or not g.has_meta("views"):
		return
	var done := false
	var views: Dictionary = g.get_meta("views")
	for i in views.size():
		var on: bool = not done and Stage.same_view(views.values()[i], stage.view)
		done = done or on
		(g.get_child(i) as Button).set_pressed_no_signal(on)

## A round button with a sign, its name below it.
func _round(what: String, name_: String, do: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.tooltip_text = what
	b.custom_minimum_size = Vector2(44, 62)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(do)
	b.draw.connect(func() -> void:
		var m := Vector2(b.size.x / 2, 22)
		b.draw_circle(m, 20, CARD.lightened(0.14) if b.is_pressed() else CARD, true, -1, true)
		match what:
			"Turn left", "Turn right":
				var k := -1.0 if what == "Turn left" else 1.0
				b.draw_arc(m, 8.5, -PI / 2 - k * 0.1, -PI / 2 - k * 4.9, 24, INK, 2.5, true)
				var tip := m + Vector2(0, -8.5)
				b.draw_colored_polygon(PackedVector2Array([tip + Vector2(k * 7, 0), tip + Vector2(-k * 1.5, -5.5), tip + Vector2(-k * 1.5, 5.5)]), INK)
			"Take out":
				for d: Vector2 in [Vector2(6.5, 6.5), Vector2(6.5, -6.5)]:
					b.draw_line(m - d, m + d, INK, 2.5, true)
			_:
				b.draw_line(m - Vector2(8, 0), m + Vector2(8, 0), INK, 2.5, true)
				if what == "Bigger":
					b.draw_line(m - Vector2(0, 8), m + Vector2(0, 8), INK, 2.5, true)
		var f := b.get_theme_default_font()
		var s := 12
		while s > 9 and f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > b.size.x:
			s -= 1
		b.draw_string(f, Vector2(0, 57), name_, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, s, INK))
	return b

func _head(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 18)
	_list.add_child(l)

func _note(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", DIM)
	_list.add_child(l)

func _grid(kind: String, names: Array, now: String, do: Callable) -> GridContainer:
	if names.is_empty():
		_note("Nobody is here yet. Get characters first.")
		return null
	var g := GridContainer.new()
	g.name = "Grid"
	g.set_meta("keys", names)
	for n: String in names:
		var b := picture_card(Mine.title(n) if n.begins_with("+") else n.capitalize() if kind in ["pose", "thing"] else _title(n) if kind == "who" else n,
			stage.card_of(n) if kind == "place" else _face_of(n) if kind == "who" else Thing.picture(n) if kind == "thing" else _light_pics.get(n, _sky_card(n)) if kind == "light" else _view_pics.get(n, _sky_card(stage.lit)) if kind == "view" else small.get(kind + ":" + n))
		b.pressed.connect(do.bind(n))
		b.toggle_mode = true
		b.set_pressed_no_signal(n == now)
		b.set_meta("picture", true)
		b.set_meta("high", 0.72 if kind == "light" else 1.0)  # for its width
		g.add_child(b)
	_list.add_child(g)
	return g

## A picture to tap, with its name below.
func picture_card(t: String, pic: Texture2D) -> Button:
	var b := _button(t, func() -> void: pass)
	b.icon = pic
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.clip_text = true  # a long name must not push the page wider
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, _flat(GOLD if "pressed" in s else CARD, 12, 5))
	return b

func _columns() -> void:
	if _map:  # as wide as leaves its buttons in sight
		var w := clampf((_tray_all.size.y - 76) / _map.high, minf(200, _tray_w - 10), _tray_w - 10)
		_map.custom_minimum_size = Vector2(w, ceilf(w * _map.high))
	for g in _list.get_children():
		if g is GridContainer and g.get_child_count() > 0:
			_columns_of(g)

## Cards of about a thumb's width, more beside each other where there is more room; a tablet has larger ones.
func _columns_of(g: GridContainer) -> void:
	var pictures := g.get_child(0).has_meta("picture")
	var gap := 6 if pictures else 8
	var all := _tray_w - 10
	g.columns = maxi(2, int((all + gap) / ((72 if size.y < 500 or upright else 78) + gap))) if pictures else mini(g.get_child_count(), 3) if g.name == "Files" else 2
	var w := floorf((all - (g.columns - 1) * gap) / g.columns)
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	for b: Button in g.get_children():
		b.custom_minimum_size = Vector2(w, w * b.get_meta("high", 1.0) + 18 + fit_name(b, w - 11, 13 if w < 90 else 14) if pictures else 42.0)

## A long name under a card's picture gets a little smaller, then two lines. Gives how much higher that makes the card.
static func fit_name(b: Button, wide: float, high: int) -> float:
	var t := b.text.replace("\n", " ")
	var f := b.get_theme_font("font")
	var as_wide := func(part: String, s: int) -> float: return f.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var size_ := high
	while size_ > high - 3 and as_wide.call(t, size_) > wide:
		size_ -= 1
	var two: bool = as_wide.call(t, size_) > wide and " " in t
	while not two and size_ > 9 and as_wide.call(t, size_) > wide:  # one long word: "Dragonborn"
		size_ -= 1
	if two:
		var best := -1
		for i in t.length():
			if t[i] == " " and (best < 0 or maxf(as_wide.call(t.left(i), high), as_wide.call(t.substr(i + 1), high)) < maxf(as_wide.call(t.left(best), high), as_wide.call(t.substr(best + 1), high))):
				best = i
		size_ = high - 1
		while size_ > 9 and maxf(as_wide.call(t.left(best), size_), as_wide.call(t.substr(best + 1), size_)) > wide:
			size_ -= 1
		t[best] = "\n"
	b.text = t
	b.add_theme_font_size_override("font_size", size_)
	return size_ + 2.0 if two else 0.0

# ---- the people

func _who() -> Stage.Person:
	return stage.people[stage.chosen] if stage.chosen < stage.people.size() else null

const CELL := Vector2(56, 64)

## Everybody on one line: with many they stand closer, and only then there is a second one.
func _cell_size(wide: float) -> Vector2:
	return Vector2(clampf(floorf(wide / _cells()), minf(38.0 if _named else 34.0, floorf(wide / 5)), CELL.x), CELL.y if _named else 44.0)

func _row_high(wide: float) -> float:
	if stage.people.is_empty() and _known().is_empty() and not web.here():
		return 0.0
	var c := _cell_size(wide)
	return ceilf(_cells() / floorf(wide / c.x)) * c.y

## Everybody, an object in hand, Add and Move.
func _cells() -> int:
	return stage.people.size() + (1 if stage.held >= 0 else 0) + 2

func _names() -> Array[String]:
	var all: Array[String] = []
	var twice := {}
	for p in stage.people:
		var n := _base(p.key)
		twice[n] = twice.get(n, 0) + 1
		all.append(p.hero.hero_name + (" %d" % twice[n] if twice[n] > 1 else ""))
	return all

## The x on the chosen face. What can be tapped is larger than what is drawn.
func _way_out(cell: Button, out: Callable) -> void:
	var b := Button.new()
	b.name = "Out"
	b.focus_mode = FOCUS_NONE
	b.tooltip_text = "Take out"
	b.size = Vector2(minf(26, cell.custom_minimum_size.x - 24), 30)  # never over the next face
	b.position = Vector2(cell.custom_minimum_size.x * 0.5 + 4, -2)
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: out.call_deferred())
	b.draw.connect(func() -> void:
		var m := Vector2(12, 11)
		b.draw_circle(m, 10.5, BACK, true, -1, true)
		b.draw_circle(m, 9, RED, true, -1, true)
		for d: Vector2 in [Vector2(3.6, 3.6), Vector2(3.6, -3.6)]:
			b.draw_line(m - d, m + d, INK, 2.2, true))
	cell.add_child(b)

## Everyone's face, Add and Move, always in sight.
func _faces() -> void:
	if _row.visible and _row.size.x > 40 and not _laying and not is_equal_approx(_row_high(_row.size.x), _row_tall):  # an object in hand can need a second line
		_arrange()
		return
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	if stage.people.is_empty() and _known().is_empty() and not web.here():
		return
	var names := _names()
	for i in names.size():
		_cell(names[i], pics.get(stage.people[i].key, {}).get("face:Calm"), i == stage.chosen and tab != "Add" and stage.held < 0, choose.bind(i))
		if i == stage.chosen and tab != "Add" and stage.held < 0:
			_way_out(_row.get_child(-1), take_out.bind(i))
	if stage.held >= 0:  # of the objects only the one in hand: ten more would fill the page
		_cell(_thing_names()[stage.held], Thing.picture(stage.things[stage.held].kind), true, show_tab.bind("Move"))
		_way_out(_row.get_child(-1), take_thing.bind(stage.held))
	_cell("Add", null, tab == "Add", show_tab.bind("Add"))
	_cell("Move", null, tab == "Move", show_tab.bind("Move"))

func _cell(t: String, pic: Texture2D, on: bool, do: Callable) -> void:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.tooltip_text = t
	b.custom_minimum_size = _cell_size(_row.size.x) if _row.size.x > 40 else CELL
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: do.call_deferred())
	b.draw.connect(func() -> void:
		var mid := Vector2(b.size.x * 0.5, 24 if _named else 22)
		var r := minf(19, b.size.x * 0.5 - 1)
		var ink := GOLD if on else INK
		if t in ["Add", "Move"] and pic == null:
			b.draw_circle(mid, r, GOLD if on else CARD, true, -1, true)
			var c := DARK if on else INK
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				b.draw_line(mid, mid + d * (9 if t == "Add" else 10), c, 2.5, true)
				if t == "Move":
					b.draw_colored_polygon(PackedVector2Array([mid + d * 14, mid + d * 8 + d.orthogonal() * 4.5, mid + d * 8 - d.orthogonal() * 4.5]), c)
		else:
			StageMap.draw_portrait(b, pic, mid, r, GOLD if on else CARD)
		if not _named:
			return
		var f := b.get_theme_default_font()
		var high := 12 if b.size.x >= 54 else 11
		while high > 9 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x > b.size.x - 2:  # "Barbarian" is a little wider than a face
			high -= 1
		if " " in t and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x > b.size.x - 2:  # "Polar Owlbear": the last word goes below
			var cut := t.rfind(" ")
			var small := 10
			while small > 8 and f.get_string_size(t.left(cut), HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > b.size.x - 2:  # "Red Dragon Wyrmling"
				small -= 1
			b.draw_string(f, Vector2(1, 52), t.left(cut), HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 2, small, ink)
			b.draw_string(f, Vector2(1, 62), t.substr(cut + 1), HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 2, small, ink)
		else:
			b.draw_string(f, Vector2(1, 58), t, HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 2, high, ink))
	_row.add_child(b)

func choose(i: int) -> void:
	var writing := _words != null and _words.has_focus()
	stage.chosen = i
	stage.held = -1
	stage.redraw()
	show_tab("Pose" if tab == "Add" else tab)
	if writing and _words:  # straight on with the next one's words
		_words.grab_focus()
		_words.set_caret_line(_words.get_line_count() - 1)
		_words.set_caret_column(_words.get_line(_words.get_line_count() - 1).length())

## A tap on the picture. Somebody else: the same page, now about them. The chosen one again: Pose.
func _tapped(what: String, other: bool) -> void:
	if what == "words":
		show_tab("Words")
	elif what == "thing":
		show_tab("Move")
	elif other and tab in ["Pose", "Face", "Words", "Move"]:
		choose(stage.chosen)
	else:
		show_tab("Pose")

## The heroes kept in the app's own folder, each once: Every day's file, or else another style's.
func _files() -> Array:
	var all := []
	if DirAccess.dir_exists_absolute(HEROES):
		for n in DirAccess.get_files_at(HEROES):
			if n.ends_with(".glb"):
				var k := _any_style(n.trim_suffix(".glb"), 2)
				if k != "" and not k in all:
					all.append(k)
	return all

## Everybody there is: our characters, and the ones people made.
func _known() -> Array:
	return _files() + (Mine.ours("character") + Mine.of("character")).filter(_has)

## Ours, from the app's page: "Panel Friends".
func _friends() -> Array:
	return _files().filter(_is_friend) + Mine.ours("character").filter(_has)

func _is_friend(key: String) -> bool:
	return _body(key) in Web.FRIENDS or web.faces.has(_body(key)) or Mine.is_ours(key)

## Who can be cloned: everybody made for the app.
func _clonable() -> Array:
	return _files() + Mine.ours("character").filter(Mine.paints)

## Characters made for the app that aren't on its page: somebody was given their file. They belong under "Your Models".
func _files_only() -> Array:
	return _files().filter(func(k: String) -> bool: return not _is_friend(k))

static func _base(key: String) -> String:
	return key.get_slice("@", 0)

## The hero whose body it is: "Goblin" for his clone "Goblin~2" too.
static func _body(key: String) -> String:
	return _base(key).get_slice("~", 0)

static func _glb(key: String) -> String:
	if key.begins_with("+"):
		return Mine.file(_body(key)) if Mine.has(_body(key), "character") and not "@" in key else ""
	return HEROES.path_join(_file(_body(key), _style_of(key)) + ".glb")

## The picture for its card.
static func _png(key: String) -> String:
	return Mine.png(key) if key.begins_with("+") else HEROES.path_join(key + ".png")

## The body, from its file: one of ours, or somebody's own model.
static func _read(key: String) -> Hero:
	return Mine.hero(_body(key)) if key.begins_with("+") else Hero.load_file(_glb(key))

static func _title(key: String) -> String:
	return Mine.title(key) if key.begins_with("+") and not "~" in key else Paint.clones().get(_base(key), {}).get("name", _body(key))

static func _style_of(key: String) -> int:
	return int(key.get_slice("@", 1)) if "@" in key else 2

static func _file(base: String, style: int) -> String:
	return base if style == 2 else "%s@%d" % [base, style]

static func _key(hero_name: String, style: int) -> String:
	return _file(hero_name.validate_filename().replace("@", "").replace("~", "").trim_prefix("+"), style)

static func _has(key: String) -> bool:
	return FileAccess.file_exists(_glb(key)) and FileAccess.get_size(_glb(key)) > 0 and (not "~" in key or Paint.clones().has(_base(key)))

## (An empty file is nobody: the device went off while they were being kept. They can be had again.)
## This hero's file in that style, or in another when it isn't there; "" when there is none.
static func _any_style(key: String, style := _style_of(key)) -> String:
	for s: int in [style, 2, 1, 3]:
		if _has(_file(_base(key), s)):
			return _file(_base(key), s)
	return ""

## The people of a saved panel whose files are still here, in another style if need be.
static func _still_here(people: Array) -> Array:
	for p: Dictionary in people:
		p.key = _any_style(p.key)
	return people.filter(func(p: Dictionary) -> bool: return p.key != "")

## Joking, Every day or Boss fight, for the chosen one. A cat or a wolf has one body only.
func _styles() -> void:
	if stage.hero == null or stage.hero.small or stage.hero.beast or stage.hero.guest:
		return
	var all := {}
	for s: int in STYLES:
		all[str(s)] = STYLES[s]
	var g := Slim.line(self, all, str(_style_of(_who().key)), func(s: String) -> void: set_style(int(s)))
	g.name = "Styles"
	for s: int in STYLES:
		if not _has(_file(_base(_who().key), s)):
			g.get_child(STYLES.keys().find(s)).modulate.a = 0.4  # still answers a tap: it says what is missing
	_lines.add_child(g)

## Another body, the same person: pose, face, spot, turn and words stay.
func set_style(s: int) -> void:
	var p := _who()
	if p == null or _busy:
		return
	var key := _file(_base(p.key), s)
	if key == p.key or not _has(key):
		if key != p.key:
			tell("%s's %s file isn't here yet. Bring it in with Add, Open files." % [p.hero.hero_name, STYLES[s]], 6)
		show_tab.call_deferred(tab)
		return
	remember()
	_busy = true
	var n := await _person(key, _light(stage.people.find(p)))
	if n:
		_become(p, n.hero, key)
		n.balloon.free()  # only the body was wanted
	_busy = false
	show_tab(tab)

func _become(p: Stage.Person, h: Hero, key: String) -> void:
	var all := Rect2(Vector2.ZERO, stage.size)
	var i := stage.people.find(p)
	var fitted := all.encloses(stage.hero_rect(i))
	stage.swap(p, h)
	p.key = key
	if not p.pose in h.poses():
		p.pose = h.poses()[0]
	wear(h, p.pose, p.mood)
	if fitted and not all.encloses(stage.hero_rect(i)):
		stage.everyone()  # the taller body would lose its head
	stage.redraw()

func _face_of(key: String) -> Texture2D:
	if pics.has(key):
		return pics[key]["face:Calm"]
	var file := _png(key)
	return ImageTexture.create_from_image(Image.load_from_file(file)) if FileAccess.file_exists(file) else null

func add(key: String) -> void:
	if _busy or stage.people.size() >= stage.most:
		return
	remember()
	_busy = true
	var p := await _person(key, _light(stage.people.size()))
	if p:
		_join_in(p)
	_busy = false
	_arrange()
	show_tab("Pose" if p else tab)

## Is the one with this number light? In Saver Mode everybody is, else the seventh to twelfth in a gatefold.
func _light(nr: int) -> bool:
	return Saver.on or nr >= Stage.MOST

## Reads a kept hero; null when the file is no good. many: one who is light (_light).
func _person(key: String, many := false) -> Stage.Person:
	tell("One moment...", 0)
	for i in 3:
		await get_tree().process_frame
	var h := _read(key) if _has(key) else null
	if h == null:
		tell("%s's file couldn't be read. Open it again." % _title(key), 6)
		return null
	await _ready_hero(h, key, many)
	tell("")
	return _new_person(h, key)

func _ready_hero(h: Hero, key: String, many := false) -> void:
	h.hero_name = _title(key) if "~" in key else h.hero_name
	for p in stage.people:
		if p.key == key and (many or not p.hero.light):
			h.share(p.hero)
			h.light = p.hero.light
			return
	h.soften()
	if "~" in key:
		await Paint.wear(h, Paint.clones()[_base(key)].colors, self)
	if not pics.has(key):
		await _small_pictures(h, key)
	if many:
		h.lighten()

func _new_person(h: Hero, key: String) -> Stage.Person:
	var p := Stage.Person.new()
	p.key = key
	p.hero = h
	p.pose = h.poses()[0]
	if stage.people.is_empty() and "Guard" in h.poses():
		p.pose = "Guard"
	return p

## A newcomer gets a free spot, looks a little towards the middle, and the camera takes everyone in.
func _join_in(p: Stage.Person) -> void:
	if stage.people.size() == 1 and stage.people[0].spot == Vector2.ZERO and stage.people[0].turn == 0.0 and p.hero.small == stage.people[0].hero.small:
		stage.stand(stage.people[0], Vector2(-0.42, 0), 14)
	var free := [Vector2(0, 0), Vector2(0.45, 0), Vector2(-0.42, 0), Vector2(0, -0.6), Vector2(0.85, -0.45), Vector2(-0.85, -0.45)]
	if p.hero.small:  # a cat sits in front of the others
		free = [Vector2(0.2, 0.42), Vector2(-0.2, 0.42), Vector2(0.55, 0.42), Vector2(-0.55, 0.42), Vector2(0, 0.42), Vector2(0.85, 0.3)]
	var turned := func(s: Vector2) -> float: return -clampf(s.x * 32, -40, 40)
	p.spot = stage.free_spot(p, free, turned)
	p.turn = turned.call(p.spot)
	stage.bring(p)
	wear(p.hero, p.pose, p.mood)
	stage.chosen = stage.people.size() - 1
	if stage.people.size() > 1 or p.hero.small:
		stage.everyone()
	elif stage.hero_rect().intersection(Rect2(Vector2.ZERO, stage.size)).get_area() < stage.hero_rect().get_area() * 0.6:
		stage.everyone()  # the camera was left looking elsewhere
	if stage.people.size() == 2:
		_over_head(stage.people[0])  # it was placed for one hero alone
	stage.redraw()

func turn(by: float) -> void:
	remember()
	if stage.held >= 0:
		var t := stage.things[stage.held]
		stage.push(t, t.spot, t.turn + by)
	elif _who().on:
		stage.walk(_who(), _who().spot, _who().turn + by)
	else:
		stage.stand(_who(), _who().spot, _who().turn + by)
	_map.again()

## The next size of the object in hand; its own when there is none. A chair stays big enough to sit on.
func _other_size(by: int) -> float:
	var t := stage.things[stage.held]
	var all: Array = Thing.SIZES.filter(func(s: float) -> bool: return s >= 0.8 or not t.kind in Thing.SEATS)
	return all[clampi(all.find(t.size) + by, 0, all.size() - 1)]

func resize(by: int) -> void:
	if stage.held < 0:
		return
	remember()
	var t := stage.things[stage.held]
	t.size = _other_size(by)
	stage.push(t, t.spot, t.turn)
	_map.again()
	_map.changed.emit()

func take_out(i := stage.chosen) -> void:
	if i >= stage.people.size() or _busy:
		return
	remember()
	var gone := _names()[i]
	var still := _who()
	stage.take_out(stage.people[i])
	stage.chosen = maxi(0, stage.people.find(still)) if still in stage.people else stage.chosen
	stage.redraw()
	_arrange()
	show_tab(tab)
	tell("%s is out. Undo brings them back." % gone)

## An empty scene, in the same place.
func start_over() -> void:
	if stage.people.is_empty() and stage.things.is_empty() or _busy:
		return
	remember()
	stage.put([])
	for p: Stage.Person in stage.people.duplicate():
		stage.take_out(p)
	stage.look(Stage.front())
	_arrange()
	show_tab("Add")
	tell("The scene is empty. Undo brings everything back.")

## A balloon goes over its speaker's own head, clear of the others.
func _over_head(p := _who()) -> void:
	var k := 0.7 if stage.gate else 1.0  # how much of the picture's width a balloon takes
	var x := clampf(stage.cam.unproject_position(p.hero.mouth_place()).x / stage.vp.size.x, 0.24 * k, 1 - 0.24 * k)
	var ys := [0.12, 0.27, 0.42] if not stage.gate else [0.12, 0.32, 0.52]  # its letters are larger
	if p.hero.small:  # near a cat's own head, else its tail runs over everybody
		ys.push_front(clampf(stage.cam.unproject_position(p.hero.mouth_place()).y / stage.vp.size.y - 0.2, 0.12, 0.8))
	for y: float in ys:
		p.balloon.place = Vector2(x, y)
		if stage.people.all(func(o: Stage.Person) -> bool: return o == p or o.balloon.text == "" or absf(o.balloon.place.x - x) > 0.42 * k or absf(o.balloon.place.y - y) > (0.18 if stage.gate else 0.13)):
			return

# ---- what can be changed, and undone

func state() -> Dictionary:
	var s := {street = stage.place, light = stage.lit, view = stage.view.duplicate(), people = stage.people.map(func(p: Stage.Person) -> Dictionary:
		return {key = p.key, pose = p.pose, mood = p.mood, spot = p.spot, turn = p.turn, text = p.balloon.text, place = p.balloon.place}.merged({lift = p.lift} if p.lift else {}))}
	if stage.things:
		s.things = stage.things.map(func(t: Thing) -> Dictionary: return t.state())
	if stage.room:  # from a game night (tale.gd)
		s.room = stage.room
	if stage.gate:
		s.gate = true
	return s

func remember() -> void:
	var s := state()
	if _back.is_empty() or _back.back() != s:
		_back.append(s)
		if _back.size() > 100:
			_back.pop_front()
	can_undo()

## Android closes an app at any moment, and its Back button does too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android's Back: shuts the question, or else the app
		if Time.get_ticks_msec() - _went_back < 400 or Engine.get_process_frames() - _back_frame < 4:
			return  # Godot tells of one press twice, some 10 ms apart (seen on the emulator): the second would shut the app
		if is_instance_valid(_menu):
			_menu.leave()
		elif is_instance_valid(_import):
			_import.leave()
		elif is_instance_valid(_clone):
			_clone.leave()
		elif is_instance_valid(_tale):
			_tale.key_back()
		elif Time.get_ticks_msec() - _clone_shut < 600:
			pass  # the same press shut Clone, the game night or the import already, as a key: Android sends both
		elif making == "Panel" and _goes_to:
			leave_frame()
		else:
			keep()
			get_tree().quit()
		_went_back = Time.get_ticks_msec()
		_back_frame = Engine.get_process_frames()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		keep()
	if what == NOTIFICATION_APPLICATION_RESUMED and _awake and not web.here():  # perhaps the internet was just switched on
		web.look()
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_left = Time.get_unix_time_from_system()
	elif what == NOTIFICATION_APPLICATION_RESUMED and _left > 0 and absf(Time.get_unix_time_from_system() - _left) > 60:  # not after a look in the files
		_left = 0.0
		if _awake and not (is_instance_valid(_import) or is_instance_valid(_clone) or is_instance_valid(_tale)):
			Update.look(self, true)

func keep() -> void:
	pages.keep()
	if not _awake or _busy or _known().is_empty():
		return
	var f := FileAccess.open(KEPT, FileAccess.WRITE)
	if f:
		var s: Dictionary = _aside.state.duplicate() if _aside else state()
		if _goes_to and making == "Panel":
			s.goes_to = _goes_to
		f.store_var(s)

func _kept() -> Dictionary:
	var f := FileAccess.open(KEPT, FileAccess.READ)
	var s: Variant = f.get_var() if f else null
	if not s is Dictionary or not s.has("view"):
		return {}
	if not Stage.PLACES.has(s.get("street", "")) and not Mine.has(str(s.get("street", "")), "place") and not (s.get("street", "") == Stage.ROOM and s.get("room", {})):
		s.street = "Archway"  # kept by an app that had only that one
	if not s.has("light"):
		s.light = Stage.AS_MADE  # kept by an app without lights
	if not s.has("people"):  # kept by an app that had only one hero
		if not s.has_all(["pose", "mood", "text", "place"]) or _known().is_empty():
			return {}
		s = {street = s.street, light = s.light, view = s.view, people = [{key = _known()[0], pose = s.pose, mood = s.mood, spot = Vector2.ZERO, turn = 0.0, text = s.text, place = s.place}]}
	if s.people.is_empty():
		return s  # left empty on purpose
	s.people = _still_here(s.people)
	return s if not s.people.is_empty() else {}

## A small picture of the panel, a moment after it changed: the next start shows it before anybody is read. Not while Android puts the app aside, when there may be nothing to draw with.
func _keep_look() -> void:
	if stage.people.is_empty() and stage.things.is_empty():
		_look = null
		DirAccess.remove_absolute(Again.LOOK)
		return
	var img := stage.vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var k := minf(1.0, 720.0 / img.get_width())
	img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	_look = img
	img.save_webp(Again.LOOK, true, 0.85)

## The app opens. With a panel from last time it asks first.
func _begin_with(was: Dictionary) -> void:
	var new := {}
	if Again.wanted(was):
		var card := Again.new(self, was)
		_import = card  # Back is its own, and a newer version waits
		add_child(card)
		card.ask()
		new = await card.answered
	if new.is_empty():
		await _come_back()
		return
	_open.visible = false
	await _wear_state({street = new.street, light = Stage.AS_MADE, view = Stage.front(), people = [], gate = new.gate})
	was.erase("goes_to")
	_back.assign([was])
	can_undo()
	_arrange()
	show_tab("Add")
	tell("A new panel! Undo brings your last one back.", 5)

## The app opens: the panel as it was left, or else the first hero there is.
func _come_back() -> void:
	if _known().is_empty():
		return
	var s := _kept()
	_open.visible = false
	if s.is_empty():
		await add(_known()[0])
	else:
		await _wear_state(s)
		if s.get("goes_to", {}) and not Comic.read_page(s.goes_to.page).is_empty():
			_goes_to = s.goes_to  # it was shut in the middle of changing a frame
	_back.clear()
	_undo.disabled = true
	_arrange()
	show_tab(tab)  # Pose, unless somebody was quicker than the files

func undo() -> void:
	if _busy:
		return
	if making == "Page":
		pages.undo()
		can_undo()
		show_tab(tab)
		return
	var now := state()
	while not _back.is_empty() and _back.back() == now:
		_back.pop_back()
	if not _back.is_empty():
		await _wear_state(_back.pop_back())
		_arrange()  # the row may be higher or lower now
		show_tab(tab)
	_undo.disabled = _back.is_empty()

func _wear_state(s: Dictionary) -> void:
	if stage.people.map(func(p: Stage.Person) -> String: return p.key) != s.people.map(func(p: Dictionary) -> String: return p.key):
		await _cast(s.people.map(func(p: Dictionary) -> String: return p.key))
	var wide := stage.gate
	stage.go_as(s)
	if stage.gate != wide:
		_arrange()
	await _sharpen()
	if stage.lit != s.get("light", Stage.AS_MADE):  # a panel from before there were lights
		stage.relight(s.get("light", Stage.AS_MADE))
	for i in mini(stage.people.size(), s.people.size()):  # the camera looks as high as somebody is
		stage.people[i].lift = clampf(float(s.people[i].get("lift", 0.0)), -Stage.HIGHEST, Stage.HIGHEST)
	stage.look(s.view)
	for i in mini(stage.people.size(), s.people.size()):
		var p := stage.people[i]
		var w: Dictionary = s.people[i]
		p.pose = w.pose if w.pose in p.hero.poses() else p.hero.poses()[0]
		p.mood = w.mood if _moods(p.hero).has(w.mood) else ""
		p.balloon.say(w.text, w.place)
		stage.stand(p, w.spot, w.turn)
		if p.pose == "Chair" and p.on == null:  # the chair, or the place with the throne, isn't here any more
			_no_chair(p)
		wear(p.hero, p.pose, p.mood)
	stage.redraw()

## In a normal panel, where one looks closer, nobody stays light, unless it is Saver Mode. six: nor do the first six of a gatefold.
func _sharpen(six := false) -> void:
	if Saver.on:
		return
	var before := _busy
	_busy = true
	for p: Stage.Person in stage.people.duplicate():
		if p.hero.light and (not stage.gate or six and not _light(stage.people.find(p))):
			var n := await _person(p.key)
			if n:
				stage.swap(p, n.hero)
				wear(p.hero, p.pose, p.mood)
				n.balloon.free()
	_busy = before

## Saver Mode was switched on: whoever is here becomes light, the second goblin with the first one's shapes and pictures.
func _thin() -> void:
	tell("One moment...", 0)
	var done := {}
	for p: Stage.Person in stage.people.duplicate():
		await get_tree().process_frame
		if p.hero.light:
			continue
		if done.has(p.key):
			p.hero.share(done[p.key])
			p.hero.light = done[p.key].light
		else:
			p.hero.lighten()
			done[p.key] = p.hero

## Exactly these people, in this order; whoever is there already stays.
func _cast(keys: Array) -> void:
	_busy = true
	var here := stage.people.duplicate()
	var now: Array[Stage.Person] = []
	for nr in keys.size():
		var k: String = keys[nr]
		var at := -1
		for i in here.size():
			if here[i].key == k:
				at = i
				break
		if at >= 0:
			now.append(here.pop_at(at))
		else:
			var p := await _person(k, _light(nr))
			if p:
				stage.bring(p)
				now.append(p)
	for p: Stage.Person in here:
		stage.take_out(p)
	stage.people = now
	stage.chosen = clampi(stage.chosen, 0, maxi(0, now.size() - 1))
	_busy = false
	_arrange()

## A gatefold is as wide as two panels and holds twelve; a normal scene holds six. Nobody is thrown out: going back waits until there are six.
func set_gate(wide: bool) -> void:
	var over := stage.people.size() - Stage.MOST
	if wide == stage.gate or _busy:
		pass
	elif not wide and over > 0:
		tell("%d are here, and a normal panel holds six. Take %s out first." % [stage.people.size(), "one" if over == 1 else str(over)], 5)
	else:
		remember()
		stage.gate = wide
		_arrange()  # first: a free spot is one that this picture shows
		stage.open_up(wide)
		await _sharpen()
		stage.everyone()
		_faces()
		tell("A gatefold: as wide as two panels, with room for twelve." if wide else "A normal panel again, for six.")
	show_tab.call_deferred(tab)

func set_place(p: String) -> void:
	remember()
	_go(p)
	show_tab.call_deferred(tab)

## To another place. Who sat on a throne of the one before gets up.
func _go(to: String) -> void:
	var sat := stage.people.filter(func(p: Stage.Person) -> bool: return p.on != null and p.on.own)
	stage.go(to)
	stage.settle()
	for p: Stage.Person in sat:
		if p.on == null:
			_no_chair(p)
			stage.stand(p, stage.clear(Vector2(p.spot.x, -0.4), Stage.BODY + p.hero.wide, [p]), p.turn)

## Down onto the ground.
func _no_chair(p: Stage.Person) -> void:
	p.pose = "Sit" if "Sit" in p.hero.poses() else p.hero.poses()[0]
	wear(p.hero, p.pose, p.mood)

func set_light(l: String) -> void:
	remember()
	stage.relight(l)
	show_tab.call_deferred(tab)

func set_pose(p: String) -> void:
	var all := Rect2(Vector2.ZERO, stage.size)
	var fitted := stage.hero != null and all.encloses(stage.hero_rect())
	var many := stage.things.size()
	remember()
	var flew := stage.hero != null and stage.hero.aloft() > 0.05
	if stage.hero:
		if not stage.take_pose(_who(), p):
			tell("There's no room for a chair: %d objects are here already. Take one out first." % many, 5)
			return
	mood = ""  # a pose brings its own face
	_dress()
	if _who() and _who().lift and flew != (stage.hero.aloft() > 0.05):  # and its own height, from the air to the ground or up again
		_who().lift = 0.0
		stage.stand(_who(), stage.clear(_who().spot, Stage.BODY + stage.hero.wide, [_who()]), _who().turn)
	if (fitted or p == "Sleep") and not all.encloses(stage.hero_rect()):
		stage.everyone()  # somebody who lies down needs more room
		stage.slide_to(stage.chosen)
	if stage.things.size() > many:
		_arrange()
		tell("A chair came along. On Move it goes where %s goes." % stage.hero.hero_name)
	show_tab.call_deferred(tab)

func set_face(f: String) -> void:
	remember()
	mood = f
	_dress()
	show_tab.call_deferred(tab)

func set_view(v: String) -> void:
	remember()
	if v == "Everyone":
		stage.everyone()
	else:
		stage.look(view_to(v))
	_mark_view()

func view_to(v: String) -> Dictionary:
	var a: Array = VIEWS[v]
	var at: Vector2 = _who().spot if _who() else Vector2.ZERO  # the chosen one in the middle
	var k := _who().hero.height / 1.08 if _who() else 1.0
	var near := 0.42 if _who() and _who().hero.small else 1.0
	return {side = a[0], up = a[1], far = a[2] * near, at = Vector3(at.x + a[3] * near, a[4] * k + (0.08 if near < 1 else 0.0) + (_who().lift if _who() else 0.0), at.y)}

func _dress() -> void:
	if stage.hero:
		wear(stage.hero, pose, mood)
		stage.redraw()

static func _moods(h: Hero) -> Dictionary:
	return FACES if h.moods.is_empty() else h.moods

static func wear(h: Hero, p: String, m: String) -> void:
	h.pose(p)
	if m != "":
		var f: Array = _moods(h)[m]
		h.face("eyes", f[0]); h.face("brow", f[1]); h.face("mouth", f[2])

# ---- files

func pick_hero() -> void:
	_ask_for("Open hero files", PackedStringArray(["*.glb;Hero files"]), DisplayServer.FILE_DIALOG_MODE_OPEN_FILES, func(paths: PackedStringArray) -> void:
		if paths.size() == 1 and not _is_older(paths[0]):
			open_hero(paths[0])
		elif _begin():
			_import.these(Array(paths)))

## Somebody's own model: the page an AI chat made, or any .glb there is, in a zip too.
func pick_model() -> void:
	_ask_for("Choose a page or a 3D model", PackedStringArray(["*.glb,*.zip,*.html,*.htm;Pages and 3D models"]), DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, func(paths: PackedStringArray) -> void: open_hero(paths[0]))

## The page an AI chat made, copied there: no file at all.
func paste() -> void:
	if _busy:
		return
	var t := DisplayServer.clipboard_get()
	if not Page.is_text(t):
		tell("There is no model to paste yet. Tap Copy for Panel Maker under your model in the AI chat, then come back here.", 7)
		return
	var f := FileAccess.open(Page.PASTED, FileAccess.WRITE)
	if f:
		f.store_string(t)
		f.close()
	await greet(Page.PASTED)
	if OS.has_feature("android"):  # elsewhere the browser still reads it
		DirAccess.remove_absolute(Page.PASTED)

## The page for a model that comes in, once it can be read.
func greet(path: String) -> void:
	if _busy or is_instance_valid(_clone):
		return
	_busy = true
	tell("Looking at the model...", 0)
	for i in 3:
		await get_tree().process_frame
	if Pack.is_one(path):
		_pack = Pack.new()
		var wrong := _pack.take(path)
		_busy = false
		tell(wrong, 7)
		if wrong:
			_pack = null
		else:
			_brought = []
			_ours = []
			_wrong = []
			await next_model()
		return
	var page := {}
	if Page.is_one(path):
		tell("Making the model...", 0)
		var maker := Page.new()  # kept here while it works
		page = await maker.model(path, get_tree())
		if page.has("say"):
			DisplayServer.clipboard_set(page.say)
	var bytes: PackedByteArray = page.bytes if page.has("bytes") else FileAccess.get_file_as_bytes(path) if page.is_empty() else PackedByteArray()  # a copy of ours: on Android the file may be anywhere
	var f := FileAccess.open(Hello.PART, FileAccess.WRITE)
	var whole := f != null and not bytes.is_empty() and f.store_buffer(bytes)
	if f:
		f.close()
	var got := Guest.read(Hello.PART) if whole else {wrong = page.get("wrong", "That file couldn't be opened.")}
	_busy = false
	tell("")
	if got.has("wrong"):
		DirAccess.remove_absolute(Hello.PART)
		tell(got.wrong, 9 if page.has("say") else 7)
		return
	if got.name == "":
		got.name = Pack.named(path)
	_open_page(Hello.new(self, got))

# Several models in one zip come one after another; what is kept waits on the shelf instead of crowding the scene.
var _pack: Pack
var _brought := []  ## the names of those that are kept
var _ours := []  ## Panel Friends that were in it
var _wrong := []  ## what was the matter with the others

## The next one of the zip. all: they are kept as they come, nobody is asked.
func next_model(all := false) -> void:
	while _pack and not _pack.files.is_empty():
		_busy = true
		tell("Bringing in %d of %d..." % [_pack.nr + 1, _pack.many] if all else "Looking at the model...", 0)
		for i in 3:
			await get_tree().process_frame
		var n: Variant = _pack.next(Hello.PART)
		if n != null and not Import._who(Hello.PART).is_empty():  # one of ours, from our own page
			if not _is_older(Hello.PART) and await take_in(Hello.PART):
				var who: String = Import._who(Hello.PART).name
				if not who in _ours:
					_ours.append(who)
			_busy = false
			continue
		var got := Guest.read(Hello.PART) if n != null else {wrong = "That zip is broken."}
		_busy = false
		if got.has("wrong"):
			_wrong.append(got.wrong)
			continue
		if got.name == "":
			got.name = n
		if not all:
			tell("")
		if _pack.many == 1:  # like any other file
			_pack.done()
			_pack = null
		var page := Hello.new(self, got, "", _pack)
		_open_page(page)
		if all:
			page.keep(true)
		return
	models_over()

## One of several is kept: its small pictures, then the next.
func welcomed_one(key: String, all := false) -> void:
	_brought.append(Mine.title(key))
	pics.erase(key)
	if Mine.has(key, "character"):
		await _pictures_of(key)
	await next_model(all)

## The last one of a zip, or enough of it.
func models_over(why := "") -> void:
	if _pack == null:
		return
	_pack.done()
	_pack = null
	if FileAccess.file_exists(Hello.PART):
		DirAccess.remove_absolute(Hello.PART)
	var many := _brought.size()
	if why == "" and many:
		why = "%s is with Your Models now. Tap to bring it in." % _brought[0] if many == 1 else "%d models are with Your Models now. Tap one to bring it in." % many
		if _wrong:
			why += " %d couldn't be read." % _wrong.size()
	elif why == "" and _ours:
		why = "%s: ready. Tap to bring them in." % ", ".join(_ours)
	elif why == "" and _wrong:
		why = _wrong[0]
	tell(why, 6)
	_adding = "Characters" if _ours and many == 0 else "Yours"
	stage.redraw()
	_arrange()
	show_tab.call_deferred("Add")

func _pictures_of(key: String) -> void:
	_busy = true
	var h := _read(key)
	if h:
		h.soften()
		await _small_pictures(h, key)
		h.free()
	_busy = false

func change_model(key: String) -> void:
	if _busy or is_instance_valid(_clone):
		return
	var got := Guest.read(Mine.file(key))
	if got.has("wrong"):
		tell(got.wrong, 6)
		return
	_open_page(Hello.new(self, got, key))

func how_to() -> void:
	if not _busy and not is_instance_valid(_clone):
		_open_page(How.new(self))

func _open_page(page: Control) -> void:
	_clone = page
	_clone.tree_exiting.connect(func() -> void: _clone_shut = Time.get_ticks_msec())
	add_child(_clone)

## It is kept: a new one comes into the scene, a changed one is changed wherever it stands.
func welcomed(key: String, new: bool) -> void:
	var kind: String = Mine.all()[key].kind
	_adding = "Yours"
	pics.erase(key)
	if new:
		_open.visible = false
		if kind == "place":
			set_place(key)
		elif kind == "thing" and stage.things.size() < Stage.MOST_THINGS:
			add_thing(key)
			return
		elif kind == "character" and stage.people.size() < stage.most:
			await add(key)
			return
		elif kind == "character":
			await _pictures_of(key)
		tell("%s is with Your Models." % Mine.title(key) if kind != "place" else "Welcome to %s!" % Mine.title(key), 5)
	else:
		await _made_new(key)
	stage.redraw()
	_arrange()
	show_tab.call_deferred("Add")

## Another file for the same model: it changes wherever it stands.
func _made_new(key: String) -> void:
	var kind: String = Mine.all()[key].kind
	if kind == "character":
		_busy = true
		var here := stage.people.filter(func(p: Stage.Person) -> bool: return p.key == key)
		var first := _read(key)
		if first:
			first.soften()
			await _small_pictures(first, key)
			for p: Stage.Person in here:
				var n := first if p == here[0] else _read(key)
				if p != here[0]:
					n.share(first)
					n.light = first.light
				elif _light(stage.people.find(p)):
					n.lighten()
				stage.swap(p, n)
				wear(n, p.pose, p.mood)
			if here.is_empty():
				first.free()
		await _renew_clones(key)
		_busy = false
	else:
		Thing.forget(key)
		if kind == "place" and stage.place == key:
			stage.go(key)
		stage.put(stage.things.map(func(t: Thing) -> Dictionary: return t.state()))

## One of ours from the app's page is on the shelf; a newer one takes the place of the old.
func take_ours(p: Dictionary, glb: PackedByteArray) -> bool:
	var had := Mine.has(Mine.key_of_ours(p.name))
	var key := Mine.take(p, glb)
	if had and key != "":
		pics.erase(key)
		await _made_new(key)
		stage.redraw()
	return key != ""

## Somebody's own model is deleted: it leaves the scene too.
func sent_away(key: String, gone: String) -> void:
	for p: Stage.Person in stage.people.filter(func(q: Stage.Person) -> bool: return q.key == key):
		stage.take_out(p)
	var was := stage.place
	Mine.remove(key)
	pics.erase(key)
	stage.put(stage.things.map(func(t: Thing) -> Dictionary: return t.state()))
	if was == key:
		stage.go("Archway")
	stage.redraw()
	_adding = "Yours"
	_arrange()
	show_tab.call_deferred("Add")
	tell("%s is gone." % gone)

## A file of somebody who is here in a newer one: that is asked about first.
func _is_older(path: String) -> bool:
	var who := Import._who(path)
	return not who.is_empty() and _has(_key(who.name, who.style)) and Import.older(path, HEROES.path_join(_key(who.name, who.style) + ".glb"))

func pick_folder() -> void:
	_ask_for("Choose the folder with your heroes", PackedStringArray(), DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, func(paths: PackedStringArray) -> void: scan(paths[0]))

func scan(folder: String) -> void:
	if _begin():
		_import.scan(folder)

func _begin() -> bool:
	if _busy or is_instance_valid(_import):
		return false
	_import = Import.new(self)
	_friends_were = _friends()
	_import.tree_exiting.connect(func() -> void: _clone_shut = Time.get_ticks_msec())
	add_child(_import)
	return true

func ask_file(title: String, filters: PackedStringArray, do: Callable) -> void:
	_ask_for(title, filters, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, func(paths: PackedStringArray) -> void: do.call(paths[0]))

func _ask_for(title: String, filters: PackedStringArray, mode: DisplayServer.FileDialogMode, do: Callable) -> void:
	if OS.has_feature("android"):
		DisplayServer.file_dialog_show(title, "", "", false, mode, PackedStringArray() if filters and "*.glb" in filters[0] else filters,
			func(ok: bool, paths: PackedStringArray, _f: int) -> void:
				if ok and not paths.is_empty():
					do.call_deferred(paths))
		return
	var d := FileDialog.new()
	d.file_mode = mode as int as FileDialog.FileMode  # the same numbers
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.filters = filters
	d.file_selected.connect(func(p: String) -> void: do.call(PackedStringArray([p])))
	d.files_selected.connect(do)
	d.dir_selected.connect(func(p: String) -> void: do.call(PackedStringArray([p])))
	add_child(d)
	d.popup_centered_ratio(0.8)

## Reads a hero and keeps a copy in the app's own folder, so the file is asked for only once.
func open_hero(path: String) -> void:
	if _busy:
		return
	if Import._who(path).is_empty():  # not one of ours: somebody's own model
		await greet(path)
		return
	_busy = true
	_open.visible = false
	tell("Opening the hero...", 0)
	for i in 3:
		await get_tree().process_frame
	var h := _copy_in(path)
	if h == null:
		_busy = false
		_arrange()
		tell("That file isn't a hero. Pick a .glb made for Panel Maker.", 6)
		return
	var key := _key(h.hero_name, h.style)
	h.soften()
	await _small_pictures(h, key)
	tell("")
	await _renew_clones(key)
	var same := stage.people.filter(func(p: Stage.Person) -> bool: return p.key == key)
	if not same.is_empty():  # a newer file of somebody who is here
		_renew(same, h, key)
		stage.chosen = stage.people.find(same[0])
	elif stage.people.any(func(p: Stage.Person) -> bool: return _base(p.key) == _base(key)):  # another style of somebody who is here
		remember()
		var them := stage.people.filter(func(p: Stage.Person) -> bool: return _base(p.key) == _base(key))
		var p: Stage.Person = _who() if _who() in them else them[0]
		stage.chosen = stage.people.find(p)
		if _light(stage.chosen):
			h.lighten()
		_become(p, h, key)
		tell("%s can be %s now. Switch above the poses." % [h.hero_name, STYLES[h.style]], 5)
	elif stage.people.size() < stage.most:
		var first := stage.people.is_empty()
		first = first and _back.is_empty()
		if not first:
			remember()
		if _light(stage.people.size()):
			h.lighten()
		_join_in(_new_person(h, key))
		if first:
			_back.clear()
			_undo.disabled = true
	else:
		h.free()
		tell(("%s is ready, but the panel is full. Open the gatefold on Add, or take someone out." if not stage.gate else "%s is ready, but the gatefold is full. Take someone out first.") % _base(key), 6)
	_busy = false
	stage.redraw()
	_arrange()
	show_tab("Pose")

## The file's copy in the app's own folder, read: null when it isn't a hero, or doesn't fit any more. What was there before stays then.
func _copy_in(path: String) -> Hero:
	DirAccess.make_dir_recursive_absolute(HEROES)
	var file := HEROES.path_join("coming.part")
	var bytes := FileAccess.get_file_as_bytes(path)
	var out := FileAccess.open(file, FileAccess.WRITE)
	var whole := out != null and not bytes.is_empty() and out.store_buffer(bytes)
	if out:
		out.close()
	var h := Hero.load_file(file) if whole else null
	if h == null:
		DirAccess.remove_absolute(file)
		return null
	var key := _key(h.hero_name, h.style)
	if DirAccess.rename_absolute(file, HEROES.path_join(key + ".glb")) != OK:
		DirAccess.remove_absolute(file)
		h.free()
		return null
	pics.erase(key)
	return h

func _renew(people: Array, h: Hero, key: String) -> void:
	if _light(stage.people.find(people[0])):
		h.lighten()
	for p: Stage.Person in people:
		var n: Hero = h
		if p != people[0]:
			n = Hero.load_file(HEROES.path_join(key + ".glb"))
			n.share(h)
			n.light = h.light
		stage.swap(p, n)
		if not p.pose in n.poses():
			p.pose = n.poses()[0]
		wear(n, p.pose, p.mood)

## One file of an import: kept, and whoever is in the scene from an older one becomes the new one. Nobody else comes in.
func take_in(path: String) -> bool:
	var h := _copy_in(path)
	if h == null:
		return false
	var key := _key(h.hero_name, h.style)
	var here := stage.people.filter(func(p: Stage.Person) -> bool: return p.key == key)
	h.soften()
	await _small_pictures(h, key, here.is_empty())
	if here.is_empty():
		h.free()
	else:
		_renew(here, h, key)
	await _renew_clones(key)
	return true

## A newer file, or new colours: whoever is a clone of it is made again. `only`: one clone.
func _renew_clones(file: String, only := "") -> void:
	for k: String in Paint.clones_of(_body(file)):
		if only != "" and k != only:
			continue
		for s: int in STYLES:
			if only == "" and s != _style_of(file):
				continue
			var key := _file(k, s)
			pics.erase(key)
			if only == "":  # a changed clone has its new picture already
				DirAccess.remove_absolute(_png(key))
			var here := stage.people.filter(func(p: Stage.Person) -> bool: return p.key == key)
			var first: Hero = null
			for p: Stage.Person in here:
				var h := _read(key)
				if h == null:
					break
				if first:
					h.hero_name = first.hero_name
					h.share(first)
					h.light = first.light
				else:
					h.soften()
					h.hero_name = _title(key)
					await Paint.wear(h, Paint.clones()[k].colors, self)
					await _small_pictures(h, key)
					if _light(stage.people.find(p)):
						h.lighten()
					first = h
				stage.swap(p, h)
				if not p.pose in h.poses():
					p.pose = h.poses()[0]
				wear(h, p.pose, p.mood)

var _friends_were := []
var _removing := false  ## the pages Place and Add show what came from the app's page, to be removed
var _doomed := ""  ## tapped once

func imported(said: String) -> void:
	if _friends() != _friends_were:  # shows them
		_adding = "Characters"
	elif _adding == "Characters" and _files_only():
		_adding = "Yours"
	stage.redraw()
	_arrange()
	show_tab("Add")
	tell(said, 6)

## The hero himself in every pose and face, small, to pick from; or only the face for the page Add, the rest when he comes in.
func _small_pictures(h: Hero, key: String, only_face := false) -> void:
	stage.stop_trying()
	var v := SubViewport.new()
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.size = Vector2i(256, 256)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	Stage.light(v, Color("efe3cf"))
	var c := Camera3D.new()
	c.fov = 28
	v.add_child(c)
	v.add_child(h)
	OS.low_processor_usage_mode = false  # else no frame is drawn while nothing on the page changes, and the wait never ends
	var mine := {}
	var k := h.height / 1.08  # the first hero's height, which these pictures were framed for
	var chair := Thing.new("chair")
	v.add_child(chair.node)
	for p in PackedStringArray() if only_face else h.poses():
		wear(h, p, "")
		chair.node.visible = p == "Chair"
		c.look_at_from_position(Vector3(0.95, 0.85, 2.9) * k, Vector3(0, 0.62, 0) * k)
		if h.beast:  # more from the side: it is long
			var up := Vector3(0, h.aloft(), 0)
			c.look_at_from_position(Vector3(1.95, 1.05, 2.3) * k * (1.0 + h.wide * 1.2) + up, Vector3(0, 0.5, 0) * k + up)
		elif h.aloft() > 0.05:  # a jump, from the side
			var up := Vector3(0, h.aloft(), 0)
			c.look_at_from_position(Vector3(2.45, 0.85, 1.85) * k + up, Vector3(0, 0.52, 0) * k + up)
		if p == "Sleep" and not (h.beast and h.wide > 0.1):  # from the side, a little from above; a chest as it always stands
			c.look_at_from_position(Vector3(2.4, 1.5, 1.3) * k, Vector3(0, 0.13, 0))
		mine["pose:" + p] = await _shot(v)
	chair.node.visible = false
	for f: String in ["Calm"] if only_face else _moods(h).keys():
		wear(h, h.poses()[0], f)
		c.look_at_from_position(Vector3(0.2, 0.82, 1.75) * k if h.small else Vector3(0.16, 0.95, 1.25) * k, Vector3(0, 0.69 if h.small else 0.88, 0) * k)
		if h.beast:
			h.before_face(c)
		mine["face:" + f] = await _shot(v)
	if not only_face:
		pics[key] = mine
	(mine["face:Calm"] as ImageTexture).get_image().save_png(_png(key))  # for the page Add, before the file is read
	OS.low_processor_usage_mode = true
	v.remove_child(h)
	v.queue_free()

func _shot(v: SubViewport) -> Texture2D:
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return ImageTexture.create_from_image(v.get_texture().get_image())

func save() -> void:
	if _busy:
		return
	if making == "Panel" and stage.hero == null and _known().is_empty():
		return
	_busy = true
	var paging := making == "Page"
	tell("Saving...", 0)
	var img := await pages.view.picture() if paging else await stage.picture()
	var id := ""
	if not paging:
		var about := _for_page()
		about.state = state()
		id = Comic.keep_panel(await stage.wide_picture(), img, about)
	_busy = false
	var file := ("page-%s.png" if paging else "panel-%s.png") % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "-")
	var going := not paging and not _goes_to.is_empty()  # into its frame, not among the phone's pictures as well
	last_saved = "" if going else _to_gallery(img, file) if OS.has_feature("android") else _to_pictures(img, file)
	if (last_saved == "" and not going) or (id == "" and not paging):
		tell("The picture couldn't be saved. Is there room left?", 5)
	elif going:
		tell("It's on the page." if _to_its_page(id) else "Its page isn't here any more. The picture waits under Page, Pictures.", 4)
	else:
		tell("Saved in Pictures, folder Panel Maker." + ("" if paging else " It's ready for a page too."), 5)

## A panel opened from a page goes back into its frame, as a new one: the old one stays among the pictures.
func _to_its_page(id: String) -> bool:
	var to := _goes_to
	if not _back_to_page():
		return false
	var i := mini(to.frame, pages.view.count() - 1)
	var f := Comic.frame(pages.view.page, i)
	var talk := func(p: String) -> Array: return Comic.about(p).get("words", []).map(func(w: Dictionary) -> String: return w.text)
	pages.put(id, i, {move = f.move, zoom = f.zoom, words = f.words if talk.call(f.pic) == talk.call(id) else {}})  # it lies as it lay
	return true

## From a frame's scene to its page, on the tab it was on. The panel that was here before waits for Panel.
func _back_to_page() -> bool:
	var to := _goes_to
	_goes_to = {}
	_asked = {}
	_aside = to.mine
	_look = _aside.get("look")
	if _look:  # it is this panel that is kept again
		_look.save_webp(Again.LOOK, true, 0.85)
	pages.keep()
	var p := Comic.read_page(to.page)
	if not p.is_empty() and pages.view.page.get("id", "") != p.id:
		pages.back.clear()
		pages.view.page = p
	make("Page")
	if p.is_empty():
		return false
	pages.view.chosen = mini(to.frame, pages.view.count() - 1)
	show_tab(to.tab)
	return true

## Back, change nothing. With something changed it takes a second tap.
func leave_frame() -> void:
	if _busy or _goes_to.is_empty():
		return
	var s := state()
	if s != _goes_to.first and s != _asked:
		_asked = s
		tell("This isn't on the page yet. Tap Back again to leave it out.", 5)
		return
	tell("")
	_back_to_page()

## For its page the scene keeps the width it was made with (a phone's is square, a tablet's isn't): else it comes back smaller or larger. Wider only when somebody walked out of that.
func _for_page() -> Dictionary:
	var a := stage.for_page()
	if _goes_to and _goes_to.first.get("gate", false) == stage.gate:
		a.shape = maxf(_goes_to.was, minf(a.shape, 2 * maxf(absf(a.people.position.x), absf(a.people.end.x))))
	return a

## The frame's shape over its scene: the rest of it won't be seen on the page.
func _draw_shape() -> void:
	if _goes_to.is_empty() or making == "Page" or stage.people.is_empty():
		return
	var f := Comic.frame(pages.view.page, _goes_to.frame) if pages.view.page.get("id", "") == _goes_to.page else {move = Vector2.ZERO, zoom = 1.0}
	var see := Comic.fit(_for_page(), _goes_to.wide, f)
	var all := Vector2(stage.vp.size)
	var line := PackedVector2Array()
	for p: Vector2 in _goes_to.shape:
		line.append(all / 2 + (see.position + p * see.size) * all.y)
	var mid := clampf(Comic.box(line).get_center().x, 1, all.x - 1)
	for half: Array in [[-2.0, mid], [mid, all.x + 2]]:  # in two halves, so that no piece has a hole
		var r := PackedVector2Array([Vector2(half[0], -2), Vector2(half[1], -2), Vector2(half[1], all.y + 2), Vector2(half[0], all.y + 2)])
		for piece in Geometry2D.clip_polygons(r, line):
			if piece.size() > 2:
				stage.over.draw_colored_polygon(piece, Color(BACK, 0.5))
	line.append(line[0])
	stage.over.draw_polyline(line, INK, 3.0 * all.y / stage.size.y, true)

## A kept panel as a scene again. With a page: how its frame looks (Pages.change), and the tab to open.
func change_panel(s: Dictionary, page: String, frame: int, how := {}, to := "Pose") -> void:
	if _busy:
		return
	s = s.duplicate(true)
	var empty: bool = s.people.is_empty()
	s.people = _still_here(s.people)
	if s.people.is_empty() and not empty:
		tell("Its characters aren't in the app any more. Open their files again.", 6)
		return
	var mine := _aside if _aside else {state = state(), back = _back.duplicate(), look = _look}
	var from := tab
	_aside = {}
	tell("")
	make("Panel")
	if page == "":
		remember()
	else:
		_back.clear()  # Undo stays with this scene
	await _wear_state(s)
	if page != "":
		_goes_to = {page = page, frame = frame, tab = from, first = state(), mine = mine}
		_goes_to.merge(how)
	if to == "Words":  # about who speaks, else who is chosen
		for i in stage.people.size():
			if stage.people[i].balloon.text != "":
				choose(i)
				break
	can_undo()
	_arrange()
	show_tab(to)

func _to_pictures(img: Image, file: String) -> String:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Panel Maker")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir.path_join(file) if img.save_png(dir.path_join(file)) == OK else ""

## Android lets an app without permissions add pictures through its gallery (MediaStore), not by writing to the folder.
func _to_gallery(img: Image, file: String) -> String:
	var app: JavaObject = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var about: JavaObject = JavaClassWrapper.wrap("android.content.ContentValues").ContentValues()
	about.put("_display_name", file)
	about.put("mime_type", "image/png")
	about.put("relative_path", "Pictures/Panel Maker")
	var all: JavaObject = JavaClassWrapper.wrap("android.provider.MediaStore$Images$Media").getContentUri("external")
	var uri: JavaObject = app.getContentResolver().insert(all, about)
	if uri == null:
		return ""
	var f := FileAccess.open(uri.toString(), FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(img.save_png_to_buffer())
	return uri.toString() if f.get_error() == OK else ""

var last_saved := ""

# ---- looks

func _button(t: String, do: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.y = 44
	b.pressed.connect(do)
	if gold:
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, _flat(GOLD if s != "hover" else GOLD.lightened(0.15), 22, 6))
		for s in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(s, DARK)
	return b

static func _flat(c: Color, round_ := 22, pad := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(round_)
	s.set_content_margin_all(pad)
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	for s in [["normal", CARD], ["hover", CARD.lightened(0.12)], ["pressed", GOLD], ["hover_pressed", GOLD], ["disabled", Color(CARD, 0.45)]]:
		t.set_stylebox(s[0], "Button", _flat(s[1]))
	for s in [["font_color", INK], ["font_hover_color", INK], ["font_pressed_color", DARK], ["font_hover_pressed_color", DARK], ["font_disabled_color", Color(DIM, 0.6)]]:
		t.set_color(s[0], "Button", s[1])
	for s in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(s, "Button", Color.WHITE)
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "TextEdit", _flat(CARD, 10, 10))
	t.set_stylebox("focus", "TextEdit", _flat(Color(1, 1, 1, 0.06), 10, 10))
	t.set_color("font_color", "TextEdit", INK)
	t.set_font_size("font_size", "TextEdit", 17)
	return t
