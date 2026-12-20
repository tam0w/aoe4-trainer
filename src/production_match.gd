extends RefCounted
## Production is credited on completion. A rally changes where future units go,
## so players can also recover a missed rally by moving those already trained.
const TYPES := preload("res://src/economy_match.gd").TYPES
const TOWNS := ["home", "expansion"]
var centers := []
var workers := []
var extra := -1
var mill_offset := Vector2.ZERO
var quota := 0
var flanks := []
var waves := {}
var first := 0
var second := -1
var metrics := {}
var idle := [0.0,0.0]
var soldiers := 0
var restarted := false
var reblocked := false

func setup(s, m, rng: RandomNumberGenerator) -> void:
	if s.scenario == 11:
		_towns(s,m,rng)
	else:
		var direction := 1 if rng.randi_range(0,1) else -1
		for side in [direction,-direction]:
			flanks.append(s.HOME + Vector2(side*rng.randi_range(515,595),rng.randi_range(110,340)))
		first = rng.randi_range(0,2)
		if s.scenario == 12: _composition(m,rng)
		else: _blocked(s,m,rng)
	update(s,m,0.0)

func _towns(s, m, rng: RandomNumberGenerator) -> void:
	var sign_y := 1 if rng.randi_range(0,1) else -1
	var expansion: Vector2 = s.HOME+Vector2(rng.randi_range(1310,1630),sign_y*rng.randi_range(580,920))
	centers = [m.near(s,s.HOME,10,["town_center"])[0],s._spawn("town_center",expansion)]
	quota = rng.randi_range(7,8)
	m.add("%d villagers each · ≤4s idle per TC"%quota,"",s.HOME,quota*4+6)
	var camps := [["lumber_camp","wood"],["mining_camp","gold"]]
	if rng.randi_range(0,1): camps.reverse()
	for i in 2:
		var offset := Vector2((-1 if i==0 else 1)*rng.randi_range(340,435),rng.randi_range(110,245))
		var point: Vector2 = s.units[centers[i]].pos+offset
		s._spawn(camps[i][0],point)
		var need := rng.randi_range(3,4)
		workers.append(need)
		m.add("%d %s villagers on %s"%[need,TOWNS[i],camps[i][1]],
			"Cycle [pick_next_town] and rally here. Only new villagers from the %s TC count."%TOWNS[i],
			point,25+i*3,0,170)
	# Keep the 170-unit camp rings disjoint so a worker can't staff both.
	mill_offset = Vector2(rng.randi_range(-50,50),rng.randi_range(460,520))
	m.add("Staff a new mill","",Vector2.INF,46.0,25.1,170)

func _staff(s, m, id: int, town: int) -> int:
	var t: Dictionary = m.tasks[id]
	var count := 0
	for uid in m.near(s,t.point,t.radius,["villager"]):
		var u: Dictionary = s.units[uid]
		if u.get("producer",-1)==centers[town] and u.mode=="idle": count+=1
	return count

func _tick_towns(s,m,dt: float) -> void:
	var home: int = s.units[centers[0]].villagers_trained
	var away: int = s.units[centers[1]].villagers_trained
	m.tasks[0].hint = "Home %d/%d · Expansion %d/%d. [select_all_town_centers] and Shift + [train_villager] split a batch."%[home,quota,away,quota]
	for i in 2:
		var tc: Dictionary = s.units[centers[i]]
		if tc.villagers_trained<quota and tc.get("idle_time",0.0)>0.0: idle[i]+=dt
		metrics[TOWNS[i].capitalize()+" idle to quota"] = "%.1f s"%idle[i]
		if idle[i]>4.001: m.fail(0)
	_credit(m,0,mini(home,quota)+mini(away,quota),quota*2)
	for i in 2:
		if m.active(1+i): _credit(m,1+i,_staff(s,m,1+i,i),workers[i])
	if not m.active(3): return
	var t: Dictionary = m.tasks[3]
	if extra < 0:
		# Commit the new camp only after observing the player's production.
		extra = 0 if home>away else 1
		t.point = s.units[centers[extra]].pos+mill_offset
		s._spawn("mill",t.point)
		t.title = "2 %s villagers at the mill"%TOWNS[extra]
		t.hint = "Redirect the %s TC rally. Keep %d of its workers at their first camp."%[TOWNS[extra],workers[extra]]
	var original := mini(workers[extra],_staff(s,m,1+extra,extra))
	_credit(m,3,original+mini(2,_staff(s,m,3,extra)),workers[extra]+2)

func _composition(m,rng: RandomNumberGenerator) -> void:
	_wave(m,0,rng.randi_range(2,3),0,30)
	_wave(m,1,rng.randi_range(2,3),rng.randi_range(11,14),44)
	var split := rng.randi_range(30,33)
	for side in 2: _wave(m,side,2,split,split+29)

func _blocked(s,m,rng: RandomNumberGenerator) -> void:
	s.population_limit = s.population()
	for building in s.units:
		if building.kind not in ["town_center",TYPES[first].building]: continue
		var cmd: String = "train_villager" if building.kind=="town_center" else TYPES[first].train
		for i in rng.randi_range(2,3): building.queue.append(cmd)
		building.progress = 4.0
	m.add("Restart both stalled queues",
		"Idle villager [pick_next_idle_worker] · Dark Age [select_inline_menu_1] · House [build_house] (+10)",
		s.HOME,12)
	quota = rng.randi_range(6,8)
	m.add("Train %d villagers"%quota,
		"Keep training [train_villager] while you add houses. Watch for a second block.",s.HOME,quota*4+12)
	soldiers = rng.randi_range(5,7)
	var kind: Dictionary = TYPES[first]
	m.add("Train %d %s"%[soldiers,kind.name],"Keep the %s producing [%s]."%[
		str(kind.building).replace("_"," "),kind.train],s.HOME+s.base_offsets[kind.building],soldiers*4+12)
	m.add("Avoid another population block","Add housing before the next unit finishes.",
		s.HOME,maxi(quota,soldiers)*4+12,12)

func _tick_blocked(s,m) -> void:
	var villagers: int = m.count("train_villager")
	var troops: int = m.count(TYPES[first].train)
	_credit(m,0,mini(1,villagers)+mini(1,troops),2)
	_credit(m,1,villagers,quota)
	_credit(m,2,troops,soldiers)
	if not restarted and villagers>0 and troops>0:
		restarted = true
		metrics["Queues resumed"] = "%.1f s"%m.now
		m.tasks[3].opens = minf(m.tasks[3].opens,m.now)
	if not restarted: return
	# A second house is needed even with the smallest pair of quotas.
	if s.blocked(): reblocked = true
	if not m.active(3): return
	if reblocked:
		m.fail(3)
	else:
		_credit(m,3,mini(villagers,quota)+mini(troops,soldiers),quota+soldiers)

func _wave(m,side: int,count: int,opens: float,due: float) -> void:
	var id: int = m.add("Watch the flank","",flanks[side],due,opens,195)
	waves[id] = {"side":side,"count":count,"needs":{},"raids":{},"engaged":{}}

func _response(s,m) -> int:
	# TYPES is in counter order. Read the army and the queues, including
	# early investments on the second flank, and force a different matchup.
	var strongest := -1
	var response := (first+1)%3
	for i in 3:
		if (i+1)%3==first: continue
		var amount: int = m.count(TYPES[i].train)
		for u in s.units:
			if u.kind==TYPES[i].building: amount += u.queue.count(TYPES[i].train)
		if amount>strongest:
			strongest = amount
			response = (i+1)%3
	return response

func _launch(s,m,id: int,w: Dictionary) -> void:
	var t: Dictionary = m.tasks[id]
	var direction := -1 if t.point.x < s.HOME.x else 1
	var flank := "West" if direction<0 else "East"
	var paired: bool = s.scenario==12 and id>=2
	if w.side==1 and second<0: second = _response(s,m)
	var index: int = first if w.side==0 else second
	w.needs[index] = w.count
	if paired and w.side==0: w.needs[3-first-second] = 2
	var raids := PackedStringArray()
	var counters := PackedStringArray()
	for i in w.needs:
		var kind: Dictionary = TYPES[i]
		raids.append(kind.foes)
		counters.append(kind.name)
		# The west flank borders the map edge. Approach from the south on
		# that side to preserve the same production window as the east flank.
		var approach := Vector2(590,-170 if raids.size()==1 else 220)
		if direction<0: approach = Vector2(-115 if raids.size()==1 else 105,600)
		w.raids[i] = m.raid(s,kind.enemy,w.needs[i]+1,t.point+approach,t.point,42)
	t.title = flank+" · Counter "+" + ".join(raids)
	if paired:
		t.hint = "Intercept with %s. Keep both flanks covered."%" and ".join(counters)
	else:
		var kind: Dictionary = TYPES[index]
		t.hint = "Use %s. Rally [%s] here and train [%s]."%[kind.name,s.BUILDING_KEYS[kind.building],kind.train]

func _tick_waves(s,m) -> void:
	for id in waves:
		if not m.active(id): continue
		var w: Dictionary = waves[id]
		if w.needs.is_empty(): _launch(s,m,id,w)
		var t: Dictionary = m.tasks[id]
		var routed := 0
		var total := 0
		for i in w.needs:
			var kind: Dictionary = TYPES[i]
			var ids: Array = w.raids[i]
			total += ids.size()
			routed += m.routed_count(s,ids)
			# Track a correct queue as soon as the player responds. A cancelled
			# queue can never supply a counter or win an engagement on its own.
			if id<2 and not w.has("queued"):
				var ready: bool = m.count(kind.train)>0
				if not ready:
					ready = s.units.any(func(u): return u.kind==kind.building and kind.train in u.queue)
				if ready:
					w.queued = true
					var key := "First counter" if id==0 else "Queue switch"
					metrics[key] = "Prepared" if m.now<=t.opens+0.001 else "%.1f s"%(m.now-t.opens)
			if w.engaged.has(i): continue
			for uid in ids:
				var raider: Dictionary = s.units[uid]
				if raider.get("withdrawn",false): continue
				# Require a matching unit to join this particular fight. A
				# defender can meet the enemy anywhere along its actual route.
				if not m.near(s,raider.pos,225,[kind.unit]).is_empty():
					w.engaged[i] = true
					break
		if routed==total:
			if w.engaged.size()==w.needs.size(): m.complete(id)
			else:
				t.title = "Missing counter · "+("West" if t.point.x<s.HOME.x else "East")
				m.fail(id)
		else: m.set_progress(id,float(routed)/total)

func _credit(m,id: int,amount: int,need: int) -> void:
	if amount>=need: m.complete(id)
	else: m.set_progress(id,float(amount)/need)

func update(s,m,dt: float) -> void:
	match s.scenario:
		11: _tick_towns(s,m,dt)
		12: _tick_waves(s,m)
		13: _tick_blocked(s,m)
