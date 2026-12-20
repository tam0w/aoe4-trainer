extends SceneTree
## Mouse, keyboard and camera transitions independent of the browser's event loop.
const Scene = preload("res://main.tscn")
var app
var a
var sim
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func click(pos: Vector2, ctrl := false, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position=pos
		ev.pressed=down
		ev.button_index=button
		ev.ctrl_pressed=ctrl
		a.handle(ev)

func cycle() -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode=KEY_J
		ev.physical_keycode=KEY_J
		ev.pressed=down
		a.handle(ev)

func check_map() -> void:
	a.binds.entries.minimap_cycle_zoom_level=["J"]
	a.targets.clear()
	a.settings.minimap_size=0
	a.settings.edge=true
	var start: Vector2 = sim.camera
	cycle()
	check(a.settings.minimap_size==1 and sim.camera==start and not a.playing,"resize before start leaves simulation parked")
	for step in [1,2,0]:
		var rect: Rect2 = a.minimap()
		var corner: Vector2 = a.minimap_frame().position
		var side: int = [230,288,345][step]
		check(rect.size==Vector2(side,side) and rect.end==a.size-Vector2(20,20),"size and anchor %d"%step)
		check(a.edge_direction(corner+Vector2(50,-8))==Vector2.DOWN,"bottom edge follows resized minimap")
		check(a.edge_direction(corner+Vector2(-8,50))==Vector2.RIGHT,"right edge follows resized minimap")
		check(a.edge_direction(corner+Vector2(1,1))==Vector2.ZERO,"minimap frame never pans")
		var point: Vector2 = sim.sites[1]
		var pixel: Vector2 = a.map_pixel(point)
		check(a.mini_to_world(pixel).is_equal_approx(point),"map projection round trip")
		click(pixel)
		check(sim.camera.is_equal_approx(point),"jump at each size")
		sim.select([0])
		click(corner+Vector2(5,10))
		click(Vector2(a.size.x-1,corner.y+40))
		check(sim.selected==[0] and sim.camera.is_equal_approx(point),"inactive minimap border")
		var available := corner.x-26.0
		var cap: int = a.production.page_size(available,13)
		check(cap*(a.production.WIDTH+a.production.GAP)+a.production.PAGER<=available,"queue pages fit")
		var before: Vector2 = sim.camera
		if step!=0: cycle()
		check(sim.camera==before,"cycling leaves camera in place")
	check(a.settings.minimap_size==0,"hotkey wraps to default size")

func check_queue() -> void:
	a.run_command("select_all_town_centers")
	a.run_command("train_villager",true)
	var rows: Array = a.production.entries(sim)
	var first: Dictionary = rows[0].unit
	var second: Dictionary = rows[1].unit
	second.queue.append("train_scout")
	second.progress=1.25
	var pos := Vector2(100,a.size.y-160)
	a.targets=[[Rect2(pos-Vector2(5,5),Vector2(10,10)),"producer:"+str(second.id)]]
	sim.select([first.id])
	sim.pending="squad_order_attack_move"
	sim.camera=sim.sites[0]
	var count: int = a.mouse_count
	click(pos,true)
	check(a.mouse_count==count+1 and second.queue==["train_villager","train_villager"],"Ctrl-click cancels newest item")
	check(first.queue.size()==3 and second.progress==1.25,"other building and partial progress retained")
	check(sim.selected==[first.id] and sim.camera==sim.sites[0] and sim.pending=="squad_order_attack_move","no selection, camera or order change")
	click(pos,true)
	sim._spawn("villager",sim.HOME+Vector2(0,125))
	sim.population_limit=sim.population()
	second.progress=sim.QUEUE_SECONDS
	check(sim.queue_stalled(second),"fixture at population limit")
	click(pos,true)
	check(second.queue.is_empty() and second.progress==0 and not sim.queue_stalled(second),"cancel final blocked item")
	click(pos,true)
	check(a.mouse_count==count+3 and first.queue.size()==3,"idle tile ignored")
	check(not sim.cancel_queued(-1) and not sim.cancel_queued(sim.units.size()),"stale target ignored")
	sim.pending=""
	a.run_command("cancel_last_production_item")
	check(first.queue.size()==2,"normal hotkey still cancels selected producer")

func check_health() -> void:
	var unit := {"kind":"villager","hp":1.0,"enemy":false}
	check(a.field.health_bars==1 and a.field.shows_health(unit,false),"always visible reaches battlefield")
	a.field.health_bars=0
	check(not a.field.shows_health(unit,false) and a.field.shows_health(unit,true),"contextual selected")
	unit.hp=0.75
	check(a.field.shows_health(unit,false),"contextual wounded")
	unit.hp=1.0
	unit.enemy=true
	check(a.field.shows_health(unit,false),"contextual enemy")
	a.field.health_bars=2
	check(not a.field.shows_health(unit,true),"hidden suppresses even selected bars")

func cue(pos: Vector2) -> String:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	a.handle(ev)
	return a.cursor_glyph()

func check_cursors() -> void:
	a.targets.clear()
	a.live=false
	a.track=7
	a.design={}
	a.restart()
	var troop: Dictionary = sim.units.filter(func(u): return u.kind=="spearman")[0]
	var enemy: Dictionary = sim.units.filter(func(u): return u.enemy)[0]
	var friendly: Vector2 = a.screen(troop.pos)-Vector2(0,19)
	var foe: Vector2 = a.screen(enemy.pos)-Vector2(0,29)
	var ground: Vector2 = a.size/2+Vector2(120,-120)
	check(cue(friendly)=="" and a.hover==troop.id and a.mouse_default_cursor_shape==Control.CURSOR_ARROW,"friendly hover keeps the standard pointer and tooltip target")
	check(cue(foe)=="" and cue(ground)=="" and not a.playing,"idle cursor cannot promise attack or start a drill")
	click(ground,false,MOUSE_BUTTON_RIGHT)
	check(a.order_icon=="" and not a.order_point.is_finite(),"no success marker when nothing is selected")
	click(friendly)
	check(cue(friendly)=="" and a.hover==troop.id,"selected friendly unit has no cursor overlay")
	check(cue(foe)=="swords" and sim.selected==[troop.id],"targeted attack appears immediately after selection")
	click(foe,false,MOUSE_BUTTON_RIGHT)
	check(a.order_icon=="swords" and troop.mode=="focus" and troop.target==enemy.id,"focus confirmation matches enemy under cursor")
	check(cue(ground)=="" and a.mouse_default_cursor_shape==Control.CURSOR_ARROW,"ordinary movement keeps the standard pointer")
	click(ground,false,MOUSE_BUTTON_RIGHT)
	check(a.order_icon=="" and troop.mode=="move" and a.order_point.is_equal_approx(troop.dest) and a.order_end>sim.elapsed,"ordinary move pulses at the destination without an icon")
	a.run_command("squad_order_attack_move")
	check(cue(foe)=="crosshair" and cue(ground)=="crosshair","attack-move takes precedence over target focus")
	click(ground)
	check(a.order_icon=="crosshair" and troop.mode=="attack" and a.order_end>sim.elapsed,"attack-move confirmation survives command consumption")
	a.run_command("squad_order_patrol")
	check(cue(foe)=="route","patrol never implies focus fire")
	click(ground)
	check(a.order_icon=="route" and troop.mode=="patrol","patrol confirmation")
	sim.select([0])
	check(cue(foe)=="swords","Town Center can direct fire")
	sim.select([sim.units.find_custom(func(u): return u.kind=="stable")])
	check(cue(foe)=="flag","production building sets rally over an enemy")
	var worker: Dictionary = sim.units.filter(func(u): return u.kind=="villager")[0]
	sim.select([worker.id])
	check(cue(foe)=="","workers do not show movement or combat icons")
	var saved_camera: Vector2 = sim.camera
	a.jump(sim.HOME)
	var town := Vector2(a.size/2)-Vector2(0,76)
	check(cue(town)=="garrison" and a.mouse_default_cursor_shape==Control.CURSOR_CROSS,"entry cursor replaces the pointer on a compatible shelter")
	check(cue(town+Vector2(-300,-85))=="","stable is an ordinary selection for villagers")
	click(town,false,MOUSE_BUTTON_RIGHT)
	check(a.order_icon=="garrison" and worker.mode=="seeking" and worker.shelter_id==0,"right click enters the indicated building")
	sim.tick(2)
	check(worker.mode=="sheltered" and cue(town)=="" and a.mouse_default_cursor_shape==Control.CURSOR_ARROW,"normal pointer returns after shelter")
	sim.command("return_villagers_to_work")
	sim.tick(2)
	sim.select([worker.id])
	a.jump(saved_camera)
	a.run_command("select_inline_menu_1")
	check(cue(ground)=="","right click cancels open build menu")
	a.run_command("build_house")
	check(cue(ground)=="hammer","placement cue")
	click(ground)
	check(a.order_icon=="","unsuccessful construction has no success pulse")
	sim.select([troop.id])
	a.run_command("squad_order_attack_move")
	a.objective_end=Vector2(425,225)
	a.group_bounds=Rect2(a.size.x-140,65,140,60)
	a.queue_bounds=Rect2(0,a.size.y-185,309,58)
	a.targets=[[Rect2(ground-Vector2(4,4),Vector2(8,8)),"pause"]]
	for point in [ground,Vector2(715,20),Vector2(20,175),a.group_bounds.get_center(),a.queue_bounds.get_center(),
			a.minimap().get_center(),a.minimap_frame().position+Vector2.ONE,Vector2(715,a.size.y-50)]:
		check(cue(point)=="" and a.hover==-1 and a.mouse_default_cursor_shape!=Control.CURSOR_CROSS,"no cursor cue on HUD "+str(point))
	a.targets.clear()
	for kind in ["select","mini"]:
		a.drag=kind
		check(cue(ground)=="","dragging suppresses cues "+kind)
	a.drag=""
	for command in ["pan","orbit"]:
		a.held[5]=command
		check(cue(ground)=="","camera motion suppresses cues "+command)
	a.held.clear()
	a.paused=true
	check(cue(ground)=="","paused battlefield has no cues")
	a.paused=false
	check(cue(ground)=="crosshair","active command returns on resume")
	root.mouse_exited.emit()
	check(a.cursor_glyph()=="","pointer leaving clears cues")
	a.restart()
	check(a.order_icon=="" and not a.order_point.is_finite(),"restart clears confirmations")

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		quit(2)
		return
	app=Scene.instantiate()
	root.add_child(app)
	await process_frame
	# Keep this suite's artificial shortcut out of the following suites' saves.
	var previous := FileAccess.get_file_as_bytes(app.DB) if FileAccess.file_exists(app.DB) else PackedByteArray()
	app.binds.defaults()
	app.settings=app.previous_settings.duplicate()
	app.live=true
	app.current=11
	app.settings.health_bars=1
	app.start_run(41)
	a=app.arena
	a.set_process(false)
	sim=a.sim
	check_map()
	check_queue()
	check_health()
	check_cursors()
	if previous.is_empty():
		if FileAccess.file_exists(app.DB): DirAccess.remove_absolute(ProjectSettings.globalize_path(app.DB))
	else:
		var file := FileAccess.open(app.DB,FileAccess.WRITE)
		file.store_buffer(previous)
		file.close()
	app.queue_free()
	await process_frame
	print("HUD preferences and cancellation: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
