extends SceneTree
## Supply the actual browser editor schema to check-editor.cjs, and validate
## every document created using the editor against the runtime parser.
const Main = preload("res://src/main.gd")
const Spec = preload("res://src/scenario_spec.gd")

func _init() -> void:
	var menu := Main.new()
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		var payload := Main.editor_config(Spec.create("New scenario","",[],[]),false)
		print("EDITOR_FIXTURE ",JSON.stringify([payload,menu.designs.values()]))
	else:
		var docs = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
		if not docs is Array or docs.size()!=menu.designs.size():
			printerr("Missing rebuilt scenarios")
			quit(1)
			return
		for d in docs:
			var error := Spec.validate(d)
			if error or JSON.stringify(d).to_utf8_buffer().size()>Spec.MAX_SIZE:
				printerr(d.title," · ",error)
				quit(1)
				return
		print("Validated ",docs.size()," scenarios.")
	menu.free()
	quit()
