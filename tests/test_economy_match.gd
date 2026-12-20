extends SceneTree
## Exercise real queues, rally travel, construction and research with the same
## selection and command calls as a player. No changes to simulated state.
const Sim := preload("res://src/practice.gd")
var s := Sim.new()
var m
var plan
var checks := 0
var failed := 0
var seed_number := 0

func verify(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	print("FAIL  ",label," drill=",s.scenario," seed=",seed_number," t=",s.elapsed," tasks=",m.outcomes())

func start(drill: int, seed_value: int) -> void:
	seed_number = seed_value
	s.setup(drill,seed_value,true)
	m = s.match_run
	plan = m.scenario

func _init() -> void:
	for n in [0,1,12,26,84,321,414]:
		for drill in [1,4,5,6]:
			start(drill,n)
			match drill:
				1: production()
				4: camps()
				5: upgrades()
				6: ages()
			s.tick(78)
			verify(s.finished and m.done==m.tasks.size() and s.mistakes==0,"all outcomes")
			for t in m.tasks:
				verify(t.title.length()<=38 and t.hint.length()<=96,"task copy fits: "+t.hint)
	for drill in [1,4,5,6]:
		start(drill,15)
		s.tick(80)
		verify(s.finished and m.done==0 and m.missed==m.tasks.size(),"idling fails")
	test_reactions()
	test_feedback()
	print("Economy matches: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

func wait_for(id: int) -> void:
	s.tick(maxf(0,m.tasks[id].opens-s.elapsed)+0.1)
	verify(m.active(id),"task %d available" % id)

func train(cmd: String, n := 1, rally := Vector2.INF) -> void:
	var kind: String = Sim.TRAIN[cmd]
	s.command(Sim.BUILDING_KEYS[kind])
	verify(s.context()==kind,"production building available")
	if rally.is_finite(): s.order(rally)
	if n==5: s.command(cmd,true)
	else:
		for i in n: s.command(cmd)
	s.tick(0.2)

func place(kind: String, point: Vector2) -> void:
	s.command("pick_next_idle_worker")
	if s.context()!="villager": s.command("pick_all_villagers")
	if kind.begins_with("landmark"):
		s.command("ability_age_up")
		s.command(kind)
	else:
		s.command("select_inline_menu_1" if kind in Sim.AGE_ONE else "select_inline_menu_2")
		s.command("build_"+kind)
	var before := s.units.size()
	s.order(point)
	verify(s.units.size()==before+1,"legal "+kind)
	s.tick(0.3)

func supply(id: int, n: int) -> void:
	var kind: Dictionary = plan.goals[id].kind
	train(kind.train,n,m.tasks[id].point)

func production() -> void:
	train("train_villager",plan.goals[1].count)
	supply(0,3)
	s.tick(3)
	verify(m.done==0,"queue alone does not clear demand")
	wait_for(2)
	supply(2,plan.goals[2].count)
	wait_for(3)
	supply(3,3)
	s.tick(18)
	if m.active(3):
		var kind: Dictionary = plan.goals[3].kind
		var picks := {"spearman":"pick_all_infantry","horseman":"pick_all_cavalry","archer":"pick_all_archers"}
		s.command(picks[kind.unit])
		s.command("squad_order_attack_move")
		s.order(m.tasks[3].point+plan._approach(s,m.tasks[3].point)*400)

func camps() -> void:
	for i in [1,0]:
		place(plan.goals[i].kind,m.tasks[i].point)
	wait_for(2)
	place("outpost",m.tasks[2].point+Vector2(150,0))
	var tower: int = m.near(s,m.tasks[2].point,260,["outpost"])[0]
	s.order(s.units[tower].pos,tower)
	s.tick(1)
	verify(m.active(2),"tower does not win before contact")
	wait_for(3)
	place(plan.goals[3].kind.building,Sim.HOME+Vector2(0,-240))
	supply(3,3)

func upgrades() -> void:
	train(plan.goals[1].tech)
	train(plan.goals[0].tech)
	s.tick(4.2)
	verify(m.tasks[2].opens<=s.elapsed+2 and m.tasks[2].due==35,"fast opening draws earlier alert")
	wait_for(2)
	train(plan.goals[2].tech)
	wait_for(3)
	supply(3,3)
	wait_for(4)
	train(plan.goals[4].tech)

func ages() -> void:
	train("train_villager",plan.goals[1].count)
	place("landmark_2",plan.sides[0])
	wait_for(2)
	verify(m.tasks[2].point==plan.sides[1],"raid reacts to first landmark")
	var kind: Dictionary = plan.goals[2].kind
	if kind.building!="barracks":
		place(kind.building,Sim.HOME+Vector2(230,-150))
	supply(2,3)
	if kind.building!="stable":
		place("stable",Sim.HOME+Vector2(-300,-160))
	place("landmark_1",Sim.HOME+Vector2(-270,110))
	# A stable has one rally. Let the home wave leave before redirecting
	# the knights to the Sacred Site.
	if kind.building=="stable": s.tick(12.5)
	train("produce_knight",2,m.tasks[4].point)

func test_reactions() -> void:
	for first in 2:
		start(5,42)
		train(plan.goals[first].tech)
		wait_for(2)
		verify(plan.weak==1-first,"other line attracts next attack")
		start(1,42)
		train("train_spearman",1,plan.sides[first])
		wait_for(2)
		verify(m.tasks[2].point==plan.sides[1-first],"rally changes the raid")
	start(1,0)
	train("train_villager",5)
	s.command("cancel_all_production_items")
	s.tick(35)
	verify(m.tasks[1].state=="missed","cancelled production excluded")
	start(1,2)
	# A sufficient mass of the other unit types can hold the same front.
	for kind in [plan.choices[1],plan.choices[2]]:
		train(kind.train,3,m.tasks[0].point)
	s.tick(47)
	verify(m.tasks[0].state=="done","non-counter defense")

func test_feedback() -> void:
	start(1,2)
	train("train_villager",5)
	s.tick(25)
	verify(m.tasks[1].state=="missed","one batch cannot cover production gaps")
	start(4,42)
	for i in 2: place(plan.goals[i].kind,m.tasks[i].point)
	wait_for(2)
	place("outpost",m.tasks[2].point+Vector2(150,0))
	s.tick(43)
	verify(m.tasks[2].state=="missed","an empty tower cannot repel a raid")
	start(4,42)
	for i in 2: place(plan.goals[i].kind,m.tasks[i].point)
	wait_for(2)
	var point: Vector2 = m.tasks[2].point
	place("outpost",point+Vector2(150,0))
	var tower: int = m.near(s,point,260,["outpost"])[0]
	s.select(m.near(s,point,240,["villager"]))
	s.order(s.units[tower].pos,tower)
	s.tick(30)
	verify(m.tasks[2].state=="done" and m.has_routed(s,plan.goals[2].raid),"sheltered workers defend the camp")
	start(4,42)
	for i in 2: place(plan.goals[i].kind,m.tasks[i].point)
	wait_for(2)
	s.select(m.near(s,m.tasks[2].point,260,["villager"]))
	s.order(s.HOME)
	s.tick(30)
	verify(m.tasks[2].state=="done","raiders leave an evacuated camp")
	start(5,1)
	wait_for(2)
	var armor: String = plan.goals[2].tech
	train("tech_upgrade_melee_armor" if "ranged" in armor else "tech_upgrade_ranged_armor")
	train(armor)
	s.tick(10)
	verify(m.tasks[2].state=="missed" and m.count(armor)==1,"wrong upgrade first still costs credit")
	start(6,123)
	place("landmark_2",plan.sides[0])
	verify(m.active(0),"placing a landmark doesn't substitute for sending a builder")
	s.command("pick_all_villagers")
	s.order(s.HOME)
	s.tick(22)
	verify(m.tasks[0].state=="missed","redirected builders leave the landmark unstaffed")
