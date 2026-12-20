extends RefCounted
## A boarding order reserves a place until it is cancelled or the passenger
## reaches the ship. The ship and its passengers travel to opposite sides of
## the same shoreline. Neither can walk or sail through the other terrain.
const CAPACITY = preload("res://src/combat_stats.gd").DATA.transport_ship.capacity

static func vessel(s,id: int) -> bool:
	if id<0 or id>=s.units.size(): return false
	var ship: Dictionary=s.units[id]
	return ship.kind=="transport_ship" and not ship.enemy and ship.hp>0

static func carries(ship: Dictionary) -> int:
	return ship.get("passengers",[]).size()

static func can_board(s,u: Dictionary) -> bool:
	return not u.enemy and u.hp>0 and u.mode not in ["aboard","sheltered"] and u.kind not in s.BUILDINGS and u.kind not in s.Spec.SHIPS

static func spaces(s,ship: Dictionary) -> int:
	var free: int=CAPACITY-carries(ship)
	for u in s.units:
		if u.mode=="boarding" and u.target==ship.id and u.hp>0: free-=1
	return free

static func board(s,id: int,shift: bool) -> void:
	var ship: Dictionary=s.units[id]
	var ids: Array=[]
	for i in s.active():
		var u: Dictionary=s.units[i]
		if not can_board(s,u): continue
		if u.mode=="boarding" and u.target==id: continue
		var queued: bool=shift and (u.mode not in ["idle","hold"] or u.has("resume_job"))
		s._direct(u,"boarding",ship.pos,id,shift)
		if (u.mode=="boarding" and u.target==id) or queued: ids.append(i)
	if ids.is_empty(): return
	if not shift: s.pending=""
	s._orders+=1
	if s.action_observer.is_valid(): s.action_observer.call(s,"boarding",ids)

# Resolve the coast when a Shift order actually starts. The ship may have
# moved or filled up since the player queued the order.
static func begin_boarding(s,u: Dictionary,id: int) -> bool:
	if not vessel(s,id) or not can_board(s,u): return false
	var ship: Dictionary=s.units[id]
	if spaces(s,ship)<=0:
		s._note("Transport full")
		return false
	if ship.mode!="loading":
		var pair: Array=s.terrain.landing(ship.pos,u.pos)
		if pair.is_empty():
			s._note("No reachable shore")
			return false
		s._direct(ship,"loading",pair[0],-1,false)
		ship.beach=pair[1]
	elif not s.terrain.reachable(u.pos,ship.beach):
		s._note("Transport is loading on another shore")
		return false
	u.mode="boarding"
	u.target=id
	u.dest=ship.beach
	return true

static func unload(s,p: Vector2,shift: bool) -> void:
	if s.terrain.is_water(p):
		s._note("Choose a landing point on land")
		return
	var ids: Array=[]
	var available:=false
	for i in s.active():
		if not vessel(s,i): continue
		var ship: Dictionary=s.units[i]
		if not carries(ship) and ship.mode!="loading": continue
		available=true
		if s.terrain.landing(ship.pos,p).is_empty():
			s._note("No reachable shore")
			continue
		# A quick crossing order given before anyone boards must not leave
		# the entire party behind. Keep the pickup but replace an earlier
		# destination unless the player explicitly holds Shift.
		if not shift and not carries(ship): ship.path.clear()
		s._direct(ship,"unloading",p,-1,shift or not carries(ship))
		ids.append(i)
	if not available:
		s.pending=""
		s._note("No units aboard")
		return
	if ids.is_empty(): return
	s.pending=""
	s._orders+=1
	if s.action_observer.is_valid(): s.action_observer.call(s,"unloading",ids)

static func begin_unloading(s,ship: Dictionary,p: Vector2) -> bool:
	if not carries(ship): return false
	var pair: Array=s.terrain.landing(ship.pos,p)
	if pair.is_empty(): return false
	ship.mode="unloading"
	ship.target=-1
	ship.dest=pair[0]
	ship.beach=pair[1]
	ship.drop_point=p
	return true

static func _embark(s,u: Dictionary,ship: Dictionary) -> void:
	if not ship.has("passengers"): ship.passengers=[]
	ship.passengers.append(u.id)
	u.mode="aboard"
	u.boarded_at=s.elapsed
	u.carrier=ship.id
	u.target=-1
	u.landed=false
	s.selected.erase(u.id)
	if s.active().is_empty():
		s.subgroup=""
		s.follow=false
		s.pending=""

static func _disembark(s,ship: Dictionary) -> void:
	var ids: Array=ship.passengers
	var inland: Vector2=ship.pos.direction_to(ship.beach)
	for i in ids.size():
		var u: Dictionary=s.units[ids[i]]
		u.mode="idle"
		u.erase("carrier")
		u.last_carrier=ship.id
		u.landed=true
		u.landed_at=s.elapsed
		u.landing_point=ship.beach
		u.pos=ship.beach
		u.dest=u.pos
		# Shift orders given to the troops before boarding continue ashore.
		# Otherwise walk inland to the clicked point, keeping formation.
		if not u.path.is_empty(): s._arrive(u)
		else:
			# Line up along the bank. Projecting a horizontal formation into
			# the coast would stack half a squad in exactly the same spot.
			var offset: Vector2=s._offset(i,ids.size())
			var target: Vector2=ship.drop_point+inland.orthogonal()*offset.x+inland*offset.y
			if ship.drop_point.distance_to(ship.beach)<100 and ids.size()>1:
				target=ship.beach+inland.orthogonal()*offset.x+inland*(24.0+39.0*floorf(float(i)/5))
			var dest: Vector2=s.terrain.spawn_point(u.kind,target,ship.beach,false,false)
			s._direct(u,"move",dest,-1,false)
	ids.clear()

static func sink(s,ship: Dictionary) -> void:
	if not carries(ship): return
	for id in ship.passengers:
		var u: Dictionary=s.units[id]
		u.hp=0.0
		u.withdrawn=true
		u.mode="idle"
		u.erase("carrier")
		for group in s.groups.values(): group.erase(id)
	s._note("Transport lost with %d aboard"%carries(ship))
	ship.passengers.clear()

static func tick(s,dt: float) -> void:
	if not s.terrain.mixed: return
	for ship in s.units:
		if ship.kind!="transport_ship" or ship.enemy: continue
		if ship.hp<=0:
			sink(s,ship)
			continue
		if ship.mode in ["loading","unloading"]:
			s.terrain.move(ship,ship.dest,s.pace(ship.kind)*dt)
			if ship.mode=="unloading" and ship.pos==ship.dest:
				_disembark(s,ship)
				s._arrive(ship)
	for u in s.units:
		if u.mode=="boarding" and u.hp>0 and u.get("stunned_until",0.0)<=s.elapsed:
			var ship: Dictionary=s.units[u.target]
			if ship.hp<=0 or ship.mode!="loading" or u.dest!=ship.beach:
				s._arrive(u)
				continue
			if s.move_unit(u,u.dest,s.pace(u.kind)*dt) and u.pos==u.dest and ship.pos==ship.dest:
				_embark(s,u,ship)
		if u.mode=="aboard":
			u.pos=s.units[u.carrier].pos
			u.dest=u.pos
	for ship in s.units:
		if ship.mode=="loading" and ship.hp>0 and spaces(s,ship)+carries(ship)==CAPACITY:
			s._arrive(ship)
