class_name Nights
extends RefCounted
## Reads a game night that Character Companion saved (one event a line, JSON) and finds the moments worth a picture. It only
## reads, and only when the player asks. The format is DnDAbove's: app/core/play_history.gd there. The players' own pictures
## in the file ("face") are skipped.

const STILL := 3600.0  ## a night without an end that was written to this lately is still being played
const MANY := 60  ## moments on the slider, at most
const PARTY := 4  ## people in a picture of everybody

## The nights in a folder, newest first, and how many are still being played: {nights = [{path, table, day, at, maps}], playing}.
static func in_folder(folder: String) -> Variant:
	var inside: Variant = Import._inside(folder)
	if inside == null:
		return null
	var out := {nights = [], playing = 0}
	var open := []
	for f: Dictionary in inside:
		if f.folder or not str(f.name).ends_with(".jsonl"):
			continue
		var a := about(f.path)
		if a.is_empty():
			continue
		var stamp := float(f.stamp)
		if stamp > 1e11:
			stamp /= 1000.0  # Android counts in milliseconds
		a.path = f.path
		a.maps = {}  # its maps' pictures lie beside it; on Android only the list knows their address
		for o: Dictionary in inside:
			if not o.folder and str(o.name).begins_with(str(f.name).trim_suffix(".jsonl") + ".map-"):
				a.maps[o.name] = o.path
		if not a.ended and Time.get_unix_time_from_system() - stamp < STILL:
			open.append(a)
		else:
			out.nights.append(a)
	for a: Dictionary in open:  # cut off by a crash, when the same device wrote a later one
		if a.dev != "" and (out.nights + open).any(func(o: Dictionary) -> bool: return o.dev == a.dev and o.at > a.at):
			out.nights.append(a)
		else:
			out.playing += 1
	out.nights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at > b.at)
	return out

## Its first line and its last few, or {} when it isn't a night.
static func about(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var first := _line(f.get_line())
	if first.get("k") != "start":
		return {}
	f.seek(maxi(0, f.get_length() - 4000))
	var tail := f.get_buffer(4000).get_string_from_utf8()
	var ended := false
	for l in tail.split("\n"):
		ended = ended or _line(l).get("k") == "end"
	var at := str(first.get("at", ""))
	return {table = str(first.get("table", "")), at = at, day = day(at), dev = str(first.get("dev", "")), ended = ended}

static func day(at: String) -> String:
	var d := Time.get_datetime_dict_from_datetime_string(at, true) if at.length() >= 10 else {}
	if d.is_empty() or int(d.get("month", 0)) < 1 or int(d.month) > 12:
		return "A game night"
	return "%s, %s %d" % [["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][d.weekday],
		["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][d.month - 1], d.day]

static func _line(l: String) -> Dictionary:
	if l.strip_edges() == "" or (l.length() > 2000 and l.contains("\"k\":\"face\"")):
		return {}
	if l.length() > 2000 and l.contains("\"k\":\"walls\""):
		return {k = "walls"}  # a night on a big map has megabytes of them: read() keeps where they are, room() reads the one it needs
	var j := JSON.new()  # a line cut short by a crash is no error
	return j.data if j.parse(l) == OK and j.data is Dictionary else {}

static func read(path: String) -> Array:
	var out := []
	var f := FileAccess.open(path, FileAccess.READ)
	while f != null and not f.eof_reached():
		var at := f.get_position()
		var e := _line(f.get_line())
		if e.get("k") == "walls":
			out.append({k = "walls", at = at})
		elif not e.is_empty() and e.get("k") != "face":
			out.append(e)
	return out

static func _num(v: Variant) -> float:
	return float(v) if v is float or v is int else 0.0

static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}

static func _list(v: Variant) -> Array:
	return v if v is Array else []

## Letters only, small: "Se'rah" and "serah" are the same.
static func plain(n: String) -> String:
	var out := ""
	for c in n.to_lower():
		if c.to_upper() != c:
			out += c
	return out

# ---- what the heroes are

const CLASSES := ["Barbarian", "Bard", "Cleric", "Druid", "Fighter", "Monk", "Paladin", "Ranger", "Rogue", "Sorcerer", "Warlock", "Wizard"]
## A player's own copy tells only their own class. The others show it: by what only they do, else by what they carry; the first that fits.
const DOES := [["Barbarian", ["rage", "reckless attack"]], ["Bard", ["vicious mockery", "bardic inspiration", "dissonant whispers"]], ["Rogue", ["sneak attack", "cunning action"]],
	["Monk", ["flurry of blows", "stunning strike"]], ["Paladin", ["lay on hands", "divine smite"]], ["Druid", ["wild shape", "shillelagh", "thorn whip", "produce flame", "moonbeam"]],
	["Warlock", ["eldritch blast", "hex", "armor of agathys"]], ["Ranger", ["hunter's mark"]], ["Cleric", ["sacred flame", "spiritual weapon", "guiding bolt", "toll the dead", "spirit guardians", "turn undead"]],
	["Sorcerer", ["chaos bolt", "sorcerous burst"]], ["Fighter", ["second wind", "action surge"]], ["Wizard", ["fire bolt", "magic missile", "ray of frost", "fireball"]]]
const CARRIES := [["Bard", ["lute", "lyre", "flute", "drum", "viol", "pan flute", "shawm"]], ["Druid", ["druidic focus", "sprig of mistletoe"]], ["Wizard", ["arcane focus", "spellbook", "wand", "robe"]],
	["Cleric", ["holy symbol", "mace", "warhammer"]], ["Barbarian", ["greataxe"]], ["Ranger", ["longbow"]], ["Rogue", ["thieves' tools", "rapier", "shortsword"]],
	["Wizard", ["quarterstaff"]], ["Fighter", ["longsword", "greatsword", "battleaxe", "shield", "chain mail", "splint", "plate"]]]

## The character that looks most like each hero, by their plain name: "Wizard", or "Dragonborn" and "Tinkerer" for a dragonborn and a warforged.
static func looks(events: Array) -> Dictionary:
	var told := {}
	var does := {}
	var has := {}
	for e: Dictionary in events:
		match str(e.get("k", "")):
			"players":
				for n: Variant in _list(e.get("list")):
					if not str(n).ends_with(" (DM)"):
						does.get_or_add(plain(str(n)), " ")
			"hero":
				told[plain(str(e.get("who", "")))] = look_of(str(e.get("kin", "")), _list(e.get("cls")))
			"gear":
				has[plain(str(e.get("who", "")))] = " %s " % "  ".join(_list(e.get("worn")).map(func(w: Variant) -> String: return str(w).to_lower()))
			"log":
				var l := _dict(e.get("e"))
				for who: String in [str(l.get("from", "")), str(l.get("who", ""))]:
					var i := who.rfind(" (")  # "Longsword (Se'rah)"
					var n := plain(who.substr(i + 2) if i > 0 else who)
					if does.has(n):
						does[n] += "%s  %s  %s  %s  " % [who.left(i) if i > 0 else "", l.get("attack", ""), l.get("name", ""), l.get("what", "")]
	var out := {}
	for n: String in does:
		out[n] = told.get(n, "")
		var did: String = does[n].to_lower().replace("’", "'").replace(",", " ")
		for by: Array in [[DOES, did], [CARRIES, has.get(n, "").replace("’", "'").replace(",", " ") + did]]:
			for c: Array in by[0]:
				if out[n] == "" and c[1].any(func(w: String) -> bool: return " %s " % w in by[1]):
					out[n] = c[0]
		if out[n] == "":
			out.erase(n)
	return out

static func look_of(kin: String, cls: Array) -> String:
	if "dragonborn" in kin.to_lower():
		return "Dragonborn"
	if "warforged" in kin.to_lower():
		return "Tinkerer"
	var out := ""
	var most := -1
	for c: Variant in cls:  # "Rogue 3": the one with the most levels
		var level := int(str(c).get_slice(" ", str(c).get_slice_count(" ") - 1))
		for n: String in CLASSES + ["Artificer"]:
			if n.to_lower() in str(c).to_lower() and level > most:
				most = level
				out = n
	return "Tinkerer" if out == "Artificer" else out

## Every moment that can be a picture, in the order it happened:
## {t, time, title, sub, sign ("heart", "crit", "down", "up", ""), score, map = {n, name, file, grid}, light, cast = [{name, hero, art, type, does, col, at}],
##  walls = where in the file the walls are as they were then, or -1, tokens = who stood where}
static func moments(events: Array) -> Array:
	var out := []
	var lines := {}  # a History line's id -> its moment; a line that comes again was changed
	var hearts := {}  # a heart's id -> it
	var tokens := {}
	var party := []
	var map := {n = 0, name = "", file = "", grid = {}}
	var light := ""
	var walls := -1
	var first := {}  # who stood where when a map came up
	var since := 0.0
	var fighting := false
	var round_ := 0
	var fx := {}  # the last effect on the table: the dice of the hit that follows are on it
	var begin := 0
	for e: Dictionary in events:
		var t := _num(e.get("t"))
		match str(e.get("k", "")):
			"start":
				var at := str(e.get("at", ""))
				if at.length() >= 16:
					begin = Time.get_unix_time_from_datetime_string(at)
			"players":
				party = _list(e.get("list")).map(func(n: Variant) -> String: return str(n)).filter(func(n: String) -> bool: return not n.ends_with(" (DM)"))
			"map":
				map = {n = int(_num(e.get("n"))), name = str(e.get("name", "")), file = str(e.get("file", "")).get_file(), grid = _dict(e.get("grid"))}
				tokens = {}
				walls = -1
				first = {}
				since = t
				out.append(_scene(t, "walk", map.name if map.name != "" else "On the way", "A new place" if out else "The night begins", 5.0 if out else 8.0, party, {}, map, light))
				out.back().tokens = first
			"light":
				light = str(e.get("w", ""))
				for m: Dictionary in out:
					if m.map.n == map.n and (m.light == "" or m.t >= t - 5.0):  # a new map's light comes just after it
						m.light = light
			"walls":
				walls = int(e.at)
				for m: Dictionary in out + lines.values() + hearts.values():
					if m.map.n == map.n and m.get("walls", -1) < 0:  # they come just after the map
						m.walls = walls
			"tok":
				var tk := _dict(e.get("tk")).duplicate()
				if e.has("type"):
					tk.type = str(e.type)
				elif tokens.has(str(tk.get("id"))):
					tk.type = tokens[str(tk.get("id"))].get("type", "")
				tokens[str(tk.get("id"))] = tk
				if t - since < 5.0:
					first[str(tk.get("id"))] = tk.duplicate()
			"move":
				if tokens.has(str(e.get("id"))):
					tokens[str(e.id)].c = e.get("c")
					tokens[str(e.id)].r = e.get("r")
			"gone":
				tokens.erase(str(e.get("id")))
			"fight":
				var now := not _dict(e.get("f")).is_empty()
				round_ = int(_num(_dict(e.get("f")).get("round")))
				if now and not fighting:
					out.append(_scene(t, "threat", "The fight begins", "", 4.0, party, tokens, map, light))
					out.back().merge({walls = walls, tokens = tokens.duplicate(true)}, true)
				elif fighting and not now:
					out.append(_scene(t, "cheer", "The fight is over", "They made it!", 5.0, party, {}, map, light))
					out.back().merge({walls = walls, tokens = tokens.duplicate(true)}, true)
				fighting = now
			"log":
				var l := _dict(e.get("e"))
				var id := str(l.get("id", ""))
				if l.get("k") == "fx":
					fx = l.merged({"seen": t})
				elif l.get("k") == "mark":
					if not hearts.has(id):
						hearts[id] = {t = t, map = map, light = light, walls = walls, tokens = tokens.duplicate(true), party = party.duplicate()}
					hearts[id].merge(l, true)
				elif lines.has(id):
					lines[id].line.merge(l, true)
				else:
					var with := fx if l.get("k") == "hit" and not fx.is_empty() and t - fx.seen < 60.0 and str(fx.get("to_id", "")) == str(l.get("to_id", fx.get("to_id", ""))) else {}
					if not with.is_empty():
						fx = {}
					lines[id] = {t = t, fx = with, line = l.duplicate(true), map = map, light = light, walls = walls, round = round_, tokens = tokens.duplicate(true), party = party.duplicate()}
	for id: String in lines:
		var m := _of_line(lines[id])
		lines[id].moment = m
		if not m.is_empty():
			m.round = lines[id].round
			out.append(m)
	for id: String in hearts:
		var h: Dictionary = hearts[id]
		if h.get("undone") == true:
			continue
		var of := str(h.get("of", ""))
		var m: Dictionary = lines[of].moment if lines.has(of) else {}
		if m.is_empty():  # a joke has no dice: whoever put the heart there tells it
			m = {t = maxf(0.0, h.t - _num(h.get("late"))), title = "%s liked this" % str(h.get("by", "Somebody")), sub = "", sign = "heart", score = 0.0, map = h.map, light = h.light, walls = h.walls, tokens = h.tokens,
				cast = _party([str(h.get("by", ""))] + h.party.filter(func(n: String) -> bool: return n != str(h.get("by", ""))), "talk").slice(0, 2)}
			out.append(m)
		m.score += 10.0
		m.sign = "heart"
		if str(h.get("text", "")).strip_edges() != "":
			m.sub = str(h.text).strip_edges()
	out = out.filter(func(m: Dictionary) -> bool: return not m.cast.is_empty())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	if out.size() > MANY:
		var least: float = _best_first(out)[MANY - 1].score
		out = out.filter(func(m: Dictionary) -> bool: return m.score >= least).slice(0, MANY * 2)
	for m: Dictionary in out:
		var d := Time.get_datetime_dict_from_unix_time(begin + int(m.t))
		m.time = "%d:%02d" % [(int(d.hour) + 11) % 12 + 1, d.minute] if begin else "%d min" % (m.t / 60.0)
		m.when = m.time + (" · round %d" % m.round if m.get("round", 0) > 0 else "")
	return out

static func _best_first(all: Array) -> Array:
	var a := all.duplicate()
	a.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.score > y.score if x.score != y.score else x.t < y.t)
	return a

## The numbers of the best ones, in the order they happened: not twice the same people within half a minute, if there are others.
static func best(all: Array, many: int) -> Array:
	var got := []
	for strict: bool in [true, false]:
		for m: Dictionary in _best_first(all):
			var i := all.find(m)
			if got.size() >= many or i in got:
				continue
			if strict and got.any(func(k: int) -> bool: return absf(all[k].t - m.t) < 30.0 and _names(all[k]) == _names(m)):
				continue
			got.append(i)
	got.sort()
	return got

static func _names(m: Dictionary) -> Array:
	var n: Array = m.cast.map(func(c: Dictionary) -> String: return c.name)
	n.sort()
	return n

static func _party(names: Array, does: String) -> Array:
	return names.filter(func(n: String) -> bool: return n != "").slice(0, PARTY).map(func(n: String) -> Dictionary: return {name = n, hero = true, art = "", type = "", does = does, col = 0.0, at = null})

static func _scene(t: float, does: String, title: String, sub: String, score: float, party: Array, tokens: Dictionary, map: Dictionary, light: String) -> Dictionary:
	var cast := []
	if does == "threat":
		for id: String in tokens:
			var tk: Dictionary = tokens[id]
			if str(tk.get("owner", "")) == "" and not str(tk.get("name", "")) in party and str(tk.get("name", "")) != "":
				cast.append(_who(str(tk.name), tk, party, does))
		cast = cast.slice(0, 3)
		title = "%s!" % short(cast[0].name) if cast.size() == 1 else title
	if cast.is_empty():
		cast = _party(party, "guard" if does == "threat" else does)
	return {t = t, title = title, sub = sub, sign = "", score = score, map = map, light = light, cast = cast, walls = -1, tokens = {}}

static func _who(n: String, tk: Dictionary, party: Array, does: String) -> Dictionary:
	return {name = n, hero = n in party or str(tk.get("owner", "")) != "", art = str(tk.get("art", "")), type = str(tk.get("type", "")), does = does, col = _num(tk.get("c")), at = _square(tk)}

## The middle of where a token stands, in squares; null when nobody knows.
static func _square(tk: Dictionary) -> Variant:
	if not (tk.get("c") is float or tk.get("c") is int) or not (tk.get("r") is float or tk.get("r") is int):
		return null
	return Vector2(tk.c, tk.r) + Vector2.ONE * clampf(_num(tk.get("size", 1)), 0.5, 4.0) * 0.5

## Where the people of a moment stood, the one who acts first: the middles of their squares.
static func where(m: Dictionary) -> Array:
	var people := []
	for c: Dictionary in m.cast:
		if c.at != null:
			people.append(c.at)
	if people.is_empty():  # everybody, at a new place or after a fight: where the heroes stand
		var names: Array = m.cast.map(func(c: Dictionary) -> String: return c.name)
		for tk: Dictionary in m.tokens.values():
			if str(tk.get("name", "")) in names and _square(tk) != null:
				people.append(_square(tk))
	return people

static var _soft := {}  ## the last maps' soft colours: a picture's path -> Image or null

## The room a moment happened in (room.gd) around these people, {} when the night doesn't tell: no walls and no picture of the map.
## maps: in_folder()'s. Only reading, here too.
static func room(path: String, m: Dictionary, people: Array, maps := {}) -> Dictionary:
	var line := {}
	var f := FileAccess.open(path, FileAccess.READ) if m.walls >= 0 else null
	if f:
		f.seek(m.walls)
		var j := JSON.new()
		if j.parse(f.get_line()) == OK and j.data is Dictionary and j.data.get("k") == "walls":
			line = j.data
	var pic: String = maps.get(m.map.file, "" if path.begins_with("content://") else path.get_base_dir().path_join(m.map.file)) if m.map.file != "" else ""
	if not _soft.has(pic):
		while _soft.size() > 5:
			_soft.erase(_soft.keys()[0])
		_soft[pic] = Room.map_of(_picture(pic), m.map.grid)
	return Room.of(line, _soft[pic], str(m.light) if m.light != "" else str(line.get("light", "day")), people)

static func _picture(path: String) -> Image:
	var b := FileAccess.get_file_as_bytes(path) if path != "" else PackedByteArray()
	var im := Image.new()
	if b.size() < 12 or (im.load_png_from_buffer(b) if b[0] == 0x89 else im.load_webp_from_buffer(b) if b[0] == 0x52 else im.load_jpg_from_buffer(b)) != OK:
		return null
	return im

## "Nib" of "Nib (Goblin)".
static func short(n: String) -> String:
	return n.get_slice(" (", 0) if n.get_slice(" (", 0) != "" else n

static func _of_line(was: Dictionary) -> Dictionary:
	var l: Dictionary = was.line
	for k in ["crit", "nat1"]:
		if was.fx.get(k) == true:
			l[k] = true
	if l.get("undone") == true or l.get("dm_only") == true:
		return {}
	var find := func(n: String, id: String, does: String) -> Dictionary:
		var tk: Dictionary = was.tokens.get(id, {})
		if tk.is_empty():
			for k: String in was.tokens:
				if str(was.tokens[k].get("name", "")) == n:
					tk = was.tokens[k]
					break
		return _who(n, tk, was.party, does)
	var a := str(l.get("from", l.get("who", "")))
	var b := str(l.get("to", ""))
	var a_id := str(l.get("from_id", was.fx.get("from_id", l.get("tid", ""))))
	var b_id := str(l.get("to_id", ""))
	var with := str(l.get("attack", was.fx.get("attack", l.get("what", ""))))
	var does := "cast" if was.fx.get("spell") == true or l.get("spell") == true else "attack"
	var known: Array = was.party + was.tokens.values().map(func(tk: Dictionary) -> String: return str(tk.get("name", "")))
	if a.ends_with(")") and not a in known:  # a player's: "Longsword (Se'rah)"
		var i := a.rfind(" (")
		if i > 0:
			with = a.left(i)
			a = a.substr(i + 2, a.length() - i - 3)
	if does == "attack":
		for s in ["bow", "sling", "dart", "shot"]:
			if s in with.to_lower():
				does = "shoot"
	var m := {t = was.t, title = "", sub = with, sign = "", score = 1.0, map = was.map, light = was.light, walls = was.walls, tokens = was.tokens, cast = []}
	match str(l.get("k", "")):
		"hit":
			if b == "":
				return {}
			var gone: bool = l.get("dead") == true or l.get("dies") == true or (l.get("down") == true and not b in was.party)
			var down: bool = l.get("down") == true
			var miss: bool = l.get("miss") == true or l.get("none") == true or (l.get("saved") == true and _num(l.get("taken")) <= 0)
			if l.get("save_only") == true and not l.has("taken"):
				return {}
			if a != "" and a != b:
				m.cast.append(find.call(a, a_id, does))
			m.cast.append(find.call(b, b_id, "guard" if miss else "down" if gone or down else "hurt"))
			m.score = 0.6 if miss else {huge = 3.5, heavy = 2.0}.get(str(l.get("hard", "")), 1.0)
			m.title = ("%s misses %s" if miss else "%s hits %s") % [short(a), short(b)] if m.cast.size() > 1 else "%s is hurt" % short(b)
			if l.get("crit") == true:
				m.score = 5.0
				m.sign = "crit"
				m.title = "Critical hit on %s" % short(b)
				m.sub = " · ".join([short(a), with].filter(func(x: String) -> bool: return x != ""))
			elif l.get("nat1") == true:
				m.score = 4.0
				m.title = "%s rolls a 1" % short(a if a != "" else b)
				if m.cast.size() > 1:
					m.cast[0].does = "oops"
			if gone or down:
				m.score += 5.0
				m.sign = "down" if m.sign == "" else m.sign
				m.title = ("%s falls" if gone else "%s goes down") % short(b)
				m.sub = " · ".join([short(a), with].filter(func(x: String) -> bool: return x != ""))
		"heal":
			var who := b if b != "" else a
			if who == "" or _num(l.get("got")) <= 0:
				return {}
			if a != "" and a != who:
				m.cast.append(find.call(a, a_id, "cast"))
			m.cast.append(find.call(who, b_id if b != "" else a_id, "cheer"))
			m.title = "%s feels better" % short(who)
			if l.get("up") == true:
				m.score = 5.5
				m.sign = "up"
				m.title = "%s is up again" % short(who)
		"area":
			if a == "":
				return {}
			var spell := str(l.get("name", "something"))
			m.cast.append(find.call(a, a_id, "cast"))
			for n: Variant in _list(l.get("in")).slice(0, 3):
				if str(n) != a:
					m.cast.append(find.call(str(n), "", "hurt"))
			m.title = "%s: %s" % [short(a), spell]
			m.sub = ""
			m.score = 2.0 + 0.5 * m.cast.size()
		"dsave":
			if a == "":
				return {}
			m.cast.append(find.call(a, a_id, "down"))
			m.title = "%s hangs on" % short(a)
			m.sub = ""
			m.score = 2.5
		_:
			return {}
	return m
