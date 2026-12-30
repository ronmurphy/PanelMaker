class_name Thing
extends RefCounted
## An object put into the panel by hand: a chest, a bed, a campfire. It is one of the clay pieces (clay.gd), built when it first comes in.
## In a panel's state: {kind, spot, turn}, like a person's.

const KINDS := ["campfire", "chest", "table", "chair", "barrel", "crate", "bed", "bedroll", "bookshelf", "altar", "tent", "log", "cart", "tree"]
const BIG := ["bookshelf", "altar", "tent", "cart", "tree", "bed", "log"]  ## come in behind the people
const LOW := ["campfire", "bedroll"]  ## nobody is hidden by them
const ROUND := ["campfire", "barrel", "tree"]
const SMALL := ["chest", "barrel", "crate"]  ## may stand on a TOP
const TOPS := {table = 0.4463, crate = 0.42}  ## how high what stands on them is
const SEATS := {"chair": 0.303, "+=Throne": 0.395}  ## where one sits in the pose Chair, made for exactly the chair's height (workshop/src/poses.py)
const DEEP := {"chair": 0.166, "+=Throne": 0.27}  ## and how far it is to a seat's front edge
const BEDS := {bed = 0.232, bedroll = 0.072}  ## where one lies in the pose Sleep: a little sunk in
const OPEN := ["bedroll", "tent"]  ## people may stand on or in them
const TRUNK := 0.16  ## of a tree only the trunk is in the way
const SIZES := [0.5, 0.65, 0.8, 1.0, 1.25, 1.5]
const MAP_ONLY := 8  ## the layer only the map from above sees
const TALL := 1.0  ## what is higher would reach into the map's camera

var kind := ""
var spot := Vector2.ZERO  ## the middle: across, and towards the camera
var turn := 0.0  ## degrees; 0 has its front to the reader
var node := Node3D.new()
var box := AABB()  ## what it fills, before it is turned
var size := 1.0  ## one of SIZES
var under: Thing  ## what it stands on, null for the floor (Stage.settle)
var up := 0.0  ## how high that is
var own := []  ## [how high, how deep]: a seat that is part of the place itself (the throne of the Throne Room): nothing of it is seen or moved
var lamp: OmniLight3D  ## a campfire's
var _flat := []  ## [a mesh, the one the map sees instead when it is too high]
static var _made := {}  ## kind -> [its mesh, what shines or null]

## A model of somebody's own was changed: the next one is made anew (stage.put keeps those of the same kind).
static func forget(k: String) -> void:
	_stale[k] = _stale.get(k, 0) + 1
static var _stale := {}
var _made_at := 0

func fresh() -> bool:
	return _made_at == _stale.get(kind, 0)

static func title(k: String) -> String:
	return Mine.title(k) if k.begins_with("+") else k.capitalize()

static func picture(k: String) -> Texture2D:
	return Mine.picture(k) if k.begins_with("+") else load("res://sets/things/%s.png" % k)

## A seat of the place: [across, towards the camera, how high one sits, how far it is to its front edge, its turn].
static func seat(s: Array) -> Thing:
	var t := Thing.new("")
	t.own = [float(s[2]), float(s[3])]
	t.box = AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 0.6, 0.7))
	t.spot = Vector2(s[0], s[1])
	t.turn = s[4]
	return t

## How high one sits on it in the pose Chair, and how far it is from its middle to the front edge.
func high() -> float:
	return own[0] if own else SEATS.get(kind, 0.0) * size

func deep() -> float:
	return own[1] if own else DEEP.get(kind, 0.0) * size

## One of ours, or one of somebody's own that is still kept.
static func there(k: Variant) -> bool:
	return k is String and (k in KINDS or Mine.has(k, "thing"))

func _init(k: String) -> void:
	kind = k
	if k == "":
		return
	_made_at = _stale.get(k, 0)
	if k.begins_with("+"):  # somebody's own
		_theirs(k)
		return
	if not _made.has(k):
		var c := Clay.new(3)
		c.fire = Clay.new(4)
		c.thing(k)
		_made[k] = [c.mesh(Clay.SQUARE), null if c.fire.ix.is_empty() else c.fire.mesh(Clay.SQUARE)]
	for i in 2:
		if _made[k][i]:
			var m := MeshInstance3D.new()
			m.mesh = _made[k][i]
			m.material_override = Clay.clay()
			if i == 1:  # flames
				m.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				box = m.mesh.get_aabb()
			node.add_child(m)
	_for_the_map()
	if k == "campfire":
		lamp = OmniLight3D.new()
		lamp.position.y = 0.34
		lamp.light_color = Color("ff8a38")
		lamp.omni_range = 2.3
		node.add_child(lamp)

func _theirs(k: String) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Mine.mesh(k)
	if m.mesh == null:  # its file is gone or broken
		m.mesh = BoxMesh.new()
		m.mesh.size = Vector3.ONE * 0.3
	box = m.mesh.get_aabb()
	node.add_child(m)
	_for_the_map()

func _for_the_map() -> void:
	for m: MeshInstance3D in node.get_children():  # when this one is too high for it
		var low := m.duplicate() as MeshInstance3D
		low.layers = MAP_ONLY
		low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		low.visible = false
		_flat.append([m, low])
		node.add_child(low)

func stand(at: Vector2, turned: float) -> void:
	spot = at
	turn = wrapf(turned, -180, 180)
	node.position = Vector3(spot.x, up, spot.y)
	node.rotation_degrees.y = turn
	node.scale = Vector3.ONE * size
	var high := up + box.end.y * size
	for f: Array in _flat:  # the map looks at a flat one
		f[1].visible = high > TALL
		f[0].layers = 4 if high > TALL else 1
		f[1].scale.y = maxf(0.05, (0.9 * TALL - up) / size / maxf(box.end.y, 0.01))

func state() -> Dictionary:
	var s := {kind = kind, spot = spot, turn = turn}
	if size != 1.0:
		s.size = size
	return s

## A size there is, whatever a file says.
static func sound(s: Variant) -> float:
	var f := float(s) if s is float or s is int else 1.0
	return SIZES.reduce(func(a: float, b: float) -> float: return b if absf(b - f) < absf(a - f) else a)

## Its square on the floor, before it is turned.
func ground() -> Rect2:
	return Rect2(box.position.x * size, box.position.z * size, box.size.x * size, box.size.z * size)

## The line around it on the floor, for the ring.
func rim(more := 0.05) -> PackedVector2Array:
	var r := ground().grow(more)
	var pts := PackedVector2Array()
	for i in 49:
		var d := Vector2.from_angle(TAU * i / 48.0)
		if not kind in ROUND:  # a square with round corners
			d = Vector2(signf(d.x) * sqrt(absf(d.x)), signf(d.y) * sqrt(absf(d.y)))
		pts.append(spot + (r.get_center() + d * r.size * 0.5).rotated(-deg_to_rad(turn)))
	return pts

## How far a place on the floor is from it; 0 inside.
func away(p: Vector2) -> float:
	var r := ground()
	var q := (p - spot).rotated(deg_to_rad(turn))
	return q.distance_to(q.clamp(r.position, r.end))

## How far away a look from here hits it, INF when it goes by.
func hit(from: Vector3, way: Vector3) -> float:
	var t := node.transform.affine_inverse()
	var p: Variant = box.intersects_ray(t * from, t.basis * way)
	return INF if p == null else (node.transform * (p as Vector3)).distance_to(from)

## Its corners on the floor when it stands at `at`: what is in the way of others.
func corners(at := spot) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if kind in ROUND:
		var r := TRUNK * size if kind == "tree" else ground().size.x * 0.48
		for i in 12:
			pts.append(at + Vector2.from_angle(TAU * i / 12.0) * r)
		return pts
	var g := ground()
	for c in [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]:
		pts.append(at + (c as Vector2).rotated(-deg_to_rad(turn)))
	return pts

## The shortest way for `a` out of `b`, both without dents; nothing when they don't touch.
static func out_of(a: PackedVector2Array, b: PackedVector2Array) -> Vector2:
	var best := INF
	var way := Vector2.ZERO
	for pts: PackedVector2Array in [a, b]:
		for i in pts.size():
			var n := (pts[(i + 1) % pts.size()] - pts[i]).orthogonal().normalized()
			var la := INF
			var ha := -INF
			var lb := INF
			var hb := -INF
			for p in a:
				la = minf(la, p.dot(n))
				ha = maxf(ha, p.dot(n))
			for p in b:
				lb = minf(lb, p.dot(n))
				hb = maxf(hb, p.dot(n))
			if ha <= lb or hb <= la:
				return Vector2.ZERO
			for step: float in [hb - la, lb - ha]:  # to the one side, to the other
				if absf(step) < best:
					best = absf(step)
					way = n * step
	return way
