extends RefCounted
## Once released, each mangonel volley travels to fixed world coordinates.
## The simulation and the renderer share the same rock positions and clock.
const Stats = preload("res://src/combat_stats.gd")
const BLAST := 0.5*Stats.TILE
const SPREAD := 0.375*Stats.TILE
const SPEED := 7.0*Stats.TILE
const IMPACT_DURATION := 0.4

static func launch(s, u: Dictionary, target: Dictionary, direct: bool) -> void:
	_release(s,u,target.pos,target.id if direct else -1)

static func ground(s, u: Dictionary, point: Vector2) -> void:
	_release(s,u,point,-1)

static func _hits(rocks: Array, pos: Vector2) -> int:
	var hits := 0
	for point in rocks:
		if point.distance_squared_to(pos)<=BLAST*BLAST: hits+=1
	return hits

static func _release(s, u: Dictionary, point: Vector2, focused: int) -> void:
	# A reproducible triangular scatter lets players learn the difference
	# between stepping clear of the center and escaping all three blasts.
	var span: Vector2=u.pos.direction_to(point)*SPREAD
	var rocks: Array[Vector2]=[]
	var count: int=Stats.DATA.mangonel.burst
	for i in count: rocks.append(point+span.rotated(TAU*i/count))
	var threatened: Array[int]=[]
	if u.enemy:
		for other in s.units:
			if other.enemy or not s.Combat._available(s,other): continue
			if _hits(rocks,other.pos)>0: threatened.append(other.id)
	s.volleys.append({"origin":u.pos,"aim":point,"start":s.elapsed,
		"end":s.elapsed+u.pos.distance_to(point)/SPEED,"enemy":u.enemy,
		"radius":BLAST+SPREAD,"rocks":rocks,"focus":focused,"source":u.id,
		"attack_input":u.get("attack_input",Vector2(-1,-1)),
		"ordered":u.get("ordered",false),"threatened":threatened})

static func _impact(s, volley: Dictionary) -> void:
	s.impacts.append({"rocks":volley.rocks,"time":s.elapsed,"enemy":volley.enemy})
	# Unit IDs remain valid through death. A change of orders in flight cannot
	# turn an automatic shot into a commanded hit, or redirect the rocks.
	var unit: Dictionary=s.units[volley.source]
	var shooter: Dictionary=unit.duplicate()
	shooter.pos=volley.origin
	shooter.attack_input=volley.attack_input
	shooter.ordered=volley.ordered
	# A near miss only counts for a unit in real danger at release. An order
	# already in progress or a unit entering a shelter cannot earn a dodge.
	for id in volley.threatened:
		var original: Dictionary=s.units[id]
		if not s.Combat._available(s,original): continue
		if original.get("last_move_order",-1.0)<volley.start or _hits(volley.rocks,original.pos)>0: continue
		original.last_dodge_launch=volley.start
		original.last_dodge_order=original.last_move_order
		original.last_dodge_at=s.elapsed
	# Snapshot eligibility before resolving any damage. A building can eject
	# its occupants when destroyed. They were inside when the volley landed.
	var victims: Array[Dictionary]=[]
	for other in s.units:
		if other.enemy==volley.enemy or not s.Combat._available(s,other): continue
		if other.pos.distance_squared_to(volley.aim)<=volley.radius*volley.radius:
			victims.append(other)
	for victim in victims:
		var hits:=_hits(volley.rocks,victim.pos)
		if hits<=0: continue
		if volley.enemy: victim.last_volley_hit=s.elapsed
		s.Combat._strike(s,shooter,victim,hits,victim.id==volley.focus)
		unit.in_combat_until=shooter.in_combat_until
		if not unit.enemy:
			unit.last_strike=shooter.last_strike
			unit.strike_origin=volley.origin

static func resolve(s) -> void:
	while not s.impacts.is_empty() and s.impacts.front().time+IMPACT_DURATION<=s.elapsed:
		s.impacts.pop_front()
	# Later volleys may arrive first when a second engine fires at close range.
	var i:=0
	while i<s.volleys.size():
		if s.volleys[i].end>s.elapsed+0.000001:
			i+=1
			continue
		var volley: Dictionary=s.volleys[i]
		s.volleys.remove_at(i)
		_impact(s,volley)
