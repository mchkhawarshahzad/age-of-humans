class_name Tx
extends RefCounted
## Translates a message by using its English text as the catalog key ("t:<English text>").
## Format placeholders are filled in by the caller after translating the template, so
## `Tx.t("%d refugees join your settlement.") % n` works in every language. With no catalog
## loaded, or no entry, the English text is returned unchanged.

static var repo: LocalizationRepository = null


## A catalog entry by its own key (falls back to `fallback`).
static func k(key: String, fallback: String) -> String:
	return repo.translate(key, fallback) if repo != null else fallback


## A building's display name in the current language.
static func building(definition_id: String, fallback: String) -> String:
	return k("building." + definition_id, fallback)


## "south-east" -> "sureste".
static func compass(word: String) -> String:
	return k("compass." + word, word)


static func t(text: String) -> String:
	if repo == null or text.is_empty():
		return text
	return repo.translate("t:" + text, text)
