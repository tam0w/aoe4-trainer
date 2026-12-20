extends RefCounted
## A short patrol stands in for gathering. Only exhausted crews become idle.
## The second exhaustion depends on which of the two other crews kept working.
const KINDS := ["mill", "mining_camp", "lumber_camp"]
const RADIUS := 185.0
const HOLD := 3.0
var camps: Array = []
var held := 0.0
var displaced := {}
var travelling := 0.0
var metrics := {}

func setup(s, m, rng: RandomNumberGenerator) -> void:
	var origins := [Vector2(-330,330),Vector2(345,315),Vector2(0,-475)]
	var sites := [
		Vector2(rng.randi_range(-585,-150),rng.randi_range(1340,1620)),
		Vector2(rng.randi_range(1400,1700),rng.randi_range(-300,945)),
		Vector2(rng.randi_range(-415,660),rng.randi_range(-1630,-1400))]
	var locations: Array = s._shuffle([0,1,2])
	var jobs: Array = s._shuffle(KINDS.duplicate())
	var staff: Array = m.near(s,s.HOME,360,["villager"])
	var times := [0.0,rng.randf_range(9,13),rng.randf_range(21,26)]
	for i in 3:
		var kind: String = jobs[i]
		var origin: Vector2 = s.HOME + origins[locations[i]]
		var point: Vector2 = s.HOME + sites[locations[i]]
		var crew := rng.randi_range(3,5)
		var old: int = s._spawn(kind,origin)
		for j in crew:
			var pos := origin + Vector2(42*(j-(crew-1)*0.5),84)
			var worker: int = staff.pop_back() if not staff.is_empty() else s._spawn("villager",pos)
			var u: Dictionary = s.units[worker]
			u.pos = pos
			_work(s,u,old)
		camps.append({"kind":kind,"old":old,"point":point,"need":crew,"working":0,
			"gathered":0.0,"depleted":false,"new_camp":-1})
		m.add("","",point,times[i]+31.0,times[i],RADIUS)
		_label(m.tasks[i],camps[i])
	m.add("Keep all three camps staffed",
		"Keep all three crews working together for 3 seconds.",camps[0].point,
		times[2]+42.0,times[2]+31.0,RADIUS)
	s.camera = s.units[camps[0].old].pos
	update(s,m,0.0)

func _label(task: Dictionary, camp: Dictionary) -> void:
	task.point = camp.point
	task.title = "%d villagers at a new %s" % [camp.need,camp.kind.replace("_"," ")]
	task.hint = "Idle villagers [pick_all_idle_villagers]. Build here [select_inline_menu_1] [build_%s]." % camp.kind

func _work(s, u: Dictionary, building: int) -> void:
	u.workplace = building
	# Keep both ends of the work route inside the staffing radius, including
	# workers sent to the edge of an already placed camp.
	var offset: Vector2 = u.pos - s.units[building].pos
	var path := Vector2(12 if u.id%2 else -12,56)
	if (offset+path).length()>185: path = -offset.normalized()*56
	s._direct(u,"patrol",u.pos+path,-1,false)

func _deplete(s,m,i: int) -> void:
	if i == 1 and camps[2].gathered > camps[1].gathered:
		var other: Dictionary = camps[1]
		camps[1] = camps[2]
		camps[2] = other
		_label(m.tasks[1],camps[1])
		_label(m.tasks[2],camps[2])
	var camp: Dictionary = camps[i]
	camp.depleted = true
	for u in s.units:
		if u.get("workplace",-1) != camp.old: continue
		displaced[u.id] = camp.old
		if u.has("resume_job") and u.resume_job.mode=="patrol":
			u.resume_job.mode = "idle"
			u.resume_job.dest = u.resume_job.pos
			continue
		if u.mode != "patrol": continue
		# Finish the work loop without discarding a queued player order.
		u.mode = "idle"
		s._arrive(u)

func _staff(s,m,camp: Dictionary,dt: float) -> void:
	var workplace: int = camp.old
	camp.working = 0
	if camp.depleted:
		if camp.new_camp < 0:
			var found: Array = m.near(s,camp.point,RADIUS,[camp.kind])
			if found.is_empty(): return
			camp.new_camp = found[0]
		workplace = camp.new_camp
	for id in m.near(s,s.units[workplace].pos,190,["villager"]):
		var u: Dictionary = s.units[id]
		if u.mode == "idle" and not u.has("resume_job"): _work(s,u,workplace)
		if u.mode == "patrol" and u.get("workplace",-1) == workplace:
			camp.working += 1
	camp.gathered += camp.working*dt

func _displaced_time(s,dt: float) -> void:
	# Each exhausted worker contributes separately. Walking to the new camp
	# isn't response delay. Sheltered workers already count in Practice.
	for id in displaced.keys():
		var u: Dictionary = s.units[id]
		if u.get("workplace",-1)!=displaced[id]:
			displaced.erase(id)
		elif u.has("resume_job"): continue
		elif u.mode=="move": travelling+=dt
		else: s.worker_seconds_lost+=dt
	metrics["Villager travel"] = "%.1f s"%travelling

func update(s,m,dt: float) -> void:
	_displaced_time(s,dt)
	for i in 3:
		if m.active(i) and not camps[i].depleted: _deplete(s,m,i)
		var camp: Dictionary = camps[i]
		_staff(s,m,camp,dt)
		if not m.active(i) or camp.new_camp < 0: continue
		m.set_progress(i,(1.0+camp.working)/(1.0+camp.need))
		if camp.working >= camp.need: m.complete(i)
	if not m.active(3):
		# Begin checking simultaneous staffing as soon as the crews arrive.
		if camps[2].depleted and m.current().is_empty():
			m.tasks[3].opens = minf(m.tasks[3].opens,m.now+0.1)
		return
	var task: Dictionary = m.tasks[3]
	for camp in camps:
		if camp.new_camp >= 0 and camp.working >= camp.need: continue
		held = 0.0
		m.set_progress(3,0.0)
		task.point = camp.point
		if camp.new_camp < 0:
			task.hint = "Build a %s here with %d villagers." % [camp.kind.replace("_"," "),camp.need]
		else:
			task.hint = "The %s has %d of %d workers. Move spare villagers here." % [
				camp.kind.replace("_"," "),camp.working,camp.need]
		return
	task.hint = "All three crews are working. Keep them in place for 3 seconds."
	held += dt
	m.set_progress(3,held/HOLD)
	if held >= HOLD-0.001: m.complete(3)
