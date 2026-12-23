class_name Tx
extends RefCounted
## Translates a message by using its English text as the catalog key ("t:<English text>").
## Format placeholders are filled in by the caller after translating the template, so
## `Tx.t("%d refugees join your settlement.") % n` works in every language. With no catalog
## loaded, or no entry, the English text is returned unchanged.

static var repo: LocalizationRepository = null


static func t(text: String) -> String:
	if repo == null or text.is_empty():
		return text
	return repo.translate("t:" + text, text)
