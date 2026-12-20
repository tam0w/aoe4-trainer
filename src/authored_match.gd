extends RefCounted
## Executes a validated scenario with the same fixed simulation step as the built-ins.
const Spec = preload("res://src/scenario_spec.gd")
const KnightDecision = preload("res://src/knight_decision.gd")
const Economy = preload("res://src/economy_rules.gd")
var design: Dictionary
var squads := {}
var origins := {}
var sentries := {}
var destinations := {}
var states := []
var bookmarks := {}
var spawn_order := []
var rng := RandomNumberGenerator.new()
var metrics := {}
var selected_time := -1.0
var response_time := -1.0
var reason := ""
var selection_at := -1.0

func setup(s, definition: Dictionary, variant: int) -> void:
	design = definition.duplicate(true)
	rng.seed = variant
	for i in design.units.size():
		var row: Dictionary=design.units[i]
		if row.get("extra",0)>0: row.count+=rng.randi_range(0,row.extra)
		if row.get("late",0)>0:
			var delay:=rng.randi_range(0,row.late)
			row.at+=delay
			for g in design.goals:
				if g.rule in Spec.TARGETED and g.subject==i: g.at+=delay
	# A raid choosing between two targets must see all friendly placements
	# arriving at the same instant, regardless of editor list order.
	var reactive := []
	for i in design.units.size():
		var u: Dictionary=design.units[i]
		if u.enemy and (u.flank or design.goals.any(func(g):return g.rule=="adapt" and g.subject==i)):
			reactive.append(i)
		else: spawn_order.append(i)
	spawn_order.append_array(reactive)
	s.terrain_seed = variant
	s.camera = Vector2(design.x,design.y)
	s.action_observer = observe
	var m = s.match_run
	_spawn_due(s,m)
	# The two locations remain bound across attempts. Only the attack and
	# requested view change, so a wrong recall is an actual camera jump.
	if design.get("mix","")=="views" and design.goals.any(func(g): return g.rule=="camera" and g.get("precise",false)):
		bookmarks={"1":s.NORTH,"2":s.EAST}
	for view in design.get("bookmarks",[]):
		bookmarks[str(view.slot)] = Vector2(view.x,view.y)
	for g in design.goals:
		var point := Vector2(g.x,g.y)
		if g.rule=="camera": bookmarks[str(g.slot)] = point
		if g.rule not in Spec.AREAS and not g.get("directed",false): point = Vector2.INF
		# Unresolved dependencies stay dormant until their parent finishes.
		var opens: float = g.at if g.after<0 else 100000
		if g.rule in ["defend","route","counter","adapt","garrison"]:
			var row: Dictionary = design.units[g.subject]
			point=destinations.get(g.subject,Vector2(row.tx,row.ty))
			if design.goals.size()==1 and g.rule in ["defend","route"] and s.camera==Vector2(row.tx,row.ty):
				s.camera=point
		var index: int = m.add(g.title,g.hint,point,opens+g.limit,opens,g.radius)
		m.tasks[index].defense=g.rule in ["defend","route","counter","adapt","garrison"]
		states.append({"waiting":g.after>=0,"time":-1.0,"selected":-1.0,"held":0.0,"done":false,
			"amount":0,"base":-1,"corrections":0,"feedback":"","pulled":{},"recall":false,"breach":false,"wrong":false})
	# A standalone quota can finish immediately. During a fight the idle
	# budget stays live until the other jobs resolve. Never wait on a child
	# that itself has to wait on this quota.
	for i in design.goals.size():
		var g: Dictionary=design.goals[i]
		if g.rule=="produce" and g.key=="train_villager" and g.idle>0 and design.goals.size()>1 and not design.goals.any(func(child):return child.after==i):
			states[i].sustain=true
	Economy.setup(s,m,design)
	update(s,m,0.0)
	m._sync(s)

func _spawn_due(s,m) -> void:
	if squads.size()==design.units.size(): return
	for i in spawn_order:
		var row: Dictionary = design.units[i]
		if squads.has(i) or row.at>s.elapsed+0.00001: continue
		var p := Vector2(row.x,row.y)
		if row.spread>0:
			p += Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0,row.spread)
		var dest := Vector2(row.tx,row.ty)
		if row.enemy and row.get("flank",false):
			var alt := Vector2(row.altx,row.alty)
			if m.near(s,alt,275,s.MILITARY).size()<m.near(s,dest,275,s.MILITARY).size():
				p += alt-dest
				dest=alt
		var kind: String=row.kind
		if row.enemy and design.goals.any(func(g): return g.rule=="adapt" and g.subject==i):
			kind=Economy.adapt(s,row.kind)
		p=s.terrain.spawn_point(kind,p,Vector2(row.x,row.y),kind in Spec.SHIPS,kind in Spec.BUILDINGS)
		var ids: Array = s._squad(kind,row.count,p,row.enemy)
		squads[i] = ids
		if not row.enemy and row.get("post",0)>0:
			var posts := {}
			for id in ids: posts[id]=s.units[id].pos
			sentries[i]=posts
		origins[i]=s.units[ids[0]].pos
		if row.enemy and row.get("role","raid")=="raid":
			destinations[i]=dest
			m.notify_attack(dest,s.elapsed,true)
			for j in m.tasks.size():
				if design.goals[j].rule in ["defend","route","counter","adapt","garrison"] and design.goals[j].subject==i:
					m.tasks[j].point=dest
		for id in ids:
			var u: Dictionary = s.units[id]
			u.hp = row.hp/100.0
			if not row.enemy and kind=="villager" and row.get("working",false): Economy.start_work(s,u)
			if row.enemy:
				u.role=row.get("role","raid")
				for flag in Spec.TACTICS:
					if row.get(flag,false): u[flag]=true
				if row.has("occupants"): u.occupants=row.occupants
				if u.role!="raid": continue
				u.retreat = u.pos
				u.raid_target = dest+(u.pos-p)*0.35
				if row.has("hunt"): u.hunt=row.hunt
				u.waypoint = u.raid_target
				u.speed = row.speed if row.speed>0 else s.SPEED[kind]
				u.ready_at = row.at+row.get("lead",0)
				m._raiders.append(id)
			elif row.group:
				if not s.groups.has(row.group): s.groups[row.group]=[]
				s.groups[row.group].append(id)

# A flank may lend some of its defenders, or briefly reposition. Score
# separation from the post, so a corrected order is still useful practice.
func _check_posts(s,st: Dictionary,dt: float) -> void:
	for row in sentries:
		var placement: Dictionary=design.units[row]
		var posts: Dictionary=sentries[row]
		var nearby := 0
		for id in posts:
			var u: Dictionary=s.units[id]
			if u.hp>0 and u.mode!="aboard" and u.pos.distance_to(posts[id])<=placement.post: nearby+=1
		if nearby*2>=posts.size(): continue
		st.exposed=st.get("exposed",0.0)+dt
		if st.exposed>=0.9999:
			st.wrong=true
			st.feedback="Group %d left its post"%placement.group if placement.group else "Too few units left on guard"
			reason=st.feedback
		return
	st.exposed=0.0

func _mistake(st: Dictionary, message: String) -> void:
	st.corrections+=1
	st.feedback=message

# Only a unit that actually damaged THIS wave certifies a useful order.
# Replacing a waypoint before any contact replaces its timing too. An
# automatic response to a later wave earns no instant reaction time.
func _contact(s,guard: Dictionary,enemy: int) -> void:
	var m = s.match_run
	for i in m.current():
		var g: Dictionary = design.goals[i]
		if g.rule=="reinforce" and g.has("source") and guard.id in squads.get(g.source,[]):
			var threat: Dictionary=s.units[enemy]
			if guard.order_time>=m.tasks[i].opens and threat.kind in Spec.LAND_ARMY and squads.get(g.subject,[]).any(func(id):return s.units[id].pos.distance_to(threat.pos)<=640):
				states[i].covered=true
		if g.rule=="surround" and enemy in squads.get(g.subject,[]):
			preload("res://src/encirclement.gd").contact(s,states[i],guard,enemy)
		if g.rule not in ["defend","route","counter","adapt"] or enemy not in squads.get(g.subject,[]): continue
		var st: Dictionary = states[i]
		if g.rule in ["counter","adapt"]:
			if guard.kind not in Economy.RESPONSES[s.units[enemy].kind]: continue
			st.deployed=true
			if not st.has("counter_hits"): st.counter_hits={}
			st.counter_hits[enemy]=true
		var opens: float = m.tasks[i].opens
		if st.time>=0 or guard.order_time<opens: continue
		st.time=guard.order_time-opens
		if guard.get("selected_at_order",-1.0)>=opens: st.selected=guard.selected_at_order-opens

# Rebuild the intended membership from the setup and earlier successful
# assignments, independent of any overwrites the player made afterwards.
func _expected_group(i: int,slot: int) -> Array:
	var members := []
	for row in design.units.size():
		if design.units[row].group==slot and not design.units[row].enemy:
			members.append_array(squads.get(row,[]))
	for j in i:
		var prev: Dictionary = design.goals[j]
		if prev.rule not in ["assign","add"] or prev.slot!=slot or not states[j].done: continue
		if prev.rule=="assign": members.clear()
		for id in squads.get(prev.subject,[]):
			if id not in members: members.append(id)
	return members

func _edit_group(s,i: int,g: Dictionary,st: Dictionary,cmd: String,ids: Array,squad: Array) -> bool:
	if not cmd.begins_with("hkgroup_") or squad.is_empty(): return false
	var slot := str(g.slot)
	var adding: bool = g.rule=="add"
	var assigning: bool = cmd=="hkgroup_set"+slot
	var appending: bool = cmd in ["hkgroup_add"+slot,"hkgroup_add_exclusively"+slot]
	if not assigning and not appending:
		if ids==squad and (cmd.begins_with("hkgroup_set") or cmd.begins_with("hkgroup_add")):
			_mistake(st,"Wrong group number")
		return false
	if adding and assigning:
		_mistake(st,"Replaced the group instead of adding")
		return false
	if not adding and appending:
		_mistake(st,"Added units instead of setting the group")
		return false
	if not s._same(ids,squad):
		var omitted: int = squad.filter(func(id): return id not in ids).size()
		var missing := "Missed 1 unit" if omitted==1 else "Missed %d units"%omitted
		_mistake(st,missing if omitted else "Selected extra units")
		return false
	if adding:
		var keep := _expected_group(i,g.slot)
		if keep.is_empty() or not s._same(s.groups.get(g.slot,[]),keep+squad):
			_mistake(st,"Original group members missing")
			return false
	return true

func _recall(s,i: int,g: Dictionary,st: Dictionary,cmd: String,ids: Array,squad: Array,when: float,move: bool) -> bool:
	var slot := str(g.slot)
	if cmd in ["hkgroup_select"+slot,"hkgroup_focus"+slot]:
		var expected := _expected_group(i,g.slot)
		st.recall=s.recalled_group==g.slot and not squad.is_empty() and squad.all(func(id): return id in ids) and s._same(expected,ids)
		if st.recall:
			st.selected=when
		else: _mistake(st,"Check group %s membership"%slot)
		return false
	if not move or squad.is_empty(): return false
	if not st.recall or s.recalled_group!=g.slot or not s._same(_expected_group(i,g.slot),ids):
		if design.goals.size()==1 or ids.any(func(id): return id in squad):
			_mistake(st,"Recall group %s before ordering"%slot)
		return false
	var lead: Dictionary=s.units[squad[0]]
	var dest: Vector2=lead.order_point
	if s.terrain.mixed and cmd!="focus" and not s.terrain.reachable(lead.pos,dest):
		_mistake(st,"No route to the destination")
		return false
	if dest.distance_to(lead.pos)<=80:
		_mistake(st,"Order too close to the group")
		return false
	if g.get("directed",false):
		# Test the route of the order, not whether the army stood on a marker.
		# A click past the intended front or directly on a raider also works.
		var target := Vector2(g.x,g.y)
		var origin: Vector2=origins[g.subject]
		if Geometry2D.get_closest_point_to_segment(target,origin,dest).distance_to(target)>g.radius or (dest-origin).dot(target-origin)<=0:
			_mistake(st,"Sent group %s off course"%slot)
			return false
	return true

func _withdraw(s,g: Dictionary,st: Dictionary,ids: Array,squad: Array,cmd: String,exact: bool) -> bool:
	if not ids.any(func(id): return id in squad):
		# A mistaken group pull can be repaired by redirecting the healthy
		# riders to their post or back toward the fight.
		for id in ids:
			if not st.pulled.has(id): continue
			var u: Dictionary=s.units[id]
			var from: Vector2=st.pulled[id].start
			if u.order_point.distance_to(from)<180 or (u.order_point-from).dot(st.pulled[id].delta)<=0:
				st.pulled.erase(id)
		return false
	if not exact or cmd!="move":
		for id in ids:
			if id in squad or s.units[id].kind not in s.MILITARY: continue
			var u: Dictionary=s.units[id]
			st.pulled[id]={"start":u.pos,"delta":u.order_point-u.pos}
		st.time=-1.0
		if not exact: st.selected=-1.0
		_mistake(st,"Move only the injured unit")
		return false
	var pull: Vector2=s.units[squad[0]].order_point-origins[g.subject]
	var closest := INF
	var approach := Vector2.ZERO
	for u in s.units:
		if not u.enemy or u.get("withdrawn",false): continue
		var offset: Vector2=u.pos-origins[g.subject]
		if offset.length_squared()<closest:
			closest=offset.length_squared()
			approach=offset
	if pull.normalized().dot(approach.normalized())>0.5:
		st.time=-1.0
		_mistake(st,"Move away from the attackers")
		return false
	if pull.length()<=220:
		st.time=-1.0
		_mistake(st,"Move farther from the fight")
		return false
	return true

func observe(s,cmd: String,ids: Array) -> void:
	var m = s.match_run
	if cmd=="contact":
		_contact(s,s.units[ids[0]],ids[1])
		return
	var move := cmd in ["move","attack","focus","patrol"]
	if cmd=="select":
		selection_at=s.elapsed
		for id in ids: s.units[id].last_selected_at=s.elapsed
	if move:
		for id in ids: s.units[id].selected_at_order=selection_at
	for i in m.current():
		var g: Dictionary = design.goals[i]
		var st: Dictionary = states[i]
		var squad: Array = squads.get(g.subject,[])
		var exact: bool = not squad.is_empty() and s._same(ids,squad)
		var issued := false
		var when: float = maxf(0.0,s.elapsed-m.tasks[i].opens)
		if cmd=="direct_hit":
			if g.rule=="destroy" and ids[1] in squad and (not g.has("source") or ids[0] in squads.get(g.source,[])):
				var order: Vector2=ids[2]
				var opened: float=m.tasks[i].opens
				if order.x+0.000001>=opened:
					if not st.has("confirmed"): st.confirmed={}
					st.confirmed[ids[1]]=true
					if st.time<0:
						st.time=maxf(order.x-opened,0)
						st.selected=maxf(order.y-opened,0) if order.y+0.000001>=opened else -1.0
			continue
		if g.rule=="surround": preload("res://src/encirclement.gd").observe(s,st,cmd,ids)
		Economy.observe(s,m,g,st,squad,cmd,ids,when)
		if g.has("_choice"):
			KnightDecision.observe(self,s,g,st,cmd,ids,when)
			continue
		if cmd=="select":
			if g.rule=="recall": st.recall=false
			var relevant: bool = exact and g.rule in Spec.TARGETED and g.rule!="recall"
			if g.rule in ["queue","produce","home","build"]:
				var needed: Array = s.MILITARY
				match g.rule:
					"queue","produce": needed=[s.TRAIN[g.key]]
					"home": needed=["town_center"]
					"build": needed=["villager"]
				relevant = not ids.is_empty() and ids.all(func(id): return s.units[id].kind in needed)
			if relevant and st.selected<0: st.selected=when
			continue
		match g.rule:
			"embark": issued=cmd=="boarding" and ids.any(func(id):return id in squad)
			"land": issued=cmd=="unloading" and squad.any(func(id): return s.units[id].get("carrier",-1) in ids or (s.units[id].mode=="boarding" and s.units[id].target in ids))
			"destroy":
				if not g.get("precise",false) and cmd in ["attack","ground"]:
					issued=true
					if st.time<0 and selection_at>=m.tasks[i].opens: st.selected=selection_at-m.tasks[i].opens
			"heal":
				if cmd=="move" and exact and not st.has("departure"):
					issued=true
					st.departure=s.units[ids[0]].pos
					st.departure_hp=s.units[ids[0]].hp
			"escape": issued=cmd=="move" and squad.any(func(id):return id in ids and s.units[id].has("last_strike"))
			"queue","produce":
				if cmd in s.TRAIN:
					if cmd!=g.key and g.rule=="queue" and not m.current().any(func(j): return design.goals[j].rule in ["queue","produce"] and design.goals[j].key==cmd):
						st.wrong = true
						reason = "Wrong queue item"
					elif cmd==g.key:
						issued=true
						var total: int = m.count(cmd)
						for u in s.units: total+=u.queue.count(cmd)
						st.amount = total-st.base
						st.done = g.rule=="queue" and st.amount>=g.count
			"build":
				if cmd.begins_with("build_") or cmd.begins_with("landmark_"):
					var b: Dictionary = s.units.back()
					issued = b.kind==g.key and b.pos.distance_to(Vector2(g.x,g.y))<=g.radius
					st.done=issued
			"home":
				issued = cmd=="select_focus_capital" and not ids.is_empty() and s.units[ids[0]].kind=="town_center"
				st.done=issued
			"camera":
				issued = cmd=="apply_camera_location_"+str(g.slot) and s.camera.distance_to(Vector2(g.x,g.y))<=g.radius
				if g.get("precise",false) and cmd.begins_with("apply_camera_location_") and not issued:
					_mistake(st,"Recalled the other view")
				st.done=issued
			"reinforce":
				if exact and cmd in ["move","attack","focus"] and not st.has("sent"):
					st.sent=when
					st.sent_selection=st.selected
				if cmd in ["hkgroup_add"+str(g.slot),"hkgroup_add_exclusively"+str(g.slot)]:
					st.added=exact
					if not exact: _mistake(st,"Add only the reinforcements")
			"assign","add":
				issued=_edit_group(s,i,g,st,cmd,ids,squad)
				st.done=issued
			"recall":
				issued=_recall(s,i,g,st,cmd,ids,squad,when,move)
				st.done=issued
			"attack":
				issued = exact and cmd=="attack" and s.units[ids[0]].order_point.distance_to(s.units[ids[0]].pos)>80
				if issued and s.terrain.mixed and not s.terrain.reachable(s.units[ids[0]].pos,s.units[ids[0]].order_point):
					_mistake(st,"No route to the destination")
					issued=false
				st.done=issued
			"withdraw":
				if move: issued=_withdraw(s,g,st,ids,squad,cmd,exact)
			"escort","scout","hold","relocate":
				if move and ids.any(func(id): return id in squad):
					# A monk can travel with an escort. Sweeping up the monk
					# at the other site, or the army with a lone scout, needs
					# a fresh local order before this attempt can score.
					if g.get("precise",false) and g.rule in ["scout","hold"] and not exact:
						var kind: String=s.units[squad[0]].kind
						if g.rule=="scout" or ids.any(func(id): return id not in squad and s.units[id].kind==kind):
							_mistake(st,"Sent other troops with the scout" if g.rule=="scout" else "Moved both groups")
							st.time=-1.0
							st.selected=-1.0
							continue
					var dest: Vector2=s.units[ids[0]].order_point
					var p := Vector2(g.x,g.y)
					var id: int=squad[0]
					issued=Geometry2D.get_closest_point_to_segment(p,s.units[id].pos,dest).distance_to(p)<=g.radius
					if not issued and design.goals.size()==1 and st.time<0:
						_mistake(st,"Sent units off course")
			"defend","route":
				# A move for another simultaneous objective is not a mistake.
				if move and design.goals.size()==1 and not squad.is_empty() and ids.any(func(id): return s.units[id].kind in s.MILITARY):
					var start: Vector2 = s.units[squad[0]].pos
					var end: Vector2 = destinations[g.subject]
					var point: Vector2 = s.units[ids[0]].order_point
					if point.distance_to(Geometry2D.get_closest_point_to_segment(point,start,end))>340:
						_mistake(st,"Order away from the raid")
			"shelter": issued = squad.any(func(id): return s.units[id].has("shelter_id"))
		if issued and st.time<0: st.time=when

func update(s,m,dt: float) -> void:
	_spawn_due(s,m)
	for i in states.size():
		var g: Dictionary = design.goals[i]
		var st: Dictionary = states[i]
		var t: Dictionary = m.tasks[i]
		if st.waiting:
			var parent: Dictionary = m.tasks[g.after]
			if parent.state not in ["missed","done"]: continue
			st.waiting=false
			t.opens=parent.ended+g.at
			t.due=t.opens+g.limit
			if parent.state=="missed":
				t.opens=m.now
				t.due=m.now
				t.state="open"
				m.fail(i)
				continue
			if g.at==0:
				t.state="open"
				m.focus=i
		if not m.active(i): continue
		var ids: Array = squads.get(g.subject,[])
		if g.rule in Spec.TARGETED and ids.is_empty(): continue
		var unit: Dictionary = s.units[ids[0]] if not ids.is_empty() else {}
		if g.rule in ["withdraw","escort","relocate","hold","scout","shelter"] and ids.any(func(id):return s.units[id].hp<=0):
			st.wrong=true
			st.feedback="Lost a unit needed for this objective"
			reason=st.feedback
			m.fail(i)
			continue
		if g.has("_choice"):
			KnightDecision.update(self,s,m,g,st,i,dt)
		match g.get("_dispatch",g.rule):
			"surround": preload("res://src/encirclement.gd").update(s,m,st,ids,i)
			"bait": preload("res://src/charge_bait.gd").update(s,m,g,st,ids,i,dt)
			"reinforce": preload("res://src/reinforce.gd").update(s,m,g,st,ids,i,dt)
			"embark","land","destroy","escape","dodge","brace","heal","kite":
				preload("res://src/field_objectives.gd").update(s,m,g,st,ids,i,dt)
			"queue","produce":
				var n: int = m.count(g.key)
				if st.base<0:
					st.base=n
					if g.rule=="queue":
						for b in s.units: st.base+=b.queue.count(g.key)
				if g.rule=="produce":
					st.amount=maxi(0,n-st.base)
					st.done=st.amount>=g.count
					if g.idle>0:
						for b in s.units:
							if b.enemy or b.hp<=0 or b.kind!="town_center": continue
							if not st.has("idle"): st.idle={}
							if b.get("idle_time",0)>0: st.idle[b.id]=st.idle.get(b.id,0.0)+dt
							if st.idle.get(b.id,0)>g.idle+0.001:
								st.wrong=true
								reason="Town Center idle too long"
								st.feedback=reason
						if st.done and st.get("sustain",false):
							for other in states.size():
								if other==i or states[other].get("sustain",false): continue
								var target: Dictionary=m.tasks[other]
								if target.state in ["waiting","open"]:
									st.done=false
									t.due=maxf(t.due,target.due+0.1 if not states[other].waiting else m.now+1)
									t.title="Keep training villagers · %ds idle limit"%g.idle
									t.hint="Keep the Town Center working until the fight ends. [select_all_town_centers] · [train_villager]"
				m.set_progress(i,float(st.amount)/g.count)
			"defend","route":
				for uid in ids:
					var rider: Dictionary = s.units[uid]
					if rider.get("engaged",false): st.engaged=true
					if rider.hp>0 and not rider.get("withdrawn",false) and rider.pos.distance_to(rider.raid_target)<g.radius:
						st.breach=true
				if st.breach and g.rule=="defend":
					st.wrong=true
					reason="Raid broke through"
				m.set_progress(i,float(m.routed_count(s,ids))/ids.size())
				st.done=m.has_routed(s,ids) and st.get("engaged",false)
				if st.done and g.get("recover",0)>0: st.done=Economy.recovered(s,m,g,i)
			"withdraw":
				var away: bool = unit.pos.distance_to(origins[g.subject])>220
				var safe: bool = unit.mode not in ["sheltered","aboard"] and m.near(s,unit.pos,225,s.MILITARY,true).is_empty()
				st.held=st.held+dt if safe and away and st.time>=0 and st.pulled.is_empty() else 0.0
				m.set_progress(i,st.held/0.5)
				st.done=st.held>=0.4999
			"shelter":
				var inside := 0
				for uid in ids:
					var worker: Dictionary = s.units[uid]
					if worker.mode=="sheltered": inside+=1
					if worker.has("shelter_id") and st.time<0: st.time=m.now-t.opens
					if worker.hp<design.units[g.subject].hp/100.0:
						st.wrong=true
						reason="Worker hit before shelter"
				m.set_progress(i,float(inside)/ids.size())
				st.done=inside==ids.size()
			"staff","relocate","block","counter","adapt","garrison","priority","landmark":
				Economy.update_goal(s,m,g,st,ids,i,dt)
			"escort":
				var danger := false
				for uid in ids:
					var p: Vector2 = s.units[uid].pos
					if not m.near(s,p,110,s.MILITARY,true).is_empty() and m.near(s,p,190,s.MILITARY).is_empty(): danger=true
				if danger: st.held+=dt
				if st.held>=g.hold:
					st.wrong=true
					reason="Siege left exposed"
				st.done=st.time>=0 and ids.all(func(id): return s.units[id].mode not in ["sheltered","aboard"] and s.units[id].pos.distance_to(Vector2(g.x,g.y))<=g.radius and not m.near(s,s.units[id].pos,190,s.MILITARY).is_empty())
			"scout","hold":
				var p := Vector2(g.x,g.y)
				var ready: bool = ids.all(func(id): return s.units[id].hp>0 and s.units[id].mode not in ["sheltered","aboard"] and s.units[id].pos.distance_to(p)<=g.radius)
				if g.rule=="scout": ready = ready and s.camera.distance_to(p)<400
				elif g.get("precise",false):
					# Check the front when sending the monk or during capture.
					# The player is free to jump away while the site finishes.
					if st.time>=0 and s.camera.distance_to(p)<530: st.visited=true
					ready = ready and st.get("visited",false)
				st.held=st.held+dt if ready and m.near(s,p,g.radius,s.MILITARY,true).is_empty() and st.time>=0 else 0.0
				m.set_progress(i,st.held/g.hold)
				st.done=st.held>=g.hold-0.0001
		if not sentries.is_empty() and g.rule in ["heal","land","embark","defend","route","escort","scout","hold"]:
			_check_posts(s,st,dt)
			# An objective cannot end successfully during the correction window.
			if st.exposed>0: st.done=false
		Economy.check_discipline(s,m,g,st,ids,i,dt)
		if st.wrong: m.fail(i)
		elif st.done: m.complete(i)
		elif m.now+0.00001>=t.due and not reason: reason=st.feedback if st.feedback else "Time expired"
	_refresh_times(m)

# A misclick can invalidate a retreat, or a later hit can confirm an earlier
# defense order. Recompute the pair instead of freezing the first candidate.
func _refresh_times(m) -> void:
	var earliest := INF
	response_time=-1.0
	selected_time=-1.0
	for i in states.size():
		var st: Dictionary=states[i]
		if st.time<0 or st.wrong: continue
		var instant: float = m.tasks[i].opens+st.time
		if instant>=earliest: continue
		earliest=instant
		selected_time=st.selected
		response_time=st.time
	if selected_time>=0: metrics["Selection"]="%.2f s"%selected_time
	else: metrics.erase("Selection")
	if response_time>=0: metrics["First order"]="%.2f s"%response_time
	else: metrics.erase("First order")
