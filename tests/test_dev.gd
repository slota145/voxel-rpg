extends "res://tests/test_base.gd"
## Developer mode: the switch in Options, the Developer button in the pause menu and the DevMenu tabs
## (items, character, enemies and animals, materials, world).

var loot: LootConfig = load("res://data/loot/default.tres")
var combat: CombatConfig = load("res://data/combat/default.tres")
var world: Node
var player: Player
var menu: Node


func run() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	await _test_options()
	await _test_hidden()
	await _test_menu()
	_test_items()
	_test_character()
	await _test_enemies()
	_test_materials()
	await _test_world()
	game.set_dev_mode(false)
	DirAccess.remove_absolute(game.settings_path)
	remove_tree("user://test_saves")


func _test_options() -> void:
	DirAccess.remove_absolute(game.settings_path)
	game.load_settings()
	check(not game.dev_mode(), "developer mode is off at first")
	change_scene_to_file(game.OPTIONS)
	await wait_frames(3)
	var toggle: CheckButton = current_scene.get_node("%DevMode")
	check(not toggle.button_pressed, "Options show it off")
	toggle.button_pressed = true
	check(game.dev_mode(), "the switch turns it on")
	var saved := ConfigFile.new()
	saved.load(game.settings_path)
	check(saved.get_value("game", "dev_mode", false) == true, "and it is saved in the settings")
	toggle.button_pressed = false
	check(not game.dev_mode(), "and off again")


func _load_world() -> void:
	change_scene_to_file(game.WORLD)
	await wait_frames(2)
	world = current_scene
	player = world.player()
	menu = world.get_node("%DevMenu")
	for i in 1500:
		await process_frame
		if not world.loading:
			break


func _test_hidden() -> void:
	var w: Dictionary = game.saves.create_world("Test", "42")
	var c: Dictionary = game.saves.create_character("Mira")
	game.world_id = w.id
	game.character_id = c.id
	await _load_world()
	check(not world.loading, "world loaded")
	world.set_paused(true)
	check(not world.get_node("%Developer").visible, "without developer mode the pause menu has no Developer button")
	world.open_dev_menu()
	check(not menu.is_open(), "and the developer menu does not open")
	# the pause menu opens the options and saves the game
	world.get_node("%Options").pressed.emit()
	await wait_frames(2)
	var options: Node = world.get("_options")
	check(is_instance_valid(options) and options.is_inside_tree(), "the pause menu opens the options")
	check(not world.get_node("%Pause").visible and world.paused, "over the pause menu, the game stays paused")
	world.set_paused(false)  # Esc / back is the options' own
	check(is_instance_valid(world.get("_options")), "Esc / back while in the options does not leave the pause")
	game.set_dev_mode(true)
	options.call("go_back")
	await wait_frames(2)
	check(world.get("_options") == null and world.get_node("%Pause").visible, "Back returns to the pause menu")
	check(world.get_node("%Developer").visible, "a setting changed there takes effect at once")
	game.set_dev_mode(false)
	world.get_node("%Developer").visible = false
	var save: Button = world.get_node("%Save")
	save.pressed.emit()
	check(save.text == "PAUSE_SAVED" and save.disabled, "the Save button saves and says so")
	check(game.saves.load_character(c.id).get("level", 0) == world.level.level, "the character is saved")
	world.set_paused(false)


func _test_menu() -> void:
	game.set_dev_mode(true)
	await _load_world()
	world.spawner.active = false
	world.spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	await wait_frames(2)
	world.set_paused(true)
	var developer: Button = world.get_node("%Developer")
	check(developer.visible, "developer mode: the pause menu has a Developer button")
	developer.pressed.emit()
	check(menu.is_open() and not world.get_node("%Pause").visible, "it opens the developer menu instead of the pause menu")
	check(paused and world.paused, "the game stays paused")
	check(menu.TABS.size() == 5, "five tabs")
	for i in menu.TABS.size():
		menu.show_tab(i)
	check(menu.tab == 4, "the tabs can be switched")
	menu.show_tab(0)
	world.set_paused(false)  # Esc / back
	check(not menu.is_open() and world.paused and world.get_node("%Pause").visible, "Back returns to the pause menu")
	developer.pressed.emit()
	check(menu.is_open(), "and it opens again")


func _test_items() -> void:
	var inv: Inventory = world.inventory
	var before := inv.item_count()
	menu.set_item_choice("axe", "rare", "", 12)
	menu.button("DEV_ITEM_CREATE").pressed.emit()
	var made := _last_item()
	check(inv.item_count() == before + 1 and made.base.id == "axe" and made.rarity.id == "rare" and made.level == 12,
		"Create puts the chosen kind, rarity and level into the bag (%s)" % made.display_name())
	check(made.slot_count() >= 2, "with its rarity's enchant slots")
	var legend := loot.legends[0]
	menu.set_item_choice("sword", "common", legend.id, 20)
	menu.button("DEV_ITEM_CREATE").pressed.emit()
	made = _last_item()
	check(made.legend == legend and made.rarity.id == "legendary" and made.base == legend.base,
		"a chosen legend makes its own legendary item")
	menu.button("DEV_ITEM_RANDOM").pressed.emit()
	check(inv.item_count() == before + 7, "5 random items")
	menu.button("DEV_ITEM_LEGENDS").pressed.emit()
	check(inv.item_count() == before + 7 + loot.legends.size(), "one of every legend")
	menu.button("DEV_ENCHANT_FIND").pressed.emit()
	check(inv.enchants.size() == 1, "Find an enchant adds one to the collection")
	menu.button("DEV_ENCHANTS_ALL").pressed.emit()
	check(inv.enchants.size() == loot.enchants.size() and inv.enchant_level(loot.enchants[0].id) == Enchant.MAX_LEVEL,
		"All enchants: every one at level V")
	var worn := inv.equipped.size()
	menu.button("DEV_ITEM_EMPTY").pressed.emit()
	check(inv.item_count() == 0 and inv.equipped.size() == worn, "Empty the bag keeps the worn items")
	for i in loot.bag_size + 2:
		world.inventory.add(loot_item())
	menu.button("DEV_ITEM_CREATE").pressed.emit()
	check(menu.message() == tr("LOOT_BAG_FULL"), "a full bag says so")
	menu.button("DEV_ITEM_EMPTY").pressed.emit()


func loot_item() -> Item:
	return world.loot_roller.make(1, RandomNumberGenerator.new())


func _last_item() -> Item:
	var last: Item = null
	for item: Variant in world.inventory.bag:
		if item != null:
			last = item
	return last


func _test_character() -> void:
	menu.show_tab(1)
	menu.set_character_level(20)
	check(world.level.level == 20 and world.level.xp == 0 and player.combat.level == 20, "the character level can be set")
	check(player.combat.vitals.health == player.combat.vitals.max_health, "with full health")
	menu.button("DEV_CHAR_XP_SMALL").pressed.emit()
	check(world.level.xp == 100, "+100 XP")
	world.level.xp = world.level.xp_to_next() - 10
	menu.button("DEV_CHAR_XP_SMALL").pressed.emit()
	check(world.level.level == 21 and player.combat.level == 21, "enough XP gives a level")
	player.combat.vitals.damage(50.0)
	menu.button("DEV_CHAR_HEAL").pressed.emit()
	check(player.combat.vitals.health == player.combat.vitals.max_health, "Heal")
	var god: CheckButton = menu.button("DEV_CHAR_GOD")
	god.button_pressed = true
	player.combat.receive_hit(500.0, player.global_position + Vector3(0, 0, 3), 30)
	check(player.combat.vitals.health == player.combat.vitals.max_health and not player.combat.is_dead(), "invulnerable: hits do nothing")
	god.button_pressed = false
	var stamina: CheckButton = menu.button("DEV_CHAR_STAMINA")
	stamina.button_pressed = true
	player.combat.vitals.spend(player.combat.vitals.stamina)
	player.combat.step(0.016, Vector3.ZERO)
	check(player.combat.vitals.stamina == player.combat.vitals.max_stamina, "endless stamina")
	stamina.button_pressed = false
	world.save_progress()
	var character: Dictionary = game.saves.load_character(game.character_id)
	check(int(character.level) == 21, "the new level is saved")


func _test_enemies() -> void:
	menu.show_tab(2)
	var ids := []
	for type: EnemyType in menu.tools.enemy_types():
		ids.append(type.id)
	for id in ["gloop", "tusker", "golem", "goblin", "goblin_thrower", "hare"]:
		check(id in ids, "%s can be summoned" % id)
	menu.set_enemy_choice("goblin", 7, 3)
	menu.button("DEV_ENEMY_SUMMON").pressed.emit()
	var list: Array[Enemy] = world.spawner.enemies()
	check(list.size() == 3 and list.all(func(e: Enemy) -> bool: return e.type.id == "goblin" and e.level == 7),
		"Summon puts 3 goblins of level 7 down")
	var close := list.all(func(e: Enemy) -> bool: return e.global_position.distance_to(player.global_position) < 12.0)
	check(close, "in front of the player")
	menu.set_enemy_choice("hare", 2, 2)
	menu.button("DEV_ENEMY_SUMMON").pressed.emit()
	check(world.animals.enemies().size() == 2, "hares go with the animals")
	menu.button("DEV_ENEMY_REMOVE").pressed.emit()
	await wait_frames(2)
	check(world.spawner.enemies().is_empty() and world.animals.enemies().is_empty(), "Remove all")
	var off: CheckButton = menu.button("DEV_ENEMY_OFF")
	off.button_pressed = true
	check(world.enemies_off and not world.spawner.active and not world.animals.active, "enemies and animals can be switched off")
	off.button_pressed = false
	check(world.spawner.active and world.animals.active, "and on again")
	world.spawner.active = false
	world.animals.active = false
	off.button_pressed = true


func _test_materials() -> void:
	menu.show_tab(3)
	check("ore_1" in menu.tools.material_ids() and "essence_legendary" in menu.tools.material_ids()
		and not "essence_common" in menu.tools.material_ids(), "every material can be chosen")
	menu.select_material("gem_3")
	menu.button("DEV_MATERIAL_ADD_10").pressed.emit()
	menu.button("DEV_MATERIAL_ADD_1").pressed.emit()
	check(int(world.inventory.materials.get("gem_3", 0)) == 11, "+10 and +1 sapphires")
	world.progress.set_gathered("somewhere", Time.get_unix_time_from_system() + 600.0)
	menu.button("DEV_MATERIAL_REGROW").pressed.emit()
	check(world.progress.gathered.is_empty(), "Regrow spots")
	menu.button("DEV_MATERIAL_CLEAR").pressed.emit()
	check(world.inventory.materials.is_empty(), "Clear materials")


func _test_world() -> void:
	menu.show_tab(4)
	var known: int = world.progress.shrines.size()
	menu.button("DEV_WORLD_SHRINES").pressed.emit()
	check(world.progress.shrines.size() > known, "shrines around discovered (%d)" % (world.progress.shrines.size() - known))
	var seen: int = world.exploration.discovered_count()
	menu.button("DEV_WORLD_REVEAL").pressed.emit()
	check(world.exploration.discovered_count() > seen * 4, "the map around revealed")
	menu.button("DEV_BIOME_FOREST").pressed.emit()
	check(not menu.is_open() and not world.paused and world.loading, "teleport closes the menus and builds the land there")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	var column: Vector2i = world.player_column()
	var region: Vector2i = world.generator.regions.region_at(column.x, column.y)
	check(not world.loading and world.generator.regions.biome_of(region).id == "forest", "the player stands in a forest")
	check(world.spawner.enemies().is_empty() and not world.spawner.active, "with enemies off none come")
	world.set_paused(true)
	world.open_dev_menu()
	menu.button("DEV_WORLD_START").pressed.emit()
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	var start: Vector2i = world.generator.find_spawn()
	check(Vector2(world.player_column() - start).length() < 2.0, "back to the start")
