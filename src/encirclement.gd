extends RefCounted
## Score a pincer on one moving enemy formation. Geometry follows the targets
## so there are no fixed capture areas. These are exercise tolerances.
const MELEE := ["horseman","knight","manatarms","spearman","scout"]
const WINDOW := 2.0
const MAX_DOT := -0.5 # At least 120 degrees between the incoming attacks.
const SUPPORT := 256.0

static func validate(d: Dictionary,g: Dictionary) -> String:
	if not d.get("lethal",false): return "Enable live combat to surround ranged troops."
	var target: Dictionary=d.units[g.subject]
	if not target.enemy or target.kind not in ["archer","crossbowman","handcannoneer"]:
		return "Choose enemy ranged infantry to surround."
	if g.after<0 and target.at+target.get("lead",0)>=g.at+g.limit:
		return "The ranged troops must be attackable before the deadline."
	var count:=0
	for row in d.units:
		if not row.enemy and row.kind in MELEE and (g.after>=0 or row.at<g.at+g.limit):
			count+=row.count
	return "" if count>=2 else "Place at least two friendly melee troops before the deadline."

# Number input events separately. Two selections may attack within one tick.
static func observe(s,st: Dictionary,cmd: String,ids: Array) -> void:
	if cmd not in ["focus","attack"]: return
	if not st.has("wings"): st.wings={}
	st.command_number=st.get("command_number",0)+1
	for id in ids:
		var u: Dictionary=s.units[id]
		if u.kind not in MELEE: continue
		# A queued order can only supply timing after it takes effect.
		# If Shift queued the attack, measure from the preceding waypoint.
		var origin: Vector2=u.pos
		if not u.path.is_empty() and u.path.back()[0]==cmd:
			origin=u.path[-2][1] if u.path.size()>=2 else u.dest
		st.wings[id]={"serial":st.command_number,"at":s.elapsed,"origin":origin,"selected":u.get("last_selected_at",-1.0)}

static func contact(s,st: Dictionary,attacker: Dictionary,enemy: int) -> void:
	if st.get("pincer",false) or not st.get("wings",{}).has(attacker.id): return
	if attacker.mode not in ["focus","attack"]: return
	var order: Dictionary=st.wings[attacker.id]
	if absf(attacker.attack_input.x-order.at)>0.0001: return
	var victim: Dictionary=s.units[enemy]
	var bearing: Vector2=victim.pos.direction_to(attacker.pos)
	if not st.has("contacts"): st.contacts={}
	for other in st.contacts:
		var prev: Dictionary=st.contacts[other]
		if other==attacker.id or prev.order.serial==order.serial or s.elapsed-prev.at>WINDOW: continue
		var ally: Dictionary=s.units[other]
		if ally.hp<=0 or ally.mode in ["aboard","sheltered"]: continue
		# Hits on opposite ends of a line count if the two groups are still
		# fighting together. Attacking two distant stragglers does not.
		var earlier: Dictionary=s.units[prev.enemy]
		if earlier.pos.distance_to(victim.pos)>SUPPORT or ally.pos.distance_to(earlier.pos)>SUPPORT: continue
		if bearing.dot(prev.bearing)>MAX_DOT: continue
		var center: Vector2=earlier.pos.lerp(victim.pos,0.5)
		if center.direction_to(ally.pos).dot(center.direction_to(attacker.pos))>=0.0: continue
		# Kiting or collision separation can carry a straight chase around
		# the back. Both attack orders must originate on opposing flanks.
		if center.direction_to(prev.order.origin).dot(center.direction_to(order.origin))>-0.3: continue
		st.pincer=true
		st.opening=prev.order if prev.order.at<order.at else order
		return
	st.contacts[attacker.id]={"at":s.elapsed,"enemy":enemy,"bearing":bearing,"order":order}

static func update(s,m,st: Dictionary,ids: Array,i: int) -> void:
	if st.get("pincer",false):
		var opens: float=m.tasks[i].opens
		st.time=maxf(0.0,st.opening.at-opens)
		st.selected=st.opening.selected-opens if st.opening.selected>=opens else -1.0
		st.done=true
		st.feedback=""
		m.set_progress(i,1.0)
		return
	var hits: Dictionary=st.get("contacts",{})
	for id in hits.keys():
		if s.elapsed-hits[id].at>WINDOW or s.units[id].hp<=0: hits.erase(id)
	m.set_progress(i,0.0 if hits.is_empty() else 0.5)
	st.feedback="Hit the other side with a separate group" if not hits.is_empty() else "Attack from opposite sides within two seconds"
	if ids.all(func(id):return s.units[id].hp<=0):
		st.wrong=true
		st.feedback="The ranged troops fell before the second flank hit"
		m.scenario.reason=st.feedback
