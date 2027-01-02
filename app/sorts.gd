class_name Sorts
extends RefCounted
## What kind of character or object each one is, for the quiet words over the cards: All, Heroes, Monsters ...
## Newer ones say it themselves, in the list on the app's page ("type" or "group"); this is for the rest, and for when there is no list.

const ALL := "All"
const CHARACTERS := ["Heroes", "Monsters", "Animals"]
const OBJECTS := ["Indoors", "Outdoors", "Adventure", "Party"]
const _MONSTERS := ["Goblin", "Skeleton", "Bandit", "Zombie", "Owlbear", "Wolf", "Dire Wolf", "Winter Wolf", "Mimic", "Red Dragon Wyrmling", "Ogre", "Hell Hound", "Gelatinous Cube"]
const _ANIMALS := ["Calico", "Ginger"]
const _INDOORS := ["table", "chair", "bed", "bookshelf", "barrel", "crate", "Throne", "Candle Stand", "Globe", "Suit of Armor", "Telescope"]
const _OUTDOORS := ["campfire", "bedroll", "tent", "log", "cart", "tree", "Signpost", "Sled", "Snowman", "Market Stall", "Fountain"]
const _ADVENTURE := ["chest", "altar", "Cannon", "Ship's Wheel", "Treasure", "Gravestone", "Pumpkin Lantern"]
const _PARTY := ["New Year ", "Birthday ", "Cake", "Rockets", "Fireworks", "Spark Fountain"]  ## parts of names

## All the words for a page, in their order.
static func words(kind: String) -> Array:
	return CHARACTERS if kind == "character" else OBJECTS

## The word for one of them: its name, and what the list on the app's page says about it ({} when it isn't there).
static func of(kind: String, name_: String, listed := {}) -> String:
	if kind == "character":
		var t: String = str(listed.get("group", {hero = "Heroes", monster = "Monsters", animal = "Animals"}.get(listed.get("type", ""), "")))
		return t if t in CHARACTERS else "Monsters" if name_ in _MONSTERS else "Animals" if name_ in _ANIMALS else "Heroes"
	var g: String = str(listed.get("group", ""))
	if g in OBJECTS:
		return g
	return "Indoors" if name_ in _INDOORS else "Outdoors" if name_ in _OUTDOORS else "Party" if _PARTY.any(func(p: String) -> bool: return p in name_) else "Adventure"
