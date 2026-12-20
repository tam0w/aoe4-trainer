extends SceneTree
## Exercise transport micro in a free-practice sandbox without a scenario file.
const Practice = preload("res://src/practice.gd")
const Arena = preload("res://src/arena.gd")
const Bindings = preload("res://src/bindings.gd")
const WEST := Vector2(1510,2100)
const WATER := Vector2(2100,2100)
const EAST := Vector2(2600,2100)
var s := Practice.new()
var keys := Bindings.new()
var failures := 0
var checks := 0
var ship: Dictionary

func check(ok: bool,msg: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",msg)

func reset() -> void:
	s.setup(8,31)
	s.units.clear()
	s.groups.clear()
	s.select([])
	s.terrain.setup({"terrain":"mixed","water":[{"x":1800,"y":0,"w":600,"h":4200}]})
	ship=s.units[s._spawn("transport_ship",WATER)]
	s.lethal=true

func _init() -> void:
	crossing()
	queueing()
	overrides()
	capacity()
	interrupted_pickup()
	hostiles()
	bindings()
	print("Transport: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func crossing() -> void:
	reset()
	var squad: Array=[]
	for kind in ["spearman","monk","villager","knight","bombard"]:
		squad.append(s._spawn(kind,WEST+Vector2(0,28*squad.size())))
	s.select(squad)
	s.command("hkgroup_set1")
	s.select([ship.id])
	s.command("hkgroup_set2")
	s.command("ability_unload")
	check(s.pending=="","empty ship cannot target a landing")
	s.command("hkgroup_select1")
	var a:=Arena.new()
	a.sim=s
	check(a.order_glyph(ship.id)=="garrison","boarding cursor for eligible land units")
	a.send_order(WATER,ship.id,false)
	check(a.order_icon=="garrison" and ship.mode=="loading","boarding pulse and ship approaches shore")
	s.tick(0.5)
	check(ship.pos.x<2100 and ship.pos.x>=1800,"vessel stays in channel")
	check(squad.all(func(id):return s.units[id].pos.x<1800 and s.units[id].mode=="boarding"),"no instant teleport to ship")
	s.tick(5.0)
	check(squad.all(func(id):return s.units[id].mode=="aboard" and s.units[id].carrier==ship.id),"all arm types board")
	check(s.selected.is_empty() and s.groups[1]==squad,"boarding clears selection and preserves groups")
	s.command("pick_all_villagers")
	s.command("hkgroup_select1")
	s.select(squad)
	check(s.selected.is_empty(),"passengers unselectable by hotkey, group or explicit selection")
	s.command("hkgroup_select2")
	check(s.context()=="transport_ship","ship selection has unload command card")
	s.order(EAST)
	s.tick(4)
	check(ship.pos.x<2400 and ship.pos.x>2390 and squad.all(func(id):return s.units[id].pos==ship.pos),"regular move stops at beach with passengers still aboard")
	s.command(keys.resolve("F",s.context()))
	check(s.pending=="ability_unload" and a.order_glyph(-1)=="route","F targets a landing")
	s.order(WATER)
	check(s.pending=="ability_unload" and s.Transport.carries(ship)==5,"invalid water click leaves targeting active")
	s.command("escape")
	check(s.pending=="" and s.selected==[ship.id],"cancel preserves ship selection")
	s.command("ability_unload")
	s.order(EAST)
	s.tick(3.0)
	check(s.Transport.carries(ship)==0 and s.terrain.is_water(ship.pos),"ship remains in water after unloading")
	for id in squad:
		var u: Dictionary=s.units[id]
		check(u.get("landed",false) and u.last_carrier==ship.id and u.landing_point.x>=2400 and u.landing_point.x<2410,"landfall recorded on requested bank")
		check(not s.terrain.is_water(u.pos) and u.pos.distance_to(EAST)<120,"disembarked unit walks inland")
	s.command("hkgroup_select1")
	check(s.selected==squad,"group restored after unloading")
	a.field.free()
	a.free()

func queueing() -> void:
	reset()
	var v: Dictionary=s.units[s._spawn("villager",WEST)]
	s.select([v.id])
	s.order(WEST+Vector2(0,160))
	s.order(ship.pos,ship.id,true)
	s.order(EAST+Vector2(100,100),-1,true)
	check(v.mode=="move" and v.path.size()==2 and ship.mode=="idle","Shift defers boarding until prior order finishes")
	s.tick(1.7)
	check(ship.mode=="loading","ship meets queued boarding party")
	s.select([ship.id])
	s.command(keys.resolve("Shift+F",s.context()),true)
	s.order(EAST,-1,true)
	check(ship.mode=="loading" and ship.path.size()==1,"Shift landing waits for boarding")
	s.tick(10.0)
	check(v.get("landed",false) and v.pos==EAST+Vector2(100,100),"passenger continues queued march after landing")
	reset()
	var squad:=s._squad("archer",5,WEST)
	s.select(squad)
	s.order(ship.pos,ship.id)
	s.select([ship.id])
	s.command("ability_unload")
	s.order(Vector2(2405,2100))
	check(ship.mode=="loading" and ship.path.size()==1,"immediate landing request waits for passengers")
	s.tick(9)
	var spots: Array=[]
	for i in squad:
		var point: Vector2=s.units[i].pos
		if point.x>=2400 and point not in spots: spots.append(point)
	check(spots.size()==5,"waterline click fans the group along the bank")
	reset()
	var rider: Dictionary=s.units[s._spawn("knight",WEST)]
	s.select([rider.id])
	s.order(ship.pos,ship.id)
	s.select([ship.id])
	s.command("ability_unload")
	s.order(WEST)
	s.command("ability_unload")
	s.order(EAST)
	s.tick(9)
	check(rider.pos==EAST,"changing a landing before pickup replaces the earlier destination")
	s.select([rider.id])
	s.order(ship.pos,ship.id)
	s.select([ship.id])
	s.command("ability_unload")
	s.Combat._kill(s,rider)
	s.tick(0.1)
	s.order(WEST)
	check(s.pending=="" and s.feedback=="No units aboard","losing the boarding party cancels a stale targeting prompt")

func overrides() -> void:
	reset()
	var monk: Dictionary=s.units[s._spawn("monk",WEST)]
	s.select([monk.id])
	s.command("general_garrison")
	s.order(ship.pos,ship.id)
	s.command("squad_order_stop")
	s.tick(0.1)
	check(ship.mode=="idle" and s.Transport.spaces(s,ship)==16,"stop releases reservation and ship")
	s.order(ship.pos,ship.id)
	s.select([ship.id])
	s.order(WATER+Vector2(0,50))
	s.tick(4.0)
	check(monk.mode=="idle" and s.Transport.carries(ship)==0,"sailing away cancels pending pickup")
	s.select([monk.id])
	s.order(ship.pos,ship.id)
	s.tick(4.0)
	s.select([ship.id])
	s.command("ability_unload")
	s.order(EAST)
	s.tick(0.2)
	s.command("squad_order_stop")
	s.tick(4.0)
	check(monk.mode=="aboard" and ship.mode=="idle","stop cancels landing without unloading at sea")
	s.terrain.setup({"terrain":"mixed","water":[{"x":1800,"y":0,"w":600,"h":4200},{"x":2700,"y":0,"w":300,"h":4200}]})
	s.command("ability_unload")
	s.order(Vector2(3500,2100))
	check(ship.mode=="idle" and s.pending=="ability_unload","unreachable bank rejected")
	s.order(WEST)
	s.tick(4)
	check(monk.mode=="idle" and monk.pos==WEST,"retry returns to reachable bank")

func capacity() -> void:
	reset()
	var squad:=s._squad("spearman",17,WEST)
	s.select(squad)
	s.order(ship.pos,ship.id)
	check(s.Transport.spaces(s,ship)==0 and s.units[squad.back()].mode=="idle","capacity includes reservations")
	s.tick(6)
	check(s.Transport.carries(ship)==16 and s.selected==[squad.back()],"one left behind, sixteen aboard")
	s.order(ship.pos,ship.id)
	check(s.feedback=="Transport full","extra passenger receives feedback")
	s.order(WEST+Vector2(0,90))
	s.order(ship.pos,ship.id,true)
	s.order(WEST+Vector2(0,180),-1,true)
	s.tick(4)
	check(s.units[squad.back()].pos==WEST+Vector2(0,180),"failed queued embark preserves following orders")

func interrupted_pickup() -> void:
	reset()
	var v: Dictionary=s.units[s._spawn("villager",Vector2(1745,2100))]
	var tower: Dictionary=s.units[s._spawn("outpost",v.pos)]
	s.select([v.id])
	s.order(ship.pos,ship.id)
	s.order(tower.pos,tower.id)
	s.tick(0.1)
	check(v.mode=="sheltered" and s.Transport.spaces(s,ship)==16,"seeking shelter releases a boarding reservation")
	var replacements:=s._squad("spearman",16,Vector2(300,2100))
	s.select(replacements)
	s.order(ship.pos,ship.id)
	s.command("return_villagers_to_work")
	s.tick(0.25)
	check(s.Transport.spaces(s,ship)==0 and v.mode=="idle","returning worker cannot reclaim an occupied seat")
	s.tick(19)
	check(s.Transport.carries(ship)==16 and v.mode=="idle" and replacements.all(func(id): return s.units[id].mode=="aboard"),"full ship leaves the late passenger behind")

func hostiles() -> void:
	reset()
	var v: Dictionary=s.units[s._spawn("knight",WEST)]
	s.select([v.id])
	s.command("hkgroup_set1")
	s.order(WATER,ship.id)
	s.tick(3)
	var attacker: Dictionary=s.units[s._spawn("galley",ship.pos+Vector2(120,0),true)]
	s.tick(0.1)
	check(ship.hp==1 and v.hp==1,"galley must finish taking aim")
	s.tick(0.1)
	check(v.hp==1 and ship.hp<1 and attacker.hp==1,"ship takes fire while passengers cannot attack or be targeted")
	ship.hp=0.001
	s.tick(1.5)
	check(ship.hp==0 and v.hp==0 and v.withdrawn and s.Transport.carries(ship)==0,"sinking kills passengers")
	s.command("hkgroup_select1")
	check(s.groups[1].is_empty() and s.selected.is_empty(),"lost passengers never reappear through group recall")
	reset()
	ship.hp=0.001
	s._spawn("galley",WATER+Vector2(90,0),true)
	var id:=s._spawn("archer",WEST)
	s.select([id])
	s.order(WATER,ship.id)
	s.tick(0.2)
	check(ship.hp==0 and s.units[id].hp>0 and s.units[id].mode=="idle","troops on shore survive destruction during approach")

func bindings() -> void:
	check(keys.resolve("F","army")=="general_garrison","army can target transport")
	check(keys.resolve("F","villager")=="general_garrison","workers can target transport")
	check(keys.resolve("F","town_center")=="ability_unload","buildings share unload shortcut")
	check(keys.resolve("D","outpost")=="ability_return_to_work","selected building can restore workers")
	keys.entries.ability_unload=["Y"]
	check(keys.resolve("Y","transport_ship")=="ability_unload" and keys.resolve("F","transport_ship")=="","remap applies to transport")
	keys.entries.ability_unload=["S"]
	check(keys.conflict("squad_order_stop")!="","conflicts include shared ship orders")
	var path:="res://.tools/Titus.rkp"
	if not FileAccess.file_exists(path): return
	var source:=FileAccess.get_file_as_string(path)
	for profile in [source,source.replace("fullyRemappable = false","fullyRemappable = true")]:
		check(keys.import_text(profile)=="","import hotkey profile")
		for cmd in ["ability_unload","ability_return_to_work","general_garrison"]:
			check(not keys.entries[cmd].is_empty(),"imported "+cmd)
