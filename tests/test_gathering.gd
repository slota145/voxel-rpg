extends "res://tests/test_base.gd"
## Gathering (GDD 9): spots with ore, young trees and plants placed from the seed, holding the button to
## gather, growing back; hares that run away and leave leather; goblin camps (stabbers and spear throwers)
## that leave linen.

var loot: LootConfig = load("res://data/loot/default.tres")
var combat: CombatConfig = load("res://data/combat/default.tres")
var world: Node
var player: Player


func run() -> void:
	_test_data()
	_test_spots()
	_test_progress()
	_test_drops()
	await _test_world()


func _test_data() -> void:
	var pl := TranslationServer.get_translation_object("pl")
	var en := TranslationServer.get_translation_object("en")
	var named := func(key: String) -> bool: return pl.get_message(key) != "" and en.get_message(key) != ""
	var kinds := {}
	for id in ["copper_rock", "birch_sapling", "sunbell"]:
		var t: GatherType = load("res://data/gathering/%s.tres" % id)
		check(t.id == id and named.call(t.name_key) and t.tier == 1 and t.family in loot.families, "gathering spot %s" % id)
		kinds[t.kind] = t.family
	check(kinds == {"ore": "ore", "wood": "wood", "herb": "herb"}, "ore gives ore, trees wood, plants herbs")
	for id in ["goblin", "goblin_thrower", "hare"]:
		var e: EnemyType = load("res://data/enemies/%s.tres" % id)
		check(e.id == id and named.call(e.name_key), "%s has data and a name" % id)
	var goblin: EnemyType = load("res://data/enemies/goblin.tres")
	var thrower: EnemyType = load("res://data/enemies/goblin_thrower.tres")
	var hare: EnemyType = load("res://data/enemies/hare.tres")
	check(goblin.camp_mix.size() == 1 and goblin.camp_mix[0].id == "goblin_thrower", "goblin camps mix stabbers and throwers")
	check(thrower.attack == EnemyType.Attack.THROW and thrower.keep_away > 0.0, "throwers keep away and throw")
	check(goblin.drops.has("cloth") and thrower.drops.has("cloth"), "goblins leave linen")
	check(hare.flees and not hare.drops_items and hare.drops.has("leather"), "hares run away and leave only leather")
	var meadow: Biome = load("res://data/biomes/meadow.tres")
	var forest: Biome = load("res://data/biomes/forest.tres")
	check(hare in meadow.animals and hare in forest.animals, "hares live on meadows and in forests")
	check(goblin in meadow.enemies and goblin in forest.enemies, "goblins too")
	check(not meadow.gather.is_empty() and meadow.gather_chance > 0.0, "meadows have gathering spots")


func _test_spots() -> void:
	var gen := TerrainGenerator.new(42)
	var start := gen.find_spawn()
	var spots := GatherSpots.new(gen, loot)
	var near := spots.spots_near(start, 300.0)
	check(near.size() >= 20, "gathering spots around the start (%d)" % near.size())
	var land := true
	var trees_ok := true
	var biome_ok := true
	var seen := {}
	for spot in near:
		land = land and spot.ground > gen.config.sea_level + 1 and spot.ground == gen.height_at(spot.column.x, spot.column.y)
		for tree in TreePlanter.trees_in(gen, Rect2i(spot.column - Vector2i(3, 3), Vector2i(7, 7))):
			trees_ok = trees_ok and Vector2(tree.column).distance_to(Vector2(spot.column)) >= 3.0
		var mix := gen.regions.mix_at(spot.column.x, spot.column.y)
		biome_ok = biome_ok and spot.type in mix.biome.gather
		seen[spot.type.id] = true
	check(land, "spots stand on land")
	check(trees_ok, "not inside trees")
	check(biome_ok, "their kinds grow in their biome")
	check(seen.size() == 3, "all three kinds near the start (%s)" % ", ".join(seen.keys()))
	var again := GatherSpots.new(gen, loot).spots_near(start, 300.0)
	var same := again.size() == near.size()
	for i in mini(again.size(), near.size()):
		same = same and again[i].id == near[i].id and again[i].type == near[i].type
	check(same, "the same seed gives the same spots")
	# kinds by tier: the highest tier the land allows
	var low := GatherType.new()
	low.tier = 1
	var high := GatherType.new()
	high.tier = 2
	var types: Array[GatherType] = [low, high]
	check(GatherSpots.pick_type(types, 1, 5) == low and GatherSpots.pick_type(types, 3, 5) == high, "better spots in higher lands")
	var rng := RandomNumberGenerator.new()
	var copper: GatherType = load("res://data/gathering/copper_rock.tres")
	var ok := true
	for i in 50:
		var got := GatherSpots.yield_of(copper, rng)
		ok = ok and got.size() == 1 and int(got.get("ore_1", 0)) >= copper.amount.x and int(got.get("ore_1", 0)) <= copper.amount.y
	check(ok, "a copper rock gives 2-3 copper")


func _test_progress() -> void:
	var p := WorldProgress.new()
	var now := Time.get_unix_time_from_system()
	p.set_gathered("1,2", now + 100.0)
	p.set_gathered("3,4", now - 5.0)
	check(p.is_gathered("1,2", now) and not p.is_gathered("3,4", now) and not p.is_gathered("5,6", now),
		"gathered spots stay gone until they grow back")
	var back := WorldProgress.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(back.is_gathered("1,2", now) and not back.gathered.has("3,4"), "saved; spots that grew back are forgotten")


func _test_drops() -> void:
	var roller := LootRoller.new(loot, combat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hare: EnemyType = load("res://data/enemies/hare.tres")
	var goblin: EnemyType = load("res://data/enemies/goblin.tres")
	var leather := true
	var items := 0
	for i in 200:
		var got := roller.drop_materials(hare, 3, rng)
		leather = leather and got.has("leather_1") and int(got.leather_1) >= 1 and int(got.leather_1) <= 2
		items += roller.drop(hare, 3, rng).size()
	check(leather and items == 0, "a hare always leaves thin leather, never items")
	check(roller.drop_materials(hare, 15, rng).has("leather_2"), "stronger hares (level 15) leave leather")
	var linen := 0
	for i in 200:
		linen += 1 if roller.drop_materials(goblin, 2, rng).has("cloth_1") else 0
	check(linen > 80 and linen < 160, "goblins often leave linen (%d of 200)" % linen)
	var gen := TerrainGenerator.new(42)
	var animals := EnemyCamps.new(gen, combat, gen.find_spawn(), true)
	var groups := animals.camps_near(gen.find_spawn(), 800.0)
	var all_flee := true
	for g in groups:
		all_flee = all_flee and g.type.flees
	check(groups.size() >= 3 and all_flee, "groups of animals around the start (%d)" % groups.size())


# --- in the world ---

func _test_world() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	var w: Dictionary = game.saves.create_world("Test", "42")
	var c: Dictionary = game.saves.create_character("Mira")
	game.world_id = w.id
	game.character_id = c.id
	change_scene_to_file(game.WORLD)
	await wait_frames(2)
	world = current_scene
	player = world.get_node("%Player")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	check(not world.loading, "world loaded")
	world.spawner.active = false
	world.spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	var gathering: GatherSpawner = world.gathering
	gathering.update()
	check(gathering.nodes().size() > 0, "gathering spots stand around (%d)" % gathering.nodes().size())

	# a copper rock next to the player
	var bs: float = world.generator.config.block_size
	var spot := GatherSpots.Spot.new()
	spot.type = load("res://data/gathering/copper_rock.tres")
	spot.column = Vector2i(floori(player.global_position.x / bs), floori(player.global_position.z / bs) - 3)
	spot.ground = world.generator.height_at(spot.column.x, spot.column.y)
	spot.id = "test"
	var node := GatherNode.create(spot, loot, bs)
	gathering.add_node(node)
	await physics(3)
	var prompt: GatherPrompt = world.get_node("%GatherPrompt")
	check(prompt.visible, "standing next to it shows the gather button")
	Input.action_press("interact")
	await physics(20)
	check(prompt.progress > 0.0 and player.combat.gather_action == "gather_ore", "holding E gathers")
	check(player.visual.tool == "ore", "with a pickaxe in the hand")
	player.input.move = Vector2(0, 1)
	await physics(10)
	check(prompt.progress == 0.0 and player.combat.gather_action == "", "walking away stops it")
	player.input.move = Vector2.ZERO
	player.global_position = node.global_position + Vector3(0, 0.1, 1.0)
	await physics(15)
	var before := int(world.inventory.materials.get("ore_1", 0))
	await create_timer(spot.type.gather_time + 0.5).timeout
	Input.action_release("interact")
	await physics(2)
	var copper := int(world.inventory.materials.get("ore_1", 0)) - before
	check(copper >= 2 and copper <= 3, "holding long enough gives copper (%d)" % copper)
	check(node.gathered and world.progress.is_gathered("test", Time.get_unix_time_from_system()), "and the rock is bare")
	check(not prompt.visible, "a bare rock gives nothing more")
	check(player.visual.tool == "", "the tool is put away")
	world.save_progress()
	var saved: WorldProgress = game.saves.load_progress(game.world_id, game.character_id)
	check(saved.gathered.has("test"), "gathered spots are saved")
	var character: Dictionary = game.saves.load_character(game.character_id)
	check(int(Inventory.for_character(loot, combat, character).materials.get("ore_1", 0)) >= copper, "and so is the copper")
	world.progress.set_gathered("test", Time.get_unix_time_from_system() - 1.0)
	gathering.update()
	check(not node.gathered, "it grows back after a while")

	# a hare runs away and leaves leather
	var hare: EnemyType = load("res://data/enemies/hare.tres")
	var h: Enemy = world.animals.spawn_enemy(hare, 1, player.global_position + Vector3(3.0, 0, 0))
	var start_d := h.global_position.distance_to(player.global_position)
	await create_timer(1.0).timeout
	check(h.state == Enemy.State.FLEE and h.global_position.distance_to(player.global_position) > start_d + 1.5,
		"a hare runs away from the player")
	var leather := int(world.inventory.materials.get("leather_1", 0))
	h.global_position = player.global_position + Vector3(0.8, 0, 0)
	h.take_hit(1000.0, false, player.global_position)
	await physics(4)
	check(int(world.inventory.materials.get("leather_1", 0)) > leather, "a caught hare leaves thin leather")

	# a goblin camp: stabbers and throwers
	var goblin: EnemyType = load("res://data/enemies/goblin.tres")
	var camp := EnemyCamps.Camp.new()
	camp.cell = Vector2i(999, 999)
	camp.column = Vector2i(floori(player.global_position.x / bs), floori(player.global_position.z / bs) - 40)
	camp.type = goblin
	camp.level = 1
	camp.count = 4
	world.spawner._spawn_camp(camp)
	var ids := {}
	for e in world.spawner.enemies():
		ids[e.type.id] = int(ids.get(e.type.id, 0)) + 1
	check(ids.get("goblin", 0) == 2 and ids.get("goblin_thrower", 0) == 2, "a camp of stabbers and throwers %s" % str(ids))
	world.spawner.clear_all()
	await physics(2)

	# a spear thrown from afar
	var thrower: EnemyType = load("res://data/enemies/goblin_thrower.tres")
	player.visual.rotation.y = 0.0
	var t: Enemy = world.spawner.spawn_enemy(thrower, 1, player.global_position + Vector3(0, 0, -8.0))
	var health := player.combat.vitals.health
	var spears: Array[Node] = []
	var watch := func(n: Node) -> void:
		if n is Projectile:
			spears.append(n)
	node_added.connect(watch)
	for i in 400:
		await physics_frame
		if player.combat.vitals.health < health:
			break
	node_added.disconnect(watch)
	check(spears.size() >= 1, "a thrower throws a spear")
	check(player.combat.vitals.health < health, "which hurts")
	check(t.global_position.distance_to(player.global_position) > 4.0, "from afar")
	world.spawner.clear_all()
	remove_tree("user://test_saves")


func physics(count: int) -> void:
	for i in count:
		await physics_frame
