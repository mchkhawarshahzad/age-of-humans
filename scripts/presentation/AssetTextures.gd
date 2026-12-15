class_name AssetTextures
extends RefCounted

## Loads imported textures in editor exports and raw PNGs in the portable PCK.
## Missing or unreadable optional art returns null so procedural art can draw.


static func load_optional(path: String) -> Texture2D:
	if FileAccess.file_exists(path + ".import") or FileAccess.file_exists(path + ".remap"):
		var imported: Resource = ResourceLoader.load(path)
		if imported is Texture2D:
			return imported as Texture2D
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	if image.load(path) != OK or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)
