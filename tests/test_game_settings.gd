extends SceneTree
const GameSettings = preload("res://src/game_settings.gd")
const Catalog = preload("res://src/library.gd")
const CONFIG = """configuration = {
 [42] = { setting = "unknown", variantUInt = 0, },
 [120] = { setting = "mousebuttonpanspeedfactor", variantFloat = -1.25000, },
 [12] = { setting = "distanceratewheelfactor", variantFloat = 1.50000, },
 [900] = { setting = "selectionboxopacity", variantFloat = 0.50000, },
 [6] = { setting = "mousecursorspeed", variantFloat = 70.00000, },
}
migrations = { migrate = { time = 123, }, }
version = 3666938
"""
var checks := 0
var failures := 0

func check(ok: bool, msg: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not OS.get_user_data_dir().contains("/simchecks/"):
		quit(2)
		return
	var menu := Catalog.new()
	var defaults = menu.settings
	menu.free()
	check(defaults.edge_width==128,"wider default")
	var expected = {"drag_speed":125,"drag_reverse":true,"zoom_speed":18,"box_opacity":50}
	var proposal := GameSettings.review(CONFIG,defaults)
	check(proposal.get("changes")==expected,"only known keys are imported")
	for text in [CONFIG+"os.execute('anything')",CONFIG.replace("-1.25000","1 + 1"),CONFIG.replace("[120]","[42]"),CONFIG.replace("unknown","mousebuttonpanspeedfactor"),CONFIG.replace("version","fun"),"profile = {}",""]:
		check(GameSettings.review(text,defaults).has("error"),"reject invalid profile")
	var other := CONFIG.replace("-1.25000","2.10000").replace("1.50000","999999.0")
	check(GameSettings.review(other,defaults).get("changes")=={"box_opacity":50},"skip out of range")
	var public := "res://.tools/settings-study/public.lua"
	if FileAccess.file_exists(public):
		var result := GameSettings.review(FileAccess.get_file_as_string(public),expected)
		check(result.get("changes")=={"drag_speed":100,"drag_reverse":false,"zoom_speed":12,"box_opacity":100},"public configuration file")
	var app = load("res://main.tscn").instantiate()
	var f := FileAccess.open(app.DB,FileAccess.WRITE)
	f.store_string(JSON.stringify({"settings":{"edge_width":24,"pan_speed":1250,"ui_scale":95}}))
	f.close()
	root.add_child(app)
	check(app.settings.edge_width==128 and app.settings.key_pan_speed==1250,"old defaults and existing keyboard speed")
	app.review_settings(CONFIG)
	check(app.modal=="settings_import" and app.settings.drag_speed==100,"preview before apply")
	app.do_action("close")
	check(app.settings.drag_speed==100 and app.settings_preview.is_empty(),"cancel")
	app.review_settings(CONFIG)
	app.do_action("apply_settings")
	check(app.settings.drag_speed==125 and app.settings.drag_reverse and app.settings.zoom_speed==18,"apply")
	check(app.settings.edge_width==128 and app.settings.pan_speed==1250 and app.settings.ui_scale==95,"unrelated settings preserved")
	check(GameSettings.review(CONFIG,app.settings).has("error"),"no changes")
	app.settings.edge_width=24
	app.save_local()
	app.free()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	check(app.settings.edge_width==24 and app.settings.drag_speed==125,"explicit width and imported settings survive restart")
	check(app.text_percent==95,"saved text size survives restart")
	app.do_action("reset_settings")
	check(app.text_percent==90 and app.settings.ui_scale==90,"restore defaults returns text to 90%")
	check(app.settings.edge_width==128,"restore defaults restores the wider edge")
	app.free()
	for old_width in [64,24,82,120]:
		app = load("res://main.tscn").instantiate()
		f = FileAccess.open(app.DB,FileAccess.WRITE)
		f.store_string(JSON.stringify({"wide_edge_v1":true,"edge_default_v2":true,"settings":{"edge_width":old_width,"edge":false,"pan_speed":1050,"key_pan_speed":700,"ui_scale":85,"minimap_size":2,"global_queue":false}}))
		f.close()
		root.add_child(app)
		check(app.settings.edge_width==(128 if old_width==64 else old_width),"upgrade saved edge width %d"%old_width)
		check(not app.settings.edge and app.settings.pan_speed==1050 and app.settings.key_pan_speed==700,"preserve custom camera settings")
		check(app.settings.ui_scale==85 and app.settings.minimap_size==2 and not app.settings.global_queue,"preserve customized HUD")
		app.settings.edge_width=64
		app.save_local()
		app.free()
		app = load("res://main.tscn").instantiate()
		root.add_child(app)
		check(app.settings.edge_width==64,"choosing the former width survives a restart")
		app.do_action("reset_settings")
		app.free()
	print("Game settings: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
