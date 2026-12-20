extends RefCounted
## Rectangles describe water. Their edges partition the world exactly, so
## a narrow channel or causeway survives without rasterizing to a coarse grid.
## Cells connect by edges only. Corner contacts never create a route.
const SIDE := 4200.0
const LIMIT := Vector2(SIDE,SIDE)
const DOCK_REACH := 75.0
const FOUNDATION := 50.0

var mixed := false
var sea := false
var rects: Array[Rect2] = []
var shores: Array = [] # [start, end, normal towards water, water component, land component]
var _x: Array[float] = []
var _y: Array[float] = []
var _cols := 0
var _cells: Array[Rect2] = []
var _wet: Array[bool] = []
var _region: Array[int] = []
var _graph := AStar2D.new()

static func validate(d: Dictionary, ships: Array, buildings: Array) -> String:
	var mode = d.get("terrain","land")
	if mode not in ["land","water","mixed"]: return "Choose land, water or a mixed map."
	var areas = d.get("water",[])
	if not areas is Array or areas.size()>24: return "Use up to 24 water areas."
	if mode=="mixed" and areas.is_empty(): return "Add a water area to the map."
	if mode!="mixed" and not areas.is_empty(): return "Switch to a mixed map to use water areas."
	for i in areas.size():
		var r = areas[i]
		if not r is Dictionary: return "Choose a water area on the map."
		for key in ["x","y","w","h"]:
			var v = r.get(key)
			if not (v is int or v is float) or not is_finite(v) or v!=floor(v) or v<0 or v>SIDE:
				return "Check water area %d."%(i+1)
			r[key]=int(v)
		if r.w<32 or r.h<32 or r.x+r.w>SIDE or r.y+r.h>SIDE:
			return "Keep water area %d on the map and at least 32 units wide and tall."%(i+1)
	var terrain = new()
	terrain.setup(d)
	if terrain.mixed and terrain.shores.is_empty(): return "Leave some land on a mixed map."
	for i in d.units.size():
		var row: Dictionary = d.units[i]
		var pos := Vector2(row.x,row.y)
		if row.kind in buildings:
			if not terrain.can_build(row.kind,pos):
				if row.kind=="dock": return "Place dock %d on a shoreline or a water map."%(i+1)
				return "Move building %d clear of the water."%(i+1)
		elif terrain.is_water(pos)!=(row.kind in ships):
			return "Move placement %d onto %s."%[i+1,"water" if row.kind in ships else "land"]
	for i in d.goals.size():
		var g: Dictionary = d.goals[i]
		var p := Vector2(g.x,g.y)
		if g.rule in ["build","landmark","relocate"] and not terrain.can_build(g.key if g.rule!="landmark" else "landmark",p):
			return "Choose a valid building site for objective %d."%(i+1)
		if g.rule in ["embark","land"]:
			if not terrain.mixed: return "Use a mixed map for transport objectives."
			if g.rule=="land" and terrain.is_water(p): return "Choose a landing point on land for objective %d."%(i+1)
			var unit: Dictionary = d.units[g.subject]
			var start := Vector2(unit.x,unit.y)
			var route := false
			var too_late := true
			for ship in d.units:
				if ship.enemy or ship.kind!="transport_ship": continue
				if g.after<0 and ship.at>=g.at+g.limit: continue
				too_late=false
				var berth := Vector2(ship.x,ship.y)
				if terrain.landing(berth,start).is_empty(): continue
				if g.rule=="land":
					var pair: Array = terrain.landing(berth,p)
					if pair.is_empty() or pair[1].distance_to(p)>g.radius: continue
				route=true
				break
			if too_late: return "Place a transport before the deadline for objective %d."%(i+1)
			if not route: return "Place a transport and a reachable shore inside the landing area for objective %d."%(i+1) if g.rule=="land" else "Place a transport that can reach the shore for objective %d."%(i+1)
	return ""

func setup(design: Dictionary) -> void:
	sea = design.get("terrain","land")=="water"
	mixed = design.get("terrain","land")=="mixed"
	rects.clear()
	shores.clear()
	_cells.clear()
	_wet.clear()
	_region.clear()
	_graph.clear()
	if not mixed: return
	_x.assign([0.0,SIDE])
	_y.assign([0.0,SIDE])
	for r in design.water:
		var area := Rect2(r.x,r.y,r.w,r.h)
		rects.append(area)
		for edge in [area.position,area.end]:
			if edge.x not in _x: _x.append(edge.x)
			if edge.y not in _y: _y.append(edge.y)
	_x.sort()
	_y.sort()
	_cols=_x.size()-1
	for j in _y.size()-1:
		for i in _cols:
			var cell := Rect2(_x[i],_y[j],_x[i+1]-_x[i],_y[j+1]-_y[j])
			var id := _cells.size()
			_cells.append(cell)
			_wet.append(rects.any(func(r):return r.has_point(cell.get_center())))
			_region.append(-1)
			_graph.add_point(id,cell.get_center())
			if i>0: _join(id,id-1,cell.position,cell.position+Vector2(0,cell.size.y),Vector2.RIGHT)
			if j>0: _join(id,id-_cols,cell.position,cell.position+Vector2(cell.size.x,0),Vector2.DOWN)
	for root in _cells.size():
		if _region[root]!=-1: continue
		_region[root]=root
		var stack := [root]
		while not stack.is_empty():
			var id: int=stack.pop_back()
			for neighbor in _graph.get_point_connections(id):
				if _region[neighbor]!=-1: continue
				_region[neighbor]=root
				stack.append(neighbor)
	for shore in shores:
		shore[3]=_region[shore[3]]
		shore[4]=_region[shore[4]]

func _join(a: int,b: int,start: Vector2,end: Vector2,normal: Vector2) -> void:
	if _wet[a]==_wet[b]: _graph.connect_points(a,b)
	elif _wet[a]: shores.append([start,end,normal,a,b])
	else: shores.append([start,end,-normal,b,a])

func _cell(p: Vector2) -> int:
	var i := clampi(_x.bsearch(p.x,false)-1,0,_cols-1)
	var j := clampi(_y.bsearch(p.y,false)-1,0,_y.size()-2)
	return j*_cols+i

func is_water(p: Vector2) -> bool:
	return _wet[_cell(p)] if mixed else sea

func reachable(start: Vector2,goal: Vector2) -> bool:
	return not mixed or _region[_cell(start)]==_region[_cell(goal)]

func can_build(kind: String,p: Vector2) -> bool:
	if not mixed: return sea==(kind=="dock")
	if kind=="dock":
		for edge in shores:
			if Geometry2D.get_closest_point_to_segment(p,edge[0],edge[1]).distance_squared_to(p)<=DOCK_REACH*DOCK_REACH:
				return true
		return false
	for r in rects:
		if r.grow(FOUNDATION).has_point(p): return false
	return true

func nearest(p: Vector2,water: bool,component := -1) -> Vector2:
	p=p.clamp(Vector2.ZERO,LIMIT)
	if not mixed: return p if water==sea else Vector2.INF
	var id := _cell(p)
	if _wet[id]==water and (component<0 or _region[id]==component): return p
	var dist := INF
	var best := Vector2.INF
	for i in _cells.size():
		if _wet[i]!=water or (component>=0 and _region[i]!=component): continue
		var r := _cells[i]
		var inset := (r.size*0.4).min(Vector2(5,5))
		var q := p.clamp(r.position+inset,r.end-inset)
		var d := q.distance_squared_to(p)
		if d<dist:
			dist=d
			best=q
	return best

# Preserve the authored bank when random spread, a formation slot or a
# producer's exit offset would otherwise spawn a unit across the channel.
func spawn_point(kind: String,p: Vector2,origin: Vector2,ship: bool,building: bool) -> Vector2:
	if not mixed: return p.clamp(Vector2(90,90),Vector2(4110,3940))
	p=p.clamp(Vector2.ZERO,LIMIT)
	if building: return p if can_build(kind,p) and reachable(origin,p) else origin
	var anchor := nearest(origin,ship)
	return nearest(p,ship,_region[_cell(anchor)])

func landing(ship: Vector2,land: Vector2) -> Array:
	if not mixed or not is_water(ship) or is_water(land): return []
	var water_id := _region[_cell(ship)]
	var land_id := _region[_cell(land)]
	var best := INF
	var pair := []
	for edge in shores:
		if edge[3]!=water_id or edge[4]!=land_id: continue
		var a: Vector2=edge[0]
		var b: Vector2=edge[1]
		var trim := a.direction_to(b)*minf(5,a.distance_to(b)*0.4)
		var point := Geometry2D.get_closest_point_to_segment(land,a+trim,b-trim)
		var dist := point.distance_squared_to(land)
		if dist>=best: continue
		var water: Vector2 = point+edge[2]*5
		var beach: Vector2 = point-edge[2]*5
		if _region[_cell(water)]!=water_id: water=point+edge[2]*0.4
		if _region[_cell(beach)]!=land_id: beach=point-edge[2]*0.4
		best=dist
		pair=[water,beach]
	return pair

# Trace each crossed cell rather than sampling at fixed intervals. At a
# corner both orthogonal neighbors must be open to take the diagonal.
func _clear(a: Vector2,b: Vector2) -> bool:
	var id := _cell(a)
	var end := _cell(b)
	var delta := b-a
	var sx := 1 if delta.x>0 else -1
	var sy := _cols if delta.y>0 else -_cols
	while id!=end:
		var r := _cells[id]
		var x := INF
		var y := INF
		if id%_cols!=end%_cols: x=((r.end.x if sx>0 else r.position.x)-a.x)/delta.x
		if floori(float(id)/_cols)!=floori(float(end)/_cols): y=((r.end.y if sy>0 else r.position.y)-a.y)/delta.y
		if x==y:
			if _wet[id+sx]!=_wet[id] or _wet[id+sy]!=_wet[id]: return false
			id+=sx+sy
		elif x<y: id+=sx
		else: id+=sy
		if _wet[id]!=_wet[end]: return false
	return true

func can_step(start: Vector2,goal: Vector2) -> bool:
	return not mixed or (reachable(start,goal) and _clear(start,goal))

func _path(start: Vector2,goal: Vector2) -> Array[Vector2]:
	var result: Array[Vector2]=[]
	var origin := _cell(start)
	goal=nearest(goal,_wet[origin],_region[origin])
	if _clear(start,goal):
		result.append(goal)
		return result
	var ids := _graph.get_id_path(origin,_cell(goal))
	# Follow the A* corridor. Place bends just inside each cell instead
	# of visiting the center of very large regions along the coast.
	var bends: Array[Vector2]=[]
	for i in range(1,ids.size()):
		var cell := _cells[ids[i]]
		var prev := _cells[ids[i-1]]
		var inset := (cell.size*0.4).min(Vector2(8,8))
		var into := cell.get_center().direction_to(prev.get_center())
		var toward := goal.clamp(cell.position+inset,cell.end-inset)
		if into.x!=0: toward.x=cell.end.x-inset.x if into.x>0 else cell.position.x+inset.x
		else: toward.y=cell.end.y-inset.y if into.y>0 else cell.position.y+inset.y
		bends.append(toward)
	bends.append(goal)
	var here := start
	var i := 0
	while i<bends.size():
		var j := bends.size()-1
		while j>i and not _clear(here,bends[j]): j-=1
		here=bends[j]
		result.append(here)
		i=j+1
	return result

# Navigation is separate from the player's Shift queue. Replace a route
# on any new command, chase or external displacement. Consume the full step
# around bends so the same distance always takes the same simulation time.
func move(u: Dictionary,goal: Vector2,step: float) -> bool:
	if not mixed:
		u.pos=u.pos.move_toward(goal,step)
		return u.pos==goal
	var nav: Dictionary = u.get("navigation",{})
	if nav.is_empty() or nav.goal!=goal or nav.pos!=u.pos:
		nav={"goal":goal,"points":_path(u.pos,goal),"pos":u.pos}
		u.navigation=nav
	while not nav.points.is_empty():
		var point: Vector2=nav.points[0]
		var old: Vector2=u.pos
		u.pos=old.move_toward(point,step)
		nav.pos=u.pos
		if u.pos!=point: return false
		nav.points.pop_front()
		step=maxf(0,step-old.distance_to(point))
	return true
