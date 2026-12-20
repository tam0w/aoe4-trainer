extends SceneTree
## A solved attempt should replay on its own layout. If the same timed clicks
## also win across the river or on the other flank, check the scoring rules.
const Arena = preload("res://src/arena.gd")
const Catalog = preload("res://src/army_catalog.gd")
const Variation = preload("res://src/scenario_variation.gd")
const Solution = preload("res://tests/live_solution.gd")

class Trace:
	var arena
	var actions := []
	var units
	var match_run
	var volleys: Array:
		get: return arena.sim.volleys
	var finished: bool:
		get: return arena.sim.finished

	func _init(view):
		arena=view
		units=arena.sim.units
		match_run=arena.sim.match_run

	func center(): return arena.sim.center()

	func tick(seconds):
		actions.append(["tick",seconds])
		arena.sim.tick(seconds)

	func command(key):
		actions.append(["key",key])
		arena.sim.command(key)

	func select(ids):
		actions.append(["select",arena.screen(units[ids[0]].pos)-Vector2(0,19*arena.field.zoom)])
		arena.sim.select(ids)

	func order(pos,id=-1):
		# Save screen coordinates only. A replay must hit-test again.
		var p=arena.screen(pos)
		if id>=0: p.y-=19*arena.field.zoom
		actions.append(["click",p])
		arena.sim.order(pos,id)

	func replay() -> bool:
		for event in actions:
			match event[0]:
				"tick": arena.sim.tick(event[1])
				"key": arena.sim.command(event[1])
				"select":
					var id=arena.pick(event[1])
					arena.sim.select([id] if id>=0 and not units[id].enemy else [])
				"click": arena.sim.order(arena.world(event[1]),arena.pick(event[1]))
		arena.sim.tick(44)
		return arena.sim.finished and arena.sim.match_run.missed==0

func _init() -> void:
	var arena=Arena.new()
	arena.size=Vector2(1440,900)
	arena.field.zoom=1.0
	var sim=arena.sim
	var checks:=0
	var failures:=0
	for design in Catalog.definitions().values():
		if not design.get("lethal",false) or not design.vary: continue
		sim.setup(8,7,true,design)
		sim.tick(0.25)
		var trace=Trace.new(arena)
		Solution.play(trace)
		# The longer audit deliberately includes unchanged openings. Report
		# fixed-input wins separately, since repeating a stable setup is useful.
		if "--variations" in OS.get_cmdline_user_args():
			var wins:=0
			var blind_wins:=0
			var flipped:=0
			var flipped_wins:=0
			for n in 60:
				var seed_value:=n*283+1951
				var setup:=Variation.apply(design,seed_value,n%3)
				var mirrored: bool=design.get("mix","")=="wings" and setup.units[0].x!=design.units[0].x
				if mirrored: flipped+=1
				sim.setup(8,seed_value,true,setup)
				sim.tick(0.25)
				Solution.play(sim)
				sim.tick(44)
				checks+=1
				if sim.finished and sim.match_run.missed==0: wins+=1
				else:
					failures+=1
					printerr("FAIL responsive · ",design.title," · seed ",seed_value," · ",sim.match_run.scenario.reason)
				sim.setup(8,seed_value,true,setup)
				sim.tick(0.25)
				if trace.replay():
					blind_wins+=1
					if mirrored:
						flipped_wins+=1
						printerr("FAIL unchanged inputs on reversed layout · ",design.title," · seed ",seed_value)
				if mirrored:
					checks+=1
			failures+=flipped_wins
			print("%s · responsive %d/60 · fixed %d/60 · fixed on mirrored layouts %d/%d"%[design.title,wins,blind_wins,flipped_wins,flipped])
		# Include a delayed, angled approach where a stale move used to
		# carry spearmen across the mirrored charge lane by accident.
		for sample in [[7,0],[7,1],[6479,1]]:
			var seed_value: int=sample[0]
			var attempt: int=sample[1]
			sim.setup(8,seed_value,true,Variation.apply(design,seed_value,attempt))
			sim.tick(0.25)
			checks+=1
			if trace.replay()!=(attempt==0):
				failures+=1
				printerr("FAIL input replay · ",design.title," · seed ",seed_value," · attempt ",attempt+1)
	if not arena.field.get_parent(): arena.field.free()
	arena.free()
	print("Input replay: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0 or checks<42))
