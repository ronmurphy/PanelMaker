class_name Page
extends RefCounted
## The web page an AI chat made (with how/how-to-make-a-model.txt) becomes a model: its code builds one, so it has to be run once.
## On Android the system's own web view does that, unseen and cut off from the internet; page/ has the 3D library the page asks for.
## Elsewhere the page opens in the browser, where its button Save GLB works.

const LONGEST := 90.0  ## seconds
const BROWSER := "The page couldn't be read here. Open it in your browser, press Save GLB there, and bring in that file."
const PASTED := "user://pasted.html"  ## what came from the clipboard
const BIT := 400000  ## the model comes over as text, in pieces

var _view: JavaObject
var _heard := ""  ## what the page answered last: the number of the question, ":" and the answer
var _nr := 0
var _got: JavaObject

## A web page, whatever the file is called? (Some chats put it between ``` marks.)
static func is_one(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return is_text(f.get_buffer(4000).get_string_from_ascii()) if f else false

## The same for a text. There may be a little talk before the page, when the chat's whole answer was copied.
static func is_text(t: String) -> bool:
	t = t.left(4000).to_lower()
	return not t.begins_with("gltf") and ("<!doctype html" in t or "<html" in t)

## The page as it is run here: with our 3D library instead of the one online, and page/catch.js before everything else. Only plain letters: Java's text has trouble with others.
static func ready(text: String) -> String:
	var three := {"three" = "stand_in", "three-itself" = "three", "three/addons/controls/OrbitControls.js" = "stand_in",
		"three/addons/exporters/GLTFExporter.js" = "exporter", "three/addons/utils/BufferGeometryUtils.js" = "geometry"}
	var map := {}
	for k: String in three:
		map[k] = "data:text/javascript;base64," + Marshalls.raw_to_base64(FileAccess.get_file_as_bytes("res://page/%s.js" % three[k]))
	var ours := "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; script-src 'unsafe-inline' data: blob:; style-src 'unsafe-inline'; img-src data: blob:; connect-src data: blob:\">" \
		+ "<script>%s</script><script type=\"importmap\">%s</script>" % [FileAccess.get_file_as_string("res://page/catch.js"), JSON.stringify({imports = map})]
	var old := RegEx.create_from_string("(?is)<script[^>]*importmap[^>]*>.*?</script>")
	text = text.substr(maxi(0, text.findn("<html")))
	text = old.sub(text, "", true)
	var head := RegEx.create_from_string("(?i)<head[^>]*>").search(text)
	text = text.insert(head.get_end(), ours) if head else ours + text
	return _plain("<!DOCTYPE html>" + text)

static func _plain(t: String) -> String:
	var strange := RegEx.create_from_string("[^\\x00-\\x7f]")
	var out := PackedStringArray()
	var at := 0
	for m in strange.search_all(t):
		out.append(t.substr(at, m.get_start() - at))
		var c := m.get_string().unicode_at(0)
		out.append("\\u%04x" % c if c < 0x10000 else "\\u%04x\\u%04x" % [0xd800 + ((c - 0x10000) >> 10), 0xdc00 + ((c - 0x10000) & 0x3ff)])
		at = m.get_end()
	out.append(t.substr(at))
	return "".join(out)

## The model in the page: {bytes}, or {wrong} in plain words, with {say} when the AI chat can repair it.
func model(path: String, tree: SceneTree) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if not "GLTFExporter" in text:
		return {wrong = "There is no 3D model in that page. \"How to make one\" shows how to get one."}
	var end := text.rfindn("</html>")
	if end < 0:
		return {wrong = "That page isn't whole. I copied what to tell the AI chat: paste it there, then bring in the new page.", say = "The page isn't whole. Please give me all of it again, down to the very last line."}
	text = text.left(end + 7)  # without what the chat says after it
	if not OS.has_feature("android"):
		OS.shell_open(ProjectSettings.globalize_path(path))
		return {wrong = "The page is in your browser now. Press Save GLB there, then bring in the file it saves."}
	if JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < 26:  # method handles came with Android 8
		return {wrong = BROWSER}
	_on_screen_thread(_open.bind(ready(text)))
	var bytes := PackedByteArray()
	var said := ""
	var until := Time.get_ticks_msec() + LONGEST * 1000
	while Time.get_ticks_msec() < until:
		said = await _ask("PM.data ? '=' + PM.data.length : PM.wrong && '!' + PM.wrong", tree)
		if said != "":
			break
		await tree.create_timer(0.3).timeout
	if said.begins_with("="):
		var all := PackedStringArray()
		for i in range(0, said.to_int(), BIT):
			all.append(await _ask("PM.data.slice(%d, %d)" % [i, i + BIT], tree))
		bytes = Marshalls.base64_to_raw("".join(all))
	_on_screen_thread(_close)
	until = Time.get_ticks_msec() + 3000
	while _view and Time.get_ticks_msec() < until:  # or it stays behind when this is gone
		await tree.process_frame
	if not bytes.is_empty():
		return {bytes = bytes}
	if said.begins_with("!"):
		return {wrong = "The page has a mistake. I copied what to tell the AI chat: paste it there, then bring in the new page.",
			say = "The page has a mistake: %s. Please repair build() and give me the whole page again." % said.substr(1).trim_prefix("Uncaught ").trim_suffix(".")}
	return {wrong = BROWSER}

## What a piece of code says inside the page, "" while there is no answer. A busy page may answer late, when the next question is out already: they have numbers.
func _ask(code: String, tree: SceneTree) -> String:
	_nr += 1
	_on_screen_thread(_say.bind("'%d:' + (window.PM ? %s : '')" % [_nr, code]))
	var until := Time.get_ticks_msec() + 8000
	while not _heard.begins_with("%d:" % _nr) and Time.get_ticks_msec() < until:
		await tree.process_frame
	return _heard.substr(_heard.find(":") + 1) if _heard.begins_with("%d:" % _nr) else ""

# ---- on Android's own thread, the only one that may touch a web view

func _on_screen_thread(do: Callable) -> void:
	var android := Engine.get_singleton("AndroidRuntime")
	android.getActivity().runOnUiThread(android.createRunnableFromGodotCallable(do))

func _open(html: String) -> void:
	_got = JavaClassWrapper.create_sam_callback("android.webkit.ValueCallback", _hear)
	_view = JavaClassWrapper.wrap("android.webkit.WebView").WebView(Engine.get_singleton("AndroidRuntime").getActivity())
	if _view == null:
		return
	_view.setWebViewClient(JavaClassWrapper.wrap("android.webkit.WebViewClient").WebViewClient())  # or a link in it would open the browser
	_setting("setBlockNetworkLoads", true)
	_setting("setAllowFileAccess", false)
	_setting("setAllowContentAccess", false)
	_setting("setJavaScriptEnabled", true)
	_view.loadDataWithBaseURL("https://page.invalid/", html, "text/html", "utf-8", "about:blank")

## One of the web view's settings. Their class belongs to the web view's own package, where Godot can't look, so Java's method handles call it;
## and as Godot can't hand those a true or a false, Java makes it: "is this there?" is always true, "is it missing?" always false.
func _setting(what: String, on: bool) -> void:
	var classes := JavaClassWrapper.wrap("java.lang.Class")
	var types := JavaClassWrapper.wrap("java.lang.invoke.MethodType")
	var handles := JavaClassWrapper.wrap("java.lang.invoke.MethodHandles")
	var truth: JavaObject = JavaClassWrapper.wrap("java.lang.Boolean").TYPE
	var settings: JavaObject = classes.forName("android.webkit.WebSettings")
	var look: JavaObject = handles.publicLookup()
	var get_them: JavaObject = look.findVirtual(classes.forName("android.webkit.WebView"), "getSettings", types.methodType(settings))
	var set_it: JavaObject = look.findVirtual(settings, what, types.methodType(JavaClassWrapper.wrap("java.lang.Void").TYPE, truth))
	var answer: JavaObject = look.findStatic(classes.forName("java.util.Objects"), "nonNull" if on else "isNull", types.methodType(truth, classes.forName("java.lang.Object")))
	var both: JavaObject = JavaClassWrapper.wrap("java.util.ArrayList").ArrayList()
	both.add(_view)
	both.add(_view)
	handles.filterArguments(handles.filterArguments(set_it, 0, [get_them]), 1, [answer]).invokeWithArguments(both)

func _say(code: String) -> void:
	if _view:
		_view.evaluateJavascript(code, _got)

func _hear(said: Variant) -> void:
	(func() -> void:
		var words: Variant = JSON.parse_string(str(said))
		_heard = words if words is String else "").call_deferred()

func _close() -> void:
	if _view:
		_view.destroy()
	_view = null
