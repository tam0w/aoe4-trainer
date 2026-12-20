extends SceneTree
## Run with godot --headless -s tests/test_bindings.gd from the project root.
## Optional public samples live only in .tools/ and are never distributed.
const Bindings := preload("res://src/bindings.gd")
const SAMPLE := """
profile = {
	name = "Synthetic test",
	fullyRemappable = false,
	bindingGroups = {
		hud_selection_orders = {
			{ command = "pick_all_archers", keycombos = {
				{combo = "Control+V",event = "Press",repeatCount = -1},
				{combo = "MouseX2",event = "Press",repeatCount = -1},
			}},
			{ command = "pick_all_cavalry", keycombos = {} },
		},
		hud_dynamic_modern = {
			{ command = "command_card_row01_column01", keycombos = {{combo = "Y"}} },
			{ command = "command_card_row02_column05", keycombos = {{combo = "J"}} },
			{ command = "modal_card_row01_column01", keycombos = {{combo = "J"}} },
		},
		hud_control_groups = {
			{ command = "hkgroup_select1", keycombos = {{combo = "Numpad1",repeatCount = -1}} },
			{ command = "hkgroup_focus1", keycombos = {{combo = "Numpad1",repeatCount = 1}} },
		},
		camera = {
			{ command = "pan", keycombos = {{combo = "UnknownKeyThing"}} },
			{ command = "pan_left", keycombos = {{combo = "Left", event = "Release"}} },
		},
	},
	fullyRemappableBindingGroups = {
		hud_selection_orders = {
			{ command = "pick_all_archers", keycombos = {{combo = ""}} },
		},
		abilities = {
			{ command = "ability_attack_ground", keycombos = {{combo = "K"}} },
			{ command = "select_inline_menu_1", keycombos = {{combo = "W"}} },
		},
		town_center = { { command = "train_villager", keycombos = {{combo = "Z"}} } },
	},
}
"""
var b := Bindings.new()
var errors := 0
var checks := 0

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		errors += 1
		printerr("FAILED: ", label)

func _events() -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = KEY_Q
	e.keycode = KEY_A
	_check(b.combo(e, true) == "Q", "physical layout")
	_check(b.combo(e, false) == "A", "logical layout")
	e.echo = true
	_check(b.combo(e) == "", "suppress OS key auto-repeat")
	e.echo = false
	e.physical_keycode = KEY_KP_1
	e.ctrl_pressed = true
	e.shift_pressed = true
	_check(b.combo(e) == "Ctrl+Shift+Numpad1", "numpad modifiers")
	e.physical_keycode = KEY_CTRL
	_check(b.combo(e) == "Ctrl+Shift", "modifier key without duplication")
	var m := InputEventMouseButton.new()
	m.pressed = true
	for index in b.MOUSE:
		m.button_index = index
		_check(b.combo(m) == b.MOUSE[index], "mouse " + str(index))
	m.button_index = MOUSE_BUTTON_XBUTTON2
	m.alt_pressed = true
	_check(b.combo(m) == "Alt+MouseX2", "modified mouse")
	_check(b.combo(InputEventMouseMotion.new()) == "", "ignore irrelevant events")

func _defaults() -> void:
	b.defaults()
	for id in b.labels:
		var context: String = b._context.get(id, "none")
		_check(b.conflict(id) == "", "no overlapping default for " + id)
		for key in b.entries[id]:
			var chord: String = key.trim_prefix("2× ")
			_check(b._canonical(chord) == chord, "round-trip " + key)
			_check(b.resolve(chord, context, chord != key) == id, "resolve " + key + " for " + id)
	_check(b.resolve("Shift+Q", "archery_range") == "produce_archer", "batch")
	_check(b.resolve("Shift+A", "army") == "squad_order_attack_move", "shift order")
	_check(b.resolve("Shift+C", "army") == "pick_all_stables", "explicit Shift")
	_check(b.resolve("Q", "none") == "", "no inactive context")
	_check(b.resolve("W", "stable") == "produce_knight", "stable context")
	_check(b.resolve("W", "villager") == "select_inline_menu_2", "villager context")
	_check(b.resolve("Q", "age_up") == "landmark_1", "age choice")
	_check(b.resolve("Q", "build_menu_age_2") == "build_blacksmith", "building choice")
	b.entries["squad_order_stop"] = ["F4"]
	_check(b.resolve("F4", "army") == "squad_order_stop", "override in current card")
	_check(b.resolve("F4", "none") == "select_all_town_centers", "global fallback")
	_check(b.conflict("squad_order_stop") != "", "conflict detection")
	b.defaults()

func _profiles() -> void:
	_check(b.import_text(SAMPLE) == "", "load data")
	_check(b.resolve("Ctrl+V", "army") == "pick_all_archers", "converted modifier")
	_check(b.resolve("MouseX2", "army") == "pick_all_archers", "alternate")
	_check(b.entries.pick_all_cavalry.is_empty(), "explicit unbound")
	_check(b.entries.select_all_town_centers.is_empty(), "missing command stays unbound")
	_check(b.resolve("Numpad1","none",false) == "hkgroup_select1", "first tap")
	_check(b.resolve("Numpad1","none",true) == "hkgroup_focus1", "focus")
	_check(b.resolve("1","none",true) == "", "different number row")
	_check(b.resolve("Y","villager") == "select_inline_menu_1", "mapped Grid slot")
	_check(b.resolve("Y","town_center") == "train_villager", "mapped Grid queue")
	_check(b.resolve("J","mangonel")=="ability_attack_ground","mapped Grid ground fire")
	_check(b.resolve("J","villager")=="villager_seek_shelter","same Grid slot remains contextual")
	_check(b.resolve("J","age_up") == "landmark_1", "modal slot")
	_check(b.notes.size() == 3, "summary plus unsupported keys and event metadata flagged")
	b.entries.train_villager.clear()
	_check(b.resolve("Y","villager") == "select_inline_menu_1", "editing Grid actions independently")
	_check(b.import_text(SAMPLE.replace("false","true")) == "", "select remappable")
	_check(b.layout == "Fully Remappable", "layout")
	_check(b.entries.pick_all_archers.is_empty(), "inactive copy suppressed")
	_check(b.resolve("W","villager") == "select_inline_menu_1", "remappable named menu")
	_check(b.resolve("Z","town_center") == "train_villager", "remappable named queue")
	_check(b.resolve("K","mangonel")=="ability_attack_ground","named ground fire")
	_check(b.resolve("K","army")!="ability_attack_ground","ordinary infantry cannot attack ground")
	var before := b.entries.duplicate(true)
	for s in ["", "profile = {}", "profile = {bindingGroups = {}}", SAMPLE.left(-12),
			SAMPLE + " print('hello')", SAMPLE.replace("false", "12"),
			SAMPLE.replace("UnknownKeyThing", "ok\" .. shell .. \"bad"),
			"profile = " + "{".repeat(999) + "}".repeat(999)]:
		_check(b.import_text(s) != "", "reject malformed profile")
		_check(b.entries == before, "reject without mutation")

func _public_samples() -> void:
	for sample in ["Titus","Dorf"]:
		var path: String = "res://.tools/" + sample + ".rkp"
		if not FileAccess.file_exists(path):
			print("Skipping optional sample ", sample)
			continue
		var text := FileAccess.get_file_as_string(path)
		_check(b.import_text(text) == "", sample + " Grid")
		_check(b.notes.size() == 1, "valid Grid inputs")
		_check(b.resolve("Q","town_center") == "train_villager", "live Grid")
		if sample=="Titus":
			_check(b.resolve("Ctrl+Shift+R","none")=="return_villagers_to_work","return hotkey from hud_game")
			_check(b.entries.minimap_cycle_zoom_level.is_empty(),"keep imported unbound minimap")
			_check(b.resolve("G","villager")=="villager_seek_shelter","Grid shelter")
			_check(b.resolve("F","villager")=="general_garrison","Grid targeted garrison")
			_check(b.resolve("R","town_center")=="ability_town_bell","Grid town bell")
		_check(b.resolve("Ctrl+F8","none") == "save_camera_location_8", "camera 8")
		_check(b.resolve("Shift+F8","none") == "apply_camera_location_8", "recall 8")
		if sample == "Titus":
			_check(b.entries.pick_all_archers == ["Ctrl+V","2"], "Titus alternates")
			_check(b.resolve("Alt+1","army") == "hkgroup_set1", "Titus control group")
			_check(b.resolve("MouseX1","none") == "focus_selected", "Titus side button")
			_check(b.resolve("MouseX2","none") == "pick_next_town", "Titus second side button")
			_check(b.conflict("hkgroup_select2") != "", "Titus real conflict")
			_check(b.display("hkgroup_select2") == "Numpad2", "hint prefers reachable alternate")
		else:
			_check(b.resolve("Slash","none") == "focus_event_cue", "Dorf slash")
			_check(b.entries.pan.is_empty(), "Dorf unbound pan")
		_check(b.import_text(text.replace("fullyRemappable = false", "fullyRemappable = true")) == "", "alternate layout")
		_check(b.resolve("Ctrl+1","army") == "hkgroup_set1", "remapped control group")
		_check(b.resolve("W","stable") == "produce_knight", "remapped named action")
		_check(b.entries.pick_all_archers.is_empty(), "inactive Grid suppressed")
		if sample=="Titus":
			_check(b.resolve("G","villager")=="villager_seek_shelter","ability shelter")
			_check(b.resolve("F","villager")=="general_garrison","ability targeted garrison")
			_check(b.resolve("R","town_center")=="ability_town_bell","ability town bell")
			_check(b.resolve("M","none")=="minimap_cycle_zoom_level","remapped map cycle")
		print(sample, " and its alternate layout tested")

func _init() -> void:
	_events()
	_defaults()
	_profiles()
	_public_samples()
	print("%d checks, %d failures" % [checks, errors])
	quit(1 if errors else 0)
