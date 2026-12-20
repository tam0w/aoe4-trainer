extends RefCounted
## Practice screening an exposed unit. A brace elsewhere in the fight, a
## preemptive retreat or a charge that started before the cue cannot count.
const BAIT := ["archer","crossbowman","handcannoneer","scout"]
const RIDERS := ["knight","horseman"]
const PULL := 64.0 # Half a tile of actual retreat.

static func validate(d: Dictionary,g: Dictionary,target: Dictionary) -> String:
	if not d.get("lethal",false): return "Use live combat to draw a cavalry charge."
	if target.enemy or target.kind not in BAIT: return "Choose your ranged infantry or a scout to draw the charge."
	var screen := false
	var rider := false
	for row in d.units:
		if g.after<0 and row.at+row.get("lead",0)>=g.at+g.limit: continue
		if not row.enemy and row.kind=="spearman": screen=true
		if row.enemy and row.kind in RIDERS: rider=true
	if not screen: return "Add friendly spearmen before the deadline."
	if not rider: return "Add enemy knights or horsemen before the deadline."
	return ""

static func _fail(m,st: Dictionary,reason: String) -> void:
	st.wrong=true
	st.feedback=reason
	m.scenario.reason=reason

static func update(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int,_dt: float) -> void:
	var opens: float=m.tasks[i].opens
	var cue:=opens+0.00001 if g.after>=0 and g.at==0 else opens
	if not st.has("health"): st.health={}
	for id in ids:
		var ally: Dictionary=s.units[id]
		if ally.hp<=0 or ally.hp<st.health.get(id,ally.hp):
			_fail(m,st,"The exposed group took damage")
			return
		st.health[id]=ally.hp
	var active:=false
	for rider in s.units:
		if not rider.enemy or not rider.get("charging",false) or rider.charge_started<cue or rider.charge_target not in ids: continue
		active=true
		var ally: Dictionary=s.units[rider.charge_target]
		var order: float=ally.get("last_move_order",-1.0)
		if order<rider.charge_started or ally.mode!="move": continue
		if st.pulled.has(rider.id) and st.pulled[rider.id].started==rider.charge_started: continue
		# Preserve the first qualifying pull through small course corrections.
		if (ally.order_point-ally.pos).dot(rider.charge_heading)<=0: continue
		st.pulled[rider.id]={"started":rider.charge_started,"order":order,"from":ally.pos}
	for spear in s.units:
		if spear.enemy or spear.kind!="spearman" or spear.get("last_brace_at",-1.0)!=s.elapsed: continue
		var rider: Dictionary=s.units[spear.last_brace_rider]
		if rider.charge_started<cue or rider.charge_target not in ids: continue
		var pull: Dictionary=st.pulled.get(rider.id,{})
		if pull.is_empty() or pull.started!=rider.charge_started:
			_fail(m,st,"Wait for the charge before pulling back")
			return
		var ally: Dictionary=s.units[rider.charge_target]
		var axis: Vector2=rider.charge_heading
		if (ally.pos-pull.from).dot(axis)<PULL or (ally.pos-spear.pos).dot(axis)<=0 or (spear.pos-rider.charge_target_start).dot(axis)<=0:
			_fail(m,st,"Pull the target through the spear line")
			return
		if spear.get("brace_order",-1.0)<cue:
			_fail(m,st,"Give your spearmen a stop or hold order")
			return
		st.time=pull.order-opens
		st.done=true
		st.feedback=""
		m.set_progress(i,1.0)
		return
	if active:
		st.feedback="Pull the target behind your spears now"
		m.set_progress(i,0.5)
	else:
		st.feedback="Hold your spears behind the exposed group and wait for a charge"
		m.set_progress(i,0.0)
