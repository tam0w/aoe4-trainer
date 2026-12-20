extends RefCounted
## The same objective types run in the editor, saved files and built-in drills.
## All transient details live in the match, never on the shared design.
const RESPONSES := {
	"knight":["spearman"], "horseman":["spearman"], "scout":["spearman"],
	"spearman":["archer"], "archer":["horseman","knight"], "manatarms":["crossbowman","knight"],
	"crossbowman":["horseman","archer"],"handcannoneer":["horseman","archer"]
}
const NAMES := {"spearman":"spearmen","archer":"archers","knight":"knights",
	"horseman":"horsemen","scout":"scouts","manatarms":"men-at-arms",
	"crossbowman":"crossbowmen","handcannoneer":"handcannoneers"}

static func adapt(s,fallback: String="archer") -> String:
	# Pick the enemy that counters the largest investment, including queues.
	var choices := {"archer":["spearman"],"horseman":["archer","crossbowman","handcannoneer"],"spearman":["horseman","knight"],"crossbowman":["manatarms"]}
	var best := 0
	var answer := fallback
	for enemy in choices:
		var count := 0
		for u in s.units:
			if u.enemy: continue
			if u.kind in choices[enemy]: count+=1
			for cmd in u.queue:
				if cmd.trim_prefix("produce_").trim_prefix("train_") in choices[enemy]: count+=1
		if count>best:
			best=count
			answer=enemy
	return answer

static func setup(s,m,design: Dictionary) -> void:
	for i in design.goals.size():
		var g: Dictionary = design.goals[i]
		var ids: Array = m.scenario.squads.get(g.subject,[])
		var st: Dictionary = m.scenario.states[i]
		if g.rule in ["defend","route","garrison"] and g.get("recover",0)>0:
			# Exposed villagers begin gathering so a shelter order remembers
			# their workplace and an enemy hit can interrupt it.
			for id in m.near(s,m.tasks[i].point,175,["villager"]):
				var worker: Dictionary=s.units[id]
				if worker.mode=="idle": _gather(s,worker,m.tasks[i].point)
		match g.rule:
			"queue":
				if g.get("precise",false) and g.key=="train_villager" and not ids.is_empty() and s.units[ids[0]].kind=="town_center":
					# Make queue state legible both on the global tray and at each TC.
					st.reserves={}
					s.units[ids[0]].show_idle=true
					for u in s.units:
						if u.enemy or u.kind!="town_center" or u.id in ids: continue
						if u.queue.is_empty(): u.queue.assign([g.key,g.key])
						st.reserves[u.id]=u.queue.count(g.key)
			"produce":
				if g.get("precise",false) and design.goals.size()==1 and g.key in ["train_villager","train_spearman"] and s.population()>0:
					# A separated production goal keeps the original population block.
					for b in s.units:
						if b.enemy or b.kind!=s.TRAIN[g.key]: continue
						s.population_limit=s.population()
						b.queue.append(g.key)
						b.progress=s.queue_seconds(b)
						break
				if g.key=="train_villager" and g.idle>0:
					# The exercise sets income once. Placing an extra Town
					# Center mid-fight cannot create a new starting reserve.
					s.villager_income=maxi(1,s.units.filter(func(u): return not u.enemy and u.kind=="town_center").size())
			"landmark": s.age=mini(4,1+s.units.filter(func(u): return not u.enemy and u.kind=="landmark").size())
			"relocate":
				for id in ids:
					var u: Dictionary = s.units[id]
					if not u.has("work_post"): s._direct(u,"patrol",u.pos+Vector2(16,46),-1,false)
			"block":
				if ids.is_empty(): continue
				for town in s.units:
					if town.enemy or town.kind!="town_center": continue
					st.town=town.id
					s.population_limit=s.population()
					st.initial_limit=s.population_limit
					for building in [town,s.units[ids[0]]]:
						var key: String = "train_villager" if building.kind=="town_center" else g.key
						for n in mini(2,g.count): building.queue.append(key)
						building.progress=s.queue_seconds(building)
					break

static func _order(m,st: Dictionary,i: int) -> void:
	if st.time<0: st.time=maxf(0,m.now-m.tasks[i].opens)

static func _wrong(m,st: Dictionary,why: String) -> void:
	st.wrong=true
	st.feedback=why
	m.scenario.reason=why

static func _new_building(s,m,key: String,p: Vector2,radius: float) -> int:
	for id in m.near(s,p,radius,[key]):
		if not m.scenario.squads.values().any(func(rows): return id in rows): return id
	return -1

static func _staffed(s,m,g: Dictionary,tc: int) -> int:
	var count := 0
	for id in m.near(s,Vector2(g.x,g.y),g.radius,["villager"]):
		var worker: Dictionary = s.units[id]
		if worker.get("producer",-1)!=tc or worker.has("resume_job"): continue
		if worker.mode=="idle":
			worker.work_post=Vector2(g.x,g.y)
			_gather(s,worker,worker.work_post)
		if worker.mode=="patrol" and worker.get("work_post",Vector2.INF)==Vector2(g.x,g.y): count+=1
	return count

static func _staff(s,m,g: Dictionary,st: Dictionary,tc: int,i: int) -> void:
	var n := _staffed(s,m,g,tc)
	if n>0 or s.units[tc].rally.distance_to(Vector2(g.x,g.y))<=g.radius: _order(m,st,i)
	m.set_progress(i,float(n)/g.count)
	if n<g.count: return
	# Redirecting the next batch should leave the first camp staffed.
	for j in i:
		var prev: Dictionary = m.scenario.design.goals[j]
		if prev.rule!="staff" or prev.subject!=g.subject or m.tasks[j].state!="done": continue
		if _staffed(s,m,prev,tc)<prev.count:
			m.tasks[i].hint="Return %d villagers to the previous camp too."%prev.count
			return
	st.done=true

static func _relocate(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int,dt: float) -> void:
	if not g.get("precise",false) and not st.has("depleted"):
		st.depleted=true
		for id in ids:
			var u: Dictionary = s.units[id]
			if u.has("resume_job") and u.resume_job.mode=="patrol":
				u.resume_job.mode="idle"
				u.resume_job.dest=u.resume_job.pos
			elif u.mode=="patrol":
				u.mode="idle"
				s._arrive(u)
	var building := _new_building(s,m,g.key,Vector2(g.x,g.y),g.radius)
	if building>=0: _order(m,st,i)
	var working := 0
	for id in ids:
		var worker: Dictionary = s.units[id]
		if worker.hp<=0 or worker.mode=="aboard" or worker.has("resume_job"): continue
		if worker.mode=="idle":
			if building<0 or worker.pos.distance_to(s.units[building].pos)>185:
				s.worker_seconds_lost+=dt
				continue
			worker.workplace=building
			worker.work_post=s.units[building].pos
			var path: Vector2 = worker.pos.direction_to(s.units[building].pos)*45
			s._direct(worker,"patrol",worker.pos+path,-1,false)
		if building>=0 and worker.get("workplace",-1)==building and worker.mode=="patrol" and worker.pos.distance_to(s.units[building].pos)<=185:
			working+=1
	st.held=st.held+dt if working==ids.size() else 0.0
	m.set_progress(i,(working+st.held/g.hold)/(ids.size()+1))
	st.done=st.held>=g.hold-0.0001

static func _block(s,m,g: Dictionary,st: Dictionary,id: int,i: int) -> void:
	if not st.has("town"):
		_wrong(m,st,"Missing Town Center")
		return
	var workers: int = s.units[st.town].villagers_trained
	var troops := 0
	for u in s.units:
		if u.get("producer",-1)==id and u.kind==g.key.trim_prefix("produce_").trim_prefix("train_"): troops+=1
	if s.population_limit>st.initial_limit:
		_order(m,st,i)
		if s.blocked():
			_wrong(m,st,"Another population block")
			return
	m.set_progress(i,float(mini(g.count,workers)+mini(g.count,troops))/(2*g.count))
	st.done=workers>=g.count and troops>=g.count

static func _counter(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int) -> void:
	var enemy: String = s.units[ids[0]].kind
	var kinds: Array = RESPONSES[enemy]
	var task: Dictionary = m.tasks[i]
	if not st.has("revealed"):
		st.revealed=true
		task.title=g.title+" · Counter "+NAMES[enemy]
		task.hint=g.hint+" Use %s."%NAMES[kinds[0]]
	# A counter must strike the specified wave. The combat observer links
	# that strike to the actual queue, rally or field order.
	m.set_progress(i,float(m.routed_count(s,ids))/ids.size())
	if m.has_routed(s,ids):
		if not st.get("deployed",false): _wrong(m,st,"No counter joined the fight")
		elif g.get("precise",false) and 2*st.get("counter_hits",{}).size()<ids.size():
			_wrong(m,st,"Counters reached fewer than half the raiders")
		else: st.done=true

static func _gather(s,worker: Dictionary,p: Vector2) -> void:
	var offset: Vector2=(p-worker.pos).limit_length(45)
	if offset.length()<15: offset=Vector2(12,33)
	s._direct(worker,"patrol",worker.pos+offset,-1,false)

static func recovered(s,m,g: Dictionary,i: int) -> bool:
	var task: Dictionary=m.tasks[i]
	var p: Vector2=task.point
	var working := 0
	for id in m.near(s,p,175,["villager"]):
		var u: Dictionary=s.units[id]
		if u.has("resume_job"): continue
		# The original crew and replacements both count. A villager merely
		# crossing the site or en route to shelter is not back at work.
		if u.mode=="idle": _gather(s,u,p)
		if u.mode=="patrol" and u.dest.distance_to(p)<=175 and u.origin.distance_to(p)<=175:
			working+=1
	if working>=g.recover:
		task.title=g.title
		return true
	task.title="Return workers · %d / %d"%[working,g.recover]
	task.hint="Send villagers back to camp [return_villagers_to_work] or rally replacements here."
	m.set_progress(i,0.75+0.25*working/g.recover)
	if m.now>=task.due-0.0001: m.scenario.reason="Workers still away from camp"
	return false

static func _protect(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int,dt: float) -> void:
	var p: Vector2 = m.tasks[i].point
	var crew: Array = m.near(s,p,g.radius,["villager"])
	if not crew.is_empty(): st.staffed=true
	elif not st.has("staffed"):
		for worker in s.units:
			if worker.kind=="villager" and worker.has("resume_job") and worker.resume_job.pos.distance_to(p)<=g.radius:
				st.staffed=true
				break
	if crew.any(func(uid): return s.units[uid].hp<=0.5):
		_wrong(m,st,"Workers lost half their health")
		return
	for uid in m.near(s,p,g.radius,["outpost","keep","town_center"]):
		var tower: Dictionary = s.units[uid]
		if tower.get("sheltered_count",0)==0: continue
		_order(m,st,i)
		if ids.any(func(rid): return s.units[rid].get("garrison_hit_by",-1)==uid): st.fired=true
	var empty: bool = st.get("staffed",false) and crew.is_empty()
	var arrived: bool = ids.all(func(id): return s.units[id].get("withdrawn",false) or s.units[id].pos.distance_to(p)<160)
	st.held=st.held+dt if empty and arrived else 0.0
	if st.held>=3 and not s.lethal:
		for uid in ids: s.units[uid].withdrawn=true
		st.evacuated=true
	m.set_progress(i,float(m.routed_count(s,ids))/ids.size())
	if m.has_routed(s,ids):
		st.done=st.get("fired",false) or st.get("evacuated",false) or ids.any(func(id): return s.units[id].get("engaged",false))
		if st.done and g.get("recover",0)>0: st.done=recovered(s,m,g,i)

static func update_goal(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int,dt: float) -> void:
	match g.rule:
		"staff": _staff(s,m,g,st,ids[0],i)
		"relocate": _relocate(s,m,g,st,ids,i,dt)
		"block": _block(s,m,g,st,ids[0],i)
		"counter","adapt": _counter(s,m,g,st,ids,i)
		"garrison": _protect(s,m,g,st,ids,i,dt)
		"priority":
			var other: String = g.key.replace("melee","ranged") if "melee" in g.key else g.key.replace("ranged","melee")
			if m.count(other)>0: _wrong(m,st,"Wrong upgrade first")
			if s.units.any(func(u): return g.key in u.queue): _order(m,st,i)
			st.done=m.count(g.key)>0
		"landmark":
			var b := _new_building(s,m,"landmark",Vector2(g.x,g.y),g.radius)
			if b<0: return
			_order(m,st,i)
			m.set_progress(i,0.5)
			for uid in m.near(s,s.units[b].pos,135,["villager"]):
				if s.units[uid].mode=="idle" and s.units[uid].has("origin"):
					st.done=true
					break

static func observe(s,m,g: Dictionary,st: Dictionary,squad: Array,cmd: String,ids: Array,when: float) -> void:
	if not g.get("precise",false): return
	if g.rule in ["build","landmark"]:
		if not cmd.begins_with("build_") and not cmd.begins_with("landmark_"): return
		var b: Dictionary=s.units.back()
		var key: String="landmark" if g.rule=="landmark" else g.key
		if b.kind!=key or b.pos.distance_to(Vector2(g.x,g.y))>g.radius: return
		var builders:=ids.filter(func(id):return s.units[id].kind=="villager")
		if builders.size()>g.count:
			_wrong(m,st,"Too many builders pulled from work")
		elif not builders.is_empty():
			st.site=b.id
			st.builders=builders
			st.time=when
	elif g.rule=="queue" and st.has("reserves") and cmd==g.key and not ids.any(func(id):return id in squad):
		st.corrections+=1
		st.feedback="Queued at the busy Town Center"
	elif g.rule=="staff" and cmd=="select" and not ids.is_empty() and ids[0] in squad:
		st.selected=when

static func _other_crews(s,m,ids: Array) -> bool:
	for u in s.units:
		if not u.has("work_post") or u.id in ids: continue
		if u.has("resume_job"): return false
		if u.pos.distance_to(u.work_post)<=180:
			if u.mode=="idle": _gather(s,u,u.work_post)
			if u.mode=="patrol" and u.dest.distance_to(u.work_post)<=180: continue
		# A simultaneous move for a different active camp is valid.
		var redirect:=false
		for j in m.current():
			var goal: Dictionary=m.scenario.design.goals[j]
			if goal.rule!="relocate" or u.id not in m.scenario.squads.get(goal.subject,[]): continue
			if u.dest.distance_to(Vector2(goal.x,goal.y))<=goal.radius+140:
				redirect=true
				break
		if not redirect: return false
	return true

static func check_discipline(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int,_dt: float) -> void:
	if not g.get("precise",false) or st.wrong: return
	match g.rule:
		"shelter","relocate":
			if not _other_crews(s,m,ids):
				if not st.get("disrupted",false):
					st.corrections+=1
					st.disrupted=true
				st.feedback="Other workers left their jobs"
				st.done=false
				m.set_progress(i,minf(0.9,m.tasks[i].progress))
			elif st.done and st.get("disrupted",false): st.feedback="Other workers returned"
		"build","landmark":
			# A building order creates a blueprint immediately. Credit waits
			# until the chosen builder reaches it, even if another is nearby.
			st.done=false
			if not st.has("site"): return
			m.set_progress(i,0.5)
			for id in st.builders:
				var u: Dictionary=s.units[id]
				if u.mode=="idle" and u.pos.distance_to(s.units[st.site].pos)<=140:
					if s.units[st.site].kind in ["lumber_camp","mining_camp","mill"]:
						u.work_post=s.units[st.site].pos
						_gather(s,u,u.work_post)
					st.done=true
					break
		"queue":
			if not st.has("reserves"): return
			var tc: Dictionary=s.units[ids[0]]
			var amount: int=tc.queue.count(g.key)+tc.villagers_trained
			st.done=amount>=g.count
			for id in st.reserves:
				var b: Dictionary=s.units[id]
				if b.queue.count(g.key)+b.villagers_trained!=st.reserves[id]:
					if not st.has("split"): st.corrections+=1
					st.split=true
					st.feedback="Changed the busy Town Center's queue"
					st.done=false
					st.time=-1.0
			if st.done and st.time<0: st.time=maxf(0,m.now-m.tasks[i].opens)
			m.set_progress(i,float(amount)/g.count)
		"staff":
			for u in s.units:
				if not u.enemy and u.kind=="town_center" and u.id not in ids and u.rally.distance_to(Vector2(g.x,g.y))<=g.radius:
					st.done=false
					if not st.has("split"): st.corrections+=1
					st.split=true
					st.feedback="Both Town Centers rallied to one camp"

# Short gathering routes survive a shelter order. Active workers cannot
# be collected by an idle-worker command.
static func start_work(s,worker: Dictionary) -> void:
	worker.work_post=worker.pos
	var direction := Vector2.from_angle(worker.id*2.39996)
	_gather(s,worker,worker.pos+direction*42.0)
