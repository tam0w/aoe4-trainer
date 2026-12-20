extends SceneTree
## These are small simulation fixtures. No changes to editor-authored scenarios.
const Practice = preload("res://src/practice.gd")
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
	s._goal("free","","")

func spawn(kind: String, x: float, enemy := false, y := 1700.0) -> Dictionary:
	var u: Dictionary=s.units[s._spawn(kind,Vector2(x,y),enemy)]
	if kind not in s.BUILDINGS: u.mode="hold"
	return u

func aim(engine: Dictionary, point: Vector2) -> void:
	s.select([engine.id])
	s.command("ability_attack_ground")
	s.order(point)

func dodge() -> void:
	reset()
	var engine:=spawn("mangonel",1000,true)
	var bow:=spawn("crossbowman",2000)
	var bystander:=spawn("archer",2000,false,1840)
	var original: Vector2=bow.pos
	s.tick(0.2)
	check(s.volleys.size()==1 and s.impacts.is_empty() and bow.hp==1,"flight delays damage")
	if s.volleys.is_empty(): return
	var flight: Dictionary=s.volleys[0]
	check(flight.aim==original and flight.origin==engine.pos and flight.rocks.size()==3,"one target area with three boulders")
	check(flight.threatened==[bow.id],"only actual victims are marked at release")
	check(flight.end>flight.start+1.0 and engine.cooldown>6,"time to dodge at long range")
	s.select([bow.id])
	s.order(original-Vector2(0,300))
	s.select([bystander.id])
	s.order(original)
	s.tick(0.8)
	check(s.volleys[0].aim==original and bow.hp==1 and bystander.hp==1,"moving target cannot steer released volley")
	s.tick(0.25)
	check(bow.hp==1 and bystander.hp==0.25,"escaping unit is safe, replacement takes the full hit")
	check(bow.get("last_dodge_launch",-1.0)==flight.start and is_equal_approx(bow.get("last_dodge_order",-1.0),0.2),"fresh movement records the launch and the response")
	check(bow.get("last_dodge_at",-1.0)==bystander.get("last_volley_hit",-2.0) and not bystander.has("last_dodge_at"),"one impact can resolve both a dodge and a hit")
	check(s.volleys.is_empty() and s.impacts.size()==1 and s.impacts[0].rocks==flight.rocks,"renderer gets exact impact locations")
	s.tick(0.6)
	check(s.impacts.is_empty() and bystander.hp==0.25,"impacts expire and cannot deal damage again")

func missed_dodges() -> void:
	reset()
	spawn("mangonel",1000,true)
	var bow:=spawn("archer",2000)
	var edge:=spawn("archer",2080)
	var safe:=spawn("archer",2070,false,1770)
	var passenger:=spawn("archer",1960)
	passenger.mode="aboard"
	s.select([bow.id])
	s.order(Vector2(2000,1000))
	s.tick(0.2)
	check(s.volleys[0].threatened==[bow.id,edge.id],"threat set includes splash, excludes passengers and anyone outside all three rocks")
	s.select([safe.id])
	s.order(Vector2(2070,2400))
	s.tick(0.85)
	s.select([edge.id])
	s.order(Vector2(2080,1000))
	s.tick(0.2)
	check(bow.hp==1 and not bow.has("last_dodge_at"),"already moving before release earns no dodge")
	check(safe.hp==1 and not safe.has("last_dodge_at"),"moving safe troops after release earns no dodge")
	check(edge.has("last_volley_hit") and not edge.has("last_dodge_at"),"late move still inside splash earns no dodge")
	reset()
	spawn("mangonel",1000,true)
	bow=spawn("archer",2000)
	var tower:=spawn("outpost",2120)
	s.tick(0.1)
	s.select([bow.id])
	s.order(tower.pos)
	s.command("general_garrison")
	s.order(tower.pos,tower.id)
	s.tick(1.2)
	check(bow.mode=="sheltered" and bow.hp==1 and not bow.has("last_dodge_at"),"a garrison saves the unit but does not count as a dodge")

func source_and_target() -> void:
	reset()
	var engine:=spawn("mangonel",1000)
	var victim:=spawn("archer",1950,true)
	var other:=spawn("archer",2030,true)
	var ally:=spawn("trader",1970)
	victim.cooldown=5.0
	other.cooldown=5.0
	s.select([engine.id])
	s.order(victim.pos,victim.id)
	s.tick(0.1)
	check(not victim.has("focused_by") and not engine.has("last_strike"),"release alone earns no credit")
	s.order(other.pos,other.id)
	s.Combat._kill(s,engine)
	s.tick(1.1)
	check(engine.hp==0 and victim.hp==0.25 and other.hp==0.75,"flight persists after retargeting and losing the engine")
	check(victim.get("focus_hit_by",-1)==engine.id and not other.has("focused_by"),"focus credit follows original victim only")
	check(ally.hp==1 and other.get("engaged",false),"splash is player damage but skips friendlies")
	reset()
	engine=spawn("mangonel",1000)
	victim=spawn("archer",1900,true)
	s.tick(0.15)
	s.select([engine.id])
	s.order(victim.pos,victim.id)
	s.tick(1)
	check(victim.hp==0.25 and not victim.get("engaged",false) and not victim.has("focus_hit_at"),"ordering after an automatic launch cannot earn credit")
	reset()
	engine=spawn("mangonel",1000)
	victim=spawn("archer",1900,true)
	other=spawn("archer",1940,true)
	s.select([engine.id])
	s.order(victim.pos,victim.id)
	s.tick(0.15)
	s.Combat._kill(s,victim)
	s.tick(1)
	check(other.hp<1 and not other.has("focused_by") and not victim.has("focused_by"),"losing the marked target leaves ordinary splash")
	reset()
	engine=spawn("mangonel",1000)
	victim=spawn("archer",1900,true)
	var future:=spawn("archer",1930,true)
	future.ready_at=3.0
	var passenger:=spawn("archer",1920,true)
	passenger.mode="aboard"
	s.tick(1.3)
	check(victim.hp<1 and future.hp==1 and passenger.hp==1,"boarding and spawn warnings keep units out of splash")

func ground_orders() -> void:
	reset()
	var engine:=spawn("mangonel",1000)
	aim(engine,Vector2(1200,1700))
	check(s.pending=="ability_attack_ground" and engine.mode=="hold","invalid close order keeps targeting active")
	s.order(Vector2(1900,1700))
	check(engine.mode=="ground" and s.pending.is_empty(),"ground order accepts empty terrain")
	s.order(Vector2(500,1700),-1,true)
	s.tick(0.2)
	check(s.volleys.size()==1 and engine.mode=="move" and engine.pos.x==1000,"queued retreat packs the engine after release")
	var incoming:=spawn("archer",1900,true)
	s.tick(1)
	check(engine.pos.x<1000,"queued movement starts after packing")
	check(incoming.hp==0.25 and not incoming.has("focused_by") and incoming.get("engaged",false),"ground shot hits a new arrival without granting focus credit")
	check(engine.get("strike_origin",Vector2.ZERO)==Vector2(1000,1700),"shot origin is independent of engine movement")
	reset()
	engine=spawn("mangonel",1000)
	aim(engine,Vector2(2150,1700))
	s.tick(0.8)
	check(s.volleys.is_empty() and engine.pos.x>1000,"engine approaches until in range")
	s.tick(0.85)
	check(s.volleys.size()==1 and engine.pos.distance_to(engine.dest)<=1024,"first volley in range")
	s.tick(6.85)
	check(s.volleys.size()==1 and engine.mode=="ground","ground fire continues after reload")
	s.command("squad_order_stop")
	s.tick(7.1)
	check(s.volleys.is_empty() and engine.mode=="idle","stop prevents another release")

func ordering() -> void:
	reset()
	spawn("mangonel",1000,true)
	var far:=spawn("archer",2000)
	s.tick(0.2)
	spawn("mangonel",2400,true)
	s.tick(0.55)
	check(far.hp==0.25 and s.volleys.size()==1 and s.volleys[0].origin.x==1000,"shorter flight can land first")
	check(s.impacts.size()==1,"first impact coexists with another projectile")
	s.setup(8,2)
	check(s.volleys.is_empty() and s.impacts.is_empty(),"restart clears all projectile state")
	reset()
	s.lethal=false
	var engine:=spawn("mangonel",1000)
	spawn("archer",1800,true)
	s.select([engine.id])
	s.command("ability_attack_ground")
	s.tick(0.1)
	check(s.volleys.is_empty() and s.pending.is_empty(),"practice combat retains its original rules")

func _init() -> void:
	dodge()
	missed_dodges()
	source_and_target()
	ground_orders()
	ordering()
	print("Mangonel volleys: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
