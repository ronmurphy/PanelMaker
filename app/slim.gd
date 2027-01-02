class_name Slim
extends RefCounted
## The slim lines over the choices. One rule for every page: on top what the page is about (line), quiet words that sort the cards (words),
## what one rarely needs behind a round button (dots), and the small bar that makes the choices bigger (Bar).

const HIGH := 40.0

## Things beside each other, the first ones as wide as they can be.
static func row(all: Array, gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for c: Control in all:
		h.add_child(c)
	return h

## Names in one rounded line, one of them gold. all: {what: its name}. All have letters of one size, smaller until they fit.
static func line(desk: Control, all: Dictionary, now: String, do: Callable) -> HBoxContainer:
	var h := row([], 0)
	h.name = "Parts"
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.draw.connect(func() -> void: h.draw_style_box(desk._flat(desk.CARD, 20), Rect2(Vector2.ZERO, h.size)))
	var f: Font = desk.get_theme_font("font", "Button")
	var long := func(t: String, s: int) -> float: return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 14
	for k: String in all:
		var b := _slim(desk, all[k], do.bind(k))
		b.toggle_mode = true
		b.set_pressed_no_signal(k == now)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = long.call(all[k], 15)
		b.add_theme_stylebox_override("normal", desk._flat(Color.TRANSPARENT, 20, 3))
		h.add_child(b)
	h.resized.connect(func() -> void:
		var s := 15
		while s > 10 and all.values().reduce(func(sum: float, t: String) -> float: return sum + long.call(t, s), 0.0) > h.size.x:
			s -= 1
		for b: Button in h.get_children():
			b.add_theme_font_size_override("font_size", s))
	return h

static func _slim(desk: Control, t: String, do: Callable) -> Button:
	var b: Button = desk._button(t, func() -> void: do.call_deferred())
	b.custom_minimum_size.y = HIGH
	b.clip_text = true
	for s in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, desk._flat(desk.GOLD if "pressed" in s else desk.CARD.lightened(0.12), 20, 3))
	return b

## A slim button of its own, as wide as its name, at most `wide`.
static func button(desk: Control, t: String, do: Callable, wide := 0.0) -> Button:
	var b := _slim(desk, t, do)
	b.resized.connect(shrink.bind(b, 15, 8.0))
	b.add_theme_stylebox_override("normal", desk._flat(desk.CARD, 20, 3))
	b.custom_minimum_size.x = minf(wide if wide > 0 else 999.0, b.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28) if wide >= 0 else 0.0
	return b

## Smaller letters until the words fit.
static func shrink(b: Button, big: int, edge: float, least := 10) -> void:
	var s := big
	while s > least and b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > b.size.x - edge:
		s -= 1
	b.add_theme_font_size_override("font_size", s)

## What the page is about, in words.
static func title(desk: Control, t: String) -> Label:
	var l := Label.new()
	l.name = "Title"
	l.text = t
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y = HIGH
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", desk.INK)
	return l

## Quiet words that sort the cards, the chosen one gold with a line under it. They get smaller until they fit beside each other.
static func words(desk: Control, all: Array, now: String, do: Callable) -> HBoxContainer:
	var h := row([], 0)
	h.name = "Words"
	var f: Font = desk.get_theme_font("font", "Button")
	for t: String in all:
		var b: Button = desk._button(t, func() -> void: do.call_deferred(t))
		b.toggle_mode = true
		b.set_pressed_no_signal(t == now)
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 9  # the room between them is the same
		b.custom_minimum_size.y = 32
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, desk._flat(Color.TRANSPARENT, 0, 0))
		b.add_theme_color_override("font_color", desk.DIM)
		for s in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(s, desk.GOLD)
		b.draw.connect(func() -> void:
			if b.button_pressed:
				var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
				b.draw_style_box(desk._flat(desk.GOLD, 1, 0), Rect2((b.size.x - w) / 2, b.size.y - 4, w, 2.5)))
		h.add_child(b)
	h.resized.connect(func() -> void:
		var s := 15
		while s > 10 and all.reduce(func(sum: float, t: String) -> float: return sum + f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 7, 0.0) > h.size.x:
			s -= 1
		for b: Button in h.get_children():
			b.add_theme_font_size_override("font_size", s))
	return h

## The round button with three dots: what one rarely needs. items() gives [[name, what stands at the right, what it does], ...] when it is tapped.
static func dots(desk: Control, items: Callable) -> Button:
	var b: Button = desk._button("", func() -> void: pass)
	b.name = "Dots"
	b.tooltip_text = "More"
	b.custom_minimum_size = Vector2(HIGH, HIGH)
	b.pressed.connect(func() -> void: desk.open_menu(items.call(), b.get_global_rect()))
	b.draw.connect(func() -> void:
		for i in 3:
			b.draw_circle(b.size / 2 + Vector2(7.0 * (i - 1), 0), 2.3, desk.INK, true, -1, true))
	return b

## What the three dots open: names to tap, over the page. A tap beside it shuts it.
class Menu extends Control:
	var desk: Control
	var box := PanelContainer.new()

	func _init(desk_: Control, items: Array, from: Rect2) -> void:
		desk = desk_
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		box.add_theme_stylebox_override("panel", desk._flat(desk.CARD.lightened(0.07), 18, 8))
		var roll := ScrollContainer.new()
		roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var v := VBoxContainer.new()
		v.name = "Items"
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		roll.add_child(v)
		box.add_child(roll)
		add_child(box)
		var f: Font = desk.get_theme_font("font", "Button")
		var wide := 190.0
		for i: Array in items:
			wide = maxf(wide, f.get_string_size(i[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + f.get_string_size(i[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 44)
		var safe: Rect2 = desk._safe()
		wide = minf(wide, safe.size.x - 40)
		for i: Array in items:
			var b: Button = desk._button(i[0], func() -> void:
				leave()
				i[2].call_deferred())
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(wide, 46)
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.mouse_filter = MOUSE_FILTER_PASS
			b.add_theme_font_size_override("font_size", 16)
			for s in [["normal", Color.TRANSPARENT], ["hover", desk.CARD.lightened(0.16)], ["pressed", desk.CARD.lightened(0.24)]]:
				var st: StyleBoxFlat = desk._flat(s[1], 12, 4)
				st.content_margin_left = 12
				st.content_margin_right = 20 + f.get_string_size(i[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				b.add_theme_stylebox_override(s[0], st)
			b.add_theme_color_override("font_pressed_color", desk.INK)
			b.draw.connect(func() -> void:
				var w := f.get_string_size(i[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				b.draw_string(f, Vector2(b.size.x - w - 12, b.size.y / 2 + 5), i[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, desk.DIM))
			v.add_child(b)
		var high := minf(46.0 * items.size(), safe.size.y - 40)
		roll.custom_minimum_size = Vector2(wide, high)
		var all := Vector2(wide + 16, high + 16)
		var y := from.end.y + 6 if from.end.y + 6 + all.y <= safe.end.y - 6 else from.position.y - 6 - all.y  # under the button, else over it, else wherever it fits
		box.position = Vector2(clampf(from.end.x - all.x, safe.position.x + 6, safe.end.x - all.x - 6), clampf(y, safe.position.y + 6, maxf(safe.position.y + 6, safe.end.y - all.y - 6)))
		box.size = all

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			accept_event()
			leave.call_deferred()

	func leave() -> void:
		if not is_queued_for_deletion():
			queue_free()

## The small bar between the picture and the choices: pull it to make them bigger or smaller, tap it for big or small at once.
class Bar extends Control:
	signal taken
	signal pulled(by: float)  ## since then: so much more room for the choices
	signal tapped
	var upright := true:  ## the choices are below, else at the right
		set(v):
			upright = v
			mouse_default_cursor_shape = CURSOR_VSIZE if v else CURSOR_HSIZE
			queue_redraw()
	var _at := Vector2.ZERO
	var _down := false
	var _far := 0.0

	func _init() -> void:
		tooltip_text = "Bigger or smaller choices"
		resized.connect(queue_redraw)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var s := Vector2(52, 5) if upright else Vector2(5, 52)
		var b := StyleBoxFlat.new()
		b.bg_color = Color("f2b544") if _down else Color("8d829c")
		b.set_corner_radius_all(3)
		draw_style_box(b, Rect2(((size - s) / 2).round(), s))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_down = e.pressed
			queue_redraw()
			if e.pressed:
				_at = e.global_position
				_far = 0.0
				taken.emit()
			elif _far < 8.0:
				tapped.emit()
			accept_event()
		elif e is InputEventMouseMotion and _down:
			var d: Vector2 = e.global_position - _at
			var by := -d.y if upright else -d.x
			_far = maxf(_far, absf(by))
			if _far >= 8.0:
				pulled.emit(by)
			accept_event()
