extends RefCounted
## Stable library IDs. Scenario content comes from the browser editor.
static func definitions() -> Dictionary:
	return preload("res://src/scenario_spec.gd").catalog([2, 3, 7, 9, 10, 16, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38])
