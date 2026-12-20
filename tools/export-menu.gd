extends SceneTree
## Build a browser-readable catalog from the same definitions as the full menu.
const Library = preload("res://src/library.gd")

func _init() -> void:
	var sections := []
	var menu = Library.new()
	for i in [4,0,1,2,3]:
		var drills := []
		for id in menu.SECTIONS[i]:
			var drill := {"id":id,"name":menu.scenario_name(id),"objective":menu.objective(id)}
			if id<menu.GUIDED.size(): drill.guided = menu.GUIDED[id]
			drills.append(drill)
		sections.append({"name":menu.CATEGORIES[i],"drills":drills})
	menu.free()
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if not out:
		quit(1)
		return
	out.store_string(JSON.stringify(sections))
	out.close()
	quit()
