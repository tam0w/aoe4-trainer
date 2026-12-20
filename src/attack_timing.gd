extends RefCounted
## Aim and wind-up precede the hit or release. Both durations are already
## included in the attack interval. See research/melee-timing.md.
const Stats = preload("res://src/combat_stats.gd")
const AIM := 0.25
const OPTIONAL_AIM := ["archer","crossbowman","handcannoneer","mangonel"]
const TORCH := 0.75
const STEP := 1.0/30.0
const EPSILON := 0.000001

static func startup(s, u: Dictionary, target := -1) -> float:
	if not s.lethal or u.get("charging",false): return 0.0
	if not s.windup and u.kind in OPTIONAL_AIM: return 0.0
	var profile: Dictionary=Stats.DATA[u.kind]
	if profile.attack=="melee" and target>=0 and s.units[target].kind in s.BUILDINGS:
		return TORCH
	return profile.startup

# Combat only calls ready() for a valid target in range. Missing one tick
# (movement, stun, garrison, lost target) breaks aim without resetting reload.
static func aiming(s, u: Dictionary) -> bool:
	if not u.has("aim"): return false
	# The first in-range tick after reload must be allowed to choose a
	# fresh target before we lock the aim.
	return u.aim.last+STEP+EPSILON>=s.elapsed and u.aim.start<=u.aim.last+EPSILON

static func progress(s, u: Dictionary) -> float:
	if not aiming(s,u): return 0.0
	return clampf((s.elapsed-u.aim.start)/u.aim.duration,0.0,1.0)

# The pursuit allowance applies only after starting a swing inside normal
# melee reach. Otherwise a fleeing unit moving one pixel each tick could
# cancel every swing, even against faster cavalry. Never extend acquisition.
static func pursuit_reach(s, u: Dictionary, victim: Dictionary, reach: float) -> float:
	if not aiming(s,u) or u.aim.target!=victim.id or victim.kind in s.BUILDINGS: return reach
	if Stats.DATA[u.kind].attack!="melee": return reach
	var speed: float=victim.get("speed",s.pace(victim.kind))
	var elapsed:=minf(s.elapsed-u.aim.start,u.aim.duration+STEP)
	return reach+minf(Stats.TILE,speed*elapsed+0.01)

# -1 denotes an Attack Ground point. Reissuing the same order is harmless.
static func ready(s, u: Dictionary, target: int, dt: float) -> bool:
	var duration:=startup(s,u,target)
	if duration<=0:
		u.erase("aim")
		return u.cooldown<=0
	var point: Vector2=u.dest if target<0 else Vector2.ZERO
	if not u.has("aim") or u.aim.last+dt+EPSILON<s.elapsed or u.aim.target!=target or u.aim.point!=point:
		# Start the next aim at the end of the reload. Once loaded, a new
		# target still takes a full aim, even if we waited a long time.
		u.aim={"target":target,"point":point,"duration":duration,"start":s.elapsed+maxf(0.0,u.cooldown-duration)}
	u.aim.last=s.elapsed
	var remaining: float=u.aim.start+duration-s.elapsed
	if remaining>EPSILON or u.cooldown>EPSILON: return false
	# Keep the sub-tick fraction when the caller installs the new cooldown.
	u.cooldown=minf(0.0,remaining)
	u.erase("aim")
	return true
