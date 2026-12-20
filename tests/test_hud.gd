extends SceneTree
## Verify production controls and camera movement through the arena event path.
const Scene = preload("res://main.tscn")
var app
var a
var s
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func press(action: String, double := false, button := MOUSE_BUTTON_LEFT) -> void:
	# Headless Godot need not draw, so supply the hit record explicitly.
	var point := Vector2(110,a.size.y-160)
	a.targets = [[Rect2(point-Vector2(5,5),Vector2(10,10)),action]]
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.pressed = down
		e.button_index = button
		e.double_click = double
		a.handle(e)

func motion(point: Vector2, delta := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = delta
	a.handle(event)

func arrow(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	a.handle(event)

func check_pan_boundaries() -> void:
	var end: Vector2 = a.size
	var group := Rect2(end.x-140,a.TOP+12,124,37)
	a.group_bounds = group
	a.objective_end = Vector2(422,206)
	a.queue_bounds = Rect2(0,end.y-a.DOCK-58,197,58)
	check(a.settings.pan_speed==850 and a.settings.key_pan_speed==850,"default camera speeds match")
	for width in [4,64,120,128]:
		a.settings.edge_width = width
		var distance: float = width*0.5
		var left := distance
		var right := end.x-distance
		var top := minf(a.TOP+distance,group.end.y-1)
		check(a.edge_direction(Vector2(left,a.objective_end.y+distance))==Vector2(-1,-1),"upper left below objectives")
		check(a.edge_direction(Vector2(right,group.end.y+distance))==Vector2(1,-1),"upper right below groups")
		check(a.edge_direction(Vector2(group.position.x-distance,top))==Vector2(1,-1),"upper right beside groups")
		check(a.edge_direction(Vector2(left,a.queue_bounds.position.y-distance))==Vector2(-1,1),"lower left above production")
		for step in 3:
			a.settings.minimap_size = step
			var mini: Vector2 = a.minimap_frame().position
			for point in [mini-Vector2.ONE*distance,Vector2(right,mini.y-distance),Vector2(mini.x-distance,end.y-a.DOCK-distance)]:
				check(a.edge_direction(point)==Vector2.ONE,"lower right near minimap %d at %s"%[step,point])
			check(a.edge_direction(mini)==Vector2.ZERO,"minimap corner is inert")
			check(a.edge_direction(Vector2(end.x-1,mini.y+12))==Vector2.ZERO,"minimap margin is inert")
	a.settings.minimap_size = 2
	a.settings.edge_width = 64
	a.group_bounds.size.y = 37+9*41
	check(a.edge_direction(Vector2(end.x-4,a.TOP+4))==Vector2(1,-1),"exposed upper-right margin")
	check(a.edge_direction(Vector2(end.x-5,240))==Vector2.RIGHT,"outer edge beside groups")
	check(a.edge_direction(Vector2(group.position.x-55,240))==Vector2.RIGHT,"inner edge beside groups")
	check(a.edge_direction(Vector2(a.objective_end.x+55,180))==Vector2.LEFT,"inner edge beside objectives")
	check(a.edge_direction(Vector2(a.objective_end.x+64,180))==Vector2.ZERO,"inner objective edge respects width")
	a.feedback_bounds = Rect2(16,216,200,38)
	check(a.edge_direction(Vector2(341,220))==Vector2.UP,"exposed terrain beside short feedback")
	check(a.edge_direction(Vector2(55,261))==Vector2(-1,-1),"diagonal pan below feedback")
	check(a.edge_direction(Vector2(55,230))==Vector2.ZERO,"feedback is inert")
	var click := InputEventMouseButton.new()
	for p in [Vector2(35,189),a.feedback_bounds.get_center(),group.end+Vector2(-20,1),a.queue_bounds.get_center()]:
		click.position = p
		for button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			click.button_index = button
			click.pressed = true
			a.handle(click)
			click.pressed = false
			a.handle(click)
			check(not a.playing and a.drag=="" and a.mouse_count==0,"HUD does not pass clicks to the map "+str(p))
	a.feedback_bounds = Rect2()
	var corridor := Vector2(end.x-30,a.group_bounds.end.y+5)
	check(a.edge_direction(corridor)==Vector2(1,-1),"upper right with ten groups and largest minimap")
	corridor.y = a.minimap_frame().position.y-5
	check(a.edge_direction(corridor)==Vector2(1,1),"lower right with ten groups and largest minimap")
	a.settings.minimap_size = 0
	a.group_bounds = Rect2()
	a.objective_end = Vector2.ZERO
	a.queue_bounds = Rect2()

func check_panning() -> void:
	var origin := Vector2(2100,2100)
	var mid: Vector2 = a.size/2
	var right := Vector2(a.size.x-1,mid.y)
	a.settings.edge = true
	check(a.settings.edge_width==128,"initial edge width")
	check(a.edge_direction(Vector2(127,mid.y))==Vector2.LEFT,"wider left band")
	check(a.edge_direction(Vector2(mid.x,a.TOP+127))==Vector2.UP,"wider top band")
	check(a.edge_direction(Vector2(128,mid.y))==Vector2.ZERO,"wider band has a boundary")
	check_pan_boundaries()
	a.settings.edge_width = 24
	a.targets.clear()
	a.jump(origin)
	a.update_pan(0.1)
	check(s.camera==origin and not a.playing,"no scrolling without a fresh motion")
	var top := Vector2(mid.x,a.TOP+10)
	var bottom := Vector2(mid.x,a.size.y-a.DOCK-10)
	var mini: Vector2 = a.minimap().grow(14).position
	a.objective_end = Vector2(422,276)
	a.group_bounds = Rect2(a.size.x-140,a.TOP,140,80)
	a.queue_bounds = Rect2(0,a.size.y-a.DOCK-58,197,58)
	for point in [Vector2(mid.x,a.TOP-1), Vector2(mid.x,a.size.y-a.DOCK), Vector2(21,86),
			Vector2(22,132), Vector2(a.size.x-6,92), mini+Vector2(30,50), Vector2(a.size.x-2,mini.y+8),
			Vector2(19,a.size.y-a.DOCK-12), Vector2(1,a.size.y-a.DOCK-5)]:
		check(a.edge_direction(point)==Vector2.ZERO,"exclude HUD and its gaps "+str(point))
	var northwest := Vector2(-1,-1)
	check(a.edge_direction(Vector2(2,132))==Vector2.LEFT,"left edge alongside objectives")
	check(a.edge_direction(Vector2(180,a.TOP+4))==Vector2.UP,"top edge above objectives")
	check(a.edge_direction(Vector2(180,276))==Vector2.UP,"top edge below objectives")
	check(a.edge_direction(Vector2(180,300))==Vector2.ZERO,"objective band respects width")
	check(a.edge_direction(Vector2(423,276))==Vector2.ZERO,"objective band stops at the panel")
	for point in [Vector2(2,a.TOP+4),Vector2(16,278)]:
		check(a.edge_direction(point)==northwest,"upper left around objectives "+str(point))
	check(a.edge_direction(Vector2(91,a.queue_bounds.position.y-5))==Vector2.DOWN,"pan above queue tiles")
	check(a.edge_direction(mini+Vector2(90,-6))==Vector2.DOWN,"pan above minimap")
	check(a.edge_direction(mini+Vector2(-8,50))==Vector2.RIGHT,"pan beside minimap")
	check(a.edge_direction(top+Vector2(0,14))==Vector2.ZERO,"top edge inner boundary")
	motion(top)
	a.update_pan(0.03)
	motion(Vector2(mid.x,27))
	a.update_pan(0.1)
	check(s.camera==origin and not a.playing,"crossing to toolbar doesn't start timer")
	var points := {Vector2.UP:top,Vector2.DOWN:bottom,Vector2.LEFT:Vector2(10,mid.y),Vector2.RIGHT:right}
	for dir in points:
		a.jump(origin)
		motion(points[dir])
		check(a.edge_motion==dir,"detect playable edge "+str(dir))
		a.update_pan(0.1)
		check((s.camera-origin).dot(dir)>0 and a.playing,"scroll at edge "+str(dir))
	for height in [106,200,276]:
		a.objective_end.y = height
		a.jump(origin)
		motion(Vector2(19,height+9))
		a.update_pan(0.1)
		check(s.camera.x<origin.x and s.camera.y<origin.y,"diagonal pan below objectives height "+str(height))
		motion(Vector2(22,height-2))
		check(a.edge_motion==Vector2.ZERO,"objective stops pan")
	a.jump(origin)
	motion(Vector2(19,287))
	a.objective_end.y = 325
	a.update_pan(0.1)
	check(a.edge_motion==Vector2.ZERO and s.camera==origin,"objective expansion cancels a parked pan")
	a.objective_end.y = 276
	a.update_pan(0.1)
	check(s.camera==origin,"objective collapse needs fresh pointer motion")
	a.settings.smooth=120
	motion(bottom)
	a.update_pan(0.1)
	motion(Vector2(mid.x,a.size.y-20))
	var stopped: Vector2 = s.camera
	a.update_pan(0.1)
	check(s.camera==stopped,"entering command panel immediately cancels smoothed pan")
	a.settings.smooth=0
	a.group_bounds = Rect2()
	a.jump(origin)
	motion(Vector2(a.size.x-1,a.TOP+5))
	a.update_pan(0.1)
	check(is_equal_approx(a.screen(origin).distance_to(mid),a.settings.pan_speed*0.1),"corner scroll speed is normalized")
	root.mouse_exited.emit()
	var before: Vector2 = s.camera
	a.update_pan(0.1)
	check(s.camera==before,"leaving the canvas cancels scrolling")
	motion(Vector2(a.settings.edge_width,mid.y))
	check(a.edge_motion==Vector2.ZERO,"respect the configured edge width")
	motion(right)
	a.restart()
	before=s.camera
	a.update_pan(0.1)
	check(s.camera==before and not a.playing,"restart clears a parked edge")
	motion(right)
	a.update_pan(0.1)
	before=s.camera
	a.lost_focus()
	motion(Vector2.ZERO)
	a.update_pan(0.1)
	check(a.paused and s.camera==before,"losing focus pauses pan")
	a.paused=false
	a.update_pan(0.1)
	check(s.camera==before,"no drift after resuming")
	motion(right)
	arrow(KEY_LEFT,true)
	a.update_pan(0.1)
	arrow(KEY_LEFT,false)
	check(s.camera.x<before.x,"an arrow overrides the opposite edge")
	before=s.camera
	a.update_pan(0.1)
	check(s.camera==before,"releasing an arrow stops pan")
	var button := InputEventMouseButton.new()
	button.position=mid
	button.button_index=MOUSE_BUTTON_MIDDLE
	button.pressed=true
	a.handle(button)
	motion(right,Vector2(15,0))
	button.position=right
	button.pressed=false
	a.handle(button)
	a.update_pan(0.1)
	check(s.camera==before-Vector2(15,0),"middle drag to an edge stops upon release")
	a.settings.drag_speed=150
	a.settings.drag_reverse=true
	button.pressed=true
	a.handle(button)
	motion(mid,Vector2(10,0))
	button.pressed=false
	a.handle(button)
	check(s.camera==before,"drag speed and inversion apply independently")
	a.settings.drag_speed=100
	a.settings.drag_reverse=false
	a.settings.key_pan_speed=400
	arrow(KEY_LEFT,true)
	a.update_pan(0.1)
	arrow(KEY_LEFT,false)
	check(is_equal_approx(before.x-s.camera.x,40.0),"keyboard pan has its own speed")
	a.update_pan(0.1)
	a.settings.key_pan_speed=850
	a.settings.edge=false
	motion(right)
	check(a.edge_motion==Vector2.ZERO,"edge scrolling can be disabled")
	a.binds.entries.pan_right=["J"]
	arrow(KEY_J,true)
	a.update_pan(0.1)
	arrow(KEY_J,false)
	check(s.camera.x>before.x,"custom camera key still works with edges disabled")

func check_text_size() -> void:
	var initial: Vector2 = a.size
	var menu: Rect2 = app.frame()
	var list: Rect2 = app.list_rect()
	var original_height: int = app.header_height()
	var map: Rect2 = a.minimap()
	var zoom: float = a.field.zoom
	var camera: Vector2 = s.camera
	var marker: Vector2 = a.screen(s.sites[0])
	for state in ["windowed","limited","failed","requesting","locked","suspended","unsupported","denied"]:
		app.screen_state=state
		check(app.fullscreen_label()==("Enter fullscreen" if state in ["windowed","limited","failed"] else "Exit fullscreen"),"fullscreen action in "+state)
	app.screen_state="windowed"
	app.key_page=20
	app.history_offset=22
	for percent in [100,95,90,85,80]:
		app.settings.ui_scale=percent
		app.apply_interface_scale()
		await process_frame
		check(app.font_pixels(20)==percent/5 and a.font_pixels(20)==percent/5,"text size in menu and HUD at %d%%"%percent)
		check(app.frame()==menu and app.list_rect().size==list.size,"menu width and list height stable at %d%%"%percent)
		check(app.header_height()==roundi(80.0*percent/100) and app.list_rect().position.y==list.position.y+app.header_height()-original_height,"navigation and content aligned at %d%%"%percent)
		check(app.visible_rows()==floori(676.0/roundi(48.0*percent/100)),"drill list density at %d%%"%percent)
		check(app.key_page%app.key_rows==0 and app.history_offset%app.history_rows==0,"page starts aligned at %d%%"%percent)
		check(125+app.font_pixels(113)+app.key_rows*app.font_pixels(55)+app.font_pixels(16)+40<=870,"controls pager fits at %d%%"%percent)
		check(140+app.font_pixels(60)+app.history_rows*app.font_pixels(56)+52<=870,"history pager fits at %d%%"%percent)
		if percent==85: check(app.key_rows==12 and app.visible_rows()==16,"85% fits additional rows")
		check(a.size==initial and a.minimap()==map and root.content_scale_factor==1.0,"viewport and minimap stay fixed at %d%%"%percent)
		check(a.field.zoom==zoom and s.camera==camera and a.screen(s.sites[0])==marker,"world and camera stay fixed at %d%%"%percent)
	a.settings.edge=true
	a.restart()
	check(is_equal_approx(a.field.zoom,1.0),"text size preserves initial zoom")
	var start: Vector2 = s.camera
	motion(Vector2(28,a.size.y/2))
	a.update_pan(0.1)
	check(s.camera==start,"text size preserves edge width")
	motion(Vector2(20,a.size.y/2))
	a.update_pan(0.1)
	check(is_equal_approx(start.x-s.camera.x,a.settings.pan_speed*0.1),"text size preserves pan speed")
	a.pointer=a.size/2
	for i in 20: a.run_command("zoom_in")
	check(is_equal_approx(a.field.zoom,2.2),"zoom maximum")
	for i in 30: a.run_command("zoom_out")
	check(is_equal_approx(a.field.zoom,0.52),"zoom minimum")
	a.run_command("default")
	check(is_equal_approx(a.field.zoom,1.0),"zoom reset")

func rows() -> Array:
	return a.production.entries(s)

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		quit(2)
		return
	app=Scene.instantiate()
	root.add_child(app)
	await process_frame
	app.live=true
	app.current=11
	app.start_run(41)
	a=app.arena
	a.set_process(false)
	s=a.sim
	check(rows().is_empty(),"unrelated queues hidden")
	a.run_command("select_all_town_centers")
	a.run_command("train_villager",true)
	check(rows().size()==2,"two producers")
	check(rows()[0].name=="TC 1" and rows()[1].name=="TC 2","stable producer identities")
	check(rows()[0].unit.queue.size()==3 and rows()[1].unit.queue.size()==2,"separate totals")
	var first: Dictionary = rows()[0].unit
	var second: Dictionary = rows()[1].unit
	var action := "producer:"+str(second.id)
	s.camera=s.sites[0]
	press(action)
	check(s.selected==[second.id] and s.camera==s.sites[0],"select without moving camera")
	var before: Vector2 = second.rally
	press(action,false,MOUSE_BUTTON_RIGHT)
	check(second.rally==before,"right click on queue does not issue a rally")
	press(action,true)
	check(s.camera==second.pos and s.selected==[second.id],"double click focuses producer")
	s.tick(1)
	check(first.progress>0.9 and first.progress<1.1,"actual queue progress")
	a.run_command("cancel_all_production_items")
	check(rows().size()==1 and rows()[0].unit==first,"cancel removes stale entries")
	a.run_command("train_scout")
	s.tick(4.2)
	check(rows()[1].item=="" and rows()[1].unit.queue.is_empty(),"idle TC remains visible")
	# The authored two-TC layout intentionally omits unrelated buildings.
	s._spawn("blacksmith",s.HOME+Vector2(600,0))
	a.run_command("pick_all_blacksmith")
	a.run_command("tech_upgrade_melee_armor")
	check(rows().any(func(r):return r.item=="tech_upgrade_melee_armor"),"research")
	a.run_command("cancel_last_production_item")
	check(not rows().any(func(r):return r.item=="tech_upgrade_melee_armor"),"cancel research")
	s.setup(13,77,true)
	check(rows().size()==2 and rows().all(func(r):return r.stalled),"stalled production visible")
	a.run_command("pick_next_idle_worker")
	a.run_command("select_inline_menu_1")
	a.run_command("build_house")
	a.send_order(s.HOME+Vector2(240,230),-1,false)
	check(rows().all(func(r):return not r.stalled),"house clears blocked state")
	s.tick(0.2)
	check(s.population()>s.population_limit-10,"blocked queues resume")
	for i in 10:
		var id: int=s._spawn("barracks",s.HOME+Vector2(0,450+i*100))
		s.units[id].queue.append("train_spearman")
	var cap: int = a.production.page_size(1150,rows().size())
	check(cap>0 and cap<rows().size() and cap*188+54<=1150,"overflow stays within the dock")
	a.production.pages=3
	press("more_queues")
	check(a.production.page==1,"queue page change")
	press("fold")
	check(a.folded,"minimize the objective list")
	a.restart()
	check(a.production.page==0 and rows().is_empty() and not a.folded,"restart clears stale UI")
	check_panning()
	await check_text_size()
	app.queue_free()
	await process_frame
	print("HUD and camera: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
