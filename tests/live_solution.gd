extends RefCounted
## Play the field drills through ordinary selection, group recall and orders.
## Find targets from the active objective. Reuse this for isolated attempts.
static func play(s) -> void:
	var run=s.match_run
	var d: Dictionary=run.scenario.design
	var goal: Dictionary=d.goals[0]
	var targets: Array=run.scenario.squads[goal.subject]
	var target: Dictionary=s.units[targets[0]]
	if goal.rule=="surround":
		var middle:=Vector2.ZERO
		for id in targets: middle+=s.units[id].pos
		middle/=targets.size()
		for side in [-1,1]:
			s.command("hkgroup_select1" if side==-1 else "hkgroup_select2")
			var toward: float=signf(middle.x-s.center().x)
			s.order(middle+Vector2(toward*70,side*330))
			s.tick(0.27)
		s.tick(1.46)
		for slot in [1,2]:
			s.command("hkgroup_select"+str(slot))
			s.command("squad_order_attack_move")
			s.order(middle)
			s.tick(0.36)
	elif goal.rule=="bait":
		var guard: Dictionary=d.units[d.units.find_custom(func(u): return not u.enemy and u.kind=="spearman")]
		s.command("hkgroup_select"+str(guard.group))
		s.command("general_toggle_stand_ground")
		s.command("hkgroup_select"+str(d.units[goal.subject].group))
		for step in 100:
			s.tick(0.05)
			if s.finished: return
			if s.units.any(func(u): return u.enemy and u.get("charging",false) and u.charge_target in targets): break
		s.tick(0.26)
		var center: Vector2=s.center()
		s.order(center+center.direction_to(Vector2(guard.x,guard.y))*365)
	elif goal.rule in ["destroy","garrison"] and d.units.any(func(row):return row.kind=="outpost" and not row.enemy) and d.units.filter(func(row):return row.enemy and row.get("hunt","")=="workers").size()>=2:
		# Cover the outpost while switching to the mobile defense on the other flank.
		var tower: Dictionary=s.units[s.units.find_custom(func(u):return u.kind=="outpost" and not u.enemy)]
		for row in d.units:
			if row.kind=="villager" and row.group>0 and tower.pos.distance_to(Vector2(row.x,row.y))<300:
				s.command("hkgroup_select"+str(row.group))
				s.command("villager_seek_shelter")
				break
		s.tick(0.25)
		for g in d.goals:
			if g.rule!="destroy" or not g.has("source"): continue
			var raider: Dictionary=s.units[run.scenario.squads[g.subject][0]]
			s.command("hkgroup_focus"+str(d.units[g.source].group))
			s.order(raider.pos,raider.id)
		for step in 150:
			s.tick(0.1)
			if s.finished: return
			if not s.units.any(func(u):return u.enemy and u.hp>0 and u.pos.distance_to(tower.pos)<950): break
		s.command("return_villagers_to_work")
	elif goal.rule=="reinforce":
		var threat: Dictionary=s.units[s.units.find_custom(func(u):return u.enemy)]
		var front: Dictionary=d.units[d.units.find_custom(func(u):return not u.enemy and u.group==goal.slot)]
		var line:=Vector2(front.x,front.y)
		var screen: Dictionary=d.units[goal.source]
		s.command("hkgroup_select"+str(screen.group))
		var crossing: Vector2=target.pos.lerp(line,0.5)
		s.order(crossing.move_toward(threat.pos,265))
		s.tick(0.3)
		s.command("hkgroup_select"+str(d.units[goal.subject].group))
		s.order(line+Vector2(0,40))
		s.command("hkgroup_add"+str(goal.slot))
		s.tick(1.45)
		s.command("hkgroup_select"+str(screen.group))
		s.command("general_toggle_stand_ground")
	elif goal.rule=="kite":
		s.command("hkgroup_select"+str(d.units[goal.subject].group))
		var enemy: Dictionary=s.units[s.units.find_custom(func(u):return u.enemy)]
		for j in goal.count:
			var previous: float=target.get("released_at",-1.0)
			s.command("squad_order_attack_move")
			s.order(enemy.pos)
			for k in 70:
				s.tick(0.05)
				if s.finished: return
				if target.get("released_at",-1.0)>previous: break
			s.tick(0.23)
			if s.finished: return
			s.order(s.center()+enemy.pos.direction_to(s.center())*310)
			s.tick(0.85)
	elif goal.rule=="heal":
		var monk: Dictionary=s.units[s.units.find_custom(func(u):return u.kind=="monk" and not u.enemy)]
		s.select([target.id])
		s.order(monk.pos.move_toward(target.pos,110))
		s.tick(0.22)
		s.command("hkgroup_select1")
		s.command("general_toggle_stand_ground")
	elif goal.rule=="destroy" and goal.has("source") and d.units[goal.source].kind=="handcannoneer":
		s.command("hkgroup_select"+str(d.units[goal.source].group))
		for g in d.goals:
			var victim: Dictionary=s.units[run.scenario.squads[g.subject][0]]
			s.order(victim.pos,victim.id)
			for step in 50:
				s.tick(0.05)
				if s.finished: return
				if victim.hp<=0: break
	elif goal.rule=="dodge":
		s.command("hkgroup_select"+str(d.units[goal.subject].group))
		for step in 100:
			s.tick(0.05)
			if s.finished: return
			if not s.volleys.is_empty():
				var shot: Dictionary=s.volleys[0]
				var side: Vector2=shot.origin.direction_to(shot.aim).orthogonal()
				s.order(s.center()+side*340)
				return
	elif goal.rule=="brace":
		var rider: Dictionary=s.units[s.units.find_custom(func(u):return u.enemy and u.kind in ["knight","horseman"])]
		s.command("hkgroup_select"+str(d.units[goal.subject].group))
		var intercept: Vector2=rider.raid_target.move_toward(rider.pos,255)
		s.order(intercept)
		s.tick(2.1)
		s.command("general_toggle_stand_ground")
	elif goal.rule in ["embark","land"]:
		var ship: int=s.units.find_custom(func(u):return u.kind=="transport_ship")
		s.command("hkgroup_select1")
		s.order(s.units[ship].pos,ship)
		for step in 60:
			s.tick(0.1)
			if s.finished or targets.all(func(id): return s.units[id].mode=="aboard"): break
		if s.finished: return
		var shore: Dictionary=d.goals.back()
		s.command("hkgroup_select2")
		s.command("ability_unload")
		s.order(Vector2(shore.x,shore.y))
	elif goal.rule=="garrison" or d.units.any(func(u):return u.kind=="outpost" and not u.enemy):
		s.command("hkgroup_select1")
		s.command("villager_seek_shelter")
		s.tick(0.3)
		s.command("hkgroup_select2")
		s.order(target.pos,target.id)
		for step in 165:
			s.tick(0.1)
			if target.hp<=0 or s.finished: break
		s.command("return_villagers_to_work")
	elif goal.rule=="escape" or target.kind=="villager":
		var victim: int=s.units.find_custom(func(u):return u.enemy and u.kind=="villager")
		var tc: int=s.units.find_custom(func(u):return u.enemy and u.kind=="town_center")
		s.command("hkgroup_select1")
		s.order(s.units[victim].pos,victim)
		for step in 85:
			s.tick(0.1)
			if s.units[victim].hp<=0 or s.finished: break
		var base: Vector2=s.units[tc].pos
		s.command("hkgroup_select1")
		s.order(base+Vector2(1410*signf(s.units[victim].pos.x-base.x),-540))
	elif target.kind=="mangonel":
		s.command("hkgroup_select1")
		s.order(target.pos,target.id)
		s.tick(0.25)
		s.command("hkgroup_select2")
		s.order(s.center()+Vector2(400*signf(s.center().x-target.pos.x),260))
	else:
		for g in d.goals:
			target=s.units[run.scenario.squads[g.subject][0]]
			s.command("hkgroup_select"+str(d.units[g.source].group))
			s.order(target.pos,target.id)
			s.tick(0.3)
		s.command("hkgroup_select3")
		var group: Vector2=s.center()
		s.order(group+Vector2(signf(group.x-target.pos.x)*520,-150))
