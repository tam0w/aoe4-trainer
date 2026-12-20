extends SceneTree
## Isolated live-combat fixtures. Times are measured in simulation ticks.
const Practice = preload("res://src/practice.gd")
const Timing = preload("res://src/attack_timing.gd")
const STEP := 1.0/30
var s := Practice.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed)

func reset(enabled:=true) -> void:
	s=Practice.new()
	s.lethal=true
	s.windup=enabled
	s._goal("free","","")

func spawn(kind: String, x: float, enemy:=false) -> Dictionary:
	var unit: Dictionary=s.units[s._spawn(kind,Vector2(x,1600),enemy)]
	if kind not in s.BUILDINGS: unit.mode="hold"
	return unit

func focus(shooter: Dictionary, target: Dictionary) -> void:
	s.select([shooter.id])
	s.order(target.pos,target.id)

func ground(shooter: Dictionary, point: Vector2) -> void:
	s.select([shooter.id])
	s.command("ability_attack_ground")
	s.order(point)

func cadence(kind: String, interval: float, startup := 0.25) -> void:
	reset()
	if kind in s.Spec.WARSHIPS:
		s.terrain.setup({"terrain":"mixed","water":[{"x":500,"y":0,"w":900,"h":4200}]})
	var shooter:=spawn(kind,1000)
	var target:=spawn("barracks",1450,true)
	focus(shooter,target)
	s.tick(ceili(startup/STEP)*STEP)
	check(shooter.cooldown<=0 and not shooter.has("released_at") and s.volleys.is_empty(),kind+" withholds initial shot")
	check(Timing.aiming(s,shooter) and Timing.progress(s,shooter)>=1.0-STEP/startup-0.00001,kind+" shows acquisition")
	var releases: Array[float]=[]
	for tick in ceili(30*(4*interval+0.5)):
		var previous: float=shooter.cooldown
		s.tick(STEP)
		if shooter.cooldown>previous:
			releases.append(s.elapsed)
			check(not Timing.aiming(s,shooter),kind+" clears aim on release")
		if releases.size()==5: break
	check(releases.size()==5,kind+" repeats fire")
	for i in releases.size():
		var expected:=STEP+startup+i*interval
		check(releases[i]>=expected-0.00001 and releases[i]<expected+STEP,kind+" cadence %d"%i)

func interrupt() -> void:
	reset()
	var bow:=spawn("archer",1000)
	var first:=spawn("barracks",1450,true)
	var second:=spawn("house",1550,true)
	focus(bow,first)
	s.tick(0.2)
	s.order(Vector2(950,1600))
	s.tick(0.1)
	check(not bow.has("released_at") and bow.pos.x<1000 and not Timing.aiming(s,bow),"moving cancels acquisition before release")
	focus(bow,first)
	s.tick(0.2)
	check(not bow.has("released_at"),"resuming needs a fresh aim")
	focus(bow,second)
	s.tick(0.2)
	check(not bow.has("released_at"),"switching targets needs a fresh aim")
	focus(bow,second)
	s.tick(0.1)
	check(bow.has("released_at") and bow.released_end==second.pos,"repeating the same order preserves aim")
	var release: float=bow.get("released_at",-1.0)
	s.order(Vector2(950,2100))
	s.tick(0.5)
	focus(bow,second)
	s.tick(1.0)
	check(bow.get("released_at",-1.0)==release,"moving after release cannot bypass reload")
	s.tick(0.15)
	check(bow.get("released_at",-1.0)>release,"reload continues during kiting")
	release=bow.get("released_at",-1.0)
	s.tick(1.45)
	check(Timing.aiming(s,bow),"next shot includes aim inside existing cooldown")
	s.order(Vector2(950,1600))
	s.tick(0.2)
	focus(bow,second)
	s.tick(0.2)
	check(bow.get("released_at",-1.0)==release,"an interrupted second aim cannot fire as soon as cooldown ends")
	s.tick(0.1)
	check(bow.get("released_at",-1.0)>release,"interrupted second aim only has to reacquire")

func lost_target() -> void:
	reset()
	var bow:=spawn("archer",1000,true)
	var enemy:=spawn("scout",1450)
	var next:=spawn("scout",1550)
	s.tick(0.2)
	next.pos=Vector2(1300,1600)
	s.tick(0.1)
	check(bow.get("released_end",Vector2.ZERO)==enemy.pos,"a closer opponent cannot cause mid-aim jitter")
	var previous: float=bow.get("released_at",-1.0)
	s.tick(1.65)
	check(bow.get("released_at",-1.0)>previous and bow.released_end==next.pos,"an automatic attack reconsiders targets before the next aim")
	reset()
	bow=spawn("archer",1000,true)
	enemy=spawn("scout",1450)
	next=spawn("scout",1550)
	s.tick(0.2)
	enemy.pos=Vector2(1800,1600)
	s.tick(0.2)
	check(not bow.has("released_at"),"losing range requires fresh aim")
	s.tick(0.1)
	check(bow.get("released_end",Vector2.ZERO)==next.pos,"enemy archers also reacquire")

func siege() -> void:
	reset()
	var engine:=spawn("mangonel",1000)
	var target:=spawn("archer",1800,true)
	focus(engine,target)
	s.tick(0.2)
	target.pos=Vector2(1850,1600)
	s.tick(0.1)
	check(s.volleys.size()==1 and s.volleys[0].aim==target.pos,"target position sampled at release")
	reset()
	engine=spawn("mangonel",1000)
	ground(engine,Vector2(1800,1600))
	s.tick(0.2)
	var point:=Vector2(1800,1750)
	ground(engine,point)
	s.order(Vector2(1200,1600),-1,true)
	s.tick(0.2)
	check(s.volleys.is_empty() and engine.mode=="ground","new ground point restarts aim and queued move waits")
	s.tick(0.1)
	check(s.volleys.size()==1 and s.volleys[0].aim==point and engine.mode=="move","queued move only starts after actual ground release")

func evade() -> void:
	reset()
	var engine:=spawn("mangonel",1000,true)
	var target:=spawn("crossbowman",2000)
	s.tick(0.2)
	s.select([target.id])
	s.order(Vector2(2000,1200))
	s.tick(1.25)
	check(target.hp==1 and not target.has("last_dodge_at"),"moving during aim gives no post-release dodge credit")
	reset()
	engine=spawn("mangonel",1000,true)
	target=spawn("crossbowman",2000)
	s.tick(0.3)
	check(s.volleys.size()==1 and s.volleys[0].start==s.elapsed,"delayed release starts the dodge clock")
	s.select([target.id])
	s.order(Vector2(2000,1200))
	s.tick(1.15)
	check(target.hp==1 and is_equal_approx(target.get("last_dodge_launch",0.0),0.3),"moving on release earns a dodge")
	reset()
	engine=spawn("mangonel",1000,true)
	target=spawn("crossbowman",2000)
	s.tick(0.2)
	s.Combat._kill(s,engine)
	s.tick(1.25)
	check(target.hp==1 and s.volleys.is_empty() and s.impacts.is_empty(),"killing the engine during aim prevents release")

func compatibility() -> void:
	reset(false)
	spawn("archer",1000)
	var enemy:=spawn("scout",1500,true)
	s.tick(STEP)
	check(enemy.hp<1,"old files retain immediate fire")
	reset()
	spawn("spearman",1000)
	enemy=spawn("scout",1030,true)
	s.tick(STEP)
	check(enemy.hp==1,"a melee swing needs its own wind-up")
	s.tick(0.27)
	check(enemy.hp<1,"spear connects after wind-up")

func _initialize() -> void:
	cadence("archer",1.625)
	cadence("crossbowman",2.125)
	cadence("handcannoneer",2.125)
	cadence("mangonel",6.875)
	cadence("galley",1.5,0.125)
	cadence("hulk",4.125,0.75)
	cadence("carrack",5.625,0.5)
	interrupt()
	lost_target()
	siege()
	evade()
	compatibility()
	print("Attack timing: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
