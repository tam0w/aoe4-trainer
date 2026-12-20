extends SceneTree
## Exercise only normal commands against synthetic placements.
const Spec=preload("res://src/scenario_spec.gd")
const Sim=preload("res://src/practice.gd")
var s=Sim.new()
var checks:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func fixture() -> Dictionary:
	var front:=Spec.unit("archer",2100,1900,2,1)
	var incoming:=Spec.unit("archer",1100,1900,2,2)
	var guards:=Spec.unit("spearman",1600,2150,3,3)
	var goal:=Spec.goal("reinforce","Join the front",1,10)
	goal.slot=1
	var d:=Spec.create("Fixture","",[front,incoming,guards],[goal])
	d.lethal=true
	return d

func start() -> void:
	s.setup(8,13,true,fixture())
	s.command("hkgroup_select2")

func _init() -> void:
	var d:=fixture()
	check(Spec.validate(d)=="","group and deployment valid")
	for slot in [2,8]:
		var wrong:=fixture()
		wrong.goals[0].slot=slot
		check(Spec.validate(wrong)!="","reject own or missing group")
	d.goals[0].source=2
	check(Spec.validate(d)!="","escort needs a threat")
	var raid:=Spec.unit("knight",1550,2550)
	raid.enemy=true
	raid.tx=1100
	raid.ty=1900
	d.units.append(raid)
	check(Spec.validate(d)=="","separate escort available")
	for index in [-1,0,1,3,5,"wrong"]:
		var wrong:=d.duplicate(true)
		wrong.goals[0].source=index
		check(Spec.validate(wrong)!="","invalid escort")
	start()
	s.command("hkgroup_add1")
	s.tick(11)
	check(s.match_run.missed==1,"remote group edit cannot score")
	start()
	s.order(Vector2(2020,1930))
	s.command("hkgroup_set1")
	s.tick(11)
	check(s.match_run.missed==1,"overwriting loses the original group")
	start()
	s.order(Vector2(1120,1950))
	s.command("hkgroup_add1")
	s.command("hkgroup_select1")
	s.order(Vector2(1200,1950))
	s.tick(11)
	check(s.match_run.missed==1,"bringing the group home is not reinforcement")
	for key in ["hkgroup_add1","hkgroup_add_exclusively1"]:
		start()
		s.order(Vector2(2020,1930))
		s.command(key)
		s.tick(4.9)
		check(not s.finished,"arrival requires time together")
		s.tick(6)
		check(s.match_run.done==1,"arrive with original units "+key)
	s.setup(8,3,true,d)
	s.command("hkgroup_select2")
	s.command("hkgroup_add1")
	s.order(Vector2(2030,1900))
	s.tick(11)
	check(s.match_run.missed==1 and not s.match_run.scenario.states[0].get("covered",false),"idle escort cannot earn credit")
	print("Reinforcements: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
