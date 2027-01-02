class_name Hero
extends Node3D
## One hero, read from a GLB file while the app runs (never packed into the app: the heroes are private).
## Poses are animations of one drawing each; faces are small meshes, one of each kind shown.

var skeleton: Skeleton3D
var player: AnimationPlayer
var faces := {}  ## "eyes" -> {"open": MeshInstance3D, ...}
var pose_faces := {}  ## "Stand" -> ["open", "normal", "normal"]
var moods := {}  ## faces of its own ("Meow" -> ["open", "", "o"]); empty: the ones everybody has
var small := false  ## a cat
var painted := false  ## its colours are on the points, tuft by tuft: an owlbear (as the cats' and the wolves')
var beast := false  ## on four legs, its head in front: a wolf
var wide := 0.0  ## so much wider than a hero, to each side (metres): others keep off that much more
var hollow := false  ## others may be dragged into it: the Gelatinous Cube
var away := {}  ## "Aim" -> the parts that pose leaves out (an arrow, a shut book's pages)
var _parts := {}  ## those parts: name -> MeshInstance3D
var height := 1.0
var guest := false  ## somebody's own model (guest.gd)
var still := false  ## one that can't take poses: a statue
var like := {}  ## "eyes_side" -> "open": what a guest shows for a face it doesn't have
var parts := {}  ## "Hair" -> the colours it is painted with, the main one first (paint.gd)
var plain := {}  ## a mesh -> how it was made, when it may be painted again
var hero_name := "Hero"
var style := 2  ## 1 Joking, 2 Every day, 3 Boss fight: a file each
var springs: SpringBoneSimulator3D
var hands := {}  ## "Left" / "Right" -> the Marker3D that hand reaches for
var _iks := {}

## Reads the file. Returns null when it isn't a hero.
static func load_file(path: String) -> Hero:
	if told(path).is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	# The last "false" keeps the joints that stand still in a pose: without them a pose keeps a foot of the one before.
	var scene := doc.generate_scene(state, 30, false, false)
	if scene == null:
		return null
	var hero := Hero.new()
	hero.add_child(scene)
	if not hero._take(scene, state):
		hero.free()
		return null
	return hero

## What a GLB says about itself, from its first part only; empty when it isn't one, is cut off or doesn't add up.
static func told(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20 or f.get_32() != 0x46546C67:  # "glTF"
		return {}
	f.get_32()
	f.get_32()
	var long := f.get_32()
	if f.get_32() != 0x4E4F534A or long > 16_000_000 or long > f.get_length():  # "JSON"
		return {}
	var j := JSON.new()  # quiet about a broken file
	if j.parse(f.get_buffer(long).get_string_from_utf8()) != OK or not j.data is Dictionary or not _sound(j.data):
		return {}
	return j.data

## Every number that names another part names one that's there, and no part is inside itself: Godot's own
## reader trusts them, and a file that lies ends the app. (DnDAbove's, from its core/figures.gd.)
static func _sound(json: Dictionary) -> bool:
	for k in ["nodes", "meshes", "skins", "animations", "scenes"]:
		if not json.get(k, []) is Array or not json.get(k, []).all(func(x): return x is Dictionary):
			return false
	var nodes: Array = json.get("nodes", [])
	var fits := func(x, many: int) -> bool: return x is float and x >= 0 and x < many and x == floorf(x)
	var fit_nodes := func(d: Dictionary, k: String) -> bool:
		return d.get(k, []) is Array and d.get(k, []).all(fits.bind(nodes.size()))
	var up := PackedInt32Array()  # a node's parent
	up.resize(nodes.size())
	up.fill(-1)
	for i in nodes.size():
		var nd: Dictionary = nodes[i]
		if nd.has("mesh") and not fits.call(nd.mesh, json.get("meshes", []).size()):
			return false
		if nd.has("skin") and not fits.call(nd.skin, json.get("skins", []).size()):
			return false
		if not fit_nodes.call(nd, "children"):
			return false
		for c in nd.get("children", []):
			if up[int(c)] >= 0:
				return false  # in two places
			up[int(c)] = i
	for i in nodes.size():
		var at := i
		for step in nodes.size() + 1:
			at = up[at]
			if at < 0:
				break
		if at >= 0:
			return false  # round and round
	for sk in json.get("skins", []):
		if not fit_nodes.call(sk, "joints") or (sk.has("skeleton") and not fits.call(sk.skeleton, nodes.size())):
			return false
	for sc in json.get("scenes", []):
		if not fit_nodes.call(sc, "nodes"):
			return false
	for an in json.get("animations", []):
		for ch in an.get("channels", []) if an.get("channels", []) is Array else []:
			var to = ch.get("target") if ch is Dictionary else null
			if not to is Dictionary or (to.has("node") and not fits.call(to.node, nodes.size())):
				return false
	return true

## Whose file it is, by what the exporter wrote beside the model: {name, style}; empty when it isn't a hero.
static func who(nodes: Array) -> Dictionary:
	var w := {}
	for n: Dictionary in nodes:
		var x: Variant = n.get("extras", {})
		if x is Dictionary and x.has("faces"):
			w = {name = String(x.get("name", String(n.get("name", "Hero")).get_slice(".", 0))),  # Blender may add .001
				style = clampi(int(x.get("style", 2)), 1, 3)}
	return w

func _take(scene: Node, state: GLTFState) -> bool:
	for n in scene.find_children("*", "Skeleton3D", true, false):
		skeleton = n
	for n in scene.find_children("*", "AnimationPlayer", true, false):
		player = n
	if skeleton == null or player == null:
		return false
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var k := String(m.name).split("_")
		if k.size() == 2 and k[0] in ["eyes", "brow", "mouth"]:
			faces.get_or_add(k[0], {})[k[1]] = m
	for n: Dictionary in state.json.get("nodes", []):  # what the exporter wrote beside the model
		var x: Dictionary = n.get("extras", {})
		if x.has("faces"):
			pose_faces = JSON.parse_string(x["faces"])
			height = float(x.get("height", 1.0))
			moods = JSON.parse_string(x.get("moods", "{}"))
			small = x.get("kind", "") == "cat"
			beast = x.get("kind", "") == "beast"
			painted = int(x.get("painted", 0)) == 1 or small or beast
			wide = float(x.get("wide", 0.0))
			hollow = int(x.get("hollow", 0)) == 1
			away = JSON.parse_string(x.get("away", "{}"))
			parts = JSON.parse_string(x.get("parts", "{}"))
	if pose_faces.is_empty():
		return false
	var w := who(state.json.nodes)
	hero_name = w.name
	style = w.style
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2  # the map from above leaves the people out
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:  # clear jelly: it would darken all that's in it
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if away.values().any(func(a: Array) -> bool: return String(m.name) in a):
			_parts[String(m.name)] = m
	_true_colours(scene)
	_more_poses(state.json)
	_glad()
	return true

## Poses made after the character's file was: the app brings them (sets/moves.json, by workshop/moves.sh), so nobody has to be
## downloaded again for a new pose. Whose they are is told by the bones.
static var _moves := {}
const BEHIND := {Chair = ["Sit"], Sleep = ["Sit", "Chair"], Leap = ["Walk", "Shamble"], JumpBack = ["Leap"]}  ## where one looks for them among the others

func _more_poses(json: Dictionary) -> void:
	if _moves.is_empty():
		_moves = (load("res://sets/moves.json") as JSON).data
	var its: Dictionary = _moves.get(_sign(json), {})
	var before := player.get_animation_list()
	if its.is_empty() or before.is_empty() or player.get_animation(before[0]).get_track_count() == 0:
		return
	var lib := player.get_animation_library(player.find_animation_library(player.get_animation(before[0])))
	var root := String(player.get_animation(before[0]).track_get_path(0)).get_slice(":", 0)
	var bones := _bones(json).keys()
	bones.sort()
	for n: String in its.poses:
		var p: Dictionary = its.poses[n]
		var at := Marshalls.base64_to_raw(p.at).to_float32_array()
		if pose_faces.has(n) or at.size() != bones.size() * 7:
			continue
		var a := Animation.new()
		for i in bones.size():
			var where := NodePath("%s:%s" % [root, bones[i]])
			var t := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(t, where)
			a.position_track_insert_key(t, 0.0, Vector3(at[i * 7], at[i * 7 + 1], at[i * 7 + 2]))
			t = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(t, where)
			a.rotation_track_insert_key(t, 0.0, Quaternion(at[i * 7 + 3], at[i * 7 + 4], at[i * 7 + 5], at[i * 7 + 6]).normalized())
		lib.add_animation(n, a)
		away[n] = p.away
		var faces_now := pose_faces
		var where_to: Array = faces_now.keys().filter(func(k: String) -> bool: return k in BEHIND.get(n, []))
		pose_faces = {}
		for k: String in faces_now:
			pose_faces[k] = faces_now[k]
			if where_to and k == where_to[-1]:
				pose_faces[n] = p.face
		pose_faces[n] = p.face

## The bones of a file: name -> where each one starts from its parent.
static func _bones(json: Dictionary) -> Dictionary:
	var all := {}
	for i: int in json.skins[0].joints if json.get("skins", []) else []:
		all[String(json.nodes[i].get("name", ""))] = json.nodes[i].get("translation", [0, 0, 0])
	return all

## The same for the same bones, whoever wrote the file (pack_moves.py works it out in the same way).
static func _sign(json: Dictionary) -> String:
	var b := _bones(json)
	var names := b.keys()
	names.sort()
	return ";".join(names.map(func(n: String) -> String: return n + ",".join(b[n].map(func(v: float) -> String: return str(floori(v * 1000 + 0.5)))))).md5_text()

## The faces keep their colours on the mesh itself. A GLB stores those in linear light, but the Compatibility renderer shows them
## as they are, without converting: brows came out nearly black and lips bright red. (The other renderers do convert.)
## Only the "face" material: what glows (eyes, lines, sword, runes) looked washed out when converted, so it stays as it was.
func _true_colours(scene: Node) -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var old := m.mesh
		var made := ArrayMesh.new()
		var changed := false
		for i in old.get_surface_count():
			var mat := old.surface_get_material(i)
			var a := old.surface_get_arrays(i)
			if mat is BaseMaterial3D and mat.resource_name == "face" and (mat as BaseMaterial3D).vertex_color_use_as_albedo and a[Mesh.ARRAY_COLOR] != null:
				var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
				for k in c.size():
					c[k] = c[k].linear_to_srgb()
				a[Mesh.ARRAY_COLOR] = c
				changed = true
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			made.surface_set_material(i, mat)
		if changed:
			m.mesh = made

## Brows for a happy face, made from the hero's own: past "sad" (the inner ends up) and a little higher. "up" still looks cross.
func _glad() -> void:
	var brows: Dictionary = faces.get("brow", {})
	if not (brows.has("up") and brows.has("sad")):
		return
	var up: MeshInstance3D = brows["up"]
	var a := up.mesh.surface_get_arrays(0)
	var b := (brows["sad"] as MeshInstance3D).mesh.surface_get_arrays(0)
	var glad: MeshInstance3D = up.duplicate()
	glad.name = "brow_glad"
	if a[Mesh.ARRAY_INDEX] == b[Mesh.ARRAY_INDEX] and a[Mesh.ARRAY_VERTEX].size() == b[Mesh.ARRAY_VERTEX].size():
		for i in a[Mesh.ARRAY_VERTEX].size():
			a[Mesh.ARRAY_VERTEX][i] = a[Mesh.ARRAY_VERTEX][i].lerp(b[Mesh.ARRAY_VERTEX][i], 1.3) + Vector3(0, 0.013, 0.001) * height / 1.08
			a[Mesh.ARRAY_NORMAL][i] = a[Mesh.ARRAY_NORMAL][i].lerp(b[Mesh.ARRAY_NORMAL][i], 1.3).normalized()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, up.mesh.surface_get_material(0))
		glad.mesh = m
	up.get_parent().add_child(glad)
	brows["glad"] = glad
	for f: Array in pose_faces.values():  # a pose that smiles
		if f[1] == "normal" and f[2] in ["smile", "grin"]:
			f[1] = "glad"

func poses() -> PackedStringArray:
	return PackedStringArray(pose_faces.keys())

func pose(pose_name: String, with_face := true) -> void:
	skeleton.reset_bone_poses()
	player.play(pose_name)
	player.seek(0.0, true)
	player.pause()
	for n: String in _parts:
		(_parts[n] as MeshInstance3D).visible = not n in away.get(pose_name, [])
	if with_face:
		var f: Array = pose_faces[pose_name]
		face("eyes", f[0]); face("brow", f[1]); face("mouth", f[2])

func face(kind: String, which: String) -> void:
	if not faces.has(kind):
		return
	if which == "glad" and not faces[kind].has(which):
		which = "up"
	which = like.get(kind + "_" + which, which)
	for n: String in faces[kind]:
		(faces[kind][n] as MeshInstance3D).visible = n == which

## The same hero a second time: one set of shapes and pictures is enough for both.
func share(other: Hero) -> void:
	var theirs := {}
	for m: MeshInstance3D in other.skeleton.find_children("*", "MeshInstance3D", true, false):
		theirs[String(m.name)] = m.mesh
	for m: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		m.mesh = theirs.get(String(m.name), m.mesh)

func bone_place(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin

## The middle of the mouth in the street; it turns and nods with the head.
func mouth_place() -> Vector3:
	if not faces.has("mouth"):  # a guest without a face
		return bone_place("Head") + global_basis * Vector3(0, 0.06, 0.14) * height
	var m: Dictionary = faces["mouth"]
	var one: MeshInstance3D = m.get("grin", m.values()[0])
	var b := skeleton.find_bone("Head")
	return skeleton.global_transform * skeleton.get_bone_global_pose(b) * skeleton.get_bone_global_rest(b).affine_inverse() * one.mesh.get_aabb().get_center()

## How high off the floor this pose has it by itself: a dragon that flies, a chest that jumps.
func aloft() -> float:
	var low := INF
	for b in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
		low = minf(low, bone_place(b).y)
	return maxf(0.0, low - (global_position.y if is_inside_tree() else 0.0) - 0.1 * height)

## The camera before a beast's head, for its face pictures (it stands at the middle, looking ahead).
func before_face(c: Camera3D, far := 1.0) -> void:
	var s := height / 0.82
	var at := bone_place("Head") + Vector3(0, 0.05, 0.05) * s
	c.look_at_from_position(at + Vector3(0.34, 0.06, 1.05) * s * far, at)

## Clay lets a little light in: the shade begins softly and the dents are shallow.
func soften(dents := 0.55) -> void:
	for m: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				mat.normal_scale = dents
				mat.metallic_specular = 0.35

const Lighten := preload("res://lighten.gd")  ## shared with DnDAbove: never changed here
const LIGHT := 40000  ## triangles on show, instead of 60,000 to 100,000: the thinner halves, so it comes out at 30,000 to 49,000
var light := false
## One of many in a gatefold, or anybody in Saver Mode: half the triangles, and pictures half as sharp. Before anybody shares them, and after any painting.
## Not the animals and beasts: they have no pictures, so they weigh little, and their scales, feathers and claws are loose pieces that would go.
func lighten() -> void:
	if small or beast or light:
		return
	light = true
	var parts_ := skeleton.find_children("*", "MeshInstance3D", true, false)
	var dents := {}  # the thinner leaves these out, but they make the clay
	for m: MeshInstance3D in parts_:
		dents[m] = range(m.mesh.get_surface_count()).map(func(i: int) -> Texture2D:
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			return mat.normal_texture if mat and mat.normal_enabled else null)
	Lighten.scene(skeleton, LIGHT, 1024, func(n: String) -> bool:  # of the faces only one is on show
		var k := n.split("_")
		return k.size() != 2 or not faces.has(k[0]) or faces[k[0]].keys()[0] == k[1])
	var half := {}
	for m: MeshInstance3D in parts_:
		for i in m.mesh.get_surface_count():
			var t: Texture2D = dents[m][i]
			if t == null:
				continue
			if not half.has(t):
				var im := t.get_image()
				if im.get_width() >= 2048:
					im.shrink_x2()
				half[t] = ImageTexture.create_from_image(im)
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			mat.normal_enabled = true
			mat.normal_texture = half[t]

## A hand follows a marker: the shoulder and the elbow work themselves out.
func reach(side: String, to: Vector3) -> void:
	if not hands.has(side):
		var target := Marker3D.new()
		var pole := Marker3D.new()
		add_child(target)
		add_child(pole)
		pole.global_position = bone_place(side + "LowerArm") + global_basis * Vector3(0.5 if side == "Left" else -0.5, -0.3, -0.5)
		var ik := TwoBoneIK3D.new()
		skeleton.add_child(ik)
		ik.set_setting_count(1)
		ik.set_root_bone_name(0, side + "UpperArm")
		ik.set_middle_bone_name(0, side + "LowerArm")
		ik.set_end_bone_name(0, side + "Hand")
		ik.set_target_node(0, ik.get_path_to(target))
		ik.set_pole_node(0, ik.get_path_to(pole))
		hands[side] = target
		_iks[side] = ik
	(hands[side] as Marker3D).global_position = to

## Hair and cloak hang by themselves and stay out of the body.
func hang(on := true) -> void:
	if springs == null and on:
		springs = SpringBoneSimulator3D.new()
		skeleton.add_child(springs)
		for c in [["Hips", 0.115, 0.30, Vector3(0, 0.02, 0)], ["Chest", 0.105, 0.26, Vector3(0, 0.02, 0)]]:
			var col := SpringBoneCollisionCapsule3D.new()
			col.radius = c[1]; col.height = c[2]
			springs.add_child(col)
			col.bone_name = c[0]; col.position_offset = c[3]
		var roots := []
		for i in skeleton.get_bone_count():
			var n := skeleton.get_bone_name(i)
			if n.begins_with("Cloak_") and n.ends_with("_0"):
				roots.append(n)
		springs.setting_count = roots.size()
		for i in roots.size():
			var r: String = roots[i]
			springs.set_root_bone_name(i, r)
			springs.set_end_bone_name(i, r.trim_suffix("0") + "3")
			springs.set_stiffness(i, 1.2)
			springs.set_drag(i, 0.5)
			springs.set_gravity(i, 0.6)
			springs.set_radius(i, 0.01)
	if springs:
		springs.active = on
