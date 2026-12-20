extends "res://src/surface.gd"
const MARK := preload("res://assets/mark.svg")
const TABS := ["Practice","History","Controls","Settings"]
var live := true
const Training = preload("res://src/training_report.gd")
const Spec = preload("res://src/scenario_spec.gd")
var designs := {}
var saved := {}
var play_options := {}
var alternate_setups := {}
var next_id := 100
var editor_open := false
var editor_test := false
var draft := {}
var edit_index := -1

func scenario_name(id: int) -> String:
	if designs.has(id): return designs[id].title
	return SCENARIOS[id][0] if id>=0 and id<SCENARIOS.size() else "Saved scenario"

func glyph_for(id: int) -> String:
	return SCENARIOS[id][1] if id>=0 and id<SCENARIOS.size() else "crosshair"

func chosen_design(id: int) -> Dictionary:
	if not live or not designs.has(id): return {}
	var d: Dictionary = alternate_setups.get(id,designs[id]).duplicate(true)
	if play_options.has(id): d.merge(play_options[id],true)
	return d

func invalidate_preview() -> void:
	if preview: preview.variant=-1
	queue_redraw()

const GUIDED := [
	"Save both Sacred Sites as camera bookmarks, jump home and back, then send monks into each ring.",
	"Switch between the Town Center and military buildings and queue the requested units.",
	"Pull a wounded knight out of the fight, then redirect and regroup the healthy riders.",
	"Switch between two forces, give formation and attack orders and keep production going.",
	"Select villagers, open the right build menu and place each building on its marker.",
	"Move between the Blacksmith and production buildings to research the requested upgrades.",
	"Place two landmarks and queue villagers and knights.",
	"Group spearmen and archers, remove the spearmen and move the knights to their own group."]
const CATEGORIES := ["Camera movement", "Army control", "Economy and production", "Buildings and upgrades","Single actions","My scenarios"]
var SECTIONS := [[0,3,15],[7,2,9,10,16,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38],[1,11,12,13,14],[4,5,6],[],[]]
const SELECTED := Color("263537")
# Rows per page. main.gd uses these for wheel and PageUp/PageDown paging too.
var history_rows := 11
var key_rows := 10
const LIST_HEIGHT := 676
const LIST_GUTTER := 20
const MENU_BASE_WIDTH := 1300.0
const SIDE_MARGIN := 70.0
var list_offset := 0
var list_drag := -1.0
var folded_sections := [{},{}]
var preview

func section_items(index: int) -> Array:
	return SECTIONS[index] if live else SECTIONS[index].filter(func(id): return id<8)

func section_index() -> int:
	for i in SECTIONS.size():
		if current in SECTIONS[i]: return i
	return 0

func objective(id: int) -> String:
	return GUIDED[id] if not live and id<GUIDED.size() else alternate_setups.get(id,designs[id]).description

## main.gd overrides this with the cached key list for a drill.
func collect_drill_keys(_id: int, _scenario: bool) -> Array:
	return []

var page := 0
var current := 0
var history: Array = []
var binds
var settings := {
	"physical":true, "exclusive":false, "cycle":1, "double_ms":300, "edge":true, "pan_speed":850,
	"ui_scale":DEFAULT_TEXT_SIZE, "edge_width":128, "key_pan_speed":850, "drag_speed":100, "box_opacity":100, "zoom_speed":12, "reverse":false, "zoom_cursor":true, "drag_reverse":false,
	"rotate_speed":35, "zoom":100, "hints":false, "right_click_garrison":true, "fullscreen":false, "smart_select":true,
	"production_cycle":0, "minimap_size":0, "health_bars":0,
	"minimap":true, "global_queue":true, "pause_loss":true, "speed":100, "smooth":0 }
var drill_keys: Array = []
var modal := ""
var notice := ""
var notice_t := 0.0
var history_offset := 0
var details: Dictionary = {}
var reviewed_attempt := -1
var key_page := 0
var key_filter := 0
var editing := ""
var slot := 0
var exact_key := ""
var custom_keys := false
var pending_mod := ""
var query := ""
var searching := false
var double_edit := false

func _init() -> void:
	super()
	designs = preload("res://src/camera_catalog.gd").definitions()
	designs.merge(preload("res://src/army_catalog.gd").definitions())
	designs.merge(preload("res://src/economy_catalog.gd").definitions())
	var examples := Spec.examples()
	for j in examples.size():
		SECTIONS[4].append(17+j)
		designs[17+j]=examples[j]
	# Menu labels sit on a solid background. The overlay on the map needs
	# stronger contrast against changing terrain.
	body_ink = Color("dfe5e5")
	font_sampling = 1.5
	regular.variation_opentype = {"weight": 500}
	semibold.variation_opentype = {"weight": 570}

func frame() -> Rect2:
	# Expand gives us more horizontal canvas on wider displays. Use that space
	# for the menu columns without changing the scale of the text or game.
	var width := maxf(MENU_BASE_WIDTH,size.x-2*SIDE_MARGIN)
	return Rect2((size.x-width)*0.5,(size.y-900)*0.5,width,900)

const HEADER_HEIGHT := 80

# The footer needs room for the paging controls even at the largest font.
func fit_menu_rows() -> void:
	key_rows = floori((820.0-125-font_pixels(113+16))/font_pixels(55))
	history_rows = floori((820.0-140-font_pixels(60)-12)/font_pixels(56))
	key_page -= key_page%key_rows
	history_offset -= history_offset%history_rows
	scroll_list(0)

func visible_rows() -> int:
	return floori(float(LIST_HEIGHT)/font_pixels(48))

func header_height() -> int:
	return font_pixels(HEADER_HEIGHT)

# Keep the canvas and horizontal frame fixed. Every page starts under the same rule.
func menu_origin() -> Vector2:
	return frame().position+Vector2(0,header_height()-HEADER_HEIGHT)

func header() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),BG)
	var f := frame()
	var x := f.position.x
	var y := f.position.y
	var h := header_height()
	var mid := y+h*0.5
	var mark := font_pixels(52)
	draw_texture_rect(MARK,Rect2(x-5,mid-mark*0.5,mark,mark),false)
	txt(Vector2(x+mark+4,mid+9),"tam0w’s AoE4 practice",27,INK,BOOK)
	hit(Rect2(x,y,339,h),"page:0")
	var web := OS.has_feature("web")
	var step := font_pixels(128)+minf(54,roundf((f.size.x-MENU_BASE_WIDTH)*0.09))
	var start := f.get_center().x-step*2
	line_at(x,y+h,f.size.x)
	for i in TABS.size():
		var r := Rect2(start+i*step,y,step,h)
		var hot := hit(r,"page:"+str(i))
		var on: bool = i==page
		center(r,TABS[i],19,GOLD if on else (INK if hot else MUTED))
		if on:
			var width := font_pixels(92)
			draw_rect(Rect2(r.get_center().x-width*0.5,y+h-3,width,3),GOLD)
	if web:
		var side := maxf(40,font_pixels(46))
		screen_button(Rect2(f.end.x-side,mid-side*0.5,side,side),true)

func _get_tooltip(at_position: Vector2) -> String:
	return fullscreen_label() if action_at(at_position)=="screen" else ""

func link_button(r: Rect2, title: String, action: String, glyph: String, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var hot := hit(r,action)
	var color := GOLD if hot else INK
	var gap := font_pixels(29)
	var width := semibold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(16)).x+gap
	var x := r.position.x
	if align==HORIZONTAL_ALIGNMENT_RIGHT: x = r.end.x-width
	elif align==HORIZONTAL_ALIGNMENT_CENTER: x = r.get_center().x-width*0.5
	icon(glyph,Vector2(x+font_pixels(10),r.get_center().y),font_pixels(20),GOLD if hot else MUTED)
	txt(Vector2(x+gap,r.get_center().y+5.6),title,16,color,semibold)

## A button with its keyboard shortcut drawn as a key label on the right.
func key_button(r: Rect2, title: String, action: String, glyph: String, primary: bool, cap: String) -> void:
	var w := semibold.get_string_size(cap,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+14
	var over := r.has_point(pointer)
	btn(r,"",action,"",primary)
	var inner := Rect2(r.position,Vector2(r.size.x-w-14,r.size.y))
	var c := BG if primary else (GOLD if over else INK)
	var text_w := semibold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(16)).x
	var x := inner.get_center().x-(text_w+28)/2
	icon(glyph,Vector2(x+10,r.get_center().y),20,c)
	txt(Vector2(x+28,r.get_center().y+6),title,16,c,semibold,text_w,HORIZONTAL_ALIGNMENT_CENTER)
	var label := Rect2(r.end.x-w-12,r.get_center().y-11,w,22)
	box(label,Color(BG,0.12) if primary else RAISED,Color(BG,0.4) if primary else STROKE,4)
	center(label,cap,12,BG if primary else MUTED)

func best(index: int) -> String:
	var fastest := INF
	var d := chosen_design(index)
	for h in history:
		if live and h.get("design",{})!=d: continue
		if h.get("live",false)==live and int(h.drill) == index and int(h.mistakes)==0 and h.get("corrections",0)==0 and int(h.speed)==100:
			fastest = minf(fastest,h.seconds)
	return "—" if is_inf(fastest) else time_label(fastest)

func runs(index: int) -> int:
	var d := chosen_design(index)
	return history.filter(func(h): return h.get("live",false)==live and int(h.drill)==index and (not live or h.get("design",{})==d)).size()

func practice_page() -> void:
	var o := menu_origin()
	var list := list_rect()
	var detail := detail_rect()
	var tab_width := (list.size.x-LIST_GUTTER)*0.5
	line_at(o.x+LIST_GUTTER,o.y+157,list.size.x-LIST_GUTTER)
	for i in 2:
		var r := Rect2(o+Vector2(LIST_GUTTER+i*tab_width,98),Vector2(tab_width,60))
		var on := live == (i==0)
		var hot := hit(r,"mode:scenario" if i==0 else "mode:guided")
		txt(r.position+Vector2(6,39),"Scenarios" if i==0 else "Guided drills",19,GOLD if on else (INK if hot else MUTED),semibold)
		if on: draw_rect(Rect2(r.position+Vector2(0,58),Vector2(font_pixels(106 if i==0 else 130),3)),GOLD)
	link_button(Rect2(detail.end.x-176,o.y+108,176,44),"Free practice","sandbox","compass",HORIZONTAL_ALIGNMENT_RIGHT)
	drill_list()
	drill_detail(detail)

func list_rect() -> Rect2:
	var extra := frame().size.x-MENU_BASE_WIDTH
	# Leave room for the longest title and its best time at 100% text size.
	var width := 420+minf(72,roundf(extra*0.14))
	return Rect2(menu_origin()+Vector2(0,174),Vector2(width,LIST_HEIGHT))

func detail_rect() -> Rect2:
	var f := frame()
	var gap := 40+minf(56,roundf((f.size.x-MENU_BASE_WIDTH)*0.08))
	var x := list_rect().end.x+gap
	return Rect2(x,menu_origin().y+98,f.end.x-x,752)

# Negative row IDs are section headers. Fold state is independent in each mode.
func list_rows() -> Array:
	var rows := []
	for i in [5,4,0,1,2,3]:
		if section_items(i).is_empty(): continue
		rows.append(-1-i)
		if not folded_sections[int(live)].has(i): rows.append_array(section_items(i))
	return rows

func scroll_list(amount: int) -> void:
	list_offset = clampi(list_offset+amount,0,maxi(0,list_rows().size()-visible_rows()))
	queue_redraw()

func reveal_current() -> void:
	folded_sections[int(live)].erase(section_index())
	var idx := list_rows().find(current)
	if idx<list_offset: list_offset = maxi(0,idx-1)
	elif idx>=list_offset+visible_rows(): list_offset = idx-visible_rows()+1
	scroll_list(0)

func scroll_thumb() -> Rect2:
	var r := list_rect()
	var fraction := minf(1.0,float(visible_rows())/list_rows().size())
	return Rect2(r.position.x+5,r.position.y+list_offset*r.size.y/list_rows().size(),6,r.size.y*fraction)

func drill_list() -> void:
	var bounds := list_rect()
	var stride := bounds.size.y/visible_rows()
	var rows := list_rows()
	for i in range(list_offset,mini(rows.size(),list_offset+visible_rows())):
		var id: int = rows[i]
		var r := Rect2(bounds.position+Vector2(LIST_GUTTER,(i-list_offset)*stride+2),Vector2(bounds.size.x-LIST_GUTTER,stride-4))
		var p := Vector2(r.position.x,r.get_center().y-24)
		if id<0:
			var section := -id-1
			var closed: bool = folded_sections[int(live)].has(section)
			var over := hit(r,"fold_section:"+str(section))
			if over: box(r,PANEL)
			var color := GOLD if over or (closed and section==section_index()) else INK
			icon("chevron-right" if closed else "chevron-down",p+Vector2(14,24),20,color)
			txt(p+Vector2(31,30),CATEGORIES[section],18,color,semibold)
			txt(p+Vector2(r.size.x-72,30),str(section_items(section).size()),15,MUTED,semibold,58,HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		var on := current==id
		var over := hit(r,"choose:"+str(id))
		if on or over: draw_rect(r,SELECTED if on else PANEL)
		if on: draw_rect(Rect2(r.position,Vector2(3,r.size.y)),GOLD)
		icon(glyph_for(id),p+Vector2(30,24),20,GOLD if on else MUTED)
		var record := best(id)
		var label_width := r.size.x-52-(82 if record!="—" else 10)
		txt(p+Vector2(52,30),scenario_name(id),17,GOLD if on else INK,semibold,label_width)
		if record!="—": txt(p+Vector2(r.size.x-72,29),record,14,MINT,semibold,58,HORIZONTAL_ALIGNMENT_RIGHT)
	if rows.size()>visible_rows():
		var track := Rect2(bounds.position,Vector2(16,bounds.size.y))
		var hot := hit(track,"list_track")
		box(Rect2(track.position+Vector2(7,0),Vector2(2,track.size.y)),STROKE)
		box(scroll_thumb(),GOLD if hot or list_drag>=0 else Color("597178"),Color.TRANSPARENT,3)

func ensure_preview() -> void:
	if not preview:
		preview = preload("res://src/drill_preview.gd").new()
		add_child(preview)
	if preview.variant<0 or preview.sim.scenario!=current or preview.scenario_mode!=live:
		preview.prepare(current,live,randi() & 0x7fffffff,chosen_design(current))

func preview_rect(panel: Rect2) -> Rect2:
	# Fit the complete deployment without cropping or distorting the battlefield.
	var width := clampf(roundf(panel.size.x*0.45),370,469)
	return Rect2(panel.position+Vector2(0,126),Vector2(width,width*11/17))

func drill_detail(panel: Rect2) -> void:
	ensure_preview()
	var p := panel.position
	var w := panel.size.x
	if live:
		link_button(Rect2(p+Vector2(w-476,9),Vector2(145,44)),"Edit scenario","edit_scenario","settings-2",HORIZONTAL_ALIGNMENT_RIGHT)
		link_button(Rect2(p+Vector2(w-320,9),Vector2(155,44)),"New scenario","create_scenario","plus",HORIZONTAL_ALIGNMENT_RIGHT)
	var title_width := w-(479 if live else 185)
	var fs := 28
	while fs>20 and BOOK.get_string_size(scenario_name(current),HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(fs)).x>title_width: fs-=1
	txt(p+Vector2(0,42),scenario_name(current),fs,INK,BOOK,title_width)
	para(p+Vector2(0,80),objective(current),w,18,INK,24,2)
	var pic := preview_rect(panel)
	draw_texture_rect(preview.get_texture(),pic,false)
	draw_rect(pic,STROKE,false,1)
	var gap := clampf(roundf(w*0.045),32,74)
	var side := Vector2(pic.end.x+gap,pic.position.y)
	var width := panel.end.x-side.x
	var count: int = preview.sim.total
	var info := ("%d %s   ·   %d s" % [count,"objective" if count==1 else "objectives",preview.deadline]) if live else "%d steps" % count
	txt(side+Vector2(0,24),info,17,GOLD,semibold)
	if live:
		link_button(Rect2(side+Vector2(width-132,-2),Vector2(132,40)),"New setup","shuffle","wind",HORIZONTAL_ALIGNMENT_RIGHT)
	line_at(side.x,side.y+44,width)
	var air := (pic.size.y-239)*0.25
	txt(side+Vector2(0,73+air),"Starting units" if not preview.forces.is_empty() else "Buildings",16,MUTED,semibold)
	if preview.forces.is_empty():
		var buildings: Array = preview.sim.units.filter(func(u): return u.kind in preview.sim.BUILDINGS)
		var labels := PackedStringArray()
		for u in buildings:
			if unit_name(u.kind) not in labels: labels.append(unit_name(u.kind))
		para(side+Vector2(0,109+air),", ".join(labels) if labels.size() else "No starting units",width,16,INK,22,2)
	var i := 0
	var col_width := width*0.5
	var pitch := 39+air*0.45
	for kind in preview.forces:
		if i>=8: break
		var at := side+Vector2((i%2)*col_width,103+air+(i/2)*pitch)
		preview.field.draw_portrait(self,kind,at+Vector2(14,0))
		txt(at+Vector2(40,6),"%d × %s" % [preview.forces[kind],unit_name(kind)],16,INK,semibold,col_width-45)
		i+=1
	if i<=4 and preview.sim.objective:
		var first_y := pic.size.y-48
		txt(side+Vector2(0,first_y),"First objective" if live else "First step",16,MUTED,semibold)
		para(side+Vector2(0,first_y+25),preview.sim.objective,width,16,INK,21,2)
	var top := 471.0-(304-pic.size.y)*0.5
	txt(p+Vector2(0,top),"Hotkeys",19,INK,semibold)
	if live:
		link_button(Rect2(p+Vector2(100,top-25),Vector2(170,38)),"Start guided","coach","play")
	var link := Rect2(p+Vector2(w-150,top-24),Vector2(150,34))
	var hot := hit(link,"drill_keys")
	txt(link.position+Vector2(0,23),"Edit drill keys",15,GOLD if hot else MUTED,semibold,128,HORIZONTAL_ALIGNMENT_RIGHT)
	icon("chevron-right",link.position+Vector2(140,17),16,GOLD if hot else MUTED)
	var keys := collect_drill_keys(current,live).slice(0,8)
	var cw := (w-gap)*0.5
	var key_pitch := (panel.size.y-130-top)/4.0
	for j in keys.size():
		var pos := p+Vector2((j%2)*(cw+gap),top+15+(j/2)*key_pitch)
		line_at(pos.x,pos.y,cw)
		var key: String = binds.display(keys[j])
		var missing := key=="—"
		if missing: key = "Unbound"
		var key_w := clampf(semibold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(15)).x,32,cw-120)
		var baseline := key_pitch*0.5+5.6
		txt(pos+Vector2(cw-key_w,baseline),key,15,WARN if missing else GOLD,semibold,key_w,HORIZONTAL_ALIGNMENT_RIGHT)
		txt(pos+Vector2(0,baseline),binds.label(keys[j]),16,INK,regular,cw-key_w-9)
	var bar := panel.end.y-80
	line_at(p.x,bar,w)
	icon("timer",Vector2(p.x+11,bar+40),20,GOLD)
	var played := runs(current)
	var record := best(current)
	var summary_line := "Not played yet"
	if played:
		summary_line = ("Best clean run  " if live else "Best without errors  ")+record if record!="—" else "No clean run yet"
		summary_line += "   ·   %d %s" % [played,"run" if played==1 else "runs"]
	if live:
		var d := chosen_design(current)
		txt(Vector2(p.x+34,bar+46),"Attempts",16,MUTED,semibold)
		var x := p.x+129
		for n in [1,3,5,10,20]:
			var rect := Rect2(x,bar+21,40,38)
			var hovered := hit(rect,"reps:"+str(n))
			if hovered or n==d.repeats: box(rect,RAISED,GOLD if n==d.repeats else STROKE)
			center(rect,str(n),16,GOLD if n==d.repeats else INK)
			x+=43
		if d.repeats not in [1,3,5,10,20]:
			center(Rect2(x,bar+21,40,38),str(d.repeats),16,GOLD)
			x+=43
		if d.repeats>1 and (d.get("mix","")!="" or d.get("decision",false) or d.units.any(func(u): return u.spread or u.get("late",0) or u.get("extra",0))):
			link_button(Rect2(x+12,bar+18,190,44),"Vary setup" if d.vary else "Same setup","vary","wind" if d.vary else "rotate-ccw")
		if played: txt(Vector2(panel.end.x-340,bar-11),summary_line,14,MUTED,semibold,340,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		txt(Vector2(p.x+34,bar+46),summary_line,16,MUTED,semibold,500)
	key_button(Rect2(panel.end.x-210,bar+40-font_pixels(26),210,font_pixels(52)),"Start","start","play",true,"Enter")

func history_page() -> void:
	var o := menu_origin()
	var width := frame().size.x
	if history.is_empty():
		var mid := o+Vector2(width*0.5,408)
		icon("timer",mid-Vector2(0,font_pixels(60)),font_pixels(38),MUTED)
		center(Rect2(o+Vector2(0,388),Vector2(width,40)),"No runs yet",24,INK,BOOK)
		btn(Rect2(mid+Vector2(-100,font_pixels(44)),Vector2(200,font_pixels(48))),"Choose a drill","page:0","arrow-right",true)
		return
	var count := history.size()
	txt(o+Vector2(0,137),"%d %s" % [count,"run" if count==1 else "runs"],20,INK,BOOK)
	var stretch := width/MENU_BASE_WIDTH
	var columns := PackedFloat32Array([0,360*stretch,500*stretch,690*stretch,820*stretch,920*stretch,1080*stretch])
	var names := ["Drill","Mode","Result","Time","Speed","Profile","Date"]
	var top := 140+font_pixels(60)
	var pitch := font_pixels(56)
	for j in columns.size():
		txt(o+Vector2(columns[j],top-font_pixels(14)),names[j],15,MUTED,semibold)
	for i in mini(history_rows,count-history_offset):
		var n := history_offset+i
		var h: Dictionary = history[n]
		var r := Rect2(o+Vector2(0,top+pitch*i),Vector2(width,pitch))
		var over := review_row(r,n)
		var cells := [h.get("design",{}).get("title",scenario_name(int(h.drill))),"Scenario" if h.get("live",false) else "Guided",result_label(h),time_label(h.seconds),"%d%%"%h.speed,h.profile,h.date]
		for j in columns.size():
			var color := INK
			if j==0 and over: color = GOLD
			elif j==2: color = MINT if int(h.mistakes)==0 else WARN
			elif j>3: color = MUTED
			var right := columns[j+1]-14 if j+1<columns.size() else width-35
			txt(r.position+Vector2(columns[j],pitch*0.5+6),str(cells[j]),16 if j<4 else 15,color,semibold,right-columns[j])
	pager(o+Vector2(0,top+pitch*history_rows+12),history_offset,count,"history",history_rows,width)

func review_row(r: Rect2, index: int) -> bool:
	var over := hit(r,"review:"+str(index))
	line_at(r.position.x,r.position.y,r.size.x,STROKE if over else Color(STROKE,0.65))
	icon("chevron-right",Vector2(r.end.x-12,r.get_center().y),font_pixels(18),GOLD if over else MUTED)
	return over

func result_label(h: Dictionary) -> String:
	if h.get("attempts",[]).size()>1: return "%d of %d clean"%[int(h.clean),h.attempts.size()]
	var missed := int(h.mistakes)
	if h.get("live",false):
		var total: int = h.get("outcomes",[]).size()
		return "%d of %d objectives" % [total-missed,total]
	if missed==0: return "No errors"
	return "1 error" if missed==1 else "%d errors" % missed

func pager(p: Vector2, offset: int, count: int, prefix: String, per: int, width: float) -> void:
	if count<=per: return
	txt(p+Vector2(0,27),"%d–%d of %d" % [mini(offset+1,count),mini(offset+per,count),count],15,MUTED,semibold)
	if offset>0: link_button(Rect2(p+Vector2(width-250,0),Vector2(117,40)),"Previous",prefix+":-"+str(per),"chevron-left")
	if offset+per<count:
		var next := Rect2(p+Vector2(width-117,0),Vector2(117,40))
		var color := GOLD if hit(next,prefix+":"+str(per)) else INK
		txt(next.position+Vector2(0,26),"Next",16,color,semibold,117-font_pixels(27),HORIZONTAL_ALIGNMENT_RIGHT)
		icon("chevron-right",next.get_center()+Vector2(49,0),font_pixels(18),color)

const OPTIONS := [
	["Input and groups",
		["physical","Match keys by",["Character","Position"]],
		["double_ms","Double-tap window",140,600,20," ms"],
		["exclusive","One control group per unit"],
		["cycle","When cycling units",["Select","Center","Follow"]],
		["production_cycle","When selecting production buildings",["Select","Center"]],
		["smart_select","Prefer military units when box selecting"],
		["right_click_garrison","Right-click to garrison"]
	],
	["Camera",
		["pan_speed","Edge scroll speed",200,2000,50,""],
		["edge","Edge scrolling"],
		["edge_width","Edge scroll width",4,128,2," px"],
		["key_pan_speed","Keyboard pan speed",200,2000,50,""],
		["smooth","Pan smoothing",0,350,25," ms"],
		["drag_speed","Drag pan speed",50,200,5,"%"],
		["drag_reverse","Invert drag pan"]
	],
	["Interface",
		["ui_scale","Text size",80,100,5,"%"],
		["fullscreen","Fullscreen"],
		["hints","Scenario hints"],
		["global_queue","Global production queue"],
		["health_bars","Health bars",["Contextual","Always","Hidden"]],
		["box_opacity","Selection box opacity",0,100,5,"%"],
		["pause_loss","Pause when the window loses focus"],
		["speed","Game speed",50,150,10,"%"]
	],
	["Zoom and minimap",
		["rotate_speed","Orbit sensitivity",10,100,5,"%"],
		["zoom","Starting zoom",60,160,10,"%"],
		["zoom_speed","Wheel zoom step",2,30,2,"%"],
		["zoom_cursor","Zoom toward cursor"],
		["reverse","Invert wheel zoom"],
		["minimap","Minimap orders"],
		["minimap_size","Minimap size",["100%","125%","150%"]]
	]
]

func settings_page() -> void:
	var o := menu_origin()
	var width := frame().size.x
	# Share extra space between both groups and their gutter so each row stays scannable.
	var gutter := 76.0+roundf((width-MENU_BASE_WIDTH)*0.25)
	var column := (width-gutter)*0.5
	var toolbar := Rect2(o+Vector2(0,108),Vector2(238,font_pixels(44)))
	link_button(toolbar,"Import AoE IV settings","import_settings","upload")
	if OS.has_feature("web"):
		link_button(Rect2(toolbar.position+Vector2(246,0),Vector2(190,toolbar.size.y)),"Find game files","setup","settings-2")
	link_button(Rect2(toolbar.position+Vector2(width-324,0),Vector2(118,toolbar.size.y)),"About","credits","info",HORIZONTAL_ALIGNMENT_RIGHT)
	link_button(Rect2(toolbar.position+Vector2(width-190,0),Vector2(190,toolbar.size.y)),"Restore defaults","reset_settings","rotate-ccw",HORIZONTAL_ALIGNMENT_RIGHT)

	var row_h := mini(41,18+font_pixels(25))
	var top := o.y+108+font_pixels(92)
	for i in OPTIONS.size():
		var group: Array = OPTIONS[i]
		var x := o.x+(column+gutter)*(i%2)
		var y: float = top if i<2 else top+row_h*(OPTIONS[i-2].size()-1)+font_pixels(62)
		txt(Vector2(x,y-font_pixels(15)),group[0],22,GOLD,BOOK)
		for j in range(1,group.size()):
			var row := Rect2(x,y+(j-1)*row_h,column,row_h)
			if row.has_point(pointer): draw_rect(row,Color(RAISED,0.45))
			line_at(x,row.position.y,row.size.x,STROKE if j==1 else Color(STROKE,0.48))
			var option: Array = group[j]
			txt(Vector2(x,row.get_center().y+6),option[1],16,INK,semibold)
			if option.size()==2:
				setting_switch(row,option[0])
			elif option.size()==3 or option[0]=="ui_scale":
				setting_choices(row,option)
			else:
				setting_stepper(row,option)

func setting_switch(row: Rect2, id: String) -> void:
	var over := hit(Rect2(row.end.x-62,row.position.y,62,row.size.y),"toggle:"+id)
	var on: bool = settings[id]
	var h := font_pixels(20)
	var r := Rect2(row.end.x-2*h,row.get_center().y-h*0.5,h*2,h)
	box(r,GOLD if on else Color("435a64"),INK if over else Color.TRANSPARENT,h)
	var knob := r.get_center()+Vector2(h*0.5 if on else -h*0.5,0)
	draw_circle(knob,h*0.5-3,BG if on else INK,true,-1,true)

func setting_choices(row: Rect2, option: Array) -> void:
	var id: String = option[0]
	var sizes := id=="ui_scale"
	var choices: Array = range(option[2],option[3]+1,option[4]) if sizes else option[2]
	var right := row.end.x
	var spacing := minf(16,roundf((row.size.x-612)*0.1))
	for i in range(choices.size()-1,-1,-1):
		var value: int = choices[i] if sizes else i
		var label: String = str(value)+"%" if sizes else choices[i]
		var width := semibold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(15)).x
		var step := (float(font_pixels(58)) if sizes else width+font_pixels(26))+spacing
		right -= step
		var r := Rect2(right,row.position.y,step,row.size.y)
		var active := int(settings[id])==value
		var over := hit(r,"set_option:%s:%d"%[id,value])
		center(r,label,15,GOLD if active else (INK if over else MUTED))
		if active or over:
			draw_rect(Rect2(r.get_center().x-width/2,r.end.y-3,width,2),GOLD if active else MUTED)

func setting_stepper(row: Rect2, option: Array) -> void:
	var value := int(settings[option[0]])
	var step := row.size.y
	var field := Rect2(row.end.x-step-72,row.position.y,72,step)
	center(field,str(value)+option[5],15)
	for direction in [-1,1]:
		var enabled: bool = value<option[3] if direction>0 else value>option[2]
		var r := Rect2(field.end.x if direction>0 else field.position.x-step,row.position.y,step,step)
		var over := enabled and hit(r,"adjust:%s:%d:%d:%d"%[option[0],direction*option[4],option[2],option[3]])
		icon("plus" if direction>0 else "minus",r.get_center(),font_pixels(18),GOLD if over else (INK if enabled else STROKE))

func summary() -> void:
	var o := menu_origin()
	var width := frame().size.x
	var d := Training.attempt(details,reviewed_attempt)
	var reviewing := reviewed_attempt>=0 and not d.has("attempts")
	var index := int(d.drill)
	var scenario: bool = d.get("live",false)
	var button_h := font_pixels(44)
	link_button(Rect2(o+Vector2(0,108),Vector2(210,button_h)),"All attempts" if reviewing else "Back to drills","attempt:-1" if reviewing else "page:0","chevron-left")
	link_button(Rect2(o+Vector2(width-480,108),Vector2(184,button_h)),"New setup (N)","start","wind",HORIZONTAL_ALIGNMENT_RIGHT)
	key_button(Rect2(o+Vector2(width-270,108),Vector2(270,button_h)),"Retry set" if reviewing else "Retry same setup","retry","rotate-ccw",true,"Enter")
	var title := o+Vector2(0,108+button_h+font_pixels(48))
	icon(glyph_for(index),title+Vector2(15,0),font_pixels(30))
	var prefix := "Attempt %d   ·   "%(reviewed_attempt+1) if reviewing else ""
	var heading: String=d.get("design",{}).get("title",scenario_name(index))
	# An isolated objective can switch sides on each attempt.
	if reviewing and d.outcomes.size()==1 and d.has("design") and heading==d.design.goals[0].title:
		heading=d.outcomes[0].title
	txt(title+Vector2(46,11),prefix+heading,30,INK,BOOK,width-46)
	txt(title+Vector2(46,font_pixels(34)+6),"   ·   ".join(PackedStringArray(["Scenario" if scenario else "Guided drill",str(d.date),str(d.profile),"%d%% speed"%d.speed])),15,MUTED,semibold,width-46)
	if d.get("attempts",[]).size()>1:
		repeat_results(title+Vector2(0,74),d,width)
		return
	var metrics := []
	if scenario:
		var rows: Array = d.outcomes
		metrics.append(["Objectives met","%d / %d" % [rows.size()-int(d.mistakes),rows.size()],MINT if int(d.mistakes)==0 else WARN])
		metrics.append(["Time",time_label(d.seconds),GOLD])
		if d.has("losses"): metrics.append(["Units lost",str(int(d.losses)),WARN if d.losses else MINT])
		if Training.tracks_production(d):
			metrics.append(["Total TC idle time" if index==11 else "Town Center idle",str(d.stats.get("Town Center idle","—")),GOLD])
		if d.get("corrections",0)>0: metrics.append(["Corrections",str(int(d.corrections)),GOLD])
		if d.stats.has("Villager downtime"): metrics.append(["Villager downtime",str(d.stats["Villager downtime"]),GOLD])
		if d.stats.has("Population blocked"): metrics.append(["Population blocked",str(d.stats["Population blocked"]),GOLD])
		metrics.append(["Inputs",str(int(d.inputs)),GOLD])
		if int(d.get("unassigned",0))>0: metrics.append(["Unassigned keys",str(int(d.unassigned)),WARN])
	else:
		metrics.append(["Time",time_label(d.seconds),GOLD])
		metrics.append(["Errors",str(int(d.mistakes)),MINT if int(d.mistakes)==0 else WARN])
		metrics.append(["Commands",str(int(d.inputs)),GOLD])
		metrics.append(["Best without errors",best(index),GOLD])
	var start := title+Vector2(0,font_pixels(68))
	line_at(start.x,start.y,width)
	var column := width/metrics.size()
	for i in metrics.size():
		var point := start+Vector2(i*column,0)
		txt(point+Vector2(0,font_pixels(30)),metrics[i][0],15,MUTED,semibold,column-8)
		txt(point+Vector2(0,font_pixels(68)),metrics[i][1],28,metrics[i][2],BOOK,column-8)
	var p := start+Vector2(0,font_pixels(92))
	line_at(p.x,p.y,width)
	if scenario: objective_results(p,d,width)
	else: guided_results(p,d,width)

func objective_results(p: Vector2, d: Dictionary, width: float) -> void:
	var rows: Array = d.outcomes
	var span := 1.0
	for goal in rows: span = maxf(span,goal.due)
	var timed: bool=rows.size()>0 and rows[0].has("order")
	var selection: bool=timed and rows.any(func(r): return r.get("selection",-1)>=0)
	var reaction: bool=rows.size()==1 and rows[0].has("reaction")
	var headings := ["Objective",("After launch" if reaction else "Valid order") if timed else "Time window","Result","0 – %d s" % ceili(span)]
	# Give most of the extra room to the shared time axis and long objective names.
	var spare := width-MENU_BASE_WIDTH
	var columns := PackedFloat32Array([0,500+spare*0.30,670+spare*0.35,975+spare*0.55])
	var selection_x := 421+spare*0.30
	if selection:
		columns[1]=selection_x+117
		txt(p+Vector2(selection_x,font_pixels(36)),"Selection",15,MUTED,semibold)
	var can_repeat: bool = d.has("design") and (rows.size()>1 or reviewed_attempt>=0)
	var timeline := width-columns[3]-6-(130 if can_repeat else 0)
	var scale_x := timeline/span
	var pitch := font_pixels(46)
	for i in columns.size():
		txt(p+Vector2(columns[i],font_pixels(36)),headings[i],15,MUTED,semibold)
	var top := p+Vector2(0,font_pixels(54))
	for i in rows.size():
		var row: Dictionary = rows[i]
		var q := top+Vector2(0,(i+0.5)*pitch)
		var ok: bool = row.state=="done"
		line_at(q.x,q.y-pitch*0.5,width,Color(STROKE,0.65))
		icon("circle-check" if ok else "x",q+Vector2(10,0),font_pixels(17),MINT if ok else WARN)
		txt(q+Vector2(32,6),row.title,16,INK,semibold,(selection_x if selection else columns[1])-48)
		if selection: txt(q+Vector2(selection_x,6),Training.timing(row.get("selection",-1)),15,MUTED,semibold)
		var order := Training.timing(row.reaction if reaction else Training.order_time(row))
		txt(q+Vector2(columns[1],6),order if timed else "%ds – %ds" % [row.opens,row.due],15,MUTED,semibold)
		var result := "Met at %.1fs" % row.ended if ok else "Missed"
		if not ok and row.progress>0: result += " · %d%%" % roundi(row.progress*100)
		if row.get("corrections",0) and ok: result="Corrected · %.1fs" % row.ended
		if ok and row.has("reaction") and not reaction: result=Training.timing(row.reaction)+" after launch"
		if not ok and row.get("feedback",""): result=row.feedback
		var note := Training.outcome_note(row)
		if note: result=note+"   ·   "+(result if ok else "Missed")
		txt(q+Vector2(columns[2],6),result,15,(GOLD if row.get("corrections",0) else MINT) if ok else WARN,semibold,columns[3]-columns[2]-10)
		# All objectives share one axis. The thick segment is the available window.
		var origin := q+Vector2(columns[3],0)
		var start := origin+Vector2(row.opens*scale_x,0)
		var deadline := origin+Vector2(row.due*scale_x,0)
		var end := origin+Vector2(row.ended*scale_x,0)
		draw_line(origin,origin+Vector2(timeline,0),STROKE,2)
		draw_line(start,deadline,MUTED,4)
		if ok: draw_line(start,end,MINT,4)
		draw_circle(end,5,MINT if ok else WARN,true,-1,true)
		if can_repeat:
			link_button(Rect2(q+Vector2(width-128,-pitch/2),Vector2(128,pitch)),"Repeat ×5","isolate:"+str(i),"rotate-ccw",HORIZONTAL_ALIGNMENT_RIGHT)
	var bottom := top.y+rows.size()*pitch
	if d.get("baseline",{}).get("retest",false):
		compare_results(Vector2(p.x,bottom),d,width)
		return
	var extra := PackedStringArray()
	for row in rows:
		if (row.get("corrections",0)>0 or (row.state=="missed" and Training.outcome_note(row)!="")) and row.get("feedback",""):
			extra.append(row.feedback)
			break
	if Training.tracks_production(d) and d.stats.has("Longest TC gap"):
		extra.append("Longest Town Center gap  %s" % d.stats["Longest TC gap"])
	for name in d.stats.get("metrics",{}):
		if timed and name in ["Selection","First order"]: continue
		extra.append("%s  %s"%[name,d.stats.metrics[name]])
	if int(d.stats.get("Orders",0))>0:
		extra.append("Unit orders  %s" % d.stats["Orders"])
	if extra.size():
		line_at(p.x,bottom,width)
		bottom += font_pixels(31)
		txt(Vector2(p.x,bottom),"      ·      ".join(extra),15,MUTED,semibold,width)
	previous_runs(bottom+font_pixels(42))

func guided_results(p: Vector2, d: Dictionary, width: float) -> void:
	var keys: Array = d.stats.keys()
	var pitch := font_pixels(44)
	var top := p+Vector2(0,font_pixels(12))
	var column := (width-40)*0.5
	var value_x := 290+(width-MENU_BASE_WIDTH)*0.2
	for i in keys.size():
		var q := top+Vector2((i%2)*(column+40),(floori(i/2.0)+0.5)*pitch+6)
		txt(q,str(keys[i]),16,MUTED,semibold,value_x-10)
		txt(q+Vector2(value_x,0),str(d.stats[keys[i]]),16,INK,semibold,column-value_x)
	var lines := str(d.get("advice","")).split("     •     ",false)
	var bottom := top.y+ceili(keys.size()/2.0)*pitch+font_pixels(12)
	if lines.size():
		line_at(p.x,bottom,width)
		for detail in lines:
			bottom += font_pixels(32)
			txt(Vector2(p.x,bottom),detail.replace("    /    ","   ·   "),16,MINT,semibold,width)
	previous_runs(bottom+font_pixels(42))

## Earlier runs of the same drill and mode, newest first, in whatever space is left.
func previous_runs(top: float) -> void:
	var o := menu_origin()
	var width := frame().size.x
	var stretch := width/MENU_BASE_WIDTH
	var pitch := font_pixels(40)
	var first := top+font_pixels(24)
	var fit := floori((o.y+880-first)/pitch)
	if fit<1: return
	var shown := 0
	for n in history.size():
		var h: Dictionary = history[n]
		if h.get("design",{})!=details.get("design",{}): continue
		if is_same(h,details) or int(h.drill)!=int(details.drill) or h.get("live",false)!=details.get("live",false): continue
		if shown==0: txt(Vector2(o.x,top+6),"Earlier runs",19,INK,BOOK)
		var r := Rect2(o.x,first+shown*pitch,width,pitch)
		var over := review_row(r,n)
		var q := r.position+Vector2(0,pitch*0.5+5)
		txt(q,str(h.date),15,GOLD if over else INK,semibold,240*stretch-20)
		txt(q+Vector2(240*stretch,0),result_label(h),15,MINT if int(h.mistakes)==0 else WARN,semibold,240*stretch-20)
		txt(q+Vector2(480*stretch,0),time_label(h.seconds),15,INK,semibold,140*stretch-20)
		txt(q+Vector2(620*stretch,0),"%d%% speed" % h.speed,15,MUTED,semibold,160*stretch-20)
		txt(q+Vector2(780*stretch,0),str(h.profile),15,MUTED,semibold,width-780*stretch-35)
		shown += 1
		if shown>=fit: return

const FILTERS := ["All hotkeys","Camera","Control groups","Unit selection","Orders","Economy","Unassigned","This drill","Conflicts"]
const FILTER_ICONS := ["keyboard","focus","users","mouse-pointer-2","swords","castle","minus","target","info"]
func binding_category(id: String) -> int:
	if id.begins_with("hkgroup"): return 2
	if id.begins_with("pan") or id.contains("camera") or id.begins_with("rotate") or id.begins_with("zoom") or id in ["minimap_cycle_zoom_level","orbit","default","focus_event_cue","follow_selected","focus_selected","select_focus_capital"]: return 1
	if id.ends_with("_monastery") or id.ends_with("_siege_workshop") or id.ends_with("_keep") or id.ends_with("_university") or id.ends_with("_barracks") or id.ends_with("_stables") or id.ends_with("_blacksmith") or id.ends_with("_archery_range") or id.ends_with("_buildings") or id in ["pick_next_town","select_all_town_centers"]: return 5
	if id.begins_with("pick_") or id.begins_with("subselect") or id.begins_with("select_all"): return 3
	if id in binds.commands("army") or id in binds.commands("transport_ship") or id in binds.commands("monk") or id in binds.commands("mangonel") or id=="escape": return 4
	return 5

func filtered() -> Array:
	var out := []
	for id in binds.labels:
		if key_filter==7:
			if id not in drill_keys: continue
		elif key_filter==6:
			if not binds.entries[id].is_empty(): continue
		elif key_filter==8:
			if not binds.conflict(id): continue
		elif key_filter!=0 and binding_category(id)!=key_filter: continue
		if exact_key:
			if exact_key in binds.entries[id] or "2× "+exact_key in binds.entries[id]: out.append(id)
		elif not query or binds.label(id).containsn(query):
			out.append(id)
		else:
			for chord in binds.entries[id]:
				if binds.key_name(chord).containsn(query) or chord.containsn(query):
					out.append(id)
					break
	if key_filter==7:
		out.sort_custom(func(a,b): return drill_keys.find(a)<drill_keys.find(b))
	return out

func controls_page() -> void:
	var o := menu_origin()
	var drill := key_filter==7
	var available := frame().size.x
	var extra := available-MENU_BASE_WIDTH
	var sidebar := 258.0+minf(72,roundf(extra*0.10))
	var table := o+Vector2(sidebar+36+minf(100,roundf(extra*0.15)),125)
	var width := o.x+available-table.x
	# Give the action, both bindings and the space between them room to grow.
	# Editing, column labels and hit targets all use these same two anchors.
	var growth := width-1006.0
	var key_width := 224.0+roundf(growth*0.20)
	var gap := 12.0+roundf(growth*0.10)
	var secondary := width-key_width-9
	var primary := secondary-key_width-gap
	var key_x := Vector2(primary,secondary)
	var left := Vector2(o.x,table.y+font_pixels(10))
	var toolbar_h := font_pixels(46)
	var row_h := font_pixels(55)
	var rows_top := table+Vector2(0,font_pixels(113))
	var footer_y := rows_top.y+key_rows*row_h+font_pixels(16)
	var capture := modal=="edit"
	# Keep all actions in the table. The sidebar only filters the view.
	var row := 0
	for i in [0,1,2,3,4,5,6,8]:
		var r := Rect2(left+Vector2(0,row*font_pixels(52)+(font_pixels(26) if row>=6 else 0)),Vector2(sidebar,toolbar_h))
		if i==6: line_at(left.x,r.position.y-font_pixels(16),sidebar)
		var over := hit(r,"filter:"+str(i))
		var active: bool = i==key_filter
		var color := GOLD if active else (INK if over else MUTED)
		var mid := Vector2(left.x,r.get_center().y)
		if active: draw_rect(Rect2(mid-Vector2(0,font_pixels(16)),Vector2(3,font_pixels(32))),GOLD)
		icon(FILTER_ICONS[i],mid+Vector2(font_pixels(27),0),font_pixels(20),color)
		txt(mid+Vector2(font_pixels(54),6),FILTERS[i],17,color,semibold)
		row+=1
	if custom_keys:
		var reset := Rect2(o.x+font_pixels(14),footer_y-1,sidebar-font_pixels(14),42)
		txt(reset.position-Vector2(0,font_pixels(8)),binds.profile_name,15,MUTED,semibold,reset.size.x)
		link_button(reset,"Reset hotkeys","reset_keys","rotate-ccw")
	if drill:
		txt(table+Vector2(0,toolbar_h*0.5+7),scenario_name(current),23,INK,BOOK,width-248)
		btn(Rect2(table+Vector2(width-176,0),Vector2(176,toolbar_h-2)),"Start","start","play",true,16)
	else:
		var search := Rect2(table,Vector2(primary+5,toolbar_h))
		var look := modal=="lookup"
		var mid := Vector2(table.x,search.get_center().y)
		box(search,PANEL,GOLD if hit(search,"search") or searching or look else STROKE,4)
		icon("keyboard",mid+Vector2(font_pixels(26),0),font_pixels(19),MUTED)
		var label := "Search hotkeys"
		if searching: label = query+"|"
		elif exact_key: label = binds.key_name(exact_key)
		elif query: label = query
		if look: label = binds.key_name(pending_mod)+" + …" if pending_mod else "Press a key…"
		txt(mid+Vector2(font_pixels(51),6),label,16,INK if query or exact_key or searching or look else MUTED,regular,search.size.x-107)
		if query or exact_key or searching or look:
			var clear := Rect2(search.end-Vector2(46,toolbar_h),Vector2(46,toolbar_h))
			icon("x",clear.get_center(),font_pixels(18),GOLD if hit(clear,"clear") else MUTED)
		var lookup := Rect2(Vector2(search.end.x+12,table.y),Vector2(159,toolbar_h))
		var hot := hit(lookup,"lookup")
		center(lookup,"Cancel" if look else "Find by key",16,GOLD if hot or look else MUTED)
		link_button(Rect2(table+Vector2(width-220,0),Vector2(220,toolbar_h)),"Import hotkeys","import","upload",HORIZONTAL_ALIGNMENT_RIGHT)
	var heading := rows_top-Vector2(0,font_pixels(17))
	txt(heading+Vector2(12,0),"Action",15,MUTED,semibold)
	for j in 2:
		center(Rect2(heading+Vector2(key_x[j],-22),Vector2(key_width,34)),["Primary","Secondary"][j],15,MUTED)
	var items := filtered()
	key_page = clampi(key_page,0,maxi(0,items.size()-1)/key_rows*key_rows)
	if capture: targets.clear()
	for i in mini(key_rows,items.size()-key_page):
		var id: String = items[i+key_page]
		var pos := rows_top+Vector2(0,i*row_h)
		var mid := pos+Vector2(0,row_h*0.5)
		var here := capture and editing==id
		var conflict: String = binds.conflict(id)
		if here: draw_rect(Rect2(pos,Vector2(width,row_h)),PANEL)
		line_at(pos.x,pos.y,width)
		var baseline := mid.y+6-(font_pixels(8) if conflict and not here else 0)
		var label_width := primary-(175 if here else 27)
		txt(Vector2(pos.x+12,baseline),binds.label(id),17,INK,semibold,label_width)
		if conflict and not here: txt(Vector2(pos.x+12,baseline+font_pixels(20)),conflict,14,WARN,regular,label_width)
		var inset := font_pixels(7)
		var key_size := Vector2(key_width,row_h-2*inset)
		if here:
			var toggle := Rect2(pos+Vector2(primary-155,inset),Vector2(147,key_size.y))
			var over := hit(toggle,"double")
			var check_size := Vector2.ONE*font_pixels(18)
			var check := Rect2(toggle.position+Vector2(17,key_size.y*0.5)-check_size/2,check_size)
			box(check,GOLD if double_edit else BG,GOLD if over or double_edit else MUTED,3)
			if double_edit: icon("check",check.get_center(),font_pixels(15),BG)
			txt(check.get_center()+Vector2(18,5),"Double tap",15,GOLD if double_edit or over else MUTED,semibold)
			var tools_x := key_x[1-slot]+(key_width-224)*0.5
			var listening := Rect2(pos+Vector2(key_x[slot],inset),key_size)
			hit(listening,"record")
			box(listening,BG,GOLD,3)
			center(listening,binds.key_name(pending_mod)+" + …" if pending_mod else "Press a key…",16,GOLD)
			if binds.entries[id].size()>slot:
				var clear := Rect2(pos+Vector2(tools_x+6,inset),Vector2(101,key_size.y))
				center(clear,"Clear",15,WARN if hit(clear,"unbind") else INK)
			var cancel := Rect2(pos+Vector2(tools_x+118,inset),Vector2(106,key_size.y))
			center(cancel,"Cancel",15,GOLD if hit(cancel,"close") else INK)
			continue
		for j in 2:
			var r := Rect2(pos+Vector2(key_x[j],inset),key_size)
			var over := not capture and hit(r,"edit:%s:%d"%[id,j])
			var ordered: Array = binds.entries[id]
			var label: String = binds.key_name(str(ordered[j])) if ordered.size()>j else ""
			if label or over:
				var cap_w := clampf(semibold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(15)).x+font_pixels(32),font_pixels(56),key_width)
				var cap := Vector2(cap_w,font_pixels(34))
				box(Rect2(r.get_center()-cap/2,cap),RAISED if over else BG,GOLD if over else STROKE,3)
			if label: center(r,label,15,GOLD)
			else: icon("plus",r.get_center(),font_pixels(17),GOLD if over else MUTED)
	if items.is_empty():
		var empty := "No conflicts" if key_filter==8 and not query else "No hotkeys found"
		if exact_key: empty = binds.key_name(exact_key)+" is unassigned"
		elif key_filter==6 and not query: empty = "All actions have hotkeys"
		center(Rect2(rows_top+Vector2(0,font_pixels(42)),Vector2(width,font_pixels(84))),empty,17,MUTED)
	if not capture:
		pager(Vector2(table.x,footer_y),key_page,items.size(),"keys",key_rows,width)


var settings_preview := {}

func settings_dialog() -> void:
	var changes: Dictionary = settings_preview.changes
	var h := 204.0+changes.size()*40
	var r := Rect2((size-Vector2(532,h))/2,Vector2(532,h))
	box(r,PANEL,STROKE,10)
	var p := r.position+Vector2(28,44)
	txt(p,"Import AoE IV settings",25,INK,BOOK)
	txt(p+Vector2(0,34),"Only these settings will change.",16,MUTED)
	var y := p.y+64
	for section in OPTIONS:
		for row in section.slice(1):
			var id: String = row[0]
			if not changes.has(id): continue
			var val = changes[id]
			var suffix: String = row[5] if row.size()>5 else ""
			var current_value := ("On" if settings[id] else "Off") if val is bool else str(settings[id])+suffix
			var new_value := ("On" if val else "Off") if val is bool else str(val)+suffix
			line_at(p.x,y-15,476)
			txt(Vector2(p.x,y+11),row[1],16,INK)
			center(Rect2(p.x+260,y-14,90,40),current_value,16,MUTED)
			icon("arrow-right",Vector2(p.x+364,y+6),16,MUTED)
			center(Rect2(p.x+386,y-14,90,40),new_value,16,GOLD)
			y+=40
	btn(Rect2(r.end-Vector2(310,68),Vector2(126,42)),"Cancel","close","",false,16)
	btn(Rect2(r.end-Vector2(168,68),Vector2(140,42)),"Apply","apply_settings","",true,16)

func overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("050c11cd"))
	targets.clear()
	if modal=="settings_import":
		settings_dialog()
		return
	if modal=="reset_keys":
		var r := Rect2((size-Vector2(454,188))/2,Vector2(454,188))
		box(r,PANEL,STROKE,10)
		txt(r.position+Vector2(28,49),"Reset hotkeys?",25,INK,BOOK)
		txt(r.position+Vector2(28,85),"You’ll lose your custom hotkeys in this browser.",16,MUTED)
		btn(Rect2(r.position+Vector2(140,119),Vector2(116,42)),"Cancel","close","",false,16)
		btn(Rect2(r.position+Vector2(270,119),Vector2(156,42)),"Reset hotkeys","confirm","",true,16)
		return
	var height := 330
	var o := (size-Vector2(680,height))/2
	box(Rect2(o,Vector2(680,height)),PANEL,STROKE,10)
	var close := Rect2(o+Vector2(624,16),Vector2(40,40))
	var over := hit(close,"close")
	if over: box(close,RAISED,STROKE)
	icon("x",close.get_center(),18,GOLD if over else MUTED)
	var bottom := o.y+height-36-48
	if modal=="credits":
		txt(o+Vector2(36,56),"About",28,INK,BOOK)
		para(o+Vector2(36,100),"Practice AoE4 controls offline. This project is unaffiliated with Microsoft or World’s Edge.",600,17,INK,25)
		para(o+Vector2(36,160),"Built with Godot Engine. Icons by Lucide and Feather. Manrope and Source Serif 4 use the SIL Open Font License. Original field art and a generated landscape illustration.",600,15,MUTED,23)
		btn(Rect2(o.x+36,bottom,240,48),"Notices and licenses","licenses","info",false,16)

func compare_results(p: Vector2,d: Dictionary,width: float) -> void:
	line_at(p.x,p.y,width)
	var b: Dictionary=d.baseline
	var title: String="Retest   ·   "+d.outcomes[int(b.index)].title
	if d.hints or b.hints: title+="   ·   Hints "+("on" if b.hints else "off")+" → "+("on" if d.hints else "off")
	if int(b.speed)!=int(d.speed): title+="   ·   %d%% → %d%% speed"%[b.speed,d.speed]
	txt(p+Vector2(0,28),title,17,GOLD,semibold,width)
	var rows:=Training.comparison(d)
	var pitch: float=(width-122)/rows.size()
	txt(p+Vector2(0,86),"Before",15,MUTED,semibold)
	txt(p+Vector2(0,112),"Retest",15,INK,semibold)
	for i in rows.size():
		var x := 122+i*pitch
		txt(p+Vector2(x,58),rows[i][0],15,MUTED,semibold,pitch-4)
		txt(p+Vector2(x,86),rows[i][1],16,MUTED,regular,pitch-4)
		txt(p+Vector2(x,112),rows[i][2],16,INK,semibold,pitch-4)

func repeat_results(p:Vector2,d:Dictionary,width:float) -> void:
	var attempts: Array=d.attempts
	var first := attempts.map(Training.first_order)
	var reaction := first.any(func(r):return r.has("reaction")) and attempts.all(func(a):return a.get("outcomes",[]).size()==1)
	var good := []
	for i in attempts.size():
		var a: Dictionary=attempts[i]
		var value: float=first[i].get("reaction",-1) if reaction else Training.order_time(first[i])
		if a.missed==0 and a.get("corrections",0)==0 and value>=0: good.append(value)
	good.sort()
	line_at(p.x,p.y,width)
	txt(p+Vector2(0,40),"%d / %d clean attempts" % [d.clean,attempts.size()],23,MINT,BOOK)
	if good.size():
		var mid := int(good.size()/2)
		var median := Training.timing((good[mid]+good[good.size()-1-mid])*0.5)
		var metric := "Median after launch" if reaction else "Median valid order"
		txt(p+Vector2(width*0.28,40),metric+"   "+median+"   ·   Clean attempts",16,INK,semibold,width*0.43)
	if d.has("baseline"):
		link_button(Rect2(p+Vector2(width-312,10),Vector2(312,44)),"Retest full scenario","retest","rotate-ccw",HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		txt(p+Vector2(width*0.75,40),"Total time   "+time_label(d.seconds),18,INK,semibold)
	var headers := ["Attempt","Camera","Selection","After launch" if reaction else "Valid order","Finished","Corrections","Units lost","Result"]
	var columns := [0,1,2,3,4,5,6,7]
	if not first.any(func(r):return r.get("view",-1)>=0): columns.erase(1)
	if not first.any(func(r):return r.get("selection",-1)>=0): columns.erase(2)
	if not attempts.any(func(a):return a.get("corrections",0)>0): columns.erase(5)
	if not d.has("losses"): columns.erase(6)
	var dx: float=width*0.64/(columns.size()-1)
	for j in columns.size(): txt(p+Vector2(dx*j,87),headers[columns[j]],16,MUTED,semibold,dx-4)
	var pitch := minf(47,510.0/attempts.size())
	for i in attempts.size():
		var row: Dictionary=attempts[i]
		var y := 102+i*pitch
		line_at(p.x,p.y+y,width,STROKE)
		var corrections: int=row.get("corrections",0)
		var value: float=first[i].get("reaction",-1) if reaction else Training.order_time(first[i])
		var items := [str(i+1),Training.timing(first[i].get("view",-1)),Training.timing(first[i].get("selection",-1)),
			Training.timing(value),Training.timing(row.elapsed if not row.missed else -1),str(corrections),
			str(int(row.get("losses",0))),Training.attempt_label(row)]
		var detail: bool=not row.get("outcomes",[]).is_empty()
		for j in columns.size():
			var col := INK if columns[j]!=7 else WARN if row.missed else GOLD if corrections else MINT
			if columns[j]==6 and row.get("losses",0): col=WARN
			var room := width-dx*j-(102 if detail else 0) if columns[j]==7 else dx-4
			txt(p+Vector2(dx*j,y+pitch/2+5),items[columns[j]],16,col,semibold,room)
		if detail:
			link_button(Rect2(p+Vector2(width-99,y),Vector2(99,pitch)),"Details","attempt:"+str(i),"chevron-right",HORIZONTAL_ALIGNMENT_RIGHT)
