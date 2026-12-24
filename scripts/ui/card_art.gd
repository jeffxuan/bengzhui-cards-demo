class_name CardArt
extends RefCounted
## Presentation-only lookup: suit/rank copies share their stable logical ID art.

static var textures: Dictionary = {}


static func for_definition(definition: Dictionary) -> Texture2D:
	var logical_id := String(definition.get("card_id", definition.get("id", ""))).split("#")[0]
	if textures.has(logical_id):
		return textures[logical_id] as Texture2D
	var path := "res://assets/card_art/%s.png" % logical_id
	var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	textures[logical_id] = texture
	return texture
