class_name Hello
extends Control
## "Say hello!": the page for a model somebody brings in, or changes later: turn it with a finger, name it, say what it is and how big, keep it.
## A clay chair stands beside it as the measure.

const PART := "user://hello.glb"
const NOTES := {
	statue = "It stands like a statue: our poses need named parts, or a skeleton like Mixamo's. \"How to make one\" makes models that can move.",
	four = "On four legs it stands still for now: our poses are for two legs."}

var desk: Control  ## main.gd
var key := ""  ## one that is kept already, or "" for a new one
var kind := ""
var got := {}
var _shown: Node3D
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _frame := TextureRect.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _title := Label.new()
var _name := LineEdit.new()
var _kinds := {}
var _size := HSlider.new()
var _tell := Label.new()
var _keep: Button
var _back: Button
var _chair: Node3D
var _turn := 14.0
var _box := AABB()  ## of what is shown, at size 1
var working := false
var pack: Pack  ## one of several from a zip
var _rest: Button  ## keeps all of those
var _onward := false  ## the next one comes after this

func _init(desk_: Control, got_: Dictionary, key_ := "", pack_: Pack = null) -> void:
	desk = desk_
	got = got_
	key = key_
	pack = pack_

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = desk.BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_title.text = "Say hello!" if key == "" else "Change"
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22)
	_back = desk._button("Skip" if pack else "Cancel", skip if pack else leave)
	if pack:
		_title.text += "  %d of %d" % [pack.nr, pack.many]
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	Stage.light(_view, Color("efe3cf"))
	_cam.fov = 26
	_view.add_child(_cam)
	_chair = Thing.new("chair").node
	_view.add_child(_chair)
	_frame.texture = _view.get_texture()
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.gui_input.connect(_spin)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 10
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	for c: Control in [_title, _back, _frame, _scroll]:
		add_child(c)
	_line("Name")
	_name.text = Mine.title(key) if key else got.name
	_name.placeholder_text = "Give it a name"
	_name.max_length = 24
	_name.custom_minimum_size.y = 46
	_name.add_theme_stylebox_override("normal", desk._flat(desk.CARD, 14, 10))
	_name.add_theme_stylebox_override("focus", desk._flat(desk.CARD.lightened(0.12), 14, 10))
	_name.add_theme_font_size_override("font_size", 17)
	_name.text_submitted.connect(func(_t: String) -> void: _name.release_focus())
	_list.add_child(_name)
	kind = Mine.all()[key].kind if key else got.kind if got.kind else guess(got.box)
	if key == "":
		_line("This is a")
		var g := HBoxContainer.new()
		g.add_theme_constant_override("separation", 8)
		for k: String in Mine.KINDS:
			var b: Button = desk._button(Mine.KINDS[k], choose.bind(k))
			b.toggle_mode = true
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.clip_text = true
			_kinds[k] = b
			g.add_child(b)
		_list.add_child(g)
	_line("Size")
	_size.min_value = -1.0  # half as big to twice as big, 0 as it came
	_size.max_value = 1.0
	_size.step = 0.05
	_size.custom_minimum_size.y = 40
	_size.value = log(Mine.all()[key].size) / log(2.0) if key else 0.0
	_size.scrollable = false
	var dot := _dot(desk.GOLD)
	for i in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_size.add_theme_icon_override(i, dot)
	_size.add_theme_stylebox_override("slider", desk._flat(desk.CARD, 5, 5))
	for i in ["grabber_area", "grabber_area_highlight"]:
		_size.add_theme_stylebox_override(i, desk._flat(desk.GOLD, 5, 5))
	_size.value_changed.connect(func(_v: float) -> void: _fit())
	_list.add_child(_size)
	_tell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tell.add_theme_color_override("font_color", desk.DIM)
	_list.add_child(_tell)
	_keep = desk._button("Keep it", keep, true)
	add_child(_keep)  # always in sight, under the list
	if pack and not pack.files.is_empty():
		_rest = desk._button("Keep all %d" % (pack.files.size() + 1), keep.bind(true))
		add_child(_rest)
	if key:
		var b: Button = desk._button("Delete this model", drop)
		b.name = "Drop"
		for s in [["normal", desk.RED], ["hover", desk.RED.lightened(0.1)]]:
			b.add_theme_stylebox_override(s[0], desk._flat(s[1]))
		_list.add_child(b)
	for b: Button in _list.find_children("*", "Button", true, false):
		b.mouse_filter = MOUSE_FILTER_PASS
	resized.connect(place)
	place()
	choose(kind)

## What a model may be when its file doesn't say: flat and wide a place, standing up a character, the rest an object.
static func guess(b: AABB) -> String:
	var wide := maxf(b.size.x, b.size.z)
	return "place" if wide > b.size.y * 2.2 and minf(b.size.x, b.size.z) > b.size.y else "character" if b.size.y > wide * 1.2 else "thing"

static func _dot(c: Color) -> Texture2D:
	var im := Image.create_empty(30, 30, false, Image.FORMAT_RGBA8)
	for y in 30:
		for x in 30:
			im.set_pixel(x, y, Color(c, clampf(14.5 - Vector2(x - 14.5, y - 14.5).length(), 0, 1)))
	return ImageTexture.create_from_image(im)

func _line(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", desk.DIM)
	_list.add_child(l)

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
		if pack and not _onward:  # enough of them
			desk.models_over.call_deferred()

func skip() -> void:
	if not is_queued_for_deletion() and not working:
		_onward = true
		leave()
		desk.next_model.call_deferred()

func _exit_tree() -> void:
	if key == "" and FileAccess.file_exists(PART):
		DirAccess.remove_absolute(PART)

func _tall() -> float:
	var r: Rect2 = desk._safe()
	return r.end.y - 66 - (_frame.position.y + _frame.size.y + 8 if desk.upright else r.position.y + 62)

func place() -> void:  # as Clone
	var r: Rect2 = desk._safe()
	var whole: float = r.size.y + desk._keys
	_title.position = r.position + Vector2(16, 8)
	_title.size = Vector2(r.size.x - 130, 46)
	_back.position = Vector2(r.end.x - 100, r.position.y + 8)
	_back.size = Vector2(90, 46)
	var y := r.position.y + 62
	if desk.upright:
		var h: float = whole * (0.44 if desk._keys == 0 else 0.22)
		_frame.position = Vector2(r.position.x + 10, y)
		_frame.size = Vector2(r.size.x - 20, h)
		_scroll.position = Vector2(r.position.x + 14, y + h + 8)
		_scroll.size = Vector2(r.size.x - 28, r.end.y - y - h - 74)
	else:
		var w := minf(r.size.x * 0.5, whole)
		_frame.position = Vector2(r.position.x + 10, y)
		_frame.size = Vector2(w - 16, r.end.y - y - 8)
		_scroll.position = Vector2(r.position.x + w + 6, y)
		_scroll.size = Vector2(r.size.x - w - 16, r.end.y - y - 66)
	_keep.position = Vector2(_scroll.position.x, r.end.y - 60)
	_keep.size = Vector2(_scroll.size.x, 52)
	if _rest:
		_keep.size.x = _scroll.size.x * 0.5 - 4
		_rest.position = _keep.position + Vector2(_keep.size.x + 8, 0)
		_rest.size = _keep.size
	_view.size = Vector2i(_frame.size * get_window().content_scale_factor).max(Vector2i(16, 16))
	_look()

## Character, object or place.
func choose(k: String) -> void:
	kind = k
	for n: String in _kinds:
		_kinds[n].set_pressed_no_signal(n == k)
	if _shown:
		_shown.queue_free()
	_tell.text = ""
	if k == "character":
		var h := Guest.hero(got, 1.0, got.name)
		_shown = h
		_view.add_child(h)
		h.soften()
		h.pose("Stand" if h.still else "Wave")
		_box = AABB(Vector3(-0.45, 0, -0.45) * h.height, Vector3(0.9, 1.05, 0.9) * h.height) if not h.still else Guest._measure(got, k, 1.0) * (got.box as AABB)
		if h.still:
			_tell.text = NOTES.four if Guest._joined(got.joints) else NOTES.statue
	else:
		var m := MeshInstance3D.new()
		m.mesh = Guest.whole(got, k, 1.0)
		_box = m.mesh.get_aabb()
		_shown = m
		_view.add_child(m)
	_tell.visible = _tell.text != ""
	for e: WorldEnvironment in _view.find_children("*", "WorldEnvironment", true, false):
		e.environment.background_color = Color(Mine.DAY.sky if k == "place" else "efe3cf")
	_fit()

func grown() -> float:
	return pow(2.0, _size.value)

func _fit() -> void:
	if _shown == null:
		return
	_shown.scale = Vector3.ONE * grown()
	_chair.position = Vector3(-0.55, 0, -0.1) if kind == "place" else Vector3(-(_box.end.x if kind == "thing" else 0.42) * grown() - 0.32, 0, -0.1)
	_chair.rotation_degrees.y = 25
	_look()

func _look() -> void:
	if _shown == null:
		return
	var t := deg_to_rad(_turn)
	if kind == "place":  # as the panel sees it
		t = deg_to_rad(clampf(_turn, -34, 34))
		_cam.look_at_from_position(Vector3(sin(t) * 4.2, 1.1, cos(t) * 4.2), Vector3(0, 0.75, -0.3))
		return
	var b := AABB(_box.position * grown(), _box.size * grown()).merge(AABB(_chair.position - Vector3(0.2, 0, 0.2), Vector3(0.4, 0.62, 0.4)))
	var a := _frame.size.x / maxf(_frame.size.y, 1)
	var wide := Vector2(b.size.x, b.size.z).length() if kind == "thing" else b.size.x * 1.1
	var far := maxf(b.size.y * 1.12, wide / a) * 0.5 / tan(deg_to_rad(_cam.fov * 0.5)) + b.size.z * 0.4
	var mid := b.get_center() * Vector3(0.75, 1, 0)
	_cam.look_at_from_position(mid + Vector3(sin(t) * far, far * 0.12, cos(t) * far), mid)

func _spin(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn = wrapf(_turn - e.relative.x * 0.6, -180, 180)
		_look()

## all: and the rest of the zip after it, with the names and kinds they come with.
func keep(all := false) -> void:
	if working or is_queued_for_deletion():
		return
	working = true
	var n := _name.text.strip_edges()
	if n == "":
		n = "My " + Mine.KINDS[kind].to_lower()
	var k := key
	if key:
		Mine.change(key, n, grown())
	else:
		k = Mine.keep(PART, n, kind, grown())
		if k == "":
			working = false
			var why := "It couldn't be kept. Is there room left on this device?"
			desk.tell(why, 6)
			if all and pack:
				_onward = true
				leave()
				desk.models_over.call_deferred(why)
			return
	if kind != "character":  # a character's comes with the poses
		await _picture(k)
	working = false
	_onward = true
	leave()
	if pack:
		desk.welcomed_one.call_deferred(k, all)
	else:
		desk.welcomed.call_deferred(k, key == "")

func drop() -> void:
	if working:
		return
	var gone := Mine.title(key)
	leave()
	desk.sent_away.call_deferred(key, gone)

## The small picture for its card.
func _picture(k: String) -> void:
	_chair.visible = false
	_view.size = Vector2i(256, 256)
	var was := _turn
	_turn = 24.0 if kind == "thing" else 10.0
	if kind == "thing":
		var t := deg_to_rad(_turn)
		var b := AABB(_box.position * grown(), _box.size * grown())
		var far := b.size.length() * 0.52 / tan(deg_to_rad(_cam.fov * 0.5))
		_cam.look_at_from_position(b.get_center() + Vector3(sin(t), 0.35, cos(t)).normalized() * far, b.get_center())
	else:
		_look()
	OS.low_processor_usage_mode = false
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	Mine.keep_picture(k, _view.get_texture().get_image())
	OS.low_processor_usage_mode = true
	_turn = was
