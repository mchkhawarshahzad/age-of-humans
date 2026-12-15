class_name TestAssertions
extends RefCounted

## Lightweight deterministic test framework; no external dependencies.

var checks: int = 0
var failures: Array[String] = []
var current_section: String = ""


static func autoload(name: String) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(name)


func section(name: String) -> void:
	current_section = name
	print("## ", name)


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("  PASS  ", label)
	else:
		var message: String = current_section + " :: " + label
		failures.append(message)
		print("  FAIL  ", label)


func equal(actual: Variant, expected: Variant, label: String) -> void:
	check(
		actual == expected,
		"%s (expected %s, got %s)" % [label, _compact(expected), _compact(actual)]
	)


static func _compact(value: Variant) -> String:
	var text: String = str(value).replace("\n", " ").replace("\t", " ")
	if text.length() <= 120:
		return text
	return text.substr(0, 117) + "..."


func approx(actual: float, expected: float, tolerance: float, label: String) -> void:
	check(
		absf(actual - expected) <= tolerance,
		"%s (expected %0.4f +/- %0.4f, got %0.4f)" % [label, expected, tolerance, actual]
	)


func not_empty(value: Variant, label: String) -> void:
	var ok: bool = false
	if value is Array:
		ok = not (value as Array).is_empty()
	elif value is Dictionary:
		ok = not (value as Dictionary).is_empty()
	elif value is String:
		ok = not (value as String).is_empty()
	check(ok, label)


func summary() -> Dictionary:
	return {"checks": checks, "failures": failures.duplicate(), "passed": failures.is_empty()}
