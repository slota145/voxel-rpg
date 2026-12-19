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
	# the other biomes: go to the nearest forest and mountain region
	var n := 18
	for biome in ["forest", "mountains"]:
		var spot := _find_biome(gen, biome)
		if spot == Vector2i.MAX:
			print("no ", biome, " found")
			continue
		var giant := Vector2i.MAX
		if biome == "forest":
			# stand on the forest floor a few steps from a giant tree, looking at it
			var center := Vector2i(gen.regions.center_of(gen.regions.region_at(spot.x, spot.y)))
			for tree in TreePlanter.trees_in(gen, Rect2i(center - Vector2i(500, 500), Vector2i(1000, 1000))):
				if tree.giant:
					giant = tree.column
					spot = tree.column + Vector2i(14, 10)
					break
		var top := -1000
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				top = maxi(top, gen.height_at(spot.x + dx, spot.y + dz))
		var place := Vector3((spot.x + 0.5) * 0.5, top * 0.5 + 0.1, (spot.y + 0.5) * 0.5)
		player.global_position = place
		player.velocity = Vector3.ZERO
		player.frozen = true  # wait in the air until the ground is built
		var terrain: TerrainStreamer = current_scene.get_node("%Terrain")
		for i in 900:
			await process_frame
			player.global_position = place
			if terrain.is_ready_at(player.global_position) and terrain.pending_count() == 0:
				break
		player.frozen = false
		player.camera_rig.yaw = 0.6
		player.camera_rig.pitch = -0.3
		player.get_node("%Arm").spring_length = 9.0
		if giant != Vector2i.MAX:
			var to := Vector2(giant - spot)
			player.camera_rig.yaw = atan2(-to.x, -to.y)
			player.camera_rig.pitch = 0.25
		current_scene.current_region = Vector2i(1 << 30, 0)  # announce the region again
		current_scene.reveal_around_player()
		await create_timer(0.8).timeout  # frames are slow without a GPU: wait by the clock
		await _save(out + "/%d_%s_banner.png" % [n, biome])
		player.camera_rig.pitch = -0.9  # steep, over the tree tops
		player.get_node("%Arm").spring_length = 35.0
		for i in 240:  # let the banner fade
			await process_frame
		await _save(out + "/%d_%s.png" % [n + 1, biome])
		player.get_node("%Arm").spring_length = 4.5
		n += 2
	# the capital of the start region, from its edge and from above
	var sites := gen.places.sites(gen, gen.regions.start_region())
	if sites.has_capital():
		var edge := sites.capital + Vector2i(0, gen.regions.config.village_radius - 6)
		await _place(player, gen, edge)
		player.camera_rig.yaw = 0.0
		player.camera_rig.pitch = -0.15
		player.get_node("%Arm").spring_length = 6.0
		await _save(out + "/%d_village.png" % n)
		player.camera_rig.pitch = -0.8
		player.get_node("%Arm").spring_length = 45.0
		await _save(out + "/%d_village_above.png" % (n + 1))
		n += 2
	# a shrine just discovered
	var shrine: RegionPlaces.Shrine = null
	for s in sites.shrines:
		if not s.capital:
			shrine = s
			break
	if shrine:
		await _place(player, gen, shrine.column + Vector2i(0, 12))
		player.camera_rig.yaw = 0.0
		player.camera_rig.pitch = 0.05
		player.get_node("%Arm").spring_length = 5.0
		current_scene.update_shrines()
		await create_timer(0.8).timeout
		await _save(out + "/%d_shrine.png" % n)
		n += 1
	for s in sites.shrines:
		current_scene.progress.discover_shrine(s.id)
	# a big discovered area around the start shows region borders and names on the map
	await _place(player, gen, Vector2i(int(start.x * 2), int(start.z * 2)))
	var explored: ExplorationMap = current_scene.exploration
	explored.reveal(Vector2i(int(start.x * 2), int(start.z * 2)), 1300.0)
	current_scene.open_map()
	for i in 600:
		await process_frame
		if map.is_built():
			break
	map.zoom(3.0)
	await _save(out + "/%d_map_regions.png" % n)
	if shrine:
		map.select(shrine)
		await _save(out + "/%d_map_travel.png" % (n + 1))
		map.show_list()
		await _save(out + "/%d_map_shrines.png" % (n + 2))
	map.close()
	quit()


## Puts the player on a column (on the highest ground nearby) and waits until the land there is built.
func _place(player: Player, gen: TerrainGenerator, column: Vector2i) -> void:
	var top := -1000
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			top = maxi(top, gen.height_at(column.x + dx, column.y + dz))
	var place := Vector3((column.x + 0.5) * 0.5, top * 0.5 + 0.1, (column.y + 0.5) * 0.5)
	player.frozen = true
	player.global_position = place
	var terrain: TerrainStreamer = current_scene.get_node("%Terrain")
	for i in 900:
		await process_frame
		player.global_position = place
		if terrain.is_ready_at(place) and terrain.pending_count() == 0:
			break
	player.frozen = false


## The highest land column (below snow) near the centre of the nearest region of a biome.
func _find_biome(gen: TerrainGenerator, biome: String) -> Vector2i:
	var best_id := Vector2i.MAX
	for z in range(-4, 5):
		for x in range(-4, 5):
			var id := Vector2i(x, z)
			var c := gen.regions.center_of(id)
			if gen.regions.biome_of(id).id == biome and gen.continent_at(int(c.x), int(c.y)) > 0.3:
				if best_id == Vector2i.MAX or c.length() < gen.regions.center_of(best_id).length():
					best_id = id
	if best_id == Vector2i.MAX:
		return best_id
	var center := Vector2i(gen.regions.center_of(best_id))
	var best := center
	var best_h := -1000
	for z in range(-600, 601, 40):
		for x in range(-600, 601, 40):
			var p := center + Vector2i(x, z)
			var h := gen.height_at(p.x, p.y)
			if h > best_h and h < gen.config.sea_level + gen.config.snow_height - 8:
				best_h = h
				best = p
	return best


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
