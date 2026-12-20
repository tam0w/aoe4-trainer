extends SceneTree
const Sim = preload("res://src/practice.gd")
const Spec = preload("res://src/scenario_spec.gd")
const Catalog = preload("res://src/camera_catalog.gd")
const Isolate = preload("res://src/isolate.gd")
const Variation = preload("res://src/scenario_variation.gd")

var checks := 0
var failures := 0
var s := Sim.new()
var m
var designs := Catalog.definitions()

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures+=1
	printerr("FAIL ",message," at ",s.elapsed)
	if m: printerr(m.outcomes())

func start(id: int, variant: int) -> void:
	s.setup(id,variant,true,designs[id])
	m = s.match_run

func _init() -> void:
	for id in [0,15]:
		var copy = JSON.parse_string(JSON.stringify(designs[id]))
		var invalid := Spec.validate(copy)
		check(invalid=="" and copy==designs[id],"editable scenario round trip "+invalid)
		if invalid!="": continue
		for variant in [0,1,4,19,42,877]:
			start(id,variant)
			s.tick(65)
			check(s.finished and m.done==0,"idle play scores nothing, seed %d"%variant)
			start(id,variant)
			s.command("select_all_town_centers")
			s.command("train_villager",true)
			if id==0: sites()
			else: scout(variant%2)
			check(s.finished and m.missed==0,"complete drill %d seed %d"%[id,variant])
		start(id,42)
		s.command("select_all_town_centers")
		s.command("train_villager",true)
		s.command("train_villager",true)
		s.tick(26)
		var tc: int = 0 if id==0 else 2
		check(m.tasks[tc].state=="missed","two immediate batches cannot bypass the idle budget")
		start(id,42)
		s.command("select_all_town_centers")
		s.command("train_villager",true)
		s.tick(8.2)
		s.command("train_villager",true)
		s.tick(26)
		check(m.tasks[tc].state=="missed","refilling before enough food arrives leaves a late gap")
	# Keep a second task unfinished after the quota. Going idle during
	# the last fight must still cost the player the production objective.
	start(0,4)
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(15)
	s.command("train_villager",true)
	s.tick(18)
	check(m.count("train_villager")==8 and m.active(0),"quota met but counterattack still active")
	s.tick(5)
	check(m.tasks[0].state=="missed","idle time during final attack counts")
	scout_checks()
	counter_checks()
	recovery_checks()
	selection_checks()
	view_checks()
	print("Editable camera scenarios: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func meet(index: int) -> void:
	var g: Dictionary = designs[s.scenario].goals[index]
	var unit: Dictionary = s.units[m.scenario.squads[g.subject][0]]
	var point: Vector2 = m.tasks[index].point
	var intercept: Vector2 = point.lerp(unit.pos,0.41)
	s.command("squad_order_attack_move")
	s.order(intercept)

func sites() -> void:
	s.tick(4)
	s.camera = s.NORTH
	s.command("pick_all_monks_on_screen")
	s.order(s.NORTH)
	s.command("pick_all_military_on_screen")
	meet(2)
	s.tick(9)
	s.camera = s.EAST
	s.command("pick_all_monks_on_screen")
	s.order(s.EAST)
	s.tick(2)
	s.command("select_focus_capital")
	s.command("train_villager",true)
	s.command("pick_all_military_on_screen")
	meet(4)
	s.tick(15)
	s.camera = m.tasks[5].point
	s.command("pick_all_military_on_screen")
	meet(5)
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(30)
	check(m.has_routed(s,m.scenario.squads[11]),"counterattack routed")

func scout(first: int) -> void:
	s.command("pick_next_scout")
	s.order(s.sites[first])
	s.order(s.sites[1-first],-1,true)
	s.camera = s.sites[first]
	var sent_north := false
	var sent_east := false
	while not s.finished and s.elapsed<60:
		if not sent_north and s.elapsed>=15:
			s.command("select_focus_capital")
			s.command("train_villager",true)
			s.command("pick_all_infantry")
			meet(3)
			sent_north = true
		if not sent_east and s.elapsed>=25:
			s.command("select_focus_capital")
			s.command("train_villager",true)
			s.command("pick_all_cavalry_on_screen")
			meet(4)
			sent_east = true
		s.camera = s.sites[first if m.active(first) else 1-first]
		s.tick(0.25)

func scout_checks() -> void:
	start(15,2)
	s.command("pick_next_scout")
	s.order(s.NORTH)
	s.camera = s.HOME
	s.tick(13)
	check(m.active(0),"the camera must follow the scout")
	s.tick(2)
	check(m.scenario.squads.has(8),"an unscouted raid still launches")
	start(15,2)
	s.command("pick_next_scout")
	s.order(s.NORTH)
	s.camera = s.NORTH
	s.tick(13)
	check(m.tasks[0].state=="done" and not m.scenario.squads.has(8),"scouting early does not spawn a wave")
	s.tick(2)
	check(m.scenario.squads.has(8),"a scouted raid keeps its departure time")

func counter_checks() -> void:
	for i in 2:
		start(0,5)
		s.camera = s.sites[i]
		s.command("pick_all_military_on_screen")
		s.order(s.sites[i])
		s.tick(29.1)
		check(m.tasks[5].point==s.sites[1-i],"the counterattack targets the weaker site")
		var row: Dictionary = s.units[m.scenario.squads[11][0]]
		check(row.pos.distance_to(m.tasks[5].point)<1400,"alternate raid starts a playable distance away")

func recovery_checks() -> void:
	for recall in [false,true]:
		start(0,4)
		s.tick(14.5)
		var crew: Array = m.scenario.squads[3]
		s.select(crew)
		s.command("villager_seek_shelter")
		s.command("pick_all_infantry_on_screen")
		meet(4)
		s.tick(14)
		check(m.has_routed(s,m.scenario.squads[10]),"mill raiders defeated")
		check(crew.all(func(uid): return s.is_sheltered(s.units[uid])),"crew sheltered")
		check(m.active(4) and m.tasks[4].title.begins_with("Return workers"),"raid requires restoring workers")
		if recall: s.command("return_villagers_to_work")
		s.tick(16)
		check(m.tasks[4].state==("done" if recall else "missed"),"result depends on economic recovery")
		if recall: check(m.tasks[4].title=="Protect the mill workers","results retain the original objective title")

func selection_checks() -> void:
	for n in [0,1,9]:
		var north := Isolate.extract(designs[0],1)
		s.setup(17,n,true,north)
		m=s.match_run
		s.camera=s.NORTH
		s.command("pick_all_monks")
		s.order(s.NORTH)
		s.tick(7)
		check(m.active(0) and m.scenario.states[0].corrections==1,"a global monk pull can't capture")
		s.setup(17,n,true,north)
		m=s.match_run
		s.command("pick_next_monk")
		s.camera=s.HOME
		s.order(s.NORTH)
		s.tick(5)
		check(m.active(0),"an unseen site still needs a camera check")
		s.camera=s.NORTH
		s.tick(3.1)
		check(m.done==1,"a camera visit can complete a pending capture")
		var east := Isolate.extract(designs[15],1)
		s.setup(17,n,true,east)
		m=s.match_run
		check(s.camera==s.HOME and s.units[m.scenario.squads[1][0]].pos.distance_to(s.NORTH)<80,"scout starts its second leg at the first crossing")
		s.command("pick_next_scout")
		s.order(s.EAST)
		s.camera=s.EAST
		s.tick(east.goals[0].limit)
		check(m.done==1,"second leg within solo crossing deadline")
		s.setup(17,n,true,Isolate.extract(designs[0],4))
		m=s.match_run
		s.command("pick_all_military")
		s.command("squad_order_attack_move")
		s.order(Vector2(1330,2620))
		s.tick(12)
		check(m.missed==1 and "left its post" in m.scenario.reason,"abandoning the other resource line costs the defense")

func view_checks() -> void:
	var source: Dictionary=Spec.examples()[4]
	for swapped in [false,true]:
		var d := Variation.apply(source,33,0,swapped)
		var right := 2 if swapped else 1
		s.setup(21,33,true,d)
		m=s.match_run
		check(m.scenario.bookmarks=={"1":s.NORTH,"2":s.EAST},"both views remain saved")
		check(m.event_location(s)==m.scenario.bookmarks[str(right)],"raid indicates the right view")
		check(d.goals[0].slot==right and ("apply_camera_location_"+str(right)) in d.goals[0].hint,"slot and hint agree")
		s.camera=m.scenario.bookmarks[str(3-right)]
		s.command("apply_camera_location_"+str(3-right))
		s.tick(0.2)
		check(m.active(0) and m.scenario.states[0].corrections==1,"wrong bookmark is a correction")
		s.camera=m.scenario.bookmarks[str(right)]
		s.command("apply_camera_location_"+str(right))
		s.tick(0.4)
		s.command("select_focus_capital")
		s.tick(0.2)
		check(m.done==2,"corrected switch and return work")
