class_name Mine
extends RefCounted
## "Your Models": characters, objects and places people brought in themselves, kept in the app's own folder, on this device only.
## Each has a key that begins with "+" ("+Fox"), used wherever a panel names a character, a kind of object or a place. guest.gd reads the files.

const DIR := "user://mine"
const BOOK := "user://mine/mine.json"
const KINDS := {character = "Character", thing = "Object", place = "Place"}
## The light a place of theirs is made in: a clear day, for a room as well.
const DAY := {day = true, sky = "8fc9f0", soft = ["e2ecff", 0.40], sun = [-44, 28, "fff2e0", 0.62], back = [165, "ffffff", 0.16], lamps = []}

static var _book := {}  ## key -> {name, kind, size}
static var _open := false
static var _pics := {}
static var _meshes := {}

static func all() -> Dictionary:
	if not _open:
		_open = true
		var j := JSON.new()
		if FileAccess.file_exists(BOOK) and j.parse(FileAccess.get_file_as_string(BOOK)) == OK and j.data is Dictionary:
			for k: Variant in j.data:
				var m: Variant = j.data[k]
				if k is String and k.begins_with("+") and k == _plain(k) and m is Dictionary and KINDS.has(m.get("kind")) and FileAccess.file_exists(file(k)):
					var s: Variant = m.get("size", 1.0)
					_book[k] = {name = str(m.get("name", k.substr(1))), kind = m.kind, size = clampf(s if s is float else 1.0, 0.25, 4.0)}
	return _book

static func of(kind: String) -> Array:
	return all().keys().filter(func(k: String) -> bool: return _book[k].kind == kind)

static func has(key: String, kind := "") -> bool:
	return key.begins_with("+") and all().has(key) and (kind == "" or _book[key].kind == kind)

static func title(key: String) -> String:
	return all()[key].name if has(key) else key.trim_prefix("+")

static func file(key: String) -> String:
	return DIR.path_join(key.substr(1) + ".glb")

static func png(key: String) -> String:
	return DIR.path_join(key.substr(1) + ".png")

static func picture(key: String) -> Texture2D:
	if not _pics.has(key) and FileAccess.file_exists(png(key)):
		_pics[key] = ImageTexture.create_from_image(Image.load_from_file(png(key)))
	return _pics.get(key)

static func keep_picture(key: String, im: Image) -> void:
	im.save_png(png(key))
	_pics.erase(key)

## The model as a person of the panel, null when its file is no good any more.
static func hero(key: String) -> Hero:
	var got := Guest.read(file(key)) if has(key, "character") else {wrong = ""}
	return null if got.has("wrong") else Guest.hero(got, _book[key].size, title(key))

## The model as one mesh, for an object or a place; null when its file is no good any more.
static func mesh(key: String) -> ArrayMesh:
	if not _meshes.has(key):
		var got := Guest.read(file(key)) if has(key) else {wrong = ""}
		if got.has("wrong"):
			return null
		if _meshes.size() > 24:  # a place can be heavy: only what is used now
			_meshes.clear()
		_meshes[key] = Guest.whole(got, _book[key].kind, _book[key].size)
	return _meshes[key]

## A file becomes one of theirs; its key, or "" when there is no room for it.
static func keep(path: String, name_: String, kind: String, size: float) -> String:
	all()
	DirAccess.make_dir_recursive_absolute(DIR)
	var plain := "+" + _plain(name_).strip_edges()
	if plain == "+":
		plain = "+" + KINDS[kind]
	var key := plain
	var nr := 2
	while _book.has(key) or FileAccess.file_exists(file(key)):
		key = "%s %d" % [plain, nr]
		nr += 1
	if DirAccess.copy_absolute(path, file(key)) != OK:
		DirAccess.remove_absolute(file(key))
		return ""
	_book[key] = {name = name_, kind = kind, size = size}
	if not _write():
		_book.erase(key)
		DirAccess.remove_absolute(file(key))
		return ""
	return key

static func change(key: String, name_: String, size: float) -> void:
	if has(key):
		_book[key].name = name_
		_book[key].size = size
		_meshes.erase(key)
		_write()

static func remove(key: String) -> void:
	if has(key):
		_book.erase(key)
		_write()
		_meshes.erase(key)
		_pics.erase(key)
		for f in [file(key), png(key)]:
			DirAccess.remove_absolute(f)

## Written beside the old one first: the device may go off at any moment.
static func _write() -> bool:
	var f := FileAccess.open(BOOK + ".new", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(_book, "\t", false)):
		return false
	f.close()
	return DirAccess.rename_absolute(BOOK + ".new", BOOK) == OK

static func _plain(n: String) -> String:
	return ("+" if n.begins_with("+") else "") + n.trim_prefix("+").validate_filename().replace("@", "").replace("~", "").replace("+", "").replace("..", "").left(40)
