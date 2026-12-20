extends SceneTree
## Isolated launch and impact checks through the normal simulation.
const Sim = preload("res://src/practice.gd")
var s := Sim.new()
var checks:=0
var failures:=0

func check(value: bool, label: String) -> void:
	checks+=1
	if value: return
	failures+=1
	printerr("FAIL ",label," at ",s.elapsed)

func reset() -> void:
	s=Sim.new()
	s.lethal=true
	s.windup=true
	s._goal("free","","")

func add(kind: String, x: float, enemy:=false) -> Dictionary:
	var u: Dictionary=s.units[s._spawn(kind,Vector2(x,1600),enemy)]
	if kind not in s.BUILDINGS: u.mode="hold"
	return u

func focus(u: Dictionary,v: Dictionary) -> void:
	s.select([u.id])
	s.order(v.pos,v.id)

func flight() -> void:
	for kind in ["archer","crossbowman","handcannoneer"]:
		reset()
		var bow:=add(kind,1000)
		var target:=add("spearman",1450,true)
		var other:=add("spearman",1400,true)
		focus(bow,target)
		s.tick(0.30)
		check(target.hp==1 and s.projectiles.size()==1 and not target.has("last_hit_at"),kind+" launch has no impact")
		focus(bow,other)
		target.pos.y+=20
		s.Combat._kill(s,bow)
		s.tick(0.2)
		check(target.hp<1 and other.hp==1 and s.projectiles.is_empty(),kind+" tracks target after retarget or death")
		check(target.get("focus_hit_by",-1)==bow.id and bow.strike_origin==Vector2(1000,1600),kind+" remembers original order and origin")
		check(target.last_hit_at>bow.released_at,kind+" credit time is impact")

func assignment() -> void:
	reset()
	var archer:=add("archer",1000)
	var victim:=add("spearman",1600,true)
	s.tick(0.3)
	focus(archer,victim)
	s.tick(0.3)
	check(victim.hp<1 and not victim.has("focus_hit_by") and not victim.get("engaged",false),"later command cannot claim automatic hit")
	reset()
	archer=add("archer",1000)
	victim=add("spearman",1600,true)
	var closer:=add("archer",1450)
	victim.hp=0.01
	focus(archer,victim)
	focus(closer,victim)
	s.tick(0.3)
	check(s.projectiles.size()==2 and victim.hp>0,"both shots commit before lethal damage")
	s.tick(0.1)
	check(victim.hp==0 and victim.last_hit_by==closer.id,"later shooter lands first at shorter range")
	s.tick(0.3)
	check(victim.last_hit_by==closer.id and not archer.has("last_strike"),"overkill earns no extra credit")

func protection() -> void:
	for mode in ["sheltered","aboard"]:
		reset()
		var victim:=add("villager",1500)
		add("archer",1000,true)
		s.tick(0.3)
		check(s.projectiles.size()==1,"enemy launch")
		victim.mode=mode
		s.Projectiles.resolve(s)
		victim.mode="hold"
		s.tick(0.3)
		check(victim.hp==1 and s.projectiles.is_empty(),"shot discarded when "+mode)
	reset()
	var post:=add("outpost",1000)
	post.occupants=2
	var attacker:=add("spearman",1600,true)
	s.tick(0.1)
	check(attacker.hp==1 and not attacker.has("garrison_hit_by") and s.projectiles.size()==1,"garrison credit waits for impact")
	post.occupants=0
	s.tick(0.3)
	check(attacker.hp<1 and attacker.garrison_hit_by==post.id,"unloading cannot recall an arrow")
	reset()
	add("archer",1000)
	add("spearman",1600,true)
	s.tick(0.3)
	s.setup(8,7)
	check(s.projectiles.is_empty(),"restarting clears airborne shots")

func frame_rates() -> void:
	# Rendering cadence must not change a hit or consume a reload tick.
	for kind in ["archer","knight","siege"]:
		var first: Array=[]
		for hz in [30,60,144,20]:
			reset()
			var unit:=add(kind,1000)
			var target:=add("ram" if kind=="knight" else "barracks",1050 if kind=="knight" else 1550,true)
			focus(unit,target)
			var samples: Array=[]
			for second in 8:
				for frame in hz: s.tick(1.0/hz)
				samples.append([unit.get("last_strike",-1),unit.cooldown,target.hp,s.projectiles.size()])
			check(target.hp<1,kind+" deals damage at %d Hz"%hz)
			if first.is_empty(): first=samples
			else: check(first==samples,kind+" consistent damage and cadence at %d Hz"%hz)

func _init() -> void:
	flight()
	assignment()
	protection()
	frame_rates()
	print("Projectiles: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
