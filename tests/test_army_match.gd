extends SceneTree
## Play the live army scenarios with ordinary selections and commands.
## No direct changes to unit positions, group membership or clock.
const Sim = preload("res://src/practice.gd")
var checks := 0
var failed := 0
var s = Sim.new()
var m

func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label," / scenario ",s.scenario," at ",s.elapsed)
		failed += 1

func _init() -> void:
	for scenario in [2,3,7]:
		for n in [0,17,111,853]:
			s.setup(scenario,n,true)
			m = s.match_run
			s.exclusive = n % 2==0
			play(n)
			verify(s.result().metrics.has("Avg. group order" if scenario==7 else "Avg. defense order"),"time from prompt to order reported")
			verify(s.finished and m.done==m.tasks.size() and s.mistakes==0, "clean run, seed %s: %s" % [n,m.outcomes().filter(func(t):return t.state!="done")])
		s.setup(scenario,5,true)
		s.tick(65)
		verify(s.finished and s.match_run.done==0,"idle play cannot clear attacks")
	test_membership()
	test_pressure()
	test_retreat()
	test_front_response()
	print("Army matches: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

func play(seed_value:int) -> void:
	var handled := {}
	for second in 65:
		if s.finished: break
		if second==16 and s.scenario!=2:
			s.command("select_all_town_centers")
			s.command("train_villager",true)
		var open: Array = m.current()
		verify(open.size()<=3,"HUD limit")
		if seed_value % 2: open.reverse()
		for id in open:
			if handled.has(id): continue
			handled[id] = true
			var t: Dictionary = m.tasks[id]
			if t.title.begins_with("Train"):
				if s.scenario==2:
					s.command("pick_all_stables")
					s.command("produce_knight",true)
				else:
					s.command("select_all_town_centers")
					s.command("train_villager",true)
				verify(m.active(id),"queued items must actually finish")
				continue
			s.camera = t.point
			if t.title.begins_with("Pull"):
				var hurt: Array = s.units.filter(func(u): return u.kind=="knight" and not u.enemy and u.hp<0.4)
				verify(hurt.size()==1,"one clearly wounded rider")
				s.select([hurt[0].id])
			elif s.scenario==7:
				form(t,seed_value)
			else:
				# A bookmark at the center of the site covers both flanks and
				# the resting rider, even when the next attack changes sides.
				for point in s.sites:
					if point.distance_to(t.point)<500: s.camera = point
				if "home" in t.title: s.command("select_focus_capital")
				s.command("pick_all_archers_on_screen" if "archers" in t.title else "pick_all_cavalry_on_screen")
				if s.scenario==2:
					s.select(s.selected.filter(func(uid): return s.units[uid].hp<0.4),true)
			s.order(t.point)
			verify(m.active(id),"issuing an order is not a successful defense")
		s.tick(1.0)

func form(t: Dictionary,seed_value:int,recall := true) -> void:
	var slot := 9 if "own group" in t.title else 3
	if seed_value%2==0: slot -= 2
	var ids := []
	for kind in ["spearman","knight","archer"]:
		if m.scenario.LABEL[kind] not in t.title: continue
		for u in s.units:
			if not u.enemy and u.kind==kind: ids.append(u.id)
	s.select(ids)
	s.command("hkgroup_remove_all")
	s.command("hkgroup_set%d"%slot)
	if recall: s.command("hkgroup_select%d"%slot)

func test_membership() -> void:
	s.setup(7,41,true)
	m = s.match_run
	s.exclusive = false
	var id: int = m.scenario._attacks.keys()[0]
	var t: Dictionary = m.tasks[id]
	form(t,41)
	s.command("hkgroup_add6")
	s.order(t.point)
	s.tick(3)
	verify(m.active(id) and not m.scenario._attacks[id].answered and "hkgroup_remove_all" in t.hint,"overlapping groups need correction")
	s.command("hkgroup_add_exclusively6")
	s.command("hkgroup_select6")
	s.order(t.point)
	s.tick(15)
	verify(t.state=="done","exclusive transfer and recall correct the group")
	s.setup(7,41,true)
	m = s.match_run
	form(m.tasks[0],41,false)
	s.order(m.tasks[0].point)
	s.tick(20)
	verify(m.has_routed(s,m.scenario._attacks[0].raid),"group reached the raid")
	verify(m.tasks[0].state=="missed" and "No group order" in m.tasks[0].title,"a group that was assigned but never recalled cannot pass")

func test_pressure() -> void:
	# With the same seed the first counterattack should react to which
	# forward squad the player pulled away, even if production is ignored.
	for kind in ["archer","knight"]:
		s.setup(3,101,true)
		m = s.match_run
		s.command("pick_all_archers" if kind=="archer" else "pick_all_cavalry")
		s.order(s.HOME)
		s.tick(29.2)
		var counter: Dictionary = m.tasks[3]
		verify(kind in counter.title,"counterattack adapts to exposed front")


func test_retreat() -> void:
	s.setup(2,57,true)
	m = s.match_run
	var hurt: Dictionary = s.units[m.scenario._rescues[0].rider]
	s.command("pick_all_cavalry")
	s.order(m.tasks[0].point)
	s.tick(6)
	verify(m.active(0) and hurt.hp<0.4,"pulling the entire force cannot count as a single rescue")
	s.setup(2,57,true)
	m = s.match_run
	hurt = s.units[m.scenario._rescues[0].rider]
	s.select([hurt.id])
	s.order(hurt.pos+Vector2(0,420))
	s.tick(5)
	verify(hurt.pos.distance_to(m.tasks[0].point)>m.tasks[0].radius,"alternate retreat stays off the marker")
	verify(m.tasks[0].state=="done" and hurt.hp==1.0,"safe retreat in any direction")

func test_front_response() -> void:
	s.setup(3,5,true)
	m = s.match_run
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	s.tick(25)
	verify(m.tasks[m.scenario._production].state=="missed","one early batch cannot maintain production")
	s.setup(3,5,true)
	m = s.match_run
	var wave: Dictionary = m.scenario._attacks[0]
	s.command("pick_all_cavalry_on_screen")
	# Attack-move past the marked point and engage the wave on the road.
	s.command("squad_order_attack_move")
	s.order(m.tasks[0].point+wave.base.direction_to(m.tasks[0].point)*300)
	s.tick(3)
	verify(m.active(0) and not m.has_routed(s,wave.raid),"a position alone cannot complete a defense")
	s.tick(15)
	verify(m.tasks[0].state=="done" and m.has_routed(s,wave.raid),"forward interception counts")
