class_name LocalizationRepository
extends RefCounted

## Lightweight, data-driven UI string repository. No autoload and no engine
## translation server dependency: missing keys fall back deterministically.

const STRINGS_PATH: String = "res://localization/strings.%s.json"

var locale: String = "en"
var fallback_locale: String = "en"
var strings: Dictionary = {}
var fallback_strings: Dictionary = {}


func setup(initial_locale: String = "en", initial_fallback_locale: String = "en") -> bool:
	locale = initial_locale
	fallback_locale = initial_fallback_locale
	strings = _load_locale(locale)
	fallback_strings = _load_locale(fallback_locale)
	return not strings.is_empty() or not fallback_strings.is_empty()


# Switching is transactional: unsupported or invalid catalogs leave the
# current locale intact. Fallback lookup remains available per key.
func set_locale(code: String) -> bool:
	var loaded: Dictionary = _load_locale(code)
	if loaded.is_empty():
		return false
	locale = code
	strings = loaded
	return true


func translate(key: String, default_value: String = "") -> String:
	if strings.has(key):
		return String(strings[key])
	if fallback_strings.has(key):
		return String(fallback_strings[key])
	return default_value if not default_value.is_empty() else key


# Simple one/other forms for integer counts. This is not a full CLDR plural
# rules engine; locales requiring additional categories need a later extension.
func translate_count(key: String, count: int, default_value: String = "") -> String:
	var form: String = "one" if count == 1 else "other"
	return translate(key + "." + form, default_value).replace("{count}", str(count))


func has_key(key: String) -> bool:
	return strings.has(key) or fallback_strings.has(key)


func get_locale() -> String:
	return locale


func _load_locale(code: String) -> Dictionary:
	var path: String = STRINGS_PATH % code
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var document: Dictionary = parsed
	var entries: Variant = document.get("strings", {})
	if typeof(entries) != TYPE_DICTIONARY:
		return {}
	var result: Dictionary = entries
	return result.duplicate(true)
