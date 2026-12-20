extends SceneTree
const Sim = preload("res://src/practice.gd")
const Isolate = preload("res://src/isolate.gd")
const Spec = preload("res://src/scenario_spec.gd")
const Camera = preload("res://src/camera_catalog.gd")
const Army = preload("res://src/army_catalog.gd")
const Economy = preload("res://src/economy_catalog.gd")
var s := Sim.new()
var m
var checks := 0
var failures := 0
var label := ""

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," · ",message)

func _init() -> void:
	var all: Dictionary = Camera.definitions()
	all.merge(Army.definitions())
	all.merge(Economy.definitions())
	var designs: Array = all.values()+Spec.examples()
	check(designs.size()==38,"catalog size")
	var args := OS.get_cmdline_user_args()
	var variant := 7 if args.is_empty() else int(args[0])
	var total := 0
	for source in designs:
		var saved := JSON.stringify(source)
		for i in source.goals.size():
			total+=1
			label=source.title+" / "+source.goals[i].title
			var d := Isolate.extract(source,i)
			if not args.is_empty(): d=preload("res://src/scenario_variation.gd").apply(d,variant,1)
			check(not d.is_empty(),"extract")
			if d.is_empty(): continue
			var copy = JSON.parse_string(JSON.stringify(d))
			var error := Spec.validate(copy)
			check(error=="" and d==copy,"portable design "+error)
			if error!="": continue
			var g: Dictionary = d.goals[0]
			check(d.repeats==5 and d.goals.size()==1 and g.at==0 and g.after==-1,"one immediate goal and five attempts")
			if g.rule=="scout" and g.get("precise",false):
				check(g.rule==source.goals[i].rule and g.limit<source.goals[i].limit,"single crossing deadline")
			else:
				check(g.rule==source.goals[i].rule and g.limit==source.goals[i].limit,"mechanic and time preserved")
			if d.get("lethal",false):
				check(d.units.size()==source.units.size(),"live opponents retained")
			else: check(d.units.all(func(u): return u.at==0) and d.units.filter(func(u): return u.enemy).size()<=1,"no extra waves")
			check(JSON.stringify(source)==saved,"original unchanged")
			s.setup(8,variant,true,copy)
			m=s.match_run
			s.tick(g.limit+0.25)
			check(s.finished and m.missed==1 and m.done==0,"doing nothing never passes")
			s.setup(8,variant,true,copy)
			m=s.match_run
			play(g)
			s.tick(g.limit+0.25)
			check(s.finished and m.done==1 and m.missed==0,"win with normal orders "+str(m.outcomes()))
			check(copy==d and JSON.stringify(source)==saved,"play cannot mutate either design")
	additional(all)
	print("Isolated moments: %d designs, %d goals, %d checks, %d failures"%[designs.size(),total,checks,failures])
	quit(int(failures>0))

func train(key: String, count: int, rally := Vector2.INF) -> void:
	s.command(Sim.BUILDING_KEYS[Sim.TRAIN[key]])
	if rally.is_finite(): s.order(rally)
	for n in count: s.command(key)

func build(key: String, p: Vector2) -> void:
	if key=="landmark":
		s.command("ability_age_up")
		s.command("landmark_1")
	else:
		s.command("select_inline_menu_1" if key in Sim.AGE_ONE else "select_inline_menu_2")
		s.command("build_"+key)
	s.order(p)

func play(g: Dictionary) -> void:
	if s.lethal:
		preload("res://tests/live_solution.gd").play(s)
		return
	var squad: Array = m.scenario.squads[g.subject]
	var p := Vector2(g.x,g.y)
	match g.rule:
		"queue","produce","priority":
			if s.population_limit>0 and s.population()>=s.population_limit and g.rule=="produce":
				s.command("pick_next_idle_worker")
				build("house",Vector2(1120,2020))
			if g.rule=="queue" and g.get("precise",false):
				s.select(squad)
				for n in g.count: s.command(g.key)
			else:
				train(m.scenario.design.goals[0].key,g.count)
			if g.rule=="produce" and g.key=="train_villager" and g.idle>0:
				s.tick(15)
				train(g.key,g.count)
		"assign","add":
			s.select(squad)
			s.command(("hkgroup_set" if g.rule=="assign" else "hkgroup_add")+str(g.slot))
		"recall":
			s.command("hkgroup_select"+str(g.slot))
			s.order(p if g.get("directed",false) else s.camera+Vector2(430,0))
		"attack":
			s.select(squad)
			s.command("squad_order_attack_move")
			s.order(s.camera+Vector2(400,0))
		"scout","hold","staff":
			s.select(squad)
			s.order(p)
			if g.rule=="staff":
				for n in g.count: s.command("train_villager")
			if g.rule in ["scout","hold"]: s.camera=p
		"shelter":
			s.select(squad)
			s.command("villager_seek_shelter")
		"home": s.command("select_focus_capital")
		"camera":
			s.camera = m.scenario.bookmarks[str(g.slot)]
			s.command("apply_camera_location_"+str(g.slot))
		"withdraw":
			s.select(squad)
			s.order(s.units[squad[0]].pos-Vector2(500,0))
		"escort":
			s.select(squad)
			s.order(p)
			s.command("pick_all_infantry")
			s.order(p)
			s.command("pick_all_cavalry")
			s.order(p+Vector2(0,-300))
		"relocate","landmark","build":
			s.select([squad[0]] if g.rule!="relocate" and g.get("precise",false) else squad)
			build("landmark" if g.rule=="landmark" else g.key,p)
		"garrison":
			s.command("pick_all_villagers")
			s.order(s.HOME)
			if g.get("recover",0)>0:
				s.tick(23)
				s.command("pick_all_villagers")
				s.order(m.tasks[0].point)
		"block":
			for pos in [Vector2(1120,2020),Vector2(1220,2250)]:
				s.command("pick_next_idle_worker")
				build("house",pos)
			train("train_villager",g.count)
			train(g.key,g.count)
		"route","defend","counter","adapt":
			fight(g,squad)
		_: check(false,"unhandled objective")

func fight(g: Dictionary, enemies: Array) -> void:
	var point: Vector2 = m.tasks[0].point
	var raider: Dictionary = s.units[enemies[0]]
	var troops: Array = m.near(s,point,1170,s.MILITARY)
	for row in m.scenario.sentries:
		for id in m.scenario.sentries[row]: troops.erase(id)
	if not troops.is_empty():
		s.select(troops)
		s.command("squad_order_attack_move")
		s.order(point.lerp(raider.pos,0.43))
		return
	if m.near(s,s.HOME,1000,["barracks"]).is_empty() and raider.kind=="knight":
		s.command("pick_next_idle_worker")
		build("barracks",Vector2(1150,1900))
	var key := "train_spearman"
	if raider.kind in ["archer","crossbowman","handcannoneer"]: key="produce_horseman"
	if raider.kind=="manatarms": key="produce_crossbowman"
	if raider.kind=="spearman": key="produce_archer"
	train(key,5,point)
	s.tick(17)
	s.command("pick_all_military")
	s.command("squad_order_attack_move")
	s.order(point.lerp(raider.retreat,0.43))

func additional(all: Dictionary) -> void:
	label="dependencies"
	var recall := Isolate.extract(all[7],2)
	check(recall.units[0].group==1 and recall.units[1].group==1,"restore both earlier group edits")
	var home := Isolate.extract(Spec.examples()[4],1)
	check(Vector2(home.x,home.y)==Sim.NORTH,"home begins at the previous view")
	var landmark := Isolate.extract(all[6],3)
	check(landmark.units.any(func(u):return u.kind=="landmark"),"first age placement retained")
	var garrison := Isolate.extract(all[4],2)
	check(garrison.units.any(func(u):return u.kind=="lumber_camp"),"exposed camp already built")
	var town := Isolate.extract(all[11],3)
	check(town.units.any(func(u):return u.kind=="mill" and u.at==0),"scheduled mill at start")
	check(Isolate.extract(all[7],-1).is_empty() and Isolate.extract(all[7],99).is_empty() and Isolate.extract({},0).is_empty(),"reject invalid input")
	var raid := Spec.unit("knight",500,500)
	raid.enemy=true
	var missing_tc := Spec.create("Missing producer","",[raid],[Spec.goal("queue","Train villagers")])
	check(Isolate.extract(missing_tc,0).is_empty(),"do not index a missing friendly after filtering")
	var remix := Isolate.extract(all[9],5)
	check(remix.goals[0].subject==4 and remix.units[4].enemy,"remap the wave after removing earlier raids")
	check(remix.units[3].group==2,"the new spearmen have joined the group")
	remix.units[3].count=1
	check(all[9].units[3].count==3,"isolated edits cannot mutate the source")
