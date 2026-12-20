extends SceneTree

const Terrain = preload("res://src/terrain.gd")
const Sim = preload("res://src/practice.gd")
const Spec = preload("res://src/scenario_spec.gd")

var checks := 0
var failures := 0
var t := Terrain.new()

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",message)

func region(x: int,y: int,w: int,h: int) -> Dictionary:
	return {"x":x,"y":y,"w":w,"h":h}

func mixed(areas: Array) -> Dictionary:
	return {"terrain":"mixed","water":areas}

func _init() -> void:
	validation()
	route_tests()
	orders()
	spawn_and_build()
	raid()
	docks()
	separation()
	farms()
	drop_off()
	print("Terrain: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func validation() -> void:
	var d := Spec.create("Fixture","",[Spec.unit("villager",500,500)],[Spec.goal("assign","Fixture")])
	check(Spec.validate(d)=="","existing land file")
	d.terrain="mixed"
	for bad in [null,[],[null],[{"x":0,"y":0,"w":32,"h":"1"}],[region(600,50,40,10)],[region(500,4000,40,300)],[region(0,0,4200,4200)]]:
		d.water=bad
		check(Spec.validate(d)!="","reject empty, invalid or all-water mixed map")
	d.water=[region(900,0,300,4200)]
	check(Spec.validate(d)=="","valid shoreline")
	d.units.append(Spec.unit("transport_ship",550,500))
	check(Spec.validate(d)!="","reject ship on land")
	d.units[1].x=950
	d.goals[0].rule="land"
	d.goals[0].x=920
	check(Spec.validate(d)!="","reject landing in water")
	d.goals[0].x=1500
	check(Spec.validate(d)!="","landing area must touch shore")
	d.goals[0].x=1280
	check(Spec.validate(d)=="","valid landing on opposite bank")
	d.units[1].at=d.goals[0].limit
	check(Spec.validate(d)!="","transport arrives too late for landing")
	d.goals[0].rule="embark"
	check(Spec.validate(d)!="","transport arrives too late to embark")
	d.units[1].at=0
	d.goals[0].rule="land"
	d.goals[0].x=1500
	d.water.append(region(1300,0,100,4200))
	check(Spec.validate(d)!="","unconnected landing")
	d.units[0].x=930
	check(Spec.validate(d)!="","reject villagers at sea")
	d.units[0].x=500
	d.goals[0].rule="assign"
	d.units.append(Spec.unit("dock",1500,500))
	check(Spec.validate(d)!="","dock inland")
	d.units[2].x=900
	check(Spec.validate(d)=="","dock at shore")

func trip(a: Vector2,b: Vector2,water: bool,accessible: bool) -> Vector2:
	check(t.reachable(a,b)==accessible,"component connectivity")
	var u := {"pos":a}
	var done := false
	var safe := true
	for i in 4000:
		var previous: Vector2 = u.pos
		done=t.move(u,b,5.7)
		if t.is_water(u.pos)!=water or previous.distance_to(u.pos)>5.701:
			safe=false
			break
		if done: break
	check(safe,"stay on own terrain and respect movement speed")
	check(done,"arrive or stop")
	check((u.pos==b)==accessible,"only reach a connected target")
	return u.pos

func route_tests() -> void:
	t.setup(mixed([region(1000,0,200,4200)]))
	var stop := trip(Vector2(600,500),Vector2(1700,500),false,false)
	check(stop.x<1000 and stop.x>=990,"land units stop at river")
	stop=trip(Vector2(1100,500),Vector2(1700,500),true,false)
	check(stop.x<1200 and stop.x>=1190,"boats stop at shoreline")
	check(t.landing(Vector2(1100,600),Vector2(550,500))==[Vector2(1005,500),Vector2(995,500)],"near bank")
	check(t.landing(Vector2(1100,600),Vector2(2200,700))==[Vector2(1195,700),Vector2(1205,700)],"far bank")
	check(t.landing(Vector2(1100,600),Vector2(1100,900)).is_empty(),"cannot unload into water")
	t.setup(mixed([region(1000,0,200,1200),region(1000,1201,200,2999)]))
	trip(Vector2(600,500),Vector2(1700,500),false,true)
	trip(Vector2(1100,500),Vector2(1100,1700),true,false)
	t.setup(mixed([region(1000,0,200,1500),region(1200,1500,200,2700)]))
	trip(Vector2(600,500),Vector2(1700,500),false,false)
	trip(Vector2(1100,500),Vector2(1300,1700),true,false)
	t.setup(mixed([region(1000,90,200,1700),region(1000,1600,1000,200),region(1800,90,200,1700)]))
	trip(Vector2(1100,500),Vector2(1900,500),true,true)
	trip(Vector2(0,4200),Vector2(4200,0),false,true)
	trip(Vector2(1500,500),Vector2(1500,2200),false,true)
	t.setup({"terrain":"water"})
	check(t.sea and not t.mixed and t.rects.is_empty() and t.is_water(Vector2.ZERO),"all water reset")
	t.setup({})
	check(not t.is_water(Vector2.ZERO) and t.shores.is_empty(),"land reset")

func orders() -> void:
	var s := Sim.new()
	s._goal("free","","")
	s.terrain.setup(mixed([region(1000,0,200,4200)]))
	var scout := s._spawn("scout",Vector2(500,500))
	s.select([scout])
	s.order(Vector2(1350,500))
	s.order(Vector2(450,750),-1,true)
	s.tick(14)
	check(s.units[scout].pos==Vector2(450,750),"blocked waypoint advances Shift queue")
	var ship := s._spawn("galley",Vector2(1100,200))
	s.select([ship])
	s.order(Vector2(2000,200))
	s.tick(4)
	check(s.units[ship].pos.x==1195 and s.units[ship].mode=="idle","blocked ship order ends")
	s.order(Vector2(1100,2200))
	s.tick(0.3)
	s.order(Vector2(1100,100))
	s.tick(5)
	check(s.units[ship].pos==Vector2(1100,100),"override a route")
	s.setup(8,1)
	check(not s.terrain.mixed and not s.terrain.sea,"free practice resets water")

func spawn_and_build() -> void:
	var s := Sim.new()
	s.terrain.setup(mixed([region(1000,0,36,4200)]))
	var crew := s._squad("villager",8,Vector2(995,300))
	var boats := s._squad("fishing_boat",4,Vector2(1020,650))
	check(crew.all(func(id):return s.units[id].pos.x<1000),"squad cannot spawn across narrow river")
	check(boats.all(func(id):return s.terrain.is_water(s.units[id].pos)),"ship formation stays on water")
	s._goal("free","","")
	s.select(crew)
	s._place("build_house",Vector2(1400,800),false)
	check(s.units.size()==12,"no builder on far bank")
	s._place("build_house",Vector2(995,600),false)
	check(s.units.size()==12,"land building needs dry footprint")
	s._place("build_dock",Vector2(995,600),false)
	check(s.units.size()==13 and s.units[12].kind=="dock","construct dock from near bank")
	s.select([12])
	s.command("produce_galley")
	s.tick(6)
	check(s.units.size()==14 and s.units.back().kind=="galley" and s.terrain.is_water(s.units.back().pos),"dock launches onto water")
	check(crew.all(func(id):return s.units[id].pos.x<1000),"builder stays on shore")

func raid() -> void:
	var s := Sim.new()
	var enemy := Spec.unit("knight",600,1300)
	enemy.enemy=true
	enemy.tx=1800
	var d := Spec.create("Fixture","",[Spec.unit("villager",1800,1300),enemy],[Spec.goal("assign","Fixture")])
	d.merge(mixed([region(1000,0,300,4200)]))
	s.setup(100,1,true,d)
	s.tick(8)
	check(s.units[1].pos.x<1000 and s.units[1].pos.x>980,"raider stops at river")
	d.water[0].h=1400
	s.setup(100,1,true,d)
	s.tick(9)
	check(s.units[1].pos.x>1400,"raider routes around a pond")

func docks() -> void:
	var s := Sim.new()
	s._goal("free","","")
	s.terrain.setup(mixed([region(1000,0,250,4200),region(1300,0,200,4200)]))
	var dock := s._spawn("dock",Vector2(950,1400))
	var other := s._spawn("dock",Vector2(950,1600))
	var fisher := s._squad("fishing_boat",4,Vector2(1120,1650))
	var galley := s._spawn("galley",Vector2(1180,1480))
	var far := s._spawn("transport_ship",Vector2(1150,3500))
	var split := s._spawn("transport_ship",Vector2(1400,1400))
	var enemy := s._spawn("trade_ship",Vector2(1150,1450),true)
	var worker := s._spawn("villager",Vector2(940,1420))
	for id in [galley,far,split,enemy,worker]: s.units[id].hp=0.5
	s.tick(1)
	var gained: float=(s.units[galley].hp-0.5)*s.Stats.DATA.galley.hp
	check(is_equal_approx(gained,3.0),"docks repair three HP/s without stacking")
	for id in [far,split,enemy,worker]:
		check(s.units[id].hp==0.5,"docks only repair nearby allied ships on connected water")
	s.select([worker])
	check(not s.can_garrison(dock),"dock rejects villagers")
	s.command("villager_seek_shelter")
	check(not s.units[worker].has("shelter_id"),"dock excluded from seek shelter")
	s.select([galley])
	check(not s.can_garrison(dock),"dock rejects military ships")
	s.select(fisher)
	check(s.can_garrison(dock),"dock accepts fishing boats")
	s.order(s.units[dock].pos,dock)
	check(s.safety.available(s,dock)==0,"three slots reserved")
	s.tick(3)
	check(s.units[dock].get("sheltered_count",0)==3 and s.selected.size()==1,"dock capacity")
	s.select([dock])
	var keys := preload("res://src/bindings.gd").new()
	check(keys.resolve("F","dock")=="ability_unload","dock unload shortcut")
	s.command(keys.resolve("F","dock"))
	check(s.units[dock].sheltered_count==0 and fisher.all(func(i):return s.units[i].mode=="idle" and s.terrain.is_water(s.units[i].pos)),"unload fishing boats into water")
	s.right_click_garrison=false
	s.select([fisher[0]])
	check(not s.can_garrison(other),"respect right-click preference")
	s.command("general_garrison")
	check(s.can_garrison(other),"targeted dock garrison")
	s.order(s.units[other].pos,other)
	s.tick(3)
	check(s.units[fisher[0]].mode=="sheltered","garrison shortcut")
	s.Combat._kill(s,s.units[other])
	check(s.units[fisher[0]].mode=="idle" and s.terrain.is_water(s.units[fisher[0]].pos),"dock destruction ejects crew on water")

func separation() -> void:
	var s := Sim.new()
	s._goal("free","","")
	s.lethal=true
	var riders := s._squad("knight",8,Vector2(1000,2100))
	var target := s._spawn("ram",Vector2(1750,2120),true)
	s.units[target].mode="hold"
	s.select(riders)
	s.order(s.units[target].pos,target)
	s.tick(5)
	var closest := INF
	for i in riders:
		for j in riders:
			if i!=j: closest=minf(closest,s.units[i].pos.distance_to(s.units[j].pos))
	check(closest>22,"attackers spread around the same melee target")
	check(riders.all(func(id):return s.units[id].has("last_strike")),"a rear rank can get into melee range")
	check(s.units[target].pos==Vector2(1750,2120),"hold ground stays put")
	var idle := s._spawn("knight",Vector2(250,250))
	var twin := s._spawn("spearman",Vector2(250,250))
	s.tick(0.5)
	check(s.units[idle].pos==s.units[twin].pos,"idle formation gets no impulses")
	s.terrain.setup(mixed([region(255,0,250,4200)]))
	s.units[idle].engage_at=s.elapsed
	s.units[twin].pos.x=248
	preload("res://src/separation.gd").resolve(s,1.0/30)
	check(s.units[idle].pos.x<255,"combat spacing respects shore")
	s.units[idle].mode="boarding"
	s.units[twin].pos.y=253
	preload("res://src/separation.gd").resolve(s,1.0/30)
	check(s.units[idle].pos==Vector2(250,250),"boarding units keep their rendezvous")

func farms() -> void:
	var s := Sim.new()
	s._goal("free","","")
	s.terrain.setup(mixed([region(1200,0,240,4200)]))
	var farm := s._spawn("farm",Vector2(800,2000))
	var mill := s._spawn("mill",Vector2(800,2250))
	var near := s._spawn("villager",Vector2(810,2100))
	var far := s._spawn("villager",Vector2(800,1700))
	var town := s._spawn("town_center",Vector2(500,2000))
	var blocked := s._spawn("farm",Vector2(1500,2000))
	s.select([far,near])
	check(s.worker_order(farm)=="farm","farm cursor")
	s.order(s.units[farm].pos,farm)
	var worker: Dictionary=s.units[near]
	check(worker.mode=="farm" and s.units[far].mode=="idle","nearest worker assigned")
	s.select([far])
	s.order(s.units[farm].pos,farm)
	check(s.units[far].mode=="idle" and s.worker_order(farm)=="","no duplicate reservation")
	s.order(s.units[blocked].pos,blocked)
	check(s.units[far].mode=="idle" and not s.farm_occupied(blocked),"no farm across water")
	s.tick(2)
	check(worker.mode=="patrol" and worker.carrying and worker.resource=="food","farm worker gathers food")
	s.command("pick_all_idle_villagers")
	check(s.selected==[far],"farmer excluded from idle selection")
	s.select([near])
	check(s.worker_order(mill)=="deposit","mill cursor")
	s.order(s.units[mill].pos,mill)
	s.tick(2)
	check(worker.mode=="returning" and not worker.carrying,"mill receives food")
	s.tick(4)
	check(worker.mode=="patrol" and worker.carrying and s.farm_occupied(farm),"walk back to farm")
	s.command("villager_seek_shelter")
	s.tick(4)
	check(worker.mode=="sheltered" and s.farm_occupied(farm) and s.units[town].sheltered_count==1,"farm held in shelter")
	s.command("return_villagers_to_work")
	s.tick(5)
	check(worker.mode=="patrol" and worker.carrying and worker.farm_id==farm,"farming resumes")
	s.select([near])
	s.order(Vector2(500,1800))
	check(not s.farm_occupied(farm),"new assignment frees farm")
	s.select([far])
	s.order(s.units[farm].pos,farm)
	s.tick(3)
	s.Combat._kill(s,s.units[farm])
	s.tick(0.1)
	check(not s.farm_occupied(farm) and s.units[far].mode=="idle","burned farm releases worker")
	s.select([far])
	s._place("build_farm",Vector2(650,1800),false)
	var built: Dictionary=s.units.back()
	s.tick(3)
	check(built.kind=="farm" and s.farm_occupied(built.id) and s.units[far].mode=="patrol","builder starts farming")
	s.Combat._kill(s,s.units[far])
	check(not s.farm_occupied(built.id),"new worker can replace casualty")

func drop_off() -> void:
	var s := Sim.new()
	s._goal("free","","")
	s.terrain.setup(mixed([region(1200,0,80,4200)]))
	var worker: Dictionary=s.units[s._spawn("villager",Vector2(1100,2000))]
	s._direct(worker,"patrol",Vector2(1100,2020),-1,false)
	var mine := s._spawn("mining_camp",Vector2(950,2000))
	var lumber := s._spawn("lumber_camp",Vector2(1100,2200))
	s._spawn("town_center",Vector2(1350,2000))
	s._spawn("town_center",Vector2(500,2000))
	s.tick(0.1)
	s.select([worker.id])
	check(worker.resource=="ore" and s.worker_order(mine)=="deposit","gatherer infers load from camp")
	s.order(s.units[lumber].pos,lumber)
	check(worker.carrying and worker.mode=="patrol","wood camp refuses ore")
	var keys := preload("res://src/bindings.gd").new()
	check(keys.resolve("X","villager")=="villager_drop_off","drop-off command card")
	s.command(keys.resolve("X","villager"))
	check(worker.mode=="deposit" and worker.target==mine,"nearest compatible camp")
	s.tick(1.25)
	check(not worker.carrying and worker.mode=="returning","drop-off command resumes job")
	s.tick(3)
	check(worker.mode=="patrol" and worker.carrying,"returned worker gathers")
	s.order(s.units[mine].pos,mine)
	s.Combat._kill(s,s.units[mine])
	s.tick(0.1)
	check(worker.carrying,"destroyed target cannot receive ore")
	s.tick(4)
	s.command("villager_drop_off")
	check(worker.mode=="deposit" and worker.dest==Vector2(500,2000),"ignore closer camp across water")
	s.order(Vector2(810,1880),-1,true)
	s.tick(10)
	check(worker.mode=="idle" and worker.pos==Vector2(810,1880),"Shift move overrides automatic return")
	worker.carrying=true
	worker.resource="wood"
	s.order(s.units[lumber].pos,lumber)
	s.tick(5)
	check(worker.mode=="idle" and not worker.carrying,"lumber camp receives wood")
	var path:="res://.tools/Titus.rkp"
	if FileAccess.file_exists(path):
		var sample:=FileAccess.get_file_as_string(path)
		check(keys.import_text(sample)=="" and not keys.entries.villager_drop_off.is_empty(),"Grid drop-off hotkey")
		check(keys.import_text(sample.replace("fullyRemappable = false","fullyRemappable = true"))=="" and keys.resolve("X","villager")=="villager_drop_off","named drop-off hotkey")
