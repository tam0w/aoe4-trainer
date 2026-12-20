extends SceneTree
## Exercise held-out setups through the same selections and orders as the player.
const Variation = preload("res://src/scenario_variation.gd")
const Isolate = preload("res://src/isolate.gd")
const Army = preload("res://src/army_catalog.gd")
const Economy = preload("res://src/economy_catalog.gd")
const Camera = preload("res://src/camera_catalog.gd")
const Spec = preload("res://src/scenario_spec.gd")
const Sim = preload("res://src/practice.gd")
var s := Sim.new()
var checks := 0
var failures := 0
var m

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label)

func _init() -> void:
	var army := Army.definitions()
	var camera := Camera.definitions()
	var catalog := Economy.definitions()
	catalog.merge(army)
	catalog.merge(camera)
	var examples := Spec.examples()
	for source in catalog.values()+examples:
		var saved := JSON.stringify(source)
		check(Variation.apply(source,312,0)==source,"first round matches preview "+source.title)
		var fixed: Dictionary=source.duplicate(true)
		fixed.vary=false
		check(Variation.apply(fixed,99,3)==fixed,"fixed setup "+source.title)
		for n in [1,2,7,12]:
			var d := Variation.apply(source,42+n*104729,n)
			check(Spec.validate(d)=="" and d==Variation.apply(source,42+n*104729,n),"reproducible "+source.title)
		check(JSON.stringify(source)==saved,"original unmodified "+source.title)
		for i in source.goals.size():
			var single := Isolate.extract(source,i)
			check(not single.is_empty(),"extract "+source.goals[i].title)
			if single.is_empty(): continue
			var alternate := Variation.apply(single,63,1)
			check(Spec.validate(alternate)=="" and alternate.goals.size()==1,"valid alternate "+source.goals[i].title)
	var wounded := Isolate.extract(army[2],0)
	check(wounded.get("decision",false),"wounded rider repeat keeps decisions")
	for i in [0,1,2]:
		var isolated := Isolate.extract(army[7],i)
		check(isolated.units.any(func(u):return u.enemy and u.kind=="horseman"),"group exercise keeps nearby threat")
	var left := Variation.apply(examples[2],12,1)
	check("on the left" in left.goals[0].hint and left.units[1].x<left.units[0].x,"reinforcements and hint swap sides")
	var view := Variation.apply(examples[4],12,1)
	check("east" in view.goals[0].title and Vector2(view.goals[0].x,view.goals[0].y)==Sim.EAST,"bookmark and label change")
	var mixed := Variation.apply(catalog[12],12,1)
	check(mixed.units[4].kind!="knight" and mixed.goals[1].rule=="adapt","read cue before choosing counter")
	var siege := Variation.apply(army[10],12,1)
	check(siege.units[3].y>siege.units[3].ty and "southern" in siege.goals[1].title,"siege pressure swaps")
	var directions := {}
	for n in [0,1,2,4,7,11,19,41,67,130]:
		var raid := Variation.apply(examples[1],n,1)
		directions[signi(raid.units[2].y-raid.units[2].ty)]=true
		start(raid,n)
		s.tick(0.65)
		s.command("pick_all_infantry")
		intercept(0)
		s.tick(24)
		complete("approach",n)
		for id in [0,15,3]:
			var source: Dictionary=catalog[id]
			for i in source.goals.size():
				if source.goals[i].rule not in ["route","defend","hold"]: continue
				var d := Variation.apply(Isolate.extract(source,i),n,n%2)
				start(d,n)
				var point: Vector2 = m.tasks[0].point
				check(s.camera.distance_to(point)>1150,"camera starts off front %d/%d seed %d"%[id,i,n])
				if d.goals[0].rule!="hold":
					check(not m.attacks.is_empty() and m.event_location(s)==point,"latest attack jumps to the threatened front")
				if id==0 and i==5:
					s.tick(0.5)
					s.camera=point
					s.command("pick_all_military_on_screen")
					intercept(0)
					s.tick(30)
					complete("isolated counterattack",n)
		play_groups(army[7],n)
		play_sites(camera[0],n)
		if n in [0,1,2]: play_towns(catalog[11],n)
	check(directions.size()==2,"different raid routes")
	print("Scenario variation: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func start(d: Dictionary, n: int) -> void:
	s.setup(17,n,true,d)
	m=s.match_run

func at(t: float) -> void:
	s.tick(maxf(0,t-s.elapsed))

func intercept(index: int) -> void:
	var goal: Dictionary = m.scenario.design.goals[index]
	var enemy: Dictionary = s.units[m.scenario.squads[goal.subject][0]]
	s.command("squad_order_attack_move")
	s.order(m.tasks[index].point.lerp(enemy.pos,0.43))

func complete(label: String,n: int) -> void:
	var misses: Array=m.outcomes().filter(func(row):return row.state!="done")
	check(s.finished and misses.is_empty(),label+" seed "+str(n)+" "+str(misses))

func play_groups(source: Dictionary,n: int) -> void:
	var d := Variation.apply(source,n,0,true)
	check("east" in d.goals[2].title and d.goals[2].x>d.x and d.units[3].x>d.x,"recall target, cue and riders changed sides")
	start(d,n)
	s.tick(0.37)
	s.command("pick_all_infantry")
	s.command("hkgroup_set1")
	s.tick(0.8)
	s.command("pick_all_archers")
	s.command("hkgroup_add1")
	for i in [2,4]:
		at(d.goals[i+1].at+0.6)
		s.command("hkgroup_select"+str(d.goals[i].slot))
		s.command("squad_order_attack_move")
		s.order(Vector2(d.goals[i].x,d.goals[i].y))
	s.tick(30)
	complete("mirrored control groups",n)

func play_sites(source: Dictionary,n: int) -> void:
	var d := Variation.apply(source,n,0,true)
	check(d.goals[1].x==Sim.EAST.x and "East" in d.goals[1].title and d.goals[3].x==Sim.NORTH.x,"site order reversed")
	start(Isolate.extract(d,5),n)
	check(s.camera.distance_to(m.tasks[0].point)>1150 and m.event_location(s)==m.tasks[0].point,"alternate replay opens off the threatened site")
	start(d,n)
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	for i in [1,3]:
		at(d.goals[i].at+0.6)
		s.camera=m.tasks[i].point
		s.command("pick_all_monks_on_screen")
		s.order(s.camera)
		if i==1:
			s.command("pick_all_military_on_screen")
			intercept(2)
	at(d.goals[4].at+0.7)
	s.command("select_focus_capital")
	s.command("train_villager",true)
	s.command("pick_all_military_on_screen")
	intercept(4)
	at(d.goals[5].at+0.8)
	s.camera=m.event_location(s)
	s.command("pick_all_military_on_screen")
	intercept(5)
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(32)
	complete("alternate Sacred Sites",n)

func play_towns(source: Dictionary,n: int) -> void:
	var d := Variation.apply(source,n,0,true)
	check(d.y==source.y and d.units[1].y<d.y and d.goals[3].y<d.units[1].y,"expansion and mill move together")
	start(d,n)
	for batch in 2:
		s.command("select_all_town_centers")
		s.command("train_villager",true)
	for i in 2:
		s.command("pick_next_town")
		s.order(m.tasks[i+1].point)
	at(17)
	s.command("select_all_town_centers")
	for j in 8: s.command("train_villager")
	at(d.goals[3].at+0.4)
	s.select(m.scenario.squads[1])
	s.order(m.tasks[3].point)
	s.tick(27)
	complete("alternate expansion",n)
