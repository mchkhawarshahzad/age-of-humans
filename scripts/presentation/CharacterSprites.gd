class_name CharacterSprites
extends RefCounted

## Optional character art. Drop PNGs in assets/characters/ (one per profession,
## plus villager.png as the default and raider.png) and assets/portraits/.
## Missing files return null so the procedural figures keep drawing.

static var _cache: Dictionary = {}


static func sprite(profession_id: String) -> Texture2D:
	return _load("res://assets/characters/", profession_id)


static func portrait(profession_id: String) -> Texture2D:
	return _load("res://assets/portraits/", profession_id)


static func _load(folder: String, id: String) -> Texture2D:
	var key: String = folder + id
	if _cache.has(key):
		return _cache[key] as Texture2D
	var art: Texture2D = AssetTextures.load_optional(folder + id + ".png")
	if art == null and id != "villager" and id != "raider":
		art = AssetTextures.load_optional(folder + "villager.png")
	_cache[key] = art
	return art
