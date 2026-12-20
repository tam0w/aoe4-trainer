extends RefCounted
## Per-objective times start at the cue. An off-screen response is valid,
## so an unseen location is left blank rather than counted as a miss.
static func observe_camera(sim) -> void:
	var m=sim.match_run
	for i in m.current():
		var t: Dictionary=m.tasks[i]
		if t.has("view") or not t.point.is_finite(): continue
		if sim.camera.distance_to(t.point)<400:
			t.view=maxf(0,sim.elapsed-t.opens)

static func record(sim, rows: Array) -> int:
	var m=sim.match_run
	var revised := 0
	for i in rows.size():
		var row: Dictionary=rows[i]
		var st: Dictionary=m.scenario.states[i]
		row.view=m.tasks[i].get("view",-1.0)
		row.selection=st.selected
		row.order=st.time
		if st.has("reaction") and row.state=="done": row.reaction=st.reaction
		if st.has("shots"):
			row.streak=st.amount
			row.required=m.scenario.design.goals[i].count
		if st.has("recovered"): row.recovered=st.recovered
		row.corrections=st.get("corrections",0)
		row.feedback=st.get("feedback","")
		row.duration=maxf(0,row.ended-row.opens)
		revised+=row.corrections
	return revised

static func losses(sim) -> int:
	var count := 0
	for unit in sim.units:
		if not unit.enemy and unit.hp<=0 and unit.kind not in sim.BUILDINGS: count+=1
	return count

# A set stores the last attempt at the top level. Review and retest the
# chosen attempt without mutating the saved set or inheriting its totals.
static func attempt(run: Dictionary,index: int) -> Dictionary:
	if index<0 or index>=run.get("attempts",[]).size(): return run
	var row: Dictionary=run.attempts[index]
	if row.get("outcomes",[]).is_empty(): return run
	var detail := run.duplicate()
	detail.erase("attempts")
	detail.erase("baseline")
	detail.merge(row,true)
	detail.seconds=row.elapsed
	detail.mistakes=row.missed
	return detail

# Reproduce the selected attempt's map and spawn seed before isolating a goal.
# Apply variation only on request, never on every results-screen redraw.
static func practice_attempt(run: Dictionary,index: int) -> Dictionary:
	var detail:=attempt(run,index)
	if index<=0 or detail.has("attempts") or not detail.design.vary: return detail
	detail.variant=(int(run.variant)+index*104729)&0x7fffffff
	detail.design=preload("res://src/scenario_variation.gd").apply(run.design,detail.variant,index)
	return detail

# Use the first completed objective with a recorded order. Its camera,
# selection and order must all come from that same objective, even if a
# different task opened later and was completed in a shorter interval.
static func first_order(attempt_row: Dictionary) -> Dictionary:
	var rows: Array=attempt_row.get("outcomes",[])
	if rows.is_empty(): return attempt_row
	var first: Dictionary={}
	var earliest := INF
	for row in rows:
		if row.state!="done" or row.get("order",-1)<0: continue
		var when: float=row.opens+row.order
		if when<earliest:
			first=row
			earliest=when
	if first.is_empty() and rows.size()==1: return rows[0]
	return first

static func order_time(row: Dictionary) -> float:
	if row.get("state","done")!="done": return -1.0
	return row.get("order",-1.0)

static func outcome_note(row: Dictionary) -> String:
	if row.has("streak"): return "%d/%d shots"%[row.streak,row.required]
	if row.has("recovered"): return "%+.0f HP"%row.recovered
	return ""

static func attempt_label(row: Dictionary) -> String:
	if row.missed:
		var problem: String=row.reason
		for o in row.get("outcomes",[]):
			if o.state!="missed": continue
			if o.get("feedback",""): problem=o.feedback
			elif not problem or problem=="Time expired": problem=o.title
			break
		var prefix := "%d missed"%row.missed if row.missed>1 else "Missed"
		return prefix+" · "+problem if problem else prefix
	if row.get("corrections",0)>0: return row.reason if row.reason else "Corrected"
	var note := outcome_note(row.outcomes[0]) if row.get("outcomes",[]).size()==1 else ""
	return "Clean   ·   "+note if note else "Clean"

static func intermission(row: Dictionary) -> String:
	if row.missed or row.corrections: return attempt_label(row)
	var first := first_order(row)
	if first.get("reaction",-1)>=0: return "Moved %s after launch"%timing(first.reaction)
	if row.get("losses",0)>0: return "Completed   ·   Units lost  %d"%row.losses
	if outcome_note(first): return outcome_note(first)+"   ·   "+timing(row.elapsed)
	if order_time(first)>=0: return "Clean   ·   Valid order  "+timing(first.order)
	return "Clean   ·   "+timing(row.elapsed)

static func baseline(run: Dictionary,index: int) -> Dictionary:
	# Keep a single compact reference, never nest whole runs on successive retries.
	return {"source":run.design.duplicate(true),"index":index,"before":run.outcomes[index].duplicate(true),
		"speed":run.speed,"idle":run.stats.get("Town Center idle","—"),"misses":run.mistakes,
		"seed":run.variant,"hints":run.get("hints",false)}

static func timing(value: float) -> String:
	return "%.2f s"%value if value>=0 else "—"

static func result_text(row: Dictionary) -> String:
	if row.state!="done": return "Missed"
	return "Corrected" if row.get("corrections",0)>0 else "Clean"

static func tracks_production(run: Dictionary) -> bool:
	if not run.has("design"): return true
	return run.design.goals.any(func(g): return g.rule in ["staff","block"] or (g.rule in ["queue","produce"] and g.key=="train_villager"))

static func comparison(d: Dictionary) -> Array:
	var base: Dictionary=d.baseline
	var before: Dictionary=base.before
	var after: Dictionary=d.outcomes[int(base.index)]
	var changes: Array=[]
	changes.append(["Result",result_text(before),result_text(after)])
	for pair in [["view","Camera"],["selection","Selection"],["order","Order"],["reaction","After launch"],["duration","Finished"]]:
		var key: String=pair[0]
		var a: float=before.get(key,-1)
		var b: float=after.get(key,-1)
		if key in ["order","duration","reaction"]:
			if before.state!="done": a=-1
			if after.state!="done": b=-1
		if a>=0 or b>=0: changes.append([pair[1],timing(a),timing(b)])
	changes.append(["Corrections",str(int(before.get("corrections",0))),str(int(after.get("corrections",0)))])
	if tracks_production(d):
		changes.append(["TC idle",base.idle,d.stats.get("Town Center idle","—")])
	changes.append(["Missed overall",str(int(base.misses)),str(int(d.mistakes))])
	return changes
