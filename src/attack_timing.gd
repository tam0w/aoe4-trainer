extends RefCounted
## AoE4 World's pinned 17.1.12388 weapon data gives these four weapons
## 0.25 s of aim, already included in each attack interval.
const AIM := 0.25
const WEAPONS := ["archer","crossbowman","handcannoneer","mangonel"]
const STEP := 1.0/30.0
const EPSILON := 0.000001

# Combat only calls ready() for a valid target in range. Missing one tick
# (movement, stun, garrison, lost target) breaks aim without resetting reload.
static func aiming(s, u: Dictionary) -> bool:
	if not s.windup or not u.has("aim"): return false
	# The first in-range tick after reload must be allowed to choose a
	# fresh target before we lock the aim.
	return u.aim.last+STEP+EPSILON>=s.elapsed and u.aim.start<=u.aim.last+EPSILON

static func progress(s, u: Dictionary) -> float:
	if not aiming(s,u): return 0.0
	return clampf((s.elapsed-u.aim.start)/AIM,0.0,1.0)

# -1 denotes an Attack Ground point. Reissuing the same order is harmless.
static func ready(s, u: Dictionary, target: int, dt: float) -> bool:
	if not s.windup or u.kind not in WEAPONS: return u.cooldown<=0
	var point: Vector2=u.dest if target<0 else Vector2.ZERO
	if not u.has("aim") or u.aim.last+dt+EPSILON<s.elapsed or u.aim.target!=target or u.aim.point!=point:
		# Start the next aim at the end of the reload. Once loaded, a new
		# target still takes a full aim, even if we waited a long time.
		u.aim={"target":target,"point":point,"start":s.elapsed+maxf(0.0,u.cooldown-AIM)}
	u.aim.last=s.elapsed
	var remaining: float=u.aim.start+AIM-s.elapsed
	if remaining>EPSILON or u.cooldown>EPSILON: return false
	# Keep the sub-tick fraction when the caller installs the new cooldown.
	u.cooldown=minf(0.0,remaining)
	u.erase("aim")
	return true
