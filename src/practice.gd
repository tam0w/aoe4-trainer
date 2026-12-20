extends RefCounted
## Both guided drills and live scenarios use the same input and movement model.
## Match deadlines and deployments depend only on simulation time and the seed.
const WorkerOrders = preload("res://src/worker_orders.gd")
const Support = preload("res://src/field_support.gd")
const Combat = preload("res://src/field_combat.gd")
const SiegeTiming = preload("res://src/siege_timing.gd")
const Projectiles = preload("res://src/projectiles.gd")
var projectiles: Array = []
const Volley = preload("res://src/volley.gd")
const Spacing = preload("res://src/spacing.gd")
var volleys: Array = []
var impacts: Array = []
var lethal := false
var windup := false
const MatchRun = preload("res://src/match_run.gd")
const Transport = preload("res://src/transport.gd")
var match_run
var safety := preload("res://src/worker_safety.gd").new()
var worker_seconds_lost := 0.0

func is_sheltered(u: Dictionary) -> bool:
	return u.mode=="sheltered"

const HOME := Vector2(900, 2100)
const NORTH := Vector2(2350, 850)
const EAST := Vector2(3300, 2750)
const Stats = preload("res://src/combat_stats.gd")
const Spec = preload("res://src/scenario_spec.gd")
const BUILDINGS := Spec.BUILDINGS
const MILITARY := Spec.ARMY
const BASE := {
	"town_center": Vector2.ZERO, "stable": Vector2(-300,-160),
	"barracks": Vector2(-100,-230), "archery_range": Vector2(130,-220),
	"blacksmith": Vector2(315,-110), "outpost": Vector2(420,80)
}
static var SPEED := Stats.speeds()
# Older saved results without an editor definition reconstruct the original
# missions from a seed. Keep their routes, attack budgets and timing intact.
const OLD_PACE := {"siege":75.0,"knight":185.0,"archer":116.0,"spearman":122.0,
	"villager":100.0,"monk":96.0,"scout":192.0,"horseman":192.0,"manatarms":110.0}
var historic := false

func pace(kind: String) -> float:
	return OLD_PACE.get(kind,SPEED[kind]) if historic else SPEED[kind]

func weapon_range(kind: String) -> float:
	if historic: return 172.0 if kind=="archer" else 54.0
	return Stats.reach(kind)

var units: Array = []
var selected: Array = []
var recalled_group := -1
var action_observer: Callable
var groups: Dictionary = {}
var sites: Array = [NORTH, EAST]
var base_offsets := BASE.duplicate()
var terrain_seed := 6311
var terrain := preload("res://src/terrain.gd").new()
var mark := Vector2.INF
var alert := Vector2.INF
var camera := HOME
var visible: Callable
var elapsed := 0.0
var finished := false
var objective := ""
var hint := ""
var feedback := ""
var mistakes := 0
var step := 0
var total := 0

var _rng := RandomNumberGenerator.new()
var _goals: Array = []
var _previous_time := 0.0
var _feedback_until := 0.0
var _longest := 0.0
var _slow_step := 0
var _clean := 0
var _mistake_at_start := 0
var _frames := 0.0

func _spawn(kind: String, pos: Vector2, enemy := false) -> int:
	if terrain.mixed and kind not in BUILDINGS:
		pos = terrain.nearest(pos,kind in Spec.SHIPS)
	var id := units.size()
	units.append({"id":id, "kind":kind, "pos":pos, "enemy":enemy, "hp":1.0,
		"dest":pos, "queue":[], "path":[], "flash":0.0, "target":-1,
		"mode":"idle", "cooldown":0.0, "progress":0.0, "trained":0, "villagers_trained":0, "rally":pos + Vector2(0,100)})
	if kind=="dock": units[id].berth=terrain.nearest(pos,true)
	if kind=="town_center" and units.find_custom(func(u):return u.kind=="town_center" and u.enemy==enemy)==id:
		units[id].stat_kind="capital_town_center"
	return id

func _squad(kind: String, count: int, center: Vector2, enemy := false) -> Array:
	var ids := []
	var columns := mini(count,4)
	for i in count:
		var offset := Vector2(i % columns - (columns - 1) / 2.0, floori(i / float(columns))) * 56
		var point := center + offset
		if terrain.mixed: point=terrain.spawn_point(kind,point,center,kind in Spec.SHIPS,kind in BUILDINGS)
		ids.append(_spawn(kind, point, enemy))
	return ids

func _is_visible(pos: Vector2) -> bool:
	if visible.is_valid():
		return visible.call(pos)
	return absf(pos.x-camera.x) < 720 and absf(pos.y-camera.y) < 575

const QUEUE_SECONDS := 4.0
# Timed Town Center exercises start with a single batch per TC. Gathering
# supplies another batch gradually, independently of orders and cancellations.
var villager_income := 0
var match_training := false
# AoE4 World 17.1.12388, English University technologies. These upgrades
# apply army-wide on completion and persist if the building falls.
const UNIVERSITY := {
	"tech_upgrade_elite_army_tactics":"Melee infantry gain 15% health and melee damage.",
	"tech_upgrade_biology":"Cavalry gain 25% health.",
	"tech_upgrade_siege_works":"Siege engines gain 20% health.",
	"tech_upgrade_court_architects":"Buildings gain 30% health."
}
const UNIVERSITY_SECONDS := 90.0
var researched: Dictionary={}

func max_health(u: Dictionary) -> int:
	var profile: String="town_center" if u.kind=="landmark" else u.get("stat_kind",u.kind)
	var base: int=Stats.DATA[profile].hp
	if u.enemy or researched.is_empty(): return base
	if "tech_upgrade_biology" in researched and "cavalry" in Stats.DATA[profile].classes:
		return roundi(base*1.25)
	if "tech_upgrade_elite_army_tactics" in researched and u.kind in ["spearman","manatarms"]:
		return roundi(base*115.0/100.0)
	if "tech_upgrade_siege_works" in researched and u.kind in Spec.SIEGE:
		return roundi(base*1.2)
	if "tech_upgrade_court_architects" in researched and u.kind in BUILDINGS:
		return roundi(base*1.3)
	return base

func infantry_bonus(u: Dictionary) -> int:
	if u.enemy or u.kind not in ["spearman","manatarms"] or "tech_upgrade_elite_army_tactics" not in researched: return 0
	# The multiplier applies to the base weapon before counters and armor.
	return roundi(Stats.DATA[u.kind].damage*0.15)

func queue_seconds(u: Dictionary) -> float:
	if not match_training or u.queue.is_empty(): return QUEUE_SECONDS
	var key: String=u.queue.front()
	if key in UNIVERSITY: return UNIVERSITY_SECONDS
	if key.begins_with("tech_"): return QUEUE_SECONDS
	var kind:=key.trim_prefix("produce_").trim_prefix("train_")
	if kind=="trebuchet": kind="siege"
	return Stats.DATA[kind].seconds

func _income_interval() -> float:
	return Stats.DATA.villager.seconds if match_training else QUEUE_SECONDS

func villager_budget() -> int:
	if villager_income==0: return -1
	var spent: int = match_run.count("train_villager")
	for u in units:
		if u.kind=="town_center": spent+=u.queue.count("train_villager")
	return maxi(0,villager_income*(5+floori((elapsed+0.00001)/_income_interval()))-spent)

func villager_refill() -> int:
	if villager_income==0: return -1
	return ceili(_income_interval()-fmod(elapsed+0.00001,_income_interval()))

const TRAIN := {
	"tech_upgrade_elite_army_tactics":"university", "tech_upgrade_biology":"university",
	"tech_upgrade_siege_works":"university", "tech_upgrade_court_architects":"university",
	"produce_trader":"market",
	"produce_fishing_boat":"dock", "produce_trade_ship":"dock", "produce_transport_ship":"dock",
	"produce_galley":"dock", "produce_hulk":"dock", "produce_carrack":"dock", "produce_demolition_ship":"dock",
	"produce_springald":"siege_workshop", "produce_bombard":"siege_workshop",
	"produce_culverin":"siege_workshop", "produce_ribauldequin":"siege_workshop",
	"produce_crossbowman":"archery_range", "produce_handcannoneer":"archery_range",
	"produce_monk":"monastery", "produce_mangonel":"siege_workshop",
	"produce_ram":"siege_workshop", "produce_trebuchet":"siege_workshop",
	"train_villager":"town_center", "train_scout":"town_center", "tech_textiles":"town_center",
	"produce_archer":"archery_range", "tech_upgrade_archer":"archery_range",
	"train_spearman":"barracks", "train_manatarms":"barracks", "tech_upgrade_spearman":"barracks",
	"produce_knight":"stable", "produce_horseman":"stable", "tech_upgrade_horseman":"stable",
	"tech_upgrade_knight":"stable", "tech_upgrade_melee_damage":"blacksmith",
	"tech_upgrade_melee_armor":"blacksmith", "tech_upgrade_ranged_damage":"blacksmith",
	"tech_upgrade_ranged_armor":"blacksmith",
}
const AGE_ONE := ["house", "mill", "lumber_camp", "mining_camp", "farm", "barracks", "outpost", "dock"]
const AGE_TWO := ["blacksmith", "market", "town_center", "archery_range", "stable"]
const AGE_THREE := ["siege_workshop","monastery","keep"]
const AGE_FOUR := ["university"]
const BUILDING_KEYS := {
	"university":"pick_all_university",
	"market":"pick_all_market", "dock":"pick_all_dock",
	"siege_workshop":"pick_all_siege_workshop","monastery":"pick_all_monastery",
	"town_center":"select_all_town_centers", "stable":"pick_all_stables",
	"archery_range":"pick_all_archery_range", "blacksmith":"pick_all_blacksmith",
	"barracks":"pick_all_barracks"
}
const SITES := ["North", "East"]
var pending := ""
var right_click_garrison := true
var exclusive := true
var cycle_mode := 1
# The arena supplies an independent preference. Standalone simulations
# without settings continue to use the unit cycling preference.
var production_cycle := -1
var follow := false
var subgroup := ""
var formation := "line"
var age := 1
var scenario := 0
var _menu := ""
var _cycles := {}
var _count := 0
var _sites_held := []
var _tc_idle := 0.0
var _gap_length := 0.0
var _gap_start := 0.0
var _gap_building := -1
var population_limit := 0
var blocked_seconds := 0.0

func population() -> int:
	var total_used := 0
	for u in units:
		if not u.enemy and u.kind not in BUILDINGS and u.hp > 0: total_used += 1
	return total_used

func queue_stalled(u: Dictionary) -> bool:
	return population_limit > 0 and u.progress+0.000001 >= queue_seconds(u) and not u.queue.is_empty() \
		and not u.queue[0].begins_with("tech_") and population() >= population_limit

func blocked() -> bool:
	if population_limit == 0: return false
	for u in units:
		if queue_stalled(u): return true
	return false

var _home_defenders: Array = []
var _dragged := 0
var _orders := 0
var _queue_count := 0

func setup(index: int, seed_value: int, live := false, design := {}) -> void:
	match_run = null
	terrain.setup(design)
	lethal=design.get("lethal",false)
	windup=lethal and design.get("windup",false)
	match_training=design.get("match_training",false)
	researched.clear()
	historic = live and index!=8 and design.is_empty()
	villager_income = 0
	worker_seconds_lost = 0.0
	scenario = index
	_rng.seed = seed_value
	units.clear()
	volleys.clear()
	projectiles.clear()
	impacts.clear()
	selected = []
	recalled_group = -1
	action_observer = Callable()
	groups = {}
	_cycles = {}
	_sites_held = []
	_home_defenders = []
	_dragged = 0
	_orders = 0
	_queue_count = 0
	_goals = []
	_previous_time = 0
	_feedback_until = 0
	_tc_idle = 0
	_gap_length = 0.0
	_gap_start = 0.0
	_gap_building = -1
	population_limit = 0
	blocked_seconds = 0.0
	_slow_step = 0
	_longest = 0
	_mistake_at_start = 0
	_clean = 0
	step = 0
	_frames = 0
	_count = 0
	mistakes = 0
	elapsed = 0
	finished = false
	pending = ""
	_menu = ""
	subgroup = ""
	formation = "line"
	feedback = ""
	follow = false
	age = 1 if index == 6 else 2
	camera = HOME
	alert = HOME
	mark = Vector2.INF
	var layout := RandomNumberGenerator.new()
	layout.seed = seed_value ^ 0x61C4D
	base_offsets = BASE.duplicate()
	sites = [NORTH,EAST]
	terrain_seed = 6311
	if not design.is_empty():
		_goal("free","","")
		match_run = MatchRun.new()
		match_run.scenario = preload("res://src/authored_match.gd").new()
		match_run.scenario.setup(self,design,seed_value)
		return
	if live and index != 8:
		terrain_seed = layout.randi()
		sites[0] += Vector2(layout.randi_range(-260,260),layout.randi_range(-130,230))
		sites[1] += Vector2(layout.randi_range(-215,140),layout.randi_range(-260,260))
		if index not in [4,6]:
			var pads := ["stable","barracks","archery_range","blacksmith"]
			for i in range(pads.size()-1,0,-1):
				var j := layout.randi_range(0,i)
				var temp: Vector2 = base_offsets[pads[i]]
				base_offsets[pads[i]] = base_offsets[pads[j]]
				base_offsets[pads[j]] = temp
	for kind in BASE:
		if index == 4 and kind != "town_center": continue
		if index == 6 and kind not in ["town_center", "barracks"]: continue
		_spawn(kind, HOME + base_offsets[kind])
	_squad("villager", layout.randi_range(5,8) if live and index!=8 else 6, HOME + Vector2(0,125))
	if live and index!=8:
		_goal("free","","")
		match_run = MatchRun.new()
		match_run.setup(self,_rng)
		return
	var first := _rng.randi_range(0, 1)
	var front: Vector2 = sites[first]
	match index:
		0: _relay(first)
		1: _production()
		2: _rotation(front)
		3: _fronts(first)
		4: _building()
		5: _upgrades()
		6: _advance()
		7: _reform(front)
		_: _open_field()
	total = _goals.size()
	_cue()

func _goal(kind: String, title: String, help: String, key := "", point := Vector2.INF,
		ids: Array = [], count := 1) -> void:
	_goals.append({"type":kind, "title":title, "help":help, "key":key,
		"point":point, "ids":ids, "count":count})

func _relay(first: int) -> void:
	var monks := []
	for pos in sites:
		monks.append(_spawn("monk", pos + Vector2(-228,140)))
		_squad("spearman", 3, pos + Vector2(146,178))
	for i in [first,1-first]:
		var key := "save_camera_location_%d" % (i+1)
		_goal("camera", "Save the %s Site to slot %d" % [SITES[i], i+1],
			"[focus_event_cue] or minimap to the ring, then [%s]" % key, key, sites[i])
	_goal("camera", "Go to your main Town Center", "[select_focus_capital] to return home",
		"select_focus_capital", HOME)
	for i in [first,1-first]:
		var key := "apply_camera_location_%d" % (i+1)
		_goal("camera", "Recall the %s Site" % SITES[i], "[%s] to jump to slot %d" % [key,i+1], key, sites[i])
		_goal("reach", "Bring the local monk inside the ring",
			"Select the monk in white and right-click the center", "move", sites[i], [monks[i]])
	_goal("camera", "Return to the first Sacred Site", "[apply_camera_location_%d] to check the site" % (first+1),
		"apply_camera_location_%d" % (first+1), sites[first])

func _train_goal(cmd: String, label: String, batch := 1) -> void:
	var kind: String = TRAIN[cmd]
	var building: String = kind.capitalize()
	var pos: Vector2 = HOME + BASE[kind]
	var text := "Select %s [%s] then " % [building, BUILDING_KEYS[kind]]
	if batch == 5: text += "Shift + "
	_goal("produce", label, text + "[%s]" % cmd, cmd, pos, [], batch)

func _production() -> void:
	camera = NORTH
	_squad("spearman", 4, NORTH + Vector2(-130,120))
	_squad("knight", 4, NORTH + Vector2(-130,210))
	_squad("archer", 5, NORTH + Vector2(140,80), true)
	_train_goal("train_villager", "Queue a villager from the front")
	for item in _shuffle([["produce_knight","Queue a knight"],["train_spearman","Queue five spearmen",5],
			["produce_archer","Queue five archers",5]]):
		_train_goal(item[0],item[1], item[2] if item.size()>2 else 1)
	_train_goal("train_villager", "Queue five villagers", 5)
	_train_goal("produce_knight", "Queue five knights", 5)

func _rotation(front: Vector2) -> void:
	camera = front
	var troops := _squad("knight", 4, front + Vector2(-124,126))
	var healthy := troops.duplicate()
	var hurt: int = healthy.pop_at(_rng.randi_range(0,3))
	units[hurt].hp = 0.25
	_squad("spearman", 4, front + Vector2(110,125), true)
	_squad("archer", 3, front + Vector2(263,-124), true)
	var pull := front + Vector2(-380,235)
	var flank := front + Vector2(42,-178)
	_goal("move","Pull the wounded knight back","Select only the injured rider and right-click the ring","move",pull,[hurt])
	_goal("move","Flank with the three healthy knights","Box-select the remaining three and right-click the ring","move",flank,healthy)
	_goal("move","Send the healthy riders into the back line","[squad_order_attack_move] then click the ring","attack",front + Vector2(263,-124),healthy)
	_goal("move","Regroup all four knights","[pick_all_cavalry] then right-click to withdraw","move",pull,troops)
	_goal("reach","Return all four knights to the site","Right-click the center and let the riders arrive","move",front,troops)

func _fronts(first: int) -> void:
	camera = sites[first]
	_home_defenders = _squad("archer",3, HOME + Vector2(-275,105))
	var cavalry := _squad("knight",4, sites[first] + Vector2(-155,134))
	var archers := _squad("archer",6, sites[1-first] + Vector2(-155,134))
	for pos in sites:
		_squad("spearman",4,pos + Vector2(220,100),true)
		_squad("archer",3,pos + Vector2(340,-70),true)
	_goal("group","Put four knights in group 1","[pick_all_cavalry] then [hkgroup_set1]","1",sites[first],cavalry)
	_goal("group","Bind the six forward archers to group 2",
		"[focus_event_cue] to the alert, box-select archers, [hkgroup_set2]","2",sites[1-first],archers)
	_goal("formation","Spread out the six forward archers","[hkgroup_select2] then [toggle_formation_spread]","spread",sites[1-first],archers)
	_goal("move","Attack-move the six forward archers","[hkgroup_select2] then [squad_order_attack_move] and click","attack",
		sites[1-first] + Vector2(220,100),archers)
	_train_goal("train_villager","Keep producing villagers mid-fight")
	_goal("move","Send knights past the spear line",
		"Focus group 1 [hkgroup_focus1] and right-click the ring","move",sites[first] + Vector2(35,-162),cavalry)
	_goal("move","Attack-move the four knights","[squad_order_attack_move] and click the enemy back line","attack",
		sites[first] + Vector2(340,-70),cavalry)
	_goal("move","Pull back the forward archers","Focus group 2 [hkgroup_focus2] then right-click the ring","move",
		sites[1-first] + Vector2(-355,225),archers)

func _building() -> void:
	var plots := [Vector2(-335,-180),Vector2(-130,-220),Vector2(127,-220),
		Vector2(328,-146),Vector2(-313,110),Vector2(305,130)]
	var builds := _shuffle(["house", "lumber_camp", "mining_camp", "barracks"])
	builds.append_array(_shuffle(["archery_range","stable"]))
	for i in builds.size():
		var key := "build_" + str(builds[i])
		var menu := 1 if builds[i] in AGE_ONE else 2
		_goal("place", "Place %s" % str(builds[i]).capitalize(),
			"Villager → [select_inline_menu_%d] → [%s] → click the ring" % [menu,key],key,HOME+plots[i])

func _upgrades() -> void:
	age = 3
	for pair in _shuffle([["tech_upgrade_ranged_damage","Research ranged damage"], ["tech_upgrade_melee_armor","Research melee armor"],
			["tech_upgrade_archer","Upgrade archers"],["tech_upgrade_spearman","Upgrade spearmen"],["tech_upgrade_knight","Upgrade knights"]]):
		_train_goal(pair[0],pair[1])
	_train_goal("tech_textiles", "Research Textiles at the Town Center")

func _advance() -> void:
	var side := 1 if _rng.randi_range(0,1) else -1
	for i in 2:
		var item := _rng.randi_range(1,2)
		var key := "landmark_%d" % item
		_goal("place", "Place landmark %d for Age %s" % [item, "II" if i==0 else "III"],
			"Villagers → [ability_age_up] → [%s] → click the ring" % key,key,HOME + Vector2(286*side,43))
		_train_goal("train_villager", "Keep your Town Center producing")
		if i==0:
			_goal("place","Add a stable in Age II","Villager → [select_inline_menu_2] → [build_stable] → click",
				"build_stable",HOME + BASE.stable)
		side *= -1
	_train_goal("produce_knight", "Queue a knight in Age III")

func _reform(front: Vector2) -> void:
	camera = front
	var foot := _squad("spearman",4,front + Vector2(-164,65))
	var bows := _squad("archer",4,front + Vector2(-164,210))
	var horses := _squad("knight",3,front + Vector2(-164,-90))
	_squad("knight",3,front + Vector2(220,65),true)
	_goal("group","Set spearmen as group 1","[pick_all_infantry] then [hkgroup_set1]","1",front,foot)
	_goal("add","Add archers to group 1","[pick_all_archers] then [hkgroup_add1]","1",front,foot+bows)
	_goals.back()["change"] = bows
	_goal("remove","Remove spearmen from group 1","[pick_all_infantry] then [hkgroup_remove1]","1",front,bows)
	_goals.back()["change"] = foot
	_goal("group","Group knights and spearmen together","Box-select the two upper rows and [hkgroup_set2]","2",front,foot+horses)
	_goal("move","Advance group 2 on the enemy","[hkgroup_select2] then [squad_order_attack_move] and click","attack",
		front + Vector2(220,65),foot+horses)
	_goal("transfer","Transfer only knights to group 3",
		"[pick_all_cavalry] then [hkgroup_add_exclusively3]","3",front,horses)
	_goal("move","Move group 1 to higher ground","[hkgroup_select1] and right-click the ring","move",
		front + Vector2(75,-190),bows)

func _open_field() -> void:
	for site in sites:
		_squad("monk",1,site + Vector2(-220,-95))
		_squad("knight",5,site + Vector2(-232,68))
		_squad("archer",6,site + Vector2(-232,223))
		_squad("spearman",5,site + Vector2(227,79),true)
	_squad("spearman",4, HOME + Vector2(-270,105))
	_squad("knight",3, HOME + Vector2(203,128))
	_goal("free","Explore the practice field","Use the minimap to find troops at both Sacred Sites","",NORTH)

func _shuffle(list: Array) -> Array:
	for i in range(list.size()-1,0,-1):
		var j := _rng.randi_range(0,i)
		var value = list[j]
		list[j] = list[i]
		list[i] = value
	return list

func _current_goal() -> Dictionary:
	# Live objectives observe the resulting world and allow any legal order.
	return _goals[0] if match_run else _goals[step]

func _cue() -> void:
	if step >= total:
		finished = true
		mark = Vector2.INF
		objective = "Drill complete"
		hint = ""
		return
	var g: Dictionary = _current_goal()
	mark = g.point
	alert = mark
	objective = g.title
	hint = g.help
	_count = 0
	_mistake_at_start = mistakes

func _pass() -> void:
	if finished: return
	var split := elapsed - _previous_time
	if split > _longest:
		_longest = split
		_slow_step = step
	if mistakes == _mistake_at_start:
		_clean += 1
	_previous_time = elapsed
	step += 1
	_note("Step %d   ·   %.2f s" % [step,split])
	_cue()

func _note(text: String, mistake := false) -> void:
	feedback = text
	_feedback_until = elapsed + (2.3 if mistake else 1.25)
	if mistake and not match_run: mistakes += 1

func slowest_title() -> String:
	return _goals[_slow_step].title if step>0 else ""

func result() -> Dictionary:
	if match_run:
		var report := {"Objectives met":"%d / %d" % [match_run.done,total],"Missed":str(match_run.missed),
			"Town Center idle":"%.1f s" % _tc_idle,"Orders":str(_orders)}
		if "metrics" in match_run.scenario: report["metrics"] = match_run.scenario.metrics
		if _gap_length >= 0.05:
			var which := ""
			if scenario == 11: which = " at home" if units[_gap_building].pos==HOME else " at expansion"
			report["Longest TC gap"] = "%.1f s%s from %.1f s" % [_gap_length,which,_gap_start]
		if worker_seconds_lost>=0.05: report["Villager downtime"] = "%.1f s" % worker_seconds_lost
		if population_limit > 0: report["Population blocked"] = "%.1f s" % blocked_seconds
		return report
	var stats := {"Clean steps":"%d / %d" % [_clean,total],
		"Slowest step":"%d · %.2f s" % [_slow_step+1,_longest]}
	match scenario:
		0: stats["Sites visited by monks"] = str(_sites_held.size())
		1,5,6: stats["Queue items"] = str(_queue_count)
		2,7: stats["Movement orders"] = str(_orders)
		3: stats["Defenders misdirected"] = str(_dragged)
		4: stats["Buildings placed"] = str(step)
	if scenario in [1,3,6]: stats["Town Center idle"] = "%.2f s" % _tc_idle
	else: stats["Mean step"] = "%.2f s" % (elapsed/maxi(step,1))
	return stats

func context() -> String:
	if _menu != "": return _menu
	var ids := active()
	if ids.is_empty(): return "none"
	var kind: String = units[ids[0]].kind
	if lethal and kind=="mangonel": return kind
	if kind in ["transport_ship","monk"]: return kind
	if kind in BUILDING_KEYS or kind in ["villager","keep","outpost"]: return kind
	if kind in BUILDINGS: return "none"
	return "army"

func active() -> Array:
	if subgroup == "": return selected
	return selected.filter(func(id): return units[id].kind==subgroup)

func center() -> Vector2:
	var ids := active()
	if ids.is_empty(): return camera
	var point := Vector2.ZERO
	for id in ids: point += units[id].pos
	return point / ids.size()

func notify_attack(point: Vector2) -> void:
	if match_run: match_run.notify_attack(point,elapsed)

func select(ids: Array, shift := false) -> void:
	if finished: return
	_menu = ""
	pending = ""
	follow = false
	subgroup = ""
	var keep := selected.duplicate() if shift else []
	for id in ids:
		if id < 0 or id >= units.size() or units[id].enemy or units[id].hp<=0 or units[id].mode in ["sheltered","aboard"]: continue
		if shift and id in selected: keep.erase(id)
		elif id not in keep: keep.append(id)
	selected = keep
	recalled_group = -1
	if action_observer.is_valid(): action_observer.call(self,"select",keep)

func cancel() -> void:
	if pending != "": pending = ""
	elif _menu != "": _menu = ""
	else: select([])

func _cycle_subgroup(delta: int) -> void:
	var list := [""]
	for id in selected:
		if units[id].kind not in list: list.append(units[id].kind)
	if list.size() <= 2: return
	subgroup = list[posmod(list.find(subgroup)+delta,list.size())]
	_menu = ""
	pending = ""

func _match_unit(key: String, u: Dictionary, types: Array) -> bool:
	if u.enemy or u.hp<=0 or u.mode in ["sheltered","aboard"]: return false
	if key.ends_with("_on_screen") and not _is_visible(u.pos): return false
	key = key.trim_suffix("_on_screen")
	var kind: String = u.kind
	match key:
		"select_all_special": return kind not in BUILDINGS and _is_visible(u.pos)
		"select_all": return kind not in BUILDINGS
		"pick_all_of_current_types": return kind in types
		"pick_all_military","pick_next_idle_military","pick_all_idle_military":
			if kind=="scout" or (kind not in Spec.LAND_ARMY and kind not in Stats.SIEGE): return false
			return key=="pick_all_military" or u.mode=="idle"
		"pick_all_naval_military": return kind in Spec.WARSHIPS
		"pick_all_idle_naval_military","pick_next_idle_naval_military": return kind in Spec.WARSHIPS and u.mode=="idle"
		"pick_all_traders": return kind=="trader"
		"pick_all_trade_ships": return kind=="trade_ship"
		"pick_next_idle_scout": return kind=="scout" and u.mode=="idle"
		"pick_all_idle_villagers","pick_next_idle_worker": return kind=="villager" and u.mode=="idle"
		"pick_all_villagers","pick_all_workers": return kind=="villager"
		"pick_all_monks","pick_next_monk": return kind=="monk"
		"pick_all_infantry": return kind in ["spearman","manatarms"]
		"pick_all_archers","pick_all_ranged": return kind in ["archer","crossbowman","handcannoneer"]
		"pick_all_siege": return kind in Stats.SIEGE
		"pick_all_cavalry","pick_all_melee_cavalry": return kind in ["knight","horseman","scout"]
		"pick_all_military_buildings": return kind in ["barracks","stable","archery_range","siege_workshop"]
		"select_all_town_centers","pick_next_town","select_focus_capital": return kind=="town_center"
		"pick_all_stables","pick_next_stables": return kind=="stable"
		_: return key=="pick_all_"+kind or key=="pick_next_"+kind

func _pick(key:String) -> void:
	var types := []
	for id in active(): types.append(units[id].kind)
	var ids := []
	for u in units:
		if _match_unit(key, u, types): ids.append(u.id)
	if ids.is_empty():
		_note("No matching units")
		return
	var building: bool = units[ids[0]].kind in BUILDINGS
	if key.begins_with("pick_next_"):
		var at := int(_cycles.get(key,0)) % ids.size()
		_cycles[key] = at + 1
		select([ids[at]])
		var mode := production_cycle if building and production_cycle>=0 else cycle_mode
		if mode != 0:
			camera = center()
			follow = mode == 2
	elif key=="select_focus_capital":
		select([ids[0]])
		camera = center()
	else:
		select(ids)
		# The midpoint of two distant Town Centers can be empty ground.
		# Keep all producers selected but frame the first one.
		if building and production_cycle>0: camera = units[ids[0]].pos

func _same(a: Array, b: Array) -> bool:
	if a.size()!=b.size(): return false
	for id in a:
		if id not in b: return false
	return true

func _group(cmd: String) -> void:
	var slot := int(cmd.right(1))
	var ids := active()
	if cmd=="hkgroup_remove_all":
		for members in groups.values():
			for id in ids: members.erase(id)
		return
	var op := cmd.trim_prefix("hkgroup_").left(-1)
	var members: Array = groups.get(slot,[]).duplicate()
	if op in ["select","focus"]:
		var aboard := members.any(func(id): return units[id].mode=="aboard")
		members = members.filter(func(id): return units[id].hp>0 and units[id].mode not in ["sheltered","aboard"])
		if members.is_empty():
			_note("Group %d is aboard" % slot if aboard else "Group %d is empty" % slot)
			return
		select(members)
		recalled_group = slot
		if op=="focus": camera=center()
		return
	if op=="set": members.clear()
	for id in ids:
		if op=="remove":
			members.erase(id)
			continue
		if exclusive or op=="add_exclusively":
			for other in groups.values(): other.erase(id)
		if id not in members: members.append(id)
	if members.is_empty(): groups.erase(slot)
	else: groups[slot] = members
	var g: Dictionary = _current_goal()
	if g.type=="transfer" and str(slot)==g.key:
		if op=="add_exclusively" and _same(ids,g.ids) and _same(members,g.ids): _pass()
		elif not _same(members,g.ids): _note("Reset group 3 to the knights, then transfer",true)
		else: _note("Use the exclusive add shortcut on the knights",true)
	elif g.type in ["group","add","remove"]:
		if str(slot)!=g.key:
			_note("Edited group %d · use group %s" % [slot,g.key],true)
		elif g.type in ["add","remove"] and (g.type!=op or not _same(ids,g.change)):
			_note("Select and %s just the requested units" % g.type,true)
		elif _same(members,g.ids): _pass()
		elif g.type=="add": _note("Reset group 1 to spearmen, then add archers",true)
		elif g.type=="remove": _note("Restore infantry and archers, then remove infantry",true)
		else: _note("Check group %d · expected %d units, got %d" % [slot,g.ids.size(),members.size()],true)
	else: feedback = ""

func command(cmd: String, shift := false) -> void:
	if finished or cmd.is_empty(): return
	var g: Dictionary = _current_goal()
	if cmd.begins_with("hkgroup_"):
		_group(cmd)
		if action_observer.is_valid(): action_observer.call(self,cmd,active())
		return
	if cmd.begins_with("pick_") or cmd.begins_with("select_all") or cmd=="select_focus_capital":
		_pick(cmd)
	if cmd.begins_with("save_camera_location_") or cmd.begins_with("apply_camera_location_") or cmd=="select_focus_capital":
		if action_observer.is_valid(): action_observer.call(self,cmd,active())
		if g.type=="camera":
			if cmd==g.key and camera.distance_to(mark) <= 230: _pass()
			elif cmd.begins_with("save_camera_location_") and g.key.begins_with("apply_camera_location_"):
				_note("View updated · recall the required slot")
			elif cmd==g.key:
				_note("Center the marked site and save this view again",true)
			else: _note("Different camera shortcut · check the slot", true)
		elif cmd.begins_with("save_camera_location_"): _note("Saved view " + cmd.right(1))
		return
	if cmd in TRAIN:
		_enqueue(cmd,shift)
		return
	if cmd.begins_with("build_") or cmd in ["landmark_1","landmark_2"]:
		var kind := cmd.trim_prefix("build_")
		if (_menu=="build_menu_age_1" and kind in AGE_ONE) or (_menu=="build_menu_age_2" and kind in AGE_TWO) or (_menu=="build_menu_age_3" and kind in AGE_THREE) or (_menu=="build_menu_age_4" and kind in AGE_FOUR) or (_menu=="age_up" and cmd.begins_with("landmark_")):
			pending = cmd
			_menu = ""
			feedback = ""
		return
	match cmd:
		"villager_drop_off": WorkerOrders.drop_off(self)
		"villager_repair","ability_heal":
			if context()==("villager" if cmd=="villager_repair" else "monk"):
				pending=cmd
				feedback=""
		"ability_toggle_auto_heal":
			var monks:=active().filter(func(i): return units[i].kind=="monk")
			if monks.is_empty(): return
			var enabled: bool=not units[monks[0]].get("auto_heal",true)
			for id in monks: units[id].auto_heal=enabled
			pending=""
			_note("Auto-heal on" if enabled else "Auto-heal off")
		"ability_return_to_work": safety.resume(self,true)
		"ability_unload":
			if context() in ["town_center","keep","outpost","dock"]:
				safety.unload(self)
			elif context()=="transport_ship":
				if active().any(func(id): return units[id].kind=="transport_ship" and (Transport.carries(units[id]) or units[id].mode=="loading")):
					pending=cmd
					feedback=""
				else: _note("No units aboard")
		"general_garrison":
			if active().any(func(i): return units[i].kind=="fishing_boat" or Transport.can_board(self,units[i])):
				pending = cmd
				_menu = ""
				feedback = ""
		"villager_seek_shelter","ability_town_bell":
			pending = ""
			safety.seek(self,cmd=="ability_town_bell")
		"return_villagers_to_work": safety.resume(self)
		"escape": cancel()
		"focus_selected","follow_selected":
			if not selected.is_empty():
				camera = center()
				follow = cmd=="follow_selected"
		"subselect_next": _cycle_subgroup(1)
		"subselect_previous": _cycle_subgroup(-1)
		"select_inline_menu_1","select_inline_menu_2","select_inline_menu_3","select_inline_menu_4","ability_age_up":
			if context()!="villager": return
			pending = ""
			if cmd=="ability_age_up": _menu="age_up"
			elif int(cmd.right(1))>age and (scenario==6 or (match_run and action_observer.is_valid() and match_run.scenario.design.goals.any(func(goal):return goal.rule=="landmark"))): _note("Reach age %s first"%cmd.right(1),true)
			else: _menu="build_menu_age_"+cmd.right(1)
		"ability_attack_ground":
			if context()=="mangonel":
				pending=cmd
				feedback=""
		"squad_order_attack_move","squad_order_patrol":
			if context() in ["army","monk","mangonel"] or (context()=="transport_ship" and cmd=="squad_order_patrol"):
				pending = cmd
				feedback = ""
		"squad_order_stop","general_toggle_stand_ground":
			pending = ""
			for id in active():
				var u: Dictionary = units[id]
				if u.kind in BUILDINGS: continue
				if u.has("resume_job"): safety.override_order(u)
				if u.kind=="villager": WorkerOrders.cancel(u)
				u.path.clear()
				u.target = -1
				u.dest = u.pos
				u.mode = "idle" if cmd=="squad_order_stop" or u.mode=="hold" else "hold"
				if lethal and u.kind=="spearman": u.brace_order=elapsed
			_note("Stopped" if cmd=="squad_order_stop" else "Toggled hold position")
		"toggle_formation_line","toggle_formation_spread","toggle_formation_wedge":
			formation = cmd.trim_prefix("toggle_formation_")
			if lethal: Spacing.reform(self)
			if g.type=="formation":
				if formation==g.key and _same(active(),g.ids): _pass()
				else: _note("Check the formation and selection",true)
			else: _note("Formation · "+formation)
		"cancel_last_production_item","cancel_all_production_items":
			for id in active():
				cancel_queued(id,cmd=="cancel_all_production_items")

func cancel_queued(id: int, all_items := false) -> bool:
	if id<0 or id>=units.size(): return false
	var u: Dictionary = units[id]
	if u.enemy or u.kind not in BUILDINGS or u.queue.is_empty(): return false
	if all_items: u.queue.clear()
	else: u.queue.pop_back()
	if u.has("queue_orders"): u.queue_orders.resize(u.queue.size())
	# Only the front item has accrued progress.
	if u.queue.is_empty(): u.progress=0.0
	return true

func _enqueue(cmd: String, shift: bool) -> void:
	var buildings := active().filter(func(id): return units[id].kind==TRAIN[cmd])
	if buildings.is_empty():
		_note("Select the %s first" % str(TRAIN[cmd]).capitalize(),true)
		return
	if cmd in UNIVERSITY:
		if cmd in researched:
			_note("Already researched")
			return
		if units.any(func(u): return not u.enemy and u.hp>0 and u.kind=="university" and cmd in u.queue):
			_note("Research already queued")
			return
	var requested := 5 if shift and not cmd.begins_with("tech_") else 1
	var count := requested
	if cmd=="train_villager" and villager_income>0:
		count=mini(requested,villager_budget())
		if count==0:
			_note("Need food · next delivery in %ds"%villager_refill())
			return
	_queue_count += count
	for i in count:
		# Re-evaluate after each item so a batch uses all selected buildings.
		var building: Dictionary = units[buildings[0]]
		for id in buildings:
			if units[id].queue.size() < building.queue.size(): building = units[id]
		if action_observer.is_valid():
			# Preserve the order that produced each responder. Scripted starting
			# queues have no player order, even when topped up later.
			if not building.has("queue_orders"):
				building.queue_orders=[]
				building.queue_orders.resize(building.queue.size())
			building.queue_orders.append({"time":elapsed,"selected":match_run.scenario.selection_at})
		building.queue.append(cmd)
	if action_observer.is_valid(): action_observer.call(self,cmd,buildings)
	var g: Dictionary = _current_goal()
	if g.type=="produce":
		if cmd==g.key:
			_count += count
			if _count >= g.count: _pass()
			else: _note("Queued %d / %d" % [_count,g.count])
		else: _note("Different queue item · try the requested one",true)
	elif count<requested:
		_note("Queued %d · more food in %ds"%[count,villager_refill()])
	else: feedback = ""

func _place(key: String, pos: Vector2, shift: bool) -> void:
	var g: Dictionary = _current_goal()
	var landmark := key.begins_with("landmark_")
	if g.type not in ["place","free"]:
		_note("No construction in this step",true)
		pending = ""
		return
	if g.type=="place":
		if key!=g.key:
			_note("Wrong plan · try the highlighted building",true)
			pending = ""
			return
		if pos.distance_to(mark)>78:
			_note("Aim closer to the marked building plot",true)
			return
		# Center a successful placement so the next plot stays usable.
		pos = mark
	for u in units:
		if u.hp>0 and u.kind in BUILDINGS and pos.distance_to(u.pos)<135:
			_note("Too close to another building",true)
			return
	var kind := "landmark" if landmark else key.trim_prefix("build_")
	if not terrain.can_build(kind,pos):
		_note("Place the dock on the shoreline" if kind=="dock" else "Choose dry land for the building",true)
		return
	if terrain.mixed:
		var site := terrain.nearest(pos,false)
		if not active().any(func(id):return units[id].kind=="villager" and terrain.reachable(units[id].pos,site)):
			_note("Send a builder to this shore first",true)
			return
	var site_id := _spawn(kind,pos)
	if action_observer.is_valid(): action_observer.call(self,key,active())
	if kind=="house" and population_limit>0: population_limit += 10
	for id in active():
		var u: Dictionary = units[id]
		if u.kind=="villager":
			_direct(u,"move",pos + Vector2((int(id)%4-1.5)*34,95+int(id)%2*28),-1,shift)
	if kind=="farm":
		var worker := WorkerOrders._farmer(self,units[site_id])
		if worker>=0: _direct(units[worker],"farm",pos,site_id,shift)
	if landmark: age = mini(4,age+1)
	if not shift or landmark: pending = ""
	if g.type=="place": _pass()
	else: _note("Placed "+kind.capitalize())

func worker_order(id: int) -> String:
	return WorkerOrders.order(self,id)

func farm_occupied(id: int) -> bool:
	return WorkerOrders.occupied(self,id)

func _will_deposit(u: Dictionary, id: int) -> bool:
	return WorkerOrders.can_drop(self,u,units[id])

func can_embark(id: int) -> bool:
	if finished or _menu or pending not in ["","general_garrison"] or not Transport.vessel(self,id): return false
	return active().any(func(i): return Transport.can_board(self,units[i]))

func support_order(id: int) -> String:
	return Support.order(self,id)

func can_garrison(id: int) -> bool:
	if finished or _menu or pending not in ["","general_garrison"] or not safety.is_shelter(self,id): return false
	var targeted := pending=="general_garrison"
	if not targeted and not right_click_garrison: return false
	if safety.available(self,id)<=0: return false
	for i in active():
		var u: Dictionary=units[i]
		if not safety.can_enter(self,u,id) or not terrain.reachable(u.pos,units[id].get("berth",units[id].pos)): continue
		if targeted or (u.kind in ["villager","fishing_boat"] and not _will_deposit(u,id)): return true
	return false

func order(pos: Vector2, id := -1, shift := false) -> void:
	if finished: return
	pos = pos.clamp(Vector2.ZERO,Vector2(4200,4200))
	if pending.begins_with("build_") or pending.begins_with("landmark_"):
		_place(pending,pos,shift)
		return
	if pending=="ability_unload":
		Transport.unload(self,pos,shift)
		return
	if pending=="ability_attack_ground" and lethal:
		_ground_order(pos,shift)
		return
	if Support.issue(self,id,shift): return
	if WorkerOrders.issue(self,id,shift): return
	if can_embark(id):
		Transport.board(self,id,shift)
		return
	var mode := "move"
	var shelter := -1
	var targeted := pending=="general_garrison"
	if targeted and not safety.is_shelter(self,id):
		_note("Choose a dock" if active().any(func(i):return units[i].kind=="fishing_boat") else "Choose a Town Center, outpost or keep")
		return
	if targeted and not active().any(func(i):return safety.can_enter(self,units[i],id)):
		_note("Only fishing boats can enter a dock" if units[id].kind=="dock" else "Fishing boats need a dock")
		return
	if pending=="squad_order_attack_move": mode="attack"
	elif pending=="squad_order_patrol": mode="patrol"
	elif id>=0 and id<units.size() and units[id].enemy: mode="focus"
	elif not _menu and safety.is_shelter(self,id): shelter=id
	if mode!="focus": id=-1
	if not shift: pending=""
	var ids := []
	var aimed := false
	for member in active():
		if units[member].kind in BUILDINGS:
			var b: Dictionary=units[member]
			if mode=="focus" and b.kind in safety.SHELTERS and units[id].kind not in BUILDINGS:
				b.target=id
				b.attack_input=Vector2(elapsed,b.get("last_selected_at",-1.0))
				b.order_time=elapsed
				b.ordered=true
				aimed=true
				if action_observer.is_valid(): action_observer.call(self,"focus",[member])
				var reach:=Combat.threat_range(self,b)
				_note("Garrison units to fire" if reach==0 else ("Out of range" if b.pos.distance_to(units[id].pos)>reach else "Target selected"))
				continue
			units[member].rally = pos
			if action_observer.is_valid():
				units[member].rally_order={"time":elapsed,"selected":match_run.scenario.selection_at}
		else: ids.append(member)
	if ids.is_empty():
		if aimed: return
		_note("Select a unit first" if selected.is_empty() else "Rally point set")
		return
	_orders += 1
	if terrain.mixed and shelter<0 and mode!="focus" and not shift and ids.all(func(i):return not terrain.reachable(units[i].pos,pos)):
		_note("Ships stop at the shore" if units[ids[0]].kind in Spec.SHIPS else "No land route. Use a transport.")
	var slots := safety.available(self,shelter)
	var formation_targets := Spacing.targets(self,ids,pos,shift) if lethal and shelter<0 and mode!="focus" else {}
	for i in ids.size():
		var u: Dictionary = units[ids[i]]
		if shelter>=0 and u.kind=="villager" and not targeted and _will_deposit(u,shelter):
			u.ordered = true
			if not terrain.reachable(u.pos,units[shelter].pos):
				_note("No route to the Town Center")
				continue
			_direct(u,"deposit",units[shelter].pos,shelter,shift)
			_note("Dropping off resources")
			continue
		if shelter>=0 and safety.can_enter(self,u,shelter) and (targeted or (u.kind in ["villager","fishing_boat"] and right_click_garrison)):
			if u.get("shelter_id",-1)==shelter: continue
			if slots<=0:
				_note("Shelter full")
				continue
			u.ordered = true
			if shift and u.mode not in ["idle","hold"]:
				# Reserve when this order starts, after previous waypoints.
				_direct(u,"garrison",units[shelter].pos,shelter,true)
			else:
				safety.reserve(self,u,shelter)
				if u.get("shelter_id",-1)==shelter: slots-=1
			continue
		u.ordered = true
		u.order_time = elapsed
		if u.kind=="spearman" and mode in ["move","attack","patrol"]: u.brace_order=elapsed
		if mode=="move" and (not shift or u.mode in ["idle","hold"]): u.last_move_order=elapsed
		u.order_group = recalled_group
		u.order_size = ids.size()
		u.order_point = pos
		var offset := _offset(i,ids.size())
		var target := (pos+offset).clamp(Vector2.ZERO,Vector2(4200,4200))
		target=formation_targets.get(u.id,target)
		var march:=0
		if lethal and ids.size()>1 and mode in ["move","attack","patrol"] and (u.kind in Spec.LAND_ARMY or u.kind in Spec.SIEGE or u.kind=="monk"):
			march=_orders
		_direct(u,mode,target,id,shift,march)
	if action_observer.is_valid(): action_observer.call(self,mode,ids)
	var g: Dictionary = _current_goal()
	if g.type not in ["move","reach"]: return
	if not _same(ids,g.ids):
		var defenders := 0
		for member in ids:
			if member in _home_defenders: defenders+=1
		_dragged += defenders
		if defenders>0: _note("Order pulled %d home defenders" % defenders,true)
		elif ids.size()==g.ids.size(): _note("Wrong units · check the selection",true)
		else: _note("Ordered %d units · expected %d" % [ids.size(),g.ids.size()],true)
	elif mode!=g.key:
		_note("Use attack move, then click" if g.key=="attack" else "Use a normal move order",true)
	elif pos.distance_to(mark)>95:
		_note("Order missed the marked area",true)
	elif g.type=="move":
		_pass()
	else:
		g["sent"] = true
		_note("Keep them moving into the ring")

func _ground_order(pos: Vector2, shift: bool) -> void:
	var shooters: Array=[]
	for id in active():
		var u: Dictionary=units[id]
		if u.kind!="mangonel": continue
		if not shift and u.pos.distance_to(pos)<Stats.DATA.mangonel.minimum*Stats.TILE: continue
		u.ordered=true
		u.order_time=elapsed
		u.order_point=pos
		_direct(u,"ground",pos,-1,shift)
		shooters.append(id)
	if shooters.is_empty():
		_note("Too close. Aim beyond the inner ring.")
		return
	if not shift: pending=""
	_orders+=1
	if action_observer.is_valid(): action_observer.call(self,"ground",shooters)

func _offset(i:int,count:int) -> Vector2:
	if count==1: return Vector2.ZERO
	if formation=="wedge":
		var row := ceili(i/2.0)
		return Vector2(row*(-32 if i%2 else 32),row*29)
	var width := mini(5,count)
	var row_size := mini(width,count-i+i%width)
	var unit := 65 if formation=="spread" else 39
	return Vector2((i%width)-(row_size-1)*0.5,floorf(float(i)/width)-(ceilf(float(count)/width)-1)*0.5)*unit

func _direct(u: Dictionary, mode: String, pos: Vector2, enemy_id: int, queued: bool, march:=0) -> void:
	var resuming: bool = u.has("resume_job") and mode not in ["seeking","returning"]
	if queued and resuming:
		# A command queued during a shelter trip runs on return to work.
		u.resume_job.path.append([mode,pos,enemy_id])
		return
	if queued and u.mode not in ["idle","hold"]:
		u.path.append([mode,pos,enemy_id,Vector2(elapsed,u.get("last_selected_at",-1.0)),march])
		return
	# Keep the previous order when the ship is full or the shore unreachable.
	if mode=="boarding" and not Transport.begin_boarding(self,u,enemy_id): return
	if mode=="unloading" and not Transport.begin_unloading(self,u,pos): return
	if u.kind=="villager" and not WorkerOrders.begin(self,u,mode,enemy_id): return
	if resuming: safety.override_order(u)
	if not queued: u.path.clear()
	u.erase("march")
	u.erase("march_speed")
	if march>0: u.march=march
	if mode in ["boarding","unloading"]: return
	# Gathering routes stand in for the economy. Keep the load when a
	# worker is interrupted or moved until it reaches a drop-off point.
	if mode=="patrol" and u.kind=="villager": u.carrying=true
	if mode in ["attack","focus"]: u.attack_input=Vector2(elapsed,u.get("last_selected_at",-1.0))
	u.mode = mode
	u["origin"] = u.pos
	u.dest = pos
	u.target = enemy_id

func _arrive(u: Dictionary) -> void:
	if u.kind=="villager" and WorkerOrders.arrive(self,u): return
	if u.mode in ["seeking","returning"]:
		safety.arrive(self,u)
		return
	while not u.path.is_empty():
		var next: Array = u.path.pop_front()
		u.mode = "idle"
		if next[0]=="garrison":
			if safety.available(self,next[2])<=0:
				_note("Shelter full")
				continue
			safety.reserve(self,u,next[2])
			return
		_direct(u,next[0],next[1],next[2],true,next[4] if next.size()>4 else 0)
		if next.size()>3 and next[0] in ["attack","focus"]: u.attack_input=next[3]
		if u.mode=="idle" and next[0] in ["boarding","unloading","farm","deposit"]: continue
		return
	if u.mode=="patrol":
		if u.kind=="villager": u.carrying=true
		if u.has("work_post") or u.has("farm_id"): u.gather_until=elapsed+1.1+float(u.id%7)*0.19
		var previous: Vector2 = u.origin
		u.origin = u.pos
		u.dest = previous
	else:
		u.mode = "idle"
		u.dest = u.pos
		u.target = -1

func _produce(u: Dictionary, dt: float) -> void:
	if u.queue.is_empty():
		if u.kind=="town_center":
			_tc_idle += dt
			u.idle_time = u.get("idle_time",0.0)+dt
			if u.idle_time>_gap_length:
				_gap_length = u.idle_time
				_gap_start = maxf(0.0,elapsed-_gap_length)
				_gap_building = u.id
		return
	if u.kind=="town_center": u.idle_time = 0.0
	u.progress += dt
	if u.progress+0.000001 < queue_seconds(u): return
	if queue_stalled(u):
		u.progress = queue_seconds(u)
		return
	u.progress = 0.0
	var key: String = u.queue.pop_front()
	var trained_by = u.queue_orders.pop_front() if u.has("queue_orders") else null
	if match_run:
		match_run.produced[key] = match_run.count(key)+1
	if key.begins_with("tech_"):
		u["research"] = key
		if key in UNIVERSITY: researched[key]=true
		return
	if units.size() >= 180: return
	var kind := key.trim_prefix("produce_").trim_prefix("train_")
	if kind=="trebuchet": kind="siege"
	var exit_point: Vector2=u.pos+Vector2(0,70)
	if terrain.mixed: exit_point=terrain.spawn_point(kind,exit_point,u.pos,kind in Spec.SHIPS,false)
	var id := _spawn(kind,exit_point)
	units[id].producer = u.id
	if kind in Spec.RAIDERS:
		# Dispatch requires both the unit and its destination. A later rally
		# change supersedes the one that was active when training was queued.
		if u.has("rally_order") and (not trained_by or u.rally_order.time>=trained_by.time):
			trained_by=u.rally_order
		if trained_by:
			units[id].order_time=trained_by.time
			units[id].selected_at_order=trained_by.selected
	u.trained += 1
	if kind=="villager": u.villagers_trained += 1
	_direct(units[id],"move",u.rally + Vector2(_rng.randf_range(-70,70),_rng.randf_range(0,75)),-1,false)

# Sparring partners stay in the field. A failed attempt can always be corrected
# without losing the squad needed for the next objective.
func _spar(u: Dictionary, dt: float) -> bool:
	var bombard: bool=u.kind in Spec.ARMED_SIEGE
	if bombard:
		if not u.enemy and u.mode not in ["focus","attack","hold"]: return false
	elif u.kind not in MILITARY: return false
	var reach := weapon_range(u.kind)
	var best := INF
	var closest := INF
	var target: Dictionary = {}
	for candidate in units:
		if candidate.enemy==u.enemy or candidate.mode in ["sheltered","aboard"] or candidate.hp<=0: continue
		var worker: bool = u.enemy and candidate.kind=="villager" and candidate.mode!="sheltered"
		if not worker and candidate.kind not in Spec.RAIDERS:
			if not u.enemy or candidate.kind not in ["trader","transport_ship","trade_ship","fishing_boat"]: continue
		if candidate.get("withdrawn",false) or candidate.get("ready_at",0.0)>elapsed: continue
		if u.mode=="focus" and candidate.id!=u.target: continue
		var distance: float = candidate.pos.distance_to(u.pos)
		if distance<=reach and Combat.blocked_melee(self,u,candidate): continue
		if bombard and distance<Stats.DATA[u.kind].minimum*Stats.TILE: continue
		if u.enemy and distance>maxf(220,reach): continue
		var score := distance
		if u.enemy:
			# Prefer an exposed low-health target, but a close screen of
			# healthy units can block the chase. Never skip a target in reach.
			if distance>reach: score+=300
			if worker: score+=65
			else: score-=55*(1.0-float(candidate.hp))
		if score < best:
			best = score
			closest = distance
			target = candidate
	if closest>reach:
		if u.enemy:
			if u.has("chase_from") and (target.is_empty() or u.pos.distance_to(u.chase_from)>=155):
				u.erase("chase_from")
				u.disengage_until = elapsed+2.0
			if not target.is_empty() and elapsed>=u.get("disengage_until",0.0):
				if not u.has("chase_from"): u.chase_from = u.pos
				u.dest = target.pos
				# The first step into pursuit may have used this tick for travel.
				if historic or u.get("advanced_at",-1.0)!=elapsed:
					terrain.move(u,u.dest,dt*u.get("speed",pace(u.kind)))
			else:
				u.dest = u.get("waypoint",u.pos)
		elif u.mode=="focus" and not target.is_empty():
			u.dest = target.pos
		return false
	if u.enemy: u.dest=u.pos
	if u.cooldown <= 0:
		# Preserve a visually unique retreat target even after a long pause.
		var minimum := 0.5 if historic and scenario==2 and not target.enemy and target.hp>=0.5 else 0.12
		var profile: Dictionary=Stats.DATA[u.kind]
		var attack_bonus:=0
		var armor_bonus:=0
		if not historic and match_run and profile.attack in ["melee","ranged"]:
			if not u.enemy: attack_bonus=mini(1,match_run.count("tech_upgrade_"+profile.attack+"_damage"))
			elif target.kind in MILITARY: armor_bonus=mini(1,match_run.count("tech_upgrade_"+profile.attack+"_armor"))
		# A broadside lands together. The close-range organ gun spreads
		# shots across its cone, so only one can hit this single target.
		var hits: int = profile.get("burst",1) if u.kind in Spec.WARSHIPS else 1
		var loss:=float(hits*Stats.damage(u.kind,target.kind,attack_bonus+infantry_bonus(u),armor_bonus))/float(max_health(target))
		if historic:
			var counter: bool=target.has("raid_target") and (
				(u.kind=="spearman" and target.kind in ["horseman","knight"]) or
				(u.kind in ["knight","horseman"] and target.kind=="archer") or
				(u.kind=="archer" and target.kind=="spearman"))
			loss=0.12 if counter else 0.06
		if target.enemy and (u.get("ordered",false) or u.has("producer")):
			target.engaged = true
			if action_observer.is_valid() and u.has("order_time"):
				action_observer.call(self,"contact",[u.id,target.id])
		target.hp = maxf(minimum, target.hp-loss)
		u.in_combat_until=elapsed+Support.COMBAT_INTERVAL
		target.in_combat_until=u.in_combat_until
		if u.enemy:
			notify_attack(target.pos)
			if target.kind=="villager": safety.hit(self,target)
		target.flash = 0.18
		if u.kind=="demolition_ship":
			# One detonation. Remove it from the commandable fleet immediately.
			u.hp=0
			u.withdrawn=true
			selected.erase(u.id)
			for group in groups.values(): group.erase(u.id)
			if active().is_empty(): subgroup=""
		# Carry a partial frame to preserve fractional attack periods.
		u.cooldown = 1.45 if historic else float(profile.interval)+(u.cooldown if u.cooldown>=-dt-0.0001 else 0.0)
	return true

func move_unit(u: Dictionary, dest: Vector2, distance: float) -> bool:
	if u.has("emplacement") and not SiegeTiming.mobile(self,u): return false
	return terrain.move(u,dest,distance)

func _simulate(dt: float) -> void:
	if blocked(): blocked_seconds += dt
	if match_run: match_run.advance(self,dt)
	if lethal:
		Spacing.march_speeds(self)
		Combat.prepare(self,dt)
	for i in units.size():
		var u: Dictionary = units[i]
		if u.mode=="aboard": continue
		if u.hp<=0 or u.get("withdrawn",false) or u.get("ready_at",0.0)>elapsed: continue
		u.flash = maxf(0.0,u.flash-dt)
		if u.kind in BUILDINGS:
			if not u.enemy: _produce(u,dt)
			if u.kind=="dock": safety.repair_ships(self,u,dt)
			Combat.building(self,u)
			continue
		if u.kind=="villager" and not u.enemy: WorkerOrders.step(self,u)
		if u.has("resume_job"):
			if u.kind=="villager": worker_seconds_lost += dt
			if is_sheltered(u): continue
			if u.mode=="idle" and elapsed>=u.resume_at: safety.arrive(self,u)
		u.cooldown -= dt
		if lethal and u.get("stunned_until",0.0)>elapsed: continue
		if u.mode in ["loading","boarding","unloading"]: continue
		if lethal and u.mode=="ground":
			Combat.fire_ground(self,u,dt)
			continue
		if u.mode=="focus" and u.target>=0:
			if units[u.target].get("withdrawn",false):
				_arrive(u)
				continue
			if Combat.awaiting_target(self,u,dt): continue
		if u.kind in ["monk","villager"] and Support.step(self,u,dt): continue
		if lethal:
			if Combat.step(self,u,dt): continue
		elif u.mode!="move" and _spar(u,dt): continue
		if u.get("engaging",false): continue
		if u.enemy or u.mode in ["idle","hold"]: continue
		if u.mode=="patrol" and elapsed<u.get("gather_until",0.0): continue
		if move_unit(u,u.dest,u.get("march_speed",pace(u.kind))*dt): _arrive(u)
	if lethal: preload("res://src/separation.gd").resolve(self,dt)
	Transport.tick(self,dt)
	if not projectiles.is_empty(): Projectiles.resolve(self)
	if lethal and (not volleys.is_empty() or not impacts.is_empty()): Volley.resolve(self)
	if match_run:
		match_run.update(self,dt)
		return
	var g: Dictionary = _current_goal()
	if g.type=="reach" and g.get("sent",false):
		var middle := Vector2.ZERO
		for id in g.ids:
			if units[id].pos.distance_to(mark)>210: return
			middle += units[id].pos
		if (middle / g.ids.size()).distance_to(mark)>100: return
		if mark in sites and units[g.ids[0]].kind=="monk":
			_sites_held.append(mark)
		_pass()

func tick(dt:float) -> void:
	if finished: return
	_frames += dt
	while _frames + 0.000001 >= 1.0/30 and not finished:
		_frames -= 1.0/30
		elapsed += 1.0/30
		if elapsed > _feedback_until: feedback = ""
		_simulate(1.0/30)
