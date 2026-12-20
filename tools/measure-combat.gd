extends SceneTree
## Instrument isolated skirmishes on the gameplay clock. No scenario files
## are constructed, saved or loaded. See research/mechanics-transfer.md.
const Sim = preload("res://src/practice.gd")
const Stats = preload("res://src/combat_stats.gd")
const STEP := 1.0/30
var output: FileAccess
var failed := false

func event(actor: Dictionary, target: Dictionary, distance: float, name: String, tick: int) -> void:
	var row: Dictionary=Stats.DATA[actor.kind]
	var hp:=roundi(target.hp*Stats.DATA[target.kind].hp)
	output.store_csv_line(PackedStringArray([row.source,row.civ,Stats.DATA[target.kind].source,Stats.DATA[target.kind].civ,
		str(distance),name,str(tick),"%.6f"%(tick*STEP),str(hp)]))

func measure(kind: String, victim: String, distance: float) -> void:
	var s:=Sim.new()
	s.lethal=true
	s.windup=true
	s._goal("free","","")
	var origin:=Vector2(1000,1600)
	var u: Dictionary=s.units[s._spawn(kind,origin)]
	var v: Dictionary=s.units[s._spawn(victim,origin+Vector2.RIGHT*distance*Stats.TILE,true)]
	if victim not in s.BUILDINGS: v.mode="hold"
	s.select([u.id])
	s.order(v.pos,v.id)
	event(u,v,distance,"focus",0)
	var fired:=false
	var release_origin:=origin
	var landed:=false
	var moved:=false
	var phase:=""
	for tick in range(1,451):
		var hp: float=v.hp
		s.tick(STEP)
		var current: String=s.SiegeTiming.phase(s,u)
		if current!=phase and current: event(u,v,distance,current.to_lower(),tick)
		phase=current
		if u.get("charge_started",-1.0)==s.elapsed: event(u,v,distance,"charge",tick)
		if u.has("aim") and u.aim.start==s.elapsed: event(u,v,distance,"prepare",tick)
		if not fired and u.cooldown>0:
			fired=true
			release_origin=u.pos
			event(u,v,distance,"release",tick)
			s.order(Vector2(400,1600))
			event(u,v,distance,"withdraw_order",tick)
		elif fired and not moved and u.pos.x<release_origin.x:
			moved=true
			event(u,v,distance,"first_retreat_step",tick)
		if not landed and v.hp<hp:
			landed=true
			event(u,v,distance,"damage",tick)
		if moved and landed: return
	printerr("Incomplete measurement for ",kind," at ",distance," tiles")
	failed=true

func _init() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("Pass a new CSV path after --")
		quit(1)
		return
	var path:=args[0]
	if not path.is_absolute_path(): path=ProjectSettings.globalize_path("res://"+path)
	if FileAccess.file_exists(path):
		printerr("Choose a new output file. Already exists: ",path)
		quit(1)
		return
	output=FileAccess.open(path,FileAccess.WRITE)
	if not output:
		printerr("Cannot write ",path)
		quit(1)
		return
	output.store_csv_line(["attacker","civilization","target","target_civilization","initial_tiles","event","tick","seconds","target_hp"])
	for kind in ["knight","horseman","spearman","manatarms"]:
		measure(kind,"ram",0.25)
	for kind in ["knight","horseman"]: measure(kind,"ram",3.0)
	for kind in ["archer","crossbowman","handcannoneer"]:
		for distance in [1.0,4.0]: measure(kind,"barracks",distance)
	for kind in ["siege","springald","culverin","bombard","ribauldequin","mangonel"]:
		measure(kind,"barracks",3.0 if kind=="ribauldequin" else 6.0)
	output.close()
	if not failed: print("Wrote ",path)
	quit(int(failed))
