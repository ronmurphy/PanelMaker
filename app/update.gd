class_name Update
extends Import
## "A new Panel Maker is here": asked when the app opens, or when somebody comes back to it after a while. Yes gets the APK and checks it, a copy goes into Download/Panel Maker,
## and "Open the folder" shows it in Android's Files: a tap there installs it. The app never installs anything itself: with the
## permission for that (REQUEST_INSTALL_PACKAGES) Google Play Protect calls an app harmful (DroidACP found out, and how to do it instead).
## After the update both copies go. Not now: asked again a day later.

const APK := "user://PanelMaker.apk"
const LATER := "user://later.dat"  ## {version, at}
const SHARED := "user://shared.dat"  ## {version, uri}: the copy in Download/Panel Maker
const PAGE := "https://github.com/ronmurphy/PanelMaker/releases/latest"

static var pauses := [4.0, 15.0]  ## seconds until the next try: a device that just woke up, or an app just brought back, has no internet yet
static var _looking := false
static var _looked := 0.0  ## when GitHub answered last
static var _told := ""  ## the version asked about since the app started: coming back doesn't ask again

var news := {}  ## {version, size, sha256, notes}

static func mine() -> String:
	return ProjectSettings.get_setting("application/config/version", "0")

## Is a newer than b? "0.10.0" is newer than "0.9.1".
static func newer(a: String, b: String) -> bool:
	for i in 3:
		var x := int(a.get_slice(".", i)) if a.get_slice_count(".") > i else 0
		var y := int(b.get_slice(".", i)) if b.get_slice_count(".") > i else 0
		if x != y:
			return x > y
	return false

## Looks once, and asks when there is something. back: somebody came back to the app, and it looks again if the last time is a while ago.
static func look(desk_: Control, back := false) -> void:
	if _looking or (back and absf(Time.get_unix_time_from_system() - _looked) < 900):
		return
	_looking = true
	await _look(desk_, back)
	_looking = false

static func _look(desk_: Control, back: bool) -> void:
	var web: Web = desk_.web
	_tidy()
	if not web.on or not (OS.has_feature("android") or web.trying):
		return
	var j := JSON.new()
	var t := await web.text(web.from + "latest/download/version.json")
	for wait: float in pauses:
		if t == "":
			await desk_.get_tree().create_timer(wait).timeout
			t = await web.text(web.from + "latest/download/version.json")
	if j.parse(t) != OK or not j.data is Dictionary or not j.data.has_all(["version", "size", "sha256"]):
		return
	_looked = Time.get_unix_time_from_system()
	if back and _told == str(j.data.version):
		return
	if not newer(str(j.data.version), mine()):
		if FileAccess.file_exists(APK):  # it's this one, installed
			DirAccess.remove_absolute(APK)
		return
	var f := FileAccess.open(LATER, FileAccess.READ)
	var l: Variant = f.get_var() if f else null
	if l is Dictionary and l.get("version") == j.data.version and absf(Time.get_unix_time_from_system() - l.get("at", 0.0)) < 72000:
		return
	while desk_._busy or not desk_._awake or web._running or is_instance_valid(desk_._import) or is_instance_valid(desk_._clone) or is_instance_valid(desk_._tale):
		await desk_.get_tree().create_timer(0.5).timeout
	var u := Update.new(desk_)
	u.news = j.data
	_told = str(j.data.version)
	desk_._import = u
	desk_.add_child(u)
	if u._whole():
		u.ready_()
	else:
		u.ask()

func _whole() -> bool:
	return FileAccess.file_exists(APK) and FileAccess.get_sha256(APK) == news.sha256

func ask() -> void:
	step = "asking"
	_clear("A new Panel Maker is here!")
	_small("Version %s, %s. Your comics and characters stay." % [news.version, Web.mb(news.size)])
	if str(news.get("notes", "")) != "":
		_small(news.notes)
	_choice("Yes, download it", fetch, true)
	_choice("Not now", later)
	place()

func fetch() -> void:
	step = "taking"
	_stop = false
	_clear("Downloading")
	_working()
	_line.text = "0 of %s" % Web.mb(news.size)
	_choice("Stop", leave)
	place()
	var wrong: String = await desk.web.file(desk.web.from + "download/v%s/PanelMaker.apk" % news.version, APK, news.size, news.sha256, func(x: float) -> bool:
		_bar.value = x
		_line.text = "%d of %s" % [roundi(x * news.size / 1e6), Web.mb(news.size)]
		return _stop)
	if _stop:
		step = "asking"
		leave()
	elif wrong != "":
		step = "asking"
		_clear("That didn't work")
		_small(wrong)
		_choice("Try again", fetch, true)
		_choice("Not now", leave)
		place()
	else:
		ready_()

func ready_() -> void:
	step = "asking"
	var there := _share()
	_clear("The new version is here!")
	if there:
		_small("1. Tap Open the folder.\n2. Tap the file there: %s\n3. Tap Update." % _file())
		_small("The first time, Android asks to allow installing from Files. A grown-up can switch that on. Your comics and characters stay.")
		_choice("Open the folder", open_folder, true)
	else:
		_small("On this device it comes from the Panel Maker page: download PanelMaker.apk there and tap it. Your comics and characters stay.")
		_choice("Open the page", func() -> void: OS.shell_open(PAGE), true)
	_choice("Later", leave)
	place()

func _file() -> String:
	return "PanelMaker-%s.apk" % news.version

## Android's Files, in the folder with nothing but the new version in it.
func open_folder() -> void:
	desk.keep()
	if not OS.has_feature("android"):
		return
	if not _share():  # thrown away meanwhile, and no room for another
		desk.tell("It isn't in the folder any more. Close the app, open it again and try once more.", 8)
		return
	var where: JavaObject = JavaClassWrapper.wrap("android.provider.DocumentsContract").buildDocumentUri("com.android.externalstorage.documents", "primary:Download/Panel Maker")
	var wish: JavaObject = JavaClassWrapper.wrap("android.content.Intent").Intent("android.intent.action.VIEW")
	wish.setDataAndType(where, "vnd.android.document/directory")
	wish.addFlags(0x10000000)  # FLAG_ACTIVITY_NEW_TASK
	Engine.get_singleton("AndroidRuntime").getApplicationContext().startActivity(wish)
	if JavaClassWrapper.get_exception() != null:
		desk.tell("Open your files app: it's in Download, Panel Maker, and is called %s." % _file(), 12)

## A copy where people can get to it. Without a permission an app may add files to Download only since Android 10.
func _share() -> bool:
	if not OS.has_feature("android"):
		return true
	var s := _shared()
	if s.get("version") == news.version and _length(s.uri) == int(news.size):
		return true
	_unshare()
	if JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < 29:
		return false
	var about: JavaObject = JavaClassWrapper.wrap("android.content.ContentValues").ContentValues()
	about.put("_display_name", _file())
	about.put("mime_type", "application/vnd.android.package-archive")
	about.put("relative_path", "Download/Panel Maker")
	var all: JavaObject = JavaClassWrapper.wrap("android.provider.MediaStore$Downloads").getContentUri("external")
	var uri: JavaObject = Engine.get_singleton("AndroidRuntime").getApplicationContext().getContentResolver().insert(all, about)
	if JavaClassWrapper.get_exception() != null or uri == null:
		return false
	var k := FileAccess.open(SHARED, FileAccess.WRITE)
	if k:
		k.store_var({version = news.version, uri = uri.toString()})
		k.close()
	var from := FileAccess.open(APK, FileAccess.READ)
	var to := FileAccess.open(uri.toString(), FileAccess.WRITE)
	while from and to and from.get_position() < from.get_length() and to.get_error() == OK:
		to.store_buffer(from.get_buffer(1 << 20))
	if to:
		to.close()
	if _length(uri.toString()) == int(news.size):
		return true
	_unshare()
	return false

static func _length(uri: String) -> int:
	var f := FileAccess.open(uri, FileAccess.READ)
	return f.get_length() if f else -1

static func _shared() -> Dictionary:
	var f := FileAccess.open(SHARED, FileAccess.READ)
	var s: Variant = f.get_var() if f else null
	return s if s is Dictionary and s.has_all(["version", "uri"]) else {}

static func _unshare() -> void:
	var s := _shared()
	if s and OS.has_feature("android"):
		Engine.get_singleton("AndroidRuntime").getApplicationContext().getContentResolver().delete(JavaClassWrapper.wrap("android.net.Uri").parse(s.uri), "", PackedStringArray())
		JavaClassWrapper.get_exception()  # gone already
	if FileAccess.file_exists(SHARED):
		DirAccess.remove_absolute(SHARED)

## Installed: neither copy is needed any more.
static func _tidy() -> void:
	var s := _shared()
	if s and not newer(str(s.version), mine()):
		_unshare()
		if FileAccess.file_exists(APK):
			DirAccess.remove_absolute(APK)

func later() -> void:
	var f := FileAccess.open(LATER, FileAccess.WRITE)
	if f:
		f.store_var({version = news.version, at = Time.get_unix_time_from_system()})
	leave()
