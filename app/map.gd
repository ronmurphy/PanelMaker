class_name StageMap
extends Control
## The place seen from above, flat, to move people about: drag a face to walk, drag its arrow to turn.

signal grabbed  ## something is about to change
signal changed

const WIDE := 3.0  ## metres from the left edge to the right one
const HIGH := 0.60  ## the height, in parts of the width
const MID := Vector2(0, -0.10)
const FACE := 19.0
const ARROW := 40.0  ## from the middle of a face to the tip of its arrow
var stage: Stage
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
	_cam.size = WIDE * HIGH
	_cam.cull_mask = 1  # the place without the people: those are on layer 2
	_cam.near = 0.01
	_vp.add_child(_cam)
	_cam.look_at_from_position(Vector3(MID.x, 1.2, MID.y), Vector3(MID.x, 0, MID.y), Vector3.FORWARD)  # from under the roofs
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	if size.x < 2 or size.y < 2:
		return
	_vp.size = Vector2i((size * get_window().content_scale_factor).round())
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func to_map(spot: Vector2) -> Vector2:
	return size * 0.5 + (spot - MID) * size.x / WIDE

func to_spot(p: Vector2) -> Vector2:
	return (p - size * 0.5) * WIDE / size.x + MID

static func ahead(turn: float) -> Vector2:
	return Vector2(sin(deg_to_rad(turn)), cos(deg_to_rad(turn)))

func arrow(i: int) -> Vector2:
	return to_map(stage.people[i].spot) + ahead(stage.people[i].turn) * (ARROW - 8)

func _draw() -> void:
	draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, size), false)
	var c := stage.cam
	var eye := to_map(Vector2(c.global_position.x, c.global_position.z))
	var half := atan(tan(deg_to_rad(c.fov * 0.5)) * stage.size.x / maxf(stage.size.y, 1))
	var way := Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized() * size.x * 4
	draw_colored_polygon(PackedVector2Array([eye, eye + way.rotated(-half), eye + way.rotated(half)]), Color(1, 1, 1, 0.22))  # what the camera sees
	for k in stage.people.size() + 1:  # the chosen one last, on top
		var i := k if k < stage.people.size() else stage.chosen
		if i >= stage.people.size() or (k == stage.chosen and stage.people.size() > 1 and k < stage.people.size()):
			continue
		var on := i == stage.chosen
		var m := to_map(stage.people[i].spot)
		var d := ahead(stage.people[i].turn)
		var q := d.orthogonal()
		var tint := gold if on else Color("f6f0e6")
		draw_circle(m, FACE + 5, Color(0, 0, 0, 0.35), true, -1, true)
		draw_colored_polygon(PackedVector2Array([m + d * ARROW, m + d * (FACE + 5) + q * 12, m + d * (FACE + 5) - q * 12]), tint)
		draw_portrait(self, portrait.call(stage.people[i]), m, FACE, tint)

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
	if stage.people.is_empty():
		return
	var best := INF
	var who := -1
	for i in stage.people.size():
		var face := to_map(stage.people[i].spot).distance_to(p)
		var tip := arrow(i).distance_to(p)
		var mine := i == stage.chosen
		if face < 34 and face < best:  # a finger is wide
			best = face
			who = i
			_drag = "walk"
		if tip < (30 if mine else 20) and face > FACE - 3:  # on the face itself it is a walk
			var far := tip - 100 if mine and tip < 17 else tip - 12 if mine else tip
			if far < best:
				best = far
				who = i
				_drag = "turn"
	if who < 0:
		return
	var m := to_map(stage.people[who].spot)
	_from = p - m if _drag == "turn" else m - p
	_turn = stage.people[who].turn
	_choose(who)

func _choose(i: int) -> void:
	stage.chosen = i
	stage.redraw()
	queue_redraw()
	changed.emit()

## A tap on an arrow that covers somebody's face was meant for the face.
func _let_go(p: Vector2) -> void:
	if _drag == "turn" and not _moved:
		for i in stage.people.size():
			if i != stage.chosen and to_map(stage.people[i].spot).distance_to(p) < FACE:
				_choose(i)
				break
	_drag = ""

func _pull(p: Vector2) -> void:
	if _drag == "":
		return
	if not _moved and p.distance_to(to_map(stage.people[stage.chosen].spot) + (_from if _drag == "turn" else -_from)) < 3:
		return  # a tap that trembles
	if not _moved:
		grabbed.emit()
		_moved = true
	var who: Stage.Person = stage.people[stage.chosen]
	if _drag == "walk":
		stage.stand(who, to_spot(p + _from), who.turn)
	else:
		var d := p - to_map(who.spot)
		if d.length() > 8:  # as far round as the finger went, wherever it began
			stage.stand(who, who.spot, wrapf(_turn + rad_to_deg(d.angle_to(_from)), -180, 180))
	queue_redraw()
	changed.emit()
