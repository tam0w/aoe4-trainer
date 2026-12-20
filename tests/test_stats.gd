extends SceneTree
const Sim=preload("res://src/practice.gd")
const Spec=preload("res://src/scenario_spec.gd")
const Stats=preload("res://src/combat_stats.gd")
const Solo=preload("res://src/isolate.gd")
var checks:=0
var failures:=0
var s:=Sim.new()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		failures+=1

func game(rows: Array) -> Dictionary:
	return Spec.create("Practice","",rows,[Spec.goal("attack","Attack",0,120)])

func _init() -> void:
	for kind in Spec.PEOPLE:
		check(Stats.DATA[kind].hp>0 and s.SPEED[kind]>0,kind+" has a profile")
		var d:=game([Spec.unit(kind,500,2100)])
		s.setup(17,5,true,d)
		s.select([0])
		s.order(Vector2(2000,2100))
		s.tick(1)
		check(absf(s.units[0].pos.x-500-s.SPEED[kind])<0.01,kind+" distance per second")
	for kind in Spec.ARMY:
		var wave:=Spec.unit(kind,2700,2100)
		wave.merge({"enemy":true,"tx":500},true)
		var d:=game([Spec.unit("spearman",500,2100),wave])
		s.setup(17,2,true,d)
		s.tick(1.0)
		check(absf(2700-s.units[1].pos.x-s.SPEED[kind])<0.015,kind+" same enemy pace")
	check(s.SPEED.knight==208 and s.SPEED.horseman==240 and s.SPEED.villager==144,"128 world units per tile")
	check(Stats.damage("spearman","knight")==28,"cavalry bonus and armor")
	check(Stats.damage("horseman","archer")==22,"ranged bonus")
	check(Stats.damage("crossbowman","knight")==17,"heavy bonus")
	check(Stats.damage("archer","spearman")==14,"light melee infantry bonus")
	check(Stats.damage("archer","knight")==3,"ranged armor")
	check(Stats.damage("scout","knight")==1,"minimum hit")
	check(Stats.damage("handcannoneer","knight")==34,"gunpowder hit")
	var wave:=Spec.unit("knight",1100,2100)
	wave.merge({"enemy":true,"tx":500},true)
	var d:=game([Spec.unit("archer",500,2100),wave])
	s.setup(17,7,true,d)
	s.tick(0.1)
	check(is_equal_approx(s.units[1].hp,1.0-3.0/230.0),"fractional knight HP after one arrow")
	s.tick(1.5)
	check(is_equal_approx(s.units[1].hp,1.0-3.0/230.0),"archer reloading")
	s.tick(0.1)
	check(is_equal_approx(s.units[1].hp,1.0-6.0/230.0),"archer fires again")
	wave.speed=70
	wave.lead=1
	s.setup(17,7,true,d)
	s.tick(0.8)
	check(s.units[1].pos.x==1100 and s.units[1].hp==1.0,"warning precedes engagement")
	s.tick(1.2)
	check(absf(s.units[1].pos.x-1030)<3,"explicit speed override")
	wave.speed=0
	wave.lead=0
	s.setup(17,7,true,game([Spec.unit("villager",960,2100),wave]))
	s.tick(1.0/30)
	check(s.units[1].pos.x>=1100-s.SPEED.knight/30.0-0.001,"chase does not move twice")
	for cmd in ["produce_crossbowman","produce_handcannoneer","produce_monk","produce_mangonel","produce_ram","produce_trebuchet","produce_knight","train_villager"]:
		var kind: String=cmd.trim_prefix("produce_").trim_prefix("train_")
		if kind=="trebuchet": kind="siege"
		var producer: String=s.TRAIN[cmd]
		var g:=Spec.goal("produce","Train",0,80)
		g.key=cmd
		d=Spec.create("Test","",[Spec.unit(producer,900,2100)],[g])
		d.match_training=true
		check(Spec.validate(d)=="" and Solo.extract(d,0).match_training,"portable timing "+kind)
		s.setup(17,7,true,d)
		s.command(s.BUILDING_KEYS[producer])
		s.command(cmd)
		check(s.units[0].queue==[cmd] and s.queue_seconds(s.units[0])==Stats.DATA[kind].seconds,"queue "+kind)
		s.tick(Stats.DATA[kind].seconds-0.1)
		check(not s.finished,"training time "+kind)
		s.tick(0.2)
		check(s.finished and s.units.back().kind==kind and s.mistakes==0,"trained "+kind)
	for kind in ["monastery","siege_workshop","university","keep"]:
		d=Spec.create("Build","",[Spec.unit("villager",500,2100)],[Spec.goal("build","Build")])
		d.goals[0].key=kind
		check(Spec.validate(d)=="","validate "+kind)
		s.setup(17,1,true,d)
		s.command("pick_next_idle_worker")
		s.command("select_inline_menu_4" if kind=="university" else "select_inline_menu_3")
		s.command("build_"+kind)
		s.order(Vector2(900,2100))
		s.tick(0.1)
		check(s.finished and s.units.back().kind==kind and s.mistakes==0,"built "+kind)
	var lib:=preload("res://src/library.gd").new()
	for design in lib.designs.values():
		check(design.units.all(func(row):return not row.enemy or row.speed==0),"rated speed for "+design.title)
	lib.free()
	print("Unit data: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
