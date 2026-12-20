extends SceneTree
## Isolated objective fixtures. Every action after setup goes through player
## selection, hotkey, and order handling. No changes to the playable library.
const Spec = preload("res://src/scenario_spec.gd")
const Sim = preload("res://src/practice.gd")
var checks:=0
var failures:=0
var s:=Sim.new()

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed," ",state())

func state() -> Dictionary:
	return s.match_run.scenario.states[0] if s.match_run else {}

func start(units: Array, goal: Dictionary) -> void:
	var d:=Spec.create("Fixture","",units,[goal])
	d.lethal=true
	d.windup=true
	var error:=Spec.validate(d)
	check(error=="","valid "+goal.rule+" fixture "+error)
	s.setup(8,42,true,d)

func target(id: int) -> void:
	s.order(s.units[id].pos,id)

func kite(squad:=1) -> void:
	var foe:=Spec.unit("spearman",1880,1600)
	foe.enemy=true
	foe.tx=1300
	var structure:=Spec.unit("house",1690,1600)
	structure.enemy=true
	structure.role="structure"
	var goal:=Spec.goal("kite","Kite",0,6)
	goal.count=2
	start([Spec.unit("archer",1320,1600,squad,1),foe,structure],goal)
	s.command("hkgroup_select1")

func step_back(orders: bool, id:=1, point:=Vector2(990,1600)) -> void:
	s.order(point)
	s.tick(0.6)
	if orders: target(id)
	else:
		s.command("squad_order_attack_move")
		s.order(s.units[id].pos)
	s.tick(1.3)

func kiting() -> void:
	kite()
	target(1)
	s.tick(2.1)
	check(s.match_run.done==0 and state().amount==1,"standing still fires but never builds a streak")
	kite()
	target(1)
	s.tick(0.2)
	step_back(true)
	check(s.match_run.done==0 and state().amount<=1,"retreating before release cancels a shot")
	kite()
	target(1)
	s.tick(0.3)
	step_back(true)
	check(s.match_run.done==1,"a move ordered immediately after release counts")
	kite()
	target(1)
	s.tick(0.4)
	step_back(false)
	check(s.match_run.done==1,"attack-move can resume firing")
	kite()
	target(1)
	s.tick(0.4)
	step_back(true,1,Vector2(1320,1200))
	check(s.match_run.done==0,"sideways motion alone cannot earn a retreat")
	kite()
	target(2)
	s.tick(0.4)
	step_back(true,2)
	check(s.match_run.done==0 and state().amount==0,"shooting an unrelated building cannot earn a streak")
	kite()
	s.tick(0.4)
	target(1)
	s.tick(0.1)
	check(state().amount==0,"a later focus order cannot take credit for an automatic shot")
	kite(4)
	target(4)
	s.tick(0.4)
	check(state().amount==1,"four simultaneous releases count as one volley")
	s.select([0])
	step_back(true,4)
	check(s.match_run.done==0,"one retreating archer cannot carry the squad")

func healing() -> void:
	var patient:=Spec.unit("knight",1600,1600,1,1)
	patient.hp=30
	var units:=[patient,Spec.unit("monk",900,1600,1,2),Spec.unit("knight",1600,1700,1,3)]
	var goal:=Spec.goal("heal","Heal",0,8)
	start(units,goal)
	s.command("hkgroup_select2")
	s.command("ability_heal")
	target(0)
	s.tick(4.0)
	check(s.units[0].hp>0.35 and s.match_run.done==0,"bringing the monk without extracting the knight fails")
	start(units,goal)
	s.select([0,2])
	s.order(Vector2(1080,1600))
	s.tick(3)
	check(s.units[0].hp>0.35 and s.match_run.done==0,"pulling the whole army fails")
	s.command("hkgroup_select1")
	s.order(Vector2(1080,1600))
	s.tick(2)
	check(s.match_run.done==0,"a token single click after a group retreat cannot backdate the pull")
	start(units,goal)
	s.command("hkgroup_select1")
	s.order(Vector2(2200,1600))
	s.tick(3)
	check(s.units[0].hp==0.3 and s.match_run.done==0,"moving beyond the distance without healing fails")
	start(units,goal)
	s.command("hkgroup_select1")
	s.order(Vector2(1150,1600))
	s.tick(2)
	check(s.match_run.done==0 and s.units[0].hp>0.3,"partial healing is insufficient")
	s.order(Vector2(1080,1600))
	s.tick(0.6)
	check(s.match_run.done==1,"a small course correction preserves HP already restored during extraction")

func precision() -> void:
	var victim:=Spec.unit("spearman",1400,1600)
	victim.enemy=true
	victim.role="guard"
	victim.hp=30
	var decoy:=Spec.unit("scout",1430,1710)
	decoy.enemy=true
	decoy.role="guard"
	var units:=[Spec.unit("handcannoneer",1000,1600,1,1),victim,decoy]
	var kill:=Spec.goal("destroy","Focus",1,5)
	kill.precise=true
	kill.source=0
	start(units,kill)
	s.tick(0.1)
	s.command("hkgroup_select1")
	target(2)
	s.tick(0.1)
	check(state().time<0,"a wrong target does not lock in response time")
	target(1)
	s.tick(0.2)
	check(state().time<0,"a focus command alone does not count as contact")
	s.tick(0.1)
	check(s.projectiles.size()==1 and state().time<0,"manual credit waits for impact")
	s.tick(0.2)
	check(s.match_run.done==1 and is_equal_approx(state().time,0.2) and is_equal_approx(state().selected,0.1),"credit follows the order that landed and the selection that preceded it")
	start(units,kill)
	s.tick(0.5)
	check(s.units[1].hp==0 and s.match_run.done==0 and state().time<0,"an automatic kill never receives a manual response time")

func siege_precision() -> void:
	var victim:=Spec.unit("archer",1950,1600)
	victim.enemy=true
	victim.role="guard"
	victim.hp=50
	var units:=[Spec.unit("mangonel",1000,1600,1,1),victim]
	var kill:=Spec.goal("destroy","Focus",1,5)
	kill.precise=true
	kill.source=0
	start(units,kill)
	s.tick(0.1)
	s.command("hkgroup_select1")
	s.tick(0.1)
	target(1)
	s.tick(0.5)
	check(state().time<0 and s.volleys.size()==1,"flight alone grants no credit")
	s.command("hkgroup_select1")
	target(1)
	s.tick(1.0)
	check(s.match_run.done==1 and is_equal_approx(state().time,0.2) and is_equal_approx(state().selected,0.1),"orders repeated in flight cannot replace the launch timestamp")
	kill.at=1
	start(units,kill)
	s.command("hkgroup_select1")
	target(1)
	s.tick(1.6)
	check(s.units[1].hp==0 and s.match_run.done==0 and state().time<0,"a shot launched before the cue cannot count toward a fresh focus")

func _init() -> void:
	kiting()
	healing()
	precision()
	siege_precision()
	print("Micro objectives: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
