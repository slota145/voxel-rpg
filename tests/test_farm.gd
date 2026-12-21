extends "res://tests/test_base.gd"
## The Bug Farm (GDD 5.3): its data, the farm in meadow regions (flat ground, fields, barn, lane), who lives in
## its fields and where its chests stand, worms under the ground (can't be hit), the beetles' shells, and the run
## in the world: fields cleared, the Great Worm, the barn falling, the reward and the farm coming back.

var loot: LootConfig = load("res://data/loot/default.tres")
var combat: CombatConfig = load("res://data/combat/default.tres")
var farm_type: DungeonType = load("res://data/dungeons/bug_farm.tres")
var world: Node
var player: Player


func run() -> void:
	_test_data()
	var gen := TerrainGenerator.new(42)
	var site := _find_farm(gen)
	check(site != null, "meadows have bug farms")
	if site:
		_test_site(gen, site)
		_test_layout(site)
	_test_set_weighting()
	await _test_world()


func _test_data() -> void:
	check(farm_type.surface and farm_type.boss != null and farm_type.boss.id == "great_worm", "the farm lies on the surface; its boss is the Great Worm")
	var ids := {}
	for e in farm_type.enemies:
		ids[e.id] = true
	check(ids.has("worm") and ids.has("armored_beetle"), "worms and armoured beetles live on it")
	check(farm_type.minions.size() == 1 and farm_type.minions[0].id == "larva", "the boss lets out larvae")
	check(farm_type.mimic != null and farm_type.chest_material == "herb", "a mimic may hide among its chests; they give herbs")
	var worm: EnemyType = load("res://data/enemies/worm.tres")
	var beetle: EnemyType = load("res://data/enemies/armored_beetle.tres")
	check(worm.behaviour == "burrow" and worm.burrow_speed > 0.0 and worm.surface_time > 0.0, "worms burrow")
	check(beetle.front_armor > 0.5 and beetle.attack == EnemyType.Attack.CHARGE, "beetles charge, shells in front")
	check(EnemyKinds.make(worm) is Burrower and EnemyKinds.make(farm_type.boss) is GreatWorm
		and not (EnemyKinds.make(beetle) is Burrower), "each kind gets its own behaviour")
	var meadow: Biome = load("res://data/biomes/meadow.tres")
	check(meadow.dungeons.has(farm_type), "meadows have bug farms")
	for key in ["DUNGEON_BUG_FARM", "FARM_FIELD_CLEARED", "FARM_GROUND_SHAKES", "ENEMY_WORM", "ENEMY_BEETLE",
			"ENEMY_LARVA", "ENEMY_GREAT_WORM", "ENEMY_ARMOR"]:
		check(TranslationServer.translate(key) != key, "translated: " + key)


func _find_farm(gen: TerrainGenerator) -> RegionPlaces.DungeonSite:
	var best: RegionPlaces.DungeonSite = null
	for z in range(-3, 4):
		for x in range(-3, 4):
			for s in gen.places.sites(gen, Vector2i(x, z)).dungeons:
				if s.is_surface() and (best == null or Vector2(s.yard).length() < Vector2(best.yard).length()):
					best = s
	return best


func _test_site(gen: TerrainGenerator, site: RegionPlaces.DungeonSite) -> void:
	check(site.type == farm_type and site.radius() == RegionPlaces.FARM_RADIUS, "a farm knows its kind and size")
	check(gen.places.dungeon_by_id(gen, site.id) == site, "found again by its id")
	check(site.fields.size() == 8 and site.barn.has_area(), "eight fields and a barn")
	var sides := {}
	var mid := Vector2(site.barn.get_center())
	for f in site.fields:
		var to := Vector2(f.get_center()) - mid
		sides[Vector2i(signi(roundi(to.x / 10.0)), signi(roundi(to.y / 10.0)))] = true
	check(sides.size() == 8, "the fields lie all around the barn")
	var big := true
	for f in site.fields:
		big = big and f.get_area() >= 250
	check(big, "big fields")
	var flat := true
	for a in 16:
		var p := Vector2(site.yard) + Vector2.from_angle(TAU * a / 16.0) * (RegionPlaces.FARM_RADIUS - 2)
		flat = flat and gen.height_at(int(p.x), int(p.y)) == site.height
	for field in site.fields:
		flat = flat and gen.height_at(field.get_center().x, field.get_center().y) == site.height
	check(flat, "the farm's ground is flat")
	var region := gen.regions.mix_at(site.yard.x, site.yard.y).region
	var c := site.fields[0].get_center()
	check(gen.places.ground_at(gen, region, c.x, c.y) == "garden", "fields are tilled earth")
	var b := site.barn.get_center()
	check(gen.places.ground_at(gen, region, b.x, b.y) == "yard", "the barn stands on trodden earth")
	var path := site.at(-14, 0)
	var side_path := site.at(0, -13)
	check(gen.places.ground_at(gen, region, path.x, path.y) == "path" and gen.places.ground_at(gen, region, side_path.x, side_path.y) == "path",
		"paths run between the fields")
	check(gen.places.keeps_clear(gen, region, c) and gen.places.keeps_clear(gen, region, site.door()), "no trees on the farm")
	var kinds := {}
	for prop in gen.places.sites(gen, site.region).props:
		if Vector2(prop.column - site.yard).length() < RegionPlaces.FARM_RADIUS:
			kinds[prop.kind] = int(kinds.get(prop.kind, 0)) + 1
	check(kinds.get("field_fence", 0) == 8 and kinds.get("crops", 0) == 8, "the fields are fenced and full of crops")
	check(kinds.has("hay") and kinds.has("scarecrow") and kinds.has("farm_cart"), "haystacks, scarecrows and a cart")
	for f in site.fields:
		check(not f.intersects(site.barn), "a field doesn't cover the barn")
	# no mine yard or village overlaps the farm
	var s := gen.places.sites(gen, site.region)
	for other in s.dungeons:
		if other != site:
			check(Vector2(other.yard - site.yard).length() > site.radius() + other.radius(), "another dungeon keeps away")
	if s.has_capital():
		check(Vector2(s.capital - site.yard).length() > site.radius() + gen.places.config.village_radius, "the village keeps away")


func _test_layout(site: RegionPlaces.DungeonSite) -> void:
	var a := FarmLayout.new(site, 99)
	var b := FarmLayout.new(site, 99)
	check(a.spawns.size() == b.spawns.size() and a.chests.size() == b.chests.size(), "the same seed gives the same farm")
	for seed_value in [1, 2, 3, 42, 777, 9001]:
		var l := FarmLayout.new(site, seed_value)
		var in_fields := true
		for spawn in l.spawns:
			in_fields = in_fields and site.fields[spawn.field].has_point(spawn.column)
		check(in_fields, "seed %d: bugs start in their fields" % seed_value)
		var every := true
		for f in site.fields.size():
			var n := l.field_count(f)
			every = every and n >= farm_type.room_enemies.x and n <= farm_type.room_enemies.y
		check(every, "seed %d: every field has %d-%d bugs" % [seed_value, farm_type.room_enemies.x, farm_type.room_enemies.y])
		check(not l.chests.is_empty() and l.chests.filter(func(ch: DungeonLayout.Chest) -> bool: return ch.mimic).size() <= 1,
			"seed %d: chests, at most one mimic" % seed_value)
		var placed := true
		for ch in l.chests:
			placed = placed and (ch.room < 0 or site.fields[ch.room].has_point(ch.cell))
		check(placed, "seed %d: field chests stand in their fields" % seed_value)
		var ids := {}
		for ch in l.chests:
			ids[ch.id] = true
		check(ids.size() == l.chests.size(), "seed %d: chests have their own ids" % seed_value)
		check(l.boss_column == site.door() and not site.barn.has_point(l.boss_chest.cell), "seed %d: the boss comes up in front of the barn; its chest in front of the barn" % seed_value)


func _test_set_weighting() -> void:
	check(farm_type.enchant_sets == ["nature", "earth", "blood"] and is_equal_approx(farm_type.set_share, 0.5),
		"the farm favours Nature, Earth and Blood")
	var roller := LootRoller.new(loot, combat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var in_sets := 0
	for i in 2000:
		if roller.pick_enchant(rng, farm_type.enchant_sets, farm_type.set_share).set_id in farm_type.enchant_sets:
			in_sets += 1
	var share := 0.0
	for e: Enchant in loot.enchants:
		share += float(e.set_id in farm_type.enchant_sets) / loot.enchants.size()
	check(absf(in_sets / 2000.0 - (0.5 + 0.5 * share)) < 0.05, "so its enchants come from them more often (%d of 2000)" % in_sets)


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
	var gen: TerrainGenerator = world.generator
	var site := _find_farm(gen)
	if site == null:
		return
	var bs := gen.config.block_size
	var lane := site.at(-6, 0)
	player.global_position = Vector3((lane.x + 0.5) * bs, site.height * bs + 0.05, (lane.y + 0.5) * bs)
	world._update_farm(lane)
	await wait_frames(3)
	var farm: Farm = world.farm
	check(farm != null and farm.site == site, "coming near, the farm comes to life")
	if farm == null:
		return
	check(farm.has_player() and farm.announced, "standing on it, the player is told its name")
	check(farm.barn != null and not farm.barn.wrecked, "the barn stands whole")
	var bugs: Array[Enemy] = []
	for e in farm.get_children():
		if e is Enemy:
			bugs.append(e)
	check(bugs.size() == farm.farm_layout.spawns.size(), "a bug for every spawn")
	# a worm under the ground can't be targeted
	var worm: Burrower = null
	for e in bugs:
		if e is Burrower:
			worm = e
	check(worm != null, "worms among them")
	if worm:
		check(not worm.is_up() and not worm.is_in_group(Enemy.GROUP) and worm.collision_layer == 0,
			"under the ground a worm can't be targeted or hit")
		check(not player.combat.enemies().has(worm), "the player's attacks don't find it")
		worm.burst_at(worm.global_position, 0.1)
		for i in 40:
			await physics_frame
			if worm.dig == Burrower.Dig.UP:
				break
		check(worm.is_up() and worm.is_in_group(Enemy.GROUP) and player.combat.enemies().has(worm), "up, it can be hit")
	# a beetle's shell stops blows from the front
	var beetle: Enemy = null
	for e in bugs:
		if e.type.id == "armored_beetle":
			beetle = e
	if beetle:
		beetle.process_mode = Node.PROCESS_MODE_DISABLED
		var front := beetle.global_position - beetle.global_basis.z * 2.0
		var back := beetle.global_position + beetle.global_basis.z * 2.0
		var hp := beetle.vitals.health
		beetle.take_hit(10.0, false, front)
		var front_loss := hp - beetle.vitals.health
		hp = beetle.vitals.health
		beetle.take_hit(10.0, false, back)
		var back_loss := hp - beetle.vitals.health
		check(front_loss < back_loss * 0.5, "a beetle's shell stops most of a blow from the front (%.1f vs %.1f)" % [front_loss, back_loss])
	for e in bugs:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	# clearing the fields
	var shown: Array = []
	farm.field_cleared.connect(func(done: int, total: int) -> void: shown.append([done, total]))
	for e in bugs:
		if not e.is_dead():
			e.take_hit(99999.0, true, e.global_position + Vector3(0, 0, 1))
	await wait_frames(2)
	check(shown.size() == 8 and shown[7] == [8, 8] and farm.fields_done == 8, "each field is cleared in turn")
	check(farm.boss == null and farm._quake_t > 0.0, "the boss waits while the ground shakes")
	farm._quake_t = 0.05
	var appeared: Array = []
	farm.boss_appeared.connect(func(e: Enemy) -> void: appeared.append(e))
	for i in 240:
		await process_frame
		if farm.boss:
			break
	var boss := farm.boss as GreatWorm
	check(boss != null and appeared.size() == 1, "then the Great Worm comes up")
	if boss == null:
		return
	check(world._hud.boss == boss, "its health bar shows")
	# hurt to half it goes for the barn
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	player.combat.vitals.heal_full()
	for i in 120:
		await physics_frame
		if boss.is_up():
			break
	var before := farm.enemies().size()
	boss.take_hit(boss.vitals.max_health * 0.55, false, player.global_position)
	check(boss.phase == 2, "at half health it rages")
	for i in 600:
		await physics_frame
		player.combat.vitals.heal_full()
		if farm.barn.wrecked:
			break
	check(farm.barn.wrecked, "it bursts up through the barn, which falls to a ruin")
	await wait_frames(2)
	var larvae := farm.enemies().filter(func(e: Enemy) -> bool: return e.type.id == "larva")
	check(larvae.size() >= Farm.BARN_LARVAE and farm.enemies().size() > before, "larvae crawl out of the barn")
	for e in larvae:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	boss.take_hit(99999.0, true, player.global_position)
	await wait_frames(3)
	check(farm.cleared and farm.boss_chest != null and world.progress.dungeon_state(site.id, farm_type.reset_time)["cleared"],
		"the worm falls: the farm is cleared and its chest appears")
	player.global_position = farm.boss_chest.global_position - Vector3(site.dir.x, 0, site.dir.y) * 1.4
	await wait_frames(2)
	var prompt: GatherPrompt = world.get_node("%GatherPrompt")
	check(prompt.visible and prompt.action == "OPEN", "by its chest the prompt says Open")
	var bags: int = world.loot_bags().size()
	var mats := 0
	for m: int in world.inventory.materials.values():
		mats += m
	world.use_interaction()
	await wait_frames(2)
	var mats_after := 0
	for m: int in world.inventory.materials.values():
		mats_after += m
	check(farm.boss_chest.is_open and (world.loot_bags().size() > bags or mats_after > mats), "the chest opens and leaves a bag")
	check(world.progress.dungeon_state(site.id, farm_type.reset_time)["opened"].has("boss"), "the opened chest is remembered")
	# coming back soon: still a ruin, no bugs
	world._close_farm()
	world._update_farm(lane)
	await wait_frames(2)
	farm = world.farm
	check(farm.cleared and farm.barn.wrecked and farm.enemies().is_empty() and farm.boss_chest.is_open,
		"soon after the barn is still a ruin and the farm empty")
	# after a while of play everything is back
	world._close_farm()
	world.progress.add_play_time(farm_type.reset_time + 1.0)
	world._update_farm(lane)
	await wait_frames(2)
	farm = world.farm
	check(not farm.cleared and not farm.barn.wrecked and farm.enemies().size() == farm.farm_layout.spawns.size(),
		"after a while of play the barn is whole and the bugs are back")
	world._close_farm()
	await wait_frames(2)

