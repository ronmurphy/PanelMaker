class_name Stage
extends TextureRect
## The panel: the place, the people with their balloons, and the camera, drawn into a picture of its own size.
## What is seen here is what gets saved. It draws only when something changes.

signal tapped(what: String, other: bool)  ## "hero", "words" or "thing"
signal grabbed  ## a finger starts to change something (time to remember the state before)
signal pinched_or_dragged  ## the camera or the balloon moved

## The places a panel can happen in: a file in sets/ (workshop/src/street_glb.py makes them) and the light that belongs to it.
## sun: where from (degrees), colour, strength. back: the light from behind that draws the hero's edge. lamps: place, colour, strength, reach.
## solid: what stands on the floor within reach, measured in metres: [across, towards the camera, how far round it] or the two corners of a box.
const PLACES := {
	"Archway": {file = "street", solid = [[-1.95, -1.90, -1.39, -1.50], [1.39, -1.90, 1.95, -1.50]], sky = "4a5fa0", soft = ["bdccff", 0.42], sun = [-44, 28, "fff2e0", 0.60], back = [165, "ffffff", 0.16],
		lamps = [[-1.55, 1.6, -1.2, "ff9e47", 1.1, 2.6], [1.55, 1.6, -1.2, "ff9e47", 1.1, 2.6]]},
	"Dusk": {file = "dusk", sky = "8a3040", soft = ["d9a8b4", 0.40], sun = [-34, 34, "ffdcc0", 0.60], back = [150, "ff6a50", 0.45],
		lamps = [[-1.55, 1.6, -1.4, "ff8a3c", 1.3, 2.8], [1.55, 1.6, -1.4, "ff8a3c", 1.3, 2.8]]},
	"Hills": {file = "hills", solid = [[-0.62, -1.47, 0.82, -1.38]], day = true, sky = "e9b04c", soft = ["d6e0ff", 0.36], sun = [-46, 32, "fff0d8", 0.66], back = [165, "ffffff", 0.16], lamps = []},
	"Village": {file = "village", solid = [[0.64, -1.25, 0.54], [-0.98, -1.15, 0.20]], sky = "34498f", soft = ["b4c6ff", 0.40], sun = [-42, 30, "ffeeda", 0.50], back = [160, "a8c0ff", 0.30],
		lamps = [[-1.9, 0.9, -2.2, "ffa850", 0.9, 1.8], [2.1, 0.9, -2.3, "ffa850", 0.9, 1.8], [0.62, 0.9, -0.55, "ffc070", 0.5, 1.3]]},
	"Dungeon": {file = "dungeon", solid = [[0.55, -1.85, 1.06, -1.45]], sky = "15121f", soft = ["b4b8ea", 0.30], sun = [-44, 28, "e6dcff", 0.40], back = [160, "ffb070", 0.30],
		lamps = [[0.14, 1.45, -1.55, "ff9a48", 1.7, 3.0], [-2.8, 1.45, -1.55, "ff9a48", 1.5, 2.8], [2.8, 1.45, -1.55, "ff9a48", 1.5, 2.8]]},
	"Tavern": {file = "tavern", solid = [[-0.86, -1.90, 0.44, -1.49], [-2.3, -0.96, -1.62, -0.38], [-2.2, -0.26, -1.86, 0.05], [1.84, -0.6, 2.2, -0.25]], sky = "2a1c18", soft = ["ffdcb8", 0.36], sun = [-44, 28, "ffe8cc", 0.46], back = [160, "ffa860", 0.25],
		lamps = [[-0.2, 0.42, -1.10, "ff8a3c", 1.7, 2.6], [-2.4, 1.0, -0.65, "ffb060", 1.0, 2.0], [2.5, 1.0, -0.5, "ffb060", 0.9, 1.9]]},
	"Cave": {file = "cave", solid = [[-1.05, -1.27, 0.28], [0.02, -1.80, 1.24, -1.40], [1.52, -1.45, 2.06, -1.0]], sky = "0e0d15", soft = ["9aa6d8", 0.32], sun = [-52, 26, "c4d0f4", 0.42], back = [165, "7c96e0", 0.24],
		lamps = [[-1.05, 0.55, -1.08, "ff8a38", 2.2, 3.2]]}}
const ROOM := "Game map"  ## a place too, but one of its own for every panel: the room of a night (room.gd), kept in `room`
const AS_MADE := "Original"  ## the place's own light
## The lights a panel can have instead of the place's own, in the same words. keep: how much of the place's own lamps stays.
## win: the colour of the windows: glass by day, a lamp behind it by night. people: a little light only the people get, so that
## their faces can be read in the dark: colour, strength.
## up: what hangs in the sky, "sun" (only a place with day = true has one), "moon" or "" for nothing.
const LIGHTS := {
	"Daylight": {sky = "8fc9f0", soft = ["e8f1ff", 0.44], sun = [-48, 30, "fff6e4", 0.78], back = [165, "ffffff", 0.20], keep = 0.0, up = "sun", win = "54758c"},
	"Desert": {sky = "f2cf92", soft = ["ffe6c0", 0.38], sun = [-62, 24, "ffdf9c", 0.95], back = [165, "ffd9a0", 0.30], keep = 0.0, up = "sun", win = "75624c"},
	"Shady": {sky = "8fb0a8", soft = ["c4dcd8", 0.50], sun = [-60, 20, "e6f2dc", 0.16], back = [165, "d8f0e0", 0.14], keep = 0.0, up = "", win = "475c5a"},
	"Overcast": {sky = "a9b1ba", soft = ["dfe5ec", 0.62], sun = [-70, 10, "ffffff", 0.12], back = [165, "ffffff", 0.08], keep = 0.3, up = "", win = "b98a58"},
	"Dim": {sky = "3b4150", soft = ["b4bccc", 0.24], sun = [-44, 28, "e8e4dc", 0.22], back = [165, "c8d4ff", 0.12], keep = 0.5, up = "", win = "cf883e"},
	"Sunset": {sky = "ee8450", soft = ["c8a0c4", 0.36], sun = [-18, 58, "ffa458", 0.88], back = [-150, "ff7448", 0.45], keep = 0.8, up = "sun", win = "ffbe6a"},
	"Night time": {sky = "131a38", soft = ["5a70bc", 0.36], sun = [-44, 28, "8ea4ff", 0.16], back = [160, "6a86ff", 0.28], keep = 1.0, up = "moon", win = "d98a38", people = ["c4d0ff", 0.55]},
	"Moonlight": {sky = "20336a", soft = ["6480cc", 0.32], sun = [-48, -42, "cfe0ff", 0.62], back = [150, "a8c4ff", 0.50], keep = 0.5, up = "moon", win = "d08c44"},
	"Dark cave": {sky = "08080c", soft = ["6474a0", 0.12], sun = [-76, 12, "b4c8ec", 0.30], back = [165, "7090d0", 0.18], keep = 0.35, up = "", win = "84501f", people = ["d0dcff", 0.50]},
	"Campfire": {sky = "10132a", soft = ["5464a8", 0.20], sun = [-44, 28, "8ea4ff", 0.05], back = [160, "5876ff", 0.25], keep = 0.4, up = "moon", win = "b0642a",
		lamps = [[0.15, 0.30, 1.05, "ff8a38", 2.6, 3.4]]},
	"Evil": {sky = "1c1030", soft = ["6c4a98", 0.30], sun = [-44, 28, "9a7aff", 0.10], back = [160, "b444ff", 0.75], keep = 0.3, up = "moon", win = "86d84a",
		lamps = [[0.0, 0.15, 1.10, "62f048", 1.9, 3.2]]},
	"Boss fight": {sky = "3c0a12", soft = ["904c60", 0.26], sun = [-22, 56, "ffb488", 0.55], back = [-155, "ff2c1c", 1.0], keep = 0.8, up = "moon", win = "ff5e2c"}}
const WINDOW := Color(1.0, 0.48, 0.05)  ## as the sets have it
const FAR := -5.0  ## what shines behind this and isn't a window is a hill or a castle
const SAVE_WIDTH := 2048
const TAP := 10.0  ## a finger that moves less than this meant to tap

var vp := SubViewport.new()
var cam := Camera3D.new()
## Somebody in the panel.
class Person extends RefCounted:
	var key := ""  ## the hero file's name
	var hero: Hero
	var balloon := Balloon.new()
	var pose := ""
	var mood := ""  ## a face picked by hand, or "" for the pose's own
	var spot := Vector2.ZERO  ## where they stand: across, and towards the camera
	var turn := 0.0  ## degrees; 0 looks at the reader
	var on: Thing  ## the chair they sit on, the bed they lie on (settle)
	var lift := 0.0  ## how much higher (or lower) than their pose has them, set by hand

const BODY := 0.15  ## so far people keep from objects,
const NEAR := 0.11  ## and so much further from each other: close enough to fight or to hug
const CAT := 0.07  ## a cat goes nearer
const PILLOW := 0.42  ## the pose Chair is made for the chair (Thing.SEATS, DEEP), and Sleep for a pillow this far from the bed's middle
const MOST := 6
const SPOTS := Rect2(-1.15, -0.8, 2.3, 1.4)  ## where one can stand
const MOST_THINGS := 10
const FAR_OFF := 4.8  ## the camera goes no further back
const FLOOR := Rect2(-1.45, -1.0, 2.9, 1.7)  ## where an object can stand: all the map shows
## A gatefold: one scene as wide as two panels, for a big battle. The same four for it:
const GATE_MOST := 12
const GATE_SPOTS := Rect2(-2.45, -0.8, 4.9, 1.9)
const GATE_FAR_OFF := 6.0
const GATE_FLOOR := Rect2(-2.7, -1.0, 5.4, 2.2)
var gate := false  ## changed with open_up(), or by a kept panel (go_as)
var most: int:
	get: return GATE_MOST if gate else MOST
var spots: Rect2:
	get: return GATE_SPOTS if gate else SPOTS
var far_off: float:
	get: return GATE_FAR_OFF if gate else FAR_OFF
var ground: Rect2:
	get: return GATE_FLOOR if gate else FLOOR
const FIRES := 3  ## so many campfires give light: a phone lights a floor with 8 lamps at most
var people: Array[Person] = []
var chosen := 0
var things: Array[Thing] = []
var _fire := 0.3  ## how strong a campfire shines: weak by day, else faces turn yellow
var held := -1  ## the object the Move page is about; -1: it is about the chosen one
var hero: Hero:  ## the chosen one's
	get: return people[chosen].hero if chosen < people.size() else null
var balloon: Balloon:
	get: return people[chosen].balloon if chosen < people.size() else _none
var _none := Balloon.new()
var over := Control.new()  ## over the scene and under its balloons: a frame's shape (main.gd); never in the saved picture
var _ring := Control.new()  ## under the chosen one's feet; never in the saved picture
var place := "Archway"  ## one of PLACES, or ROOM
var room := {}  ## what Room.of() gave: it stays while another place is tried, so that one can come back
var lit := AS_MADE  ## or one of LIGHTS; it stays when the place changes
var _ground: Node3D  ## the set
var _solid := []  ## and what is in the way in it: [corners, the box around them]
var _seats: Array[Thing] = []  ## seats that are part of the place (Thing.seat)
var _lights: Node3D  ## and its light
var _flat := []  ## [material, its colour as made] of the windows and the far hills
var _trying := 0  ## counts up, so that a round of light pictures that isn't wanted any more stops
var _is_trying := false  ## the light in the scene is now and then another one; nothing on the page may be drawn with it
var _peeking := false  ## the same with pictures of every view (try_views): nothing in the scene changes for those
var pixels := 1.0  ## screen pixels to one unit of the page
var view := {}  ## side, up (degrees), far, at (what it looks at)
var _fingers := {}  ## index -> place
var _down := Vector2.ZERO
var _mode := ""  ## "", "maybe" (tap or drag), "camera", "balloon", "two"
var _hit := ""
var _hit_who := 0
var _saving := false
var changed := 0  ## when it was drawn last, until main.gd kept a picture of it
var _changed_in := 0  ## and in which frame

func _init() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.gui_disable_input = true
	add_child(vp)
	over.mouse_filter = MOUSE_FILTER_IGNORE
	vp.add_child(over)  # before any balloon: they lie on top of it
	go(place)
	cam.fov = 28
	cam.cull_mask &= ~Thing.MAP_ONLY
	vp.add_child(cam)
	add_child(_none)
	_none.visible = false
	_ring.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.clip_contents = true  # it stays in the picture
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	texture = vp.get_texture()
	resized.connect(_fit)
	look(front())
	_fit()

## Another place: the one before goes away. The light stays the one that was picked.
func go(to: String) -> void:
	if _ground:
		vp.remove_child(_ground)
		_ground.queue_free()
	place = to if PLACES.has(to) or Mine.has(to, "place") or (room and to == ROOM) else ROOM if room else "Dungeon"
	_flat.clear()
	_ground = Node3D.new()
	vp.add_child(_ground)
	var built: Node3D = _theirs() if Mine.has(place) else Room.build(room) if place == ROOM else (load("res://sets/%s.glb" % PLACES[place].file) as PackedScene).instantiate()
	_ground.add_child(built)
	_seats.clear()
	for s: Array in Mine.light_of(place).get("seats", []) if Mine.is_ours(place) and Mine.has(place) else []:
		_seats.append(Thing.seat(s))
		_ground.add_child(_seats[-1].node)
	_solid.clear()
	for s: Array in (Mine.light_of(place).get("solid", []) if Mine.has(place) else Room.solid(room) if place == ROOM else PLACES[place].get("solid", [])):
		_solid.append(_bounds(PackedVector2Array(s) if s[0] is Vector2 else _round_one(Vector2(s[0], s[1]), s[2]) if s.size() == 3
			else PackedVector2Array([Vector2(s[0], s[1]), Vector2(s[2], s[1]), Vector2(s[2], s[3]), Vector2(s[0], s[3])])))
	for m: MeshInstance3D in [] if Mine.has(place) and not Mine.is_ours(place) else built.find_children("*", "MeshInstance3D", true, false):
		if Mine.has(place) and not (m.name.begins_with("Glow") or m.name.begins_with("Moon")):
			continue
		var mat := m.mesh.surface_get_material(0) as BaseMaterial3D
		mat.vertex_color_use_as_albedo = true
		if m.name.begins_with("Glow"):
			_split(m, mat)
		if m.name.begins_with("Glow") or m.name.begins_with("Moon"):
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			mat.metallic_specular = 0.25
	relight(lit)

## Somebody's own place, or one of ours from the app's page: there what shines is a mesh of its own, so that its windows go with the light.
func _theirs() -> Node3D:
	var n := Node3D.new()
	var all := Mine.mesh(place)
	if all == null:
		return n
	var its := Mine.light_of(place)
	for i in all.get_surface_count() if Mine.is_ours(place) else 0:
		var mat := all.surface_get_material(i) as BaseMaterial3D
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all.surface_get_arrays(i))
		one.surface_set_material(0, mat)
		var m := MeshInstance3D.new()
		m.name = ("Glow%d" if mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else "Street%d") % i
		m.mesh = one
		n.add_child(m)
	if not Mine.is_ours(place):
		var m := MeshInstance3D.new()
		m.mesh = all
		n.add_child(m)
	if its.has("moon"):  # where, how large
		var ball := SphereMesh.new()
		ball.radius = its.moon[3]
		ball.height = 2 * ball.radius
		ball.material = StandardMaterial3D.new()
		var m := MeshInstance3D.new()
		m.name = "Moon"
		m.mesh = ball
		m.position = Vector3(its.moon[0], its.moon[1], its.moon[2])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
	return n

## The place of a kept panel: with it comes the room of its game night, if it has one.
func go_as(s: Dictionary) -> void:
	var its: Dictionary = s.get("room", {})
	var wide: bool = s.get("gate", false)
	var same: bool = place == s.street and (place != ROOM or its == room) and wide == gate
	room = its
	gate = wide
	if not same:
		go(s.street)
	put(s.get("things", []))

## From a normal scene to a gatefold and back, once the picture has its new shape. Whoever and whatever stands outside a normal one comes in, each to a free spot.
func open_up(wide: bool) -> void:
	gate = wide
	_shine(lit)
	put(things.map(func(t: Thing) -> Dictionary: return t.state()))
	for p: Person in people.duplicate():
		if spots.has_point(p.spot) or p.on:
			continue
		var i := people.find(p)
		people.remove_at(i)
		var s := free_spot(p, [p.spot.clamp(spots.position, spots.end)], func(_s: Vector2) -> float: return p.turn)
		people.insert(i, p)
		stand(p, s, p.turn)

## What is under a place on its card.
func card_of(at: String) -> Texture2D:
	return load("res://sets/%s.png" % PLACES[at].file) if PLACES.has(at) else Mine.picture(at) if at.begins_with("+") else ImageTexture.create_from_image(Room.picture(room))

## What shines is one mesh. Its windows and the far hills get a surface (and a flat colour) of their own, for the light to change;
## flames, bulbs and snow stay as they are.
func _split(m: MeshInstance3D, mat: BaseMaterial3D) -> void:
	var a := m.mesh.surface_get_arrays(0)
	var colours: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var near := 0.15 if Mine.has(place) else 0.06  # one from the page has shades painted on
	var parts := {}  # colour, or "" for the rest -> its corners
	for t in range(0, index.size(), 3):
		var c := colours[index[t]]
		var what: Variant = ""
		if absf(c.r - WINDOW.r) + absf(c.g - WINDOW.g) + absf(c.b - WINDOW.b) < near:
			what = WINDOW
		elif (m.transform * at[index[t]]).z < FAR and c.r < 0.6:
			what = Color(snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01))
		if not parts.has(what):
			parts[what] = PackedInt32Array()
		parts[what].append_array(index.slice(t, t + 3))
	var made := ArrayMesh.new()
	for what: Variant in parts:
		a[Mesh.ARRAY_INDEX] = parts[what]
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var its := mat
		if what is Color:
			its = StandardMaterial3D.new()
			its.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			its.albedo_color = what
			_flat.append([its, what])
		made.surface_set_material(made.get_surface_count() - 1, its)
	m.mesh = made

## How bright a light is on something plain and white, in linear light.
static func _on_white(l: Dictionary) -> Vector3:
	var v := Vector3.ZERO
	for x in [[l.soft[0], l.soft[1]], [l.sun[2], l.sun[3] * 0.7], [l.back[1], l.back[2] * 0.3]]:
		var c := Color(x[0]).srgb_to_linear()
		v += Vector3(c.r, c.g, c.b) * float(x[1])
	return v

## A far hill made for the light `from`, as `to` shows it: as much brighter or darker as the light is, and some of its sky, being far.
static func _far_in(c: Color, from: Dictionary, to: Dictionary) -> Color:
	var k := _on_white(to) / _on_white(from)
	var b := c.srgb_to_linear()
	return Color(minf(b.r * k.x, 1), minf(b.g * k.y, 1), minf(b.b * k.z, 1)).linear_to_srgb().lerp(Color(to.sky), 0.35)

## The light and the lamps a place has of its own, in the words of PLACES.
static func own_of(at: String, room_: Dictionary) -> Dictionary:
	return PLACES[at] if PLACES.has(at) else Mine.light_of(at) if Mine.has(at, "place") else Room.light_of(room_) if room_ else PLACES.Dungeon

func relight(to: String) -> void:
	stop_trying()
	lit = to if LIGHTS.has(to) else AS_MADE
	_shine(lit)
	redraw()

func _shine(name_: String) -> void:
	if _lights:
		vp.remove_child(_lights)
		_lights.queue_free()
	_lights = Node3D.new()
	vp.add_child(_lights)
	var p := own_of(place, room)
	var l: Dictionary = LIGHTS.get(name_, p)
	light(_lights, Color(l.sky), l.soft, l.sun, l.back)
	if gate:  # the camera stands further back: the shadows on the walls too
		for d: DirectionalLight3D in _lights.find_children("*", "DirectionalLight3D", true, false):
			d.directional_shadow_max_distance = 11.0
	_fire = clampf(2.2 - 1.9 * (l.soft[1] + l.sun[3]), 0.3, 1.3)
	for t in things:
		if t.lamp:
			t.lamp.light_energy = _fire
	for a: Array in p.lamps:
		_lamp(a, l.get("keep", 1.0))
	if l != p:
		for a: Array in l.get("lamps", []):
			_lamp(a, 1.0)
	if l.has("people"):
		var d := DirectionalLight3D.new()
		d.rotation_degrees = Vector3(-8, 8, 0)
		d.light_color = Color(l.people[0])
		d.light_energy = l.people[1]
		d.light_cull_mask = 2  # the layer of the heroes
		_lights.add_child(d)
	for f: Array in _flat:
		f[0].albedo_color = f[1] if l == p else Color(l.win) if f[1] == WINDOW else _far_in(f[1], p, l)
	var moon := _ground.find_child("Moon", true, false) as MeshInstance3D
	if moon:
		var up: String = l.get("up", "own")
		var day: bool = p.get("day", false)
		moon.visible = up == "own" or up == "moon" or (up == "sun" and day)
		var mat := moon.mesh.surface_get_material(0) as BaseMaterial3D
		mat.vertex_color_use_as_albedo = not (up == "moon" and day)  # by night a place's sun is its moon
		mat.albedo_color = Color("e9e4cf") if up == "moon" and day else Color("fff0a8") if day and Mine.has(place) else Color.WHITE  # one from the page has a plain ball

func _lamp(a: Array, keep: float) -> void:
	if keep <= 0.0:
		return
	var o := OmniLight3D.new()
	o.position = Vector3(a[0], a[1], a[2])
	o.light_color = Color(a[3])
	o.light_energy = a[4] * keep
	o.omni_range = a[5]
	_lights.add_child(o)

func sky_of(name_: String) -> Color:
	return Color(LIGHTS.get(name_, own_of(place, room)).sky)

## This very scene, small, in each of these lights; got(name, picture) as each one is ready. The panel itself waits meanwhile.
func try_lights(names: Array, got: Callable) -> void:
	stop_trying()
	if names.is_empty() or _saving:
		return
	var mine := _trying
	_is_trying = true
	OS.low_processor_usage_mode = false  # else no frame is drawn while nothing on the page changes
	var v := SubViewport.new()
	v.world_3d = vp.world_3d if not vp.own_world_3d else vp.find_world_3d()
	v.size = Vector2i(288, 208)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	var c := Camera3D.new()
	v.add_child(c)
	c.global_transform = cam.global_transform
	c.cull_mask = cam.cull_mask
	c.fov = rad_to_deg(2 * atan(tan(deg_to_rad(cam.fov * 0.5)) * maxf(1.0, size.x / size.y / (288.0 / 208.0))))  # nobody at the panel's sides is cut off
	for n: String in names:
		_shine(n)
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if mine != _trying:
			break
		got.call(n, ImageTexture.create_from_image(v.get_texture().get_image()))
	v.queue_free()
	if mine == _trying:
		stop_trying()

## The scene has its own light again.
func stop_trying() -> void:
	_trying += 1
	if _peeking:
		_peeking = false
		OS.low_processor_usage_mode = true
	if not _is_trying:
		return
	_is_trying = false
	OS.low_processor_usage_mode = true
	_shine(lit)
	redraw()

## Clay light, for the panel and for the small pictures.
static func light(to: Node, sky: Color, soft := ["ccdbff", 0.34], sun := [-44, 28, "fff2e0", 0.60], back := [165, "ffffff", 0.16]) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(soft[0])
	env.ambient_light_energy = soft[1]
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	to.add_child(we)
	for l in [[Vector3(sun[0], sun[1], 0), Color(sun[2]), sun[3], true], [Vector3(-14, -70, 0), Color(0.72, 0.84, 1), 0.12, false], [Vector3(-30, back[0], 0), Color(back[1]), back[2], false]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]; d.light_color = l[1]; d.light_energy = l[2]; d.shadow_enabled = l[3]
		d.directional_shadow_max_distance = 9.0
		d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		d.shadow_blur = 2.0
		to.add_child(d)

func _fit() -> void:
	if _saving or size.x < 2 or size.y < 2:
		return
	vp.size = Vector2i((size * pixels).round())
	redraw()

func redraw() -> void:
	_ring.queue_redraw()
	over.queue_redraw()
	for p in people:
		p.balloon.queue_redraw()
	if not _saving and not _is_trying:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		changed = Time.get_ticks_msec()
		_changed_in = Engine.get_process_frames()

## It changed a second ago, and that has been drawn. Time alone isn't enough: on a phone Save takes longer than a second, and then the picture was still empty.
func settled() -> bool:
	return changed > 0 and Time.get_ticks_msec() - changed > 1000 and Engine.get_process_frames() - _changed_in > 2 and _fingers.is_empty()

func bring(p: Person) -> void:
	people.append(p)
	vp.add_child(p.hero)
	vp.add_child(p.balloon)
	p.balloon.cam = cam
	p.balloon.who = p.hero.mouth_place
	stand(p, p.spot, p.turn)

## The same person from a newer file.
func swap(p: Person, h: Hero) -> void:
	p.hero.queue_free()
	p.hero = h
	vp.add_child(h)
	p.balloon.who = h.mouth_place
	stand(p, p.spot, p.turn)

func take_out(p: Person) -> void:
	people.erase(p)
	chosen = clampi(chosen, 0, maxi(0, people.size() - 1))
	p.hero.queue_free()
	p.balloon.queue_free()
	redraw()

func stand(p: Person, spot: Vector2, turn: float) -> void:
	var free := ground if p.pose in ["Chair", "Sleep"] else spots  # a chair may stand further out
	p.spot = spot if p.pose == "Chair" and _seats.any(func(t: Thing) -> bool: return t.spot.distance_to(spot) < 0.02) else spot.clamp(free.position, free.end)
	p.turn = wrapf(turn, -180, 180)
	settle()

## What stands or sits on what, by where they are: a small object on a table, somebody on a chair or a bed; and how high that is.
func settle() -> void:
	for t in things:
		t.under = null
		t.up = 0.0
		if t.kind in Thing.SMALL:
			for o in things:
				if o != t and o.kind in Thing.TOPS and o.under == null and _over(o, t.spot):
					t.under = o
					t.up = Thing.TOPS[o.kind] * o.size
					break
		t.stand(t.spot, t.turn)
	var taken := []
	for p in people:
		p.on = null
		var high := 0.0
		var ahead := 0.0
		var kinds: Dictionary = Thing.SEATS if p.pose == "Chair" else Thing.BEDS if p.pose == "Sleep" else {}
		for t in things + _seats:
			if (t.kind in kinds or t.own and p.pose == "Chair") and not t in taken and t.spot.distance_to(p.spot) < 0.02:
				p.on = t
				taken.append(t)
				p.turn = t.turn
				high = t.high() - Thing.SEATS.chair if p.pose == "Chair" else kinds[t.kind] * t.size
				ahead = t.deep() - Thing.DEEP.chair if p.pose == "Chair" else (1.0 - t.size) * PILLOW
				break
		var at := p.spot + Vector2(sin(deg_to_rad(p.turn)), cos(deg_to_rad(p.turn))) * ahead
		p.hero.position = Vector3(at.x, high if p.on else p.lift, at.y)
		p.hero.rotation_degrees.y = p.turn
	redraw()

const HIGHEST := 1.3  ## so far up somebody goes, from the floor to their feet

## How high somebody's feet are off the floor now.
static func high_of(p: Person) -> float:
	return p.hero.position.y + p.hero.aloft()

## How high one stands on it: a table's boards, not the candle on them.
static func _top(t: Thing) -> float:
	return t.up + Thing.TOPS.get(t.kind, Thing.SEATS.get(t.kind, Thing.BEDS.get(t.kind, t.box.end.y))) * t.size

## The lowest somebody can go where they are: down to the floor, or onto what they are over.
func under(p: Person) -> float:
	var low := 0.0
	for t in things:
		if not t.kind in Thing.OPEN and _top(t) <= high_of(p) + 0.03 and _over(t, p.spot):
			low = maxf(low, _top(t))
	return low

## From the top of somebody's head (their hood too) to their feet, down the panel.
func from_to(who: int) -> Vector2:
	var h := people[who].hero
	var r := hero_rect(who)
	var tall := maxf(0.1, h.height - h.skeleton.get_bone_global_rest(h.skeleton.find_bone("Head")).origin.y) * 1.12
	var low := -INF
	for b in ["Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Hips"]:
		low = maxf(low, cam.unproject_position(h.bone_place(b) - Vector3(0, 0.08 * h.height, 0)).y)
	return Vector2(minf(r.position.y, cam.unproject_position(h.bone_place("Head") + Vector3(0, tall, 0)).y * size.y / vp.size.y), low * size.y / vp.size.y)

## Who stands on it, with their feet and not in a chair's or a bed's pose.
func _on_top(t: Thing) -> Array:
	return people.filter(func(p: Person) -> bool: return p.on == null and p.lift > 0 and absf(high_of(p) - _top(t)) < 0.04 and _over(t, p.spot))

## The camera follows somebody who goes up or down: back and up until they are no further out of the picture than `top` and `low`.
func keep_in(who: int, top := 0.0, low := size.y) -> void:
	for i in 60:
		var r := from_to(who)
		var v := view.duplicate()
		if r.x < top - 0.5:
			v.at.y += 0.03
			v.far += 0.05
		elif r.y > low + 0.5 and r.x > top + 8:
			v.at.y -= 0.03
		else:
			return
		look(v)

## Is this place on its top?
static func _over(t: Thing, at: Vector2) -> bool:
	return t.away(at) <= 0.0

## The nearest chair (or bed) nobody else has; a throne of the place itself when no chair stands free.
func free_one(p: Person, kinds: Dictionary) -> Thing:
	var best: Thing
	for t in things:
		if t.kind in kinds and not people.any(func(o: Person) -> bool: return o != p and o.on == t):
			if best == null or t.spot.distance_to(p.spot) < best.spot.distance_to(p.spot):
				best = t
	for t in _seats if best == null and kinds.has("chair") else []:
		if not people.any(func(o: Person) -> bool: return o != p and o.on == t):
			return t
	return best

## Somebody takes on another pose: down onto a chair or a bed, or up from it. False when a chair is needed and there is no room for one more object.
func take_pose(p: Person, pose: String) -> bool:
	var before := p.on
	var lay := p.pose == "Sleep"
	if pose == p.pose:
		return true
	if pose == "Chair" or pose == "Sleep":
		var its := free_one(p, Thing.SEATS if pose == "Chair" else Thing.BEDS)
		if its or pose == "Chair":
			p.lift = 0.0
		if its == null and pose == "Chair":
			if things.size() >= MOST_THINGS:
				return false
			var turned := 0.0 if lay else p.turn
			put(things.map(func(t: Thing) -> Dictionary: return t.state()) + [{kind = "chair", spot = clear(p.spot, 0.24, [before, p]), turn = turned}])
			its = things[-1]
		p.pose = pose
		if its:
			stand(p, its.spot, its.turn)
		else:
			lie(p)
		return true
	p.pose = pose
	if before:  # up, and a step away from it: ahead of a chair, beside a bed
		var a := deg_to_rad(before.turn)
		var d := Vector2(sin(a), cos(a)) * (before.ground().end.y + BODY + p.hero.wide + 0.04) if before.own or before.kind in Thing.SEATS else Vector2(cos(a), -sin(a)) * (before.ground().end.x + BODY + p.hero.wide + 0.04)
		if d.y < 0 and before.kind in Thing.BEDS:
			d = -d  # on the reader's side
		if not spots.has_point(before.spot + d) and spots.has_point(before.spot - d):
			d = -d
		stand(p, clear(before.spot + d, BODY + p.hero.wide, [p]), 0.0 if lay else p.turn)
	elif lay:
		stand(p, p.spot, 0.0)
	else:
		stand(p, p.spot, p.turn)
	return true

## Somebody (in the pose Sleep) lies down on the floor where they are: seen from the side, and nothing and nobody stands before them.
func lie(p: Person) -> void:
	var turned := 72.0 if p.spot.x <= 0 else -72.0
	var long := _long.bind(turned, p.hero.wide)
	var spot := p.spot
	for t in things:
		if t.under == null and not t.kind in Thing.OPEN and Thing.out_of(long.call(p.spot), t.corners()) != Vector2.ZERO:
			spot.y = maxf(spot.y, t.spot.y + 0.5)
	for o in people:
		if o != p and o.on == null and Thing.out_of(long.call(p.spot), _body(o, o.spot)) != Vector2.ZERO:
			spot.y = maxf(spot.y, o.spot.y + 0.35)
	stand(p, _pushed(spot, long, _in_the_way([p]), spots.grow_individual(-0.35, 0, -0.35, 0)), turned)  # head and feet stay on the map

## The place nearest to this one where somebody (or something round) so big doesn't stand in an object; the same one when there is none.
func clear(at: Vector2, r: float, but: Array) -> Vector2:
	return _pushed(at, _round_one.bind(r), _in_the_way(but), spots)

const HIDES := 0.2  ## about a third of somebody may be covered before a newcomer looks for a better spot

## A spot for a newcomer (not among the people yet): free, and as far as there is room not behind others, nor before them. The first of `nice` that will do, else the best on the whole floor.
func free_spot(p: Person, nice: Array, turned: Callable) -> Vector2:
	var way := _in_the_way([])
	var mid := Vector2.ZERO  # of the others
	var sight := 2 * atan(tan(deg_to_rad(cam.fov * 0.5)) * size.x / maxf(size.y, 1)) * 0.98  # from as far back as the camera goes
	var seen := []  # what stands there, as the camera sees it: [from, to (angles), how far, how high]
	for o in people:
		mid += o.spot / people.size()
		seen.append(_as_seen(_body(o, o.spot, SHOULDERS), o.hero.height * (0.4 if o.pose == "Sleep" else 1.0)))
	for t in things:
		if not t.kind in Thing.OPEN and not t.kind in Thing.LOW:
			seen.append(_as_seen(t.corners(), t.up + t.box.size.y * t.size))
	var hidden := func(s: Vector2) -> float:  # by how much this spot hides somebody, or is hidden; INF: it isn't free
		p.turn = turned.call(s)
		if people.any(func(o: Person) -> bool: return o.spot.distance_to(s) <= (0.3 if p.hero.small or o.hero.small else 0.44 + p.hero.wide + o.hero.wide)) or _out(_body(p, s, BODY), way) != Vector2.ZERO:
			return INF
		var me := _as_seen(_body(p, s, SHOULDERS), p.hero.height)
		var sum := 0.0
		for o: Array in seen:
			sum += 2.0 * pow(_covers(me, o) if me[2] < o[2] else _covers(o, me), 2)  # three a little covered are better than one not seen at all
		var a: float = seen.reduce(func(m: float, o: Array) -> float: return minf(m, o[0]), me[0])
		var b: float = seen.reduce(func(m: float, o: Array) -> float: return maxf(m, o[1]), me[1])
		return sum + maxf(0.0, b - a - sight) / (me[1] - me[0]) * 1.5  # nor so far out that somebody is cut off at the edge
	for s: Vector2 in nice:
		if hidden.call(s) < HIDES:
			return s
	var best: Vector2 = nice[0]
	var least := INF
	for i in ceili(spots.size.x / 0.1) + 1:
		for k in ceili(spots.size.y / 0.1) + 1:
			var s := (spots.position + Vector2(i, k) * 0.1).min(spots.end)
			var bad: float = hidden.call(s) + 0.12 * absf(s.x - mid.x) + 0.10 * absf(s.y)  # near the others: the camera needn't go far back
			if bad < least:
				least = bad
				best = s
	return best

const SHOULDERS := 0.24  ## half as wide as somebody looks, their arms included

## [from, to (angles from left to right), how far away, how high] of something on the floor, seen from where the camera stands when it takes everyone in.
func _as_seen(pts: PackedVector2Array, high: float) -> Array:
	var eye := Vector2(0.5 if not gate else 0.0, far_off)
	var a := INF
	var b := -INF
	var far := 0.0
	for q in pts:
		var w := atan2(q.x - eye.x, eye.y - q.y)
		a = minf(a, w)
		b = maxf(b, w)
		far += q.distance_to(eye) / pts.size()
	return [a, b, far, high]

## How much of the one behind the one in front covers, 0 to 1. The camera looks down a little: over whoever is small and near.
static func _covers(front: Array, back: Array) -> float:
	var side: float = maxf(0.0, minf(front[1], back[1]) - maxf(front[0], back[0])) / (back[1] - back[0])
	return side * clampf((front[3] - 0.1 * (back[2] - front[2])) / back[3], 0, 1)

## All that stands on the floor but these, [corners, the box around them] each: the place's own, objects, people. r: how wide people are.
## from, to: how high up it is about; what is all below that or above it is in nobody's way.
func _in_the_way(but: Array, r := NEAR, open := false, from := 0.0, to := INF) -> Array:
	var all := _solid.duplicate()
	if open:  # one stands on it or in it: only the place itself is in its way
		return all
	for t in things:
		if t.under == null and not t.kind in Thing.OPEN and not t in but and _top(t) > from + 0.02:
			all.append(_bounds(t.corners()))
	for p in people:
		if not p in but and (p.on == null or p.on.kind in Thing.OPEN) and p.hero.position.y + p.hero.height > from + 0.02 and high_of(p) < to - 0.02:  # else it is their chair that is in the way
			all.append(_bounds(_body(p, p.spot, r)))
	return all

## Those one can be dragged into, and that are dragged over others: a cube of jelly. Newcomers stay out of them.
func _hollow() -> Array:
	return people.filter(func(p: Person) -> bool: return p.hero.hollow)

static func _bounds(pts: PackedVector2Array) -> Array:
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	return [pts, box]

## The floor somebody takes up.
func _body(p: Person, at: Vector2, r := NEAR) -> PackedVector2Array:
	return _long(at, p.turn, p.hero.wide) if p.pose == "Sleep" else _four(at, p.turn, p.hero.height, p.hero.wide, minf(r, CAT)) if p.hero.beast else _round_one(at, minf(r, CAT) if p.hero.small else r + p.hero.wide)

## Standing on four legs: as long as it is, from its nose to where the tail begins.
static func _four(at: Vector2, turned: float, high: float, wide := 0.0, r := CAT) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for c: Vector2 in [Vector2(-0.10 * high - wide - r, -0.40 * high - r), Vector2(0.10 * high + wide + r, -0.40 * high - r), Vector2(0.10 * high + wide + r, 0.55 * high + r), Vector2(-0.10 * high - wide - r, 0.55 * high + r)]:
		pts.append(at + c.rotated(-deg_to_rad(turned)))
	return pts

## Lying down.
static func _long(at: Vector2, turned: float, wide := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for c: Vector2 in [Vector2(-0.18 - wide, -0.6), Vector2(0.18 + wide, -0.6), Vector2(0.18 + wide, 0.55), Vector2(-0.18 - wide, 0.55)]:
		pts.append(at + c.rotated(-deg_to_rad(turned)))
	return pts

## The shortest way out of the first of these that is touched; nothing when none is.
static func _out(me: PackedVector2Array, those: Array) -> Vector2:
	var box: Rect2 = _bounds(me)[1]
	for o: Array in those:
		if box.intersects(o[1]):
			var d := Thing.out_of(me, o[0])
			if d.length() > 0.001:
				return d
	return Vector2.ZERO

func _pushed(at: Vector2, me: Callable, those: Array, within: Rect2, or_else := Vector2.INF) -> Vector2:
	var s := at.clamp(within.position, within.end)
	for i in 24:
		var d := _out(me.call(s), those)
		if d == Vector2.ZERO:
			return s
		s = (s + d * 1.001).clamp(within.position, within.end)
	return at.clamp(within.position, within.end) if or_else == Vector2.INF else or_else

## From where it stands towards a place: straight there when that is free, else as far as it goes, on the side it comes from.
func _towards(from: Vector2, to: Vector2, me: Callable, those: Array, within: Rect2) -> Vector2:
	var goal := to.clamp(within.position, within.end)
	if _out(me.call(goal), those) == Vector2.ZERO:
		return goal
	var s := _pushed(from, me, those, within, from)
	for i in ceili(s.distance_to(goal) / 0.03) + 6:
		var next := _pushed(s.move_toward(goal, 0.03), me, those, within, s)
		if next.distance_to(goal) > s.distance_to(goal) - 0.0005:
			break
		s = next
	return s

## A finger drags somebody there: they stop at what stands there and at others. Who sits or lies on something takes it along.
func walk(p: Person, spot: Vector2, turn: float) -> void:
	if p.on and p.on.own:  # a throne stays where it is: they get up when they are dragged down to the floor
		if spots.has_point(spot):
			p.pose = "Stand" if "Stand" in p.hero.poses() else p.hero.poses()[0]
			p.mood = ""
			p.hero.pose(p.pose)
			stand(p, clear(spot, BODY + p.hero.wide, [p]), turn)
	elif p.on:
		push(p.on, spot, turn)
	elif spot.is_equal_approx(p.spot) and p.pose != "Sleep":  # only turned round
		stand(p, spot, turn)
	else:
		stand(p, _towards(p.spot, spot, _long.bind(turn, p.hero.wide) if p.pose == "Sleep" else _four.bind(turn, p.hero.height, p.hero.wide) if p.hero.beast else _round_one.bind(BODY + p.hero.wide), _in_the_way([p] + _hollow(), NEAR, p.hero.hollow, high_of(p), p.hero.position.y + p.hero.height), spots), turn)

static func _round_one(s: Vector2, r := BODY) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(s + Vector2.from_angle(TAU * i / 12.0) * r)
	return pts

## A finger drags an object there: it stops at others and at people, a small one goes up onto a table. What stands or sits on it comes along.
func push(t: Thing, spot: Vector2, turn: float) -> void:
	var was := t.spot
	var by := wrapf(turn - t.turn, -180, 180)
	var riding := things.filter(func(o: Thing) -> bool: return o.under == t)
	var sitting := people.filter(func(p: Person) -> bool: return p.on == t)
	var standing := _on_top(t)
	t.turn = wrapf(turn, -180, 180)
	var top: Thing
	if t.kind in Thing.SMALL and riding.is_empty():
		for o in things:
			if o != t and o.kind in Thing.TOPS and o.under == null and _over(o, spot):
				top = o
				break
	if top:  # its middle stays on the top
		var g := top.ground().grow(-0.03)
		t.spot = top.spot + (spot - top.spot).rotated(deg_to_rad(top.turn)).clamp(g.position, g.end).rotated(-deg_to_rad(top.turn))
	else:
		var those := _in_the_way([t] + _hollow(), BODY, t.kind in Thing.OPEN, t.up, _top(t))
		t.spot = _towards(was, spot, t.corners, those, ground)
		if by != 0.0 and _out(t.corners(), those) != Vector2.ZERO:  # no room to turn here
			t.turn = wrapf(t.turn - by, -180, 180)
			by = 0.0
			t.spot = _towards(was, spot, t.corners, those, ground)
	for o: Thing in riding:
		o.spot = t.spot + (o.spot - was).rotated(-deg_to_rad(by))
		o.turn = wrapf(o.turn + by, -180, 180)
	for p: Person in sitting:
		p.spot = t.spot
		p.turn = t.turn
	for p: Person in standing:
		p.spot = t.spot + (p.spot - was).rotated(-deg_to_rad(by))
		p.turn = wrapf(p.turn + by, -180, 180)
	settle()

## Exactly these objects ({kind, spot, turn}, as a panel keeps them); one that is here already stays.
func put(list: Array) -> void:
	var before := things.duplicate()
	var stood := []  # on something: [who, how high]
	for t in things:
		for p: Person in _on_top(t):
			stood.append([p, _top(t)])
	things.clear()
	for w: Variant in list:
		if not w is Dictionary or not Thing.there(w.get("kind", "")) or things.size() >= MOST_THINGS:
			continue
		var same := before.filter(func(t: Thing) -> bool: return t.kind == w.kind and t.fresh())
		var t: Thing = same[0] if same else Thing.new(w.kind)
		before.erase(t)
		if not t.node.get_parent():
			vp.add_child(t.node)
		things.append(t)
		t.size = Thing.sound(w.get("size", 1.0))
		t.spot = (w.get("spot", Vector2.ZERO) as Vector2).clamp(ground.position, ground.end)
		t.turn = w.get("turn", 0.0)
	for t: Thing in before:
		t.node.queue_free()
	var fires := things.filter(func(t: Thing) -> bool: return t.lamp != null)
	for i in fires.size():
		fires[i].lamp.visible = i < FIRES
		fires[i].lamp.light_energy = _fire
	if held >= things.size():
		held = -1
	settle()
	for s: Array in stood:  # it is gone, or has another size now
		var tops := things.filter(func(t: Thing) -> bool: return not t.kind in Thing.OPEN and _over(t, s[0].spot) and absf(_top(t) - s[1]) < 0.4).map(_top)
		s[0].lift = maxf(0.0, (tops.max() if tops else 0.0) - s[0].hero.aloft())
	if stood:
		settle()

## How a new object looks when it comes in there: a little towards the middle; a bed is seen from the side.
static func facing(kind: String, spot: Vector2) -> float:
	return -clampf(spot.x * 24, -35, 35) if not kind in Thing.BEDS else 65.0 if spot.x <= 0 else -65.0

## A free spot for a new object: small ones in front, but not before anybody, big ones behind the people.
func room_for(kind: String) -> Vector2:
	var t := Thing.new(kind)
	var half := t.ground().size.length() * 0.35
	var spots := [Vector2(0.04, 0.34), Vector2(-0.5, 0.38), Vector2(0.5, 0.38), Vector2(-0.95, 0.28), Vector2(0.95, 0.28), Vector2(0, -0.62), Vector2(-1.1, -0.5), Vector2(1.1, -0.5)]
	if kind in Thing.BIG:
		spots = [Vector2(-0.85, -0.85), Vector2(0.85, -0.85), Vector2(0, -0.95), Vector2(-1.35, -0.5), Vector2(1.35, -0.5), Vector2(0.05, 0.42)]
	var best := -INF
	var got: Vector2 = spots[0]
	for s: Vector2 in spots:
		t.turn = facing(kind, s)
		s = _pushed(s, t.corners, _solid, ground)
		t.spot = s
		var free := 1.0
		for p in people:
			free = minf(free, t.away(p.spot) - 0.12)
			if s.y > p.spot.y and absf(s.x - p.spot.x) < (0.25 if kind in Thing.LOW else t.ground().size.x * 0.5) + 0.1:
				free -= 0.5
		for o in things:
			free = minf(free, o.away(s) - half)
		if _out(t.corners(), _solid) != Vector2.ZERO:
			free -= 1.0
		if not kind in Thing.BIG and absf(s.x) + t.ground().size.x * 0.5 > (far_off - s.y) * tan(deg_to_rad(cam.fov * 0.5)) * vp.size.x / vp.size.y:
			free -= 0.4  # an upright picture doesn't reach that far
		if free > best + 0.001:
			best = free
			got = s
		if free >= 0.0:
			break
	t.node.free()
	return got

## The camera steps back until this object is in the picture: a small one whole, of a big one the middle.
func show_thing(t: Thing) -> void:
	var pts := [t.spot] if t.kind in Thing.BIG else Array(t.rim())
	while view.far < far_off - 0.01 and not pts.all(func(s: Vector2) -> bool:
			return Rect2(0.01, 0.01, 0.98, 0.98).has_point(cam.unproject_position(Vector3(s.x, 0, s.y)) / Vector2(vp.size))):
		var v := view.duplicate()
		v.far += 0.1
		look(v)

## The camera slides sideways until this one is in the picture, when it can't step back any further.
func slide_to(who: int) -> void:
	for i in 30:
		var r := hero_rect(who)
		var out := r.position.x if r.position.x < 0 else maxf(0, r.end.x - size.x)
		if absf(out) < 1 or r.size.x > size.x:
			return
		var v := view.duplicate()
		v.at.x += signf(out) * 0.05
		look(v)

## The camera steps back until everyone fits.
func everyone() -> void:
	if people.is_empty():
		return
	var a := INF
	var b := -INF
	for p in people:
		var lies := (0.32 if p.pose == "Sleep" else 0.30 * p.hero.height if p.hero.beast else 0.0) * absf(sin(deg_to_rad(p.turn))) + (p.hero.wide if p.hero.beast else 0.0)
		a = minf(a, p.spot.x - lies)
		b = maxf(b, p.spot.x + lies)
	var wide := size.x / maxf(size.y, 1)
	var cat := people.any(func(p: Person) -> bool: return p.hero.small)  # it sits in front, low in the picture
	if people.all(func(p: Person) -> bool: return p.hero.small):
		look({side = 6.0, up = 8.0, far = maxf(1.5, (b - a + 0.5) / wide / (2 * tan(deg_to_rad(cam.fov * 0.5))) + 0.2), at = Vector3((a + b) * 0.5, 0.24, people[0].spot.y)})
		return
	look({side = 6.0, up = 6.0, far = maxf(4.1 if cat else 3.7, (b - a + 1.15) / wide / (2 * tan(deg_to_rad(cam.fov * 0.5))) + 0.2), at = Vector3((a + b) * 0.5, 0.72 if cat else 0.80, 0)})
	for i in 8:  # who stands further in front needs more room than that
		var left := INF
		var right := -INF
		for p in people:
			for q in _body(p, p.spot, SHOULDERS):
				var x := cam.unproject_position(Vector3(q.x, 0.5 * p.hero.height, q.y)).x / vp.size.x
				left = minf(left, x)
				right = maxf(right, x)
		if left >= 0.0 and right <= 1.0:
			break
		var v := view.duplicate()
		v.far += 0.15
		v.at.x += clampf((left + right) * 0.5 - 0.5, -0.2, 0.2) * v.far * 0.5 * wide
		look(v)
	for i in 40 if people.any(func(p: Person) -> bool: return p.lift > 0) else 0:  # from the highest head to the lowest feet
		var a_ := INF
		var b_ := -INF
		for k in people.size():
			var r := from_to(k)
			a_ = minf(a_, r.x / size.y)
			b_ = maxf(b_, r.y / size.y)
		if a_ >= 0.01 and b_ <= 0.99:
			break
		var v := view.duplicate()
		v.at.y -= clampf((a_ + b_) * 0.5 - 0.5, -0.1, 0.1) * v.far * 0.4
		if b_ - a_ > 0.96:
			v.far += 0.08
		look(v)

func _draw_ring() -> void:
	if held >= 0 and held < things.size():
		var line := PackedVector2Array()
		var high := things[held].up + 0.01
		for s in things[held].rim():
			if cam.is_position_behind(Vector3(s.x, high, s.y)):
				return
			line.append(cam.unproject_position(Vector3(s.x, high, s.y)) * size / Vector2(vp.size))
		_ring.draw_polyline(line, Color("f2b544"), 2.5, true)
		return
	if people.size() < 2 or chosen >= people.size():
		return
	var pts := PackedVector2Array()
	for i in 49:
		var d := Vector2.from_angle(TAU * i / 48.0) * (0.16 if people[chosen].hero.small else 0.30)
		var at := Vector3(people[chosen].hero.position.x + d.x, 0.01 + (people[chosen].hero.position.y if people[chosen].on else 0.0), people[chosen].hero.position.z + d.y)
		if cam.is_position_behind(at):
			return
		pts.append(cam.unproject_position(at) * size / Vector2(vp.size))
	_ring.draw_polyline(pts, Color("f2b544"), 2.5, true)

static func front() -> Dictionary:
	return {side = 14.0, up = 5.0, far = 3.7, at = Vector3(0.22, 0.78, 0)}

## The camera stays on the open side of the street: there is nothing built behind it.
func look(v: Dictionary) -> void:
	view = held_in(v)
	_aim(cam, view)
	redraw()

## The same view, as far as the camera may go.
func held_in(v: Dictionary) -> Dictionary:
	var at: Vector3 = v.at
	var more: float = people.reduce(func(m: float, p: Person) -> float: return maxf(m, p.lift), 0.0)  # up to whoever is high in the air
	return {side = clampf(v.side, -34, 34), up = clampf(v.up, -4, 38), far = clampf(v.far, 1.1, far_off),
		at = at.clamp(Vector3(-0.9 if not gate else -2.2, 0.2, -0.6), Vector3(0.9 if not gate else 2.2, 1.5 + more, 0.3))}

static func _aim(c: Camera3D, v: Dictionary) -> void:
	var a := deg_to_rad(v.side)
	var b := deg_to_rad(v.up)
	var from: Vector3 = v.at + Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b)) * v.far
	from.y = maxf(from.y, 0.12)
	c.look_at_from_position(from, v.at)

## How everyone() would look, without looking.
func view_of_everyone() -> Dictionary:
	var was := view
	var when := changed
	everyone()
	var v := view
	look(was)
	changed = when
	return v

static func same_view(a: Dictionary, b: Dictionary) -> bool:
	return absf(a.side - b.side) < 0.1 and absf(a.up - b.up) < 0.1 and absf(a.far - b.far) < 0.01 and a.at.distance_to(b.at) < 0.01

## This scene, small, seen from each of these places ({name: view}); got(name, picture) as each one is ready.
func try_views(views: Dictionary, got: Callable) -> void:
	stop_trying()
	if views.is_empty() or _saving:
		return
	var mine := _trying
	var v := SubViewport.new()
	v.world_3d = vp.world_3d if not vp.own_world_3d else vp.find_world_3d()
	v.size = Vector2i((Vector2(size.x / maxf(size.y, 1), 1) * sqrt(44000.0 * size.y / maxf(size.x, 1))).round())
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	var c := Camera3D.new()
	v.add_child(c)
	c.cull_mask = cam.cull_mask
	c.fov = cam.fov
	_peeking = true
	OS.low_processor_usage_mode = false  # else no frame is drawn while nothing on the page changes
	for n: String in views:
		_aim(c, views[n])
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if mine != _trying:
			break
		got.call(n, ImageTexture.create_from_image(v.get_texture().get_image()))
	v.queue_free()
	if mine == _trying:
		stop_trying()

## The panel as a picture, 2048 wide (a gatefold half as much again), whatever the screen's size.
func picture() -> Image:
	var wide := SAVE_WIDTH * 3 / 2 if gate else SAVE_WIDTH
	return await _shoot(Vector2i(wide, roundi(wide * size.y / size.x)))

const WIDER := 2.0  ## how much more of the place the wide picture shows, in the panel's heights

## For a comic page: more of the place than the panel shows, square, without balloons, so that it fills a frame of any shape.
func wide_picture(big := 2560) -> Image:
	var before := cam.fov
	cam.fov = rad_to_deg(2 * atan(WIDER * tan(deg_to_rad(before * 0.5))))
	for p in people:
		p.balloon.visible = false
	var img := await _shoot(Vector2i(big, big))
	for p in people:
		p.balloon.visible = true
	cam.fov = before
	img.convert(Image.FORMAT_RGB8)
	redraw()
	return img

## What a page has to know of this panel. Its middle is 0,0 and its height 1.
func for_page() -> Dictionary:
	var half := Vector2(size.x / size.y, 1) * 0.5
	var everyone_ := Rect2()
	for i in people.size():
		var r := hero_rect(i)
		r = Rect2(r.position / size.y - half, r.size / size.y)
		everyone_ = r if i == 0 else everyone_.merge(r)
	if people.is_empty():  # then the page looks after the objects
		for t in things:
			for k in 8:
				var at := cam.unproject_position(t.node.transform * t.box.get_endpoint(k)) / vp.size.y - half
				everyone_ = Rect2(at, Vector2.ZERO) if everyone_ == Rect2() else everyone_.expand(at)
	var words := []
	for p in people:
		if p.balloon.text != "":
			var mouth := p.hero.mouth_place()
			var at := cam.unproject_position(mouth)
			words.append({text = p.balloon.text, place = p.balloon._inside(p.balloon.place) * half * 2 - half, mouth = at / vp.size.y - half,
				metre = cam.unproject_position(mouth + cam.global_basis.x).distance_to(at) / vp.size.y})
	return {seen = Rect2(-WIDER / 2, -WIDER / 2, WIDER, WIDER), shape = size.x / size.y, people = everyone_, words = words,
		who = ", ".join(people.map(func(p: Person) -> String: return p.hero.hero_name))}

func _shoot(big: Vector2i) -> Image:
	stop_trying()
	_saving = true
	OS.low_processor_usage_mode = false  # else no frame is drawn while nothing on the page changes
	var before := vp.size
	var shaped := over.visible
	over.visible = false
	vp.size = big
	for p in people:
		p.balloon.queue_redraw()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	OS.low_processor_usage_mode = true
	vp.size = before
	over.visible = shaped
	_saving = false
	_fit()
	return img

## Where somebody is in the panel, in units of the page.
func hero_rect(who := chosen) -> Rect2:
	if who >= people.size():
		return Rect2()
	var h := people[who].hero
	var r := Rect2()
	for b in ["Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Hips"]:
		var p := cam.unproject_position(h.bone_place(b)) * size / Vector2(vp.size)
		r = Rect2(p, Vector2.ZERO) if r == Rect2() else r.expand(p)
	var head := absf(cam.unproject_position(h.bone_place("Head") + Vector3(0, 0.22 * minf(1, h.height / 0.84), 0)).y - cam.unproject_position(h.bone_place("Head")).y) * size.y / vp.size.y
	return r.grow(head)

func _at(p: Vector2) -> String:
	for i in range(people.size() - 1, -1, -1):  # the last balloon lies on top
		if people[i].balloon.holds(p * Vector2(vp.size) / size):
			_hit_who = i
			return "words"
	var near := INF
	for i in people.size():
		var d := cam.global_position.distance_to(people[i].hero.position)
		if hero_rect(i).has_point(p) and d < near:
			near = d
			_hit_who = i
	var hit := "hero" if near < INF else ""
	var q := p * Vector2(vp.size) / size
	for i in things.size():
		var d := things[i].hit(cam.project_ray_origin(q), cam.project_ray_normal(q))
		if d < near:
			near = d
			_hit_who = i
			hit = "thing"
	return hit

# On a touch screen the fingers come as touches; the mouse Android makes up from them is left out.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_finger(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position)
	elif e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_finger(0, e.position, e.pressed)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			grabbed.emit()
			_zoom(0.92 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.92)
	elif e is InputEventMouseMotion:
		if e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_slide(e.relative)
		elif _fingers.has(0):
			_move(0, e.position)
	else:
		return
	accept_event()

func _finger(i: int, p: Vector2, down: bool) -> void:
	if down:
		_fingers[i] = p
		if _fingers.size() == 1:
			_down = p
			_mode = "maybe"
			_hit = _at(p)
		elif _fingers.size() == 2:
			if _mode == "maybe":
				grabbed.emit()
			_mode = "two"
	else:
		_fingers.erase(i)
		if _mode == "maybe" and _hit != "":
			var other := _hit == "thing" or _hit_who != chosen
			held = _hit_who if _hit == "thing" else -1
			if _hit != "thing":
				chosen = _hit_who
			redraw()
			tapped.emit(_hit, other)
		if _fingers.is_empty():
			_mode = ""
		elif _mode != "two":
			_mode = ""

func _move(i: int, p: Vector2) -> void:
	if not _fingers.has(i):
		return
	var old: Vector2 = _fingers[i]
	if _mode == "maybe":
		if p.distance_to(_down) < TAP:
			return
		grabbed.emit()
		_mode = "balloon" if _hit == "words" else "camera"
	if _mode == "two" and _fingers.size() == 2:
		var other: Vector2 = _fingers[_fingers.keys().filter(func(k: int) -> bool: return k != i)[0]]
		_zoom(maxf(old.distance_to(other), 20) / maxf(p.distance_to(other), 20))
		_slide((p - old) * 0.5)
	elif _mode == "camera":
		var v := view.duplicate()
		v.side -= (p.x - old.x) * 0.22
		v.up += (p.y - old.y) * 0.16
		look(v)
	elif _mode == "balloon":
		people[_hit_who].balloon.move((p - old) / size)
		redraw()
	_fingers[i] = p
	pinched_or_dragged.emit()

func _zoom(by: float) -> void:
	var v := view.duplicate()
	v.far *= by
	look(v)
	pinched_or_dragged.emit()

func _slide(d: Vector2) -> void:
	var one: float = 2.0 * view.far * tan(deg_to_rad(cam.fov * 0.5)) / size.y  # metres to one unit of the page
	var v := view.duplicate()
	v.at = view.at - cam.basis.x * d.x * one + cam.basis.y * d.y * one
	look(v)
	pinched_or_dragged.emit()
