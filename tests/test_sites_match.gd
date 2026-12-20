extends SceneTree
## Play through live defenses with ordinary commands. The player responds to
## the map and active objectives rather than relying on fixed positions.
const Practice = preload("res://src/practice.gd")
var checks := 0
var failures := 0
var s = Practice.new()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	print("FAIL ",reason," at ",s.elapsed," ",s.match_run.outcomes())

func _init() -> void:
	test_variation()
	for n in [0,1,2,3,4,5,39,2731,2147483647]:
		s.setup(0,n,true)
		s.command("select_all_town_centers")
		s.command("train_villager",true)
		s.command("pick_all_barracks")
		s.command("train_spearman",true)
		var m = s.match_run
		var handled := {}
		for second in 65:
			if s.finished: break
			if second==16:
				s.command("select_all_town_centers")
				s.command("train_villager",true)
			for id in m.current():
				if id==0 or handled.has(id): continue
				handled[id] = true
				var p: Vector2 = m.tasks[id].point
				s.camera = p
				if id in [1,2]:
					s.select(m.near(s,p,440,["monk"]))
					check(s.selected.size()==1,"local monk")
					s.order(p)
				s.command("pick_all_military_on_screen")
				if id==3 and s.selected.size()<4:
					handled.erase(id)
					continue
				s.order(p)
				check(m.active(id),"orders alone do not score")
			s.tick(1)
		check(s.finished and m.done==5 and m.missed==0,"seed %d full defense" % n)
		check(s._sites_held.size()==2,"both sites held")
		check(m.tasks[4].opens<=[m.tasks[0].ended,m.tasks[1].ended,m.tasks[2].ended,m.tasks[3].ended].max()+2.6,"fast defense advances raids")
	test_counterattack()
	test_interception()
	s.setup(0,13,true)
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(26)
	check(s.match_run.tasks[0].state=="missed","one batch then leaving the TC idle misses production")
	s.setup(0,13,true)
	s.tick(23)
	check(s.match_run.missed>0 and not s.finished,"a miss leaves other fronts playable")
	s.tick(50)
	check(s.finished and s.mistakes==5,"idle run ends on deadlines")
	print("Sacred Sites and variation: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func test_variation() -> void:
	var layouts := {}
	var buildings := {}
	var counts := {}
	var early := {}
	var waves := {}
	for n in 16:
		s.setup(0,n,true)
		var snapshot := [s.sites,s.base_offsets,s.units.duplicate(true),s.match_run.tasks.duplicate(true)]
		layouts[str(s.sites)] = true
		buildings[str(s.base_offsets)] = true
		counts[s.units.size()] = true
		early[s.match_run.tasks[3].opens<s.match_run.tasks[2].opens] = true
		s.tick(5)
		var raiders: Array = s.units.filter(func(u): return u.enemy)
		waves[raiders.size()] = true
		check(raiders.size()>=2 and raiders[0].pos!=raiders[0].retreat,"incoming wave moves")
		s.setup(0,n,true)
		check(snapshot==[s.sites,s.base_offsets,s.units,s.match_run.tasks],"same setup")
		s.tick(5)
		check(raiders==s.units.filter(func(u): return u.enemy),"repeatable routes")
	check(layouts.size()==16 and buildings.size()>4 and counts.size()>2,"randomized deployment")
	check(waves.size()>1 and early.size()==2,"different raid counts and order")
	s.setup(0,1)
	check(s.sites==[s.NORTH,s.EAST] and s.base_offsets==s.BASE and not s.match_run,"guided resets world")

func test_counterattack() -> void:
	var targets := []
	for i in 2:
		s.setup(0,44,true)
		var m = s.match_run
		var site: Vector2 = s.sites[i]
		s.camera = site
		s.command("pick_all_military_on_screen")
		s.order(site)
		s.tick(m.tasks[4].opens+0.1)
		var target: Vector2 = m.tasks[4].point
		check(target.distance_to(site)>500,"counterattack avoids defended site")
		targets.append(target)
	check(targets[0]!=targets[1],"same seed reacts to different commands")

func test_interception() -> void:
	for forward in [false,true]:
		s.setup(0,19,true)
		var m = s.match_run
		for id in 4: m.tasks[id].state="done"
		m.tasks[4].opens = 0.1
		s.tick(0.2)
		var wave: Array = m.scenario.launched[4]
		var site: Vector2 = m.scenario.sites[m.scenario.target]
		var mark: Vector2 = m.tasks[4].point
		s._spawn("monk",site)
		if forward:
			var squad: Array = s._squad("spearman",9,mark)
			s.select(squad)
			s.order(site+site.direction_to(mark)*640)
			s.tick(16)
			check(m.tasks[4].state=="done" and m.has_routed(s,wave),"a real interception well ahead of the marker passes")
		else:
			var decoys: Array = s._squad("knight",2,mark)
			s.tick(3.1)
			check(m.active(4),"an occupied marker cannot pass before contact")
			s.select(decoys)
			s.order(s.HOME)
			s.tick(17)
			check(m.tasks[4].state=="missed" and m.tasks[4].ended<m.tasks[4].due,"a breach fails the defense early")
