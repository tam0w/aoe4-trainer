extends RefCounted
## The engine travels packed and deploys in weapon range. A new target
## changes aim, not the carriage. Both timers run on the combat clock.
const Stats = preload("res://src/combat_stats.gd")
const Spec = preload("res://src/scenario_spec.gd")
const EPSILON := 0.000001

# An absent emplacement means the unit can travel. For an interrupted
# transition, reverse only the distance already covered. Repeated orders
# in the same direction leave the deadline intact.
static func _transition(s, u: Dictionary, packing: bool) -> bool:
	var data: Dictionary=Stats.DATA[u.kind]
	var duration: float=data.teardown if packing else data.setup
	if not u.has("emplacement") or u.emplacement.packing!=packing:
		if u.has("emplacement") and s.elapsed+EPSILON<u.emplacement.end:
			var previous: float=data.setup if packing else data.teardown
			var left: float=(u.emplacement.end-s.elapsed)/previous
			duration*=clampf(1.0-left,0.0,1.0)
		u.emplacement={"packing":packing,"start":s.elapsed,"end":s.elapsed+duration}
	return s.elapsed+EPSILON>=u.emplacement.end

# Called only for an eligible target or ground point in firing range.
static func deploy(s, u: Dictionary) -> bool:
	if not s.lethal or u.kind not in Spec.ARMED_SIEGE: return true
	return _transition(s,u,false)

# Called before movement, including pursuit, queued moves and boarding.
# Packing cancels acquisition. Reload and projectiles remain independent.
static func mobile(s, u: Dictionary) -> bool:
	if not s.lethal or not u.has("emplacement"): return true
	u.erase("aim")
	if not _transition(s,u,true): return false
	u.erase("emplacement")
	return true

static func phase(s, u: Dictionary) -> String:
	if not u.has("emplacement") or s.elapsed+EPSILON>=u.emplacement.end: return ""
	return "Packing" if u.emplacement.packing else "Deploying"

static func progress(s, u: Dictionary) -> float:
	if not u.has("emplacement"): return 0.0
	var state: Dictionary=u.emplacement
	if s.elapsed+EPSILON>=state.end: return 1.0
	return clampf((s.elapsed-state.start)/(state.end-state.start),0.0,1.0)
