extends SceneTree
## Exercise the published, round-tripped definitions with ordinary selections,
## key commands, orders and simulation time. No mutations of the battle state.
const Catalog := preload("res://src/army_catalog.gd")
const Spec := preload("res://src/scenario_spec.gd")
const Sim := preload("res://src/practice.gd")
var checks := 0
var failures := 0
var s := Sim.new()
var designs := Catalog.definitions()

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label)

func _init() -> void:
	for id in [2,3,7,9,10,16,24]:
		var design: Dictionary = JSON.parse_string(JSON.stringify(designs[id]))
		var error := Spec.validate(design)
		check(error.is_empty(),"scenario %s validation %s"%[id,error])
		if error: continue
		s.setup(17,13,true,design)
		s.tick(80)
		check(s.finished and s.match_run.done==0,"idle play cannot pass any goal in %s"%id)
		for seed_value in [0,3,12,41,853]:
			s.setup(17,seed_value,true,design)
			s.tick(0.4)
			match id:
				2: knights()
				3: fronts()
				7: groups()
				9: recruits()
				10: escort()
				16: split()
				24: fleet()
			s.tick(60)
			var misses: Array = s.match_run.outcomes().filter(func(o): return o.state!="done")
			check(s.finished and misses.is_empty(),"scenario %s seed %s %s %s"%[id,seed_value,s.match_run.scenario.reason,misses])
			for row in design.units.size():
				if design.units[row].enemy:
					check(s.match_run.has_routed(s,s.match_run.scenario.squads[row]),"wave %s in %s routed, seed %s"%[row,id,seed_value])
	test_failures()
	test_group_routes()
	test_defense_credit()
	test_recovery()
	test_mixed_squads()
	print("Editable army scenarios: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func send(key: String,p: Vector2) -> void:
	s.command(key)
	s.command("squad_order_attack_move")
	s.order(p)

func fleet() -> void:
	s.command("pick_all_naval_military")
	check(s.selected.size()==3,"select galleys without civilian ships")
	s.command("hkgroup_set1")
	s.tick(0.25)
	s.command("hkgroup_select2")
	s.command("produce_galley")
	s.tick(0.25)
	s.command("hkgroup_select1")
	s.order(Vector2(2580,2100))

func knights() -> void:
	var wounded: Array = s.units.filter(func(u): return u.kind=="knight" and u.hp<0.5)
	s.select([wounded[0].id])
	s.order(Vector2(490,2210))
	s.tick(0.4)
	s.command("pick_all_cavalry")
	s.select([wounded[0].id],true)
	s.command("squad_order_attack_move")
	s.order(Vector2(1510,2100))
	s.command("pick_all_stables")
	s.command("produce_knight")
	s.command("produce_knight")

func fronts() -> void:
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	send("pick_all_archers_on_screen",Vector2(2770,850))
	s.tick(3.5)
	send("pick_all_cavalry",Vector2(2850,2750))
	s.tick(13)
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(2)
	s.camera=s.HOME
	send("pick_all_infantry_on_screen",Vector2(1280,2100))
	s.tick(5)
	var counter: Vector2 = s.match_run.scenario.destinations[7]
	s.camera=counter
	var source: Vector2=s.match_run.scenario.origins[7]
	send("pick_all_military_on_screen",counter.lerp(source,0.35))

func groups() -> void:
	s.command("pick_all_infantry")
	s.command("hkgroup_set1")
	s.tick(0.8)
	s.command("pick_all_archers")
	s.command("hkgroup_add1")
	s.tick(1.5)
	send("hkgroup_select1",Vector2(960,2100))
	s.tick(6)
	send("hkgroup_select2",Vector2(2260,2100))

func recruits() -> void:
	for flank in 2:
		var slot := flank+1
		var arrivals: Array = s.units.filter(func(u): return not u.enemy and u.pos.y>2300 and not u.id in s.groups[slot] and u.kind==("archer" if flank==0 else "spearman"))
		s.select(arrivals.map(func(u): return u.id))
		s.command("hkgroup_add%d"%slot)
		s.tick(0.6)
		send("hkgroup_select%d"%slot,Vector2(920 if flank==0 else 2130,2110))
		s.tick(5.8)

func escort() -> void:
	s.command("pick_all_siege")
	s.order(Vector2(1580,2100))
	send("hkgroup_select2",Vector2(1320,1640))
	s.tick(2.0)
	send("hkgroup_select1",Vector2(1560,2100))
	s.tick(6.5)
	send("hkgroup_select2",Vector2(1640,2450))

func split() -> void:
	send("pick_all_archers",Vector2(1080,2100))
	s.tick(0.6)
	send("pick_all_infantry",Vector2(2600,2100))
	s.tick(5.8)
	var target: Vector2 = s.match_run.scenario.destinations[5]
	send("pick_all_cavalry",target.lerp(Vector2(1840,1220),0.45))

func test_failures() -> void:
	s.setup(17,30,true,designs[2])
	s.command("pick_all_cavalry")
	s.order(Vector2(370,2100))
	s.tick(9.1)
	check(s.match_run.tasks[0].state=="missed","pulling the whole army is not a solo extraction")
	s.setup(17,30,true,designs[9])
	s.command("pick_all_archers")
	s.command("hkgroup_set1")
	s.tick(11)
	check(s.match_run.tasks[0].state=="missed","replacing the group skips reinforcement practice")
	s.setup(17,30,true,designs[9])
	var new_archers: Array = s.units.filter(func(u): return u.kind=="archer" and u.id not in s.groups[1])
	s.select(new_archers.map(func(u): return u.id))
	s.command("hkgroup_add1")
	s.tick(0.5)
	s.command("hkgroup_set1")
	send("hkgroup_select1",Vector2(910,2100))
	s.tick(10)
	check(s.match_run.tasks[0].state=="done" and s.match_run.tasks[1].state=="missed","recalling only recruits loses credit for deployment")
	s.setup(17,30,true,designs[10])
	s.command("pick_all_siege")
	s.order(Vector2(1580,2100))
	s.tick(30)
	check(s.match_run.tasks[0].state=="missed","rushing unguarded siege across the finish cannot pass")
	s.setup(17,30,true,designs[7])
	s.command("pick_all_infantry")
	s.command("hkgroup_set1")
	s.tick(0.5)
	s.command("pick_all_archers")
	s.command("hkgroup_add1")
	s.tick(0.5)
	s.order(Vector2(970,2100))
	s.tick(10)
	check(s.match_run.tasks[2].state=="missed","ordering the current selection cannot fake a group recall")
	s.setup(17,30,true,designs[3])
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(25)
	check(s.match_run.tasks[1].state=="missed","one early batch leaves too much Town Center idle time")
	s.setup(17,30,true,designs[16])
	send("pick_all_military",Vector2(1000,2100))
	s.tick(24)
	check(s.match_run.tasks[0].state=="done" and s.match_run.tasks[1].state=="missed","one army on one side earns only that defense")
	s.setup(17,30,true,designs[16])
	s.command("pick_all_archers")
	s.order(Vector2(1340,2100))
	s.tick(6.1)
	check(s.match_run.scenario.destinations[5]==Vector2(2340,2100),"reserve wave follows the weaker side")

func test_group_routes() -> void:
	var solo := preload("res://src/isolate.gd").extract(designs[7],2)
	for seed_value in [0,1,2,3,4,5,6,7,8,9]:
		s.setup(17,seed_value,true,solo)
		s.tick(0.6)
		s.command("hkgroup_select1")
		s.tick(0.2)
		s.order(s.camera+Vector2(520,0))
		s.tick(0.3)
		var st: Dictionary=s.match_run.scenario.states[0]
		check(not s.finished and st.time<0 and st.corrections==1,"wrong direction cannot earn a response, seed %s"%seed_value)
		s.order(s.camera-Vector2(640,0))
		s.tick(0.1)
		check(s.finished and s.mistakes==0 and st.feedback!="" and is_equal_approx(st.time,1.1),"correct route beyond front keeps correction, seed %s"%seed_value)
	# A type-selection shortcut cannot complete a failed group recall.
	s.setup(7,2,true,designs[7])
	s.command("pick_all_infantry")
	s.command("hkgroup_set1")
	s.tick(0.5)
	s.command("pick_all_archers")
	s.command("hkgroup_add1")
	s.tick(1.9)
	send("hkgroup_select1",Vector2(1930,2100))
	s.tick(0.25)
	s.command("pick_all_infantry")
	s.command("squad_order_attack_move")
	s.order(Vector2(960,2100))
	s.tick(10)
	check(s.match_run.tasks[2].state=="missed" and s.match_run.scenario.states[2].time<0,"fresh selection cannot rescue a misdirected group order")
	# Removing one recruit from the selection should give actionable feedback.
	s.setup(9,2,true,designs[9])
	var recruits: Array=s.match_run.scenario.squads[2]
	s.select(recruits.slice(1))
	s.command("hkgroup_add1")
	s.tick(0.2)
	s.select(recruits)
	s.command("hkgroup_add1")
	s.tick(0.1)
	var result: Dictionary=s.match_run.scenario.states[0]
	check(result.done and result.corrections==1 and result.feedback=="Missed 1 unit" and is_equal_approx(result.selected,0.2),"missing recruit can be corrected and explained")

func test_defense_credit() -> void:
	for seed_value in [0,4,7]:
		for misclick in [false,true]:
			s.setup(17,seed_value,true,Spec.examples()[1])
			s.tick(0.3)
			s.command("pick_all_infantry")
			s.tick(0.2)
			if misclick: s.order(Vector2(430,2530))
			s.tick(1.4)
			var rules=s.match_run.scenario
			check(rules.response_time<0,"order away from the fight has no timing credit")
			s.command("squad_order_attack_move")
			s.tick(0.16)
			s.order(Vector2(1230,2100))
			s.tick(0.2)
			check(rules.response_time<0,"wait for actual contact before reporting the order")
			s.tick(23)
			check(s.finished and s.mistakes==0 and rules.metrics.get("First order")=="2.03 s" and rules.metrics.get("Selection")=="0.30 s","record the order that led to contact, excluding travel")
			check(rules.states[0].corrections==int(misclick) and (not misclick or rules.states[0].feedback!=""),"retain the extra order in review")
	s.setup(16,3,true,designs[16])
	send("pick_all_archers",Vector2(1080,2100))
	s.tick(5.5)
	var states: Array=s.match_run.scenario.states
	check(states[0].time>=0 and states[1].time<0 and states[1].selected<0 and states[1].corrections==0,"dispatch to one front does not count on the other")

func test_recovery() -> void:
	s.setup(17,5,true,Spec.examples()[0])
	var rules=s.match_run.scenario
	s.tick(0.5)
	s.select([0])
	s.order(Vector2(390,2100))
	s.tick(0.2)
	check(is_equal_approx(rules.response_time,0.5),"initial valid pull recorded")
	s.command("pick_all_cavalry")
	s.order(Vector2(390,2100))
	s.tick(0.2)
	check(rules.response_time<0 and not rules.metrics.has("First order"),"mass retreat invalidates earlier time")
	s.select([0])
	s.order(Vector2(390,2100))
	s.tick(2.1)
	check(not s.finished,"reselecting the wounded rider leaves the rest exposed")
	s.command("pick_all_cavalry")
	s.select([0],true)
	s.command("squad_order_attack_move")
	s.order(Vector2(1250,2100))
	s.tick(1.0)
	check(s.finished and s.mistakes==0 and rules.states[0].corrections==1 and is_equal_approx(rules.response_time,0.9),"correcting the healthy riders completes the retreat with a correction")

func test_mixed_squads() -> void:
	# A single broad selection followed by an attack-move used to solve
	# every isolated defense, including the one meant for a reserve.
	var iso=preload("res://src/isolate.gd")
	var variation=preload("res://src/scenario_variation.gd")
	var cases:=designs.duplicate()
	cases[18]=Spec.examples()[1]
	for id in cases:
		var source: Dictionary=cases[id]
		for i in source.goals.size():
			if source.goals[i].rule not in ["defend","route","escort"]: continue
			var base: Dictionary=iso.extract(source,i)
			for n in [0,1]:
				var d: Dictionary=variation.apply(base,n,n)
				s.setup(17,n,true,d)
				var m=s.match_run
				s.tick(0.8)
				var g: Dictionary=d.goals[0]
				var target: Vector2=m.tasks[0].point
				if g.rule!="escort": target=target.lerp(m.scenario.origins[g.subject],0.43)
				send("pick_all_military",target)
				s.tick(g.limit+0.25)
				check(m.missed==1 and m.done==0,"sending every unit fails %d / %d / %d"%[id,i,n])
	# A quick correction may still save the post. Take one of three
	# guards on the interception, leaving the other two behind.
	s.setup(17,3,true,cases[18])
	s.tick(0.6)
	send("pick_all_military",Vector2(1320,2100))
	s.tick(0.85)
	s.command("hkgroup_select3")
	s.select([s.groups[3][0]],true)
	s.order(Vector2(535,2280))
	s.tick(22)
	check(s.match_run.done==1,"correct a broad attack before the flank is lost")
	s.setup(17,3,true,Spec.examples()[0])
	s.select([0])
	s.order(Vector2(1650,2100))
	s.tick(10)
	check(s.match_run.missed==1 and s.match_run.scenario.response_time<0,"charging through the attackers is not a withdrawal")
	s.setup(17,3,true,Spec.examples()[2])
	s.select(s.units.filter(func(u):return u.id not in s.groups[1]).map(func(u):return u.id))
	s.command("hkgroup_add1")
	s.tick(8)
	check(s.match_run.missed==1,"sweeping infantry into the archer group does not pass")
