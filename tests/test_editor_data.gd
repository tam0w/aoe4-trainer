extends SceneTree
## Validate the files a player gets from Export and how the runtime consumes them.
const Spec=preload("res://src/scenario_spec.gd")
const Sim=preload("res://src/practice.gd")
const Isolate=preload("res://src/isolate.gd")
const Vary=preload("res://src/scenario_variation.gd")
var failures:=0
var checks:=0

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",message)

func _init() -> void:
	var menu=preload("res://src/library.gd").new()
	var s=Sim.new()
	for id in menu.designs:
		var file: String="res://scenarios/%d.json"%id
		var raw:=FileAccess.get_file_as_string(file)
		var design=JSON.parse_string(raw)
		check(Spec.validate(design)=="" and design==menu.designs[id],file+" drives the library directly")
		check(raw.to_utf8_buffer().size()<=Spec.MAX_SIZE,file+" fits the import limit")
		s.setup(id,15,true,design)
		var deployed: Array=s.units.duplicate(true)
		var views: Dictionary=s.match_run.scenario.bookmarks.duplicate()
		s.setup(101,15,true,design)
		check(deployed==s.units and views==s.match_run.scenario.bookmarks,file+" custom deployment matches built-in")
		for i in design.goals.size():
			var solo:=Isolate.extract(design,i)
			check(not solo.is_empty(),file+" isolates objective "+str(i))
			for step in solo.goals[0].get("guide",[]):
				if step.until not in ["select","order"]: continue
				check(not solo.units[step.subject].enemy,"isolated cue still references the player")
	var miners: Dictionary=menu.designs[22]
	for invalid in [null,{},[{}],[{"text":"Hi","until":"nothing"}],[{"text":"[bogus]","until":"complete"}],
			[{"text":"x","until":"select","subject":2}],[{"text":"x","until":"order","subject":99}],
			[{"text":"x","until":"command","command":"oops"}],[{"text":"x","until":"complete"},{"text":"y","until":"select","subject":1}]]:
		var d: Dictionary=miners.duplicate(true)
		d.goals[0].guide=invalid
		check(Spec.validate(d)!="","reject invalid guide")
	var older:=miners.duplicate(true)
	older.goals[0].erase("guide")
	check(Spec.validate(older)=="","earlier exports still import")
	older.terrain="water"
	check(Spec.validate(older)!="","reject crews on open water")
	check(Isolate.extract(menu.designs[24],0).terrain=="water","water map retained")
	older.terrain="other"
	check(Spec.validate(older)!="","reject unsupported map")
	var d: Dictionary=menu.designs[21].duplicate(true)
	d.bookmarks.append({"slot":7,"x":150,"y":1400})
	check(Spec.validate(d)=="","independent camera slot")
	var alt:=Vary.apply(d,5,1)
	s.setup(110,5,true,alt)
	check(alt.goals[0].slot==2 and s.match_run.scenario.bookmarks["7"]==Vector2(150,1400),"fixed slots stay saved while threat switches")
	check(Isolate.extract(d,1).bookmarks==d.bookmarks,"isolation retains views")
	d.bookmarks.append(d.bookmarks[0])
	check(Spec.validate(d)!="","reject duplicate views")
	var changed:=Vary.apply(menu.designs[19],32,1)
	check("left" in changed.goals[0].guide[0].text,"guide direction follows flank")
	menu.free()
	print("Editor data: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
