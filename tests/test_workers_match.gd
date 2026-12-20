extends SceneTree
const Sim := preload("res://src/practice.gd")
var s := Sim.new()
var m
var plan
var checks := 0
var failures := 0
var seed_number := 0

func verify(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	print("FAIL  ",reason," seed=",seed_number," t=",s.elapsed," outcomes=",m.outcomes())

func start(value: int) -> void:
	seed_number = value
	s.setup(14,value,true)
	m = s.match_run
	plan = m.scenario

func wait_for(i: int) -> void:
	s.tick(maxf(0,m.tasks[i].opens-s.elapsed)+0.1)
	verify(m.active(i),"active crew")

func redeploy(i: int) -> void:
	wait_for(i)
	s.command("pick_all_idle_villagers")
	verify(s.selected.size()==plan.camps[i].need,"only exhausted crews are idle")
	s.command("select_inline_menu_1")
	s.command("build_"+plan.camps[i].kind)
	s.order(m.tasks[i].point)
	s.tick(0.3)
	verify(plan.camps[i].new_camp>=0 and m.tasks[i].progress<1,"building alone is insufficient")

func _init() -> void:
	var orders := {}
	for n in range(16):
		start(n)
		var points: Array = plan.camps.map(func(c): return c.point)
		start(n)
		verify(plan.camps.map(func(c): return c.point)==points,"repeat identical map")
		for i in 3: redeploy(i)
		orders[str(plan.camps.map(func(c): return c.kind))] = true
		s.tick(75)
		verify(s.finished and m.done==4 and not s.mistakes,"all staffed")
		verify(m.tasks[3].ended-m.tasks[3].opens>=2.95,"sustained coverage")
	verify(orders.size()>=3,"varied depletion order")
	start(3)
	s.tick(2)
	var lost: float = plan.camps[0].need*2.0
	verify(is_equal_approx(s.worker_seconds_lost,lost),"all idle workers accrue downtime each second")
	redeploy(0)
	s.tick(2)
	verify(absf(s.worker_seconds_lost-lost-0.1*plan.camps[0].need)<0.05,"walking is separate from idle time")
	verify(plan.travelling>lost and plan.metrics.has("Villager travel"),"travel measured per worker")
	start(3)
	s.tick(80)
	verify(s.finished and m.done==0 and m.missed==4,"no idle win")
	start(7)
	s.command("pick_all_idle_villagers")
	s.command("select_inline_menu_1")
	s.command("build_"+plan.camps[1].kind)
	s.order(m.tasks[0].point)
	s.tick(21)
	verify(m.tasks[0].progress==0,"wrong resource building does not count")
	start(9)
	s.command("pick_all_idle_villagers")
	s.command("select_inline_menu_1")
	s.command("build_"+plan.camps[0].kind)
	s.order(m.tasks[0].point+Vector2(240,0))
	s.tick(21)
	verify(m.tasks[0].progress==0,"building outside the ring does not count")
	start(42)
	s.command("pick_all_villagers")
	s.command("select_inline_menu_1")
	s.command("build_"+plan.camps[0].kind)
	s.order(m.tasks[0].point)
	s.tick(80)
	verify(m.done==1 and m.tasks[3].progress==0,"mass selection leaves gaps")
	start(26)
	for i in 3: redeploy(i)
	while not m.active(3) and not s.finished and s.elapsed<70: s.tick(0.1)
	s.tick(0.7)
	verify(m.tasks[3].progress>0,"balance check starts")
	s.order(Sim.HOME)
	s.tick(0.5)
	verify(m.tasks[3].progress==0 and m.tasks[3].point==plan.camps[2].point,"lost workers interrupt hold and refocus")
	s.order(plan.camps[2].point)
	s.tick(15)
	verify(m.done==4,"recover after interruption")
	start(18)
	# Pause the larger of the two working crews. The other resource should
	# run out first regardless of its initial workforce.
	var keep := 1 if plan.camps[1].need<=plan.camps[2].need else 2
	var remaining: int = plan.camps[keep].old
	var away: int = plan.camps[3-keep].old
	s.select(s.units.filter(func(u): return u.get("workplace",-1)==away).map(func(u): return u.id))
	s.order(Sim.HOME)
	wait_for(1)
	verify(plan.camps[1].old==remaining,"working crew depletes earlier")
	print("Moving villagers: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
