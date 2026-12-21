extends "res://tests/test_base.gd"
## The Graveyard Necropolis (GDD 5.3): its data, the graveyard in meadow regions (wall, graves, crypt, guards:
## ghouls in graves and archers behind headstones), the necropolis inside (stone rooms, pillars, sarcophagi),
## the shield skeleton's guard, the ghoul rising, and in the world going down and the Bone Colossus falling apart
## and coming back together.

var loot: LootConfig = load("res://data/loot/default.tres")
var combat: CombatConfig = load("res://data/combat/default.tres")
var necro: DungeonType = load("res://data/dungeons/necropolis.tres")
var world: Node
var player: Player


func run() -> void:
	_test_data()
	var gen := TerrainGenerator.new(42)
	var site := _find(gen)
	check(site != null, "meadows have graveyards")
	if site:
		_test_site(gen, site)
	_test_layout()
	_test_set_weighting()
	await _test_world()


func _test_data() -> void:
	check(not necro.surface and necro.style == "crypt" and necro.boss.id == "bone_colossus", "a necropolis under ground, its boss the Bone Colossus")
	var ids := {}
	for e in necro.enemies:
		ids[e.id] = true
	check(ids.has("skeleton_shield") and ids.has("skeleton_archer") and ids.has("ghoul"), "shield skeletons, archers and ghouls")
	check(necro.minions.size() == 1 and necro.minions[0].id == "bone_shard", "the Colossus falls apart into shards")
	check(EnemyKinds.make(necro.enemies[0]) is ShieldSkeleton and EnemyKinds.make(load("res://data/enemies/ghoul.tres")) is Ghoul
		and EnemyKinds.make(necro.boss) is BoneColossus, "each kind gets its own behaviour")
	var archer: EnemyType = load("res://data/enemies/skeleton_archer.tres")
	check(archer.projectile == "arrow" and archer.keep_away > 0.0, "archers shoot arrows from afar")
	var meadow: Biome = load("res://data/biomes/meadow.tres")
	check(meadow.dungeons.has(necro), "meadows have graveyards")
	for key in ["DUNGEON_NECROPOLIS", "ENEMY_SKELETON_SHIELD", "ENEMY_SKELETON_ARCHER", "ENEMY_GHOUL", "ENEMY_BONE_COLOSSUS",
			"ENEMY_BONE_SHARD", "ENEMY_BLOCKED", "ENEMY_GUARD_BROKEN", "ENEMY_STUNNED"]:
		check(TranslationServer.translate(key) != key, "translated: " + key)


func _find(gen: TerrainGenerator) -> RegionPlaces.DungeonSite:
	var best: RegionPlaces.DungeonSite = null
	for z in range(-4, 5):
		for x in range(-4, 5):
			for s in gen.places.sites(gen, Vector2i(x, z)).dungeons:
				if s.is_graveyard() and (best == null or Vector2(s.yard).length() < Vector2(best.yard).length()):
					best = s
	return best


func _test_site(gen: TerrainGenerator, site: RegionPlaces.DungeonSite) -> void:
	check(site.is_graveyard() and not site.is_mine() and site.radius() == RegionPlaces.GRAVEYARD_RADIUS, "a graveyard knows its kind")
	check(gen.places.dungeon_by_id(gen, site.id) == site, "found again by its id")
	var flat := true
	for a in 16:
		var p := Vector2(site.yard) + Vector2.from_angle(TAU * a / 16.0) * (RegionPlaces.GRAVEYARD_RADIUS - 2)
		flat = flat and gen.height_at(int(p.x), int(p.y)) == site.height
	check(flat, "the graveyard's ground is flat")
	check(gen.height_at(site.door().x, site.door().y) == site.height, "the ground in front of the crypt too")
	var region := gen.regions.mix_at(site.yard.x, site.yard.y).region
	var path := site.at(-10, 0)
	check(gen.places.ground_at(gen, region, path.x, path.y) == "path", "a path leads from the gate to the crypt")
	check(gen.places.keeps_clear(gen, region, site.door()) and gen.places.keeps_clear(gen, region, site.graves[0]), "no trees among the graves")
	var kinds := {}
	for prop in gen.places.sites(gen, site.region).props:
		if Vector2(prop.column - site.yard).length() < RegionPlaces.GRAVEYARD_RADIUS:
			kinds[prop.kind] = int(kinds.get(prop.kind, 0)) + 1
	check(kinds.get("graveyard_wall", 0) == 1 and kinds.get("crypt", 0) == 1, "a wall and the crypt")
	check(kinds.get("grave", 0) == site.graves.size() and site.graves.size() >= 20, "rows of graves (%d)" % site.graves.size())
	check(kinds.has("dead_tree") and kinds.has("grave_lamp"), "dead trees and lanterns")
	var ghouls := 0
	var archers := 0
	for i in site.guard_spots.size():
		if site.guard_kinds[i] == 0:
			ghouls += 1
			check(site.graves.has(site.guard_spots[i]), "a ghoul waits in a grave")
		else:
			archers += 1
	check(ghouls == 4 and archers == 2, "four ghouls and two archers guard it")
	var camps := EnemyCamps.new(gen, combat, Vector2i.ZERO)
	var guard := camps.guards_of(site)
	check(guard != null and guard.spots == site.guard_spots and guard.kinds.size() == guard.spots.size()
		and guard.kinds[guard.spots.size() - 1] != null, "the guards' camp puts each at its place")
	var c := gen.places.sites(gen, site.region)
	for other in c.dungeons:
		if other != site:
			check(Vector2(other.yard - site.yard).length() > site.radius() + other.radius(), "another dungeon keeps away")


func _test_layout() -> void:
	for seed_value in [1, 2, 3, 42, 777, 9001]:
		var l := DungeonLayout.new(necro, seed_value)
		check(l.is_crypt(), "seed %d: a crypt" % seed_value)
		var reach := l.reachable()
		var all_in := reach.has(l.boss_cell) and reach.has(l.rope_cell) and reach.has(l.exit_cell) and reach.has(l.boss_chest.cell)
		for spawn in l.spawns:
			all_in = all_in and reach.has(spawn.cell)
		for chest in l.chests:
			all_in = all_in and reach.has(chest.cell)
		check(all_in, "seed %d: everyone, every chest, the boss and the ways out can be reached" % seed_value)
		var kinds := {}
		for d in l.decos:
			kinds[d.kind] = int(kinds.get(d.kind, 0)) + 1
		check(kinds.get("pillar", 0) > 0 and kinds.get("tomb", 0) > 0, "seed %d: pillars and sarcophagi" % seed_value)
		check(not kinds.has("rails") and not kinds.has("cart") and not kinds.has("scaffold"), "seed %d: no rails or carts" % seed_value)
		check(l.chests.filter(func(c: DungeonLayout.Chest) -> bool: return c.mimic).size() <= 1, "seed %d: at most one mimic" % seed_value)
		var archers_up := true
		for spawn in l.spawns:
			if spawn.type.attack == EnemyType.Attack.THROW and l.floor_at(spawn.cell) > 0:
				archers_up = archers_up and l.floor_at(spawn.cell) == DungeonLayout.CRATE_HEIGHT
		check(archers_up, "seed %d: archers stand on stone platforms" % seed_value)
	var l := DungeonLayout.new(necro, 42)
	var pieces := DungeonMesher.build(l)
	var lights := 0
	for p in pieces:
		lights += (p.lights as Array).size()
	check(pieces.size() == l.rooms.size() + l.tunnels.size() and lights >= l.rooms.size(), "built: candles light the rooms (%d)" % lights)
	# the mine is still a mine
	var mine := DungeonLayout.new(load("res://data/dungeons/kobold_mine.tres"), 42)
	check(not mine.is_crypt() and mine.decos.any(func(d: DungeonLayout.Deco) -> bool: return d.kind == "rails"), "the mine keeps its rails")


func _test_set_weighting() -> void:
	check(necro.enchant_sets == ["light", "ice", "blood", "storm"] and is_equal_approx(necro.set_share, 0.5),
		"the graveyard favours Light, Ice, Blood and Storm")
	var roller := LootRoller.new(loot, combat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var in_sets := 0
	for i in 2000:
		if roller.pick_enchant(rng, necro.enchant_sets, necro.set_share).set_id in necro.enchant_sets:
			in_sets += 1
	var share := 0.0
	for e: Enchant in loot.enchants:
		share += float(e.set_id in necro.enchant_sets) / loot.enchants.size()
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
	var site := _find(gen)
	if site == null:
		return
	var bs := gen.config.block_size
	var door := site.door()
	player.global_position = Vector3((door.x + 0.5) * bs, site.height * bs + 0.05, (door.y + 0.5) * bs)
	await wait_frames(3)
	# the guards
	var camp: EnemyCamps.Camp = world.spawner.camps.guards_of(site)
	world.spawner._spawn_camp(camp)
	var guards: Array = world.spawner._camps[camp.cell]
	var ghoul: Ghoul = null
	for e: Enemy in guards:
		if e is Ghoul:
			ghoul = e
	check(guards.size() == 6 and ghoul != null, "the guards come out: ghouls among them")
	if ghoul:
		check(ghoul.buried and not ghoul.is_in_group(Enemy.GROUP) and not player.combat.enemies().has(ghoul), "a ghoul waits unseen in its grave")
		var hp := ghoul.vitals.health
		ghoul.take_hit(50.0, true, player.global_position)
		check(is_equal_approx(ghoul.vitals.health, hp), "and can't be hit there")
		player.global_position = ghoul.global_position + Vector3(2.0, 0.1, 0)
		for i in 90:
			await physics_frame
			if not ghoul.buried:
				break
		check(not ghoul.buried and ghoul.is_in_group(Enemy.GROUP), "passing by, the player wakes it: it claws its way up")
	world.spawner.clear_all()
	# a shield skeleton
	var shield_type: EnemyType = load("res://data/enemies/skeleton_shield.tres")
	var sk := EnemyKinds.make(shield_type) as ShieldSkeleton
	var at := Vector3((door.x + 6.5) * bs, site.height * bs, (door.y + 0.5) * bs)
	sk.setup(shield_type, 3, combat, gen, at)
	sk.target = player
	world.add_child(sk)
	sk.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_frames(1)
	sk.rotation.y = 0.0
	var front := sk.global_position - sk.global_basis.z * 2.0
	var back := sk.global_position + sk.global_basis.z * 2.0
	var hp0 := sk.vitals.health
	sk.take_hit(10.0, false, front)
	check(is_equal_approx(sk.vitals.health, hp0) and sk.guard() > 0.5, "its shield stops an ordinary blow from the front")
	sk.take_hit(10.0, false, back)
	check(sk.vitals.health < hp0, "from behind it has no defence")
	var hp1 := sk.vitals.health
	sk.take_hit(10.0, true, front)
	check(sk.vitals.health < hp1 and sk.guard() < 0.5 and sk.state == Enemy.State.STAGGER, "a heavy blow knocks its shield aside")
	sk._guard_down = 0.0
	sk._set_state(Enemy.State.STRIKE)
	player.global_position = front + Vector3(0, 0.1, 0)
	var look := sk.global_position - player.global_position
	player.visual.rotation.y = atan2(-look.x, -look.z)
	player.combat._set_state(PlayerCombat.State.BLOCK)
	player.combat._t = 0.0
	sk._hit_player()
	player.combat._set_state(PlayerCombat.State.READY)
	check(sk.state == Enemy.State.STAGGER and sk._t < 0.0 and sk.guard() < 0.5, "parrying its blow stuns it, guard down")
	sk.queue_free()
	# going down
	player.global_position = Vector3((door.x + 0.5) * bs, site.height * bs + 0.05, (door.y + 0.5) * bs)
	check(world.near_dungeon_door() == site, "in front of the crypt")
	await wait_frames(3)
	var prompt: GatherPrompt = world.get_node("%GatherPrompt")
	check(prompt.visible and prompt.action == "ENTER", "the prompt says Enter")
	world.enter_dungeon(site)
	await wait_frames(3)
	var d: Dungeon = world.dungeon
	check(d != null and d.layout.is_crypt() and d.boss is BoneColossus, "down in the necropolis, the Colossus waits")
	if d == null:
		return
	check(d.enemies().size() == d.layout.spawns.size() + 1, "the dead are there")
	for e in d.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var boss := d.boss as BoneColossus
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	player.global_position = boss.global_position + Vector3(0, 0, 5.0)
	player.combat.vitals.heal_full()
	var before := d.enemies().size()
	boss.take_hit(boss.vitals.max_health * 0.55, false, player.global_position)
	await wait_frames(2)
	check(boss.collapsed and boss.shards.size() == BoneColossus.SHARDS and d.enemies().size() == before + BoneColossus.SHARDS,
		"at half health it falls apart into four skeletons")
	check(not boss.is_in_group(Enemy.GROUP) and not player.combat.enemies().has(boss), "the pile can't be hit")
	var hp := boss.vitals.health
	boss.take_hit(100.0, true, player.global_position)
	check(is_equal_approx(boss.vitals.health, hp), "blows pass through it")
	for e in boss.shards:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	boss.shards[0].take_hit(99999.0, true, player.global_position)
	boss.shards[1].take_hit(99999.0, true, player.global_position)
	var survived: Array = []
	boss.reformed.connect(func(n: int) -> void: survived.append(n))
	boss._reform_t = 0.01
	await wait_frames(3)
	check(survived == [2] and not boss.collapsed and boss.is_in_group(Enemy.GROUP), "it comes back together from the two left")
	check(absf(boss.vitals.health - (hp + boss.vitals.max_health * BoneColossus.HEAL_PER_SHARD * 2)) < 1.0, "healed for each of them")
	boss.take_hit(boss.vitals.max_health * 0.2, false, player.global_position)
	check(not boss.collapsed and boss.phase == 2, "it falls apart only once")
	boss.take_hit(99999.0, true, player.global_position)
	await wait_frames(3)
	check(d.cleared and d.boss_chest != null and world.progress.dungeon_state(site.id, necro.reset_time)["cleared"],
		"the Colossus falls: the necropolis is cleared, its chest appears")
	world.leave_dungeon()
	await wait_frames(2)
	check(world.dungeon == null and Vector2(world.player_column() - site.door()).length() < 6.0, "back up in front of the crypt")
