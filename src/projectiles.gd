extends RefCounted
## Targeted shots follow one unit, unlike a ground volley. Keep release
## data separate from later orders and don't reserve damage before impact.
const Stats = preload("res://src/combat_stats.gd")
# No projectile speeds in the pinned weapon table. Preserve the previous
# visual flight time at full bow range pending retail measurements.
const SPEED := 5.0 * Stats.TILE / 0.24
const EPSILON := 0.000001

static func launch(s, source: Dictionary, target: Dictionary, damage: int, direct: bool, garrison := false) -> void:
	var duration := maxf(1.0/30.0,source.pos.distance_to(target.pos)/SPEED)
	s.projectiles.append({"source":source.id,"target":target.id,"start":s.elapsed,
		"end":s.elapsed+duration,"origin":source.pos,"damage":damage,"direct":direct,
		"garrison":garrison,"ordered":source.get("ordered",false),
		"input":source.get("attack_input",Vector2(-1,-1)),
		"order_time":source.get("order_time",-1.0)})

static func resolve(s) -> void:
	# A closer shot may arrive first. Stable release order breaks exact ties.
	var remaining := []
	var due := []
	for shot in s.projectiles:
		var victim: Dictionary=s.units[shot.target]
		if not s.Combat._available(s,victim): continue
		if shot.end>s.elapsed+EPSILON:
			remaining.append(shot)
			continue
		var at:=due.size()
		while at>0 and due[at-1].end>shot.end: at-=1
		due.insert(at,shot)
	s.projectiles=remaining
	for shot in due:
		var victim: Dictionary=s.units[shot.target]
		if not s.Combat._available(s,victim): continue
		var unit: Dictionary=s.units[shot.source]
		var shooter:=unit.duplicate()
		shooter.pos=shot.origin
		shooter.attack_input=shot.input
		shooter.ordered=shot.ordered
		if shot.order_time>=0: shooter.order_time=shot.order_time
		else: shooter.erase("order_time")
		if shot.garrison: victim.garrison_hit_by=unit.id
		s.Combat._hit(s,shooter,victim,shot.damage,shot.direct)
		unit.in_combat_until=shooter.in_combat_until
		if not unit.enemy:
			unit.last_strike=shooter.last_strike
			unit.strike_origin=shot.origin
