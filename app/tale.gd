class_name Tale
extends Control
## "Comic from a game night": pick a night, then its moments, from a list with the best ones ticked (List) or with a slider over
## the page (Slide). Reading is all it does with the night (nights.gd), and only from here. Nothing is kept until Save or Change it.

const FOLDER := "user://nights.dat"  ## the folder with the nights, chosen once
const ROLES := {  # what somebody does in a moment -> the poses for it, the best one first
	attack = ["Bite", "SwordUp", "Attack", "Aim", "Sling", "Cast", "Point", "Threaten", "Reach", "Paw"], shoot = ["Aim", "Sling", "Attack", "SwordUp", "Breath", "Threaten", "Reach", "Paw"],
	cast = ["Cast", "Howl", "Roar", "Point", "SwordUp", "Aim", "Breath", "Threaten", "Groan", "Paw"], hurt = ["Hurt", "LookAside"], down = ["Sleep", "Hurt", "Sit"],
	guard = ["Guard", "Threaten", "Stand", "Tilt"], threat = ["Threaten", "Roar", "Attack", "Reach", "Guard", "Point"], cheer = ["Cheer", "Howl", "Laugh", "Paw"],
	walk = ["Walk", "Shamble", "Jump", "Sit"], talk = ["Laugh", "Wave", "Stand", "Tilt"], oops = ["Shy", "Hurt", "LookAside"]}
const MONSTERS := ["Goblin", "Bandit", "Skeleton", "Zombie"]
const BEASTS := ["Owlbear", "Wolf", "Dire Wolf", "Winter Wolf", "Mimic", "Red Dragon Wyrmling", "Calico", "Ginger"]  ## nobody's stand-in, but for their own kind
const FOLK := ["Tinkerer", "Dragonborn"]  ## no one's stand-in while there are others: a robot and a dragon
const KINDS := {undead = ["Skeleton", "Zombie"], humanoid = ["Bandit", "Goblin"], fey = ["Goblin", "Bandit"], fiend = ["Zombie", "Goblin"],
	beast = ["Wolf", "Dire Wolf"], monstrosity = ["Owlbear", "Dire Wolf", "Winter Wolf"], dragon = ["Red Dragon Wyrmling"]}
const BODIES := 7  ## read and waiting, at most: each takes much of a phone's memory
const DRAFT := 900
const DRAFTS := 12  ## large ones at a time; every moment keeps a small one
## Two of one class, or a hero nothing is known of when all are taken: a hero in other colours, never a monster.
const LOOKS := [{hair = "2a2320", cloak = "8c2430", clothes = "5c2a2a", leather = "3e2a1e", skin = "a9714e"}, {hair = "e2c178", cloak = "2f7f7a", clothes = "2c5a5a", leather = "6a4a2c", skin = "f0c3a0"},
	{hair = "17161c", cloak = "6a3a8c", clothes = "43285c", leather = "4a3040", skin = "7a4a32"}, {hair = "d9d6d0", cloak = "c08a2c", clothes = "7a5520", leather = "54402c", skin = "e6b594"},
	{hair = "6e2f1a", cloak = "3f6fa8", clothes = "2f4668", leather = "4c3626", skin = "c98d6d"}, {hair = "4a3222", cloak = "5f7a2e", clothes = "46552a", leather = "38302a", skin = "8d5a3c"},
	{hair = "a8794a", cloak = "b5562a", clothes = "6e3a24", leather = "5a4632", skin = "dba482"}, {hair = "3a3a44", cloak = "7d8794", clothes = "4a525e", leather = "2e2a2c", skin = "5f3a28"}]

var desk: Control  ## main.gd
var step := ""  ## "nights", "cast", "list", "page", "slide"
var all := []  ## the night's moments (Nights.moments)
var ticked := {}  ## a moment's number -> true
var picks := []  ## the page: a moment's number for each frame, -1 for none
var kept := []  ## Slide: the frames that have their picture
var sheets := []  ## every page of the comic: {page, picks, kept}; view.page, picks and kept are those of the one in sight
var leaf := 0  ## which one that is
var everything := false  ## the list shows every moment, not only the best
var at := 0  ## Slide: the moment under the knob
var plays := {}  ## a name in the night -> who plays them: a hero's file name, "" for nobody
var wants := {}  ## who has no model of their own here -> the character that fits, also when it isn't here yet: by name, else a hero's class or the kind of monster
var places := {}  ## a map's number -> {place, light}: ask _place_of()
var _rooms := {}  ## a moment's number -> the room it happened in (room.gd), {} when the night doesn't tell
var working := false
var view := Comic.new()
var _night := {}
var _looks := {}  ## Nights.looks
var _before := "list"  ## where Back goes from "cast"
var _choosing := ""  ## for whom somebody is being picked on "cast"
var _gone := false
var _pressed := -1000
var _stage := Stage.new()
var _bodies: Array[Stage.Person] = []
var _smalls := {}  ## a moment's number -> its small picture
var _asked := []  ## moments to draw, the most wanted first
var _states := {}  ## a moment's number -> its panel, as main.gd's state()
var _drawing := false
var resting := true  ## between two pictures: somebody from the internet may come in (web.gd)
var _slider := Control.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _back: Button
var _go: Button
var _make: Button  ## under the list, always in sight
var _title := Label.new()
var _halves := HBoxContainer.new()
var _two := {}  ## "List" | "Slide"
var _said := Label.new()
var _none: Texture2D
var _cards := {}  ## a moment's number -> its buttons, waiting for the picture

func _init(desk_: Control) -> void:
	desk = desk_

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_none = ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8))
	_stage.size = Vector2(800, 800)
	_stage.visible = false
	add_child(_stage)
	var bg := ColorRect.new()
	bg.color = desk.BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_back = desk._button("Back", back)
	_go = desk._button("Save", save, true)
	_make = desk._button("Make my comic", func() -> void: make.call_deferred(), true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size", 19)
	_halves.add_theme_constant_override("separation", 6)
	for t: String in ["List", "Slide"]:
		var b: Button = desk._button(t, turn_to.bind(t))
		b.toggle_mode = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_two[t] = b
		_halves.add_child(b)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 10
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_slider.draw.connect(_draw_slider)
	_slider.gui_input.connect(_on_slider)
	_said.add_theme_stylebox_override("normal", desk._flat(desk.DARK, 20, 12))
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.mouse_filter = MOUSE_FILTER_IGNORE
	_said.visible = false
	for c: Control in [_back, _title, _go, _halves, view, _slider, _scroll, _make, _said]:
		add_child(c)
	view.page = Comic.fresh()
	view.picked.connect(func(_i: int) -> void: _chose())
	resized.connect(place)
	desk.web.moved.connect(_getting)
	desk.web.over.connect(_arrived)
	nights()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		key_back()

func _exit_tree() -> void:
	Comic.drafts.clear()
	_drop_extras()

## The stand-ins that no kept picture needs.
func _drop_extras() -> void:
	var here := Paint.kept_clones()
	for k: String in Paint.extra:
		if not here.has(k):
			for s: int in desk.STYLES:
				DirAccess.remove_absolute(desk.HEROES.path_join(desk._file(k, s) + ".png"))
				desk.pics.erase(desk._file(k, s))
	Paint.extra.clear()

## Android sends its Back twice: as a key and as a wish to go back.
func key_back() -> void:
	if Time.get_ticks_msec() - _pressed > 600:
		_pressed = Time.get_ticks_msec()
		back()

func back() -> void:
	if working:
		return
	match step:
		"cast": show_step(_before)
		"page": show_step("list")
		"list", "slide": nights()
		_: leave()

func leave() -> void:
	if working or _gone:
		return
	_gone = true
	visible = false
	while _drawing:  # a picture is being made with things of this page
		await get_tree().process_frame
	queue_free()

func tell(t: String, seconds := 3.5) -> void:
	_said.text = t
	_said.visible = t != ""
	place()
	if t != "" and seconds > 0:
		await get_tree().create_timer(seconds).timeout
		if _said.text == t:
			_said.visible = false

# ---- where things are

func place() -> void:
	var r: Rect2 = desk._safe()
	_back.position = r.position + Vector2(10, 8)
	_back.size = Vector2(86, 46)
	_go.position = Vector2(r.end.x - 96, r.position.y + 8)
	_go.size = Vector2(86, 46)
	var both := step in ["list", "page", "slide"]
	var paging := step in ["page", "slide"]
	_go.visible = paging
	_halves.visible = both
	_title.visible = not both
	view.visible = paging
	_slider.visible = step == "slide"
	_halves.position = r.position + Vector2(104, 8)
	_halves.size = Vector2(minf(r.size.x - 208, 260), 46)
	_halves.position.x = r.get_center().x - _halves.size.x / 2
	_title.position = r.position + Vector2(100, 8)
	_title.size = Vector2(r.size.x - 200, 46)
	var y := r.position.y + 62
	var whole := Rect2(r.position.x + 10, y, r.size.x - 20, r.end.y - y - 8)
	var tray := whole
	if paging and desk.upright:
		if step == "slide":
			_slider.position = whole.position
			_slider.size = Vector2(whole.size.x, 76)
			y += 82
		var h := minf(whole.size.x * Comic.HIGH, r.end.y - y - (150 if step == "slide" else 236))
		view.size = Vector2(h / Comic.HIGH, h)
		view.position = Vector2(whole.get_center().x - view.size.x / 2, y)
		tray = Rect2(whole.position.x, y + h + 8, whole.size.x, r.end.y - y - h - 16)
	elif paging:
		var w := minf(whole.size.y / Comic.HIGH, whole.size.x * 0.55)
		view.size = Vector2(w, w * Comic.HIGH)
		view.position = whole.position
		tray = Rect2(whole.position.x + w + 14, y, whole.size.x - w - 14, whole.size.y)
		if step == "slide":
			_slider.position = tray.position
			_slider.size = Vector2(tray.size.x, 76)
			tray = tray.grow_side(SIDE_TOP, -82)
	elif whole.size.x > 720:
		tray = Rect2(whole.get_center().x - 360, y, 720, whole.size.y)
	_make.visible = step == "list"
	if _make.visible:
		tray.size.y -= 62
		_make.position = Vector2(tray.position.x, tray.end.y + 8)
		_make.size = Vector2(tray.size.x, 54)
	_scroll.position = tray.position
	_scroll.size = tray.size
	var w := minf(whole.size.x - 20, 340)
	_said.custom_minimum_size.x = w
	_said.size = Vector2(w, 0)
	_said.position = Vector2(whole.get_center().x - w / 2, whole.end.y - _said.get_combined_minimum_size().y - 70)
	_slider.queue_redraw()

func show_step(s: String) -> void:
	var same := s == step
	step = s
	_choosing = ""
	_two.List.set_pressed_no_signal(s != "slide")
	_two.Slide.set_pressed_no_signal(s == "slide")
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_cards.clear()
	if not same:
		_scroll.scroll_vertical = 0
	match s:
		"nights": _title.text = "Game nights"
		"cast": _cast_page()
		"list": _list_page()
		"page": _page_page()
		"slide": _slide_page()
	place()

func turn_to(t: String) -> void:
	_two.List.set_pressed_no_signal(step != "slide")
	_two.Slide.set_pressed_no_signal(step == "slide")
	if working or step == ("slide" if t == "Slide" else "list"):
		return
	if t == "List":
		show_step("list")
		return
	if sheets.is_empty():
		_first_sheet()
		_lay("Action", [])
	_stow()
	for s: Dictionary in sheets:
		s.kept = s.picks.map(func(p: int) -> bool: return p >= 0)
	kept = sheets[leaf].kept
	view.chosen = maxi(0, kept.find(false))
	show_step("slide")
	if false in kept:  # else the page is full: a tap on a frame is what changes it
		_chose()

func _line(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17)
	_list.add_child(l)

func _small(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", desk.DIM)
	_list.add_child(l)

func _add(t: String, do: Callable, gold := false) -> Button:
	var b: Button = desk._button(t, func() -> void: do.call_deferred(), gold)
	b.custom_minimum_size.y = 50
	b.mouse_filter = MOUSE_FILTER_PASS
	b.clip_text = true
	_list.add_child(b)
	return b

# ---- the nights

## Looks in the folder now, because the player asked.
func nights() -> void:
	show_step("nights")
	var folder: String = Import.last(FOLDER).get("folder", "")
	if folder == "" and not OS.has_feature("mobile"):
		folder = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("Companion")
	var got: Variant = Nights.in_folder(folder) if folder != "" and (folder.begins_with("content://") or DirAccess.dir_exists_absolute(folder)) else null
	if got == null:
		_line("Where are your game nights?")
		_small("Character Companion saves each night as you play. Choose its folder once: Documents, then %s." % ("CharacterCompanion, then History" if OS.has_feature("mobile") else "Companion"))
		_add("Choose the folder", pick_folder, true)
		return
	if got.nights.is_empty():
		_line("No finished game nights there")
	else:
		_line("Pick a night")
	for n: Dictionary in got.nights.slice(0, 40):
		_add(n.day + ("" if n.table == "" else "  ·  " + n.table), open.bind(n))
	if got.playing > 0:
		_small("One night is still being played. It comes here when it's over." if got.playing == 1 else "%d nights are still being played. They come here when they're over." % got.playing)
	_add("Another folder", pick_folder)

func pick_folder() -> void:
	desk._ask_for("Choose the folder with your game nights", PackedStringArray(), DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, func(paths: PackedStringArray) -> void:
		Import.remember(paths[0], FOLDER)
		if not _gone:
			nights())

func open(n: Dictionary) -> void:
	_night = n
	tell("One moment...", 0)
	for i in 3:
		await get_tree().process_frame
	var events := Nights.read(n.path)
	all = Nights.moments(events)
	_looks = Nights.looks(events)
	tell("")
	if all.is_empty():
		tell("Nothing happened in that night that could be a picture.", 5)
		return
	ticked.clear()
	picks = []
	kept = []
	sheets.clear()
	leaf = 0
	everything = false
	_drop_extras()
	at = 0
	plays.clear()
	wants.clear()
	places.clear()
	_rooms.clear()
	_forget_drawings()
	for i: int in Nights.best(all, 5):
		ticked[i] = true
	_find_players()
	show_step("list")

# ---- who plays whom, and where

func _find_players() -> void:
	var here := {}  # "goblin" -> "Goblin"
	for k: String in desk._known():
		here[Nights.plain(desk._title(k) if Mine.has(k) else desk._body(k))] = desk._base(k)
	var clones := Paint.kept_clones()
	for c: String in clones:
		if desk._any_style(c) != "":
			here[Nights.plain(clones[c].name)] = c
	var heroes := here.values().filter(func(k: String) -> bool: return not k in MONSTERS + FOLK + BEASTS and not "~" in k and not k.begins_with("+"))  # somebody's own model plays only whoever has its name, or whom one picks
	var spare := heroes.filter(func(k: String) -> bool: return k in Nights.CLASSES) + heroes.filter(func(k: String) -> bool: return not k in Nights.CLASSES)
	if spare.is_empty():
		spare = here.values().filter(func(k: String) -> bool: return k in FOLK)
	var bodies := spare.duplicate()
	var far := {}  # who could be had, the same way
	for p: Dictionary in desk.web.people:
		if not desk.web._here(p.name):
			far[Nights.plain(p.name)] = p.name
	var folk := {}
	var before := {}  # a stand-in kept with an earlier comic: only until there is somebody of the class
	for m: Dictionary in all:
		for c: Dictionary in m.cast:
			if not folk.has(c.name) or c.art + c.type != "":
				folk[c.name] = c
	for turn: String in ["own", "class", "any"]:  # who has a model of their own first, then those there is one of their class for; then the stand-ins
		for n: String in folk:
			if plays.has(n):
				continue
			var c: Dictionary = folk[n]
			var me := Nights.plain(n)
			match turn:
				"own":
					var key := _named(n, c, here)
					if c.hero and _looks.has(me) and desk._body(key) != _looks[me] and _made_up(clones.get(key, {})):
						before[n] = key
					elif key != "":
						plays[n] = key
						spare.erase(key)
					elif _named(n, c, far) != "":
						wants[n] = _named(n, c, far)
				"class":
					if not c.hero or not _looks.has(me):
						continue
					var look: String = _looks[me]
					wants.get_or_add(n, look)
					if look in here.values():
						plays[n] = _stand_in(n, [look]) if look in plays.values() else look
						spare.erase(look)
					elif before.has(n):
						plays[n] = before[n]
				"any":
					if c.hero and spare.is_empty() and not bodies.is_empty():
						plays[n] = _stand_in(n, bodies)
						continue
					var from: Array = spare if c.hero and spare else KINDS.get(c.type.to_lower(), MONSTERS).filter(func(k: String) -> bool: return k in here.values())
					if from.is_empty() and not c.hero:
						var fits: String = KINDS.get(c.type.to_lower(), MONSTERS)[0]
						if fits in far.values():
							wants.get_or_add(n, fits)
						from = here.values().filter(func(k: String) -> bool: return k in MONSTERS)
					if from.is_empty():
						from = here.values()
					var used := func(k: String) -> int: return plays.values().count(k)
					plays[n] = from.reduce(func(a: String, b: String) -> String: return b if used.call(b) < used.call(a) else a)  # whoever is in it least
					if c.hero:
						spare.erase(plays[n])
	var in_order := {}  # also when somebody was cast again
	for n: String in folk:
		in_order[n] = plays[n]
	plays = in_order

## Whose name this is, among these ("goblin" -> "Goblin"), or "".
static func _named(n: String, c: Dictionary, these: Dictionary) -> String:
	var me := Nights.plain(n)
	var first := Nights.plain(n.get_slice(" ", 0))
	if these.has(me):
		return these[me]
	if c.hero:
		return these.get(first, "")
	var key := ""
	var long := 2
	var words: PackedStringArray = (n + " " + c.art).to_lower().replace("_", " ").replace("(", " ").replace(")", " ").split(" ")
	for h: String in these:
		if h.length() > long and (h in me or h in Nights.plain(c.art)) and (not h.capitalize() in Nights.CLASSES or h in words):  # a monkey is no monk
			key = these[h]
			long = h.length()  # a dire wolf is more than a wolf
	return key

## This page thought of these colours, not the player.
static func _made_up(clone: Dictionary) -> bool:
	return not clone.get("colors", {}).is_empty() and LOOKS.any(func(l: Dictionary) -> bool:
		return clone.colors.keys().all(func(part: String) -> bool: return Color(l.get(Paint.ROLES.get(part, ""), "00000000")) == clone.colors[part]))

## A hero in other colours, with this one's name. Kept as a clone only when a picture with them is kept.
func _stand_in(n: String, bodies: Array) -> String:
	var used := func(b: String) -> int: return plays.values().filter(func(k: String) -> bool: return desk._body(k) == b).size()
	var key := Paint.free_key(bodies.reduce(func(a: String, b: String) -> String: return b if used.call(b) < used.call(a) else a))
	var look: Dictionary = LOOKS[Paint.extra.size() % LOOKS.size()]
	if desk._body(key) in FOLK:
		look = Paint.PALETTES.values()[(Paint.extra.size() + 1) % Paint.PALETTES.size()]  # a dragon isn't pink
	Paint.extra[key] = {name = Nights.short(n), colors = {}, look = look}  # which parts there are, the file says (_body)
	return key

# ---- who fits better, but isn't on this device yet

func _missing() -> Array:
	return desk.web.people.filter(func(p: Dictionary) -> bool: return p.name in wants.values() and not desk.web._here(p.name))

## One button gets them; "Who and where" also says who they are for. Nothing comes by itself.
func _offer(whom: bool) -> void:
	var some := _missing()
	if some.is_empty():
		return
	var names := some.map(func(p: Dictionary) -> String: return p.name)
	var b := _add("", func() -> void:
		tell("")
		for n: String in names:
			desk.web.want(n, false)
		_getting(), whom)
	b.name = "Get"
	b.add_theme_color_override("font_disabled_color", desk.INK)  # how far it is, one wants to read
	_getting()
	if not whom:
		return
	var whose := wants.keys().filter(func(n: String) -> bool: return wants[n] in names).map(func(n: String) -> String: return Nights.short(n) if Nights.plain(wants[n]) in Nights.plain(n) else "%s (%s)" % [Nights.short(n), wants[n]])
	_small("There are models for " + (whose[0] if whose.size() == 1 else ", ".join(whose.slice(0, -1)) + " and " + whose[-1]))

func _getting() -> void:
	var b := _list.get_node_or_null("Get") as Button
	if b == null:
		return
	var some := _missing()
	var names := some.map(func(p: Dictionary) -> String: return p.name)
	var web: Web = desk.web
	b.disabled = names.any(func(n: String) -> bool: return n == web.now or n in web.queue)
	if b.disabled:
		b.text = "Getting %s: %d%%" % [web.now, web.part * 100] if web.now in names else "Waiting"
	else:
		b.text = "Get %s (%s)" % [" and ".join(names) if names.size() < 3 else "%d characters who fit" % names.size(), Web.mb(some.reduce(func(sum: float, p: Dictionary) -> float: return sum + p.size, 0.0))]

## Somebody is here now, or it went wrong. Whoever waited for them is played by them, unless the player chose somebody else.
func _arrived(who: String, wrong: String) -> void:
	while working:
		await get_tree().process_frame
	if _gone or all.is_empty() or step == "nights":
		return
	if wrong != "":
		tell(wrong, 7)
		_getting()
	elif who in wants.values():
		tell("%s is here." % who, 2.5)
		for n: String in wants:
			if wants[n] == who and desk._body(plays.get(n, "")) != who:
				plays.erase(n)
		_find_players()
		_forget_drawings()
		if _choosing != "":
			_choose_player(_choosing)
		else:
			show_step(step)

func _face(k: String) -> Texture2D:
	if k == "":
		return _none
	var t: Texture2D = desk._face_of(_key_of(k))
	return t if t else desk._face_of(_key_of(desk._body(k)))

## Where the moments of this one's map happen. Worked out when first asked for: a big map's picture takes a moment to read.
func _place_of(m: Dictionary) -> Dictionary:
	if not places.has(m.map.n):
		places[m.map.n] = _first_place(m)
	return places[m.map.n]

## The map itself when the night has its walls or its picture shows the open country; the player can take one of the app's places instead.
func _first_place(m: Dictionary) -> Dictionary:
	var made := _ready_made(m)
	if all.any(func(o: Dictionary) -> bool: return o.map.n == m.map.n and o.walls >= 0) or (not made.place in ["Tavern", "Dungeon", "Cave"] and _room(all.find(m)).has("wild")):
		return {place = Stage.ROOM, light = Stage.AS_MADE}
	return made

## One of the app's places, by the map's name.
static func _ready_made(m: Dictionary) -> Dictionary:
	var n: String = " %s " % m.map.name.to_lower()
	var p := "Hills"
	for w: Array in [["Village", ["village", "town", "farm", "snow"]], ["Archway", ["street", "city", "castle", "gate"]], ["Tavern", [" inn ", "tavern", "taproom"]],
			["Dungeon", ["dungeon", "crypt", "tomb", "ruin", "temple", "sewer", "keep", "prison", "catacomb"]], ["Cave", ["cave", " mine"]]]:
		if w[1].any(func(s: String) -> bool: return s in n):
			p = w[0]
	return {place = p, light = Stage.AS_MADE if p in ["Tavern", "Dungeon", "Cave"] else {day = "Daylight", dim = "Dim", dark = "Night time"}.get(m.light, Stage.AS_MADE)}

## Where moment i happened, from its night. When nobody's place is known, it is where the moment nearest to it on that map was.
func _room(i: int) -> Dictionary:
	if not _rooms.has(i):
		var m: Dictionary = all[i]
		var near := range(all.size()).filter(func(k: int) -> bool: return all[k].map.n == m.map.n and Nights.where(all[k]))
		near.sort_custom(func(a: int, b: int) -> bool: return absi(a - i) < absi(b - i))
		_rooms[i] = Nights.room(_night.path, m, Nights.where(all[near[0]]), _night.get("maps", {})) if near else {}
	return _rooms[i]

func _cast_page() -> void:
	all.map(_place_of)
	_title.text = "Who and where"
	_line("Who plays whom? Tap one to change it")
	var g := GridContainer.new()
	g.columns = maxi(3, int(minf(size.x, 720) / 112))
	for n: String in plays:
		g.add_child(_card(Nights.short(n), _face(plays[n]), false, _choose_player.bind(n)))
	_list.add_child(g)
	_offer(true)
	var maps := {}
	var first := {}  # a map's number -> its first moment with a room
	for k in all.size():
		var m: Dictionary = all[k]
		maps[m.map.n] = m.map.name if m.map.name != "" else "Where it happens"
		if not first.has(m.map.n) and _room(k):
			first[m.map.n] = k
	for i: int in maps:
		_line(maps[i])
		var row := GridContainer.new()
		row.columns = 4
		if first.has(i):
			row.add_child(_card(Stage.ROOM, ImageTexture.create_from_image(Room.picture(_room(first[i]))), places[i].place == Stage.ROOM, func() -> void:
				places[i] = {place = Stage.ROOM, light = Stage.AS_MADE}
				_forget_drawings()
				show_step("cast")))
		for p: String in Stage.PLACES.keys() + Mine.ours("place"):
			row.add_child(_card(Mine.title(p) if p.begins_with("+") else p, _stage.card_of(p), places[i].place == p, func() -> void:
				places[i].place = p
				_forget_drawings()
				show_step("cast")))
		_list.add_child(row)
		var o := OptionButton.new()
		o.custom_minimum_size.y = 46
		for l: String in [Stage.AS_MADE] + Stage.LIGHTS.keys():
			o.add_item("Light: " + l)
			if l == places[i].light:
				o.select(o.item_count - 1)
		o.item_selected.connect(func(k: int) -> void:
			places[i].light = ([Stage.AS_MADE] + Stage.LIGHTS.keys())[k]
			_forget_drawings())
		_list.add_child(o)
	_add("Done", back, true)

func _choose_player(n: String) -> void:
	_choosing = n
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_line("Who plays %s?" % n)
	var g := GridContainer.new()
	g.columns = maxi(3, int(minf(size.x, 720) / 112))
	var who: Array = desk._known().map(func(k: String) -> String: return desk._base(k)) + Paint.clones().keys().filter(func(k: String) -> bool: return desk._any_style(k) != "" and (not Paint.extra.has(k) or k in plays.values()))
	for k: String in who + [""]:
		g.add_child(_card(desk._title(k) if k != "" else "Leave out", _face(k), plays[n] == k, func() -> void:
			plays[n] = k
			wants.erase(n)
			_forget_drawings()
			show_step("cast")))
	_list.add_child(g)

func _key_of(k: String) -> String:
	return desk._any_style(k)

func _card(t: String, pic: Texture2D, on: bool, do: Callable) -> Button:
	var b: Button = desk._button(t, func() -> void: do.call_deferred())
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.icon = pic if pic else _none
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.clip_text = true
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(76, 104)
	b.add_theme_font_size_override("font_size", 13)
	b.mouse_filter = MOUSE_FILTER_PASS
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, desk._flat(desk.GOLD if "pressed" in s else desk.CARD, 12, 5))
	return b

# ---- the list

func _list_page() -> void:
	_line("%s: pick the moments" % _night.get("day", "The night"))
	_add("Who and where", func() -> void:
		_before = "list"
		show_step("cast"))
	_offer(false)
	var shown := range(all.size()) if everything else Nights.best(all, 24)
	var full := shown.all(func(i: int) -> bool: return ticked.has(i))
	_add("Untick everything" if full else "Tick everything", func() -> void:
		ticked.clear()
		if not full:
			for i: int in shown:
				ticked[i] = true
		show_step("list"))
	if all.size() > shown.size():
		_add("Show all %d moments" % all.size(), func() -> void:
			everything = true
			show_step("list"))
	for i: int in ticked:
		if not i in shown:
			shown.append(i)
	shown.sort()
	for i: int in shown:
		_list.add_child(_moment(i))
	_count()
	_ask_for_all(shown)

## Six fit on a page, but that is one plain grid: a longer comic has five at most, with more lively layouts.
static func _pages_for(n: int) -> int:
	return 1 if n <= 6 else ceili(n / 5.0)

func _count() -> void:
	var n := _pages_for(ticked.size())
	_make.text = "Make my comic" if n < 2 else "Make my comic: %d pages" % n

func _moment(i: int) -> Button:
	var m: Dictionary = all[i]
	var b: Button = desk._button("", func() -> void:
		if not ticked.erase(i):
			ticked[i] = true
		_count()
		for c: Button in _cards.values():
			c.queue_redraw())
	b.name = "Moment%d" % i
	b.mouse_filter = MOUSE_FILTER_PASS
	b.custom_minimum_size.y = 96
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, desk._flat(desk.CARD, 16, 6))
	var pic := TextureRect.new()
	pic.name = "Pic"
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.position = Vector2(8, 8)
	pic.size = Vector2(80, 80)
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var y := 8.0
	for w: Array in [[m.title, 16, desk.INK], [m.sub, 13, desk.DIM]]:
		var l := Label.new()
		l.text = w[0]
		l.add_theme_font_size_override("font_size", w[1])
		l.add_theme_color_override("font_color", w[2])
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		l.offset_left = 100
		l.offset_right = -12
		l.offset_top = y
		l.offset_bottom = y + 26
		l.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(l)
		y += 25
	b.draw.connect(func() -> void:
		var font := get_theme_default_font()
		b.draw_string(font, Vector2(100, 82), m.when, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, desk.DIM)
		_sign(b, m.sign, Vector2(maxf(158, 118 + font.get_string_size(m.when, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x), 77), 9)
		var c := Vector2(b.size.x - 26, 70)
		var on := ticked.has(i)
		b.draw_circle(c, 14, desk.GOLD if on else desk.BACK, true, -1, true)
		if on:
			b.draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(7, -5)]), desk.DARK, 3.0, true)
		else:
			b.draw_arc(c, 13, 0, TAU, 32, desk.DIM, 2.0, true))
	_cards[i] = b
	_show_on(i)
	return b

## The little sign of a moment: a heart, a 20, somebody down, somebody up again.
func _sign(on: CanvasItem, what: String, c: Vector2, r: float) -> void:
	match what:
		"heart":
			var red := Color("e8506e")
			var p := PackedVector2Array()
			for k in 32:
				var a := TAU * k / 32
				p.append(c + Vector2(pow(sin(a), 3) * 16, -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))) * r / 15)
			on.draw_colored_polygon(p, red)
		"crit":
			var p := PackedVector2Array()
			for k in 6:
				p.append(c + Vector2.from_angle(TAU * k / 6 + PI / 6) * r * 1.15)
			on.draw_colored_polygon(p, desk.GOLD)
			on.draw_string(get_theme_default_font(), c + Vector2(-r, r * 0.4), "20", HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.05), desk.DARK)
		"down", "up":
			var s := 1.0 if what == "down" else -1.0
			on.draw_circle(c, r, Color("8aa6cc") if what == "down" else Color("7cc98a"), true, -1, true)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.3 * s), c + Vector2(r * 0.5, -r * 0.3 * s), c + Vector2(0, r * 0.55 * s)]), desk.DARK)

# ---- the page

## A layout for so many pictures, another one than now if there is one.
func _lay(want: String, chosen: Array) -> void:
	var many := maxi(1, chosen.size())
	if want == "":
		var fits: Array = Comic.LAYOUTS.keys().filter(func(n: String) -> bool: return Comic.LAYOUTS[n].size() + 1 == many)
		want = fits[(fits.find(view.page.layout) + 1) % fits.size()]
	view.page.layout = want
	view.page.cuts = Comic.LAYOUTS[want].duplicate(true)
	picks = chosen.duplicate()
	while picks.size() < view.count():
		picks.append(-1)
	view.page.frames = []
	view.chosen = 0
	_fill()

func make() -> void:
	if ticked.is_empty():
		tell("Tick a moment first.")
		return
	var now := ticked.keys()
	now.sort()
	_stow()
	var was := []
	for s: Dictionary in sheets:
		was.append_array(s.picks)
	was.sort()
	if was != now:  # else the pages stay as the player left them
		_first_sheet()
		var many := _pages_for(now.size())
		var from := 0
		for k in many:  # evenly: seven are four and three, not six and one
			if k > 0:
				sheets.append({page = Comic.fresh(), picks = [], kept = []})
				_open_sheet(k)
			var some := now.slice(from, from + (now.size() - from + many - k - 1) / (many - k))
			from += some.size()
			var fits: Array = Comic.LAYOUTS.keys().filter(func(n: String) -> bool: return Comic.LAYOUTS[n].size() + 1 == some.size())
			var first := fits.find({1: "One", 2: "Two", 3: "Three", 4: "Manga", 5: "Action", 6: "Six"}[some.size()])
			_lay(fits[(first + k) % fits.size()], some)  # two pages after each other look different
		_stow()
	_open_sheet(0)
	show_step("page")

# ---- more than one page

func _first_sheet() -> void:
	sheets = [{page = Comic.fresh(), picks = [], kept = []}]
	leaf = 0
	view.page = sheets[0].page
	picks = []
	kept = []

## What is in sight goes back among the pages.
func _stow() -> void:
	if leaf < sheets.size():
		sheets[leaf].merge({page = view.page, picks = picks, kept = kept}, true)

func _open_sheet(k: int) -> void:
	_stow()
	leaf = k
	view.page = sheets[k].page
	picks = sheets[k].picks
	kept = sheets[k].kept
	view.chosen = 0
	_fill()

func turn_page(by: int) -> void:
	if working or leaf + by < 0 or leaf + by >= sheets.size():
		return
	_open_sheet(leaf + by)
	if step == "slide":
		view.chosen = maxi(0, kept.find(false))
		if false in kept:
			_chose()
			return
	show_step(step)

## Slide: the page is full, the night goes on.
func one_more() -> void:
	sheets.append({page = Comic.fresh(), picks = [], kept = []})
	at = mini(at + 1, all.size() - 1)
	_open_sheet(sheets.size() - 1)
	_lay("Action", [])
	kept = picks.map(func(_p: int) -> bool: return false)
	_chose()

func _which_page() -> void:
	if sheets.size() < 2:
		return
	var row := HBoxContainer.new()
	row.name = "Which"
	for by: int in [-1, 1]:
		var b: Button = desk._button("<" if by < 0 else ">", func() -> void: turn_page.call_deferred(by))
		b.custom_minimum_size = Vector2(64, 46)
		b.disabled = leaf + by < 0 or leaf + by >= sheets.size()
		b.modulate.a = 0.35 if b.disabled else 1.0
		b.mouse_filter = MOUSE_FILTER_PASS
		row.add_child(b)
	var l := Label.new()
	l.text = "Page %d of %d" % [leaf + 1, sheets.size()]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	row.move_child(l, 1)
	_list.add_child(row)

## The pictures into the frames; those that aren't drawn yet are asked for.
func _fill() -> void:
	for f in picks.size():
		Comic.frame(view.page, f).pic = "draft-%d" % picks[f] if picks[f] >= 0 and Comic.drafts.has("draft-%d" % picks[f]) else ""
	_ask_for_all(picks.filter(func(p: int) -> bool: return p >= 0))
	view.queue_redraw()

func _put(i: int) -> void:
	var f := Comic.frame(view.page, view.chosen)
	if picks[view.chosen] != i:
		f.move = Vector2.ZERO
		f.zoom = 1.0
	picks[view.chosen] = i
	_fill()
	_ask(i)

func _chose() -> void:
	if step == "slide":
		if picks[view.chosen] >= 0:
			at = picks[view.chosen]
			kept[view.chosen] = false  # it's this one's turn again
		else:
			_put(at)
	show_step(step)

func _page_page() -> void:
	_which_page()
	_line("Another moment for picture %d" % (view.chosen + 1))
	var s := ScrollContainer.new()
	s.name = "Others"
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 10
	s.custom_minimum_size.y = 108
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	s.add_child(row)
	_list.add_child(s)
	var others := Nights.best(all, 16)
	if picks[view.chosen] >= 0 and not picks[view.chosen] in others:
		others.append(picks[view.chosen])
		others.sort()
	for i: int in others:
		var b := _card(all[i].title, null, picks[view.chosen] == i, func() -> void:
			_put(i)
			var x := s.scroll_horizontal
			show_step("page")
			await get_tree().process_frame
			if _list.has_node("Others"):
				_list.get_node("Others").scroll_horizontal = x)
		b.custom_minimum_size.x = 96
		b.draw.connect(func() -> void: _sign(b, all[i].sign, Vector2(b.size.x - 15, 15), 9))
		row.add_child(b)
		_cards[i] = b
		_show_on(i)
	_ask_for_all(picks.filter(func(p: int) -> bool: return p >= 0) + others)
	_add("Change this picture", change)
	_add("Try another page", func() -> void:
		_lay("", picks)
		show_step("page"))
	_small("Save keeps %s under Your pages. There you add words, edges and more." % ("the page" if sheets.size() < 2 else "all %d pages" % sheets.size()))

# ---- the slider

func _slide_page() -> void:
	_which_page()
	var open_ := kept.count(false)
	var m: Dictionary = all[at]
	_line("%s   %s" % [m.when, m.title])
	if m.sub != "":
		_small(m.sub)
	if open_ > 0:
		_add("Use this picture", use, true)
		_small("Picture %d of %d. Slide to another moment, or tap a frame to change it." % [view.chosen + 1, picks.size()])
	else:
		_line("This page is full")
		_small("Tap Save, or tap a frame to change it.")
		if leaf == sheets.size() - 1:
			_add("One more page", one_more, true)
	_add("Who and where", func() -> void:
		_before = "slide"
		show_step("cast"))

func use() -> void:
	if picks[view.chosen] < 0:
		_put(at)
	kept[view.chosen] = true
	var next := -1
	for k in range(1, kept.size() + 1):
		var f := (view.chosen + k) % kept.size()
		if not kept[f]:
			next = f
			break
	if next >= 0:
		view.chosen = next
		at = mini(at + 1, all.size() - 1)
		_put(at)
	show_step("slide")

func slide_to(i: int) -> void:
	i = clampi(i, 0, all.size() - 1)
	if i == at or kept.count(false) == 0:
		return
	at = i
	_put(i)
	show_step("slide")

func _along(i: float) -> float:
	return 22.0 + (_slider.size.x - 44.0) * (i / maxf(1.0, all.size() - 1))

func _draw_slider() -> void:
	if all.is_empty():
		return
	var y := 46.0
	_slider.draw_line(Vector2(22, y), Vector2(_slider.size.x - 22, y), desk.CARD, 10, true)
	_slider.draw_line(Vector2(22, y), Vector2(_along(at), y), desk.GOLD, 10, true)
	var last := -100.0
	for i in all.size():
		var x := _along(i)
		if all[i].sign != "" and (x - last > 17 or all[i].sign == "heart"):
			_sign(_slider, all[i].sign, Vector2(x, 15), 8)
			last = x
	_slider.draw_circle(Vector2(_along(at), y), 15, desk.GOLD, true, -1, true)
	_slider.draw_circle(Vector2(_along(at), y), 10, desk.INK, true, -1, true)
	var font := get_theme_default_font()
	_slider.draw_string(font, Vector2(8, 75), all[0].time, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, desk.DIM)
	_slider.draw_string(font, Vector2(_slider.size.x - 88, 75), all.back().time, HORIZONTAL_ALIGNMENT_RIGHT, 80, 12, desk.DIM)

func _on_slider(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		slide_to(roundi((e.position.x - 22.0) / maxf(1.0, _slider.size.x - 44.0) * (all.size() - 1)))

# ---- drawing the moments, one after the other

func _forget_drawings() -> void:
	Comic.drafts.clear()
	_smalls.clear()
	_states.clear()
	_asked.clear()
	if not picks.is_empty():
		_fill()

## On the page a moment is large, anywhere else small is enough.
func _drawn(i: int) -> bool:
	return Comic.drafts.has("draft-%d" % i) if i in picks and step in ["page", "slide"] else _smalls.has(i)

func _ask(i: int) -> void:
	if Comic.drafts.has("draft-%d" % i):
		return
	_asked.erase(i)
	_asked.push_front(i)
	_draw_them()

func _ask_for_all(these: Array) -> void:
	_asked = these.filter(func(i: int) -> bool: return not _drawn(i))
	_draw_them()

func _show_on(i: int) -> void:
	if not _cards.has(i) or not is_instance_valid(_cards[i]) or not _smalls.has(i):
		return
	var b: Button = _cards[i]
	if b.has_node("Pic"):
		(b.get_node("Pic") as TextureRect).texture = _smalls[i]
	else:
		b.icon = _smalls[i]

func _draw_them() -> void:
	if _drawing:
		return
	_drawing = true
	while not _asked.is_empty() and not _gone and not working:
		resting = true
		while (desk._busy or desk.web.knocking) and not _gone and not working:  # somebody arrives, and has pictures made too: one at a time
			await get_tree().process_frame
		resting = false
		if _asked.is_empty() or _gone or working:
			break
		var i: int = _asked.pop_front()
		var s := panel_of(i)
		await _set_up(s)
		if _gone:
			break
		var a := _stage.for_page()
		var img := await _stage.wide_picture(DRAFT)
		if _states.get(i) != s:  # who or where was changed meanwhile
			if not _gone and _states.has(i) or i in picks or _cards.has(i):
				_asked.append(i)
			continue
		var little := img.get_region(Rect2i(DRAFT / 4, DRAFT / 4, DRAFT / 2, DRAFT / 2))
		little.resize(224, 224, Image.INTERPOLATE_LANCZOS)
		_smalls[i] = ImageTexture.create_from_image(little)
		if i in picks:
			Comic.drafts["draft-%d" % i] = {about = a, tex = ImageTexture.create_from_image(img), small = _smalls[i]}
			for k: String in Comic.drafts.keys():  # the oldest first
				if Comic.drafts.size() > DRAFTS and not int(k.trim_prefix("draft-")) in picks:
					Comic.drafts.erase(k)
		_show_on(i)
		for f in picks.size():
			if picks[f] == i and Comic.drafts.has("draft-%d" % i):
				Comic.frame(view.page, f).pic = "draft-%d" % i
		view.queue_redraw()
		await get_tree().process_frame
	_drawing = false
	resting = true

## A moment as a panel, the way main.gd keeps one, so that it can be opened and changed there.
func panel_of(i: int) -> Dictionary:
	if _states.has(i):
		return _states[i]
	var m: Dictionary = all[i]
	var cast: Array = m.cast.filter(func(c: Dictionary) -> bool: return _key_of(plays.get(c.name, "")) != "" if plays.get(c.name, "") != "" else false).slice(0, 4)
	var n := cast.size()
	var spots: Array = {0: [], 1: [Vector2(0, 0)], 2: [Vector2(-0.48, 0), Vector2(0.48, 0)], 3: [Vector2(-0.62, 0), Vector2(0.62, 0), Vector2(0, -0.35)],
		4: [Vector2(-0.35, 0.15), Vector2(0.4, 0.15), Vector2(-0.95, -0.4), Vector2(0.95, -0.4)]}[n]
	var w: Dictionary = _place_of(m).duplicate()
	var room := _room(i) if w.place == Stage.ROOM else {}
	if w.place == Stage.ROOM and room.is_empty():  # nothing is known of this one
		w.place = _ready_made(m).place
		w.light = _ready_made(m).light if w.light == Stage.AS_MADE else w.light
	var facing: bool = n > 1 and cast[0].does in ["attack", "shoot", "cast", "oops"]
	var left: bool = n > 1 and cast[1].col < cast[0].col
	if room and n > 1 and cast[0].at != null and cast[1].at != null:
		left = Room.across(room, cast[0].at, cast[1].at) < 0.0
	if facing and left and n == 2:  # on the map the other one stood to the left
		spots = [spots[1], spots[0]]
	elif facing and n > 2:  # the one who does it against all the others
		spots = [Vector2(-0.8, 0.1), Vector2(0.25, 0.1), Vector2(0.95, 0.0), Vector2(0.6, -0.55)].slice(0, n)
	var people := []
	for k in n:
		var c: Dictionary = cast[k]
		var key := _key_of(plays[c.name])
		var spot: Vector2 = spots[k]
		people.append({key = key, does = c.does, pose = "", mood = "", spot = spot, text = "", place = Vector2(clampf(0.5 + spot.x * 0.35, 0.24, 0.76), 0.13),
			turn = (48.0 if spot.x < (spots[1] if k == 0 else spots[0]).x else -48.0) if facing else -spot.x * 26.0})
	_states[i] = {street = w.place, light = w.light, view = {}, people = people}
	if room:
		_states[i].room = room
	return _states[i]

## The panel on this page's own stage. Bodies stay for the next moment; the one not needed longest goes first.
func _set_up(s: Dictionary) -> void:
	var now: Array[Stage.Person] = []
	var falls := []
	for w: Dictionary in s.people:
		var p: Stage.Person = null
		for o in _bodies:
			if o.key == w.key and not o in now:
				p = o
				break
		if p == null:
			p = await _body(w.key)
			if p == null:
				continue
		_bodies.erase(p)
		_bodies.append(p)
		now.append(p)
		if w.pose == "":
			var has := p.hero.poses()
			w.pose = has[0]
			for r: String in ROLES[w.does] + ["Stand"]:
				if r in has:
					w.pose = r
					break
			if w.pose == "Sleep":  # hurt, not napping
				falls.append(w)
				w.mood = "Sad" if desk._moods(p.hero).has("Sad") else ""
		if p.hero.small:
			w.spot.y = maxf(w.spot.y, 0.35)
	for o: Stage.Person in _bodies.duplicate():
		if _bodies.size() > BODIES and not o in now:
			_bodies.erase(o)
			o.hero.queue_free()
			o.balloon.queue_free()
	for o in _bodies:
		o.hero.visible = o in now
		o.balloon.visible = o in now
	_stage.people = now
	_stage.go_as(s)
	if _stage.lit != s.light:
		_stage.relight(s.light)
	var lying := []
	for w: Dictionary in s.people:
		for p in now:
			if p.key == w.key and not p.has_meta("set"):
				p.set_meta("set", true)
				p.pose = w.pose
				_stage.stand(p, w.spot, w.turn)
				desk.wear(p.hero, w.pose, w.mood)
				if w in falls:
					lying.append([p, w])
				break
	for p in now:
		p.remove_meta("set")
	for l: Array in lying:  # who is down lies on the floor, once all the others stand
		_stage.lie(l[0])
		l[1].spot = l[0].spot
		l[1].turn = l[0].turn
	if s.view.is_empty():
		_stage.look(Stage.front())
		_stage.everyone()
		if now.size() == 1 and now[0].pose == "Sleep":  # nobody stands: down to them
			_stage.look({side = 6.0, up = 12.0, far = 2.9, at = Vector3(_stage.view.at.x, 0.4, now[0].spot.y)})
		s.view = _stage.view.duplicate()
	else:
		_stage.look(s.view)

func _body(key: String) -> Stage.Person:
	await get_tree().process_frame
	var h: Hero = desk._read(key)
	if h == null:
		return null
	h.hero_name = desk._title(key) if "~" in key else h.hero_name
	var twin: Stage.Person = null
	for o in _bodies:
		if o.key == key:
			twin = o
	if twin:
		h.share(twin.hero)
		h.light = twin.hero.light
	else:
		h.soften()
		if "~" in key:
			var x: Dictionary = Paint.extra.get(desk._base(key), {})
			if x and x.colors.is_empty():
				for part: String in Paint.names(h.parts):
					if x.look.has(Paint.ROLES.get(part, "")):
						x.colors[part] = Color(x.look[Paint.ROLES[part]])
			await Paint.wear(h, Paint.clones()[desk._base(key)].colors, self, 1024 if x else 0)
			if x and desk._face_of(key) == null:
				await desk._small_pictures(h, key, true)
		if Saver.on:
			h.lighten()
	var p := Stage.Person.new()
	p.key = key
	p.hero = h
	_stage.bring(p)
	return p

# ---- keeping it

func change() -> void:
	if picks[view.chosen] < 0:
		return
	var f := view.chosen
	if await _keep():
		desk.pages.view.chosen = f
		desk.pages.change()

func save() -> void:
	_stow()
	if sheets.all(func(s: Dictionary) -> bool: return s.picks.all(func(p: int) -> bool: return p < 0)):
		tell("There is no picture on the page yet.")
	elif await _keep():
		desk.show_tab("Pages")
		desk.tell("Your comic %s here. Tap a frame to change its scene or its words." % ("page is" if sheets.size() < 2 else "pages are all"), 6)

## The pictures large, among the kept panels, and the pages among the pages. Then this one shuts, with the page that was in sight open.
func _keep() -> bool:
	if working:
		return false
	working = true
	while _drawing or desk._busy:
		await get_tree().process_frame
	_stow()
	var old: Dictionary = desk.pages.view.page
	var empty: bool = old.has("id") and old.frames.all(func(f: Dictionary) -> bool: return f.pic == "")
	var made := {}
	var written := []
	var opens := ""
	var ok := true
	var todo := sheets.filter(func(s: Dictionary) -> bool: return s.picks.any(func(p: int) -> bool: return p >= 0) and (sheets.size() == 1 or step != "slide" or true in s.kept))  # one more page, and nothing used on it
	if todo.is_empty():
		todo = [sheets[leaf]]
	var all_ := {}
	for s: Dictionary in todo:
		for p: int in s.picks:
			if p >= 0:
				all_[p] = true
	for s: Dictionary in todo:
		var page := Comic.fresh()
		while page.id in written:
			await get_tree().process_frame
			page.id = Comic.stamp()
		if empty and written.is_empty():
			page.id = old.id  # an empty page takes it
		page.rtl = old.get("rtl", false)
		page.paper = old.get("paper", "White")
		page.layout = s.page.layout
		page.cuts = s.page.cuts.duplicate(true)
		for f: int in s.picks.size():
			var i: int = s.picks[f]
			if i < 0 or not ok:
				continue
			if not made.has(i):
				tell("Drawing picture %d of %d" % [made.size() + 1, all_.size()], 0)
				made[i] = await _large(i)
				ok = made[i] != ""
			var to := Comic.frame(page, f)
			var from := Comic.frame(s.page, f)
			to.pic = made[i]
			to.move = from.move
			to.zoom = from.zoom
		ok = ok and Comic.keep_page(page)
		written.append(page.id)
		if s == sheets[leaf] or opens == "":
			opens = page.id
			if page.id == old.get("id"):
				desk.pages.view.page = page  # else the empty one would be written over it
		if not ok:
			break
	working = false
	if not ok:
		for id: String in made.values():
			if id != "":
				Comic.throw_panel(id)
		for id: String in written:
			DirAccess.remove_absolute(Comic.PAGES.path_join(id + ".dat"))
		if empty:
			desk.pages.view.page = old
		_fill()
		tell("It couldn't be kept. Is there room left?", 6)
		return false
	desk.pages.go(opens)
	leave()
	return true

## One moment, kept as a panel, and whoever stands in for somebody there as a clone. Its id, "" when there is no room.
func _large(i: int) -> String:
	var s := panel_of(i)
	await _set_up(s)
	var a := _stage.for_page()
	a.state = s.duplicate(true)
	for w: Dictionary in a.state.people:
		w.erase("does")
		var k: String = desk._base(w.key)
		if Paint.extra.has(k) and not Paint.kept_clones().has(k) and Paint.keep_clone(desk._body(k), k, Paint.extra[k].name, Paint.extra[k].colors) == "":
			return ""
	var img := await _stage.picture()
	return Comic.keep_panel(await _stage.wide_picture(), img, a)
