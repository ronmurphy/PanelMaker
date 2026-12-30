class_name CloneMaker
extends Control
## The page "Clone": tap a hero, tap a palette, change a part if you like, name it, save. Only the name and the colours are kept (paint.gd).

var desk: Control  ## main.gd
var key := ""  ## the clone being changed ("Goblin~2"), or "" for a new one
var body := ""
var colors := {}  ## part -> Color; a part that isn't here is as made
var part := ""
var hero: Hero
var working := false
var _again := false  ## colours changed while the hero was being painted
var _named := false  ## the name was typed, so another palette doesn't change it
var _palette := ""
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _frame := TextureRect.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _who := HBoxContainer.new()
var _ready_made := HBoxContainer.new()
var _parts := HFlowContainer.new()
var _swatches := HFlowContainer.new()
var _field := Control.new()
var _name := LineEdit.new()
var _back: Button
var _save: Button
var _drop: Button
var _title := Label.new()
var _said := Label.new()
var _turn := 14.0
const SOME := ["7a1220", "c0392b", "d98324", "e6c04a", "3f7d44", "2a7f8c", "1d2a5c", "5a2a86", "d77aa8", "8a5a34", "e8e4dc", "8a8a92", "23202a"]
static var _rainbow: Texture2D
static var _cards := {}  ## a hero file -> {palette: picture}

func _init(desk_: Control, key_: String) -> void:
	desk = desk_
	body = desk._body(key_)
	key = key_ if "~" in key_ else ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = desk.BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_back = desk._button("Back", leave)
	_save = desk._button("Save", save, true)
	_title.text = "Clone" if key == "" else "Change a clone"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 19)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	Stage.light(_view, Color("efe3cf"))
	_cam.fov = 24
	_view.add_child(_cam)
	_frame.texture = _view.get_texture()
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.gui_input.connect(_spin)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 10
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.add_theme_color_override("font_color", desk.DARK)
	for c: Control in [_back, _title, _save, _frame, _said, _scroll]:
		add_child(c)
	_said.mouse_filter = MOUSE_FILTER_IGNORE
	if key == "":
		_line("Who?")
		_strip(_who)
		for k: String in desk._clonable():
			_card(_who, desk._title(k), desk._face_of(k), desk._body(k) == body, pick.bind(desk._body(k))).set_meta("who", desk._body(k))
	_line("Colors")
	_strip(_ready_made)
	_line("Change a part, if you like")
	_parts.add_theme_constant_override("h_separation", 0)
	_list.add_child(_parts)
	_list.add_child(_swatches)
	_field.custom_minimum_size.y = 96
	_field.draw.connect(_draw_field)
	_field.gui_input.connect(_on_field)
	_list.add_child(_field)
	_list.add_child(desk._button("Surprise me", surprise))
	_line("Name")
	_name.custom_minimum_size.y = 46
	_name.max_length = 40
	_name.add_theme_stylebox_override("normal", desk._flat(desk.CARD, 14, 10))
	_name.add_theme_stylebox_override("focus", desk._flat(desk.CARD.lightened(0.12), 14, 10))
	_name.add_theme_font_size_override("font_size", 17)
	_name.text_changed.connect(func(_t: String) -> void: _named = true)
	_name.text_submitted.connect(func(_t: String) -> void: _name.release_focus())
	_name.focus_entered.connect(func() -> void:
		await get_tree().create_timer(0.4).timeout  # the keyboard has come up by then
		if is_inside_tree(): _scroll.ensure_control_visible(_name))
	_list.add_child(_name)
	if key != "":
		var c: Dictionary = Paint.clones()[key]
		colors = c.colors.duplicate()
		_name.text = c.name
		_named = true
		_drop = desk._button("Delete this clone", drop)
		for s in [["normal", desk.RED], ["hover", desk.RED.lightened(0.1)]]:
			_drop.add_theme_stylebox_override(s[0], desk._flat(s[1]))
		_list.add_child(_drop)
	resized.connect(place)
	place()
	pick(body)

func _process(_d: float) -> void:
	if _scroll.size.y != _tall():
		place()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()

func leave() -> void:
	if not is_queued_for_deletion() and not working:
		queue_free()

func _tall() -> float:
	var r: Rect2 = desk._safe()
	return r.end.y - 8 - (_frame.position.y + _frame.size.y + 8 if desk.upright else r.position.y + 62)

func place() -> void:
	var r: Rect2 = desk._safe()
	var whole: float = r.size.y + desk._keys  # the picture keeps its size when the keyboard comes
	_back.position = r.position + Vector2(10, 8)
	_back.size = Vector2(86, 46)
	_save.position = Vector2(r.end.x - 96, r.position.y + 8)
	_save.size = Vector2(86, 46)
	_title.position = r.position + Vector2(100, 8)
	_title.size = Vector2(r.size.x - 200, 46)
	var y := r.position.y + 62
	if desk.upright:
		var h: float = whole * (0.40 if desk._keys == 0 else 0.22)
		_frame.position = Vector2(r.position.x + 10, y)
		_frame.size = Vector2(r.size.x - 20, h)
		_scroll.position = Vector2(r.position.x + 10, y + h + 8)
		_scroll.size = Vector2(r.size.x - 20, r.end.y - y - h - 16)
	else:
		var w := minf(r.size.x * 0.5, whole)
		_frame.position = Vector2(r.position.x + 10, y)
		_frame.size = Vector2(w - 16, r.end.y - y - 8)
		_scroll.position = Vector2(r.position.x + w + 6, y)
		_scroll.size = Vector2(r.size.x - w - 16, r.end.y - y - 8)
	_said.position = _frame.position
	_said.size = _frame.size
	_view.size = Vector2i(_frame.size * get_window().content_scale_factor).max(Vector2i(16, 16))
	_look()

func _look() -> void:
	if hero == null:
		return
	var tall := hero.height * (1.22 if not hero.small else 1.35)
	var wide := hero.height * (1.22 if not hero.beast else 1.6)
	var a := _frame.size.x / maxf(_frame.size.y, 1)
	var far := maxf(tall, wide / a) * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
	var t := deg_to_rad(_turn)
	var mid := Vector3(0, hero.height * 0.5, 0)
	_cam.look_at_from_position(mid + Vector3(sin(t) * far, hero.height * 0.12, cos(t) * far), mid)

func _spin(e: InputEvent) -> void:  # a finger on the picture turns the hero
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn = wrapf(_turn - e.relative.x * 0.6, -180, 180)
		_look()

# ---- the choices

func _line(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 16)
	_list.add_child(l)

func _strip(b: HBoxContainer) -> void:  # a row that slides sideways
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 10
	s.custom_minimum_size.y = 96
	b.add_theme_constant_override("separation", 6)
	s.add_child(b)
	_list.add_child(s)

func _card(to: Control, t: String, pic: Texture2D, on: bool, do: Callable) -> Button:
	var b: Button = desk._button(t, func() -> void: do.call_deferred())
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.icon = pic
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.clip_text = true
	b.custom_minimum_size = Vector2(76, 94)
	b.add_theme_font_size_override("font_size", 13)
	b.mouse_filter = MOUSE_FILTER_PASS
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, desk._flat(desk.GOLD if "pressed" in s else desk.CARD, 12, 5))
	to.add_child(b)
	b.custom_minimum_size.y += desk.fit_name(b, 66, 13)
	return b

## Another hero to clone.
func pick(who: String) -> void:
	if working:
		_mark(_who, body)
		return
	working = true
	if who != body:
		colors = {}
		_palette = ""
	body = who
	part = ""
	_mark(_who, body)
	if hero:
		hero.queue_free()
		hero = null
	_empty(_ready_made)
	_said.text = "One moment..."
	_save.disabled = true
	for i in 3:
		await get_tree().process_frame
	var file: String = desk._any_style(body, 2)
	var h := desk._read(file) as Hero if file != "" else null
	if h == null or Paint.names(h.parts).is_empty():
		if h: h.free()
		_said.text = "%s's file is from before clones. Bring in the newer one: Add, then Import a folder." % desk._title(body)
		working = false
		_fill()
		return
	h.soften()
	if not _cards.has(file) or _cards[file].stamp != FileAccess.get_modified_time(desk._glb(file)):
		_cards[file] = await _try_on(h)
		_cards[file].stamp = FileAccess.get_modified_time(desk._glb(file))
	hero = h
	_view.add_child(h)
	h.pose(h.poses()[0])
	_look()
	for n: String in ["As made"] + Paint.PALETTES.keys():
		_card(_ready_made, n, _cards[file][n], false, choose.bind(n))
	_said.text = ""
	_save.disabled = false
	working = false
	part = Paint.names(h.parts)[0]
	_suggest()
	_fill()
	_paint()

## The hero's face in every palette, small.
func _try_on(h: Hero) -> Dictionary:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.size = Vector2i(160, 160)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	Stage.light(v, Color("efe3cf"))
	var c := Camera3D.new()
	c.fov = 28
	v.add_child(c)
	v.add_child(h)
	h.pose(h.poses()[0])
	var k := h.height / 1.08
	c.look_at_from_position(Vector3(0.2, 0.62, 2.5) * k if h.small else Vector3(0.22, 0.90, 1.85) * k, Vector3(0, 0.5 if h.small else 0.76, 0) * k)
	if h.beast:
		h.before_face(c, 1.3)
	var got := {}
	OS.low_processor_usage_mode = false
	for n: String in ["As made"] + Paint.PALETTES.keys():
		await Paint.wear(h, Paint.palette(n, h.parts), self, 512, true)
		got[n] = await desk._shot(v)
	OS.low_processor_usage_mode = true
	v.remove_child(h)
	v.queue_free()
	return got

func choose(n: String) -> void:
	_palette = n
	colors = Paint.palette(n, hero.parts)
	_suggest()
	_fill()
	_paint()

func surprise() -> void:
	if hero == null:
		return
	_palette = ""
	var h := randf()
	for n: String in Paint.names(hero.parts):  # two or three hues that go together, light and dark mixed
		var bright := n in ["Glow", "Eyes"]
		colors[n] = Color.from_ok_hsl(fposmod(h + [0.0, 0.08, 0.5, 0.42].pick_random(), 1), randf_range(0.85, 1) if bright else randf_range(0.2, 0.75), randf_range(0.6, 0.75) if bright else randf_range(0.22, 0.8))
	_suggest()
	_fill()
	_paint()

func _suggest() -> void:
	if not _named:
		_name.text = ("%s %s" % [_palette, desk._title(body)]) if _palette not in ["", "As made"] else "%s 2" % desk._title(body)

func _mark(row: Control, t: String) -> void:
	for b: Button in row.get_children():
		b.set_pressed_no_signal(b.get_meta("who", b.text) == t)

func _empty(c: Control) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()

func _now(n: String) -> Color:
	return colors.get(n, Color(hero.parts[n][0]))

func _fill() -> void:
	_mark(_ready_made, _palette)
	_empty(_parts)
	_empty(_swatches)
	_field.queue_redraw()
	if hero == null:
		return
	for n: String in Paint.names(hero.parts):
		var b := _dot(_now(n), n == part, 19, Vector2(62, 66), func() -> void:
			part = n
			_fill())
		b.name = n
		b.draw.connect(func() -> void: b.draw_string(b.get_theme_default_font(), Vector2(0, 61), n, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 12, desk.GOLD if n == part else desk.INK))
		_parts.add_child(b)
	for c: String in SOME:
		_swatches.add_child(_dot(Color(c), _now(part).is_equal_approx(Color(c)), 15, Vector2(40, 40), set_part.bind(Color(c))))

func _dot(c: Color, on: bool, r: float, room: Vector2, do: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = room
	b.mouse_filter = MOUSE_FILTER_PASS
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: do.call_deferred())
	b.draw.connect(func() -> void:
		var mid := Vector2(room.x * 0.5, r + 5)
		b.draw_circle(mid, r + 4 if on else r + 1.5, desk.GOLD if on else desk.INK, true, -1, true)
		b.draw_circle(mid, r, c, true, -1, true))
	return b

func set_part(c: Color) -> void:
	if hero == null or part == "":
		return
	colors[part] = c
	_fill()
	_paint()

## Any colour: across the hues (the greys at the left end), light above, dark below.
func _draw_field() -> void:
	if _rainbow == null:
		var img := Image.create(64, 32, false, Image.FORMAT_RGB8)
		for x in 64:
			for y in 32:
				img.set_pixel(x, y, _color_at(Vector2(x / 63.0, y / 31.0)))
		_rainbow = ImageTexture.create_from_image(img)
	_field.draw_texture_rect(_rainbow, Rect2(Vector2.ZERO, _field.size), false)
	if hero and part != "":
		var c := _now(part)
		var at := Vector2(0.03 if c.ok_hsl_s < 0.12 else 0.08 + c.ok_hsl_h * 0.92, (0.95 - c.ok_hsl_l) / 0.88).clamp(Vector2.ZERO, Vector2.ONE) * _field.size
		_field.draw_circle(at, 9, desk.INK, false, 3, true)

static func _color_at(p: Vector2) -> Color:
	return Color.from_ok_hsl(clampf((p.x - 0.08) / 0.92, 0, 0.999), 0.0 if p.x < 0.065 else 0.85, 0.95 - 0.88 * p.y)

func _on_field(e: InputEvent) -> void:
	var tap: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed
	if tap or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_field.accept_event()  # it paints, the page doesn't slide
		if hero and part != "":
			colors[part] = _color_at((e.position / _field.size).clamp(Vector2.ZERO, Vector2.ONE))
			_palette = _palette
			_field.queue_redraw()
			for b in _parts.get_children():
				b.queue_redraw()
			_paint()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_fill()

## Paints the hero; while a finger slides over the colours only the newest one counts.
func _paint() -> void:
	_again = true
	if working:
		return
	working = true
	while _again and hero:
		_again = false
		await Paint.wear(hero, colors, self, 1024, true)
		if not is_inside_tree():
			return
	working = false

# ---- keeping it

func save() -> void:
	if working or hero == null:
		return
	var n := _name.text.strip_edges()
	if n == "":
		n = "%s 2" % desk._title(body)
	var k := Paint.keep_clone(body, key, n, colors)
	if k == "":
		desk.tell("It couldn't be saved. Is the phone full?", 6)
		queue_free()
		return
	working = true
	_save.disabled = true
	await _portrait(k)
	queue_free()
	desk.cloned.call_deferred(k)

## The clone's face for the page Add.
func _portrait(k: String) -> void:
	var file: String = desk._file(k, desk._style_of(desk._any_style(body, 2)))
	for s: int in desk.STYLES:  # other colours: the pictures in the other styles are old now
		DirAccess.remove_absolute(desk._png(desk._file(k, s)))
	_view.remove_child(hero)
	await desk._small_pictures(hero, file, true)
	hero.free()
	hero = null

func drop() -> void:
	if working:
		return
	if _drop.text != "Really delete?":
		_drop.text = "Really delete?"
		return
	Paint.drop_clone(key)
	for s: int in desk.STYLES:
		DirAccess.remove_absolute(desk._png(desk._file(key, s)))
	queue_free()
	desk.cloned.call_deferred(key, true)
