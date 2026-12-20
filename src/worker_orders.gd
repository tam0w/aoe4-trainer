extends RefCounted
## Each gatherer carries one abstract load. Only the type and the worker's
## task are simulated, without a shared resource bank or spending rules.
const CAMPS := {"mill":"food","mining_camp":"ore","lumber_camp":"wood"}

static func _alive(b: Dictionary) -> bool:
	return b.hp>0 and not b.enemy and not b.get("withdrawn",false)

static func _worker(u: Dictionary) -> bool:
	return u.kind=="villager" and _alive(u) and u.mode not in ["aboard","sheltered"]

static func _resource(s,u: Dictionary) -> String:
	if u.has("resource"): return u.resource
	if u.has("farm_id"): return "food"
	# Existing drills define a short gathering route near a camp. Resolve
	# its type after all placements have spawned, independent of row order.
	var point: Vector2=u.get("work_post",u.get("origin",u.pos))
	var best := 300.0
	var cargo := "food"
	for b in s.units:
		if b.kind not in CAMPS or not _alive(b): continue
		var dist: float=point.distance_to(b.pos)
		if dist>=best or not s.terrain.reachable(point,b.pos): continue
		best=dist
		cargo=CAMPS[b.kind]
	return cargo

static func can_drop(s,u: Dictionary,b: Dictionary) -> bool:
	if not _alive(b) or not u.get("carrying",false): return false
	return b.kind=="town_center" or (b.kind in CAMPS and CAMPS[b.kind]==_resource(s,u))

static func occupied(s,id: int,except := -1) -> bool:
	for u in s.units:
		if u.id==except or u.get("farm_id",-1)!=id or not _alive(u): continue
		if u.mode!="idle" or u.has("resume_job"): return true
	return false

static func _farmer(s,b: Dictionary) -> int:
	var best := INF
	var chosen := -1
	for id in s.active():
		var u: Dictionary=s.units[id]
		if not _worker(u) or not s.terrain.reachable(u.pos,b.pos): continue
		if u.get("farm_id",-1)==b.id: return id
		var dist: float=u.pos.distance_squared_to(b.pos)
		if dist<best:
			best=dist
			chosen=id
	return chosen if chosen>=0 and not occupied(s,b.id,chosen) else -1

static func order(s,id: int) -> String:
	if s.finished or s._menu or s.pending or id<0 or id>=s.units.size(): return ""
	var b: Dictionary=s.units[id]
	if not _alive(b): return ""
	if b.kind=="farm": return "farm" if _farmer(s,b)>=0 else ""
	if b.kind=="town_center" or b.kind in CAMPS:
		for i in s.active():
			var u: Dictionary=s.units[i]
			if _worker(u) and can_drop(s,u,b) and s.terrain.reachable(u.pos,b.pos): return "deposit"
	return ""

static func issue(s,id: int,shift: bool) -> bool:
	if s._menu or s.pending or id<0 or id>=s.units.size(): return false
	var b: Dictionary=s.units[id]
	if not _alive(b) or (b.kind!="farm" and b.kind not in CAMPS): return false
	var ids := []
	var mode := "farm" if b.kind=="farm" else "deposit"
	if mode=="farm":
		if not s.active().any(func(i):return _worker(s.units[i])): return false
		var worker := _farmer(s,b)
		if worker<0:
			s._note("Farm occupied" if occupied(s,id) else "No route to the farm")
			return true
		ids.append(worker)
	else:
		var loaded := false
		var compatible := false
		for i in s.active():
			var u: Dictionary=s.units[i]
			if not _worker(u) or not u.get("carrying",false): continue
			loaded=true
			if not can_drop(s,u,b): continue
			compatible=true
			if s.terrain.reachable(u.pos,b.pos): ids.append(i)
		if not loaded: return false
		if ids.is_empty():
			s._note("No route to the camp" if compatible else "This camp accepts "+CAMPS[b.kind]+" only")
			return true
	for i in ids:
		s._direct(s.units[i],mode,b.pos,id,shift)
	s._orders+=1
	if s.action_observer.is_valid(): s.action_observer.call(s,mode,ids)
	return true

# The dedicated command temporarily interrupts each selected worker and
# preserves their queue. A manual right click instead replaces that queue.
static func drop_off(s) -> void:
	var ids := []
	var loaded := false
	for i in s.active():
		var u: Dictionary=s.units[i]
		if not _worker(u) or not u.get("carrying",false) or u.mode in ["deposit","boarding"] or u.has("resume_job"): continue
		loaded=true
		var best := INF
		var chosen := -1
		for b in s.units:
			if not can_drop(s,u,b) or not s.terrain.reachable(u.pos,b.pos): continue
			var dist: float=u.pos.distance_squared_to(b.pos)
			if dist>=best: continue
			chosen=b.id
			best=dist
		if chosen<0: continue
		var job := {"mode":u.mode,"pos":u.pos,"dest":u.dest,"origin":u.get("origin",u.pos),"target":u.target,"path":u.path.duplicate(true)}
		s._direct(u,"deposit",s.units[chosen].pos,chosen,false)
		if job.mode!="idle": u.drop_job=job
		ids.append(i)
	s.pending=""
	if ids.is_empty():
		s._note("No reachable drop-off" if loaded else "No resources to drop off")
		return
	s._orders+=1
	if s.action_observer.is_valid(): s.action_observer.call(s,"villager_drop_off",ids)

static func cancel(u: Dictionary) -> void:
	u.erase("farm_id")
	u.erase("drop_job")

# Validate again at the head of the Shift queue. A farm can have been
# claimed, a boat can have changed banks, or a camp can have fallen.
static func begin(s,u: Dictionary,mode: String,id: int) -> bool:
	if mode in ["seeking","returning"]: return true
	if mode=="farm" or mode=="deposit":
		if id<0 or id>=s.units.size(): return false
		var b: Dictionary=s.units[id]
		if not _alive(b) or not s.terrain.reachable(u.pos,b.pos): return false
		if mode=="farm":
			if b.kind!="farm" or occupied(s,id,u.id): return false
			cancel(u)
			u.farm_id=id
		else:
			if not can_drop(s,u,b): return false
			if u.mode=="patrol":
				u.drop_job={"mode":u.mode,"pos":u.pos,"dest":u.dest,"origin":u.origin,"target":u.target,"path":[]}
		u.ordered=true
	else: cancel(u)
	return true

static func arrive(s,u: Dictionary) -> bool:
	if u.mode=="deposit":
		if u.pos==u.dest and u.target>=0 and can_drop(s,u,s.units[u.target]):
			u.carrying=false
			u.erase("resource")
		if u.has("drop_job"):
			var job: Dictionary=u.drop_job
			u.erase("drop_job")
			if u.path.is_empty():
				u.resume_job=job
				s._direct(u,"returning",job.pos,-1,false)
				return true
	elif u.mode=="farm" and u.has("farm_id"):
		var b: Dictionary=s.units[u.farm_id]
		if _alive(b) and u.pos==b.pos:
			u.mode="patrol"
			u.origin=(b.pos+Vector2(-31,24)).clamp(Vector2.ZERO,s.terrain.LIMIT)
			u.dest=(b.pos+Vector2(31,24)).clamp(Vector2.ZERO,s.terrain.LIMIT)
			u.carrying=true
			u.resource="food"
			u.gather_until=s.elapsed+0.8
			return u.path.is_empty()
		cancel(u)
	return false

static func step(s,u: Dictionary) -> void:
	if u.get("carrying",false):
		if not u.has("resource"): u.resource=_resource(s,u)
	else: u.erase("resource")
	if u.has("farm_id"):
		if not _alive(s.units[u.farm_id]):
			cancel(u)
			if u.has("resume_job"):
				u.resume_job.mode="idle"
				u.resume_job.dest=u.resume_job.pos
			elif u.mode in ["farm","patrol"]:
				u.mode="idle"
				s._arrive(u)
		elif u.mode=="idle" and not u.has("resume_job"): cancel(u)
	if u.mode=="deposit" and (not u.get("carrying",false) or not _alive(s.units[u.target])): s._arrive(u)
