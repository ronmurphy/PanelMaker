class_name Clay
extends RefCounted
## Clay pieces, built as one mesh with its colours on the corners: walls, doors, floors and things, after DnDAbove's walls and doors
## (the same ids: core/walls.gd there). One square of a battle map is 1; a person in it is about 1.2 tall, a hero of ours 0.84, so
## the app shows it SQUARE times as big. A wall runs along x from 0, its middle at z = 0. A thing stands on its middle, front to +z.

const SQUARE := 0.7
const THINGS := {chest = Vector2i(1, 1), bookshelf = Vector2i(2, 1), bed = Vector2i(1, 2), bedroll = Vector2i(1, 2), campfire = Vector2i(1, 1),
	fireplace = Vector2i(2, 1), altar = Vector2i(2, 1), table = Vector2i(2, 1), chair = Vector2i(1, 1), barrel = Vector2i(1, 1), crate = Vector2i(1, 1),
	tent = Vector2i(2, 2), log = Vector2i(2, 1), cart = Vector2i(2, 3), tree = Vector2i(1, 1)}  ## and the squares they take, across and deep
var fire: Clay  ## what shines by itself (flames, windows) goes here; null: left out
var both := true  ## a wall's back is seen too
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var ix := PackedInt32Array()
var at := Transform3D.IDENTITY  ## where the next pieces go
var rng := RandomNumberGenerator.new()
var _no := FastNoiseLite.new()
var over := Vector2.ZERO  ## the map's size in squares
var bank := false  ## a floor of ground gets sides: there is water next to it
var foot := 0.0  ## up to here it gets darker towards the floor

const IRON := Color("565b6b")
const GOLD := Color("d9a441")
const OAK := Color("8f5a30")
const DARK := Color("5b3820")
const HIGH := 2.2

func _init(seed_ := 7) -> void:
	rng.seed = seed_
	_no.frequency = 1.0
	_no.fractal_octaves = 2

## The finished mesh. big: how much bigger.
func mesh(big := 1.0) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(Vector3.ONE * big), Vector3.ZERO) * v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	if over != Vector2.ZERO:  # the map's picture lies over it
		var uv := PackedVector2Array()
		for p in v: uv.append(Vector2(p.x, p.z) / over)
		a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _put(p: Vector3, d: Vector3, col: Color, lump: float, fine: float) -> void:
	p = at * p
	d = (at.basis * d).normalized()
	if lump > 0.0:
		var q := p * fine
		var h := _no.get_noise_3dv(q)
		var g := Vector3(_no.get_noise_3dv(q + Vector3(0.05, 0, 0)) - h, _no.get_noise_3dv(q + Vector3(0, 0.05, 0)) - h, _no.get_noise_3dv(q + Vector3(0, 0, 0.05)) - h) / 0.05 * fine * lump
		p += d * h * lump
		d = (d - (g - d * g.dot(d))).normalized()
	if foot > 0.0:
		col = col.darkened(0.42 * (1.0 - smoothstep(0.0, foot, p.y)))
	v.append(p); n.append(d); c.append(col)

static func _cuts(h: float, r: float, most: float) -> PackedFloat32Array:
	if r < 0.002:
		return PackedFloat32Array([-h, h])
	var o := PackedFloat32Array([-h, -(h - r)])
	var k := maxi(1, ceili(2 * (h - r) / most))
	for i in range(1, k):
		o.append(lerpf(-(h - r), h - r, float(i) / k))
	o.append(h - r); o.append(h)
	return o

## A box with round edges. joint: the sides (x, y, z) that touch a neighbour get dark. sides: which are made: 1 left, 2 right, 4 below, 8 above, 16 back, 32 front.
func box(mid: Vector3, s: Vector3, r: float, col: Color, joint := Vector3.ZERO, lump := 0.012, turn := Basis.IDENTITY, fine := 2.2, most := 0.22, sides := 63) -> void:
	var h := s / 2
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var inn := h - Vector3.ONE * r
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		var us := _cuts(h[a1], r, most)
		var ws := _cuts(h[a2], r, most)
		for side in [-1.0, 1.0]:
			if not sides & 1 << (ax * 2 + int(side > 0)):
				continue
			var first := v.size()
			for u in us:
				for w in ws:
					var p := Vector3.ZERO
					p[ax] = h[ax] * side; p[a1] = u; p[a2] = w
					var q := p.clamp(-inn, inn)
					var d := (p - q).normalized()
					if r < 0.002:  # no round edges
						d = Vector3.ZERO
						d[ax] = side
						q = p
					var dark := maxf(absf(d.x) * joint.x, maxf(absf(d.y) * joint.y, absf(d.z) * joint.z))
					_put(mid + turn * (q + d * r), turn * d, col.darkened(0.62 * dark * dark), lump, fine)
			for i in us.size() - 1:
				for j in ws.size() - 1:
					var k := first + i * ws.size() + j
					var t := [k, k + ws.size(), k + 1, k + 1, k + ws.size(), k + ws.size() + 1]
					if side > 0: t = [k, k + 1, k + ws.size(), k + 1, k + ws.size() + 1, k + ws.size()]
					for e: int in t: ix.append(e)

func ring(mid: Vector3, r: float, thick: float, col: Color, turn := Basis.IDENTITY, round_ := 20, high := 1.0) -> void:
	var first := v.size()
	for i in round_ + 1:
		var w := TAU * i / round_
		var out := Vector3(cos(w), 0, sin(w))
		for k in 7:
			var q := TAU * k / 6.0
			var d := out * cos(q) + Vector3.UP * sin(q) * high
			_put(mid + turn * (out * r + d * thick), turn * d.normalized(), col, 0.0, 1.0)
	for i in round_:
		for k in 6:
			var q := first + i * 7 + k
			for e: int in [q, q + 7, q + 1, q + 1, q + 7, q + 8]: ix.append(e)

## Something turned: (radius, height) from below up. staves: so many grooves around it.
func turned(mid: Vector3, line: Array, col: Color, turn := Basis.IDENTITY, lump := 0.008, round_ := 14, cols := {}, staves := 0) -> void:
	var first := v.size()
	for i in line.size():
		var a: Vector2 = line[maxi(i - 1, 0)]
		var b: Vector2 = line[mini(i + 1, line.size() - 1)]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		for k in round_ + 1:
			var w := TAU * k / round_
			var dip := staves > 0 and k % (round_ / staves) == 0
			var far: float = line[i].x * (0.95 if dip else 1.0)
			var its: Color = cols.get(i, col)
			if staves > 0: its = its.darkened(0.55) if dip else its.lerp(DARK, _hash(k * staves / round_) * 0.35)
			_put(mid + turn * Vector3(cos(w) * far, line[i].y, sin(w) * far), turn * Vector3(cos(w) * out.x, out.y, sin(w) * out.x), its, lump, 2.5)
	for i in line.size() - 1:
		for k in round_:
			var q := first + i * (round_ + 1) + k
			for e: int in [q, q + 1, q + round_ + 1, q + 1, q + round_ + 2, q + round_ + 1]: ix.append(e)

static func _hash(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)

func ball(mid: Vector3, r: float, col: Color, flat := 1.0, lump := 0.01) -> void:
	var line := []
	var k := 8 if r > 0.03 else 4
	for i in k + 1:
		line.append(Vector2(sin(PI * i / k) * r + 0.0001, -cos(PI * i / k) * r * flat))
	turned(mid, line, col, Basis.IDENTITY, lump, 12 if r > 0.03 else 7)

func rod(a: Vector3, b: Vector3, r: float, col: Color, r2 := -1.0) -> void:
	var up := (b - a).normalized()
	var long := a.distance_to(b)
	var e := r if r2 < 0 else r2
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	turned(a, [Vector2(0.0001, -r * 0.5), Vector2(r * 0.75, -r * 0.3), Vector2(r, r * 0.2), Vector2(e, long - e * 0.2), Vector2(e * 0.75, long + e * 0.3), Vector2(0.0001, long + e * 0.5)], col, Basis(x, up, x.cross(up)), 0.004, 10 if r > 0.02 else 5)

func _some(col: Color, by := 0.10, to := Color("6a5a78"), much := 0.30) -> Color:
	return col.lightened(rng.randf() * by).lerp(to, rng.randf() * much)

## Pieces in rows, like stone or brick.
func _rows(long: float, high: float, row: float, w0: float, w1: float, thick: float, r: float, gap: float, paint: Callable, lump: float) -> void:
	var count := roundi(high / row)
	row = high / count
	box(Vector3(long / 2, high / 2 - 0.03, 0), Vector3(long - 0.04, high - 0.08, thick * 0.72), 0.02, Color("2c2632"), Vector3.ZERO, 0.0, Basis.IDENTITY, 1.0, 9.0, 59 if both else 43)
	for i in count:
		var x := -w0 * 0.55 if i % 2 else 0.0
		while x < long - 0.02:
			var w := rng.randf_range(w0, w1)
			var a := maxf(x, 0.0)
			var b := minf(x + w, long)
			if long - b < w0 * 0.35: b = long
			if b - a > 0.06:
				box(Vector3((a + b) / 2, (i + 0.5) * row, 0), Vector3(b - a - gap, row - gap, thick + rng.randf_range(-0.03, 0.03)), r, paint.call(i), Vector3(1, 1, 0), lump, Basis.IDENTITY, 2.2, 0.24, 32 | (16 if both else 0) | (8 if i == count - 1 else 0) | (1 if a < 0.01 else 0) | (2 if b > long - 0.01 else 0))
			x = b if b > a else x + w

func wall(kind: String, long: float, high := HIGH, tint := Color.TRANSPARENT) -> void:
	foot = 0.45
	var mix := func(k: Color) -> Color: return k if tint.a == 0 else k.lerp(tint, 0.6)
	match kind:
		"brick":
			_rows(long, high, 0.19, 0.36, 0.42, 0.30, 0.035, 0.022, func(_i: int) -> Color: return mix.call([Color("a5533f"), Color("8f4436"), Color("b5644a"), Color("6f4440")][rng.randi() % 4]), 0.012)
		"marble":
			_rows(long, high * 0.90, 0.62, 0.9, 1.1, 0.34, 0.03, 0.012, func(_i: int) -> Color: return mix.call(_some(Color("bdbac2"), 0.12, Color("9a98a8"), 0.35)), 0.006)
			for y in [0.60, high * 0.91]:
				box(Vector3(long / 2, y, 0), Vector3(long, 0.075, 0.41), 0.03, GOLD, Vector3.ZERO, 0.004)
			box(Vector3(long / 2, high * 0.96, 0), Vector3(long, 0.13, 0.42), 0.04, Color("c9c6cd"), Vector3.ZERO, 0.006)
			for side in [-1.0, 1.0]:  # the veins: thin strings of clay
				var x := rng.randf_range(0.0, 0.3)
				while x < long - 0.2:
					var p := Vector3(x, rng.randf_range(0.66, 0.9), 0.172 * side)
					var lean := rng.randf_range(0.03, 0.10)
					for i in 14:
						var q := Vector3(p.x + lean + rng.randf_range(-0.07, 0.07), p.y + rng.randf_range(0.05, 0.11), p.z)
						if q.x > long - 0.04 or q.x < 0.04 or q.y > high * 0.87: break
						rod(p, q, 0.011 - i * 0.0004, Color("86839a"))
						p = q
					x += rng.randf_range(0.45, 0.8)
		"cavern":
			box(Vector3(long / 2, high / 2 - 0.1, 0), Vector3(long - 0.05, high - 0.25, 0.12), 0.0, Color("3a3038"), Vector3.ZERO, 0.0, Basis.IDENTITY, 1.6, 9.0, 63 if both else 47)
			var y := 0.0
			var row := 0
			while y < high - 0.15:  # big rocks below, smaller above, each one leaning its own way
				var tall := lerpf(0.52, 0.34, y / high) * rng.randf_range(0.9, 1.1)
				var x := -0.25 if row % 2 else 0.0
				while x < long - 0.05:
					var w := tall * rng.randf_range(1.0, 1.7)
					var x0 := maxf(x, 0.0)
					var x1 := minf(x + w, long)
					if long - x1 < 0.2: x1 = long
					if x1 - x0 > 0.12:
						var s := Vector3((x1 - x0) * 1.20, tall * 1.32, 0.44 * rng.randf_range(0.9, 1.4))
						var turn := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.26, 0.26)))
						box(Vector3((x0 + x1) / 2, y + tall / 2 + rng.randf_range(-0.03, 0.03), rng.randf_range(-0.04, 0.04)), s, minf(s.x, s.y) * 0.30, mix.call(_some(Color("7d6a55"), 0.16, Color("5a5266"), 0.5)), Vector3(0.85, 0.85, 0), 0.075, turn, 2.6, 0.13, 63 if both else 47)
					x = maxf(x1, x + w)
				y += tall
				row += 1
		"tavern":
			_rows(long, 0.36, 0.18, 0.3, 0.5, 0.34, 0.05, 0.02, func(_i: int) -> Color: return _some(Color("7f7b86")), 0.014)
			box(Vector3(long / 2, (high + 0.36) / 2, 0), Vector3(long, high - 0.36, 0.20), 0.02, mix.call(Color("e3cfa2")), Vector3.ZERO, 0.03, Basis.IDENTITY, 1.8, 0.14)
			var posts := maxi(1, roundi(long / 1.0))
			for y in [0.43, 1.02, high - 0.07]:
				box(Vector3(long / 2, y, 0), Vector3(long, 0.14, 0.30), 0.035, DARK, Vector3.ZERO, 0.014)
			for i in posts + 1:
				box(Vector3(clampf(long * i / posts, 0.07, long - 0.07), (high + 0.36) / 2, 0), Vector3(0.14, high - 0.36, 0.33), 0.035, DARK.lightened(0.05), Vector3.ZERO, 0.014)
			for i in posts:
				var a := Vector2(long * (i + (0.08 if i % 2 else 0.92)) / posts, 1.10)
				var b := Vector2(long * (i + (0.92 if i % 2 else 0.08)) / posts, high - 0.15)
				if i % 2 == 0: a.x = long * (i + 0.92) / posts; b.x = long * (i + 0.08) / posts
				box(Vector3((a.x + b.x) / 2, (a.y + b.y) / 2, 0), Vector3(a.distance_to(b), 0.11, 0.27), 0.03, DARK.lightened(0.03), Vector3.ZERO, 0.012, Basis(Vector3.BACK, (b - a).angle()))
		"wood":
			var logs := maxi(2, roundi(long / 0.26))
			var w := long / logs
			for i in logs:
				var top := high * rng.randf_range(0.92, 0.99)
				var col: Color = mix.call(_some(Color("9a6538"), 0.12, DARK, 0.45))
				var r := w * 0.52
				turned(Vector3((i + 0.5) * w, 0, 0), [Vector2(r, 0), Vector2(r * 1.02, 0.3), Vector2(r * 0.98, top * 0.4), Vector2(r, top * 0.7), Vector2(r, top - 0.20), Vector2(r * 0.72, top - 0.09), Vector2(0.02, top + 0.03)], col, Basis.IDENTITY, 0.02, 12, {5: col.lightened(0.22), 6: col.lightened(0.30)})
			for y in [0.50, 1.55]:
				for z in [-1, 1]:
					box(Vector3(long / 2, y, z * w * 0.50), Vector3(long, 0.11, 0.05), 0.02, IRON, Vector3.ZERO, 0.004)
					for i in range(0, logs):
						ball(Vector3((i + 0.5) * w, y, z * (w * 0.50 + 0.03)), 0.022, IRON.lightened(0.35), 1.0, 0.0)
		_:  # stone
			_rows(long, high, 0.36, 0.5, 0.75, 0.36, 0.05, 0.022, func(_i: int) -> Color: return mix.call(_some(Color("77708a"), 0.16)), 0.016)
			for i in roundi(long * 3):  # moss
				var p := Vector3(rng.randf() * long, rng.randf() * 0.30, 0.17 * (-1 if i % 2 else 1))
				ball(p, rng.randf_range(0.04, 0.09), Color("5f7a4c").lightened(rng.randf() * 0.15), 0.6, 0.03)
	foot = 0.0

## A door in its frame, one square wide, its middle at x = 0. open: how far, in degrees. posts: which of the frame stand, 1 the left one, 2 the right one.
func door(kind: String, open := 0.0, beside := "stone", posts := 3) -> void:
	var keep := at
	if kind == "secret":
		at = keep * Transform3D(Basis(Vector3.UP, deg_to_rad(open)), Vector3(-0.5, 0, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0))
		wall(beside, 1.0, HIGH - 0.02)
		at = keep
		return
	var frame := IRON.darkened(0.15) if kind in ["iron", "grate"] else DARK
	foot = 0.3
	for x in [-0.45, 0.45]:
		if not posts & (1 if x < 0 else 2):
			continue
		box(Vector3(x, 0.98, 0), Vector3(0.14, 1.96, 0.46), 0.04, frame, Vector3.ZERO, 0.014)
	box(Vector3(0, 2.02, 0), Vector3(1.10, 0.20, 0.50), 0.05, frame.lightened(0.05), Vector3.ZERO, 0.014)
	at = keep * Transform3D(Basis(Vector3.UP, deg_to_rad(open)), Vector3(-0.38, 0, 0))
	var w := 0.76 if posts == 3 else 0.87  # a pair meets in the middle
	var h := 1.90
	match kind:
		"oak", "rustic":
			var base := OAK if kind == "oak" else Color("86705a")
			for i in 5:
				box(Vector3((i + 0.5) * w / 5, h / 2 + 0.01, 0), Vector3(w / 5 - 0.008, h - 0.02 - (rng.randf() * 0.05 if kind == "rustic" else 0.0), 0.09), 0.025, _some(base, 0.12, DARK, 0.25), Vector3(1, 0, 0), 0.012)
			for z in [-0.055, 0.055]:
				if kind == "oak":
					for y in [0.42, 1.50]:
						box(Vector3(0.32, y, z), Vector3(0.62, 0.11, 0.035), 0.016, IRON, Vector3.ZERO, 0.004)
						for i in 4:
							ball(Vector3(0.08 + i * 0.15, y, z * 1.4), 0.022, IRON.lightened(0.4), 1.0, 0.0)
					ring(Vector3(0.65, 0.95, z * 1.5), 0.055, 0.014, GOLD, Basis(Vector3.RIGHT, PI / 2), 14)
				else:
					for y in [0.30, 1.62]:
						box(Vector3(w / 2, y, z), Vector3(w - 0.06, 0.13, 0.04), 0.018, Color("5f4a36"), Vector3.ZERO, 0.012)
					box(Vector3(w / 2, 0.96, z), Vector3(1.36, 0.12, 0.038), 0.018, Color("5f4a36"), Vector3.ZERO, 0.012, Basis(Vector3.BACK, 1.10))
		"iron":
			box(Vector3(w / 2, h / 2, 0), Vector3(w, h, 0.09), 0.03, IRON.lightened(0.08), Vector3.ZERO, 0.012)
			for z in [-0.05, 0.05]:
				for x in [0.05, w / 2, w - 0.05]:
					box(Vector3(x, h / 2, z), Vector3(0.09, h - 0.02, 0.04), 0.018, IRON.lightened(0.22), Vector3.ZERO, 0.004)
				for y in [0.06, h / 2, h - 0.06]:
					box(Vector3(w / 2, y, z), Vector3(w, 0.10, 0.04), 0.018, IRON.lightened(0.22), Vector3.ZERO, 0.004)
				for i in 8:
					for x in [0.05, w - 0.05]:
						ball(Vector3(x, 0.08 + i * (h - 0.16) / 7, z * 1.5), 0.024, IRON.lightened(0.5), 1.0, 0.0)
				box(Vector3(0.60, 0.90, z * 1.35), Vector3(0.13, 0.17, 0.05), 0.02, GOLD, Vector3.ZERO, 0.004)
		"grate":
			for i in 6:
				rod(Vector3(0.06 + i * (w - 0.12) / 5, 0.04, 0), Vector3(0.06 + i * (w - 0.12) / 5, h - 0.02, 0), 0.030, IRON.lightened(0.10))
			for y in [0.18, 0.72, 1.26, 1.76]:
				box(Vector3(w / 2, y, 0), Vector3(w, 0.075, 0.085), 0.022, IRON.lightened(0.18), Vector3.ZERO, 0.004)
	at = keep
	foot = 0.0

## A floor of one square, its corner at x, z. paint: a place on the floor (Vector2) -> its colour, from the map or our own; each piece asks for its own.
func floor_(kind: String, x: int, z: int, paint: Callable) -> void:
	if not kind in ["ground", "water"]:
		box(Vector3(x + 0.5, -0.06, z + 0.5), Vector3(1, 0.06, 1), 0.001, Color("241f2a"), Vector3.ZERO, 0.0, Basis.IDENTITY, 1.0, 9.0, 8)
	match kind:
		"planks":
			for i in 4:
				var cut := fposmod(x * 0.37 + (z * 4 + i) * 0.618, 1.0) * 0.8 + 0.1
				for p in ([[0.0, 1.0]] if (x + z * 4 + i) % 2 else [[0.0, cut], [cut, 1.0]]):
					var m := Vector2(x + (p[0] + p[1]) / 2, z + (i + 0.5) / 4)
					var col: Color = paint.call(m)
					box(Vector3(m.x, -0.06 + rng.randf() * 0.010, m.y), Vector3(p[1] - p[0] - 0.006, 0.12, 0.25 - 0.012), 0.022, _some(col, 0.08, col.darkened(0.4), 0.35), Vector3(0.7, 0, 1), 0.012, Basis.IDENTITY, 2.2, 0.35, 8)
		"marble":
			var col: Color = paint.call(Vector2(x + 0.5, z + 0.5))
			box(Vector3(x + 0.5, -0.06, z + 0.5), Vector3(0.985, 0.12, 0.985), 0.018, col.lightened(0.35) if (x + z) % 2 else col.darkened(0.25), Vector3(1, 0, 1), 0.004, Basis.IDENTITY, 2.0, 0.5, 8)
		"ground":
			var col: Color = paint.call(Vector2(x + 0.5, z + 0.5))
			var first := v.size()
			box(Vector3(x + 0.5, -0.10, z + 0.5), Vector3(1.06, 0.2, 1.06), 0.01, col, Vector3.ZERO, 0.09, Basis.IDENTITY, 0.9, 0.24, 59 if bank else 8)
			for i in range(first, v.size()): c[i] = paint.call(Vector2(v[i].x, v[i].z))
			for i in rng.randi() % 3:
				var w := rng.randf_range(0.06, 0.16)
				box(Vector3(x + rng.randf(), 0.0, z + rng.randf()), Vector3(w, w * 0.6, w * 0.8), w * 0.25, _some(col, 0.2), Vector3.ZERO, 0.02, Basis(Vector3.UP, rng.randf() * 3), 2.2, 9.0, 59)
		"water":
			var first := v.size()
			box(Vector3(x + 0.5, -0.115, z + 0.5), Vector3(1.06, 0.2, 1.06), 0.0, Color.WHITE, Vector3.ZERO, 0.03, Basis.IDENTITY, 1.6, 0.24, 8)
			for i in range(first, v.size()): c[i] = paint.call(Vector2(v[i].x, v[i].z))
		_:  # flags
			var cuts := [[Rect2(0, 0, 0.5, 0.5), Rect2(0.5, 0, 0.5, 0.5), Rect2(0, 0.5, 1, 0.5)], [Rect2(0, 0, 0.55, 0.6), Rect2(0, 0.6, 0.55, 0.4), Rect2(0.55, 0, 0.45, 1)], [Rect2(0, 0, 1, 0.5), Rect2(0, 0.5, 0.45, 0.5), Rect2(0.45, 0.5, 0.55, 0.5)], [Rect2(0, 0, 0.42, 1), Rect2(0.42, 0, 0.58, 0.45), Rect2(0.42, 0.45, 0.58, 0.55)]]
			for p: Rect2 in cuts[rng.randi() % 4]:
				var m := Vector2(x, z) + p.get_center()
				box(Vector3(m.x, -0.06 + rng.randf() * 0.012, m.y), Vector3(p.size.x - 0.022, 0.12, p.size.y - 0.022), 0.035, _some(paint.call(m), 0.10, Color("6a5a78"), 0.12), Vector3(1, 0, 1), 0.014, Basis.IDENTITY, 2.2, 0.35, 8)

## A flat piece with a few corners, seen from both sides.
func flat(pts: Array, col: Color) -> void:
	var up: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	for side in [1.0, -1.0]:
		var first := v.size()
		for p: Vector3 in pts: _put(p + up * side * 0.012, up * side, col, 0.0, 1.0)
		for i in range(2, pts.size()):
			for e: int in ([0, i, i - 1] if side > 0 else [0, i - 1, i]): ix.append(first + e)

## Tongues of fire, among the things that shine.
func flame(mid: Vector3, r: float) -> void:
	if fire == null:
		return
	fire.at = at
	for l in [[Vector3.ZERO, 1.0, "ff8f2e"], [Vector3(r * 0.55, -r * 0.1, 0), 0.62, "ff7a24"], [Vector3(-r * 0.6, -r * 0.1, 0), 0.7, "ff7a24"], [Vector3(0.02, -r * 0.05, r * 0.52), 0.62, "ffd257"]]:
		var q: float = r * l[1]
		fire.turned(mid + l[0], [Vector2(0.0001, -q * 0.9), Vector2(q * 0.62, -q * 0.62), Vector2(q * 0.9, 0), Vector2(q * 0.72, q * 0.8), Vector2(q * 0.36, q * 1.7), Vector2(0.0001, q * 2.6)], Color(l[2]), Basis.IDENTITY, 0.0, 10)

func _candle(mid: Vector3, high := 0.16) -> void:
	turned(mid, [Vector2(0.04, 0), Vector2(0.036, high), Vector2(0.0001, high + 0.012)], Color("efe6cf"), Basis.IDENTITY, 0.0, 10)
	flame(mid + Vector3(0, high + 0.045, 0), 0.028)

## One of THINGS (tall: how high a fireplace's chimney goes), or something for a wall: "torch", "window" (its foot at the wall's face, which is z = 0).
func thing(kind: String, tall := 0.0) -> void:
	foot = 0.12
	var flatly := Basis.IDENTITY
	match kind:
		"chest":
			for i in 3:
				box(Vector3(0, 0.07 + i * 0.12, 0), Vector3(0.70, 0.12, 0.44), 0.025, _some(OAK, 0.1, DARK, 0.25), Vector3(0, 1, 0), 0.006, flatly, 2.2, 9.0, 51)
			for i in 6:
				var w := PI * (i + 0.5) / 6
				box(Vector3(0, 0.37 + sin(w) * 0.17, cos(w) * 0.18), Vector3(0.71, 0.115, 0.06), 0.022, _some(OAK, 0.14, DARK, 0.2), Vector3(0, 1, 0), 0.006, Basis(Vector3.RIGHT, PI - w), 2.2, 9.0, 19)
			for x in [-0.325, 0.325]:
				turned(Vector3(x - 0.02, 0.37, 0), [Vector2(0.0001, 0), Vector2(0.165, 0), Vector2(0.175, 0.02), Vector2(0.165, 0.04), Vector2(0.0001, 0.04)], OAK.darkened(0.15), Basis(Vector3.BACK, -PI / 2), 0.0, 14)
			for x in [-0.27, 0.27]:
				box(Vector3(x, 0.19, 0), Vector3(0.075, 0.40, 0.475), 0.02, IRON, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 51)
				for i in 6:
					var w := PI * (i + 0.5) / 6
					box(Vector3(x, 0.37 + sin(w) * 0.195, cos(w) * 0.205), Vector3(0.075, 0.125, 0.045), 0.015, IRON, Vector3.ZERO, 0.0, Basis(Vector3.RIGHT, PI - w), 2.2, 9.0, 16)
			for d: Vector3 in [Vector3(0.19, 0.34, 0.40), Vector3(0.40, 0.16, 0.28)]:  # dark inside: else one sees through between the planks
				box(Vector3(0, d.x, 0), Vector3(0.66, d.y, d.z), 0.0, DARK.darkened(0.6), Vector3.ZERO, 0.0)
			box(Vector3(0, 0.35, 0.235), Vector3(0.12, 0.15, 0.05), 0.02, GOLD, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 47)
			box(Vector3(0, 0.34, 0.258), Vector3(0.028, 0.05, 0.01), 0.004, DARK.darkened(0.5), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 32)
		"bookshelf":
			for x in [-0.82, 0.82]:
				box(Vector3(x, 0.86, 0), Vector3(0.08, 1.72, 0.36), 0.025, DARK, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 43)
			box(Vector3(0, 0.86, -0.15), Vector3(1.60, 1.68, 0.04), 0.0, DARK.darkened(0.3), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 48)
			for i in 5:
				box(Vector3(0, 0.05 + i * 0.41, 0), Vector3(1.60, 0.06, 0.36), 0.02, OAK, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 40)
			for i in 4:
				var x := -0.76
				while x < 0.68:
					var w := rng.randf_range(0.08, 0.135)
					var h := rng.randf_range(0.22, 0.31)
					if rng.randf() > 0.10:
						var col: Color = [Color("a03f46"), Color("3f6a86"), Color("5f7a4c"), Color("c08a3a"), Color("6d5488"), Color("d8cba8")][rng.randi() % 6]
						var turn := Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
						box(Vector3(x + w / 2, 0.08 + i * 0.41 + h / 2, 0.02), Vector3(w - 0.006, h, 0.22), 0.018, col, Vector3(0.7, 0, 0), 0.0, turn, 2.2, 9.0, 32)
						box(Vector3(x + w / 2, 0.075 + i * 0.41 + h / 2, 0.0), Vector3(w - 0.012, h, 0.22), 0.0, col.darkened(0.2), Vector3.ZERO, 0.0, turn, 2.2, 9.0, 11)
					x += w
		"bed":
			for x in [-0.42, 0.42]:
				for z in [-0.90, 0.90]:
					box(Vector3(x, 0.31 if z < 0 else 0.22, z), Vector3(0.10, 0.62 if z < 0 else 0.44, 0.10), 0.03, DARK, Vector3.ZERO, 0.006, flatly, 2.2, 9.0, 59)
			box(Vector3(0, 0.38, -0.90), Vector3(0.80, 0.34, 0.07), 0.03, OAK, Vector3.ZERO, 0.006, flatly, 2.2, 9.0, 56)
			box(Vector3(0, 0.26, 0.90), Vector3(0.80, 0.20, 0.07), 0.03, OAK, Vector3.ZERO, 0.006, flatly, 2.2, 9.0, 56)
			box(Vector3(0, 0.22, 0), Vector3(0.82, 0.14, 1.76), 0.04, Color("e6dcc2"), Vector3.ZERO, 0.02, flatly, 2.2, 0.3, 11)
			box(Vector3(0, 0.27, 0.20), Vector3(0.90, 0.17, 1.34), 0.07, Color("a03f46"), Vector3.ZERO, 0.03, flatly, 2.2, 0.22, 59)
			box(Vector3(0, 0.33, -0.62), Vector3(0.60, 0.13, 0.32), 0.06, Color("f3ecda"), Vector3.ZERO, 0.03, flatly, 2.2, 0.16, 59)
		"bedroll":
			box(Vector3(0, 0.035, 0), Vector3(0.76, 0.07, 1.80), 0.03, Color("8d7a55"), Vector3.ZERO, 0.02, flatly, 2.2, 0.22, 59)
			box(Vector3(0.01, 0.085, 0.26), Vector3(0.80, 0.09, 1.26), 0.04, Color("4d6b46"), Vector3.ZERO, 0.04, flatly, 2.2, 0.18, 59)
			box(Vector3(0.01, 0.12, -0.33), Vector3(0.80, 0.08, 0.20), 0.035, Color("d9cda6"), Vector3.ZERO, 0.03, flatly, 2.2, 0.18, 59)
			box(Vector3(0, 0.12, -0.68), Vector3(0.52, 0.13, 0.28), 0.06, Color("c9a86a"), Vector3.ZERO, 0.03, flatly, 2.2, 0.16, 59)
		"campfire":
			for i in 10:
				var w := TAU * i / 10.0
				box(Vector3(cos(w) * 0.34, 0.06, sin(w) * 0.34), Vector3(0.17, 0.15, 0.15), 0.055, _some(Color("77708a")), Vector3.ZERO, 0.03, Basis(Vector3.UP, rng.randf() * 3), 2.2, 9.0, 59)
			for i in 5:
				var w := TAU * i / 5.0
				rod(Vector3(cos(w) * 0.27, 0.05, sin(w) * 0.27), Vector3(cos(w + 0.3) * 0.03, 0.30, sin(w + 0.3) * 0.03), 0.045, _some(DARK, 0.2))
			flame(Vector3(0, 0.30, 0), 0.17)
		"fireplace":
			var grey := Color("77708a")
			for x in [-0.66, 0.66]:
				for i in 3:
					box(Vector3(x, 0.16 + i * 0.31, 0), Vector3(0.40, 0.30, 0.70), 0.05, _some(grey), Vector3(0, 1, 0), 0.02, flatly, 2.2, 9.0, 51)
			for x in [-0.66, 0.66]:
				box(Vector3(x, 0.47, 0), Vector3(0.32, 0.9, 0.6), 0.0, Color("2c2632"), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 51)
			box(Vector3(0, 0.47, -0.28), Vector3(1.0, 0.94, 0.06), 0.0, Color("241f2a"), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 48)
			box(Vector3(0, 0.03, 0.02), Vector3(0.94, 0.06, 0.80), 0.02, grey.darkened(0.3), Vector3.ZERO, 0.01, flatly, 2.2, 9.0, 59)
			box(Vector3(0, 1.02, 0.02), Vector3(1.86, 0.17, 0.80), 0.045, DARK.lightened(0.05), Vector3.ZERO, 0.02, flatly, 2.2, 0.4)
			var rows := maxi(3, roundi((tall - 1.10) / 0.29))
			box(Vector3(0, 1.10 + rows * 0.145, -0.06), Vector3(0.94, rows * 0.29 - 0.05, 0.42), 0.0, Color("2c2632"), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 51)
			for i in rows:
				var wide := maxf(1.36 - i * 0.12, 1.06)
				var part := 0.55 if i % 2 else 0.42
				for p in [[-wide / 2, -wide / 2 + wide * part], [-wide / 2 + wide * part, wide / 2]]:
					box(Vector3((p[0] + p[1]) / 2, 1.25 + i * 0.29, -0.06), Vector3(p[1] - p[0] - 0.015, 0.28, 0.52), 0.05, _some(grey), Vector3(1, 1, 0), 0.02, flatly, 2.2, 9.0, 51 if i < rows - 1 else 59)
			for l in [[-0.24, 0.10, 0.10, 0.24, 0.12, 0.0], [-0.22, 0.10, -0.08, 0.20, 0.11, 0.14], [-0.15, 0.20, 0.02, 0.18, 0.21, 0.06]]:
				rod(Vector3(l[0], l[1], l[2]), Vector3(l[3], l[4], l[5]), 0.055, _some(DARK, 0.2))
			flame(Vector3(0, 0.36, 0.05), 0.17)
		"altar":
			var pale := Color("8f8a9c")
			box(Vector3(0, 0.07, 0), Vector3(1.86, 0.14, 0.86), 0.04, pale.darkened(0.12), Vector3.ZERO, 0.016, flatly, 2.2, 0.4, 59)
			box(Vector3(0, 0.44, 0), Vector3(1.50, 0.62, 0.60), 0.05, pale, Vector3.ZERO, 0.016, flatly, 2.2, 0.4, 51)
			box(Vector3(0, 0.82, 0), Vector3(1.76, 0.15, 0.80), 0.045, pale.lightened(0.10), Vector3.ZERO, 0.016, flatly, 2.2, 0.4)
			box(Vector3(0, 0.79, 0), Vector3(0.62, 0.24, 0.84), 0.03, Color("7a3550"), Vector3.ZERO, 0.01, flatly, 2.2, 9.0, 59)
			box(Vector3(0, 0.57, 0.40), Vector3(0.62, 0.36, 0.03), 0.012, Color("7a3550"), Vector3.ZERO, 0.01, flatly, 2.2, 9.0)
			box(Vector3(0, 0.40, 0.405), Vector3(0.63, 0.045, 0.036), 0.012, GOLD, Vector3.ZERO, 0.0, flatly, 2.2, 9.0)
			_candle(Vector3(-0.66, 0.895, 0.10), 0.20); _candle(Vector3(0.68, 0.895, 0.02), 0.13); _candle(Vector3(0.56, 0.895, 0.16), 0.08)
			turned(Vector3(0, 0.915, 0), [Vector2(0.07, 0), Vector2(0.03, 0.03), Vector2(0.03, 0.10), Vector2(0.09, 0.17), Vector2(0.10, 0.24), Vector2(0.085, 0.24), Vector2(0.0001, 0.16)], GOLD)
		"table":
			for i in 4:
				box(Vector3(0, 0.60, -0.29 + i * 0.193), Vector3(1.74, 0.075, 0.188), 0.022, _some(OAK, 0.12, DARK, 0.3), Vector3(0, 0, 1), 0.010, flatly, 2.2, 0.5)
			for x in [-0.70, 0.70]:
				for z in [-0.27, 0.27]:
					box(Vector3(x, 0.29, z), Vector3(0.10, 0.58, 0.10), 0.03, DARK, Vector3.ZERO, 0.006, flatly, 2.2, 9.0, 51)
				box(Vector3(x, 0.17, 0), Vector3(0.07, 0.08, 0.48), 0.02, DARK, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 15)
			turned(Vector3(0.28, 0.64, 0.08), [Vector2(0.06, 0), Vector2(0.075, 0.03), Vector2(0.07, 0.14), Vector2(0.075, 0.16), Vector2(0.055, 0.16), Vector2(0.05, 0.10), Vector2(0.0001, 0.10)], Color("b98b52"))
			_candle(Vector3(-0.22, 0.64, -0.04))
		"chair":
			for x in [-0.18, 0.18]:
				box(Vector3(x, 0.19, 0.17), Vector3(0.075, 0.38, 0.075), 0.022, DARK, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 51)
				box(Vector3(x, 0.44, -0.19), Vector3(0.075, 0.88, 0.075), 0.022, DARK, Vector3.ZERO, 0.006, flatly, 2.2, 0.3, 59)
			box(Vector3(0, 0.40, 0), Vector3(0.48, 0.065, 0.47), 0.025, OAK, Vector3.ZERO, 0.010, flatly, 2.2, 0.2)
			for y in [0.60, 0.77]:
				box(Vector3(0, y, -0.19), Vector3(0.34, 0.09, 0.045), 0.018, OAK.lightened(0.05), Vector3.ZERO, 0.004, flatly, 2.2, 9.0, 60)
		"barrel":
			turned(Vector3.ZERO, [Vector2(0.21, 0), Vector2(0.245, 0.12), Vector2(0.268, 0.27), Vector2(0.27, 0.36), Vector2(0.25, 0.52), Vector2(0.215, 0.66), Vector2(0.205, 0.68), Vector2(0.19, 0.67)], OAK.lightened(0.06), flatly, 0.0, 48, {}, 12)
			turned(Vector3(0, 0.62, 0), [Vector2(0.195, 0), Vector2(0.19, 0.02), Vector2(0.0001, 0.024)], OAK.darkened(0.3), flatly, 0.0, 12)
			for y in [[0.11, 0.250], [0.55, 0.252]]:
				ring(Vector3(0, y[0], 0), y[1], 0.018, IRON, flatly, 20, 1.6)
		"crate":
			for i in 4:
				box(Vector3(0, 0.08 + i * 0.145, 0), Vector3(0.56, 0.142, 0.56), 0.02, _some(OAK.lightened(0.08), 0.1, DARK, 0.25), Vector3(0, 1, 0), 0.006, flatly, 2.2, 9.0, 51)
			for i in 4:
				box(Vector3(-0.212 + i * 0.141, 0.585, 0), Vector3(0.138, 0.03, 0.56), 0.012, _some(OAK.lightened(0.08), 0.1, DARK, 0.25), Vector3(1, 0, 0), 0.004, flatly, 2.2, 9.0, 8)
			for x in [-0.27, 0.27]:
				for z in [-0.27, 0.27]:
					box(Vector3(x, 0.30, z), Vector3(0.09, 0.60, 0.09), 0.02, DARK.lightened(0.08), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 51)
				box(Vector3(x, 0.585, 0), Vector3(0.09, 0.07, 0.62), 0.02, DARK.lightened(0.10), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 59)
				box(Vector3(0, 0.585, x), Vector3(0.50, 0.07, 0.09), 0.02, DARK.lightened(0.10), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 56)
				box(Vector3(0, 0.30, x), Vector3(0.62, 0.07, 0.045), 0.015, DARK.lightened(0.12), Vector3.ZERO, 0.0, Basis(Vector3.BACK, 0.75), 2.2, 9.0, 60)
				box(Vector3(x, 0.30, 0), Vector3(0.045, 0.07, 0.62), 0.015, DARK.lightened(0.12), Vector3.ZERO, 0.0, Basis(Vector3.RIGHT, 0.75), 2.2, 9.0, 15)
		"tent":
			var cloth := Color("c9b083")
			for s in [-1.0, 1.0]:
				box(Vector3(s * 0.44, 0.72, -0.05), Vector3(1.68, 0.045, 1.70), 0.02, cloth.darkened(0.06 if s < 0 else 0.0), Vector3.ZERO, 0.045, Basis(Vector3.BACK, -s * 1.02), 1.8, 0.24)
				rod(Vector3(s * 0.90, 0.02, 0.86), Vector3(-s * 0.07, 1.62, 0.86), 0.032, DARK)
				rod(Vector3(s * 0.96, 0.14, 0.2), Vector3(s * 1.0, -0.02, 0.2), 0.022, OAK)
			rod(Vector3(0, 1.44, -0.98), Vector3(0, 1.44, 0.96), 0.03, DARK)
			flat([Vector3(-0.86, 0, -0.84), Vector3(0, 1.42, -0.84), Vector3(0.86, 0, -0.84)], cloth.darkened(0.25))
			flat([Vector3(-0.86, 0, 0.78), Vector3(0, 1.42, 0.76), Vector3(-0.42, 0, 0.90)], cloth.lightened(0.08))
			box(Vector3(0, 0.015, -0.05), Vector3(1.6, 0.03, 1.6), 0.0, Color("6b5a44"), Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 8)
		"log":
			var lie := Basis(Vector3.BACK, -PI / 2)
			turned(Vector3(-0.86, 0.20, 0), [Vector2(0.17, 0), Vector2(0.205, 0.03), Vector2(0.20, 0.35), Vector2(0.21, 0.7), Vector2(0.195, 1.1), Vector2(0.205, 1.4), Vector2(0.20, 1.69), Vector2(0.17, 1.72)], Color("6d4d35"), lie, 0.03, 24, {}, 8)
			for x in [-0.862, 0.862]:
				turned(Vector3(x, 0.20, 0), [Vector2(0.172, 0), Vector2(0.125, 0.004), Vector2(0.12, 0.004), Vector2(0.065, 0.004), Vector2(0.06, 0.004), Vector2(0.0001, 0.004)], Color("d8b27c"), lie if x > 0 else Basis(Vector3.BACK, PI / 2), 0.0, 16, {0: Color("c79a5f"), 1: Color("a87646"), 2: Color("e2c08c"), 4: Color("b98b52"), 5: Color("b98b52")})
			rod(Vector3(0.35, 0.34, 0.06), Vector3(0.44, 0.56, 0.13), 0.055, Color("6d4d35"), 0.045)
			for i in 5: ball(Vector3(-0.55 + i * 0.26, 0.385 - 0.02 * (i % 2), -0.05 + 0.04 * (i % 3)), 0.06 + 0.015 * (i % 2), Color("5f7a4c").lightened(0.04 * i), 0.4, 0.02)
		"cart":
			for i in 5:
				box(Vector3(-0.52 + i * 0.26, 0.62, 0), Vector3(0.25, 0.07, 1.80), 0.022, _some(OAK, 0.12, DARK, 0.3), Vector3(1, 0, 0), 0.006, flatly, 2.2, 9.0, 60)
			for s in [-1.0, 1.0]:
				for y in [0.76, 0.93]:
					box(Vector3(s * 0.64, y, 0), Vector3(0.055, 0.13, 1.80), 0.02, _some(OAK, 0.12, DARK, 0.3), Vector3.ZERO, 0.006, flatly, 2.2, 9.0, 59)
				box(Vector3(s * 0.50, 0.60, 1.18), Vector3(0.08, 0.08, 0.75), 0.025, DARK, Vector3.ZERO, 0.006, flatly, 2.2, 9.0, 59)
				var up := Basis(Vector3.BACK, PI / 2)
				ring(Vector3(s * 0.80, 0.46, -0.12), 0.40, 0.055, DARK.lightened(0.06), up, 22, 0.8)
				for i in 4:
					box(Vector3(s * 0.80, 0.46, -0.12), Vector3(0.05, 0.78, 0.06), 0.0, OAK, Vector3.ZERO, 0.0, Basis(Vector3.RIGHT, PI * i / 4), 2.2, 9.0, 51)
				turned(Vector3(s * 0.80, 0.46, -0.12), [Vector2(0.0001, -0.09), Vector2(0.07, -0.08), Vector2(0.085, 0), Vector2(0.07, 0.08), Vector2(0.0001, 0.09)], IRON, up, 0.0, 10)
			for z in [-0.88, 0.88]:
				box(Vector3(0, 0.80, z), Vector3(1.24, 0.26, 0.055), 0.02, OAK.darkened(0.08), Vector3.ZERO, 0.006, flatly, 2.2, 9.0)
			rod(Vector3(-0.8, 0.46, -0.12), Vector3(0.8, 0.46, -0.12), 0.045, DARK)
		"tree":
			turned(Vector3.ZERO, [Vector2(0.34, 0), Vector2(0.22, 0.10), Vector2(0.17, 0.35), Vector2(0.15, 0.8), Vector2(0.14, 1.2), Vector2(0.16, 1.55), Vector2(0.05, 1.9)], Color("7a5638"), flatly, 0.04, 16)
			for i in 4:
				var w := TAU * i / 4.0 + 0.4
				rod(Vector3(cos(w) * 0.40, 0.0, sin(w) * 0.40), Vector3(cos(w) * 0.12, 0.26, sin(w) * 0.12), 0.05, Color("7a5638"), 0.08)
			for b in [[0.0, 2.35, 0.0, 0.62], [0.42, 1.95, 0.15, 0.48], [-0.44, 2.0, 0.08, 0.50], [0.05, 1.9, 0.42, 0.46], [0.02, 2.0, -0.42, 0.50], [0.15, 2.75, 0.02, 0.40]]:
				ball(Vector3(b[0], b[1], b[2]), b[3], _some(Color("5f8a4c"), 0.14, Color("3f6a56"), 0.3), 0.85, 0.09)
		"torch":
			box(Vector3(0, 1.28, 0.02), Vector3(0.09, 0.20, 0.05), 0.02, IRON, Vector3.ZERO, 0.0, flatly, 2.2, 9.0, 47)
			rod(Vector3(0, 1.22, 0.02), Vector3(0, 1.62, 0.18), 0.035, DARK, 0.045)
			rod(Vector3(0, 1.56, 0.155), Vector3(0, 1.66, 0.195), 0.065, IRON, 0.075)
			flame(Vector3(0, 1.80, 0.20), 0.085)
		"window":
			for x in [-0.42, 0.0, 0.42]:
				box(Vector3(x, 1.38, 0.03), Vector3(0.07 if x == 0 else 0.10, 0.74, 0.09), 0.025, DARK, Vector3.ZERO, 0.006, flatly, 2.2, 9.0)
			for y in [1.04, 1.38, 1.72]:
				box(Vector3(0, y, 0.035), Vector3(0.94, 0.07 if y == 1.38 else 0.10, 0.09), 0.025, DARK.lightened(0.04), Vector3.ZERO, 0.006, flatly, 2.2, 9.0)
			if fire:
				fire.at = at
				fire.box(Vector3(0, 1.38, 0.0), Vector3(0.82, 0.66, 0.04), 0.0, Stage.WINDOW, Vector3.ZERO, 0.0, flatly, 1.0, 9.0, 32)
	foot = 0.0

static func clay() -> StandardMaterial3D:
	var t := StandardMaterial3D.new()
	t.vertex_color_use_as_albedo = true
	t.vertex_color_is_srgb = true
	t.roughness = 0.9
	t.metallic_specular = 0.25
	t.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return t
