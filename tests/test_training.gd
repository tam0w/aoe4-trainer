extends SceneTree
const Spec=preload("res://src/scenario_spec.gd")
const Knight=preload("res://src/knight_decision.gd")
const Sim=preload("res://src/practice.gd")
const Training=preload("res://src/training_report.gd")
const Iso=preload("res://src/isolate.gd")
const Army=preload("res://src/army_catalog.gd")
var checks := 0
var failures := 0
var app

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func decisions(d: Dictionary) -> void:
	var s:=Sim.new()
	var original:=d.duplicate(true)
	for variant in [0,17,32,68,322]:
		var solved := {}
		for attempt in range(1,5):
			var seed_value: int=variant+104729*attempt
			var prepared:=Knight.prepare(d,seed_value,attempt)
			check(prepared==Knight.prepare(d,seed_value,attempt),"same seed reproduces decision")
			s.setup(17,seed_value,true,prepared)
			s.tick(20)
			check(s.match_run.missed==1,"no passive credit")
			s.setup(17,seed_value,true,prepared)
			s.tick(0.4)
			var riders: Array=s.units.filter(func(u):return u.kind=="knight" and not u.enemy)
			var injured:=riders.filter(func(u): return u.hp<0.5)
			var opponent: Dictionary=s.units.filter(func(u): return u.enemy)[0]
			var choice: String=prepared.goals[0]._choice
			solved[choice]=true
			if injured:
				s.select(injured.map(func(u):return u.id))
			else: s.command("pick_all_cavalry")
			s.tick(0.27)
			if opponent.kind=="archer":
				s.command("squad_order_attack_move")
				s.order(opponent.pos)
			else: s.order(Vector2(400,2100))
			s.tick(30)
			check(s.finished and s.match_run.done==1,"valid %s %s %s"%[choice,seed_value,s.match_run.scenario.reason])
			check(s.match_run.scenario.response_time>0.6,"timed choice")
			s.setup(17,seed_value,true,prepared)
			s.command("pick_all_cavalry")
			s.order(Vector2(400,2100))
			s.tick(20)
			check((choice=="retreat")==bool(s.match_run.done),"blind retreat only works vs spears")
		check(solved.size()==4,"encounter coverage")
	check(d==original,"saved design unchanged")
	d.vary=false
	check(Knight.prepare(d,33,1)==d,"same setup respects author")

func order(dir: int,correct: bool) -> void:
	var s=app.arena.sim
	s.tick(0.38)
	s.command("hkgroup_select1")
	s.tick(0.25)
	if correct:
		s.order(s.camera-Vector2(540*dir,0))
		s.tick(0.33)
	s.order(s.camera+Vector2(540*dir,0))
	s.tick(12)

func reports() -> void:
	var s:=Sim.new()
	var siege:=Spec.unit("mangonel",2060,1800)
	siege.enemy=true
	siege.tx=1120
	siege.ty=1800
	siege.lead=1
	var d:=Spec.create("Fixture","",[Spec.unit("spearman",1120,1800,1,1),siege],[Spec.goal("dodge","Evade",0,4)])
	d.lethal=true
	s.setup(8,5,true,d)
	s.tick(0.35)
	s.command("hkgroup_select1")
	for i in 50:
		if s.volleys.size(): break
		s.tick(0.05)
	check(not s.volleys.is_empty(),"siege fired")
	if s.volleys.is_empty(): return
	var launch: float=s.volleys[0].start
	s.tick(0.2)
	var move_at: float=s.elapsed
	s.order(Vector2(1120,1400))
	s.tick(4.0)
	var rows: Array=s.match_run.outcomes()
	Training.record(s,rows)
	check(rows[0].state=="done","dodge completed")
	check(is_equal_approx(rows[0].get("reaction",-1.0),move_at-launch),"reaction starts at launch, not selection or cue")
	check(is_equal_approx(rows[0].order,move_at) and rows[0].feedback=="","real order timing and no stale advice")
	check(Training.losses(s)==0,"live units are not casualties")
	s.units[1].hp=0
	s.units[0].withdrawn=true
	check(Training.losses(s)==0,"withdrawn allies and defeated opponents are not losses")
	s.units[0].hp=0
	check(Training.losses(s)==1,"dead allies count even when withdrawn")
	var missed: Dictionary=rows[0].duplicate()
	missed.state="missed"
	missed.order=0.01
	var later: Dictionary=rows[0].duplicate()
	later.opens=5
	later.order=0.1
	later.selection=0.06
	var first:=Training.first_order({"outcomes":[missed,later,rows[0]]})
	check(first==rows[0] and first.selection<first.order,"paired timing uses first successful order in match time")
	check(Training.order_time(missed)<0,"unsuccessful command does not count")
	check(Training.order_time(Training.first_order({"order":0.25}))==0.25,"previous history without objectives")
	check(Training.outcome_note({"recovered":10.4})=="+10 HP","healing shows net health recovered")
	check(Training.outcome_note({"streak":2,"required":3})=="2/3 shots","kite shows consecutive shots")

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		quit(2)
		return
	reports()
	decisions(Spec.examples()[0])
	decisions(Iso.extract(Army.definitions()[2],0))
	var d: Dictionary=Spec.examples()[0]
	d.goals[0]._choice="attack"
	check(Spec.validate(d)!="","internal fields cannot be imported")
	app=preload("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.binds.defaults()
	app.live=true
	app.current=7
	app.do_action("shuffle")
	check(app.chosen_design(7).goals[2].x>1800 and app.preview.sim.match_run.tasks[2].point.x>1800,"new setup and preview switch the front together")
	app.do_action("shuffle")
	check(app.chosen_design(7)==app.designs[7],"new setup preserves original authoring")
	app.start_run(22)
	app.arena.set_process(false)
	app.arena.sim.tick(100)
	app.arena.finish()
	check(app.details.mistakes>0,"baseline captured")
	app.do_action("isolate:2")
	var a=app.arena
	a.set_process(false)
	check(a.design.repeats==5 and a.design.goals.size()==1,"starts five attempts")
	for i in 5:
		var point: Vector2=a.sim.match_run.tasks[0].point
		var dir := 1 if point.x>a.sim.camera.x else -1
		order(dir,i==0)
		a.finish()
		if i<4: a._process(1.1)
	var set_run: Dictionary=app.details
	check(set_run.clean==4 and set_run.corrections==1,"corrected order is a success but not clean")
	check(set_run.attempts[0].order>0.9,"wrong order not scored as fast")
	check(set_run.baseline.index==2,"parent objective stored")
	app.do_action("attempt:0")
	await process_frame
	var detail:=Training.attempt(set_run,app.reviewed_attempt)
	check(detail.corrections==1 and detail.mistakes==0 and detail.seconds==set_run.attempts[0].elapsed,"review uses the chosen attempt")
	check(Training.baseline(detail,0).before.corrections==1 and set_run.outcomes[0].corrections==0,"review preserves the set and uses the right baseline")
	var mirrored:=Training.practice_attempt(set_run,1)
	check(mirrored.variant==((int(set_run.variant)+104729)&0x7fffffff),"repeat uses the selected variation seed")
	check(mirrored.design==preload("res://src/scenario_variation.gd").apply(set_run.design,mirrored.variant,1),"repeat starts on the chosen map")
	app.do_action("attempt:-1")
	await process_frame
	check(app.reviewed_attempt==-1 and app.details==set_run,"back to complete set")
	app.do_action("retest")
	var exam=app.arena
	exam.set_process(false)
	check(not exam.hints and exam.assessment,"test starts without hints")
	check(exam.design.goals.size()==6 and exam.design.goals[2].x>1800,"alternate full layout")
	exam.sim.tick(90)
	exam.finish()
	check(app.details.baseline.retest and not app.details.hints,"retest reported")
	check(Training.comparison(app.details).size()>=3,"comparison available")
	var last: Dictionary=app.details
	app.queue_free()
	await process_frame
	app=preload("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(app.history[0].has("baseline") and Training.comparison(app.history[0])==Training.comparison(last),"saved comparison survives reload")
	app.do_action("review:1")
	app.do_action("attempt:0")
	check(Training.attempt(app.details,app.reviewed_attempt).outcomes[0].corrections==1,"individual review survives history reload")
	app.do_action("retest")
	check(app.reviewed_attempt==-1,"new run clears review")
	check(app.arena.design==last.design,"retest from history matches")
	app.queue_free()
	await process_frame
	print("Decisions and retests: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
