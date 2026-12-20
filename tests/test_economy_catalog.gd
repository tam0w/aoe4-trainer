extends SceneTree
## Run only player commands against serialized designs, with no direct state edits.
const Sim := preload("res://src/practice.gd")
const Spec := preload("res://src/scenario_spec.gd")
const Catalog := preload("res://src/economy_catalog.gd")
var s := Sim.new()
var m
var design: Dictionary
var checks := 0
var failures := 0
var variant := 0
var designs := Catalog.definitions()

func check(ok: bool,message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	print("FAIL ",message," drill=",s.scenario," seed=",variant," t=",s.elapsed," ",m.outcomes())

func start(index: int,n: int) -> void:
	variant=n
	design=JSON.parse_string(JSON.stringify(designs[index]))
	var error := Spec.validate(design)
	if error:
		printerr("FAIL ",index," invalid design ",error)
		quit(1)
		return
	s.setup(index,n,true,design)
	m=s.match_run

func at(time: float) -> void:
	s.tick(maxf(0.0,time-s.elapsed))

func train(key: String,count := 1,point := Vector2.INF) -> void:
	s.command(Sim.BUILDING_KEYS[Sim.TRAIN[key]])
	if point.is_finite(): s.order(point)
	for i in count: s.command(key)
	s.tick(0.2)

func build(kind: String,point: Vector2,selected := false) -> void:
	if not selected: s.command("pick_next_idle_worker")
	if kind.begins_with("landmark"):
		s.command("ability_age_up")
		s.command(kind)
	else:
		s.command("select_inline_menu_1" if kind in Sim.AGE_ONE else "select_inline_menu_2")
		s.command("build_"+kind)
	var n := s.units.size()
	s.order(point)
	check(s.units.size()==n+1,"place "+kind)
	s.tick(0.3)

func charge(i: int) -> void:
	# Waiting at the rally can leave a ranged enemy outside the guards'
	# leash. Take the fight to their formation.
	s.command("pick_all_cavalry")
	s.command("squad_order_attack_move")
	s.order(m.tasks[i].point+Vector2(450,0))

func play(index: int) -> void:
	match index:
		1:
			train("train_villager",5)
			train("produce_archer",4,m.tasks[1].point)
			at(11.5)
			train("train_spearman",4,m.tasks[2].point)
			check(m.active(1),"must stop raiders before credit")
			at(14)
			train("train_villager",3)
		4:
			build("lumber_camp",m.tasks[0].point)
			build("mining_camp",m.tasks[1].point)
			at(7.3)
			build("outpost",m.tasks[2].point+Vector2(0,160))
			var tower: int = s.units.back().id
			s.select(m.near(s,m.tasks[2].point,250,["villager"])+s.selected)
			s.order(s.units[tower].pos,tower)
			build("barracks",Vector2(1150,1900))
			at(15.2)
			train("train_spearman",4,m.tasks[3].point)
			at(30)
			s.command("return_villagers_to_work")
		5:
			train("tech_upgrade_horseman")
			train("tech_upgrade_ranged_armor")
			at(5.3)
			train("tech_upgrade_melee_damage")
			train("produce_horseman",4,m.tasks[2].point)
			at(21)
			charge(2)
		6:
			train("train_villager",5)
			build("landmark_1",m.tasks[0].point)
			check(m.active(0),"builder must arrive")
			build("stable",m.tasks[2].point)
			at(7)
			build("landmark_2",m.tasks[3].point)
			train("produce_knight",3,m.tasks[5].point)
			at(17)
			train("train_villager",3)
			at(27)
			charge(5)
		11:
			train("train_villager",10)
			for i in 2:
				s.command("pick_next_town")
				s.order(m.tasks[i+1].point)
			at(17)
			train("train_villager",8)
			at(25.4)
			s.select([m.scenario.squads[1][0]])
			s.order(m.tasks[3].point)
		12:
			train("train_spearman",4,m.tasks[0].point)
			at(11.4)
			check(s.units[m.scenario.squads[5][0]].kind=="archer","adaptive raid counters spearmen")
			train("produce_horseman",4,m.tasks[1].point)
			at(26.2)
			# Leave cavalry defending the west. Pull spearmen behind the
			# archers so the new counter gets to engage in the east.
			s.command("pick_all_infantry")
			s.order(Vector2(900,2000))
			train("produce_archer",4,m.tasks[2].point)
		13:
			check(s.blocked(),"starts blocked")
			build("house",Vector2(1120,2020))
			train("train_villager",4)
			train("train_spearman",4)
			build("house",Vector2(1220,2250))
		14:
			for i in 3:
				at(m.tasks[i].opens+0.8)
				var group: Dictionary=design.units[design.goals[i].subject]
				s.select(m.near(s,Vector2(group.x,group.y),185,["villager"]))
				build(design.goals[i].key,m.tasks[i].point,true)
			check(s.worker_seconds_lost==0,"no idle time while the other crews work")

func _init() -> void:
	for index in designs:
		start(index,14)
		s.tick(190)
		check(s.finished and m.done==0,"no idle progress")
		for n in [1,6,7,13,34]:
			start(index,n)
			var saved := JSON.stringify(design)
			play(index)
			s.tick(90)
			check(s.finished and not m.missed and m.done==design.goals.size(),"all goals via commands")
			check(saved==JSON.stringify(design),"design remains reusable")
	start(1,3)
	train("train_villager",5)
	at(25)
	check(m.tasks[0].state=="missed","a single batch leaves a production gap")
	start(4,5)
	build("lumber_camp",m.tasks[0].point)
	at(7.3)
	build("outpost",m.tasks[2].point+Vector2(0,160))
	at(39)
	check(m.tasks[2].state=="missed","unmanned outpost cannot drive off a raid")
	start(4,5)
	build("lumber_camp",m.tasks[0].point)
	at(8)
	s.command("pick_all_villagers")
	s.order(s.HOME)
	at(39)
	check(m.tasks[2].state=="missed","evacuation alone leaves the camp empty")
	start(4,5)
	build("lumber_camp",m.tasks[0].point)
	at(8)
	s.command("pick_all_villagers")
	s.order(s.HOME)
	at(29)
	check(m.active(2) and m.tasks[2].title.begins_with("Return workers"),"recovery prompt after evacuation")
	s.command("pick_next_idle_worker")
	s.order(m.tasks[2].point)
	at(39)
	check(m.tasks[2].state=="done","replacing the crew at the protected camp counts")
	start(5,3)
	train("tech_upgrade_melee_armor")
	train("tech_upgrade_ranged_armor")
	s.tick(10)
	check(m.tasks[1].state=="missed","first upgrade matters")
	start(6,5)
	build("landmark_1",m.tasks[0].point)
	s.command("pick_all_villagers")
	s.order(s.HOME)
	at(16)
	check(m.tasks[0].state=="missed","abandoned landmark")
	start(11,3)
	train("train_villager",10,m.tasks[1].point)
	at(26)
	check(m.tasks[2].state=="missed","villagers from one rally cannot staff both camps")
	start(12,1)
	train("produce_archer",3,m.tasks[0].point)
	at(12)
	check(s.units[m.scenario.squads[5][0]].kind=="horseman","production changes the next attack")
	at(28)
	check(m.tasks[0].state=="missed","wrong counter cannot pass")
	start(13,21)
	build("house",Vector2(1120,2020))
	train("train_villager",4)
	train("train_spearman",4)
	at(25)
	check(m.tasks[0].state=="missed","a second block costs credit")
	start(14,7)
	s.command("pick_all_idle_villagers")
	check(s.selected.is_empty(),"relocation starts with active crews")
	s.select([1])
	build("lumber_camp",m.tasks[0].point,true)
	at(21)
	check(m.tasks[0].state=="missed","one worker cannot replace the entire crew")
	food_checks()
	deployment_checks()
	pressure_checks()
	print("Editable economy drills: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func food_checks() -> void:
	for index in [1,6,11]:
		start(index,17)
		var towns := 2 if index==11 else 1
		check(s.villager_budget()==5*towns and s.villager_refill()==4,"one batch per town initially")
		s.command("select_all_town_centers")
		for n in 4: s.command("train_villager",true)
		check(s.villager_budget()==0 and s.feedback.begins_with("Need food"),"cannot bank ten villagers per town")
		at(3.9)
		check(s.villager_budget()==0 and s.villager_refill()==1,"time to food delivery")
		at(4.1)
		check(s.villager_budget()==towns,"training a villager cannot refund food")
		s.command("train_villager",true)
		check(s.villager_budget()==0 and s.feedback.begins_with("Queued"),"partial batch spends only available food")
		s.cancel_queued(0)
		check(s.villager_budget()==1,"single cancellation refunds the cost")
		s.command("train_villager")
		s.command("cancel_all_production_items")
		check(s.villager_budget()==5*towns,"batch cancellation retains cost of finished villagers")
		start(index,17)
		train("train_villager",10*towns)
		at(26)
		check(m.tasks[1 if index==6 else 0].state=="missed","front-loading fails sustained training")
	s.setup(8,3,false)
	check(s.villager_budget()==-1 and s.villager_refill()==-1,"restart clears the training budget")
	s.setup(17,3,true,Spec.examples()[3])
	check(s.villager_budget()==-1,"single-action queues stay unlimited")

func deployment_checks() -> void:
	start(12,88)
	play(12)
	at(56)
	check(m.done==4,"both west and east counters must fight")
	check(m.scenario.states[3].time<0,"automatic protection of a later wave is not instant player input")
	start(12,3)
	train("train_spearman",2,Vector2(430,2400))
	at(1)
	check(m.scenario.states[0].time<0,"training for the wrong front earns no time")
	s.command("cancel_all_production_items")
	at(2)
	train("train_spearman",4)
	at(3)
	s.order(m.tasks[0].point)
	at(26)
	check(m.tasks[0].state=="done" and is_equal_approx(m.scenario.states[0].time,3.0),"response uses corrected rally time")

func pressure_checks() -> void:
	var isolate=preload("res://src/isolate.gd")
	var variation=preload("res://src/scenario_variation.gd")
	for i in 3:
		var d: Dictionary=isolate.extract(designs[14],i)
		s.setup(14,5,true,d)
		m=s.match_run
		s.command("pick_all_idle_villagers")
		check(s.selected.is_empty(),"other crews keep gathering in isolation")
		s.command("pick_all_villagers")
		build(d.goals[0].key,m.tasks[0].point,true)
		at(24)
		check(m.missed==1 and m.scenario.states[0].feedback=="Other workers left their jobs","pulling the entire economy cannot count")
	for i in [1,2]:
		var d: Dictionary=isolate.extract(designs[13],i)
		s.setup(13,2,true,d)
		m=s.match_run
		check(s.blocked(),"isolated production starts with a stalled queue")
		train(d.goals[0].key,6)
		at(38)
		check(m.missed==1,"queueing without housing cannot earn credit")
		var staffing: Dictionary=isolate.extract(designs[11],i)
		s.setup(11,2,true,staffing)
		m=s.match_run
		train("train_villager",10,m.tasks[0].point)
		at(30)
		check(m.missed==1 and m.scenario.states[0].feedback=="Both Town Centers rallied to one camp","mass rally fails even when the target camp fills")
	for i in [1,3]:
		var d: Dictionary=variation.apply(isolate.extract(designs[5],i),317,1)
		var key: String=d.goals[0].key
		check(key!=designs[5].goals[i].key,"read the new armor or weapon requirement")
		s.setup(5,7,true,d)
		m=s.match_run
		train(key)
		at(20)
		check(m.done==1,"correct research for an alternate army")
		s.setup(5,7,true,d)
		m=s.match_run
		train(designs[5].goals[i].key)
		at(20)
		check(m.missed==1,"the original upgrade is wrong for the alternate army")
	var opponents: Dictionary={}
	var responses: Dictionary={"knight":"train_spearman","horseman":"train_spearman","archer":"produce_horseman",
		"crossbowman":"produce_horseman","manatarms":"produce_crossbowman","spearman":"produce_archer"}
	for n in 12:
		var d: Dictionary=variation.apply(isolate.extract(designs[12],1),n,1)
		s.setup(12,n,true,d)
		m=s.match_run
		var enemy: Dictionary=s.units[m.scenario.squads[d.goals[0].subject][0]]
		opponents[enemy.kind]=true
		check(enemy.kind==d.units[d.goals[0].subject].kind,"first wave with no prior production uses the actual rolled opponent")
		at(0.8)
		train(responses[enemy.kind],5,m.tasks[0].point)
		at(17)
		s.command("pick_all_military")
		s.command("squad_order_attack_move")
		s.order(m.tasks[0].point.lerp(enemy.retreat,0.43))
		at(30)
		check(m.done==1 and m.scenario.states[0].get("counter_hits",{}).size()>=2,"the right counter reaches most of the wave")
	check(opponents.size()>=4 and opponents.has("manatarms"),"counter practice rotates light and armored opponents")
