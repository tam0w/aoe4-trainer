extends RefCounted
## Optional opponent orders. A detour spends real movement time and leaves
## the unit's post, raid route and weapon timers intact.
const Spec = preload("res://src/scenario_spec.gd")
const Stats = preload("res://src/combat_stats.gd")
const Charge = preload("res://src/charge.gd")
const RANGED := Spec.RANGED_FOOT
const EXPOSED := RANGED + Spec.SIEGE + ["villager","monk","trader"]
const DECISION := 0.23

static func _order(s, u: Dictionary, goal: Vector2, duration: float) -> void:
	u.micro_goal=goal
	u.micro_end=s.elapsed+duration
	u.micro_heading=u.pos.direction_to(goal)

static func move(s, u: Dictionary, dt: float) -> void:
	u.engage_at=s.elapsed
	var speed: float=u.get("speed",s.pace(u.kind))
	s.terrain.move(u,u.micro_goal,speed*dt)

static func _threat(s, u: Dictionary, melee_only: bool) -> Dictionary:
	var best: float=0.7*s.weapon_range(u.kind) if melee_only else 5*Stats.TILE
	var result: Dictionary={}
	for v in s.units:
		if v.enemy or v.kind not in Spec.RAIDERS: continue
		var distance: float=u.pos.distance_to(v.pos)
		if distance>=best or not s.Combat._available(s,v): continue
		if Stats.DATA[v.kind].attack=="melee":
			if not s.terrain.can_step(v.pos,u.pos): continue
		elif melee_only: continue
		best=distance
		result=v
	return result

# Prefer passing behind a healthy ally. If none can cover, take a short
# step away from contact. Never turn a retreat into a trip across the map.
static func _pull_back(s, u: Dictionary, kite: bool) -> bool:
	var threat:=_threat(s,u,kite)
	if threat.is_empty(): return false
	var away: Vector2=threat.pos.direction_to(u.pos)
	if away==Vector2.ZERO: away=Vector2.RIGHT.rotated(u.id*2.4)
	var distance:=2.0*Stats.TILE if kite else 3.0*Stats.TILE
	var goal: Vector2=u.pos
	var best:=INF
	for ally in s.units:
		if not ally.enemy or ally.id==u.id or ally.kind not in Spec.LAND_ARMY or ally.hp<=0.35: continue
		if kite and Stats.DATA[ally.kind].attack!="melee": continue
		if not s.Combat._available(s,ally): continue
		var behind: Vector2=ally.pos+threat.pos.direction_to(ally.pos)*90.0
		# Leave room to run past the ally instead of walking through it.
		var lane:=Geometry2D.get_closest_point_to_segment(ally.pos,u.pos,behind)
		if lane.distance_to(ally.pos)<35.0:
			var side:=away.orthogonal()
			behind+=side*(78.0 if (lane-ally.pos).dot(side)>=0 else -78.0)
		behind=behind.clamp(Vector2.ZERO,s.terrain.LIMIT)
		var offset: Vector2=behind-u.pos
		if offset.dot(away)<50.0 or offset.length()>distance: continue
		var cost:=offset.length()+absf(offset.cross(away))
		if cost>=best or not s.terrain.can_step(u.pos,behind): continue
		goal=behind
		best=cost
	if goal==u.pos:
		for angle in [0.0,0.7,-0.7]:
			var offset:=away.rotated(angle)*distance
			var point: Vector2=(u.pos+offset).clamp(Vector2.ZERO,s.terrain.LIMIT)
			if point.distance_to(u.pos)<45 or not s.terrain.can_step(u.pos,point): continue
			goal=point
			break
	if goal==u.pos: return false
	if kite and not u.has("raid_target") and goal.distance_to(u.dest)>s.Combat.LEASH: return false
	# Leave time to aim the next shot, just as a player would.
	var settle: float=s.Combat.AttackTiming.AIM+2.0/30.0 if s.windup else 0.1
	if kite and u.cooldown<=settle: return false
	_order(s,u,goal,u.cooldown-settle if kite else 2.4)
	return true

static func _clear(a: Vector2, b: Vector2, spears: Array) -> bool:
	for spear in spears:
		var nearest:=Geometry2D.get_closest_point_to_segment(spear.pos,a,b)
		if nearest.distance_to(spear.pos)<Charge.BRACE_REACH: return false
	return true

# Look for a viable two-leg run around a screen. A player can still move
# spears into the new charge lane during the detour.
static func _flank(s, u: Dictionary) -> void:
	var prey: Dictionary={}
	var spears: Array=[]
	var priority: Array=s.Combat.PRIORITIES.get(u.get("hunt",""),EXPOSED)
	var nearest: float=8*Stats.TILE if u.has("raid_target") else s.Combat.LEASH
	for v in s.units:
		if v.enemy or not s.Combat._available(s,v): continue
		if v.kind=="spearman":
			if u.pos.distance_to(v.pos)<8*Stats.TILE: spears.append(v)
			continue
		if v.kind not in priority: continue
		var d: float=u.pos.distance_to(v.pos)
		if d>=nearest or not s.terrain.can_step(u.pos,v.pos): continue
		if not u.has("raid_target") and u.dest.distance_to(v.pos)>s.Combat.LEASH: continue
		nearest=d
		prey=v
	if prey.is_empty() or nearest<Charge.MIN_RUN or _clear(u.pos,prey.pos,spears): return
	var side: Vector2=u.pos.direction_to(prey.pos).orthogonal()
	var mid: Vector2=u.pos.lerp(prey.pos,0.5)
	for width in [1.5,2.25,3.0]:
		for sign_value in [1,-1]:
			var point: Vector2=mid+side*width*Stats.TILE*sign_value
			if point!=point.clamp(Vector2.ZERO,s.terrain.LIMIT): continue
			if not _clear(u.pos,point,spears) or not _clear(point,prey.pos,spears): continue
			if not s.terrain.can_step(u.pos,point) or not s.terrain.can_step(point,prey.pos): continue
			var duration: float=u.pos.distance_to(point)/u.get("speed",s.pace(u.kind))+0.25
			_order(s,u,point,duration)
			u.flank_victim=prey.id
			u.flank_until=s.elapsed+duration+3.0
			return

static func plan(s, u: Dictionary) -> void:
	if u.has("flank_victim"):
		var prey: Dictionary=s.units[u.flank_victim]
		if s.elapsed>=u.flank_until or not s.Combat._available(s,prey) or u.pos.distance_to(prey.pos)>8*Stats.TILE or not s.terrain.can_step(u.pos,prey.pos):
			u.erase("flank_victim")
			u.erase("micro_goal")
	if u.has("micro_goal") and (s.elapsed>=u.micro_end or u.pos.distance_to(u.micro_goal)<4):
		u.erase("micro_goal")
	if not u.has("micro_goal"): u.erase("micro_heading")
	if u.mode!="idle" or s.elapsed<u.get("stunned_until",0.0) or not s.Combat._available(s,u):
		u.erase("micro_heading")
		u.erase("micro_goal")
		u.erase("flank_victim")
		return
	if s.elapsed<u.get("decision_at",0.0): return
	u.decision_at=s.elapsed+DECISION
	if u.get("withdraw_wounded",false) and u.hp<=0.35 and s.elapsed>=u.get("withdraw_ready",0.0):
		if _pull_back(s,u,false):
			u.erase("flank_victim")
			u.withdraw_ready=s.elapsed+6.0
			return
	if u.has("micro_goal") or u.has("flank_victim"): return
	if u.get("kite",false) and u.cooldown>0.2 and u.has("released_at") and s.elapsed-u.released_at>=0.15:
		_pull_back(s,u,true)
	if u.get("flank_spears",false) and not u.get("charging",false) and u.cooldown<=0:
		_flank(s,u)

# Estimate packing at the current position only. A volley cannot follow
# troops that split after release.
static func cluster_bonus(s, target: Dictionary) -> float:
	if target.kind not in Spec.PEOPLE: return 0.0
	var radius: float=s.Volley.BLAST+0.5*s.Volley.SPREAD
	var bonus:=0.0
	for other in s.units:
		if other.enemy or other.id==target.id or other.kind not in Spec.PEOPLE: continue
		if target.pos.distance_squared_to(other.pos)>radius*radius: continue
		if not s.Combat._available(s,other): continue
		bonus+=520.0 if other.kind in RANGED else 350.0
	return bonus
