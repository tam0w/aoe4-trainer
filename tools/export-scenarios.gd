extends SceneTree
## Produce standalone examples in exactly the format accepted by Import file.
const Library = preload("res://src/library.gd")
const Spec = preload("res://src/scenario_spec.gd")
const Isolate = preload("res://src/isolate.gd")
var pack := ZIPPacker.new()
var files := 0

func _init() -> void:
	var path := "res://dist/scenarios.zip"
	if pack.open(path)!=OK:
		printerr("Could not create ",path)
		quit(1)
		return
	var menu = Library.new()
	var success := export_designs(menu)
	menu.free()
	if pack.close()!=OK or not success:
		quit(1)
		return
	print("Checked and exported %d scenario files."%files)
	quit()

func export_designs(menu) -> bool:
	for section in [4,0,1,2,3]:
		for id in menu.SECTIONS[section]:
			var d: Dictionary = menu.designs[id]
			var name: String = d.title.validate_filename()
			if not write("Scenarios/%s/%s.json"%[menu.CATEGORIES[section],name],d): return false
			for i in d.goals.size():
				var solo := Isolate.extract(d,i)
				var title: String = d.goals[i].title.validate_filename()
				if not write("Objectives/%s/%02d %s.json"%[name,i+1,title],solo): return false
	return true

func write(path: String, design: Dictionary) -> bool:
	var text := JSON.stringify(design)
	var decoded = JSON.parse_string(text)
	var bytes := text.to_utf8_buffer()
	if Spec.validate(decoded)!="" or decoded!=design or bytes.size()>Spec.MAX_SIZE:
		printerr("Scenario failed import check ",path)
		return false
	if pack.start_file(path)!=OK or pack.write_file(bytes)!=OK or pack.close_file()!=OK:
		printerr("Could not write ",path)
		return false
	files+=1
	return true
