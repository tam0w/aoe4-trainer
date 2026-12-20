extends SceneTree
## Isolated mechanics fixtures, separate from the scenario library.
const Practice = preload("res://src/practice.gd")
var s := Practice.new()
var checks:=0
var failures:=0

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	print("FAIL ",message," at ",s.elapsed)

func reset() -> void:
	s=Practice.new()
	s.lethal=true
	s._goal("free","","")

func spawn(kind: String,x: float,enemy:=false,y:=1700.0) -> Dictionary:
	return s.units[s._spawn(kind,Vector2(x,y),enemy)]

func command(u: Dictionary,v: Dictionary) -> void:
	s.select([u.id])
	s.order(v.pos,v.id)

func defenses() -> void:
	reset()
	var enemy:=spawn("town_center",2900,true)
	var town:=spawn("town_center",1000)
	var other:=spawn("town_center",1300)
	check(enemy.stat_kind=="capital_town_center" and town.stat_kind=="capital_town_center","capital is per side")
	check(s.safety.capacity(s,town.id)==15 and s.safety.capacity(s,other.id)==8,"correct capacity")
	var near:=spawn("knight",1640,true)
	var far:=spawn("knight",1760,true)
	near.mode="hold"
	far.mode="hold"
	s.tick(0.1)
	check(is_equal_approx(near.hp,1.0-4.0/230.0) and far.hp==1,"one capital arrow after armor, empty secondary is silent")
	check(s.Combat.threat_range(s,other)==0 and s.Combat.threat_range(s,town)==1024,"live coverage")
	command(town,far)
	s.tick(2)
	check(is_equal_approx(far.hp,1.0-4.0/230.0) and far.focus_hit_by==town.id,"manually redirect arrows")
	var vill:=spawn("villager",1300)
	command(vill,other)
	s.tick(0.2)
	check(other.sheltered_count==1 and s.Combat.threat_range(s,other)==768,"occupied secondary opens fire")
	check(is_equal_approx(near.hp,1.0-6.0/230.0),"garrison reduced by armor")
	s.select([town.id])
	s.command("ability_return_to_work")
	check(vill.mode=="sheltered","local work order affects selected buildings only")
	s.select([other.id])
	s.command("ability_return_to_work")
	check(vill.mode=="returning" and s.Combat.threat_range(s,other)==0,"last worker leaves, volley stops")
	reset()
	var tower:=spawn("outpost",1300)
	var knight:=spawn("knight",1500)
	var raider:=spawn("spearman",1970,true)
	raider.mode="hold"
	s.select([knight.id])
	s.command("general_garrison")
	check(s.can_garrison(tower.id),"Garrison can send cavalry into a tower")
	s.order(tower.pos,tower.id)
	s.tick(1.1)
	check(knight.mode=="sheltered" and tower.sheltered_count==1 and not s.selected.size(),"arrived inside tower")
	check(raider.hp<1 and raider.garrison_hit_by==tower.id,"garrison arrow fired")
	s.command("return_villagers_to_work")
	check(knight.mode=="sheltered","global worker command leaves cavalry inside")
	s.select([tower.id])
	check(s.context()=="outpost","tower context")
	s.command("ability_unload")
	check(knight.mode=="idle" and knight.pos!=tower.pos and tower.sheltered_count==0,"military can leave tower")
	reset()
	var keep:=spawn("keep",1600,true)
	var outside:=spawn("archer",560)
	s.tick(0.1)
	check(outside.hp==1.0,"outside eight tiles")
	outside.pos.x=600
	outside.dest=outside.pos
	s.tick(0.1)
	check(outside.hp<1.0 and keep.shot_end==outside.pos,"keep fires without a garrison")
	s.tick(4)
	check(outside.hp==0 and not s.selected.has(outside.id),"keep kills exposed units")

func targets() -> void:
	reset()
	var spearman:=spawn("spearman",1770,true)
	var siege:=spawn("mangonel",1890,true)
	var crossbow:=spawn("crossbowman",1420)
	siege.hp=0.08
	s.select([crossbow.id])
	s.order(siege.pos,siege.id)
	s.order(Vector2(880,1700),-1,true)
	s.tick(0.1)
	check(siege.hp==0 and spearman.hp==1.0 and siege.focus_hit_by==crossbow.id,"focus bypasses nearer unit")
	check(siege.last_hit_by==crossbow.id and crossbow.last_strike>0 and crossbow.strike_origin.x==1420,"strike metadata")
	check(crossbow.mode=="move" and crossbow.pos.x<1420,"queued withdrawal after kill")
	reset()
	var ram:=spawn("ram",1430)
	var post:=spawn("outpost",1490,true)
	var escort:=spawn("spearman",1440,true)
	command(ram,post)
	s.tick(0.6)
	check(post.hp==1,"ram must finish its swing")
	s.tick(0.1)
	check(is_equal_approx(post.hp,1.0-200.0/750) and escort.hp==1.0,"ram damages buildings only")
	reset()
	var archer:=spawn("archer",1650)
	var worker:=spawn("villager",1690)
	var guard:=spawn("knight",1840,true)
	s.select([archer.id])
	s.command("hkgroup_set1")
	archer.hp=0.02
	worker.hp=0.02
	s.tick(3.5)
	check(archer.hp==0 and s.selected.is_empty() and s.groups[1].is_empty(),"death removes pointer and group selection")
	check(worker.hp==0 and guard.pos==guard.dest,"guard returns to its post")
	reset()
	var knight:=spawn("knight",1250)
	var foe:=spawn("archer",1660,true)
	foe.mode="hold"
	s.select([knight.id])
	s.command("general_toggle_stand_ground")
	s.tick(1)
	check(knight.pos.x==1250 and knight.hp<1.0,"hold ground prevents pursuit")
	s.command("squad_order_attack_move")
	s.order(Vector2(2300,1700))
	s.tick(9)
	check(foe.hp==0 and knight.pos.x>1900 and not foe.has("focus_hit_by"),"attack move clears enemies and resumes route without focus credit")

func raiding() -> void:
	reset()
	var worker:=spawn("villager",1550,true)
	var tower:=spawn("outpost",1870,true)
	var knight:=spawn("knight",1300)
	knight.mode="hold"
	s.tick(0.5)
	check(worker.mode=="escaping" and worker.pos.x>1550,"workers flee an approaching army")
	s.tick(2)
	check(worker.mode=="sheltered" and knight.hp<1 and tower.sheltered_count==1,"workers make an empty tower dangerous")
	command(knight,worker)
	s.tick(0.1)
	check(knight.mode!="focus" and worker.hp==1.0,"inaccessible target clears focus without taking damage")
	s.select([knight.id])
	s.order(Vector2(500,1700))
	s.tick(7)
	check(worker.mode=="idle" and worker.pos.x==1550 and tower.sheltered_count==0,"workers return to camp after threat passes")
	reset()
	var tower2:=spawn("outpost",1600)
	var crew:=spawn("villager",1600)
	command(crew,tower2)
	s.tick(0.1)
	tower2.hp=0.02
	var bombard:=spawn("bombard",2480,true)
	s.tick(0.6)
	check(tower2.hp==0 and crew.mode!="sheltered" and not crew.has("shelter_id"),"destruction ejects survivors")
	check(bombard.cooldown>0 and not s.safety.is_shelter(s,tower2.id),"destroyed tower cannot accept villagers")
	reset()
	var rider:=spawn("horseman",2600,true)
	rider.raid_target=Vector2(900,1700)
	rider.waypoint=rider.raid_target
	rider.hp=0.25
	var victim:=spawn("villager",1580)
	victim.hp=0.1
	s.tick(6)
	check(victim.hp==0 and rider.pos.x<1500 and rider.hp==0.25,"lethal raids continue down their route below sparring threshold")

func formations() -> void:
	reset()
	var siege:=spawn("mangonel",1200,true)
	var close:=spawn("archer",1400)
	var packed:=spawn("archer",1900)
	var nearby:=spawn("archer",1980)
	var spread:=spawn("archer",2050)
	for u in [close,packed,nearby,spread]: u.mode="hold"
	s.tick(0.1)
	check(siege.cooldown>6,"volley has a reload cost")
	check(packed.hp==1 and s.volleys.size()==1,"no damage at release")
	s.tick(1.5)
	check(close.hp==1 and packed.hp<nearby.hp and nearby.hp<spread.hp and spread.hp==1,"minimum range, splash and spacing")
	reset()
	var tower:=spawn("outpost",1780,true)
	tower.occupants=5
	var target:=spawn("knight",1240)
	target.mode="hold"
	s.tick(0.1)
	check(is_equal_approx(target.hp,1.0-10.0/230.0) and s.safety.available(s,tower.id,true)==0,"starting tower crew and reservation limit")
	s.tick(3)
	check(is_equal_approx(target.hp,1.0-10.0/230.0),"tower waits for reload")
	s.tick(1)
	check(is_equal_approx(target.hp,1.0-20.0/230.0),"tower second volley")

func support() -> void:
	reset()
	var farmer:=spawn("villager",1250)
	var tower:=spawn("outpost",1550)
	tower.hp=0.8
	s.select([farmer.id])
	check(s.support_order(tower.id)=="repair","damaged outpost defaults to repair")
	s.command("general_garrison")
	check(s.support_order(tower.id)=="" and s.can_garrison(tower.id),"explicit garrison overrides repair")
	s.cancel()
	s.command("villager_repair")
	s.order(farmer.pos,farmer.id)
	check(s.pending=="villager_repair","invalid click keeps repair targeting")
	s.order(tower.pos,tower.id)
	s.order(Vector2(1800,1700),-1,true)
	s.tick(0.5)
	check(tower.hp==0.8 and farmer.mode=="repair","villager walks up before repairs")
	s.tick(2)
	check(tower.hp>0.8 and tower.hp<0.9,"building repairs apply over time")
	s.tick(6)
	check(tower.hp==1 and farmer.mode=="move","queued order after repairing")
	reset()
	var ram:=spawn("ram",1200)
	ram.hp=0.5
	farmer=spawn("villager",1180)
	command(farmer,ram)
	s.tick(1)
	check(is_equal_approx(ram.hp,0.5+4.0/410.0),"siege repair rate differs from buildings")
	var monk:=spawn("monk",1400)
	var hurt:=spawn("knight",1600)
	hurt.hp=0.5
	s.tick(1)
	check(is_equal_approx(hurt.hp,0.5+7.0/230.0),"idle monks heal nearby troops")
	s.select([monk.id])
	check(s.context()=="monk" and s.support_order(ram.id)=="" and s.support_order(hurt.id)=="heal","healing excludes siege")
	s.command("ability_toggle_auto_heal")
	var saved: float=hurt.hp
	s.tick(0.5)
	check(hurt.hp==saved and not monk.auto_heal,"auto-heal can be disabled")
	hurt.in_combat_until=s.elapsed+2
	s.command("ability_heal")
	s.order(hurt.pos,hurt.id)
	s.tick(1)
	check(is_equal_approx(hurt.hp,saved+3.5/230.0),"manual healing at half speed in combat")
	s.command("squad_order_stop")
	s.tick(0.5)
	check(monk.mode=="idle" and is_equal_approx(hurt.hp,saved+3.5/230.0),"stop interrupts healing")
	var keys:=preload("res://src/bindings.gd").new()
	check(keys.resolve("Q","monk")=="ability_heal" and keys.resolve("R","monk")=="ability_toggle_auto_heal","monk keys")
	check(keys.resolve("Shift+Z","villager")=="villager_repair" and keys.resolve("Z","army")=="toggle_formation_line","repair keeps context")
	var file:="res://.tools/Titus.rkp"
	if not FileAccess.file_exists(file): return
	var source:=FileAccess.get_file_as_string(file)
	for profile in [source,source.replace("fullyRemappable = false","fullyRemappable = true")]:
		check(keys.import_text(profile)=="","profile imports")
		for id in ["ability_heal","ability_toggle_auto_heal","villager_repair"]:
			check(not keys.entries[id].is_empty(),"profile contains "+id)

func disruptions() -> void:
	reset()
	var worker:=spawn("villager",1500,true)
	var near:=spawn("outpost",1760,true)
	var backup:=spawn("outpost",2050,true)
	var threat:=spawn("knight",1290)
	threat.mode="hold"
	near.hp=0.03
	s.tick(0.2)
	check(worker.shelter_id==near.id and worker.mode=="escaping" and near.get("sheltered_count",0)==0,"reserve the closest safe place without firing before arrival")
	var cannon:=spawn("bombard",875)
	command(cannon,near)
	s.tick(0.6)
	check(near.hp==0 and worker.hp>0 and worker.get("shelter_id",-1)!=near.id,"shelter destroyed while running, reservation released")
	s.tick(4)
	check(worker.mode=="sheltered" and worker.shelter_id==backup.id and backup.sheltered_count==1,"worker changes destination and completes long escape")
	reset()
	var keys:=preload("res://src/bindings.gd").new()
	var town:=spawn("town_center",1560)
	var guard:=spawn("archer",1610)
	var miner:=spawn("villager",1500)
	s._direct(miner,"patrol",Vector2(1460,1700),-1,false)
	s.select([miner.id,guard.id])
	s.command(keys.resolve("F",s.context()))
	s.order(town.pos,town.id)
	s.tick(1)
	check(town.sheltered_count==2,"mixed garrison using F")
	s.select([town.id])
	s.command(keys.resolve("D",s.context()))
	s.tick(1)
	check(guard.mode=="sheltered" and miner.mode=="patrol" and town.sheltered_count==1,"D only restores workers to their old route")
	s.command(keys.resolve("F",s.context()))
	check(guard.mode=="idle" and town.sheltered_count==0,"F releases remaining occupants")
	reset()
	s.terrain.setup({"terrain":"mixed","water":[{"x":1500,"y":0,"w":500,"h":4200}]})
	var cut_off:=spawn("villager",1450)
	var unreachable:=spawn("outpost",2120)
	s.select([cut_off.id])
	s.command("villager_seek_shelter")
	check(not cut_off.has("shelter_id") and not s.can_garrison(unreachable.id),"no worker reservation across water")
	unreachable.hp=0.5
	check(s.support_order(unreachable.id)=="","repair requires a path to the building")
	var crew:=s._squad("villager",5,Vector2(2350,1700))
	s.select([cut_off.id]+crew)
	s.command("general_garrison")
	s.order(unreachable.pos,unreachable.id)
	check(crew.all(func(uid):return s.units[uid].mode=="seeking") and not cut_off.has("shelter_id"),"unreachable workers cannot consume reservations")

func early_focus() -> void:
	for live in [true,false]:
		reset()
		s.lethal=live
		var archer:=spawn("archer",1420)
		var decoy:=spawn("knight",1800,true)
		decoy.mode="hold"
		var target:=spawn("spearman",2260,true)
		target.ready_at=2.0
		target.mode="hold"
		command(archer,target)
		s.order(Vector2(1000,1700),-1,true)
		s.tick(1.9)
		check(archer.mode=="focus" and archer.target==target.id and archer.path.size()==1,"warning preserves early target and queue")
		check(archer.pos.x>=1620 and target.hp==1 and decoy.hp==1,"approach the marked unit without pre-release damage")
		s.tick(0.25)
		check(target.hp<1 and decoy.hp==1,"fire only on the marked target after release")
	reset()
	var first:=spawn("archer",1100,true)
	first.hp=0.05
	var second:=spawn("archer",1230,true)
	second.ready_at=2.0
	var player:=spawn("archer",800)
	command(player,first)
	s.order(second.pos,second.id,true)
	s.tick(1.0)
	check(first.hp==0 and player.mode=="focus" and player.target==second.id,"next marked target survives a kill during its warning")
	s.tick(1.2)
	check(second.focused_by.has(player.id),"follow-up order records the correct attacker")
	reset()
	var keep:=spawn("keep",1000)
	var screen:=spawn("knight",1400,true)
	screen.mode="hold"
	var incoming:=spawn("knight",1690,true)
	incoming.ready_at=1.0
	command(keep,incoming)
	s.tick(0.8)
	check(keep.target==incoming.id and screen.hp==1 and incoming.hp==1,"keep holds arrows for the early target")
	s.tick(0.3)
	check(incoming.hp<1 and incoming.focus_hit_by==keep.id and incoming.engaged and screen.hp==1,"keep fires when target becomes active")
	reset()
	var attackers:=s._squad("knight",8,Vector2(1260,1700))
	# Use a non-bracing screen here. The spear counter is tested in test_charge.
	var shield:=s._squad("manatarms",4,Vector2(1580,1700),true)
	var siege:=spawn("mangonel",1740,true)
	siege.ready_at=1.0
	s.select(attackers)
	s.order(siege.pos,siege.id)
	s.tick(3.5)
	check(siege.hp==0 and siege.focus_hit_by in attackers,"packed charge reaches a marked siege engine through the screen")
	check(shield.all(func(id): return s.units[id].get("focus_hit_by",-1)<0),"screen cannot steal focus credit")

func river_banks() -> void:
	for live in [true,false]:
		reset()
		s.lethal=live
		s.terrain.setup({"terrain":"mixed","water":[{"x":1500,"y":0,"w":32,"h":4200}]})
		var rider:=spawn("knight",1495)
		var spear:=spawn("spearman",1537,true)
		command(rider,spear)
		s.tick(1)
		check(rider.hp==1 and spear.hp==1,"land melee cannot strike through a river")
		var bow:=spawn("archer",1450)
		command(bow,spear)
		s.tick(0.1)
		check(spear.hp<1.0,"arrows can cover a landing from the other bank")

func _initialize() -> void:
	defenses()
	targets()
	raiding()
	formations()
	support()
	disruptions()
	early_focus()
	river_banks()
	print("Combat: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
