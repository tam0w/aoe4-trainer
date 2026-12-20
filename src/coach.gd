extends RefCounted
## Coaching only reads the running simulation. Progress through an author's
## prompts is independent of the objective's scoring and lives for one attempt.
const Economy = preload("res://src/economy_rules.gd")
var progress := {}
var acted := {}
var tokens := RegEx.create_from_string("\\[([a-z0-9_]+)\\]")
const SELECTORS := ["pick_all_cavalry","pick_all_infantry","pick_all_archers","pick_all_siege",
	"pick_all_idle_villagers","pick_all_villagers","pick_all_monks",
	"pick_all_cavalry_on_screen","pick_all_infantry_on_screen","pick_all_archers_on_screen",
	"pick_all_workers_on_screen","pick_all_military_on_screen","pick_all_idle_military",
	"pick_all_naval_military","pick_all_traders","pick_all_trade_ships"]

func reset() -> void:
	progress.clear()
	acted.clear()

func observe(s, command := "", ordered := false) -> void:
	var m = s.match_run
	if not m or not "design" in m.scenario: return
	var rules = m.scenario
	var active: Array = s.active()
	for i in m.current():
		var g: Dictionary = rules.design.goals[i]
		var rows: Array = g.get("guide",[])
		var index: int = progress.get(i,0)
		if index>=rows.size(): continue
		if index>0 and (ordered or command in ["general_toggle_stand_ground","squad_order_stop"]):
			var prev: Dictionary=rows[index-1]
			if prev.until=="select" and s._same(active,rules.squads.get(prev.subject,[])): acted[i]=index
		# Clearing guards is optional if the player can already pick the
		# intended workers. Never force an unrelated player order to score.
		if g.rule=="shelter" and not active.is_empty() and s._same(active,rules.squads.get(g.subject,[])):
			for j in range(index,rows.size()):
				if rows[j].until=="select" and rows[j].subject==g.subject:
					index=j
					break
		var row: Dictionary=rows[index]
		var squad: Array=rules.squads.get(row.get("subject",-1),[])
		var advance := false
		match row.until:
			"select": advance = not squad.is_empty() and s._same(active,squad)
			"order": advance = ordered and not squad.is_empty() and squad.all(func(id): return id in active)
			"command": advance = command==row.command
		if advance: progress[i]=index+1

func text(s, binds) -> String:
	if s.finished: return ""
	if not s.match_run: return _legacy(s,binds)
	var m = s.match_run
	if m.focus<0 or not "design" in m.scenario: return s.hint
	var rules = m.scenario
	var g: Dictionary = rules.design.goals[m.focus]
	var squad: Array = rules.squads.get(g.subject,[])
	var st: Dictionary=rules.states[m.focus]
	var rows: Array = g.get("guide",[])
	var index: int = progress.get(m.focus,0)
	if g.rule=="shelter" and not squad.is_empty():
		if s.pending=="general_garrison": return "Click the building you want to shelter in."
		if squad.all(func(id):return s.units[id].has("shelter_id")):
			if st.get("disrupted",false): return "Other workers left their jobs. Return them to work [return_villagers_to_work]."
			return "Wait for the villagers to get inside."
	if g.rule in ["embark","land"] and s.pending=="general_garrison": return "Click the transport ship to board."
	if g.rule=="land" and squad.any(func(id):
		var uid: int=s.units[id].get("carrier",-1)
		return uid>=0 and s.units[uid].mode=="unloading"):
		return "The transport is approaching the shore."
	if g.rule=="embark" and not squad.is_empty() and squad.all(func(id):return s.units[id].mode in ["boarding","aboard"]):
		return "Wait for everyone to board."
	if g.rule=="land" and s.pending=="ability_unload": return "Click the marked shore on land."
	if g.rule=="land" and st.feedback and not squad.any(func(id): return s.units[id].mode=="aboard"): return st.feedback
	if index<rows.size():
		var row: Dictionary=rows[index]
		# A mistaken click between selecting and ordering should put the
		# selection instruction back on screen.
		if index>0 and row.until in ["command","order","complete"]:
			var previous: Dictionary=rows[index-1]
			if previous.until=="command" and row.until=="order":
				if index>=2 and rows[index-2].until=="select" and not s._same(s.active(),rules.squads.get(rows[index-2].subject,[])):
					return rows[index-2].text
				if previous.command in ["squad_order_attack_move","squad_order_patrol","general_garrison"] and s.pending!=previous.command:
					return previous.text
				if previous.command.begins_with("select_inline_menu_"):
					if s.pending.begins_with("build_"): return "Left-click the marked plot."
					if s.context()!="build_menu_age_"+previous.command.right(1): return previous.text
			if previous.until=="select" and acted.get(m.focus,-1)!=index and not s._same(s.active(),rules.squads.get(previous.subject,[])):
				var earlier: Array=rules.squads.get(previous.subject,[])
				var acting := earlier.any(func(id):return s.units[id].mode in ["boarding","aboard","seeking","sheltered","focus","unloading"])
				if not acting: return previous.text
		if row.until=="command" and not row.text.contains("["+row.command+"]"):
			return row.text+" ["+row.command+"]"
		return row.text
	if s.pending=="squad_order_attack_move": return "Left-click past the enemy line to attack along the way."
	if s.pending=="general_garrison": return "Click a Town Center, outpost or keep to send villagers inside."
	var exact: bool = not squad.is_empty() and s._same(s.active(),squad)
	match g.rule:
		"bait":
			if st.feedback: return st.feedback
		"reinforce":
			if exact and not st.get("added",false): return "Add the reinforcements to group %d [hkgroup_add%d]."%[g.slot,g.slot]
			if exact and not st.has("sent"): return "Right-click near the front line to join it."
			if not st.has("sent") and not squad.is_empty():
				var slot: int=rules.design.units[g.subject].group
				if slot and s._same(s.groups.get(slot,[]),squad): return "Select the reinforcements [hkgroup_select%d]."%slot
			if st.has("sent") and st.get("added",false): return "Keep the reinforcements safe until they reach the group."
		"heal":
			if not exact and st.time<0: return "Select only the wounded soldier."
			if st.time<0: return "Right-click near the monk. Leave the others on guard."
			for slot in s.groups:
				var guards: Array=s.groups[slot]
				if guards.is_empty() or not guards.all(func(id): return rules.sentries.values().any(func(post):return post.has(id))): continue
				if guards.any(func(id): return s.units[id].hp>0 and s.units[id].mode=="idle"):
					if not s._same(s.active(),guards): return "Select the guards [hkgroup_select%d]."%slot
					return "Hold position [general_toggle_stand_ground] to keep the guards from chasing."
			return st.feedback
		"kite":
			if not exact and not squad.is_empty():
				var key:=_exact_shortcut(s,squad,binds)
				if key: return "Select the group [%s]."%key
			if not squad.is_empty():
				var u: Dictionary=s.units[squad[0]]
				if u.mode=="move" and u.has("release_origin") and u.pos.distance_to(u.release_origin)<80: return "Keep moving away from the enemy."
				if u.mode in ["attack","focus"]:
					if u.get("released_at",-1.0)>=u.get("order_time",0.0): return "Right-click behind your troops to pull back."
					return "Wait for the arrows to leave."
			return "Attack move [squad_order_attack_move] toward the enemy."
		"dodge","brace":
			if not exact and not squad.is_empty():
				var key:=_exact_shortcut(s,squad,binds)
				if key: return "Select the group [%s]."%key
			if g.rule=="brace": return "Move into the charge path. Stop [squad_order_stop] before contact."
			if s.volleys.any(func(v):return v.threatened.any(func(id):return id in squad)): return "Right-click to move sideways now."
			return "Watch the mangonel. Move sideways when it fires."
		"embark","land":
			if g.rule=="land" and squad.any(func(id): return s.units[id].mode=="aboard"):
				if s.active().any(func(id): return s.units[id].kind=="transport_ship"):
					return "Unload [ability_unload] and click the marked shore."
				return "Select the transport ship."
			if exact: return "Right-click the transport to board."
			if not squad.is_empty():
				var key := _exact_shortcut(s,squad,binds)
				if key: return "Select the landing force [%s]."%key
			return "Select the troops and right-click a transport."
		"destroy":
			if s.hint: return s.hint
			return "Select your troops and right-click the target."
		"escape":
			if squad.any(func(id):return s.units[id].has("last_strike")): return s.hint if s.hint else "Pull back beyond enemy range."
			return "Strike an enemy before withdrawing."
		"queue","produce","priority":
			if s.blocked(): return _build(s,"build_house",binds,false)
			if st.has("reserves") and not exact:
				return "Cycle Town Centers [pick_next_town] until the idle one is selected."
			if g.rule=="produce" and st.amount>=g.count: return s.hint
			return _produce(s,g.key,g.count,binds,st)
		"staff":
			if squad.is_empty(): return s.hint
			if not exact: return "Cycle Town Centers [pick_next_town] to select the one for this camp."
			if s.units[squad[0]].rally.distance_to(s.mark)>g.radius:
				return "Right-click the marked camp to set the rally point."
			var pending: int=s.units[squad[0]].queue.count("train_villager")
			if pending+roundi(m.tasks[m.focus].progress*g.count)>=g.count: return "Watch the queue. New villagers must reach the camp."
			return "Train villagers [train_villager] from this Town Center."
		"block":
			if s.blocked() or s.pending=="build_house": return _build(s,"build_house",binds,false)
			return s.hint
		"relocate":
			if exact:
				if st.held>0: return "Keep this crew at work."
				return _build(s,"build_"+g.key,binds)
			if not squad.is_empty():
				var key := _exact_shortcut(s,squad,binds)
				if key: return "Select this crew [%s]."%key
		"build","landmark":
			if st.has("site"): return "Give the builder time to reach the site."
			return _build(s,"landmark_1" if g.rule=="landmark" else "build_"+g.key,binds)
		"assign","add":
			if exact:
				if g.rule=="add": return "Add this squad to group %d [hkgroup_add%d]."%[g.slot,g.slot]
				return "Set group %d [hkgroup_set%d]."%[g.slot,g.slot]
			if not squad.is_empty():
				var key := _exact_shortcut(s,squad,binds)
				if key: return "Select the squad [%s]."%key
		"recall":
			if st.recall: return "Right-click toward the marked front." if g.get("directed",false) else "Right-click to move the group."
		"attack":
			if exact: return "Press [squad_order_attack_move], then click beyond the enemy."
		"shelter":
			if exact: return "Seek shelter [villager_seek_shelter] or use [general_garrison] and click a building."
			if squad.size()>0:
				var key := _exact_shortcut(s,squad,binds)
				if key: return "Select the villagers [%s]."%key
				return "Drag a box around the exposed villagers. Leave the other workers in place."
		"hold","scout":
			if exact:
				if st.time>=0: return "Keep the crossing in view." if g.rule=="scout" else "Hold the area until the bar fills."
				return "Right-click the ring on the map."
			if not squad.is_empty() and s.units[squad[0]].kind in ["scout","monk"]:
				return "Cycle to the scout [pick_next_scout]." if s.units[squad[0]].kind=="scout" else "Cycle to the local monk [pick_next_monk]."
		"withdraw":
			if g.get("_choice","")=="attack": return "Select cavalry [pick_all_cavalry], then attack move [squad_order_attack_move] into the archers."
			if g.get("_choice","")=="retreat": return "Select cavalry [pick_all_cavalry]. Right-click away from the spearmen."
			if g.get("_choice","")=="pair": return "Shift-click to select both wounded riders. Right-click away from the fight."
			if exact: return "Right-click well away from the attackers."
		"escort":
			if squad.is_empty(): return s.hint
			if exact: return "Right-click the crossing. Move the escort with your siege."
			if s.hint and "[" in s.hint: return s.hint
			if _exact_shortcut(s,squad,binds)=="pick_all_siege":
				return "Select siege [pick_all_siege]. Keep a nearby escort and intercept incoming units."
		"counter","adapt":
			if squad.is_empty(): return s.hint
			for kind in Economy.RESPONSES.get(s.units[squad[0]].kind,[]):
				var key: String=("train_" if kind=="spearman" else "produce_")+kind
				var producer: String=s.TRAIN.get(key,"")
				if not producer or not s.units.any(func(u):return u.kind==producer and not u.enemy): continue
				if s.context()!=producer: return _produce(s,key,1,binds)
				if s.active().any(func(id):return s.units[id].rally.distance_to(s.mark)>200):
					return "Right-click the threatened area to rally your %s."%Economy.NAMES[kind]
				return "Train %s [%s]. The counter must join the fight."%[Economy.NAMES[kind],key]
		"defend","route","garrison":
			if s.hint and "[" in s.hint: return s.hint
			if s.mark.is_finite() and not s._is_visible(s.mark) and s.alert==s.mark: return "Jump to the attack [focus_event_cue]."
			if s.context()=="army": return "Use attack move [squad_order_attack_move] across the raiders’ path."
			if not s.hint: return "Select nearby defenders. Use attack move [squad_order_attack_move] to intercept."
		"camera":
			return "Recall view %d [apply_camera_location_%d]."%[g.slot,g.slot]
		"home": return "Return to the main Town Center [select_focus_capital]."
	return s.hint

func _legacy(s,binds) -> String:
	var g: Dictionary = s._current_goal()
	if g.type=="place": return _build(s,g.key,binds)
	if g.type=="produce": return _produce(s,g.key,g.count,binds)
	if g.type=="camera" and g.key.begins_with("save_camera_location_"):
		if s.camera.distance_to(s.mark)>230: return "Jump to the marked site [focus_event_cue]."
		return "Save this view [%s]."%g.key
	if g.ids.is_empty(): return s.hint
	var ids: Array = g.get("change",g.ids)
	if not s._same(s.active(),ids):
		for i in s.groups:
			if s._same(s.groups[i],ids):
				if s.mark.is_finite() and not s._is_visible(s.mark):
					return "Center on group %d [hkgroup_focus%d]."%[i,i]
				return "Recall group %d [hkgroup_select%d]."%[i,i]
		var key := _exact_shortcut(s,ids,binds)
		if key: return "Select the squad [%s]."%key
		if ids.size()==1 and s.units[ids[0]].kind=="monk": return "Cycle monks [pick_next_monk] to select the one near this site."
		return s.hint
	match g.type:
		"group": return "Set group %s [hkgroup_set%s]."%[g.key,g.key]
		"add": return "Add these units to group %s [hkgroup_add%s]."%[g.key,g.key]
		"remove": return "Remove these units from group %s [hkgroup_remove%s]."%[g.key,g.key]
		"transfer": return "Move these units into group %s [hkgroup_add_exclusively%s]."%[g.key,g.key]
		"formation": return "Switch formation [toggle_formation_%s]."%g.key
		"move","reach":
			if s.pending=="squad_order_attack_move": return "Left-click the ring."
			if g.key=="attack": return "Press attack move [squad_order_attack_move]."
			if g.get("sent",false): return "Wait for the squad to reach the ring."
			return "Right-click the ring to move."
	return s.hint

# Never recommend a broad selection shortcut that would pull other crews
# into the same order, even when the unit types appear to be identical.
func _exact_shortcut(s, ids: Array, binds) -> String:
	for action in SELECTORS:
		if binds.entries.get(action,[]).is_empty(): continue
		var matched := 0
		for u in s.units:
			if not s._match_unit(action,u,[]): continue
			if u.id not in ids:
				matched = -1
				break
			matched+=1
		if matched==ids.size(): return action
	return ""

func _build(s,key: String,binds,marked := true) -> String:
	var target: String=binds._context.get(key,"")
	if not target: return s.hint
	if s.pending==key or (target=="age_up" and s.pending.begins_with("landmark_") and s.match_run):
		return "Left-click the marked plot." if marked else "Left-click open ground for the house."
	if s.context()==target: return "Choose %s [%s]."%[binds.label(key),key]
	if s.context()=="villager":
		if s.match_run:
			var g: Dictionary=s.match_run.scenario.design.goals[s.match_run.focus]
			if g.rule in ["build","landmark"] and g.get("precise",false) and s.active().size()>g.count:
				return "Select just one builder." if g.count==1 else "Use at most %d builders."%g.count
		if target=="age_up": return "Open landmarks [ability_age_up]."
		var menu: String = "select_inline_menu_"+target.right(1)
		return "Open %s [%s]."%[binds.label(menu),menu]
	if s.context().begins_with("build_menu_") or s.context()=="age_up" or s.pending: return "Cancel [escape] to choose a different building."
	if s.units.any(func(u): return u.kind=="villager" and not u.enemy and u.mode=="idle"):
		return "Select an idle builder [pick_next_idle_worker]."
	return "Select one working villager to build."

func _produce(s,key: String,count: int,binds,st := {}) -> String:
	var kind: String = s.TRAIN.get(key,"")
	if not kind: return s.hint
	var waiting := 0
	var producers := 0
	for u in s.units:
		if u.kind!=kind or u.enemy: continue
		producers+=1
		waiting+=u.queue.count(key)
	if not producers: return s.hint
	var needed: int = count-st.get("amount",0)
	if not st.is_empty() and s.match_run.scenario.design.goals[s.match_run.focus].rule in ["produce","priority"]:
		if key.begins_with("tech_") and waiting: return "Wait for research to finish."
		needed-=waiting
		if needed<=0: return "The queue covers this objective. Check the other fronts." if s.match_run.current().size()>1 else "Wait for training to finish."
		if key=="train_villager" and s.villager_budget()==0: return "Queue another villager when food arrives in %d s."%s.villager_refill()
	if s.context()!=kind:
		var select: String = s.BUILDING_KEYS.get(kind,"")
		if not select: return s.hint
		return "Select the %s [%s]."%[kind.replace("_"," "),select]
	if not key.begins_with("tech_") and needed>=5 and (key!="train_villager" or s.villager_budget()<0 or s.villager_budget()>=5):
		return "Hold Shift and use [%s] to queue five."%key
	return "Choose %s [%s]."%[binds.label(key),key]

func resolve(source: String, binds) -> String:
	var line := source
	for m in tokens.search_all(source):
		var cmd: String=m.get_string(1)
		if cmd not in binds.entries: continue
		var key: String=binds.display(cmd)
		if key in ["—",""]: key=binds.label(cmd)+" · unbound"
		line=line.replace(m.get_string(),"["+key+"]")
	return line
