extends SceneTree
## Tests the actual app, including results and history. Run in an isolated data
## directory to keep real player records untouched.
## XDG_DATA_HOME="$PWD/.tools/simchecks" godot --headless -s tests/test_session.gd
const App := preload("res://main.tscn")
var main
var arena
var sim
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	print("FAIL ",label," / drill ",sim.scenario," step ",sim.step,
		" · ",sim.objective," · ",sim.feedback," / ",arena.toast if is_instance_valid(arena) else "closed")

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		printerr("Use XDG_DATA_HOME=$PWD/.tools/simchecks for this test.")
		quit(2)
		return
	main = App.instantiate()
	root.add_child(main)
	await process_frame
	main.binds.defaults()
	main.settings = main.previous_settings.duplicate()
	main.live = false
	var initial: int = main.history.size()
	for i in 9:
		main.current = i
		main.start_run(120+i)
		arena = main.arena
		arena.set_process(false)
		sim = arena.sim
		await process_frame
		check(arena.size.x>=1440,"layout")
		match i:
			0: relay()
			1,5:
				for _j in sim.total: produce()
			2: rotation()
			3: fronts()
			4:
				key(KEY_PERIOD)
				for _j in 6: build()
			6:
				key(KEY_V,true,true)
				build()
				check(sim.age==2,"feudal")
				produce()
				key(KEY_V,true,true)
				build()
				build()
				check(sim.age==3,"castle")
				produce()
				produce()
			7: reform()
			8:
				field()
				main.leave_arena({},0)
				continue
		check(sim.finished,"drill completed")
		check(sim.mistakes==0,"no errors")
		if sim.finished:
			arena._process(0.02)
			check(main.arena==null and main.page==4,"summary")
			check(main.details.drill==i and main.details.inputs>0,"report")
		else: main.leave_arena({},0)
		await process_frame
	check(main.history.size()==initial+8,"history")
	main.queue_free()
	await process_frame
	main = App.instantiate()
	root.add_child(main)
	await process_frame
	check(main.history.size()==initial+8,"history after relaunch")
	print("Session: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func key(code:Key, ctrl:=false, shift:=false, alt:=false) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.pressed = down
		ev.keycode = code
		ev.physical_keycode = code
		ev.ctrl_pressed = ctrl
		ev.shift_pressed = shift
		ev.alt_pressed = alt
		arena.handle(ev)
	arena.sim.tick(0.06)

func click(pos: Vector2, button:=MOUSE_BUTTON_LEFT, end:=Vector2.INF) -> void:
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.pressed = down
		ev.position = pos if down or not end.is_finite() else end
		ev.button_index = button
		arena.handle(ev)
	sim.tick(0.06)

func select_unit(kind: String, hp:=1.0) -> void:
	for u in sim.units:
		if u.enemy or u.kind!=kind or u.hp>hp or not arena.in_view(u.pos): continue
		click(arena.screen(u.pos)-Vector2(0,15))
		check(sim.selected==[u.id],"clicked "+kind)
		return
	check(false,"no visible "+kind)

func issue(attack:=false) -> void:
	if attack: key(KEY_A)
	click(arena.screen(sim.mark),MOUSE_BUTTON_LEFT if attack else MOUSE_BUTTON_RIGHT)

func relay() -> void:
	for i in 2:
		if i==0: key(KEY_SPACE)
		else: click(arena.map_pixel(sim.mark))
		check(sim.camera.distance_to(sim.mark)<1,"camera jump")
		key(KEY_F1 if sim.mark==sim.NORTH else KEY_F2,true)
	key(KEY_H,true)
	check(sim.camera==sim.HOME,"home")
	for i in 3:
		key(KEY_F1 if sim.mark==sim.NORTH else KEY_F2,false,true)
		if i==2: break
		select_unit("monk")
		issue()
		sim.tick(3.1)

func produce() -> void:
	if sim.finished or sim._goals[sim.step].type!="produce":
		check(false,"expected production step")
		return
	var g: Dictionary = sim._goals[sim.step]
	var kind: String = sim.TRAIN[g.key]
	match kind:
		"town_center": key(KEY_F4)
		"blacksmith": key(KEY_F3)
		"barracks": key(KEY_X,false,true)
		"archery_range": key(KEY_V,false,true)
		"stable": key(KEY_C,false,true)
	check(sim.context()==kind,"context "+kind)
	var code: Key = {
		"train_villager":KEY_Q,"produce_knight":KEY_W,"train_spearman":KEY_Q,"produce_archer":KEY_Q,
		"tech_textiles":KEY_A,"tech_upgrade_knight":KEY_S,"tech_upgrade_spearman":KEY_A,
		"tech_upgrade_archer":KEY_A,"tech_upgrade_melee_armor":KEY_A,"tech_upgrade_ranged_damage":KEY_W
	}[g.key]
	key(code,false,g.count>1)

func build() -> void:
	if sim.finished or sim._goals[sim.step].type!="place":
		check(false,"expected build step")
		return
	var item: String = sim._goals[sim.step].key
	var buttons: Array = {
		"build_house":[KEY_Q,KEY_Q],"build_barracks":[KEY_Q,KEY_S],
		"build_mining_camp":[KEY_Q,KEY_R],"build_lumber_camp":[KEY_Q,KEY_E],
		"build_archery_range":[KEY_W,KEY_A],"build_stable":[KEY_W,KEY_S],
		"landmark_1":[KEY_T,KEY_Q],"landmark_2":[KEY_T,KEY_W]
	}[item]
	for code in buttons: key(code)
	check(sim.pending==item,"placement "+item)
	click(arena.screen(sim.mark))

func rotation() -> void:
	select_unit("knight",0.4)
	issue()
	sim.tick(2.8)
	var p: Vector2 = arena.size/2
	click(p+Vector2(-255,15),MOUSE_BUTTON_LEFT,p+Vector2(-2,113))
	check(sim.selected.size()==3,"box three healthy riders")
	issue()
	issue(true)
	key(KEY_C,true)
	issue()
	issue()
	sim.tick(5)

func fronts() -> void:
	key(KEY_C,true)
	key(KEY_1,true)
	key(KEY_SPACE)
	key(KEY_R,false,false,true)
	key(KEY_2,true)
	key(KEY_C)
	issue(true)
	produce()
	key(KEY_1)
	key(KEY_1)
	check(sim.camera.distance_to(sim.mark)<470,"group camera")
	issue()
	issue(true)
	key(KEY_2)
	key(KEY_2)
	issue()

func reform() -> void:
	key(KEY_X,true)
	key(KEY_1,true)
	key(KEY_V,true)
	key(KEY_1,false,true)
	key(KEY_X,true)
	key(KEY_1,true,false,true)
	var p: Vector2 = arena.size/2
	click(p+Vector2(-300,-116),MOUSE_BUTTON_LEFT,p+Vector2(8,80))
	check(sim.selected.size()==7,"front lines")
	key(KEY_2,true)
	key(KEY_2)
	issue(true)
	key(KEY_C,true)
	key(KEY_3,true,true)
	key(KEY_1)
	issue()

func field() -> void:
	click(arena.map_pixel(sim.NORTH))
	check(sim.camera.distance_to(sim.NORTH)<1,"minimap click")
	key(KEY_Z,true)
	check(sim.selected.size()==11,"screen only")
	key(KEY_F4)
	check(sim.camera.distance_to(sim.NORTH)<1 and sim.context()=="town_center","remote TC")
	key(KEY_Q)
	check(not sim.units[sim.selected[0]].queue.is_empty(),"remote queue")
	key(KEY_BRACKETRIGHT)
	var p := Vector2(1251,2136)
	check(arena.world(arena.screen(p)).distance_to(p)<0.1,"rotated transform")
	click(arena.size/2,MOUSE_BUTTON_WHEEL_UP)
	check(arena.field.zoom>1.0,"zoom")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(arena.paused,"pause")
	key(KEY_ESCAPE)
	check(not arena.paused,"resume")
