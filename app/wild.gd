class_name Wild
extends RefCounted
## The outdoors of a game night's room (room.gd): trees, bushes and rocks in clay where the map has them, grass, flowers and reeds
## on its floor, and a wood further off. of() finds them in the map's colours and gives a small Dictionary, which the panel keeps
## with its room; meshes() makes them. Places are the room's own: a square is 1, the people stand at 0, 0.

const FEW := 2  ## looks at the map in so many steps to a square's side
enum {OTHER, GRASS, LEAVES, WATER, SAND, SNOW}
const FAR := Rect2(-14, -14.5, 28, 7.2)  ## the wood further off
const ROUND_ := [Color("6c9a4c"), Color("5f8a4c"), Color("7da552")]
const PINE := [Color("4c7f5a"), Color("437353"), Color("568a5c")]
const BARK := Color("7a5638")
const PETALS := ["f6d257", "f4f0e4", "e07a8c", "a58ae0"]

static var _known := []  ## the last map, and what is on it
static var _made := {}  ## the plants, ready

# ---- what the map tells

## What lies where: {w, h, at = a byte for each step, leaf = the colour of its trees}.
static func land_of(map: Image) -> Dictionary:
	if _known and _known[0] == map:
		return _known[1]
	var w := maxi(1, map.get_width() / Room.FINE * FEW)
	var h := maxi(1, map.get_height() / Room.FINE * FEW)
	var im: Image = map.duplicate()
	im.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var at := PackedByteArray()
	at.resize(w * h)
	var many := PackedInt32Array()  # of each brightness, the green ones
	many.resize(32)
	var greens := 0
	for i in w * h:
		var c := im.get_pixel(i % w, i / w)
		var a := OTHER
		if c.s > 0.15 and c.h > 0.165 and c.h < 0.47 and c.v > 0.08:
			a = GRASS
			many[int(c.v * 31.99)] += 1
			greens += 1
		elif c.s > 0.24 and c.h >= 0.47 and c.h < 0.68 and c.v > 0.2:
			a = WATER
		elif c.v > 0.62 and c.s > 0.16 and c.s < 0.58 and c.h > 0.075 and c.h <= 0.165:
			a = SAND
		elif c.v > 0.78 and c.s > 0.025 and c.s < 0.24 and c.h > 0.48 and c.h < 0.74:
			a = SNOW
		at[i] = a
	var out := {w = w, h = h, at = at, leaf = Color.TRANSPARENT}
	var cut := _between(many, greens)
	if cut > 0:
		var sum := Vector3.ZERO
		var n := 0
		for i in w * h:
			if at[i] == GRASS:
				var c := im.get_pixel(i % w, i / w)
				if c.v * 31.99 < cut:
					at[i] = LEAVES
					sum += Vector3(c.r, c.g, c.b)
					n += 1
		sum /= maxi(n, 1)
		out.leaf = Color(sum.x, sum.y, sum.z)
	_known = [map, out]
	return out

## Trees are darker than the grass they stand on: the brightness between the two, 0 when there is only one kind of green.
static func _between(many: PackedInt32Array, all: int) -> int:
	if all < 12:
		return 0
	var sum := 0.0
	for i in 32:
		sum += i * many[i]
	var below := 0.0
	var n := 0
	var best := 0.0
	var cut := 0
	for i in 31:
		n += many[i]
		below += i * many[i]
		if n == 0 or n == all:
			continue
		var apart := (sum - below) / (all - n) - below / n
		var worth := apart * apart * n * (all - n)
		if worth > best:
			best = worth
			cut = i + 1 if apart > 2.6 and n < all * 0.8 else 0
	return cut

static func _look(land: Dictionary, p: Vector2) -> int:
	var i := Vector2i((p * FEW).floor()).clamp(Vector2i.ZERO, Vector2i(land.w - 1, land.h - 1))
	return land.at[i.y * land.w + i.x]

## What grows around the people: {land = "green" | "sand" | "snow", leaf = colour, tree | fir | bush | rock | cactus = PackedVector3Array(x, z, size)},
## {} indoors. mid, q: as Room.of() has them. walls: the night's, on the map. room_map: the room's piece of the map; the drawn trees go from it.
static func of(map: Image, mid: Vector2, q: int, walls: Array, room_map: Image) -> Dictionary:
	var land := land_of(map)
	var back := (4 - q) % 4
	var inside := Rect2(Vector2.ZERO, Vector2(land.w, land.h) / FEW)
	var see := Rect2i(Vector2i(Room.SEEN.position) * FEW, Vector2i(Room.SEEN.size) * FEW)
	var here := PackedByteArray()  # the part around the people, turned like the room
	here.resize(see.size.x * see.size.y)
	var count := [0, 0, 0, 0, 0, 0]
	var n := 0
	for y in see.size.y:
		for x in see.size.x:
			var p := mid + Room._turned((Vector2(see.position + Vector2i(x, y)) + Vector2(0.5, 0.5)) / FEW, back)
			if inside.has_point(p):
				var a := _look(land, p)
				here[y * see.size.x + x] = a
				count[a] += 1
				n += 1
	if n == 0:
		return {}
	var its := ""
	if count[GRASS] + count[LEAVES] > n * 0.25:
		its = "green"
	elif count[SNOW] > n * 0.5:
		its = "snow"
	elif count[SAND] > n * 0.6 and walls.all(func(w: Array) -> bool: return not w[4] in ["tavern", "wood", "marble"]):
		its = "sand"
	else:
		return {}
	var near := []
	for w: Array in walls:
		var o: Array = [Room._turned(w[0] - mid, q), Room._turned(w[1] - mid, q), w[2], w[3], w[4]]
		if Room._within(o[0], o[1], Rect2(-16, -16, 32, 24)) > 0.0:
			near.append(o)
	var solid := near.filter(func(w: Array) -> bool: return not (w[2] == "door" and (w[3] or w[4] == "grate")))
	var out := {land = its, leaf = land.leaf.to_html(false) if land.leaf.a > 0 else ""}
	var found := []  # [place, size, kind]
	var plain := _clear(room_map, here, see.size, its)
	if plain.a > 0:
		out.ground = plain.to_html(false)
	var free := func(p: Vector2, r: float) -> bool:
		if not (p.y < Room.BACK - 0.35 - r * 0.6 or (absf(p.x) > Room.SIDE + r * 0.75 and p.y < 0.4)):
			return false
		if near.any(func(w: Array) -> bool: return Geometry2D.get_closest_point_to_segment(p, w[0], w[1]).distance_to(p) < 0.35 + r * 0.8):
			return false
		if found.any(func(f: Array) -> bool: return f[0].distance_to(p) < 0.62 * (f[1] + r) * (1.0 if r > 0.5 else 1.2)):
			return false
		return Room._in_sight([p], solid)
	if its != "green":  # whatever is green on snow or sand is a plant
		for i in here.size():
			here[i] = LEAVES if here[i] == GRASS else here[i]
	var deep := _deep(here, see.size)
	var order := range(here.size()).filter(func(i: int) -> bool: return deep[i] > 0)
	order.sort_custom(func(a: int, b: int) -> bool: return deep[a] > deep[b] if deep[a] != deep[b] else _hash(a) < _hash(b))
	for i: int in order:
		var p := (Vector2(see.position + Vector2i(i % see.size.x, i / see.size.x)) + Vector2(0.5, 0.5)) / FEW
		p += Vector2(_hash(i + 5) - 0.5, _hash(i + 9) - 0.5) * 0.3
		var r := clampf(deep[i] / float(FEW) * 0.9, 0.35, 1.0 + 0.25 * _hash(i))
		if found.size() < 40 and free.call(p, r):
			found.append([p, r, "bush" if r < 0.6 or its == "sand" else "fir" if its == "snow" or _hash(i * 3 + 1) < _firs(land.leaf) else "tree"])
	for i in 96:  # further off, where the map ends or goes on the same
		var p := FAR.position + Vector2((i % 16 + 0.15 + 0.7 * _hash(i)) / 16.0, (i / 16 + 0.1 + 0.8 * _hash(i + 300)) / 6.0) * FAR.size
		var on := mid + Room._turned(p, back)
		var a := _look(land, on)
		var r := 0.85 + 0.5 * _hash(i + 77)
		var luck := _hash(i + 511)
		match its:
			"green":
				if (a == LEAVES or (a == GRASS and luck < (0.30 if inside.has_point(on) else 0.62))) and free.call(p, r * 0.8):
					found.append([p, r, "fir" if _hash(i * 3 + 2) < _firs(land.leaf) else "tree"])
			"snow":
				if a == SNOW and luck < 0.45 and free.call(p, r):
					found.append([p, r, "fir"])
			"sand":
				if a == SAND and luck < 0.18 and free.call(p, r):
					found.append([p, r * (0.85 if luck < 0.06 else 0.75), "cactus" if luck < 0.06 else "rock"])
	for f: Array in found:
		if not out.has(f[2]):
			out[f[2]] = PackedVector3Array()
		out[f[2]].append(Vector3(snappedf(f[0].x, 0.01), snappedf(f[0].y, 0.01), snappedf(f[1], 0.01)))
	return out

## A tree drawn on the map would be a dark spot on the floor: the ground around it goes on there. Its colour comes back.
static func _clear(im: Image, here: PackedByteArray, size: Vector2i, its: String) -> Color:
	var ground: int = {green = GRASS, snow = SNOW, sand = SAND}[its]
	var one := im.get_width() / size.x
	var rim := {}  # with a step around them: a drawn tree has a soft edge and a shadow
	for i in here.size():
		if here[i] == LEAVES:
			for k in 9:
				var at := Vector2i(i % size.x + k % 3 - 1, i / size.x + k / 3 - 1)
				if Rect2i(Vector2i.ZERO, size).has_point(at) and here[at.y * size.x + at.x] != WATER:
					rim[at] = true
	var sum := Vector3.ZERO
	var n := 0
	for i in here.size():
		var at := Vector2i(i % size.x, i / size.x)
		if here[i] == ground and not rim.has(at):
			var c := im.get_pixelv(at * one + Vector2i.ONE * (one / 2))
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return Color.TRANSPARENT
	var plain := Color(sum.x / n, sum.y / n, sum.z / n)
	for at: Vector2i in rim:
		var road := here[at.y * size.x + at.x] == OTHER
		for i in one * one:
			var px := at * one + Vector2i(i % one, i / one)
			var c := im.get_pixelv(px)
			im.set_pixelv(px, plain.lerp(c, clampf(1.0 - absf(c.v - 0.62) * 6.0, 0.0, 1.0) if road else 0.0))  # a road beside a tree stays
	return plain

## The colder the green of a map's trees, the more of them are firs.
static func _firs(leaf: Color) -> float:
	return 0.25 if leaf.a == 0 else clampf(remap(leaf.h, 0.26, 0.40, 0.12, 0.9), 0.12, 0.9)

## How far each step among the leaves is from their edge, in steps.
static func _deep(here: PackedByteArray, size: Vector2i) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(here.size())
	for round_ in 2:
		for k in here.size():
			var i := k if round_ == 0 else here.size() - 1 - k
			if here[i] != LEAVES:
				continue
			var x := i % size.x
			var y := i / size.x
			var s := 1 if round_ else -1
			var a := d[i + s] if x + s >= 0 and x + s < size.x else 2
			var b := d[i + s * size.x] if y + s >= 0 and y + s < size.y else 2
			d[i] = mini(a, b) + 1 if round_ == 0 else mini(d[i], mini(a, b) + 1)
	return d

static func _hash(i: int) -> float:
	return fposmod(sin(i * 127.1 + 3.7) * 43758.5453, 1.0)

# ---- the scene

## [name, MultiMesh, where] for all that grows. pic: the room's piece of the map.
static func meshes(room: Dictionary, pic: Image, solid: Array) -> Array:
	var wild: Dictionary = room.wild
	var leaf := Color(wild.leaf) if wild.get("leaf", "") != "" else Color.TRANSPARENT
	var all := {}  # [kind, which] -> [[transform, colour]]
	var put := func(kind: String, which: int, p: Vector2, size: float, turn: float, col := Color.WHITE, high := 0.0) -> void:
		var key := [kind, which]
		if not all.has(key):
			all[key] = []
		all[key].append([Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(p.x, high, p.y) * Clay.SQUARE), col])
	var sky := Color(Room.light_of(room).sky)
	for kind: String in ["tree", "fir", "bush", "rock", "cactus"]:
		var i := 0
		for t: Vector3 in wild.get(kind, PackedVector3Array()):
			var haze := clampf((-t.y - 7.0) / 24.0, 0.0, 0.3)
			var col := Color.WHITE.lerp(sky.lightened(0.3), haze).darkened(0.10 * _hash(i + 40))
			put.call("snowfir" if kind == "fir" and wild.get("land") == "snow" else kind, i % 3 + (3 if t.y < -7.0 and kind in ["tree", "fir"] else 0), Vector2(t.x, t.y), t.z, _hash(i) * TAU, col, -0.03 if t.y > -7.0 else -0.12)
			i += 1
	_ground(put, room, pic, solid)
	var out := []
	for key: Array in all:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = plant(key[0], key[1], leaf)
		m.instance_count = all[key].size()
		for i in all[key].size():
			m.set_instance_transform(i, all[key][i][0])
			m.set_instance_color(i, all[key][i][1])
		out.append([key[0].capitalize() + str(key[1]), m, Vector3.ZERO])
	return out

static func is_water(c: Color) -> bool:
	return c.s > 0.26 and c.h >= 0.47 and c.h < 0.68

## Grass, flowers, reeds along the water, stones: on the floor, by the colours of the map under them.
static func _ground(put: Callable, room: Dictionary, pic: Image, solid: Array) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var edge: Rect2 = room.edge
	var kind := func(c: Color) -> int:
		return GRASS if c.s > 0.17 and c.h > 0.165 and c.h < 0.47 else WATER if is_water(c) else OTHER
	var look := func(p: Vector2) -> Color:
		return pic.get_pixelv(Vector2i(((p - Room.SEEN.position) * Room.FINE).floor()).clamp(Vector2i.ZERO, pic.get_size() - Vector2i.ONE))
	var hidden := {}
	for i in 520:
		var p := Room.SEEN.position + Vector2(g.randf(), g.randf()) * (Room.SEEN.size - Vector2(0, 1.5))
		var luck := g.randf()
		var turn := g.randf() * TAU
		var size := g.randf_range(0.75, 1.25)
		if not edge.has_point(p) or (absf(p.x) < 1.5 and absf(p.y) < 0.75):  # not on anybody's feet
			continue
		var sq := Vector2i(p.floor())
		if not hidden.has(sq):
			hidden[sq] = not Room._in_sight([Vector2(sq) + Vector2(0.5, 0.5)], solid)
		if hidden[sq]:
			continue
		var c: Color = look.call(p)
		if room.wild.get("land") == "sand":
			if luck < 0.10:
				put.call("tuft", i % 3, p, size * 0.9, turn, Color("c9b46a"))
			continue
		if kind.call(c) == WATER and room.wild.get("land") == "green":
			var open := range(8).all(func(k: int) -> bool: return kind.call(look.call(p + Vector2.from_angle(k * TAU / 8.0) * 0.5)) == WATER)
			if open and luck < 0.5:
				put.call("lily" if luck < 0.14 else "ripple", i % 2, p, size, 0.0 if luck >= 0.14 else turn, Color.WHITE if luck < 0.14 else c.lightened(0.35))
			continue
		if room.wild.get("land") == "snow" or kind.call(c) != GRASS:
			continue
		if [Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)].any(func(d: Vector2) -> bool: return kind.call(look.call(p + d)) == WATER):
			if p.y < 0.6:
				put.call("reed", i % 2, p, size, turn)
		elif luck < 0.62:
			put.call("tuft", i % 3, p, size, turn, c.lightened(0.10 + 0.08 * size))
		elif luck < 0.72:
			var some := int(fposmod(floorf(p.x / 3.0) * 7 + floorf(p.y / 3.0) * 3, PETALS.size()))  # one colour to a patch
			put.call("flower", some, p, size, turn)

## One plant, its middle at 0, 0, in the scene's own size.
static func plant(kind: String, which: int, leaf: Color) -> ArrayMesh:
	var key := [kind, which, leaf if kind in ["tree", "fir", "bush"] else Color.TRANSPARENT]
	if not _made.has(key):
		while _made.size() > 40:
			_made.erase(_made.keys()[0])
		var k := Clay.new(20 + which)
		_grow(k, kind, which % 3 if which < 6 and kind != "flower" else which, key[2], which > 2 and kind in ["tree", "fir", "snowfir"])
		var m := k.mesh(Clay.SQUARE)
		m.surface_set_material(0, Clay.clay())
		_made[key] = m
	return _made[key]

## plain: with fewer corners, for the ones further off.
static func _grow(k: Clay, kind: String, which: int, leaf: Color, plain := false) -> void:
	var own := func(c: Color) -> Color:  # ours, with a little of the map's green in it
		return c if leaf.a == 0 else Color.from_hsv(lerpf(c.h, leaf.h, 0.4), lerpf(c.s, leaf.s, 0.35), clampf(lerpf(c.v, leaf.v, 0.25), 0.42, 0.68))
	match kind:
		"tree":
			_trunk(k, 1.7, 0.17)
			var col: Color = own.call(ROUND_[which])
			for b: Array in [[[0.0, 2.25, 0.0, 0.66], [0.46, 1.86, 0.16, 0.50], [-0.46, 1.92, 0.10, 0.52], [0.05, 1.80, 0.46, 0.48], [0.02, 1.92, -0.44, 0.52], [0.14, 2.72, 0.02, 0.42]],
					[[0.0, 2.05, 0.0, 0.72], [0.50, 2.05, -0.10, 0.44], [-0.42, 1.76, 0.24, 0.46], [-0.20, 2.55, -0.06, 0.46], [0.18, 1.72, 0.44, 0.44], [0.0, 1.8, -0.46, 0.46]],
					[[0.0, 2.3, 0.0, 0.60], [0.36, 1.80, 0.20, 0.52], [-0.40, 2.05, 0.0, 0.50], [0.0, 1.78, -0.36, 0.50], [0.05, 2.85, 0.0, 0.44], [0.28, 2.45, 0.1, 0.40]]][which]:
				_puff(k, Vector3(b[0], b[1], b[2]), b[3], col.lightened(k.rng.randf() * 0.10), 1.4, 6 if plain else 9)
		"fir", "snowfir":
			_trunk(k, 0.7, 0.14)
			var col: Color = own.call(PINE[which]) if kind == "fir" else Color("4f7f72")
			var tall: float = [3.0, 2.6, 3.3][which]
			var rows := 4 if which else 5
			for i in rows:
				var t := i / float(rows)
				_skirt(k, 0.42 + (tall - 0.62) * t, 0.88 * (1.0 - t * 0.78), (tall - 0.4) / rows * 1.55, col.lightened(0.09 * t), i * 0.7 + which, Color("d6deea") if kind == "snowfir" else Color.TRANSPARENT, 14 if plain else 28)
		"bush":
			var col: Color = own.call(ROUND_[which]).darkened(0.04)
			for b: Array in [[0.0, 0.42, 0.0, 0.52], [0.48, 0.30, 0.10, 0.38], [-0.46, 0.32, 0.06, 0.40], [0.08, 0.30, 0.42, 0.36], [0.0, 0.30, -0.40, 0.38]].slice(0, 5 - which % 2):
				_puff(k, Vector3(b[0], b[1], b[2]), b[3], col.lightened(k.rng.randf() * 0.10), 0.5)
			if which == 1:  # berries
				for i in 9:
					var a := i * 2.4
					var q := Vector3(cos(a) * sin(0.5 + i * 0.12), cos(0.5 + i * 0.12), sin(a) * sin(0.5 + i * 0.12))
					k.ball(Vector3(0, 0.42, 0) + q * 0.53, 0.05, Color("c8484e"), 1.0, 0.0)
		"rock":
			k.foot = 0.3
			for b: Array in [[0.0, 0.30, 0.0, 0.95, 0.75, 0.80], [0.55, 0.16, 0.20, 0.52, 0.42, 0.48], [-0.50, 0.12, 0.28, 0.38, 0.32, 0.34]].slice(0, 3 - which % 2):
				k.box(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), 0.16, k._some(Color("a58c70")), Vector3.ZERO, 0.10, Basis(Vector3.UP, which + b[0]), 1.6, 0.16, 59)
			k.foot = 0.0
		"cactus":
			var col := Color("6b8f4c")
			k.turned(Vector3.ZERO, [Vector2(0.20, 0), Vector2(0.23, 0.4), Vector2(0.23, 1.3), Vector2(0.20, 1.65), Vector2(0.11, 1.82), Vector2(0.0001, 1.86)], col, Basis.IDENTITY, 0.02, 14)
			for s: float in [-1.0, 1.0]:
				var y := 0.85 if s < 0 else 0.62
				k.rod(Vector3(s * 0.1, y, 0), Vector3(s * 0.50, y + 0.06, 0), 0.12, col)
				k.rod(Vector3(s * 0.50, y + 0.02, 0), Vector3(s * 0.52, y + 0.62, 0), 0.13, col.lightened(0.05), 0.11)
		"tuft":
			for i in 5:
				var a := i * 2.4 + which
				var tall := k.rng.randf_range(0.13, 0.22)
				_blade(k, Vector3(cos(a), 0, sin(a)) * 0.05, Vector3(cos(a) * 0.09, tall, sin(a) * 0.09), 0.028, Color(0.92, 0.92, 0.92))
		"flower":
			for i in 3:
				var a := i * 2.1 + which
				var from := Vector3(cos(a), 0, sin(a)) * 0.10
				var tall := 0.13 + 0.05 * i
				_blade(k, from, Vector3(0.01, tall, 0.01), 0.014, Color("6a9a4a"))
				for p in 5:
					var b := TAU * p / 5.0
					k.ball(from + Vector3(0.01 + cos(b) * 0.036, tall, 0.01 + sin(b) * 0.036), 0.026, Color(PETALS[which]), 0.6, 0.0)
				k.ball(from + Vector3(0.01, tall + 0.012, 0.01), 0.022, Color("e0983a") if which != 0 else Color("a8683a"), 0.8, 0.0)
		"reed":
			for i in 6:
				var a := i * 2.4 + which
				var tall := k.rng.randf_range(0.42, 0.80)
				var from := Vector3(cos(a), 0, sin(a)) * k.rng.randf_range(0.03, 0.12)
				var lean := Vector3(cos(a) * 0.09, tall, sin(a) * 0.09)
				_blade(k, from, lean, 0.026, Color("7f9a4e").lightened(k.rng.randf() * 0.12))
				if i % 3 == 0:
					k.rod(from + lean * 0.86, from + lean * 1.12, 0.036, Color("7a4e30"))

		"ripple":  # two little waves
			for w: Array in [[0.0, 0.0, 0.34], [0.16, 0.13, 0.22]]:
				for i in 6:
					var x := [w[0] + w[2] * (i / 6.0 - 0.5), w[0] + w[2] * ((i + 1) / 6.0 - 0.5)]
					var z := [w[1] - 0.05 * sin(PI * i / 6.0), w[1] - 0.05 * sin(PI * (i + 1) / 6.0)]
					k.rod(Vector3(x[0], 0.0, z[0]), Vector3(x[1], 0.0, z[1]), 0.013, Color(0.95, 0.95, 0.95))
		"lily":
			for b: Array in [[0.0, 0.0, 0.15], [0.24, 0.10, 0.11]].slice(0, 2 - which):
				k.turned(Vector3(b[0], 0.0, b[1]), [Vector2(b[2], 0), Vector2(b[2] * 0.97, 0.022), Vector2(0.0001, 0.016)], Color("6aa04c"), Basis.IDENTITY, 0.0, 12)
			for i in 6 if which == 0 else 0:
				var a := TAU * i / 6.0
				k.ball(Vector3(cos(a) * 0.045, 0.045, sin(a) * 0.045), 0.034, Color("f2c6d4"), 0.8, 0.0)

static func _trunk(k: Clay, tall: float, r: float) -> void:
	k.turned(Vector3.ZERO, [Vector2(r * 1.9, -0.1), Vector2(r * 1.35, 0.10), Vector2(r, 0.36), Vector2(r * 0.9, tall * 0.6), Vector2(r, tall), Vector2(r * 0.4, tall + 0.3)], BARK, Basis.IDENTITY, 0.03, 12)
	for i in 4:
		var w := TAU * i / 4.0 + 0.4
		k.rod(Vector3(cos(w), 0, sin(w)) * r * 2.2, Vector3(cos(w) * r * 0.7, r * 1.4, sin(w) * r * 0.7), r * 0.28, BARK, r * 0.45)

## A ball of leaves, darker below.
static func _puff(k: Clay, mid: Vector3, r: float, col: Color, low: float, rows := 8) -> void:
	var first := k.v.size()
	var line := []
	for i in rows + 1:
		line.append(Vector2(sin(PI * i / rows) * r + 0.0001, -cos(PI * i / rows) * r * 0.88))
	k.turned(mid, line, col, Basis.IDENTITY, 0.10, roundi(rows * 1.55))
	for i in range(first, k.v.size()):
		k.c[i] = k.c[i].darkened(0.34 * (1.0 - smoothstep(low, low + 0.9, k.v[i].y)))

## One of a fir's skirts: a cone with a wavy, drooping edge.
static func _skirt(k: Clay, y: float, r: float, tall: float, col: Color, turn: float, snow: Color, n: int) -> void:
	var first := k.v.size()
	var rings := [[0.30, 0.10], [0.92, -0.02], [1.0, 0.03], [0.80, 0.22], [0.50, 0.52], [0.22, 0.82], [0.001, 1.0]]
	for i in rings.size():
		for j in n + 1:
			var a := TAU * j / n + turn
			var wave := cos(a * 7.0) if i > 0 and i < 4 else 0.0
			var far: float = rings[i][0] * r * (1.0 + 0.075 * wave)
			var up := -0.9 if i < 2 else 0.55
			var c := col.darkened(0.36 if i == 0 else 0.20 if i == 1 else 0.0)
			if snow.a > 0 and i > 1:
				c = snow.darkened(0.05 if i == 2 else 0.0)
			k._put(Vector3(cos(a) * far, y + rings[i][1] * tall - 0.05 * r * wave, sin(a) * far), Vector3(cos(a), up, sin(a)), c, 0.018, 3.0)
	for i in rings.size() - 1:
		for j in n:
			var q := first + i * (n + 1) + j
			for e: int in [q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1]:
				k.ix.append(e)

## A fat blade of grass.
static func _blade(k: Clay, from: Vector3, way: Vector3, r: float, col: Color) -> void:
	var up := way.normalized()
	var x := up.cross(Vector3.FORWARD).normalized()
	k.turned(from, [Vector2(r, -0.02), Vector2(r * 0.85, way.length() * 0.5), Vector2(0.0001, way.length())], col, Basis(x, up, x.cross(up)), 0.0, 5, {0: col.darkened(0.3)})
