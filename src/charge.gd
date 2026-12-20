extends RefCounted
## Short, automatic cavalry approaches in Live combat. All timers use the
## simulation clock and all distances use the same tile scale as weapons.
const Stats = preload("res://src/combat_stats.gd")
const Spec = preload("res://src/scenario_spec.gd")
const MIN_RUN := 1.5 * Stats.TILE
const START := 4.0 * Stats.TILE
const STRIKE := 0.7 * Stats.TILE
const SPEED := 1.2
const DURATION := 3.0
const BRACE_ALERT := 1.8 * Stats.TILE
const BRACE_WIDTH := 0.45 * Stats.TILE
const BRACE_REACH := 0.92 * Stats.TILE
const BRACE_SETUP := 0.2
const BRACE_COOLDOWN := 0.25
const STUN := 1.5

static func _finish(s, u: Dictionary, contact: bool) -> void:
	u.charging=false
	# A feint spends no lance hit. Limit repeated dashes by requiring a
	# brief reset and a fresh run-up before starting again.
	var recovery := 15.0 if u.kind=="knight" else 10.0
	u.charge_ready=s.elapsed+(recovery if contact else 0.5)

static func approach(s, u: Dictionary, target: Dictionary) -> bool:
	var active: bool=u.get("charging",false)
	if target.is_empty() or target.kind in Spec.BUILDINGS or target.kind in Spec.SHIPS or not s.terrain.can_step(u.pos,target.pos):
		if active: _finish(s,u,false)
		return false
	var d: float=u.pos.distance_to(target.pos)
	var heading: Vector2=u.pos.direction_to(target.pos)
	if active:
		# An order to chase another target, or a sharp turn around the rider,
		# cannot redirect an already lowered lance.
		if target.id!=u.charge_target or s.elapsed>=u.charge_end or heading.dot(u.charge_direction)<0.5:
			_finish(s,u,false)
			return false
	else:
		if d<MIN_RUN or d>START or u.cooldown>0 or s.elapsed<u.get("charge_ready",0.0): return false
		# Lowering the lance replaces any uncommitted regular attack.
		u.erase("aim")
		u.charging=true
		u.charge_target=target.id
		u.charge_started=s.elapsed
		u.charge_heading=heading
		u.charge_target_start=target.pos
		u.charge_end=s.elapsed+DURATION
	u.charge_direction=heading
	return true

static func impact(s, u: Dictionary, target: Dictionary) -> int:
	if not u.get("charging",false) or u.charge_target!=target.id: return 0
	_finish(s,u,true)
	# Veteran horsemen use their ordinary spear, including its class bonuses.
	return 12 if u.kind=="knight" else 0

static func _release(s, spear: Dictionary) -> void:
	if not spear.get("braced",false): return
	spear.braced=false
	spear.brace_ready=s.elapsed+BRACE_COOLDOWN

# Detect an incoming lane rather than just proximity. An escort can
# intercept a run aimed at the archers behind it, but a spear behind
# those archers or well off to the side cannot stop the charge.
static func _incoming(s, spear: Dictionary, riders: Array) -> Dictionary:
	var closest:=BRACE_ALERT
	var chosen: Dictionary={}
	for rider in riders:
		if rider.enemy==spear.enemy or not rider.charging: continue
		var gap: Vector2=spear.pos-rider.pos
		if gap.length_squared()>closest*closest: continue
		var ahead: float=gap.dot(rider.charge_direction)
		if ahead<=0 or ahead>rider.pos.distance_to(s.units[rider.charge_target].pos)+1.0: continue
		if absf(gap.cross(rider.charge_direction))>BRACE_WIDTH: continue
		if not s.terrain.can_step(spear.pos,rider.pos): continue
		closest=gap.length()
		chosen=rider
	return chosen

# Returns the intercepted unit for the combat system to apply ordinary
# melee damage and contact credit. The spear and mount are both stopped.
static func brace(s, spear: Dictionary, riders: Array) -> Dictionary:
	if spear.mode not in ["idle","hold","attack","patrol"] or s.elapsed<spear.get("brace_ready",0.0):
		_release(s,spear)
		return {}
	var rider:=_incoming(s,spear,riders)
	if rider.is_empty():
		_release(s,spear)
		return {}
	var facing: Vector2=spear.pos.direction_to(rider.pos)
	if not spear.get("braced",false) or spear.brace_direction.dot(facing)<0.5:
		# Raising the spear takes priority over a swing at another unit.
		spear.erase("aim")
		spear.brace_at=s.elapsed+BRACE_SETUP
		spear.brace_direction=facing
		spear.braced=true
	if s.elapsed+0.00001<spear.brace_at or spear.pos.distance_to(rider.pos)>BRACE_REACH: return {}
	_finish(s,rider,true)
	rider.stunned_until=s.elapsed+STUN
	spear.last_brace_at=s.elapsed
	spear.last_brace_rider=rider.id
	_release(s,spear)
	return rider
