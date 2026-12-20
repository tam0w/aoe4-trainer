extends RefCounted
## The first attack and its direction come from the seed. The counterattack
## chooses its target from the player's deployment at the time of the raid.
var sites: Array = []
var flank := 1
var home := Vector2.ZERO
var holds := {}
var launched := {}
var target := -1
const VILLAGERS := 7
var threats := []
var approach := Vector2.ZERO
var metrics := {}
var exposure := 0.0
var crew := []

func setup(s, m, rng: RandomNumberGenerator) -> void:
	var first := rng.randi_range(0,1)
	flank = [-1,1][rng.randi_range(0,1)]
	sites = [s.sites[first],s.sites[1-first]]
	approach = Vector2(-flank*0.80,0.60).rotated(rng.randf_range(-0.5,0.5))
	for site in sites:
		s._spawn("monk",site+Vector2(rng.randi_range(-320,-192),rng.randi_range(65,142)))
		var kind: String = ["knight","spearman","archer"][rng.randi_range(0,2)]
		threats.append({"knight":"archer","spearman":"horseman","archer":"spearman"}[kind])
		var guards := rng.randi_range(4,6)
		s._squad(kind,guards,site+Vector2(rng.randi_range(-323,-165),rng.randi_range(-210,-120)))
	home = s.HOME + Vector2(rng.randi_range(220,340)*flank,rng.randi_range(260,340))
	# Give the raid a real destination. Workers travel between their camp
	# and the Town Center until the player gives them a different order.
	var camp: String = ["mill","lumber_camp","mining_camp"][rng.randi_range(0,2)]
	s._spawn(camp,home+Vector2(0,-62))
	for i in 2:
		var offset := Vector2(82 if i else -82,38)
		var worker: Dictionary = s.units[s._spawn("villager",home+offset)]
		crew.append(worker.id)
		s._direct(worker,"patrol",s.HOME+offset+Vector2(0,52),-1,false)
	m.add("Train %d villagers · 4s idle limit" % VILLAGERS, "Keep your Town Center working [select_all_town_centers] [train_villager]. Prepare spearmen for a raid.", s.HOME,33.0,0.0,95.0)
	for i in 2:
		var site: Vector2 = sites[i]
		var name: String = s.SITES[s.sites.find(site)]
		var opens := rng.randi_range(2,4) if i==0 else rng.randi_range(12,15)
		m.add("Secure the %s Sacred Site" % name,
			"Drive off the attackers. Hold the site with a monk for 3s. Save [save_camera_location_%d]." % (s.sites.find(site)+1),
			site,opens+rng.randi_range(24,27),opens,155.0)
	# Sometimes home needs help before the second site. A player can rally
	# defenders in advance or break away from a fight to answer the raid.
	var early := rng.randf() < 0.5
	var home_alarm := rng.randi_range(9,11) if early else rng.randi_range(20,23)
	m.add("Defend the "+camp.replace("_"," ")+" at home",
		"Drive off the raiders and keep two villagers working. Train spearmen [pick_all_barracks] [train_spearman].",
		home,40.0 if early else 50.0,home_alarm,150.0)
	m.add("Watch for a counterattack","",Vector2.INF,66.0,rng.randi_range(40,42),70.0)

func _workers(s,m,p: Vector2) -> int:
	# Returning the original crew and sending replacements are both valid.
	var staffing := 0
	for worker in crew:
		var u: Dictionary = s.units[worker]
		if u.mode=="patrol" and minf(u.origin.distance_to(p),u.dest.distance_to(p))<=150:
			staffing+=1
	for worker in m.near(s,p,150,["villager"]):
		var u: Dictionary = s.units[worker]
		if u.mode=="idle" and not u.has("resume_job"):
			s._direct(u,"patrol",s.HOME+Vector2(0,115),-1,false)
			if worker not in crew: crew.append(worker)
			staffing+=1
	return staffing

func _strength(s,m,site: Vector2) -> int:
	return m.near(s,site,215,s.MILITARY).size()

func update(s, m, dt: float) -> void:
	if m.active(0):
		m.track_villagers(s,0,VILLAGERS,4.0)
	for id in [1,2,3]:
		if not m.active(id): continue
		var t: Dictionary = m.tasks[id]
		var p: Vector2 = t.point
		if not launched.has(id):
			var offset := Vector2(520*flank,-200 if id == 1 else 140)
			if id==3:
				offset = Vector2(60,610)
			elif not m.near(s,p+offset,340,s.MILITARY).is_empty():
				# Avoid spawning on top of the starting detachment.
				offset.y *= -1
				if not m.near(s,p+offset,340,s.MILITARY).is_empty(): offset.x *= -1
			launched[id] = m.raid(s,"horseman" if id == 3 else threats[id-1],3,p+offset,p)
		var wave: Array = launched[id]
		var routed: int = m.routed_count(s,wave)
		var clear := routed==wave.size()
		if id==3:
			var workers := _workers(s,m,p)
			if workers<2:
				t.hint = "Return villagers to work [return_villagers_to_work] or send two to the camp."
			else:
				t.hint = "Drive off the raid with spearmen. Shelter workers [villager_seek_shelter] if needed."
			m.set_progress(id,0.8*routed/wave.size())
			if clear and workers>=2: m.complete(id)
			continue
		# Capture needs a monk on uncontested ground. The guards can intercept
		# anywhere. A completed capture alone never awards a defense.
		var monk: bool = not m.near(s,p,t.radius,["monk"]).is_empty()
		var uncontested: bool = m.near(s,p,t.radius,s.MILITARY,true).is_empty()
		holds[id] = minf(3.0,holds.get(id,0.0)+dt) if monk and uncontested else 0.0
		t.hint = "Hold the site with a monk for 3s. Drive off the attackers." if not monk else "Keep the monk here. Repel the raid anywhere on its approach."
		m.set_progress(id,0.5*holds[id]/3.0+0.5*routed/wave.size())
		if clear and holds[id]>=2.999:
			m.complete(id)
			if p not in s._sites_held: s._sites_held.append(p)
	if m.current().is_empty():
		var next := {}
		for task in m.tasks:
			if task.state=="waiting" and (next.is_empty() or task.opens < next.opens):
				next = task
		if not next.is_empty(): next.opens = minf(next.opens,m.now+2.5)
	if not m.active(4): return
	var last: Dictionary = m.tasks[4]
	if target == -1:
		target = 1 if _strength(s,m,sites[1]) < _strength(s,m,sites[0]) else 0
		var site: Vector2 = sites[target]
		var name: String = s.SITES[s.sites.find(site)]
		var direction := approach
		last.point = site+direction*300
		last.title = "Intercept the raid at %s" % name
		launched[4] = m.raid(s,"horseman",4,site+direction*810,site,72.0)
		s._sites_held.erase(site)
	var raid: Array = launched[4]
	var protected: bool = not m.near(s,sites[target],155,["monk"]).is_empty()
	var breached := false
	for uid in raid:
		var rider: Dictionary = s.units[uid]
		if rider.hp<1.0 and not metrics.has("First hit"):
			metrics["First hit"] = "%.1f s" % (m.now-last.opens)
		if not rider.get("withdrawn",false) and rider.pos.distance_to(sites[target])<110:
			breached = true
	exposure = exposure+dt if breached else 0.0
	if breached:
		last.hint = "Riders inside the site. Drive them back within %ds." % ceili(maxf(0,3.0-exposure))
	elif not protected:
		last.hint = "Move a monk into the Sacred Site and drive off the riders."
	else:
		last.hint = "Repel the raid anywhere on its approach. Recall the site [apply_camera_location_%d]." % (s.sites.find(sites[target])+1)
	m.set_progress(4,0.9*m.routed_count(s,raid)/raid.size())
	if exposure>=2.999:
		last.title = "Raiders overran the %s site" % s.SITES[s.sites.find(sites[target])]
		m.fail(4)
	elif protected and m.has_routed(s,raid):
		m.complete(4)
		metrics["Raid repelled"] = "%.1f s" % (m.now-last.opens)
		if sites[target] not in s._sites_held: s._sites_held.append(sites[target])
