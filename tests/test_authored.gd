extends SceneTree
## Run the editable short drills through the actual selection, movement,
## group, building and queue code, including fresh setup between repetitions.
const Spec := preload("res://src/scenario_spec.gd")
const Sim := preload("res://src/practice.gd")
const Arena := preload("res://src/arena.gd")
var examples := Spec.examples()
var s := Sim.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	printerr("FAIL ",label)

func _init() -> void:
	check(examples.size()==7,"all short drills available")
	for index in examples.size():
		var serialized := JSON.stringify(examples[index])
		var design: Dictionary = JSON.parse_string(serialized)
		var error := Spec.validate(design)
		check(error=="","valid shared file %s · %s"%[index,error])
		if error: continue
		s.setup(17,1,true,design)
		var initial := s.units.duplicate(true)
		s.tick(40)
		check(s.finished and s.match_run.done==0,"idle repetition %s earns no goals"%index)
		s.setup(17,1,true,design)
		check(initial==s.units and s.selected.is_empty() and s.elapsed==0 and s.match_run.scenario.metrics.is_empty(),"fresh repeat %s"%index)
		for seed_value in [0,2,8,49,112]:
			s.setup(17,seed_value,true,design)
			s.tick(0.5)
			play(index,seed_value)
			s.tick(40)
			check(s.finished and s.mistakes==0,"short drill %s seed %s · %s"%[index,seed_value,s.match_run.scenario.reason])
			check(s.result().metrics.has("First order"),"short drill %s measures an order"%index)
		check(design==examples[index],"play preserves shared design %s"%index)
	test_shortcuts()
	test_economy_alternates()
	test_schedule()
	test_combinations()
	test_validation()
	print("Editable drills: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func play(index: int,variant: int) -> void:
	match index:
		0:
			var injured: Array = s.units.filter(func(u): return not u.enemy and u.hp<0.5)
			s.select([injured[0].id])
			s.tick(0.3)
			s.order(Vector2(420,2350 if variant%2 else 1840))
			s.tick(0.5)
			check(not s.finished,"ordering a retreat alone cannot heal the rider")
			check(s.result().metrics.get("Selection")=="0.50 s" and s.result().metrics.get("First order")=="0.80 s","measure selection and command separately from travel")
		1:
			s.command("pick_all_infantry")
			s.command("squad_order_attack_move")
			s.order(Vector2(1370,2100))
			s.tick(1)
			check(not s.finished,"attack move must route the wave")
		2:
			var recruits: Array = s.units.filter(func(u): return u.kind=="archer" and u.id not in s.groups[1])
			s.select(recruits.map(func(u): return u.id))
			s.command("hkgroup_add1")
			check(s.groups[1].size()==7,"reinforcements preserve four veterans")
		3:
			s.command("pick_next_town")
			if not s.units[s.selected[0]].queue.is_empty(): s.command("pick_next_town")
			s.command("train_villager",true)
			s.tick(0.1)
			check(s.finished and s.match_run.count("train_villager")==0,"queue drills stop immediately after batch command")
		4:
			var a := Arena.new()
			a.sim=s
			a.views=s.match_run.scenario.bookmarks.duplicate()
			a.run_command("apply_camera_location_1")
			s.tick(0.1)
			check(s.camera==s.NORTH and s.match_run.active(1),"recall the authored bookmark and activate the next cue")
			a.run_command("select_focus_capital")
			check(s.camera==s.HOME,"focus command returns home")
			a.field.free()
			a.free()
		5:
			s.command("pick_all_idle_villagers")
			check(s.selected.is_empty(),"working miners are not idle")
			box_miners()
			if variant%2:
				s.command("villager_seek_shelter")
			else:
				s.command("general_garrison")
				s.order(s.units[0].pos,0)
			s.tick(0.1)
			check(not s.finished,"the entire crew must reach shelter")
		6:
			place_house(Vector2(1110,2100))

func box_miners() -> void:
	var a := Arena.new()
	a.sim=s
	a.settings={"smart_select":true}
	a.size=Vector2(1440,900)
	var camp: Dictionary=s.units.filter(func(u):return u.kind=="mining_camp")[0]
	var center: Vector2=camp.pos+Vector2(0,signf(s.camera.y-camp.pos.y)*115)
	a.anchor=a.screen(center-Vector2(176,160))
	a.pointer=a.screen(center+Vector2(176,160))
	a.select_end(false)
	check(s.selected.size()==3 and s.selected.all(func(id):return s.units[id].kind=="spearman"),"box hits the mixed guards first")
	s.command("pick_all_idle_military")
	s.order(Vector2(1360,2100))
	s.tick(1.95)
	a.select_end(false)
	check(s.selected.size()==5 and s.selected.all(func(id):return s.units[id].kind=="villager"),"after separating the guards the same box reaches all five miners")
	a.field.free()
	a.free()

func place_house(p: Vector2) -> void:
	s.select([0])
	s.command("select_inline_menu_1")
	s.command("build_house")
	s.order(p)

func test_economy_alternates() -> void:
	var variation=preload("res://src/scenario_variation.gd")
	for index in [3,5,6]:
		for n in [0,1,2,3,4,5,6,7,8,9]:
			var d: Dictionary=variation.apply(examples[index],n,1)
			s.setup(17+index,n,true,d)
			s.tick(0.55)
			match index:
				3:
					var entries: Array=preload("res://src/production_bar.gd").new().entries(s)
					check(entries.size()==2 and entries[0].item=="" and not entries[1].item.is_empty(),"idle queue changes sides and is visible")
					check(s.safety.capacity(s,0)==15 and s.safety.capacity(s,1)==8,"capital and expansion capacities")
					play(index,n)
				5: play(index,n)
				6:
					check(d.goals[0].y!=2100,"house placement moved")
					place_house(Vector2(d.goals[0].x,d.goals[0].y))
			s.tick(10)
			check(s.finished and not s.mistakes,"alternate drill %s seed %s"%[index,n])

func test_shortcuts() -> void:
	s.setup(17,1,true,examples[3])
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(7)
	check(s.mistakes==1,"blanket production splits the requested batch")
	for bell in [false,true]:
		s.setup(17,1,true,examples[5])
		s.command("select_focus_capital" if bell else "pick_all_villagers")
		s.command("ability_town_bell" if bell else "villager_seek_shelter")
		s.tick(8)
		check(s.mistakes==1 and s.match_run.scenario.states[0].feedback=="Other workers left their jobs","woodline cannot be abandoned")
	s.setup(17,1,true,examples[6])
	s.command("pick_all_villagers")
	s.command("select_inline_menu_1")
	s.command("build_house")
	s.order(Vector2(1110,2100))
	s.tick(9)
	check(s.mistakes==1 and s.match_run.scenario.reason=="Too many builders pulled from work","overpulling the whole crew fails")
	s.setup(17,1,true,examples[6])
	place_house(Vector2(1110,2100))
	s.command("squad_order_stop")
	s.tick(9)
	check(s.mistakes==1,"a blueprint without a builder cannot complete a house")
	s.setup(17,6,true,examples[0])
	s.command("pick_all_cavalry")
	s.order(Vector2(380,2100))
	s.tick(9.1)
	check(s.mistakes==1,"no mass retreat")
	var displaced: Dictionary = examples[0].duplicate(true)
	displaced.units[0].spread=600
	s.setup(17,8,true,displaced)
	s.select([0])
	s.order(s.units[0].pos)
	s.tick(9.1)
	check(s.mistakes==1,"no credit for standing still at a randomized spawn")
	s.setup(17,1,true,examples[1])
	s.command("pick_all_infantry")
	s.order(Vector2(350,3000))
	s.tick(22)
	check(s.mistakes==1 and s.match_run.scenario.reason=="Raid broke through","an unrelated order cannot defend the camp")
	s.setup(17,1,true,examples[2])
	s.command("pick_all_archers")
	s.command("hkgroup_set1")
	s.tick(8)
	check(s.mistakes==1,"replacing a group cannot imitate adding")
	s.setup(17,1,true,examples[3])
	s.command("select_all_town_centers")
	s.command("train_scout")
	s.command("train_villager",true)
	s.tick(1)
	check(s.mistakes==1,"queue spam cannot hide a wrong unit")
	s.setup(17,1,true,examples[4])
	s.command("select_focus_capital")
	s.command("apply_camera_location_1")
	s.tick(6)
	check(s.finished and s.mistakes==2,"wrong camera location fails the visit and its dependent return")
	s.setup(17,1,true,examples[5])
	s.select([1,2,3,4])
	s.command("villager_seek_shelter")
	s.tick(8)
	check(s.mistakes==1,"partial garrison misses")
	s.setup(17,1,true,examples[6])
	place_house(Vector2(1600,2100))
	s.tick(9)
	check(s.mistakes==1,"placement outside the requested plot misses")

func test_schedule() -> void:
	var squad := Spec.unit("knight",900,2100,3)
	squad.at=3
	var attack := Spec.goal("attack","Attack move",0,6)
	attack.at=3
	var hold := Spec.goal("hold","Hold the road",0,8)
	hold.merge({"after":0,"at":1,"x":1350,"hold":2},true)
	var d := Spec.create("Road","",[squad],[attack,hold])
	check(Spec.validate(d)=="","scheduled squad, command and dependent hold")
	s.setup(17,23,true,d)
	s.tick(2.9)
	check(s.units.is_empty() and s.match_run.current().is_empty(),"delayed deployment stays off the field")
	s.tick(0.2)
	s.command("pick_all_cavalry")
	s.order(Vector2(1170,2100))
	s.tick(0.1)
	check(s.match_run.active(0),"normal movement cannot fake attack move")
	s.command("squad_order_attack_move")
	s.order(Vector2(1150,2100))
	s.tick(0.5)
	check(not s.match_run.active(1),"relative delay starts at completion")
	s.tick(0.6)
	check(s.match_run.active(1),"dependent goal opens on time")
	s.order(Vector2(1350,2100))
	s.tick(2.1)
	check(not s.finished,"travel is excluded from hold time")
	s.tick(3)
	check(s.finished and s.mistakes==0,"valid movement and hold succeed")

func test_combinations() -> void:
	var tc := Spec.unit("town_center",900,2100)
	var stable := Spec.unit("stable",1150,2100)
	var first := Spec.goal("queue","Queue one villager")
	var second := Spec.goal("produce","Train one knight")
	second.key="produce_knight"
	var d := Spec.create("Mixed queues","",[tc,stable],[first,second])
	check(Spec.validate(d)=="","parallel objectives validate")
	s.setup(17,1,true,d)
	s.command("pick_all_stables")
	s.command("produce_knight")
	s.command("select_all_town_centers")
	s.command("train_villager")
	s.tick(2)
	check(s.match_run.done==1 and s.match_run.active(1),"a second requested item is allowed and must finish")
	s.tick(3)
	check(s.finished and s.mistakes==0,"parallel production completes")
	first.at=2
	s.setup(17,1,true,Spec.create("Timed queue","",[tc],[first]))
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(5)
	check(s.match_run.active(0),"batch queued before the cue earns no credit")
	s.command("train_villager")
	s.tick(0.2)
	check(s.finished and s.mistakes==0,"new queue order after the cue earns credit")

func test_validation() -> void:
	for invalid in [null,[],{},{"version":2},JSON.parse_string('{"version":1,"units":[],"goals":[]}')]:
		check(Spec.validate(invalid)!="","malformed data rejected")
	var d: Dictionary = examples[0].duplicate(true)
	for patch in [{"kind":"unknown"},{"count":17},{"x":-1},{"x":2.5},{"y":INF},{"at":20},{"hp":100},{"enemy":true}]:
		var broken := d.duplicate(true)
		broken.units[0].merge(patch,true)
		check(Spec.validate(broken)!="","invalid row rejected %s"%[patch])
	for patch in [{"rule":"unknown"},{"limit":0},{"subject":33},{"after":0},{"radius":-1},{"title":"a\nb"}]:
		var broken := d.duplicate(true)
		broken.goals[0].merge(patch,true)
		check(Spec.validate(broken)!="","invalid goal rejected %s"%[patch])
	var too_many := d.duplicate(true)
	too_many.units.append_array(Array(range(40)))
	check(Spec.validate(too_many)!="","bounded placement count")
	var invalid_raid: Dictionary = examples[1].duplicate(true)
	invalid_raid.units[2].hp=30
	check(Spec.validate(invalid_raid)!="","raiders cannot start below their retreat threshold")
