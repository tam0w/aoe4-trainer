extends RefCounted

static func vary(d: Dictionary,rng: RandomNumberGenerator,flip: bool) -> void:
	if d.goals.size()!=1 or not d.goals[0].get("precise",false): return
	var goal: Dictionary=d.goals[0]
	match goal.rule:
		"queue":
			if goal.key!="train_villager" or not flip: return
			for j in d.units.size():
				var u: Dictionary=d.units[j]
				if u.kind=="town_center" and j!=goal.subject and u.at==0:
					goal.subject=j
					break
		"build":
			if goal.key!="house": return
			# Translate the plot and its neighboring buildings as a group.
			var offset:=rng.randi_range(80,135)*(1 if flip else -1)
			for u in d.units:
				if u.kind in ["house","barracks"] and absi(u.x-goal.x)<230: u.y+=offset
			goal.y+=offset
		"shelter":
			if flip and d.get("mix","")=="approach":
				for u in d.units:
					u.y=2*d.y-u.y
					if u.enemy: u.ty=2*d.y-u.ty
		"adapt","counter":
			if d.get("mix","")!="counters": return
			# With only one wave, the player has no earlier investments for
			# the enemy to read. Vary the opponent across supported counters.
			var choices: Array=[]
			for row in d.units:
				if row.enemy or row.at>0: continue
				match row.kind:
					"stable": choices.append_array(["archer","crossbowman"])
					"barracks": choices.append_array(["knight","horseman"])
					"archery_range": choices.append_array(["spearman","manatarms"])
			if not choices.is_empty(): d.units[goal.subject].kind=choices[rng.randi_range(0,choices.size()-1)]
		"priority":
			if not flip: return
			if goal.key=="tech_upgrade_ranged_armor":
				for u in d.units:
					if not u.enemy or u.kind!="archer": continue
					u.kind="horseman"
					goal.key="tech_upgrade_melee_armor"
					goal.title="Armor against horsemen"
					goal.hint="Research melee armor first. [tech_upgrade_melee_armor]"
					break
			elif goal.key=="tech_upgrade_melee_damage":
				goal.key="tech_upgrade_ranged_damage"
				goal.title="Weapons for archers"
				goal.hint="Research ranged damage first. [tech_upgrade_ranged_damage]"
