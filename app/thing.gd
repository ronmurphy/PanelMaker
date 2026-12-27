class_name Thing
extends RefCounted
## An object put into the panel by hand: a chest, a bed, a campfire. It is one of the clay pieces (clay.gd), built when it first comes in.
## In a panel's state: {kind, spot, turn}, like a person's.

const KINDS := ["campfire", "chest", "table", "chair", "barrel", "crate", "bed", "bedroll", "bookshelf", "altar", "tent", "log", "cart", "tree"]
const BIG := ["bookshelf", "altar", "tent", "cart", "tree", "bed", "log"]  ## come in behind the people
const LOW := ["campfire", "bedroll"]  ## nobody is hidden by them
const ROUND := ["campfire", "barrel", "tree"]
const MAP_ONLY := 8  ## the layer only the map from above sees
const TALL := 1.0  ## what is higher would reach into the map's camera

var kind := ""
var spot := Vector2.ZERO  ## the middle: across, and towards the camera
var turn := 0.0  ## degrees; 0 has its front to the reader
var node := Node3D.new()
var box := AABB()  ## what it fills, before it is turned
var lamp: OmniLight3D  ## a campfire's
static var _made := {}  ## kind -> [its mesh, what shines or null]

static func title(k: String) -> String:
	return k.capitalize()

static func picture(k: String) -> Texture2D:
	return load("res://sets/things/%s.png" % k)

func _init(k: String) -> void:
	kind = k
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
	if box.end.y > TALL:  # the map looks at a flat one
		for m: MeshInstance3D in node.get_children():
			var low := m.duplicate() as MeshInstance3D
			m.layers = 4
			low.layers = MAP_ONLY
			low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			low.scale.y = 0.9 * TALL / box.end.y
			node.add_child(low)
	if k == "campfire":
		lamp = OmniLight3D.new()
		lamp.position.y = 0.34
		lamp.light_color = Color("ff8a38")
		lamp.omni_range = 2.3
		node.add_child(lamp)

func stand(at: Vector2, turned: float) -> void:
	spot = at
	turn = wrapf(turned, -180, 180)
	node.position = Vector3(spot.x, 0, spot.y)
	node.rotation_degrees.y = turn

func state() -> Dictionary:
	return {kind = kind, spot = spot, turn = turn}

## Its square on the floor, before it is turned.
func ground() -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)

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
	return INF if p == null else (p as Vector3).distance_to(t * from)
