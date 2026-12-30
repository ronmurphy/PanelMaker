class_name Pack
extends RefCounted
## A zip with models in it, brought in like one: which ones there are, and each as a .glb. Nothing is unpacked before its size is known.

const COPY := "user://pack.zip"  ## ours while it is worked on: on Android the picked one may be anywhere, and gone again
const MOST := 60
const LARGEST := 600_000_000
const IDLE := ["meshy", "ai", "animate", "animated", "animation", "animations", "all", "withskin", "skin", "rigged", "texture", "textured", "glb", "gltf", "model", "models", "scene", "untitled",
	"download", "export", "final", "character", "biped", "output", "mesh", "tripo", "sketchfab", "mixamo", "copy", "fps"]  ## words in a file's name that aren't a name

var files := []  ## what is still to come: [{file, name}], name a guess
var many := 0
var nr := 0  ## which one is out now

## A zip, whatever the file is called?
static func is_one(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_32() == 0x04034b50

## Takes the zip's models in hand. What is wrong with it, or "".
func take(path: String) -> String:
	var from := FileAccess.open(path, FileAccess.READ)
	if from == null:
		return "That file couldn't be opened."
	if from.get_length() > LARGEST:
		return "That zip is too big: %d MB. Bring its models in one by one." % (from.get_length() / 1_000_000)
	var to := FileAccess.open(COPY, FileAccess.WRITE)
	var left := from.get_length()
	while left > 0 and to:
		var bit := from.get_buffer(mini(left, 4_000_000))
		if bit.is_empty() or not to.store_buffer(bit):
			to.close()
			done()
			return "That zip couldn't be read. Is there room left on this device?"
		left -= bit.size()
	if to == null:
		return "That zip couldn't be read. Is there room left on this device?"
	to.close()
	var large := 0
	for e: Dictionary in _table(COPY):
		var n: String = e.file.get_file()
		if n.to_lower().ends_with(".glb") and not n.begins_with(".") and not "__MACOSX" in e.file:
			if e.size > Guest.MOST_BYTES:
				large += 1
			elif files.size() < MOST:
				files.append({file = e.file, name = named(n)})
	files.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.file.naturalnocasecmp_to(b.file) < 0)
	many = files.size()
	if many:
		return ""
	done()
	return "The model in that zip is too big. Ask for one with fewer triangles." if large else "There is no 3D model in that zip. It needs a .glb file inside."

## The next one becomes the file `to`; its name, or null when it can't be read.
func next(to: String) -> Variant:
	var one: Dictionary = files.pop_front()
	nr += 1
	var z := ZIPReader.new()
	if z.open(COPY) != OK:
		return null
	var bytes := z.read_file(one.file)
	z.close()
	var f := FileAccess.open(to, FileAccess.WRITE)
	return one.name if f and not bytes.is_empty() and f.store_buffer(bytes) else null

func done() -> void:
	files.clear()
	if FileAccess.file_exists(COPY):
		DirAccess.remove_absolute(COPY)

## The zip's own table of what is in it, at its end: [{file, size (unpacked)}]. ZIPReader doesn't tell the sizes.
static func _table(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var from := maxi(0, f.get_length() - 65557)
	f.seek(from)
	var end := f.get_buffer(f.get_length() - from)
	var at := end.size() - 22
	while at >= 0 and end.decode_u32(at) != 0x06054b50:
		at -= 1
	if at < 0 or end.decode_u32(at + 12) > mini(f.get_length(), 20_000_000):
		return []
	f.seek(end.decode_u32(at + 16))
	var t := f.get_buffer(end.decode_u32(at + 12))
	var all := []
	at = 0
	while at + 46 <= t.size() and t.decode_u32(at) == 0x02014b50:
		var long := t.decode_u16(at + 28)
		all.append({file = t.slice(at + 46, at + 46 + long).get_string_from_utf8(), size = t.decode_u32(at + 24)})
		at += 46 + long + t.decode_u16(at + 30) + t.decode_u16(at + 32)
	return all

## "Meshy_AI_Mossy_Stone_Golem_20260218_animate.glb" -> "Mossy Stone Golem"; "" when nothing in it is a name.
static func named(file: String) -> String:
	file = file.uri_decode().get_file()
	if not file.to_lower().ends_with(".glb"):  # Android often tells a number only
		return ""
	var words := PackedStringArray()
	for w in file.left(-4).replace("_", " ").replace("-", " ").replace(".", " ").replace("(", " ").replace(")", " ").split(" ", false):
		if w.to_lower() in IDLE or (w.is_valid_int() and (w.length() > 3 or words.is_empty() or w.length() == 1)):
			continue
		if " ".join(words).length() + w.length() + 1 > 24:
			break
		words.append(w[0].to_upper() + w.substr(1))
	return " ".join(words).left(24)
