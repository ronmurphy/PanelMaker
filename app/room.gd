class_name Room
extends RefCounted
## A game night's own room as the place of a panel: the walls, doors, lights and the map around the people, in clay pieces (clay.gd).
## of() picks the spot and the side to look from and gives a small Dictionary with all it takes, which the panel keeps, so that it
## can be drawn again without the night. build() makes the scene from it. A square of the map is 1 in here, the middle of the
## people is 0, 0, x goes to the right and z towards the camera.
## Never a wall more than the night tells of: a player's copy ends where they saw no further, and a shut secret door is plain wall.

const SEEN := Rect2(-8, -7, 16, 13)  ## how much of the map comes along
const SIDE := 2.9  ## the people have the floor between these; further out a side wall may come forward
const BACK := -1.25  ## and nothing is built nearer than this behind them
const FRONT := 1.2  ## side walls end here
const EYES := Rect2(-5.6, 1.0, 11.2, 6.0)  ## where the camera can be (Stage.look)
const FINE := 6  ## colours of the map to a square's side
const HIGH := 2.9
const WALLS := ["stone", "cavern", "tavern", "brick", "marble", "wood"]
const DOORS := ["oak", "iron", "rustic", "grate"]
const FLOORS := {cavern = "ground", tavern = "planks", wood = "planks", marble = "marble"}
const GREY := Color("77708a")
const FIRES := {torch = ["ff9a48", 1.7, 3.0], lantern = ["ffb060", 1.6, 3.2], candle = ["ffb060", 0.9, 1.7], brazier = ["ff8a38", 2.0, 3.2], lamp = ["ffb870", 1.5, 3.0]}
const OTHERS := {spell = ["bcd0ff", 1.4, 3.0], daylight = ["fff4dc", 2.0, 4.5], invocation = ["b48aff", 1.1, 2.6], "flame tongue" = ["ff8a38", 1.8, 3.4], "sun blade" = ["fff0c0", 1.7, 3.0], hood = ["ffb060", 0.3, 1.0]}
const DAY := {day = true, sky = "a9d2ee", soft = ["e8f1ff", 0.42], sun = [-48, 30, "fff6e4", 0.74], back = [165, "ffffff", 0.18], lamps = []}
const DIM := {sky = "241f33", soft = ["b8bce8", 0.36], sun = [-44, 28, "ece4ff", 0.42], back = [160, "ffc090", 0.24], lamps = []}
const DUSK := {sky = "56628f", soft = ["b8c0ec", 0.40], sun = [-30, 40, "ffd9b0", 0.46], back = [160, "8ea4ff", 0.24], lamps = []}  # dim and dark outdoors (wild.gd)
const NIGHT := {sky = "1c2a55", soft = ["7f90d4", 0.36], sun = [-46, -36, "cfe0ff", 0.46], back = [155, "8ea4ff", 0.34], lamps = []}
const DARK := {sky = "15121f", soft = ["b4b8ea", 0.30], sun = [-44, 28, "e6dcff", 0.38], back = [160, "ffb070", 0.28], lamps = []}

# ---- what the night tells

static func _point(v: Variant) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) if v is Array and v.size() > 1 and (v[0] is float or v[0] is int) and (v[1] is float or v[1] is int) else Vector2(INF, INF)

static func _tex(v: Variant, of_: Array) -> String:
	return str(v) if str(v) in of_ else ""

## The walls of a night's line: [a, b, "wall" | "door" | "window", open, tex]. What isn't a wall is left out.
static func walls_of(line: Dictionary) -> Array:
	var rooms := []
	for r: Variant in Nights._list(line.get("rooms")):
		var pts := Array(Nights._list(Nights._dict(r).get("pts"))).map(_point)
		if pts.size() > 2 and _tex(r.get("wall_tex"), WALLS) != "":
			rooms.append([PackedVector2Array(pts), str(r.wall_tex)])
	var out := []
	for w: Variant in Nights._list(line.get("walls")):
		var d := Nights._dict(w)
		var a := _point(d.get("a"))
		var b := _point(d.get("b"))
		if not a.is_finite() or not b.is_finite() or a.distance_to(b) < 0.05:
			continue
		var what := str(d.get("k", "wall"))
		var open: bool = d.get("open") is bool and d.open
		var tex := ""
		if what == "door":
			tex = str(d.get("tex", ""))
			tex = tex if tex != "" else str(line.get("door_tex", ""))
			if tex == "secret" and not open:
				what = "wall"
				tex = ""
			elif tex != "secret":
				tex = tex if tex in DOORS else "oak"
		if what != "door":
			what = "window" if what == "window" else "wall"
			tex = _tex(d.get("tex"), WALLS)
			for r: Array in rooms:
				if tex == "" and _on_edge((a + b) * 0.5, r[0]):
					tex = r[1]
			tex = tex if tex != "" else _tex(line.get("wall_tex"), WALLS)
		out.append([a, b, what, open, tex])
	return out

static func _on_edge(p: Vector2, pts: PackedVector2Array) -> bool:
	for i in pts.size():
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])) < 0.3:
			return true
	return false

## The map's own colours, few and soft: FINE to a square's side, without its thin lines. grid: as the night has it. null without a picture.
static func map_of(picture: Image, grid: Dictionary) -> Image:
	var n := Vector2(Nights._num(grid.get("across")), Nights._num(grid.get("down")))
	var one := Vector2(Nights._num(grid.get("w")), Nights._num(grid.get("h")))
	if picture == null or picture.is_empty() or n.x < 1 or n.y < 1 or n.x > 200 or n.y > 200 or one.x <= 0 or one.y <= 0:
		return null
	var from := Vector2(Nights._num(grid.get("x")), Nights._num(grid.get("y"))) * Vector2(picture.get_size())
	var im := picture.get_region(Rect2i(Vector2i(from.round()), Vector2i((n * one * Vector2(picture.get_size())).round().max(Vector2.ONE))))
	im.resize(int(n.x) * FINE, int(n.y) * FINE, Image.INTERPOLATE_LANCZOS)
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_width()
	var h := im.get_height()
	var d := im.get_data()
	for lighter: bool in [true, false]:  # thin dark lines go away: the lightest of three neighbours, then the darkest of three
		for step: int in [3, w * 3]:
			var was := d.duplicate()
			for i in range(step, d.size() - step):
				var a := was[i - step]
				var b := was[i]
				var c := was[i + step]
				d[i] = maxi(a, maxi(b, c)) if lighter else mini(a, mini(b, c))
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, d)

# ---- where, and from which side

static func _turned(p: Vector2, q: int) -> Vector2:
	match q:
		1: return Vector2(-p.y, p.x)
		2: return -p
		3: return Vector2(p.y, -p.x)
	return p

static func _crosses(a: Vector2, b: Vector2, walls: Array) -> bool:
	for w: Array in walls:
		if not (w[2] == "door" and w[3]) and Geometry2D.segment_intersects_segment(a, b, w[0], w[1]) != null:
			return true
	return false

## The part of a wall inside a box, as a length.
static func _within(a: Vector2, b: Vector2, box: Rect2) -> float:
	var t := _span(a, b, box)
	return maxf(0.0, t.y - t.x) * a.distance_to(b)

static func _span(a: Vector2, b: Vector2, box: Rect2) -> Vector2:
	var t := Vector2(0, 1)
	for i in 2:
		var d := b[i] - a[i]
		if absf(d) < 0.0001:
			if a[i] <= box.position[i] or a[i] >= box.end[i]:
				return Vector2.ZERO
		else:
			var u := (box.position[i] - a[i]) / d
			var v := (box.end[i] - a[i]) / d
			t = Vector2(maxf(t.x, minf(u, v)), minf(t.y, maxf(u, v)))
	return t

## {mid, q}: the middle of the picture on the map, and how many quarter turns the map makes. people: where they stood, the one who acts first.
static func _look_from(people: Array, walls: Array) -> Dictionary:
	var first: Vector2 = people[0]
	var rest: Vector2 = people[0]
	if people.size() > 1:
		rest = Vector2.ZERO
		for p: Vector2 in people.slice(1):
			rest += p / (people.size() - 1)
	var want := first + (rest - first) * (0.5 if first.distance_to(rest) <= 4.0 else 1.5 / first.distance_to(rest))
	var near := walls.filter(func(w: Array) -> bool: return Geometry2D.get_closest_point_to_segment(want, w[0], w[1]).distance_to(want) < 10.0)
	if _crosses(first, want, near):
		want = first
	var across := (rest - first).normalized()
	var best := {}
	var most := -INF
	for i in 25:
		var mid := (want + Vector2(i % 5 - 2, i / 5 - 2)).round()
		if mid.distance_to(want) > 2.3 or _crosses(want, mid, near):
			continue
		for q in 4:
			var s := 1.2 * absf(_turned(across, q).x) - 0.5 * mid.distance_to(want) + (0.1 if q == 0 else 0.0)
			var here := near.map(func(w: Array) -> Array: return [_turned(w[0] - mid, q), _turned(w[1] - mid, q), w[2], w[3]])
			for w: Array in here:
				s -= 1.0 * _within(w[0], w[1], Rect2(-2.0, BACK, 4.0, 2.4)) + 0.12 * _within(w[0], w[1], Rect2(-3.0, 1.15, 6.0, 4.0))
				s -= 0.4 * _within(w[0], w[1], Rect2(-SIDE, BACK, 0.9, 2.4)) + 0.4 * _within(w[0], w[1], Rect2(2.0, BACK, 0.9, 2.4))
				if w[2] == "door" and ((w[0] + w[1]) * 0.5).y < BACK and ((w[0] + w[1]) * 0.5).length() < 5.0:
					s += 0.3
			for x: float in [-1.6, 0.0, 1.6]:
				var d := INF
				for w: Array in here:
					var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(x, 0), Vector2(x, -7), w[0], w[1])
					if hit != null:
						d = minf(d, -hit.y)
				if d < INF:
					s += clampf(1.25 - 0.18 * maxf(0.0, d - 2.5), 0.3, 1.1)
			if s > most:
				most = s
				best = {mid = mid, q = q}
	return best

## Which parts of a wall stay: behind the people, or at their sides, and what the camera can see at all.
static func _kept(a: Vector2, b: Vector2) -> Array:
	var cuts := [0.0, 1.0]
	for l: Array in [[0, -SIDE], [0, SIDE], [1, BACK], [1, FRONT], [0, SEEN.position.x], [0, SEEN.end.x], [1, SEEN.position.y]]:
		var d: float = b[l[0]] - a[l[0]]
		if absf(d) > 0.0001:
			var t: float = (l[1] - a[l[0]]) / d
			if t > 0.001 and t < 0.999:
				cuts.append(t)
	cuts.sort()
	var out := []
	for i in cuts.size() - 1:
		var m := a.lerp(b, (cuts[i] + cuts[i + 1]) * 0.5)
		if m.x > SEEN.position.x and m.x < SEEN.end.x and m.y > SEEN.position.y and (m.y < BACK or (absf(m.x) > SIDE and m.y < FRONT)):
			if not out.is_empty() and is_equal_approx(out.back()[1], cuts[i]):
				out.back()[1] = cuts[i + 1]
			else:
				out.append([cuts[i], cuts[i + 1]])
	return out

## The room around these people. line: the night's walls, map: map_of() or null, light: "day", "dim", "dark".
## {} when there is nothing to build: no walls told of and no map.
static func of(line: Dictionary, map: Image, light: String, people: Array) -> Dictionary:
	var walls := walls_of(line)
	if (walls.is_empty() and map == null) or people.is_empty():
		return {}
	var at := _look_from(people, walls)
	var mid: Vector2 = at.mid
	var q: int = at.q
	var out := {mid = mid, q = q, light = light if light in ["day", "dim", "dark"] else "day", walls = [], lamps = []}
	var kinds := {}
	for w: Array in walls:
		var a := _turned(w[0] - mid, q)
		var b := _turned(w[1] - mid, q)
		if w[2] == "door":  # whole or not at all
			var m := (a + b) * 0.5
			if SEEN.has_point(m) and not _kept(m - (b - a) * 0.01, m + (b - a) * 0.01).is_empty():
				out.walls.append([a, b, "door", w[3], w[4], ""])
			continue
		if w[4] != "":
			kinds[w[4]] = kinds.get(w[4], 0.0) + _within(a, b, SEEN)
		for part: Array in _kept(a, b):
			if a.distance_to(b) * (part[1] - part[0]) > 0.15:
				out.walls.append([a.lerp(b, part[0]), a.lerp(b, part[1]), w[2], w[3], w[4], ""])
	if out.walls.is_empty() and map == null:
		return {}
	var own := ""  # what most walls here are made of
	for k: String in kinds:
		if own == "" or kinds[k] > kinds[own]:
			own = k
	if map:
		_colours(out, map, mid, q)
	var auto: Array = out.walls.filter(func(w: Array) -> bool: return w[4] == "" and w[2] != "door")
	var tint := _under(map, mid, q, auto).to_html(false) if map and auto else ""
	for w: Array in auto:
		w[4] = "stone"
		w[5] = tint
	out.walls = _joined(out.walls)
	out.floor = FLOORS.get(own, "ground" if out.light == "day" and own == "" else "flags")
	var lamps := []
	for l: Variant in Nights._list(line.get("lights")):
		var p := _point(Nights._dict(l).get("at"))
		if p.is_finite():
			p = _turned(p - mid, q)
			if absf(p.x) < 7.0 and p.y > -6.5 and p.y < 3.0:
				lamps.append([p, str(l.get("k", "torch"))])
	lamps.sort_custom(func(a: Array, b: Array) -> bool: return a[0].length() < b[0].length())
	out.lamps = lamps.slice(0, 4)
	if map:
		var floor_ := Image.new()
		floor_.load_png_from_buffer(out.map)
		var wild := Wild.of(map, mid, q, walls, floor_)
		if wild:
			out.wild = wild
			out.map = floor_.save_png_to_buffer()
			if own == "":
				out.floor = "ground"
	return out

## Under the open sky: by day, or where the land goes on.
static func _open(room: Dictionary) -> bool:
	return room.light == "day" or room.has("wild")

## The piece of the map that comes along, turned like the room, bright enough to be a floor. It is kept as a small file.
static func _colours(out: Dictionary, map: Image, mid: Vector2, q: int) -> void:
	var inside := Rect2(Vector2.ZERO, Vector2(map.get_size()) / FINE)
	var size := Vector2i(SEEN.size) * FINE
	var im := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var back := (4 - q) % 4
	var sum := 0.0
	var n := 0
	for y in size.y:
		for x in size.x:
			var p := mid + _turned(SEEN.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / FINE, back)
			var c := map.get_pixelv(Vector2i((p * FINE).floor()).clamp(Vector2i.ZERO, map.get_size() - Vector2i.ONE))
			im.set_pixel(x, y, c)
			if inside.has_point(p):
				sum += c.v
				n += 1
	var up := clampf(0.60 / maxf(sum / maxi(n, 1), 0.05), 0.8, 2.4)
	for y in size.y:
		for x in size.x:
			var c := im.get_pixel(x, y)
			im.set_pixel(x, y, Color.from_hsv(c.h, minf(c.s * 1.15, 0.75), minf(c.v * up + 0.03, 0.86)))
	out.map = im.save_png_to_buffer()
	var a := _turned(inside.position - mid, q)
	out.edge = Rect2(a, Vector2.ZERO).expand(_turned(inside.end - mid, q))  # the map ends here

## Walls that go straight on are one: no seam tells where a shut secret door is.
static func _joined(walls: Array) -> Array:
	var out := []
	for w: Array in walls:
		var i := 0
		while i < out.size() and w[2] == "wall":
			var o: Array = out[i]
			var whole := _one_line(o, w) if o[2] == "wall" and o[4] == w[4] else []
			if whole:
				w = [whole[0], whole[1], "wall", w[3], w[4], w[5]]
				out.remove_at(i)
				i = 0  # longer now, it may reach another
			else:
				i += 1
		out.append(w)
	return out

static func _one_line(o: Array, w: Array) -> Array:
	for i in 2:
		for k in 2:
			var u: Vector2 = o[1 - i] - o[i]
			var v: Vector2 = w[1 - k] - w[k]
			if o[i].distance_to(w[k]) < 0.05 and u.dot(v) < 0 and absf(u.normalized().cross(v.normalized())) < 0.02:
				return [o[1 - i], w[1 - k]]
	return []

## The map's colour along these walls: most maps have them drawn there. One for all of them.
static func _under(map: Image, mid: Vector2, q: int, walls: Array) -> Color:
	var sum := Vector3.ZERO
	var n := 0
	for w: Array in walls:
		var long := ceili(w[0].distance_to(w[1]) * 3.0)
		for i in long:
			var p: Vector2 = mid + _turned(w[0].lerp(w[1], (i + 0.5) / long), (4 - q) % 4)
			var c := map.get_pixelv(Vector2i((p * FINE).floor()).clamp(Vector2i.ZERO, map.get_size() - Vector2i.ONE))
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	sum /= maxi(n, 1)
	var its := Color(sum.x, sum.y, sum.z)
	if its.v > 0.8 and its.s < 0.12:  # a white map: grey stone
		return GREY
	return Color.from_hsv(its.h, minf(its.s, 0.42), clampf(its.v, 0.46, 0.66))

## How far to the right of a the camera sees b.
static func across(room: Dictionary, a: Vector2, b: Vector2) -> float:
	return _turned(b - a, room.q).x

## From above, for its card: the map's colours, the walls that stand, the doors and the lights.
static func picture(room: Dictionary, wide := 256) -> Image:
	var see := Rect2(-5, -7, 10, 10)
	var im := Image.create_empty(wide, wide, false, Image.FORMAT_RGB8)
	im.fill(Color("5b5670"))
	if room.has("map"):
		var pic := Image.new()
		if pic.load_png_from_buffer(room.map) == OK:
			pic = pic.get_region(Rect2i(Vector2i((see.position - SEEN.position) * FINE), Vector2i(see.size) * FINE))
			pic.resize(wide, wide, Image.INTERPOLATE_CUBIC)
			im = pic
			im.convert(Image.FORMAT_RGB8)
	var one := wide / see.size.x
	var dab := func(p: Vector2, size: float, c: Color) -> void:
		im.fill_rect(Rect2i(Vector2i(((p - see.position - Vector2.ONE * size * 0.5) * one).round()), Vector2i.ONE * roundi(size * one)), c)
	for round_: Array in [[0.50, Color("2a2636")], [0.32, Color("a9a2bd")]]:  # an edge first, then what is inside it
		for w: Array in room.walls:
			var c: Color = round_[1]
			if w[2] == "door" and round_[0] < 0.5:
				if w[3]:
					continue
				c = Color("a8683a")
			for i in ceili(w[0].distance_to(w[1]) * 8.0) + 1:
				dab.call(w[0].move_toward(w[1], i / 8.0), round_[0], c)
	var wild: Dictionary = room.get("wild", {})
	for kind: String in ["rock", "bush", "cactus", "tree", "fir"]:
		for t: Vector3 in wild.get(kind, PackedVector3Array()):
			var col: Color = {rock = Color("9a8772"), cactus = Color("6b8f4c"), fir = Color("d6deea") if wild.get("land") == "snow" else Color("437353")}.get(kind, Color("55803f"))
			for a: Array in [[0.0, 0.0, 1.0, 0.75], [-0.1, -0.12, 0.8, 1.0], [-0.18, -0.2, 0.4, 1.16]]:  # its shadow, itself, the light on it
				for q: Vector2 in [Vector2(1, 0.62), Vector2(0.62, 1), Vector2(0.86, 0.86)]:
					var big: Vector2 = q * (1.7 * t.z * a[2])
					im.fill_rect(Rect2i(Vector2i(((Vector2(t.x + a[0], t.y + a[1]) - big * 0.5 - see.position) * one).round()), Vector2i((big * one).round())), Color(col.r * a[3], col.g * a[3], col.b * a[3]))
	for l: Array in room.lamps:
		dab.call(l[0], 0.5, Color("ffb648"))
	return im

# ---- the scene

static var _made := {}  ## the last few, ready: moments of one fight share their room

## The light that belongs to it, in the words of Stage.PLACES.
static func light_of(room: Dictionary) -> Dictionary:
	var p: Dictionary = {day = DAY, dim = DUSK if room.has("wild") else DIM, dark = NIGHT if room.has("wild") else DARK}[room.get("light", "day")].duplicate()
	p.lamps = []
	for l: Array in room.lamps:
		var f: Array = FIRES.get(l[1], OTHERS.get(l[1], FIRES.torch))
		var spot := _on_wall(room, l)
		var at: Vector2 = spot[0] + spot[1] * 0.35 if spot else l[0]
		p.lamps.append([at.x * Clay.SQUARE, 1.35, at.y * Clay.SQUARE, f[0], f[1] * (0.5 if room.light == "day" else 1.0), f[2]])
	return p

## A torch near a wall hangs on it: [the place, the way it looks], or [] when it stands on the floor.
static func _on_wall(room: Dictionary, l: Array) -> Array:
	var best := []
	var near := 1.1
	for w: Array in room.walls:
		if w[2] == "wall" and w[0].distance_to(w[1]) > 0.6:
			var way: Vector2 = (w[1] - w[0]).normalized()
			var p := Geometry2D.get_closest_point_to_segment(l[0], w[0] + way * 0.25, w[1] - way * 0.25)
			if p.distance_to(l[0]) < near:
				near = p.distance_to(l[0])
				var n := way.orthogonal()
				n = n if n.dot(l[0] - p) > 0 or (absf(n.dot(l[0] - p)) < 0.01 and n.dot(-p) > 0) else -n
				best = [p, n]
	return best

## What is in the way in it, in metres, corners each: the walls (and all that is behind them), shut doors, the posts of open ones,
## bowls of fire, and what grows near.
static func solid(room: Dictionary) -> Array:
	var all := []
	for w: Array in room.walls:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var way := (b - a).normalized()
		var off := way.orthogonal()
		off = off if off.dot((a + b) * 0.5) > 0 else -off  # away from the people
		var half := 0.30 if w[4] == "cavern" else 0.21
		if w[2] == "door" and w[3]:
			for p: Vector2 in [a, b]:
				all.append([p - way * 0.12 - off * 0.23, p + way * 0.12 - off * 0.23, p + way * 0.12 + off * 0.23, p - way * 0.12 + off * 0.23])
		else:
			all.append([a - off * half, b - off * half, b + off * 4.0, a + off * 4.0])
	var circle := func(p: Vector2, r: float) -> void: all.append(range(10).map(func(i: int) -> Vector2: return p + Vector2.from_angle(TAU * i / 10.0) * r))
	for l: Array in room.lamps:
		if FIRES.has(l[1]) and _on_wall(room, l).is_empty() and not Rect2(-2.0, -1.1, 4.0, 8.0).has_point(l[0]):
			circle.call(l[0], 0.24)
	var wild: Dictionary = room.get("wild", {})
	for kind: String in ["tree", "fir", "bush", "rock", "cactus"]:
		for t: Vector3 in wild.get(kind, PackedVector3Array()):
			if t.y > -4.0 and absf(t.x) < 4.0:
				circle.call(Vector2(t.x, t.y), t.z * (0.45 if kind in ["bush", "rock"] else 0.18))
	return all.map(func(pts: Array) -> Array: return pts.map(func(p: Vector2) -> Vector2: return p * Clay.SQUARE))

static func build(room: Dictionary) -> Node3D:
	var key := hash(room)
	if not _made.has(key):
		while _made.size() > 3:
			_made.erase(_made.keys()[0])
		_made[key] = meshes(room)
	var top := Node3D.new()
	for m: Array in _made[key]:
		var i: GeometryInstance3D
		if m[1] is MultiMesh:
			i = MultiMeshInstance3D.new()
			i.multimesh = m[1]
		else:
			i = MeshInstance3D.new()
			i.mesh = m[1]
		i.name = m[0]
		i.position = m[2]
		top.add_child(i)
	return top

## [name, mesh, where]: Street (what stands), Floor (with the map on it), Glow (flames, windows), Far (the land beyond, outdoors), and what grows there.
static func meshes(room: Dictionary) -> Array:
	var k := Clay.new(7)
	k.fire = Clay.new(8)
	var solid: Array = room.walls.filter(func(w: Array) -> bool: return not (w[2] == "door" and (w[3] or w[4] == "grate")))
	for w: Array in room.walls:
		if _in_sight([w[0].lerp(w[1], 0.03), (w[0] + w[1]) * 0.5, w[0].lerp(w[1], 0.97)], solid.filter(func(o: Array) -> bool: return o != w)):
			_wall(k, w, room)
	for l: Array in room.lamps:
		if not FIRES.has(l[1]):
			continue
		var spot := _on_wall(room, l)
		if spot:
			k.at = Transform3D(Basis(Vector3.UP, atan2(spot[1].x, spot[1].y)), Vector3(spot[0].x + spot[1].x * 0.2, 0, spot[0].y + spot[1].y * 0.2))
			k.thing("torch")
		elif not Rect2(-2.0, -1.1, 4.0, 8.0).has_point(l[0]):  # not in the middle of the people, nor before them
			_stand(k, l[0])
	_corners(k, room, solid)
	var out := []
	if not k.ix.is_empty():
		out.append(["Street", k.mesh(Clay.SQUARE), Vector3.ZERO])
		out.back()[1].surface_set_material(0, _plain())
	if not k.fire.ix.is_empty():
		out.append(["Glow", k.fire.mesh(Clay.SQUARE), Vector3.ZERO])
		out.back()[1].surface_set_material(0, _plain())
	var day := _open(room)
	var pic: Image = null
	if room.has("map"):
		pic = Image.new()
		if pic.load_png_from_buffer(room.map) != OK:
			pic = null
	var f := Clay.new(11)
	var edge: Rect2 = room.get("edge", SEEN)
	var white := func(_p: Vector2) -> Color: return Color(0.93, 0.93, 0.93) if pic else GREY
	for z in int(SEEN.size.y):
		for x in int(SEEN.size.x):
			var mid := SEEN.position + Vector2(x + 0.5, z + 0.5)
			if not day and not edge.has_point(mid):
				continue
			if not _in_sight([mid], solid):
				continue
			var kind: String = room.floor
			if pic and kind != "ground":  # grass and earth among the stones
				var c := pic.get_pixel(int((x + 0.5) * FINE), int((z + 0.5) * FINE))
				if c.s > 0.18 and c.h > 0.17 and c.h < 0.48:
					kind = "ground"
			if pic and room.has("wild"):
				kind = "water" if _wet(pic, x, z) else kind
				f.bank = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d: Vector2i) -> bool: return _wet(pic, x + d.x, z + d.y))
			f.floor_(kind, x, z, white)
	if pic and room.has("wild"):  # under it all, else there is a black gap where grass and water don't meet
		var low := edge.intersection(SEEN) if not day else SEEN
		f.box(Vector3(low.get_center().x - SEEN.position.x, -0.16, low.get_center().y - SEEN.position.y), Vector3(low.size.x, 0.2, low.size.y), 0.0, Color(0.85, 0.85, 0.85), Vector3.ZERO, 0.0, Basis.IDENTITY, 1.0, 9.0, 8)
	f.over = SEEN.size
	var t := _plain()
	if pic:
		t.albedo_texture = ImageTexture.create_from_image(pic)
		t.texture_repeat = false
	if not f.ix.is_empty():
		out.append(["Floor", f.mesh(Clay.SQUARE), Vector3(SEEN.position.x, 0, SEEN.position.y) * Clay.SQUARE])
		out.back()[1].surface_set_material(0, t)
	if day:
		var far := Clay.new(5)
		var c := GREY
		if pic:
			var one := pic.get_region(Rect2i(0, 0, pic.get_width(), FINE * 2))  # what lies furthest away
			one.resize(1, 1, Image.INTERPOLATE_LANCZOS)
			c = one.get_pixel(0, 0)
		c = Color(room.wild.ground) if room.has("wild") and room.wild.has("ground") else c
		far.box(Vector3(0, -0.40, -14), Vector3(90, 0.5, 60), 0.0, c.darkened(0.08), Vector3.ZERO, 0.0, Basis.IDENTITY, 1.0, 99.0, 8)
		var hill := Color.from_hsv(0.25, 0.42, 0.56)
		if room.has("wild"):
			hill = {sand = Color("c79f68"), snow = Color("c3cede")}.get(room.wild.get("land"), hill)
			if pic:
				_goes_on(far, pic, c.darkened(0.08))
		for h: Array in [[-17, -34, 12, 0.30], [4, -42, 17, 0.24], [21, -32, 10, 0.34]]:  # soft hills behind it all
			far.turned(Vector3(h[0], -0.6, h[1]), [Vector2(h[2], 0), Vector2(h[2] * 0.93, h[2] * h[3] * 0.38), Vector2(h[2] * 0.71, h[2] * h[3] * 0.71), Vector2(h[2] * 0.38, h[2] * h[3] * 0.93), Vector2(0.001, h[2] * h[3])],
				hill.lerp(Color(DAY.sky), 0.02 + h[3] * 0.3), Basis.IDENTITY, 0.0, 24)
		out.append(["Far", far.mesh(Clay.SQUARE), Vector3.ZERO])
		out.back()[1].surface_set_material(0, _plain())
	if room.has("wild") and pic:
		out.append_array(Wild.meshes(room, pic, solid))
	return out

## Whether a square of the floor is water: wherever you look, at its sides and in its middle.
static func _wet(pic: Image, x: int, z: int) -> bool:
	return Rect2i(Vector2i.ZERO, Vector2i(SEEN.size)).has_point(Vector2i(x, z)) and [Vector2(0.2, 0.5), Vector2(0.5, 0.5), Vector2(0.8, 0.5), Vector2(0.5, 0.2), Vector2(0.5, 0.8)].all(
		func(p: Vector2) -> bool: return Wild.is_water(pic.get_pixel(int((x + p.x) * FINE), int((z + p.y) * FINE))))

## Behind the map's edge its last colours go on and fade: a road doesn't just stop.
static func _goes_on(far: Clay, pic: Image, to: Color) -> void:
	var row := pic.get_region(Rect2i(0, 0, pic.get_width(), FINE))
	row.resize(int(SEEN.size.x) * 2, 1, Image.INTERPOLATE_LANCZOS)
	var n := row.get_width()
	var first := far.v.size()
	for j in 9:
		for i in n + 1:
			var c := row.get_pixel(mini(i, n - 1), 0).lerp(row.get_pixel(maxi(i - 1, 0), 0), 0.5)
			var side := smoothstep(0.0, 3.0, float(mini(i, n - i)))  # soft at its sides
			far._put(Vector3(SEEN.position.x + i * 0.5, lerpf(-0.01, -0.14, j / 8.0), SEEN.position.y + 0.05 - j * 1.3), Vector3.UP, to.lerp(c, side * (1.0 - j / 8.0) if j else 1.0), 0.0, 1.0)
	for j in 8:
		for i in n:
			var q := first + j * (n + 1) + i
			for e: int in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]:
				far.ix.append(e)

## A post where two walls meet, and where a side wall is cut off.
static func _corners(k: Clay, room: Dictionary, solid: Array) -> void:
	var high: float = 2.4 if _open(room) else HIGH
	var ends := []  # [place, the ways its walls run, one of them]
	for w: Array in room.walls:
		if w[2] == "door":
			continue
		for i in 2:
			var way: Vector2 = (w[1 - i] - w[i]).normalized()
			var known := false
			for e: Array in ends:
				if e[0].distance_to(w[i]) < 0.2:
					e[1].append(way)
					known = true
			if not known:
				ends.append([w[i], [way], w])
	for e: Array in ends:
		var bend: bool = e[1].any(func(v: Vector2) -> bool: return absf(v.cross(e[1][0])) > 0.4)
		var cut: bool = absf(e[0].y - FRONT) < 0.02 and absf(e[0].x) > SIDE - 0.1
		if not (bend or cut) or not _in_sight([e[0]], solid.filter(func(o: Array) -> bool: return minf(o[0].distance_to(e[0]), o[1].distance_to(e[0])) > 0.2)):
			continue
		var w: Array = e[2]
		var col: Color = {brick = Color("8f4436"), marble = Color("c9c6cd"), tavern = Clay.DARK, wood = Clay.DARK, cavern = Color("7d6a55")}.get(w[4], GREY)
		if w[5] != "":
			col = col.lerp(Color(w[5]), 0.6)
		var wide: float = {tavern = 0.36, wood = 0.34, cavern = 0.66}.get(w[4], 0.50)
		k.foot = 0.45
		k.box(Vector3(e[0].x, high * 0.5 + 0.03, e[0].y), Vector3(wide, high + 0.06, wide), 0.20 if w[4] == "cavern" else 0.06, col, Vector3.ZERO, 0.09 if w[4] == "cavern" else 0.02, Basis.IDENTITY, 2.2, 0.3, 59)
		k.foot = 0.0

static func _plain() -> StandardMaterial3D:
	return Clay.clay()

## Whether the camera can see one of these places from somewhere. A wall's end hides nothing.
static func _in_sight(places: Array, solid: Array) -> bool:
	for p: Vector2 in places:
		for eye: Vector2 in [Vector2(0, 5.5), Vector2(-4.5, 5.0), Vector2(4.5, 5.0), Vector2(-2.2, 1.6), Vector2(2.2, 1.6)]:
			var free := true
			for w: Array in solid:
				if Geometry2D.segment_intersects_segment(eye, p + (eye - p).normalized() * 0.05, w[0], w[1]) != null:
					free = false
					break
			if free:
				return true
	return false

static func _wall(k: Clay, w: Array, room: Dictionary) -> void:
	var a: Vector2 = w[0]
	var b: Vector2 = w[1]
	var eyes := EYES.get_center()
	if (b - a).orthogonal().dot(eyes - a) > 0:  # its front, +z, is the side towards the camera
		a = w[1]
		b = w[0]
	var side := (b - a).orthogonal()
	k.both = [EYES.position, EYES.end, Vector2(EYES.position.x, EYES.end.y), Vector2(EYES.end.x, EYES.position.y)].any(func(e: Vector2) -> bool: return side.dot(e - a) > 0)
	var long := a.distance_to(b)
	var high: float = 2.4 if _open(room) else HIGH
	var turn := Basis(Vector3.UP, -(b - a).angle())
	var tint := Color(w[5]) if w[5] != "" else Color.TRANSPARENT
	k.at = Transform3D(turn, Vector3(a.x, 0, a.y))
	if w[2] == "door":
		var beside := _next_to(room, w)
		var leaves := maxi(1, roundi(long))
		var one := long / leaves
		for i in leaves:
			var m := a.lerp(b, (i + 0.5) / leaves)
			var other := i % 2 == 1  # the second of a pair opens the other way
			k.at = Transform3D(turn * Basis.from_scale(Vector3(one * (-1.0 if other else 1.0), 1, 1 if not other else -1)), Vector3(m.x, 0, m.y))
			k.door(w[4], 82.0 if w[3] else 0.0, beside[0], 1 if other or i < leaves - 1 else 3)
		k.at = Transform3D(turn, Vector3(a.x, 2.12, a.y))
		k.wall(beside[0], long, high - 2.12, beside[1])
	else:
		k.wall(w[4], long, high, tint)
		if w[2] == "window":
			var many := maxi(1, floori(long / 1.6))
			for i in many:
				var m := a.lerp(b, (i + 0.5) / many) - side.normalized() * 0.16
				k.at = Transform3D(turn, Vector3(m.x, 0, m.y))
				k.thing("window")
	k.both = true
	k.at = Transform3D.IDENTITY

## What the wall is made of that a door is in: [kind, tint].
static func _next_to(room: Dictionary, door: Array) -> Array:
	var best := ["stone", Color.TRANSPARENT]
	var near := INF
	for w: Array in room.walls:
		if w[2] != "door":
			var d: float = minf(minf(w[0].distance_to(door[0]), w[1].distance_to(door[1])), minf(w[0].distance_to(door[1]), w[1].distance_to(door[0])))
			if d < near:
				near = d
				best = [w[4], Color(w[5]) if w[5] != "" else Color.TRANSPARENT]
	return best

## A bowl of fire on a leg, for a light that isn't on a wall.
static func _stand(k: Clay, p: Vector2) -> void:
	k.at = Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y))
	k.turned(Vector3.ZERO, [Vector2(0.0001, 0), Vector2(0.24, 0), Vector2(0.22, 0.05), Vector2(0.05, 0.10), Vector2(0.045, 0.95), Vector2(0.08, 1.0), Vector2(0.21, 1.10), Vector2(0.24, 1.22), Vector2(0.20, 1.22), Vector2(0.0001, 1.12)], Clay.IRON, Basis.IDENTITY, 0.004, 14)
	k.flame(Vector3(0, 1.30, 0), 0.13)
	k.at = Transform3D.IDENTITY
