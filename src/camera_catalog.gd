extends RefCounted
## Stable library IDs. Scenario content comes from the browser editor.
static func definitions() -> Dictionary:
	return preload("res://src/scenario_spec.gd").catalog([0, 15])
