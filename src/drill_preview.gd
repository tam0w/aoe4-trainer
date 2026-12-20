extends SubViewport
## Render a still of the starting deployment using the same terrain and unit art
## as the arena. Only a change of setup requires a new frame.
const Practice = preload("res://src/practice.gd")
const Battlefield = preload("res://src/battlefield.gd")
const DIMENSIONS := Vector2i(1020,660)
var field := Battlefield.new()
var sim := Practice.new()
var variant := -1
var scenario_mode := false
var forces := {}
var deadline := 0

func _ready() -> void:
	size = DIMENSIONS
	disable_3d = true
	render_target_update_mode = UPDATE_DISABLED
	field.sim = sim
	field.view_size = Vector2(DIMENSIONS)
	add_child(field)

func prepare(index: int, live: bool, seed_value: int,design := {}) -> void:
	if variant==seed_value and scenario_mode==live and sim.scenario==index: return
	variant = seed_value
	scenario_mode = live
	sim.setup(index,variant,live,design)
	forces.clear()
	deadline = 0
	var bounds := Rect2(sim.camera,Vector2.ZERO)
	for u in sim.units:
		bounds = bounds.expand(u.pos)
		if not u.enemy and u.kind not in sim.BUILDINGS:
			forces[u.kind] = forces.get(u.kind,0)+1
	# Include each shrine with a squad nearby, even if the objective hasn't opened yet.
	for site in sim.sites:
		if bounds.grow(380).has_point(site): bounds = bounds.expand(site)
	if live:
		var ends := []
		for j in sim.match_run.tasks.size():
			var task: Dictionary = sim.match_run.tasks[j]
			var due: float = task.due
			if not design.is_empty():
				var g: Dictionary=sim.match_run.scenario.design.goals[j]
				due=g.at+g.limit+(ends[g.after] if g.after>=0 else 0)
			ends.append(due)
			deadline = maxi(deadline,ceili(due))
			if task.state=="open" and task.point.is_finite(): bounds = bounds.expand(task.point)
	elif sim.mark.is_finite():
		bounds = bounds.expand(sim.mark)
	# Shrink to the area in play. Leave space above the units for rooftops.
	var area := bounds.grow(270)
	sim.camera = area.get_center()-Vector2(0,70)
	field.zoom = minf(DIMENSIONS.x/area.size.x,DIMENSIONS.y/(area.size.y*0.68))
	field.reset_map()
	field.refresh()
	render_target_update_mode = UPDATE_ONCE
