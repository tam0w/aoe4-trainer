extends RefCounted
## A defense needs a deployed squad and a routed wave. Only the control
## group drill additionally requires a recall followed by an order.
const LABEL := {"knight":"knights", "archer":"archers", "spearman":"spearmen"}
const OPPONENT := {"archer":"spearman","spearman":"horseman","knight":"archer"}
const GROUP_HINT := "Recall one group with only these types, then send it against the raid. Use any slot. No shared members."
var _rng := RandomNumberGenerator.new()
var _attacks: Dictionary = {}
var _rescues: Dictionary = {}
var _riders: Array = []
var _production: int
var _unit: String
var _quota: int
var _fronts: Array = []
var metrics := {}
var _totals := {}
var _samples := {}

func _record(key: String, delay: float) -> void:
	_totals[key] = _totals.get(key,0.0)+maxf(0.0,delay)
	_samples[key] = _samples.get(key,0)+1
	metrics[key] = "%.2f s" % (_totals[key]/_samples[key])

func setup(s, m, rng: RandomNumberGenerator) -> void:
	_rng.seed = rng.randi()
	var first := _rng.randi_range(0,1)
	var site: Vector2 = s.sites[first]
	s.camera = site
	match s.scenario:
		2: _knights(s,m,site)
		3: _two_fronts(s,m,first)
		7: _groups(s,m,site)
	_produce(s,m,s.scenario==2)
	# Expose the initial injuries and raids before the clock starts.
	update(s,m,0.0)

func _produce(s,m,knights: bool) -> void:
	_unit = "produce_knight" if knights else "train_villager"
	_quota = _rng.randi_range(2,3) if knights else 7
	var point: Vector2 = s.HOME + s.base_offsets.stable if knights else s.HOME
	if knights:
		_production = m.add("Train %d knights at home" % _quota,"Stable [pick_all_stables] · [produce_knight]",point,21.0,0.0,95.0)
	else:
		_production = m.add("Train 7 villagers · 4s idle limit","Keep the Town Center working. [select_all_town_centers] · [train_villager]",point,32.0,0.0,95.0)

func _deploy(s,kind: String,minimum: int,center: Vector2) -> Array:
	var count := minimum+_rng.randi_range(0,2)
	var angle := _rng.randf_range(-0.22,0.22)
	var gap := _rng.randf_range(50.0,58.0)
	var anchor := center+Vector2(_rng.randf_range(-38,38),_rng.randf_range(-14,14))
	var squad := []
	for i in count:
		var offset := Vector2((i-(count-1)*0.5)*gap,12*(i%2)).rotated(angle)
		squad.append(s._spawn(kind,anchor+offset))
	return squad

func _knights(s,m,site: Vector2) -> void:
	_riders = _deploy(s,"knight",4,site+Vector2(-70,75))
	var side := _rng.randi_range(0,1)*2-1
	var second := _rng.randf_range(24.0,27.0)
	for wave in [0.0,second]:
		var safe := site+Vector2(-410,side*240)
		var id: int = m.add("Pull the wounded knight clear",
			"Move just the rider with the red cross away from the fight. Stay safe for 1.5s in any direction.",safe,wave+18,wave,118.0)
		_rescues[id] = {"rider":-1,"held":0.0}
		var needed := _rng.randi_range(2,3)
		_defend(m,site,{"knight":needed},"archer",wave+_rng.randf_range(1.0,3.0),wave+21,
			"Cover the flank with %d fit knights" % needed,1)
		side *= -1
	_defend(m,s.HOME,{"knight":2},"horseman",21.0,40.0,"Protect home with 2 knights",side)
	_defend(m,site,{"knight":3},"horseman",second+16,second+33,"Regroup 3 fit knights at the site",-1)

func _two_fronts(s,m,first:int) -> void:
	_deploy(s,"archer",3,s.HOME+Vector2(12,225))
	for i in 2:
		var slot := (first+i)%2
		var site: Vector2 = s.sites[slot]
		var kind := "knight" if i==0 else "archer"
		_deploy(s,kind,4,site+Vector2(-55,90))
		var squad := {kind:_rng.randi_range(3,4)}
		var threat := "archer" if i==0 else "spearman"
		var title := "Hold %s with %d %s" % [s.SITES[slot],squad[kind],LABEL[kind]]
		_fronts.append({"point":site,"need":squad,"enemy":threat,"title":title})
		_defend(m,site,squad,threat,i*_rng.randf_range(2.0,5.0),20.0+i*4,title)
	_defend(m,s.HOME,{"archer":2},"horseman",25.0,45.0,"Protect home with 2 archers")
	# The counterattack hits the less protected site first. Resolve its
	# location at contact so global selections can change the next threat.
	for i in 2:
		var front: Dictionary = _fronts[i]
		var id := _defend(m,front.point,front.need,front.enemy,29.0+i*11,51.0+i*10,front.title)
		_attacks[id].counter = i

func _groups(s,m,site: Vector2) -> void:
	_deploy(s,"spearman",3,site+Vector2(-90,85))
	_deploy(s,"archer",3,site+Vector2(-90,235))
	_deploy(s,"knight",3,site+Vector2(-90,-90))
	var roles: Array = s._shuffle(["knight","archer","spearman"])
	var side := _rng.randi_range(0,1)*2-1
	for i in 3:
		var solo: String = roles[i]
		var pair := {roles[(i+1)%3]:2,roles[(i+2)%3]:2}
		var start := i*20.0
		_defend(m,site,pair,OPPONENT[roles[(i+1)%3]],start,start+20,
			"Recall 2 %s + 2 %s" % [LABEL[roles[(i+1)%3]],LABEL[roles[(i+2)%3]]],side,true)
		_defend(m,site,{solo:3},OPPONENT[solo],start+_rng.randf_range(0.5,2.5),start+20,
			"Recall 3 %s in their own group" % LABEL[solo],-side,true)
		side *= -1

func _defend(m,base: Vector2,need: Dictionary,enemy: String,opens: float,due: float,
		title: String,side:=0,grouped:=false) -> int:
	var hint := "Drive off the raiders before they break through. Intercept anywhere along their route."
	if grouped: hint = GROUP_HINT
	var id: int = m.add(title,hint,base,due,opens,155.0)
	_attacks[id] = {"base":base,"need":need,"enemy":enemy,"side":side,"grouped":grouped,
		"answered":false,"breach":0.0,"raid":[],"responded":{}}
	return id

func _launch(s,m,task: Dictionary,attack: Dictionary) -> void:
	if attack.has("counter"):
		if attack.counter==0:
			var n: int = m.near(s,_fronts[0].point,500,s.MILITARY).size()
			var e: int = m.near(s,_fronts[1].point,500,s.MILITARY).size()
			if n>e or (n==e and _rng.randf()<0.5): _fronts.reverse()
		var front: Dictionary = _fronts[attack.counter]
		attack.base = front.point
		attack.need = front.need
		attack.enemy = front.enemy
		task.title = front.title
	# Try several approaches. Prefer one which isn't already occupied.
	var fewest := 999
	for i in 6:
		var side: int = attack.side if attack.side else (1 if i%2 else -1)
		var offset := Vector2(side*_rng.randf_range(245,345),_rng.randf_range(-245,245))
		if attack.base==s.HOME: offset.y = _rng.randf_range(230,320)
		var point: Vector2 = attack.base+offset
		var guards: int = m.near(s,point,task.radius,s.MILITARY).size()
		if guards < fewest:
			fewest = guards
			task.point = point
	var origin: Vector2 = task.point + attack.base.direction_to(task.point)*300
	attack.raid = m.raid(s,attack.enemy,3,origin,task.point,86.0)
	# The marker identifies an approach. Riders who meet no resistance
	# continue behind it to threaten the actual site or base.
	for uid in attack.raid:
		var u: Dictionary = s.units[uid]
		u.waypoint = u.raid_target
		u.raid_target = attack.base + (u.waypoint-task.point)*0.5

func _enough(s,ids: Array,need: Dictionary) -> bool:
	for kind in need:
		var count := 0
		for id in ids:
			if s.units[id].kind==kind and (s.scenario!=2 or s.units[id].hp>=0.4):
				count += 1
		if count < need[kind]: return false
	return true

func _response(s,nearby: Array,attack: Dictionary) -> float:
	if not attack.grouped:
		if not _enough(s,nearby,attack.need): return -1.0
		var earliest := INF
		for id in nearby:
			if attack.need.has(s.units[id].kind): earliest = minf(earliest,s.units[id].order_time)
		return earliest
	for slot in s.groups:
		var squad: Array = s.groups[slot]
		if not squad.all(func(id): return attack.need.has(s.units[id].kind)): continue
		if s.groups.keys().any(func(other): return other!=slot and s.groups[other].any(func(id): return id in squad)): continue
		# Count a single recalled order once the front of the group engages.
		# Slower members may still be marching when the wave breaks.
		for lead in squad:
			if lead not in nearby or s.units[lead].get("order_group",-1)!=slot: continue
			var dispatched := squad.filter(func(id): return s.units[id].get("order_group",-1)==slot and s.units[id].order_time==s.units[lead].order_time)
			if _enough(s,dispatched,attack.need): return s.units[lead].order_time
	return -1.0

func _defense(s,m,id: int,attack: Dictionary,dt: float) -> void:
	var task: Dictionary = m.tasks[id]
	if attack.raid.is_empty(): _launch(s,m,task,attack)
	var remaining := 0
	var breached := false
	for uid in attack.raid:
		var enemy: Dictionary = s.units[uid]
		if enemy.get("withdrawn",false): continue
		remaining += 1
		var nearby: Array = m.near(s,enemy.pos,315,s.MILITARY)
		if enemy.pos.distance_to(attack.base)<105 and nearby.is_empty(): breached = true
		for guard in nearby:
			var unit: Dictionary = s.units[guard]
			if unit.get("order_time",-1.0)>=task.opens-0.0001:
				attack.responded[guard] = unit.order_time
	# Different movement speeds can bring a mixed group into contact in
	# stages. Never carry that contact into a new order or another wave.
	var local: Array = attack.responded.keys().filter(func(guard): return s.units[guard].order_time==attack.responded[guard])
	attack.breach = attack.breach+dt if breached else 0.0
	if attack.breach>=2.5:
		task.title = "Raid broke through · "+task.title
		m.fail(id)
		return
	if not attack.answered:
		var response := _response(s,local,attack)
		if response>=0:
			attack.answered = true
			_record("Avg. group order" if attack.grouped else "Avg. defense order",response-task.opens)
	if attack.grouped:
		if attack.answered:
			task.hint = "Group deployed. Drive off the remaining raiders."
		elif _enough(s,local,attack.need):
			task.hint = "Clear shared units [hkgroup_remove_all]. Set one group, recall it, then give the order."
		else:
			task.hint = GROUP_HINT
	m.set_progress(id,(0.25 if attack.answered else 0.0)+0.75*(1.0-float(remaining)/attack.raid.size()))
	if remaining==0:
		if attack.answered:
			m.complete(id)
		else:
			task.title = ("No group order · " if attack.grouped else "Missing defenders · ")+task.title
			m.fail(id)

func update(s,m,dt: float) -> void:
	if m.active(_production):
		m.set_progress(_production,float(m.count(_unit))/_quota)
		if _unit=="train_villager" and s._tc_idle>4.0001:
			m.tasks[_production].title = "Town Center idle over 4s"
			m.fail(_production)
		elif m.count(_unit)>=_quota: m.complete(_production)
	for id in _rescues:
		if not m.active(id): continue
		var task: Dictionary = m.tasks[id]
		var rescue: Dictionary = _rescues[id]
		if rescue.rider==-1:
			# The opening injury is random. Later attacks catch the most
			# exposed rider, even if the player changed the deployment.
			rescue.rider = _riders[_rng.randi_range(0,_riders.size()-1)]
			if task.opens>0:
				for rider in _riders:
					if s.units[rider].pos.distance_to(task.point)>s.units[rescue.rider].pos.distance_to(task.point):
						rescue.rider = rider
			# If the initial extraction failed, retry it instead of showing
			# two indistinguishable red crosses.
			for rider in _riders:
				if s.units[rider].hp < 0.4: rescue.rider = rider
			s.units[rescue.rider].hp = 0.24
			rescue.injury = s.units[rescue.rider].pos
		var rider: Dictionary = s.units[rescue.rider]
		var pulled: bool = rider.get("order_time",-1.0)>=task.opens-0.0001 and rider.get("order_size",0)==1
		var safe: bool = rider.pos.distance_to(rescue.injury)>=210 and m.near(s,rider.pos,225,s.MILITARY,true).is_empty()
		rescue.held = rescue.held+dt if pulled and safe else 0.0
		m.set_progress(id,rescue.held/1.5)
		if rescue.held>=1.499:
			_record("Avg. retreat order",rider.order_time-task.opens)
			s.units[rescue.rider].hp = 1.0
			m.complete(id)
	for id in _attacks:
		if not m.active(id): continue
		_defense(s,m,id,_attacks[id],dt)

	# A fast defense brings the next wave forward. Keep the spacing
	# between paired objectives and leave time to regroup before the last.
	if m.current().is_empty():
		var next := INF
		var last := 0.0
		for task in m.tasks:
			if task.state=="waiting":
				next = minf(next,task.opens)
				last = maxf(last,task.opens)
		var advance := minf(next-m.now-3.0,last-34.0)
		if advance>0.001:
			for task in m.tasks:
				if task.state=="waiting":
					task.opens -= advance
					task.due -= advance
