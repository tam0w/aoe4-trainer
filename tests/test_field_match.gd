extends SceneTree
const Sim := preload("res://src/practice.gd")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",what)

func _init() -> void:
	for seed_value in 12:
		var s := Sim.new()
		for id in [15,16]:
			s.setup(id,seed_value,true)
			var initial: Array = s.match_run.tasks.duplicate(true)
			s.tick(62)
			check(s.finished and s.match_run.done==0,"idle never passes")
			s.setup(id,seed_value,true)
			check(initial==s.match_run.tasks,"repeat seed")
			if id==15: scout(s,seed_value%2)
			else: split(s)
			check(s.finished and s.mistakes==0,"clear scenario %s seed %s"%[id,seed_value])
	var s := Sim.new()
	s.setup(15,1,true)
	s.command("pick_next_scout")
	s.order(s.sites[0])
	s.tick(17)
	check(s.match_run.active(0),"scout arrival alone does not count as looking")
	s.setup(16,1,true)
	s.command("pick_all_military")
	s.order(s.match_run.tasks[0].point)
	s.tick(10)
	s.order(s.match_run.tasks[1].point)
	s.tick(20)
	check(s.match_run.tasks[0].state=="done","credit the flank that actually turned the raiders back")
	check(s.match_run.tasks[1].state=="missed","one blob cannot cover two points")
	s.setup(11,5,true)
	s.command("pick_next_town")
	s.command("train_villager")
	s.tick(3)
	check(s.result()["Longest TC gap"]=="3.0 s at expansion from 0.0 s","independent TC gaps")
	s.command("pick_next_town")
	s.command("train_villager",true)
	s.tick(6)
	check(absf(s._gap_start-4.0)<0.1 and absf(s._gap_length-5.0)<0.1,"new longest gap follows the correct TC")
	s.setup(13,5,true)
	s.tick(3)
	check(s.blocked_seconds>2.99 and not s.result().has("Longest TC gap"),"cap waiting separate from idle")
	print("Scouting and splitting armies: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func scout(s,first: int) -> void:
	var m = s.match_run
	var d = m.scenario
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.command("pick_next_scout")
	s.order(s.sites[first])
	s.order(s.sites[1-first],-1,true)
	for i in [first,1-first]:
		var r: Dictionary = d.routes[i]
		s.camera = s.sites[i]
		while m.active(r.visit): s.tick(0.1)
		check(m.active(r.defense) and r.raid.is_empty(),"early inspection provides warning before departure")
		s.command("select_focus_capital")
		if i==first: s.command("train_villager",true)
		s.command(d.PICKS[r.type])
		s.order(m.tasks[r.defense].point)
	s.tick(40)
	for route in d.routes:
		check(m.has_routed(s,route.raid),"each wave must actually be turned back")

func split(s) -> void:
	var m = s.match_run
	var commands := ["pick_all_infantry","pick_all_archers","pick_all_cavalry"]
	var size := {}
	for cmd in commands:
		s.command(cmd)
		size[cmd] = s.selected.size()
	commands.sort_custom(func(a,b): return size[a]>size[b])
	var bigger := 0 if m.scenario.flanks[0].n>m.scenario.flanks[1].n else 1
	s.command(commands[0])
	s.order(m.tasks[bigger].point)
	s.command(commands[1])
	s.order(m.tasks[1-bigger].point)
	while not m.active(2) and s.elapsed<10: s.tick(0.1)
	check(m.active(2),"reserve needed while flanks are still engaged")
	s.command(commands[2])
	s.order(m.tasks[2].point)
	s.tick(25)
	check(s.result().metrics.has("Avg. flank order") and s.result().metrics.has("Reserve order"),"independent flank and reserve timings")
	for front in m.scenario.flanks+[m.scenario.third]:
		check(m.has_routed(s,front.raid),"all three attacks actually routed")
