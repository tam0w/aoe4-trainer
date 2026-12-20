extends RefCounted
## Data is in tiles, seconds and hit points. Positions use world coordinates,
## and health is stored as a fraction for existing goals and health bars.
const DATA = preload("res://src/aoe_stats.gd").DATA
const TILE := 128.0
const SIEGE := preload("res://src/scenario_spec.gd").SIEGE

static func speeds() -> Dictionary:
	var result := {}
	for key in DATA:
		if DATA[key].speed>0: result[key]=DATA[key].speed*TILE
	return result

static func reach(kind: String) -> float:
	var row: Dictionary = DATA[kind]
	# Point agents have no collision hull. Allow a body width in melee.
	return row.reach*TILE + (20.0 if row.attack=="melee" else 0.0)

static func damage(kind: String, victim: String, attack_bonus:=0, armor_bonus:=0) -> int:
	var attacker: Dictionary=DATA[kind]
	var defender: Dictionary=DATA[victim]
	var hit: int=attacker.damage
	if hit==0: return 0
	for bonus in attacker.bonuses:
		if bonus[0].all(func(tag):return tag in defender.classes): hit+=bonus[1]
	return maxi(1,hit+attack_bonus-defender.armor.get(attacker.attack,0)-armor_bonus)

static func shot(kind: String, raw: float) -> float:
	return maxf(1.0,raw-DATA[kind].armor.get("ranged",0))/float(DATA[kind].hp)
