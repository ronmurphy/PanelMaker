class_name Import
extends Control
## "Scan and import": looks through a folder (and the folders in it) for hero files, says how many are new, changed or the same,
## asks once, and takes them in. Nobody new enters the scene; somebody who is there becomes the newer file.

const FOLDER := "user://import.dat"  ## the folder chosen last, for "Scan again"
const DEEP := 5  ## folders in folders
const MANY := 5000  ## files and folders looked at, at most
const NEW := Color("7cc98a")

var desk: Control  ## main.gd
var found := {}  ## "new" | "changed" | "older" | "same" -> [{key, path, stamp}]
var strange := 0  ## .glb files that aren't heroes
var step := ""  ## "looking", "asking", "taking"
var _stop := false
var _box := PanelContainer.new()
var _halves := BoxContainer.new()  ## what it says, and the buttons: under each other, or side by side on a low screen
var _said := VBoxContainer.new()
var _todo := VBoxContainer.new()
var _title: Label
var _bar: ProgressBar
var _line: Label

func _init(desk_: Control) -> void:
	desk = desk_

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dark := ColorRect.new()
	dark.color = Color(0.04, 0.03, 0.06, 0.72)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dark)  # and it keeps fingers off what is behind
	_box.add_theme_stylebox_override("panel", desk._flat(desk.BAR, 22, 14))
	add_child(_box)
	_halves.add_theme_constant_override("separation", 14)
	_box.add_child(_halves)
	for v: VBoxContainer in [_said, _todo]:
		v.add_theme_constant_override("separation", 8)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		_halves.add_child(v)
	resized.connect(place)

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()

func place() -> void:
	var r: Rect2 = desk._safe()
	_halves.vertical = r.size.y >= 480
	var w := minf(r.size.x - 24, 440 if _halves.vertical else 640)
	_box.size = Vector2(w, 0)
	await get_tree().process_frame  # wrapped lines know their height now
	if not is_inside_tree():
		return
	_box.size = Vector2(w, 0)
	var h := _box.get_combined_minimum_size().y
	_box.position = Vector2(r.get_center().x - w / 2, r.end.y - h - 12 if desk.upright else r.get_center().y - h / 2)

## Cancel, Stop, Back or Escape. What was taken in already stays.
func leave() -> void:
	_stop = true
	if step != "taking" and not is_queued_for_deletion():
		queue_free()
		if desk.tab == "Add":
			desk.show_tab.call_deferred("Add")  # "Scan again" came, or went

# ---- looking

func scan(folder: String) -> void:
	_wait_for("Looking in %s" % name_of(folder))
	await _breath()
	var files: Array = []
	var todo := [[folder, 0]]
	var seen := 0
	while not todo.is_empty() and seen < MANY and not _stop:
		var at: Array = todo.pop_front()
		var inside: Variant = _inside(at[0])
		if inside == null:
			if at[1] == 0:
				forget()
				_nothing("That folder can't be opened", "Maybe it was moved or removed. Choose it again.")
				return
			continue
		for f: Dictionary in inside:
			seen += 1
			if f.folder:
				if at[1] < DEEP and not f.name.begins_with("."):
					todo.append([f.path, at[1] + 1])
			elif f.name.to_lower().ends_with(".glb"):
				files.append(f)
		await _breath()
	if _stop:
		return
	remember(folder)
	await sort(files)

## Several files picked by hand.
func these(paths: Array) -> void:
	_wait_for("Looking")
	await _breath()
	await sort(paths.map(func(p: String) -> Dictionary: return {path = p, stamp = 0}))

func sort(files: Array) -> void:
	var best := {}  # the same hero twice in the folder: the file made last
	strange = 0
	for i in files.size():
		_line.text = "%d of %d" % [i + 1, files.size()]
		_bar.value = float(i) / files.size()
		await _breath()
		if _stop:
			return
		var who := _who(files[i].path)
		if who.is_empty():
			strange += 1
			continue
		var key: String = desk._key(who.name, who.style)
		if not best.has(key) or files[i].stamp > best[key].stamp:
			best[key] = {key = key, path = files[i].path, stamp = files[i].stamp}
	found = {new = [], changed = [], older = [], same = []}
	var keys := best.keys()
	keys.sort()
	for i in keys.size():
		var k: String = keys[i]
		_line.text = "Comparing %d of %d" % [i + 1, keys.size()]
		_bar.value = float(i) / keys.size()
		await _breath()
		if _stop:
			return
		var ours: String = desk.HEROES.path_join(k + ".glb")
		found["new" if not desk._has(k) else "same" if _equal(best[k].path, ours) else "older" if older(best[k].path, ours) else "changed"].append(best[k])
	_ask()

## The files and folders in a folder: [{name, path, folder, stamp}]; null when it can't be opened.
static func _inside(folder: String) -> Variant:
	if folder.begins_with("content://"):
		return _inside_android(folder)
	var d := DirAccess.open(folder)
	if d == null:
		return null
	var all := []
	for n in d.get_directories():
		if not d.is_link(n):  # it could lead in a circle
			all.append({name = n, path = folder.path_join(n), folder = true, stamp = 0})
	for n in d.get_files():
		all.append({name = n, path = folder.path_join(n), folder = false, stamp = FileAccess.get_modified_time(folder.path_join(n))})
	return all

## Android gives an app no path to a chosen folder, only an address that its own DocumentsContract can list.
static func _inside_android(folder: String) -> Variant:
	var docs: JavaClass = JavaClassWrapper.wrap("android.provider.DocumentsContract")
	var uri: JavaObject = _uri(folder)
	var id := _id(folder)
	var c := _query(docs.buildChildDocumentsUriUsingTree(uri, id))
	if c == null:
		return null
	var all := []
	while all.size() < MANY and c.moveToNext():
		var doc: String = c.getString(0)
		all.append({name = str(c.getString(1)), path = docs.buildDocumentUriUsingTree(uri, doc).toString(),
			folder = c.getString(2) == "vnd.android.document/directory", stamp = int(c.getLong(3))})
	c.close()
	return all

static func _uri(address: String) -> JavaObject:
	return JavaClassWrapper.wrap("android.net.Uri").parse(address)

## The chosen folder itself, or a folder in it: the address says which.
static func _id(address: String) -> String:
	var docs: JavaClass = JavaClassWrapper.wrap("android.provider.DocumentsContract")
	return docs.getDocumentId(_uri(address)) if "/document/" in address else docs.getTreeDocumentId(_uri(address))

static func _query(uri: JavaObject) -> JavaObject:
	var app: JavaObject = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var c: JavaObject = app.getContentResolver().query(uri, PackedStringArray(["document_id", "_display_name", "mime_type", "last_modified"]), "", PackedStringArray(), "", null)
	return null if JavaClassWrapper.get_exception() != null else c

## Is this file from before ours? Its maker writes the day into it (made, beside the name and the faces); with the same day, or none,
## it is the one that lacks poses ours has. When a file came onto the phone says nothing: an old one can be copied today.
static func older(path: String, ours: String) -> bool:
	var a := Hero.told(path)
	var b := Hero.told(ours)
	if a.is_empty() or b.is_empty():
		return false
	if _made(a) != _made(b):
		return _made(a) < _made(b)
	var know := func(j: Dictionary) -> Array: return j.get("animations", []).map(func(x: Dictionary) -> String: return str(x.get("name", "")))
	var its: Array = know.call(a)
	var more: Array = know.call(b)
	return its.size() < more.size() and its.all(func(n: String) -> bool: return n in more)

## Seconds since 1970; 0 in the files from before this was written.
static func _made(json: Dictionary) -> float:
	for n: Dictionary in json.get("nodes", []):
		var x: Variant = n.get("extras")
		if x is Dictionary and x.has("faces") and (x.get("made") is float or x.get("made") is int):
			return x.made
	return 0.0

## Who is in the file, from its first part only: {name, style}, or empty when it isn't a hero.
static func _who(path: String) -> Dictionary:
	var said := Hero.told(path)
	return Hero.who(said.nodes) if said.get("nodes") is Array else {}

static func _equal(a: String, b: String) -> bool:
	var f := FileAccess.open(a, FileAccess.READ)
	var g := FileAccess.open(b, FileAccess.READ)
	if f == null or g == null or f.get_length() != g.get_length():
		return false
	while f.get_position() < f.get_length():
		var p := f.get_buffer(1 << 20)
		if p.is_empty() or p != g.get_buffer(1 << 20):
			return false
	return true

# ---- the folder chosen last

## Android forgets the permission when the app closes, unless it is asked to keep it.
static func remember(folder: String, as_ := FOLDER) -> void:
	if folder.begins_with("content://"):
		Engine.get_singleton("AndroidRuntime").getApplicationContext().getContentResolver().takePersistableUriPermission(_uri(folder), 1)
		JavaClassWrapper.get_exception()  # some places can't be kept: "Scan again" will say so
	var f := FileAccess.open(as_, FileAccess.WRITE)
	if f:
		f.store_var({folder = folder, name = name_of(folder)})

static func forget() -> void:
	if FileAccess.file_exists(FOLDER):
		DirAccess.remove_absolute(FOLDER)

## {folder, name}, or empty when none was chosen yet.
static func last(as_ := FOLDER) -> Dictionary:
	var f := FileAccess.open(as_, FileAccess.READ)
	var d: Variant = f.get_var() if f else null
	return d if d is Dictionary and d.has_all(["folder", "name"]) else {}

static func name_of(folder: String) -> String:
	if not folder.begins_with("content://"):
		return folder.trim_suffix("/").get_file()
	var c := _query(JavaClassWrapper.wrap("android.provider.DocumentsContract").buildDocumentUriUsingTree(_uri(folder), _id(folder)))
	var n := ""
	if c != null:
		if c.moveToFirst():
			n = str(c.getString(1))
		c.close()
	return n if n != "" else "the folder"

# ---- asking

func _ask() -> void:
	step = "asking"
	var n: int = found.new.size()
	var c: int = found.changed.size()
	var o: int = found.older.size()
	var s: int = found.same.size()
	if n + c + o + s == 0:
		_nothing("No hero files there", "Choose the folder that holds the .glb files made for Panel Maker."
			+ (" Android doesn't let apps look in Download itself, only in a folder inside it." if OS.has_feature("android") else ""))
		return
	_clear("Found %d hero file%s" % [n + c + o + s, "" if n + c + o + s == 1 else "s"])
	for l: Array in [[n, NEW, "new", names(found.new)], [c, desk.GOLD, "changed", names(found.changed)], [o, desk.DIM, "older than yours", names(found.older) + ". Yours stay."], [s, desk.DIM, "the same", "nothing to do"]]:
		if l[0] > 0:
			_count(l[0], l[1], l[2], l[3])
	if strange > 0:
		_small("%d other .glb file%s: not for Panel Maker, left alone." % [strange, "" if strange == 1 else "s"])
	if n and c:
		_choice("Add new, update changed", take.bind(found.new + found.changed), true)
		_choice("Only add the new ones", take.bind(found.new))
	elif n:
		_choice("Add the new one" if n == 1 else "Add the new ones", take.bind(found.new), true)
	elif c:
		_choice("Update the changed one" if c == 1 else "Update the changed ones", take.bind(found.changed), true)
	elif o:  # only these: somebody may want them back
		_choice("Keep mine", leave, true)
		_choice("Take the older one" if o == 1 else "Take the older ones", take.bind(found.older))
	if n + c + o == 0 or n + c:
		_choice("Cancel" if n + c else "Good", leave, n + c == 0)
	place()

## "Goblin, Bandit: Joking, Boss fight" when they all have the same styles, else "Goblin (Joking), Bandit". Every day goes without saying.
func names(files: Array) -> String:
	var who := {}
	for f: Dictionary in files:
		who.get_or_add(desk._base(f.key), []).append(desk._style_of(f.key))
	for l: Array in who.values():
		l.sort()
	var styles := func(l: Array) -> String: return ", ".join(l.map(func(s: int) -> String: return desk.STYLES[s]))
	var first: Array = who.values()[0] if who else []
	if who.values().all(func(l: Array) -> bool: return l == first):
		return ", ".join(who.keys()) + ("" if first == [2] or not who else ": " + styles.call(first))
	return ", ".join(who.keys().map(func(b: String) -> String: return b if who[b] == [2] else "%s (%s)" % [b, styles.call(who[b])]))

# ---- taking in

func take(files: Array) -> void:
	if step != "asking":
		return
	step = "taking"
	_clear("Importing")
	_working()
	_choice("Stop", leave)
	place()
	desk._busy = true
	var got := {true: 0, false: 0}  # was it there already?
	var bad := []
	for i in files.size():
		var k: String = files[i].key
		_line.text = "%d of %d: %s%s" % [i + 1, files.size(), desk._base(k), "" if desk._style_of(k) == 2 else ", " + desk.STYLES[desk._style_of(k)]]
		_bar.value = float(i) / files.size()
		await _breath()
		if _stop:
			break
		var had: bool = desk._has(k)
		if await desk.take_in(files[i].path):
			got[had] += 1
		else:
			bad.append(desk._base(k))
	desk._busy = false
	var t := []
	if got[false]: t.append("%d added" % got[false])
	if got[true]: t.append("%d updated" % got[true])
	var said := (", ".join(t) if t else "Nothing imported") + "."
	if bad:
		said += " Not read: %s. Is there room left?" % ", ".join(bad)
	elif _stop:
		said = "Stopped. " + said
	queue_free()
	desk.imported(said)

# ---- looks

func _breath() -> void:
	for i in 2:
		await get_tree().process_frame

func _clear(title: String) -> void:
	for v: VBoxContainer in [_said, _todo]:
		for c in v.get_children():
			v.remove_child(c)
			c.queue_free()
	_title = Label.new()
	_title.text = title
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_font_size_override("font_size", 20)
	_said.add_child(_title)

func _wait_for(title: String) -> void:
	step = "looking"
	_clear(title)
	_working()
	_choice("Cancel", leave)
	place()

func _nothing(title: String, why: String) -> void:
	step = "asking"
	_clear(title)
	_small(why)
	_choice("Choose a folder", func() -> void: leave(); desk.pick_folder(), true)
	_choice("Cancel", leave)
	place()

func _working() -> void:
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12
	_bar.add_theme_stylebox_override("background", desk._flat(desk.CARD, 6, 0))
	_bar.add_theme_stylebox_override("fill", desk._flat(desk.GOLD, 6, 0))
	_said.add_child(_bar)
	_line = _small(" ")

func _small(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", desk.DIM)
	_said.add_child(l)
	return l

func _count(n: int, c: Color, what: String, who: String) -> void:
	var p := PanelContainer.new()
	p.name = what.capitalize().replace(" ", "")
	p.add_theme_stylebox_override("panel", desk._flat(desk.CARD, 12, 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = str(n)
	l.custom_minimum_size.x = 40
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", c)
	h.add_child(l)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	var a := Label.new()
	a.text = what
	var b := Label.new()
	b.text = who
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.max_lines_visible = 2
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", desk.DIM)
	v.add_child(a)
	v.add_child(b)
	h.add_child(v)
	p.add_child(h)
	_said.add_child(p)

func _choice(t: String, do: Callable, gold := false) -> void:
	var b: Button = desk._button(t, do, gold)
	b.custom_minimum_size.y = 48
	_todo.add_child(b)
