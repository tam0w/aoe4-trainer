extends RefCounted
## Track the original front line even after control-group edits. A recall
## or a move to a point the front has since left is insufficient.
const NEAR := 2.0 * 128.0

static func update(s,m,g: Dictionary,st: Dictionary,ids: Array,i: int,dt: float) -> void:
	var rules=m.scenario
	if not st.has("front"):
		st.front=[]
		st.starts={}
		for row in rules.design.units.size():
			var placement: Dictionary=rules.design.units[row]
			if not placement.enemy and placement.group==g.slot: st.front.append_array(rules.squads[row])
		for id in ids:
			var p: Vector2=s.units[id].pos
			var nearest:=INF
			for member in st.front: nearest=minf(nearest,p.distance_to(s.units[member].pos))
			st.starts[id]=[p,nearest]
	var problem:=""
	var arrived:=0
	for member in st.front:
		if s.units[member].hp<=0: problem="Lost a soldier on the front line"
	for id in ids:
		var u: Dictionary=s.units[id]
		if u.hp<=0: problem="Lost a reinforcement"
		elif g.get("precise",false) and u.hp+0.00001<rules.design.units[g.subject].hp/100.0:
			problem="A reinforcement took damage"
		if u.mode in ["sheltered","aboard"] or not st.has("sent"): continue
		# The incoming squad has to cover its share of the gap. Bringing
		# the main army back to the deployment point cannot satisfy this.
		var start: Array=st.starts[id]
		if u.pos.distance_to(start[0])<start[1]*0.6: continue
		if st.front.any(func(member):return s.units[member].mode not in ["sheltered","aboard"] and s.units[member].pos.distance_to(u.pos)<=NEAR):
			arrived+=1
	if problem:
		st.feedback=problem
		st.wrong=true
		rules.reason=problem
		return
	var joined: bool=st.get("added",false) and s._same(s.groups.get(g.slot,[]),st.front+ids)
	var covered: bool=not g.has("source") or st.get("covered",false)
	if not covered: st.feedback="Intercept the raiders with the escort"
	elif not st.has("sent"): st.feedback="Send the reinforcements to the front"
	elif not joined: st.feedback="Add the new troops to group %d without replacing it"%g.slot
	else: st.feedback="Keep both squads together for one second"
	st.held=st.held+dt if covered and joined and arrived==ids.size() else 0.0
	m.set_progress(i,(float(arrived)/ids.size()+float(joined)+minf(1,st.held))/3.0)
	if st.held>=0.9999:
		st.time=st.sent
		st.selected=st.sent_selection
		st.feedback=""
		st.done=true
