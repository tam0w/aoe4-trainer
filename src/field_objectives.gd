extends RefCounted
## Credit the actual crossing, attack or retreat. A command alone is never
## enough. Keep IDs stable through boarding, casualty and reinforcement events.

static func update(s, m, g: Dictionary, st: Dictionary, ids: Array, i: int, dt: float) -> void:
	var opens: float=m.tasks[i].opens
	# A dependent objective must see a fresh event after its parent.
	var cue := opens+0.00001 if g.after>=0 and g.at==0 else opens
	var live := ids.filter(func(id): return s.units[id].hp>0)
	var amount := 0
	var quota := ids.size()
	var problem := ""
	match g.rule:
		"kite":
			quota=g.count
			if live.size()<ids.size(): problem="Lost a ranged unit"
			if not st.has("shots"): st.shots={}
			var streaks: Array[int]=[]
			for id in live:
				var u: Dictionary=s.units[id]
				var previous: Dictionary=st.shots.get(id,{})
				var shot: float=u.get("released_at",-1.0)
				if shot>=cue and shot>previous.get("at",-1.0) and u.kiting_shot and u.released_order+0.000001>=cue and u.released_order<=shot+0.000001:
					if st.time<0: st.time=maxf(0,u.released_order-opens)
					var streak := 1
					if not previous.is_empty() and u.get("last_move_order",-1.0)>=previous.at and u.last_move_order<=u.released_order+0.000001:
						var retreat: Vector2=u.release_origin-previous.origin
						if retreat.dot(previous.away)>=65: streak=previous.streak+1
					previous={"streak":streak,"at":shot,"origin":u.release_origin,"away":u.released_end.direction_to(u.release_origin)}
					st.shots[id]=previous
				streaks.append(previous.get("streak",0))
			# Require three quarters of the group. Staggered shots count once per
			# shooter, so a single volley from a large group cannot pass the drill.
			streaks.sort()
			if not streaks.is_empty(): amount=streaks[streaks.size()/4]
			st.feedback="Move back between shots" if amount else "Attack the approaching troops"
		"heal":
			quota=1
			if not ids.is_empty() and live.is_empty(): problem="The wounded unit died"
			elif not live.is_empty() and st.has("departure"):
				var patient: Dictionary=s.units[live[0]]
				var recovered: float=(patient.hp-st.departure_hp)*s.max_health(patient)
				st.recovered=recovered
				var moved: bool=patient.pos.distance_to(st.departure)>=250 and patient.pos.distance_to(m.scenario.origins[g.subject])>=250
				if moved and patient.get("healed_at",-1.0)>=cue and recovered>=10: amount=1
				st.feedback="Stay near the monk until healed for 10 HP" if moved else "Pull the wounded unit away from the fight"
			else: st.feedback="Select only the wounded unit"
		"dodge","brace":
			quota=1
			for id in ids:
				var u: Dictionary=s.units[id]
				if g.rule=="dodge":
					if u.get("last_volley_hit",-1.0)>=cue:
						problem="The volley hit your group"
					elif u.get("last_dodge_launch",-1.0)>=cue:
						amount=1
						st.time=u.last_dodge_order-opens
						st.reaction=maxf(0,u.last_dodge_order-u.last_dodge_launch)
				elif u.get("last_brace_at",-1.0)>=cue and u.get("brace_order",-1.0)>=cue and u.brace_order<=u.last_brace_at:
					amount=1
					st.time=u.brace_order-opens
			if live.size()!=ids.size(): problem="Lost a unit in the group"
			if amount==0 and not problem:
				st.feedback="Move after the mangonel fires" if g.rule=="dodge" else "Stop the spears in the path of the charge"
			if problem: amount=0
		"destroy":
			quota=g.count
			var deliberate: bool=g.get("precise",false)
			for id in ids:
				var victim: Dictionary=s.units[id]
				if victim.hp>0: continue
				if deliberate:
					if not st.get("confirmed",{}).has(id): continue
				elif not victim.get("engaged",false) or victim.get("last_hit_at",-1.0)<cue: continue
				amount+=1
			if amount+live.size()<quota:
				problem="Target lost before a direct hit" if deliberate else "Your troops didn’t engage the target"
			if g.has("protect"):
				var keep: Array=m.scenario.squads.get(g.protect,[])
				if keep.any(func(id): return s.units[id].hp<=0): problem="Lost a unit you needed to protect"
		"embark":
			for id in live:
				if s.units[id].mode=="aboard" and s.units[id].get("boarded_at",-1.0)>=cue: amount+=1
			if live.size()<quota: problem="Lost troops before boarding"
		"land":
			var point := Vector2(g.x,g.y)
			for id in live:
				var passenger: Dictionary=s.units[id]
				if passenger.mode=="aboard" or passenger.get("landed_at",-1.0)<cue: continue
				if passenger.landing_point.distance_to(point)<=g.radius and s.terrain.reachable(passenger.landing_point,point):
					amount+=1
				elif st.get("last_landing",-1.0)<passenger.landed_at:
					st.corrections+=1
					st.last_landing=passenger.landed_at
					st.feedback="Wrong landing. Board again and cross to the marked shore."
			if live.size()<quota: problem="Lost troops before landing"
		"escape":
			quota=g.count
			if live.size()<quota: problem="Too few survivors"
			# One rider may get the killing blow before the others finish
			# closing. The whole squad must leave that engagement together.
			var latest := -1.0
			var origin := Vector2.ZERO
			for id in ids:
				var u: Dictionary=s.units[id]
				if u.get("last_strike",-1.0)>latest:
					latest=u.last_strike
					origin=u.strike_origin
			if latest>=0:
				for id in live:
					var u: Dictionary=s.units[id]
					if u.mode in ["aboard","sheltered"] or u.get("order_time",-1.0)<maxf(opens,latest): continue
					if u.pos.distance_to(origin)>=350 and _safe(s,u): amount+=1
			st.held=st.held+dt if amount>=quota else 0.0
	m.set_progress(i,float(amount)/quota)
	st.amount=amount
	st.done=amount>=quota and (g.rule!="escape" or st.held>=0.9999)
	if st.done: st.feedback=""
	if problem:
		st.feedback=problem
		st.wrong=true
		m.scenario.reason=problem

static func _safe(s,u: Dictionary) -> bool:
	for enemy in s.units:
		if not enemy.enemy or enemy.hp<=0 or enemy.mode in ["sheltered","aboard"]: continue
		var reach: float=s.Combat.threat_range(s,enemy)
		if reach<=0: continue
		if s.terrain.mixed and s.Combat.blocked_melee(s,enemy,u) and not s.terrain.reachable(enemy.pos,u.pos): continue
		if u.pos.distance_to(enemy.pos)<=maxf(reach,300.0): return false
	return true
