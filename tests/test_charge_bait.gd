extends SceneTree
## Standalone fixtures use normal orders. A stopped charge alone earns no credit.
const Sim=preload("res://src/practice.gd")
const Spec=preload("res://src/scenario_spec.gd")
const Variation=preload("res://src/scenario_variation.gd")
var s:=Sim.new()
var checks:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed," ",s.match_run.scenario.reason if s.match_run else "")

func fixture() -> Dictionary:
	var attacker:=Spec.unit("knight",2650,2100)
	attacker.enemy=true
	attacker.hunt="ranged"
	attacker.tx=1980
	attacker.lead=2
	attacker.spread=12
	var units:=[Spec.unit("archer",2160,2100,2,1),Spec.unit("spearman",1980,2100,3,2),attacker]
	var d:=Spec.create("Fixture","",units,[Spec.goal("bait","Intercept",0,7)])
	d.lethal=true
	d.windup=true
	d.mix="wings"
	return d

func fresh(hold:=true) -> void:
	s.setup(8,18,true,fixture())
	if hold:
		s.command("hkgroup_select2")
		s.command("general_toggle_stand_ground")
	s.command("hkgroup_select1")

func play(direction: Vector2) -> void:
	s.command("hkgroup_select2")
	s.command("general_toggle_stand_ground")
	s.command("pick_all_archers")
	for step in 100:
		s.tick(0.05)
		if s.units.back().get("charging",false): break
	s.tick(0.26)
	s.order(s.center()+direction*365)
	s.tick(8)

func _init() -> void:
	var d:=fixture()
	check(Spec.validate(d)=="","valid bait")
	d.lethal=false
	d.windup=false
	check(Spec.validate(d)!="","must use live combat")
	d=fixture()
	d.units[1].kind="archer"
	check(Spec.validate(d)!="","no screen")
	d=fixture()
	d.units[2].at=5
	check(Spec.validate(d)!="","rider after deadline")
	d=fixture()
	d.goals[0].subject=1
	check(Spec.validate(d)!="","cannot use spearmen to bait")
	if failures:
		quit(1)
		return
	fresh()
	s.tick(8)
	check(s.match_run.missed==1,"holding the spears alone cannot score")
	fresh()
	s.order(Vector2(1780,2100))
	s.tick(8)
	check(s.match_run.missed==1,"preemptive retreat fails")
	fresh()
	s.tick(2.3)
	s.order(Vector2(2160,1640))
	s.tick(8)
	check(s.match_run.missed==1,"a sidestep misses the line")
	fresh()
	s.tick(2.3)
	s.order(Vector2(1770,2100))
	s.tick(0.3)
	s.order(Vector2(1810,2100))
	s.tick(8)
	check(s.match_run.done==1,"pull behind braced spears")
	check(is_equal_approx(s.match_run.scenario.states[0].time,2.3),"corrected order retains first retreat time")
	fresh(false)
	s.tick(2.3)
	s.order(Vector2(1770,2100))
	s.tick(8)
	check(s.match_run.missed==1,"automatic bracing does not replace a guard command")
	d=fixture()
	d.goals[0].at=3
	s.setup(8,18,true,d)
	s.command("hkgroup_select2")
	s.command("general_toggle_stand_ground")
	s.tick(2.3)
	s.command("hkgroup_select1")
	s.order(Vector2(1770,2100))
	s.tick(8)
	check(s.match_run.missed==1,"a charge before the objective cannot count")
	for n in 16:
		var setup:=Variation.apply(fixture(),n*283+1951,n%3)
		s.setup(8,n*283+1951,true,setup)
		s.tick(0.25)
		var direction:=Vector2(signf(setup.units[1].x-setup.units[0].x),0)
		play(direction)
		check(s.match_run.done==1,"react to varied approach "+str(n))
	print("Baiting a charge: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
