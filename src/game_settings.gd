extends RefCounted
## Read only verified records. Indices and unrelated graphics settings vary by version.
const Bindings = preload("res://src/bindings.gd")
const INVALID := "Couldn’t read this file. Choose an AoE IV configuration file."
const SUPPORTED := ["mousebuttonpanspeedfactor","distanceratewheelfactor","selectionboxopacity"]

static func review(text: String, current: Dictionary) -> Dictionary:
	var records := Bindings.ProfileReader.new().parse(text,true)
	if records.is_empty(): return {"error":INVALID}
	var values := {}
	var seen := {}
	for record in records.values():
		if not record is Dictionary or not record.get("setting") is String: return {"error":INVALID}
		var name: String = record.setting.to_lower()
		if name not in SUPPORTED: continue
		var raw = record.get("variantFloat")
		if seen.has(name) or not (raw is int or raw is float): return {"error":INVALID}
		seen[name] = true
		var factor := float(raw)
		match name:
			"mousebuttonpanspeedfactor":
				if absf(factor)>=0.5 and absf(factor)<=2.0:
					values.drag_reverse = factor<0
					values.drag_speed = roundi(absf(factor)*100)
			"distanceratewheelfactor":
				# Approximate the multiplier around our own 12% wheel step.
				if factor>0 and factor<=2.5:
					var step := roundi(factor*12)
					if step>=2: values.zoom_speed = step
			"selectionboxopacity":
				if factor>=0 and factor<=1: values.box_opacity = roundi(factor*100)
	if values.is_empty(): return {"error":"No supported settings found in this file."}
	for key in values.keys():
		if values[key]==current.get(key): values.erase(key)
	if values.is_empty(): return {"error":"Your supported settings already match."}
	return {"changes":values}
