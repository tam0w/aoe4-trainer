extends RefCounted
## A varied withdrawal set starts with the authored pull. Later encounters
## require reading the opponent and the riders' health before giving an order.
static func prepare(source: Dictionary, seed_value: int, attempt: int) -> Dictionary:
	if not source.get("decision",false) or not source.vary or attempt==0: return source
	if source.goals.size()!=1 or source.goals[0].rule!="withdraw": return source
	var d := source.duplicate(true)
	var goal: Dictionary=d.goals[0]
	var riders := []
	var attackers := []
	for i in d.units.size():
		var u: Dictionary=d.units[i]
		if u.at!=0: continue
		if u.enemy: attackers.append(i)
		elif u.kind=="knight": riders.append(i)
	if goal.subject not in riders or attackers.size()!=1 or riders.size()<2: return source
	var rng := RandomNumberGenerator.new()
	# Shuffle a block of four so all four problems occur during a five-attempt set.
	var base: int=(seed_value-attempt*104729)&0x7fffffff
	rng.seed=base+int((attempt-1)/4)
	var pool := ["one","pair","retreat","attack"]
	for i in range(3,0,-1):
		var j := rng.randi_range(0,i)
		var tmp: String=pool[i]
		pool[i]=pool[j]
		pool[j]=tmp
	var choice: String=pool[(attempt-1)%4]
	var enemy: Dictionary=d.units[attackers[0]]
	enemy.kind="spearman" if choice=="retreat" else "archer" if choice=="attack" else "horseman"
	enemy.late=0
	# Two spears against nine knights is an invitation to fight. Give the
	# spear line enough bodies to threaten this particular formation.
	var strength := 0
	var room := 120
	for i in d.units.size():
		if i!=attackers[0]: room-=d.units[i].count+d.units[i].get("extra",0)
	for i in riders:
		strength+=d.units[i].count
		d.units[i].hp=rng.randi_range(72,100)
	if choice=="retreat":
		enemy.count=mini(room,mini(16,strength+2))
		enemy.extra=0
	elif choice=="attack":
		enemy.count=mini(room,clampi(ceili(strength*0.6),2,6))
		enemy.extra=0
	# A changed opponent must also move at the speed of that unit type.
	enemy.speed=0
	goal._dispatch="decision"
	goal._choice=choice
	goal.title="Decide which knights to pull back"
	goal.hint="Pull injured riders clear. With healthy knights, retreat from spearmen or attack archers."
	if choice=="attack": goal.limit=maxi(12,goal.limit)
	d.title="Controlling knights"
	return d

static func _open(rules,s,g,st) -> void:
	var riders := []
	st.foes=[]
	st.origins={}
	st.sent={}
	for u in s.units:
		if u.enemy:
			st.foes.append(u.id)
		elif u.kind=="knight":
			riders.append(u.id)
			st.origins[u.id]=u.pos
	st.riders=riders
	st.required=riders.duplicate()
	if g._choice in ["one","pair"]:
		st.required=[]
		for n in (2 if g._choice=="pair" else 1):
			var id: int=riders[rules.rng.randi_range(0,riders.size()-1)]
			# Choose without replacement, including riders inside a formation.
			while id in st.required: id=riders[(riders.find(id)+1)%riders.size()]
			st.required.append(id)
			s.units[id].hp=0.24
	st.corrections=0
	st.feedback=""

static func observe(_rules,s,g,st,cmd,ids,when) -> void:
	if not st.has("required") or ids.is_empty(): return
	var eligible: bool=ids.all(func(id): return id in st.required)
	if cmd=="select":
		if eligible and st.selected<0: st.selected=when
		return
	if cmd not in ["move","attack","focus","patrol"]: return
	var attacking: bool=g._choice=="attack"
	var valid: bool=eligible and ((cmd in ["attack","focus"]) if attacking else cmd=="move")
	if valid:
		for id in ids:
			var u: Dictionary=s.units[id]
			var threat: Vector2=s.units[st.foes[0]].pos
			if (u.order_point-u.pos).dot(threat-u.pos)*(1 if attacking else -1)<=0:
				valid=false
				break
	if not valid:
		st.corrections+=1
		st.feedback=_advice(g._choice)
		for id in ids: st.sent.erase(id)
		if st.sent.is_empty(): st.time=-1.0
		return
	for id in ids: st.sent[id]=true
	if st.time<0: st.time=when

static func _advice(choice: String) -> String:
	match choice:
		"attack": return "Attack the archers with the healthy knights"
		"retreat": return "Pull all knights away from the spearmen"
		"pair": return "Pull both injured knights clear"
	return "Pull only the injured knight clear"

static func update(rules,s,m,g,st,i,dt) -> void:
	if not st.has("required"): _open(rules,s,g,st)
	var ready := 0
	for id in st.required:
		if not st.sent.has(id): continue
		var u: Dictionary=s.units[id]
		if g._choice=="attack":
			if u.pos.distance_to(st.origins[id])>=90: ready+=1
		elif u.pos.distance_to(st.origins[id])>220 and m.near(s,u.pos,225,s.MILITARY,true).is_empty():
			ready+=1
	var ok: bool=ready==st.required.size()
	if g._choice=="attack": ok=ok and m.has_routed(s,st.foes) and st.foes.any(func(id): return s.units[id].get("engaged",false))
	if g._choice in ["one","pair"]:
		ok=ok and st.riders.all(func(id): return id in st.required or s.units[id].pos.distance_to(st.origins[id])<220)
	st.held=st.held+dt if ok else 0.0
	m.set_progress(i,float(ready)/st.required.size())
	st.done=st.held>=0.49
	if not st.done and m.now+0.00001>=m.tasks[i].due:
		st.feedback=_advice(g._choice)
		rules.reason=st.feedback
