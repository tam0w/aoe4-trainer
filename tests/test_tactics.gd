extends SceneTree
## Isolated combat fixtures. No library definitions or custom scenario logic.
const Practice = preload("res://src/practice.gd")
var s := Practice.new()
var checks:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed)

func reset() -> void:
	s=Practice.new()
	s.lethal=true
	s._goal("free","","")

func spawn(kind: String,x: float,enemy:=false,y:=1700.0) -> Dictionary:
	var u: Dictionary=s.units[s._spawn(kind,Vector2(x,y),enemy)]
	if not enemy: u.mode="hold"
	return u

func kite() -> void:
	reset()
	var bow:=spawn("archer",1000,true)
	var spear:=spawn("spearman",1250)
	s.tick(0.7)
	check(bow.pos==bow.dest and spear.hp<1,"ordinary archer stands and fires")
	reset()
	s.windup=true
	bow=spawn("archer",1000,true)
	bow.kite=true
	var ally:=spawn("spearman",930,true,1790)
	ally.mode="hold"
	spear=spawn("spearman",1250)
	s.tick(0.2)
	check(bow.pos==bow.dest and spear.hp==1,"no kiting or damage before first release")
	s.tick(0.4)
	check(spear.hp<1 and bow.released_end==spear.pos,"fire first at the actual target")
	check(bow.pos.x<1000 and bow.pos.y>1700 and bow.micro_goal.x<ally.pos.x,"kite toward cover behind the friendly spear")
	var first: float=bow.released_at
	var hp: float=spear.hp
	s.tick(0.7)
	check(bow.pos.distance_to(bow.dest)<=(s.elapsed-first)*s.pace(bow.kind) and spear.hp==hp,"normal movement speed and reload")
	s.tick(1.1)
	check(bow.released_at>first+1.59 and bow.released_at<first+1.67 and spear.hp<hp,"stop to aim and fire again")
	reset()
	s.terrain.setup({"terrain":"mixed","water":[{"x":800,"y":0,"w":160,"h":4200}]})
	bow=spawn("archer",1000,true)
	bow.kite=true
	spawn("knight",1220)
	s.tick(1.2)
	check(bow.pos.x>=960 and not bow.has("micro_goal"),"shore blocks retreat")
	reset()
	bow=spawn("archer",1000)
	bow.mode="idle"
	bow.kite=true
	spear=spawn("spearman",1200,true)
	spear.mode="hold"
	s.tick(0.8)
	check(bow.pos==bow.dest,"no automatic kiting for the player")

func wounded() -> void:
	reset()
	var unit:=spawn("knight",1000,true)
	unit.raid_target=Vector2(2200,1700)
	unit.waypoint=unit.raid_target
	unit.hp=0.3
	unit.withdraw_wounded=true
	var ally:=spawn("spearman",880,true)
	ally.mode="hold"
	var enemy:=spawn("spearman",1100)
	s.tick(0.6)
	check(unit.pos.x<900 and enemy.hp==1,"injured unit breaks contact")
	check(unit.hp==0.3 and s.Combat._available(s,unit) and not unit.get("charging",false),"no healing, invulnerability or charge bonus")
	s.tick(0.5)
	check(unit.pos.x<ally.pos.x and unit.waypoint==unit.raid_target and unit.dest==Vector2(1000,1700),"cover preserves raid route")
	enemy.mode="aboard"
	s.tick(1.2)
	check(unit.pos.x>970 and not unit.has("micro_heading"),"resume raid when clear")
	reset()
	unit=spawn("spearman",1000,true)
	unit.hp=0.2
	unit.withdraw_wounded=true
	unit.ready_at=1.0
	spawn("knight",1300)
	s.tick(0.6)
	check(unit.pos==unit.dest and not unit.has("micro_goal"),"warning window prevents retreat")
	unit.stunned_until=2.0
	s.tick(0.8)
	check(unit.pos==unit.dest,"stun prevents movement")

func flank() -> void:
	reset()
	var rider:=spawn("knight",1000,true)
	var screen:=spawn("spearman",1230)
	var prey:=spawn("archer",1460)
	s.tick(0.2)
	check(rider.charging and rider.charge_target==screen.id and rider.pos.y==1700,"ordinary cavalry charges the screen")
	reset()
	rider=spawn("knight",1000,true)
	rider.flank_spears=true
	screen=spawn("spearman",1230)
	prey=spawn("archer",1460)
	s.tick(0.2)
	check(rider.pos.y!=1700 and rider.pos.distance_to(rider.dest)<=s.pace("knight")*0.2+0.01,"a real detour at walking speed")
	check(not rider.get("charging",false) and not screen.get("braced",false),"no charge or brace on first leg")
	s.tick(1.4)
	check(rider.get("charging",false) and rider.charge_target==prey.id,"new charge after rounding the screen")
	s.tick(1.1)
	check(prey.hp<1 and screen.hp==1 and not rider.has("stunned_until"),"punish an unguarded flank")
	reset()
	rider=spawn("knight",1000,true)
	rider.flank_spears=true
	screen=spawn("spearman",1230)
	prey=spawn("archer",1460)
	s.tick(0.2)
	s.select([screen.id])
	s.order(prey.pos.lerp(rider.micro_goal,0.5))
	s.tick(1.0)
	s.command("general_toggle_stand_ground")
	s.tick(1.0)
	check(rider.get("stunned_until",0.0)>s.elapsed and prey.hp==1,"a timely spear reposition intercepts the detour")
	reset()
	rider=spawn("horseman",1000,true)
	rider.flank_spears=true
	screen=spawn("spearman",1230)
	prey=spawn("archer",1460)
	s.tick(0.2)
	prey.mode="sheltered"
	s.tick(0.1)
	check(not rider.has("flank_victim") and not rider.has("micro_goal"),"abort detour when the victim disappears")
	reset()
	s.terrain.setup({"terrain":"mixed","water":[{"x":0,"y":1500,"w":4200,"h":150}]})
	rider=spawn("horseman",1000,true)
	rider.flank_spears=true
	spawn("spearman",1230)
	spawn("archer",1460)
	s.tick(0.2)
	check(rider.pos.y>1700,"use only the open bank")

func cluster() -> void:
	for enabled in [false,true]:
		reset()
		s.windup=true
		var engine:=spawn("mangonel",1000,true)
		engine.aim_clusters=enabled
		var bait:=spawn("archer",1430)
		var center:=spawn("archer",1900)
		spawn("archer",1900,false,1640)
		spawn("archer",1900,false,1760)
		s.tick(0.4)
		check(s.volleys.size()==1,"one shot per release")
		if s.volleys.is_empty(): continue
		var shot: Dictionary=s.volleys[0]
		check(shot.aim==(center.pos if enabled else bait.pos),"prefer a packed group only when enabled")
		if enabled:
			var original: Vector2=center.pos
			s.select([center.id])
			s.order(Vector2(2220,1700))
			s.tick(0.7)
			check(shot.aim==original and center.pos!=original,"cluster aim cannot track after release")
			s.tick(0.3)
			check(center.hp==1 and bait.hp==1,"a successful split dodges the shot")
	reset()
	var engine:=spawn("mangonel",1000,true)
	engine.aim_clusters=true
	var bait:=spawn("archer",1430)
	spawn("archer",1900)
	spawn("archer",1900,false,1640).mode="aboard"
	spawn("archer",1900,false,1760).ready_at=2.0
	s.tick(0.1)
	check(s.volleys[0].aim==bait.pos,"ignore passengers and unreleased units")

func _init() -> void:
	kite()
	wounded()
	flank()
	cluster()
	print("Tactics: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
