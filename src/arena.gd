extends "res://src/surface.gd"
## The practice session owns camera transforms, event timing and HUD input.
## Simulated orders always use map coordinates, including clicks on the minimap.
signal screen_requested
signal minimap_size_changed(index: int)
signal exited(report: Dictionary, destination: int)
const Practice = preload("res://src/practice.gd")
const Battlefield = preload("res://src/battlefield.gd")
const TILT := Vector2(1.0,0.68)
const MAP := 4200.0
const GLASS := Color("0d1b22f6")
const TOP := 58
const DOCK := 127
const OBJECTIVE_ORIGIN := Vector2(16,TOP+12)
# Moving across the map edge to a HUD button shouldn't start a run.
const EDGE_DWELL := 0.075
var production := preload("res://src/production_bar.gd").new()
var sim := Practice.new()
var field := Battlefield.new()
var settings: Dictionary
var binds
const Training = preload("res://src/training_report.gd")
var design := {}
var coach := preload("res://src/coach.gd").new()
var coached := false
var used_hints := false
var assessment := false
var attempts := []
var between := 0.0
var trial := false
var trial_attempt := 0
var track: int
var variant: int
var live := false
var hint_source := ""
var paused := false
var closing := false
var hints := true
var folded := false
var held: Dictionary = {}
var views: Dictionary = {}
var velocity := Vector2.ZERO
var edge_motion := Vector2.ZERO
var edge_wait := 0.0
var objective_end := Vector2.ZERO
var feedback_bounds := Rect2()
var group_bounds := Rect2()
var queue_bounds := Rect2()
var drag := ""
var anchor := Vector2.ZERO
var at_down := -1
var multiple := false
var last_chord := ""
var last_tap := 0
var command_count := 0
var mouse_count := 0
var toast := ""
var toast_end := 0.0
var order_point := Vector2.INF
var order_end := 0.0
var order_icon := ""
var order_cursor := preload("res://src/order_cursor.gd").new()
var pointer_inside := false
var playing := false
var checked_step := -1
var hint_line := ""
var unassigned := 0
var hover := -1
var hover_since := 0.0

func _ready() -> void:
	get_window().mouse_exited.connect(_pointer_left)
	get_window().size_changed.connect(stop_edge_pan)

func _exit_tree() -> void:
	order_cursor.clear()

func _pointer_left() -> void:
	pointer_inside = false
	stop_edge_pan()

func stop_edge_pan() -> void:
	if edge_motion != Vector2.ZERO:
		edge_motion = Vector2.ZERO
		velocity = Vector2.ZERO

func setup(index:int, seed_value:int, keys, opts:Dictionary, scenario_mode := false, definition := {}, testing := false) -> void:
	design=definition
	trial=testing
	trial_attempt=0
	live = scenario_mode and index != 8
	track = index
	variant = seed_value
	binds = keys
	settings = opts
	text_percent = settings.get("ui_scale",DEFAULT_TEXT_SIZE)
	hints = coached or trial or not live or settings.hints
	field.show_behind_parent = true
	field.health_bars = settings.get("health_bars",0)
	field.sim = sim
	field.show_landing_zone = hints
	add_child(field)
	sim.visible = in_view
	restart()

func restart(continue_set := false) -> void:
	if not continue_set: attempts.clear()
	between=0.0
	coach.reset()
	playing = not design.is_empty() and not (coached or trial) and (design.repeats>1 or track>=17)
	paused = false
	folded = false
	production.page = 0
	checked_step = -1
	hint_source = ""
	unassigned = 0
	last_chord = ""
	command_count = 0
	mouse_count = 0
	hover = -1
	toast = ""
	order_point = Vector2.INF
	order_icon = ""
	views.clear()
	clear_input()
	# A single editor preview has no scored attempts. Preview the same
	# sequence as a set without writing results or changing the draft.
	var attempt := trial_attempt if trial else attempts.size()
	var seed_value: int = variant
	if not design.is_empty() and design.vary: seed_value=(variant + attempt*104729) & 0x7fffffff
	var setup_design: Dictionary = preload("res://src/scenario_variation.gd").apply(design,seed_value,attempt)
	setup_design=preload("res://src/knight_decision.gd").prepare(setup_design,seed_value,attempt)
	sim.setup(track,seed_value,live,setup_design)
	used_hints=hints
	if not design.is_empty():
		views=sim.match_run.scenario.bookmarks.duplicate()
		# A timed arrival can be the first objective. Start the clock so
		# the player isn't waiting for an alert that never opens.
		if sim.match_run.current().is_empty(): playing=true
	field.reset_map()
	sim.exclusive = settings.exclusive
	sim.right_click_garrison = settings.get("right_click_garrison",true)
	sim.cycle_mode = settings.cycle
	sim.production_cycle = settings.get("production_cycle",0)
	field.angle = 0
	field.zoom = settings.zoom/100.0
	field.view_size = size
	field.refresh()
	queue_redraw()

func clear_input() -> void:
	drag = ""
	edge_motion = Vector2.ZERO
	velocity = Vector2.ZERO
	held.clear()
	last_chord = ""

func lost_focus() -> void:
	pointer_inside = false
	clear_input()
	if settings.pause_loss and (playing or between>0): paused = true
	queue_redraw()

func in_view(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO,size).has_point(screen(p))

func screen(p: Vector2) -> Vector2:
	return size/2 + (p-sim.camera).rotated(field.angle)*TILT*field.zoom

func offset(v: Vector2) -> Vector2:
	return (v/TILT/field.zoom).rotated(-field.angle)

func world(p: Vector2) -> Vector2:
	return sim.camera + offset(p-size/2)

func minimap() -> Rect2:
	var step := clampi(settings.get("minimap_size",0),0,2)
	var side := roundf(230.0*(1.0+step*0.25))
	return Rect2(size-Vector2.ONE*(side+20),Vector2.ONE*side)

func minimap_frame() -> Rect2:
	return minimap().grow(14)

func over_minimap(pos: Vector2) -> bool:
	var corner := minimap_frame().position
	return pos.x>=corner.x and pos.y>=corner.y

func mini_to_world(pos: Vector2) -> Vector2:
	var r := minimap()
	return ((pos-r.position)/r.size*MAP).clamp(Vector2.ZERO,Vector2.ONE*MAP)

func map_pixel(pos: Vector2) -> Vector2:
	var r := minimap()
	return (r.position+pos/MAP*r.size).clamp(r.position,r.end)

func jump(to: Vector2) -> void:
	sim.follow = false
	edge_motion = Vector2.ZERO
	velocity = Vector2.ZERO
	sim.camera = to.clamp(Vector2.ZERO, Vector2.ONE*MAP)

func _process(dt: float) -> void:
	if closing: return
	if field.view_size != size:
		field.view_size = size
		if paused: field.refresh()
	if not paused:
		if between>0:
			between -= dt
			if between<=0: restart(true)
			queue_redraw()
			return
		if playing:
			if not design.is_empty(): Training.observe_camera(sim)
			sim.tick(dt*settings.speed/100.0)
		if sim.finished:
			finish()
			return
		if sim.follow: sim.camera = sim.center()
		update_pan(dt)
		field.refresh()
	queue_redraw()

func battlefield_point(pos: Vector2) -> bool:
	if not Rect2(0,TOP,size.x,size.y-TOP-DOCK).has_point(pos): return false
	if pos.x>=OBJECTIVE_ORIGIN.x and pos.y>=OBJECTIVE_ORIGIN.y and pos.x<objective_end.x and pos.y<objective_end.y: return false
	return not (over_minimap(pos) or feedback_bounds.has_point(pos) or group_bounds.has_point(pos) or queue_bounds.has_point(pos) or action_at(pos))

func edge_direction(pos: Vector2) -> Vector2:
	# Event positions and the HUD are in the same scaled canvas coordinates.
	if not settings.edge or not battlefield_point(pos): return Vector2.ZERO
	var width: float = settings.edge_width
	var left := 0.0
	var top := float(TOP)
	var right := size.x
	var bottom := size.y-DOCK
	# Follow the inside edges of both top panels, preserving the exposed
	# strips at the outer corners. Feedback can be narrower than Objectives.
	if pos.x<objective_end.x and pos.y>=objective_end.y: top = objective_end.y
	elif pos.x>=objective_end.x and pos.y<objective_end.y: left = objective_end.x
	if pos.x<feedback_bounds.end.x and pos.y>=feedback_bounds.end.y: top = feedback_bounds.end.y
	if group_bounds.has_area():
		if pos.x>=group_bounds.position.x and pos.y>=group_bounds.end.y: top = group_bounds.end.y
		elif pos.x<group_bounds.position.x and pos.y<group_bounds.end.y: right = group_bounds.position.x
	var corner := minimap_frame().position
	if pos.x>=corner.x: bottom = corner.y
	elif pos.y>=corner.y: right = corner.x
	elif pos.x>=corner.x-width and pos.y>=corner.y-width:
		# The two edge strips meet just outside the minimap's top left.
		right = corner.x
		bottom = corner.y
	if pos.x<queue_bounds.end.x: bottom = minf(bottom,queue_bounds.position.y)
	# A large minimap and ten groups leave a narrow gap. Split overlapping
	# bands at its midpoint so opposite directions cannot cancel each other.
	var vertical := minf(width,(bottom-top)*0.5)
	# Leave room to pan straight right in the short strip beside the minimap.
	var down := vertical
	if pos.y>=corner.y and pos.x>=corner.x-width:
		down = minf(down,(bottom-corner.y)*0.5)
	return Vector2(
		int(pos.x>=right-width)-int(pos.x<left+width),
		int(pos.y>=bottom-down)-int(pos.y<top+vertical)
	)

func update_pan(dt:float) -> void:
	if paused: return
	var v := Vector2.ZERO
	var speed: float = settings.key_pan_speed
	for dir in held.values():
		match dir:
			"pan_up": v.y-=1
			"pan_down": v.y+=1
			"pan_left": v.x-=1
			"pan_right": v.x+=1
	if edge_motion != Vector2.ZERO and held.is_empty() and not drag and get_window().has_focus():
		# A newly opened queue or objective can cover a stationary pointer.
		if edge_direction(pointer)!=edge_motion:
			stop_edge_pan()
		else:
			edge_wait -= dt
			if edge_wait<=0:
				v = edge_motion
				speed = settings.pan_speed
				playing = true
	v = v.limit_length(1)*speed
	velocity = v if settings.smooth==0 else velocity.lerp(v,1-exp(-1000.0*dt/settings.smooth))
	if velocity.length_squared()>1:
		sim.follow = false
		sim.camera = (sim.camera+offset(velocity*dt)).clamp(Vector2.ZERO,Vector2.ONE*MAP)

func finish() -> void:
	var score := sim.result()
	if live:
		var result := {"drill":track,"variant":variant,"live":true,"seconds":sim.elapsed,
			"mistakes":sim.mistakes,"inputs":command_count+mouse_count,"speed":settings.speed,
			"stats":score,"outcomes":sim.match_run.outcomes(),"unassigned":unassigned}
		if not design.is_empty():
			var rules = sim.match_run.scenario
			var changes := Training.record(sim,result.outcomes)
			result.hints=used_hints
			var reason: String = rules.reason
			for row in result.outcomes:
				if row.feedback and (row.state=="missed" or sim.mistakes==0):
					reason=row.feedback
					break
			if sim.mistakes>0 and not reason:
				for row in result.outcomes:
					if row.state=="missed":
						reason=row.title
						break
			attempts.append({"elapsed":sim.elapsed,"order":rules.response_time,"selection":rules.selected_time,
				"missed":sim.mistakes,"corrections":changes,"hints":used_hints,"reason":reason,"inputs":result.inputs,"unassigned":unassigned,
				"outcomes":result.outcomes,"stats":score})
			if sim.lethal: attempts.back().losses=Training.losses(sim)
			if attempts.size()<design.repeats and not trial:
				playing=false
				clear_input()
				between=1.05
				return
			result.design=design.duplicate(true)
			result.attempts=attempts.duplicate(true)
			result.clean=0
			result.corrections=0
			result.seconds=0.0
			result.inputs=0
			result.mistakes=0
			result.unassigned=0
			for row in attempts:
				result.seconds+=row.elapsed
				result.inputs+=row.inputs
				result.unassigned+=row.unassigned
				result.mistakes+=row.missed
				if row.has("losses"): result.losses=result.get("losses",0)+row.losses
				result.corrections+=row.corrections
				if row.missed==0 and row.corrections==0: result.clean+=1
		closing=true
		exited.emit(result,4)
		return
	closing=true
	var advice := "Slowest action    /    "+sim.slowest_title()
	if unassigned>0: advice+="     •     %d unassigned key presses"%unassigned
	exited.emit({"drill":track,"variant":variant,"live":false,"seconds":sim.elapsed,"mistakes":sim.mistakes,
		"inputs":command_count+mouse_count,"speed":settings.speed,"stats":score,"advice":advice},4)

func status(message: String) -> void:
	toast = message
	toast_end = sim.elapsed + 1.5

func run_command(cmd: String, shift := false) -> void:
	_apply_command(cmd,shift)
	if not design.is_empty(): coach.observe(sim,cmd)

func _apply_command(cmd: String, shift: bool) -> void:
	if cmd.is_empty(): return
	if cmd=="minimap_cycle_zoom_level":
		stop_edge_pan()
		settings.minimap_size = (int(settings.get("minimap_size",0))+1)%3
		minimap_size_changed.emit(settings.minimap_size)
		queue_redraw()
		return
	toast = ""
	command_count += 1
	playing = true
	if cmd.begins_with("save_camera_location_"):
		views[cmd.right(1)] = sim.camera
		sim.command(cmd)
		return
	if cmd.begins_with("apply_camera_location_"):
		if not views.has(cmd.right(1)):
			status("No view saved in slot "+cmd.right(1))
			return
		jump(views[cmd.right(1)])
		sim.command(cmd)
		return
	match cmd:
		"focus_event_cue":
			var point: Vector2 = sim.match_run.event_location(sim) if sim.match_run else sim.alert
			if point.is_finite(): jump(point)
		"zoom_in","zoom_out":
			var before := world(pointer)
			var signum := 1 if (cmd=="zoom_in")!=settings.reverse else -1
			field.zoom = clampf(field.zoom*pow(1.0+settings.zoom_speed/100.0,signum),0.52,2.2)
			if settings.zoom_cursor: jump(sim.camera+before-world(pointer))
		"rotate_cw_45": field.angle+=PI/4
		"rotate_ccw_45": field.angle-=PI/4
		"default":
			if is_zero_approx(field.angle): field.zoom = settings.zoom/100.0
			field.angle = 0.0
		"pan","orbit","pan_up","pan_right","pan_left","pan_down": pass
		_:
			var before := sim.camera
			sim.command(cmd,shift)
			if before!=sim.camera:
				edge_motion = Vector2.ZERO
				velocity = Vector2.ZERO

func pick(pos:Vector2) -> int:
	var distance := INF
	var id := -1
	for unit in sim.units:
		if unit.hp<=0 or unit.get("mode","") in ["sheltered","aboard"]: continue
		var big: bool = unit.kind in Practice.BUILDINGS
		var mounted: bool = unit.kind in ["knight","horseman","scout"]
		var radius := 62.0 if big else (40.0 if unit.kind in Practice.Stats.SIEGE or unit.kind in Practice.Spec.SHIPS else (27.0 if mounted else 20.0))
		var height := 76 if unit.kind=="town_center" else (52 if big else (29 if mounted else 19))
		var delta := pos - screen(unit.pos) + Vector2(0,height)*field.zoom
		delta.y *= 0.68 if big or mounted else 0.86
		var d := delta.length() / maxf(15,radius*field.zoom)
		if d<1.0 and d<distance:
			id = unit.id
			distance = d
	return id

func order_glyph(id: int) -> String:
	if sim.pending=="ability_attack_ground": return "crosshair"
	if sim.pending.begins_with("build_") or sim.pending.begins_with("landmark_"): return "hammer"
	var support := sim.support_order(id)
	if sim.pending=="villager_repair" or support=="repair": return "hammer"
	if sim.pending=="ability_heal" or support=="heal": return "plus"
	match sim.worker_order(id):
		"farm": return "harvest"
		"deposit": return "deposit"
	if sim.pending=="general_garrison" or (id>=0 and (sim.can_garrison(id) or sim.can_embark(id))): return "garrison"
	if sim.pending=="ability_unload": return "route"
	var mobile := false
	var military := false
	var rally := false
	for member in sim.active():
		var kind: String = sim.units[member].kind
		if id>=0 and sim.units[id].enemy and sim.pending=="":
			if kind in sim.safety.SHELTERS and sim.units[id].kind not in Practice.BUILDINGS: return "swords"
			if sim.lethal and (kind=="villager" or (kind=="ram" and sim.units[id].kind in Practice.BUILDINGS)): return "swords"
		if kind in Practice.BUILDINGS: rally = true
		else: mobile = true
		if kind in Practice.Spec.RAIDERS:
			military = true
			break
	if not mobile: return "flag" if rally else ""
	if sim.pending=="squad_order_patrol": return "route"
	# Monks, workers and rams
	# can be sent to a point, but must never promise a strike on the target.
	if military:
		if sim.pending=="squad_order_attack_move": return "crosshair"
		if id>=0 and sim.units[id].enemy and (sim.lethal or sim.units[id].kind in Practice.Spec.RAIDERS): return "swords"
	return ""

func cursor_glyph() -> String:
	# Resolve against this frame's HUD and camera. Unit tooltips have a
	# delay, but a change of target or command must show immediately.
	var on_field := pointer_inside and not paused and not closing and drag.is_empty() and not held.values().has("pan") and not held.values().has("orbit") and battlefield_point(pointer)
	var id := pick(pointer) if on_field else -1
	if id!=hover: hover_since = sim.elapsed
	hover = id
	var glyph := ""
	if on_field and sim.context() not in ["build_menu_age_1","build_menu_age_2","build_menu_age_3","build_menu_age_4","age_up"]:
		glyph = order_glyph(id)
		if not sim.pending and id>=0 and not sim.units[id].enemy and glyph not in ["garrison","hammer","plus","deposit","harvest"]:
			glyph = ""
	if glyph:
		order_cursor.install(glyph,cue_color(glyph),BG)
		mouse_default_cursor_shape = CURSOR_CROSS
	else:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if action_at(pointer) else CURSOR_ARROW
	return glyph

func cue_color(glyph: String) -> Color:
	if glyph in ["swords","crosshair"]: return WARN
	if glyph in ["hammer","flag"]: return GOLD
	return MINT

func draw_cue(glyph: String, at: Vector2, opacity := 1.0) -> void:
	# A dark keyline remains legible against grass and light rooftops.
	for delta in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		icon(glyph,at+delta*1.35,24,Color(BG,opacity*0.85))
	icon(glyph,at,24,Color(cue_color(glyph),opacity))

func send_order(p:Vector2, id:int, shift:bool) -> void:
	mouse_count+=1
	playing = true
	var count := sim.units.size()
	order_icon = order_glyph(id)
	# Ordinary moves get a destination pulse without an icon.
	var has_recipient := not sim.active().is_empty()
	var before := sim._orders
	sim.order(p,id,shift)
	if not design.is_empty():
		coach.observe(sim,"",sim._orders>before or sim.units.size()>count or (order_icon=="flag" and has_recipient))
	if not has_recipient or (order_icon in ["garrison","route","hammer","plus"] and sim._orders==before and sim.units.size()==count):
		order_icon = ""
		order_point = Vector2.INF
		return
	order_point = sim.units.back().pos if order_icon=="hammer" and sim.units.size()>count else p.clamp(Vector2.ZERO,Vector2.ONE*MAP)
	order_end = sim.elapsed + 0.55

func select_end(shift:bool) -> void:
	var ids := []
	if anchor.distance_to(pointer)>6:
		var r := Rect2(anchor,pointer-anchor).abs()
		var troops := []
		var mobiles := []
		for u in sim.units:
			if u.enemy or u.hp<=0 or u.get("mode","") in ["sheltered","aboard"] or not r.has_point(screen(u.pos)-Vector2(0,14)*field.zoom): continue
			ids.append(u.id)
			if u.kind not in Practice.BUILDINGS: mobiles.append(u.id)
			if u.kind in Practice.MILITARY or u.kind in Practice.Stats.SIEGE: troops.append(u.id)
		if not mobiles.is_empty(): ids = mobiles
		if settings.smart_select and not troops.is_empty(): ids = troops
	elif at_down>=0 and not sim.units[at_down].enemy:
		if multiple:
			for u in sim.units:
				if not u.enemy and u.hp>0 and u.get("mode","") not in ["sheltered","aboard"] and u.kind==sim.units[at_down].kind and in_view(u.pos): ids.append(u.id)
		else: ids = [at_down]
	sim.select(ids,shift)
	if not design.is_empty(): coach.observe(sim)
	mouse_count+=1

func ui_action(id: String, ev:InputEventMouseButton) -> void:
	if id.begins_with("producer:") and ev.ctrl_pressed:
		# Act on the clicked producer without changing selection, camera or a pending order.
		if sim.cancel_queued(int(id.trim_prefix("producer:"))):
			playing = true
			mouse_count += 1
			queue_redraw()
		return
	match id:
		"screen": screen_requested.emit()
		"pause":
			paused = not paused
			clear_input()
		"leave","controls":
			closing = true
			exited.emit({},2 if id=="controls" else 0)
		"again":
			if trial:
				if design.get("vary",false): trial_attempt+=1
			elif live and (design.is_empty() or design.repeats==1):
				variant = randi() & 0x7fffffff
			restart()
		"repeat": restart()
		"fold": folded = not folded
		"more_queues": production.page = (production.page+1)%production.pages
		"hints":
			hints = not hints
			field.show_landing_zone = hints
			used_hints=used_hints or hints
		"cancel": sim.cancel()
		"alert": run_command("focus_event_cue")
		_:
			if id.begins_with("producer:"):
				var uid := int(id.trim_prefix("producer:"))
				if uid>=sim.units.size() or sim.units[uid].kind not in Practice.BUILDINGS: return
				playing = true
				mouse_count += 1
				sim.select([uid])
				if not design.is_empty(): coach.observe(sim)
				if ev.double_click or sim.production_cycle>0: jump(sim.units[uid].pos)
			elif id.begins_with("task:") and live:
				var task := int(id.substr(5))
				if sim.match_run.active(task):
					sim.match_run.choose(sim,task)
					playing = true
					mouse_count += 1
					if sim.mark.is_finite(): jump(sim.mark)
			elif id.begins_with("cmd:"): run_command(id.substr(4),ev.shift_pressed)
			elif id.begins_with("group:"):
				var slot := id.substr(6)
				var prefix := "focus" if ev.double_click else "select"
				if ev.ctrl_pressed and ev.shift_pressed: prefix = "add_exclusively"
				elif ev.ctrl_pressed and ev.alt_pressed: prefix = "remove"
				elif ev.ctrl_pressed: prefix = "set"
				elif ev.shift_pressed: prefix = "add"
				run_command("hkgroup_"+prefix+slot)
			elif id.begins_with("sub:"):
				var kind := id.substr(4)
				if ev.ctrl_pressed or ev.shift_pressed:
					sim.select(sim.selected.filter(func(i): return (sim.units[i].kind==kind)!=ev.shift_pressed))
				else: sim.subgroup = kind
				if not design.is_empty(): coach.observe(sim)

func handle(ev: InputEvent) -> void:
	if closing or not binds: return
	if between>0 and not paused:
		if ev is InputEventKey and ev.pressed and ev.keycode==KEY_ESCAPE: paused=not paused
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed and action_at(ev.position) in ["leave","pause","repeat"]: ui_action(action_at(ev.position),ev)
		return
	if ev is InputEventMouse:
		pointer_inside = true
		pointer = ev.position
	if ev is InputEventMouseMotion:
		if paused: return
		# Only fresh motion can engage an edge. A parked cursor after a
		# restart, pointer exit or camera drag must not keep scrolling.
		var direction := Vector2.ZERO
		if not drag and held.is_empty() and not ev.button_mask and get_window().has_focus():
			direction = edge_direction(pointer)
		if direction==Vector2.ZERO:
			stop_edge_pan()
		elif edge_motion!=direction:
			if edge_motion==Vector2.ZERO: edge_wait = EDGE_DWELL
			edge_motion = direction
		if drag=="mini": jump(mini_to_world(pointer))
		elif held.values().has("pan"): jump(sim.camera + offset(ev.relative)*(settings.drag_speed/100.0)*(1 if settings.drag_reverse else -1))
		elif held.values().has("orbit") and ev.relative.x!=0:
			playing = true
			field.angle+=ev.relative.x*settings.rotate_speed*0.00022
		return
	if not (ev is InputEventKey or ev is InputEventMouseButton) or ev.is_echo(): return
	if ev is InputEventMouseButton: stop_edge_pan()
	var key: int = (ev.physical_keycode if ev.physical_keycode else ev.keycode) if ev is InputEventKey else -ev.button_index
	if not ev.pressed:
		held.erase(key)
		if key==-MOUSE_BUTTON_LEFT:
			if drag=="select" and not paused: select_end(ev.shift_pressed)
			drag = ""
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		var action := action_at(pointer)
		if action:
			ui_action(action,ev)
			return
	if paused:
		if ev is InputEventKey and ev.keycode==KEY_ESCAPE: paused=false
		return
	var chord: String = binds.combo(ev, settings.physical)
	var now := Time.get_ticks_msec()
	var twice: bool = chord==last_chord and now-last_tap<=settings.double_ms
	var cmd: String = binds.resolve(chord,sim.context(),twice)
	var modifier_only := key in [KEY_CTRL,KEY_SHIFT,KEY_ALT,KEY_META]
	if not modifier_only:
		last_chord = chord
		last_tap = now
	if cmd=="escape" and sim.pending=="" and sim.context() not in ["build_menu_age_1","build_menu_age_2","build_menu_age_3","build_menu_age_4","age_up"] and sim.selected.is_empty():
		paused = true
		clear_input()
		return
	if cmd:
		if cmd.begins_with("pan") or cmd=="orbit":
			stop_edge_pan()
			held[key]=cmd
			if cmd=="orbit" and modifier_only: return
		run_command(cmd,ev.shift_pressed)
		return
	if ev is InputEventKey:
		if ev.keycode==KEY_ESCAPE:
			paused = true
			clear_input()
		elif chord and not modifier_only:
			unassigned+=1
			status(chord+"   /   No command here")
		return
	var left: bool = ev.button_index==MOUSE_BUTTON_LEFT
	var right: bool = ev.button_index==MOUSE_BUTTON_RIGHT
	if not (left or right): return
	if minimap().has_point(pointer):
		playing = true
		if right and sim.pending: sim.cancel()
		elif right and settings.minimap: send_order(mini_to_world(pointer),-1,ev.shift_pressed)
		elif left and sim.pending and settings.minimap: send_order(mini_to_world(pointer),-1,ev.shift_pressed)
		elif left:
			drag = "mini"
			jump(mini_to_world(pointer))
		return
	if not battlefield_point(pointer): return
	playing = true
	if right:
		if sim.pending or sim.context() in ["build_menu_age_1","build_menu_age_2","build_menu_age_3","build_menu_age_4","age_up"]: sim.cancel()
		else: send_order(world(pointer),pick(pointer),ev.shift_pressed)
	elif sim.pending:
		send_order(world(pointer),pick(pointer),ev.shift_pressed)
	else:
		drag = "select"
		anchor = pointer
		multiple = ev.double_click or ev.ctrl_pressed
		at_down = pick(pointer)

func resolved_hint() -> String:
	var source := coach.text(sim,binds)
	if checked_step==sim.step and hint_source==source: return hint_line
	hint_source = source
	checked_step = sim.step
	hint_line = coach.resolve(source,binds)
	return hint_line

func _get_tooltip(at_position: Vector2) -> String:
	if paused: return ""
	var action := action_at(at_position)
	if action=="leave": return "Leave drill"
	if action=="hints": return "Hide instructions" if hints else "Show instructions with your hotkeys"
	if action.begins_with("task:") and hints:
		var task: Dictionary=sim.match_run.tasks[int(action.trim_prefix("task:"))]
		if task.hint: return coach.resolve(task.hint,binds)
	if action.begins_with("cmd:"):
		var cmd := action.trim_prefix("cmd:")
		var key: String = binds.display(cmd)
		var title: String = binds.label(cmd)+"  ·  "+("Unbound" if key=="—" else key)
		if cmd in Practice.UNIVERSITY:
			var status := "Researched" if cmd in sim.researched else ("%d s"%int(Practice.UNIVERSITY_SECONDS if sim.match_training else Practice.QUEUE_SECONDS))
			return title+"\n"+Practice.UNIVERSITY[cmd]+" · "+status
		match cmd:
			"general_garrison": return title+"\nClick a transport or a building with space inside."
			"ability_unload": return title+("\nClick land to sail to shore and disembark." if sim.context()=="transport_ship" else "\nLet all units out of the selected buildings.")
			"ability_return_to_work": return title+"\nSend sheltered villagers back to their jobs."
			"villager_drop_off": return title+"\nDrop off resources at the nearest camp or Town Center, then resume work."
			"villager_repair": return title+"\nClick a damaged building or siege unit."
			"ability_heal": return title+"\nClick a wounded ally."
			"ability_toggle_auto_heal": return title+"\nToggle automatic healing for selected monks."
			"villager_seek_shelter": return title+"\nSend selected villagers to nearby shelter."
			"ability_town_bell": return title+"\nCall nearby villagers, including other crews."
			"squad_order_attack_move": return title+"\nClick a destination to attack along the way."
			"ability_attack_ground": return title+"\nFire at a fixed spot. Aim ahead of moving units."
		if cmd.begins_with("produce_") or cmd.begins_with("train_"): return title+"\nHold Shift to queue five."
		return title
	return ""

func session_title() -> String:
	if design.is_empty(): return SCENARIOS[track][0]
	return ("Test · " if trial else "Retest · " if assessment else "")+sim.match_run.scenario.design.title

func _draw() -> void:
	if not binds: return
	targets.clear()
	if not paused and between<=0: guide()
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0,0,w,TOP),GLASS)
	line_at(0,TOP-1,w,STROKE)
	var leave := Rect2(8,6,46,46)
	icon("leave",leave.get_center(),23,GOLD if hit(leave,"leave") else INK)
	draw_line(Vector2(62,16),Vector2(62,42),STROKE)
	txt(Vector2(82,36),session_title(),21,INK,BOOK,w/2-292)
	if track!=8:
		var start := w/2.0-196
		var segment := 182.0/maxi(sim.total,1)
		var colors := {"waiting":STROKE,"open":STROKE,"done":MINT,"missed":WARN}
		for i in sim.total:
			var col: Color = MINT if i<sim.step else (GOLD if i==sim.step else STROKE)
			if live: col = colors[sim.match_run.tasks[i].state]
			draw_rect(Rect2(start+i*segment,40,segment-4,4),col)
		var summary := "%d / %d objectives" % [sim.match_run.done,sim.total] if live else "Step %d / %d"%[sim.step+1,sim.total]
		if not trial and not design.is_empty() and design.repeats>1:
			summary = "Attempt %d / %d"%[mini(attempts.size()+(0 if between>0 else 1),design.repeats),design.repeats]
			segment=182.0/design.repeats
			draw_rect(Rect2(start,40,182,4),GLASS)
			for i in design.repeats:
				var color: Color=STROKE if i>=attempts.size() else WARN if attempts[i].missed>0 else GOLD if attempts[i].corrections else MINT
				draw_rect(Rect2(start+i*segment,40,segment-3,4),color)
		center(Rect2(start,8,180,28),summary,15,INK)
	if sim.villager_budget()>=0 and sim.population_limit==0:
		var food := sim.villager_budget()
		var label := "Food for %d villager%s"%[food,"" if food==1 else "s"] if food else "Food in %ds"%sim.villager_refill()
		txt(Vector2(w-651,35),label,15,MINT if food else GOLD,semibold,165)
	if sim.population_limit > 0:
		var pop := sim.population()
		var color := WARN if pop>=sim.population_limit else INK
		icon("users",Vector2(w-645,29),18,color)
		txt(Vector2(w-626,35),"Pop.  %d / %d" % [pop,sim.population_limit],16,color,semibold)
	icon("timer",Vector2(w-468,29),18,MUTED)
	txt(Vector2(w-451,35),time_label(sim.elapsed),18,INK,semibold)
	btn(Rect2(w-352,10,92,38),"Hints","hints","eye" if hints else "eye-off",false,15)
	var restart_label := "New setup" if live else "Retry"
	if trial and not design.get("vary",false): restart_label="Retry"
	elif not trial and design.get("repeats",1)>1: restart_label="Restart set"
	btn(Rect2(w-249,10,122,38),restart_label,"again","rotate-ccw",false,15)
	btn(Rect2(w-116,10,102,38),"Pause","pause","pause",false,15)
	feedback_bounds = Rect2()
	if live: draw_objectives()
	else: draw_guided()
	draw_groups()
	draw_card()
	draw_map()
	queue_bounds = Rect2()
	if settings.get("global_queue",true):
		var first := targets.size()
		production.draw(self,14,h-DOCK-production.HEIGHT-7)
		for i in range(first,targets.size()):
			var tile: Rect2 = targets[i][0]
			queue_bounds = Rect2(0,tile.position.y,maxf(queue_bounds.end.x,tile.end.x),h-tile.position.y)
	if between>0 and not paused:
		var last: Dictionary=attempts.back()
		var rr := Rect2(size/2-Vector2(265,40),Vector2(530,80))
		box(rr,GLASS,STROKE)
		var clean: bool=last.missed==0 and last.corrections==0
		center(rr,Training.intermission(last),18,MINT if clean else WARN if last.missed else GOLD)
	if paused: pause_screen()
	cursor_glyph()
	if drag=="select" and pointer.distance_to(anchor)>6:
		var bounds := Rect2(anchor,pointer-anchor).abs()
		var opacity: float = settings.box_opacity/100.0
		draw_rect(bounds,Color(Color("94dae5"),0.17*opacity))
		draw_rect(bounds,Color(INK,opacity),false,1.5)
	elif hover>=0 and sim.elapsed-hover_since>0.25 and not sim.pending:
		var u: Dictionary = sim.units[hover]
		var title := ("Enemy " if u.enemy else "") + unit_name(u.kind)
		var stats: Dictionary=Practice.Stats.DATA.get(u.get("stat_kind",u.kind),{})
		if not stats.is_empty():
			var hp:=sim.max_health(u)
			title += "   %d / %d HP"%[ceili(u.hp*hp),hp]
		elif u.hp<1: title += "   %d%%"%roundi(100*u.hp)
		if u.kind in sim.safety.SHELTERS or u.kind=="dock":
			title+=" · %d/%d inside"%[u.get("sheltered_count",0)+u.get("occupants",0),sim.safety.capacity(sim,u.id)]
		if sim.support_order(hover)=="repair": title+=" · Right-click to repair"
		elif sim.support_order(hover)=="heal": title+=" · Right-click to heal"
		elif sim.worker_order(hover)=="farm": title+=" · Right-click to farm"
		elif sim.worker_order(hover)=="deposit": title+=" · Right-click to drop off"
		elif not u.enemy and u.kind=="farm" and sim.farm_occupied(u.id): title+=" · Occupied"
		if u.kind=="transport_ship":
			title+=" · %d/%d aboard"%[Practice.Transport.carries(u),Practice.Transport.CAPACITY]
			if sim.can_embark(hover):
				title+=" · Right-click to board" if Practice.Transport.spaces(sim,u)>0 else " · Full"
		var width := maxf(300,semibold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+36)
		var rect := Rect2(pointer+Vector2(18,15),Vector2(width,37))
		rect.position.x = minf(w-width-6,rect.position.x)
		if rect.intersects(minimap_frame()): rect.position.x = minimap_frame().position.x-rect.size.x-6
		box(rect,GLASS,STROKE)
		center(rect,title,15,WARN if u.enemy else INK)

func draw_guided() -> void:
	var p := OBJECTIVE_ORIGIN
	var goal_height := 130 if hints else 80
	objective_end = p+Vector2(527,goal_height)
	box(Rect2(p,Vector2(527,goal_height)),GLASS,STROKE,7)
	icon("crosshair",p+Vector2(28,25),18,GOLD)
	txt(p+Vector2(48,31),"OBJECTIVE",14,GOLD,semibold)
	txt(p+Vector2(19,69),sim.objective,18,INK,semibold,497)
	if hints: para(p+Vector2(20,95),resolved_hint(),488,16,MINT,22,2)
	if sim.alert.is_finite():
		var r := Rect2(p+Vector2(362,7),Vector2(155,35))
		if hit(r,"alert"): box(r,RAISED)
		center(r,"Go to target   ↗",14,GOLD)
	var message := toast if toast_end>sim.elapsed and toast!="" else sim.feedback
	if message=="" and not playing: message = "First action starts the timer"
	if message:
		var rr := Rect2(22,p.y+goal_height+9,clampf(semibold.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+40,190,660),43)
		feedback_bounds = rr
		box(rr,GLASS,STROKE)
		center(rr,message,16,INK)

func draw_objectives() -> void:
	var m = sim.match_run
	var ids: Array = m.current()
	var x := OBJECTIVE_ORIGIN.x
	var y := OBJECTIVE_ORIGIN.y
	var w := 406.0
	var fold := Rect2(x,y,w,36)
	var hot_fold := hit(fold,"fold")
	if folded:
		objective_end = fold.end
		box(fold,RAISED if hot_fold else GLASS,STROKE,5)
		icon("chevron-right",fold.position+Vector2(20,18),17,GOLD)
		txt(fold.position+Vector2(37,23),sim.objective if sim.objective else "Objectives",15,INK,semibold,w-108)
		if m.focus>=0:
			var remaining := ceili(m.tasks[m.focus].due-sim.elapsed)
			txt(fold.position+Vector2(w-62,23),"%ds"%remaining,15,WARN if remaining<=6 else GOLD,semibold,46,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var lines := PackedStringArray()
	if hints:
		var line := ""
		for word in resolved_hint().split(" ",false):
			var candidate := word if line.is_empty() else line+" "+word
			if line and regular.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>w-30:
				lines.append(line)
				line = word
			else: line = candidate
		if line: lines.append(line)
	var hint_height := 12 + 21*lines.size() if not lines.is_empty() else 0
	var height := 40 + ids.size()*42 + hint_height
	objective_end = Vector2(x+w,y+height)
	box(Rect2(x,y,w,height),GLASS,STROKE,7)
	icon("chevron-down",Vector2(x+22,y+18),17,INK if hot_fold else GOLD)
	txt(Vector2(x+40,y+23),"Objectives",15,GOLD,semibold)
	var shortcut: String = binds.display("focus_event_cue")
	var help := "Click to focus" if shortcut=="—" else shortcut+"  ·  Jump"
	if not m.attacks.is_empty() and shortcut!="—":
		help = shortcut+"  ·  Last attack"
	elif ids.is_empty():
		var upcoming := INF
		for t in m.tasks:
			if t.state == "waiting": upcoming = minf(upcoming,t.opens)
		help = "Next alert in %ds" % ceili(upcoming-sim.elapsed) if is_finite(upcoming) else ""
	txt(Vector2(x+160,y+23),help,15,MUTED,semibold,w-176,HORIZONTAL_ALIGNMENT_RIGHT)
	y += 36
	for i in ids:
		var t: Dictionary = m.tasks[i]
		var selected: bool = m.focus == i
		var row := Rect2(x+6,y,w-12,39)
		var hot := hit(row,"task:"+str(i))
		if hot or selected: box(row,RAISED if hot else Color("253439"))
		if selected: draw_rect(Rect2(x+6,y+3,3,33),GOLD)
		var left := ceili(t.due - sim.elapsed)
		var color := WARN if left<=6 else GOLD if selected else MUTED
		var font_size := 16 if semibold.get_string_size(t.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x < w-80 else 15
		txt(Vector2(x+15,y+22),t.title,font_size,INK,semibold,w-76)
		txt(Vector2(x+w-61,y+22),"%ds" % left,15,color,semibold,46,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(x+15,y+31,w-30,3),STROKE)
		if t.progress>0: draw_rect(Rect2(x+15,y+31,(w-30)*t.progress,3),MINT)
		y+=42
	if hint_height:
		for i in lines.size(): txt(Vector2(x+15,y+21+i*21),lines[i],15,MINT,regular,w-30)
		y += hint_height
	var message := toast if toast_end>sim.elapsed and toast else sim.feedback
	if not playing: message = "First action starts the timer" if between<=0 and not design.is_empty() else ""
	elif m.message_until > sim.elapsed: message = m.message
	if message:
		var r := Rect2(x,y+12,clampf(semibold.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+36,190,w),38)
		feedback_bounds = r
		box(r,GLASS,STROKE)
		center(r,message,15,WARN if message.begins_with("Missed") else INK)

func draw_groups() -> void:
	var y := TOP+12
	group_bounds = Rect2()
	for num in range(1,11):
		var id := num % 10
		var list: Array = sim.groups.get(id,[])
		if list.is_empty(): continue
		var r := Rect2(size.x-140,y,124,37)
		group_bounds = group_bounds.merge(r) if group_bounds.has_area() else r
		var selected := sim.selected==list
		box(r,RAISED if hit(r,"group:"+str(id)) else GLASS,GOLD if selected else STROKE)
		txt(r.position+Vector2(12,24),"G%d"%id,15,GOLD,semibold)
		txt(r.position+Vector2(46,24),"%d unit%s"%[list.size(),"" if list.size()==1 else "s"],15,INK,semibold)
		y+=41

func draw_card() -> void:
	var top := size.y-DOCK
	var w := minimap_frame().position.x
	draw_rect(Rect2(0,top,w,DOCK),GLASS)
	line_at(0,top,w)
	var count := sim.active().size()
	var kind := "Shortcuts"
	var types := {}
	var queue_count := 0
	for id in sim.selected:
		var u: Dictionary = sim.units[id]
		types[u.kind] = types.get(u.kind,0)+1
		queue_count += u.queue.size()
	if count>0:
		kind = unit_name(sim.subgroup) if sim.subgroup else (unit_name(types.keys()[0]) if types.size()==1 else "Mixed force")
		kind += "   × "+str(count)
	txt(Vector2(24,top+32),kind,21,INK,BOOK,284)
	var state: String = "Age "+["","I","II","III","IV"][clampi(sim.age,1,4)]
	if sim.context() in ["army","mangonel"]: state+="    /    "+sim.formation.capitalize()
	if sim.context()=="transport_ship":
		var aboard := 0
		for id in sim.active(): aboard+=Practice.Transport.carries(sim.units[id])
		state="%d / %d aboard"%[aboard,Practice.Transport.CAPACITY*types.transport_ship]
		if count==1 and sim.units[sim.active()[0]].mode in ["loading","unloading"]:
			state+="    /    "+sim.units[sim.active()[0]].mode.capitalize()
	if sim.follow: state+="    /    Following"
	if queue_count: state+="    /    %d queued"%queue_count
	txt(Vector2(24,top+58),state,15,MUTED,semibold,282)
	if types.size()>1:
		var x := 23
		for name in [""]+types.keys():
			var r := Rect2(x,top+74,55,38)
			var short_name := "All" if not name else str(name).capitalize().left(3)+" "+str(types[name])
			box(r,RAISED if hit(r,"sub:"+name) else PANEL,GOLD if sim.subgroup==name else STROKE)
			center(r,short_name,13)
			x+=59
			if x>274: break
	elif count>0:
		# Show information about this selection, even after a camera jump.
		var detail := ""
		if count==1:
			var u: Dictionary = sim.units[sim.selected[0]]
			if u.kind in Practice.BUILDING_KEYS:
				if not u.queue.is_empty(): detail = binds.label(u.queue[0])
				else: detail = "Idle"
			elif u.has("emplacement") and sim.SiegeTiming.phase(sim,u): detail=sim.SiegeTiming.phase(sim,u)
			elif u.hp < 1: detail = "%d%% health"%roundi(100*u.hp)
			if u.get("sheltered_count",0)>0:
				if detail and detail!="Idle": detail+=" · "
				else: detail=""
				detail += "%d sheltered"%u.sheltered_count
		if detail: txt(Vector2(24,top+97),detail,15,MUTED,semibold,282)
	var left := 322.0
	var available := w-left-15
	if sim.pending:
		txt(Vector2(left,top+45),binds.label(sim.pending),21,GOLD,semibold)
		var prompt := "Click a target"
		if sim.pending.begins_with("build_") or sim.pending.begins_with("landmark_"): prompt="Click to place"
		elif sim.pending=="ability_unload": prompt="Click land to disembark"
		elif sim.pending=="ability_attack_ground": prompt="Click where the shots should land"
		txt(Vector2(left,top+81),prompt+" · Right-click to cancel",16,INK,semibold)
		btn(Rect2(w-154,top+38,126,46),"Cancel","cancel","x")
		return
	var ctx := sim.context()
	var commands: Array = binds.commands(ctx)
	if commands.is_empty():
		if count==0: draw_shortcuts(left,top,available)
		return
	# Keep physical Grid positions, including gaps. The labels always show
	# the active profile's actual bindings, even for remapped commands.
	var width := available/5.0
	for row in binds.ROWS.size():
		for col in binds.ROWS[row].size():
			var key: String = binds.ROWS[row][col]
			var r := Rect2(left+col*width,top+6+row*39,width-5,36)
			if key in binds.CARDS[ctx]:
				command_tile(r,binds.CARDS[ctx][key][0])
			elif row==2 and col==4 and ctx in ["build_menu_age_1","build_menu_age_2","build_menu_age_3","build_menu_age_4","age_up"]:
				btn(r,"Back","cancel","chevron-left",false,15)
			else: draw_rect(r,Color("20333a66"))

# Preserve the battlefield and queue boundaries as the selection changes.
# Only offer bookmarks already saved or required by a camera exercise.
func shortcuts() -> Array:
	var choices := []
	if hints and not folded:
		for token in coach.tokens.search_all(hint_source):
			var action: String = token.get_string(1)
			if action in binds.entries and (action.begins_with("pick_") or action.begins_with("select_all") or action=="select_focus_capital" or action.contains("_camera_location_") or action=="focus_event_cue"):
				if action not in choices: choices.append(action)
	for slot in views:
		var cmd := "apply_camera_location_"+str(slot)
		if cmd not in choices: choices.append(cmd)
	var selectors := ["pick_next_idle_worker","pick_all_idle_military","pick_next_town","pick_next_scout","pick_next_monk","pick_all_siege","pick_all_traders"]
	if sim.terrain.mixed: selectors=["pick_all_naval_military","pick_next_dock"]+selectors
	if field._water:
		selectors=["pick_all_naval_military","pick_next_dock","pick_all_trade_ships","pick_next_idle_naval_military"]
	for cmd in selectors:
		if choices.size()>=4: break
		if cmd not in choices and sim.units.any(func(u): return sim._match_unit(cmd,u,[])): choices.append(cmd)
	return choices

func draw_shortcuts(left: float, top: float, available: float) -> void:
	var actions := shortcuts()
	if actions.is_empty(): return
	var columns := mini(actions.size(),4)
	var step := available/columns
	var two_rows := actions.size()>columns
	for i in mini(8,actions.size()):
		var cmd: String=actions[i]
		var row := Rect2(left+(i%columns)*step,top+9+(i/columns)*55 if two_rows else top+30,step-6,54 if two_rows else 65)
		var hot := hit(row,"cmd:"+cmd)
		var suggested := hints and not folded and hint_source.contains("["+cmd+"]")
		if hot: draw_rect(row,RAISED)
		var key: String=binds.display(cmd)
		center(Rect2(row.position,Vector2(row.size.x,26)),binds.label(cmd),15,GOLD if hot or suggested else INK)
		center(Rect2(row.position+Vector2(0,26),Vector2(row.size.x,23)),key if key!="—" else "Unbound",15,MUTED if key=="—" else GOLD,semibold)

func command_tile(r: Rect2,cmd: String) -> void:
	var hot := hit(r,"cmd:"+cmd)
	if cmd in sim.researched:
		box(r,PANEL,STROKE,3)
		center(r,"✓ "+binds.label(cmd),14,MINT)
		return
	const LABELS := {"select_inline_menu_1":"Dark Age","select_inline_menu_2":"Feudal Age","select_inline_menu_3":"Castle Age","select_inline_menu_4":"Imperial Age",
		"toggle_formation_line":"Line","toggle_formation_spread":"Spread","toggle_formation_wedge":"Wedge"}
	var title: String = LABELS.get(cmd,binds.label(cmd))
	var key: String = binds.display(cmd)
	var key_w := semibold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var title_w := semibold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var suggested := hints and not folded and hint_source.contains("["+cmd+"]")
	box(r,RAISED if hot or suggested else PANEL,GOLD if hot or suggested else STROKE,3)
	if key_w+title_w+32<=r.size.x:
		txt(r.position+Vector2(10,23),title,15,INK,semibold)
		txt(r.position+Vector2(6,23),key,15,WARN if key=="—" else GOLD,semibold,r.size.x-16,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		center(Rect2(r.position,Vector2(r.size.x,17)),title,14,INK)
		center(Rect2(r.position+Vector2(0,17),Vector2(r.size.x,17)),key,14,GOLD)

func draw_map() -> void:
	var r := minimap()
	box(minimap_frame(),GLASS,STROKE)
	draw_rect(r,Color("173a50") if field._water else Color("374d40"))
	if sim.terrain.mixed:
		for area in sim.terrain.rects:
			var corner := map_pixel(area.position)
			draw_rect(Rect2(corner,map_pixel(area.end)-corner),Color("1d526e"))
	elif not field._water:
		for p in sim.sites:
			draw_line(map_pixel(Practice.HOME),map_pixel(p),Color("988258"),3)
			draw_circle(map_pixel(p),7,GOLD,false,2,true)
		draw_line(map_pixel(sim.sites[0]),map_pixel(sim.sites[1]),Color("988258"),2)
	for u in sim.units:
		if u.hp<=0 or u.get("mode","") in ["sheltered","aboard"]: continue
		var c := WARN if u.enemy else (Color.WHITE if u.id in sim.active() else Color("64bafa"))
		draw_circle(map_pixel(u.pos),3.6 if u.kind in Practice.BUILDINGS else 2,c)
	draw_rect(r,STROKE,false,1)
	var outline := PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y),Vector2.ZERO]:
		outline.append(map_pixel(world(corner)))
	draw_polyline(outline,Color("e8f5ffee"),1.4,true)
	if live:
		for i in sim.match_run.current():
			var t: Dictionary = sim.match_run.tasks[i]
			if i!=sim.match_run.focus and t.point.is_finite():
				draw_circle(map_pixel(t.point),9,INK,false,2,true)
	if sim.mark.is_finite():
		draw_circle(map_pixel(sim.mark),10+sin(sim.elapsed*5)*2,GOLD,false,2.3,true)
		draw_circle(map_pixel(sim.mark),3.5,GOLD)
	if sim.match_run:
		for event in sim.match_run.attacks:
			var age: float = sim.elapsed-event.start
			if age<5.0:
				draw_circle(map_pixel(event.point),12+fmod(age,1.0)*8,WARN,false,2.3,true)
	if field._water or sim.terrain.mixed: return
	for point in [Practice.HOME,sim.sites[0],sim.sites[1]]:
		var coords := map_pixel(point)+Vector2(-33,-28)
		var label := "Home" if point==Practice.HOME else ("North" if point==sim.sites[0] else "East")
		center(Rect2(coords,Vector2(64,20)),label,15,INK)

func guide() -> void:
	if sim.pending=="ability_attack_ground":
		for id in sim.active():
			var engine: Dictionary=sim.units[id]
			if engine.kind!="mangonel": continue
			draw_set_transform(screen(engine.pos),0,TILT)
			for reach in [Practice.Stats.DATA.mangonel.minimum*Practice.Stats.TILE,sim.weapon_range("mangonel")]:
				draw_circle(Vector2.ZERO,reach*field.zoom,Color(INK,0.6),false,4,true)
				draw_circle(Vector2.ZERO,reach*field.zoom,GOLD,false,1.6,true)
			draw_set_transform(Vector2.ZERO)
			if pointer_inside and battlefield_point(pointer):
				var distance: float=engine.pos.distance_to(world(pointer))
				var invalid: bool=distance<Practice.Stats.DATA.mangonel.minimum*Practice.Stats.TILE
				draw_set_transform(pointer,0,TILT)
				draw_circle(Vector2.ZERO,Practice.Volley.BLAST*field.zoom,Color(WARN if invalid else GOLD,0.22))
				draw_set_transform(Vector2.ZERO)
			break
	# Show the effective radius of the hovered defense, including whether
	# its current garrison can fire. Leave the field clear at other times.
	if sim.lethal and hover>=0 and hover<sim.units.size():
		var post: Dictionary=sim.units[hover]
		if post.kind in sim.safety.SHELTERS:
			var reach := Practice.Combat.threat_range(sim,post)
			if reach>0:
				draw_set_transform(screen(post.pos),0,TILT)
				draw_circle(Vector2.ZERO,reach*field.zoom,Color(INK,0.6),false,4,true)
				draw_circle(Vector2.ZERO,reach*field.zoom,WARN if post.enemy else GOLD,false,1.6,true)
				draw_set_transform(Vector2.ZERO)
	if live:
		for task in sim.match_run.tasks:
			if task.point==sim.mark or not task.point.is_finite() or not in_view(task.point): continue
			if task.get("defense",false):
				if task.state=="open": icon("shield",screen(task.point)-Vector2(0,53),20,WARN)
				continue
			if task.state!="open" and not task.get("maintain",false): continue
			draw_set_transform(screen(task.point),0,TILT)
			draw_circle(Vector2.ZERO,task.radius*field.zoom,Color("20312c98"),false,5,true)
			draw_circle(Vector2.ZERO,task.radius*field.zoom,Color("f6f4e9cf"),false,2,true)
			draw_set_transform(Vector2.ZERO)
	if sim.mark.is_finite() and track!=8 and (not live or sim.match_run.focus>=0):
		var p := screen(sim.mark)
		if in_view(sim.mark) and live and sim.match_run.tasks[sim.match_run.focus].get("defense",false):
			icon("shield",p-Vector2(0,53),26,GOLD)
		elif in_view(sim.mark):
			var rad := (58.0+sin(sim.elapsed*4)*4)*field.zoom
			if live:
				rad = sim.match_run.tasks[sim.match_run.focus].radius*field.zoom
			draw_set_transform(p,0,TILT)
			draw_circle(Vector2.ZERO,rad,Color("ffdb5a29"))
			draw_circle(Vector2.ZERO,rad,Color("34221199"),false,6,true)
			draw_circle(Vector2.ZERO,rad,Color("ffdf76"),false,3,true)
			draw_set_transform(Vector2.ZERO)
			var arrow := p-Vector2(0,rad*0.75+18)
			draw_colored_polygon(PackedVector2Array([arrow+Vector2(-10,-9),arrow+Vector2(10,-9),arrow+Vector2(0,3)]),Color("ffde75"))
		else:
			var dir := (p-size/2).normalized()
			var limit := size/2-Vector2(62,181)
			var to := size/2+dir*minf(limit.x/maxf(absf(dir.x),0.001),limit.y/maxf(absf(dir.y),0.001))
			draw_circle(to,21,GLASS)
			draw_set_transform(to,dir.angle())
			icon("arrow-right",Vector2.ZERO,23)
			draw_set_transform(Vector2.ZERO)
	if order_point.is_finite() and order_end>sim.elapsed:
		var at := screen(order_point)
		var remaining := (order_end-sim.elapsed)/0.55
		var radius := 14+18*(1-remaining*remaining)
		draw_circle(at,radius,Color(BG,remaining*0.75),false,4,true)
		draw_circle(at,radius,Color(cue_color(order_icon),remaining),false,2,true)
		if order_icon and pointer.distance_to(at)>32: draw_cue(order_icon,at,minf(1,remaining*2))
	if (sim.pending.begins_with("build_") or sim.pending.begins_with("landmark_")) and pointer_inside and battlefield_point(pointer):
		draw_circle(pointer,45*field.zoom,Color("83fff178"),true)
		draw_circle(pointer,45*field.zoom,INK,false,1.5,true)

func pause_screen() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("070f14c9"))
	targets.clear()
	var p := size/2 - Vector2(260,253)
	box(Rect2(p,Vector2(520,506)),PANEL,STROKE,10)
	center(Rect2(p+Vector2(0,36),Vector2(520,28)),"Paused",16,GOLD)
	center(Rect2(p+Vector2(0,72),Vector2(520,59)),session_title(),26,INK,BOOK)
	btn(Rect2(p+Vector2(58,155),Vector2(404,56)),"Resume","pause","play",true)
	btn(Rect2(p+Vector2(58,225),Vector2(404,56)),"Retry this setup" if live else "Restart drill","repeat","rotate-ccw")
	btn(Rect2(p+Vector2(58,295),Vector2(404,56)),"End run and edit controls","controls","keyboard")
	btn(Rect2(p+Vector2(58,365),Vector2(404,56)),"Back to drills","leave","chevron-left")
	if OS.has_feature("web"):
		screen_button(Rect2(p+Vector2(58,436),Vector2(404,48)))
		return
	center(Rect2(p+Vector2(0,439),Vector2(520,33)),"Only completed runs are saved.",15,MUTED)
