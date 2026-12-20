extends SceneTree
## Check the scenario menu against the real session opened by Start.
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func check_layout() -> void:
	var app := preload("res://src/library.gd").new()
	check(app.regular.base_font==app.FACE and app.semibold.base_font==app.FACE,"menu uses the bundled font")
	var previous := 0.0
	# Godot expands the logical canvas horizontally beyond 16:10.
	for width in [1440,1600,1819,2133,2400]:
		app.size = Vector2(width,900)
		var menu: Rect2 = app.frame()
		var list: Rect2 = app.list_rect()
		var detail: Rect2 = app.detail_rect()
		var preview: Rect2 = app.preview_rect(detail)
		check(menu.position.x==70 and menu.end.x==width-70,"side margins at %d"%width)
		check(list.position.x==menu.position.x and list.end.x+40<=detail.position.x,"space between panes at %d"%width)
		check(detail.end.x==menu.end.x and detail.size.x>previous,"detail pane uses extra width at %d"%width)
		check(detail.encloses(preview) and is_equal_approx(preview.size.aspect(),17.0/11.0),"uncropped map at %d"%width)
		check(list.encloses(app.scroll_thumb()) and app.scroll_thumb().end.x<=list.position.x+app.LIST_GUTTER,"scrollbar on left inside list at %d"%width)
		previous = detail.size.x
	app.free()

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		quit(2)
		return
	var scene = preload("res://main.tscn")
	var app = scene.instantiate()
	check_layout()
	# Simulate a save made before users could opt out of the new default.
	var path := ProjectSettings.globalize_path(app.DB)
	var old := FileAccess.open(path,FileAccess.WRITE)
	old.store_string(JSON.stringify({"settings":{"edge":false,"pan_speed":1040}}))
	old.close()
	root.add_child(app)
	check(app.settings.edge and app.settings.pan_speed==1040,"enable edges without resetting other camera choices")
	check(app.text_percent==90 and app.visible_rows()==15,"90% when no text size has been saved")
	app.do_action("toggle:edge")
	app.queue_free()
	await process_frame
	app = scene.instantiate()
	root.add_child(app)
	check(not app.settings.edge,"remember explicit edge opt-out")
	check(app.list_rows().size()==43,"five headings and thirty-eight scenarios")
	app.do_action("fold_section:0")
	check(0 not in app.list_rows() and 7 in app.list_rows(),"collapse just camera drills")
	app.do_action("mode:guided")
	check(app.list_rows().size()==12,"guided sections open independently")
	app.do_action("mode:scenario")
	app.scroll_list(80)
	check(app.list_offset==28,"scroll to final section")
	app.do_action("fold_section:2")
	check(app.list_offset==23,"collapse clamps scroll position")
	app.do_action("choose:14")
	check(14 in app.list_rows().slice(app.list_offset,app.list_offset+app.visible_rows()),"reveal hidden selection")
	for mode in ["scenario","guided"]:
		app.do_action("mode:"+mode)
		for category in app.SECTIONS.size():
			for id in app.section_items(category):
				app.do_action("choose:"+str(id))
				app.ensure_preview()
				var variant: int = app.preview.variant
				if app.live:
					app.do_action("shuffle")
					check(app.preview.variant!=variant,"new deployment "+str(id))
					variant = app.preview.variant
				var sim = app.preview.sim
				var roster := {}
				for u in sim.units:
					if u.kind not in sim.BUILDINGS and not u.enemy:
						roster[u.kind] = roster.get(u.kind,0)+1
				check(roster==app.preview.forces and roster.size()<=8,"unit counts "+str(id))
				app.do_action("drill_keys")
				app.do_action("page:0")
				app.do_action("start")
				var actual = app.arena.sim
				check(app.arena.variant==variant and actual.sites==sim.sites and actual.terrain_seed==sim.terrain_seed,"map matches "+str(id))
				check(actual.units==sim.units and actual.objective==sim.objective and actual.total==sim.total,"units and tasks match "+str(id))
				app.leave_arena({},0)
				await process_frame
	app.queue_free()
	await process_frame
	print("Scenario menu: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
