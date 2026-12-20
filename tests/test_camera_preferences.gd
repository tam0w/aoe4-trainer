extends SceneTree
## Exercise camera jumps from the command path and selections from a live scenario.
const Scene = preload("res://main.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		quit(2)
		return
	var app = Scene.instantiate()
	root.add_child(app)
	app.live = true
	app.current = 11
	app.settings.production_cycle = 0
	app.settings.cycle = 2
	app.start_run(41)
	var a = app.arena
	a.set_process(false)
	var s = a.sim
	var centers: Array = s.units.filter(func(u):return u.kind=="town_center").map(func(u):return u.id)
	s._spawn("villager",s.HOME+Vector2(0,120))
	s._spawn("barracks",s.HOME+Vector2(-250,100))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var tile := "producer:"+str(centers[1])
	a.jump(s.EAST)
	a.run_command("pick_next_town")
	check(s.selected==[centers[0]] and s.camera==s.EAST and not s.follow,"remote TC cycling")
	a.run_command("pick_all_barracks")
	check(s.context()=="barracks" and s.camera==s.EAST,"remote producer selection")
	a.ui_action(tile,click)
	check(s.selected==[centers[1]] and s.camera==s.EAST,"remote queue selection")
	a.run_command("pick_next_idle_worker")
	check(s.follow and s.camera==s.center(),"unit follow independent of remote production")
	a.settings.production_cycle = 1
	a.settings.cycle = 0
	a.restart()
	s._spawn("villager",s.HOME+Vector2(0,120))
	s._spawn("barracks",s.HOME+Vector2(-250,100))
	a.jump(s.EAST)
	a.run_command("pick_next_idle_worker")
	check(not s.follow and s.camera==s.EAST,"unit selection independent of centered production")
	a.run_command("pick_next_town")
	check(s.selected==[centers[0]] and s.camera==s.HOME,"TC cycle centers")
	a.ui_action(tile,click)
	check(s.selected==[centers[1]] and s.camera==s.units[centers[1]].pos,"single click centers queue")
	a.run_command("select_all_town_centers")
	check(s.selected==centers and s.camera==s.HOME,"all town centers selects both and frames the main one")
	a.run_command("pick_all_barracks")
	check(s.context()=="barracks" and s.camera==s.center(),"find production centers")
	a.settings.production_cycle = 0
	a.track = 15
	a.design=app.chosen_design(15)
	a.restart()
	var m = s.match_run
	a.run_command("pick_next_scout")
	var scout: int = s.selected[0]
	s.order(s.sites[0])
	s.order(s.sites[1],-1,true)
	var idle: int = s._spawn("scout",s.HOME)
	var path: Array = s.units[scout].path.duplicate(true)
	check(not path.is_empty(),"queued scout route")
	for command in ["pick_all_military","pick_all_military_on_screen","pick_next_idle_military","pick_all_idle_military"]:
		a.run_command(command)
		check(not s.selected.is_empty() and scout not in s.selected and idle not in s.selected,command+" excludes scouts")
	s.order(s.HOME)
	check(s.units[scout].path==path and s.units[scout].dest==s.sites[0],"army move leaves scout route intact")
	a.run_command("pick_next_idle_scout")
	check(s.selected==[idle],"idle scout skips a moving scout")
	var focus: int = m.focus
	var pinned: Vector2 = s.mark
	var first := Vector2(700,650)
	var second := Vector2(3350,3000)
	m.raid(s,"horseman",3,first+Vector2(500,0),first)
	m.raid(s,"spearman",2,second+Vector2(500,0),second)
	s.notify_attack(first+Vector2(15,5))
	check(m.attacks.size()==2,"a sustained attack produces a single notification")
	a.run_command("focus_event_cue")
	check(s.camera==second and s.selected==[idle],"jump to the latest raid without changing selection")
	check(m.focus==focus and s.mark==pinned,"an attack jump leaves the objective alone")
	a.run_command("focus_event_cue")
	check(s.camera==first,"repeat to visit the previous attack")
	a.run_command("focus_event_cue")
	check(s.camera==second,"notification history wraps")
	a.ui_action("task:"+str(focus),click)
	check(s.camera==pinned,"objective click still visits its own point")
	a.run_command("focus_event_cue")
	check(s.camera==second,"after moving away use newest alert")
	s.notify_attack(s.HOME)
	a.run_command("focus_event_cue")
	check(s.camera==s.HOME,"fresh attack resets history browsing")
	s.elapsed+=19.0
	m._sync(s)
	check(m.attacks.is_empty(),"old attack locations expire")
	var enemy: int = s._spawn("spearman",s.units[idle].pos+Vector2(10,0),true)
	s._spar(s.units[enemy],1.0/30.0)
	a.run_command("focus_event_cue")
	check(s.camera==s.units[idle].pos and s.units[idle].flash>0,"enemy contact creates an alert even outside a scripted raid")
	a.restart()
	check(s.match_run.attacks.is_empty(),"new run clears event history")
	a.track = 0
	a.live = false
	a.design={}
	a.restart()
	a.run_command("focus_event_cue")
	check(s.camera==s.mark,"guided drill keeps the original shortcut")
	app.free()
	print("Camera preferences: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
