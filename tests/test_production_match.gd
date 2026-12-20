extends SceneTree
## Exercise the same production, selection and placement commands as the arena.
const Sim := preload("res://src/practice.gd")
var s := Sim.new()
var m
var plan
var failed := 0
var checks := 0
var current_seed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	print("FAIL ",label," drill=",s.scenario," seed=",current_seed," t=",s.elapsed," ",m.outcomes())

func start(drill: int,n: int) -> void:
	current_seed = n
	s.setup(drill,n,true)
	m = s.match_run
	plan = m.scenario

func layout_key() -> Variant:
	if s.scenario==13: return [plan.first,plan.quota,plan.soldiers]
	return m.tasks[1 if s.scenario==11 else 0].point

func _init() -> void:
	for drill in [11,12,13]:
		var layouts := {}
		for n in [0,1,2,3,4,5,6,17,42,79,133,551]:
			start(drill,n)
			var initial: Array = m.outcomes()
			var layout = layout_key()
			layouts[layout] = true
			start(drill,n)
			check(m.outcomes()==initial,"seeded initial objectives")
			check(layout_key()==layout,"seeded setup")
			match drill:
				11: two_towns()
				12: composition()
				13: blocked()
			s.tick(60)
			check(s.finished and m.done==4 and m.missed==0,"full score via commands")
			for t in m.tasks:
				check(t.title.length()<=36 and t.hint.length()<=108,"HUD copy "+t.title)
		check(layouts.size()>8 if drill!=13 else layouts.size()>=5,"starting conditions vary")
		start(drill,5)
		s.tick(64)
		check(s.finished and m.done==0 and m.missed==4,"idling earns no credit")
	reactions()
	failures()
	print("Production matches: %d checks, %d failures"%[checks,failed])
	quit(1 if failed else 0)

func wait_for(id: int) -> void:
	s.tick(maxf(m.tasks[id].opens-s.elapsed,0)+0.1)
	check(m.active(id),"event active")
	check(m.current().size()<=3,"fits active panel")

func two_towns() -> void:
	s.command("select_all_town_centers")
	for i in 4: s.command("train_villager",true)
	for i in 2:
		s.command("pick_next_town")
		check(s.units[s.selected[0]].queue.size()==10,"batch distributed")
		s.order(m.tasks[1+i].point)
		s.tick(0.4)
	check(m.done==0,"rallies alone earn nothing")
	wait_for(3)
	check(m.done==2,"both camps staffed")
	for i in plan.extra+1: s.command("pick_next_town")
	s.order(m.tasks[3].point)

func train(index: int,count: int,point: Vector2) -> void:
	var role: Dictionary = plan.TYPES[index]
	s.command(s.BUILDING_KEYS[role.building])
	s.order(point)
	for i in count: s.command(role.train)
	s.tick(0.6)

func composition() -> void:
	for id in 2:
		wait_for(id)
		var wave: Dictionary = plan.waves[id]
		var counter: int = wave.needs.keys()[0]
		check(plan.TYPES[counter].name not in m.tasks[id].title,"objective shows enemy rather than answer")
		train(counter,wave.count,m.tasks[id].point)
		check(m.active(id),"queue does not hold flank")
	wait_for(2)
	check(plan.first!=plan.second,"new counter required")
	var reserve: int = 3-plan.first-plan.second
	train(reserve,2,m.tasks[2].point)
	# Attack the mixed wave with each counter as reinforcements arrive.
	s.tick(5)
	for turn in 7:
		for kind in [plan.first,reserve]:
			var targets: Array = plan.waves[2].raids[kind].filter(func(uid): return not s.units[uid].get("withdrawn",false))
			if targets.is_empty(): continue
			s.command(["pick_all_infantry","pick_all_archers","pick_all_cavalry"][kind])
			s.order(s.units[targets[0]].pos,targets[0])
		s.tick(3)

func house(point: Vector2) -> void:
	var limit := s.population_limit
	s.command("pick_next_idle_worker")
	s.command("select_inline_menu_1")
	s.command("build_house")
	s.order(point)
	check(s.population_limit==limit+10,"house increased capacity")

func blocked() -> void:
	var start_pop := s.population()
	check(s.blocked(),"starts capped")
	train(plan.first,plan.soldiers,s.HOME)
	s.command("select_all_town_centers")
	for i in plan.quota-s.units[s.selected[0]].queue.size(): s.command("train_villager")
	s.tick(1.6)
	check(s.population()==start_pop and m.done==0 and s.blocked_seconds>=2,"blocked production retained")
	house(s.HOME+Vector2(-240,160))
	s.tick(0.1)
	check(s.population()==start_pop+2 and m.done==1,"both preloaded queues resumed")
	check(m.active(3) and plan.waves.is_empty(),"keep the next block out without distractions")
	house(s.HOME+Vector2(240,160))

func reactions() -> void:
	for busy in 2:
		start(11,6)
		for i in busy+1: s.command("pick_next_town")
		s.command("train_villager")
		wait_for(3)
		check(plan.extra==busy,"mill follows the busier town")
	for investment in 2:
		start(12,4)
		var role: int = (plan.first+investment)%3
		train(role,5,s.HOME)
		wait_for(1)
		check(plan.second==(role+1)%3,"enemy adapts to production")

func failures() -> void:
	start(11,7)
	s.command("select_focus_capital")
	for i in 4: s.command("train_villager",true)
	s.order(m.tasks[2].point)
	s.tick(50)
	check(m.tasks[0].state=="missed" and m.tasks[2].state=="missed","one busy town cannot cover two")
	start(11,7)
	s.command("select_all_town_centers")
	for i in 4: s.command("train_scout",true)
	s.tick(50)
	check(m.done==0,"scouts cannot substitute for workers")
	start(12,11)
	train(plan.first,5,m.tasks[0].point)
	s.tick(60)
	check(m.done==1,"a single unit type cannot clear the match")
	start(12,3)
	train(plan.first,3,m.tasks[0].point)
	wait_for(1)
	train(plan.second,3,m.tasks[1].point)
	wait_for(2)
	train(3-plan.first-plan.second,2,m.tasks[2].point)
	s.command("pick_all_military")
	s.order(m.tasks[2].point)
	s.tick(36)
	check(m.tasks[3].state=="missed","one mass order exposes the other flank")
	start(13,4)
	s.command("select_all_town_centers")
	s.command("cancel_all_production_items")
	house(s.HOME+Vector2(240,160))
	s.tick(45)
	check(m.done==0,"cancelled queues cannot be credited")
	start(13,11)
	train(plan.first,plan.soldiers,s.HOME)
	s.command("select_all_town_centers")
	for i in plan.quota-s.units[s.selected[0]].queue.size(): s.command("train_villager")
	house(s.HOME+Vector2(-240,160))
	s.tick(21)
	check(s.blocked() and m.tasks[3].state=="missed","second block is penalized")
	house(s.HOME+Vector2(240,160))
	s.tick(25)
	check(m.done==3 and m.missed==1,"late housing can recover both quotas")
	start(11,7)
	s.command("select_focus_capital")
	s.command("train_villager",true)
	s.tick(5)
	check(m.tasks[0].state=="missed" and plan.idle[0]==0 and plan.idle[1]>4,"per-town idle budget")
	start(11,3)
	check(s.population_limit==0 and not s.blocked() and s.blocked_seconds==0,"population rules reset")
