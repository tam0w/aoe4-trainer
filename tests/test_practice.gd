extends SceneTree
## Headless scenario replays. Use the same action API as the desktop UI.
const Sim := preload("res://src/practice.gd")
var s := Sim.new()
var checks := 0
var failed := 0

func verify(ok:bool, label:String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAILED  ", label, " [",s.scenario,":",s.step,"] ",s.objective," / ",s.feedback)

func _init() -> void:
	for n in [0,1,12,713]:
		for drill in 8:
			s.setup(drill,n)
			run(drill)
			verify(s.finished and s.step==s.total and s.mistakes==0,"clean run")
			verify(s.result().size()==4 and s.slowest_title()!="","report")
	test_selection()
	test_orders()
	test_misses()
	print("Practice: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)

func run(drill: int) -> void:
	match drill:
		0:
			var views := {}
			for i in 2:
				s.camera = s.alert
				var slot := s.sites.find(s.camera)+1
				views[slot] = s.camera
				s.command("save_camera_location_%d" % slot)
			s.command("select_focus_capital")
			verify(s.camera==s.HOME,"capital")
			for i in 3:
				var slot := s.sites.find(s.mark)+1
				s.camera = views[slot]
				s.command("apply_camera_location_%d" % slot)
				if i==2: break
				s.select(s.units.filter(func(u):return u.kind=="monk" and s._is_visible(u.pos)).map(func(u):return u.id))
				s.order(s.mark)
				var before := s.step
				s.tick(3.2)
				verify(s.step==before+1,"monk arrival")
		1,5:
			for i in s.total: train()
		2:
			s.command("pick_all_cavalry")
			var riders := s.selected.duplicate()
			var hurt: int = riders.filter(func(i):return s.units[i].hp<1)[0]
			riders.erase(hurt)
			s.select([hurt])
			issue()
			s.select(riders)
			issue()
			issue(true)
			s.command("pick_all_cavalry")
			issue()
			issue()
			s.tick(5)
		3:
			s.command("pick_all_cavalry")
			s.command("hkgroup_set1")
			s.camera = s.alert
			s.command("pick_all_archers_on_screen")
			verify(s.selected.size()==6,"local archers")
			s.command("hkgroup_set2")
			s.command("toggle_formation_spread")
			issue(true)
			train()
			s.command("hkgroup_focus1")
			issue()
			issue(true)
			s.command("hkgroup_focus2")
			issue()
		4:
			s.command("pick_next_idle_worker")
			for i in s.total: place()
		6:
			s.command("pick_all_villagers")
			place()
			verify(s.age==2,"age II")
			train()
			s.command("pick_all_villagers")
			place()
			place()
			verify(s.age==3,"age III")
			train()
			train()
		7:
			s.command("pick_all_infantry")
			s.command("hkgroup_set1")
			s.command("pick_all_archers")
			s.command("hkgroup_add1")
			s.command("pick_all_infantry")
			s.command("hkgroup_remove1")
			var infantry := s.selected.duplicate()
			s.command("pick_all_cavalry")
			s.select(infantry,true)
			s.command("hkgroup_set2")
			s.command("hkgroup_select2")
			issue(true)
			s.command("pick_all_cavalry")
			s.command("hkgroup_add_exclusively3")
			verify(s.groups[2].size()==4 and s.groups[3].size()==3,"exclusive transfer")
			s.command("hkgroup_select1")
			issue()

func issue(attack := false) -> void:
	if attack: s.command("squad_order_attack_move")
	s.order(s.mark)
	s.tick(0.4)

func train() -> void:
	if s.finished: return
	var goal: Dictionary = s._goals[s.step]
	if goal.type!="produce":
		verify(false,"expected production")
		return
	var kind: String = s.TRAIN[goal.key]
	s.command(s.BUILDING_KEYS[kind])
	verify(s.context()==kind,"correct production context")
	s.command(goal.key,goal.count>1)
	s.tick(1.21)

func place() -> void:
	if s.finished: return
	var goal: Dictionary = s._goals[s.step]
	var kind: String = goal.key.trim_prefix("build_")
	if goal.key.begins_with("landmark"): s.command("ability_age_up")
	else: s.command("select_inline_menu_1" if kind in s.AGE_ONE else "select_inline_menu_2")
	s.command(goal.key)
	verify(s.pending==goal.key,"placement targeting")
	s.order(s.mark)
	s.tick(0.62)

func test_selection() -> void:
	s.setup(8,5)
	s.command("pick_all_military_on_screen")
	var home_units := s.selected.duplicate()
	verify(home_units.size()==7,"visible military selection")
	s.visible = func(p): return p.x>1630
	s.command("pick_all_cavalry_on_screen")
	verify(s.selected.size()==10,"external viewport filter")
	s.visible = Callable()
	s.command("select_all_special")
	verify(s.selected.size()==13,"on-screen units")
	s.command("select_all")
	verify(s.selected.size()>13,"global")
	s.select(home_units)
	s.command("hkgroup_set0")
	s.select([home_units[0]])
	s.command("hkgroup_add_exclusively2")
	verify(s.groups[0].size()==6 and s.groups[2].size()==1,"exclusive add")
	s.command("hkgroup_remove_all")
	verify(s.groups[2].is_empty(),"remove all")
	s.select(home_units)
	s.command("subselect_next")
	verify(s.active().size()==4,"subgroup size")
	s.order(s.HOME)
	verify(s.units[home_units.back()].mode=="idle","untouched rider")
	s.command("subselect_previous")
	verify(s.active().size()==7,"all subgroups")
	s.command("follow_selected")
	verify(s.follow,"follow")
	s.cycle_mode=0
	s.camera=s.NORTH
	s.command("pick_next_town")
	verify(s.camera==s.NORTH and not s.follow,"remote select")
	s.cycle_mode=2
	s.command("pick_next_town")
	verify(s.camera==s.HOME and s.follow,"cycle and follow")

func test_orders() -> void:
	s.setup(8,5)
	s.command("pick_all_cavalry_on_screen")
	s.order(s.HOME)
	s.order(s.NORTH,-1,true)
	verify(s.units[s.selected[0]].path.size()==1,"queued move")
	s.tick(4)
	verify(s.units[s.selected[0]].dest.distance_to(s.NORTH)<100,"waypoint")
	s.command("squad_order_stop")
	verify(s.units[s.selected[0]].dest==s.units[s.selected[0]].pos,"stop")
	s.command("squad_order_patrol")
	s.order(s.NORTH)
	verify(s.units[s.selected[0]].mode=="patrol","patrol")
	s.command("select_all_town_centers")
	s.command("train_villager",true)
	var building: Dictionary = s.units[s.selected[0]]
	verify(building.queue.size()==5,"batch")
	s.command("cancel_last_production_item")
	verify(building.queue.size()==4,"cancel last")
	var before := s.units.size()
	s.tick(4.1)
	verify(s.units.size()==before+1,"unit production")
	s.command("cancel_all_production_items")
	verify(building.queue.is_empty(),"clear queue")
	s.command("pick_next_idle_worker")
	s.command("select_inline_menu_1")
	s.cancel()
	verify(s.context()=="villager","back out of menu")

func test_misses() -> void:
	s.setup(0,1)
	s.command("save_camera_location_1")
	verify(s.step==0 and s.mistakes==1,"wrong camera")
	s.setup(1,1)
	s.command("train_villager")
	verify(s.mistakes==1 and s.step==0,"wrong context")
	s.setup(2,1)
	s.command("pick_all_cavalry")
	s.order(s.mark)
	verify(s.mistakes==1 and s.step==0,"wrong recipients")
	s.setup(3,1)
	s.command("pick_all_cavalry")
	s.command("hkgroup_set1")
	s.camera=s.alert
	s.command("pick_all_archers_on_screen")
	s.command("hkgroup_set2")
	s.command("toggle_formation_spread")
	s.command("pick_all_archers")
	issue(true)
	verify(s.step==3 and s.mistakes==1 and s.result()["Defenders misdirected"]=="3","offscreen defenders")
	s.setup(4,1)
	s.command("pick_all_villagers")
	s.command("select_inline_menu_1")
	s.command(s._goals[0].key)
	s.order(s.HOME)
	verify(s.step==0 and s.mistakes==1 and not s.pending.is_empty(),"missed plot")
	s.order(s.mark)
	verify(s.step==1,"recover placement")
	s.setup(7,1)
	s.command("pick_all_infantry")
	s.command("hkgroup_set1")
	s.command("pick_all_archers")
	s.command("hkgroup_set1")
	verify(s.step==1 and s.mistakes==1,"a replacement cannot stand in for adding units")
	s.command("pick_all_infantry")
	s.command("hkgroup_set1")
	s.command("pick_all_archers")
	s.command("hkgroup_add1")
	verify(s.step==2,"recover after overwriting the wrong group")
	s.command("hkgroup_set1")
	verify(s.step==2,"a replacement cannot stand in for a removal")
	s.command("pick_all_infantry")
	s.command("hkgroup_remove1")
	verify(s.step==3,"use the requested removal shortcut")
