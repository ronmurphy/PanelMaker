class_name Update
extends Import
## "A new Panel Maker is here": asked once when the app opens. Yes gets the APK, Tap to install hands it to Android, which asks
## for itself (and the first time sends a grown-up to the setting that allows it). Not now: asked again a day later.

const APK := "user://PanelMaker.apk"
const LATER := "user://later.dat"  ## {version, at}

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

## Looks once, and asks when there is something.
static func look(desk_: Control) -> void:
	var web: Web = desk_.web
	if not web.on or not (OS.has_feature("android") or web.trying):
		return
	var j := JSON.new()
	if j.parse(await web.text(web.from + "latest/download/version.json")) != OK or not j.data is Dictionary or not j.data.has_all(["version", "size", "sha256"]):
		return
	if not newer(str(j.data.version), mine()):
		if FileAccess.file_exists(APK):  # it's this one, installed
			DirAccess.remove_absolute(APK)
		return
	var f := FileAccess.open(LATER, FileAccess.READ)
	var l: Variant = f.get_var() if f else null
	if l is Dictionary and l.get("version") == j.data.version and absf(Time.get_unix_time_from_system() - l.get("at", 0.0)) < 72000:
		return
	while desk_._busy or not desk_._awake or web._running or is_instance_valid(desk_._import) or is_instance_valid(desk_._clone):
		await desk_.get_tree().create_timer(0.5).timeout
	var u := Update.new(desk_)
	u.news = j.data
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
	_clear("Ready to install")
	_small("Version %s. Your comics and characters stay." % news.version)
	if not _allowed():
		_small("The first time, Android asks to allow installing from Panel Maker. A grown-up can switch that on, then come back here and tap again.")
	_choice("Tap to install", install, true)
	_choice("Later", leave)
	place()

func install() -> void:
	desk.keep()
	if OS.shell_open(ProjectSettings.globalize_path(APK)) != OK:
		desk.tell("Android didn't open it. The new version is also on the Panel Maker page on GitHub.", 8)

func _allowed() -> bool:
	if not OS.has_feature("android"):
		return true
	var app: JavaObject = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var yes: Variant = app.getPackageManager().canRequestPackageInstalls()  # not there before Android 8
	return JavaClassWrapper.get_exception() != null or (yes != null and int(yes) != 0)  # Godot gives a number here

func later() -> void:
	var f := FileAccess.open(LATER, FileAccess.WRITE)
	if f:
		f.store_var({version = news.version, at = Time.get_unix_time_from_system()})
	leave()
