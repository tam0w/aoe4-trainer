extends RefCounted
## One entry per producer rather than one per item. Numeric suffixes refer
## to the same building even when an earlier building finishes training.
const WIDTH := 183.0
const GAP := 5.0
const HEIGHT := 51.0
const PAGER := 54.0
const LABELS := {"town_center":"Town Center","archery_range":"Range","barracks":"Barracks","blacksmith":"Blacksmith","stable":"Stable","monastery":"Monastery","siege_workshop":"Workshop","market":"Market","dock":"Dock","university":"University"}
var page := 0
var pages := 1

func entries(sim) -> Array:
	var counts := {}
	var rows := []
	for u in sim.units:
		if u.enemy or u.hp<=0 or u.kind not in LABELS: continue
		counts[u.kind] = counts.get(u.kind,0)+1
		if u.queue.is_empty():
			# Keep a TC visible after its first completion so a missed refill
			# is easy to see. Don't populate unrelated drills with idle icons.
			if u.kind!="town_center" or (u.trained==0 and not u.has("research") and not u.get("show_idle",false)): continue
		rows.append({"unit":u,"number":counts[u.kind],"name":LABELS[u.kind],
			"item":u.queue.front() if not u.queue.is_empty() else "",
			"stalled":sim.queue_stalled(u)})
	for row in rows:
		if counts[row.unit.kind]>1:
			row.name = ("TC" if row.unit.kind=="town_center" else row.name)+" "+str(row.number)
	return rows

func page_size(available: float, total: int) -> int:
	if total*(WIDTH+GAP)-GAP <= available: return maxi(1,total)
	return maxi(1,floori((available-PAGER)/(WIDTH+GAP)))

func draw(a, left: float, top: float) -> void:
	var rows := entries(a.sim)
	if rows.is_empty():
		page = 0
		return
	var capacity := page_size(a.minimap_frame().position.x-left-12,rows.size())
	pages = ceili(float(rows.size())/capacity)
	page = clampi(page,0,pages-1)
	var x := left
	var hovered := {}
	for i in range(page*capacity,mini(rows.size(),(page+1)*capacity)):
		var row: Dictionary = rows[i]
		var r := Rect2(x,top,WIDTH,HEIGHT)
		var hot: bool = a.hit(r,"producer:"+str(row.unit.id))
		if hot: hovered = {"row":row,"rect":r}
		_tile(a,row,r,hot)
		x += WIDTH+GAP
	if pages>1:
		var r := Rect2(x,top,PAGER,HEIGHT)
		var hot: bool = a.hit(r,"more_queues")
		a.box(r,a.RAISED if hot else a.GLASS,a.STROKE,4)
		a.center(Rect2(x,top+2,PAGER,23),"%d/%d"%[page+1,pages],14,a.GOLD)
		a.icon("chevron-right",Vector2(x+PAGER*0.5,top+36),16)
	if not hovered.is_empty() and not a.paused and a.drag=="":
		_details(a,hovered.row,hovered.rect)

func _tile(a,row: Dictionary,r: Rect2,hot: bool) -> void:
	var u: Dictionary = row.unit
	var idle: bool = row.item==""
	var selected: bool = u.id in a.sim.selected
	var color: Color = a.WARN if row.stalled else (a.GOLD if hot or selected else a.STROKE)
	a.box(r,a.RAISED if hot else a.GLASS,color,4)
	var p := r.position
	var label: String = a.binds.label(row.item) if not idle else "Idle"
	var portrait: String = row.item.trim_prefix("train_").trim_prefix("produce_")
	var left := 10.0
	if idle:
		a.icon("castle",p+Vector2(20,24),22,a.MUTED)
		left = 39
	elif portrait in a.field.PEOPLE:
		a.field.draw_portrait(a,portrait,p+Vector2(19,23))
		left = 38
	var label_width := WIDTH-left-6
	var title_width := label_width-62 if row.stalled else label_width
	var font_size := 15
	if a.semibold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>title_width: font_size = 14
	a.txt(p+Vector2(left,20),label,font_size,a.GOLD if idle else a.INK,a.semibold,title_width)
	var waiting: int = u.queue.size()-1
	var extra := "+%d"%waiting if waiting>0 else ""
	var building: String = row.name
	if row.stalled:
		a.txt(p+Vector2(left,20),"Blocked",14,a.WARN,a.semibold,label_width-3,HORIZONTAL_ALIGNMENT_RIGHT)
	a.txt(p+Vector2(left,39),building,14,a.MUTED,a.semibold,label_width)
	if extra:
		a.txt(p+Vector2(left,39),extra,14,a.GOLD,a.semibold,label_width-3,HORIZONTAL_ALIGNMENT_RIGHT)
	if not idle:
		a.draw_rect(Rect2(p+Vector2(5,45),Vector2(WIDTH-10,3)),a.STROKE)
		a.draw_rect(Rect2(p+Vector2(5,45),Vector2((WIDTH-10)*u.progress/a.sim.queue_seconds(u),3)),a.WARN if row.stalled else a.GOLD)

func _details(a,row: Dictionary,r: Rect2) -> void:
	var u: Dictionary = row.unit
	var qty := {}
	for i in range(1,u.queue.size()):
		var cmd: String = u.queue[i]
		qty[cmd] = qty.get(cmd,0)+1
	var h := 97+qty.size()*22+(22 if row.item else 0)
	var p := Vector2(minf(r.position.x,a.minimap_frame().position.x-302),r.position.y-h-6)
	a.box(Rect2(p,Vector2(290,h)),a.GLASS,a.STROKE,4)
	a.txt(p+Vector2(14,23),row.name,16,a.GOLD,a.semibold)
	var status := "Idle"
	if row.stalled: status = a.binds.label(row.item)+" · Population limit"
	elif row.item: status = "%s   ·   %.1f s left"%[a.binds.label(row.item),maxf(0,a.sim.queue_seconds(u)-u.progress)]
	a.txt(p+Vector2(14,46),status,15,a.WARN if row.stalled else a.INK,a.semibold)
	var y := 68
	for item in qty:
		a.txt(p+Vector2(14,y),"%d × %s waiting"%[qty[item],a.binds.label(item)],14,a.MUTED)
		y+=22
	a.line_at(p.x+14,p.y+y-7,262)
	var tip := "Click to select and center" if a.sim.production_cycle>0 else "Click to select · Double-click to center"
	a.txt(p+Vector2(14,y+16),tip,14,a.MUTED)
	if row.item:
		a.txt(p+Vector2(14,y+38),"Ctrl-click to cancel "+a.binds.label(u.queue.back()),14,a.MUTED,a.regular,262)
