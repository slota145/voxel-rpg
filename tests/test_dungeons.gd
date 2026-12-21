extends "res://tests/test_base.gd"
## Dungeons (GDD 5.3): the kobold mine's entrance in meadow regions (yard, hill, rock face, guards), the inside put
## together from the seed (rooms, tunnels, enemies, chests, a mimic, the boss), its meshes, chests' loot, the reset
## after a while of play, and going in and out in the world with the chief's fight.

var loot: LootConfig = load("res://data/loot/default.tres")
var combat: CombatConfig = load("res://data/combat/default.tres")
var mine: DungeonType = load("res://data/dungeons/kobold_mine.tres")
var world: Node
var player: Player


func run() -> void:
	_test_data()
	_test_sites()
	_test_layout()
	_test_mesh()
	_test_progress()
	_test_chest_loot()
	await _test_world()


func _test_data() -> void:
	check(mine.boss != null and mine.boss.id == "kobold_chief", "the mine's boss is the Dynamite Chief")
	check(mine.mimic != null and mine.mimic.model == "mimic", "the mine has a mimic")
	var kinds := {}
	for e in mine.enemies:
		kinds[e.id] = e.model
	check(kinds.get("kobold_miner") == "kobold" and kinds.get("kobold_slinger") == "kobold", "kobold miners and slingers live in it")
	check(mine.enemies.filter(func(e: EnemyType) -> bool: return e.projectile == "stone").size() > 0, "slingers shoot stones")
	var meadow: Biome = load("res://data/biomes/meadow.tres")
	check(meadow.dungeons.has(mine), "meadows have kobold mines")
	for key in ["DUNGEON_KOBOLD_MINE", "ENEMY_KOBOLD_MINER", "ENEMY_KOBOLD_SLINGER", "ENEMY_KOBOLD_CHIEF", "ENEMY_MIMIC",
			"ENTER_BUTTON_PC", "OPEN_BUTTON_TOUCH", "LEAVE_BUTTON_PC", "CLIMB_BUTTON_TOUCH"]:
		check(TranslationServer.translate(key) != key, "translated: " + key)


func _test_sites() -> void:
	var gen := TerrainGenerator.new(42)
	var found: Array[RegionPlaces.DungeonSite] = []
	var meadow_regions := 0
	for z in range(-2, 3):
		for x in range(-2, 3):
			var id := Vector2i(x, z)
			var s := gen.places.sites(gen, id)
			var biome := gen.regions.biome_of(id)
			if biome.id == "meadow":
				meadow_regions += 1
			else:
				check(s.dungeons.is_empty(), "no mine in a %s region" % biome.id)
			for site in s.dungeons:
				if site.type == mine:
					found.append(site)
	check(meadow_regions > 0 and found.size() > 0, "meadow regions have mines (%d of %d)" % [found.size(), meadow_regions])
	if found.is_empty():
		return
	var site := found[0]
	check(site.type == mine and site.id.ends_with("_d"), "a site knows its kind and id")
	check(gen.places.dungeon_by_id(gen, site.id) == site, "found again by its id")
	check(site.level >= 1, "a mine has a level")
	check(gen.height_at(site.yard.x, site.yard.y) == site.height, "the yard is flat")
	check(gen.height_at(site.door().x, site.door().y) == site.height, "the ground in front of the door is the yard's")
	check(gen.height_at(site.face().x, site.face().y) == site.height + RegionPlaces.HILL_HEIGHT, "the hill rises behind the face")
	var mix := gen.regions.mix_at(site.yard.x, site.yard.y)
	check(gen.places.ground_at(gen, mix.region, site.yard.x, site.yard.y) == "yard", "the yard is trodden earth")
	check(gen.places.keeps_clear(gen, mix.region, site.door()), "no trees grow at the door")
	var kinds := {}
	for prop in gen.places.sites(gen, site.region).props:
		if prop.dir == site.dir and Vector2(prop.column - site.yard).length() < 30.0:
			kinds[prop.kind] = true
	check(kinds.has("mine_entrance") and kinds.has("rails") and kinds.has("cart") and kinds.has("crane"),
		"the yard has the tunnel's frame, rails, a cart and a crane")
	var camps := EnemyCamps.new(gen, combat, Vector2i.ZERO)
	var guard := camps.guards_of(site)
	check(guard != null and guard.count == mine.guard_count and guard.level == site.level, "kobolds guard the entrance")
	var near := camps.camps_near(site.yard, 30.0)
	check(near.has(guard), "the guards' camp is found near the yard")
	var others := near.filter(func(c: EnemyCamps.Camp) -> bool: return c != guard and Vector2(c.column - site.yard).length() < 20.0)
	check(others.is_empty(), "no other camp in the yard")


func _test_layout() -> void:
	var a := DungeonLayout.new(mine, 1234)
	var b := DungeonLayout.new(mine, 1234)
	check(a.size == b.size and a.rooms.size() == b.rooms.size() and a.spawns.size() == b.spawns.size()
		and a.floor_heights == b.floor_heights, "the same seed gives the same dungeon")
	for seed_value in [1, 2, 3, 42, 777, 9001]:
		var l := DungeonLayout.new(mine, seed_value)
		var fights := l.rooms.filter(func(r: DungeonLayout.Room) -> bool: return r.kind == DungeonLayout.Kind.FIGHT).size()
		var bosses := l.rooms.filter(func(r: DungeonLayout.Room) -> bool: return r.kind == DungeonLayout.Kind.BOSS).size()
		check(l.rooms[0].kind == DungeonLayout.Kind.HALL and bosses == 1 and l.rooms[l.rooms.size() - 1].kind == DungeonLayout.Kind.BOSS,
			"seed %d: a hall first, the boss's room last" % seed_value)
		check(fights >= mine.rooms.x - 1 and fights <= mine.rooms.y, "seed %d: %d rooms between them" % [seed_value, fights])
		var reach := l.reachable()
		var all_in := reach.has(l.boss_cell) and reach.has(l.rope_cell) and reach.has(l.exit_cell) and reach.has(l.boss_chest.cell)
		for spawn in l.spawns:
			all_in = all_in and reach.has(spawn.cell)
		for chest in l.chests:
			all_in = all_in and reach.has(chest.cell)
		check(all_in, "seed %d: everyone, every chest, the boss and the ways out can be reached" % seed_value)
		check(not l.spawns.is_empty() and not l.chests.is_empty(), "seed %d: enemies and chests" % seed_value)
		check(l.chests.filter(func(c: DungeonLayout.Chest) -> bool: return c.mimic).size() <= 1, "seed %d: at most one mimic" % seed_value)
		var slingers_up := true
		for spawn in l.spawns:
			if spawn.type.attack == EnemyType.Attack.THROW and l.floor_at(spawn.cell) > 0:
				slingers_up = slingers_up and l.floor_at(spawn.cell) == DungeonLayout.CRATE_HEIGHT
		check(slingers_up, "seed %d: slingers stand on crates" % seed_value)
	var l := DungeonLayout.new(mine, 42)
	l.origin = Vector3(10, -300, 20)
	var at := l.world_at(l.start)
	check(is_equal_approx(l.ground_y(at), -300.0) and l.cell_at(at) == l.start, "the floor is at the dungeon's depth")
	check(l.ground_y(l.origin + Vector3(0.1, 0, 0.1)) > -270.0, "rock reads as high ground (walls)")


func _test_mesh() -> void:
	var l := DungeonLayout.new(mine, 42)
	var pieces := DungeonMesher.build(l)
	check(pieces.size() == l.rooms.size() + l.tunnels.size(), "one mesh piece per room and tunnel")
	var lights := 0
	var solid := true
	for p in pieces:
		lights += (p.lights as Array).size()
		solid = solid and not (p.faces as PackedVector3Array).is_empty()
	check(solid, "every piece collides")
	check(lights >= l.rooms.size(), "lanterns light the rooms (%d lights)" % lights)


func _test_progress() -> void:
	var p := WorldProgress.new()
	var state := p.dungeon_state("1_2_d", 1800.0)
	check(not state["cleared"] and (state["opened"] as Array).is_empty(), "a new dungeon is untouched")
	p.add_play_time(100.0)
	p.mark_chest_opened("1_2_d", "c0")
	p.add_play_time(500.0)
	p.mark_dungeon_cleared("1_2_d")
	state = p.dungeon_state("1_2_d", 1800.0)
	check(state["cleared"] and (state["opened"] as Array).has("c0"), "cleared and an opened chest are remembered")
	var back := WorldProgress.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(is_equal_approx(back.play_time, 600.0) and back.dungeon_state("1_2_d", 1800.0)["cleared"], "saved and read back")
	back.add_play_time(1400.0)
	state = back.dungeon_state("1_2_d", 1800.0)
	check(state["cleared"] and not (state["opened"] as Array).has("c0"), "the chest comes back first (opened earlier)")
	back.add_play_time(500.0)
	check(not back.dungeon_state("1_2_d", 1800.0)["cleared"], "after a while of play the dungeon comes back")


func _test_chest_loot() -> void:
	var roller := LootRoller.new(loot, combat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok := true
	var enchants := 0
	for i in 200:
		var got := roller.chest(5, 2, 2, 0.4, rng)
		var items: Array = got["items"]
		ok = ok and items.size() == 2 and loot.rarities.find((items[0] as Item).rarity) >= 2 and (items[0] as Item).level == 5
		if got["enchant"]:
			enchants += 1
	check(ok, "the boss's chest gives two items, the first at least rare")
	check(enchants > 50 and enchants < 120, "and an enchant about 40%% of the time (%d of 200)" % enchants)
	# the mine favours its sets: half of its enchants come from them, the other half from any set
	var mine: DungeonType = load("res://data/dungeons/kobold_mine.tres")
	check(mine.enchant_sets == ["earth", "fire", "steel"] and is_equal_approx(mine.set_share, 0.5),
		"the Kobold Mine favours Earth, Fire and Steel")
	var in_sets := 0
	var plain := 0
	for i in 2000:
		if roller.pick_enchant(rng, mine.enchant_sets, mine.set_share).set_id in mine.enchant_sets:
			in_sets += 1
		if roller.pick_enchant(rng).set_id in mine.enchant_sets:
			plain += 1
	var share := 0.0
	for e: Enchant in loot.enchants:
		share += float(e.set_id in mine.enchant_sets) / loot.enchants.size()
	var expected := 0.5 + 0.5 * share
	check(absf(in_sets / 2000.0 - expected) < 0.05 and absf(plain / 2000.0 - share) < 0.05,
		"so its enchants are from them more often (%d vs %d of 2000)" % [in_sets, plain])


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
	var site: RegionPlaces.DungeonSite = null
	var home := gen.regions.region_at(world.player_column().x, world.player_column().y)
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			for s in gen.places.sites(gen, home + Vector2i(dx, dz)).dungeons:
				if s.type == mine and (site == null or Vector2(s.yard).length() < Vector2(site.yard).length()):
					site = s
	check(site != null, "a mine near the start")
	if site == null:
		return
	# the door
	var bs := gen.config.block_size
	var door := site.door()
	player.global_position = Vector3((door.x + 0.5) * bs, gen.height_at(door.x, door.y) * bs + 0.05, (door.y + 0.5) * bs)
	check(world.near_dungeon_door() == site, "standing at the door")
	await wait_frames(3)
	var prompt: GatherPrompt = world.get_node("%GatherPrompt")
	check(prompt.visible and prompt.action == "ENTER", "the prompt says Enter")
	prompt.button.pressed.emit()
	await wait_frames(3)
	var d: Dungeon = world.dungeon
	check(d != null and player.dungeon == d.layout, "pressing it takes the player inside")
	if d == null:
		return
	check(not world.get_node("%Terrain").visible and not world.get_node("%Sun").visible, "the surface is hidden underground")
	check(absf(player.global_position.y - Dungeon.DEPTH) < 1.0, "the player stands in the hall, deep below")
	check(d.enemies().size() == d.layout.spawns.size() + 1 and d.boss is DynamiteChief, "the kobolds and their chief are there")
	for i in 30:
		await physics_frame
	check(absf(player.global_position.y - d.layout.ground_y(player.global_position)) < 0.3, "the player stands on the dungeon's floor")
	var walker: Enemy = d.enemies()[0]
	check(absf(walker.global_position.y - d.layout.ground_y(walker.global_position)) < 0.3, "kobolds stand on it too")
	check(d.interaction_at(player.global_position).is_empty() or d.interaction_at(player.global_position)["kind"] == "exit",
		"the hall: nothing but the way out to use")
	check(d.interaction_at(d.layout.world_at(d.layout.exit_cell))["kind"] == "exit", "the way out can be used")
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	# an ordinary chest
	var chest: DungeonChest = d.chests[0]
	chest.mimic = false
	var bags_before: int = world.loot_bags().size()
	var mats_before: int = 0
	for m: int in world.inventory.materials.values():
		mats_before += m
	var chest_id := chest.info.id
	player.global_position = chest.global_position + Vector3(chest.info.facing.x, 0, chest.info.facing.y) * 2.2
	await wait_frames(2)
	check(prompt.visible and prompt.action == "OPEN", "by a chest the prompt says Open")
	world.use_interaction()
	await wait_frames(2)
	var mats_after: int = 0
	for m: int in world.inventory.materials.values():
		mats_after += m
	# the bag may be picked up at once, since the player stands next to it
	check(chest.is_open and (world.loot_bags().size() > bags_before or mats_after > mats_before), "the chest opens and leaves a bag")
	check(world.progress.dungeon_state(site.id, mine.reset_time)["opened"].has(chest.info.id), "the opened chest is remembered")
	# a mimic
	var fake := DungeonLayout.Chest.new()
	fake.id = "test_mimic"
	fake.cell = d.layout.start + Vector2i(0, -4)
	fake.mimic = true
	var mimic_chest := DungeonChest.new()
	d.add_child(mimic_chest)
	mimic_chest.position = d.layout.world_at(fake.cell)
	mimic_chest.setup(fake, false)
	d.chests.append(mimic_chest)
	var count := d.enemies().size()
	d.open_chest(mimic_chest)
	await wait_frames(2)
	var mimics := d.enemies().filter(func(e: Enemy) -> bool: return e.type.id == "mimic")
	check(mimics.size() == 1 and d.enemies().size() == count + 1, "opening a mimic wakes it up")
	var bags: int = world.loot_bags().size()
	(mimics[0] as Enemy).take_hit(99999.0, true, player.global_position)
	await wait_frames(2)
	check(world.loot_bags().size() > bags, "a fallen mimic leaves its treasure")
	check(world.progress.dungeon_state(site.id, mine.reset_time)["opened"].has("test_mimic"), "the mimic counts as an opened chest")
	# the chief
	var chief: DynamiteChief = d.boss
	chief.process_mode = Node.PROCESS_MODE_INHERIT
	player.combat.vitals.heal_full()
	count = d.enemies().size()
	chief.take_hit(chief.vitals.max_health * 0.4, false, player.global_position)
	await wait_frames(2)
	check(chief.phase == 2 and d.enemies().size() == count + 3, "hurt, the chief calls three kobolds")
	chief.take_hit(chief.vitals.max_health * 0.3, false, player.global_position)
	await wait_frames(2)
	check(chief.phase == 3, "and more below a third of his health")
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	# his dynamite
	chief.process_mode = Node.PROCESS_MODE_INHERIT
	player.global_position = chief.global_position + Vector3(0, 0, 6.0)
	chief.state = Enemy.State.CHASE
	chief._cooldown = 0.0
	for i in 200:
		await physics_frame
		player.combat.vitals.heal_full()
		if chief.state == Enemy.State.WINDUP:
			break
	check(chief.state == Enemy.State.WINDUP and chief._plan == "dynamite" and chief._marks.size() == 2 + chief.phase,
		"from afar he throws dynamite: a circle per stick")
	chief.take_hit(99999.0, true, player.global_position)
	await wait_frames(3)
	check(d.cleared and d.boss_chest != null and world.progress.dungeon_state(site.id, mine.reset_time)["cleared"],
		"the chief falls: the dungeon is cleared, his chest appears")
	player.global_position = d.boss_chest.global_position + Vector3(d.layout.boss_chest.facing.x, 0, d.layout.boss_chest.facing.y) * 1.4
	check(d.interaction_at(player.global_position).get("chest") == d.boss_chest, "his chest can be opened")
	player.global_position = d.layout.world_at(d.layout.rope_cell)
	await wait_frames(2)
	check(prompt.visible and prompt.action == "CLIMB", "the rope takes the player up")
	world.use_interaction()
	await wait_frames(2)
	check(world.dungeon == null and player.dungeon == null and world.get_node("%Terrain").visible, "back on the surface")
	check(Vector2(world.player_column() - site.door()).length() < 6.0, "in front of the mine's door")
	# going in again soon: cleared, the chest still open
	world.enter_dungeon(site)
	await wait_frames(2)
	d = world.dungeon
	check(d.cleared and d.enemies().is_empty(), "soon after, the dungeon is still empty")
	var still_open := d.chests.filter(func(ch: DungeonChest) -> bool: return ch.info.id == chest_id and ch.is_open)
	check(still_open.size() == 1, "and the chest stays open")
	world.leave_dungeon()
	world.progress.add_play_time(mine.reset_time + 1.0)
	world.enter_dungeon(site)
	await wait_frames(2)
	d = world.dungeon
	check(not d.cleared and d.enemies().size() == d.layout.spawns.size() + 1, "after a while of play it is full again")
	world.leave_dungeon()
	await wait_frames(2)
