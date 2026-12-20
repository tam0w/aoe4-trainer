extends RefCounted
## Convert an authored objective into a portable exercise. Reconstruct only
## setup that can be inferred from the design, without simulating a playthrough.
const Spec = preload("res://src/scenario_spec.gd")
const RAIDS := ["defend","route","counter","adapt","garrison"]

static func extract(d: Dictionary, i: int) -> Dictionary:
	var source := d.duplicate(true)
	if Spec.validate(source)!="" or i<0 or i>=source.goals.size(): return {}
	var g: Dictionary = source.goals[i]
	var start := _cue(source.goals,i)
	var wave := _wave(source,g,start)
	var rows := []
	var indices := {}
	for index in source.units.size():
		var row: Dictionary = source.units[index]
		if row.enemy and index!=wave and not source.get("lethal",false): continue
		indices[index] = rows.size()
		rows.append(row)
		# Include scheduled workers, producers and reinforcements at the cue.
		# Retain live combatants and their relative arrival times. Isolating
		# one target must preserve the guards and defenses around it.
		row.at = maxi(0,row.at-start) if row.enemy and source.get("lethal",false) else 0
	if rows.is_empty(): return {}
	var subject: int = indices.get(g.subject,0)
	var camera := Vector2i(source.x,source.y)
	for j in i:
		var prev: Dictionary = source.goals[j]
		if _cue(source.goals,j)>start: continue
		if prev.rule in ["assign","add"]:
			if prev.rule=="assign":
				for row in rows:
					if not row.enemy and row.group==prev.slot: row.group=0
			rows[indices[prev.subject]].group=prev.slot
		if prev.rule=="staff" and g.rule=="staff" and prev.subject==g.subject:
			# The first camp's staffing is not part of the isolated exercise.
			g.hint = "Rally the selected Town Center here and train %d villagers." % g.count
		if prev.rule=="camera" and g.rule in ["home","camera"]:
			camera = Vector2i(prev.x,prev.y)
		if prev.rule in ["build","landmark"] and g.rule in ["landmark","produce","build","priority","queue","garrison","route","defend","counter","adapt"]:
			_materialize(rows,prev,g)
	var target: Dictionary = rows[subject]
	if g.rule=="recall": target.group=g.slot
	if g.rule=="add": target.group=0
	if g.rule=="garrison": _staff_camp(rows,target,g.radius)
	elif g.rule in ["route","defend"] and g.get("recover",0)>0: _staff_camp(rows,target,175)
	var context := ""
	if g.rule in RAIDS:
		# The original view is often a good starting point. On a multi-front
		# map we need a *different* view even for the home raid, and a camera
		# that doesn't reveal which of two possible flanks was chosen.
		camera = _before_attack(source,target)
		context=_guard_context(source,g,rows,target)
	elif g.rule=="hold" and source.get("mix","")=="fronts":
		# A site switch starts at home or at the previously secured site.
		for j in i:
			var prev: Dictionary=source.goals[j]
			if prev.rule=="hold" and Vector2(prev.x,prev.y).distance_to(Vector2(g.x,g.y))>1000:
				camera=Vector2i(prev.x,prev.y)
	elif g.rule=="scout" and source.get("mix","")=="fronts" and g.get("precise",false):
		# Reproduce the second leg of a patrol. The scout is already at
		# the first crossing while the player has switched home to produce.
		for j in i:
			var prev: Dictionary=source.goals[j]
			if prev.rule=="scout" and prev.subject==g.subject:
				target.x=prev.x
				target.y=prev.y
				camera=Vector2i(source.x,source.y)
		# The full crossing window accommodates two routes. A solo leg
		# only needs its own travel time, reaction and observation.
		var distance := Vector2(target.x,target.y).distance_to(Vector2(g.x,g.y))
		var speed: float=preload("res://src/combat_stats.gd").speeds().scout
		g.limit=mini(g.limit,ceili(distance/speed)+g.hold+4)
		g.hint="Send the scout [pick_next_scout] and watch this crossing for %ds."%g.hold
	elif g.rule in ["assign","add","recall","withdraw","shelter","attack","scout","relocate","staff","hold"]:
		camera = Vector2i(target.x,target.y)
	elif g.rule=="escort":
		camera = Vector2i((target.x+g.x)/2,(target.y+g.y)/2)
	elif g.rule in ["build","landmark"]:
		camera = Vector2i(g.x,g.y)
	elif g.rule=="home" and camera==Vector2i(source.x,source.y):
		for row in rows:
			if row.kind=="town_center" and camera.distance_to(Vector2i(row.x,row.y))<400:
				camera.x = row.x+900 if row.x<2100 else row.x-900
				break
	for step in g.get("guide",[]):
		if step.until in ["select","order"]: step.subject=indices[step.subject]
	if g.has("source"): g.source=indices[g.source]
	if g.has("protect"): g.protect=indices[g.protect]
	g.subject=subject
	g.at=0
	g.after=-1
	var isolated := Spec.create(g.title,Spec.RULES[g.rule],rows,[g])
	if g.rule in ["defend","route","hold","scout","escort"] and rows.any(func(row):return row.get("post",0)>0):
		if context.is_empty(): context="Keep the other post guarded."
		isolated.description+=". "+context
		if g.hint.length()+context.length()<140: g.hint+=" "+context
	isolated.x=camera.x
	isolated.y=camera.y
	isolated.vary=source.vary
	for field in ["match_training","bookmarks","terrain","water","lethal","windup"]:
		if source.has(field): isolated[field]=source[field]
	if source.has("mix"): isolated.mix=source.mix
	if g.rule=="withdraw" and target.kind=="knight" and wave!=-1 and rows.any(func(row):
		return not row.enemy and row.kind=="knight" and row.count>=2 and row.hp>=50):
		isolated.decision=true
	return isolated if Spec.validate(isolated)=="" else {}

static func _guard_context(source: Dictionary,g: Dictionary,rows: Array,target: Dictionary) -> String:
	# Restore the jobs that disappeared with the other objectives. A split
	# army still needs its reserve, and a pulled rider is out of the fight.
	var mix: String=source.get("mix","")
	if mix=="withdraw" and g.rule=="route":
		for row in rows:
			if not row.enemy and row.kind=="knight" and row.hp<50:
				var from := Vector2(row.x,row.y)
				var safe := from+Vector2(target.x,target.y).direction_to(from)*400.0
				row.x=clampi(roundi(safe.x),100,4100)
				row.y=clampi(roundi(safe.y),100,3900)
				row.post=150
				return "Keep the injured knight out of the fight."
	if mix=="wings" and g.rule=="defend" and source.goals.size()>=3 and source.goals.all(func(o):return o.rule=="defend"):
		if not source.units.any(func(row):return row.enemy and row.flank): return ""
		if not rows.any(func(row):return not row.enemy and row.kind=="knight"): return ""
		if not rows.any(func(row):return not row.enemy and row.kind in ["spearman","archer"]): return ""
		for row in rows:
			if row.enemy: continue
			if (row.kind=="knight" and not target.flank) or (row.kind in ["spearman","archer"] and target.flank):
				row.post=180
		return "Keep both wings in place." if target.flank else "Keep the knights in reserve."
	return ""

static func _before_attack(source: Dictionary, target: Dictionary) -> Vector2i:
	var attacked := Vector2i(target.tx,target.ty)
	var alternate := Vector2i(target.altx,target.alty) if target.flank else attacked
	var origin := Vector2i(source.x,source.y)
	# Preserve a designer's off-screen camera. Local interception exercises
	# without a second front should still show the road and nearby defenders.
	if minf(origin.distance_to(attacked),origin.distance_to(alternate))>1150: return origin
	if source.get("mix","")=="fronts":
		for row in source.units:
			if row.enemy or row.at>0: continue
			var p := Vector2i(row.x,row.y)
			if minf(p.distance_to(attacked),p.distance_to(alternate))>1150: return p
		for g in source.goals:
			if g.rule not in ["scout","hold","camera"]: continue
			var p := Vector2i(g.x,g.y)
			if minf(p.distance_to(attacked),p.distance_to(alternate))>1150: return p
	return attacked

# Dependency times are relative, so the earliest possible activation includes
# every ancestor's delay. Validation guarantees an acyclic chain.
static func _cue(goals: Array, i: int) -> int:
	var at := 0
	while i>=0:
		at+=goals[i].at
		i=goals[i].after
	return at

static func _wave(source: Dictionary, goal: Dictionary, start: int) -> int:
	if goal.rule in RAIDS: return goal.subject
	if goal.rule=="priority" and goal.get("precise",false):
		return source.units.find_custom(func(row):return row.enemy)
	if goal.rule in ["camera","home"] and source.get("mix","")=="views":
		return source.units.find_custom(func(row):return row.enemy and row.at<=start)
	if goal.rule not in ["withdraw","shelter","escort","attack","recall","assign","add"]: return -1
	# Exercises such as extracting a wounded unit need pressure. Keep the
	# nearest threat to this unit (or the destination for a moving convoy).
	var target: Dictionary = source.units[goal.subject]
	var point := Vector2(target.x,target.y)
	if goal.rule=="escort" or (goal.rule=="recall" and goal.get("directed",false)):
		point=Vector2(goal.x,goal.y)
	var best := INF
	var wave := -1
	for j in source.units.size():
		var row: Dictionary = source.units[j]
		if not row.enemy or row.at>=start+goal.limit: continue
		var distance := point.distance_to(Vector2(row.tx,row.ty))
		if distance>800: continue
		var weight := distance+absf(row.at-start)*65
		if weight<best:
			wave=j
			best=weight
	return wave

static func _has_room(rows: Array) -> bool:
	if rows.size()>=32: return false
	var count := 0
	for row in rows: count+=row.count
	return count<120

static func _materialize(rows: Array, previous: Dictionary, current: Dictionary) -> void:
	if not _has_room(rows): return
	var point := Vector2(previous.x,previous.y)
	# A previous plan must never obstruct this exercise's own plot.
	if current.rule in ["build","landmark"] and point.distance_to(Vector2(current.x,current.y))<135: return
	for row in rows:
		if row.kind in Spec.BUILDINGS and Vector2(row.x,row.y).distance_to(point)<135: return
	var kind: String = "landmark" if previous.rule=="landmark" else previous.key
	rows.append(Spec.unit(kind,previous.x,previous.y))

static func _staff_camp(rows: Array, raid: Dictionary, radius: int) -> void:
	var point := Vector2(raid.tx,raid.ty)
	var crew := {}
	var best := INF
	for row in rows:
		if row.kind!="villager" or row.enemy: continue
		var dist := Vector2(row.x,row.y).distance_to(point)
		if dist<best:
			crew=row
			best=dist
	if best<=radius: return
	# A camp built during an omitted step needs a worker for rescue. Move
	# one from home when possible instead of inventing a second workforce.
	if not crew.is_empty() and crew.count>1 and rows.size()<32:
		crew.count-=1
		crew=Spec.unit("villager",raid.tx,raid.ty)
		rows.append(crew)
	elif crew.is_empty():
		if not _has_room(rows): return
		crew=Spec.unit("villager",raid.tx,raid.ty)
		rows.append(crew)
	crew.x=raid.tx
	crew.y=clampi(raid.ty+mini(80,radius/2),0,4200)
	crew.spread=0
