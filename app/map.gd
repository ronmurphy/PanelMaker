class_name StageMap
extends Control
## The place seen from above, flat, to move people and objects about: drag a face to walk, drag its arrow to turn.
## Its numbers: first the people, then the objects.

signal grabbed  ## something is about to change
signal changed

var stage: Stage
var wide: float:  ## metres from the left edge to the right one
	get: return 5.7 if stage.gate else 3.0
var high: float:  ## the height, in parts of the width
	get: return 0.45 if stage.gate else 0.60
var mid_: Vector2:
	get: return Vector2(0, 0.10) if stage.gate else Vector2(0, -0.10)
var face: float:  ## twelve of them need smaller ones
	get: return clampf(size.x * 0.042, 10, 14) if stage.gate else 19.0
var tip_: float:  ## from the middle of a face to the tip of its arrow
	get: return face + 17 if stage.gate else 40.0
var portrait := Callable()  ## a person -> the picture of their face
var gold := Color("f2b544")
var _vp := SubViewport.new()
var _cam := Camera3D.new()
var _drag := ""  ## "", "walk", "turn"
var _from := Vector2.ZERO  ## from the finger to what it holds
var _turn := 0.0  ## how they stood when the finger came down
var _moved := false
var _finger := -1

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	_vp.world_3d = stage.vp.find_world_3d()
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = wide * high
	_cam.cull_mask = 1 | Thing.MAP_ONLY  # the place and the objects without the people: those are on layer 2
	_cam.near = 0.01
	_vp.add_child(_cam)
	_cam.look_at_from_position(Vector3(mid_.x, 1.2, mid_.y), Vector3(mid_.x, 0, mid_.y), Vector3.FORWARD)  # from under the roofs
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	if size.x < 2 or size.y < 2:
		return
	_vp.size = Vector2i((size * get_window().content_scale_factor).round())
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func to_map(spot: Vector2) -> Vector2:
	return size * 0.5 + (spot - mid_) * size.x / wide

func to_spot(p: Vector2) -> Vector2:
	return (p - size * 0.5) * wide / size.x + mid_

static func ahead(turn: float) -> Vector2:
	return Vector2(sin(deg_to_rad(turn)), cos(deg_to_rad(turn)))

func thing(i: int) -> Thing:
	return stage.things[i - stage.people.size()] if i >= stage.people.size() else null

func spot_of(i: int) -> Vector2:
	return thing(i).spot if thing(i) else stage.people[i].spot

## Where it is drawn: somebody on a throne at the far end of the place is behind what the map shows, and stays at its edge.
func at(i: int) -> Vector2:
	return to_map(spot_of(i)) if thing(i) else to_map(spot_of(i)).clamp(Vector2.ONE * (face + 4), size - Vector2.ONE * (face + 4)) if stage.people[i].on and stage.people[i].on.own else to_map(spot_of(i))

func turn_of(i: int) -> float:
	return thing(i).turn if thing(i) else stage.people[i].turn

func now() -> int:
	return stage.people.size() + stage.held if stage.held >= 0 else stage.chosen

## From the middle to the tip of the arrow. An object's stays on the map, on the object itself if need be.
func _tip(i: int) -> float:
	if not thing(i):
		return tip_
	var far := maxf(tip_, thing(i).ground().end.y * size.x / wide + 24)
	while far > 26 and not Rect2(Vector2.ZERO, size).grow(-2).has_point(to_map(thing(i).spot) + ahead(thing(i).turn) * far):
		far -= 3
	return far

func arrow(i: int) -> Vector2:
	return at(i) + ahead(turn_of(i)) * (_tip(i) - 8)

func _point(m: Vector2, d: Vector2, far: float, tint: Color, k := 1.0) -> void:
	draw_colored_polygon(PackedVector2Array([m + d * far, m + d * (far - 16) + d.orthogonal() * 12, m + d * (far - 16) - d.orthogonal() * 12]) if k == 1.0
		else PackedVector2Array([m + d * (face + 16 * k), m + d * face + d.orthogonal() * 12 * k, m + d * face - d.orthogonal() * 12 * k]), tint)

func _draw() -> void:
	draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, size), false)
	var c := stage.cam
	var eye := to_map(Vector2(c.global_position.x, c.global_position.z))
	var half := atan(tan(deg_to_rad(c.fov * 0.5)) * stage.size.x / maxf(stage.size.y, 1))
	var way := Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized() * size.x * 4
	draw_colored_polygon(PackedVector2Array([eye, eye + way.rotated(-half), eye + way.rotated(half)]), Color(1, 1, 1, 0.22))  # what the camera sees
	if stage.held >= 0:
		var t := stage.things[stage.held]
		var line := PackedVector2Array()
		for s in t.rim():
			line.append(to_map(s))
		draw_polyline(line, Color(0, 0, 0, 0.35), 7.0, true)
		draw_polyline(line, gold, 3.0, true)
		_point(to_map(t.spot), ahead(t.turn), _tip(now()), gold)
	for k in stage.people.size() + 1:  # the chosen one last, on top
		var i := k if k < stage.people.size() else stage.chosen
		if i >= stage.people.size() or (k == stage.chosen and stage.people.size() > 1 and k < stage.people.size()):
			continue
		var on := i == stage.chosen and stage.held < 0
		var m := at(i)
		var d := ahead(stage.people[i].turn)
		var tint := gold if on else Color("f6f0e6")
		draw_circle(m, face + 5, Color(0, 0, 0, 0.35), true, -1, true)
		_point(m, d, tip_, tint, 0.6 if stage.gate and not on else 1.0)  # small ones, or they cover the others' faces
		draw_portrait(self, portrait.call(stage.people[i]), m, face, tint)

static func draw_portrait(on: CanvasItem, pic: Texture2D, mid: Vector2, r: float, edge: Color) -> void:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 40:
		var d := Vector2.from_angle(TAU * i / 40.0)
		pts.append(mid + d * r)
		uv.append(Vector2(0.5, 0.48) + d * 0.42)
	if pic:
		on.draw_colored_polygon(pts, Color.WHITE, uv, pic)
	else:
		on.draw_colored_polygon(pts, Color("5a4f6c"))
	pts.append(pts[0])
	on.draw_polyline(pts, edge, 3.0, true)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and _finger < 0:
			_finger = e.index
			_take(e.position)
		elif not e.pressed and e.index == _finger:
			_finger = -1
			_let_go(e.position)
	elif e is InputEventScreenDrag:
		if e.index == _finger:
			_pull(e.position)
	elif e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_take(e.position)
		else:
			_let_go(e.position)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pull(e.position)
	else:
		return
	accept_event()

## What a finger takes hold of. The chosen one's arrow lies on top, so it comes first; then the nearest face or arrow, of anybody.
func _take(p: Vector2) -> void:
	_drag = ""
	_moved = false
	var best := INF
	var who := -1
	var bare := stage.people.all(func(o: Stage.Person) -> bool: return at(stage.people.find(o)).distance_to(p) > face)  # no face is under the finger
	for i in stage.people.size() + stage.things.size():
		var mine := i == now()
		var mid := at(i).distance_to(p)
		var body := mid
		if thing(i):  # a face lies on top of it, but just beside the face it is the object
			var out := thing(i).away(to_spot(p)) * size.x / wide
			body = face + minf(mid, 100) * 0.05 if out <= 0.0 else face + 6 + out if out < 14 or mid < 26 else INF
			if mine and out <= 0.0 and bare:
				body = -1.0  # the one in hand comes before somebody's arrow that lies on it
		var tip := arrow(i).distance_to(p)
		if body < 34 and body < best:  # a finger is wide
			best = body
			who = i
			_drag = "walk"
		if thing(i) and not mine:
			continue  # only the chosen object shows its arrow
		if tip < (30 if mine else 20) and (mid > face - 3 if not thing(i) else body > face + 5 or tip < 17):  # on the face itself it is a walk
			var far := tip - 100 if mine and tip < 17 else tip - 12 if mine else tip
			if far < best:
				best = far
				who = i
				_drag = "turn"
	if who < 0:
		return
	var m := at(who)
	_from = p - m if _drag == "turn" else m - p
	_turn = turn_of(who)
	_choose(who)

func _choose(i: int) -> void:
	stage.held = i - stage.people.size() if thing(i) else -1
	if stage.held < 0:
		stage.chosen = i
	stage.redraw()
	queue_redraw()
	changed.emit()

## A tap on an arrow that covers somebody's face was meant for the face.
func _let_go(p: Vector2) -> void:
	if _drag == "turn" and not _moved:
		for i in stage.people.size():
			if i != now() and at(i).distance_to(p) < face:
				_choose(i)
				_drag = ""
				return
		for i in stage.things.size():
			if i != stage.held and stage.things[i].away(to_spot(p)) <= 0.0:
				_choose(stage.people.size() + i)
				break
	_drag = ""

func _pull(p: Vector2) -> void:
	if _drag == "":
		return
	if not _moved and p.distance_to(at(now()) + (_from if _drag == "turn" else -_from)) < 3:
		return  # a tap that trembles
	if not _moved:
		grabbed.emit()
		_moved = true
	var i := now()
	var spot := spot_of(i)
	var turn := turn_of(i)
	if _drag == "walk":
		spot = to_spot(p + _from)
	else:
		var d := p - at(i)
		if d.length() > 8:  # as far round as the finger went, wherever it began
			turn = wrapf(_turn + rad_to_deg(d.angle_to(_from)), -180, 180)
	if thing(i):
		stage.push(thing(i), spot, turn)
	else:
		stage.walk(stage.people[i], spot, turn)
	again()
	changed.emit()

## Something on it moved: the picture from above too.
func again() -> void:
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
