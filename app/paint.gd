class_name Paint
extends RefCounted
## Other colours for a hero, without another file: every hero is painted from a few plain colours, and the file says which of them make
## up which part ("parts": {"Hair": ["b9bdc6", ...], ...}, the main one first). A part gets a new main colour; its other shades follow.

## Ready-made colours, by what a part is made of; ROLES says which of these a hero's own parts take. A part that isn't here stays as made,
## and one with a colour of its own is written with its name (Claws).
const PALETTES := {
	"Evil": {skin = "b9a3ad", hair = "26222e", armor = "3a3440", cloak = "7a1220", clothes = "5a0e1a", shirt = "3a2a34", leather = "2c2226", metal = "9a9aa6", glow = "ff3a2a", eyes = "ff3020", bones = "5a4a56", fur = "2c2732", white = "6a5f70", dark = "1c1822", orange = "7a1220"},
	"Frost": {skin = "a9c4dc", hair = "eaf6ff", armor = "8fb4d6", cloak = "3f7fb5", clothes = "5f8fba", shirt = "c4dcee", leather = "4a5a70", metal = "dfeaf5", glow = "9af0ff", eyes = "6fe0ff", bones = "bfe0f2", fur = "8fb8dc", white = "f2faff", dark = "4a6f96", orange = "9fd0ee"},
	"Swamp": {skin = "7fa04a", hair = "2f3a22", armor = "6f5a3e", cloak = "5a3a20", clothes = "6a4a2a", shirt = "7a7448", leather = "3e3a22", metal = "b98a3c", glow = "b8ff4a", eyes = "f0d020", bones = "a3ab6c", fur = "7fa04a", white = "d8dcae", dark = "3a4a26", orange = "a0b040"},
	"Ember": {skin = "9a5a3c", hair = "d8491c", armor = "4a3a38", cloak = "b5461a", clothes = "8a3416", shirt = "e0a050", leather = "3a2420", metal = "f0b040", glow = "ff9020", eyes = "ffb020", bones = "4a3430", fur = "d8491c", white = "ffd9a0", dark = "3a2420", orange = "ff9a30"},
	"Royal": {skin = "e0ab88", hair = "d9b25a", armor = "d8d4e2", cloak = "5a2a86", clothes = "4a2478", shirt = "efe6f6", leather = "5a3a24", metal = "f0c75a", glow = "c070ff", eyes = "a45ae0", bones = "f0cf6a", fur = "d9b25a", white = "fff6e6", dark = "5a2a86", orange = "d9b25a"},
	"Stone": {skin = "9a9790", hair = "b5b2aa", armor = "807d77", cloak = "6c6963", clothes = "6c6963", shirt = "8d8a83", leather = "55524d", metal = "a09d95", glow = "d8d5cc", eyes = "d0cdc4", bones = "a8a59d", fur = "9a9790", white = "c2bfb8", dark = "5c5954", orange = "85827b"},
	"Polar": {hair = "eef1f4", armor = "dfe5eb", cloak = "7f97ad", clothes = "a9bccb", shirt = "f4f1ea", leather = "8d7c6c", glow = "bfeaff", bones = "f0ede4", fur = "eceff2", white = "fbfaf6", orange = "d8ccba", dark = "a9b1ba", Claws = "2a2d33", Scales = "e4ebf0"},  # skin, eyes and steel stay
}
const ROLES := {Skin = "skin", Hair = "hair", Armor = "armor", Cloak = "cloak", Hood = "cloak", Cloth = "cloak", Clothes = "clothes", Vest = "clothes", Book = "clothes", Scabbard = "clothes", Shirt = "shirt",
	Leather = "leather", Boots = "leather", Pants = "leather", Ears = "clothes", Metal = "metal", Gold = "metal", Glow = "glow", Eyes = "eyes", Bones = "bones", Horns = "bones", Antlers = "bones", Leaves = "cloak", Headband = "cloak", Panel = "dark", Trim = "metal", Joints = "dark", Belly = "shirt", Fins = "orange", Bolt = "glow", Fur = "fur", White = "white", Dark = "dark", Orange = "orange", Muzzle = "orange", Feathers = "fur", Face = "orange", Beak = "metal", Claws = "dark", Scar = "glow", Wood = "leather", Flesh = "skin", Scales = "skin", Jelly = "glow"}
const CLONES := "user://clones.dat"

## The parts of a hero one can paint; "_" holds colours that always stay (a cat's nose).
static func names(parts: Dictionary) -> Array:
	return parts.keys().filter(func(n: String) -> bool: return not n.begins_with("_"))

static func palette(name_: String, parts: Dictionary) -> Dictionary:
	var to := {}
	for n: String in names(parts):
		var all: Dictionary = PALETTES.get(name_, {})
		var c: String = all.get(n, all.get(ROLES.get(n, ""), ""))
		if c != "":
			to[n] = Color(c)
	return to

# ---- clones: another name and other colours for a kept hero, a few words each. Their key is the hero's with a number: "Goblin~2", "Goblin~2@1"

static var extra := {}  ## clones that aren't kept (yet): the stand-ins of a game night (tale.gd)

static func clones() -> Dictionary:  ## "Goblin~2" -> {name, colors: {part: Color}}
	return kept_clones().merged(extra)

static func kept_clones() -> Dictionary:
	var f := FileAccess.open(CLONES, FileAccess.READ)
	var v: Variant = f.get_var() if f else null
	return v if v is Dictionary else {}

static func clones_of(body: String) -> Array:
	return clones().keys().filter(func(k: String) -> bool: return k.get_slice("~", 0) == body)

## Keeps it and gives its key; "" when there is no room to write. An empty `key` makes a new one.
static func keep_clone(body: String, key: String, name_: String, colors: Dictionary) -> String:
	var all := kept_clones()
	if key == "":
		key = free_key(body)
	all[key] = {name = name_, colors = colors}
	return key if _write(all) else ""

static func free_key(body: String) -> String:
	var n := 2
	for k: String in clones():
		n = maxi(n, int(k.get_slice("~", 1)) + 1)  # a number is never used again while a later one is there
	return "%s~%d" % [body, n]

static func drop_clone(key: String) -> void:
	var all := kept_clones()
	all.erase(key)
	_write(all)

static func _write(all: Dictionary) -> bool:
	var f := FileAccess.open(CLONES + ".part", FileAccess.WRITE)
	if f == null or not f.store_var(all):
		return false
	f.close()
	return DirAccess.rename_absolute(CLONES + ".part", CLONES) == OK

const PAINT := "shader_type canvas_item;
uniform int n;
uniform vec3 was[48];
uniform vec3 now[48];
vec3 lab(vec3 c) {
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	vec3 m = pow(vec3(dot(c, vec3(0.4122214708, 0.5363325363, 0.0514459929)), dot(c, vec3(0.2119034982, 0.6806995451, 0.1073969566)), dot(c, vec3(0.0883024619, 0.2817188376, 0.6299787005))), vec3(1.0 / 3.0));
	return vec3(dot(m, vec3(0.2104542553, 0.7936177850, -0.0040720468)), dot(m, vec3(1.9779984951, -2.4285922050, 0.4505937099)), dot(m, vec3(0.0259040371, 0.7827717662, -0.8086757660)));
}
vec3 rgb(vec3 l) {
	vec3 m = vec3(l.x + 0.3963377774 * l.y + 0.2158037573 * l.z, l.x - 0.1055613458 * l.y - 0.0638541728 * l.z, l.x - 0.0894841775 * l.y - 1.2914855480 * l.z);
	m = m * m * m;
	vec3 c = clamp(vec3(dot(m, vec3(4.0767416621, -3.3077115913, 0.2309699292)), dot(m, vec3(-1.2684380046, 2.6097574011, -0.3413193965)), dot(m, vec3(-0.0041960863, -0.7034186147, 1.7076147010))), 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
void fragment() {
	vec3 p = lab(texture(TEXTURE, UV).rgb);
	int best = 0;
	float d = 9.0;
	for (int i = 0; i < n; i++) {
		vec3 e = (p - was[i]) * vec3(1.0, 1.6, 1.6);  // a shade darker is still the same clay, another hue is not
		if (dot(e, e) < d) { d = dot(e, e); best = i; }
	}
	COLOR = vec4(now[best] == was[best] ? texture(TEXTURE, UV).rgb : rgb(now[best] + (p - was[best]) * vec3(1.0, 0.6, 0.6)), 1.0);
}"

## Which colour becomes which, both in OKLab: [was, now]. `all`: every colour the file is painted with; `to`: part -> Color.
static func pairs(parts: Dictionary, to: Dictionary) -> Array:
	var was := PackedVector3Array()
	var now := PackedVector3Array()
	for part: String in parts:
		var main := lab(Color(parts[part][0]))
		for hex: String in parts[part]:
			var w := lab(Color(hex))
			was.append(w)
			if to.has(part):
				var t := lab(to[part])
				var light := clampf(t.x + (w.x - main.x) * (0.75 if w.x < main.x else 0.5), 0.05, 1.0)  # a darker or lighter strand stays one, but not as far off
				var l := light / maxf(t.x, 0.01)
				w = Vector3(light, t.y * minf(l, 1.0 / maxf(l, 0.01)), t.z * minf(l, 1.0 / maxf(l, 0.01)))
			now.append(w)
	var light := PackedVector3Array()
	for w in was:
		var c := rgb(w).srgb_to_linear()
		light.append(Vector3(c.r, c.g, c.b))
	return [was, now, light]

static func lab(c: Color) -> Vector3:
	c = c.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)

static func rgb(v: Vector3) -> Color:
	var l := pow(v.x + 0.3963377774 * v.y + 0.2158037573 * v.z, 3)
	var m := pow(v.x - 0.1055613458 * v.y - 0.0638541728 * v.z, 3)
	var s := pow(v.x - 0.0894841775 * v.y - 1.2914855480 * v.z, 3)
	return Color(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s).clamp().linear_to_srgb()

## The picture in its new colours, drawn once by the graphics chip (`by`: any node on the screen's tree).
static func paint(tex: Texture2D, p: Array, by: Node, side := 0) -> Texture2D:
	var big := Vector2i(tex.get_size()) if side == 0 else Vector2i(side, side)
	var v := SubViewport.new()
	v.size = big
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = big
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = PAINT
	m.set_shader_parameter("n", p[0].size())
	m.set_shader_parameter("was", p[0])
	m.set_shader_parameter("now", p[1])
	r.material = m
	v.add_child(r)
	by.add_child(v)
	var saving := OS.low_processor_usage_mode
	OS.low_processor_usage_mode = false  # else no frame is drawn while nothing on the page changes
	await RenderingServer.frame_post_draw
	OS.low_processor_usage_mode = saving
	var img := v.get_texture().get_image()
	v.queue_free()
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## A colour painted on the mesh itself, with its shade mixed in (the cats): the part with the same hue at whatever brightness.
static func shaded(c: Color, p: Array) -> Color:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r, l.g, l.b)
	var best := -1
	var d := 9.0
	var k := 1.0
	for i: int in p[0].size():
		var w: Vector3 = p[2][i]
		var light := clampf(v.dot(w) / w.dot(w), 0.12, 1.5)
		var e := (v - w * light).length() / maxf(v.length(), 0.004) + absf(log(light)) * 0.10
		if e < d:
			d = e; best = i; k = light
	if best < 0 or p[0][best] == p[1][best]:
		return c
	var t := rgb(p[1][best]).srgb_to_linear()
	return Color(t.r * k, t.g * k, t.b * k).clamp().linear_to_srgb()

static func one(c: Color, p: Array) -> Color:
	var l := lab(c)
	var best := -1
	var d := 0.0016  # only a colour that is really one of them
	for i: int in p[0].size():
		var e: float = l.distance_squared_to(p[0][i])
		if e < d:
			d = e; best = i
	return c if best < 0 or p[0][best] == p[1][best] else rgb(p[1][best] + (l - p[0][best]))

## A model of our prompt has its colours on its points, darker in the creases: each part's hue at whatever brightness. What is alike is told apart by where it is:
## the eyes have only Eyes and "_eyes", the brows Hair, the mouth stays; what shines is Glow; Hair is on the head only, and gold there only when it isn't hair;
## what a hand holds has no hair or skin, and "_held" is of it alone.
static func _guest(a: Array, mesh: String, lit: bool, h: Hero, to: Dictionary) -> Array:
	var of := func(which: Callable) -> Array:
		var some := {}
		for n: String in h.parts:
			if which.call(n):
				some[n] = h.parts[n]
		return pairs(some, to)
	var head: Array
	var rest: Array
	var kind := mesh.get_slice("_", 0)
	if kind == "mouth":
		return a
	elif kind == "eyes":
		rest = of.call(func(n: String) -> bool: return n in ["Eyes", "_eyes"])
	elif kind == "brow":
		rest = of.call(func(n: String) -> bool: return n == "Hair")
	elif lit:
		rest = of.call(func(n: String) -> bool: return n == "Glow")
	else:
		var body := func(n: String) -> bool: return not n in ["Eyes", "_eyes", "Glow", "Hair"] and (n != "_held" or mesh.ends_with("Held")) and (n != "Skin" or not mesh.ends_with("Held"))
		rest = of.call(body)
		if not mesh.ends_with("Held"):
			head = of.call(func(n: String) -> bool: return n == "Hair" or body.call(n) and not (n == "Gold" and _alike(h.parts)))
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
	var top := h.skeleton.find_bone("Head")
	var seen := [{}, {}]
	for k in c.size():
		var up := 1 if head and not bones.is_empty() and bones[k * 4] == top else 0
		if not seen[up].has(c[k]):
			seen[up][c[k]] = shaded(c[k], head if up else rest)
		c[k] = seen[up][c[k]]
	a[Mesh.ARRAY_COLOR] = c
	return a

## Hair as yellow as the gold.
static func _alike(parts: Dictionary) -> bool:
	return parts.has("Hair") and parts.has("Gold") and absf(Color(parts.Hair[0]).h - Color(parts.Gold[0]).h) < 0.06 and Color(parts.Hair[0]).s > 0.3

## Paints the hero in the colours `to` (part -> Color); {} is as made. `side`: how fine the picture is, 0 for as fine as it was.
## With `again` the hero remembers how it was made, so it can be painted another time.
static func wear(h: Hero, to: Dictionary, by: Node, side := 0, again := false) -> void:
	var p := pairs(h.parts, to) if not h.guest else []
	var plain: Dictionary = h.plain
	var done := {}
	for m: MeshInstance3D in h.skeleton.find_children("*", "MeshInstance3D", true, false):
		var old: ArrayMesh = plain.get(m, m.mesh)
		if again:
			plain[m] = old
		if to.is_empty():
			m.mesh = old
			continue
		var cat := h.painted and (m.name == "Body" or String(m.name).begins_with("Jelly"))
		var made: ArrayMesh = null
		var mats := []
		var arrays := []
		for i in old.get_surface_count():
			var mat: BaseMaterial3D = old.surface_get_material(i)
			var a := []
			if h.guest:
				a = _guest(old.surface_get_arrays(i), String(m.name), mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, h, to)
			elif mat.albedo_texture:
				if not done.has(mat):
					var n: BaseMaterial3D = mat.duplicate()
					n.albedo_texture = await paint(mat.albedo_texture, p, by, side)
					if not is_instance_valid(m):
						return  # the hero left while this was drawn
					done[mat] = n
				mat = done[mat]
			else:
				a = old.surface_get_arrays(i)
				if a[Mesh.ARRAY_COLOR] != null:
					var raw := mat.resource_name != "face"  # these are still in linear light (hero.gd, _true_colours)
					var seen := {}
					var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
					for k in c.size():
						if not seen.has(c[k]):
							var o := shaded(c[k], p) if cat else one(c[k].linear_to_srgb() if raw else c[k], p)
							o.a = c[k].a  # clear jelly stays clear
							seen[c[k]] = o.srgb_to_linear() if raw else o
						c[k] = seen[c[k]]
					a[Mesh.ARRAY_COLOR] = c
				var shine: String = {glow = "Glow", eyes = "Eyes"}.get(mat.resource_name, "")  # what shines by itself has that colour on the material too
				if mat.emission_enabled and to.has(shine):
					mat = mat.duplicate()
					mat.emission = to[shine]
			mats.append(mat)
			arrays.append(a)
		if arrays.all(func(a: Array) -> bool: return a.is_empty()):  # only pictures: the shapes needn't be touched
			made = old.duplicate()
		else:
			made = ArrayMesh.new()
			for i in mats.size():
				made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays[i] if not arrays[i].is_empty() else old.surface_get_arrays(i))
		for i in mats.size():
			made.surface_set_material(i, mats[i])
		m.mesh = made
