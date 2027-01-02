class_name Web
extends Node
## Characters, objects and places from the app's page on GitHub, tapped on the pages Add and Place, and the news that there is a newer Panel Maker (update.gd asks).
## The app sends nothing: it only reads three small lists when it opens (the one with the newest version also when somebody comes back), and gets what somebody taps.
## After "--": "web=off" stays off the internet, "web=http://127.0.0.1:8000/" reads from there (test/web.sh).

signal moved  ## more of somebody is here
signal over(who: String, wrong: String)  ## somebody is here, or what went wrong

## Those who are on that page, for when there is no list yet: "Panel Friends" on the page Add. Everybody else came from a file: "Your Models".
const FRIENDS := ["Goblin", "Skeleton", "Calico", "Bandit", "Ginger", "Se'rah", "Kheldar", "Zombie", "Owlbear", "Wolf", "Dire Wolf", "Winter Wolf", "Mimic",
	"Red Dragon Wyrmling", "Fighter", "Cleric", "Rogue", "Wizard", "Barbarian", "Paladin", "Ranger", "Bard", "Druid", "Monk", "Sorcerer", "Warlock", "Tinkerer", "Dragonborn", "Haf"]
const FROM := "https://github.com/ronmurphy/PanelMaker/releases/"
const LIST := "user://web.json"  ## the list as it was last, for when there is no internet
const MORE := "user://more.json"  ## and the second one: objects, places, and characters that are models like people's own (mine.gd). Apps before 0.2.29 don't know it
const GOT := "user://got.dat"  ## name -> which zip they came from, to see that there is a newer one
const PART := "user://web.part"
const ONE := "user://web.glb"
const QUIET := 25.0  ## seconds without a byte: the download has broken off

static var pauses := [1.0, 3.0, 5.0]  ## seconds until the list is asked for again

var desk: Control  ## main.gd
var from := FROM
var on := true
var trying := false  ## a made-up address: a test, also on a PC
var looking := false
var people: Array = []  ## [{name, type, zip, size, sha256, files, face}]
var extras: Array = []  ## [{name, kind, zip, size, sha256, face, light}]: kind is character, thing or place, light a place's own
var faces := {}  ## name -> [the picture, the same in gray]
var now := ""  ## who is on the way
var part := 0.0  ## how much of them is here
var knocking := false  ## somebody is here and waits for the page to finish its picture
var queue: Array[String] = []
var starts_in := ""  ## a place somebody waits for, to start a new panel in
var _coming := []  ## they were tapped: they walk in
var _got := {}
var _running := false

func _init(desk_: Control) -> void:
	desk = desk_
	for a in OS.get_cmdline_user_args():
		if a == "web=off":
			on = false
		elif a.begins_with("web="):
			from = a.trim_prefix("web=")
			trying = true
	if not on:
		return
	for f: String in [PART, ONE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var g := FileAccess.open(GOT, FileAccess.READ)
	var d: Variant = g.get_var() if g else null
	_got = d if d is Dictionary else {}
	if FileAccess.file_exists(LIST):
		_read(FileAccess.get_file_as_string(LIST))
	if FileAccess.file_exists(MORE):
		_read_more(FileAccess.get_file_as_string(MORE))

## There are characters to show.
func here() -> bool:
	return not people.is_empty()

func look() -> void:
	if not on or looking:
		return
	looking = true
	desk.far_changed()
	var since := Time.get_ticks_msec()
	var t := await text(from + "download/characters/characters.json")
	for wait: float in pauses:  # right after the start there may be no internet yet
		if t == "" and Time.get_ticks_msec() - since < 15000:
			await get_tree().create_timer(wait).timeout
			t = await text(from + "download/characters/characters.json")
	var more := await text(from + "download/more/more.json") if t != "" else ""
	looking = false
	var sums := func() -> Array: return (people + extras).map(func(p: Dictionary) -> String: return p.sha256)
	var was: Array = sums.call()
	if t != "" and _read(t):
		_keep(LIST, t)
	if more != "" and _read_more(more):
		_keep(MORE, more)
	if was.is_empty() or was != sums.call():
		desk.far_changed()

static func _keep(to: String, t: String) -> void:
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f:
		f.store_string(t)

func _read(t: String) -> bool:
	var j := JSON.new()
	if j.parse(t) != OK or not j.data is Dictionary or int(j.data.get("version", 0)) != 1 or not j.data.get("characters") is Array:
		return false  # a list from later on, for a newer app
	var all := []
	for p: Variant in j.data.characters:
		if not (p is Dictionary and p.has_all(["name", "zip", "size", "sha256", "files", "face"])):
			continue
		if _face(p):
			all.append(p)
	people = all
	return true

func _read_more(t: String) -> bool:
	var j := JSON.new()
	if j.parse(t) != OK or not j.data is Dictionary or int(j.data.get("version", 0)) != 1 or not j.data.get("more") is Array:
		return false
	extras = j.data.more.filter(func(p: Variant) -> bool:
		return p is Dictionary and p.has_all(["name", "kind", "zip", "size", "sha256", "face"]) and Mine.KINDS.has(p.kind) and _face(p))
	return true

## The picture of a card, and the same in gray.
func _face(p: Dictionary) -> bool:
	var i := Image.new()
	if i.load_webp_from_buffer(Marshalls.base64_to_raw(p.face)) != OK:
		return false
	var gray := i.duplicate() as Image
	gray.convert(Image.FORMAT_L8)
	gray.convert(Image.FORMAT_RGBA8)
	gray.adjust_bcs(0.72, 0.8, 1.0)
	faces[p.name] = [ImageTexture.create_from_image(i), ImageTexture.create_from_image(gray)]
	return true

## Who can be got: not here yet, or here from an older zip. Or which places, or objects.
func waiting(kind := "character") -> Array:
	return ((people if kind == "character" else []) + extras.filter(func(p: Dictionary) -> bool: return p.kind == kind)).filter(func(p: Dictionary) -> bool: return not _here(p.name) or newer(p))

## What of the page is here now.
func got(kind: String) -> Array:
	return ((people if kind == "character" else []) + extras.filter(func(p: Dictionary) -> bool: return p.kind == kind)).filter(func(p: Dictionary) -> bool: return _here(p.name))

func forget(who: String) -> void:
	_got.erase(who)
	_note()

func _note() -> void:
	var g := FileAccess.open(GOT, FileAccess.WRITE)
	if g:
		g.store_var(_got)

## What the lists say of this name; {} when nothing.
func listed(who: String) -> Dictionary:
	for p: Dictionary in people + extras:
		if p.name == who:
			return p
	return {}

func _one(who: String) -> Dictionary:
	return (people + extras).filter(func(p: Dictionary) -> bool: return p.name == who)[0]

func newer(p: Dictionary) -> bool:
	return _here(p.name) and _got.has(p.name) and _got[p.name] != p.sha256

func _here(who: String) -> bool:
	return desk._any_style(desk._key(who, 2)) != "" or Mine.has(Mine.key_of_ours(who))

static func mb(bytes: float) -> String:
	return "%d MB" % maxi(1, roundi(bytes / 1e6))

# ---- getting them

func want(who: String, come := true) -> void:
	if who == now or who in queue:
		return
	queue.append(who)
	if come:
		_coming.append(who)
	desk.far_moved()
	if not _running:
		_run()

func want_all(kind := "character") -> void:
	for p: Dictionary in waiting(kind):
		want(p.name, false)

func _run() -> void:
	_running = true
	var came := 0
	var kinds := {}  # of those who wait to be tapped
	while not queue.is_empty():
		now = queue.pop_front()
		part = 0.0
		desk.far_moved()
		moved.emit()
		var who := now
		var its := _one(who)
		var kind: String = its.get("kind", "character")
		var wrong := await _bring(its)
		now = ""
		if wrong != "":
			queue.clear()
			_coming.clear()
			desk.far_changed()
			desk.tell(wrong, 7)
			over.emit(who, wrong)
			break
		desk.far_changed()
		over.emit(who, "")
		if who == starts_in:  # a new panel begins there (again.gd)
			starts_in = ""
		elif who in _coming and desk.can_come(kind):
			desk.tell("")
			match kind if its.has("kind") else "":
				"": await desk.add(desk._any_style(desk._key(who, 2)))
				"character": await desk.add(Mine.key_of_ours(who))
				"thing": desk.add_thing(Mine.key_of_ours(who))
				"place": desk.set_place(Mine.key_of_ours(who))
		else:
			came += 1
			kinds[kind] = who
		if came > 0 and queue.is_empty():
			desk.tell(_ready_now(came, kinds), 5)
		_coming.erase(who)
	_running = false

static func _ready_now(many: int, kinds: Dictionary) -> String:
	if kinds.size() > 1:
		return "%d downloads are ready." % many
	var last: String = kinds.values()[0]
	match kinds.keys()[0]:
		"place": return "%s is ready. It's with the places." % last if many == 1 else "%d places are ready. Tap one to go there." % many
		"thing": return "%s is ready. Tap to put it in the scene." % last if many == 1 else "%d objects are ready. Tap one to put it in the scene." % many
	return "%s is ready. Tap to bring them in." % last if many == 1 else "%d characters are ready. Tap somebody." % many

## One zip: fetched, checked, taken in file by file. What went wrong, or "".
func _bring(p: Dictionary) -> String:
	var wrong := await file(from + ("download/more/" if p.has("kind") else "download/characters/") + str(p.zip).get_file(), PART, p.size, p.sha256, func(x: float) -> void:
		part = x
		desk.far_moved()
		moved.emit())
	if wrong != "":
		return wrong
	var z := ZIPReader.new()
	if z.open(PART) != OK:
		return "%s didn't arrive whole. Tap to try again." % p.name
	for f: Dictionary in p.get("files", [{name = z.get_files()[0] if z.get_files() else ""}]):
		knocking = true
		while desk._busy or (is_instance_valid(desk._import) and not (desk._import is Again and p.get("kind") == "place")) or is_instance_valid(desk._clone) or (is_instance_valid(desk._tale) and (desk._tale.working or not desk._tale.resting)):
			await get_tree().process_frame
		knocking = false
		var whole := true
		if not p.has("kind"):
			var out := FileAccess.open(ONE, FileAccess.WRITE)
			whole = out != null and out.store_buffer(z.read_file(f.name))
			if out:
				out.close()
		desk._busy = true
		if whole and p.has("kind"):
			whole = await desk.take_ours(p, z.read_file(f.name))
		elif whole:
			whole = await desk.take_in(ONE)
		desk._busy = false
		if not whole:
			wrong = "%s doesn't fit. Is there room left on this device?" % p.name
			break
	z.close()
	for f: String in [PART, ONE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	if wrong == "":
		_got[p.name] = p.sha256
		_note()
	return wrong

# ---- the internet

## A small text, or "" when it can't be had.
func text(url: String) -> String:
	var r := HTTPRequest.new()
	r.timeout = 15
	r.body_size_limit = 4_000_000
	add_child(r)
	var t := ""
	if r.request(url) == OK:
		var a: Array = await r.request_completed
		if a[0] == HTTPRequest.RESULT_SUCCESS and a[1] == 200:
			t = (a[3] as PackedByteArray).get_string_from_utf8()
	r.queue_free()
	return t

## A big file, checked. What went wrong, or "". `moved` hears how much is here; when it answers true, that's enough.
func file(url: String, to: String, size: int, sha: String, moved: Callable) -> String:
	var r := HTTPRequest.new()
	r.use_threads = true
	r.download_chunk_size = 1 << 17
	r.download_file = to
	add_child(r)
	var done := []
	r.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void: done.assign([result, code]))
	var wrong := "" if r.request(url) == OK else "No internet? Try again in a moment."
	var had := 0
	var since := Time.get_ticks_msec()
	while wrong == "" and done.is_empty():
		await get_tree().create_timer(0.1).timeout
		var n := r.get_downloaded_bytes()
		if n != had:
			had = n
			since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - since > QUIET * 1000:
			wrong = "The download stopped. Try again in a moment."
		if moved.call(clampf(float(n) / maxi(1, size), 0, 1)) == true:
			wrong = "Stopped."
	if done.is_empty():
		r.cancel_request()
	elif done[0] == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR or done[0] == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN:
		wrong = "It doesn't fit. Is there room left on this device?"
	elif done[0] != HTTPRequest.RESULT_SUCCESS:
		wrong = "No internet? Try again in a moment."
	elif done[1] != 200:
		wrong = "It can't be had right now. Try again later."
	elif FileAccess.get_sha256(to) != sha:
		wrong = "It didn't arrive whole. Try again."
	r.queue_free()
	if wrong != "" and FileAccess.file_exists(to):
		DirAccess.remove_absolute(to)
	return wrong
