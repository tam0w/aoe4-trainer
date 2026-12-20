extends RefCounted
## Judge simultaneous coverage, independent of how the player splits the army.
const KINDS := ["archer","spearman","knight"]
var flanks := []
var reserve := -1
var exposed := -1
var third := {}
var origin := Vector2.ZERO
var raid_offset := Vector2.ZERO
var tie := 0
var required := 0
var metrics := {}
var _order_times: Array[float] = []

func setup(s,m,rng: RandomNumberGenerator) -> void:
	origin = s.sites[rng.randi_range(0,1)]
	s.camera = origin
	# Vary the short squad so the same class shortcuts do not always work.
	var counts: Array = s._shuffle([3,4,rng.randi_range(5,6)])
	for i in 3:
		s._squad(KINDS[i],counts[i],origin+Vector2(-75,(i-1)*110))
	var threats: Array = s._shuffle(KINDS.duplicate())
	var larger := rng.randi_range(0,1)
	var angle := rng.randf_range(-0.42,0.42)
	for i in 2:
		var side := 2*i-1
		var p := origin + Vector2(side*rng.randi_range(345,455),rng.randi_range(-80,80)).rotated(angle)
		var n := rng.randi_range(4,5) if i==larger else rng.randi_range(3,4)
		var label := "west" if i==0 else "east"
		var id: int = m.add("Defend %s with %d troops"%[label,n],
			"Repel both attacks. Keep a reserve for the next raid.",p,24,0,155)
		var wave: Array = m.raid(s,threats[i],3,p+origin.direction_to(p)*415,p,rng.randf_range(60,88))
		flanks.append(_front(id,p,n,label,wave))
	tie = rng.randi_range(0,1)
	required = rng.randi_range(2,3)
	raid_offset = Vector2(rng.randi_range(65,155),rng.randi_range(330,385)*(1 if origin.y<1500 else -1))
	reserve = m.add("Watch for a third attack","",Vector2.INF,31,9,140)

func _front(id: int,p: Vector2,n: int,label: String,wave: Array) -> Dictionary:
	return {"id":id,"point":p,"n":n,"name":label,"raid":wave,"deployed":false,"breach":0.0}

func _defend(s,m,f: Dictionary,dt: float) -> void:
	var t: Dictionary = m.tasks[f.id]
	var defenders := []
	var unopposed := false
	for uid in f.raid:
		var foe: Dictionary = s.units[uid]
		if foe.get("withdrawn",false): continue
		var close: Array = m.near(s,foe.pos,295,KINDS)
		if foe.pos.distance_to(f.point)<125 and close.is_empty(): unopposed = true
		for guard in close:
			var unit: Dictionary = s.units[guard]
			if unit.get("order_time",-1.0)<t.opens-0.0001: continue
			if guard not in defenders: defenders.append(guard)
	# When archers open fire, a formation's back rank can still be just
	# outside their range. Include nearby soldiers on the same order.
	if not f.deployed and defenders.size()<f.n:
		for lead in defenders.duplicate():
			var front: Dictionary = s.units[lead]
			for guard in m.near(s,front.pos,210,KINDS):
				if guard in defenders: continue
				var unit: Dictionary = s.units[guard]
				if unit.get("order_time",-1.0)==front.order_time and unit.order_point==front.order_point:
					defenders.append(guard)
	# Resolve each fight independently. Even if the other one is lost, a
	# real interception here still counts. No hold at the marker is needed.
	f.breach = f.breach+dt if unopposed else 0.0
	if f.breach>=3.0:
		t.title = "Raid broke through · "+f.name
		m.fail(f.id)
		return
	if not f.deployed and defenders.size()>=f.n:
		f.deployed = true
		var issued := INF
		for guard in defenders: issued = minf(issued,s.units[guard].order_time)
		var response := maxf(0.0,issued-t.opens)
		if f.id==reserve:
			metrics["Reserve order"] = "%.2f s"%response
		else:
			_order_times.append(response)
			metrics["Avg. flank order"] = "%.2f s"%(_order_times.reduce(func(a,b): return a+b)/_order_times.size())
	var routed: int = m.routed_count(s,f.raid)
	t.hint = "Repel the raid. %d/%d troops deployed · %d/%d raiders driven off." % [
		f.n if f.deployed else defenders.size(),f.n,routed,f.raid.size()]
	if third.is_empty(): t.hint+=" Keep a reserve."
	m.set_progress(f.id,(0.25 if f.deployed else 0.0)+0.75*routed/f.raid.size())
	if routed==f.raid.size():
		if f.deployed: m.complete(f.id)
		else:
			t.title = "Too few defenders · "+f.name
			m.fail(f.id)

func update(s,m,dt: float) -> void:
	for f in flanks:
		if m.active(f.id): _defend(s,m,f,dt)
	var t: Dictionary = m.tasks[reserve]
	if not m.active(reserve):
		if t.state=="waiting" and flanks[0].deployed and flanks[1].deployed:
			t.opens = minf(t.opens,m.now+1.5)
			t.due = t.opens+22
		return
	if third.is_empty():
		var strength := []
		for f in flanks:
			strength.append(m.near(s,f.point,325,KINDS).size()-f.n)
		exposed = tie if strength[0]==strength[1] else strength.find(strength.min())
		var flank: Dictionary = flanks[exposed]
		t.point = flank.point+Vector2(raid_offset.x*(2*exposed-1),raid_offset.y)
		t.title = "Send %d to the %s flank"%[required,flank.name]
		var wave: Array = m.raid(s,"horseman",3,t.point+Vector2(0,signf(raid_offset.y)*390),t.point,80)
		third = _front(reserve,t.point,required,flank.name,wave)
	_defend(s,m,third,dt)
