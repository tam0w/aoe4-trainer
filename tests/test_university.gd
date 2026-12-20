extends SceneTree
const Sim=preload("res://src/practice.gd")
const Bindings=preload("res://src/bindings.gd")
const Bar=preload("res://src/production_bar.gd")
const Spec=preload("res://src/scenario_spec.gd")
const Solo=preload("res://src/isolate.gd")
const KEYS={"Q":"tech_upgrade_elite_army_tactics","E":"tech_upgrade_biology","R":"tech_upgrade_siege_works","S":"tech_upgrade_court_architects"}
var s:=Sim.new()
var binds:=Bindings.new()
var checks:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	printerr("FAIL ",label)

func university() -> Dictionary:
	return s.units[s._spawn("university",Vector2(420,1700))]

func reset() -> void:
	s=Sim.new()
	s.lethal=true
	s._goal("free","","")
	university()

func profiles() -> void:
	for key in KEYS:
		var cmd: String=KEYS[key]
		check(binds.resolve(key,"university")==cmd,"grid "+cmd)
		check(cmd in Sim.UNIVERSITY and cmd in Spec.PRODUCTS and Sim.TRAIN[cmd]=="university","editor registration "+cmd)
	check(Spec.PRODUCTS.slice(-4)==["tech_upgrade_melee_damage","tech_upgrade_melee_armor","tech_upgrade_ranged_damage","tech_upgrade_ranged_armor"],"blacksmith priority list")
	var file:="res://.tools/Titus.rkp"
	if not FileAccess.file_exists(file): return
	var source:=FileAccess.get_file_as_string(file)
	for profile in [source,source.replace("fullyRemappable = false","fullyRemappable = true")]:
		check(binds.import_text(profile)=="","profile imports")
		for key in KEYS:
			check(binds.resolve(key,"university")==KEYS[key],"imported "+KEYS[key])
	binds=Bindings.new()

func design() -> void:
	for key in KEYS:
		var g:=Spec.goal("produce","Complete research",0,110)
		g.key=KEYS[key]
		var d:=Spec.create("University fixture","",[Spec.unit("university",700,1400)],[g])
		d.match_training=true
		check(Spec.validate(d)=="" and Solo.extract(d,0).goals[0].key==g.key,"portable research "+key)
		s.setup(17,1,true,d)
		s.command("pick_all_university")
		check(s.context()=="university","selection")
		s.command(binds.resolve(key,s.context()))
		check(s.queue_seconds(s.units[0])==90,"reference time")
		s.tick(89.9)
		check(not s.finished and s.researched.is_empty(),"completion required")
		s.tick(0.2)
		check(s.finished and not s.mistakes and g.key in s.researched,"goal and effect")
		g.count=2
		check(Spec.validate(d)!="","multiple copies rejected")
	s.setup(8,5)
	check(s.researched.is_empty(),"new round resets research")

func queues() -> void:
	reset()
	var second:=university()
	var bar:=Bar.new()
	s.select([0])
	s.command(KEYS.E,true)
	s.select([second.id])
	s.command(KEYS.E)
	check(s.units[0].queue==[KEYS.E] and second.queue.is_empty(),"one research at a time across buildings")
	check(bar.entries(s).size()==1 and bar.entries(s)[0].item==KEYS.E,"visible in global queue")
	s.tick(2.0)
	s.cancel_queued(0)
	check(bar.entries(s).is_empty() and s.researched.is_empty(),"cancellation removes progress")
	s.command(KEYS.E)
	s.tick(4)
	check(KEYS.E in s.researched,"canceled research can be restarted")
	s.select([0])
	s.command(KEYS.E)
	check(s.units[0].queue.is_empty(),"completed research cannot stack")

func effects() -> void:
	reset()
	var rider: Dictionary=s.units[s._spawn("knight",Vector2(1900,1700))]
	rider.hp=0.5
	var infantry: Dictionary=s.units[s._spawn("spearman",Vector2(2900,1700))]
	var siege: Dictionary=s.units[s._spawn("ram",Vector2(1400,1700))]
	s.select([0])
	for cmd in KEYS.values(): s.command(cmd)
	s.tick(3.9)
	check(s.max_health(infantry)==110 and s.infantry_bonus(infantry)==0,"no early effect")
	s.tick(0.2)
	check(s.max_health(infantry)==127 and s.infantry_bonus(infantry)==1 and s.max_health(rider)==230,"tactics buffs melee infantry")
	s.tick(4)
	check(s.max_health(rider)==288 and rider.hp==0.5,"biology preserves injury ratio")
	s.tick(4)
	check(s.max_health(siege)==492,"siege works buffs ram")
	s.tick(4)
	check(s.max_health(s.units[0])==2730,"court architects buffs university")
	check(s.max_health(university())==2730,"new buildings inherit upgrade")
	var enemy: Dictionary=s.units[s._spawn("knight",Vector2(2940,1700),true)]
	check(s.max_health(enemy)==230,"opponent unaffected")
	s.tick(0.1)
	check(enemy.hp==1 and infantry.hp==1,"upgraded units still need to finish their swings")
	s.tick(0.5)
	check(is_equal_approx(enemy.hp,1.0-29.0/230.0),"tactics applies before counter bonus and armor")
	check(is_equal_approx(infantry.hp,1.0-24.0/127.0),"live damage uses upgraded health")
	var monk: Dictionary=s.units[s._spawn("monk",Vector2(1840,1700))]
	s.tick(1)
	check(is_equal_approx(rider.hp,0.5+7.0/288.0) and monk.mode=="idle","upgraded health applies to healing")

func _init() -> void:
	profiles()
	design()
	queues()
	effects()
	print("University: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
