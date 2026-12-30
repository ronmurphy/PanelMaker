class_name How
extends Control
## "How to make one": five steps to a model of one's own with an AI chat, and the two files it needs (how/): what to tell it, and a picture of the style.

const FILES := ["how-to-make-a-model.txt", "panel-maker-style.jpg"]
const SAY := {Character = "Follow the attached file. Make a character: a cheerful pastry maker.", Object = "Follow the attached file. Make a thing: an old treasure chest.",
	Place = "Follow the attached file. Make a place: a cozy bakery with a window."}

var desk: Control  ## main.gd
var _back: Button
var _title := Label.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _save: Button
var _saved := Label.new()

func _init(desk_: Control) -> void:
	desk = desk_

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = desk.BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_back = desk._button("Back", leave)
	_title.text = "How to make one"
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 10
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)
	for c: Control in [_back, _title, _scroll]:
		add_child(c)
	_step(1, "Save these two files: what to tell the AI, and a picture of our style.")
	_save = _wide("Save the two files", save, true)
	_quiet(_saved)
	_step(2, "Open an AI chat that can make a web page, like Gemini with Canvas switched on. Add both files to a new chat.")
	_step(3, "Say what you'd like. Tap one to copy it, then change the words:")
	for k: String in SAY:
		_wide(k + ": " + SAY[k].get_slice(": ", 1), copy.bind(SAY[k]))
	_step(4, "It shows your model. If you don't like something, tell it. When it's right, tap Copy for Panel Maker, under the model.")
	_step(5, "Come back here and paste it.")
	_wide("Paste one", func() -> void: leave(); desk.paste.call_deferred(), true)
	var or_else := Label.new()
	or_else.text = "Can't copy it? Download the page it made, a file that ends in .html, and bring that in."
	_quiet(or_else)
	_wide("Bring one in", func() -> void: leave(); desk.pick_model.call_deferred())
	var l := Label.new()
	l.text = "AI chats have an age limit: if you're younger, ask a grown-up to help. Any .glb model works too, also in a zip. With a skeleton like Mixamo's it takes our poses; without one it stands like a statue."
	_quiet(l)
	for b: Button in _list.find_children("*", "Button", true, false):
		b.mouse_filter = MOUSE_FILTER_PASS
	resized.connect(place)
	place()

func _step(nr: int, t: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var n := Label.new()
	n.text = str(nr)
	n.custom_minimum_size = Vector2(30, 30)
	n.size_flags_vertical = SIZE_SHRINK_BEGIN
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.add_theme_stylebox_override("normal", desk._flat(desk.GOLD, 15, 0))
	n.add_theme_color_override("font_color", desk.DARK)
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(n)
	h.add_child(l)
	_list.add_child(h)

func _wide(t: String, do: Callable, gold := false) -> Button:
	var b: Button = desk._button(t, do, gold)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 46
	_list.add_child(b)
	return b

func _quiet(l: Label) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", desk.DIM)
	l.visible = l.text != ""
	_list.add_child(l)

func place() -> void:
	var r: Rect2 = desk._safe()
	var w := minf(r.size.x - 28, 620)
	var x := r.position.x + (r.size.x - w) * 0.5
	_title.position = Vector2(x + 2, r.position.y + 8)
	_title.size = Vector2(w - 100, 46)
	_back.position = Vector2(x + w - 86, r.position.y + 8)
	_back.size = Vector2(86, 46)
	_scroll.position = Vector2(x, r.position.y + 66)
	_scroll.size = Vector2(w, r.size.y - 74)

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()

func leave() -> void:
	if not is_queued_for_deletion():
		queue_free()

func copy(t: String) -> void:
	DisplayServer.clipboard_set(t)
	desk.tell("Copied. Paste it into the chat.", 3)

func save() -> void:
	var words := FileAccess.get_file_as_bytes("res://how/how-to-make-a-model.txt")
	var picture := (load("res://how/style.jpg") as Texture2D).get_image().save_jpg_to_buffer(0.92)
	var ok := _put(FILES[0], "text/plain", words) and _put(FILES[1], "image/jpeg", picture)
	_saved.text = "They're in Download, in the folder Panel Maker: %s and %s." % FILES if ok else "They couldn't be saved. Is there room left on this device?"
	_saved.visible = true

## Into Download/Panel Maker. Android lets an app without permissions do that through its MediaStore only.
func _put(file: String, type: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	var to := ""
	if OS.has_feature("android"):
		if JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < 29:  # before Android 10 that needs a permission
			return false
		var app: JavaObject = Engine.get_singleton("AndroidRuntime").getApplicationContext()
		var about: JavaObject = JavaClassWrapper.wrap("android.content.ContentValues").ContentValues()
		about.put("_display_name", file)
		about.put("mime_type", type)
		about.put("relative_path", "Download/Panel Maker")
		var all: JavaObject = JavaClassWrapper.wrap("android.provider.MediaStore$Downloads").getContentUri("external")
		var uri: JavaObject = app.getContentResolver().insert(all, about)
		if JavaClassWrapper.get_exception() != null or uri == null:
			return false
		to = uri.toString()
	else:
		var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join("Panel Maker")
		DirAccess.make_dir_recursive_absolute(folder)
		to = folder.path_join(file)
	var f := FileAccess.open(to, FileAccess.WRITE)
	return f != null and f.store_buffer(bytes)
