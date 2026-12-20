extends SceneTree
## Use normal commands and observe the live field, including during replays.
const Sim = preload("res://src/practice.gd")
const SELECT := {"knight":"pick_all_cavalry", "spearman":"pick_all_infantry", "archer":"pick_all_archers"}
var s = Sim.new()
var m
var checks := 0
var failed := 0

func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ",label," / scenario ",s.scenario," at ",s.elapsed)

func start(index: int,n: int) -> void:
	s.setup(index,n,true)
	s.exclusive = n%2==0
	m = s.match_run

func _init() -> void:
	for index in [9,10]:
		var starts := []
		for n in [0,1,4,8,17,19,381,2711,8131,71251]:
			start(index,n)
			starts.append(m.tasks[0].point)
			play()
			verify(s.finished and m.done==4 and s.mistakes==0,"full score, seed %d %s"%[n,m.outcomes()])
			verify(m.tasks[2].opens<=maxf(m.tasks[0].ended,m.tasks[1].ended)+2.01,"fast play brings forward the next wave")
		verify(starts[0]!=starts[1],"different initial setups")
		start(index,0)
		verify(starts[0]==m.tasks[0].point,"repeatable start")
		s.tick(66)
		verify(s.finished and m.done==0,"idling scores no objectives")
	test_recruits()
	test_convoy()
	print("Detachment matches: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

func play() -> void:
	var handled := []
	for second in 66:
		if s.finished: break
		verify(m.current().size()<=3,"HUD fits active goals")
		for id in m.current():
			if id in handled:
				# A ranged enemy may stand behind the first wave. Send the
				# reinforced group forward rather than waiting at the marker.
				if s.scenario==9 and absf(s.elapsed-m.tasks[id].opens-10)<1.0:
					var g: Dictionary = m.scenario._goals[id]
					var enemies: Array = g.raid.filter(func(uid): return not s.units[uid].get("withdrawn",false))
					if not enemies.is_empty():
						s.command("hkgroup_select%d"%(g.line+1))
						s.command("squad_order_attack_move")
						s.order(s.units[enemies[0]].pos)
				continue
			handled.append(id)
			var t: Dictionary = m.tasks[id]
			if s.scenario==9:
				var slot := int(t.title.substr(1,1))
				var kind: String = s.units[s.groups[slot][0]].kind
				s.command(SELECT[kind])
				s.command("hkgroup_add%d"%slot)
				s.command("hkgroup_select%d"%slot)
			elif t.title.begins_with("Escort"):
				s.command("pick_all_siege")
				s.order(t.point)
				s.command("pick_all_infantry")
			else:
				s.command("pick_all_cavalry")
			s.order(t.point)
			verify(m.active(id),"an order alone cannot clear the task")
		s.tick(1.0)

func test_recruits() -> void:
	start(9,1)
	var t: Dictionary = m.tasks[0]
	var kind: String = s.units[s.groups[1][0]].kind
	s.command(SELECT[kind])
	s.order(t.point)
	s.tick(9)
	verify(m.active(0) and t.progress==0,"recruits in position but still ungrouped")
	s.command("pick_all_military")
	s.command("hkgroup_add1")
	s.tick(3)
	verify(m.active(0) and "Mixed" in t.hint,"adding both flanks together does not count")
	s.command(SELECT[kind])
	s.command("hkgroup_set1")
	s.tick(13.5)
	verify(t.state=="done" and m.has_routed(s,m.scenario._goals[0].raid),"restoring the correct group and stopping the raid succeeds")

	# Moving the same army between flanks must change the next attack.
	for lane in 2:
		start(9,52)
		s.tick(5.1)
		s.command("pick_all_military")
		s.order(m.tasks[lane].point)
		s.tick(m.tasks[2].opens-s.elapsed+0.2)
		verify(m.tasks[2].title.begins_with("G%d" % (2-lane)), "reinforcements arrive on the weaker flank")

func test_convoy() -> void:
	start(10,15)
	s.command("pick_all_military")
	s.order(m.tasks[0].point)
	s.tick(8)
	verify(m.tasks[0].state=="done" and m.active(1),"escort without intercept")
	s.order(m.tasks[1].point)
	s.tick(10)
	verify(m.tasks[1].state=="done" and m.has_routed(s,m.scenario._goals[1].raid),"driving off the raid counts even when the convoy changes course")
	start(10,3)
	s.command("pick_all_siege")
	s.order(m.tasks[0].point)
	s.command("pick_all_infantry")
	s.order(m.tasks[0].point)
	s.tick(m.tasks[1].opens+0.1)
	s.command("pick_all_cavalry")
	s.order(m.tasks[1].point)
	s.tick(3.9)
	verify(m.active(1) and not m.has_routed(s,m.scenario._goals[1].raid),"standing at the marked approach alone never repels an attack")
	start(10,15)
	s.command("pick_all_military")
	s.order(s.HOME)
	s.command("pick_all_siege")
	s.command("squad_order_stop")
	s.tick(18)
	verify(m.tasks[1].state=="missed" and m.tasks[1].ended<m.tasks[1].due,"unguarded engines can lose to a raid early")
	verify(s.units.any(func(u): return u.kind=="siege" and u.hp<1),"exposed engines take damage")

