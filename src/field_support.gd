extends RefCounted
## Support orders use the same movement and Shift queue as attack orders.
const Stats = preload("res://src/combat_stats.gd")
const Spec = preload("res://src/scenario_spec.gd")
const HEAL_RANGE := Stats.TILE*4
const HEAL_RATE := 7.0
const COMBAT_INTERVAL := 3.0

static func _eligible(s,u: Dictionary,v: Dictionary) -> bool:
	if v.id==u.id or u.enemy!=v.enemy or v.hp<=0 or v.hp>=1.0: return false
	if v.mode in ["sheltered","aboard"] or v.get("withdrawn",false): return false
	if u.kind=="villager":
		if v.kind not in Spec.BUILDINGS and v.kind not in Spec.SIEGE: return false
		return s.terrain.reachable(u.pos,s.terrain.nearest(v.pos,false))
	if u.kind=="monk":
		return v.kind in Spec.LAND_ARMY or v.kind in ["villager","monk","trader"]
	return false

static func order(s,id: int) -> String:
	if s.finished or s._menu or s.pending not in ["","villager_repair","ability_heal"]: return ""
	if id<0 or id>=s.units.size() or s.units[id].enemy: return ""
	for i in s.active():
		var u: Dictionary=s.units[i]
		if u.kind=="villager" and s.pending!="ability_heal" and _eligible(s,u,s.units[id]): return "repair"
		if u.kind=="monk" and s.pending!="villager_repair" and _eligible(s,u,s.units[id]): return "heal"
	return ""

static func issue(s,id: int,shift: bool) -> bool:
	var mode:=order(s,id)
	if mode=="":
		if s.pending=="ability_heal": s._note("Choose a wounded ally")
		elif s.pending=="villager_repair": s._note("Choose a damaged building or siege engine")
		else: return false
		return true
	var ids: Array=[]
	for i in s.active():
		var u: Dictionary=s.units[i]
		if not _eligible(s,u,s.units[id]): continue
		ids.append(i)
		s._direct(u,mode,s.units[id].pos,id,shift)
	if not shift: s.pending=""
	s._orders+=1
	if s.action_observer.is_valid(): s.action_observer.call(s,mode,ids)
	return true

static func _treat(s,u: Dictionary,v: Dictionary,dt: float) -> void:
	var rate:=HEAL_RATE
	if u.kind=="villager":
		# First worker repairs at full speed. Additional workers each add
		# less than the previous one, including when the siege engine moves.
		var n: int=v.get("repairs",0) if v.get("repaired_at",-1.0)==s.elapsed else 0
		rate=(4.0 if v.kind in Spec.SIEGE else 25.0)/sqrt(1.0+n*3.5)
		v.repairs=n+1
		v.repaired_at=s.elapsed
	else:
		if v.get("in_combat_until",-1.0)>s.elapsed: rate*=0.5
		v.healed_at=s.elapsed
	v.hp=minf(1.0,v.hp+dt*rate/s.max_health(v))
	if v.hp>0.9999999: v.hp=1.0

static func step(s,u: Dictionary,dt: float) -> bool:
	if u.mode in ["heal","repair"]:
		var v: Dictionary=s.units[u.target]
		if not _eligible(s,u,v):
			s._arrive(u)
			return true
		var reach:=HEAL_RANGE if u.kind=="monk" else (100.0 if v.kind in Spec.BUILDINGS else 55.0)
		if u.pos.distance_to(v.pos)>reach:
			u.dest=s.terrain.nearest(v.pos,false)
			if not s.terrain.reachable(u.pos,u.dest):
				s._arrive(u)
				return true
			s.terrain.move(u,u.dest,s.pace(u.kind)*dt)
		else:
			_treat(s,u,v,dt)
			if v.hp>=1.0: s._arrive(u)
		return true
	if u.kind!="monk" or u.mode not in ["idle","hold"] or not u.get("auto_heal",true): return false
	var best:=1.0
	var ally: Dictionary={}
	for v in s.units:
		if v.hp>=best or v.get("healed_at",-1.0)==s.elapsed or not _eligible(s,u,v): continue
		if u.pos.distance_squared_to(v.pos)>HEAL_RANGE*HEAL_RANGE: continue
		best=v.hp
		ally=v
	if ally.is_empty(): return false
	_treat(s,u,ally,dt)
	return true
