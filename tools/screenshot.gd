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
	change_scene_to_file(game.WORLD)
	for i in 1200:
		await process_frame
		if current_scene and current_scene.get("loading") == false:
			break
	for i in 90:  # distant chunks
		await process_frame
	await _save(out + "/09_world.png")
	var player: Node3D = current_scene.get_node("%Player")
	player.camera_rig.yaw += PI * 0.75
	player.camera_rig.pitch = -0.35
	await _save(out + "/10_world_view.png")
	player.camera_rig.yaw += PI * 0.5
	player.camera_rig.pitch = -0.2
	Input.action_press("move_left")
	Input.action_press("sprint")
	for i in 40:
		await physics_frame
	await _save(out + "/11_world_run.png")
	Input.action_release("move_left")
	Input.action_release("sprint")
	current_scene.get_node("%TouchControls").show()
	await _save(out + "/12_world_touch.png")
	current_scene.get_node("%TouchControls").hide()
	player.camera_rig.pitch = -1.2
	player.get_node("%Arm").spring_length = 60.0
	await _save(out + "/13_world_above.png")
	player.get_node("%Arm").spring_length = 4.5
	current_scene.set_paused(true)
	await _save(out + "/14_pause.png")
	current_scene.set_paused(false)
	# walk around (teleporting) so there is something on the map
	var start := player.global_position
	var gen: TerrainGenerator = current_scene.generator
	for k in 24:
		var p := start + Vector3(cos(k * 0.5) * k * 9.0, 0, sin(k * 0.5) * k * 9.0)
		player.global_position = Vector3(p.x, gen.height_at(int(p.x * 2), int(p.z * 2)) * 0.5 + 0.5, p.z)
		current_scene.reveal_around_player()
	player.global_position = start
	for i in 60:
		await process_frame
	await _save(out + "/15_minimap.png")
	current_scene.open_map()
	var map: WorldMap = current_scene.get_node("%WorldMap")
	for i in 300:
		await process_frame
		if map.is_built():
			break
	await _save(out + "/16_map.png")
	map.turn(-0.7)
	map.zoom(0.45)
	await _save(out + "/17_map_close.png")
	map.close()
	quit()


func _shot(scene: String, path: String, frames := 6) -> void:
	change_scene_to_file(scene)
	for i in frames:
		await process_frame
	await _save(path)


func _save(path: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
