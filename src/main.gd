extends "res://src/library.gd"

const Bindings = preload("res://src/bindings.gd")
const DB := "user://practice.json"
const PROFILE_ERROR := "Choose a readable .rkp file up to 4 MiB."
var picker: FileDialog
var choosing_settings := false
var web_picker: JavaScriptObject
# JavaScriptBridge callbacks must stay alive until file selection and reading finish.
var web_selected: JavaScriptObject
var web_read: JavaScriptObject
var web_failed: JavaScriptObject
var editor: JavaScriptObject
var editor_callback: JavaScriptObject
var testing_set := false
var screen_bridge: JavaScriptObject
var screen_callback: JavaScriptObject
var arena
var practice_context := {}
var setup_bridge: JavaScriptObject
var setup_callback: JavaScriptObject
var setup_active := false
var setup_changes := {}
var previous_settings: Dictionary
var before_sandbox := 0
var key_cache: Dictionary = {}
# Results ignore Enter, N and Esc briefly so keys still held from the drill don't start a run.
var summary_ready := 0
const SCENARIO_KEYS := {
	0:["villager_seek_shelter","ability_town_bell","return_villagers_to_work","focus_event_cue","select_focus_capital","pick_next_monk","pick_all_military_on_screen","select_all_town_centers","train_villager","save_camera_location_1","apply_camera_location_1"],
	9:["hkgroup_add1","hkgroup_add2","hkgroup_select1","hkgroup_select2","pick_all_infantry","pick_all_archers","pick_all_cavalry"],
	10:["pick_all_siege","pick_all_infantry","pick_all_cavalry","hkgroup_set1","hkgroup_select1"],
	11:["pick_next_town","select_all_town_centers","train_villager","pick_all_workers_on_screen"],
	12:["pick_all_barracks","train_spearman","pick_all_archery_range","produce_archer","pick_all_stables","produce_horseman","cancel_last_production_item"],
	13:["pick_next_idle_worker","select_inline_menu_1","build_house","pick_all_barracks","train_spearman","pick_all_archery_range","produce_archer","pick_all_stables","produce_horseman"],
	14:["villager_seek_shelter","ability_town_bell","return_villagers_to_work","pick_all_idle_villagers","pick_next_idle_worker","select_inline_menu_1","build_mining_camp","build_lumber_camp","build_mill"],
	15:["pick_next_scout","pick_next_idle_scout","follow_selected","save_camera_location_1","apply_camera_location_1","pick_all_cavalry","pick_all_infantry","pick_all_archers"],
	16:["pick_all_infantry","pick_all_cavalry","pick_all_archers","hkgroup_set1","hkgroup_set2","hkgroup_select1","hkgroup_select2"]
}


func _ready() -> void:
	get_window().title = "aoe4-trainer"
	get_window().min_size = Vector2i(900,560)
	previous_settings = settings.duplicate()
	binds = Bindings.new()
	if FileAccess.file_exists(DB):
		var data = JSON.parse_string(FileAccess.get_file_as_string(DB))
		if data is Dictionary:
			for key in settings:
				# Old saves recorded edge=false even when the setting was never touched.
				if key=="edge" and not data.has("edge_default_v2"): continue
				var val = data.get("settings",{}).get(key)
				if key=="edge_width" and val==12 and not data.settings.has("ui_scale"): continue
				if key=="edge_width" and val==24 and not data.has("wide_edge_v1"): continue
				# Only saves from the 64-unit default era should inherit the new width.
				if key=="edge_width" and val==64 and data.has("wide_edge_v1") and not data.has("wide_edge_v2"): continue
				if val is bool or val is float or val is int:
					settings[key] = bool(val) if settings[key] is bool else int(val)
			if not data.get("settings",{}).has("key_pan_speed"): settings.key_pan_speed = settings.pan_speed
			history = data.get("runs",[])
			for run in history:
				if run.has("design") and Spec.validate(run.design): run.erase("design")
				if run.has("baseline"):
					var b: Dictionary = run.baseline
					if Spec.validate(b.get("source")) or int(b.index)<0 or int(b.index)>=b.source.goals.size():
						run.erase("baseline")
			next_id=maxi(100,int(data.get("next_scenario",100)))
			for key in data.get("scenarios",{}):
				var candidate = data.scenarios[key]
				if int(key)<100 or Spec.validate(candidate): continue
				install_scenario(int(key),candidate)
			var saved: Variant = data.get("keys",{})
			if saved is Dictionary:
				# In earlier practice defaults the ram occupied Q. Never change a
				# player's imported or edited siege grid during this upgrade.
				if not saved.has("produce_springald") and saved.get("produce_ram")==["Q"] and data.get("notes",[]).is_empty():
					if saved.keys().all(func(key): return saved[key]==binds.entries.get(key) or key=="produce_ram"):
						saved.produce_ram=binds.entries.produce_ram
					else: saved.produce_springald=[]
				for key in binds.entries:
					# New commands in older imported profiles need a fresh import.
					if not saved.has(key) and data.get("notes",[]).size()>0:
						binds.entries[key] = []
						continue
					var list: Variant = saved.get(key)
					if list is Array and list.all(func(value): return value is String):
						binds.entries[key] = list
			binds.profile_name = data.get("name",binds.profile_name)
			binds.layout = data.get("layout",binds.layout)
			binds.notes = data.get("notes",[])
			update_key_status()
	apply_interface_scale()
	if OS.has_feature("web"):
		# Browser fullscreen requires a fresh user gesture on every page load.
		settings.fullscreen = false
		editor = JavaScriptBridge.get_interface("ScenarioEditor")
		editor_callback = JavaScriptBridge.create_callback(editor_action)
		screen_bridge = JavaScriptBridge.get_interface("PracticeScreen")
		if screen_bridge:
			screen_callback = JavaScriptBridge.create_callback(_screen_changed)
			screen_bridge.watch(screen_callback)
	elif settings.fullscreen: set_screen()
	if OS.has_feature("web"):
		setup_bridge = JavaScriptBridge.get_interface("PracticeSetup")
		if setup_bridge:
			setup_active = true
			setup_callback = JavaScriptBridge.create_callback(_finish_setup)
			setup_bridge.attach(setup_callback,settings.edge,settings.exclusive,FileAccess.file_exists(DB))
		var document := JavaScriptBridge.get_interface("document")
		web_picker = document.createElement("input")
		web_picker.id = "game-profile"
		web_picker.type = "file"
		web_picker.accept = ".rkp"
		web_picker.hidden = true
		web_selected = JavaScriptBridge.create_callback(_web_selected)
		web_read = JavaScriptBridge.create_callback(_web_read)
		web_failed = JavaScriptBridge.create_callback(func(_args): inform(file_error()))
		web_picker.onchange = web_selected
		document.body.appendChild(web_picker)
	else:
		picker = FileDialog.new()
		picker.access = FileDialog.ACCESS_FILESYSTEM
		picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		picker.filters = PackedStringArray(["*.rkp,*.RKP ; AoE IV profile"])
		picker.title = "Import a keybinding profile"
		picker.use_native_dialog = true
		add_child(picker)
		picker.file_selected.connect(read_profile)
	get_window().files_dropped.connect(func(files):
		if not setup_active and arena == null and files.size()>0: read_profile(files[0]))
	get_window().mouse_exited.connect(func(): list_drag = -1.0)
	get_window().focus_exited.connect(func():
		list_drag = -1.0
		pending_mod = ""
		if arena: arena.lost_focus())
	set_process(false)
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		inform("Browser storage unavailable. Your profile and history will only last this session.")

func update_key_status() -> void:
	custom_keys = not binds.notes.is_empty() or binds.entries != Bindings.new().entries
	if binds.notes.is_empty():
		binds.profile_name = "Custom hotkeys" if custom_keys else "Default hotkeys"

func _finish_setup(args: Array) -> void:
	if not setup_active: return
	# Validate both selections before touching an existing profile.
	var incoming = null
	if args[0]!=null:
		var data := JavaScriptBridge.js_buffer_to_packed_byte_array(args[0])
		incoming = Bindings.new()
		var error: String = incoming.import_text(data.get_string_from_utf8())
		if error:
			setup_bridge.reject("Couldn’t read this profile. Choose a different .rkp file or keep your current hotkeys.")
			return
	if args[5]!=null:
		var config := JavaScriptBridge.js_buffer_to_packed_byte_array(args[5])
		var result := preload("res://src/game_settings.gd").review(config.get_string_from_utf8(),{})
		if result.has("error"):
			setup_bridge.reject(result.error+" Choose another file or keep your current settings.")
			return
		var changes: Dictionary = result.changes
		for id in changes.keys():
			if changes[id]==settings[id]: changes.erase(id)
		if not changes.is_empty() and (not args[6] or changes!=setup_changes):
			setup_changes = changes
			var summary := PackedStringArray()
			for section in OPTIONS:
				for row in section.slice(1):
					if not changes.has(row[0]): continue
					var val = changes[row[0]]
					var label := ("On" if val else "Off") if val is bool else str(val)+str(row[5])
					summary.append(row[1]+"  "+label)
			setup_bridge.review("  ·  ".join(summary))
			return
		settings.merge(changes,true)
	setup_changes = {}
	if incoming:
		binds = incoming
		update_key_status()
	settings.edge = args[1]
	settings.exclusive = args[2]
	if args[3]:
		live = args[3]=="live"
		for i in SECTIONS.size():
			if int(args[4]) in section_items(i):
				current = int(args[4])
				reveal_current()
				do_action.call_deferred("start")
				break
	save_local()
	setup_active = false
	setup_bridge.complete()
	if editor and not args[3]:
		var shared: String = editor.shared()
		if shared: read_shared.call_deferred(shared)
	queue_redraw()

func apply_interface_scale() -> void:
	settings.ui_scale = clampi(settings.ui_scale,80,100)
	text_percent = settings.ui_scale
	fit_menu_rows()
	if arena: arena.text_percent = text_percent
	queue_redraw()

func save_local() -> void:
	var tmp := DB+".tmp"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:
		inform("Could not save changes.")
		return
	f.store_string(JSON.stringify({"next_scenario":next_id,"scenarios":saved,"wide_edge_v1":true,"wide_edge_v2":true,"edge_default_v2":true,"settings":settings,"runs":history,"keys":binds.entries,"name":binds.profile_name,"layout":binds.layout,"notes":binds.notes}))
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(DB))!=OK:
		inform("Could not save changes.")

func file_error() -> String:
	return "Choose an AoE IV configuration .lua file up to 4 MiB." if choosing_settings else PROFILE_ERROR

func choose_file(config: bool) -> void:
	choosing_settings = config
	if web_picker:
		web_picker.accept = ".lua" if config else ".rkp"
		web_picker.click()
	else:
		picker.filters = PackedStringArray(["*.lua,*.LUA ; AoE IV settings" if config else "*.rkp,*.RKP ; AoE IV profile"])
		picker.title = "Import AoE IV settings" if config else "Import hotkeys"
		picker.popup_centered_ratio(0.8)

func review_settings(text: String) -> void:
	settings_preview = preload("res://src/game_settings.gd").review(text,settings)
	if settings_preview.has("error"):
		inform(settings_preview.error)
		return
	page = 3
	modal = "settings_import"
	queue_redraw()

func _web_selected(_args: Array) -> void:
	var file: JavaScriptObject = web_picker.files.item(0)
	web_picker.value = "" # Let users re-import an edited file with the same name.
	if file == null or arena: return
	if file.size > Bindings.MAX_BYTES or file.name.get_extension().to_lower() != ("lua" if choosing_settings else "rkp"):
		inform(file_error())
		return
	file.arrayBuffer().then(web_read, web_failed)

func _web_read(args: Array) -> void:
	if arena: return
	var data := JavaScriptBridge.js_buffer_to_packed_byte_array(args[0])
	if choosing_settings: review_settings(data.get_string_from_utf8())
	else: import_profile(data.get_string_from_utf8())

func read_profile(path: String) -> void:
	var f := FileAccess.open(path,FileAccess.READ)
	var ext := path.get_extension().to_lower()
	choosing_settings = ext=="lua"
	if not f or f.get_length()>Bindings.MAX_BYTES or ext not in ["rkp","lua"]:
		inform(file_error())
		return
	if choosing_settings: review_settings(f.get_as_text())
	else: import_profile(f.get_as_text())

func import_profile(text: String) -> void:
	var error: String = binds.import_text(text)
	if not error.is_empty():
		inform("Couldn’t read this profile. Choose another AoE IV .rkp file.")
		return
	page = 2
	key_page = 0
	key_filter = 0
	query = ""
	searching = false
	pending_mod = ""
	exact_key = ""
	update_key_status()
	save_local()
	modal = ""
	if binds.notes.size()>1: inform("Some keys couldn’t be imported. Check Unassigned.")
	queue_redraw()

func inform(text: String) -> void:
	notice = text
	notice_t = 3.2
	set_process(true)
	queue_redraw()

func _process(dt: float) -> void:
	notice_t -= dt
	if notice_t<=0:
		set_process(false)
		queue_redraw()

func _draw() -> void:
	targets.clear()
	if arena: return
	header()
	match page:
		0: practice_page()
		1: history_page()
		2: controls_page()
		3: settings_page()
		4: summary()
	if modal not in ["","edit","lookup"]: overlay()
	if notice_t>0:
		var r := Rect2(size/2-Vector2(400,35),Vector2(800,70))
		box(r,BG,GOLD)
		center(r,notice,17,GOLD)

func _screen_changed(args: Array) -> void:
	var previous := screen_state
	screen_state = args[0]
	settings.fullscreen = args[1]
	var message := ""
	match screen_state:
		"failed": message = "Fullscreen unavailable. Open the trainer in its own browser tab."
		"unsupported", "denied": message = "Your browser may use Ctrl+number to switch tabs."
	if arena:
		arena.screen_state = screen_state
		if previous == "locked" and screen_state != "locked":
			arena.lost_focus()
		if message: arena.status(message)
	elif message: inform(message)
	queue_redraw()

func toggle_screen() -> void:
	settings.fullscreen = not settings.fullscreen
	set_screen()

func set_screen() -> void:
	if OS.has_feature("web"):
		if screen_bridge:
			screen_bridge.setFullscreen(settings.fullscreen)
		else:
			settings.fullscreen = false
			inform("Couldn’t enter fullscreen. Reload the page to try again.")
		return
	get_window().mode = Window.MODE_FULLSCREEN if settings.fullscreen else Window.MODE_WINDOWED

func start_run(seed_value: int, override: Variant=null, context := {}, coached := false) -> void:
	reviewed_attempt=-1
	practice_context=context
	if preview:
		preview.queue_free()
		preview = null
	list_drag = -1.0
	modal = ""
	notice_t = 0
	mouse_default_cursor_shape = CURSOR_ARROW
	arena = load("res://src/arena.gd").new()
	add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var design: Dictionary = chosen_design(current) if override==null else override
	arena.coached = coached or testing_set
	arena.setup(current if not editor_test else 17,seed_value,binds,settings,live or editor_test,design,editor_test and not testing_set)
	if context.get("retest",false):
		arena.assessment=true
		arena.hints=false
		arena.used_hints=false
	arena.exited.connect(leave_arena)
	arena.screen_state = screen_state
	arena.screen_requested.connect(toggle_screen)
	arena.minimap_size_changed.connect(func(index: int):
		settings.minimap_size = index
		save_local())
	queue_redraw()

func leave_arena(report: Dictionary, dest: int) -> void:
	if not arena: return
	arena.queue_free()
	arena = null
	if editor_test:
		editor_test=false
		testing_set=false
		editor_open=true
		editor.resume()
		if report:
			if report.attempts.size()>1:
				editor.say("%d of %d attempts clean."%[report.clean,report.attempts.size()])
				return
			var r: Dictionary = report.attempts[0]
			editor.say("Test passed in %.2f s."%r.elapsed if not r.missed else "Test failed · "+r.reason)
		return
	if not report.is_empty():
		if not practice_context.is_empty(): report.baseline=practice_context
		report.date = Time.get_datetime_string_from_system(false,true).left(16)
		report.profile = binds.profile_name
		history.push_front(report)
		details = report
		summary_ready = Time.get_ticks_msec()+700
		history_offset = 0
		save_local()
	pointer = get_local_mouse_position()
	page = dest
	if current==8: current = before_sandbox
	if page==0:
		if current>=17 and not designs.has(current): current=0
		reveal_current()
	queue_redraw()

func captured_key(value: String) -> void:
	if modal=="lookup":
		exact_key = value
		key_filter = 0
		do_action("close")
	else:
		rebind(value)

func rebind(value: String) -> void:
	var list: Array = binds.entries[editing]
	if slot<list.size(): list.remove_at(slot)
	if value:
		if exact_key: exact_key = value
		if double_edit: value = "2× "+value
		list.erase(value)
		list.insert(mini(slot,list.size()),value)
	modal = ""
	pending_mod = ""
	update_key_status()
	save_local()
	queue_redraw()

## Commands named in a drill's hints, in the order the drill asks for them.
## Cached because building every variant is too slow to repeat on each redraw.
func collect_drill_keys(id: int, scenario: bool) -> Array:
	var cache_key := "%d:%s" % [id,scenario]
	if key_cache.has(cache_key): return key_cache[cache_key]
	if scenario and designs.has(id):
		var commands := []
		var pattern := RegEx.create_from_string(r"\[([a-z0-9_]+)\]")
		for g in alternate_setups.get(id,designs[id]).goals:
			var text: String = g.hint
			for row in g.get("guide",[]):
				text+=" "+row.text
				if row.until=="command": text+=" ["+row.command+"]"
			for token in pattern.search_all(text):
				var key: String=token.get_string(1)
				if key in binds.entries and key not in commands: commands.append(key)
			var action: String = {"embark":"general_garrison","land":"ability_unload","home":"select_focus_capital","camera":"apply_camera_location_","assign":"hkgroup_set","recall":"hkgroup_select","add":"hkgroup_add","attack":"squad_order_attack_move","shelter":"villager_seek_shelter"}.get(g.rule,"")
			if g.rule in Spec.GROUPED: action+=str(g.slot)
			if g.rule in ["queue","produce","priority","block"]:
				action=g.key
				var practice = preload("res://src/practice.gd")
				var producer: String=practice.BUILDING_KEYS[practice.TRAIN[g.key]]
				if producer not in commands: commands.append(producer)
			if g.rule in ["build","relocate"]: action="build_"+g.key
			if action in binds.entries and action not in commands: commands.append(action)
		for key in SCENARIO_KEYS.get(id,[]):
			if key not in commands: commands.append(key)
		key_cache[cache_key]=commands
		return commands
	var plan = preload("res://src/practice.gd").new()
	var found: Array = SCENARIO_KEYS.get(id,[]).duplicate() if scenario else []
	var pattern := RegEx.create_from_string(r"\[([a-z0-9_]+)\]")
	for number in range(6 if id<8 else 0):
		plan.setup(id,number)
		for task in plan._goals:
			for match_key in pattern.search_all(task.help):
				var cmd := match_key.get_string(1)
				if cmd not in found: found.append(cmd)
	if id in [4,6]: found.push_front("pick_next_idle_worker")
	if scenario:
		for cmd in ["focus_event_cue","select_focus_capital","select_all_town_centers","train_villager",
				"pick_all_cavalry_on_screen","pick_all_archers_on_screen","pick_all_infantry_on_screen","squad_order_attack_move"]:
			if cmd not in found: found.append(cmd)
		for number in 6:
			plan.setup(id,number,true)
			for t in plan.match_run.tasks:
				for key in pattern.search_all(t.hint):
					var cmd := key.get_string(1)
					if cmd in binds.entries and cmd not in found: found.append(cmd)
	# SCENARIO_KEYS can repeat a hint key; keep the first mention only.
	var unique: Array = []
	for cmd in found:
		if cmd not in unique: unique.append(cmd)
	key_cache[cache_key] = unique
	return unique

func do_action(action: String) -> void:
	var bits := action.split(":")
	var arg := bits[1] if bits.size()>1 else ""
	searching = action=="search"
	if modal=="lookup":
		pending_mod = ""
		if action!="lookup": modal = ""
	match bits[0]:
		"page":
			if key_filter==7:
				key_filter = 0
				exact_key = ""
			page = int(arg)
			if current>=17 and not designs.has(current): current=0
			if page==0: reveal_current()
		"drill_keys":
			drill_keys = collect_drill_keys(current,live).duplicate()
			page = 2
			key_filter = 7
			key_page = 0
			query = ""
			exact_key = ""
		"screen": toggle_screen()
		"credits": modal = "credits"
		"licenses":
			var filename := "aoe4-trainer-notices.txt"
			var document := ""
			for item in ["res://NOTICE.txt","res://assets/icons/LICENSE.txt","res://assets/fonts/manrope-OFL.txt","res://assets/fonts/sourceserif4-OFL.txt"]:
				document += FileAccess.get_file_as_string(item)+"\n\n"
			if OS.has_feature("web"):
				JavaScriptBridge.download_buffer(document.to_utf8_buffer(),filename,"text/plain")
			else:
				var path := "user://"+filename
				var file := FileAccess.open(path,FileAccess.WRITE)
				if file == null:
					inform("Could not save notices.")
					return
				file.store_string(document)
				file.close()
				OS.shell_open(ProjectSettings.globalize_path(path))
		"mode":
			live = arg=="scenario"
			if not live and current>8:
				var choices:=section_items(section_index())
				current=choices[0] if choices else 0
			reveal_current()
		"section":
			if int(arg)!=section_index() and not section_items(int(arg)).is_empty(): current = section_items(int(arg))[0]
			reveal_current()
		"fold_section":
			var section := int(arg)
			var closed: Dictionary = folded_sections[int(live)]
			if closed.has(section): closed.erase(section)
			else: closed[section] = true
			scroll_list(0)
		"list_track":
			var thumb := scroll_thumb()
			if pointer.y<thumb.position.y: scroll_list(1-visible_rows())
			elif pointer.y>thumb.end.y: scroll_list(visible_rows()-1)
			else: list_drag = pointer.y-thumb.position.y
		"choose":
			current = int(arg)
			reveal_current()
		"shuffle":
			ensure_preview()
			var next_seed: int=randi() & 0x7fffffff
			# Always derive from the authored setup. Repeated rolls must not
			# accumulate changes in wave sizes, timings or placement.
			if alternate_setups.has(current): alternate_setups.erase(current)
			elif live and designs.has(current):
				alternate_setups[current]=preload("res://src/scenario_variation.gd").apply(designs[current],next_seed,0,true)
			key_cache.clear()
			preview.prepare(current,live,next_seed,chosen_design(current))
		"isolate":
			if details.has("design"):
				var chosen := Training.practice_attempt(details,reviewed_attempt)
				var solo: Dictionary = preload("res://src/isolate.gd").extract(chosen.design,int(arg))
				if solo.is_empty() or Spec.validate(solo): inform("This objective needs the full setup.")
				else: start_run(int(chosen.variant),solo,Training.baseline(chosen,int(arg)))
		"retest":
			if details.has("baseline"):
				var context: Dictionary=details.baseline.duplicate(true)
				var seed_value: int=(int(context.seed)+1597334677)&0x7fffffff
				var alt: Dictionary=preload("res://src/scenario_variation.gd").apply(context.source,seed_value,0,true).duplicate(true)
				alt.repeats=1
				context.retest=true
				start_run(seed_value,alt,context)
		"reps","vary":
			var d:=chosen_design(current)
			play_options[current]={"repeats":int(arg) if action!="vary" else d.repeats,"vary":not d.vary if action=="vary" else d.vary}
		"edit_scenario": open_editor(chosen_design(current),current)
		"create_scenario":
			var blank:=Spec.create("New scenario","",[],[])
			blank.lethal=true
			blank.windup=true
			open_editor(blank,-1)
		"coach":
			if page==0 and live and designs.has(current):
				ensure_preview()
				start_run(preview.variant,null,{},true)
		"start":
			if page==0:
				ensure_preview()
				start_run(preview.variant)
			else: start_run(randi() & 0x7fffffff,details.get("design",{}),details.get("baseline",{}))
		"sandbox":
			before_sandbox = current
			current = 8
			start_run(0)
		"retry": start_run(int(details.variant),details.get("design",{}),details.get("baseline",{}))
		"attempt": reviewed_attempt=int(arg)
		"review":
			reviewed_attempt=-1
			details = history[int(arg)]
			current = int(details.drill)
			live = details.get("live",false)
			page = 4
		"history": history_offset = clampi(history_offset+int(arg),0,maxi(0,history.size()-1)/history_rows*history_rows)
		"import": choose_file(false)
		"import_settings": choose_file(true)
		"setup":
			if setup_bridge:
				setup_active = true
				setup_bridge.reopen(setup_callback,settings.edge,settings.exclusive)
		"apply_settings":
			if modal!="settings_import": return
			settings.merge(settings_preview.changes,true)
			settings_preview.clear()
			modal = ""
			save_local()
		"reset_keys": modal = action
		"search": exact_key = ""
		"lookup":
			modal = "" if modal=="lookup" else "lookup"
			query = ""
			exact_key = ""
			key_page = 0
		"close":
			settings_preview.clear()
			pending_mod = ""
			modal = ""
		"confirm":
			if modal!="reset_keys": return
			binds.defaults()
			custom_keys = false
			modal = ""
			exact_key = ""
			save_local()
		"keys": key_page = maxi(0,key_page+int(arg))
		"filter","clear":
			exact_key = ""
			query = ""
			modal = ""
			key_page = 0
			if arg:
				key_filter = int(arg)
		"edit":
			pending_mod = ""
			editing = arg
			slot = int(bits[2])
			double_edit = binds.entries[editing].size()>slot and binds.entries[editing][slot].begins_with("2× ")
			modal = "edit"
		"unbind": rebind("")
		"double": double_edit = not double_edit
		"reset_settings","adjust","toggle","set_option":
			if action=="reset_settings": settings = previous_settings.duplicate()
			elif bits[0]=="set_option":
				var choice := int(bits[2])
				settings[arg] = bool(choice) if settings[arg] is bool else choice
			elif bits[0]=="adjust": settings[arg] = clampi(settings[arg]+int(bits[2]),int(bits[3]),int(bits[4]))
			elif arg in ["cycle","health_bars","minimap_size"]: settings[arg] = (settings[arg]+1)%3
			elif arg=="production_cycle": settings[arg] = 1-settings[arg]
			else: settings[arg] = not settings[arg]
			if arg=="ui_scale" or action=="reset_settings": apply_interface_scale()
			if arg=="fullscreen" or action=="reset_settings": set_screen()
			save_local()
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if setup_active or editor_open: return
	if arena:
		arena.handle(ev)
		return
	if picker and picker.visible: return
	if ev is InputEventMouse:
		pointer = ev.position
	if page==0 and modal=="":
		if ev is InputEventMouseMotion and list_drag>=0:
			var dy := pointer.y-list_rect().position.y-list_drag
			scroll_list(roundi(dy*visible_rows()/scroll_thumb().size.y)-list_offset)
			return
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
			list_drag = -1.0
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and list_rect().has_point(pointer):
			scroll_list(-2 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 2)
			return
		if ev is InputEventPanGesture and list_rect().has_point(ev.position) and ev.delta.y!=0:
			scroll_list(int(signf(ev.delta.y)))
			return
	if ev is InputEventMouseMotion:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if action_at(pointer) else CURSOR_ARROW
		queue_redraw()
		return
	if not (ev is InputEventKey or ev is InputEventMouseButton) or ev.is_echo(): return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		var target := action_at(ev.position)
		if modal=="edit" and not target:
			do_action("close")
			return
		if target!="record" and (target or modal!="lookup"):
			do_action(target)
			return
	if modal in ["lookup","edit"]:
		if modal=="lookup" and ev is InputEventKey and ev.keycode==KEY_ESCAPE:
			do_action("close")
			return
		var modifier := false
		if ev is InputEventKey:
			var code: Key = ev.keycode if ev.keycode != KEY_NONE else ev.physical_keycode
			modifier = code in [KEY_CTRL,KEY_SHIFT,KEY_ALT,KEY_META]
		# Defer the entire modifier prefix until a regular key arrives or
		# the first modifier is released, so Ctrl+Shift+C stays one chord.
		if ev.pressed:
			var key: String = binds.combo(ev,settings.physical)
			if modifier:
				pending_mod = key
				queue_redraw()
			elif key: captured_key(key)
		elif modifier and pending_mod:
			captured_key(pending_mod)
		return
	if not ev.pressed: return
	if modal:
		if ev is InputEventKey and ev.keycode==KEY_ESCAPE: do_action("close")
		elif ev is InputEventKey and ev.keycode in [KEY_ENTER,KEY_KP_ENTER] and modal=="reset_keys": do_action("confirm")
		return
	if ev is InputEventMouseButton and ev.button_index in [4,5] and page in [1,2]:
		var up: bool = ev.button_index==4
		if page==1: history_offset = clampi(history_offset+(-history_rows if up else history_rows),0,maxi(0,history.size()-1)/history_rows*history_rows)
		else: key_page = clampi(key_page+(-key_rows if up else key_rows),0,maxi(0,filtered().size()-1)/key_rows*key_rows)
	elif page==2:
		if not searching and ev is InputEventKey and ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			do_action("keys:"+str(-key_rows if ev.keycode==KEY_PAGEUP else key_rows))
		if searching and ev is InputEventKey:
			if ev.keycode==KEY_BACKSPACE: query = query.left(-1)
			elif ev.keycode in [KEY_ENTER,KEY_ESCAPE]: searching = false
			elif ev.unicode>=32 and query.length()<34: query+=String.chr(ev.unicode)
			key_page = 0
	elif ev is InputEventKey:
		var code: Key = ev.keycode
		if page==4 and Time.get_ticks_msec()<summary_ready: return
		if code==KEY_ESCAPE:
			if current>=17 and not designs.has(current): current=0
			page = 0
			reveal_current()
		elif page==0 and code in [KEY_ENTER,KEY_KP_ENTER]:
			do_action("start")
			return
		elif page==0 and code==KEY_TAB: do_action("mode:guided" if live else "mode:scenario")
		elif page==0 and code in [KEY_PAGEUP,KEY_PAGEDOWN]:
			scroll_list(1-visible_rows() if code==KEY_PAGEUP else visible_rows()-1)
		elif page==0 and code in [KEY_UP,KEY_DOWN,KEY_HOME,KEY_END]:
			var items := []
			for i in [5,4,0,1,2,3]: items.append_array(section_items(i))
			if code==KEY_HOME: current = items.front()
			elif code==KEY_END: current = items.back()
			else: current = items[posmod(items.find(current)+(1 if code==KEY_DOWN else -1),items.size())]
			reveal_current()
		elif page==4 and code in [KEY_ENTER,KEY_KP_ENTER]:
			do_action("retry")
			return
		elif page==4 and code==KEY_N:
			do_action("start")
			return
		elif page==1 and code in [KEY_PAGEUP,KEY_PAGEDOWN]:
			do_action("history:"+str(history_rows if code==KEY_PAGEDOWN else -history_rows))
			return
	queue_redraw()

func install_scenario(id: int,d:Dictionary) -> void:
	designs[id]=d
	saved[str(id)]=d
	if not SECTIONS[5].has(id): SECTIONS[5].push_front(id)
	next_id=maxi(next_id,id+1)
	play_options.erase(id)
	alternate_setups.erase(id)
	key_cache.clear()

func open_editor(d: Dictionary,id: int) -> void:
	if not editor: return
	editor_open=true
	draft=d
	edit_index=id
	mouse_default_cursor_shape=CURSOR_ARROW
	editor.open(JSON.stringify(editor_config(d,id>=100,binds)),editor_callback)

static func editor_config(d: Dictionary,editable: bool,profile=null) -> Dictionary:
	if profile==null: profile=Bindings.new()
	var actions := {}
	for key in profile.labels:
		actions[key]=[profile.label(key),profile.display(key)]
	return {"actions":actions,"design":d,"editable":editable,"unit":Spec.unit("knight",900,2100),
		"goal":Spec.goal("hold",Spec.RULES.hold),"rules":Spec.RULES,"areas":Spec.AREAS,"grouped":Spec.GROUPED,
		"stats":preload("res://src/combat_stats.gd").DATA,"targeted":Spec.TARGETED,"people":Spec.PEOPLE,"buildings":Spec.BUILDINGS,"army":Spec.RAIDERS,
		"landArmy":Spec.LAND_ARMY,"military":Spec.ARMY,"counters":preload("res://src/economy_rules.gd").RESPONSES.keys(),
		"siege":Spec.SIEGE,"ships":Spec.SHIPS,"producers":preload("res://src/practice.gd").TRAIN,"products":Spec.PRODUCTS}

func read_shared(raw: String) -> void:
	var d = JSON.parse_string(raw) if raw.to_utf8_buffer().size()<=Spec.MAX_SIZE else null
	var error:=Spec.validate(d)
	if error: inform(error)
	else: open_editor(d,-1)

func editor_action(args: Array) -> void:
	if not editor_open: return
	var action: String=args[0]
	var raw: String=args[1]
	if action not in ["close","delete"]:
		if raw.to_utf8_buffer().size()>Spec.MAX_SIZE:
			editor.say("Scenario exceeds 24 KB.")
			return
		var d = JSON.parse_string(raw)
		var error:=Spec.validate(d)
		if error:
			editor.say(error)
			return
		if action.begins_with("isolate:"):
			var solo: Dictionary = preload("res://src/isolate.gd").extract(d,int(action.get_slice(":",1)))
			if solo.is_empty() or Spec.validate(solo): editor.say("This objective needs the full setup.")
			else: editor.isolate(JSON.stringify(solo))
			return
		if action=="export":
			editor.download(JSON.stringify(d))
			return
		if action=="share":
			editor.share(JSON.stringify(d))
			return
		if action=="import":
			open_editor(d,-1)
			return
		draft=d
	if action in ["test","test_set"]: editor.suspend()
	else: editor.close()
	editor_open=false
	match action:
		"test","test_set":
			testing_set=action=="test_set"
			editor_test=true
			start_run(randi() & 0x7fffffff,draft)
			return
		"save","copy":
			current=edit_index if action=="save" and edit_index>=100 else next_id
			install_scenario(current,draft)
			live=true
			save_local()
		"delete":
			if edit_index>=100:
				saved.erase(str(edit_index))
				designs.erase(edit_index)
				SECTIONS[5].erase(edit_index)
				play_options.erase(edit_index)
				alternate_setups.erase(edit_index)
				current=0
				save_local()
	draft={}
	edit_index=-1
	invalidate_preview()
	reveal_current()
