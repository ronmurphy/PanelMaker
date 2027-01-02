class_name Comic
extends Control
## One comic page: frames made by cutting the paper, a picture in each, its edge, and the balloons.
## The same drawing is used on the screen, for the small pictures of pages, and for the saved page.
##
## Places on the page are parts of it (0..1) before the reading direction is applied: right to left is the same page in a mirror.
## A kept panel's picture shows more than the panel did (see Stage.wide_picture) and has no balloons: those are drawn here,
## so a frame of any shape is filled and its balloons stay whole. Places in a kept panel: its middle is 0,0 and its height is 1.

signal grabbed  ## a finger starts to change something
signal picked(frame: int)  ## a tap on a frame
signal recut(why_not: String)  ## the page was cut or joined with a finger; why not, when it couldn't be

const HIGH := 1.4142  ## a page's height for one of width
const INK := Color("120f18")
const GOLD := Color("f2b544")
const PAPERS := {White = "ffffff", Cream = "f6ecd6", Black = "120f18"}
const EDGES := ["Clean", "Heavy ink", "Rounded", "No line", "Slanted", "Burst", "Cloud", "Hand-drawn"]
const PANELS := "user://panels"
const PAGES := "user://pages"
const TAP := 10.0

## A layout is a list of cuts. A cut goes through one frame, from a place on one of its sides to a place on another:
## [which frame, side, how far along it, side, how far along it]. Sides of a frame of four: 0 top, 1 right, 2 bottom, 3 left.
static func across(of: int, left: float, right := -1.0) -> Array:
	return [of, 1, right if right >= 0.0 else left, 3, 1.0 - left]
static func down(of: int, top: float, bottom := -1.0) -> Array:
	return [of, 0, top, 2, 1.0 - (bottom if bottom >= 0.0 else top)]

static var LAYOUTS := {
	"Gatefold": [across(0, 0.354), across(1, 0.5), down(1, 0.5)],  # its wide frame is twice as wide as high, like a gatefold: all of it is seen
	"Two gatefolds": [across(0, 0.354), across(1, 0.452), down(1, 0.5)],
	"Gatefold and six": [across(0, 0.354), across(1, 0.5), down(1, 0.3333), down(2, 0.5), down(4, 0.3333), down(5, 0.5)],
	"One": [], "Two": [across(0, 0.5)], "Side by side": [down(0, 0.5)],
	"Three": [across(0, 0.42), down(1, 0.5)], "Strip": [across(0, 0.3333), across(1, 0.5)], "Tall one": [down(0, 0.45), across(1, 0.5)],
	"Manga": [across(0, 0.42, 0.32), across(1, 0.5, 0.57), down(1, 0.54, 0.44)],
	"Action": [across(0, 0.26, 0.38), across(1, 0.55, 0.34), down(1, 0.40, 0.56), down(3, 0.62, 0.50)],
	"Four": [across(0, 0.5), down(0, 0.5), down(2, 0.5)],
	"Five": [across(0, 0.34), down(0, 0.6), across(2, 0.5), down(3, 0.4)],
	"Six": [across(0, 0.3333), across(1, 0.5), down(0, 0.5), down(2, 0.5), down(4, 0.5)],
	"Big finish": [across(0, 0.28), down(0, 0.36), down(1, 0.5)]}

## The layouts for so many pictures of normal panels.
static func for_many(many: int) -> Array:
	return LAYOUTS.keys().filter(func(n: String) -> bool: return LAYOUTS[n].size() + 1 == many and not "atefold" in n)

var page := {}:
	set(v):
		page = v
		queue_redraw()
var chosen := 0
var tool := ""  ## what a finger does to the lines: "Move", "Cut", "Join", or "" (nothing)
var _knife := []  ## the line being drawn, from and to
var quiet := false  ## only a picture of the page: no signs for empty frames, nothing to touch
var ready_made := {}  ## frame -> [picture, the part of the panel it shows]: sharp ones for the saved page
var small := false  ## drawn from the small pictures

var _fingers := {}
var _start := Vector2.ZERO
var _mode := ""  ## "", "maybe", "picture", "words", "cut", "two"
var _held := []  ## what the finger is on: [frame], [frame, balloon] or [cut, which end or -1]
var _pen := Balloon.new()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_pen.free()

# ---- what a page is

static func fresh() -> Dictionary:
	return {id = stamp(), layout = "Manga", cuts = LAYOUTS["Manga"].duplicate(true), frames = [], rtl = false, paper = "White"}

static func stamp() -> String:
	return "%s-%03d" % [Time.get_datetime_string_from_system().replace(":", "-").replace("T", "-"), Time.get_ticks_msec() % 1000]

## The frame's own things. A page keeps those of frames a smaller layout has no room for, so changing back brings them back.
static func frame(p: Dictionary, i: int) -> Dictionary:
	while p.frames.size() <= i:
		p.frames.append({pic = "", edge = "Clean", move = Vector2.ZERO, zoom = 1.0, words = {}})
	return p.frames[i]

## Every frame's corners, and every cut's two ends with the sides they slide along.
static func pieces(cuts: Array) -> Dictionary:
	var out: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])]
	var ends := []
	for c: Array in cuts:
		var p := out[c[0]]
		var n := p.size()
		var a := p[c[1]].lerp(p[(c[1] + 1) % n], c[2])
		var b := p[c[3]].lerp(p[(c[3] + 1) % n], c[4])
		ends.append([a, b, p[c[1]], p[(c[1] + 1) % n], p[c[3]], p[(c[3] + 1) % n]])
		var one := p.slice(0, c[1] + 1)
		one.append_array([a, b])
		one.append_array(p.slice(c[3] + 1))
		var other := PackedVector2Array([a])
		other.append_array(p.slice(c[1] + 1, c[3] + 1))
		other.append(b)
		if c[1] % 2 == 1:  # a frame's first corner is always its top left one
			other = PackedVector2Array([b]) + other.slice(0, -1)
		out[c[0]] = one
		out.insert(c[0] + 1, other)
	return {frames = out, ends = ends}

## The two frames beside cut c, as they are numbered now; [] when one of them was cut again.
static func beside(cuts: Array, c: int) -> Array:
	var a: int = cuts[c][0]
	for later in cuts.slice(c + 1):
		if later[0] in [a, a + 1]:
			return []
		if later[0] < a:
			a += 1
	return [a, a + 1]

## Takes a cut out: its two frames are one again, with the first picture there is.
static func join(p: Dictionary, c: int) -> bool:
	var two := beside(p.cuts, c)
	if two.is_empty():
		return false
	frame(p, two[1])
	if p.frames[two[0]].pic == "":
		p.frames.remove_at(two[0])
	else:
		p.frames.remove_at(two[1])
	var a: int = p.cuts[c][0]
	for later in p.cuts.slice(c + 1):
		if later[0] > a:
			later[0] -= 1
		else:
			a += 1
	p.cuts.remove_at(c)
	return true

## Cuts the frame under the middle of a line, all the way through. False when there is no room.
static func cut(p: Dictionary, from: Vector2, to: Vector2) -> bool:
	var all: Array = pieces(p.cuts).frames
	var way := (to - from).normalized() * 4
	for i in all.size():
		var f: PackedVector2Array = all[i]
		if not Geometry2D.is_point_in_polygon((from + to) * 0.5, f):
			continue
		var hits := []
		for s in f.size():
			var z := f[(s + 1) % f.size()]
			var x: Variant = Geometry2D.segment_intersects_segment((from + to) * 0.5 - way, (from + to) * 0.5 + way, f[s], z)
			if x != null and (hits.is_empty() or (x as Vector2).distance_to(hits.back()[2]) > 0.001):
				hits.append([s, clampf(f[s].distance_to(x) / f[s].distance_to(z), 0.14, 0.86), x])
		if hits.size() < 2:
			return false
		var new := [i, hits[0][0], hits[0][1], hits[1][0], hits[1][1]]
		var after: Array = pieces(p.cuts + [new]).frames
		for k in 2:
			var b := box(after[i + k])
			if minf(b.size.x, b.size.y * HIGH) < 0.12 or Balloon._area(after[i + k]) < 0.02:
				return false
		frame(p, i)
		p.cuts.append(new)
		p.frames.insert(i + 1, {pic = "", edge = p.frames[i].edge, move = Vector2.ZERO, zoom = 1.0, words = {}})
		return true
	return false

## Whether a picture is in one of the page's frames (not in one the layout has no room for now).
static func shows(p: Dictionary, id: String) -> bool:
	for i in mini(p.cuts.size() + 1, p.frames.size()):
		if p.frames[i].pic == id:
			return true
	return false

func count() -> int:
	return page.cuts.size() + 1

# ---- places on the page

func _margin() -> float:
	return size.x * 0.030

func _put(p: Vector2) -> Vector2:
	var m := _margin()
	return Vector2(m, m) + Vector2(1.0 - p.x if page.rtl else p.x, p.y) * (size - Vector2(m, m) * 2)

func _back(p: Vector2) -> Vector2:
	var m := _margin()
	var q := (p - Vector2(m, m)) / (size - Vector2(m, m) * 2)
	return Vector2(1.0 - q.x if page.rtl else q.x, q.y)

## A frame's outline with straight sides, the white between the frames taken off.
func outline(i: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for c in pieces(page.cuts).frames[i]:
		p.append(_put(c))
	if page.rtl:
		p.reverse()
	var gone := _biggest(Geometry2D.offset_polygon(p, -size.x * 0.008, Geometry2D.JOIN_MITER))
	return p if gone.is_empty() else _from_top_left(gone, p)

## Offsetting may start at another corner; the first one matters to a slanted edge.
static func _from_top_left(p: PackedVector2Array, like: PackedVector2Array) -> PackedVector2Array:
	if Geometry2D.is_polygon_clockwise(p) != Geometry2D.is_polygon_clockwise(like):
		p.reverse()
	var at := 0
	for i in p.size():
		if p[i].distance_to(like[0]) < p[at].distance_to(like[0]):
			at = i
	return p.slice(at) + p.slice(0, at)

static func _biggest(all: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p in all:
		if best.is_empty() or Balloon._area(p) > Balloon._area(best):
			best = p
	return best

static func box(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for c in p:
		r = r.expand(c)
	return r

## The outline with its edge. u is a hundredth of the page's width. Never larger than the outline.
static func edged(p: PackedVector2Array, edge: String, u: float, luck := 1) -> PackedVector2Array:
	var n := p.size()
	var b := box(p)
	u = minf(u, minf(b.size.x, b.size.y) / 26.0)
	var middle := b.get_center()
	var out := PackedVector2Array()
	match edge:
		"Rounded":
			var less := _biggest(Geometry2D.offset_polygon(p, -5 * u, Geometry2D.JOIN_MITER))
			out = _biggest(Geometry2D.offset_polygon(less, 5 * u, Geometry2D.JOIN_ROUND)) if not less.is_empty() else p
		"Slanted":
			for i in n:
				out.append(p[i].move_toward(p[i + 1], minf(6 * u, p[i].distance_to(p[i + 1]) * 0.3)) if i % 2 == 0 and i + 1 < n else p[i])
		"Burst", "Cloud", "Hand-drawn":
			if edge == "Cloud":
				var less := _biggest(Geometry2D.offset_polygon(p, -2.4 * u, Geometry2D.JOIN_MITER))
				p = p if less.is_empty() else less
				n = p.size()
			var dice := RandomNumberGenerator.new()
			dice.seed = luck
			for i in n:
				var a := p[i]
				var z := p[(i + 1) % n]
				var way := (z - a).normalized()
				var inward := way.orthogonal()
				if inward.dot(middle - a) < 0:
					inward = -inward
				var parts := maxi(1, roundi(a.distance_to(z) / ({"Burst": 5.5, "Cloud": 7.0, "Hand-drawn": 3.0}[edge] * u)))
				for k in parts:
					var from := a.lerp(z, float(k) / parts)
					var to := a.lerp(z, float(k + 1) / parts)
					if edge == "Burst":
						out.append(from)
						out.append((from + to) * 0.5 + inward * u * (3.6 if k % 2 == 0 else 2.6))
					elif edge == "Cloud":
						for s in 10:
							var t := PI * s / 10.0
							out.append(from.lerp(to, 0.5 - 0.5 * cos(t)) - inward * sin(t) * 2.4 * u)
					else:
						out.append(from + inward * u * dice.randf_range(0.0, 0.9) + (way * u * dice.randf_range(0.0, 0.5) if k else Vector2.ZERO))
		_:
			return p
	var clean := _biggest(Geometry2D.offset_polygon(out, 0.01))  # a line that crosses itself couldn't be filled
	return clean if clean.size() > 2 else p

static func thick(edge: String) -> float:
	return 0.0 if edge == "No line" else 1.9 if edge == "Heavy ink" else 0.65

# ---- the kept panels

static var _about := {}
static var _middle := {}
static var _little := {}
static var drafts := {}  ## pictures that aren't kept (a night's moments, tale.gd): id -> {about, tex}

static func kept_panels() -> Array:
	var all := []
	if DirAccess.dir_exists_absolute(PANELS):
		for n in DirAccess.get_files_at(PANELS):
			if n.ends_with(".dat"):
				all.append(n.trim_suffix(".dat"))
	all.sort()
	all.reverse()  # the newest first
	return all

## What is known of a kept panel; {} when it is gone.
static func about(id: String) -> Dictionary:
	if id == "":
		return {}
	if drafts.has(id):
		return drafts[id].about
	if not _about.has(id):
		var f := FileAccess.open(PANELS.path_join(id + ".dat"), FileAccess.READ)
		var v: Variant = f.get_var() if f else null
		_about[id] = v if v is Dictionary and v.has_all(["seen", "shape", "words", "people"]) else {}
	return _about[id]

static func _read(id: String, kind: String, kept: Dictionary) -> Texture2D:
	if drafts.has(id):
		return drafts[id].tex
	if not kept.has(id):
		var img := Image.load_from_file(PANELS.path_join(id + kind)) if FileAccess.file_exists(PANELS.path_join(id + kind)) else null
		kept[id] = ImageTexture.create_from_image(img) if img else null
	return kept[id]

static func little(id: String) -> Texture2D:
	return _read(id, "-small.webp", _little)

## Keeps a panel: the wide picture in three sizes, and what is known of it. Returns its name, "" when it couldn't.
static func keep_panel(img: Image, view: Image, what: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(PANELS)
	var id := stamp()
	var at := PANELS.path_join(id)
	var ok := img.save_webp(at + ".webp", true, 0.92) == OK
	var half := img.duplicate() as Image
	var k := minf(1.0, 1280.0 / maxi(img.get_width(), img.get_height()))
	half.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	ok = half.save_webp(at + "-middle.webp", true, 0.9) == OK and ok
	var s := mini(view.get_width(), view.get_height())
	var tiny := view.get_region(Rect2i((view.get_width() - s) / 2, (view.get_height() - s) / 2, s, s))
	tiny.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	if view.get_width() > 1.9 * s:  # a gatefold: whole, on something dark
		tiny.fill(Color("1c1622"))
		var strip := view.duplicate() as Image
		strip.resize(256, roundi(256.0 * s / view.get_width()), Image.INTERPOLATE_LANCZOS)
		strip.convert(tiny.get_format())
		tiny.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, (256 - strip.get_height()) / 2))
	ok = tiny.save_webp(at + "-small.webp", true, 0.9) == OK and ok
	if ok:
		var f := FileAccess.open(at + ".dat", FileAccess.WRITE)  # last: without it the panel isn't there
		ok = f != null and f.store_var(what)
	if not ok:
		throw_panel(id)
		return ""
	return id

static func throw_panel(id: String) -> void:
	for kind in [".dat", ".webp", "-middle.webp", "-small.webp"]:
		if FileAccess.file_exists(PANELS.path_join(id + kind)):
			DirAccess.remove_absolute(PANELS.path_join(id + kind))
	for d: Dictionary in [_about, _middle, _little]:
		d.erase(id)

## Any picture from elsewhere: it is all there is, balloons and everything.
static func keep_picture(bytes: PackedByteArray) -> String:
	var img := Image.new()
	var bad := ERR_FILE_UNRECOGNIZED
	if bytes.size() > 12:
		if bytes[0] == 0x89:
			bad = img.load_png_from_buffer(bytes)
		elif bytes[0] == 0xff:
			bad = img.load_jpg_from_buffer(bytes)
		elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
			bad = img.load_webp_from_buffer(bytes)
	if bad != OK or img.is_empty():
		return ""
	img.convert(Image.FORMAT_RGB8)
	var k := minf(1.0, 2560.0 / maxi(img.get_width(), img.get_height()))
	if k < 1.0:
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var a := float(img.get_width()) / img.get_height()
	var all := Rect2(-a / 2, -0.5, a, 1)
	return keep_panel(img, img, {seen = all, shape = a, people = all, words = [], who = "Picture"})

# ---- kept pages

static func kept_pages() -> Array:
	var all := []
	if DirAccess.dir_exists_absolute(PAGES):
		for n in DirAccess.get_files_at(PAGES):
			if n.ends_with(".dat"):
				all.append(n.trim_suffix(".dat"))
	all.sort()
	return all

static func read_page(id: String) -> Dictionary:
	var f := FileAccess.open(PAGES.path_join(id + ".dat"), FileAccess.READ)
	var v: Variant = f.get_var() if f else null
	return v if v is Dictionary and v.has_all(["id", "layout", "cuts", "frames", "rtl", "paper"]) else {}

static func keep_page(p: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(PAGES)
	var f := FileAccess.open(PAGES.path_join(p.id + ".dat"), FileAccess.WRITE)
	return f != null and f.store_var(p)

# ---- drawing

## The part of the panel a frame shows: everyone in it, no more than needed, then moved and zoomed as the user likes.
func part(i: int) -> Rect2:
	var b := box(outline(i)).size
	return fit(about(frame(page, i).pic), b.x / b.y, frame(page, i))

## The same for a panel that isn't kept yet (a = Stage.for_page()), in a frame of that shape, slid and zoomed as f says.
static func fit(a: Dictionary, wide: float, f: Dictionary) -> Rect2:
	if a.is_empty():
		return Rect2(-0.5, -0.5, 1, 1)
	var whole := Rect2(-a.shape / 2, -0.5, a.shape, 1)
	var people: Rect2 = a.people.intersection(whole)
	if people.size.x <= 0.01 or people.size.y <= 0.01:
		people = whole
	else:  # hair above, feet below, and room for the balloons
		people = people.grow_individual(0.04, 0.24 if not a.words.is_empty() else people.size.y * 0.14, 0.04, 0.07).intersection(whole)
	var h := clampf(maxf(people.size.y, people.size.x / wide), minf(1, a.shape / wide), maxf(1, a.shape / wide))
	var most := minf(a.seen.size.y, a.seen.size.x / wide)
	h = clampf(minf(h, most) / f.zoom, 0.12, most)
	var s := Vector2(h * wide, h)
	var mid := Vector2.ZERO
	for k in 2:  # as near the panel's middle as shows all of them
		mid[k] = people.get_center()[k] if s[k] <= people.size[k] else clampf(0.0, people.end[k] - s[k] / 2, people.position[k] + s[k] / 2)
	mid += f.move
	mid = mid.clamp(a.seen.position + s / 2, a.seen.end - s / 2)
	return Rect2(mid - s / 2, s)

## The zoom that shows the whole panel, side to side and top to bottom, and not only its people.
static func zoom_for_all(a: Dictionary, wide: float) -> float:
	return fit(a, wide, {move = Vector2.ZERO, zoom = 1.0}).size.y / clampf(maxf(1, a.shape / wide), 0.12, minf(a.seen.size.y, a.seen.size.x / wide))

## Something at the sides of this frame's panel isn't seen. Of a normal panel that is often so, and no loss: there it counts from a fifth on.
func cut_off(i: int) -> bool:
	var a := about(frame(page, i).pic)
	if a.is_empty() or part(i).size.x >= a.shape * (0.985 if a.shape > 1.9 else 0.8):
		return false
	var b := box(outline(i)).size
	return zoom_for_all(a, b.x / b.y) < frame(page, i).zoom - 0.01  # a photo has nothing more to show

func _letters() -> int:
	return maxi(_least(), roundi(size.x * 0.027))

func _least() -> int:
	return 2 if small else 5

## Where frame i's balloons are: [words, middle, half its size, letters, width, the mouth or null, a metre there], all inside the frame.
func balloons(i: int) -> Array:
	var f := frame(page, i)
	var a := about(f.pic)
	var out := []
	if a.is_empty() or a.words.is_empty():
		return out
	var line := outline(i)
	var b := box(line)
	var inside := _biggest(Geometry2D.offset_polygon(edged(line, f.edge, size.x / 100, i + 1), -size.x * 0.008))
	if inside.is_empty():
		return out
	var middle := box(inside).get_center()
	var see := part(i)
	var font := get_theme_default_font()
	for w in a.words.size():
		var word: Dictionary = a.words[w]
		var px := _letters()
		var wide := 0.0
		var r := Vector2.ZERO
		while true:  # smaller letters only where the frame is too small for them
			wide = minf(px * 9.6, b.size.x * 0.66)
			r = font.get_multiline_string_size(word.text, HORIZONTAL_ALIGNMENT_CENTER, wide, px) * 0.5 * Vector2(1.42, 1.5) + Vector2.ONE * px * 0.4
			if px <= _least() or (r.x < b.size.x * 0.42 and r.y < b.size.y * 0.30):
				break
			px -= 1
		var k: float = b.size.y / see.size.y
		var mouth: Vector2 = b.position + (word.mouth - see.position) * k
		var mid: Vector2
		if f.words.has(w):
			mid = _fit_in(b.position + f.words[w] * b.size, r, inside, middle)
		else:
			var want: Vector2 = b.position + (word.place - see.position) * k
			mid = _fit_in(want, r, inside, middle)
			for down_ in 12:  # not on top of the ones before
				var free := out.all(func(o: Array) -> bool: return ((mid - o[1]) / (r + o[2])).length() > 0.86)
				if free:
					break
				mid = _fit_in(want + Vector2(0, b.size.y * 0.07 * (down_ + 1)), r, inside, middle)
		if not Geometry2D.is_point_in_polygon(mouth, inside):  # the speaker is out of sight: the tail ends at the edge
			var t := 1.0
			while t > 0.0 and not Geometry2D.is_point_in_polygon(mid.lerp(mouth, t), inside):
				t -= 0.04
			mouth = mid.lerp(mouth, maxf(t, 0.0))
		out.append([word.text, mid, r, px, wide, mouth, word.metre * k])
	return out

## The nearest place where the whole oval is inside.
static func _fit_in(at: Vector2, r: Vector2, inside: PackedVector2Array, middle: Vector2) -> Vector2:
	var b := box(inside)
	var p := Vector2(clampf(at.x, b.position.x + r.x, maxf(b.position.x + r.x, b.end.x - r.x)), clampf(at.y, b.position.y + r.y, maxf(b.position.y + r.y, b.end.y - r.y)))
	if _holds(p, r, inside):
		return p
	var step := maxf(b.size.x, b.size.y) / 28.0
	for ring in range(1, 15):
		for k in 16:
			var q := p + Vector2.from_angle(TAU * k / 16 - PI / 2) * step * ring
			if b.has_point(q) and _holds(q, r, inside):
				return q
	return middle

static func _holds(q: Vector2, r: Vector2, inside: PackedVector2Array) -> bool:
	for k in 40:
		if not Geometry2D.is_point_in_polygon(q + Vector2.from_angle(TAU * (k * 11 % 40) / 40) * r, inside):  # all round at once: a bad place is found out sooner
			return false
	return true

func _draw() -> void:
	if page.is_empty() or size.x < 8:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(PAPERS[page.paper]))
	var u := size.x / 100
	var ink := INK if page.paper != "Black" else Color("f6f0e6")
	for i in count():
		var f := frame(page, i)
		var line := outline(i)
		var p := edged(line, f.edge, u, i + 1)
		if p.size() < 3 or Geometry2D.triangulate_polygon(p).is_empty():
			p = line
		var b := box(line)
		var a := about(f.pic)
		var tex: Texture2D = null
		var seen := Rect2()
		if ready_made.has(i):
			tex = ready_made[i][0]
			seen = ready_made[i][1]
		elif not a.is_empty():
			tex = _read(f.pic, "-middle.webp", _middle)
			seen = a.seen
		if tex:
			var see := part(i)
			var uv := PackedVector2Array()
			for c in p:
				uv.append((see.position + (c - b.position) / b.size * see.size - seen.position) / seen.size)
			draw_colored_polygon(p, Color.WHITE, uv, tex)
		elif not quiet or small:
			draw_colored_polygon(p, Color("d9d2e2") if page.paper != "Black" else Color("4a4259"))
			if not quiet:
				var mid := b.get_center()
				draw_circle(mid, 5 * u, Color("8d80a3"), true, -1, true)
				var font := get_theme_default_font()
				var px := maxi(8, int(6 * u))
				draw_string(font, mid + Vector2(-5 * u, px * 0.36), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 10 * u, px, Color.WHITE)
		var round_ := p.duplicate()
		round_.append(p[0])
		round_.append(p[0].lerp(p[1], minf(0.5, u / maxf(p[0].distance_to(p[1]), 0.01))))  # so the first corner is closed
		var w := thick(f.edge) * u
		if w > 0:
			draw_polyline(round_, ink, w, true)
		elif tex:
			draw_polyline(round_, Color(PAPERS[page.paper]), maxf(1.0, 0.12 * u), true)  # a soft rim instead of steps
		for o in balloons(i):
			var pts := _pen._shape(o[1], o[2], o[5], o[6])
			draw_colored_polygon(pts, Color.WHITE)
			pts.append(pts[0])
			draw_polyline(pts, Balloon.INK, maxf(0.8, o[3] * 0.11), true)
			var font := get_theme_default_font()
			var t := font.get_multiline_string_size(o[0], HORIZONTAL_ALIGNMENT_CENTER, o[4], o[3])
			draw_multiline_string(font, o[1] + Vector2(-o[4] * 0.5, -t.y * 0.5 + font.get_ascent(o[3])), o[0], HORIZONTAL_ALIGNMENT_CENTER, o[4], o[3], -1, Balloon.INK)
	if quiet:
		return
	if chosen < count():
		var c := outline(chosen)
		c.append(c[0])
		draw_polyline(c, GOLD, 3.0, true)
	if tool in ["Move", "Join"]:
		for e: Array in _ends():
			draw_line(e[0], e[1], Color(GOLD, 0.55 if tool == "Move" else 1.0), 2.0 if tool == "Move" else 5.0, true)
	if _knife and _mode == "knife":
		draw_dashed_line(_knife[0], _knife[1], GOLD, 5.0, 12.0)
	if tool == "Move":
		for e: Array in _ends():
			for at: Vector2 in _dots(e):
				draw_circle(at, 8.5, Color.WHITE, true, -1, true)
				draw_circle(at, 6.5, GOLD, true, -1, true)

func _ends() -> Array:
	return pieces(page.cuts).ends.map(func(e: Array) -> Array: return [_put(e[0]), _put(e[1])])

## A little in from the ends, where two lines often meet.
static func _dots(e: Array) -> Array:
	var in_ := minf(16.0 / maxf(e[0].distance_to(e[1]), 1.0), 0.3)
	return [e[0].lerp(e[1], in_), e[1].lerp(e[0], in_)]

## Draws a layout or a page small, on anything (a button).
static func sketch(on: CanvasItem, r: Rect2, cuts: Array, rtl: bool) -> void:
	on.draw_rect(r, Color("faf8f4"))
	var m := r.size.x * 0.05
	for p: PackedVector2Array in pieces(cuts).frames:
		var q := PackedVector2Array()
		for c in p:
			q.append(r.position + Vector2(m, m) + Vector2(1.0 - c.x if rtl else c.x, c.y) * (r.size - Vector2(m, m) * 2))
		q = _biggest(Geometry2D.offset_polygon(q, -r.size.x * 0.022, Geometry2D.JOIN_MITER))
		if q.size() > 2:
			on.draw_colored_polygon(q, Color("968cb0"))
			q.append(q[0])
			on.draw_polyline(q, INK, 1.0, true)

# ---- the saved page

## The page as a picture, 2048 wide. Each frame's part is cut from its largest picture, one after the other, so it fits in a phone's memory.
func picture() -> Image:
	var v := SubViewport.new()
	v.size = Vector2i(2048, roundi(2048 * HIGH))
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Comic.new()
	c.page = page
	c.quiet = true
	c.size = Vector2(v.size)
	OS.low_processor_usage_mode = false
	add_child(v)
	v.add_child(c)
	c.set_deferred("size", Vector2(v.size))
	for i in c.count():
		var id: String = frame(page, i).pic
		var a := about(id)
		var img := Image.load_from_file(PANELS.path_join(id + ".webp")) if not a.is_empty() else null
		if img == null:
			continue
		var see := c.part(i)
		var k: float = img.get_height() / a.seen.size.y
		var cut := Rect2i(((see.position - a.seen.position) * k).floor(), (see.size * k).ceil() + Vector2.ONE).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img = img.get_region(cut)
		c.ready_made[i] = [null, Rect2(a.seen.position + Vector2(cut.position) / k, Vector2(cut.size) / k)]
		var need := c.box(c.outline(i)).size
		if img.get_height() > need.y * 1.1:
			img.resize(maxi(1, roundi(img.get_width() * need.y / img.get_height())), roundi(need.y), Image.INTERPOLATE_LANCZOS)
		c.ready_made[i][0] = ImageTexture.create_from_image(img)
		await get_tree().process_frame
	c.queue_redraw()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var out := v.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	OS.low_processor_usage_mode = true
	v.queue_free()
	return out

# ---- fingers

func frame_at(p: Vector2) -> int:
	for i in count():
		if Geometry2D.is_point_in_polygon(p, outline(i)):
			return i
	return -1

func _on_what(p: Vector2) -> String:
	if tool == "Cut":
		return "knife" if frame_at(p) >= 0 or Rect2(Vector2.ZERO, size).has_point(p) else ""
	if tool == "Join":
		var ends := _ends()
		_held = []
		var near := 24.0
		for c in ends.size():
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, ends[c][0], ends[c][1]))
			if d < near:
				near = d
				_held = [c]
		return "join" if _held else ""
	if tool == "Move":
		var best := 26.0
		var ends := _ends()
		for c in ends.size():
			var dots := _dots(ends[c])
			for k in 2:
				if p.distance_to(dots[k]) < best:
					best = p.distance_to(dots[k])
					_held = [c, k]
		if best < 26.0:
			return "cut"
		best = 12.0
		for c in ends.size():
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, ends[c][0], ends[c][1]))
			if d < best:
				best = d
				_held = [c, -1]
		if best < 12.0:
			return "cut"
	var i := frame_at(p)
	if i < 0:
		return ""
	var all := balloons(i)
	for w in range(all.size() - 1, -1, -1):
		if ((p - all[w][1]) / all[w][2]).length() <= 1.05:
			_held = [i, w]
			return "words"
	_held = [i]
	return "picture"

func _gui_input(e: InputEvent) -> void:
	if quiet:
		return
	if e is InputEventScreenTouch:
		_finger(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position)
	elif e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_finger(0, e.position, e.pressed)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and frame_at(e.position) >= 0:
			grabbed.emit()
			chosen = frame_at(e.position)
			_zoom(1.0 / 0.92 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.92)
	elif e is InputEventMouseMotion and _fingers.has(0):
		_move(0, e.position)
	else:
		return
	accept_event()

var _hit := ""

func _finger(i: int, p: Vector2, down_: bool) -> void:
	if down_:
		_fingers[i] = p
		if _fingers.size() == 1:
			_start = p
			_hit = _on_what(p)
			_mode = "maybe" if _hit != "" else ""
		elif _fingers.size() == 2 and _hit in ["picture", "words"]:
			if _mode == "maybe":
				grabbed.emit()
			chosen = _held[0]
			_mode = "two"
		else:
			_mode = ""
			_knife = []
	else:
		_fingers.erase(i)
		if _mode == "knife" and _knife:
			var line := _knife
			_knife = []
			queue_redraw()
			if line[0].distance_to(line[1]) > 30:
				grabbed.emit()
				recut.emit("" if cut(page, _back(line[0]), _back(line[1])) else "There's no room for a cut there.")
		elif _mode == "maybe" and _hit == "join":
			grabbed.emit()
			recut.emit("" if join(page, _held[0]) else "Join the smaller frames beside that line first.")
		elif _mode == "maybe" and _fingers.is_empty():
			var at := frame_at(p)
			if at >= 0:
				chosen = at
				queue_redraw()
				picked.emit(at)
		_mode = ""  # the finger that stays behind does nothing until it is lifted

func _move(i: int, p: Vector2) -> void:
	if not _fingers.has(i):
		return
	var old: Vector2 = _fingers[i]
	if _mode == "maybe":
		if p.distance_to(_start) < TAP:
			return
		_mode = _hit
		if _mode == "knife":
			_knife = [_start, p]
		elif _mode != "join":
			grabbed.emit()
		if _mode in ["picture", "words"]:
			chosen = _held[0]
	_fingers[i] = p
	if _mode == "two" and _fingers.size() == 2:
		var other: Vector2 = _fingers[_fingers.keys().filter(func(k: int) -> bool: return k != i)[0]]
		_zoom(maxf(p.distance_to(other), 20) / maxf(old.distance_to(other), 20))
		_slide(chosen, (p - old) * 0.5)
	elif _mode == "picture":
		_slide(_held[0], p - old)
	elif _mode == "words":
		var b := box(outline(_held[0]))
		var now: Vector2 = balloons(_held[0])[_held[1]][1]
		frame(page, _held[0]).words[_held[1]] = (now + p - old - b.position) / b.size
	elif _mode == "knife":
		_knife[1] = p
	elif _mode == "cut":
		_cut(_held[0], _held[1], _back(p) - _back(old))
	queue_redraw()

## The ends of a cut slide along the sides they are on.
func _cut(c: int, which: int, by: Vector2) -> void:
	var e: Array = pieces(page.cuts).ends[c]
	for k in 2:
		if which in [-1, k]:
			var side: Vector2 = e[3 + 2 * k] - e[2 + 2 * k]
			page.cuts[c][2 + 2 * k] = clampf(page.cuts[c][2 + 2 * k] + by.dot(side) / side.length_squared(), 0.14, 0.86)

func _slide(i: int, by: Vector2) -> void:
	var f := frame(page, i)
	if about(f.pic).is_empty():
		return
	var before := part(i)
	var k := before.size.y / box(outline(i)).size.y
	f.move -= by * k
	var gone := part(i).position - before.position  # at the picture's end it stops, and so does what is remembered
	f.move += by * k + gone

func _zoom(by: float) -> void:
	var f := frame(page, chosen)
	if about(f.pic).is_empty():
		return
	var before := part(chosen).size.y
	var was: float = f.zoom
	f.zoom = clampf(f.zoom * by, 0.2, 8.0)
	if is_equal_approx(part(chosen).size.y, before):
		f.zoom = was
	queue_redraw()
