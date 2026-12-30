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
## What other programs call our joints, without the side and the signs: Mixamo, VRM, Unreal, Blender and their like. The back goes by its place instead.
const BONES := {upperarm = "UpperArm", uparm = "UpperArm", arm = "UpperArm", forearm = "LowerArm", lowerarm = "LowerArm", lowarm = "LowerArm", elbow = "LowerArm", hand = "Hand", wrist = "Hand",
	upperleg = "UpperLeg", upleg = "UpperLeg", thigh = "UpperLeg", lowerleg = "LowerLeg", lowleg = "LowerLeg", leg = "LowerLeg", calf = "LowerLeg", shin = "LowerLeg", knee = "LowerLeg",
	foot = "Foot", ankle = "Foot", hips = "Hips", hip = "Hips", pelvis = "Hips", neck = "Neck", head = "Head"}
## Hands that lie on the belly, however long the arms and thick the body: where, from the joint Spine, in lengths of the back; and by which side the elbow goes.
const ON_BELLY := {Sleep = {Left = Vector2(0.13, 0.14), Right = Vector2(-0.13, -0.02)}, Bow = {Left = Vector2(0.10, 0.12)}}
const HELD := {RightHeld = "RightHand", LeftHeld = "LeftHand"}  ## what a hand holds has a bone of its own there
const POLE := 0.7  ## from this length on (their own height is about 1) a thin thing in a hand is a staff or a spear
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
	var got := {name = "", kind = "", ours = false, rigged = false, front = -INF, joints = {}, bones = {}, soles = {LeftFoot = PackedVector3Array(), RightFoot = PackedVector3Array()}, parts = [], box = AABB()}
	for n: Variant in said.get("nodes", []):  # what our page wrote beside the model
		var x: Variant = n.get("extras")
		if x is Dictionary and x.has("panelmaker"):
			got.ours = true
			got.name = str(x.get("name", "")).strip_edges().left(24)
			got.kind = {place = "place", thing = "thing", character = "character"}.get(str(x.get("kind", "")), "")
	_gather(scene, Transform3D.IDENTITY, "", got)
	got.erase("bones")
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
	if n is Skeleton3D and got.bones.is_empty():
		var is_ := _bones(n)
		if _joined(is_.at):
			got.bones[n] = is_.to
			got.rigged = true
			for j: String in is_.at:
				got.joints[j] = at * is_.at[j]
	elif n is BoneAttachment3D and got.bones.has(n.get_parent()):  # a stiff piece on a bone
		to = ALL[got.bones[n.get_parent()][(n.get_parent() as Skeleton3D).find_bone(n.bone_name)]]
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
			var soft := _unbend(m, a, got.bones)
			var p := _surface(a, m.get_active_material(i), at, soft)
			p.to = to
			p.soft = soft
			if soft:
				p.mesh = _let_go(p.mesh, got.joints)
				_soles(p.mesh, got)
			got.parts.append(p)
	for c in n.get_children():
		_gather(c, at, to, got)

## Which of our joints is each bone of a stranger's skeleton? {to: for each bone the number of its joint in ALL, at: joint -> where it is}
static func _bones(sk: Skeleton3D) -> Dictionary:
	var is_ := {}  # joint -> bone
	for i in sk.get_bone_count():
		var j := joint_of(sk.get_bone_name(i))
		if j != "" and not is_.has(j):
			is_[j] = i
	if not (is_.has("Hips") and is_.has("Head")):
		return {to = [], at = {}}
	var back := []  # from the neck down to the hips
	var b := sk.get_bone_parent(is_.get("Neck", is_.Head))
	while b >= 0 and b != is_.Hips:
		if joint_of(sk.get_bone_name(b)) != "Neck":  # some have two
			back.append(b)
		b = sk.get_bone_parent(b)
	if b < 0 or back.is_empty():
		return {to = [], at = {}}
	is_.Chest = back[0]
	is_.erase("Spine")
	if back.size() > 1:
		is_.Spine = back[-1]
	var to := PackedInt32Array()
	to.resize(sk.get_bone_count())
	for i in to.size():
		var up := i
		while up >= 0 and is_.find_key(up) == null:
			up = sk.get_bone_parent(up)
		to[i] = ALL.find(is_.find_key(up)) if up >= 0 else 0
	var at := {}
	for j: String in is_:
		at[j] = sk.get_bone_global_pose(is_[j]).origin
	return {to = to, at = at}

## "mixamorig:LeftForeArm", "J_Bip_L_LowerArm", "lowerarm_l", "Forearm.L", "LeftLowerArm" -> "LeftLowerArm"; "" for any other bone.
static func joint_of(bone: String) -> String:
	var words := []
	var w := ""
	for c in bone.replace("mixamorig", " "):
		if not (c.to_lower() != c.to_upper()):  # not a letter
			words.append(w)
			w = ""
		elif c != c.to_lower() and w != "" and w[-1] == w[-1].to_lower():  # aB
			words.append(w)
			w = c
		else:
			w += c
	words.append(w)
	var side := ""
	var rest := ""
	for x: String in words:
		match x.to_lower():
			"l", "left": side = "Left"
			"r", "right": side = "Right"
			"", "j", "bip", "c", "def", "bone", "jnt", "joint", "b": pass
			var y: rest += y
	var j: String = BONES.get(rest, "")
	return "" if j == "" or (side == "") != (j in ["Hips", "Neck", "Head"]) else side + j

## An automatic rig hangs a wide skirt or a cape on the hand beside it, and up it goes with every wave. Such cloth is grown together with the legs or
## the back, so it gets their share instead; an axe, a shield or a claw touches the hand alone, and stays in it.
static func _let_go(m: ArrayMesh, joints: Dictionary) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var much: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var corners: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(at.size()))
	var j := _all_joints(joints)
	var fine := 4000.0 / maxf(m.get_aabb().get_longest_axis_size(), 0.0001)
	var changed := false
	for side: String in ["Left", "Right"]:
		var elbow: Vector3 = j[side + "LowerArm"]
		var hand: Vector3 = j[side + "Hand"]
		var its := [ALL.find(side + "LowerArm"), ALL.find(side + "Hand")]
		var low := (hand - elbow).length()
		var end := hand + (hand - elbow) * 0.8
		var held := {}  # a place -> how much of it the arm holds
		var beside := {}  # places the arm holds, though they aren't on it -> are they far from it?
		for v in at.size():
			var w := 0.0
			for k in 4:
				if bones[v * 4 + k] in its:
					w += much[v * 4 + k]
			if w > 0.3:
				var d := at[v].distance_to(Geometry3D.get_closest_point_to_segment(at[v], elbow, end))
				if d > low * 0.28:
					var p := Vector3i((at[v] * fine).round())
					beside[p] = beside.get(p, false) or d > low * 0.55
			if w > 0.0:
				held[Vector3i((at[v] * fine).round())] = w
		if not true in beside.values():
			continue
		var near := {}  # who touches whom
		for t in range(0, corners.size(), 3):
			var p := [Vector3i((at[corners[t]] * fine).round()), Vector3i((at[corners[t + 1]] * fine).round()), Vector3i((at[corners[t + 2]] * fine).round())]
			if beside.has(p[0]) or beside.has(p[1]) or beside.has(p[2]):
				for k in 3:
					near.get_or_add(p[k], {})[p[(k + 1) % 3]] = true
					near.get_or_add(p[k], {})[p[(k + 2) % 3]] = true
		var share := {}  # what else holds each place
		for v in at.size():
			var p := Vector3i((at[v] * fine).round())
			if near.has(p) and not share.has(p):
				var s := {}
				var all := 0.0
				for k in 4:
					if much[v * 4 + k] > 0.0 and not bones[v * 4 + k] in its:
						s[bones[v * 4 + k]] = s.get(bones[v * 4 + k], 0.0) + much[v * 4 + k]
						all += much[v * 4 + k]
				if all > 0.1:
					for b: int in s:
						s[b] /= all
					share[p] = s
		var cloth := {}
		var seen := {}
		for from: Vector3i in beside:
			if not beside[from] or seen.has(from):
				continue
			var piece := {from: true}
			var edge := {}
			var todo := [from]
			while todo:
				for q: Vector3i in near.get(todo.pop_back(), {}):
					if not beside.has(q):
						edge[q] = true
					elif not piece.has(q):
						piece[q] = true
						todo.append(q)
			seen.merge(piece)
			var arm := edge.keys().filter(func(q: Vector3i) -> bool: return held.get(q, 0.0) > 0.5).size()
			var alone := piece.keys().filter(func(q: Vector3i) -> bool: return not share.has(q)).size()  # what the body holds too moves well already
			if edge and arm < edge.size() * 0.4 and alone > piece.size() * 0.25:
				cloth.merge(piece)
		if cloth.is_empty():
			continue
		changed = true
		# Where nothing else does: what holds its neighbours.
		var left := cloth.keys().filter(func(p: Vector3i) -> bool: return not share.has(p))
		while left:
			var now := {}
			for p: Vector3i in left:
				var s := {}
				var many := 0
				for q: Vector3i in near[p]:
					if share.has(q):
						many += 1
						for b: int in share[q]:
							s[b] = s.get(b, 0.0) + share[q][b]
				if many:
					for b: int in s:
						s[b] /= many
					now[p] = s
			if now.is_empty():
				break
			share.merge(now)
			left = left.filter(func(p: Vector3i) -> bool: return not share.has(p))
		for v in at.size():
			var p := Vector3i((at[v] * fine).round())
			if cloth.has(p):
				var s: Dictionary = share.get(p, {0: 1.0})
				var best := s.keys()
				best.sort_custom(func(x: int, y: int) -> bool: return s[x] > s[y])
				best.resize(mini(4, best.size()))
				var all := 0.0
				for b: int in best:
					all += s[b]
				for k in 4:
					bones[v * 4 + k] = best[k] if k < best.size() else 0
					much[v * 4 + k] = s[best[k]] / all if k < best.size() else 0.0
	if not changed:
		return m
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = much
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return one

## Where the soles are: the points a foot holds; and how far before it the belly goes.
static func _soles(m: ArrayMesh, got: Dictionary) -> void:
	var a := m.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var much: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var belly := ALL.find("Spine")
	for v in at.size():
		if bones[v * 4] == belly:
			got.front = maxf(got.front, at[v].z)
	for f: String in got.soles:
		var j := ALL.find(f)
		var pts := PackedVector3Array()
		for v in at.size():
			if bones[v * 4] == j and much[v * 4] > 0.8:
				pts.append(at[v])
		for i in range(0, pts.size(), maxi(1, pts.size() / 300)):
			got.soles[f].append(pts[i])

## A model with bones of its own: its points go where those hold them. When the bones are the ones our poses know (`known`), each point
## keeps its share of our joints, four at most: true. Else it stays as it is.
static func _unbend(m: MeshInstance3D, a: Array, known: Dictionary) -> bool:
	var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
	if m.skin == null or sk == null or a[Mesh.ARRAY_BONES] == null:
		return false
	var back := Transform3D()  # from the skeleton to the mesh
	var up: Node = m
	while up and up != sk:
		if up is Node3D:
			back = (up as Node3D).transform * back
		up = up.get_parent()
	back = back.affine_inverse()
	var to: Array[Transform3D] = []
	var ours := PackedInt32Array()
	var bent := false
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i) if m.skin.get_bind_name(i) == &"" else sk.find_bone(m.skin.get_bind_name(i))
		to.append(back * sk.get_bone_global_pose(b) * m.skin.get_bind_pose(i) if b >= 0 else Transform3D())
		bent = bent or not to[-1].is_equal_approx(Transform3D())
		ours.append(known[sk][b] if known.has(sk) and b >= 0 else 0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var much: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var many := bones.size() / at.size()
	for v in at.size() if bent else 0:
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
	if not known.has(sk):
		return false
	var b4 := PackedInt32Array()
	var w4 := PackedFloat32Array()
	b4.resize(at.size() * 4)
	w4.resize(at.size() * 4)
	for v in at.size():
		var sum := {}
		for k in many:
			var w := much[v * many + k]
			if w > 0.0 and bones[v * many + k] < ours.size():
				var j := ours[bones[v * many + k]]
				sum[j] = sum.get(j, 0.0) + w
		if sum.is_empty():
			sum[0] = 1.0
		var best := sum.keys()
		if best.size() > 1:
			best.sort_custom(func(x: int, y: int) -> bool: return sum[x] > sum[y])
		var all := 0.0
		for k in mini(4, best.size()):
			all += sum[best[k]]
		for k in mini(4, best.size()):
			b4[v * 4 + k] = best[k]
			w4[v * 4 + k] = sum[best[k]] / all
	a[Mesh.ARRAY_BONES] = b4
	a[Mesh.ARRAY_WEIGHTS] = w4
	return true

## One piece as the app paints it: plain colours go onto its points, so that everything without a picture is one material; what has pictures keeps them.
static func _surface(a: Array, mat_: Material, at: Transform3D, soft := false) -> Dictionary:
	var mat := mat_ as BaseMaterial3D
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var paint := mat.albedo_color if mat else Color("c9b8a0")
	var picture := mat.albedo_texture if mat else null
	var bumps := mat.normal_texture if mat and mat.normal_enabled else null
	var glass := mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and (paint.a < 0.98 or picture != null)
	var lit := mat != null and (mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or (mat.emission_enabled and mat.emission.get_luminance() * mat.emission_energy_multiplier > 0.2))  # what glows in a model of our prompt has 0.25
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
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX] + ([Mesh.ARRAY_TEX_UV] if picture or bumps else []) + ([Mesh.ARRAY_TANGENT] if bumps else []) + ([Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] if soft else []):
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
		if bone.is_valid() and not (p.get("soft", false) and bone.call("Head") != bone.call("")):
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
	if not h.still:  # a staff may be taller than who holds it, and doesn't make them so
		var top := 0.0
		for p: Dictionary in got.parts:
			if not HELD.has(p.to):
				top = maxf(top, (at * (p.mesh as ArrayMesh).get_aabb()).end.y)
		h.height = top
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
	var groups := {}
	for p: Dictionary in got.parts:
		groups.get_or_add(p.to if "_" in p.to or p.to.ends_with("Held") else "Body", []).append(p)
	var holds := {}
	for g: String in HELD:
		if groups.has(g) and not h.still:
			sk.set_bone_parent(sk.add_bone(g), sk.find_bone(HELD[g]))
			holds[g] = _thing(groups[g], at, j, HELD[g])
	sk.reset_bone_poses()
	var skin := sk.create_skin_from_rest_transforms()
	var bone := func(to: String) -> int:
		return sk.find_bone("Hips" if to == "" or h.still else "Head" if "_" in to else to)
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
		elif HELD.has(g):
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
		lib.add_animation(p, _animation(j, p, got, at, h.still, holds))
		h.pose_faces[p] = _poses.poses[p].face.duplicate()
		h.away[p] = HELD.keys().filter(func(n: String) -> bool: return p in EMPTY_HANDS and h._parts.has(n))
	return h

## One arm bends so that its hand lies on the belly, the palm on it, `deep` before the joint Spine.
static func _lay(side: String, spot: Vector2, deep: float, j: Dictionary, now: Dictionary, turned: Dictionary) -> void:
	var a := side + "UpperArm"
	var b := side + "LowerArm"
	var h := side + "Hand"
	var long: float = (j.Neck - j.Hips).length()
	var body: Quaternion = turned.Spine
	var up: float = (j[b] - j[a]).length()
	var low: float = (j[h] - j[b]).length()
	var way: Vector3 = now.Spine + body * Vector3(spot.x * long, spot.y * long, deep + 0.03 * long) - now[a]
	var far := clampf(way.length(), absf(up - low) * 1.02 + 0.001, (up + low) * 0.99)
	way = way.normalized()
	var out: Vector3 = body * Vector3(1.0 if side == "Left" else -1.0, -0.4, 0.0)
	out = (out - way * out.dot(way)).normalized()
	var along := (up * up - low * low + far * far) / (2.0 * far)
	var elbow: Vector3 = now[a] + way * along + out * sqrt(maxf(0.0, up * up - along * along))
	var hand: Vector3 = now[a] + way * far
	turned[a] = (Quaternion((now[b] - now[a]).normalized(), (elbow - now[a]).normalized()) * turned[a]).normalized()
	var fore := (hand - elbow).normalized()
	turned[b] = (Quaternion((now[h] - now[b]).normalized(), fore) * turned[b]).normalized()
	# The palm looks down with the arms out, inward with the arms hanging: on the belly it looks at it, and the forearm turns half the way with it.
	var from: Vector3 = (j[h] - j[b]).normalized()
	var palm := Vector3.DOWN if absf(from.y) < 0.9 else Vector3(-signf(from.x), 0, 0)
	palm = (palm - from * palm.dot(from)).normalized()
	var inward := body * Vector3.FORWARD
	var flat := (inward - fore * inward.dot(fore)).normalized()
	turned[b] = (Quaternion(fore, (turned[b] * palm).signed_angle_to(flat, fore) * 0.6) * turned[b]).normalized()
	var to := (fore - inward * fore.dot(inward)).normalized()
	turned[h] = (Basis(to, inward, to.cross(inward)) * Basis(from, palm, from.cross(palm)).inverse()).get_rotation_quaternion()
	now[b] = elbow
	now[h] = hand

static func _animation(j: Dictionary, pose: String, got: Dictionary, at: Transform3D, still: bool, holds: Dictionary) -> Animation:
	var p: Dictionary = _poses.poses[pose]
	var q := Marshalls.base64_to_raw(p.turns).to_float32_array()
	var rest := {}
	var turned := {}
	var step := Vector3.ZERO
	var hang := {}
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
		if got.rigged and is_finite(got.front):
			for side: String in ON_BELLY.get(pose, {}):
				_lay(side, ON_BELLY[pose][side], (at * Vector3(0, 0, got.front)).z - j.Spine.z, j, now, turned)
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
			for f: String in got.soles:
				for v: Vector3 in got.soles[f]:
					low = minf(low, (now[f] + turned[f] * (at * v - j[f])).y)
			if low < INF:
				step.y += p.low * long - low
		for g: String in holds:
			hang[g] = [Vector3.ZERO, Quaternion.IDENTITY] if pose in EMPTY_HANDS else _hold(holds[g], HELD[g], pose != "Leap", j, now, turned, step.y - now.Hips.y + j.Hips.y, got, at)
	return _keys(j, turned, step, hang)

## What a hand holds: from its lower end to its upper one, and how thick it is along the way.
static func _thing(parts: Array, at: Transform3D, j: Dictionary, hand: String) -> Dictionary:
	var pts := PackedVector3Array()
	for p: Dictionary in parts:
		var v: PackedVector3Array = p.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), maxi(1, v.size() / 300)):
			pts.append(at * v[i])
	var fore: Vector3 = (j[hand] - j[hand.replace("Hand", "LowerArm")]).normalized()
	var fist: Vector3 = j[hand] + fore * 0.05
	# The way it goes: from the fist to the middle of its far end.
	var way := Vector3.ZERO
	for p in pts:
		if (p - fist).length_squared() > way.length_squared():
			way = p - fist
	for i in 4:
		var most := 0.0
		for p in pts:
			most = maxf(most, (p - fist).dot(way.normalized()))
		var sum := Vector3.ZERO
		var n := 0
		for p in pts:
			if (p - fist).dot(way.normalized()) > most * 0.6:
				sum += p - fist
				n += 1
		if n == 0:
			break
		way = sum / n
	way = way.normalized()
	var from := INF
	var to := -INF
	for p in pts:
		from = minf(from, (p - fist).dot(way))
		to = maxf(to, (p - fist).dot(way))
	var wide := PackedFloat32Array()
	wide.resize(10)
	for p in pts:
		var t := (p - fist).dot(way)
		var i := clampi(int((t - from) / maxf(to - from, 0.0001) * 10), 0, 9)
		wide[i] = maxf(wide[i], (p - fist - way * t).length())
	var most_ := 0.0
	for w in wide:
		most_ = maxf(most_, w)
	var is_ := {fist = fist, way = way, from = from, to = to, wide = wide, pole = false, stiff = to - from < 2.2 * most_}  # stiff: a shield, a book: stays as it lies in the hand
	var slim := maxf(maxf(wide[3], wide[4]), maxf(wide[5], wide[6]))
	if to - from > POLE and slim < 0.06:
		is_.pole = true
		if maxf(wide[0], wide[1]) > maxf(wide[8], wide[9]) * 1.2:  # held the wrong way round: the thick end is the upper one
			wide.reverse()
			is_.merge({way = -way, from = -to, to = -from, wide = wide}, true)
	return is_

## How it is held in this pose: a staff upright, its foot on the floor and clear of the head; anything else as the hand has it, unless it hides the face
## or goes through the body or the floor: then the nearest way that doesn't. The hand turns along a little. Gives the place and the turn of its bone.
static func _hold(what: Dictionary, hand: String, ground: bool, j: Dictionary, now: Dictionary, turned: Dictionary, rise: float, got: Dictionary, at: Transform3D) -> Array:
	if what.stiff:
		return [Vector3.ZERO, Quaternion.IDENTITY]
	var side := 1.0 if hand == "LeftHand" else -1.0
	var is_: Vector3 = turned[hand] * (what.way as Vector3)
	var ways := []
	if what.pole:
		for out: int in [4, 8, 12, 16, 20, 25, 30, 38, 46, 54, 62]:
			for on: int in [0, 8, 16, 24, 40, 55, -12, -25, -40]:
				ways.append([Vector3(side * tan(deg_to_rad(out)), 1, tan(deg_to_rad(on))).normalized(), out + absi(on)])
	else:
		ways.append([is_, 0])
		for i in 90:
			var y := 1.0 - (2.0 * i + 1.0) / 90.0
			var d := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
			if d.angle_to(is_) < 1.7:
				ways.append([d, rad_to_deg(d.angle_to(is_))])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var body := PackedVector3Array()
	var face := PackedVector3Array()
	for p: Dictionary in got.parts:
		var to := "Head" if "_" in p.to else p.to as String
		if HELD.has(to) or to == "" or to == hand or to == hand.replace("Hand", "LowerArm"):
			continue
		if "_" in p.to and not p.to in ["eyes_open", "mouth_smile"]:
			continue
		var v: PackedVector3Array = p.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), maxi(1, v.size() / (14 if "_" in p.to else 60 if to == "Head" else 12))):
			(face if "_" in p.to else body).append(now[to] + turned[to] * (at * v[i] - j[to]))
	var eyes := [Vector3(-0.35, 0.12, 1).normalized(), Vector3(0, 0.12, 1).normalized(), Vector3(0.35, 0.12, 1).normalized()]  # from where a face is mostly seen
	var best := []
	var least := INF
	for w: Array in ways:
		var bad: float = w[1]
		if bad >= least:
			break
		var by := _grasp(what, hand, w[0], ground, j, now, turned, rise)
		var foot: Vector3 = by.spot + w[0] * (what.from - by.held)
		var beads := PackedVector3Array()
		for i in 10:
			beads.append(foot + w[0] * (what.to - what.from) * (i + 0.5) / 10)
			if beads[i].y + rise - what.wide[i] * 0.7 < 0:
				bad += 40
		for eye: Vector3 in eyes:
			for p in face:
				if bad >= least:
					break
				for i in 10:
					var d := beads[i] - p
					var near := d.dot(eye)
					if near > 0 and d.length_squared() - near * near < what.wide[i] * what.wide[i]:
						bad += 6
						break
		for i in 10:
			if bad >= least:
				break
			var r: float = (what.wide[i] + 0.012) * (what.wide[i] + 0.012)
			for p in body:
				if p.distance_squared_to(beads[i]) < r:
					bad += 6
		if bad < least:
			least = bad
			best = [w[0], by]
	if not what.pole and best[0] == is_:
		return [Vector3.ZERO, Quaternion.IDENTITY]
	var by: Dictionary = best[1]
	turned[hand] = by.hand
	var lies: Quaternion = by.lies
	var origin: Vector3 = by.spot + lies * (j[hand] - what.fist - what.way * by.held)
	return [by.hand.inverse() * (origin - now[hand]), (by.hand.inverse() * lies).normalized()]

## A hand takes a thing that is to go this way: {hand (its turn), spot (where the fist is), held (how far along the thing), lies (the thing's turn)}
static func _grasp(what: Dictionary, hand: String, way: Vector3, ground: bool, j: Dictionary, now: Dictionary, turned: Dictionary, rise: float) -> Dictionary:
	var is_: Quaternion = turned[hand]
	# The way a handle runs through the closed fist: across the palm, to the front while the arm hangs.
	var fore: Vector3 = (j[hand] - j[hand.replace("Hand", "LowerArm")]).normalized()
	var through: Vector3 = is_ * (Vector3.BACK - fore * fore.z).normalized()
	if through.dot(way) < 0:
		through = -through
	var turn := Quaternion(through, way)
	turn = Quaternion.IDENTITY.slerp(turn, minf(1, deg_to_rad(50) / maxf(through.angle_to(way), 0.001)))
	var now_ := (turn * is_).normalized()
	var spot: Vector3 = now[hand] + now_ * (what.fist - j[hand])
	var held := 0.0
	if what.pole and ground and way.y > 0.3:  # the foot on the floor, as long as the fist is on the middle part
		var long: float = what.to - what.from
		held = what.from + clampf((spot.y + rise) / way.y, long * 0.15, long * 0.8)
	return {hand = now_, spot = spot, held = held, lies = (Quaternion(now_ * what.way, way) * now_).normalized()}

static func _keys(j: Dictionary, turned: Dictionary, step: Vector3, hang := {}) -> Animation:
	var an := Animation.new()
	for g: String in hang:
		var t := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(t, NodePath("Skeleton:" + g))
		an.position_track_insert_key(t, 0.0, hang[g][0])
		t = an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(t, NodePath("Skeleton:" + g))
		an.rotation_track_insert_key(t, 0.0, hang[g][1])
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
