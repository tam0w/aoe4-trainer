extends RefCounted
## Soft local separation in Live combat. An advancing unit can sidestep an
## obstacle. The obstacle stays put, as do passengers approaching a landing.
const Spec = preload("res://src/scenario_spec.gd")
const CELL := 64.0
const NEIGHBORS := [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,
	Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]

static func _radius(kind: String) -> float:
	if kind in Spec.SIEGE: return 25.0
	if kind in Spec.SHIPS: return 30.0
	if kind in ["knight","horseman","scout"]: return 20.0
	return 15.0

static func resolve(s,dt: float) -> void:
	var buckets := {}
	var moving := []
	var radius := PackedFloat32Array()
	radius.resize(s.units.size())
	for u in s.units:
		if u.hp<=0 or u.kind in Spec.BUILDINGS or u.get("withdrawn",false) or u.get("ready_at",0.0)>s.elapsed: continue
		if u.mode in ["sheltered","aboard","boarding","unloading","loading","seeking"]: continue
		radius[u.id]=_radius(u.kind)
		var key := Vector2i(u.pos/CELL)
		if not buckets.has(key): buckets[key]=[]
		buckets[key].append(u)
		if u.has("emplacement") or u.mode=="hold" or u.get("braced",false) or u.get("stunned_until",0.0)>s.elapsed: continue
		# A ram stays planted during its swing. Keep separating regular
		# melee bodies so a packed group cannot bypass a spear screen.
		if u.kind=="ram" and u.get("engage_at",-1.0)==s.elapsed and s.Combat.AttackTiming.aiming(s,u): continue
		var march: bool=u.mode in ["move","attack"] or (u.mode=="patrol" and u.kind!="villager")
		if march or u.get("engage_at",-1.0)==s.elapsed or u.mode=="escaping" or u.has("raid_target"):
			moving.append(u)
	var shifts: Array[Vector2]=[]
	for u in moving:
		var key := Vector2i(u.pos/CELL)
		var shift := Vector2.ZERO
		var march: bool=u.mode in ["move","attack","patrol"] and u.get("engage_at",-1.0)!=s.elapsed
		var forward:=Vector2.ZERO
		var side:=Vector2.ZERO
		if march:
			var toward: Vector2=u.dest
			if u.has("navigation") and not u.navigation.points.is_empty(): toward=u.navigation.points[0]
			forward=u.pos.direction_to(toward)
			side=Vector2(-forward.y,forward.x)
		for delta in NEIGHBORS:
			var neighbors = buckets.get(key+delta)
			if not neighbors: continue
			for other in neighbors:
				if u.id==other.id: continue
				var gap := radius[u.id]+radius[other.id]
				if march: gap=minf(CELL,gap*1.25)
				var apart: Vector2=u.pos-other.pos
				if apart.length_squared()>=gap*gap: continue
				if s.terrain.mixed and not s.terrain.can_step(u.pos,other.pos): continue
				var dist := apart.length()
				if dist>0: apart/=dist
				else:
					# Stable opposite directions even for identical coordinates.
					apart=Vector2.from_angle((u.id+other.id)*2.4)*(1 if u.id<other.id else -1)
				if march:
					# Steer laterally around a blocker. A symmetric head-on
					# encounter sends both movers to their own right. Never
					# push backwards and deadlock a file in a narrow channel.
					var lateral:=apart.dot(side)
					if apart.dot(forward)>0.35: continue
					if absf(lateral)<0.05: lateral=1.0
					shift+=side*signf(lateral)*(gap-dist)*0.65
				else:
					shift+=apart*(gap-dist)*0.5
		if march:
			# Reduce the correction at the end of a leg so queued orders
			# can still reach their exact waypoint on the next tick.
			var step: float=u.get("march_speed",s.pace(u.kind))*dt
			var fade:=clampf((u.pos.distance_to(u.dest)-step)/radius[u.id],0.0,1.0)
			shift=shift.limit_length(step*0.72)*fade
			# Spend part of this step on the sidestep. Do not speed up.
			shift-=forward*(step-sqrt(maxf(0,step*step-shift.length_squared())))
		shifts.append(shift.limit_length(170.0*dt))
	for i in moving.size():
		var u: Dictionary=moving[i]
		if shifts[i].length_squared()<0.0004: continue
		var proposed: Vector2=(u.pos+shifts[i]).clamp(Vector2.ZERO,s.terrain.LIMIT)
		if s.terrain.can_step(u.pos,proposed):
			u.pos=proposed
