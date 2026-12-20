extends RefCounted
## Allocate live movement slots once per order. Each connected bank or pool
## forms up independently. The original click stays available to objectives.
const Separation = preload("res://src/separation.gd")
const Spec = preload("res://src/scenario_spec.gd")

# Units sharing a movement leg travel together. A separate order should
# immediately free the cavalry, and a distant force cannot slow this one.
const JOIN_RADIUS := 5.0 * preload("res://src/combat_stats.gd").TILE

static func march_speeds(s) -> void:
	var groups: Dictionary={}
	for u in s.units:
		if not u.has("march"): continue
		u.erase("march_speed")
		if u.hp<=0 or u.mode not in ["move","attack","patrol"] or u.get("withdrawn",false):
			u.erase("march")
			continue
		var id: int=u.march
		if not groups.has(id): groups[id]=[]
		var members: Array=groups[id]
		var speed: float=s.pace(u.kind)
		var found:=false
		for group in members:
			if group.origin.distance_squared_to(u.pos)>JOIN_RADIUS*JOIN_RADIUS: continue
			if s.terrain.mixed and not s.terrain.can_step(group.origin,u.pos): continue
			group.speed=minf(group.speed,speed)
			group.units.append(u)
			found=true
			break
		if not found: members.append({"origin":u.pos,"speed":speed,"units":[u]})
	for members in groups.values():
		for group in members:
			for unit in group.units: unit.march_speed=group.speed

static func targets(s, ids: Array, point: Vector2, shift: bool) -> Dictionary:
	var result := {}
	var groups := []
	for id in ids:
		var u: Dictionary=s.units[id]
		# The player may Shift-queue a march after boarding, before choosing
		# the landing site. Preserve its far-bank order until disembarkation.
		if shift and (u.mode=="boarding" or u.path.any(func(leg):return leg[0]=="boarding")): continue
		var found:=false
		for group in groups:
			if s.terrain.reachable(s.units[group[0]].pos,u.pos):
				group.append(id)
				found=true
				break
		if not found: groups.append([id])
	for group in groups:
		_plan(s,group,point,shift,result)
	return result

static func _from(u: Dictionary, shift: bool) -> Vector2:
	if shift:
		if not u.path.is_empty(): return u.path.back()[1]
		if u.mode in ["move","attack","patrol"]: return u.dest
	return u.pos

# Slots face the direction of travel. Center the finished formation on the
# order, including a short final rank or an incomplete wedge.
static func _offsets(count: int, facing: Vector2, step: float, formation: String) -> Array[Vector2]:
	var width:=mini(count,maxi(5,ceili(sqrt(2.0*count))))
	var offsets: Array[Vector2]=[]
	var side:=Vector2(-facing.y,facing.x)
	var average:=Vector2.ZERO
	var row:=0
	while offsets.size()<count:
		var columns:=mini(count-offsets.size(),2*row+1 if formation=="wedge" else width)
		for col in columns:
			var slot: Vector2=(side*(col-(columns-1)*0.5)-facing*row)*step
			offsets.append(slot)
			average+=slot
		row+=1
	average/=count
	for i in count: offsets[i]-=average
	return offsets

# Independent groups ordered to the same spot should settle side by side.
# Reserve the final destination of a friendly move as soon as it is issued.
static func _occupied(s, ids: Array, center: Vector2) -> Array[Vector2]:
	var blocked: Array[Vector2]=[]
	for other in s.units:
		if other.id in ids or other.kind in Spec.BUILDINGS or other.hp<=0 or other.get("withdrawn",false): continue
		if other.mode not in ["idle","hold","move","attack"] or other.get("ready_at",0.0)>s.elapsed: continue
		if other.enemy and other.mode!="hold": continue
		var p:=_from(other,true)
		if not s.terrain.reachable(center,p): continue
		blocked.append(p)
	return blocked

static func _clear(used: Array[Vector2], p: Vector2, step: float) -> bool:
	for previous in used:
		if previous.distance_squared_to(p)<step*step*0.99: return false
	return true

# Fit the formation before assigning units. Map corners shift the group as a
# whole. At an inlet, fill available banks near the click instead of piling
# every clipped slot onto the same point. Keep a finite search for tiny pools.
static func _slots(s, u: Dictionary, center: Vector2, offsets: Array[Vector2], step: float, blocked: Array[Vector2]) -> Array[Vector2]:
	var low:=Vector2.ZERO
	var high:=Vector2.ZERO
	for p in offsets:
		low=low.min(p)
		high=high.max(p)
	var anchor: Vector2=center.clamp(-low,s.terrain.LIMIT-high)
	var slots: Array[Vector2]=[]
	for p in offsets:
		var goal:=anchor+p
		if not s.terrain.can_step(center,goal) or not _clear(blocked,goal,step): continue
		slots.append(goal)
	if slots.size()==offsets.size(): return slots
	# Search a lattice on the original side of the water. The anchor may be
	# just inside the shoreline, so a one-ship channel still has a valid lane.
	for ring in range(maxi(offsets.size(),8)+1):
		for edge in 4:
			for i in maxi(1,ring*2):
				var offset:=Vector2(i-ring,-ring)
				if edge%2==1: offset=Vector2(-offset.y,offset.x)
				if edge>=2: offset=-offset
				var p:=center+offset*step
				if p!=p.clamp(Vector2.ZERO,s.terrain.LIMIT) or not s.terrain.can_step(center,p): continue
				if _clear(slots,p,step) and _clear(blocked,p,step): slots.append(p)
				if slots.size()==offsets.size(): return slots
			if ring==0: break
		if ring>=16 and slots.size()<ring/2.0: break
	# If the region physically cannot hold the formation, compress onto
	# reachable points. Never transfer a unit to another bank to make room.
	while slots.size()<offsets.size():
		var raw:=anchor+offsets[slots.size()]
		slots.append(s.terrain.spawn_point(u.kind,raw,u.pos,u.kind in Spec.SHIPS,false))
	return slots

static func _plan(s, ids: Array, point: Vector2, shift: bool, result: Dictionary, facing:=Vector2.ZERO) -> void:
	var first: Dictionary=s.units[ids[0]]
	var center:=point
	if s.terrain.mixed: center=s.terrain.spawn_point(first.kind,point,first.pos,first.kind in Spec.SHIPS,false)
	var origins: Array[Vector2]=[]
	var average:=Vector2.ZERO
	var step:=39.0
	ids.sort()
	for id in ids:
		var u: Dictionary=s.units[id]
		var origin:=_from(u,shift)
		origins.append(origin)
		average+=origin
		step=maxf(step,Separation._radius(u.kind)*2+4)
	average/=ids.size()
	if facing==Vector2.ZERO: facing=average.direction_to(center)
	if facing==Vector2.ZERO: facing=Vector2.UP
	if s.formation=="spread" and ids.size()>1: step*=1.9
	var offsets:=_offsets(ids.size(),facing,step,s.formation)
	var blocked:=_occupied(s,ids,center)
	var slots:=_slots(s,first,center,offsets,step,blocked)
	# Swap assignments when this reduces total squared walking distance.
	# This avoids swapping flanks when the player reverses direction or
	# recalls the group in a different selection order.
	for iteration in 3:
		var changed:=false
		for i in ids.size():
			for j in range(i+1,ids.size()):
				if (origins[i]-origins[j]).dot(slots[i]-slots[j])>=-0.01: continue
				var swap:=slots[i]
				slots[i]=slots[j]
				slots[j]=swap
				changed=true
		if not changed: break
	for i in ids.size(): result[ids[i]]=slots[i]

static func reform(s) -> void:
	# Change the current march in place. Never cancel a focus order or turn
	# a formation key into a fresh movement order for objective scoring.
	var groups: Array=[]
	for id in s.active():
		var u: Dictionary=s.units[id]
		if u.kind not in Spec.RAIDERS and u.kind not in Spec.SIEGE: continue
		if u.mode not in ["idle","move","attack","patrol"] or u.get("braced",false) or u.get("charging",false): continue
		if u.get("stunned_until",0.0)>s.elapsed: continue
		var assigned:=false
		for group in groups:
			var first: Dictionary=s.units[group[0]]
			if first.mode!=u.mode or first.dest.distance_to(u.dest)>720: continue
			if not s.terrain.reachable(first.pos,u.pos): continue
			group.append(id)
			assigned=true
			break
		if not assigned: groups.append([id])
	for ids in groups:
		if ids.size()<2: continue
		var center:=Vector2.ZERO
		var direction:=Vector2.ZERO
		var footprint:=Rect2(s.units[ids[0]].pos,Vector2.ZERO)
		for id in ids:
			var u: Dictionary=s.units[id]
			var goal: Vector2=u.pos if u.mode=="idle" else u.dest
			center+=goal
			direction+=goal-u.get("origin",u.pos)
			footprint=footprint.expand(u.pos)
		if direction.length_squared()<1.0:
			direction=Vector2.RIGHT if footprint.size.y>footprint.size.x else Vector2.UP
		# Keep the direction of a retreat instead of reforming around the
		# units' current positions. Stationary troops spread around their feet.
		var result: Dictionary={}
		_plan(s,ids,center/ids.size(),false,result,direction.normalized())
		for id in ids:
			var u: Dictionary=s.units[id]
			if u.mode=="idle" and u.pos!=result[id]:
				u.mode="move"
				u.origin=u.pos
			u.dest=result[id]
