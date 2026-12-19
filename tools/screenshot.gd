extends SceneTree
## Screenshots of every menu screen with sample data (for checking the look without a phone).
## Needs a window: tools/screenshot.sh (Linux, also in the cloud) or
## godot --path . --resolution 1280x720 -s res://tools/screenshot.gd -- <output folder> [language]

const SAVES := "user://screenshot_saves"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://screenshots"
	DirAccess.make_dir_recursive_absolute(out)
	var game: Node = root.get_node("Game")
	game.saves = SaveStore.new(SAVES)
	game.settings_path = "user://screenshot_settings.cfg"
	game.set_language(args[1] if args.size() > 1 else "pl")
	for c in game.saves.list_characters():
		game.saves.delete_character(c.id)
	for w in game.saves.list_worlds():
		game.saves.delete_world(w.id)
	var aria: Dictionary = game.saves.create_character("Aria")
	game.saves.create_character("Borys Kowal")
	var vale: Dictionary = game.saves.create_world("Smocza Dolina", "smok")
	game.saves.create_world("Wyspy Mgły", "")
	game.character_id = aria.id
	game.world_id = vale.id

	await _shot(game.MAIN_MENU, out + "/01_main_menu.png")
	await _shot(game.CHARACTERS, out + "/02_characters.png")
	current_scene.open_create()
	current_scene.get_node("%NameEdit").text = "Celina"
	await _save(out + "/03_character_create.png")
	await _shot(game.WORLDS, out + "/04_worlds.png")
	current_scene.get_node("%Delete").pressed.emit()
	await _save(out + "/05_world_delete.png")
	game.info_doc = "changelog"
	await _shot(game.INFO, out + "/06_changelog.png")
	game.info_doc = "roadmap"
	await _shot(game.INFO, out + "/07_roadmap.png")
	await _shot(game.OPTIONS, out + "/08_options.png")
	await _shot(game.WORLD, out + "/09_world.png", 30)
	quit()


func _shot(scene: String, path: String, frames := 6) -> void:
	change_scene_to_file(scene)
	for i in frames:
		await process_frame
	await _save(path)


func _save(path: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
