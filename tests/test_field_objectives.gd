extends SceneTree
## Adversarial fixtures are intentionally separate from playable scenarios.
const Spec = preload("res://src/scenario_spec.gd")
const Sim = preload("res://src/practice.gd")
var checks:=0
var failures:=0
var s:=Sim.new()

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label)

func _init() -> void:
	landing()
	focus()
	reactions()
	print("Field objectives: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func landing() -> void:
	var board:=Spec.goal("embark","Board")
	var land:=Spec.goal("land","Land")
	land.x=1160
	land.y=2100
	land.radius=120
	land.after=0
	var again:=land.duplicate()
	again.after=1
	var d:=Spec.create("Fixture","",[Spec.unit("knight",820,2100,2,1),Spec.unit("transport_ship",1025,2100,1,2)],[board,land,again])
	d.terrain="mixed"
	d.water=[{"x":1000,"y":0,"w":100,"h":4200}]
	d.lethal=true
	check(Spec.validate(d)=="","valid narrow river")
	s.setup(8,42,true,d)
	var ship: Dictionary=s.units[2]
	s.command("hkgroup_select1")
	s.order(Vector2(1150,2100))
	s.tick(2)
	check(s.match_run.done==0 and s.units[0].pos.x<1000,"a move marker across water cannot score")
	s.order(ship.pos,ship.id)
	s.tick(2)
	check(s.match_run.done==1 and ship.passengers.size()==2,"both passengers really aboard")
	s.command("hkgroup_select2")
	s.command("ability_unload")
	s.order(Vector2(950,2100))
	s.tick(1)
	check(s.match_run.done==1 and s.match_run.scenario.states[1].corrections==1,"near bank cannot score the far bank")
	s.command("hkgroup_select1")
	s.order(ship.pos,ship.id)
	s.tick(1)
	s.command("hkgroup_select2")
	s.command("ability_unload")
	s.order(Vector2(1180,2100))
	s.tick(2)
	check(s.match_run.scenario.states[1].done and s.match_run.active(2),"one beaching cannot win two sequential landings")
	s.tick(13)
	check(s.match_run.missed==1 and s.match_run.done==2,"unattempted repeat expires")

func focus() -> void:
	var target:=Spec.unit("spearman",1490,1800)
	target.enemy=true
	target.role="guard"
	target.hp=30
	var kill:=Spec.goal("destroy","Eliminate",2,7)
	kill.precise=true
	kill.source=0
	kill.protect=1
	var d:=Spec.create("Fixture","",[Spec.unit("handcannoneer",1140,1850,1,1),Spec.unit("handcannoneer",1200,1770,1,2),target],[kill])
	d.lethal=true
	check(Spec.validate(d)=="","focus fixture valid")
	for k in ["source","protect"]:
		for bad in [-1,2,999,"invalid"]:
			var copy:=d.duplicate(true)
			copy.goals[0][k]=bad
			check(Spec.validate(copy)!="","reject invalid "+k)
	for group in [0,1,2]:
		s.setup(8,42,true,d)
		if group:
			s.command("hkgroup_select"+str(group))
			s.order(s.units[2].pos,2)
		s.tick(7.5)
		check(s.units[2].hp==0,"target eliminated")
		check(s.match_run.done==int(group==1),"only a direct hit from the chosen group earns credit")
	# A movement order by itself cannot count as a successful extraction.
	var escape:=Spec.goal("escape","Pull back",0,4)
	d.goals=[escape]
	s.setup(8,42,true,d)
	s.command("hkgroup_select1")
	s.order(Vector2(500,1800))
	s.tick(5)
	check(s.match_run.missed==1,"withdrawal without contact fails")

func reactions() -> void:
	var horse:=Spec.unit("horseman",1450,1800)
	horse.enemy=true
	horse.tx=1120
	horse.ty=1800
	var d:=Spec.create("Fixture","",[Spec.unit("spearman",1120,1800,1,1),horse],[Spec.goal("brace","Intercept",0,3)])
	check(Spec.validate(d)!="","brace needs live combat")
	d.lethal=true
	check(Spec.validate(d)=="","brace accepts charging cavalry")
	s.setup(8,5,true,d)
	s.tick(3.2)
	check(s.units[0].has("last_brace_at") and s.match_run.missed==1,"automatic contact cannot complete brace")
	s.setup(8,5,true,d)
	s.command("hkgroup_select1")
	s.command("general_toggle_stand_ground")
	s.tick(3.2)
	check(s.match_run.done==1,"a deliberate hold before contact counts")
	horse.kind="scout"
	check(Spec.validate(d)!="","a scout cannot charge")
	d.goals[0].rule="dodge"
	check(Spec.validate(d)!="","a dodge needs incoming siege")
	horse.kind="mangonel"
	horse.x=2060
	horse.lead=4
	check(Spec.validate(d)!="","projectile released after deadline")
	horse.lead=1
	check(Spec.validate(d)=="","live dodge setup")
	s.setup(8,5,true,d)
	s.command("hkgroup_select1")
	s.order(Vector2(1120,1400))
	s.tick(3.2)
	check(s.match_run.missed==1,"moving before the shot is not a reaction")
	horse.hunt="invalid"
	check(Spec.validate(d)!="","unknown target preference rejected")
	for kind in ["workers","ranged","siege"]:
		horse.kind="knight"
		horse.hunt=kind
		horse.lead=0
		var pick: String={"workers":"trader","ranged":"archer","siege":"mangonel"}[kind]
		var target:=Spec.unit(pick,1130,1800)
		var screen:=Spec.unit("spearman",1670,1560)
		d=Spec.create("Fixture","",[target,screen,horse],[Spec.goal("brace","Intercept",1,3)])
		d.lethal=true
		check(Spec.validate(d)=="","priority accepted "+kind)
		s.setup(8,5,true,d)
		s.tick(0.1)
		check(s.units[2].get("opponent",-1)==0,"raid rides past nearby distraction for "+kind)
		s.units[0].hp=0
		s.units[2].pos=Vector2(1380,1800)
		s.tick(0.2)
		check(s.units[2].get("opponent",-1)==1,"raid retargets after loss of "+kind)
