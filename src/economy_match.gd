extends RefCounted
## Economy decisions are scored on the field. A queue can still be cancelled,
## a rally can miss, and a player can make up for missing counters with numbers.
const TYPES := [
	{"enemy":"knight", "foes":"knights", "unit":"spearman", "name":"spearmen", "train":"train_spearman", "building":"barracks"},
	{"enemy":"spearman", "foes":"spearmen", "unit":"archer", "name":"archers", "train":"produce_archer", "building":"archery_range"},
	{"enemy":"archer", "foes":"archers", "unit":"horseman", "name":"horsemen", "train":"produce_horseman", "building":"stable"},
]
const KNIGHTS := {"enemy":"archer", "foes":"archers", "unit":"knight", "name":"knights", "train":"produce_knight","building":"stable"}

var goals := {}
var metrics := {}
var first_tech := {}
var built := {}
var sides := []
var fronts := []
var choices := []
var weak := -1
var exposed_home := Vector2.INF

func _approach(s,point: Vector2) -> Vector2:
	# Western camps border the map edge. Approach diagonally so the same
	# raid doesn't get a much shorter run on this side after spawn clamping.
	if point.x>=s.HOME.x: return Vector2.RIGHT
	return Vector2(-0.2,1.0 if point.y>s.HOME.y else -1.0).normalized()

func setup(s, m, rng: RandomNumberGenerator) -> void:
	var side := rng.randi_range(0,1)
	for direction in [-1,1]:
		sides.append(s.HOME + Vector2(direction*rng.randf_range(475,550),rng.randf_range(-165,165)))
	if side: sides.reverse()
	fronts = [side, 1-side]
	var first := rng.randi_range(0,2)
	var second := (first + rng.randi_range(1,2)) % 3
	choices = [TYPES[first], TYPES[second], TYPES[3-first-second]]
	var alarm := rng.randi_range(10,14)
	match s.scenario:
		1: _production(s, m, alarm, rng)
		4: _building(s, m, alarm, rng.randi_range(0,1))
		5: _upgrades(s, m, alarm, rng)
		6: _age_up(s, m, alarm, rng)
	update(s,m,0.0)

func _villagers(s, m, count: int, due: float) -> void:
	var id: int = m.add("Train %d villagers · ≤4s idle" % count,
		"Keep the starting Town Center busy. [select_all_town_centers] · [train_villager]",
		s.HOME,due)
	goals[id] = {"type":"villagers","count":count,"tc":m.near(s,s.HOME,10,["town_center"])[0],"idle":0.0}

func _defend(m, place: String, point: Vector2, kind: Dictionary, amount: int, opens: float, due: float, reaction := "") -> void:
	var id: int = m.add("", "",point,due,opens,235)
	goals[id] = {"type":"defend","place":place,"kind":kind,"count":amount,
		"reaction":reaction,"started":false}
	_label_defense(m.tasks[id],goals[id])

func _label_defense(task: Dictionary, g: Dictionary) -> void:
	task.title = "%s vs %s" % [g.place,g.kind.foes]
	task.hint = "Repel the raid. Rally %s from the %s [%s]." % [
		g.kind.name,str(g.kind.building).replace("_"," "),g.kind.train]

func _production(s, m, alarm: int, rng: RandomNumberGenerator) -> void:
	var site: int = fronts[0]
	s.camera = s.sites[site]
	s._squad("monk",rng.randi_range(1,2),s.camera+Vector2(rng.randf_range(-80,80),80))
	s._squad(choices[1].unit,rng.randi_range(1,2),s.camera+Vector2(-60,-70))
	_defend(m,s.SITES[site]+" Site",s.camera,choices[0],3,0,48)
	_villagers(s,m,7,33)
	_defend(m,"Home",sides[0],choices[1],rng.randi_range(2,3),alarm,42,"exposed")
	# If the player has overcommitted to either fight, the other is vulnerable.
	_defend(m,"Reserve",s.HOME,choices[2],3,33,74,"reserve")

func _building(s, m, alarm: int, food: int) -> void:
	var camps := ["lumber_camp","mill" if food else "mining_camp"]
	for i in 2:
		var kind: String = camps[i]
		var id: int = m.add(kind.capitalize()+" with a worker",
			"Keep a villager here with the building. [select_inline_menu_1] then [build_%s]." % kind,
			sides[i],26+i*3,0,200)
		goals[id] = {"type":"camp","kind":kind}
	var tower: int = m.add("Protect the exposed workers",
		"Garrison an outpost [build_outpost], evacuate or fight. Keep workers above half health.",
		sides[0],42,alarm,260)
	goals[tower] = {"type":"tower","started":false}
	# A military building anywhere can supply the other camp. Forward
	# placement shortens the walk but leaves less room around the workers.
	_defend(m,"Second raid",sides[1],choices[0],3,26,59,"other_camp")

func _upgrades(s, m, alarm: int, rng: RandomNumberGenerator) -> void:
	s.age = 3
	s.camera = s.sites[fronts[0]]
	for i in 2:
		var kind: Dictionary = choices[i]
		var site: int = fronts[i]
		var pos: Vector2 = s.sites[site]
		s._squad(kind.unit,rng.randi_range(2,3),pos+Vector2(rng.randf_range(-85,85),rng.randf_range(25,120)))
		m.raid(s,kind.enemy,3,pos+Vector2(535,70),pos,34)
		var tech := "tech_upgrade_"+str(kind.unit)
		var id: int = m.add("Veteran %s at %s" % [kind.name,s.SITES[site]],
			"Research at the %s [%s]." % [
				str(kind.building).replace("_"," "),tech],pos,19+i*3,0,240)
		goals[id] = {"type":"veterans","kind":kind,"tech":tech}
	var shield: int = m.add("Armor for the front","",s.HOME+s.base_offsets.blacksmith,35,alarm)
	goals[shield] = {"type":"armor","tech":""}
	_defend(m,"Reinforce",s.camera,choices[0],5,22,65,"weak_front")
	var weapon: int = m.add("Weapons for the reserves","",s.HOME+s.base_offsets.blacksmith,51,35)
	goals[weapon] = {"type":"weapon","tech":""}

func _age_up(s, m, alarm: int, rng: RandomNumberGenerator) -> void:
	var feudal: int = m.add("Staff the Feudal landmark",
		"Place a landmark [ability_age_up]. Let the builder reach it.",
		s.HOME+Vector2(290,40),21)
	goals[feudal] = {"type":"age"}
	_villagers(s,m,7,33)
	_defend(m,"Defend the crossing",sides[0],choices[0],rng.randi_range(2,3),alarm,46,"landmark")
	var castle: int = m.add("Staff both landmarks · 2 knights",
		"Send a builder to each landmark [ability_age_up]. Train two knights [produce_knight].",
		s.HOME+Vector2(-300,80),58,21)
	goals[castle] = {"type":"castle"}
	var site: int = fronts[0]
	_defend(m,s.SITES[site]+" Site",s.sites[site],KNIGHTS,2,36,68)

func _builders(s,m) -> void:
	# Age unlocks occur at placement in the trainer. Grade the builder's
	# arrival separately so immediately pulling every worker loses credit.
	for building in s.units:
		if building.kind!="landmark" or built.has(building.id): continue
		for uid in m.near(s,building.pos,135,["villager"]):
			var u: Dictionary = s.units[uid]
			if u.mode=="idle" and u.has("origin"):
				built[building.id] = true
				break

func _lighter(s, m, points: Array, kinds: Array) -> int:
	return 1 if m.near(s,points[1],280,kinds).size() < m.near(s,points[0],280,kinds).size() else 0

func _reaction(s, m, task: Dictionary, g: Dictionary) -> void:
	match g.reaction:
		"exposed":
			exposed_home = sides[_lighter(s,m,sides,s.MILITARY)]
			task.point = exposed_home
		"reserve":
			var site: int = fronts[0]
			var points := [s.sites[site],exposed_home]
			var where := _lighter(s,m,points,s.MILITARY)
			task.point = points[where]
			g.place = "Home" if where else s.SITES[site]+" Site"
		"other_camp":
			task.point = sides[1-weak]
			g.place = str(goals[1-weak].kind).capitalize()
		"weak_front":
			task.point = s.sites[fronts[weak]]
			g.kind = choices[weak]
			g.place = s.SITES[fronts[weak]]+" Site"
		"landmark":
			for u in s.units:
				if u.kind=="landmark":
					task.point = sides[1] if u.pos.distance_to(sides[0]) < u.pos.distance_to(sides[1]) else sides[0]
					break
	_label_defense(task,g)
	var dir := _approach(s,task.point)
	g.raid = m.raid(s,g.kind.enemy,g.count+1,task.point+dir*635,task.point,32)

func _defense(s, m, task: Dictionary, g: Dictionary, dt: float) -> float:
	if not g.started:
		_reaction(s,m,task,g)
		g.started = true
	# Compare the actual attackers with the wave we launched. Guards can
	# intercept anywhere. Being on the marker before contact earns nothing.
	if not g.get("responded",false):
		for rid in g.raid:
			var rider: Dictionary = s.units[rid]
			if rider.get("withdrawn",false): continue
			for uid in m.near(s,rider.pos,250,s.MILITARY):
				var defender: Dictionary = s.units[uid]
				if defender.has("producer") or defender.get("ordered",false):
					g.responded = true
					break
			if g.get("responded",false): break
	var progress: float = float(m.routed_count(s,g.raid))/g.raid.size()
	if progress>=1.0 and not g.get("responded",false):
		# Pre-existing guards can occasionally repel an attack while a new
		# reinforcement is still on its way across the map.
		task.title = "Reinforce "+g.place
		task.hint = "Raid repelled. Send reinforcements to join the guards."
		for uid in m.near(s,task.point,320,s.MILITARY):
			if s.units[uid].has("producer"): return 1.0
		return 0.9
	return progress

func _protect(s,m,task: Dictionary,g: Dictionary,dt: float) -> float:
	if not g.started:
		weak = _lighter(s,m,sides,["villager","outpost"])
		task.point = sides[weak]
		var dir := _approach(s,task.point)
		g.raid = m.raid(s,"horseman",3,task.point+dir*630,task.point,35)
		g.started = true
		g.empty = 0.0
	var present: Array = m.near(s,task.point,task.radius,["villager"])
	if present.any(func(id): return s.units[id].hp<=0.5):
		task.title = "Workers lost half their health"
		return -1.0
	var camp: Dictionary = goals[weak]
	if camp.has("worker") and present.is_empty() and s.units[camp.worker].pos.distance_to(task.point)>task.radius:
		# Raiders abandon an evacuated camp after reaching it. Exclude a
		# never-staffed camp and a force still on the road.
		if g.raid.all(func(id): return s.units[id].get("withdrawn",false) or s.units[id].pos.distance_to(task.point)<160):
			g.empty+=dt
			if g.empty>=3.0:
				for uid in g.raid: s.units[uid].withdrawn = true
	else: g.empty = 0.0
	# Only manned outposts fire, and only at enemies in range. Evacuating
	# to a distant Town Center still lets a mobile force fight the raiders.
	for uid in m.near(s,task.point,task.radius,["outpost"]):
		var tower: Dictionary = s.units[uid]
		if tower.get("sheltered_count",0)==0 or tower.get("next_shot",0.0)>m.now: continue
		for rid in g.raid:
			var enemy: Dictionary = s.units[rid]
			if enemy.get("withdrawn",false) or enemy.pos.distance_to(tower.pos)>365: continue
			enemy.hp -= 0.18
			enemy.flash = 0.18
			tower.next_shot = m.now+0.75
			break
	return float(m.routed_count(s,g.raid))/g.raid.size()

func _staffed(s,m,t: Dictionary,g: Dictionary) -> float:
	if m.near(s,t.point,t.radius,[g.kind]).is_empty(): return 0.0
	for u in s.units:
		if u.enemy or u.kind!="villager": continue
		# Garrisoning a worker on arrival remains valid for the camp.
		if u.mode in ["idle","sheltered"] and u.pos.distance_to(t.point)<=t.radius:
			g.worker = u.id
			return 1.0
	return 0.5

func _equipment(s, m, task: Dictionary, g: Dictionary) -> float:
	if g.tech=="":
		# Their next wave targets the less prepared line. A researched
		# upgrade counts only while troops of that type are still there.
		if weak<0:
			var strengths := []
			for i in 2:
				var kind: String = choices[i].unit
				var n: int = m.near(s,s.sites[fronts[i]],250,[kind]).size()
				strengths.append(n*2 if m.count("tech_upgrade_"+kind)>0 else n)
			weak = 1 if strengths[1] < strengths[0] else 0
		var armor: bool = g.type=="armor"
		var ranged: bool = choices[weak]["enemy" if armor else "unit"]=="archer"
		var branch := "ranged" if ranged else "melee"
		var stat := "armor" if armor else "damage"
		g.tech = "tech_upgrade_"+branch+"_"+stat
		g.stat = stat
		task.title = "Prioritize %s %s" % [branch,stat]
		task.hint = "%s face %s. Research this %s first [%s]." % [
			str(choices[weak].name).capitalize(),choices[weak].foes,stat,g.tech]
	if not first_tech.has(g.stat): return 0.0
	var first: Dictionary = first_tech[g.stat]
	var label: String = g.stat.capitalize()+" choice"
	if first.tech!=g.tech:
		metrics[label] = "Wrong upgrade"
		return -1.0
	metrics[label] = "Prepared" if first.time<task.opens else "%.1f s" % (first.time-task.opens)
	return 1.0

func update(s, m, dt: float) -> void:
	if s.scenario==6: _builders(s,m)
	# Remember which upgrade finished first even if it preceded the cue.
	if s.scenario==5:
		for stat in ["armor","damage"]:
			if first_tech.has(stat): continue
			for branch in ["melee","ranged"]:
				var tech: String = "tech_upgrade_"+branch+"_"+stat
				if m.count(tech)>0:
					first_tech[stat] = {"tech":tech,"time":m.now}
					break
	for id in goals:
		if not m.active(id): continue
		var task: Dictionary = m.tasks[id]
		var g: Dictionary = goals[id]
		var progress := 0.0
		match g.type:
			"villagers":
				var tc: Dictionary = s.units[g.tc]
				if tc.get("idle_time",0.0)>0.0: g.idle+=dt
				metrics["Idle until quota"] = "%.1f s" % g.idle
				progress = float(tc.villagers_trained)/g.count
				if g.idle>4.001: progress = -1.0
			"defend":
				progress = _defense(s,m,task,g,dt)
			"camp":
				progress = _staffed(s,m,task,g)
			"tower":
				progress = _protect(s,m,task,g,dt)
			"veterans":
				progress = float(m.count(g.tech))
			"armor","weapon":
				progress = _equipment(s,m,task,g)
			"age":
				progress = 1.0 if built.size()>=1 else 0.0
			"castle":
				if built.size()>=2: progress += 0.5
				progress += 0.25*mini(2,m.count("produce_knight"))
		if progress<0.0: m.fail(id)
		elif progress>=1.0: m.complete(id)
		else: m.set_progress(id,progress)

	# A fast opening draws the next attack earlier. Keep its original
	# deadline so a quick player never loses time for production or travel.
	if m.current().is_empty():
		for task in m.tasks:
			if task.state=="waiting":
				task.opens = minf(task.opens,m.now+2.0)
				break
