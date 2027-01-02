class_name Saver
extends Import
## Saver Mode: every character is light (Hero.lighten), for a phone or tablet with little memory. Off, only the seventh and later in a gatefold are.
## It belongs to the device, not to a panel, and Undo leaves it alone. The very first start looks how much memory there is: with little it is on, and
## this card says so. After that it is only the user's: the switch behind the three dots on Add.

const KEPT := "user://saver.dat"  ## {on, told}; none yet: the first look is still to come
const LITTLE := 4.7  ## GB. What is sold as 4 GB tells the app 3.6 to 3.9, 6 GB more than 5

static var on := false
static var told := true  ## false: the card is still due
static var gb := 0.0  ## how much there is; a test says it before the app starts

## Before anybody is read.
static func begin() -> void:
	on = false
	told = true
	var f := FileAccess.open(KEPT, FileAccess.READ)
	var was: Variant = f.get_var() if f else null
	if was is Dictionary:
		on = was.get("on") == true
		told = was.get("told") != false
		return
	if gb == 0.0:
		gb = _memory()
	if gb > 0:  # else it can't be told here: off, and the next start looks again
		keep(gb < LITTLE, gb >= LITTLE)

## In GB; 0 or less: it can't be told.
static func _memory() -> float:
	if not OS.has_feature("android"):
		return OS.get_memory_info().get("physical", -1) / 1073741824.0
	var f: JavaObject = JavaClassWrapper.wrap("java.io.RandomAccessFile").RandomAccessFile("/proc/meminfo", "r")  # on Android Godot says -1, and its FileAccess can't open this (tried 2026-12-28)
	var l := str(f.readLine()) if f else ""  # "MemTotal:        4008624 kB"
	if f:
		f.close()
	return l.to_int() / 1048576.0 if l.begins_with("MemTotal:") else -1.0

static func keep(on_: bool, told_ := true) -> void:
	on = on_
	told = told_
	var f := FileAccess.open(KEPT, FileAccess.WRITE)
	if f:
		f.store_var({on = on, told = told})

func ask() -> void:
	step = "asking"
	_clear("Saver Mode is on")
	_small("This device has about %d GB of memory, so the characters are made a little lighter. That saves memory, and they look almost the same." % ceili(gb) if gb > 0 else "The characters are made a little lighter. That saves memory, and they look almost the same.")
	_small("You can switch it whenever you like: Add, then the three dots.")
	_choice("Good", leave, true)
	_choice("Turn it off", off)
	place()

## Good, Back or Escape: it stays as it is, and isn't said again.
func leave() -> void:
	keep(on)
	super()

func off() -> void:
	leave()
	desk.set_saver(false)
