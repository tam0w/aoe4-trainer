extends SceneTree
## Measure actual damage in isolated fights. No authored scenario dependencies.
const Sim = preload("res://src/practice.gd")
const Timing = preload("res://src/attack_timing.gd")
const STEP := 1.0/30
var s := Sim.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed)

func reset() -> void:
	s=Sim.new()
	s.lethal=true
	s._goal("free","","")

func spawn(kind: String,x: float,enemy:=false,y:=1600.0) -> Dictionary:
	var u: Dictionary=s.units[s._spawn(kind,Vector2(x,y),enemy)]
	if kind not in s.BUILDINGS: u.mode="hold"
	return u

func focus(u: Dictionary,v: Dictionary) -> void:
	s.select([u.id])
	s.order(v.pos,v.id)

func cadence(kind: String, startup: float, interval: float, victim: String="ram") -> void:
	reset()
	var fighter:=spawn(kind,1000)
	var target:=spawn(victim,1050,true)
	focus(fighter,target)
	var strikes:=0
	for tick in ceili(30*(startup+interval*4+0.1)):
		var hp: float=target.hp
		s.tick(STEP)
		if target.hp==hp: continue
		var expected:=STEP+startup+strikes*interval
		check(s.elapsed+0.00001>=expected and s.elapsed<expected+STEP,"%s vs %s · strike %d"%[kind,victim,strikes])
		strikes+=1
	check(strikes==5,kind+" makes five distinct hits")

func interruption() -> void:
	reset()
	var knight:=spawn("knight",1000)
	var first:=spawn("ram",1050,true)
	var second:=spawn("ram",1000,true,1650)
	focus(knight,first)
	s.tick(0.4)
	check(Timing.progress(s,knight)>0.7 and first.hp==1,"a swing begins before damage")
	focus(knight,second)
	s.tick(0.4)
	check(first.hp==1 and second.hp==1,"switching targets starts a fresh swing")
	focus(knight,second)
	s.tick(0.15)
	check(first.hp==1 and second.hp<1,"repeating the same attack preserves wind-up")
	var hp: float=second.hp
	s.tick(1.3)
	check(Timing.aiming(s,knight),"next swing starts inside current attack interval")
	s.order(Vector2(980,1600))
	s.tick(0.1)
	check(second.hp==hp and not Timing.aiming(s,knight),"move cancels pending swing")
	focus(knight,second)
	s.tick(0.4)
	check(second.hp==hp,"reacquiring after a move requires a fresh swing")
	s.tick(0.2)
	check(second.hp<hp,"interruption does not spend the attack")
	reset()
	var sword:=spawn("manatarms",1000)
	var victim:=spawn("ram",1050,true)
	focus(sword,victim)
	s.tick(0.4)
	s.Combat._kill(s,sword)
	s.tick(0.2)
	check(victim.hp==1,"dead attackers cannot finish a sword swing")
	reset()
	sword=spawn("manatarms",1000)
	victim=spawn("ram",1050,true)
	s.tick(0.4)
	sword.stunned_until=s.elapsed+0.3
	s.tick(0.6)
	check(victim.hp==1,"stun interrupts an unfinished swing")
	s.tick(0.3)
	check(victim.hp<1,"normal attack after stun requires a fresh wind-up")

func torch_reach() -> void:
	for kind in ["villager","knight"]:
		reset()
		var u:=spawn(kind,1000)
		var building:=spawn("house",1150,true)
		focus(u,building)
		s.tick(0.8)
		if kind=="villager":
			check(u.pos.x>1000 and building.hp==1,"worker moves within one tile before winding up")
			s.tick(0.2)
			check(building.hp<1,"worker torch hits from the closer position")
		else:
			check(u.pos.x==1000 and building.hp<1,"mounted torch reaches 1.25 tiles")

func pursuit() -> void:
	for first in [false,true]:
		reset()
		var worker: Dictionary
		if first: worker=spawn("villager",1050)
		var knight:=spawn("knight",1000,true)
		if not first: worker=spawn("villager",1050)
		s.tick(STEP)
		s.select([worker.id])
		s.order(Vector2(1800,1600))
		s.tick(0.5)
		check(worker.pos.x>1100 and worker.hp<1 and knight.pos.x==1000,"a committed swing can hit a fleeing villager in either spawn order")
		var hp: float=worker.hp
		s.tick(2)
		check(worker.hp==hp,"a stationary knight cannot initiate a swing outside reach")
	reset()
	var sword:=spawn("manatarms",1000)
	var ram:=spawn("ram",1050,true)
	s.tick(0.4)
	ram.pos=Vector2(1240,1600)
	s.tick(0.2)
	check(ram.hp==1 and not Timing.aiming(s,sword),"a target beyond the pursuit allowance escapes")
	ram.pos=Vector2(1050,1600)
	s.tick(0.4)
	check(ram.hp==1,"returning after breaking contact requires a new wind-up")
	s.tick(0.2)
	check(ram.hp<1,"recovered contact permits a fresh hit")

func special_attacks() -> void:
	reset()
	var spear:=spawn("spearman",1000)
	var ram:=spawn("ram",1000,true,1650)
	s.tick(0.1)
	check(Timing.aiming(s,spear),"ordinary spear swing started")
	var rider:=spawn("knight",1210,true)
	rider.mode="focus"
	rider.target=spear.id
	s.tick(0.1)
	check(spear.get("braced",false) and not Timing.aiming(s,spear),"brace replaces ordinary swing")
	s.tick(0.4)
	check(rider.get("stunned_until",0.0)>s.elapsed and rider.hp<1 and ram.hp==1,"counterstrike has no second wind-up or stray melee damage")
	reset()
	var knight:=spawn("knight",1000)
	var defender:=spawn("manatarms",1220,true)
	focus(knight,defender)
	s.tick(0.6)
	check(defender.hp<1 and not Timing.aiming(s,knight),"a lance connects at contact")
	var hp: float=defender.hp
	s.tick(1.25)
	check(hp==defender.hp and Timing.aiming(s,knight),"a follow-up sword hit needs an ordinary swing")

func _initialize() -> void:
	cadence("knight",0.5,1.5)
	cadence("manatarms",0.5,1.375)
	cadence("spearman",0.25,1.875)
	cadence("horseman",0.25,1.75)
	cadence("scout",0.375,2.0)
	cadence("villager",0.75,3.875)
	cadence("knight",0.75,2.125,"barracks")
	torch_reach()
	interruption()
	pursuit()
	special_attacks()
	print("Melee timing: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
