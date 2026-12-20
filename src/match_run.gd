extends RefCounted
## Parallel objectives, all using simulation time. The scene owns the simulation,
## so the run and its scenario never retain a reference back to it.
# IDs are persisted in history. 8 is reserved for free practice.
const RULES := {
	0:"sites_match", 1:"economy_match", 2:"army_match", 3:"army_match",
	4:"economy_match", 5:"economy_match", 6:"economy_match", 7:"army_match",
	9:"detachment_match", 10:"detachment_match", 11:"production_match",
	12:"production_match", 13:"production_match", 14:"workers_match",
	15:"scouting_match", 16:"split_match"
}
var tasks: Array = []
var produced := {}
var focus := -1
var now := 0.0
var done := 0
var missed := 0
var scenario
var message := ""
var message_until := 0.0
var _raiders := []
var _waves := RandomNumberGenerator.new()
var attacks: Array[Dictionary] = []
var _event_index := -1
var _last_jump := -INF

# Nearby hits are one engagement. A second front should remain the newest
# notification even if the original attackers keep landing hits every second.
func notify_attack(point: Vector2, time: float, new_wave := false) -> void:
	if not point.is_finite(): return
	for i in attacks.size():
		var event := attacks[i]
		if point.distance_squared_to(event.point) > 320.0*320.0: continue
		if not new_wave and time-event.last<8.0:
			event.last = time
			return
		attacks.remove_at(i)
		break
	attacks.push_front({"point":point,"start":time,"last":time})
	if attacks.size()>6: attacks.pop_back()
	_event_index = -1

func event_location(s) -> Vector2:
	if attacks.is_empty(): return s.mark
	if _event_index>=0 and s.elapsed-_last_jump<=2.5 and s.camera.distance_to(attacks[_event_index].point)<50:
		_event_index = (_event_index+1)%attacks.size()
	else:
		_event_index = 0
	_last_jump = s.elapsed
	return attacks[_event_index].point

func setup(s, rng: RandomNumberGenerator) -> void:
	_waves.seed = s.terrain_seed ^ 0x491A
	scenario = load("res://src/"+RULES[s.scenario]+".gd").new()
	scenario.setup(s,self,rng)
	focus = -1
	_sync(s)

func add(title: String, hint: String, point: Vector2, due: float, opens := 0.0, radius := 150.0) -> int:
	var id := tasks.size()
	var ready := opens <= now
	tasks.append({"title":title,"hint":hint,"point":point,"due":due,"opens":opens,
		"radius":radius,"progress":0.0,"state":"open" if ready else "waiting","ended":0.0})
	if ready and focus == -1: focus = id
	return id

func active(id: int) -> bool:
	return id >= 0 and id < tasks.size() and tasks[id].state == "open"

func current() -> Array:
	var ids := []
	for i in tasks.size():
		if active(i): ids.append(i)
	return ids

func set_progress(id: int, fraction: float) -> void:
	if active(id): tasks[id].progress = clampf(fraction,0.0,1.0)

func complete(id: int) -> void:
	if not active(id): return
	tasks[id].progress = 1.0
	_end(id,true)

func fail(id: int) -> void:
	if active(id): _end(id,false)

func _end(id: int, success: bool) -> void:
	var t: Dictionary = tasks[id]
	t.state = "done" if success else "missed"
	t.ended = now
	if success: done += 1
	else: missed += 1
	message = ("Done  ·  " if success else "Missed  ·  ") + t.title
	message_until = now + 2.4

func count(cmd: String) -> int:
	return produced.get(cmd,0)

func near(s, point: Vector2, radius: float, kinds: Array, enemy := false) -> Array:
	var ids := []
	for u in s.units:
		if u.enemy != enemy or u.mode in ["sheltered","aboard"] or u.get("withdrawn",false) or u.hp <= 0: continue
		if not kinds.is_empty() and u.kind not in kinds: continue
		if u.pos.distance_squared_to(point) <= radius*radius: ids.append(u.id)
	return ids

func raid(s, kind: String, amount: int, origin: Vector2, target: Vector2, speed := 65.0) -> Array:
	# Each attack has a common approach, with individual lanes and speeds.
	# A separate random stream keeps reinforcement spawns independent of combat.
	amount = maxi(2,amount + _waves.randi_range(-1,1))
	var side := origin.direction_to(target).orthogonal()
	var bend := side * _waves.randf_range(-165,165)
	origin = (origin + side*_waves.randf_range(-130,130)).clamp(Vector2(100,90),Vector2(4100,4050))
	var ids: Array = s._squad(kind,amount,origin,true)
	notify_attack(target,s.elapsed,true)
	for id in ids:
		var u: Dictionary = s.units[id]
		u.raid_target = target + (u.pos-origin)*0.55
		u.retreat = u.pos
		u.waypoint = u.pos.lerp(target,0.48) + bend + side*_waves.randf_range(-38,38)
		u.speed = speed*_waves.randf_range(0.88,1.15)
		_raiders.append(id)
	return ids

# A single opening batch covers five villagers. The idle budget tracks
# interruptions until the quota is produced, including initial reaction.
func track_villagers(s, id: int, quota: int, max_idle: float) -> void:
	if not active(id): return
	set_progress(id,float(count("train_villager"))/quota)
	if s._tc_idle>max_idle+0.0001:
		tasks[id].title = "Town Center idle over %ds" % int(max_idle)
		fail(id)
	elif count("train_villager")>=quota:
		complete(id)

func routed_count(s, ids: Array) -> int:
	var count := 0
	for id in ids:
		var u: Dictionary = s.units[id]
		if u.get("withdrawn",false) or u.hp<=0: count+=1
	return count

func has_routed(s, ids: Array) -> bool:
	return not ids.is_empty() and routed_count(s,ids)==ids.size()

# Troops on a rally, at a player-chosen post or on attack move should
# close with raiders, including ranged units that stop outside melee reach.
# Their order, queued path and destination survive the detour. A normal move,
# hold or target override takes priority immediately.
func _engage(s, dt: float) -> void:
	for guard in s.units:
		if guard.enemy or guard.kind not in s.MILITARY: continue
		var reach: float = s.weapon_range(guard.kind)
		guard.erase("engaging")
		var moving: bool = guard.mode=="attack"
		if not moving: guard.erase("engagement_origin")
		if not moving and (guard.mode!="idle" or not (guard.get("ordered",false) or guard.has("producer"))): continue
		var anchor: Vector2 = guard.get("engagement_origin",guard.pos) if moving else guard.dest
		var closest := INF
		var target := Vector2.INF
		var leash := 190.0
		for id in _raiders:
			var enemy: Dictionary = s.units[id]
			if enemy.get("withdrawn",false) or enemy.get("ready_at",0.0)>s.elapsed: continue
			# A second archer can fire from behind the first line. Give the
			# whole local defense room to answer instead of oscillating just
			# outside its normal pursuit range after each defeated attacker.
			var aggro := maxf(220.0,s.weapon_range(enemy.kind)+135.0)
			if s.historic and enemy.kind=="archer": aggro=340.0
			if enemy.pos.distance_squared_to(anchor)>aggro*aggro: continue
			var dist: float = enemy.pos.distance_squared_to(guard.pos)
			if dist<closest:
				closest = dist
				target = enemy.pos
				leash = 300.0 if s.historic and enemy.kind=="archer" else aggro-30.0
		if not target.is_finite():
			guard.erase("engagement_origin")
			if not moving and guard.pos!=anchor:
				s.terrain.move(guard,anchor,dt*s.pace(guard.kind))
			continue
		if moving: guard.engagement_origin = anchor
		guard.engaging = true
		if closest>reach*reach:
			var dest: Vector2 = anchor+(target-anchor).limit_length(leash)
			s.terrain.move(guard,dest,dt*s.pace(guard.kind))

func advance(s, dt: float) -> void:
	if s.lethal: return
	for id in _raiders:
		var u: Dictionary = s.units[id]
		if u.get("ready_at",0.0)>s.elapsed: continue
		if u.hp <= 0.641: u.withdrawn = true
		if u.get("withdrawn",false):
			u.dest = u.retreat
			s.terrain.move(u,u.retreat,dt*(160.0 if s.historic else s.SPEED[u.kind]))
			if u.pos == u.retreat: u.hp = 0
			continue
		if u.has("chase_from"): continue
		var reach: float = maxf(90.0,s.weapon_range(u.kind))
		if s.historic and u.kind=="archer": reach=160.0
		if near(s,u.pos,reach,s.MILITARY).is_empty():
			if u.pos.distance_squared_to(u.waypoint)<144: u.waypoint = u.raid_target
			s.terrain.move(u,u.waypoint,dt*u.speed)
			u.advanced_at=s.elapsed
	if not _raiders.is_empty(): _engage(s,dt)

func update(s, dt: float) -> void:
	now = s.elapsed
	for i in tasks.size():
		var t: Dictionary = tasks[i]
		if t.state == "waiting" and now + 0.00001 >= t.opens:
			t.state = "open"
			focus = i
	scenario.update(s,self,dt)
	for i in tasks.size():
		if active(i) and now + 0.00001 >= tasks[i].due: _end(i,false)
	_sync(s)

func _sync(s) -> void:
	for i in range(attacks.size()-1,-1,-1):
		if s.elapsed-attacks[i].last>18.0:
			attacks.remove_at(i)
			_event_index = -1
	s.total = tasks.size()
	s.step = done + missed
	s.mistakes = missed
	s.finished = s.step == s.total
	if not active(focus):
		focus = -1
		for id in current():
			if focus == -1 or tasks[id].due < tasks[focus].due: focus = id
	s.mark = tasks[focus].point if focus >= 0 else Vector2.INF
	s.alert = attacks[0].point if not attacks.is_empty() else s.mark
	s.objective = tasks[focus].title if focus >= 0 else ""
	s.hint = tasks[focus].hint if focus >= 0 else ""

func choose(s, id: int) -> void:
	if not active(id): return
	focus = id
	_sync(s)

func outcomes() -> Array:
	var rows := []
	for t in tasks:
		rows.append({"title":t.title,"state":t.state,"progress":t.progress,"due":t.due,"ended":t.ended,"opens":t.opens})
	return rows
