extends RefCounted
## Both exercises start in the field. Score the units that actually arrived
## together, regardless of how the player selected them or issued the orders.
const NAMES := {"knight":"knights", "spearman":"spearmen", "archer":"archers"}
const COUNTERED := {"knight":"archer", "spearman":"horseman", "archer":"spearman"}
var _rng := RandomNumberGenerator.new()
var _lines := []
var _engines := []
var _goals := {}
var _site := Vector2.ZERO
var _front := 1
var metrics := {}
var _exposure := 0.0

func setup(s, m, rng: RandomNumberGenerator) -> void:
	_rng.seed = rng.randi()
	_site = s.sites[_rng.randi_range(0,1)]
	s.camera = _site
	if s.scenario == 9: _reinforcements(s,m)
	else: _convoy(s,m)
	update(s,m,0.0)

func _reinforcements(s,m) -> void:
	_front = 1 if _rng.randf()<0.5 else -1
	var types: Array = s._shuffle(["knight","archer","spearman"])
	var side := 1 if _rng.randf()<0.5 else -1
	for i in 2:
		var start := _site+Vector2(_rng.randf_range(-80,80),side*_rng.randf_range(180,230))
		var veterans: Array = s._squad(types[i],_rng.randi_range(3,4),start)
		s.groups[i+1] = veterans.duplicate()
		_lines.append({"kind":types[i],"members":veterans,"side":side,"point":start})
		side *= -1
	for wave in 2:
		for lane in 2:
			var opens := 32.0*wave+(0 if lane==0 else _rng.randi_range(3,5))
			var id: int = m.add("Reinforce the flank","",_site,opens+27,opens,120)
			_goals[id] = {"line":lane,"wave":wave,"held":0.0,"raid":[]}

func _arrivals(s,m,id: int,g: Dictionary,t: Dictionary) -> void:
	# The next pair of attacks starts wherever the player left fewer guards.
	if id==2:
		var counts := []
		for line in _lines:
			counts.append(m.near(s,line.point,220,s.MILITARY).size())
		if counts[1]<counts[0] or (counts[1]==counts[0] and _rng.randf()<0.5):
			g.line = 1
			_goals[id+1].line = 0
	var line: Dictionary = _lines[g.line]
	var count := _rng.randi_range(2,3)
	var entry := _site+Vector2(_front*_rng.randf_range(-565,-460),line.side*_rng.randf_range(65,150))
	var recruits: Array = s._squad(line.kind,count,entry)
	g.recruits = recruits
	g.deployed = []
	for uid in recruits:
		var u: Dictionary = s.units[uid]
		s._direct(u,"move",_site+Vector2(-190*_front,line.side*100)+(u.pos-entry),-1,false)
	line.members.append_array(recruits)
	var x := _rng.randf_range(130,245) if g.wave==0 else _rng.randf_range(-160,-60)
	line.point = _site+Vector2(x*_front,line.side*_rng.randf_range(245,325))
	t.point = line.point
	t.title = "G%d · Add %d %s and defend" % [g.line+1,count,NAMES[line.kind]]
	g.raid = m.raid(s,COUNTERED[line.kind],_rng.randi_range(3,5),t.point+Vector2(480*_front,100*line.side),t.point)

func _joined(s,m,g: Dictionary,t: Dictionary) -> bool:
	var line: Dictionary = _lines[g.line]
	var slot: int = g.line+1
	var members: Array = s.groups.get(slot,[])
	var label: String = NAMES[line.kind]
	if members.any(func(uid): return s.units[uid].kind!=line.kind):
		t.hint = "Mixed group. Select just the %s and reset group %d with [hkgroup_set%d]." % [label,slot,slot]
		return false
	# Keep the group intact, but let veterans screen or chase ahead. New
	# arrivals must actually receive a field order and help the active flank.
	if not line.members.all(func(uid): return uid in members):
		t.hint = "Add %d incoming %s to group %d [hkgroup_add%d]." % [g.recruits.size(),label,slot,slot]
		return false
	if not g.has("joined"):
		g.joined = m.now
		var join_time: float = m.now-t.opens
		metrics["Last group edit"] = "%.1f s" % join_time
	for uid in g.recruits:
		var recruit: Dictionary = s.units[uid]
		if uid in g.deployed or not recruit.get("ordered",false): continue
		var engaged: bool = g.raid.any(func(enemy):
			return not s.units[enemy].get("withdrawn",false) and s.units[enemy].pos.distance_to(recruit.pos)<185)
		if engaged or recruit.pos.distance_to(t.point)<=265:
			g.deployed.append(uid)
	if g.deployed.size()<g.recruits.size():
		t.hint = "Send the new %s to help the flank [hkgroup_select%d]." % [label,slot]
		return false
	t.hint = "Group %d ready. Drive off the raid." % slot
	return m.has_routed(s,g.raid)

func _convoy(s,m) -> void:
	var side := 1 if _rng.randf()<0.5 else -1
	var start := _site+Vector2(-side*_rng.randf_range(340,390),_rng.randf_range(-80,80))
	_engines = s._squad("siege",2,start)
	s._squad("spearman",_rng.randi_range(3,5),start+Vector2(0,110))
	s._squad("knight",_rng.randi_range(3,5),_site+Vector2(0,170))
	for wave in 2:
		var point := _site+Vector2(wave*side*_rng.randf_range(350,435),_rng.randf_range(-100,100))
		var opens := 31.0*wave
		var title := "Escort both engines to the site" if wave==0 else "Escort both engines past the site"
		var id: int = m.add(title,"Hold for 2s with both engines [pick_all_siege] and at least 2 spearmen [pick_all_infantry].",
			point,opens+24,opens,152)
		_goals[id] = {"escort":true,"held":0.0}
		opens += _rng.randi_range(2,4)
		var intercept: int = m.add("Intercept the flank raid","",point,opens+26,opens,70)
		_goals[intercept] = {"escort":false,"held":0.0,"raid":[],"damage":0.0}

func _flank(s,m,g: Dictionary,t: Dictionary) -> void:
	var side := 1 if _rng.randf()<0.5 else -1
	var offset := Vector2(_rng.randf_range(-90,90),side*_rng.randf_range(310,360))
	if m.near(s,t.point+offset,205,s.MILITARY).size()>m.near(s,t.point-offset,205,s.MILITARY).size():
		offset *= -1
	var destination: Vector2 = t.point
	t.point += offset
	t.title = "Intercept the %s raid" % ("upper" if offset.y<0 else "lower")
	# Riders come through the marked approach, then turn toward the engines.
	g.raid = m.raid(s,"horseman",_rng.randi_range(3,5),t.point+offset,destination,77)
	g.destination = destination
	for uid in g.raid:
		s.units[uid].waypoint = t.point+Vector2(_rng.randf_range(-80,80),0)

func _screen(s,m,g: Dictionary,t: Dictionary,dt: float) -> bool:
	var exposed: Dictionary = {}
	for i in _engines.size():
		var engine: Dictionary = s.units[_engines[i]]
		if m.near(s,engine.pos,155,s.MILITARY).size()>=2: continue
		for uid in g.raid:
			var rider: Dictionary = s.units[uid]
			if not rider.get("withdrawn",false) and rider.pos.distance_to(engine.pos)<105:
				exposed = engine
				break
	# Keep chasing the actual convoy, including if it was redirected mid-raid.
	for uid in g.raid:
		var rider: Dictionary = s.units[uid]
		if rider.waypoint != rider.raid_target: continue
		rider.raid_target = s.units[_engines[uid%2]].pos
		rider.waypoint = rider.raid_target
	if not exposed.is_empty():
		exposed.flash = 0.18
		exposed.hp = maxf(0.12,exposed.hp-0.1*dt)
		g.damage += dt
		_exposure+=dt
		metrics["Siege exposed"] = "%.1f s" % _exposure
		t.hint = "Engines exposed. Send two guards within %ds." % ceili(maxf(0,3.0-g.damage))
	else:
		t.hint = "Drive off the riders. Keep the engines covered if they break through."
	# The approach marker is advice. Any effective defense of the convoy
	# counts, including stopping the wave on the far side of the marker.
	if not m.has_routed(s,g.raid): return false
	if not g.get("advanced",false):
		t.hint = "Raid repelled. Continue the escort to the destination."
		return false
	return true

func update(s,m,dt: float) -> void:
	for id in m.current():
		var t: Dictionary = m.tasks[id]
		var g: Dictionary = _goals[id]
		var ready := false
		if s.scenario==9:
			if g.raid.is_empty(): _arrivals(s,m,id,g,t)
			ready = _joined(s,m,g,t)
		elif g.escort:
			ready = m.near(s,t.point,t.radius,["siege"]).size()==2 and m.near(s,t.point,t.radius,["spearman"]).size()>=2
		else:
			if g.raid.is_empty(): _flank(s,m,g,t)
			if _engines.all(func(uid): return s.units[uid].pos.distance_to(g.destination)<=235):
				g.advanced = true
			ready = _screen(s,m,g,t,dt)
			if g.damage>=2.999: m.fail(id)
		if g.has("raid"):
			var engaged: bool = s.scenario==10 or g.deployed.size()==g.recruits.size()
			m.set_progress(id,0.9*m.routed_count(s,g.raid)/g.raid.size() if engaged else 0.0)
			if ready: m.complete(id)
		else:
			g.held = g.held+dt if ready else 0.0
			m.set_progress(id,g.held/2.0)
			if g.held>=1.999: m.complete(id)
	# Fast responses bring the next pair forward without compressing its window.
	if m.current().is_empty() and m.tasks[1].state!="waiting" and m.tasks[2].state=="waiting":
		var advance: float = m.tasks[2].opens-m.now-2.0
		if advance>0:
			for i in [2,3]:
				m.tasks[i].opens -= advance
				m.tasks[i].due -= advance
