extends RefCounted
## Combat with casualties. A focus order follows its victim, an attack move
## resumes its route after contact, and guards return to their post.
const Stats = preload("res://src/combat_stats.gd")
const Spec = preload("res://src/scenario_spec.gd")
const Charge = preload("res://src/charge.gd")
const Tactics = preload("res://src/enemy_tactics.gd")
const AttackTiming = preload("res://src/attack_timing.gd")
const LEASH := 500.0
const THREAT := 260.0
const SHELTER_RADIUS := 1200.0

# Resolve incoming charges before individual units advance. Both orderings
# of a charging rider and a stationary spear must give the same result.
static func prepare(s, dt: float) -> void:
	var riders: Array=[]
	var spears: Array=[]
	for u in s.units:
		if u.enemy and (u.get("kite",false) or u.get("flank_spears",false) or u.get("withdraw_wounded",false)):
			Tactics.plan(s,u)
		if u.kind not in ["knight","horseman","spearman"]: continue
		if u.has("micro_goal"):
			if u.get("charging",false): Charge.approach(s,u,{})
			u.braced=false
			continue
		if not _available(s,u):
			u.charging=false
			u.braced=false
			continue
		if u.kind=="spearman":
			spears.append(u)
			continue
		var target: Dictionary={}
		if u.mode in ["focus","idle","attack","patrol"] and s.elapsed>=u.get("stunned_until",0.0):
			if u.get("charging",false) or (u.cooldown<=0 and s.elapsed>=u.get("charge_ready",0.0)):
				target=_target(s,u,s.weapon_range(u.kind),0.0)
		if Charge.approach(s,u,target): riders.append(u)
	for spear in spears:
		var rider:=Charge.brace(s,spear,riders)
		if rider.is_empty(): continue
		if spear.cooldown<=dt:
			_strike(s,spear,rider,1,false)
			spear.cooldown=Stats.DATA.spearman.interval+dt

static func _profile(u: Dictionary) -> String:
	# A generic landmark has no civilization-specific weapon or profile.
	if u.kind=="landmark": return "town_center"
	return u.get("stat_kind",u.kind)

static func _available(s, u: Dictionary) -> bool:
	return u.hp>0 and u.mode not in ["sheltered","aboard"] and not u.get("withdrawn",false) and u.get("ready_at",0.0)<=s.elapsed

static func _kill(s, u: Dictionary) -> void:
	u.hp=0.0
	u.withdrawn=true
	u.path.clear()
	u.queue.clear()
	u.erase("shelter_id")
	u.erase("resume_job")
	if u.kind in s.safety.SHELTERS or u.kind=="dock": s.safety.evacuate(s,u)
	if u.kind=="house" and not u.enemy and s.population_limit>0:
		s.population_limit=maxi(1,s.population_limit-10)
	if u.enemy: return
	if u.kind=="transport_ship": s.Transport.sink(s,u)
	for group in s.groups.values(): group.erase(u.id)
	if u.id in s.selected:
		s.selected.erase(u.id)
		if s.active().is_empty(): s.subgroup=""
		if s.selected.is_empty(): s.cancel()

static func _hit(s, u: Dictionary, target: Dictionary, damage: int, direct: bool) -> void:
	var hp: int=s.max_health(target)
	target.hp=maxf(0.0 if s.lethal else 0.12,target.hp-float(damage)/hp)
	target.flash=0.18
	u.in_combat_until=s.elapsed+s.Support.COMBAT_INTERVAL
	target.in_combat_until=u.in_combat_until
	if u.enemy:
		s.notify_attack(target.pos)
		if target.kind=="villager": s.safety.hit(s,target)
	else:
		u.last_strike=s.elapsed
		u.strike_origin=u.pos
		target.last_hit_by=u.id
		target.last_hit_at=s.elapsed
		if direct:
			if not target.has("focused_by"): target.focused_by={}
			target.focused_by[u.id]=s.elapsed
			target.focus_hit_by=u.id
			target.focus_hit_at=s.elapsed
			if s.action_observer.is_valid(): s.action_observer.call(s,"direct_hit",[u.id,target.id,u.get("attack_input",Vector2(-1,-1))])
		if direct or u.get("ordered",false) or u.has("producer"):
			target.engaged=true
			if s.action_observer.is_valid() and u.has("order_time"):
				s.action_observer.call(s,"contact",[u.id,target.id])
	if target.hp<0.000001 and s.lethal: _kill(s,target)

static func _upgrade(s, name: String) -> int:
	return mini(1,s.match_run.count("tech_upgrade_"+name)) if s.match_run else 0

static func _strike(s, u: Dictionary, target: Dictionary, count: int, direct: bool) -> void:
	var profile: Dictionary=Stats.DATA[u.kind]
	var attack:=0
	var armor:=0
	if profile.attack in ["melee","ranged"]:
		if not u.enemy: attack=_upgrade(s,profile.attack+"_damage")
		elif target.kind in Spec.ARMY: armor=_upgrade(s,profile.attack+"_armor")
	var damage:=Stats.damage(u.kind,_profile(target),attack+s.infantry_bonus(u)+Charge.impact(s,u,target),armor)
	if profile.attack=="melee" and target.kind in Spec.BUILDINGS:
		damage=maxi(1,10-int(Stats.DATA[_profile(target)].armor.get("fire",0)))
	if s.windup and u.kind in Tactics.RANGED:
		s.Projectiles.launch(s,u,target,damage*count,direct)
	else:
		_hit(s,u,target,damage*count,direct)

static func _fire(s, u: Dictionary, target: Dictionary, dt: float) -> void:
	if not s.SiegeTiming.deploy(s,u): return
	if not AttackTiming.ready(s,u,target.id,dt): return
	var profile: Dictionary=Stats.DATA[u.kind]
	var direct: bool=u.mode=="focus" and u.target==target.id
	if u.kind in Tactics.RANGED:
		u.released_at=s.elapsed
		u.release_origin=u.pos
		u.released_end=target.pos
		u.kiting_shot=u.mode in ["attack","focus"] and target.kind in ["knight","spearman","horseman","scout","manatarms"]
		u.released_order=u.get("attack_input",Vector2(-1,-1)).x
	if u.kind=="mangonel":
		s.Volley.launch(s,u,target,direct)
	else:
		_strike(s,u,target,profile.get("burst",1) if u.kind in Spec.WARSHIPS else 1,direct)
	if u.kind=="demolition_ship":
		for other in s.units:
			if other.enemy==u.enemy or other.id==target.id or not _available(s,other): continue
			if target.pos.distance_to(other.pos)<=135.0: _strike(s,u,other,1,false)
		_kill(s,u)
	var interval: float=profile.interval
	if profile.attack=="melee" and target.kind in Spec.BUILDINGS: interval=2.125
	u.cooldown=interval+(u.cooldown if u.cooldown>=-dt-0.0001 else 0.0)

static func fire_ground(s, u: Dictionary, dt: float) -> void:
	var distance: float=u.pos.distance_to(u.dest)
	if distance<Stats.DATA.mangonel.minimum*Stats.TILE:
		s._arrive(u)
		return
	var reach: float=s.weapon_range(u.kind)
	if distance>reach:
		if s.move_unit(u,u.dest,s.pace(u.kind)*dt) and u.pos.distance_to(u.dest)>reach:
			s._note("No route into range")
			s._arrive(u)
		return
	if not s.SiegeTiming.deploy(s,u): return
	if not AttackTiming.ready(s,u,-1,dt): return
	s.Volley.ground(s,u,u.dest)
	u.cooldown=Stats.DATA.mangonel.interval+(u.cooldown if u.cooldown>=-dt-0.0001 else 0.0)
	# Keep firing at the point until a new order, or advance a queued order on release.
	if not u.path.is_empty(): s._arrive(u)

# A visible raider in its warning window may be targeted in advance.
# Approach weapon range, then wait for release without consuming a Shift order.
static func awaiting_target(s, u: Dictionary, dt: float) -> bool:
	var v: Dictionary=s.units[u.target]
	if v.hp<=0 or v.get("ready_at",0.0)<=s.elapsed: return false
	var profile: Dictionary=Stats.DATA[u.kind]
	if profile.damage==0 or u.kind=="ram": return false
	if u.pos.distance_to(v.pos)>s.weapon_range(u.kind):
		s.move_unit(u,v.pos,s.pace(u.kind)*dt)
	return true

# A thin channel can be narrower than a spear's reach. Land troops
# need a continuous bank for melee. Ranged attacks can cross water.
static func blocked_melee(s, u: Dictionary, v: Dictionary) -> bool:
	return s.terrain.mixed and Stats.DATA[u.kind].attack=="melee" and v.kind not in Spec.SHIPS and v.kind!="dock" and not s.terrain.can_step(u.pos,v.pos)

const PRIORITIES := {
	"workers":["villager","trader"],
	"siege":Spec.SIEGE,
	"ranged":Spec.RANGED_FOOT
}

static func _target(s, u: Dictionary, reach: float, minimum: float) -> Dictionary:
	# A direct attack always takes precedence, including mid-reload.
	if u.mode=="focus":
		if u.target<0 or u.target>=s.units.size(): return {}
		var focused: Dictionary=s.units[u.target]
		if not _available(s,focused) or focused.enemy==u.enemy: return {}
		if u.kind=="ram" and focused.kind not in Spec.BUILDINGS: return {}
		return focused
	if u.has("flank_victim"):
		var victim: Dictionary=s.units[u.flank_victim]
		if _available(s,victim): return victim
	# Stay on the same opponent during reload while it is still in
	# range. Always reconsider priorities before the next attack.
	var reloading: bool=u.cooldown>AttackTiming.startup(s,u,u.get("opponent",-1))
	var clusters: bool=u.enemy and u.get("aim_clusters",false) and not reloading
	if (reloading or AttackTiming.aiming(s,u)) and u.has("opponent"):
		var previous: Dictionary=s.units[u.opponent]
		if _available(s,previous):
			var distance: float=u.pos.distance_to(previous.pos)
			if distance>=minimum and distance<=AttackTiming.pursuit_reach(s,u,previous,reach): return previous
	var best:=INF
	var chosen: Dictionary={}
	var raid: bool=u.has("raid_target")
	var guard: bool=u.mode=="idle" and not raid
	var acquire:=maxf(LEASH,reach)
	var priority: Array=PRIORITIES.get(u.get("hunt",""),[])
	for v in s.units:
		if u.enemy==v.enemy: continue
		var preferred: bool=v.kind in priority
		var search:=maxf(acquire,8*Stats.TILE) if preferred else acquire
		if u.pos.distance_squared_to(v.pos)>search*search or not _available(s,v): continue
		var building: bool=v.kind in Spec.BUILDINGS
		if u.kind=="ram" and not building: continue
		var d: float=v.pos.distance_to(u.pos)
		if d<minimum or (u.mode=="hold" and d>reach): continue
		# A directed raid rides past distractions on the way in. Allow the
		# raiders to fight a blocker, or find a fallback once at the camp.
		if not priority.is_empty() and not preferred and d>reach and u.pos.distance_to(u.raid_target)>LEASH:
			continue
		if d<=reach and blocked_melee(s,u,v) and not s.terrain.reachable(u.pos,v.pos): continue
		if d>reach:
			if guard and u.dest.distance_to(v.pos)>acquire: continue
			if raid and u.get("pursuit_origin",u.pos).distance_to(v.pos)>search: continue
			if s.terrain.mixed and not s.terrain.reachable(u.pos,v.pos): continue
		var cost:=d
		if d>reach: cost+=100.0
		# Avoid a building drawing away an entire squad from a live threat.
		# Rams and trebuchets instead prioritize structures.
		if building: cost+=-1500.0 if u.kind in ["ram","siege"] else 1300.0
		if u.enemy:
			if preferred: cost-=1500.0
			if clusters and d<=reach:
				cost-=Tactics.cluster_bonus(s,v)
			if raid and v.kind=="villager": cost-=130.0
			if v.kind in Spec.RAIDERS: cost-=60.0
			cost-=65.0*(1.0-float(v.hp))
		if cost<best:
			best=cost
			chosen=v
	if not chosen.is_empty(): u.opponent=chosen.id
	else: u.erase("opponent")
	return chosen

static func _hostile_worker(s, u: Dictionary, dt: float) -> void:
	if not u.has("work_origin"): u.work_origin=u.pos
	var danger:=INF
	var threat:=Vector2.ZERO
	for v in s.units:
		if v.enemy or v.kind not in Spec.RAIDERS or not _available(s,v): continue
		var dist: float=v.pos.distance_to(u.pos)
		if dist<danger:
			if s.terrain.mixed and not s.terrain.reachable(u.pos,v.pos) and (dist>s.weapon_range(v.kind) or blocked_melee(s,v,u)): continue
			danger=dist
			threat=v.pos
	if danger<=THREAT or u.flash>0 or (u.mode=="sheltered" and danger<650):
		u.resume_at=s.elapsed+3.5
	if u.mode=="sheltered":
		if s.elapsed<u.resume_at: return
		s.safety.release(s,u)
	if s.elapsed<u.get("resume_at",0.0) or u.has("shelter_id"):
		if not u.has("shelter_id") and s.elapsed>=u.get("next_search",0.0):
			u.next_search=s.elapsed+0.4
			var nearest:=SHELTER_RADIUS
			for b in s.units:
				if not b.enemy or b.kind not in s.safety.SHELTERS or b.hp<=0: continue
				var distance: float=b.pos.distance_to(u.pos)
				if distance>nearest or s.safety.available(s,b.id,true)<=0: continue
				if not s.terrain.reachable(u.pos,b.pos): continue
				nearest=distance
				u.shelter_id=b.id
		u.mode="escaping"
		if u.has("shelter_id"):
			u.dest=s.units[u.shelter_id].pos
		elif danger<INF:
			var away:=threat.direction_to(u.pos) if threat!=u.pos else Vector2.RIGHT.rotated(u.id*2.4)
			u.dest=(u.pos+away*300).clamp(Vector2.ZERO,Vector2(4200,4200))
	else:
		u.erase("shelter_id")
		u.dest=u.work_origin
		u.mode="idle"
	if u.pos!=u.dest: s.move_unit(u,u.dest,s.pace(u.kind)*dt)
	if u.has("shelter_id") and u.pos.distance_to(u.dest)<10:
		var b: Dictionary=s.units[u.shelter_id]
		b.sheltered_count=b.get("sheltered_count",0)+1
		u.resume_at=maxf(u.get("resume_at",0.0),s.elapsed+1.5)
		u.mode="sheltered"

static func step(s, u: Dictionary, dt: float) -> bool:
	if u.get("braced",false): return true
	if u.has("micro_goal"):
		Tactics.move(s,u,dt)
		return true
	if u.enemy and u.kind=="villager":
		_hostile_worker(s,u,dt)
		return true
	if u.mode in ["move","seeking","deposit","returning","sheltered","aboard"]: return false
	if u.kind=="villager" and u.mode!="focus": return false
	var stats: Dictionary=Stats.DATA[u.kind]
	if stats.damage==0: return false
	var reach: float=s.weapon_range(u.kind)
	var minimum: float=stats.minimum*Stats.TILE
	var speed: float=u.get("speed",s.pace(u.kind))
	var target: Dictionary
	if u.get("charging",false) and _available(s,s.units[u.charge_target]):
		target=s.units[u.charge_target]
		reach=Charge.STRIKE
		speed*=Charge.SPEED
	else:
		target=_target(s,u,reach,minimum)
	if not target.is_empty():
		u.engage_at=s.elapsed
		var dist: float=target.pos.distance_to(u.pos)
		if stats.attack=="melee" and target.kind in Spec.BUILDINGS: reach=Stats.TILE*(1.0 if u.kind=="villager" else 1.25)
		reach=AttackTiming.pursuit_reach(s,u,target,reach)
		if dist<=reach and not blocked_melee(s,u,target):
			if dist>=minimum: _fire(s,u,target,dt)
		else:
			if u.has("raid_target") and not u.has("pursuit_origin"): u.pursuit_origin=u.pos
			var reached: bool=s.move_unit(u,target.pos,speed*dt)
			if reached and u.mode=="focus" and (u.pos.distance_to(target.pos)>reach or blocked_melee(s,u,target)):
				s._arrive(u)
		return true
	u.erase("pursuit_origin")
	if u.mode=="focus":
		s._arrive(u)
		return true
	if u.has("raid_target"):
		if u.pos.distance_to(u.waypoint)<12: u.waypoint=u.raid_target
		s.move_unit(u,u.waypoint,speed*dt)
		return true
	if u.mode=="idle" and u.pos!=u.dest:
		s.move_unit(u,u.dest,speed*dt)
		return true
	return false

static func threat_range(s, u: Dictionary) -> float:
	if not _available(s,u): return 0.0
	if u.kind in s.safety.SHELTERS:
		if u.kind=="keep" or _profile(u)=="capital_town_center": return 8.0*Stats.TILE
		if u.get("sheltered_count",0)+u.get("occupants",0)>0: return 6.0*Stats.TILE
		return 0.0
	if u.kind in Spec.BUILDINGS or Stats.DATA[u.kind].damage==0: return 0.0
	return s.weapon_range(u.kind)

# The data set lists the keep bow but omits garrison weapons. Model their
# arrows separately: each occupant fires once per volley after ranged armor.
static func building(s, u: Dictionary) -> void:
	if u.kind not in s.safety.SHELTERS or s.historic: return
	var keep: bool=u.kind=="keep"
	var capital: bool=_profile(u)=="capital_town_center"
	var crew: int=u.get("sheltered_count",0)+u.get("occupants",0)
	var base: bool=(keep or capital) and u.get("base_ready",0.0)<=s.elapsed
	var volley: bool=crew>0 and u.get("crew_ready",0.0)<=s.elapsed
	if not base and not volley: return
	var reach:=threat_range(s,u)
	if u.target>=0:
		var marked: Dictionary=s.units[u.target]
		if marked.hp>0 and marked.get("ready_at",0.0)>s.elapsed and u.pos.distance_to(marked.pos)<=reach: return
	var best:=INF
	var target: Dictionary={}
	for v in s.units:
		if v.enemy==u.enemy or v.kind in Spec.BUILDINGS or not _available(s,v): continue
		var dist: float=v.pos.distance_to(u.pos)
		if dist>reach: continue
		if dist<best or u.target==v.id:
			target=v
			best=dist
			if u.target==v.id: break
	if target.is_empty(): return
	var attack:=0 if u.enemy else _upgrade(s,"ranged_damage")
	var bonus:=_upgrade(s,"ranged_armor") if u.enemy and target.kind in Spec.ARMY else 0
	var armor: int=Stats.DATA[target.kind].armor.get("ranged",0)+bonus
	var total:=0
	if base:
		total=Stats.damage("keep",target.kind,attack,bonus) if keep else maxi(1,8+attack-armor)
		u.base_ready=s.elapsed+(Stats.DATA.keep.interval if keep else 1.875)
	if volley:
		total+=crew*maxi(1,6+attack-armor)
		u.crew_ready=s.elapsed+(2.5 if keep else (3.875 if u.kind=="outpost" else 1.875))
	if s.windup:
		s.Projectiles.launch(s,u,target,total,u.target==target.id,volley)
		return
	if volley: target.garrison_hit_by=u.id
	u.shot_at=s.elapsed
	u.shot_end=target.pos
	_hit(s,u,target,total,u.target==target.id)
