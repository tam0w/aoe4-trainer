extends SceneTree
## Exercise the editor roster through free practice, without an authored mission.
const Sim = preload("res://src/practice.gd")
const Spec = preload("res://src/scenario_spec.gd")
const Stats = preload("res://src/combat_stats.gd")
const Keys = preload("res://src/bindings.gd")
const Field = preload("res://src/battlefield.gd")
const Bar = preload("res://src/production_bar.gd")
var s := Sim.new()
var keys := Keys.new()
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",message)

func reset() -> void:
	s.setup(8,1)
	s.units.clear()
	s.groups.clear()
	s.select([])
	s.match_training=true
	s.historic=false

func _init() -> void:
	# Catch a missing stat row, sprite, queue command or producer before
	# any imported or newly exported editor file can hit it.
	check(Spec.PEOPLE.size()==26,"all generic unit types")
	check(Field.VEHICLES.size()<=16,"portrait space in atlas")
	for kind in Spec.PEOPLE:
		check(Spec.PEOPLE.count(kind)==1,"one entry for "+kind)
		check((kind in Field.VEHICLES)!=(kind in Field.ACTORS),"unique artwork path "+kind)
		check(Stats.DATA[kind].hp>0 and Stats.DATA[kind].speed>0,"mobility "+kind)
		if kind=="siege_tower": continue
		var cmd: String = "produce_trebuchet" if kind=="siege" else "produce_"+kind
		if not cmd in Sim.TRAIN: cmd="train_"+kind
		check(cmd in Sim.TRAIN and cmd in Spec.PRODUCTS,"available to production goals "+kind)
		if cmd not in Sim.TRAIN: continue
		var producer: String=Sim.TRAIN[cmd]
		reset()
		s._spawn(producer,s.HOME)
		s.command(s.BUILDING_KEYS[producer])
		check(s.context()==producer,"select "+producer)
		check(producer in Bar.LABELS,"global queue "+producer)
		var chord: String = keys.entries[cmd][0]
		check(keys.resolve(chord,s.context())==cmd,"default hotkey "+cmd)
		s.command(cmd)
		check(s.queue_seconds(s.units[0])==Stats.DATA[kind].seconds,"duration "+kind)
		s.tick(Stats.DATA[kind].seconds+0.1)
		check(s.units.size()==2 and s.units.back().kind==kind,"train "+kind)
	selections()
	weapons()
	profiles()
	print("Generic roster: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func selections() -> void:
	reset()
	for kind in Spec.PEOPLE: s._spawn(kind,s.HOME)
	for key in ["pick_all_siege","pick_all_naval_military","pick_all_idle_naval_military","pick_all_trade_ships","pick_all_traders"]:
		var expected: Array = Spec.WARSHIPS
		match key:
			"pick_all_siege": expected=Spec.SIEGE
			"pick_all_trade_ships": expected=["trade_ship"]
			"pick_all_traders": expected=["trader"]
		s.command(key)
		check(s.selected.size()==expected.size() and s.selected.all(func(id):return s.units[id].kind in expected),key)
	s.command("pick_all_military")
	check(s.selected.size()==Spec.LAND_ARMY.size()-1+Spec.SIEGE.size(),"land military excludes scout, traders and ships")
	s.command("pick_next_idle_naval_military")
	var first: int=s.selected[0]
	s.order(s.EAST)
	s.command("pick_all_idle_naval_military")
	check(s.selected.size()==3 and first not in s.selected,"moving warship excluded from idle fleet")
	reset()
	s._spawn("villager",s.HOME)
	s.command("pick_all_villagers")
	s.command("select_inline_menu_1")
	s.command("build_dock")
	s.order(s.HOME+Vector2(160,0))
	check(s.units.size()==1,"dock requires water")
	s.terrain.setup({"terrain":"mixed","water":[{"x":1060,"y":0,"w":3140,"h":4200}]})
	s.order(s.HOME+Vector2(160,0))
	check(s.units.back().kind=="dock","dock build command")
	s.command("pick_next_dock")
	check(s.context()=="dock","cycle docks")

func weapons() -> void:
	check(Stats.damage("hulk","galley")==79,"springald ship bonus against archer ship")
	check(Stats.damage("galley","demolition_ship")==24,"archer ship bonus against incendiary ship")
	check(Stats.damage("demolition_ship","hulk")==395,"incendiary ship bonus against massive ships")
	for kind in Spec.ARMED_SIEGE + Spec.WARSHIPS:
		reset()
		s._spawn(kind,s.HOME)
		var enemy:=s._spawn("hulk",s.HOME+Vector2(s.weapon_range(kind)-1,0),true)
		s.select([0])
		s.command("hkgroup_set1")
		s.order(s.units[enemy].pos,enemy)
		s.tick(1.0/30)
		check(s.units[enemy].hp<1.0,"can attack "+kind)
		if kind=="demolition_ship":
			check(s.units[0].hp==0 and s.selected.is_empty() and s.groups[1].is_empty(),"detonation removes ship from fleet")
			s.command("pick_all_naval_military")
			check(s.selected.is_empty(),"spent ship remains unselectable")
	reset()
	s._spawn("bombard",s.HOME)
	var close:=s._spawn("spearman",s.HOME+Vector2(100,0),true)
	s.select([0])
	s.order(s.units[close].pos,close)
	s.tick(0.1)
	check(s.units[close].hp==1.0,"bombard has minimum range")

func profiles() -> void:
	var path:="res://.tools/Titus.rkp"
	if not FileAccess.file_exists(path): return
	var sample:=FileAccess.get_file_as_string(path)
	check(keys.import_text(sample)=="","grid profile")
	check(keys.resolve("Shift+S","none")=="pick_all_siege_workshop","import workshop shortcut")
	check(keys.resolve("Shift+M","none")=="pick_all_monastery","import monastery shortcut")
	check(keys.resolve("M","none")=="pick_all_market","import market shortcut")
	check(keys.resolve("Ctrl+Shift+D","none")=="pick_all_naval_military","import military fleet shortcut")
	check(keys.import_text(sample.replace("fullyRemappable = false","fullyRemappable = true"))=="","named profile")
	for cmd in ["produce_fishing_boat","produce_trade_ship","produce_transport_ship","produce_galley","produce_hulk","produce_carrack","produce_demolition_ship","produce_trader","produce_springald","produce_ram","build_dock"]:
		check(not keys.entries[cmd].is_empty(),"named hotkey "+cmd)
