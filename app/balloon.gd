class_name Balloon
extends Control
## A speech balloon: an oval with a tail to whoever speaks, drawn by hand, so it's sharp at any size.

const INK := Color("1c1622")
var text := ""
var place := Vector2(0.78, 0.15)  ## the middle, in parts of the picture
var cam: Camera3D
var who := Callable()  ## where the speaker's mouth is, in the street

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func say(t: String, at: Vector2) -> void:
	text = t
	place = at
	queue_redraw()

func move(by: Vector2) -> void:
	place = _inside(place + by)

func holds(p: Vector2) -> bool:
	return text != "" and ((p - _inside(place) * size) / _radius()).length() <= 1.0

## What letters and lines are measured by: the shorter side; a little more in a gatefold, which is looked at from further away.
func _side() -> float:
	return maxf(minf(size.x, size.y), maxf(size.x, size.y) * 0.62)

func _px() -> int:
	return maxi(8, int(_side() * 0.052))

func _wide() -> float:
	return _side() * 0.50

func _radius() -> Vector2:
	var box := get_theme_default_font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, _wide(), _px())
	return box * 0.5 * Vector2(1.42, 1.5) + Vector2.ONE * _px() * 0.4

## The whole oval stays in the picture, also after the picture's shape or the words change.
func _inside(p: Vector2) -> Vector2:
	var r := _radius() / size + Vector2.ONE * 0.012
	return Vector2(clampf(p.x, r.x, 1.0 - r.x) if r.x < 0.5 else 0.5, clampf(p.y, r.y, 1.0 - r.y) if r.y < 0.5 else 0.5)

## Bends round the side of the face and ends just beside the mouth, so it doesn't cross the eyes.
func _tail(mid: Vector2, r: Vector2, to: Vector2, metre: float) -> PackedVector2Array:
	var side := 1.0 if mid.x >= to.x else -1.0
	var bend := Vector2(to.x + side * maxf(absf(mid.x - to.x) * 0.45, metre * 0.24), lerpf(mid.y, to.y, 0.82))
	var tip := to + (bend - to).normalized() * metre * 0.06
	var aim := ((bend - mid) / r).angle()
	var a := mid + Vector2(cos(aim - 0.16), sin(aim - 0.16)) * r * 0.97
	var b := mid + Vector2(cos(aim + 0.16), sin(aim + 0.16)) * r * 0.97
	var from := (a + b) * 0.5
	var one := PackedVector2Array()
	var other := PackedVector2Array()
	for i in 17:  # its width lies across its own way, else a bent tail folds over itself
		var t := i / 16.0
		var way := from.lerp(bend, t).lerp(bend.lerp(tip, t), t)
		var across := (bend - from).lerp(tip - bend, t).normalized().orthogonal()
		if across.dot(b - a) < 0.0:
			across = -across
		across = (b - a).normalized().lerp(across, minf(1.0, t * 3.0)).normalized()
		var half := a.distance_to(b) * (0.5 * (1.0 - t) * (1.0 - t) + 0.32 * t * (1.0 - t))  # still a little wide at the bend
		one.append(way - across * half)
		if i < 16:
			other.append(way + across * half)
	other.reverse()
	one.append_array(other)
	return one

static func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return absf(sum) * 0.5

## The oval, with its tail when the mouth isn't right under it.
func _shape(mid: Vector2, r: Vector2, to: Vector2, metre: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 96:
		var a := TAU * i / 96.0
		pts.append(mid + Vector2(cos(a), sin(a)) * r)
	if metre <= 0.0 or ((to - mid) / r).length() <= 1.25:
		return pts
	var tail := _tail(mid, r, to, metre)
	for i in 16:  # piece by piece: the edges of a tail that turns sharply cross each other
		var best := PackedVector2Array()
		for p in Geometry2D.merge_polygons(pts, Geometry2D.convex_hull(PackedVector2Array([tail[i], tail[i + 1], tail[31 - i], tail[32 - i]]))):
			if not Geometry2D.is_polygon_clockwise(p) and _area(p) > _area(best):  # a clockwise one is a hole, a small one a sliver
				best = p
		if not best.is_empty():
			pts = best
	return pts

func _draw() -> void:
	if text == "" or size.y < 1.0:
		return
	var f := get_theme_default_font()
	var px := _px()
	var r := _radius()
	var mid := _inside(place) * size
	var to := mid
	var metre := 0.0
	if who.is_valid():
		var mouth: Vector3 = who.call()
		to = cam.unproject_position(mouth)
		metre = cam.unproject_position(mouth + cam.global_basis.x).distance_to(to)
	var pts := _shape(mid, r, to, metre)
	draw_colored_polygon(pts, Color.WHITE)
	pts.append(pts[0])
	draw_polyline(pts, INK, _side() * 0.006, true)
	var box := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, _wide(), px)
	draw_multiline_string(f, mid + Vector2(-_wide() * 0.5, -box.y * 0.5 + f.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_CENTER, _wide(), px, -1, INK)
