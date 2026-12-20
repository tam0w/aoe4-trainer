extends SceneTree
## Exercise the controls UI through the app's event handler. No live profile needed.
var checks := 0
var failures := 0
var app

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func key(code:Key, ctrl:=false, shift:=false, down:=true) -> void:
	var event := InputEventKey.new()
	event.pressed = down
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	app._input(event)

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		printerr("Set XDG_DATA_HOME to an isolated directory ending in /simchecks.")
		quit(2)
		return
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.binds.defaults()
	var catalog := []
	for section in [5,4,0,1,2,3]:
		if app.section_items(section).is_empty(): continue
		app.do_action("section:"+str(section))
		verify(app.section_index()==section,"open category")
		for id in app.section_items(section):
			verify(id not in catalog and id!=8,"unique scenario")
			catalog.append(id)
			app.do_action("choose:"+str(id))
			app.do_action("drill_keys")
			verify(app.filtered().size()==app.drill_keys.size(),"all drill keys exist for %d"%id)
			app.do_action("page:0")
			app.do_action("mode:guided")
			verify(app.current<8 and app.section_index()==(section if section<4 else 0),"switch to guided within category")
			app.do_action("mode:scenario")
	verify(catalog.size()==38,"all scenarios reachable")
	app.current=catalog.front()
	key(KEY_UP)
	verify(app.current==catalog.back(),"keyboard wraps categories")
	key(KEY_DOWN)
	verify(app.current==catalog.front(),"keyboard returns to first scenario")
	app.live = false
	app.settings = app.previous_settings.duplicate()
	await process_frame
	app.do_action("page:2")
	verify(app.filtered().size()==app.binds.labels.size(),"no search shows every binding")
	key(KEY_META)
	key(KEY_H,true)
	verify(not app.exact_key and not app.modal,"idle Controls ignores keypresses")
	app.do_action("lookup")
	key(KEY_CTRL,true)
	verify(app.modal=="lookup","wait for shortcut")
	key(KEY_H,true)
	verify(app.filtered()==["select_focus_capital"],"lookup matches the entire shortcut")
	app.do_action("clear")
	verify(not app.exact_key and not app.custom_keys,"clear search without changing keys")
	app.do_action("lookup")
	key(KEY_ALT)
	key(KEY_ALT,false,false,false)
	verify(app.filtered()==["orbit"],"explicit modifier lookup on release")
	app.do_action("clear")
	verify(app.binds.key_name("2× Ctrl+MouseX1")=="2× Ctrl+Mouse 4","mouse chord label")
	verify(app.binds.key_name("Meta")!="Meta","platform key label")
	app.do_action("edit:select_focus_capital:1")
	app.do_action("double")
	key(KEY_F9)
	verify(app.binds.entries.select_focus_capital==["Ctrl+H","2× F9"],"secondary key double tap")
	app.do_action("reset_keys")
	app.do_action("close")
	verify(app.custom_keys,"cancel reset keeps changes")
	app.do_action("reset_keys")
	app.do_action("confirm")
	verify(not app.custom_keys and app.binds.entries.select_focus_capital==["Ctrl+H"],"restore defaults")
	for i in 8:
		app.current=i
		app.do_action("drill_keys")
		verify(not app.filtered().is_empty() and app.filtered().size()==app.drill_keys.size(),"keys for drill %d" % i)
		await process_frame
	verify("hkgroup_add_exclusively3" in app.drill_keys,"exclusive transfer key")
	app.do_action("filter:0")
	app.do_action("edit:select_all_town_centers:0")
	key(KEY_CTRL,true)
	key(KEY_SHIFT,true,true)
	verify(app.modal=="edit","modifier prefix still recording")
	key(KEY_J,true,true)
	key(KEY_SHIFT,true,false,false)
	key(KEY_CTRL,false,false,false)
	verify(app.modal=="" and app.binds.display("select_all_town_centers")=="Ctrl+Shift+J","recorded complete chord")
	app.current=1
	app.do_action("start")
	key(KEY_J,true,true)
	verify(app.arena.sim.context()=="town_center","context via custom shortcut")
	key(KEY_Q)
	verify(app.arena.sim.step==1,"accepted production via custom mapping")
	app.leave_arena({},0)
	await process_frame
	app.queue_free()
	await process_frame
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	verify(app.binds.display("select_all_town_centers")=="Ctrl+Shift+J","custom key survived restart")
	if FileAccess.file_exists("res://.tools/Titus.rkp"):
		app.read_profile("res://.tools/Titus.rkp")
		verify(app.binds.profile_name=="Titus","import through controls")
		app.do_action("close")
		app.live=false
		app.current=7
		app.do_action("start")
		key(KEY_X,true)
		key(KEY_1,false,false) # mapped to infantry in this file
		verify(app.arena.sim.selected.size()==4 and app.arena.sim.groups.is_empty(),"custom digit priority")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_1
		e.alt_pressed = true
		e.pressed = true
		app._input(e)
		verify(app.arena.sim.step==1,"Alt+1 assignment")
		key(KEY_2)
		key(KEY_1,false,true)
		verify(app.arena.sim.step==2 and app.arena.sim.groups[1].size()==8,"custom archer shortcut, then add")
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_XBUTTON2
		b.pressed = true
		app._input(b)
		verify(app.arena.sim.context()=="town_center","imported side button binding")
		app.leave_arena({},0)
	app.binds.defaults()
	app.save_local()
	print("Controls: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
