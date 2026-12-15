class_name NameGenerator
extends RefCounted

## Deterministic, original villager names from data/units/villager_names.json.

var given_names: PackedStringArray = PackedStringArray()
var family_names: PackedStringArray = PackedStringArray()


func setup(data: Dictionary) -> void:
	given_names.clear()
	family_names.clear()
	var raw_given: Variant = data.get("given_names", [])
	var raw_family: Variant = data.get("family_names", [])
	if typeof(raw_given) == TYPE_ARRAY:
		for entry: Variant in raw_given:
			given_names.append(String(entry))
	if typeof(raw_family) == TYPE_ARRAY:
		for entry: Variant in raw_family:
			family_names.append(String(entry))
	if given_names.is_empty():
		given_names.append("Villager")
	if family_names.is_empty():
		family_names.append("of the Settlement")


func generate(index: int, seed_value: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + index * 7919
	var given: String = given_names[index % given_names.size()]
	var family: String = family_names[rng.randi_range(0, family_names.size() - 1)]
	return given + " " + family
