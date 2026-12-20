extends SceneTree
## Use the actual exported placements and replay real input through the arena.
const Arena = preload("res://src/arena.gd")
const Keys = preload("res://src/bindings.gd")
const Spec = preload("res://src/scenario_spec.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	printerr("FAIL ",label)
	failures+=1

func _init() -> void:
	call_deferred("run")

func start(id: int, design: Dictionary, coached := true, trial := false):
	var a = Arena.new()
	var library = preload("res://src/library.gd").new()
	var settings: Dictionary=library.settings
	library.free()
	a.coached=coached
	root.add_child(a)
	a.size=Vector2(1440,900)
	a.setup(id,13,Keys.new(),settings,not design.is_empty(),design,trial)
	a.set_process(false)
	return a

func press(a,key: Key,ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode=key
	ev.physical_keycode=key
	ev.ctrl_pressed=ctrl
	ev.pressed=true
	a.handle(ev)
	ev.pressed=false
	a.handle(ev)

func run() -> void:
	var examples := Spec.examples()
	var d: Dictionary=examples[5]
	var a = start(22,d)
	var s = a.sim
	a._process(1.0)
	check(a.hints and a.used_hints and not a.playing and s.elapsed==0,"time to read the first tip")
	var squad: Array=s.match_run.scenario.squads[1]
	var guards: Array=s.match_run.scenario.squads[4]
	var guide: Array=d.goals[0].get("guide",[])
	check(guide.size()>=4 and guide[0].until=="select","the editor export includes the miner walkthrough")
	if guide.size()>=4:
		a.binds.entries.pick_all_idle_military=["Ctrl+J"]
		check("[Ctrl+J]" in a.resolved_hint(),"first prompt uses player's current key")
		check("pick_all_idle_military" in a.shortcuts(),"no-selection shortcuts can trigger the first action")
		press(a,KEY_J,true)
		check(s._same(s.active(),guards) and a.playing,"hotkey starts the scenario and selects only the guards")
		check(a.coach.progress[0]==1 and a.resolved_hint()==guide[1].text,"prompt advances after selection")
		a.send_order(Vector2(950,1550),-1,false)
		check(a.coach.progress[0]==2,"move command advances to box selection")
		s.tick(2.8)
		a.anchor=a.screen(Vector2(790,1910))
		a.pointer=a.screen(Vector2(1170,2190))
		a.select_end(false)
		check(s._same(s.active(),squad) and a.coach.progress[0]==3,"box-select just the miners")
		check("[G]" in a.resolved_hint() and "[F]" in a.resolved_hint(),"show both garrison shortcuts")
		press(a,KEY_F)
		check("Click" in a.resolved_hint() and not "[F]" in a.resolved_hint(),"pending target guidance")
		a.send_order(s.units[0].pos,0,false)
		check("Wait" in a.resolved_hint(),"avoid prompting duplicate commands")
		s.tick(4.1)
		check(s.match_run.done==1,"coached path meets the actual objective")
		a.restart()
		check(a.coach.progress.is_empty() and not a.playing,"fresh coaching after restart")
		a.ui_action("cmd:pick_all_idle_military",InputEventMouseButton.new())
		check(a.coach.progress[0]==1,"clicking a shortcut also advances guidance")
		a.restart()
		s.select(s.match_run.scenario.squads[1])
		a.coach.observe(s)
		check("[G]" in a.resolved_hint(),"skip optional guard movement when miners are already selected")
		a.run_command("escape")
		check(a.resolved_hint()==guide[2].text,"recover after losing the selection")
	check(a.shortcuts().all(func(key): return not key.contains("_camera_location_")),"no unrelated camera slots")
	a.free()
	a=start(18,examples[1])
	press(a,KEY_X,true)
	check("[A]" in a.resolved_hint(),"selecting infantry reveals the attack move key")
	a.ui_action("cmd:squad_order_attack_move",InputEventMouseButton.new())
	check("Left-click" in a.resolved_hint(),"clicking attack move advances the command prompt")
	press(a,KEY_ESCAPE)
	check("[A]" in a.resolved_hint(),"cancelled targeting restores the command tip")
	press(a,KEY_A)
	a.send_order(Vector2(1410,2100),-1,false)
	check(a.coach.progress.get(0)==3,"issuing the order reaches the final instruction")
	a.free()
	a=start(22,d,false,true)
	check(a.hints and not a.playing,"editor playtest previews coaching")
	a.free()
	var draft: Dictionary=examples[2]
	var original:=draft.duplicate(true)
	a=start(19,draft,false,true)
	a.ui_action("again",InputEventMouseButton.new())
	var preview: Dictionary=a.sim.match_run.scenario.design.duplicate(true)
	check(preview.units[0].x!=original.units[0].x,"New setup previews the other flank")
	check(a.attempts.is_empty() and draft==original,"preview preserves the draft and score")
	a.ui_action("repeat",InputEventMouseButton.new())
	check(a.sim.match_run.scenario.design==preview,"Retry keeps the editor variation")
	a.free()
	a=start(22,d,false)
	check(not a.hints and a.playing,"regular play keeps existing preference and clock")
	a.free()
	a=start(21,examples[4])
	check(a.shortcuts().has("apply_camera_location_1") and a.shortcuts().has("apply_camera_location_2"),"actual camera bookmarks remain available")
	a.free()
	a=start(1,{})
	check("[F4]" in a.resolved_hint(),"legacy drill prompts for producer first")
	a.run_command("select_all_town_centers")
	check("[Q]" in a.resolved_hint(),"legacy prompt reacts to selection")
	a.free()
	a=start(4,{})
	check("[Period]" in a.resolved_hint(),"legacy build starts with an idle worker")
	a.run_command("pick_next_idle_worker")
	var menu: String=a.coach.text(a.sim,a.binds)
	check("[select_inline_menu_" in menu,"builder prompts the correct age")
	a.run_command(a.coach.tokens.search(menu).get_string(1))
	check(a.sim._current_goal().key in a.coach.text(a.sim,a.binds),"age menu prompts the building")
	a.run_command(a.sim._current_goal().key)
	check("click" in a.resolved_hint(),"placement guidance")
	a.free()
	a=start(7,{})
	a.binds.entries.pick_all_infantry=[]
	check("unbound" in a.coach.resolve("[pick_all_infantry]",a.binds),"never invent a missing key")
	check(a.coach.resolve("[pick_all_infantry]",a.binds).contains("infantry"),"unbound actions use their readable name")
	a.free()
	var army := preload("res://src/army_catalog.gd").definitions()
	for id in army:
		var rule: String=army[id].goals[0].rule
		if rule!="heal": continue
		a=start(id,army[id])
		s=a.sim
		a.binds.entries.hkgroup_select1=["Ctrl+J"]
		a.binds.entries.general_toggle_stand_ground=["F9"]
		s.select(s.match_run.scenario.squads[army[id].goals[0].subject])
		var monk: int=s.units.find_custom(func(u): return u.kind=="monk")
		a.send_order(s.units[monk].pos+Vector2(80,0),-1,false)
		s.tick(0.1)
		check("[Ctrl+J]" in a.resolved_hint(),"prompt the matching guard group after withdrawal")
		a.run_command("hkgroup_select1")
		check("[F9]" in a.resolved_hint(),"hold position prompt uses the custom binding")
		a.run_command("general_toggle_stand_ground")
		check("[F9]" not in a.resolved_hint(),"do not toggle hold off")
		a.free()
	for id in range(39):
		if id==8: continue
		var design: Dictionary=Spec.catalog([id])[id]
		a=start(id,design)
		for i in a.sim.match_run.current():
			a.sim.match_run.choose(a.sim,i)
			var tip: String=a.resolved_hint()
			check(not tip.is_empty(),"guidance for %d/%d"%[id,i])
			check(not tip.contains("_"),"resolve tokens %d/%d · %s"%[id,i,tip])
		a.free()
	print("Coaching: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
