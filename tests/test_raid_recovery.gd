extends SceneTree
## Exercise commands during live play, then isolate combat decisions in free practice.
const Sim = preload("res://src/practice.gd")
var s := Sim.new()
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",message," at ",s.elapsed)

func _init() -> void:
	for n in [0,11,42]:
		home(n)
		bell(n)
		interruption(n)
	orders()
	targeted_shelter()
	contextual_garrison()
	queued_shelter()
	depleted_crew()
	combat()
	local_guards()
	print("Raid recovery: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func home(n: int) -> void:
	s.setup(0,n,true)
	var m = s.match_run
	var crew: Array = m.scenario.crew.duplicate()
	var worker: Dictionary = s.units[crew[0]]
	var start: Vector2 = worker.pos
	s.command("pick_all_barracks")
	s.order(m.scenario.home)
	s.command("train_spearman",true)
	s.select(crew)
	s.command("hkgroup_set1")
	s.command("villager_seek_shelter")
	check(worker.mode=="seeking" and worker.pos==start,"seeking is travel, not teleportation")
	s.tick(7)
	check(crew.all(func(id): return s.is_sheltered(s.units[id])),"camp workers reach shelter")
	check(s.selected.is_empty(),"garrison clears departed units")
	s.command("hkgroup_select1")
	check(s.selected.is_empty(),"recall cannot control occupants")
	s.command("pick_all_villagers")
	check(s.selected.all(func(id): return id not in crew),"global selection excludes occupants")
	check(m.near(s,s.HOME,5000,["villager"]).all(func(id): return id not in crew),"occupants cannot staff a camp")
	s.tick(m.tasks[3].opens+4-s.elapsed)
	check(m.active(3) and m.tasks[3].progress==0,"defenders alone cannot restore a sheltered crew")
	s.command("return_villagers_to_work")
	check(worker.mode=="returning","return involves travel")
	s.tick(7)
	check(crew.all(func(id): return s.units[id].mode=="patrol"),"gathering route restored")
	check(s.worker_seconds_lost>14 and s.result().has("Villager downtime"),"interruption measured per villager")
	s.tick(7)
	check(m.tasks[3].state=="done","recovered crew plus defenders complete the defense")

func bell(n: int) -> void:
	s.setup(0,n,true)
	var remote: Dictionary = s.units[s._spawn("villager",s.sites[0])]
	s.command("select_all_town_centers")
	s.command("ability_town_bell")
	s.command("ability_town_bell")
	s.tick(7)
	check(remote.mode=="idle","bell only recalls nearby villagers")
	var inside := 0
	for u in s.units:
		if u.kind in ["town_center","outpost"]: inside+=u.get("sheltered_count",0)
	check(inside==s.units.filter(func(u): return u.mode=="sheltered").size() and inside>=7,"bell is idempotent")
	s.command("return_villagers_to_work")
	check(s.units.all(func(u): return u.get("sheltered_count",0)==0),"all shelters empty on return")

func interruption(n: int) -> void:
	s.setup(0,n,true)
	var worker: Dictionary = s.units[s.match_run.scenario.crew[0]]
	var raider: Dictionary = s.units[s._spawn("horseman",worker.pos,true)]
	s.tick(0.1)
	check(worker.mode=="idle" and worker.has("resume_job"),"raid interrupts a working villager")
	check(not s.match_run.attacks.is_empty(),"worker damage triggers an alert")
	s.select([worker.id])
	s.command("villager_seek_shelter")
	s.tick(6)
	check(worker.mode=="sheltered","threatened worker reaches safety")
	var hp: float = worker.hp
	s.tick(2)
	check(worker.hp==hp,"garrisoned villagers cannot be hit")
	raider.withdrawn = true
	s.command("return_villagers_to_work")
	s.tick(6)
	check(worker.mode=="patrol","sheltering after a hit retains old assignment")

func orders() -> void:
	s.setup(8,0)
	s.command("pick_next_idle_worker")
	var worker: Dictionary = s.units[s.selected[0]]
	s.order(s.NORTH)
	s.order(s.EAST,-1,true)
	s.command("villager_seek_shelter")
	s.tick(3)
	s.command("return_villagers_to_work")
	s.tick(3)
	check(worker.dest==s.NORTH and worker.path.size()==1 and worker.path[0][1]==s.EAST,"return preserves queued orders")
	s.select([worker.id])
	s.command("villager_seek_shelter")
	s.order(s.EAST)
	s.command("return_villagers_to_work")
	check(worker.dest==s.EAST and not worker.has("shelter_id"),"manual order supersedes a previous assignment")
	s._squad("villager",25,s.HOME+Vector2(0,50))
	s.command("pick_all_villagers")
	s.command("villager_seek_shelter")
	s.tick(7)
	check(s.units.filter(func(u): return u.mode=="sheltered").size()==20,"reserved slots enforce shelter capacity")

func targeted_shelter() -> void:
	s.setup(8,0)
	var tower: Dictionary = s.units.filter(func(u): return u.kind=="outpost")[0]
	var town: Dictionary = s.units[0]
	var stable: Dictionary = s.units[1]
	var enemy := s._spawn("outpost",s.NORTH,true)
	var escort := s._spawn("spearman",s.HOME)
	check(not s.can_garrison(tower.id),"no shelter cursor for an empty selection")
	s.command("pick_next_idle_worker")
	var worker: Dictionary = s.units[s.selected[0]]
	var start: Vector2 = worker.pos
	check(s.can_garrison(tower.id) and s.can_garrison(town.id),"friendly shelters can accept villagers")
	check(not s.can_garrison(-1) and not s.can_garrison(enemy) and not s.can_garrison(stable.id),"ground, hostile and production buildings are not shelters")
	s.command("select_inline_menu_1")
	check(not s.can_garrison(tower.id),"open build menu cancels on right click")
	s.select([worker.id,escort])
	s.subgroup = "spearman"
	check(not s.can_garrison(tower.id),"only the active subgroup can enter")
	s.subgroup = ""
	s.order(tower.pos+Vector2(20,20),tower.id)
	check(worker.mode=="seeking" and worker.dest==tower.pos and worker.pos==start,"right click targets the farther shelter without teleporting")
	check(s.units[escort].mode=="move","mixed selection moves the escort normally")
	s.tick(6)
	check(worker.mode=="sheltered" and tower.sheltered_count==1 and s.selected==[escort],"only the worker enters and leaves selection")
	s.command("return_villagers_to_work")
	s.tick(6)
	check(tower.sheltered_count==0 and worker.pos==start and worker.mode=="idle","recall leaves the chosen shelter and restores the assignment")
	s.command("pick_all_villagers")
	s.order(tower.pos,tower.id)
	check(not s.can_garrison(tower.id) and s.can_garrison(town.id),"approaching villagers reserve the five outpost slots")
	s.order(tower.pos,tower.id)
	s.tick(7)
	check(tower.sheltered_count==5 and s.selected.size()==1 and s.units[s.selected[0]].mode=="idle","excess villagers stay put without diverting to other shelters")
	s.order(town.pos,town.id)
	s.tick(4)
	check(town.sheltered_count==1,"remaining worker can enter the chosen Town Center")

func contextual_garrison() -> void:
	s.setup(8,0)
	var town: Dictionary = s.units[0]
	var worker: Dictionary = s.units[s._spawn("villager",town.pos+Vector2(140,0))]
	var empty: Dictionary = s.units[s._spawn("villager",town.pos+Vector2(130,40))]
	s._direct(worker,"patrol",worker.pos+Vector2(0,30),-1,false)
	s.select([worker.id])
	check(not s.can_garrison(town.id),"no garrison cursor for a resource drop")
	s.select([worker.id,empty.id])
	s.order(town.pos,town.id)
	check(worker.mode=="deposit" and empty.mode=="seeking","mixed selection splits according to cargo")
	s.select([worker.id])
	s.order(s.EAST,-1,true)
	s.tick(2)
	check(not worker.carrying and worker.mode=="move" and worker.dest==s.EAST,"drop-off preserves queued movement")
	check(empty.mode=="sheltered" and town.sheltered_count==1,"only the empty-handed villager entered")
	s.right_click_garrison=false
	s.select([worker.id])
	s.order(town.pos,town.id)
	check(not s.can_garrison(town.id) and worker.mode=="move","disable right-click entry for empty hands")
	s._direct(worker,"patrol",worker.pos+Vector2(0,30),-1,false)
	s.order(town.pos,town.id)
	check(worker.mode=="deposit","disabling right-click garrison preserves deposits")
	s.command("general_garrison")
	s.order(s.EAST)
	check(s.pending=="general_garrison" and worker.mode=="deposit","ground does not consume the garrison command")
	s.order(town.pos,town.id)
	check(worker.mode=="seeking" and not s.pending,"targeted entry overrides cargo and mouse setting")
	s.tick(3)
	check(worker.mode=="sheltered" and town.sheltered_count==2,"worker enters requested building")
	s.right_click_garrison=true

func queued_shelter() -> void:
	s.setup(8,0)
	var town: Dictionary = s.units[0]
	s.command("pick_next_idle_worker")
	var worker: Dictionary = s.units[s.selected[0]]
	var waypoint: Vector2 = worker.pos+Vector2(120,0)
	s.order(waypoint)
	s.order(town.pos,town.id,true)
	check(worker.mode=="move" and worker.dest==waypoint and not worker.has("shelter_id"),"shift queues entry after movement")
	s.tick(1.5)
	check(worker.mode=="seeking" and worker.resume_job.pos==waypoint,"queued shelter starts at the previous waypoint")
	s.order(s.NORTH,-1,true)
	s.tick(4)
	check(worker.mode=="sheltered","shift orders preserve shelter travel")
	s.command("return_villagers_to_work")
	s.tick(4)
	check(worker.mode=="move" and worker.dest==s.NORTH,"orders queued after shelter run on recall")
	s.select([worker.id])
	s.order(town.pos,town.id)
	s.order(s.EAST)
	check(worker.mode=="move" and worker.dest==s.EAST and not worker.has("shelter_id"),"normal move overrides a targeted shelter order")

func depleted_crew() -> void:
	s.setup(14,1,true)
	var old_camps: Array = s.units.filter(func(u): return u.kind=="villager" and u.mode=="patrol")
	var queued: Dictionary = old_camps[0]
	s.select([queued.id])
	s.order(s.NORTH,-1,true)
	s.command("select_all_town_centers")
	s.command("ability_town_bell")
	s.tick(28)
	check(queued.mode=="sheltered","worker outlasts old resource")
	s.command("return_villagers_to_work")
	s.tick(7)
	check(queued.mode=="move" and queued.dest==s.NORTH,"queued task runs after returning to depleted camp")
	check(old_camps.all(func(u): return u.mode!="patrol"),"exhausted routes stay closed")

func combat() -> void:
	var center := Vector2(1850,1850)
	s.setup(8,1)
	var enemy: Dictionary = s.units[s._spawn("horseman",center,true)]
	var strong: Dictionary = s.units[s._spawn("knight",center+Vector2(23,0))]
	var hurt: Dictionary = s.units[s._spawn("knight",center+Vector2(46,0))]
	hurt.hp=0.24
	s.tick(0.1)
	check(hurt.hp<0.24 and strong.hp==1.0,"exposed wounded knight prioritized")
	s.select([hurt.id])
	s.order(center+Vector2(550,0))
	var hp: float = hurt.hp
	s.tick(2)
	check(hurt.hp==hp and strong.hp<1.0,"screen covers withdrawing rider")
	s.setup(0,3,true)
	var wave: Array = s.match_run.raid(s,"horseman",2,center,center+Vector2(0,-800),75)
	enemy = s.units[wave[0]]
	hurt = s.units[s._spawn("knight",enemy.pos+Vector2(90,0))]
	hurt.hp=0.24
	s.tick(0.2)
	check(enemy.has("chase_from"),"raider breaks from its route")
	s.select([hurt.id])
	s.order(hurt.pos+Vector2(750,0))
	s.tick(1.6)
	var y: float = enemy.pos.y
	s.tick(1)
	check(not enemy.has("chase_from") and enemy.pos.y<y,"raider loses retreating rider and returns to raid")

func local_guards() -> void:
	var center := Vector2(3500,800)
	for mode in ["move","attack","hold"]:
		s.setup(0,5,true)
		var m = s.match_run
		var riders: Array = s._squad("knight",5,center)
		s.select(riders)
		s.order(center)
		s.tick(1.2)
		var posts := riders.map(func(id): return s.units[id].pos)
		if mode=="attack":
			s.command("squad_order_attack_move")
			s.order(center+Vector2(0,500))
			s.order(center+Vector2(0,760),-1,true)
		if mode=="hold": s.command("general_toggle_stand_ground")
		var ids: Array = m.raid(s,"archer",3,center+Vector2(285,0),center,65)
		s.tick(1.1)
		if mode=="hold":
			check(posts==riders.map(func(id): return s.units[id].pos),"hold position prevents local pursuit")
			continue
		check(s.units[riders.back()].pos.x>posts.back().x,"melee closes on ranged raiders")
		s.tick(15)
		check(m.has_routed(s,ids),"local guards drive back archers")
		if mode=="move":
			check(posts==riders.map(func(id): return s.units[id].pos),"idle guards return to their posts")
		else:
			check(riders.all(func(id): return s.units[id].pos.y>center.y+720),"attack move resumes the original queued route")

	s.setup(0,5,true)
	var guard: int = s._spawn("knight",center)
	s.select([guard])
	s.order(center)
	var raid: Array = s.match_run.raid(s,"archer",4,center+Vector2(260,0),center,65)
	s.tick(0.6)
	check(s.units[guard].get("engaging",false),"engagement started")
	s.order(center+Vector2(-550,0))
	s.tick(1.2)
	check(s.units[guard].pos.x<center.x and not s.units[guard].get("engaging",false),"retreat overrides engagement immediately")
	check(not s.match_run.has_routed(s,[]) and not s.match_run.has_routed(s,raid),"absent and active waves cannot count as repelled")
