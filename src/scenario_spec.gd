extends RefCounted
## Portable scenarios contain only bounded data. No resource paths or executable expressions.
const LAND_ARMY := ["knight","spearman","archer","horseman","scout","manatarms","crossbowman","handcannoneer"]
const WARSHIPS := ["galley","hulk","carrack","demolition_ship"]
const SHIPS := ["fishing_boat","trade_ship","transport_ship"] + WARSHIPS
const ARMED_SIEGE := ["siege","mangonel","springald","bombard","culverin","ribauldequin"]
const SIEGE := ["ram","siege_tower"] + ARMED_SIEGE
const ARMY := LAND_ARMY + WARSHIPS
const RAIDERS := ARMY + ARMED_SIEGE
const PEOPLE := LAND_ARMY + ["villager","monk","trader"] + SIEGE + SHIPS
const BUILDINGS := ["town_center","stable","barracks","archery_range","blacksmith","house","outpost","mill","lumber_camp","mining_camp","landmark","farm","market","siege_workshop","monastery","keep","university","dock"]
const UNIVERSITY_PRODUCTS := ["tech_upgrade_elite_army_tactics","tech_upgrade_biology","tech_upgrade_siege_works","tech_upgrade_court_architects"]
const PRODUCTS := ["train_villager","train_scout","produce_archer","train_spearman","train_manatarms","produce_knight","produce_horseman","produce_crossbowman","produce_handcannoneer","produce_monk","produce_ram","produce_mangonel","produce_trebuchet",
	"produce_springald","produce_bombard","produce_culverin","produce_ribauldequin","produce_trader",
	"produce_fishing_boat","produce_trade_ship","produce_transport_ship","produce_galley","produce_hulk","produce_carrack","produce_demolition_ship"] + UNIVERSITY_PRODUCTS + [
	"tech_textiles","tech_upgrade_archer","tech_upgrade_spearman","tech_upgrade_knight","tech_upgrade_horseman","tech_upgrade_melee_damage","tech_upgrade_melee_armor","tech_upgrade_ranged_damage","tech_upgrade_ranged_armor"]
const RANGED_FOOT := ["archer","crossbowman","handcannoneer"]
const TACTICS := {"kite":RANGED_FOOT,"flank_spears":["knight","horseman"],"withdraw_wounded":LAND_ARMY,"aim_clusters":["mangonel"]}
const RULES := {
	"surround":"Surround ranged troops","bait":"Draw a charge into spears","reinforce":"Bring reinforcements to a group",
	"kite":"Move between volleys","heal":"Pull back for healing",
	"embark":"Board a transport ship","land":"Unload on a chosen shore",
	"destroy":"Eliminate enemy targets","escape":"Disengage after a raid",
	"dodge":"Dodge a mangonel volley","brace":"Brace against cavalry",
	"staff":"Rally new workers from a Town Center","relocate":"Move a crew to a new camp","block":"Recover from a population block",
	"adapt":"Counter a wave that adapts to production","counter":"Counter an enemy wave","garrison":"Protect exposed workers","priority":"Prioritise an upgrade","landmark":"Build a landmark",
	"scout":"Scout a location","escort":"Escort siege to safety","withdraw":"Pull a wounded unit out of danger","defend":"Stop a raid before it breaks through","route":"Drive off a raid","shelter":"Garrison villagers","add":"Add reinforcements to a group","assign":"Set a control group","recall":"Recall a group and issue an order","attack":"Attack-move with a squad","hold":"Hold ground","camera":"Recall a camera view","home":"Focus the main Town Center","queue":"Queue units or research","produce":"Finish training or research","build":"Place a building"}
const TARGETED := ["surround","bait","reinforce","kite","heal","embark","land","destroy","escape","dodge","brace","staff","relocate","block","counter","adapt","garrison","scout","escort","withdraw","defend","route","shelter","add","assign","recall","attack","hold"]
const GROUPED := ["reinforce","add","assign","recall","camera"]
const AREAS := ["land","staff","relocate","landmark","scout","escort","hold","camera","build"]
const MIX := ["","wings","withdraw","escort","fronts","counters","approach","views","base"]
const MAX_SIZE := 24000

static func unit(kind: String,x: int,y: int, count := 1, group := 0) -> Dictionary:
	return {"kind":kind,"x":x,"y":y,"count":count,"group":group,"hp":100,"enemy":false,
		"tx":x,"ty":y,"speed":0,"at":0,"extra":0,"late":0,"flank":false,"altx":900,"alty":2100,"spread":0}

static func goal(rule: String,title: String,subject := 0,limit := 12) -> Dictionary:
	return {"rule":rule,"title":title,"hint":"","subject":subject,"limit":limit,"at":0,"after":-1,
		"slot":1,"idle":0,"key":"train_villager","count":1,"x":900,"y":2100,"radius":150,"hold":2}

static func create(title: String,description: String,units: Array,goals: Array) -> Dictionary:
	return {"version":1,"title":title,"description":description,"repeats":5,"vary":true,
		"x":900,"y":2100,"units":units,"goals":goals}

## Each file is the unmodified output of Export file in the scenario editor.
static func catalog(ids: Array) -> Dictionary:
	var designs := {}
	for id in ids:
		var file := "res://scenarios/%d.json"%id
		var raw := FileAccess.get_file_as_string(file)
		var d = JSON.parse_string(raw)
		var problem := validate(d)
		if problem or raw.to_utf8_buffer().size()>MAX_SIZE:
			push_error("Invalid scenario %d · %s"%[id,problem])
			continue
		designs[id]=d
	return designs

static func examples() -> Array:
	return catalog([17,18,19,20,21,22,23]).values()

static func _ints(obj: Dictionary, ranges: Dictionary) -> bool:
	for field in ranges:
		var v = obj.get(field)
		if not (v is int or v is float) or not is_finite(v) or v!=floor(v) or v<ranges[field][0] or v>ranges[field][1]: return false
		obj[field] = int(v)
	return true

static func _text(value,limit: int) -> bool:
	return value is String and value.length()<=limit and value.strip_escapes()==value

static var _actions := {}

static func _guide_error(d: Dictionary,g: Dictionary) -> String:
	if not g.has("guide"): return ""
	if not g.guide is Array or g.guide.size()>8: return "Use up to eight guidance steps per objective."
	if _actions.is_empty(): _actions=preload("res://src/bindings.gd").new().labels
	var pattern := RegEx.create_from_string(r"\[([a-z0-9_]+)\]")
	for i in g.guide.size():
		var step = g.guide[i]
		if not step is Dictionary or not _text(step.get("text"),140) or step.text.strip_edges().is_empty():
			return "Enter a short instruction for step %d."%(i+1)
		for token in pattern.search_all(step.text):
			if not _actions.has(token.get_string(1)): return "Check the hotkey in step %d."%(i+1)
		match step.get("until"):
			"select","order":
				if not _ints(step,{"subject":[0,d.units.size()-1]}) or d.units[step.subject].enemy:
					return "Choose a friendly placement for step %d."%(i+1)
			"command":
				if not step.get("command") is String or not _actions.has(step.command): return "Choose a command for step %d."%(i+1)
			"complete":
				if i!=g.guide.size()-1: return "Only the last step can wait for completion."
			_: return "Choose when to advance step %d."%(i+1)
	return ""

static func validate(d) -> String:
	if not d is Dictionary or d.get("version")!=1 or not d.get("units") is Array or not d.get("goals") is Array:
		return "Choose a version 1 scenario file."
	d.version=1
	if d.get("terrain","land") not in ["land","water","mixed"]: return "Choose a map type."
	if not d.get("windup",false) is bool or (d.get("windup",false) and not d.get("lethal",false)): return "Use live combat to enable aiming."
	if not d.get("lethal",false) is bool: return "Check the combat setting."
	if not d.get("match_training",false) is bool: return "Check unit training time."
	if d.get("mix","") not in MIX or not d.get("decision",false) is bool: return "Choose a supported variation."
	if not _text(d.get("title"),48) or d.title.strip_edges()=="" or not _text(d.get("description"),180):
		return "Enter a title of up to 48 characters and a description of up to 180."
	if not d.get("vary") is bool or not _ints(d,{"x":[0,4200],"y":[0,4200],"repeats":[1,20]}): return "Check the camera position and repeats."
	if not d.get("bookmarks",[]) is Array or d.get("bookmarks",[]).size()>8: return "Use up to eight saved camera views."
	var bookmarks := {}
	for b in d.get("bookmarks",[]):
		if not b is Dictionary or not _ints(b,{"slot":[1,8],"x":[0,4200],"y":[0,4200]}): return "Check the saved view and camera slot."
		if bookmarks.has(b.slot): return "Choose a different slot for each saved camera view."
		bookmarks[b.slot]=Vector2i(b.x,b.y)
	if d.units.size()<1 or d.units.size()>32 or d.goals.size()<1 or d.goals.size()>6: return "Use 1–32 placements and 1–6 objectives."
	var total := 0
	for u in d.units:
		if not u is Dictionary or not u.get("kind") in PEOPLE+BUILDINGS or not u.get("enemy") is bool: return "Choose a supported unit or building."
		if not u.has("altx"): u.altx=900
		if not u.has("alty"): u.alty=2100
		if not _ints(u,{"x":[0,4200],"y":[0,4200],"tx":[0,4200],"ty":[0,4200],"at":[0,120],"spread":[0,600],"count":[1,16],"hp":[15,100],"group":[0,9],"speed":[0,300]}): return "Check unit positions, health, timing and count."
		if not u.get("flank",false) is bool or not _ints(u,{"altx":[0,4200],"alty":[0,4200]}): return "Check the second destination."
		if not u.has("flank"): u.flank=false
		if not u.has("extra"): u.extra=0
		if not u.has("late"): u.late=0
		if not _ints(u,{"extra":[0,16-u.count if u.enemy else 0],"late":[0,20 if u.enemy else 0]}): return "A raid can have up to 16 units and 20 seconds of extra delay."
		if u.speed!=0 and u.speed<30: return "Use unit speed or set at least 30."
		if not u.get("working",false) is bool: return "Check worker activity."
		if u.has("post") and not _ints(u,{"post":[0,600]}): return "Check guard distance."
		if u.has("lead") and not _ints(u,{"lead":[0,60]}): return "Check raid warning time."
		var role = u.get("role","raid")
		for tactic in TACTICS:
			if not u.has(tactic): continue
			if not u[tactic] is bool or not u.enemy or not d.get("lethal",false) or role not in ["raid","guard"] or u.kind not in TACTICS[tactic]:
				return "Choose a compatible live enemy for this tactic."
		if u.has("hunt") and (not u.enemy or role!="raid" or not d.get("lethal",false) or u.hunt not in ["workers","siege","ranged"]):
			return "Use a live enemy raid to choose an attack priority."
		if role not in ["raid","guard","worker","structure"] or (role!="raid" and (not u.enemy or not d.get("lethal",false))):
			return "Choose live combat for enemy guards, workers and buildings."
		if u.enemy:
			if u.hp<=65 and not d.get("lethal",false): return "Raiders need more than 65% health."
			if role in ["raid","guard"] and u.kind not in RAIDERS: return "Only military units can raid or stand guard."
			if role=="worker" and u.kind!="villager": return "Choose a villager for this worker."
			if role=="structure" and u.kind not in BUILDINGS: return "Choose an enemy building."
			if role!="raid" and (u.flank or u.extra or u.late): return "Only raids can change destination, size and timing."
		if u.has("occupants") and (role!="structure" or u.kind!="outpost" or not _ints(u,{"occupants":[0,5]})): return "An enemy outpost holds up to five defenders."
		if u.kind in BUILDINGS and u.count!=1: return "Place each building separately."
		total+=u.count+u.extra
	if total>120: return "Use at most 120 starting and scheduled units."
	var slots := {}
	for i in d.goals.size():
		var g = d.goals[i]
		if not g is Dictionary or not g.get("rule") in RULES or not _text(g.get("title"),48) or g.title.strip_edges()=="" or not _text(g.get("hint"),140): return "Give each objective a short title."
		if not _ints(g,{"x":[0,4200],"y":[0,4200],"at":[0,120],"limit":[1,180],"after":[-1,i-1],"subject":[0,d.units.size()-1],"slot":[1,9],"count":[1,20],"radius":[50,600],"hold":[1,15]}): return "Check timing, target and trigger for objective %d."%(i+1)
		if not g.get("precise",false) is bool or g.has("_choice") or g.has("_dispatch") or not g.get("directed",false) is bool:
			return "Invalid objective settings."
		if g.has("recover") and not _ints(g,{"recover":[0,16]}): return "Choose up to 16 workers to recover."
		if g.has("protect") and g.rule!="destroy": return "Only elimination objectives can protect a placement."
		if g.has("source") and g.rule not in ["destroy","reinforce"]: return "Choose an elimination or reinforcement objective for the attacker."
		if g.hint.count("[")!=g.hint.count("]"): return "Finish the hotkey in the hint for objective %d."%(i+1)
		var guide_error := _guide_error(d,g)
		if guide_error: return "Objective %d · "%(i+1)+guide_error
		var target: Dictionary = d.units[g.subject]
		if not _ints(g,{"idle":[0,60]}): return "Check idle time."
		if g.rule in TARGETED:
			if target.enemy!=(g.rule in ["defend","route","counter","adapt","garrison","destroy","surround"]): return "Check which side objective %d targets."%(i+1)
			if g.after==-1 and target.at>=g.at+g.limit: return "The squad arrives after its deadline."
			if target.enemy and g.rule not in ["destroy","surround"] and target.get("role","raid")!="raid": return "Choose an attacking wave for objective %d."%(i+1)
			if g.rule=="surround":
				var problem := preload("res://src/encirclement.gd").validate(d,g)
				if problem: return problem
			if g.rule=="bait":
				var problem := preload("res://src/charge_bait.gd").validate(d,g,target)
				if problem: return problem
			if g.rule=="reinforce":
				if not d.get("lethal",false) or target.kind not in LAND_ARMY: return "Use live combat and choose land troops as reinforcements."
				if target.group==g.slot: return "Choose a group that the reinforcements have not joined yet."
				var front:=false
				for row in d.units:
					if row.enemy or row.group!=g.slot: continue
					if row.at>0 or row.kind not in LAND_ARMY: return "Choose a group of land troops present at the start."
					if Vector2(row.x,row.y).distance_to(Vector2(target.x,target.y))<400: return "Place the reinforcements at least 400 units from the group."
					front=true
				if not front: return "Assign the front line to the requested group."
			if g.rule=="kite":
				if not d.get("windup",false): return "Enable aiming in live combat to practice moving between shots."
				if target.kind not in RANGED_FOOT or g.count<2 or g.count>8: return "Choose ranged infantry and 2–8 volleys."
				if not d.units.any(func(row): return row.enemy and row.kind in ["spearman","manatarms","knight","horseman","scout"] and (g.after>=0 or row.at+row.get("lead",0)<g.at+g.limit)):
					return "Place a melee opponent before the deadline."
			if g.rule=="heal":
				if not d.get("lethal",false) or target.kind not in LAND_ARMY or target.count!=1 or target.hp>=50: return "Use live combat and choose one wounded soldier below half health."
				if not d.units.any(func(row): return not row.enemy and row.kind=="monk" and (g.after>=0 or row.at<g.at+g.limit)): return "Place a friendly monk before the deadline."
			if g.rule in ["brace","dodge"]:
				if not d.get("lethal",false): return "Enable live combat for dodging and bracing."
				var enemies:=["knight","horseman"] if g.rule=="brace" else ["mangonel"]
				if g.rule=="brace" and target.kind!="spearman": return "Choose your spearmen to stop the charge."
				if target.kind in BUILDINGS: return "Choose a mobile group to dodge."
				if not d.units.any(func(row): return row.enemy and row.kind in enemies and (g.after>=0 or row.at+row.get("lead",0)<g.at+g.limit)):
					return "Add enemy cavalry before the deadline." if g.rule=="brace" else "Add an enemy mangonel before the deadline."
			if g.rule in ["destroy","escape"]:
				if not d.get("lethal",false): return "Use live combat for elimination and disengagement."
				if g.count>target.count: return "The objective requires more units than this placement contains."
				if g.rule=="escape" and target.kind not in RAIDERS: return "Choose a military group to withdraw."
			if g.has("protect"):
				if g.rule!="destroy" or not _ints(g,{"protect":[0,d.units.size()-1]}) or d.units[g.protect].enemy: return "Choose a friendly group to protect."
				if d.units[g.protect].at>0: return "Protect a group present at the start."
			if g.has("source") and g.rule=="reinforce":
				if not _ints(g,{"source":[0,d.units.size()-1]}): return "Choose a group to cover the reinforcements."
				var escort: Dictionary=d.units[g.source]
				if g.source==g.subject or escort.enemy or escort.group==g.slot or escort.kind not in ["manatarms","knight","spearman","scout","horseman"] or (g.after<0 and escort.at>=g.at+g.limit):
					return "Choose a separate melee escort available before the deadline."
				if not d.units.any(func(row):return row.enemy and row.kind in LAND_ARMY and (g.after>=0 or row.at+row.get("lead",0)<g.at+g.limit)): return "Place enemy troops for the escort to fight."
			elif g.has("source"):
				if g.rule!="destroy" or not g.get("precise",false) or not _ints(g,{"source":[0,d.units.size()-1]}): return "Choose a group for the direct attack."
				var attacker: Dictionary=d.units[g.source]
				if attacker.enemy or attacker.kind not in RAIDERS+["villager","town_center","outpost","keep","ram"]: return "Choose a friendly attacker."
				if attacker.kind=="ram" and target.kind not in BUILDINGS: return "Rams attack buildings."
				if attacker.kind in ["town_center","outpost","keep"] and target.kind in BUILDINGS: return "Choose a mobile target for defensive fire."
			if g.rule in ["embark","land"]:
				if d.get("terrain","land")!="mixed" or target.kind in SHIPS+BUILDINGS or not d.units.any(func(u):return u.kind=="transport_ship" and not u.enemy):
					return "Place troops and a transport ship on a mixed map."
			if g.rule in ["hold","recall"] and target.kind in BUILDINGS: return "Choose a mobile unit."
			if g.rule=="staff" and target.kind!="town_center": return "Choose the Town Center to rally."
			if g.rule in ["counter","adapt"] and target.kind not in LAND_ARMY: return "Choose a land army for this counter."
			if g.rule=="escort" and target.kind not in SIEGE: return "Choose siege to escort."
			if g.rule=="scout" and target.kind!="scout": return "Choose a scout."
			if g.rule=="block" and target.kind not in ["barracks","stable","archery_range"]: return "Choose a military building."
			if g.rule in ["shelter","relocate"] and target.kind!="villager": return "Choose villagers to shelter."
			if g.rule=="withdraw" and (target.count!=1 or target.hp>=50 or target.kind not in ARMY): return "Choose one military unit with less than 50% health."
			if g.rule=="attack" and target.kind not in RAIDERS: return "Choose military units to attack."
			if g.rule=="recall" and target.group!=g.slot and not d.goals.slice(0,i).any(func(p): return p.rule in ["add","assign"] and p.slot==g.slot and p.subject==g.subject): return "Assign the selected squad to the group first."
			if g.rule=="add" and (target.group==g.slot or not d.units.any(func(u): return not u.enemy and u.group==g.slot) and not d.goals.slice(0,i).any(func(p): return p.rule=="assign" and p.slot==g.slot)): return "Add a new squad to an existing control group."
		if g.rule=="produce" and g.get("precise",false) and d.goals.size()==1 and g.get("key") in ["train_villager","train_spearman"]:
			var producer: String="town_center" if g.key=="train_villager" else "barracks"
			if not d.units.any(func(u): return u.kind==producer and u.at==0) or not d.units.any(func(u):return u.kind=="villager" and u.at==0):
				return "Start with a villager and the blocked production building."
		if g.rule=="queue" and g.get("precise",false) and g.get("key")=="train_villager" and (target.kind!="town_center" or target.at>0):
			return "Select a starting Town Center for the idle queue."
		if g.rule=="relocate" and target.at>0: return "Choose a crew present at the start."
		if g.rule=="priority" and g.get("key") not in PRODUCTS.slice(-4): return "Choose a Blacksmith technology."
		if g.rule=="block":
			if target.at>0 or not d.units.any(func(u): return u.kind=="town_center" and u.at==0) or d.goals.slice(0,i).any(func(p): return p.rule=="block"):
				return "Use one population block with a starting Town Center and military building."
			var valid := {"barracks":["train_manatarms","train_spearman"],"archery_range":["produce_archer"],"stable":["produce_knight","produce_horseman"]}
			if g.get("key") not in valid[target.kind]: return "Choose a unit trained by the blocked building."
		if g.rule=="camera":
			if g.slot>8: return "Choose camera slot 1–8."
			if slots.has(g.slot): return "Use a different camera slot for each view."
			if bookmarks.has(g.slot) and bookmarks[g.slot]!=Vector2i(g.x,g.y): return "Match objective %d to saved view %d."%[i+1,g.slot]
			slots[g.slot]=true
		if g.rule in ["queue","produce","block","priority"] and g.get("key") not in PRODUCTS: return "Choose a unit or upgrade."
		if g.rule in ["queue","produce"] and g.key in UNIVERSITY_PRODUCTS:
			if g.count!=1: return "Each University upgrade can be researched once."
			if not d.units.any(func(u):return not u.enemy and u.kind in ["university","villager"]):
				return "Place a University or a villager to build one."
		if g.rule=="home" and not d.units.any(func(u): return not u.enemy and u.kind=="town_center"): return "Place a Town Center to focus."
		if g.rule in ["build","landmark","relocate"] and not d.units.any(func(u): return not u.enemy and u.kind=="villager"): return "Place a villager to build."
		if g.rule in ["hold","scout","relocate"] and g.hold>g.limit: return "The hold must fit inside the objective time."
		if g.rule=="relocate" and g.get("key") not in ["mill","mining_camp","lumber_camp"]: return "Choose a resource camp."
		if g.rule in ["build","relocate"] and g.get("key") not in BUILDINGS: return "Choose a building."
	return preload("res://src/terrain.gd").validate(d,SHIPS,BUILDINGS)
