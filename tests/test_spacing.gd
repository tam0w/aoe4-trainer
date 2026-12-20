extends SceneTree
const Sim = preload("res://src/practice.gd")
const Spacing = preload("res://src/spacing.gd")
const Separation = preload("res://src/separation.gd")
var checks:=0
var failures:=0

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",message)

func world():
	var s=Sim.new()
	s._goal("free","","")
	s.lethal=true
	return s

func bounds(s, ids: Array) -> Rect2:
	var r:=Rect2(s.units[ids[0]].dest,Vector2.ZERO)
	for id in ids: r=r.expand(s.units[id].dest)
	return r

func closest(s, ids: Array, field: String) -> float:
	var best:=INF
	for a in ids:
		for b in ids:
			if a>=b: continue
			best=minf(best,s.units[a][field].distance_to(s.units[b][field]))
	return best

func formations() -> void:
	var s=world()
	var ids: Array=[]
	for i in 5: ids.append(s._spawn("knight",Vector2(1800,2200-i*50)))
	s.select(ids)
	s.order(Vector2(2300,2100))
	var line:=bounds(s,ids)
	check(line.size.x<0.1 and line.size.y>=160,"eastward march forms a front across travel")
	check(line.get_center().distance_to(Vector2(2300,2100))<0.1,"formation centered on the order")
	for i in 4:
		check(s.units[i].dest.y>s.units[i+1].dest.y,"preserve flank order")
	ids.reverse()
	var same:=Spacing.targets(s,ids,Vector2(2300,2100),false)
	check(ids.all(func(id): return same[id]==s.units[id].dest),"selection order does not cross paths")
	s.command("toggle_formation_spread")
	s.order(Vector2(2300,2100))
	check(bounds(s,ids).size.y>line.size.y*1.75,"spread increases separation")
	s.command("toggle_formation_wedge")
	s.order(Vector2(2300,2100))
	var tip:=bounds(s,ids).end.x
	check(ids.filter(func(id): return s.units[id].dest.x==tip).size()==1,"wedge has one forward tip")
	s.tick(6)
	check(ids.all(func(id): return s.units[id].mode=="idle"),"all slots reached")
	check(closest(s,ids,"pos")>=43.9,"no overlap in the wedge")
	s.command("toggle_formation_line")
	s.order(Vector2(2500,2100))
	s.order(Vector2(2500,2700),-1,true)
	check(ids.all(func(id): return s.units[id].path.size()==1 and absf(s.units[id].path[0][1].y-2700)<0.1),"queued turn uses preceding waypoint")
	s.tick(8)
	check(ids.all(func(id):return s.units[id].mode=="idle" and absf(s.units[id].pos.y-2700)<0.1),"shift queue survives spacing")
	var corner:=Vector2.ZERO
	s.order(corner)
	check(closest(s,ids,"dest")>=43.9 and ids.all(func(id):return s.units[id].dest.x>=0 and s.units[id].dest.y>=0),"corner translates formation without stacking")
	check(ids.all(func(id):return s.units[id].order_point==corner),"measure intent at original click")

func coast() -> void:
	var s=world()
	s.terrain.setup({"terrain":"mixed","water":[{"x":1800,"y":0,"w":40,"h":4200}]})
	var group: Array=s._squad("archer",10,Vector2(1480,1600))
	var remote: Array=s._squad("knight",4,Vector2(2160,1600))
	var boats: Array=s._squad("galley",5,Vector2(1820,1040))
	s.select(group+remote+boats)
	s.order(Vector2(1980,1600))
	check(closest(s,group,"dest")>=38.9,"slots on the near bank remain distinct")
	check(closest(s,boats,"dest")>=63.9,"a narrow channel accommodates one file")
	check(closest(s,remote,"dest")>=43.9,"troops across the river form up separately")
	var safe:=true
	for frame in 240:
		s.tick(1.0/30)
		for id in group: safe=safe and s.units[id].pos.x<1800
		for id in remote: safe=safe and s.units[id].pos.x>=1840
		for id in boats: safe=safe and s.terrain.is_water(s.units[id].pos)
	check(safe,"moving troops and ships stay on their bank or in the channel")
	check(s.units.all(func(u):return u.mode=="idle"),"shoreline orders finish")
	check(closest(s,group,"pos")>=38.9 and closest(s,boats,"pos")>=63.9,"arrivals do not stack")

func crossing() -> void:
	var s=world()
	var lead: Dictionary=s.units[s._spawn("knight",Vector2(1300,1200))]
	var post: Dictionary=s.units[s._spawn("spearman",Vector2(1600,1200))]
	post.mode="hold"
	s.select([lead.id])
	s.order(Vector2(1900,1200))
	var minimum:=INF
	var fastest:=0.0
	for frame in 120:
		var previous: Vector2=lead.pos
		s.tick(1.0/30)
		fastest=maxf(fastest,lead.pos.distance_to(previous))
		minimum=minf(minimum,lead.pos.distance_to(post.pos))
	check(minimum>=28,"march sidesteps an occupied post (%f)"%minimum)
	check(fastest<=s.pace("knight")/30+0.01,"steering respects movement speed")
	check(post.pos==Vector2(1600,1200),"hold ground cannot be nudged aside")
	check(lead.pos==Vector2(1900,1200) and lead.mode=="idle","sidestep resumes direct order")
	lead.pos=post.pos
	lead.engage_at=s.elapsed
	lead.stunned_until=s.elapsed+1
	Separation.resolve(s,1.0/30)
	check(lead.pos==post.pos,"stun pins a unit")
	lead.stunned_until=0
	lead.braced=true
	Separation.resolve(s,1.0/30)
	check(lead.pos==post.pos,"brace pins a unit")

func destinations() -> void:
	var s=world()
	var post: int=s._spawn("spearman",Vector2(2100,2100))
	s.units[post].mode="hold"
	var first: Array=s._squad("knight",5,Vector2(1500,2100))
	var next: Array=s._squad("knight",5,Vector2(2700,2100))
	for group in [first,next]:
		s.select(group)
		s.order(s.units[post].pos)
	var all: Array=first+next+[post]
	check(closest(s,all,"dest")>=43.9,"independently issued orders share available space")
	s.tick(6)
	check(closest(s,all,"pos")>=43.9,"two groups settle around a guard")
	check(s.units.all(func(u):return u.mode in ["idle","hold"]),"converging moves finish")

func dense() -> void:
	var s=world()
	var army: Array=[]
	for i in 120:
		var p:=Vector2(400+60*(i%12),1500+floorf(i/12.0)*60)
		army.append(s._spawn("knight" if i%2 else "archer",p))
	s.select(army)
	for style in ["line","wedge","spread"]:
		s.command("toggle_formation_"+style)
		s.order(Vector2(3800,4100))
		check(closest(s,army,"dest")>=43.9,"120 mixed troops fit near an edge in "+style)
	s.tick(0.3)
	check(s.units.all(func(u):return u.mode=="move" and u.pos.is_finite()),"large group advances")

func reform() -> void:
	var s=world()
	var ids: Array=[]
	for i in 5: ids.append(s._spawn("archer",Vector2(1600,1200+39*i)))
	s.select(ids)
	s.command("toggle_formation_spread")
	check(bounds(s,ids).size.y>280 and bounds(s,ids).size.x<1,"spread hotkey immediately fans out a stationary line")
	check(ids.all(func(id):return not s.units[id].has("order_time")),"reforming does not fake an explicit move")
	s.tick(1.2)
	check(closest(s,ids,"pos")>=74,"wider spacing achieved without a second click")
	s.order(Vector2(800,1200))
	s.order(Vector2(800,1700),-1,true)
	s.tick(0.4)
	var queued: Array=s.units[ids[0]].path.duplicate(true)
	s.command("toggle_formation_line")
	check(bounds(s,ids).get_center().distance_to(Vector2(800,1200))<0.1,"reforming while retreating keeps moving away")
	check(s.units[ids[0]].path==queued,"reforming preserves the next waypoint")
	s.command("general_toggle_stand_ground")
	s.command("toggle_formation_wedge")
	check(ids.all(func(id):return s.units[id].mode=="hold" and s.units[id].pos==s.units[id].dest),"hold position overrides formation")
	var victim: int=s._spawn("ram",Vector2(1900,1300),true)
	s.order(s.units[victim].pos,victim)
	s.command("toggle_formation_spread")
	check(ids.all(func(id):return s.units[id].mode=="focus" and s.units[id].target==victim),"hotkey keeps a direct target")

func mixed_march() -> void:
	var s=world()
	var horse: int=s._spawn("horseman",Vector2(800,1500))
	var ram: int=s._spawn("ram",Vector2(800,1554))
	var remote: int=s._spawn("horseman",Vector2(800,2600))
	s.select([horse,ram,remote])
	s.order(Vector2(2900,1750))
	s.tick(1)
	var rider: Dictionary=s.units[horse]
	var engine: Dictionary=s.units[ram]
	check(absf(rider.pos.distance_to(Vector2(800,1500))-s.pace("ram"))<1.0,"screen matches the ram")
	check(s.units[remote].pos.distance_to(Vector2(800,2600))>220,"distant troops close at their own speed")
	s.select([horse])
	s.order(Vector2(3600,1500),-1,true)
	check(rider.march==engine.march,"queued breakaway waits for the current leg")
	s.order(Vector2(3200,1500))
	var start: Vector2=rider.pos
	s.tick(0.5)
	check(rider.pos.distance_to(start)>115,"detached cavalry resumes full speed")
	s.select([horse,ram])
	s.order(Vector2(2800,1600))
	s.tick(0.2)
	s.Combat._kill(s,engine)
	start=rider.pos
	s.tick(0.5)
	check(rider.pos.distance_to(start)>115,"loss of slowest member releases escort")
	s=world()
	horse=s._spawn("knight",Vector2(800,1500))
	ram=s._spawn("ram",Vector2(800,1554))
	s.select([horse,ram])
	s.order(Vector2(900,1527))
	s.order(Vector2(2100,1527),-1,true)
	s.tick(2)
	check(absf(s.units[horse].pos.x-s.units[ram].pos.x)<5,"queued formation remains together")
	s.select([ram])
	s.command("squad_order_stop")
	s.tick(0.5)
	check(s.units[horse].pos.x-s.units[ram].pos.x>95,"stopping siege frees remaining riders")

func _init() -> void:
	mixed_march()
	formations()
	coast()
	crossing()
	destinations()
	dense()
	reform()
	print("Spacing: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
