extends "res://tests/test_base.gd"
## Menus end to end, the way a player uses them: taps (touch events) and button presses.
## Main menu -> characters (create, delete) -> worlds (create with seed) -> world -> back; language switch.

const SAVES := "user://test_saves"


func run() -> void:
	remove_tree(SAVES)
	game.character_id = ""
	game.world_id = ""
	game.set_language("pl")
	root.size = Vector2i(1280, 720)

	var menu: Node = await _open(game.MAIN_MENU)
	check(menu.atr(menu.get_node("%Play").text) == "Graj", "menu in Polish")
	check(menu.get_node("%Version").text.contains(game.version()), "version in the corner")
	check(not menu.get_node("%UpdateBar").visible, "no update bar outside an exported game")

	await _tap(menu.get_node("%Play"))
	var chars: Node = current_scene
	check(chars != null and chars.name == "CharacterSelect", "tap on Play opens the characters")
	check(chars.get_node("%Empty").visible and chars.get_node("%Next").disabled, "no characters yet, Next disabled")

	await _tap(chars.get_node("%New"))
	check(chars.get_node("%CreatePanel").visible, "tap on New opens the create panel")
	chars.get_node("%NameEdit").text = "   "
	await _tap(chars.get_node("%CreateOk"))
	check(chars.get_node("%CreatePanel").visible and chars.get_node("%CreateError").text != "", "empty name shows an error")
	chars.get_node("%NameEdit").text = "Aria"
	await _tap(chars.get_node("%CreateOk"))
	check(not chars.get_node("%CreatePanel").visible, "panel closes after creating")
	check(chars.get_node("%List").get_child_count() == 1 and chars.get_node("%Details").text.begins_with("Aria"),
		"new character listed and selected")
	chars.open_create()
	chars.get_node("%NameEdit").text = "Borys"
	chars.submit_create()
	check(chars.get_node("%List").get_child_count() == 2, "second character listed")
	check(not chars.get_node("%SeedRow").visible, "characters have no seed field")

	var borys: String = chars.selected_id()
	await _tap(chars.get_node("%Delete"))
	check(chars.get_node("%ConfirmPanel").visible and chars.get_node("%ConfirmText").text.contains("Borys"),
		"delete asks first")
	await _tap(chars.get_node("%ConfirmNo"))
	check(game.saves.load_character(borys).size() > 0, "cancel keeps the character")
	chars.select(borys)
	chars.get_node("%Delete").pressed.emit()
	await _tap(chars.get_node("%ConfirmYes"))
	check(game.saves.load_character(borys).is_empty() and chars.get_node("%List").get_child_count() == 1,
		"confirmed delete removes the character")

	chars.open_create()
	chars.go_back()
	check(not chars.get_node("%CreatePanel").visible and current_scene == chars, "back closes the panel first")

	await _tap(chars.get_node("%Next"))
	var worlds: Node = current_scene
	check(worlds.name == "WorldSelect" and game.character().get("name") == "Aria", "Next opens the worlds with Aria")
	check(worlds.get_node("%Next").disabled, "no worlds yet")
	worlds.open_create()
	check(worlds.get_node("%SeedRow").visible, "worlds have a seed field")
	worlds.get_node("%NameEdit").text = "Smocza Dolina"
	worlds.get_node("%SeedEdit").text = "42"
	await _tap(worlds.get_node("%CreateOk"))
	var world: Dictionary = game.saves.load_world(worlds.selected_id())
	check(SaveStore.world_seed(world) == 42 and worlds.get_node("%Details").text.contains("42"), "world with seed 42")

	await _tap(worlds.get_node("%Next"))
	await wait_frames(3)
	var world_scene: Node = current_scene
	check(world_scene.name == "World", "Enter opens the world")
	check(int(game.character().last_played) > 0 and int(game.world().last_played) > 0, "last played saved")
	for i in 1500:
		await process_frame
		if not world_scene.loading:
			break
	check(not world_scene.loading, "the world loads")
	world_scene.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_frames(2)
	check(world_scene.paused and world_scene.get_node("%Pause").visible, "Android back pauses the game")
	await _tap(world_scene.get_node("%Quit"))
	check(current_scene.name == "MainMenu" and not paused, "Quit returns to the menu")

	await _tap(current_scene.get_node("%Play"))
	check(current_scene.name == "CharacterSelect" and current_scene.selected_id() == game.character_id,
		"the chosen character stays selected")
	current_scene.go_back()
	await wait_frames(3)
	check(current_scene.name == "MainMenu", "back returns to the menu")

	await _tap(current_scene.get_node("%Changelog"))
	check(current_scene.name == "InfoScreen" and current_scene.get_node("%Text").text.contains(game.version()),
		"What's new shows the changelog")
	current_scene.go_back()
	await wait_frames(3)
	await _tap(current_scene.get_node("%Roadmap"))
	check(current_scene.get_node("%Text").text.contains("M0"), "Roadmap shows the roadmap")
	current_scene.go_back()
	await wait_frames(3)

	await _tap(current_scene.get_node("%Options"))
	var options: Node = current_scene
	check(options.name == "Options", "Options open")
	var language: OptionButton = options.get_node("%Language")
	for i in language.item_count:
		if language.get_item_metadata(i) == "en":
			language.select(i)
			language.item_selected.emit(i)
	check(game.language() == "en", "language switched to English")
	options.go_back()
	await wait_frames(3)
	check(current_scene.atr(current_scene.get_node("%Play").text) == "Play", "menu in English after the switch")
	var saved := ConfigFile.new()
	saved.load(game.settings_path)
	check(saved.get_value("game", "language") == "en", "language saved in settings")

	game.set_language("pl")
	DirAccess.remove_absolute(game.settings_path)
	remove_tree(SAVES)


func _open(path: String) -> Node:
	change_scene_to_file(path)
	await wait_frames(3)
	return current_scene


## A real finger tap in the middle of the control (touch, turned into a click by Godot), then a scene change wait.
func _tap(control: Control) -> void:
	await process_frame
	var at := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		await process_frame
	await wait_frames(3)
