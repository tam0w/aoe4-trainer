extends Node2D
## Original procedural artwork. World positions are the feet of the sprites.
## Geometry above the ground is drawn in local billboard space.

const INK := Color("182530")
const STEEL := Color("8ba3ab")
const IVORY := Color("ffeed0")
const GOLD := Color("fac365")
const DARK := Color("20281b6b")
const WOOD := Color("503626")
const TEAM := Color("268bf2")
const FOE := Color("da4636")

func _poly(color: Color, xy: Array) -> void:
	var points := PackedVector2Array()
	points.resize(xy.size()/2)
	for i in points.size():
		points[i] = Vector2(xy[2*i],xy[2*i+1])
	draw_colored_polygon(points,color)

func _line(color: Color, x: float,y: float, u: float,v: float, w: float = 1.0) -> void:
	draw_line(Vector2(x,y),Vector2(u,v),color,w,true)

func _box(color: Color, x: float,y: float,w: float,h: float) -> void:
	draw_rect(Rect2(x,y,w,h),color)

var _circle := PackedVector2Array()
func _oval(color: Color, x: float, y: float, rx: float, ry: float) -> void:
	if _circle.is_empty():
		for i in 20:
			_circle.append(Vector2.from_angle(TAU*i/20.0))
	draw_colored_polygon(Transform2D(Vector2(rx,0),Vector2(0,ry),Vector2(x,y))*_circle,color)

func _ring(color: Color, x: float,y: float,rx: float,ry: float,w: float) -> void:
	var path := PackedVector2Array()
	for i in 49:
		path.append(Vector2(x,y) + Vector2.from_angle(TAU*i/48.0)*Vector2(rx,ry))
	draw_polyline(path,color,w,true)

func _flag(x: float, y: float, height: float, team: Color, t: float) -> void:
	var top := y-height
	var wave := sin(4*t + x)*2
	_line(WOOD,x,y,x,top-4,3)
	_line(GOLD,x-0.8,top+16,x-0.8,top-4,1)
	_poly(team.darkened(0.4),[x+2,top, x+16,top-3, x+35,top+wave, x+29,top+6+wave, x+34,top+14+wave, x+16,top+11,x+2,top+14])
	_poly(team,[x+2,top,x+16,top-3,x+19,top-1,x+17,top+11,x+2,top+14])
	_line(team.lightened(0.5),x+2,top,x+16,top-3)
	_poly(IVORY,[x+6,top+5,x+10,top+1,x+14,top+5,x+10,top+9])
	_oval(GOLD,x,top-3,2,2)

var sim
var show_landing_zone := false
var health_bars := 0
var zoom: float = 1.0
var angle: float = 0.0
var view_size := Vector2(1440,900)

const HOME := Vector2(900,2100)
const Spec = preload("res://src/scenario_spec.gd")
const BUILDINGS = Spec.BUILDINGS
const Stats = preload("res://src/combat_stats.gd")
var _roads: Array[PackedVector2Array] = []
var _woods: Array[Vector3] = []
var _ground_bits: Array[Vector3] = []
var _world := Transform2D.IDENTITY
# The grass tile is identical in every scenario.
static var _ground: Texture2D
static var _sea: Texture2D
var _water := false
var _beaches: Array = []
var _terrain: Node2D
const PAN_MARGIN := 180.0
var _terrain_transform := Transform2D.IDENTITY
var _last_view_size := Vector2.ZERO
var _label_font := FontVariation.new()

# Flatten the many pieces of foliage and troop art once on the GPU. At
# runtime a tree or character costs one textured quad, even when zoomed out.
const PEOPLE := Spec.PEOPLE
const VEHICLES := Spec.SIEGE + Spec.SHIPS + ["trader"]
const ACTORS := ["archer","knight","spearman","villager","monk","horseman","scout","manatarms","crossbowman","handcannoneer"]
var _is_atlas := false
var _atlas: Texture2D

func _allocate_atlas() -> void:
	var atlas_view := SubViewport.new()
	atlas_view.size = Vector2i(1280,259+ACTORS.size()*178)
	atlas_view.transparent_bg = true
	atlas_view.disable_3d = true
	atlas_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter = get_script().new()
	painter._is_atlas = true
	painter.zoom = 2.0
	atlas_view.add_child(painter)
	add_child(atlas_view)
	_atlas = atlas_view.get_texture()

func _paint_atlas() -> void:
	for n in 2:
		_at(Vector2(128+n*256,220))
		_tree(n==1)
	for n in 6:
		_at(Vector2(552+n*80,40))
		_grass_sprite(n)
	# The 16 vehicle portraits fit above the animation strips.
	for n in VEHICLES.size():
		_at(_portrait_rect(n).position + Vector2(48,67),0.32)
		_vehicle(VEHICLES[n],TEAM,0)
	for n in ACTORS.size():
		for j in 10:
			var kind: String = ACTORS[n]
			_at(Vector2(j*128+60,n*178+401))
			_unit(kind,TEAM if j<5 else FOE,TAU*(j%5)/5.0,true,kind in ["knight","scout","horseman"])

func _ready() -> void:
	if _is_atlas:
		return
	_allocate_atlas()
	_terrain = Node2D.new()
	_terrain.show_behind_parent = true
	_terrain.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_terrain.draw.connect(_draw_terrain)
	add_child(_terrain)
	_label_font.base_font = load("res://assets/fonts/manrope.ttf")
	_label_font.variation_opentype = {"weight": 600}
	if not _ground: _bake_land()

func reset_map() -> void:
	_roads.clear()
	_woods.clear()
	_ground_bits.clear()
	_last_view_size = Vector2.ZERO
	_water = sim.terrain.sea
	_beaches.clear()
	if (_water or sim.terrain.mixed) and not _sea: _bake_sea()
	if _water: return
	if sim.terrain.mixed: _shorelines()
	_trail([Vector2(-400,2510),Vector2(420,2070),HOME,Vector2(1490,1860),Vector2(1640,1470),Vector2(2010,1320),sim.sites[0],Vector2(2630,350),Vector2(3090,-200)])
	_trail([Vector2(4870,2800),Vector2(3760,2970),sim.sites[1],Vector2(2750,2700),Vector2(2510,2450),Vector2(1870,2510),Vector2(1360,2290),HOME])
	_trail([sim.sites[0],Vector2(2700,1140),Vector2(3210,1280),Vector2(3380,1690),Vector2(3210,2210),sim.sites[1],Vector2(3070,3350),Vector2(3200,4020),Vector2(3590,4670)])
	_trail([Vector2(990,4680),Vector2(1260,3700),Vector2(800,3200),Vector2(600,2700),HOME,Vector2(910,1710),Vector2(460,1030),Vector2(800,-180)])
	_sprinkle()
	if sim.match_run or sim.terrain.mixed or sim.lethal:
		_woods = _woods.filter(func(v):return _tree_allowed(Vector2(v.x,v.y)))
	if sim.terrain.mixed:
		_ground_bits = _ground_bits.filter(func(v):return not sim.terrain.is_water(Vector2(v.x,v.y)))

# Clear the canopy around starting formations, buildings and the paths
# of scheduled raids. Keep this pass in map setup, away from the draw loop.
func _tree_allowed(p: Vector2) -> bool:
	if sim.terrain.mixed and not sim.terrain.can_build("house",p): return false
	for u in sim.units:
		var radius := 180.0 if u.kind in BUILDINGS else 100.0
		if p.distance_squared_to(u.pos)<radius*radius: return false
	if sim.match_run and "design" in sim.match_run.scenario:
		for row in sim.match_run.scenario.design.units:
			var origin := Vector2(row.x,row.y)
			if row.at>0 and origin.distance_squared_to(p)<180*180: return false
			if not row.enemy or row.kind in BUILDINGS: continue
			var target := Vector2(row.tx,row.ty)
			if Geometry2D.get_closest_point_to_segment(p,origin,target).distance_squared_to(p)<135*135: return false
	return true

# Cache little variations in sand and foam at real land/water edges. The
# perimeter belongs to the union of all water areas, including islands.
func _shorelines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=sim.terrain_seed
	for edge in sim.terrain.shores:
		var a: Vector2=edge[0]
		var b: Vector2=edge[1]
		var n: Vector2=edge[2]
		var steps := ceili(a.distance_to(b)/16)
		var sand := PackedVector2Array()
		var foam := PackedVector2Array()
		var shallows := PackedVector2Array()
		for i in steps+1:
			var t := float(i)/steps
			var ripple := 0.0 if i==0 or i==steps else rng.randf_range(-2.7,2.7)
			var p := a.lerp(b,t)
			sand.append(p-n*(6+sin(t*steps*0.47)*2+ripple))
			foam.append(p+n*(2+ripple))
			shallows.append(p+n*(11+ripple))
		_beaches.append([sand,foam,shallows])

func _bake_land() -> void:
	# Cache a seamless meadow tile. The same terrain remains under every
	# foot as the camera pans, rotates and zooms.
	var noise := FastNoiseLite.new()
	noise.seed = 875
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 7
	noise.fractal_gain = 0.54
	noise.frequency = 0.005
	var palette := Gradient.new()
	palette.offsets = PackedFloat32Array([0,0.27,0.51,0.74,1])
	palette.colors = PackedColorArray([Color("5a755b"),Color("788d57"),Color("91a569"),Color("a8b675"),Color("cfba7a")])
	var source := noise.get_seamless_image(640,640)
	var rng := RandomNumberGenerator.new()
	rng.seed = 442
	var table: Array[Color] = []
	for n in 256:
		table.append(palette.sample(n/255.0))
	var image := Image.create(640,640,false,Image.FORMAT_RGB8)
	for y in 640:
		for x in 640:
			image.set_pixel(x,y,table[clampi(source.get_pixel(x,y).r8 + rng.randi_range(-9,9),0,255)])
	image.generate_mipmaps()
	_ground = ImageTexture.create_from_image(image)

func _bake_sea() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 431
	noise.frequency = 0.006
	noise.fractal_octaves = 4
	var source := noise.get_seamless_image(512,512)
	var image := Image.create(512,512,false,Image.FORMAT_RGB8)
	var shallow := Color("568c8e")
	var deep := Color("1d455e")
	for y in 512:
		for x in 512:
			image.set_pixel(x,y,deep.lerp(shallow,source.get_pixel(x,y).r))
	# Break up the water with short crests, anchored to the world.
	var rng := RandomNumberGenerator.new()
	rng.seed=231
	for i in 128:
		var x := rng.randi_range(2,480)
		var y := rng.randi_range(2,508)
		var length := rng.randi_range(5,28)
		var tint := image.get_pixel(x,y).lerp(Color("9cd3d5"),rng.randf_range(0.07,0.32))
		for j in length:
			var h := y+roundi(sin(5*float(j)/length))
			image.set_pixel(x+j,h,tint)
			image.set_pixel(x+j,h+1,tint)
	image.generate_mipmaps()
	_sea = ImageTexture.create_from_image(image)

func _trail(points: Array) -> void:
	if sim.match_run:
		var rng := RandomNumberGenerator.new()
		rng.seed = sim.terrain_seed + _roads.size()
		for i in range(1,points.size()-1):
			if points[i]!=HOME and points[i] not in sim.sites:
				points[i] += Vector2(rng.randi_range(-98,98),rng.randi_range(-98,98))
	var curve := Curve2D.new()
	curve.bake_interval = 35
	for i in points.size():
		var tangent: Vector2 = (points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)])*0.16
		curve.add_point(points[i],-tangent,tangent)
	_roads.append(curve.get_baked_points())

func _sprinkle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.terrain_seed
	for trail in _roads:
		for p in trail:
			for j in 2:
				var d := Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(8,64)
				_ground_bits.append(Vector3(p.x+d.x,p.y+d.y,5))
	for i in 5000:
		var x := rng.randf_range(-300,4500)
		var y := rng.randf_range(-300,4500)
		var kind := int(rng.randf() * 9)
		_ground_bits.append(Vector3(x,y,mini(kind,4)))
	var clusters := [Vector2(425,1650),Vector2(270,2330),Vector2(460,2510),
		Vector2(1390,1550),Vector2(1500,2500),Vector2(1810,540),
		Vector2(1850,1060),Vector2(2710,520),Vector2(3000,940),
		Vector2(2210,1490),Vector2(3650,2460),Vector2(2740,2370),
		Vector2(2680,3020),Vector2(3480,3200),Vector2(3720,3150)]
	for j in 80:
		clusters.append(Vector2(rng.randf_range(-200,4400),rng.randf_range(-200,4400)))
	for center in clusters:
		var kind := 1.0 if rng.randf()>0.36 else 2.0
		for j in rng.randi_range(7,24):
			var p:Vector2 = center+Vector2.from_angle(TAU*rng.randf())*rng.randf_range(0,205)
			if p.distance_to(sim.sites[0])<395 or p.distance_to(sim.sites[1])<420 or ((p-HOME)/Vector2(1.32,1)).length()<400:
				continue
			# Keep the ring and approaches legible, including the two camps
			# and the fallback positions a later wave can choose.
			if sim.match_run:
				var local := p-HOME
				if absf(local.x)<690 and absf(local.y)<510: continue
				if p.distance_to(sim.sites[0])<510 or p.distance_to(sim.sites[1])<510: continue
			var clear := true
			for trail in _roads:
				for v in trail:
					if p.distance_squared_to(v)<6724:
						clear = false
						break
				if not clear:
					break
			if clear:
				_woods.append(Vector3(p.x,p.y,kind+rng.randf()))

func _visible(p: Vector2, margin: float) -> bool:
	var q := (p - view_size*0.5).abs() - view_size*0.5
	return maxf(q.x,q.y) < margin * zoom

func _at(p: Vector2, scale: float = 1.0, mirror: bool = false) -> void:
	draw_set_transform(p,0.0,Vector2(-1 if mirror else 1,1)*zoom*scale)

func _draw() -> void:
	if _is_atlas:
		_paint_atlas()
		return
	if sim == null or _ground == null:
		return
	for site in sim.sites:
		if _water: break
		if sim.terrain.mixed and not sim.terrain.can_build("house",site): continue
		var pos:Vector2 = _world*site
		if _visible(pos,200):
			_at(pos)
			_shrine(sim.elapsed,sim._sites_held.has(site))
	if show_landing_zone:
		for shot in sim.volleys:
			if not shot.enemy: continue
			# Only show the footprint in guided practice. Free play relies
			# on the rocks, their shadows and the enemy's release animation.
			draw_set_transform_matrix(_world)
			for rock in shot.rocks:
				draw_circle(rock,sim.Volley.BLAST,Color("dc532923"))
				draw_circle(rock,sim.Volley.BLAST,Color("802813ac"),false,1.7,true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
	var buildings := []
	var army := []
	for u in sim.units:
		if u.hp <= 0 or u.get("mode","") in ["sheltered","aboard"]:
			continue
		var pos: Vector2 = _world*u.pos
		if _visible(pos,190):
			var bucket := buildings if u.kind in BUILDINGS else army
			bucket.append([pos,u])
	for layer in [buildings,army]:
		layer.sort_custom(func(a,b):return a[0].y<b[0].y)
		for item in layer:
			_at(item[0])
			_sprite(item[1])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if not sim.volleys.is_empty() or not sim.impacts.is_empty(): _siege_shots()
	for u in sim.units:
		if u.hp>0 and sim.Combat.AttackTiming.aiming(sim,u):
			var fraction: float=sim.Combat.AttackTiming.progress(sim,u)
			draw_arc(_world*u.pos,21*zoom,-PI/2,TAU*fraction-PI/2,24,FOE if u.enemy else GOLD,2*zoom,true)
		if u.hp>0 and u.has("emplacement") and sim.SiegeTiming.phase(sim,u):
			var progress: float=sim.SiegeTiming.progress(sim,u)
			draw_arc(_world*u.pos,25*zoom,-PI/2,TAU*progress-PI/2,24,FOE if u.enemy else GOLD,2*zoom,true)
		if sim.windup: continue
		var foot: bool=u.has("released_at")
		var at: float=u.released_at if foot else u.get("shot_at",-1.0)
		if at+0.24<=sim.elapsed: continue
		var from: Vector2=u.get("release_origin",u.pos) if foot else u.pos
		_draw_shot(u,from,u.released_end if foot else u.shot_end,(sim.elapsed-at)/0.24,foot)
	for shot in sim.projectiles:
		var shooter: Dictionary=sim.units[shot.source]
		var fraction: float=(sim.elapsed-shot.start)/(shot.end-shot.start)
		_draw_shot(shooter,shot.origin,sim.units[shot.target].pos,fraction,shooter.kind in sim.Combat.Tactics.RANGED)

func _draw_shot(u: Dictionary, from: Vector2, endpoint: Vector2, t: float, foot: bool) -> void:
	var start: Vector2 = _world*from - Vector2(0,27 if foot else (86 if u.kind=="outpost" else 115))*zoom
	var target: Vector2 = _world*endpoint - Vector2(0,25)*zoom
	var head := start.lerp(target,t)-Vector2(0,30*zoom*sin(PI*t))
	var tail := start.lerp(target,maxf(t-0.12,0))-Vector2(0,30*zoom*sin(PI*maxf(t-0.12,0)))
	draw_line(tail,head,INK,4*zoom,true)
	draw_line(tail,head,IVORY,1.6*zoom,true)
	draw_circle(head,2.5*zoom,FOE if u.enemy else GOLD)

func _siege_shots() -> void:
	for shot in sim.volleys:
		var t := clampf((sim.elapsed-shot.start)/(shot.end-shot.start),0,1)
		var arc := clampf(shot.origin.distance_to(shot.aim)*0.23,75,200)
		var height := (1.0-t)*(48+4*t*arc)
		for rock in shot.rocks:
			var path: Vector2=_world.basis_xform(rock-shot.origin)
			var shadow: Vector2=_world*shot.origin+path*t
			var head := shadow-Vector2(0,height)*zoom
			var velocity := path+Vector2(0,48+(8*t-4)*arc)*zoom
			var tail := head-velocity.normalized()*27*zoom
			draw_circle(shadow,5*zoom,Color("1e211b74"))
			draw_line(tail,head,Color("51342697"),4*zoom,true)
			draw_line(tail.lerp(head,0.35),head,Color("ffdc94cc"),2*zoom,true)
			draw_circle(head,6.4*zoom,INK,true,-1,true)
			draw_circle(head-Vector2(1,1)*zoom,4.1*zoom,Color("887453"),true,-1,true)
			draw_circle(head-Vector2(2,2)*zoom,2.3*zoom,IVORY)
	for impact in sim.impacts:
		var t := clampf((sim.elapsed-impact.time)/sim.Volley.IMPACT_DURATION,0,1)
		for rock in impact.rocks:
			_at(_world*rock)
			_oval(Color(DARK,0.4*(1-t)),0,0,19+t*12,10+t*6)
			for n in 7:
				var d:=Vector2.from_angle(TAU*n/7)*t*(37+6*(n%3))
				d.y=d.y*0.68-59*t*(1-t)
				draw_circle(d,9*(1-t)+2,Color("f4d694",0.78*(1-t)))
				draw_circle(d*1.2,3*(1-t),Color(INK,1-t))
	draw_set_transform_matrix(Transform2D.IDENTITY)

# Reuse a padded strip of scenery during a pan. Units and hit tests always
# use the current view. A jump, zoom or rotation rebuilds the strip immediately.
func refresh() -> void:
	_world = Transform2D(angle,Vector2.ZERO).scaled(Vector2(1.0,0.68)*zoom)
	_world.origin = view_size*0.5 - _world.basis_xform(sim.camera)
	var delta := _world.origin - _terrain_transform.origin
	if (_world.x != _terrain_transform.x or _last_view_size != view_size
			or delta.length_squared() > PAN_MARGIN*PAN_MARGIN):
		_last_view_size = view_size
		_terrain_transform = _world
		_terrain.position = Vector2.ZERO
		_terrain.queue_redraw()
	else:
		_terrain.position = delta
	queue_redraw()

func _draw_terrain() -> void:
	_terrain.draw_set_transform_matrix(_terrain_transform)
	if _water:
		_terrain.draw_texture_rect(_sea,Rect2(-8000,-8000,20480,20480),true)
		_terrain.draw_rect(Rect2(0,0,4200,4200),Color("c7e6e797"),false,4)
		return
	_terrain.draw_texture_rect(_ground,Rect2(-8000,-8000,20480,20480),true)
	for path in _roads:
		_terrain.draw_polyline(path,Color("cdae7948"),95)
		_terrain.draw_polyline(path,Color("b5945e48"),72)
		_terrain.draw_polyline(path,Color("e3c58e77"),55)
		_terrain.draw_polyline(path,Color("cba77166"),24)
	# Sample the same world-space UVs in each rectangle so overlapping
	# water areas have no texture seam or internal bank.
	for beach in _beaches:
		_terrain.draw_polyline(beach[0],Color("998458ae"),34)
		_terrain.draw_polyline(beach[0],Color("e0c287"),21)
	for area in sim.terrain.rects:
		_terrain.draw_texture_rect_region(_sea,area,area,Color.WHITE,false,false)
	for beach in _beaches:
		_terrain.draw_polyline(beach[2],Color("80c7b245"),21)
		_terrain.draw_polyline(beach[1],Color("abcdb4bb"),7)
		_terrain.draw_polyline(beach[1],Color("f2f0daee"),2.5)
	_terrain.draw_rect(Rect2(0,0,4200,4200),Color("e8dfada8"),false,4)
	_grass()
	var trees: Array[Vector3] = []
	for v in _woods:
		var screen := _terrain_transform*Vector2(v.x,v.y)
		if _visible(screen,170 + PAN_MARGIN/zoom):
			trees.append(Vector3(screen.x,screen.y,v.z))
	trees.sort_custom(func(a,b):return a.y<b.y)
	for v in trees:
		_terrain.draw_set_transform(Vector2(v.x,v.y),0,Vector2.ONE*zoom*(0.64+0.74*fposmod(v.z,1.0)))
		_terrain.draw_texture_rect_region(_atlas,Rect2(-64,-110,128,128),Rect2(256 if v.z>=2 else 0,0,256,256))

func _grass() -> void:
	for bit in _ground_bits:
		var screen := _terrain_transform*Vector2(bit.x,bit.y)
		if not _visible(screen,24 + PAN_MARGIN/zoom):
			continue
		_terrain.draw_set_transform(screen,0,Vector2.ONE*zoom)
		var n := int(bit.z)
		_terrain.draw_texture_rect_region(_atlas,Rect2(-16,-16,32,32),Rect2(520+80*n,8,64,64))

func _grass_sprite(n: int) -> void:
	if n<=2:
		_poly(Color("52633980"),[-6,-8,-2,-1,0,-12,2,-3,7,-6,3,1,-3,0])
		_line(Color("d9dc87a8"),1,-2,4,-10,2)
		if n<2:
			var blossom := Color("fff5be") if n>0 else Color("ffb549")
			_oval(blossom,3,-10,2.5,2)
			_oval(blossom,-5,-6,2,2)
	elif n==3:
		_oval(DARK,1,1,10,4)
		_poly(Color("767866"),[-9,-1,-5,-8,3,-10,8,-3,6,2,-5,2])
		_poly(Color("b9baa1"),[-9,-1,-5,-8,3,-10,1,-4])
	elif n==4:
		_line(Color("53653530"),-6,-1,5,0,2)
		_line(Color("bfd380c5"),0,-3,7,-3,1.7)
	else:
		_oval(Color("97774444"),0,1,5,2)
		_oval(Color("dfbd86"),1,-1,3,1.5)


func _tree(oak: bool) -> void:
	_oval(Color("30452d33"),10,5,54,20)
	_oval(Color("24311f5d"),17,3,36,12)
	_box(WOOD,-4,-34,9,37)
	_box(Color("977149"),-3,-27,2,30)
	if oak:
		_oval(Color("754723"),2,-37,32,23)
		_oval(Color("af6929"),13,-46,23,22)
		_oval(Color("ca8732"),-11,-48,27,23)
		_oval(Color("e4a133"),6,-67,20,17)
		_oval(Color("f1bf50"),-9,-64,17,15)
		_oval(Color("f1b446"),-24,-51,10,12)
		_oval(Color("edc35b"),22,-56,7,6)
		_line(Color("ffdf7c"),-17,-72,-9,-75,4)
		_oval(Color("955b24"),-8,-31,12,6)
	else:
		for i in 3:
			var y := 0-i*20
			var w := 36-i*7
			var shadow := Color("1d433a").lightened(i*0.035)
			var sun := Color("357053").lightened(i*0.09)
			_poly(shadow,[0,y-61,w*0.63,y-29,w,y-18,w*0.54,y-19,w*0.6,y-12,3,y-14,-9,y-8,-w,y-18,-w*0.61,y-27])
			_poly(sun,[0,y-61,4,y-34,-7,y-26,-4,y-21,-19,y-22,-w,y-18,-w*0.55,y-37])
			_line(Color("839852"),-w*0.6,y-30,-w*0.28,y-43,2)

func _shrine(t: float, held: bool) -> void:
	_oval(Color("e7c2692c"),0,0,160,109)
	_ring(Color("fff1b4e8"),0,0,158,107,2)
	_ring(Color("926932e6"),0,0,153,104,1)
	_oval(Color("433e2c8c"),7,8,107,65)
	_oval(Color("88806a"),0,5,105,62)
	_oval(Color("d7c69a"),0,0,105,62)
	_ring(Color("9a8665"),0,0,90,53,2)
	for i in 20:
		var dir := Vector2.from_angle(i*TAU/20)*Vector2(1,0.59)
		draw_line(dir*90,dir*105,Color("7661479e"),1.5,true)
	_oval(Color("7e7261"),0,-2,70,42)
	_oval(Color("efe3bd"),0,-7,70,42)
	_ring(Color("bb8c46"),0,-7,58,33,2)
	_poly(Color("bd9147"),[-41,-7,0,-30,41,-7,0,16])
	_poly(Color("ebd49a"),[-30,-7,0,-23,30,-7,0,9])
	for i in [-1,1]:
		for j in 3:
			var x:float = i*[43,81,66][j]
			var y:float = [-42,-11,27][j]
			var h:float = [65,54,37][j]
			_oval(DARK,x+8,y,19,7)
			_poly(Color("655e54"),[x-12,y,x-9,y-h,x+10,y-h+2,x+12,y,x,y+6])
			_poly(Color("c0b38d"),[x-12,y,x-9,y-h,x+3,y-h+6,x,y+6])
			_poly(Color("fff0c3"),[x-9,y-h,x+1,y-h-4,x+10,y-h+2,x+3,y-h+6])
			_line(Color("887757"),x-6,y-h+13,x-6,y-11,2)
	if held:
		_ring(TEAM.lightened(0.3),0,0,156,106,5)
		_ring(TEAM,0,0,95,64,3)
	_flag(0,-10,103,TEAM if held else Color("ca6f30"),t)
	_oval(Color("ffdf8850"),0,-7,24+4*sin(t*3),11)
	_oval(Color("7d693d"),0,-8,11,5)
	_oval(Color("cfa84d"),0,-11,11,5)

func shows_health(u: Dictionary, selected: bool) -> bool:
	match health_bars:
		1: return true
		2: return false
	return selected or u.hp<1 or u.enemy or u.kind in Stats.SIEGE

func _heading(u: Dictionary) -> Vector2:
	if u.get("charging",false): return u.charge_direction*10
	if u.get("braced",false): return u.brace_direction
	if u.get("stunned_until",0.0)>sim.elapsed: return Vector2.ZERO
	if u.has("micro_heading"): return u.micro_heading
	if u.has("navigation") and not u.navigation.points.is_empty() and u.mode!="idle":
		return u.navigation.points[0]-u.pos
	return u.dest-u.pos

func _sprite(u: Dictionary) -> void:
	var building: bool = u.kind in BUILDINGS
	var rider: bool = u.kind in ["knight","horseman","scout"]
	var large: bool = u.kind in ["town_center","landmark","keep"]
	var color := FOE if u.enemy else TEAM
	var r := (89 if large else 63) if building else (22 if rider else 15)
	var h := (197 if large else 120) if building else (67 if rider else 50)
	if u.kind in VEHICLES:
		r = 37 if u.kind!="trader" else 29
		h = {"siege":92,"siege_tower":99,"trader":52,"carrack":96,"trade_ship":80,"galley":80,"hulk":84}.get(u.kind,69)
	var selected: bool = u.id in sim.selected
	_oval(DARK,r*0.2,1,r*1.03,r*0.43)
	if selected:
		_oval(Color("67d6ff51"),0,0,r,r*0.59)
		_ring(Color("12222d"),0,0,r,r*0.59,4)
		_ring(Color("e3ffff"),0,0,r,r*0.59,2.5)
	if building:
		var scale_factor := 1.17 if large else 0.91
		_at(_world*u.pos,scale_factor)
		if _water:
			_oval(Color("8ed2da65"),0,0,100,43)
			_oval(Color("315f63"),0,0,91,38)
			if u.kind!="dock": _oval(Color("af9b6f"),0,0,86,35)
		_building(u.kind,color,sim.elapsed)
		_at(_world*u.pos)
		if u.queue.size()>0:
			_box(INK,-10,10,20,17)
			_box(GOLD,-10,26,20*float(u.get("progress",0.0))/sim.queue_seconds(u),2)
			draw_string(_label_font,Vector2(-10,23),str(u.queue.size()),HORIZONTAL_ALIGNMENT_CENTER,20,13,GOLD)
		var inside: int=u.get("sheltered_count",0)+u.get("occupants",0)
		if inside>0:
			# A small house and count sit beside the separate production counter.
			_box(INK,13,10,39,18)
			_poly(IVORY,[17,18,23,13,29,18,27,18,27,24,19,24,19,18])
			_box(INK,22,20,2,4)
			draw_string(_label_font,Vector2(29,23),str(inside),HORIZONTAL_ALIGNMENT_CENTER,21,13,IVORY)
	elif u.kind in VEHICLES:
		var travel: Vector2 = _heading(u)
		var moving := travel.length_squared()>1
		var left: bool = _world.basis_xform(travel).x<0 if moving else u.enemy
		var bob: float = sin(sim.elapsed*2+u.id)*1.2 if u.kind in Spec.SHIPS else 0.0
		_at(_world*u.pos+Vector2(0,bob)*zoom,1,left)
		if moving and u.kind in Spec.SHIPS:
			for side in [-1,1]:
				_line(Color("d4f2ed80"),-20,side*4,-62,side*14,2)
		_vehicle(u.kind,color,sim.elapsed)
		_at(_world*u.pos)
	else:
		var travel: Vector2 = _heading(u)
		var moving: bool = travel.length_squared()>1 and sim.elapsed>=u.get("gather_until",0.0)
		var ready: bool=u.get("charging",false) or u.get("braced",false)
		var facing_left:bool = _world.basis_xform(travel).x<0 if moving or ready else u.enemy
		var period: float = Stats.DATA[u.kind].interval
		var strike := clampf(1.0-(period-float(u.get("cooldown", 0.0)))/0.18,0,1) if period>0 else 0.0
		var offset := Vector2(-4 if facing_left else 4,-2)*sin(strike*PI)
		_at(_world*u.pos + offset*zoom,1,facing_left)
		var frame := floori(sim.elapsed*10.0 + u.id)%5 if moving else 0
		var col := frame + (5 if u.enemy else 0)
		var row := maxi(0,ACTORS.find(u.kind))
		var breath := 0.0 if moving else 0.6*sin(sim.elapsed*3.0 + float(u.id))
		if ready:
			_unit(u.kind,color,TAU*frame/5.0,moving,rider,true)
		else:
			draw_texture_rect_region(_atlas,Rect2(-30,-71+breath,64,88-breath),Rect2(128*col,259+row*178,128,176))
		_at(_world*u.pos)
		if ready:
			var heading:=_world.basis_xform(travel).normalized()
			var grip:=Vector2(-5 if facing_left else 5,-31 if rider else -18)
			var tip:=grip+heading*(53 if rider else 42)
			draw_line(grip-heading*14,tip,INK,4,true)
			draw_line(grip-heading*14,tip,GOLD,2,true)
			var side:=heading.orthogonal()*3.6
			draw_colored_polygon(PackedVector2Array([tip+side,tip+heading*12,tip-side]),IVORY)
			if rider:
				for n in 3:
					var dust:=fmod(sim.elapsed*4+n/3.0,1)
					draw_circle(-heading*(17+27*dust)+Vector2(0,-10*dust),3+4*dust,Color("f8dfad",0.8*(1-dust)))
		if u.get("stunned_until",0.0)>sim.elapsed:
			_ring(INK,0,-57,15,4,3)
			_ring(GOLD,0,-57,15,4,1.5)
			for n in 3:
				var a: float=sim.elapsed*6+TAU*n/3
				draw_circle(Vector2(cos(a)*15,-57+sin(a)*4),2.6,IVORY)
	if maxf(u.get("repaired_at",-1.0),u.get("healed_at",-1.0))+0.06>=sim.elapsed and u.hp<1:
		var y := -h-12+sin(sim.elapsed*4)*2
		_box(INK,-6,y-3,12,6)
		_box(INK,-3,y-6,6,12)
		_box(Color("85e2ad"),-5,y-2,10,4)
		_box(Color("85e2ad"),-2,y-5,4,10)
	if u.get("flash",0.0)>0:
		var spark := Vector2(0,-h*0.45)
		var pulse := clampf(u.flash/0.18,0,1)
		for i in 7:
			var direction := Vector2.from_angle(TAU*i/7.0)
			var glint := spark + direction*(1.0-pulse)*24
			draw_line(glint,glint+direction*(2+pulse*9),IVORY,2,true)
	if shows_health(u,selected):
		var w := 54 if building else 29
		_box(INK,-w*0.5-1,-h-1,w+2,6)
		_box(FOE if not u.enemy and u.hp<0.4 else color,-w*0.5,-h,w*clampf(u.hp,0,1),4)
	if not u.enemy and u.kind=="knight" and u.hp < 0.4:
		_oval(INK,0,-h-11,10,10)
		_oval(FOE,0,-h-11,9,9)
		_line(Color.WHITE,0,-h-16,0,-h-6,3)
		_line(Color.WHITE,-5,-h-11,5,-h-11,3)
	if not u.enemy:
		var marks := PackedStringArray()
		for group in sim.groups:
			if u.id in sim.groups[group]:
				marks.append(str(group))
		if not marks.is_empty():
			var label := "·".join(marks)
			var w := maxf(15,_label_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+5)
			var x := -w-20 if rider else -w-11
			_box(Color("112c41ea"),x,-h+6,w,17)
			draw_string(_label_font,Vector2(x,-h+19),label,HORIZONTAL_ALIGNMENT_CENTER,w,13,Color.WHITE)

func _vehicle(kind: String,color: Color,t: float) -> void:
	if kind in Spec.SHIPS:
		_ship(kind,color,t)
	elif kind=="trader":
		# Packhorse with panniers and a merchant canopy.
		_oval(Color("975d35"),-4,-21,22,11)
		_poly(WOOD,[4,-24,12,-39,23,-44,23,-39,32,-34,31,-28,23,-29,15,-16])
		for x in [-19,-11,5,11]: _line(WOOD,x,-17,x+2,0,4)
		_line(GOLD,22,-32,29,-36,2)
		_box(INK,-19,-27,23,15)
		_box(GOLD,-17,-26,19,12)
		_line(WOOD,-7,-27,-7,-13,3)
		for j in 3:
			_oval(color if j!=1 else IVORY,-19+j*8,-35,6,9)
		_box(WOOD,-25,-32,25,3)
	elif kind in ["springald","bombard","culverin","ribauldequin","siege_tower"]:
		_artillery(kind,color)
	else:
		_siege_cart(color)
		match kind:
			"ram":
				_line(WOOD,18,-20,55,-20,11)
				_box(STEEL,49,-28,10,16)
			"mangonel":
				_line(WOOD,-12,-36,25,-62,7)
				_oval(INK,25,-62,12,7)
				_oval(STEEL,26,-66,7,7)
			"siege":
				_line(WOOD,-22,-39,0,-69,6)
				_line(WOOD,22,-39,0,-69,6)
				_line(INK,-32,-53,38,-83,5)
				_box(STEEL,-38,-53,14,13)
				_line(GOLD,38,-83,38,-64,2)
				_oval(WOOD,38,-63,7,5)

func _artillery(kind: String, cloth: Color) -> void:
	_poly(WOOD,[-36,-19,8,-31,35,-21,30,-11,-26,-7])
	_line(Color("c68b50"),-31,-17,31,-21,6)
	_box(cloth,-28,-27,39,10)
	match kind:
		"springald":
			_line(WOOD,-18,-28,-10,-46,6)
			_line(WOOD,17,-23,0,-45,6)
			_line(WOOD,-24,-36,24,-46,6)
			_line(IVORY,-25,-47,-24,-38,1.5)
			_line(IVORY,-24,-38,5,-24,1.5)
			_line(INK,-25,-47,17,-49,4)
			_line(INK,17,-49,5,-24,4)
			_line(GOLD,-22,-37,39,-48,3)
			_poly(IVORY,[40,-48,31,-51,33,-44])
		"siege_tower":
			_poly(WOOD,[-24,-17,-19,-79,18,-84,25,-18])
			for i in 4:
				var y:= -36-14*i
				_box(Color("b37b43"),-17,y,33,12)
				_line(WOOD,-15,y+12,14,y,3)
			_box(INK,-23,-87,46,13)
			_box(cloth,-22,-86,44,11)
			for i in 4: _box(WOOD,-22+i*12,-92,8,8)
			_line(STEEL,18,-78,38,-80,4)
		"ribauldequin":
			for j in 5:
				_line(INK,-13,-24-j*2,34-j,-24-j*6,6)
				_line(STEEL,-9,-26-j*2,32-j,-26-j*6,2)
			_line(GOLD,20,-47,20,-22,3)
		"bombard","culverin":
			var big:=kind=="bombard"
			var w:=18 if big else 10
			var end:=31 if big else 45
			_line(INK,-15,-25,end,-39,w+4)
			_line(Color("504f54") if big else Color("af774a"),-15,-26,end,-40,w)
			_line(STEEL,-15,-25-w/3.0,end,-39-w/3.0,2)
			_oval(GOLD,end,-39,w*0.36,w*0.62)
			_oval(INK,end+1,-39,w*0.23,w*0.48)
	for x in [-18,17]:
		_oval(INK,x,-11,12,12)
		_ring(Color("c9985e"),x,-11,9,9,2.5)
		_line(STEEL,x-8,-11,x+8,-11,2)
		_line(STEEL,x,-19,x,-3,2)
		_oval(GOLD,x,-11,3,3)

func _ship(kind: String, cloth: Color, t: float) -> void:
	_oval(Color("4aabba90"),0,0,47,12)
	_ring(Color("c8eeea9d"),0,0,45,10,1.5)
	var long:=kind in ["carrack","galley","hulk"]
	var span:=44 if long else 33
	_poly(INK,[-span,-21,-10,-17,span,-22,span-14,1,-span+12,1])
	_poly(Color("995938"),[-span+3,-19,-10,-15,span-3,-20,span-14,-2,-span+14,-2])
	_line(GOLD,-span+3,-13,span-6,-14,2)
	_line(cloth,-span+8,-9,span-9,-10,4)
	if kind=="demolition_ship":
		for x in [-19,-6,7]:
			_box(WOOD,x,-34,12,17)
			_box(Color("db6641"),x+2,-32,8,13)
			_line(INK,x,-29,x+11,-29,2)
		var flame := 5*sin(8*t)
		_poly(Color("e85524"),[-12,-33,-16,-51,-10,-45,-3,-58+flame,6,-38,14,-48,11,-32])
		_poly(GOLD,[-8,-32,-2,-48,6,-32])
		return
	var mast:=87 if kind=="carrack" else (69 if long or kind=="trade_ship" else 56)
	_line(WOOD,0,-15,0,-mast,3)
	_poly(cloth,[0,-mast,18,-mast+2,0,-mast+7])
	var linen:=IVORY if kind!="hulk" else Color("e8b35d")
	if kind in ["galley","fishing_boat"]:
		_poly(linen,[3,-mast+10,27,-25,4,-22])
		_poly(cloth,[-3,-mast+14,-3,-21,-21,-22])
	else:
		_line(WOOD,-22,-mast+10,21,-mast+10,3)
		_poly(linen,[-19,-mast+11,18,-mast+11,24,-mast+23,21,-26,-15,-26,-12,-mast+21])
		_poly(cloth,[-6,-mast+11,2,-mast+11,8,-mast+24,5,-26,-3,-26,0,-mast+24])
	match kind:
		"carrack":
			_line(WOOD,-29,-17,-29,-64,3)
			_poly(IVORY,[-31,-59,-31,-28,-46,-26])
			for j in 5: _box(INK,-24+j*12,-15,6,6)
		"galley","transport_ship":
			for j in 5:
				var x:=j*10-22
				_line(IVORY,x,-14,x-10,5,2)
			if kind=="transport_ship": _box(cloth,-21,-26,41,9)
		"hulk":
			_line(WOOD,10,-19,46,-33,5)
			_line(STEEL,18,-39,38,-16,4)
			_line(GOLD,12,-21,47,-35,2)
		"fishing_boat":
			_line(WOOD,-20,-18,-34,-47,2)
			_line(IVORY,-34,-47,-39,-5,1.5)
			_oval(STEEL,-39,-6,4,7)
		"trade_ship":
			for x in [-26,-13,1,14]:
				_box(WOOD,x,-29,13,15)
				_box(GOLD,x+2,-27,9,11)
				_line(WOOD,x,-29,x+12,-14,2)

func _siege_cart(cloth: Color) -> void:
	_oval(DARK,0,-1,40,12)
	_poly(WOOD,[-33,-32,18,-32,36,-19,36,-8,-19,-8,-33,-17])
	_poly(Color("ac7144"),[-30,-26,20,-26,33,-17,33,-12,-22,-12])
	for x in [-20,0,20]:
		_line(STEEL,x-7,-31,x,-15,3)
	_poly(INK,[-40,-30,-22,-52,19,-52,39,-30,22,-23,-25,-23])
	_poly(cloth.darkened(0.35),[-38,-31,-22,-50,-6,-31,-23,-25])
	_poly(cloth,[-21,-50,18,-50,36,-31,-5,-31])
	for x in [-13,1,15]:
		_line(cloth.lightened(0.45),x,-49,x+14,-32,2)
	_line(GOLD,-21,-50,19,-50,3)
	_line(GOLD,-5,-30,36,-30,2)
	for x in [-13,21]:
		_oval(INK,x,-8,11,12)
		_ring(Color("c18751"),x,-8,8,9,3)
		_line(WOOD,x-6,-8,x+6,-8,3)
		_line(WOOD,x,-15,x,-1,3)
		_oval(GOLD,x,-8,3,3)

func _unit(kind: String, cloth: Color, phase: float, moving: bool, rider: bool, lowered:=false) -> void:
	var step := sin(phase) if moving else 0.0
	var lift := absf(step)*2 if moving else 0.4*sin(phase/4)
	var y := -lift
	if rider:
		var hide := Color("805038") if kind=="knight" else Color("ad9c89")
		for x in [-13,-8,7,12]:
			var foot: float = x+step*(5 if x in [-13,12] else -5)
			_line(INK,x,-14,foot,-2,4)
			_line(hide,x,-15,foot,-5,3)
		_poly(INK,[-14,y-20,-24,y-15,-27,y-5,-23,y-7,-14,y-15])
		_oval(INK,-1,y-15,19,11)
		_oval(hide,0,y-16,18,9)
		_poly(INK,[6,y-16,13,y-33,18,y-29,23,y-32,23,y-26,30,y-19,26,y-15,19,y-19,14,y-11])
		_poly(hide,[9,y-16,16,y-29,22,y-25,28,y-19,26,y-17,18,y-21,15,y-13])
		_line(IVORY,25,y-23,21,y-18,1.2)
		_line(GOLD,19,y-20,2,y-22,1)
		_oval(INK,20,y-24,1.5,1.5)
		_poly(cloth,[-16,y-21,6,y-23,4,y-10,-6,y-6,-13,y-10])
		_line(GOLD,-13,y-10,-6,y-6,1.5)
		y-=14
	else:
		_line(INK,-4,y-12,-4+step*4,y,4.5)
		_line(INK,4,y-12,4-step*4,y,4.5)
	var monk := kind=="monk"
	var cap := kind in ["archer","villager","monk","scout"]
	var coat := IVORY if monk else cloth
	var hem := y-2 if monk else y-8
	_poly(INK,[-11,hem,-7,y-23,1,y-27,7,y-23,9,hem,0,hem+2])
	_poly(coat,[-9,hem,-6,y-23,1,y-25,6,y-21,7,hem,0,hem+1])
	_poly(coat.darkened(0.32),[0,y-25,7,y-21,7,hem,2,hem])
	_line(coat.lightened(0.5),-8,y-14,-6,y-22,2)
	_line(WOOD,-7,y-14,6,y-14,2)
	_oval(INK,0,y-28,8,8)
	_oval(Color("c68d62"),2,y-27,5,6)
	_oval(INK,5,y-28,1,1.2)
	var head := cloth if cap else STEEL
	if kind=="villager":
		head = Color("e7b554")
		_oval(WOOD,0,y-30,12,4)
		_oval(head,0,y-31,12,3)
	_poly(head,[-7,y-26,-7,y-32,-3,y-36,3,y-36,8,y-32,8,y-30,-1,y-30,-3,y-26])
	_line(head.lightened(0.7),-5,y-33,0,y-35,1.8)
	if not cap:
		_box(INK,0,y-30,8,3)
		_box(STEEL,3,y-29,2,5)
		_poly(cloth,[-1,y-36,-4,y-41,-12,y-38,-7,y-37,-5,y-33])
	_line(coat.lightened(0.15),-4,y-22,4,y-17,4)
	_line(IVORY,4,y-17,10,y-20,2.6)
	match kind:
		"crossbowman":
			_line(WOOD,-6,y-10,19,y-25,5)
			_line(INK,2,y-33,20,y-12,4)
			_line(GOLD,2,y-33,20,y-12,2)
			_line(IVORY,2,y-33,4,y-16)
			_line(IVORY,4,y-16,20,y-12)
			_line(STEEL,5,y-17,23,y-28,2)
		"handcannoneer":
			_line(WOOD,-7,y-12,14,y-23,6)
			_line(INK,3,y-18,26,y-29,7)
			_line(STEEL,4,y-20,26,y-31,3)
			_line(GOLD,22,y-32,25,y-26,3)
			_line(GOLD,-9,y-27,2,y-8,3)
		"archer":
			_line(WOOD,-11,y-16,-11,y-32,4)
			_line(IVORY,-11,y-29,-14,y-34)
			draw_arc(Vector2(2,y-19),14,-1.3,1.3,12,WOOD,3.6,true)
			draw_arc(Vector2(2,y-19),14,-1.3,1.3,12,GOLD,1.8,true)
			_line(IVORY,6,y-32,6,y-6)
			_line(INK,3,y-18,20,y-19)
		"monk":
			_line(WOOD,11,y-2,11,y-35,3)
			_ring(GOLD,11,y-34,4,4,2)
			_line(cloth,-4,y-20,-5,y-3,3)
		"villager":
			_poly(WOOD,[-7,y-10,-14,y-9,-17,y-24,-10,y-26])
			_line(GOLD,-15,y-20,-9,y-21,2)
		"scout":
			_line(GOLD,-9,y-14,-9,y-36,2)
			_poly(cloth,[-9,y-36,-24,y-34,-16,y-28,-9,y-28])
		_:
			var reach := 16 if kind=="manatarms" else 25
			var dx := 25 if rider else 17
			if not lowered:
				_line(WOOD,5,y-5,dx,y-15-reach,2.6)
				_poly(IVORY,[dx-5,y-11-reach,dx+2,y-22-reach,dx+2,y-10-reach])
			_poly(INK,[-12,y-21,1,y-24,3,y-14,-3,y-7,-10,y-11])
			_poly(cloth,[-10,y-20,0,y-22,1,y-14,-3,y-9,-9,y-12])
			_line(GOLD,-6,y-20,-4,y-11,2)

func _building(kind: String, cloth: Color, t: float) -> void:
	var royal := kind in ["town_center","landmark","keep"]
	var roof := Color("355975") if royal else Color("a55436")
	match kind:
		"stable": roof = Color("ad7d43")
		"archery_range": roof = Color("347567")
		"blacksmith": roof = Color("4d5969")
		"house","mill": roof = Color("c7954d")
		"mining_camp": roof = Color("6b737e")
		"lumber_camp": roof = Color("53745c")
		"landmark": roof = Color("795083")
		"monastery": roof = Color("667f8f")
		"university": roof = Color("8e3941")
		"siege_workshop": roof = Color("8b623e")
		"dock": roof = Color("306379")
		"keep": roof = Color("556579")
	var timber := Color("714837")
	var wall := Color("efcf93")
	_poly(Color("b19461"),[-75,1,-1,-44,75,-3,3,34])
	if kind=="dock":
		_poly(WOOD,[-80,-7,58,-36,80,15,-56,39])
		for plank in 12:
			_line(Color("ac7542"),-75+plank*12,-6-plank*2,-54+plank*12,35-plank*2,10)
		for x in [-59,-17,26,76]:
			var y:float=21-x*0.18
			_box(WOOD,x-3,y-12,7,22)
			_oval(IVORY,x,y-12,4,2)
	if kind=="farm":
		for i in 10:
			_line(Color("efc753"),-63+i*7,-i*4,-4+i*7,30-i*4,6)
		return
	if kind=="outpost":
		_tower(0,0,69,cloth,t)
		return
	if kind=="landmark":
		_tower(-48,-10,54,cloth,t)
		_tower(48,-10,54,cloth,t)
		_poly(Color("ac854c"),[-41,-53,-25,-99,0,-128,25,-99,41,-53])
		_poly(GOLD,[-41,-53,-25,-99,0,-128,0,-53])
		_flag(0,-120,27,cloth,t)
	elif royal:
		_tower(-44,-7,46,cloth,t)
		_tower(43,-7,46,cloth,t)
		_tower(0,-38,64,cloth,t)
	var w := 42 if kind in ["house","mill","lumber_camp","mining_camp"] else 56
	_poly(Color("423328"),[-w-2,-4,-w-2,-48,0,-70,w+2,-49,w+2,-4,0,21])
	_poly(wall,[-w,-6,-w,-46,0,-27,0,17])
	_poly(wall.darkened(0.28),[0,-27,w,-46,w,-6,0,17])
	for side in [-1,1]:
		for j in range(1,4):
			var x:float = w*j*0.25*side
			var y:float = 17-j*5.5
			_line(timber,x,y-33,x,y,3)
			_box(INK,x-4,y-22,8,10)
			_box(GOLD,x-3,y-20,5,7)
			_line(timber,x,y-21,x,y-12,1)
		_line(timber,0,10,w*side,-12,3)
		_line(WOOD,0,16,w*side,-6,4)
	_line(timber,0,17,0,-29,5)
	_poly(INK,[-w-10,-44,0,-90,w+10,-44,w+9,-39,0,-12,-w-10,-39])
	_poly(roof.lightened(0.12),[-w-10,-44,-12,-85,13,-75,0,-18])
	_poly(roof,[-12,-85,9,-84,w+10,-44,0,-18])
	_poly(roof.darkened(0.23),[9,-84,w+10,-44,0,-18,10,-62])
	for i in range(1,5):
		var a := i/5.0
		_line(roof.lightened(0.32),lerpf(-12,-w-8,a),lerpf(-84,-44,a),lerpf(-5,0,a),lerpf(-77,-19,a))
		_line(roof.darkened(0.36),lerpf(9,w+8,a),lerpf(-84,-44,a),lerpf(-5,0,a),lerpf(-77,-19,a))
	_line(Color("e4bb7c"),-w-8,-44,-11,-85,2)
	_line(GOLD,-11,-85,8,-84,2)
	_oval(WOOD,-13,0,11,16)
	_box(WOOD,-24,0,22,12)
	_box(INK,-20,-4,14,14)
	_poly(cloth,[-35,-36,-23,-31,-23,-10,-28,-7,-35,-15])
	_line(IVORY,-32,-28,-26,-25,2)
	match kind:
		"monastery":
			_box(wall,-11,-112,22,37)
			_poly(roof,[-18,-108,0,-142,18,-108])
			_oval(INK,0,-96,6,10)
			_oval(GOLD,0,-94,5,6)
			_ring(GOLD,0,-52,10,10,3)
			_line(GOLD,0,-62,0,-42,2)
			_line(GOLD,-10,-52,10,-52,2)
		"university":
			for i in range(3):
				var x := 12+18*i
				_box(IVORY,x,-28-i*5,8,38)
				_box(GOLD,x-2,-28-i*5,12,5)
			_flag(0,-80,38,cloth,t)
		"siege_workshop":
			for x in [15,41]:
				_oval(WOOD,x,-3,16,16)
				_ring(GOLD,x,-3,13,13,3)
				_line(INK,x-11,-3,x+11,-3,3)
				_line(INK,x,-14,x,8,3)
			_line(WOOD,6,-23,59,-62,6)
		"keep":
			for x in [-43,43]: _tower(x,-2,73,cloth,t)
			_box(STEEL,-27,-57,54,60)
			for x in range(-27,27,15): _box(STEEL,x,-66,10,11)
			_oval(INK,0,-4,12,20)
			_box(INK,-12,-4,24,14)
			_flag(0,-57,36,cloth,t)
		"stable":
			for dx in [-57,-38,-19,0]:
				_line(WOOD,dx,18+dx*0.35,dx,33+dx*0.35,4)
			_line(Color("b0844c"),-57,-1,0,19,4)
			_line(Color("b0844c"),-57,7,0,27,3)
			_oval(Color("995f37"),29,2,18,10)
			_poly(WOOD,[31,0,34,-19,42,-29,42,-23,52,-17,50,-13,41,-16,39,-1])
			for dx in [16,23,34,39]:
				_line(WOOD,dx,4,dx,17,3)
			_line(GOLD,38,-17,49,-16,1)
			_line(Color("b0844c"),-1,23,60,6,4)
		"archery_range":
			_line(Color("f2d894"),-28,-56,1,-52,3)
			_line(Color("f2d894"),-29,-47,2,-61,3)
			for x in [16,46]:
				_line(WOOD,x-8,17,x,-18,4)
				_line(WOOD,x+8,17,x,-18,4)
				for i in 4:
					_oval([WOOD,IVORY,FOE,IVORY][i],x,-6,15-i*4,16-i*4)
		"blacksmith":
			_box(Color("574540"),37,-85,13,40)
			_box(Color("988170"),35,-87,17,7)
			_box(Color("574540"),17,-94,15,51)
			_box(Color("988170"),15,-96,19,8)
			for i in 3:
				var rise := fmod(t*19+i*16,48)
				_oval(Color(0.95,0.95,0.93,(1-rise/48)*0.65),24+rise*0.3,-96-rise,5+rise*0.15,6+rise*0.15)
			_oval(INK,30,1,20,12)
			_oval(FOE,30,-4,14,8)
			_oval(GOLD,30,-5,9+sin(t*5),6)
		"barracks":
			_flag(0,-84,24,cloth,t)
			for i in 4:
				_line(WOOD,12+i*10,15-i*3,17+i*10,-44-i*3,3)
				_poly(IVORY,[13+i*10,-42-i*3,18+i*10,-53-i*3,20+i*10,-42-i*3])
			_line(Color("d0a468"),10,0,49,-11,5)
		"mill":
			for i in 4:
				var end := Vector2.from_angle(i*PI/2+t*0.6)*51
				draw_line(Vector2(0,-47),Vector2(0,-47)+end,WOOD,4,true)
				draw_line(Vector2(0,-47)+end*0.37,Vector2(0,-47)+end,IVORY,9,true)
			_oval(WOOD,0,-47,6,6)
		"lumber_camp":
			for i in 5:
				var x:=16+(i%3)*15+(7 if i>=3 else 0)
				var y:=9-(i%3)*4-(15 if i>=3 else 0)
				_line(WOOD,x,y,x+28,y-16,17)
				_line(Color("ae6838"),x,y-4,x+28,y-20,4)
				_oval(INK,x,y,9,10)
				_oval(Color("e8b269"),x,y,7,8)
				_ring(WOOD,x,y,4,5,1)
			_line(WOOD,-54,-15,-64,-49,4)
			_poly(STEEL,[-67,-47,-48,-58,-44,-43,-65,-41])
		"mining_camp":
			for i in 4:
				var x:=9+i*14
				var y:=9-i*3-(12 if i==1 else 0)
				_poly(INK,[x-12,y+3,x-13,y-10,x-3,y-25,x+8,y-20,x+14,y-3,x+6,y+6])
				_poly(Color("67707a"),[x-10,y+1,x-11,y-10,x-2,y-22,x+7,y-18,x+10,y-2,x+4,y+4])
				_poly(GOLD,[x-9,y-9,x-2,y-21,x+7,y-18,x+2,y-9,x+5,y-5,x-3,y-2])
				_line(Color("fff3a8"),x-7,y-9,x-2,y-19,3)
			_line(WOOD,-57,4,-42,-30,5)
			_line(STEEL,-55,-33,-28,-23,5)
		"dock":
			_flag(-12,-77,34,cloth,t)
			_line(WOOD,26,-5,26,-74,7)
			_line(WOOD,22,-75,76,-94,6)
			_line(WOOD,26,-49,60,-86,4)
			_line(IVORY,71,-94,71,-36,2)
			_box(WOOD,60,-37,21,20)
			_box(GOLD,63,-34,15,14)
			_line(WOOD,61,-37,80,-17,3)
			_ring(IVORY,-14,-35,11,11,3)
			_line(IVORY,-14,-24,-14,-10,3)
		"market":
			for i in 6:
				_poly(IVORY if i%2 else FOE,[10+i*7,-22,17+i*7,-24,28+i*7,-9,21+i*7,-7])
		"town_center","landmark":
			_poly(INK,[-25,5,-25,-33,0,-51,25,-34,25,6,0,22])
			_poly(wall,[-23,4,-23,-31,0,-44,22,-30,22,6,0,18])
			_oval(INK,0,0,12,19)
			_box(INK,-12,-3,24,20)
			_line(timber,-22,-27,22,-27,4)
			_flag(0,-37,51,cloth,t)
			_oval(GOLD,0,-27,7,7)
			_poly(cloth,[-5,-27,0,-32,5,-27,0,-22])
		_:
			pass

func _tower(x: float,y: float,h: float,cloth: Color,t: float) -> void:
	var cy := y-h
	_poly(Color("655344"),[x-23,y,x-21,cy,x+21,cy,x+23,y,x,y+12])
	_poly(Color("d1bb91"),[x-21,y,x-20,cy,x,cy+4,x,y+9])
	_poly(Color("92836d"),[x,cy+4,x+20,cy,x+21,y,x,y+9])
	for i in 4:
		_box(INK,x-16+9*i,cy+14,4,12)
	_poly(INK,[x-30,cy,x,cy-34,x+30,cy,x,cy+15])
	_poly(Color("406582"),[x-28,cy,x,cy-35,x,cy+12])
	_poly(Color("29445c"),[x,cy-35,x+28,cy,x,cy+12])
	_line(GOLD,x-27,cy,x,cy-35,2)
	_flag(x,cy-31,27,cloth,t)

func _portrait_rect(n: int) -> Rect2:
	return Rect2(512+(n%8)*96,105+floori(float(n)/8)*77,96,77)

func draw_portrait(canvas: CanvasItem,kind: String,center: Vector2) -> void:
	if kind in VEHICLES and _atlas:
		canvas.draw_texture_rect_region(_atlas,Rect2(center-Vector2(20,16),Vector2(40,32)),_portrait_rect(VEHICLES.find(kind)))
		return
	# Crop the original standing sprite from the same atlas as the field.
	var row := ACTORS.find(kind)
	if row < 0 or not _atlas: return
	var mounted := kind in ["knight","horseman","scout"]
	var region := Rect2(4,259+row*178+(14 if mounted else 47),112,130 if mounted else 99)
	canvas.draw_texture_rect_region(_atlas,Rect2(center-Vector2(18,18),Vector2(36,37)),region)
