class_name Guest
extends RefCounted
## Somebody's own model (a GLB from an AI, from Blender, from anywhere) made into what the app knows: a Hero, an object or a place.
## A character whose parts are named after its joints takes our poses: it gets a skeleton here, each part tied to its own bone, and the
## poses of sets/poses.json turned to fit its limbs (test/poses.gd made that file from our figures). Any other one stands like a statue.
## The file is a stranger's: only shapes, colours and pictures are taken from it, never lights, cameras or movements.

const ALL := ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
const UP := {Spine = "Hips", Chest = "Spine", Neck = "Chest", Head = "Neck", LeftUpperArm = "Chest", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "Chest", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm", LeftUpperLeg = "Hips", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "Hips", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg"}
const NEXT := {LeftUpperArm = "LeftLowerArm", LeftLowerArm = "LeftHand", LeftUpperLeg = "LeftLowerLeg", LeftLowerLeg = "LeftFoot",
	RightUpperArm = "RightLowerArm", RightLowerArm = "RightHand", RightUpperLeg = "RightLowerLeg", RightLowerLeg = "RightFoot"}  ## where a limb points
const MAY_MISS := ["Spine", "Neck", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]  ## these can be guessed from the others
const LOOKS := {eyes = ["open", "wide", "happy", "narrow", "shut", "down", "side"], brow = ["normal", "up", "sad", "angry"], mouth = ["smile", "flat", "normal", "grin", "o", "frown", "a"]}
const LIKE := {  ## a face the file doesn't have: the nearest ones
	eyes = {down = ["shut", "narrow"], side = ["open"], wide = ["open"], happy = ["shut"], narrow = ["open"], shut = ["happy"]},
	brow = {glad = ["up"], up = ["normal"], sad = ["up"], angry = ["normal"]},
	mouth = {normal = ["flat"], flat = ["normal", "smile"], grin = ["smile"], a = ["o", "grin"], o = ["a"], frown = ["flat"], smile = ["grin"]}}
const EMPTY_HANDS := ["JumpBack", "Wave", "Cheer", "Sit", "Chair", "Hurt", "Sleep"]  ## what they hold is put away
const MOST_BYTES := 100_000_000
const MOST_POINTS := 2_000_000
const HIGH := 1.0  ## how high a character comes in when its file doesn't say it was made for Panel Maker
const SEAT := 0.3  ## the seat of a chair, in the pose Chair

static var _poses := {}
static var _dents: Texture2D
static var _spots: Texture2D

## What a file holds: {name, kind, ours, joints, parts, box}; or {wrong} with the reason in plain words.
## parts: [{to (a joint, a face like "eyes_open", "RightHeld", or ""), mesh, mat}]; joints: name -> where it is.
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f and f.get_length() > MOST_BYTES:
		return {wrong = "That model is too big: %d MB. Ask for one with fewer triangles." % (f.get_length() / 1_000_000)}
	f = null
	var said := Hero.told(path)
	if said.is_empty():
		return {wrong = "That isn't a 3D model the app can read. It needs a .glb file."}
	for x: Variant in said.get("extensionsRequired", []) if said.get("extensionsRequired", []) is Array else []:
		if "draco" in str(x).to_lower() or "meshopt" in str(x).to_lower():
			return {wrong = "That model is packed in a way the app can't open. Save it again without compression (Draco or Meshopt)."}
	var points := 0.0
	for a: Variant in said.get("accessors", []) if said.get("accessors", []) is Array else []:
		if a is Dictionary and a.get("type") == "VEC3":
			points += float(a.get("count", 0)) if a.get("count", 0) is float else 0.0
	if points > MOST_POINTS * 3:
		return {wrong = "That model is too heavy for a phone. Ask for one with fewer triangles."}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return {wrong = "That model couldn't be read. Save it again as a .glb file."}
	var scene := doc.generate_scene(state, 30, false, false)
	if scene == null:
		return {wrong = "That model couldn't be read. Save it again as a .glb file."}
	var got := {name = "", kind = "", ours = false, joints = {}, parts = [], box = AABB()}
	for n: Variant in said.get("nodes", []):  # what our page wrote beside the model
		var x: Variant = n.get("extras")
		if x is Dictionary and x.has("panelmaker"):
			got.ours = true
			got.name = str(x.get("name", "")).strip_edges().left(24)
			got.kind = {place = "place", thing = "thing", character = "character"}.get(str(x.get("kind", "")), "")
	_gather(scene, Transform3D.IDENTITY, "", got)
	scene.free()
	if got.parts.is_empty():
		return {wrong = "There is nothing to see in that file."}
	var first := true
	for p: Dictionary in got.parts:
		var b: AABB = p.mesh.get_aabb()
		got.box = b if first else (got.box as AABB).merge(b)
		first = false
	if got.box.size.length() < 0.00001 or not is_finite(got.box.size.length()):
		return {wrong = "There is nothing to see in that file."}
	if got.kind == "":
		got.kind = "character" if _joined(got.joints) else ""
	return got

static func _gather(n: Node, at: Transform3D, to: String, got: Dictionary) -> void:
	if n is Node3D:
		at = at * (n as Node3D).transform
	var plain := String(n.name).to_lower().replace("_", "").replace(" ", "")
	for j: String in ALL:
		if plain == j.to_lower() and not got.joints.has(j):
			got.joints[j] = at.origin
			to = j
	var k := String(n.name).to_lower().split("_")
	if k.size() >= 2 and LOOKS.has(k[0]) and k[1].rstrip("0123456789") in LOOKS[k[0]]:
		to = k[0] + "_" + k[1].rstrip("0123456789")
	elif plain in ["rightheld", "leftheld"]:
		to = "RightHeld" if plain == "rightheld" else "LeftHeld"
	if n is MeshInstance3D and n.mesh:
		var m := n as MeshInstance3D
		for i in m.mesh.get_surface_count():
			if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a := m.mesh.surface_get_arrays(i)
			if a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_VERTEX].size() < 3:
				continue
			_unbend(m, a)
			var p := _surface(a, m.get_active_material(i), at)
			p.to = to
			got.parts.append(p)
	for c in n.get_children():
		_gather(c, at, to, got)

## A model with bones of its own: its points go where those hold them, and that is how it stays.
static func _unbend(m: MeshInstance3D, a: Array) -> void:
	var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
	if m.skin == null or sk == null or a[Mesh.ARRAY_BONES] == null:
		return
	var back := Transform3D()  # from the skeleton to the mesh
	var up: Node = m
	while up and up != sk:
		if up is Node3D:
			back = (up as Node3D).transform * back
		up = up.get_parent()
	back = back.affine_inverse()
	var to: Array[Transform3D] = []
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i) if m.skin.get_bind_name(i) == &"" else sk.find_bone(m.skin.get_bind_name(i))
		to.append(back * sk.get_bone_global_pose(b) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D())
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var much: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var many := bones.size() / at.size()
	for v in at.size():
		var p := Vector3.ZERO
		var q := Vector3.ZERO
		var all := 0.0
		for k in many:
			var w := much[v * many + k]
			if w > 0.0 and bones[v * many + k] < to.size():
				var t := to[bones[v * many + k]]
				p += w * (t * at[v])
				if nor:
					q += w * (t.basis * nor[v])
				all += w
		if all > 0.0:
			at[v] = p / all
			if nor:
				nor[v] = q.normalized()
	a[Mesh.ARRAY_VERTEX] = at
	if nor:
		a[Mesh.ARRAY_NORMAL] = nor

## One piece as the app paints it: plain colours go onto its points, so that everything without a picture is one material; what has pictures keeps them.
static func _surface(a: Array, mat_: Material, at: Transform3D) -> Dictionary:
	var mat := mat_ as BaseMaterial3D
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var paint := mat.albedo_color if mat else Color("c9b8a0")
	var picture := mat.albedo_texture if mat else null
	var bumps := mat.normal_texture if mat and mat.normal_enabled else null
	var glass := mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and (paint.a < 0.98 or picture != null)
	var lit := mat != null and (mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or (mat.emission_enabled and mat.emission.get_luminance() * mat.emission_energy_multiplier > 0.25))
	if lit and mat.emission_enabled and picture == null and mat.emission_texture == null and paint.get_luminance() < mat.emission.get_luminance():
		paint = mat.emission
	var c := PackedColorArray()
	if a[Mesh.ARRAY_COLOR] != null and a[Mesh.ARRAY_COLOR].size() == n:  # linear in the file; this renderer shows them as they are
		c = a[Mesh.ARRAY_COLOR]
		var by := paint.srgb_to_linear()
		for i in n:
			c[i] = (c[i] * by).linear_to_srgb()
	else:
		c.resize(n)
		c.fill(paint)
	var clean := []
	clean.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX] + ([Mesh.ARRAY_TEX_UV] if picture or bumps else []) + ([Mesh.ARRAY_TANGENT] if bumps else []):
		clean[k] = a[k]
	clean[Mesh.ARRAY_COLOR] = c
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean)
	var st := SurfaceTool.new()
	st.append_from(one, 0, at)
	if clean[Mesh.ARRAY_NORMAL] == null:
		st.generate_normals()
	if bumps and clean[Mesh.ARRAY_TANGENT] == null and clean[Mesh.ARRAY_TEX_UV] != null:
		st.generate_tangents()
	return {mesh = st.commit(), look = {picture = picture, bumps = bumps, glass = glass, lit = lit, both = mat != null and mat.cull_mode == BaseMaterial3D.CULL_DISABLED or at.basis.determinant() < 0}}

static func _clay(look: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.metallic_specular = 0.35
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.albedo_texture = look.picture
	if look.both:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if look.glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if look.lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif look.bumps:
		m.normal_enabled = true
		m.normal_texture = look.bumps
		m.normal_scale = 0.55
	elif look.picture == null:  # smooth and plain: we press the clay's dents and spots into it, from three sides
		_make_dents()
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.2
		m.normal_enabled = true
		m.normal_texture = _dents
		m.normal_scale = 0.7
		m.albedo_texture = _spots
	return m

static func _make_dents() -> void:
	if _dents:
		return
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 4
	n.fractal_gain = 0.55
	var im := n.get_seamless_image(512, 512)
	im.convert(Image.FORMAT_RGBA8)
	var c := im.duplicate() as Image
	im.bump_map_to_normal_map(5.0)
	im.generate_mipmaps(true)
	_dents = ImageTexture.create_from_image(im)
	c.shrink_x2()
	for y in c.get_height():
		for x in c.get_width():
			var v := clampf(0.95 + (c.get_pixel(x, y).r - 0.5) * 0.09, 0, 1)
			c.set_pixel(x, y, Color(v, v, v))
	c.generate_mipmaps()
	_spots = ImageTexture.create_from_image(c)

## Pieces of one look become one surface. bone: which bone holds each piece, or none.
static func _merge(parts: Array, at: Transform3D, bone := Callable()) -> ArrayMesh:
	var looks := []
	var tools := []
	for p: Dictionary in parts:
		var i := looks.find(p.look)
		if i < 0:
			i = looks.size()
			looks.append(p.look)
			tools.append(SurfaceTool.new())
		var m: ArrayMesh = p.mesh
		if bone.is_valid():
			var a := m.surface_get_arrays(0)
			var n: int = a[Mesh.ARRAY_VERTEX].size()
			var b := PackedInt32Array()
			b.resize(n * 4)
			b.fill(bone.call(p.to))
			var w := PackedFloat32Array()
			w.resize(n * 4)
			w.fill(0.25)
			a[Mesh.ARRAY_BONES] = b
			a[Mesh.ARRAY_WEIGHTS] = w
			m = ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		(tools[i] as SurfaceTool).append_from(m, 0, at)
	var made := ArrayMesh.new()
	for i in tools.size():
		(tools[i] as SurfaceTool).index()
		(tools[i] as SurfaceTool).commit(made)
		made.surface_set_material(i, _clay(looks[i]))
	return made

## From the file's measure to ours: feet on the floor, in the middle, as high (a character), as large (an object) or as wide (a place) as it should be, times `size`.
static func _measure(got: Dictionary, kind: String, size: float) -> Transform3D:
	var b: AABB = got.box
	var s := 1.0
	var fits: bool = got.ours and got.kind == kind
	if not fits:
		s = {character = HIGH / maxf(b.size.y, 0.0001), thing = 0.6 / maxf(b.get_longest_axis_size(), 0.0001), place = 14.0 / maxf(maxf(b.size.x, b.size.z), 0.0001)}[kind]
	s *= size
	var foot := Vector3.ZERO if fits else -Vector3(b.get_center().x, b.position.y, b.get_center().z)
	return Transform3D(Basis.from_scale(Vector3.ONE * s), foot * s)

## An object or a place: one mesh.
static func whole(got: Dictionary, kind: String, size: float) -> ArrayMesh:
	return _merge(got.parts, _measure(got, kind, size))

## Has it the joints our poses need?
static func _joined(j: Dictionary) -> bool:
	return ALL.all(func(n: String) -> bool: return j.has(n) or n in MAY_MISS)

## A character that can take our poses; not one on four legs, whose front legs are its arms.
static func moves(got: Dictionary) -> bool:
	if not _joined(got.joints):
		return false
	var j := _all_joints(got.joints)
	var leg: float = j.LeftUpperLeg.y - got.box.position.y
	return j.LeftHand.y - got.box.position.y > leg * 0.35 or absf(j.LeftUpperArm.z - j.LeftUpperLeg.z) < leg * 0.5

static func _all_joints(some: Dictionary) -> Dictionary:
	var j := some.duplicate()
	if not j.has("Spine"):
		j.Spine = j.Hips.lerp(j.Chest, 0.5)
	if not j.has("Neck"):
		j.Neck = j.Chest.lerp(j.Head, 0.8)
	for s in ["Left", "Right"]:
		if not j.has(s + "Hand"):
			j[s + "Hand"] = j[s + "LowerArm"] + (j[s + "LowerArm"] - j[s + "UpperArm"])
		if not j.has(s + "Foot"):
			j[s + "Foot"] = j[s + "LowerLeg"] + (j[s + "LowerLeg"] - j[s + "UpperLeg"]) * 0.8
	return j

## The Hero. Its bones stand still without any turn, so a pose is only how each one turns.
static func hero(got: Dictionary, size: float, name_: String) -> Hero:
	var at := _measure(got, "character", size)
	var box: AABB = at * (got.box as AABB)
	var h := Hero.new()
	h.hero_name = name_
	h.guest = true
	h.still = not moves(got)
	h.height = box.size.y
	var j := {}
	if _joined(got.joints):
		j = _all_joints(got.joints)
		for n: String in j:
			j[n] = at * (j[n] as Vector3)
	else:  # a statue: where they would be
		var c := box.get_center()
		for n: String in ALL:
			var side := 1.0 if n.begins_with("Left") else -1.0
			var y: float = {Hips = 0.42, Spine = 0.5, Chest = 0.6, Neck = 0.7, Head = 0.76}.get(n, 0.62 if "UpperArm" in n else 0.52 if "LowerArm" in n else 0.42 if "Hand" in n else 0.4 if "UpperLeg" in n else 0.2 if "LowerLeg" in n else 0.04)
			var x: float = 0.0 if not (n.begins_with("Left") or n.begins_with("Right")) else side * box.size.x * (0.42 if "Hand" in n or "Arm" in n else 0.2)
			j[n] = Vector3(c.x + x, box.position.y + y * box.size.y, c.z)
	if h.still:
		h.wide = clampf(maxf(box.size.x, box.size.z) * 0.5 - 0.3, 0, 1)
	var model := Node3D.new()
	model.name = "Model"
	h.add_child(model)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	model.add_child(sk)
	h.skeleton = sk
	for n: String in ALL:
		var i := sk.add_bone(n)
		if UP.has(n):
			sk.set_bone_parent(i, sk.find_bone(UP[n]))
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, j[n] - (j[UP[n]] if UP.has(n) else Vector3.ZERO)))
	sk.reset_bone_poses()
	var skin := sk.create_skin_from_rest_transforms()
	var groups := {}
	for p: Dictionary in got.parts:
		groups.get_or_add(p.to if "_" in p.to or p.to.ends_with("Held") else "Body", []).append(p)
	var held := {RightHeld = "RightHand", LeftHeld = "LeftHand"}
	var bone := func(to: String) -> int:
		return sk.find_bone("Hips" if to == "" or h.still else "Head" if "_" in to else held.get(to, to))
	for g: String in groups:
		var m := MeshInstance3D.new()
		m.name = g
		m.mesh = _merge(groups[g], at, bone)
		m.layers = 2
		sk.add_child(m)
		m.skin = skin
		m.skeleton = NodePath("..")
		if "_" in g:
			h.faces.get_or_add(g.get_slice("_", 0), {})[g.get_slice("_", 1)] = m
		elif held.has(g):
			h._parts[g] = m
	for k: String in LIKE:
		if h.faces.has(k):
			for which: String in LIKE[k]:
				if not h.faces[k].has(which):
					var near: Array = LIKE[k][which].filter(func(n: String) -> bool: return h.faces[k].has(n))
					h.like[k + "_" + which] = near[0] if near else h.faces[k].keys()[0]
	if h.faces.is_empty():
		h.moods = {Calm = ["open", "up", "flat"]}
	var pl := AnimationPlayer.new()
	pl.name = "Player"
	model.add_child(pl)
	h.player = pl
	var lib := AnimationLibrary.new()
	pl.add_animation_library("", lib)
	if _poses.is_empty():
		_poses = (load("res://sets/poses.json") as JSON).data
	for p: String in ["Stand"] if h.still else _poses.poses.keys():
		lib.add_animation(p, _animation(j, p, got, at, h.still))
		h.pose_faces[p] = _poses.poses[p].face.duplicate()
		h.away[p] = held.keys().filter(func(n: String) -> bool: return p in EMPTY_HANDS and h._parts.has(n))
	return h

static func _animation(j: Dictionary, pose: String, got: Dictionary, at: Transform3D, still: bool) -> Animation:
	var p: Dictionary = _poses.poses[pose]
	var q := Marshalls.base64_to_raw(p.turns).to_float32_array()
	var rest := {}
	var turned := {}
	var step := Vector3.ZERO
	if still:
		for n: String in ALL:
			turned[n] = Quaternion.IDENTITY
	else:
		for i in ALL.size():
			var r: Array = _poses.rests[p.of][i]
			rest[ALL[i]] = Vector3(r[0], r[1], r[2])
		for i in ALL.size():
			var n: String = ALL[i]
			var by := Quaternion(q[i * 4], q[i * 4 + 1], q[i * 4 + 2], q[i * 4 + 3]).normalized()
			var a := n
			var b: String = NEXT.get(n, "")
			if n.ends_with("Hand"):  # goes on as the arm does
				a = n.replace("Hand", "LowerArm")
				b = n
			if b != "" and (j[b] - j[a]).length() > 0.0001:
				by = by * Quaternion((j[b] - j[a]).normalized(), (rest[b] - rest[a]).normalized())
			turned[n] = by.normalized()
		var long: float = clampf((j.Hips.y - j.LeftFoot.y) / (rest.Hips.y - rest.LeftFoot.y), 0.2, 4.0)
		step = Vector3(p.hips[0], p.hips[1], p.hips[2]) * long
		# Where the joints come to stand, to put the feet on the floor and a sitting one on the chair.
		var now := {Hips = j.Hips + step}
		for n: String in ALL:
			if UP.has(n):
				now[n] = now[UP[n]] + turned[UP[n]] * (j[n] - j[UP[n]])
		if pose == "Chair":
			var theirs := Vector3(rest.LeftUpperLeg - rest.Hips)
			var hips := Quaternion(q[0], q[1], q[2], q[3]).normalized()
			var leg: float = rest.Hips.y + p.hips[1] + (hips * theirs).y  # how high our own thigh is, sitting
			step.y += SEAT + (leg - SEAT) * long - now.LeftUpperLeg.y
		elif not pose in ["Sit", "Sleep"]:
			var low := INF
			for part: Dictionary in got.parts:
				if part.to in ["LeftFoot", "RightFoot"]:
					var pts: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for i in range(0, pts.size(), maxi(1, pts.size() / 100)):
						low = minf(low, (now[part.to] + turned[part.to] * (at * pts[i] - j[part.to])).y)
			if low < INF:
				step.y += p.low * long - low
	var an := Animation.new()
	for n: String in ALL:
		var where := NodePath("Skeleton:" + n)
		var up: Quaternion = turned[UP[n]] if UP.has(n) else Quaternion.IDENTITY
		var t := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(t, where)
		an.position_track_insert_key(t, 0.0, j[n] - j[UP[n]] if UP.has(n) else j[n] + step)
		t = an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(t, where)
		an.rotation_track_insert_key(t, 0.0, (up.inverse() * turned[n]).normalized())
	return an
