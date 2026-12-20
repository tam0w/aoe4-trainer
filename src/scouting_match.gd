extends RefCounted
## Each wave has a seeded departure time. Early discovery buys preparation
## time without accelerating either wave.
const RAIDERS := ["horseman","spearman","archer"]
const ENEMIES := ["Horsemen","Spearmen","Archers"]
const GUARDS := ["spearman","archer","knight"]
const NAMES := ["spearmen","archers","knights"]
const PICKS := ["pick_all_infantry","pick_all_archers","pick_all_cavalry_on_screen"]
var routes := []
var metrics := {}
const VILLAGERS := 7
var production := 0

func setup(s,m,rng: RandomNumberGenerator) -> void:
	s._spawn("scout",s.HOME+Vector2(290,185))
	var order: Array = s._shuffle([0,1,2])
	var departures: Array = s._shuffle([rng.randi_range(27,29),rng.randi_range(33,35)])
	for i in 2:
		var post: Vector2 = s.sites[i]
		var guard_post: Vector2 = s.HOME+Vector2((1 if i else -1)*rng.randi_range(420,520),rng.randi_range(260,405))
		var visit: int = m.add("Scout the %s crossing"%s.SITES[i],
			"Bring a scout [pick_next_scout] inside the ring and look there for 1s. Shift-right-click to queue the other crossing.",post,departures[i],0,225)
		var defense: int = m.add("Watch the %s road"%s.SITES[i],"",guard_post,departures[i]+26,departures[i],105)
		routes.append({"visit":visit,"defense":defense,"type":order[i],"look":0.0,"breach":0.0,"seen":false,"departure":departures[i],"raid":[]})
	production = m.add("Train %d villagers · 4s idle limit"%VILLAGERS,"Keep working at home [select_all_town_centers] · [train_villager].",s.HOME,33,0,95)
	for i in 3:
		s._squad(GUARDS[i],rng.randi_range(3,4),s.HOME+Vector2((i-1)*190,165))

func _reveal(s,m,r: Dictionary) -> void:
	r.seen = true
	var t: Dictionary = m.tasks[r.defense]
	var k: int = r.type
	t.opens = m.now
	t.state = "open"
	t.title = "%s on the %s road" % [ENEMIES[k],"west" if t.point.x<s.HOME.x else "east"]
	t.hint = "Send %s [%s] to intercept. Keep the other road covered."%[NAMES[k],PICKS[k]]
	m.focus = r.defense
	var road := "West" if t.point.x<s.HOME.x else "East"
	metrics[road+" warning"] = "%.1f s"%maxf(0,r.departure-m.now)

func update(s,m,dt: float) -> void:
	m.track_villagers(s,production,VILLAGERS,4.0)
	for r in routes:
		if m.active(r.visit):
			var t: Dictionary = m.tasks[r.visit]
			var inside: bool = not m.near(s,t.point,t.radius,["scout"]).is_empty()
			r.look = r.look+dt if inside and s.camera.distance_to(t.point)<400 else 0.0
			m.set_progress(r.visit,r.look)
			if r.look>=0.999: m.complete(r.visit)
		# Missed scouting still leads to a raid.
		if not r.seen and (m.active(r.defense) or m.tasks[r.visit].state=="done"):
			_reveal(s,m,r)
		if not m.active(r.defense): continue
		var task: Dictionary = m.tasks[r.defense]
		if m.now+0.00001<r.departure:
			task.hint = "Raid leaves in %ds. Send %s [%s] to intercept." % [ceili(r.departure-m.now),NAMES[r.type],PICKS[r.type]]
			continue
		if r.raid.is_empty():
			var approach := Vector2(-170 if task.point.x<s.HOME.x else 170,600)
			r.raid = m.raid(s,RAIDERS[r.type],4,task.point+approach,task.point,71)
			m.focus = r.defense
		var breached := false
		for id in r.raid:
			var enemy: Dictionary = s.units[id]
			if enemy.get("withdrawn",false) or enemy.pos.distance_to(task.point)>task.radius: continue
			if m.near(s,enemy.pos,130,GUARDS).is_empty(): breached = true
		r.breach = r.breach+dt if breached else 0.0
		task.hint = "Raiders on the road! Stop them within %ds." % ceili(maxf(0,3-r.breach)) if breached else "Drive off the raiders. Send %s [%s]." % [NAMES[r.type],PICKS[r.type]]
		m.set_progress(r.defense,float(m.routed_count(s,r.raid))/r.raid.size())
		if r.breach>=2.999:
			m.fail(r.defense)
		elif m.has_routed(s,r.raid):
			m.complete(r.defense)
