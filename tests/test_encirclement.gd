extends SceneTree
## Isolated fixtures for geometry, timing and input ownership.
const Spec = preload("res://src/scenario_spec.gd")
const Sim = preload("res://src/practice.gd")
var checks:=0
var failures:=0
var s:=Sim.new()

func check(ok: bool,label: String) -> void:
	checks+=1
	if ok: return
	printerr("FAIL ",label)
	failures+=1

func fixture(second_x:=1850) -> Dictionary:
	var victim:=Spec.unit("crossbowman",1500,1810)
	victim.enemy=true
	victim.role="guard"
	var d:=Spec.create("Fixture","",[Spec.unit("horseman",1150,1810,1,1),Spec.unit("horseman",second_x,1830,1,2),victim],[Spec.goal("surround","Flank",2,7)])
	d.lethal=true
	d.windup=true
	return d

func setup(d: Dictionary) -> void:
	check(Spec.validate(d)=="","valid fixture")
	s.setup(8,42,true,d)

func attack(slot: int) -> void:
	s.command("hkgroup_select"+str(slot))
	s.order(s.units[2].pos,2)

# A direct geometry fixture isolates a collision that puts a pursuer behind
# the formation after both orders came from the same side of it.
func scattered_pursuit() -> void:
	var rules=preload("res://src/encirclement.gd")
	var st: Dictionary={}
	var sim: Dictionary={"elapsed":0.0,"units":[]}
	for point in [Vector2(-320,-40),Vector2(-320,40)]:
		sim.units.append({"id":sim.units.size(),"pos":point,"kind":"horseman","path":[],"hp":1.0,
			"mode":"attack","attack_input":Vector2.ZERO})
	sim.units.append({"pos":Vector2.ZERO})
	for id in 2: rules.observe(sim,st,"attack",[id])
	sim.elapsed=1.5
	sim.units[0].pos=Vector2.LEFT*50
	sim.units[1].pos=Vector2.RIGHT*50
	for id in 2: rules.contact(sim,st,sim.units[id],2)
	check(not st.get("pincer",false),"collision alone cannot turn frontal attacks into two flanks")

func run() -> void:
	scattered_pursuit()
	var d:=fixture()
	check(Spec.validate(d)=="","guard can be surrounded")
	d.units[2].role="raid"
	check(Spec.validate(d)=="","raider can be surrounded")
	d.units[2].lead=7
	check(Spec.validate(d)!="","no attack window")
	d=fixture()
	d.units[0].at=7
	check(Spec.validate(d)!="","both wings must arrive in time")
	d=fixture()
	d.units[1].kind="archer"
	check(Spec.validate(d)!="","melee required")
	d=fixture()
	d.units[2].kind="horseman"
	check(Spec.validate(d)!="","cannot surround a mounted placement")
	d=fixture()
	d.units[2].role="raid"
	d.windup=false
	d.lethal=false
	check(Spec.validate(d)!="","requires live combat")
	setup(fixture())
	s.tick(8)
	check(s.match_run.missed==1,"automatic engagement does not count")
	setup(fixture())
	s.command("pick_all_cavalry")
	s.order(s.units[2].pos,2)
	s.tick(8)
	check(s.match_run.missed==1,"one global command cannot count as two wings")
	setup(fixture())
	attack(1)
	s.tick(8)
	check(s.match_run.missed==1,"a second automatic hit does not score")
	setup(fixture(1190))
	attack(1)
	attack(2)
	s.tick(8)
	check(s.match_run.missed==1,"both attacks from one side")
	setup(fixture())
	s.tick(0.1)
	attack(1)
	s.tick(0.2)
	attack(2)
	s.tick(8)
	check(s.match_run.done==1,"opposite melee hits complete")
	var st: Dictionary=s.match_run.scenario.states[0]
	check(is_equal_approx(st.time,0.1) and is_equal_approx(st.selected,0.1),"first contributing wing starts timing")
	setup(fixture())
	for slot in [2,1]:
		s.command("hkgroup_select"+str(slot))
		s.command("squad_order_attack_move")
		s.order(Vector2(1500,1810))
	s.tick(8)
	check(s.match_run.done==1,"attack moves in reverse order also work")
	setup(fixture())
	s.command("hkgroup_select2")
	s.command("general_toggle_stand_ground")
	attack(1)
	s.tick(1.3)
	s.command("hkgroup_select1")
	s.order(Vector2(800,1800))
	s.tick(2.2)
	attack(2)
	s.tick(8)
	check(s.match_run.missed==1,"old contact cannot be paired after breaking off")

func _init() -> void:
	run()
	print("Encirclement: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
