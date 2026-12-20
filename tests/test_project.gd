extends "res://tests/test_base.gd"
## Project skeleton: PC + Android settings, input actions, collision layers, autoloads, exports, translations.

const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "dodge",
	"attack_light", "attack_heavy", "block", "interact", "map", "pause"]
const LAYERS := ["terrain", "player", "enemies", "npcs", "projectiles", "pickups", "triggers"]
const LOCALES := ["pl", "en"]


func run() -> void:
	_check_settings()
	_check_exports()
	_check_translations()


func _check_settings() -> void:
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"phone held horizontally")
	check(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse") == true,
		"mouse acts as touch on PC")
	check(ProjectSettings.get_setting("application/config/quit_on_go_back") == false,
		"Android back button goes back a screen instead of quitting")
	check(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc") == true
		and ProjectSettings.get_setting("rendering/textures/vram_compression/import_s3tc_bptc") == true,
		"textures for phones and PC")
	for action: String in ACTIONS:
		check(InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty(), "input action %s" % action)
	for i in LAYERS.size():
		check(ProjectSettings.get_setting("layer_names/3d_physics/layer_%d" % (i + 1)) == LAYERS[i],
			"collision layer %d = %s" % [i + 1, LAYERS[i]])
	var autoloads: Array = []
	for prop in ProjectSettings.get_property_list():
		if str(prop.name).begins_with("autoload/"):
			autoloads.append(str(prop.name).trim_prefix("autoload/"))
	check(not autoloads.is_empty() and autoloads[0] == "Updater", "Updater is the first autoload")
	check(ResourceLoader.exists(ProjectSettings.get_setting("application/run/main_scene")), "main scene exists")
	for path in [game.MAIN_MENU, game.CHARACTERS, game.WORLDS, game.OPTIONS, game.INFO, game.WORLD]:
		check(ResourceLoader.exists(path), "scene %s exists" % path)


func _check_exports() -> void:
	var presets := ConfigFile.new()
	check(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg readable")
	var names: Array = []
	var version := str(ProjectSettings.get_setting("application/config/version"))
	for section in presets.get_sections():
		if section.count(".") != 1:
			continue
		names.append(presets.get_value(section, "name"))
		var include := str(presets.get_value(section, "include_filter", ""))
		for file in ["build_info.json", game.CHANGELOG_PATH.trim_prefix("res://"), game.ROADMAP_PATH.trim_prefix("res://")]:
			check(include.contains(file), "%s export packs %s" % [presets.get_value(section, "name"), file])
		if presets.get_value(section, "platform") == "Android":
			check(presets.get_value(section + ".options", "version/name") == version,
				"Android version name matches project version %s" % version)
			check(presets.get_value(section + ".options", "permissions/internet") == true, "Android may use the internet")
	for preset in ["Android", "Windows", "Linux"]:
		check(preset in names, "export preset %s" % preset)


## Every translation key has every language; every key used in scenes and scripts exists.
func _check_translations() -> void:
	var rows := FileAccess.open("res://translations/strings.csv", FileAccess.READ)
	var header := rows.get_csv_line()
	check(Array(header) == ["keys"] + LOCALES, "translation columns: keys, %s" % ", ".join(LOCALES))
	var keys := {}
	var complete := true
	while not rows.eof_reached():
		var line := rows.get_csv_line()
		if line.size() < 2:
			continue
		keys[line[0]] = true
		for i in range(1, line.size()):
			if line[i].strip_edges().is_empty():
				complete = false
				print("     missing %s for %s" % [header[i], line[0]])
	check(complete, "every key translated to every language")
	var used := {}
	var key_pattern := RegEx.create_from_string("\"([A-Z][A-Z0-9]*_[A-Z0-9_]+)\"")
	for path in _files("res://scenes", "tscn") + _files("res://scripts", "gd") + _files("res://data", "tres"):
		for m in key_pattern.search_all(FileAccess.get_file_as_string(path)):
			used[m.get_string(1)] = path
	var missing: Array = used.keys().filter(func(k: String) -> bool: return not keys.has(k) and not k in _not_keys())
	check(missing.is_empty(), "keys used in the game exist in the translations %s" % str(missing))
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		check(tr("MENU_PLAY") != "MENU_PLAY", "translations loaded for %s" % locale)
	# Jolt: the built-in engine was ~20x slower at enemies sliding over the terrain (10 golems lagged)
	check(ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics", "Jolt is the physics engine")
	# after an update pack is mounted the translations are loaded again (texts newer than the install)
	game.reload_translations()
	TranslationServer.set_locale("pl")
	check(tr("MENU_PLAY") != "MENU_PLAY" and tr("PAUSE_OPTIONS") != "PAUSE_OPTIONS", "translations load again from the pack")
	TranslationServer.set_locale("en")
	check(tr("MENU_PLAY") != "MENU_PLAY", "in every language")


## Constant-like strings that are not translation keys.
func _not_keys() -> Array:
	return ["AUTO_TRANSLATE_MODE_DISABLED"]


func _files(dir: String, ext: String) -> Array:
	var out: Array = []
	for sub in DirAccess.get_directories_at(dir):
		out += _files(dir.path_join(sub), ext)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == ext:
			out.append(dir.path_join(file))
	return out
