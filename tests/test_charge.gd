extends SceneTree
## Small combat fixtures, without any library scenario dependencies.
const Sim = preload("res://src/practice.gd")
const Charge = preload("res://src/charge.gd")
var s := Sim.new()
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",message," at ",s.elapsed)

func reset() -> void:
	s=Sim.new()
	s.lethal=true
	s._goal("free","","")

func spawn(kind: String,x: float,enemy:=false,y:=1700.0) -> Dictionary:
	return s.units[s._spawn(kind,Vector2(x,y),enemy)]

func focus(rider: Dictionary, target: Dictionary) -> void:
	s.select([rider.id])
	s.order(target.pos,target.id)

func hp(unit: Dictionary) -> int:
	return roundi(unit.hp*s.max_health(unit))

func attacks() -> void:
	reset()
	var rider:=spawn("knight",1200)
	var defender:=spawn("manatarms",1600,true)
	defender.mode="hold"
	focus(rider,defender)
	s.tick(0.5)
	check(rider.charging and rider.charge_target==defender.id,"a focus order starts a run")
	check(rider.pos.x>1200+0.5*s.pace("knight"),"charge closes the gap faster")
	s.tick(1.0)
	check(not rider.charging and rider.charge_ready>s.elapsed,"a completed charge consumes the lance")
	var ordinary:=s.Stats.damage("knight","manatarms")
	check(hp(defender)==s.max_health(defender)-ordinary-12,"one armored lance hit")
	check(defender.get("focus_hit_by",-1)==rider.id,"a direct charge earns focus credit")
	s.tick(1.5)
	check(hp(defender)==s.max_health(defender)-2*ordinary-12,"second strike uses sword")
	s.select([rider.id])
	s.order(Vector2(1200,1700))
	s.tick(2.0)
	focus(rider,defender)
	s.tick(0.3)
	check(not rider.charging,"retargeting during cooldown gives no second charge")
	s.order(Vector2(1100,1700))
	s.tick(1)
	s.command("general_toggle_stand_ground")
	s.tick(11)
	focus(rider,defender)
	s.tick(0.1)
	check(rider.charging,"charge returns after cycling out")
	reset()
	rider=spawn("horseman",1200)
	defender=spawn("archer",1600,true)
	defender.mode="hold"
	focus(rider,defender)
	s.tick(0.2)
	check(rider.charging,"light cavalry charges")
	s.tick(1.0)
	check(hp(defender)==s.max_health(defender)-22,"horseman gets class bonus but no knight lance damage")
	reset()
	rider=spawn("knight",1400)
	defender=spawn("manatarms",1500,true)
	defender.mode="hold"
	focus(rider,defender)
	s.tick(0.4)
	check(defender.hp==1 and not rider.has("charge_ready"),"point blank attack still winding up")
	s.tick(0.4)
	check(hp(defender)==s.max_health(defender)-ordinary and not rider.has("charge_ready"),"point blank melee gives no lance hit")

func interception() -> void:
	for first in [false,true]:
		for mode in ["hold","idle","attack"]:
			reset()
			var rider: Dictionary
			if first: rider=spawn("knight",1600,true)
			var spear:=spawn("spearman",1200)
			if not first: rider=spawn("knight",1600,true)
			s.select([spear.id])
			if mode=="hold": s.command("general_toggle_stand_ground")
			elif mode=="attack":
				s.command("squad_order_attack_move")
				s.order(Vector2(1950,1700))
			var braced:=false
			for i in 60:
				s.tick(1.0/30)
				if spear.get("braced",false): braced=true
				if rider.has("stunned_until"): break
			check(braced,"brace on "+mode)
			check(rider.get("stunned_until",0.0)>s.elapsed,"spear stops rider in "+mode)
			check(hp(rider)==202 and spear.hp==1,"counterstrike once with armor, lance cancelled")
			var stopped: Vector2=rider.pos
			s.tick(1.0)
			check(rider.pos==stopped and spear.hp==1,"no movement or attacks while stunned")
			s.tick(1.5)
			check(hp(spear)==86,"after stun use ordinary melee damage")
	reset()
	var guard:=spawn("spearman",1450,true)
	guard.mode="hold"
	var siege:=spawn("mangonel",1670,true)
	var mount:=spawn("knight",1200)
	focus(mount,siege)
	s.tick(0.7)
	check(mount.has("stunned_until") and siege.hp==1,"spear intercepts a charge targeting another unit")
	check(guard.get("last_brace_at",-1)>0 and guard.get("last_brace_rider",-1)==mount.id,"only an intercepted rider earns brace credit")
	check(not guard.has("focus_hit_by") and not siege.has("focus_hit_by"),"intercept grants no cavalry focus credit")
	s.select([mount.id])
	s.order(Vector2(800,1700))
	var x: float=mount.pos.x
	s.tick(0.5)
	check(mount.pos.x==x,"new order cannot break stun")
	s.tick(1.25)
	check(mount.pos.x<x,"order given during stun resumes")
	reset()
	guard=spawn("spearman",1450,true,1820)
	guard.mode="hold"
	siege=spawn("mangonel",1670,true)
	mount=spawn("knight",1200)
	focus(mount,siege)
	s.tick(1.8)
	check(not mount.has("stunned_until") and siege.get("focus_hit_by",-1)==mount.id,"a wide flank bypasses the spear")

func interrupts() -> void:
	reset()
	var spear:=spawn("spearman",1200)
	var knight:=spawn("knight",1600,true)
	s.select([spear.id])
	s.order(Vector2(2050,1700))
	s.tick(0.9)
	check(not knight.has("stunned_until") and hp(spear)==74,"forced movement cannot brace")
	reset()
	spear=spawn("spearman",1200)
	knight=spawn("knight",1600,true)
	s.select([spear.id])
	s.order(Vector2(2050,1700))
	s.tick(0.4)
	s.command("squad_order_stop")
	s.tick(0.6)
	check(knight.has("stunned_until") and hp(spear)==110,"stopping in time protects the spear")
	reset()
	knight=spawn("knight",1200)
	spear=spawn("spearman",1600,true)
	spear.mode="hold"
	focus(knight,spear)
	s.tick(0.8)
	check(spear.get("braced",false),"guard sees incoming charge")
	s.order(Vector2(900,1700))
	s.tick(0.1)
	check(not knight.charging and not spear.braced and not knight.has("stunned_until"),"turning away cancels the charge")
	check(spear.brace_ready>s.elapsed and spear.brace_ready<=s.elapsed+Charge.BRACE_COOLDOWN,"short brace reset")
	reset()
	knight=spawn("knight",1200)
	spear=spawn("spearman",1600,true)
	spear.mode="hold"
	s.select([knight.id])
	s.order(Vector2(1800,1700))
	s.tick(2.1)
	check(not knight.get("charging",false) and not knight.has("stunned_until"),"move command carries no lance bonus or stun")
	check(knight.hp<1 and spear.hp==1,"spearman still attacks approaching units normally")
	reset()
	knight=spawn("knight",1200)
	var farm:=spawn("farm",1600,true)
	focus(knight,farm)
	s.tick(1.4)
	check(farm.hp==1 and not knight.has("charge_ready"),"torch needs its own wind-up")
	s.tick(0.6)
	check(farm.hp<1 and not knight.has("charge_ready"),"melee units torch buildings without a charge")
	reset()
	s.terrain.setup({"terrain":"mixed","water":[{"x":1400,"y":0,"w":32,"h":4200}]})
	knight=spawn("knight",1200)
	spear=spawn("spearman",1600,true)
	focus(knight,spear)
	s.tick(2)
	check(not knight.has("charge_target") and not knight.has("stunned_until") and spear.hp==1,"no charge or spearwall across water")
	reset()
	s.lethal=false
	knight=spawn("knight",1200)
	spear=spawn("spearman",1600,true)
	focus(knight,spear)
	s.tick(2)
	check(not knight.has("charge_target") and not knight.has("stunned_until"),"practice combat unchanged")

func delayed_boarding() -> void:
	reset()
	s.terrain.setup({"terrain":"mixed","water":[{"x":1800,"y":0,"w":600,"h":4200}]})
	var ship:=spawn("transport_ship",2100)
	var rider:=spawn("knight",1600)
	var spear:=spawn("spearman",1200,true)
	spear.mode="hold"
	focus(rider,spear)
	s.tick(1.25)
	check(rider.get("stunned_until",0.0)>s.elapsed,"stopped by the shoreline defender")
	var stopped: Vector2=rider.pos
	s.order(ship.pos,ship.id)
	s.tick(0.5)
	check(rider.mode=="boarding" and rider.pos==stopped,"boarding cannot bypass stun")
	s.tick(4)
	check(rider.mode=="aboard","waiting rider reaches the transport after recovery")

func screen() -> void:
	reset()
	var riders:=s._squad("knight",8,Vector2(1260,1700))
	var guards:=s._squad("spearman",4,Vector2(1580,1700),true)
	var siege:=spawn("mangonel",1740,true)
	siege.ready_at=1.0
	s.select(riders)
	s.order(siege.pos,siege.id)
	s.tick(3.5)
	check(siege.hp>0,"a spear screen delays a packed cavalry attack")
	check(guards.any(func(id):return s.units[id].has("last_brace_at")),"screen actually intercepts a charge")
	check(guards.all(func(id):return not s.units[id].has("focus_hit_by")),"bracing does not steal focus damage")
	reset()
	var spear:=spawn("spearman",1200)
	var enemy:=spawn("knight",1600,true)
	s.select([spear.id])
	s.order(Vector2(1900,1700))
	s.tick(0.7)
	s.command("squad_order_stop")
	s.tick(0.3)
	check(hp(spear)==74 and not spear.has("last_brace_at"),"too late to raise a spear after the lance connects")
	check(not enemy.has("stunned_until"),"a normal cavalry melee does not trigger a brace")
	reset()
	spear=spawn("spearman",1200)
	enemy=spawn("knight",1600,true)
	enemy.ready_at=1.0
	s.tick(0.9)
	check(not enemy.get("charging",false) and not spear.get("braced",false),"a raid warning is not a charge")
	s.tick(1.0)
	check(enemy.has("stunned_until"),"brace works after an enemy activates")

func _init() -> void:
	attacks()
	interception()
	interrupts()
	delayed_boarding()
	screen()
	print("Charge: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
