extends SceneTree
## Screenshots of every menu screen with sample data (for checking the look without a phone).
## Needs a window: tools/screenshot.sh (Linux, also in the cloud) or
## godot --path . --resolution 1280x720 -s res://tools/screenshot.gd -- <output folder> [language] [fight]
## With "fight" only the fighting shots are taken, with "loot" only the loot shots, with "gather" only gathering,
## hares and goblins, with "dev" only the developer menu, with "enchanter" only the enchanter in the village,
## with "enchants" only the enchant effects (quicker).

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
	game.set_dev_mode(false)
	if args.size() > 2 and args[2] in ["fight", "loot", "gather", "dev", "enchanter", "enchants", "armor", "dungeon", "farm", "necropolis", "sea"]:
		game.set_dev_mode(args[2] == "dev")
		change_scene_to_file(game.WORLD)
		await _wait_loaded()
		if args[2] == "fight":
			await _fight_shots(out, 28)
		elif args[2] == "gather":
			await _gather_shots(out, 42)
		elif args[2] == "dev":
			await _dev_shots(out, 48)
		elif args[2] == "enchanter":
			await _enchanter_shot(out, 23)
		elif args[2] == "enchants":
			await _enchant_shots(out, 54)
		elif args[2] == "armor":
			await _armor_shots(out, 72)
		elif args[2] == "dungeon":
			await _dungeon_shots(out, 90)
		elif args[2] == "farm":
			await _farm_shots(out, 110)
		elif args[2] == "necropolis":
			await _necropolis_shots(out, 130)
		elif args[2] == "sea":
			await _sea_shots(out, 140)
		else:
			await _loot_shots(out, 34)
		quit()
		return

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
	current_scene.open_options()
	await _save(out + "/14_pause_options.png")
	current_scene.get("_options").call("go_back")
	current_scene.set_paused(false)
	# nothing should kill the hero while the tour teleports through enemy camps
	player.combat.invulnerable = true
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
		var spot := gen.find_biome(biome)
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
		await _enchanter_shot(out, n + 1)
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
	await _place(player, gen, Vector2i(int(start.x * 2), int(start.z * 2)))
	player.combat.invulnerable = false
	await _fight_shots(out, n + 3)
	current_scene.respawn()
	await _wait_loaded()
	await _loot_shots(out, n + 9)
	await _gather_shots(out, n + 17)
	await _dev_shots(out, n + 23)
	await _enchant_shots(out, n + 29)
	await _armor_shots(out, n + 47)
	quit()


## Fights near the start: attack warnings of every enemy kind, a swing, the touch buttons, falling, a new level.
## The enchanter on the start capital's square, with the Talk button.
func _enchanter_shot(out: String, n: int) -> void:
	var world: Node = current_scene
	var gen: TerrainGenerator = world.generator
	var player: Player = world.get_node("%Player")
	var sites := gen.places.sites(gen, gen.regions.start_region())
	if sites.enchanter == Vector2i.MAX:
		return
	for s in sites.shrines:
		world.progress.discover_shrine(s.id)
	var away := Vector2(sites.capital - sites.enchanter).normalized()
	var stand := Vector2(sites.enchanter) + away * 4.5
	await _place(player, gen, Vector2i(stand.round()))
	world.update_shrines()
	player.visual.rotation.y = atan2(away.x, away.y)
	player.camera_rig.yaw = atan2(away.x, away.y) - 0.6
	player.camera_rig.pitch = -0.25
	player.get_node("%Arm").spring_length = 3.6
	await create_timer(1.0).timeout
	await _save(out + "/%d_village_enchanter.png" % n)


func _fight_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var spawner: EnemySpawner = world.spawner
	spawner.active = false
	spawner.clear_all()
	var gloop: EnemyType = load("res://data/enemies/gloop.tres")
	var tusker: EnemyType = load("res://data/enemies/tusker.tres")
	var golem: EnemyType = load("res://data/enemies/golem.tres")
	var arm: SpringArm3D = player.get_node("%Arm")
	arm.spring_length = 7.0
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = -0.42
	player.visual.rotation.y = 0.0
	var here := player.global_position
	# a gloop about to leap and a tusker about to charge
	var g := spawner.spawn_enemy(gloop, 2, here + Vector3(3.5, 0, -5.0))
	var t := spawner.spawn_enemy(tusker, 3, here + Vector3(-4.0, 0, -7.5))
	g.vitals.health *= 0.6
	await _freeze_in_windup([g, t], 0.6)
	await _save(out + "/%d_fight_warnings.png" % n)
	g.queue_free()
	t.queue_free()
	# a boulderkin's slam, the player blocking
	var b := spawner.spawn_enemy(golem, 4, here + Vector3(0.5, 0, -2.8))
	player.input.block = true
	await _freeze_in_windup([b], 0.75)
	player.camera_rig.yaw = 0.5
	await _save(out + "/%d_fight_golem.png" % (n + 1))
	player.input.block = false
	b.queue_free()
	# sword moves, seen from the side, stopped half-way
	var target := spawner.spawn_enemy(gloop, 1, here + Vector3(0, 0, -2.4))
	target.process_mode = Node.PROCESS_MODE_DISABLED
	target.vitals.max_health = 10000.0
	target.vitals.heal_full()
	player.camera_rig.yaw = PI * 0.5
	player.camera_rig.pitch = -0.2
	arm.spring_length = 4.5
	var poses := [["attack", 1, 4], ["attack", 3, 8], ["heavy", 1, 40], ["dodge", 1, 11]]
	var shots: Array[Image] = []
	for pose: Array in poses:
		player.process_mode = Node.PROCESS_MODE_INHERIT
		for k in 60:
			await physics_frame
		player.visual.rotation.y = 0.0
		for i in int(pose[1]):
			player.input.set(pose[0], true)
			for k in (int(pose[2]) if i == int(pose[1]) - 1 else 20):
				await physics_frame
		player.process_mode = Node.PROCESS_MODE_DISABLED
		await _save(out + "/%d_fight_%s%d.png" % [n + 2, pose[0], pose[1]])
	player.process_mode = Node.PROCESS_MODE_INHERIT
	arm.spring_length = 7.0
	player.camera_rig.yaw = -0.6
	player.camera_rig.pitch = -0.42
	# touch buttons
	world.get_node("%TouchControls").show()
	await _save(out + "/%d_fight_touch.png" % (n + 3))
	world.get_node("%TouchControls").hide()
	target.queue_free()
	# a new level
	world.level.xp = world.level.xp_to_next() - 1
	var last := spawner.spawn_enemy(gloop, 1, here + Vector3(0, 0, -2.2))
	last.take_hit(1000.0, true, player.global_position)
	await create_timer(0.8).timeout
	await _save(out + "/%d_level_up.png" % (n + 4))
	# falling
	player.combat.receive_hit(10000.0, here + Vector3(0, 0, -2))
	await create_timer(world.DEATH_PANEL_DELAY + 0.6).timeout
	await _save(out + "/%d_death.png" % (n + 5))


## Gathering: the three spots, gathering poses with the prompt, hares, a goblin camp, spots in the land.
func _gather_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var gen: TerrainGenerator = world.generator
	var spawner: EnemySpawner = world.spawner
	spawner.active = false
	spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	var arm: SpringArm3D = player.get_node("%Arm")
	var here := player.global_position
	var bs := gen.config.block_size
	var types := ["copper_rock", "birch_sapling", "sunbell"]
	var made: Array[GatherNode] = []
	for i in types.size():
		var spot := GatherSpots.Spot.new()
		spot.type = load("res://data/gathering/%s.tres" % types[i])
		spot.column = Vector2i(floori(here.x / bs) - 5 + i * 5, floori(here.z / bs) - 8)
		spot.ground = gen.height_at(spot.column.x, spot.column.y)
		spot.id = "shot%d" % i
		spot.hash = 12345 + i * 77
		var node := GatherNode.create(spot, world.loot_config, bs)
		node.rotation.y = 0.3
		world.gathering.add_node(node)
		made.append(node)
	var hare: EnemyType = load("res://data/enemies/hare.tres")
	var h1: Enemy = world.animals.spawn_enemy(hare, 1, here + Vector3(-3.5, 0, -2.5))
	var h2: Enemy = world.animals.spawn_enemy(hare, 1, here + Vector3(4.0, 0, -6.0))
	for h: Enemy in [h1, h2]:
		h.process_mode = Node.PROCESS_MODE_DISABLED
	h1.rotation.y = 0.8
	h2.rotation.y = -1.2
	arm.spring_length = 6.0
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = -0.3
	player.visual.rotation.y = 0.0
	await create_timer(0.5).timeout
	await _save(out + "/%d_gather_spots.png" % n)
	# gathering poses: stand by each spot and hold the button
	var k := 1
	for node in made:
		var to := node.global_position + Vector3(0.0, 0, 1.4)
		player.global_position = Vector3(to.x, node.global_position.y + 0.05, to.z)
		player.velocity = Vector3.ZERO
		player.camera_rig.yaw = -1.25
		player.camera_rig.pitch = -0.22
		arm.spring_length = 4.0
		var time := node.spot.type.gather_time
		node.spot.type.gather_time = 1000.0  # keeps gathering while the picture is taken
		world.get_node("%GatherPrompt").holding = true
		await create_timer(0.6).timeout
		world.set("_gather_t", 450.0)
		await _save(out + "/%d_gather_%s.png" % [n + k, node.spot.type.kind])
		world.get_node("%GatherPrompt").holding = false
		node.spot.type.gather_time = time
		k += 1
		await create_timer(0.2).timeout
	for h: Enemy in [h1, h2]:
		h.queue_free()
	# a goblin camp, a thrower about to throw
	player.global_position = here
	player.visual.rotation.y = 0.0
	player.camera_rig.yaw = 0.5
	player.camera_rig.pitch = -0.4
	arm.spring_length = 7.5
	var goblin: EnemyType = load("res://data/enemies/goblin.tres")
	var thrower: EnemyType = load("res://data/enemies/goblin_thrower.tres")
	var g1 := spawner.spawn_enemy(goblin, 2, here + Vector3(1.5, 0, -3.5))
	var g2 := spawner.spawn_enemy(goblin, 2, here + Vector3(-2.5, 0, -4.0))
	var t1 := spawner.spawn_enemy(thrower, 2, here + Vector3(0.5, 0, -10.0))
	await _freeze_in_windup([g1, t1], 0.7)
	g2.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_goblins.png" % (n + 4))
	for e: Enemy in [g1, g2, t1]:
		e.queue_free()
	# spots in the land, from above
	world.gathering.update()
	player.camera_rig.pitch = -0.9
	arm.spring_length = 16.0
	await create_timer(0.6).timeout
	await _save(out + "/%d_gather_land.png" % (n + 5))


## Developer mode: the pause menu with the Developer button and every tab of the developer menu.
func _dev_shots(out: String, n: int) -> void:
	var game: Node = root.get_node("Game")
	game.set_dev_mode(true)
	var world: Node = current_scene
	world.get_node("%Developer").show()
	world.set_paused(true)
	await create_timer(0.3).timeout
	await _save(out + "/%d_dev_pause.png" % n)
	world.open_dev_menu()
	var menu: Node = world.get_node("%DevMenu")
	menu.set_item_choice("greatsword", "epic", "", 14)
	menu.create_item()
	await _save(out + "/%d_dev_items.png" % (n + 1))
	menu.show_tab(1)
	await _save(out + "/%d_dev_character.png" % (n + 2))
	menu.show_tab(2)
	menu.set_enemy_choice("goblin", 5, 3)
	await _save(out + "/%d_dev_enemies.png" % (n + 3))
	menu.show_tab(3)
	menu.select_material("ore_1")
	menu.add_material(10)
	await _save(out + "/%d_dev_materials.png" % (n + 4))
	menu.show_tab(4)
	await _save(out + "/%d_dev_world.png" % (n + 5))
	menu.close()
	world.set_paused(false)
	game.set_dev_mode(false)


func _wait_loaded() -> void:
	for i in 1500:
		await process_frame
		if current_scene and current_scene.get("loading") == false:
			break


## Loot: bags on the ground, worn armour and weapons, the three legends' effects, the bag screen.
func _loot_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var spawner: EnemySpawner = world.spawner
	var loot: LootConfig = world.loot_config
	var combat: CombatConfig = world.combat_config
	var inv: Inventory = world.inventory
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var roller := LootRoller.new(loot, combat)
	spawner.active = false
	spawner.clear_all()
	var arm: SpringArm3D = player.get_node("%Arm")
	arm.spring_length = 6.0
	player.camera_rig.yaw = 0.4
	player.camera_rig.pitch = -0.35
	player.visual.rotation.y = 0.0
	var here := player.global_position
	var wear := func(base: String, level: int, rarity: String, to_offhand := false) -> Item:
		var item := Item.new(loot.base(base), loot.rarity(rarity), level)
		inv.add(item)
		inv.equip(inv.bag.find(item), 999, to_offhand)
		return item
	wear.call("plate", 12, "rare")
	wear.call("helmet", 12, "uncommon")
	wear.call("gauntlets", 12, "common")
	wear.call("greaves", 12, "common")
	wear.call("shield_iron", 12, "rare", true)
	# bags of every rarity on the ground
	var bags: Array[LootBag] = []
	for i in loot.rarities.size():
		var item := roller.make(5, rng, loot.rarities[i])
		var at := here + Vector3(-3.0 + i * 1.6, 0, -4.5 - (i % 2) * 1.2)
		at.y = world.generator.height_at(floori(at.x * 2), floori(at.z * 2)) * 0.5
		bags.append(world.drop_bag([item] as Array[Item], at))
	await create_timer(0.5).timeout
	await _save(out + "/%d_loot_bags.png" % n)
	for bag in bags:
		bag.queue_free()
	# legends
	player.camera_rig.yaw = 0.9
	player.camera_rig.pitch = -0.45
	arm.spring_length = 8.0
	var gloop: EnemyType = load("res://data/enemies/gloop.tres")
	var targets: Array[Enemy] = []
	for at: Vector3 in [Vector3(0, 0, -2.0), Vector3(2.5, 0, -3.0), Vector3(-2.5, 0, -3.0), Vector3(0.5, 0, -6.0)]:
		var e := spawner.spawn_enemy(gloop, 1, here + at)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.vitals.max_health = 100000.0
		e.vitals.heal_full()
		targets.append(e)
	player.combat.forced_enchant_chance = 1.0
	var k := 1
	for id in ["earthshaker", "stormwhisper", "phantom_whirl"]:
		var legend := loot.legend(id)
		var item := Item.new(legend.base, loot.rarity("legendary"), 12)
		item.legend = legend
		inv.add(item)
		inv.equip(inv.bag.find(item), 999)
		player.visual.rotation.y = 0.0
		for i in 30:
			await physics_frame
		var effects: Array[EnchantEffect] = []
		var on_add := func(node: Node) -> void:
			if node is EnchantEffect:
				effects.append(node)
		node_added.connect(on_add)
		player.input.attack = true
		for i in 240:
			await process_frame
			if not effects.is_empty():
				break
		player.input.attack = false
		node_added.disconnect(on_add)
		for e in effects:
			e.freeze_at({"earthshaker": 0.55, "stormwhisper": 0.6}.get(id, 0.3))
		player.process_mode = Node.PROCESS_MODE_DISABLED
		await _save(out + "/%d_legend_%s.png" % [n + k, id])
		player.process_mode = Node.PROCESS_MODE_INHERIT
		for e in effects:
			e.queue_free()
		k += 1
		await create_timer(1.0).timeout
	player.combat.forced_enchant_chance = -1.0
	for e in targets:
		e.queue_free()
	# a dual-wielder in leather and a hood, seen from the front
	wear.call("jerkin", 20, "epic")
	wear.call("hood", 20, "common")
	wear.call("gloves", 20, "common")
	wear.call("boots", 20, "common")
	wear.call("axe", 20, "epic")
	wear.call("sword", 20, "rare", true)
	wear.call("amulet", 20, "rare")
	player.visual.rotation.y = PI
	player.camera_rig.yaw = 0.3
	player.camera_rig.pitch = -0.2
	arm.spring_length = 3.5
	await create_timer(0.4).timeout
	await _save(out + "/%d_loot_dual.png" % (n + 4))
	# the bag screen, full of things
	for i in 16:
		inv.add(roller.make(6 + i, rng, loot.rarities[[0, 0, 1, 2, 0, 3, 1, 4][i % 8]]))
	inv.materials = {"ore_1": 14, "ore_2": 5, "leather_1": 8, "wood_1": 3, "gem_1": 2, "cloth_2": 4, "essence_rare": 2,
		"essence_uncommon": 6}
	var screen: InventoryScreen = world.get_node("%InventoryScreen")
	world.open_inventory()
	var legendary := -1
	for i in inv.bag.size():
		if inv.bag[i] != null and inv.bag[i].legend != null:
			legendary = i
	# a few enchants found, two of them in the legendary item's slots, the third slot being filled
	for id: String in ["stormwhisper", "earthshaker", "phantom_whirl", "storm_ring", "sky_wrath", "ember"]:
		inv.enchants[id] = {"level": {"stormwhisper": 3, "earthshaker": 1}.get(id, 2), "copies": 1}
	if legendary >= 0:
		inv.place_enchant(inv.bag[legendary], 0, "stormwhisper")
		inv.place_enchant(inv.bag[legendary], 1, "stormwhisper")
	var weapon := inv.worn(ItemBase.Slot.WEAPON)
	if weapon and weapon.slot_count() > 0:
		inv.place_enchant(weapon, 0, "ember")
	screen.select_bag(legendary)
	if legendary >= 0:
		screen.pick_slot(0)  # (away from the enchanter: what is in it, and where to change it)
	await _save(out + "/%d_bag.png" % (n + 5))
	var rare := -1
	for i in inv.bag.size():
		if inv.bag[i] != null and inv.bag[i].rarity.id == "epic" and not inv.bag[i].base.is_weapon():
			rare = i
	if rare >= 0:
		screen.select_bag(rare)
		await _save(out + "/%d_bag_compare.png" % (n + 6))
	screen.show_page(true)
	await _save(out + "/%d_bag_materials.png" % (n + 7))
	screen.show_enchants_page()
	screen.inspect_enchant("stormwhisper")
	await _save(out + "/%d_bag_enchants.png" % (n + 7))
	screen.show_legends_page()
	await _save(out + "/%d_bag_legends.png" % (n + 7))
	# at the enchanter: prices of putting enchants in, and raising levels
	screen.close()
	await process_frame
	world.open_enchanter()
	if legendary >= 0:
		screen.select_bag(legendary)
		screen.pick_slot(2)
		var first := screen._choices_row.get_child(0) as EnchantTile if screen._choices_row.get_child_count() > 0 else null
		if first and first.enchant:
			screen.choose_enchant(first.enchant.id)
	await _save(out + "/%d_enchanter_bag.png" % (n + 7))
	screen.show_enchants_page()
	screen.inspect_enchant("storm_ring")
	await _save(out + "/%d_enchanter_upgrade.png" % (n + 7))
	# every enchant found (all the pictures at once), a set bonus on the card
	for i in loot.enchants.size():
		inv.enchants[loot.enchants[i].id] = {"level": 1 + i % 5, "copies": i % 3}
	screen.show_page(false)
	screen.show_enchants_page()
	screen.collection_card().pin(screen._fill_bonus_card.bind(screen.collection_card(), loot.enchant_set("light")))
	await _save(out + "/%d_enchants_all.png" % (n + 7))
	screen._enchants_list.get_parent().set("scroll_vertical", 2000)
	await _save(out + "/%d_enchants_all_2.png" % (n + 7))
	screen.close()


## Enchant effects of the storm, fire, blood and ice sets, each caught at its best moment, the states they leave
## on enemies (burning, charge, bleeding, chill, ice) and the four set bonuses.
func _enchant_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var spawner: EnemySpawner = world.spawner
	var loot: LootConfig = world.loot_config
	spawner.active = false
	world.animals.active = false
	spawner.clear_all()
	world.animals.clear_all()
	player.combat.invulnerable = true
	var arm: SpringArm3D = player.get_node("%Arm")
	var still: EnemyType = (load("res://data/enemies/gloop.tres") as EnemyType).duplicate()
	still.speed = 0.0
	still.attack_range = 0.0
	var goblin: EnemyType = (load("res://data/enemies/goblin.tres") as EnemyType).duplicate()
	goblin.speed = 0.0
	goblin.attack_range = 0.0
	# an open, flat meadow without trees near the start (the camera must see the effects)
	var gen: TerrainGenerator = world.generator
	var spot := _open_spot(gen, Vector2i(floori(player.global_position.x * 2.0), floori(player.global_position.z * 2.0)))
	await _place(player, gen, spot)
	await create_timer(4.0).timeout  # the region's name fades
	var here := player.global_position
	# (enchant, enemy spots ahead of the player, seconds until the shot, camera yaw, pitch, distance)
	var shots := [
		["ember", [Vector3(0, 0, -2.6), Vector3(1.6, 0, -4.0)], 0.18, 0.5, -0.3, 5.5],
		["stormwhisper", [Vector3(0, 0, -2.6), Vector3(1.8, 0, -4.6), Vector3(-0.8, 0, -6.6), Vector3(1.6, 0, -8.5)], 0.3, 0.7, -0.3, 6.5],
		["storm_ring", [Vector3(0, 0, -4.5), Vector3(2.2, 0, -5.5), Vector3(-2.3, 0, -4.0), Vector3(0.6, 0, -7.4)], 0.45, 0.6, -0.42, 8.0],
		["sky_wrath", [Vector3(0, 0, -2.6), Vector3(1.2, 0, -5.5)], 0.36, 0.55, -0.12, 7.5],
		["phoenix", [Vector3(0, 0, -2.6), Vector3(0.5, 0, -6.0), Vector3(-0.4, 0, -9.0)], 0.28, 0.95, -0.3, 6.5],
		["fire_tornado", [Vector3(0, 0, -3.5), Vector3(2.0, 0, -5.0), Vector3(-1.8, 0, -5.5)], 1.6, 0.55, -0.25, 7.5],
		["rend", [Vector3(0, 0, -2.4), Vector3(1.6, 0, -4.0)], 0.12, 0.6, -0.25, 5.0],
		["leech", [Vector3(0.4, 0, -3.6), Vector3(-1.6, 0, -4.4)], 0.3, 1.2, -0.22, 6.0],
		["blood_eruption", [Vector3(0, 0, -4.0), Vector3(1.8, 0, -4.8), Vector3(-1.8, 0, -4.4), Vector3(0.4, 0, -6.2)], 0.22, 0.6, -0.3, 7.5],
		["ice_spikes", [Vector3(0, 0, -2.4), Vector3(2.2, 0, -1.0), Vector3(-2.0, 0, -2.0)], 0.3, 0.6, -0.42, 7.0],
		["crystal_wave", [Vector3(0, 0, -2.4), Vector3(0.8, 0, -4.6), Vector3(-0.9, 0, -6.2)], 0.45, 1.1, -0.3, 7.0],
		["blizzard", [Vector3(0, 0, -4.0), Vector3(1.4, 0, -5.0), Vector3(-1.2, 0, -4.8)], 1.2, 0.55, -0.2, 8.0],
	]
	var k := 0
	for shot: Array in shots:
		var e := loot.enchant(shot[0])
		var foes: Array[Enemy] = []
		for i in (shot[1] as Array).size():
			var foe := spawner.spawn_enemy(goblin if i % 2 == 1 else still, 3, here + (shot[1] as Array)[i])
			foe.vitals.max_health = 100000.0
			foe.vitals.heal_full()
			foe.target = player
			foes.append(foe)
		player.visual.rotation.y = 0.0
		player.camera_rig.yaw = shot[3]
		player.camera_rig.pitch = shot[4]
		arm.spring_length = shot[5]
		await create_timer(0.6).timeout
		if e.id == "sky_wrath":
			foes[1].add_shock(8)
		if e.id == "blood_eruption":
			foes[0].add_bleed(300.0)
		player.combat._enchant(e, {"enchant": e, "chance": 1.0, "power": e.power_at(5), "level": 5}, foes[0])
		await create_timer(shot[2]).timeout
		paused = true
		await _save(out + "/%d_enchant_%s.png" % [n + k, e.id])
		paused = false
		k += 1
		# states: after the fire and storm effects, the enemies burn and crackle for a while
		if e.id == "storm_ring":
			for i in [1, 3]:
				foes[i].add_burn(50.0)
				foes[i].add_burn(50.0)
			await create_timer(0.8).timeout
			paused = true
			await _save(out + "/%d_enchant_states.png" % (n + k))
			paused = false
			k += 1
		# states of blood and ice: bleeding, chilled and frozen enemies
		if e.id == "blizzard":
			foes[1].add_bleed(80.0)
			foes[1].add_bleed(80.0)
			foes[0].add_chill(EnemyStatus.FREEZE_AT)
			await create_timer(0.6).timeout
			paused = true
			await _save(out + "/%d_enchant_states_cold.png" % (n + k))
			paused = false
			k += 1
		await create_timer(e.duration + 1.5).timeout
		spawner.clear_all()
		for fx in world.find_children("*", "EnchantFx", true, false):
			fx.queue_free()
		await create_timer(0.3).timeout
	# set bonuses: (set, enemy spots, seconds until the shot, yaw, pitch, distance)
	var prey := still.duplicate() as EnemyType
	prey.xp_factor = 0.0
	var bonuses := [
		["storm", [Vector3(0, 0, -3.0), Vector3(2.2, 0, -4.0), Vector3(-2.0, 0, -3.6)], 0.68, 0.5, -0.02, 10.5],
		["fire", [Vector3(0, 0, -2.6), Vector3(1.6, 0, -4.0)], 0.12, 0.5, -0.3, 5.5],
		["blood", [Vector3(1.8, 0, -1.6), Vector3(-2.0, 0, -2.2)], 0.9, 0.6, -0.3, 6.5],
		["ice", [Vector3(0, 0, -3.5), Vector3(1.6, 0, -4.2), Vector3(-1.6, 0, -4.0), Vector3(0.3, 0, -5.6)], 0.14, 0.55, -0.32, 7.0],
	]
	for shot: Array in bonuses:
		var id: String = shot[0]
		player.combat.stats.sets.clear()
		player.combat.stats._add_set(loot.enchant_set(id), 1.0)
		var foes: Array[Enemy] = []
		for i in (shot[1] as Array).size():
			var foe := spawner.spawn_enemy(goblin if i % 2 == 1 else still, 3, here + (shot[1] as Array)[i])
			foe.vitals.max_health = 100000.0
			foe.vitals.heal_full()
			foe.target = player
			foes.append(foe)
		player.visual.rotation.y = 0.0
		player.camera_rig.yaw = shot[3]
		player.camera_rig.pitch = shot[4]
		arm.spring_length = shot[5]
		await create_timer(0.6).timeout
		match id:
			"storm":
				var ring := loot.enchant("storm_ring")
				for i in 6:
					player.combat.apply_status(foes[i % foes.size()], ring)
			"fire":
				var e := loot.enchant("ember")
				player.combat._enchant(e, {"enchant": e, "chance": 1.0, "power": e.power_at(5), "level": 5}, foes[0])
			"blood":
				for i in 9:
					var a := TAU * i / 9.0
					var victim := spawner.spawn_enemy(prey, 1, here + Vector3(cos(a) * 3.0, 0, sin(a) * 3.0 - 1.0))
					victim.target = player
					victim.take_hit(1.0e6, false, here)
			"ice":
				for i in range(1, foes.size()):
					foes[i].add_chill(2)
				foes[0].add_chill(EnemyStatus.FREEZE_AT)
				await create_timer(0.4).timeout
				foes[0].vitals.health = 3.0
				foes[0].take_hit(3.0, false, here)
		await create_timer(shot[2]).timeout
		paused = true
		await _save(out + "/%d_set_%s.png" % [n + k, id])
		paused = false
		k += 1
		await create_timer(1.0).timeout
		spawner.clear_all()
		for fx in world.find_children("*", "EnchantFx", true, false):
			fx.queue_free()
		player.combat.stats.sets.clear()
		await create_timer(0.3).timeout


## Armour enchant effects of the nature and steel sets (each in its pose: struck, blocking, rolling) and the
## states they leave: vines, roots and cracked armour.
func _armor_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var spawner: EnemySpawner = world.spawner
	var loot: LootConfig = world.loot_config
	spawner.active = false
	world.animals.active = false
	spawner.clear_all()
	world.animals.clear_all()
	player.combat.invulnerable = true
	var arm: SpringArm3D = player.get_node("%Arm")
	var still: EnemyType = (load("res://data/enemies/gloop.tres") as EnemyType).duplicate()
	still.speed = 0.0
	still.attack_range = 0.0
	var goblin: EnemyType = (load("res://data/enemies/goblin.tres") as EnemyType).duplicate()
	goblin.speed = 0.0
	goblin.attack_range = 0.0
	var gen: TerrainGenerator = world.generator
	var spot := _open_spot(gen, Vector2i(floori(player.global_position.x * 2.0), floori(player.global_position.z * 2.0)))
	await _place(player, gen, spot)
	await create_timer(4.0).timeout
	var here := player.global_position
	# (enchant, pose, enemy spots, seconds until the shot, camera yaw, pitch, distance)
	var shots := [
		["thorns", "struck", [Vector3(0, 0, -2.0), Vector3(1.8, 0, -0.6)], 0.14, 0.7, -0.25, 5.0],
		["second_wind", "", [Vector3(0, 0, -3.2), Vector3(2.6, 0, -1.6), Vector3(-2.8, 0, -2.0)], 0.45, 0.6, -0.35, 7.0],
		["bloom", "block", [Vector3(0, 0, -2.2), Vector3(1.9, 0, -1.4), Vector3(-1.8, 0, -1.6)], 0.24, 0.6, -0.38, 6.5],
		["riposte", "block", [Vector3(0, 0, -2.6)], 0.21, 1.0, -0.2, 6.0],
		["steel_whirl", "roll", [Vector3(1.8, 0, -1.0), Vector3(-1.6, 0, -2.0)], 0.22, 0.6, -0.35, 6.0],
		["deflect", "block", [Vector3(0, 0, -3.0), Vector3(1.4, 0, -4.4), Vector3(-1.2, 0, -4.8)], 0.14, 1.5, -0.35, 7.5],
		["quake", "roll", [Vector3(1.6, 0, -4.6), Vector3(-1.8, 0, -3.8)], 0.62, 0.6, -0.4, 7.5],
		["stone_skin", "struck", [Vector3(0, 0, -2.2)], 0.3, 0.9, -0.2, 4.5],
		["stone_circle", "", [Vector3(0, 0, -1.8), Vector3(1.4, 0, 1.2)], 0.7, 0.6, -0.5, 9.0],
		["light_barrier", "struck", [Vector3(0, 0, -2.4)], 0.4, 0.8, -0.2, 5.0],
		["blinding_flash", "block", [Vector3(0, 0, -3.0), Vector3(1.6, 0, -4.4), Vector3(-1.6, 0, -4.2)], 0.1, 1.2, -0.25, 7.0],
		["light_trail", "roll", [Vector3(-1.6, 0, 1.0), Vector3(1.8, 0, 0.6)], 0.4, 0.8, -0.3, 7.5],
	]
	var k := 0
	for shot: Array in shots:
		var e := loot.enchant(shot[0])
		player.global_position = here  # (rolls move the player away)
		var foes: Array[Enemy] = []
		for i in (shot[2] as Array).size():
			var foe := spawner.spawn_enemy(goblin if i % 2 == 0 else still, 3, here + (shot[2] as Array)[i])
			foe.vitals.max_health = 100000.0
			foe.vitals.heal_full()
			foe.target = player
			foes.append(foe)
		player.visual.rotation.y = 0.0
		player.camera_rig.yaw = shot[4]
		player.camera_rig.pitch = shot[5]
		arm.spring_length = shot[6]
		await create_timer(0.6).timeout
		match shot[1]:
			"block":
				player.combat._set_state(PlayerCombat.State.BLOCK)
				player.combat._t = 1.0
				player.input.block = true
			"roll":
				player.combat._start_dodge(Vector3.ZERO)
		var answer := {"attacker": foes[0], "from": foes[0].global_position, "thrown": false, "parry": false}
		player.combat._enchant(e, {"enchant": e, "chance": 1.0, "power": e.power_at(5), "level": 5}, foes[0], answer)
		await create_timer(shot[3]).timeout
		paused = true
		await _save(out + "/%d_armor_%s.png" % [n + k, e.id])
		paused = false
		player.input.block = false
		k += 1
		await create_timer(1.5).timeout
		spawner.clear_all()
		for fx in world.find_children("*", "EnchantFx", true, false):
			fx.queue_free()
		await create_timer(0.3).timeout
	# states: vines (a few stacks), rooted, cracked armour
	player.global_position = here
	var spots := [Vector3(-1.8, 0, -3.0), Vector3(0.4, 0, -3.6), Vector3(2.4, 0, -3.0)]
	var foes: Array[Enemy] = []
	for i in spots.size():
		var foe := spawner.spawn_enemy(goblin if i != 1 else still, 3, here + spots[i])
		foe.vitals.max_health = 100000.0
		foe.vitals.heal_full()
		foe.target = player
		foes.append(foe)
	player.visual.rotation.y = 0.0
	player.camera_rig.yaw = 0.35
	player.camera_rig.pitch = -0.25
	arm.spring_length = 5.5
	await create_timer(0.6).timeout
	foes[0].add_entangle(3)
	foes[1].add_entangle(EnemyStatus.ROOT_AT)
	foes[2].add_crack(7)
	await create_timer(0.5).timeout
	paused = true
	await _save(out + "/%d_armor_states.png" % (n + k))
	paused = false
	k += 1
	spawner.clear_all()
	# earth and light: dazed (pebbles), stunned (stars), dazzled (motes), blinded (a band of light)
	foes.clear()
	spots = [Vector3(-2.4, 0, -3.0), Vector3(-0.8, 0, -3.6), Vector3(0.8, 0, -3.6), Vector3(2.4, 0, -3.0)]
	for i in spots.size():
		var foe := spawner.spawn_enemy(goblin, 3, here + spots[i])
		foe.vitals.max_health = 100000.0
		foe.vitals.heal_full()
		foe.target = player
		foes.append(foe)
	await create_timer(0.6).timeout
	foes[0].add_daze(3)
	foes[1].add_daze(EnemyStatus.STUN_AT)
	foes[2].add_glare(3)
	foes[3].add_glare(EnemyStatus.BLIND_AT)
	await create_timer(0.5).timeout
	paused = true
	await _save(out + "/%d_armor_states_2.png" % (n + k))
	paused = false
	k += 1
	spawner.clear_all()
	# armour set bonuses: (set, enemy spots, camera yaw, pitch, distance)
	var bonuses := player.combat.set_bonuses
	var bonus_shots := [
		["nature", [Vector3(0, 0, -2.6), Vector3(2.4, 0, -3.2)], 0.7, -0.3, 6.0],
		["steel", [Vector3(0, 0, -2.2), Vector3(1.8, 0, -2.8)], 0.9, -0.2, 4.2],
		["earth", [Vector3(0, 0, -2.2), Vector3(1.8, 0, -3.0), Vector3(-1.8, 0, -3.0)], 0.9, -0.22, 4.5],
		["light", [Vector3(0, 0, -2.6), Vector3(1.8, 0, -3.4), Vector3(-1.8, 0, -3.4)], 0.45, -0.22, 5.0],
	]
	for shot: Array in bonus_shots:
		player.global_position = here
		player.visual.rotation.y = 0.0
		player.combat.stats.sets.clear()
		bonuses.reset()
		player.combat.stats._add_set(loot.enchant_set(shot[0]), 1.0)
		foes.clear()
		for i in (shot[1] as Array).size():
			var foe := spawner.spawn_enemy(goblin if i % 2 == 0 else still, 3, here + (shot[1] as Array)[i])
			foe.vitals.max_health = 100000.0
			foe.vitals.heal_full()
			foe.target = player
			foes.append(foe)
		player.camera_rig.yaw = shot[2]
		player.camera_rig.pitch = shot[3]
		arm.spring_length = shot[4]
		await create_timer(0.6).timeout
		match shot[0]:
			"nature":
				player.combat.vitals.health = player.combat.vitals.max_health * 0.6
				foes[0].add_entangle(EnemyStatus.ROOT_AT)
				await create_timer(0.62).timeout
			"steel":
				foes[0].add_crack(5)
				foes[1].add_crack(3)
				await create_timer(0.5).timeout
				bonuses.struck(foes[0])
				await create_timer(0.1).timeout
			"earth":
				for foe in foes:
					foe.add_daze(EnemyStatus.STUN_AT)
				await create_timer(0.5).timeout
				bonuses.absorb(20.0, foes[0])
				await create_timer(0.08).timeout
			"light":
				for foe in foes:
					foe.add_glare(EnemyStatus.BLIND_AT)
				await create_timer(0.6).timeout
				foes[0]._hit_player()
				await create_timer(0.12).timeout
		paused = true
		await _save(out + "/%d_armor_bonus_%s.png" % [n + k, shot[0]])
		paused = false
		k += 1
		player.combat.stats.sets.clear()
		bonuses.reset()
		spawner.clear_all()
		for fx in world.find_children("*", "EnchantFx", true, false):
			fx.queue_free()
		await create_timer(0.3).timeout
	player.combat.vitals.heal_full()


## A column near `around` with no trees within about 22 columns and flat, dry land within 24.
## The nearest dungeon entrance to a column.
## kind: "mine", "farm" or "graveyard".
func _nearest_dungeon(gen: TerrainGenerator, around: Vector2i, kind := "mine") -> RegionPlaces.DungeonSite:
	var best: RegionPlaces.DungeonSite = null
	var home := gen.regions.region_at(around.x, around.y)
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			for site in gen.places.sites(gen, home + Vector2i(dx, dz)).dungeons:
				var its := "farm" if site.is_surface() else ("graveyard" if site.is_graveyard() else "mine")
				if its != kind:
					continue
				if best == null or Vector2(site.yard - around).length() < Vector2(best.yard - around).length():
					best = site
	return best


## Dungeons: the kobold mine's entrance in the world, its rooms, the kobolds, the chief, chests and a mimic.
func _dungeon_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var gen: TerrainGenerator = world.generator
	world.spawner.active = false
	world.spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	var site := _nearest_dungeon(gen, world.player_column())
	var side := Vector2i(-site.dir.y, site.dir.x)
	# the yard from the path, looking at the hill
	var stand := site.yard - site.dir * (RegionPlaces.MINE_YARD + 4) + side * 6
	await _place(player, gen, stand)
	var to := Vector2(site.face() - stand)
	player.camera_rig.yaw = atan2(-to.x, -to.y)
	player.camera_rig.pitch = deg_to_rad(-8.0)
	player.visual.rotation.y = player.camera_rig.yaw
	world.spawner.active = true
	world.spawner.update()
	world.spawner.active = false
	await _save(out + "/%d_mine_yard.png" % n)
	stand = site.door() - site.dir * 7 + side * 3
	await _place(player, gen, stand)
	to = Vector2(site.face() - stand)
	player.camera_rig.yaw = atan2(-to.x, -to.y)
	player.camera_rig.pitch = deg_to_rad(-4.0)
	await _save(out + "/%d_mine_entrance.png" % (n + 1))
	stand = site.yard - site.dir * 12 - side * 12
	await _place(player, gen, stand)
	to = Vector2(site.face() - stand)
	player.camera_rig.yaw = atan2(-to.x, -to.y)
	player.camera_rig.pitch = deg_to_rad(-32.0)
	var arm: SpringArm3D = player.get_node("%Arm")
	arm.spring_length = 16.0
	await _save(out + "/%d_mine_far.png" % (n + 2))
	arm.spring_length = 4.5
	# the entrance marked on the world map
	var map: WorldMap = world.get_node("%WorldMap")
	world.open_map()
	for i in 600:
		await process_frame
		if map.is_built():
			break
	map.zoom(0.45)
	map.turn(0.6)
	await _save(out + "/%d_dungeon_map.png" % (n + 13))
	map.close()
	await process_frame
	if world.has_method("enter_dungeon"):
		await _dungeon_inside(out, n + 3, world, player, site)


func _open_spot(gen: TerrainGenerator, around: Vector2i) -> Vector2i:
	for ring in range(0, 1200, 16):
		for k in maxi(1, ring / 8):
			var a := TAU * k / maxi(1, ring / 8)
			var c := around + Vector2i(Vector2.from_angle(a) * ring)
			var h := gen.height_at(c.x, c.y)
			if h <= gen.config.sea_level + 1:
				continue
			var flat := true
			for dz in range(-24, 25, 6):
				for dx in range(-24, 25, 6):
					var hh := gen.height_at(c.x + dx, c.y + dz)
					flat = flat and absi(hh - h) <= 1 and hh > gen.config.sea_level
			if flat and TreePlanter.trees_in(gen, Rect2i(c - Vector2i(22, 26), Vector2i(44, 50))).is_empty():
				return c
	return around


## Waits until the enemies wind up an attack, then stops them with their warnings this full.
func _freeze_in_windup(enemies: Array[Enemy], fill: float) -> void:
	var waiting := enemies.duplicate()
	for i in 2000:
		await process_frame
		for e: Enemy in waiting.duplicate():
			if e.state == Enemy.State.WINDUP and e._t >= e.type.windup * fill * 0.8:
				e.process_mode = Node.PROCESS_MODE_DISABLED
				e._telegraph.set_progress(fill)
				waiting.erase(e)
		if waiting.is_empty():
			break


## The farm taken by bugs: from the lane's end, a field, a worm coming up, a beetle, the Great Worm, the barn
## bursting, larvae, the ruin with the boss's chest.
func _farm_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var gen: TerrainGenerator = world.generator
	world.spawner.active = false
	world.spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	player.combat.invulnerable = true
	var site := _nearest_dungeon(gen, world.player_column(), "farm")
	var arm: SpringArm3D = player.get_node("%Arm")
	var look := func(from: Vector2i, at: Vector2i, pitch: float, length: float) -> void:
		var to := Vector2(at - from)
		player.camera_rig.yaw = atan2(-to.x, -to.y)
		player.camera_rig.pitch = deg_to_rad(pitch)
		player.visual.rotation.y = player.camera_rig.yaw
		arm.spring_length = length
	var stand := site.at(-RegionPlaces.FARM_RADIUS + 4, -RegionPlaces.FARM_RADIUS + 10)
	await _place(player, gen, stand)
	world.update_shrines()
	await process_frame
	var farm: Farm = world.farm
	for e in farm.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	look.call(stand, site.at(0, 0), -30.0, 30.0)
	await _save(out + "/%d_farm_overview.png" % n)
	stand = site.at(-14, -13)
	await _place(player, gen, stand)
	look.call(stand, site.at(-26, -25), -18.0, 8.0)
	await _save(out + "/%d_farm_field.png" % (n + 1))
	# a worm digging up under the player
	var view := func(target: Vector3, from: Vector3, pitch: float, length: float) -> void:
		var to := target - from
		player.frozen = true
		player.global_position = Vector3(from.x, target.y + 0.1, from.z)
		player.camera_rig.yaw = atan2(-to.x, -to.z)
		player.camera_rig.pitch = deg_to_rad(pitch)
		player.visual.rotation.y = player.camera_rig.yaw
		arm.spring_length = length
	var worms := farm.enemies().filter(func(e: Enemy) -> bool: return e is Burrower and not e is GreatWorm)
	var beetles := farm.enemies().filter(func(e: Enemy) -> bool: return e.type.front_armor > 0.0)
	if not worms.is_empty():
		var worm: Burrower = worms[0]
		var c := Vector2i(floori(worm.global_position.x * 2.0), floori(worm.global_position.z * 2.0))
		await _place(player, gen, c + Vector2i(5, 5))
		worm.process_mode = Node.PROCESS_MODE_INHERIT
		for i in 900:
			await physics_frame
			if worm.dig == Burrower.Dig.AIM and worm._dig_t > 0.5:
				break
		worm.process_mode = Node.PROCESS_MODE_DISABLED
		var away := Vector3(1, 0, 0.6).normalized()
		view.call(worm.global_position, worm.global_position + away * 3.0, -32.0, 5.0)
		await _save(out + "/%d_worm_aim.png" % (n + 2))
		player.frozen = false
		worm.process_mode = Node.PROCESS_MODE_INHERIT
		for i in 900:
			await physics_frame
			if worm.dig == Burrower.Dig.UP and worm._dig_t > 0.4:
				break
		worm.process_mode = Node.PROCESS_MODE_DISABLED
		player.visual.hide()
		var front := -worm.global_basis.z
		view.call(worm.global_position + Vector3(0, 1.0, 0), worm.global_position + front * 2.5 + Vector3(0.6, 0, 0), -6.0, 2.5)
		await _save(out + "/%d_worm_up.png" % (n + 3))
		player.visual.show()
		player.frozen = false
	if not beetles.is_empty():
		var beetle: Enemy = beetles[0]
		var c := Vector2i(floori(beetle.global_position.x * 2.0), floori(beetle.global_position.z * 2.0))
		var front := -beetle.global_basis.z
		await _place(player, gen, c + Vector2i(roundi(front.x * 10.0), roundi(front.z * 10.0)))
		beetle.process_mode = Node.PROCESS_MODE_INHERIT
		await _freeze_in_windup([beetle] as Array[Enemy], 0.7)
		front = -beetle.global_basis.z
		var side := front.cross(Vector3.UP)
		player.visual.hide()
		view.call(beetle.global_position, beetle.global_position + (front * 1.4 + side).normalized() * 1.5, -14.0, 2.6)
		await _save(out + "/%d_beetle.png" % (n + 4))
		player.visual.show()
		player.frozen = false
	# a chest in a field
	if not farm.chests.is_empty():
		var chest: DungeonChest = farm.chests[0]
		var cc := chest.info.cell
		stand = cc + chest.info.facing * 5
		await _place(player, gen, stand)
		look.call(stand, cc, -16.0, 5.0)
		await _save(out + "/%d_farm_chest.png" % (n + 5))
	# every field cleared: the ground shakes, the Great Worm comes up in front of the barn
	for e in farm.enemies():
		e.process_mode = Node.PROCESS_MODE_INHERIT
		e.take_hit(1.0e6, true, e.global_position + Vector3(1, 0, 0))
	stand = site.at(-15, -4)
	await _place(player, gen, stand)
	look.call(stand, site.at(0, 0), -14.0, 8.0)
	for i in 600:
		await process_frame
		if farm.boss and (farm.boss as Burrower).dig == Burrower.Dig.AIM and (farm.boss as Burrower)._dig_t > 0.8:
			break
	await _save(out + "/%d_boss_coming.png" % (n + 6))
	var boss := farm.boss as GreatWorm
	if boss:
		for i in 600:
			await physics_frame
			if boss.dig == Burrower.Dig.UP and boss._dig_t > 0.6:
				break
		boss.process_mode = Node.PROCESS_MODE_DISABLED
		var to_boss := boss.global_position - player.global_position
		to_boss.y = 0.0
		view.call(boss.global_position + Vector3(0, 3.0, 0), boss.global_position - to_boss.normalized() * 6.0, -4.0, 6.0)
		await _save(out + "/%d_great_worm.png" % (n + 7))
		player.frozen = false
		boss.process_mode = Node.PROCESS_MODE_INHERIT
		boss.take_hit(boss.vitals.max_health * 0.55, true, player.global_position)
		stand = site.at(-15, -14)
		await _place(player, gen, stand)
		look.call(stand, site.at(0, 0), -14.0, 12.0)
		for i in 900:
			await physics_frame
			if farm.barn.wrecked:
				break
		for i in 12:
			await physics_frame
		await _save(out + "/%d_barn_burst.png" % (n + 8))
		for i in 60:
			await physics_frame
		for e in farm.enemies():
			e.process_mode = Node.PROCESS_MODE_DISABLED
		var larvae := farm.enemies().filter(func(e: Enemy) -> bool: return e.type.id == "larva")
		if not larvae.is_empty():
			var lv: Enemy = larvae[0]
			player.visual.hide()
			var lf := -lv.global_basis.z
			view.call(lv.global_position, lv.global_position + lf * 1.4 + lf.cross(Vector3.UP) * 0.6, -18.0, 1.6)
			await _save(out + "/%d_larva.png" % (n + 9))
			player.visual.show()
			player.frozen = false
		for e in farm.enemies():
			e.process_mode = Node.PROCESS_MODE_INHERIT
			e.take_hit(1.0e6, true, e.global_position + Vector3(1, 0, 0))
		for i in 150:
			await physics_frame
	stand = site.at(-15, -6)
	await _place(player, gen, stand)
	look.call(stand, site.at(2, 0), -12.0, 10.0)
	await _save(out + "/%d_farm_cleared.png" % (n + 10))


## The graveyard and its necropolis: the graveyard from above, the crypt, a ghoul clawing up from a grave, the shield
## skeleton and an archer, the necropolis' hall and a room, the Bone Colossus, fallen apart, and its chest.
func _necropolis_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var gen: TerrainGenerator = world.generator
	world.spawner.active = false
	world.spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	player.combat.invulnerable = true
	var site := _nearest_dungeon(gen, world.player_column(), "graveyard")
	var arm: SpringArm3D = player.get_node("%Arm")
	var look := func(from: Vector2i, at: Vector2i, pitch: float, length: float) -> void:
		var to := Vector2(at - from)
		player.camera_rig.yaw = atan2(-to.x, -to.y)
		player.camera_rig.pitch = deg_to_rad(pitch)
		player.visual.rotation.y = player.camera_rig.yaw
		arm.spring_length = length
	var view := func(target: Vector3, from: Vector3, pitch: float, length: float) -> void:
		var to := target - from
		player.frozen = true
		player.global_position = Vector3(from.x, target.y + 0.1, from.z)
		player.camera_rig.yaw = atan2(-to.x, -to.z)
		player.camera_rig.pitch = deg_to_rad(pitch)
		player.visual.rotation.y = player.camera_rig.yaw
		arm.spring_length = length
	var stand := site.at(-30, -14)
	await _place(player, gen, stand)
	look.call(stand, site.at(0, 0), -26.0, 22.0)
	await _save(out + "/%d_graveyard.png" % n)
	stand = site.at(-4, 5)
	await _place(player, gen, stand)
	look.call(stand, site.at(RegionPlaces.CRYPT_FRONT + 3, 0), -8.0, 7.0)
	await _save(out + "/%d_crypt.png" % (n + 1))
	# the guards: a ghoul clawing its way up
	var camp: EnemyCamps.Camp = world.spawner.camps.guards_of(site)
	world.spawner._spawn_camp(camp)
	var guards: Array = world.spawner._camps[camp.cell]
	for e: Enemy in guards:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var ghouls := guards.filter(func(e: Enemy) -> bool: return e is Ghoul)
	if not ghouls.is_empty():
		var g: Ghoul = ghouls[0]
		g.process_mode = Node.PROCESS_MODE_INHERIT
		player.visual.hide()
		g.rise()
		for i in 34:
			await physics_frame
		g.process_mode = Node.PROCESS_MODE_DISABLED
		var lane := Vector3((site.yard.x + 0.5) * gen.config.block_size, 0, g.global_position.z)
		var away := (lane - g.global_position) * Vector3(1, 0, 1)
		if absf(site.dir.x) > 0:
			lane = Vector3(g.global_position.x, 0, (site.yard.y + 0.5) * gen.config.block_size)
			away = (lane - g.global_position) * Vector3(1, 0, 1)
		view.call(g.global_position + Vector3(0, 0.6, 0), g.global_position + away.normalized() * 2.2, -8.0, 2.0)
		await _save(out + "/%d_ghoul_rising.png" % (n + 2))
		player.visual.show()
		player.frozen = false
	world.spawner.clear_all()
	# a shield skeleton and an archer
	var shield_type: EnemyType = load("res://data/enemies/skeleton_shield.tres")
	var archer_type: EnemyType = load("res://data/enemies/skeleton_archer.tres")
	var bs := gen.config.block_size
	var at := site.at(-10, 0)
	var sk: Enemy = world.spawner.spawn_enemy(shield_type, site.level, Vector3((at.x + 0.5) * bs, 0, (at.y + 0.5) * bs))
	var ar_at := site.at(-6, -3)
	var ar: Enemy = world.spawner.spawn_enemy(archer_type, site.level, Vector3((ar_at.x + 0.5) * bs, 0, (ar_at.y + 0.5) * bs))
	var toward := Vector3(-site.dir.x, 0, -site.dir.y)
	sk.rotation.y = atan2(-toward.x, -toward.z)
	ar.rotation.y = sk.rotation.y
	sk.process_mode = Node.PROCESS_MODE_DISABLED
	ar.process_mode = Node.PROCESS_MODE_DISABLED
	player.visual.hide()
	var side := Vector3(-site.dir.y, 0, site.dir.x)
	view.call(sk.global_position + Vector3(0, 0.7, 0), sk.global_position + toward * 2.6 + side * 1.0, -6.0, 2.6)
	await _save(out + "/%d_shield_skeleton.png" % (n + 3))
	player.visual.show()
	player.frozen = false
	sk.queue_free()
	ar.queue_free()
	# down into the necropolis
	player.global_position = Vector3((site.door().x + 0.5) * bs, site.height * bs + 0.1, (site.door().y + 0.5) * bs)
	arm.spring_length = 4.5
	world.enter_dungeon(site)
	var d: Dungeon = world.dungeon
	var l := d.layout
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	player.camera_rig.pitch = deg_to_rad(-10.0)
	await _save(out + "/%d_necropolis_hall.png" % (n + 4))
	var room := l.rooms[1]
	var inward := Vector2(room.rect.get_center() - room.entry).normalized()
	player.global_position = l.world_at(room.entry + Vector2i(inward * 3.0))
	player.camera_rig.yaw = atan2(-inward.x, -inward.y)
	player.visual.rotation.y = player.camera_rig.yaw
	player.camera_rig.pitch = deg_to_rad(-12.0)
	for e in d.enemies():
		if l.room_of(e.global_position) == 1 and not e is Ghoul:
			e.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 50:
		await physics_frame
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_necropolis_room.png" % (n + 5))
	# the Colossus
	var boss_room := l.rooms[l.rooms.size() - 1]
	var boss := d.boss as BoneColossus
	inward = Vector2(boss_room.rect.get_center() - boss_room.entry).normalized()
	player.global_position = l.world_at(boss_room.entry + Vector2i(inward * 10.0))
	player.camera_rig.yaw = atan2(-inward.x, -inward.y)
	player.visual.rotation.y = player.camera_rig.yaw
	player.camera_rig.pitch = deg_to_rad(-16.0)
	arm.spring_length = 9.0
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 600:
		await physics_frame
		if boss.state == Enemy.State.WINDUP and boss._t > boss.type.windup * 0.6:
			break
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_colossus.png" % (n + 6))
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.take_hit(boss.vitals.max_health * 0.55, true, player.global_position)
	for i in 40:
		await physics_frame
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var to_boss := boss.global_position - player.global_position
	to_boss.y = 0.0
	player.global_position = boss.global_position - to_boss.normalized() * 9.0
	player.camera_rig.yaw = atan2(-to_boss.x, -to_boss.z)
	player.camera_rig.pitch = deg_to_rad(-20.0)
	await _save(out + "/%d_colossus_split.png" % (n + 7))
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss._reform_t = 0.01
	for i in 20:
		await physics_frame
	boss.take_hit(99999.0, true, player.global_position)
	for i in 150:
		await physics_frame
	await _save(out + "/%d_necropolis_cleared.png" % (n + 8))
	world.leave_dungeon()


## The harbour, the ship under sail, a broadside at a pirate, a shark and a serpent, the kraken, the touch buttons.
func _sea_shots(out: String, n: int) -> void:
	var world: Node = current_scene
	var player: Player = world.get_node("%Player")
	var gen: TerrainGenerator = world.generator
	var sea: Sea = world.sea
	world.spawner.active = false
	world.spawner.clear_all()
	sea.spawner.active = false
	sea.spawner.clear_all()
	player.combat.invulnerable = true
	var harbor := sea.harbors.nearest(world.player_column(), 1600.0)
	var arm: SpringArm3D = player.get_node("%Arm")
	await _place(player, gen, harbor.shore - harbor.dir * 4)
	world.update_shrines()
	player.camera_rig.yaw = harbor.heading() - 0.45
	player.camera_rig.pitch = deg_to_rad(-14.0)
	arm.spring_length = 9.0
	await _save(out + "/%d_harbor.png" % n)
	var view: HarborView = sea.views[harbor.id]
	player.global_position = view.landing()
	for i in 20:
		await physics_frame
	arm.spring_length = 4.5
	player.camera_rig.yaw = harbor.heading() - 0.9
	await _save(out + "/%d_board.png" % (n + 1))
	world.use_interaction()
	var ship := sea.ship
	ship.sail = 1.0
	for i in 200:
		await physics_frame
	player.camera_rig.pitch = deg_to_rad(-16.0)
	await _save(out + "/%d_sailing.png" % (n + 2))
	world.get_node("%RegionBanner").hide()
	player.camera_rig.yaw = ship.rotation.y + 2.3
	player.camera_rig.pitch = deg_to_rad(-12.0)
	await _save(out + "/%d_ship_front.png" % (n + 3))
	# a pirate at the starboard side
	ship.sail = 0.35
	var pirate: PirateShip = sea.spawner.spawn(sea.spawner.camps.pirate, 3, ship.global_position + ShipDrive.starboard(ship) * 26.0 + ShipDrive.bow(ship) * 6.0)
	pirate.rotation.y = ship.rotation.y + 0.25
	pirate._turn = -1.0
	player.camera_rig.yaw = ship.rotation.y - PI * 0.5
	player.camera_rig.pitch = deg_to_rad(-14.0)
	for i in 40:
		await physics_frame
	await _save(out + "/%d_aim.png" % (n + 4))
	ship.fire()
	for i in 26:
		await physics_frame
	await _save(out + "/%d_broadside.png" % (n + 5))
	for i in 400:
		await physics_frame
		player.camera_rig.yaw = atan2(-(pirate.global_position.x - ship.global_position.x), -(pirate.global_position.z - ship.global_position.z))
		if get_nodes_in_group(SeaFoe.GROUP).size() > 0 and sea.spawner.get_children().any(func(c: Node) -> bool: return c is WaterMark):
			break
	for i in 20:
		await physics_frame
	await _save(out + "/%d_pirate_fires.png" % (n + 6))
	pirate.take_hit(99999.0, pirate.global_position + Vector3(0, 1, 0))
	for i in 110:
		await physics_frame
	await _save(out + "/%d_pirate_sinks.png" % (n + 7))
	for i in 160:
		await physics_frame
	# beasts beside the ship, seen close
	ship.sail = 0.0
	for k in 2:
		var type := sea.spawner.camps.shark if k == 0 else sea.spawner.camps.serpent
		var beast: SeaBeast = sea.spawner.spawn(type, 3, ship.global_position + ShipDrive.starboard(ship) * 13.0)
		beast._wait = 100.0
		for i in 90:
			await physics_frame
		beast._wait = 0.0
		for i in 200:
			await physics_frame
			var to := beast.global_position - ship.global_position
			player.camera_rig.yaw = atan2(-to.x, -to.z)
			if beast.state == SeaBeast.State.WINDUP and beast._t > 0.5:
				break
		player.camera_rig.pitch = deg_to_rad(-22.0)
		player.camera_rig._want_length = 6.0
		player.camera_rig._moving_view = true
		beast.process_mode = Node.PROCESS_MODE_DISABLED
		for i in 60:
			await process_frame
		await _save(out + "/%d_%s.png" % [n + 8 + k, type.id])
		beast.queue_free()
	player.camera_rig.set_view(Sea.CAMERA_LENGTH, Sea.CAMERA_LIFT)
	# the kraken
	var kraken: Kraken = sea.spawner.spawn(sea.spawner.camps.kraken, 5, ship.global_position + ShipDrive.bow(ship) * 34.0)
	player.camera_rig.yaw = ship.rotation.y
	player.camera_rig.pitch = deg_to_rad(-24.0)
	for i in 30:
		await process_frame
	await _save(out + "/%d_kraken_lair.png" % (n + 10))
	kraken.home = ship.global_position + ShipDrive.bow(ship) * 20.0
	kraken.position = kraken.home
	for i in 400:
		await physics_frame
		if kraken.arms.any(func(a: KrakenArm) -> bool: return is_instance_valid(a) and a.state == KrakenArm.State.WINDUP and a._t > 0.9):
			break
	await _save(out + "/%d_kraken_arms.png" % (n + 11))
	for i in 16:
		await physics_frame
	await _save(out + "/%d_kraken_slam.png" % (n + 12))
	for a in kraken.arms.duplicate():
		if is_instance_valid(a):
			a.take_hit(99999.0, a.global_position)
	for i in 200:
		await physics_frame
		if kraken.exposed():
			break
	for i in 30:
		await physics_frame
	var to_head := kraken.global_position - ship.global_position
	player.camera_rig.yaw = atan2(-to_head.x, -to_head.z)
	player.camera_rig.pitch = deg_to_rad(-14.0)
	world.get_node("%TouchControls").show()
	await _save(out + "/%d_kraken_head.png" % (n + 13))
	world.get_node("%TouchControls").hide()
	sea.spawner.clear_all()
	sea.abandon()
	world.exploration.reveal(harbor.shore, 500.0)
	await _place(player, gen, harbor.shore - harbor.dir * 4)
	world.open_map()
	for i in 600:
		await process_frame
		if world.get_node("%WorldMap").is_built():
			break
	for i in 20:
		await process_frame
	await _save(out + "/%d_map_harbors.png" % (n + 14))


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


## Inside a dungeon: the entrance hall, a room with kobolds, a chest and a mimic, the chief's fight.
func _dungeon_inside(out: String, n: int, world: Node, player: Player, site: RegionPlaces.DungeonSite) -> void:
	world.enter_dungeon(site)
	var d: Dungeon = world.dungeon
	var l := d.layout
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_dungeon_hall.png" % n)
	# a room with kobolds, seen from its entry
	var room := l.rooms[1]
	var inward := Vector2(room.rect.get_center() - room.entry).normalized()
	player.global_position = l.world_at(room.entry + Vector2i(inward * 3.0))
	player.camera_rig.yaw = atan2(-inward.x, -inward.y)
	player.visual.rotation.y = player.camera_rig.yaw
	player.camera_rig.pitch = deg_to_rad(-12.0)
	for e in d.enemies():
		if l.room_of(e.global_position) == 1:
			e.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 50:
		await physics_frame
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_dungeon_kobolds.png" % (n + 1))
	# kobolds up close
	var kobolds := d.enemies().filter(func(e: Enemy) -> bool: return l.room_of(e.global_position) == 1)
	if not kobolds.is_empty():
		var k: Enemy = kobolds[0]
		var to := k.global_position - player.global_position
		player.global_position = k.global_position - to.normalized() * 2.6
		player.camera_rig.yaw = atan2(-to.x, -to.z)
		player.camera_rig.pitch = deg_to_rad(-6.0)
		await _save(out + "/%d_dungeon_kobold_close.png" % (n + 2))
	# a chest, then a mimic waking up
	var chest: DungeonChest = d.chests[0] if not d.chests.is_empty() else null
	if chest:
		var f := Vector3(chest.info.facing.x, 0, chest.info.facing.y)
		var side_step := Vector3(f.z, 0, -f.x)
		player.global_position = chest.global_position + f * 1.6 + side_step * 0.4
		player.camera_rig.yaw = atan2(f.x, f.z)
		player.visual.rotation.y = player.camera_rig.yaw
		player.camera_rig.pitch = deg_to_rad(-24.0)
		player.visual.visible = false
		await _save(out + "/%d_dungeon_chest.png" % (n + 3))
		chest.mimic = true
		d.open_chest(chest)
		for i in 14:
			await physics_frame
		for e in d.enemies():
			e.process_mode = Node.PROCESS_MODE_DISABLED
		await _save(out + "/%d_dungeon_mimic.png" % (n + 4))
		player.visual.visible = true
	# the chief throws dynamite
	var boss_room := l.rooms[l.rooms.size() - 1]
	var boss := d.boss
	inward = Vector2(boss_room.rect.get_center() - boss_room.entry).normalized()
	player.global_position = l.world_at(boss_room.entry + Vector2i(inward * 12.0))
	player.camera_rig.yaw = atan2(-inward.x, -inward.y)
	player.visual.rotation.y = player.camera_rig.yaw
	player.camera_rig.pitch = deg_to_rad(-14.0)
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	player.combat.vitals.heal_full()
	var chief := boss as DynamiteChief
	for i in 600:
		await physics_frame
		if boss.state == Enemy.State.WINDUP and chief._plan == "dynamite" and boss._t > boss.type.windup * 0.45:
			break
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_dungeon_chief.png" % (n + 5))
	var keep := player.global_position
	var keep_yaw := player.camera_rig.yaw
	var to_boss := boss.global_position - player.global_position
	to_boss.y = 0.0
	player.global_position = boss.global_position - to_boss.normalized() * 1.2
	var look_boss := boss.global_position - player.global_position
	player.camera_rig.yaw = atan2(-look_boss.x, -look_boss.z)
	player.camera_rig.pitch = deg_to_rad(-2.0)
	player.visual.visible = false
	await _save(out + "/%d_dungeon_chief_close.png" % (n + 9))
	player.visual.visible = true
	player.global_position = keep
	player.camera_rig.yaw = keep_yaw
	# hurt: he calls kobolds, rocks fall
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	player.combat.vitals.heal_full()
	boss.take_hit(boss.vitals.max_health * 0.4, false, player.global_position)
	for i in 120:
		await physics_frame
		player.combat.vitals.heal_full()
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	for node in d.get_children():
		if node is FallingRock:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	await _save(out + "/%d_dungeon_rocks.png" % (n + 6))
	# the chief falls: his chest and the rope up
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.take_hit(boss.vitals.max_health, true, player.global_position)
	for e in d.enemies():
		e.queue_free()
	for i in 60:
		await physics_frame
	var c := d.boss_chest.global_position
	var view := (Vector3(l.world_at(l.rope_cell)) - c).normalized()
	player.global_position = c - view * 3.0 + Vector3(view.z, 0, -view.x) * 2.5
	var look := c + view * 2.5 - player.global_position
	player.camera_rig.yaw = atan2(-look.x, -look.z)
	player.camera_rig.pitch = deg_to_rad(-10.0)
	await _save(out + "/%d_dungeon_reward.png" % (n + 7))
	world.leave_dungeon()
	await _save(out + "/%d_dungeon_out.png" % (n + 8))
