extends RefCounted
## Villagers keep their work routes while interrupted, seeking shelter or returning.
## The first Town Center is the capital, matching the home hotkey.
const SHELTERS := ["town_center","outpost","keep"]
const BELL_RADIUS := 610.0

func _remember(u: Dictionary) -> void:
	if u.has("resume_job"): return
	u.resume_job = {"pos":u.pos,"mode":u.mode,"dest":u.dest,"origin":u.get("origin",u.pos),
		"target":u.target,"path":u.path.duplicate(true)}

func hit(s, u: Dictionary) -> void:
	if u.mode=="patrol" or u.mode=="returning":
		_remember(u)
		u.mode = "idle"
		u.dest = u.pos
		u.path.clear()
		u.target = -1
	if u.mode=="idle" and u.has("resume_job"):
		u.resume_at = s.elapsed+2.0

func _nearest(s, point: Vector2, spaces: Dictionary) -> int:
	var best := -1
	var distance := INF
	for id in spaces:
		if spaces[id]<=0 or not s.terrain.reachable(point,s.units[id].pos): continue
		var d := point.distance_squared_to(s.units[id].pos)
		if d<distance:
			distance = d
			best = id
	return best

# Season Three set dock repairs to 3 HP/s. The five-tile service
# radius is a trainer approximation. Overlapping docks never stack.
const REPAIR_RATE := 3.0
const REPAIR_TILES := 5.0

func repair_ships(s, dock: Dictionary, dt: float) -> void:
	var range_sq: float = pow(REPAIR_TILES*s.Stats.TILE,2)
	for u in s.units:
		if u.enemy!=dock.enemy or u.hp>=1 or u.hp<=0 or u.kind not in s.Spec.SHIPS: continue
		if u.get("withdrawn",false) or u.get("repaired_at",-1.0)==s.elapsed: continue
		if dock.pos.distance_squared_to(u.pos)>range_sq or not s.terrain.reachable(u.pos,dock.berth): continue
		u.hp = minf(1.0,u.hp+REPAIR_RATE*dt/s.Stats.DATA[u.kind].hp)
		u.repaired_at = s.elapsed

func can_enter(s, u: Dictionary, id: int) -> bool:
	if s.units[id].kind=="dock": return u.kind=="fishing_boat"
	return u.kind in ["villager","monk"] or u.kind in s.Spec.LAND_ARMY

func is_shelter(s, id: int, enemy:=false) -> bool:
	if id<0 or id>=s.units.size(): return false
	var b: Dictionary = s.units[id]
	return b.enemy==enemy and b.hp>0 and (b.kind in SHELTERS or b.kind=="dock")

func capacity(s, id: int) -> int:
	var b: Dictionary=s.units[id]
	return s.Stats.DATA[b.get("stat_kind",b.kind)].capacity

func available(s, id: int, enemy:=false) -> int:
	if not is_shelter(s,id,enemy): return 0
	var spaces: int = capacity(s,id)-s.units[id].get("occupants",0)
	for u in s.units:
		if u.get("shelter_id",-1)==id: spaces-=1
	return spaces

func reserve(s, u: Dictionary, id: int) -> void:
	var dest: Vector2=s.units[id].get("berth",s.units[id].pos)
	if not can_enter(s,u,id) or not s.terrain.reachable(u.pos,dest):
		s._note("No route to shelter")
		return
	_remember(u)
	u.shelter_id = id
	s._direct(u,"seeking",dest,-1,false)

func seek(s, bell: bool) -> void:
	var spaces := {}
	var centers := []
	var selected: Array = s.active()
	for b in s.units:
		if not is_shelter(s,b.id) or b.kind=="dock": continue
		spaces[b.id] = capacity(s,b.id)-b.get("occupants",0)
		if b.kind=="town_center" and b.id in selected: centers.append(b.id)
	for u in s.units:
		if u.has("shelter_id") and spaces.has(u.shelter_id): spaces[u.shelter_id]-=1
	var count := 0
	for u in s.units:
		if u.enemy or u.hp<=0 or u.kind!="villager" or u.mode=="aboard" or u.has("shelter_id"): continue
		if bell:
			if not centers.any(func(id): return s.units[id].pos.distance_to(u.pos)<=BELL_RADIUS): continue
		elif u.id not in selected: continue
		var id := _nearest(s,u.pos,spaces)
		if id<0: continue
		spaces[id]-=1
		reserve(s,u,id)
		count+=1
	s._note("Seeking shelter · %d" % count if count else "No villagers can take shelter")

func arrive(s, u: Dictionary) -> void:
	if u.mode=="seeking":
		var b: Dictionary = s.units[u.shelter_id]
		if b.hp<=0 or u.pos.distance_to(b.get("berth",b.pos))>10:
			release(s,u)
			return
		b.sheltered_count = b.get("sheltered_count",0)+1
		if b.kind=="town_center": u.carrying=false
		u.mode = "sheltered"
		if u.id in s.selected:
			s.selected.erase(u.id)
			if s.active().is_empty(): s.select(s.selected)
	else:
		var job: Dictionary = u.resume_job
		u.mode = job.mode
		u.dest = job.dest
		u.origin = job.origin
		u.target = job.target
		u.path = job.path
		u.erase("resume_job")
		u.erase("resume_at")
		# Shelter released the worker's seat. Recheck the ship and the
		# current shore before resuming instead of reviving a reservation.
		if u.mode=="boarding":
			u.mode="idle"
			u.path.push_front(["boarding",job.dest,job.target])
		# A camp can deplete during shelter. Continue any orders queued
		# after gathering instead of reactivating the exhausted route.
		if u.mode=="idle" and not u.path.is_empty(): s._arrive(u)

func release(s, u: Dictionary) -> void:
	if u.mode=="sheltered":
		var b: Dictionary=s.units[u.shelter_id]
		b.sheltered_count=maxi(0,b.sheltered_count-1)
		var offset:=Vector2.RIGHT.rotated(u.id*2.4)*70
		u.pos=s.terrain.spawn_point(u.kind,u.pos+offset,u.pos,u.kind in s.Spec.SHIPS,false)
	override_order(u)
	u.mode="idle"
	u.dest=u.pos
	u.target=-1
	u.path.clear()

func unload(s) -> void:
	var selected: Array=s.active()
	var count:=0
	for u in s.units:
		if u.mode!="sheltered" or u.get("shelter_id",-1) not in selected: continue
		release(s,u)
		count+=1
	s._note("Ungarrisoned · %d"%count if count else "No units inside")

func evacuate(s, b: Dictionary) -> void:
	for u in s.units:
		if u.get("shelter_id",-1)==b.id: release(s,u)
	b.occupants=0

func resume(s, local:=false) -> void:
	var count := 0
	for u in s.units:
		if u.enemy or u.hp<=0 or u.kind!="villager" or not u.has("resume_job") or u.mode=="returning": continue
		if local and u.get("shelter_id",-1) not in s.active(): continue
		if u.mode=="sheltered":
			var b: Dictionary = s.units[u.shelter_id]
			b.sheltered_count-=1
		u.erase("shelter_id")
		s._direct(u,"returning",u.resume_job.pos,-1,false)
		count+=1
	s._note("Returning to work · %d" % count if count else "No villagers to recall")

func override_order(u: Dictionary) -> void:
	u.erase("shelter_id")
	u.erase("resume_job")
	u.erase("resume_at")
