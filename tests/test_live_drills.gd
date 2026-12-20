extends SceneTree

const Sim = preload("res://src/practice.gd")
const Catalog = preload("res://src/army_catalog.gd")
const Isolate = preload("res://src/isolate.gd")
const Variation = preload("res://src/scenario_variation.gd")
const Solution = preload("res://tests/live_solution.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label)

func _init() -> void:
	var s=Sim.new()
	var count:=0
	for source in Catalog.definitions().values():
		if not source.get("lethal",false): continue
		count+=1
		var setups := [source]
		for i in source.goals.size(): setups.append(Isolate.extract(source,i))
		for d in setups:
			check(not d.is_empty(),"valid isolated objective")
			if d.is_empty():continue
			s.setup(8,2,true,d)
			s.tick(44)
			check(s.finished and s.match_run.done==0,d.title+" idle play")
			for seed_value in [1,7,12,41,94,258]:
				var varied := Variation.apply(d,seed_value,seed_value%3)
				if varied.goals[0].rule=="brace":
					# A hold order is enough to arm the objective. The opening
					# formation must still require the player to find the lane.
					s.setup(8,seed_value,true,varied)
					s.tick(0.25)
					var escort: Dictionary=varied.units[varied.goals[0].subject]
					s.command("hkgroup_select"+str(escort.group))
					s.command("general_toggle_stand_ground")
					s.tick(44)
					check(s.finished and s.match_run.done==0,"%s · %d · holding at spawn"%[d.title,seed_value])
				s.setup(8,seed_value,true,varied)
				s.tick(0.25)
				Solution.play(s)
				s.tick(44)
				check(s.finished and s.match_run.missed==0,"%s · %d · %s · %s"%[d.title,seed_value,s.match_run.scenario.reason,s.match_run.outcomes()])
	check(count>=14,"field scenarios registered")
	print("Live drills: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
