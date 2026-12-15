class_name SeasonDefinition
extends Resource

## Static season definition, including the centralized modifier table.

@export var id: String = ""
@export var display_name: String = ""
@export var tint: Color = Color.WHITE
@export var modifiers: Dictionary = {}


static func from_dictionary(data: Dictionary) -> SeasonDefinition:
	var definition := SeasonDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.display_name = String(data.get("display_name", definition.id))
	var tint_text: String = String(data.get("tint", "#ffffff"))
	definition.tint = Color.html(tint_text) if Color.html_is_valid(tint_text) else Color.WHITE
	var raw_modifiers: Variant = data.get("modifiers", {})
	if typeof(raw_modifiers) == TYPE_DICTIONARY:
		var modifier_dictionary: Dictionary = raw_modifiers
		for key: Variant in modifier_dictionary.keys():
			var value: Variant = modifier_dictionary[key]
			if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
				definition.modifiers[String(key)] = float(value)
	return definition


func is_valid() -> bool:
	return not id.is_empty()
