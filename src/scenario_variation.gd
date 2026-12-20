extends RefCounted
## Transform a copy of an authored setup before spawning. The saved design,
## editor and first-round preview retain the original coordinates.
const Spec = preload("res://src/scenario_spec.gd")
const NORTH := Vector2i(2350,850)
const EAST := Vector2i(3300,2750)

static func apply(source: Dictionary, seed_value: int, attempt: int, alternate := false) -> Dictionary:
	if source.is_empty() or (not alternate and (attempt==0 or not source.vary)): return source
	var mix: String = source.get("mix","")
	if mix=="" or (mix=="withdraw" and source.get("decision",false)): return source
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x392CD
	# At least one alternate in even the shortest two-round set. Following
	# attempts depend on the seed so alternating blindly isn't a solution.
	var flip := alternate or attempt==1 or rng.randf()<0.5
	var d := source.duplicate(true)
	if mix=="views":
		flip=alternate or attempt==1 or ((seed_value>>(attempt+1))&1)==1
	match mix:
		"wings","escort","withdraw":
			if flip: _mirror(d,mix=="wings")
			_schedule(d,rng)
		"base":
			# The home hotkey and terrain remain anchored on the TC. Reflect
			# crews, resource camps, building plots and rallies together.
			if flip: _mirror(d,false,4200)
			_schedule(d,rng)
		"fronts","views":
			if flip: _swap_sites(d)
			_schedule(d,rng)
		"counters":
			# Rotate the entire counter triangle. Changing just the first
			# enemy can demand both fronts train out of one building at once.
			var producers := []
			for row in d.units:
				if row.at==0 and not row.enemy: producers.append(row.kind)
			if flip and ["stable","archery_range","barracks"].all(func(b):return b in producers):
				var triangle := ["knight","spearman","archer"]
				# The opening cavalry counter to archers can rout the later
				# wave before the new counter makes contact. Lead with spears.
				for g in d.goals:
					if g.rule!="counter": continue
					var wave: Dictionary = d.units[g.subject]
					if wave.kind in triangle: wave.kind=triangle[(triangle.find(wave.kind)+1)%3]
			_schedule(d,rng)
		"approach":
			for row in d.units:
				if row.enemy and row.get("role","raid")=="raid": _rotate(row,rng.randf_range(0.55,1.15)*(-1 if rng.randf()<0.5 else 1))
	preload("res://src/economy_examples.gd").vary(d,rng,flip)
	# Authors can edit the presets. Reject a transformed setup at a map
	# boundary or a change that would invalidate its references.
	return d if Spec.validate(d)=="" else source

static func _schedule(d: Dictionary, rng: RandomNumberGenerator) -> void:
	# Keep arrivals, alarms and objective windows on the same clock. Adjacent
	# cues can move together without reversing their order or losing time.
	var shift := rng.randi_range(0,2)
	for u in d.units:
		if u.at>=3: u.at+=shift
		if not u.enemy or u.get("role","raid")!="raid": continue
		# Vary the opening cue in reaction drills. Keep the first attempt
		# as authored and leave time for the projectile to reach its mark.
		if u.get("lead",0)>=2 and d.goals.size()==1 and d.goals[0].rule in ["dodge","brace","bait"]:
			var slack: int=d.goals[0].limit-u.at-u.lead-u.get("late",0)
			if slack>=4 and u.lead<60: u.lead+=rng.randi_range(0,1)
		if u.count>=4 and rng.randf()<0.35: u.count-=1
		_rotate(u,rng.randf_range(-0.18,0.18))
	for g in d.goals:
		if g.after<0 and g.at>=3: g.at+=shift

static func _rotate(row: Dictionary, angle: float) -> void:
	var dest := Vector2(row.tx,row.ty)
	var offset := (Vector2(row.x,row.y)-dest).rotated(angle).round()
	var bounds := Rect2(100,100,4000,3800)
	if not bounds.has_point(dest+offset): return
	if row.flank and not bounds.has_point(Vector2(row.altx,row.alty)+offset): return
	row.x=int(dest.x+offset.x)
	row.y=int(dest.y+offset.y)

static func _mirror(d: Dictionary, horizontal: bool, span := 0) -> void:
	var axis := "x" if horizontal else "y"
	var low := 4200
	var high := 0
	for row in d.units:
		low=mini(low,row[axis])
		high=maxi(high,row[axis])
	# Keep the same section of the map. Reflect positions together, including
	# raid destinations and the points used for directed group orders.
	if d.get("terrain","land")=="mixed":
		span=4200
		for area in d.water:
			area[axis]=span-area[axis]-area["w" if horizontal else "h"]
	if span==0: span=low+high
	d[axis]=span-d[axis]
	for view in d.get("bookmarks",[]): view[axis]=span-view[axis]
	for row in d.units:
		row[axis]=span-row[axis]
		if not row.enemy: continue
		row["t"+axis]=span-row["t"+axis]
		if row.flank: row["alt"+axis]=span-row["alt"+axis]
	for g in d.goals:
		if g.rule in Spec.AREAS or g.get("directed",false): g[axis]=span-g[axis]
	if horizontal: _relabel(d,{"west":"east","east":"west","left":"right","right":"left"})
	else: _relabel(d,{"north":"south","south":"north","northern":"southern","southern":"northern"})

static func _other_site(p: Vector2i) -> Vector2i:
	if p.distance_to(NORTH)<500: return EAST+(p-NORTH)
	if p.distance_to(EAST)<500: return NORTH+(p-EAST)
	return p

static func _swap_sites(d: Dictionary) -> void:
	# Sacred Sites and the home base are drawn at permanent landmarks.
	# Exchange the forces using those landmarks, not the landmarks themselves.
	if d.get("mix","")!="views":
		for view in d.get("bookmarks",[]):
			var at := _other_site(Vector2i(view.x,view.y))
			view.x=at.x
			view.y=at.y
	var camera := _other_site(Vector2i(d.x,d.y))
	d.x=camera.x
	d.y=camera.y
	for row in d.units:
		var p := Vector2i(row.x,row.y)
		if row.enemy:
			var dest := Vector2i(row.tx,row.ty)
			var new_dest := _other_site(dest)
			p+=new_dest-dest
			row.tx=new_dest.x
			row.ty=new_dest.y
			if row.flank:
				var alt := _other_site(Vector2i(row.altx,row.alty))
				row.altx=alt.x
				row.alty=alt.y
		else: p=_other_site(p)
		row.x=p.x
		row.y=p.y
	for g in d.goals:
		if g.rule not in Spec.AREAS and not g.get("directed",false): continue
		var p := _other_site(Vector2i(g.x,g.y))
		g.x=p.x
		g.y=p.y
		if d.get("mix","")=="views" and g.rule=="camera" and g.get("precise",false) and g.slot in [1,2]:
			g.slot=3-g.slot
			var before := "apply_camera_location_"+str(3-g.slot)
			var after := "apply_camera_location_"+str(g.slot)
			g.hint=g.hint.replace(before,after)
			for step in g.get("guide",[]):
				step.text=step.text.replace(before,after)
				if step.get("command")==before: step.command=after
	# The directions in a description of the fixed slot assignments still
	# apply when the attack changes site.
	var fixed_slots: bool=d.get("mix","")=="views" and d.goals.any(func(g):return g.rule=="camera" and g.get("precise",false))
	var original: String=d.description
	_relabel(d,{"north":"east","east":"north","northern":"eastern","eastern":"northern"})
	if fixed_slots: d.description=original

static func _relabel(d: Dictionary, words: Dictionary) -> void:
	# Whole words leave unrelated text and [hotkey_tokens] intact.
	var pattern := RegEx.create_from_string("(?i)\\b("+"|".join(words.keys())+")\\b")
	var rows: Array = [d]+d.goals
	for goal in d.goals: rows.append_array(goal.get("guide",[]))
	for row in rows:
		for key in ["title","description","hint","text"]:
			if not row.has(key): continue
			var text: String = row[key]
			var found := pattern.search_all(text)
			found.reverse()
			for hit in found:
				var word := hit.get_string()
				var replacement: String = words[word.to_lower()]
				if word[0]==word[0].to_upper(): replacement=replacement.capitalize()
				text=text.left(hit.get_start())+replacement+text.substr(hit.get_end())
			row[key]=text
