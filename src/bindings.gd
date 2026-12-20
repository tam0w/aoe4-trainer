extends RefCounted
## AoE IV profiles are Lua-like data. Accept literal tables only. Never execute
## profile content, mutate the source file, or merge inactive bindings.

const MAX_BYTES := 4 * 1024 * 1024

class ProfileReader:
	var tokens: PackedStringArray
	var cursor := 0
	var failed := false
	var config := false

	func parse(source: String, settings_file := false) -> Dictionary:
		config = settings_file
		if source.length() > MAX_BYTES:
			return {}
		# Final alternative makes unexpected punctuation a syntax error.
		var pattern := RegEx.create_from_string(
			r'"(?:[^"\\]|\\.)*"|--[^\n]*|[A-Za-z_]\w*|-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|\S')
		source = source.trim_prefix("\ufeff")
		var offset := 0
		while offset < source.length():
			var result := pattern.search(source, offset)
			if result == null:
				break
			offset = result.get_end()
			var word: String = result.get_string()
			if not word.begins_with("--"):
				tokens.push_back(word)
				if tokens.size() > 250000:
					return {}
		if not take("configuration" if config else "profile") or not take("="):
			return {}
		var profile := table(0)
		take(",")
		if config:
			if take("migrations"):
				if not take("="): return {}
				table(0)
				take(",")
			if take("version"):
				if not take("=") or cursor>=tokens.size() or not tokens[cursor].is_valid_int(): return {}
				cursor+=1
				take(",")
		if failed or cursor != tokens.size():
			return {}
		return profile

	func take(expected: String) -> bool:
		if cursor >= tokens.size() or tokens[cursor] != expected:
			return false
		cursor += 1
		return true

	func table(depth: int) -> Dictionary:
		var values := {}
		if not take("{") or depth > 10:
			failed = true
			return values
		while not take("}"):
			if cursor >= tokens.size() or failed:
				failed = true
				return {}
			var key: Variant = values.size()
			if config and take("["):
				if cursor>=tokens.size() or not tokens[cursor].is_valid_int():
					failed = true
					return {}
				key = tokens[cursor].to_int()
				cursor+=1
				if values.has(key) or not take("]") or not take("="):
					failed = true
					return {}
			elif cursor + 1 < tokens.size() and tokens[cursor + 1] == "=":
				key = tokens[cursor]
				if not String(key).is_valid_identifier() or values.has(key):
					failed = true
					return {}
				cursor += 2
			if cursor >= tokens.size():
				failed = true
				return {}
			var t := tokens[cursor]
			if t == "{":
				values[key] = table(depth + 1)
			else:
				cursor += 1
				if t.length() >= 2 and t.begins_with('"') and t.ends_with('"'):
					values[key] = t.substr(1, t.length() - 2).c_unescape()
				elif t == "true" or t == "false":
					values[key] = t == "true"
				elif t.is_valid_int():
					values[key] = t.to_int()
				elif config and t.is_valid_float() and is_finite(t.to_float()):
					values[key] = t.to_float()
				else:
					failed = true
					return {}
			if not take(",") and (cursor == tokens.size() or tokens[cursor] != "}"):
				failed = true
				return {}
		return values


# Contextual cards. Keys on the left describe the Grid slot, never an
# imported key. A Fully Remappable profile uses the named action directly.
const ROWS := [["Q","W","E","R","T"],["A","S","D","F","G"],["Z","X","C","V","Delete"]]
const CARDS := {
	"army": {
		"A": ["squad_order_attack_move", "Attack move"],
		"S": ["squad_order_stop", "Stop"],
		"D": ["squad_order_patrol", "Patrol"],
		"F": ["general_garrison", "Garrison"],
		"Z": ["toggle_formation_line", "Line formation"],
		"X": ["toggle_formation_wedge", "Wedge formation"],
		"C": ["toggle_formation_spread", "Spread formation"],
		"V": ["general_toggle_stand_ground", "Hold position"],
	},
	"mangonel": {
		"A": ["squad_order_attack_move", "Attack move"],
		"S": ["squad_order_stop", "Stop"],
		"D": ["squad_order_patrol", "Patrol"],
		"F": ["general_garrison", "Garrison"],
		"G": ["ability_attack_ground", "Attack ground"],
		"Z": ["toggle_formation_line", "Line formation"],
		"X": ["toggle_formation_wedge", "Wedge formation"],
		"C": ["toggle_formation_spread", "Spread formation"],
		"V": ["general_toggle_stand_ground", "Hold position"],
	},
	"monk": {
		"Q": ["ability_heal", "Heal"],
		"R": ["ability_toggle_auto_heal", "Auto-heal"],
		"A": ["squad_order_attack_move", "Attack move"],
		"S": ["squad_order_stop", "Stop"],
		"D": ["squad_order_patrol", "Patrol"],
		"F": ["general_garrison", "Garrison"],
		"V": ["general_toggle_stand_ground", "Hold position"],
	},
	"transport_ship": {
		"S": ["squad_order_stop", "Stop"],
		"D": ["squad_order_patrol", "Patrol"],
		"F": ["ability_unload", "Unload"],
	},
	"villager": {
		"Q": ["select_inline_menu_1", "Dark Age buildings"],
		"W": ["select_inline_menu_2", "Feudal buildings"],
		"E": ["select_inline_menu_3", "Castle Age buildings"],
		"R": ["select_inline_menu_4", "Imperial buildings"],
		"T": ["ability_age_up", "Age up"],
		"F": ["general_garrison", "Garrison"],
		"G": ["villager_seek_shelter", "Seek shelter"],
		"Z": ["villager_repair", "Repair"],
		"X": ["villager_drop_off", "Drop off"],
	},
	"town_center": {
		"Q": ["train_villager", "Villager"],
		"W": ["train_scout", "Scout"],
		"R": ["ability_town_bell", "Town Bell"],
		"A": ["tech_textiles", "Textiles"],
		"D": ["ability_return_to_work","Back to work"],
		"F": ["ability_unload","Unload"],
	},
	"keep": {"D": ["ability_return_to_work","Back to work"], "F": ["ability_unload","Unload"]},
	"outpost": {"D": ["ability_return_to_work","Back to work"], "F": ["ability_unload","Unload"]},
	"archery_range": {
		"Q": ["produce_archer", "Archer"],
		"W": ["produce_crossbowman", "Crossbowman"],
		"E": ["produce_handcannoneer", "Handcannoneer"],
		"A": ["tech_upgrade_archer", "Upgrade archers"],
	},
	"barracks": {
		"Q": ["train_spearman", "Spearman"],
		"W": ["train_manatarms", "Man-at-arms"],
		"A": ["tech_upgrade_spearman", "Upgrade spearmen"],
	},
	"stable": {
		"Q": ["produce_horseman", "Horseman"],
		"W": ["produce_knight", "Knight"],
		"A": ["tech_upgrade_horseman", "Upgrade horsemen"],
		"S": ["tech_upgrade_knight", "Upgrade knights"],
	},
	"university": {
		"Q": ["tech_upgrade_elite_army_tactics", "Elite Army Tactics"],
		"E": ["tech_upgrade_biology", "Biology"],
		"R": ["tech_upgrade_siege_works", "Siege Works"],
		"S": ["tech_upgrade_court_architects", "Court Architects"],
	},
	"blacksmith": {
		"Q": ["tech_upgrade_melee_damage", "Melee attack"],
		"W": ["tech_upgrade_ranged_damage", "Ranged attack"],
		"A": ["tech_upgrade_melee_armor", "Melee armor"],
		"S": ["tech_upgrade_ranged_armor", "Ranged armor"],
	},
	"build_menu_age_1": {
		"Q": ["build_house", "House"],
		"W": ["build_mill", "Mill"],
		"E": ["build_lumber_camp", "Lumber camp"],
		"R": ["build_mining_camp", "Mining camp"],
		"A": ["build_farm", "Farm"],
		"S": ["build_barracks", "Barracks"],
		"D": ["build_dock", "Dock"],
		"Z": ["build_outpost", "Outpost"],
	},
	"build_menu_age_2": {
		"Q": ["build_blacksmith", "Blacksmith"],
		"W": ["build_market", "Market"],
		"E": ["build_town_center", "Town Center"],
		"A": ["build_archery_range", "Archery range"],
		"S": ["build_stable", "Stable"],
	},
	"build_menu_age_3": {
		"Q": ["build_monastery", "Monastery"],
		"A": ["build_siege_workshop", "Siege workshop"],
		"Z": ["build_keep", "Keep"],
	},
	"build_menu_age_4": {"Q": ["build_university", "University"]},
	"monastery": {"Q": ["produce_monk", "Monk"]},
	"market": {"Q":["produce_trader","Trader"]},
	"dock": {
		"Q": ["produce_fishing_boat","Fishing boat"],
		"W": ["produce_trade_ship","Trade ship"],
		"E": ["produce_transport_ship","Transport ship"],
		"A": ["produce_galley","Galley"],
		"S": ["produce_hulk","Hulk"],
		"D": ["produce_demolition_ship","Demolition ship"],
		"F": ["ability_unload","Unload"],
		"Z": ["produce_carrack","Carrack"]
	},
	"siege_workshop": {
		"Q": ["produce_springald", "Springald"],
		"W": ["produce_mangonel", "Mangonel"],
		"E": ["produce_trebuchet", "Trebuchet"],
		"R": ["produce_ram", "Battering ram"],
		"A": ["produce_bombard", "Bombard"],
		"S": ["produce_ribauldequin", "Ribauldequin"],
		"D": ["produce_culverin", "Culverin"]
	},
	"age_up": {
		"Q": ["landmark_1", "Landmark I"],
		"W": ["landmark_2", "Landmark II"],
	},
}

# These are editable practice defaults. They do not replace unbound
# commands when the player imports a profile.
const GLOBAL := {
	"select_focus_capital": ["Go to main Town Center", "Ctrl+H"],
	"pick_next_town": ["Next Town Center", "H"],
	"select_all_town_centers": ["All Town Centers", "F4"],
	"focus_event_cue": ["Jump to last event", "Space"],
	"focus_selected": ["Center on selection", "F5"],
	"follow_selected": ["Follow selection", "Home"],
	"pick_next_monk": ["Next monk", "M"],
	"pick_all_monks": ["All monks", "Ctrl+M"],
	"pick_next_scout": ["Next scout", "Slash"],
	"pick_next_idle_scout": ["Next idle scout", "Alt+Slash"],
	"pick_next_idle_worker": ["Next idle villager", "Period"],
	"pick_all_idle_villagers": ["All idle villagers", "Ctrl+Period"],
	"pick_all_villagers": ["All villagers", "Ctrl+Shift+V"],
	"pick_all_workers_on_screen": ["Visible villagers", "Alt+V"],
	"pick_all_military": ["All military", "Ctrl+Shift+C"],
	"pick_all_military_on_screen": ["Visible military", "Ctrl+Z"],
	"pick_all_idle_military": ["All idle military", "Ctrl+Comma"],
	"pick_next_idle_military": ["Next idle military unit", "Comma"],
	"pick_all_traders": ["All traders",""],
	"pick_all_trade_ships": ["All trade ships",""],
	"pick_all_naval_military": ["All military ships","Ctrl+Shift+D"],
	"pick_all_idle_naval_military": ["All idle military ships",""],
	"pick_next_idle_naval_military": ["Next idle military ship",""],
	"pick_all_market": ["All markets",""],
	"pick_next_market": ["Next market",""],
	"pick_all_dock": ["All docks",""],
	"pick_next_dock": ["Next dock",""],
	"pick_all_siege": ["All siege units", "Ctrl+B"],
	"pick_all_siege_on_screen": ["Visible siege units", ""],
	"pick_all_archers": ["All ranged infantry", "Ctrl+V"],
	"pick_all_archers_on_screen": ["Visible ranged infantry", "Alt+R"],
	"pick_all_infantry": ["All melee infantry", "Ctrl+X"],
	"pick_all_infantry_on_screen": ["Visible melee infantry", "Alt+I"],
	"pick_all_cavalry": ["All cavalry", "Ctrl+C"],
	"pick_all_cavalry_on_screen": ["Visible cavalry", "Alt+C"],
	"pick_all_ranged": ["All ranged units", ""],
	"pick_all_ranged_on_screen": ["Visible ranged units", ""],
	"pick_all_melee_cavalry": ["All melee cavalry", ""],
	"pick_all_melee_cavalry_on_screen": ["Visible melee cavalry", ""],
	"select_all": ["All units", "Ctrl+Shift+A"],
	"select_all_special": ["Visible units", "Ctrl+A"],
	"pick_all_of_current_types": ["All selected types", "Ctrl+T"],
	"subselect_next": ["Next subgroup", "Tab"],
	"subselect_previous": ["Previous subgroup", "Ctrl+Tab"],
	"pick_all_military_buildings": ["Military buildings", "F1"],
	"pick_all_siege_workshop": ["All siege workshops", ""],
	"pick_next_siege_workshop": ["Next siege workshop", ""],
	"pick_all_monastery": ["All monasteries", ""],
	"pick_next_monastery": ["Next monastery", ""],
	"pick_all_keep": ["All keeps", ""],
	"pick_next_keep": ["Next keep", ""],
	"pick_all_university": ["All universities", ""],
	"pick_next_university": ["Next university", ""],
	"pick_all_barracks": ["All barracks", "Shift+X"],
	"pick_all_archery_range": ["All archery ranges", "Shift+V"],
	"pick_all_stables": ["All stables", "Shift+C"],
	"pick_all_blacksmith": ["All blacksmiths", "F3"],
	"pick_next_barracks": ["Next barracks", "Alt+B"],
	"pick_next_archery_range": ["Next archery range", "Alt+A"],
	"pick_next_stables": ["Next stable", "Alt+S"],
	"pick_next_blacksmith": ["Next blacksmith", "Alt+F"],
	"minimap_cycle_zoom_level": ["Cycle minimap size", "Alt+M"],
	"return_villagers_to_work": ["Return villagers to work", "Shift+G"],
	"cancel_last_production_item": ["Cancel last item in queue", "B"],
	"cancel_all_production_items": ["Cancel queue", "N"],
	"escape": ["Cancel / deselect", "Escape"],
	"pan": ["Drag camera", "MouseMiddle"],
	"pan_up": ["Pan up", "Up"],
	"pan_down": ["Pan down", "Down"],
	"pan_left": ["Pan left", "Left"],
	"pan_right": ["Pan right", "Right"],
	"orbit": ["Rotate camera", "Alt"],
	"rotate_ccw_45": ["Rotate left", "LBracket"],
	"rotate_cw_45": ["Rotate right", "RBracket"],
	"zoom_in": ["Zoom in", "MouseWheelUp"],
	"zoom_out": ["Zoom out", "MouseWheelDown"],
	"default": ["Reset camera", "Backspace"],
	"hkgroup_remove_all": ["Remove from all groups", "Ctrl+Alt+Space"],
}

const GROUPS := {
	"hkgroup_set": ["Set group ", "Ctrl+"],
	"hkgroup_select": ["Select group ", ""],
	"hkgroup_focus": ["Center on group ", "2× "],
	"hkgroup_add": ["Add to group ", "Shift+"],
	"hkgroup_add_exclusively": ["Move to group ", "Ctrl+Shift+"],
	"hkgroup_remove": ["Remove from group ", "Ctrl+Alt+"],
}

var profile_name: String
var layout: String
var entries: Dictionary
var labels: Dictionary
var notes: Array
var _context: Dictionary
var _card_actions: Dictionary

func _init() -> void:
	defaults()

func defaults() -> void:
	profile_name = "Default hotkeys"
	layout = "Grid"
	notes = []
	entries = {}
	labels = {}
	_card_actions = {}
	_context = {}
	for id in GLOBAL:
		_add(id, GLOBAL[id][0], [GLOBAL[id][1]] if GLOBAL[id][1] else [])
	for i in range(1, 9):
		_add("save_camera_location_%d" % i, "Save camera %d" % i, ["Ctrl+F%d" % i])
		_add("apply_camera_location_%d" % i, "Recall camera %d" % i, ["Shift+F%d" % i])
	for context in CARDS:
		_card_actions[context] = []
		for key in CARDS[context]:
			var slot: Array = CARDS[context][key]
			# Units can share an order. Retain a single editable binding for
			# that order while exposing it in every applicable command card.
			if not _context.has(slot[0]):
				_add(slot[0], slot[1], [key])
				_context[slot[0]] = context
			_card_actions[context].append(slot[0])
	for i in range(1, 11):
		var digit := str(i % 10)
		for id in GROUPS:
			var prefix: String = GROUPS[id][1]
			_add(id + digit, GROUPS[id][0] + digit, [prefix + digit, prefix + "Numpad" + digit])

func _add(id: String, title: String, keys: Array) -> void:
	labels[id] = title
	entries[id] = keys

func commands(context: String) -> Array:
	return _card_actions.get(context, [])

func label(command: String) -> String:
	return labels.get(command, command)

# Keep profile tokens unchanged for resolution, including on non-US keyboards.
const KEY_CAPS := {
	"MouseLeft":"Left click", "MouseRight":"Right click", "MouseMiddle":"Middle click",
	"MouseWheelUp":"Wheel up", "MouseWheelDown":"Wheel down", "MouseWheelLeft":"Wheel left",
	"MouseWheelRight":"Wheel right", "MouseX1":"Mouse 4", "MouseX2":"Mouse 5",
	"Grave":"Backtick", "LBracket":"[", "RBracket":"]", "Slash":"/", "Backslash":"\\",
	"Equal":"=", "Minus":"−", "NumpadEnter":"Num Enter", "NumpadAdd":"Num +",
	"NumpadSubtract":"Num −", "NumpadDivide":"Num /", "NumpadMultiply":"Num ×",
	"NumpadDecimal":"Num .", "Escape":"Esc"
}

func key_name(chord: String) -> String:
	var parts := chord.trim_prefix("2× ").split("+")
	for i in parts.size():
		var token := parts[i]
		if token=="Meta":
			if OS.has_feature("macos") or OS.has_feature("web_macos"): parts[i] = "Command"
			elif OS.has_feature("windows") or OS.has_feature("web_windows"): parts[i] = "Windows"
			else: parts[i] = "Super"
		else:
			parts[i] = KEY_CAPS.get(token,token)
	return ("2× " if chord.begins_with("2× ") else "") + "+".join(parts)

func display(command: String) -> String:
	var keys: Array = entries.get(command, [])
	# Prefer a reachable alternate when a global shortcut is shadowed.
	for key in keys:
		var chord: String = key.trim_prefix("2× ")
		if resolve(chord, _context.get(command, "none"), chord != key) == command:
			return key_name(key)
	return key_name(keys[0]) if not keys.is_empty() else "—"

func conflict(command: String) -> String:
	var keys: Array = entries.get(command, [])
	for key in keys:
		for id in labels:
			if id == command or key not in entries.get(id, []):
				continue
			if _context.has(id) and _context.has(command) and not _card_actions.values().any(func(card): return id in card and command in card):
				continue
			return "%s is also used for %s" % [key_name(key), label(id)]
	return ""


const MOUSE := {
	MOUSE_BUTTON_LEFT: "MouseLeft", MOUSE_BUTTON_RIGHT: "MouseRight",
	MOUSE_BUTTON_MIDDLE: "MouseMiddle", MOUSE_BUTTON_XBUTTON1: "MouseX1",
	MOUSE_BUTTON_XBUTTON2: "MouseX2", MOUSE_BUTTON_WHEEL_UP: "MouseWheelUp",
	MOUSE_BUTTON_WHEEL_DOWN: "MouseWheelDown", MOUSE_BUTTON_WHEEL_LEFT: "MouseWheelLeft",
	MOUSE_BUTTON_WHEEL_RIGHT: "MouseWheelRight",
}
const KEYS := {
	KEY_CTRL: "Ctrl", KEY_SHIFT: "Shift", KEY_ALT: "Alt", KEY_META: "Meta",
	KEY_BRACKETLEFT: "LBracket", KEY_BRACKETRIGHT: "RBracket", KEY_QUOTELEFT: "Grave",
	KEY_KP_ENTER: "NumpadEnter", KEY_KP_ADD: "NumpadAdd", KEY_KP_SUBTRACT: "NumpadSubtract",
	KEY_KP_DIVIDE: "NumpadDivide", KEY_KP_MULTIPLY: "NumpadMultiply",
	KEY_KP_PERIOD: "NumpadDecimal", KEY_EQUAL: "Equal", KEY_APOSTROPHE: "Apostrophe",
	KEY_COMMA: "Comma", KEY_PERIOD: "Period", KEY_SEMICOLON: "Semicolon",
	KEY_SLASH: "Slash", KEY_BACKSLASH: "Backslash", KEY_MINUS: "Minus",
}
const MODS := ["Ctrl", "Shift", "Alt", "Meta"]
const KEY_ALIASES := {
	"Control": "Ctrl", "Option": "Alt", "Command": "Meta",
	"Mouse4": "MouseX1", "Mouse5": "MouseX2", "Mouse3": "MouseMiddle",
	"Mouse1": "MouseLeft", "Mouse2": "MouseRight", "NumpadPeriod": "NumpadDecimal",
	"Return": "Enter", "Esc": "Escape", "BracketLeft": "LBracket", "BracketRight": "RBracket",
	"QuoteLeft": "Grave", "Backquote": "Grave", "Equals": "Equal",
}

func _compose(base: String, modifiers: Array) -> String:
	var parts := PackedStringArray()
	for mod in MODS:
		if mod in modifiers:
			parts.append(mod)
	if base != "" and base not in MODS:
		parts.append(base)
	return "+".join(parts)

func _canonical(raw: String) -> String:
	var parts := []
	var base := ""
	for piece in raw.split("+"):
		var key: String = KEY_ALIASES.get(piece, piece)
		if key == "" or key in parts:
			return ""
		if key in MODS:
			parts.append(key)
		elif base != "":
			return ""
		elif key in MOUSE.values() or key in KEYS.values():
			base = key
		elif key.length() == 7 and key.begins_with("Numpad") and key.right(1).is_valid_int():
			base = key
		else:
			var code := OS.find_keycode_from_string(key)
			if code == KEY_NONE or code == KEY_UNKNOWN:
				return ""
			base = _key_name(code)
	return _compose(base, parts)

func _key_name(code: Key) -> String:
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return "Numpad%d" % (code - KEY_KP_0)
	if code == KEY_NONE or code == KEY_UNKNOWN:
		return ""
	return KEYS.get(code, OS.get_keycode_string(code))

func combo(event: InputEvent, physical: bool = true) -> String:
	var base := ""
	if event is InputEventKey:
		if event.echo:
			return ""
		var code: Key = event.physical_keycode if physical else event.keycode
		if code == KEY_NONE:
			code = event.keycode if physical else event.physical_keycode
		base = _key_name(code)
	elif event is InputEventMouseButton:
		base = MOUSE.get(event.button_index, "")
	if base == "":
		return ""
	var mods := []
	if event.ctrl_pressed or base == "Ctrl":
		mods.append("Ctrl")
	if event.alt_pressed or base == "Alt":
		mods.append("Alt")
	if event.shift_pressed or base == "Shift":
		mods.append("Shift")
	if event.meta_pressed or base == "Meta":
		mods.append("Meta")
	return _compose(base, mods)

func resolve(chord: String, context: String, twice: bool = false) -> String:
	if chord.is_empty():
		return ""
	if twice:
		var repeated := _match("2× " + chord, context)
		if repeated != "":
			return repeated
	var exact := _match(chord, context)
	if exact != "":
		return exact
	# Explicit Shift bindings (including building selection) take precedence
	# over the implicit Shift queue / batch modifier.
	if "Shift+" in chord:
		var action := _match(chord.replace("Shift+", ""), context)
		if action.begins_with("train_") or action.begins_with("produce_") or action.begins_with("squad_order_") or action in ["ability_unload","ability_heal","villager_repair","general_garrison","ability_attack_ground"]:
			return action
	return ""

func _match(chord: String, context: String) -> String:
	for id in commands(context):
		if chord in entries.get(id, []):
			return id
	for id in labels:
		if not _context.has(id) and chord in entries.get(id, []):
			return id
	return ""

func _slot(key: String, modal: bool) -> String:
	for i in ROWS.size():
		var j: int = ROWS[i].find(key)
		if j >= 0:
			return ("modal" if modal else "command") + "_card_row%02d_column%02d" % [i + 1, j + 1]
	return ""

# Named layouts use the ship role instead of the specific hull.
const PROFILE_COMMAND := {
	"produce_trader":"produce_trade_cart","produce_galley":"produce_archer_ship",
	"produce_hulk":"produce_attack_ship","produce_carrack":"produce_war_ship",
	"produce_demolition_ship":"produce_demo_ship"
}

func _source_id(id: String, full: bool) -> String:
	if full and id in PROFILE_COMMAND: return PROFILE_COMMAND[id]
	if not _context.has(id) or full:
		return id
	var context: String = _context[id]
	for key in CARDS[context]:
		if CARDS[context][key][0] == id:
			return _slot(key, context == "age_up")
	return ""

func _source_group(id: String, full: bool) -> String:
	if _context.has(id):
		if not full:
			return "hud_dynamic_modern"
		var context: String = _context[id]
		return "abilities" if context in ["army","villager","age_up","transport_ship","monk","mangonel"] or id in ["ability_town_bell","ability_return_to_work"] else context
	if id.begins_with("hkgroup_"):
		return "hud_control_groups"
	if id.contains("camera_location_") or id in ["pan","pan_left","pan_right","pan_up","pan_down","default","zoom_in","zoom_out","orbit","rotate_cw_45","rotate_ccw_45"]:
		return "camera"
	if id in ["minimap_cycle_zoom_level","return_villagers_to_work","focus_event_cue","cancel_last_production_item","cancel_all_production_items"]:
		return "hud_game"
	if id in ["select_focus_capital","select_all_town_centers","pick_next_town","pick_all_military_buildings"]:
		return "hud_unit_control"
	for building in ["barracks","stables","blacksmith","archery_range","monastery","siege_workshop","keep","university","market","dock"]:
		if id=="pick_all_"+building or id=="pick_next_"+building:
			return "hud_unit_control"
	return "hud_selection_orders"

func import_text(text: String) -> String:
	if text.length() > MAX_BYTES:
		return "That profile exceeds 4 MiB."
	var parsed := ProfileReader.new().parse(text)
	if parsed.is_empty() or typeof(parsed.get("fullyRemappable", false)) != TYPE_BOOL:
		return "Invalid .rkp file. Choose a complete Age of Empires IV profile."
	var full: bool = parsed.get("fullyRemappable", false)
	var groups: Variant = parsed.get("fullyRemappableBindingGroups" if full else "bindingGroups")
	if not groups is Dictionary:
		return "The active layout is missing from this profile."
	var actions := {}
	var issues := []
	var count := 0
	var total := 0
	var fields := {}
	for id in labels:
		var name := _source_group(id, full)
		if not fields.has(name):
			fields[name] = {}
		fields[name][_source_id(id, full)] = true
	for group in groups:
		if not groups[group] is Dictionary:
			return "Malformed profile group."
		for record in groups[group].values():
			total += 1
			if not record is Dictionary or not record.get("command") is String or not record.get("keycombos") is Dictionary:
				return "Malformed command in the active layout."
			var id: String = record.command
			if not fields.has(group) or not fields[group].has(id):
				continue
			if actions.has(id):
				return "Duplicate active command: " + id
			actions[id] = []
			count += 1
			for slot in record.keycombos.values():
				if not slot is Dictionary or not slot.get("combo") is String:
					return "Malformed binding for " + id
				if slot.combo == "":
					continue
				var key := _canonical(slot.combo)
				if key == "" or slot.get("event", "Press") != "Press" or slot.get("repeatCount", -1) not in [-1, 0, 1]:
					issues.append("Unsupported input for %s (%s)" % [id, slot.combo])
					continue
				if slot.get("repeatCount", -1) == 1:
					key = "2× " + key
				if key not in actions[id]:
					actions[id].append(key)
	if count == 0:
		return "No supported commands found in the active layout."
	var imported := {}
	var bound := 0
	for id in labels:
		# Copy Grid slots independently so editing one action doesn't
		# silently mutate every other command in the same position.
		imported[id] = actions.get(_source_id(id, full), []).duplicate()
		if not imported[id].is_empty():
			bound += 1
	issues.push_front("%d of %d practice actions have keys. Read %d of %d active records, including shared Grid slots where applicable. Other records are outside the trainer. Unbound keys stay empty." % [bound, labels.size(), count, total])
	if full and imported.landmark_1.is_empty() and imported.landmark_2.is_empty():
		issues.append("Landmark choices are absent. Assign them here or use the command card.")
	if parsed.get("classicKeys", false):
		issues.append("Classic layout behavior may differ. Verify each command.")
	entries = imported
	notes = issues
	profile_name = str(parsed.get("name", "Imported")).strip_edges().left(64)
	if profile_name == "":
		profile_name = "Imported"
	layout = "Fully Remappable" if full else "Grid"
	return ""
