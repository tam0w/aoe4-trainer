extends SceneTree
## Standalone combat fixtures. Use selection, focus, movement and ground orders
## so engagement, navigation and packing are tested on the same game clock.
const Practice = preload("res://src/practice.gd")
const Timing = preload("res://src/siege_timing.gd")
const STEP := 1.0/30
var s := Practice.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed)

func reset() -> void:
	s=Practice.new()
	s.lethal=true
	s.windup=true
	s._goal("free","","")

func spawn(kind: String, x: float, enemy:=false) -> Dictionary:
	var u: Dictionary=s.units[s._spawn(kind,Vector2(x,1600),enemy)]
	if kind not in s.BUILDINGS: u.mode="hold"
	return u

func first_shot(kind: String, setup: float, aim: float, pack: float) -> void:
	reset()
	var engine:=spawn(kind,1000)
	var target:=spawn("barracks",1450 if kind=="ribauldequin" else 1650,true)
	s.select([engine.id])
	s.order(target.pos,target.id)
	s.tick((ceili(setup*30)+ceili(aim*30))*STEP)
	check(engine.cooldown<=0,kind+" waits for deployment and aim")
	s.tick(STEP)
	check(engine.cooldown>0 and Timing.phase(s,engine)=="",kind+" releases on first ready tick")
	s.order(Vector2(400,1600))
	s.tick(ceili(pack*30)*STEP)
	check(engine.pos.x==1000 and Timing.phase(s,engine)=="Packing",kind+" stays put while packing")
	s.tick(STEP)
	check(engine.pos.x<1000 and not engine.has("emplacement"),kind+" rolls once packed")
	check(engine.cooldown>0,kind+" packing preserves reload")

func retarget() -> void:
	reset()
	var engine:=spawn("siege",1000)
	var first:=spawn("barracks",1600,true)
	var second:=spawn("house",1900,true)
	s.select([engine.id])
	s.order(first.pos,first.id)
	s.tick(1.5+STEP)
	check(Timing.phase(s,engine)=="Deploying" and is_equal_approx(Timing.progress(s,engine),0.5),"trebuchet half deployed")
	s.order(second.pos,second.id)
	s.tick(1.6)
	check(Timing.phase(s,engine)=="" and engine.has("aim"),"retarget does not restart setup")
	s.tick(1.1)
	check(first.hp==1 and second.hp<1,"retarget before firing")
	var hp: float=second.hp
	s.tick(11.2)
	check(second.hp==hp,"no second shot before the weapon is ready")
	s.tick(0.2)
	check(second.hp<hp,"stationary engine skips setup between shots")

func reverse() -> void:
	reset()
	var engine:=spawn("siege",1000)
	var target:=spawn("barracks",1600,true)
	s.select([engine.id])
	s.order(target.pos,target.id)
	s.tick(1.5)
	s.order(Vector2(600,1600))
	s.tick(0.5)
	check(Timing.phase(s,engine)=="Packing" and engine.pos.x==1000,"partly deployed engine must pack")
	s.order(target.pos,target.id)
	s.tick(STEP)
	check(is_equal_approx(engine.emplacement.end-s.elapsed,2.25),"reversing at one-quarter deployment keeps actual progress")
	s.tick(2.5)
	check(engine.has("aim") and engine.cooldown<=0,"new aim only after setup completes")
	for i in 4:
		s.order(Vector2(600+i,1600))
		s.tick(0.5)
	check(not engine.has("aim") and engine.pos.x==1000 and target.hp==1,"movement cancels windup and cannot bypass packing")
	s.tick(STEP)
	check(engine.pos.x<1000,"repeated movement orders do not reset packing")

func pursuit() -> void:
	reset()
	var engine:=spawn("culverin",1000)
	var target:=spawn("trader",2100,true)
	s.select([engine.id])
	s.order(target.pos,target.id)
	s.tick(0.5)
	target.pos.x=2400
	s.tick(0.25)
	check(engine.pos.x==1000 and Timing.phase(s,engine)=="Packing" and not engine.has("aim"),"pack to chase a marked target")
	s.tick(0.3)
	check(engine.pos.x>1000 and target.hp==1,"pursuit after packing")
	target.pos.x=2000
	s.tick(0.6)
	check(engine.cooldown<=0,"returning target requires deployment and new aim")
	s.tick(0.3)
	check(engine.cooldown>0,"pursuit reacquires the target")

func ground_and_queue() -> void:
	reset()
	var engine:=spawn("mangonel",1000)
	s.select([engine.id])
	s.command("ability_attack_ground")
	s.order(Vector2(1960,1600))
	s.order(Vector2(550,1600),-1,true)
	s.tick(0.5)
	check(s.volleys.size()==1 and Timing.phase(s,engine)=="Packing","queued movement packs after ground release")
	check(engine.mode=="move" and engine.pos.x==1000,"order advances before wheels turn")
	s.tick(0.9)
	check(engine.pos.x<1000 and s.impacts.size()==1,"packing preserves airborne shot")
	s.command("ability_attack_ground")
	s.order(Vector2(2450,1600))
	s.tick(1.0)
	check(engine.pos.x>1050 and not engine.has("emplacement"),"approach distant ground point while packed")

func boarding() -> void:
	reset()
	s.terrain.setup({"terrain":"mixed","water":[{"x":1800,"y":0,"w":600,"h":4200}]})
	var ship:=spawn("transport_ship",1801)
	var engine:=spawn("bombard",1799)
	var fort:=spawn("barracks",1000,true)
	s.select([engine.id])
	s.order(fort.pos,fort.id)
	s.tick(0.8)
	s.order(ship.pos,ship.id)
	s.tick(0.8)
	check(engine.mode=="boarding" and Timing.phase(s,engine)=="Packing","movement to a nearby ship requires packing")
	s.tick(0.5)
	check(engine.mode=="aboard" and not engine.has("emplacement"),"packed engine boards")

func _init() -> void:
	first_shot("siege",3,1.125,2)
	first_shot("mangonel",0,0.25,1)
	first_shot("springald",0,0.375,0.25)
	first_shot("bombard",0,0.5,1)
	first_shot("culverin",0.25,0.5,0.25)
	first_shot("ribauldequin",0.25,0,0.25)
	retarget()
	reverse()
	pursuit()
	ground_and_queue()
	boarding()
	reset()
	var ram:=spawn("ram",1500)
	check(Timing.deploy(s,ram) and not ram.has("emplacement"),"rams are always mobile")
	s.lethal=false
	var engine:=spawn("siege",1500)
	check(Timing.deploy(s,engine) and not engine.has("emplacement"),"practice mode keeps its own timings")
	print("Siege timing: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
