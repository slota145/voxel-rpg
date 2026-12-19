extends "res://tests/test_base.gd"
## Fighting (GDD 6, 7): numbers and levels, enemy camps, and real fights in the world scene:
## the sword combo, heavy attack, roll, block, parry, attack warnings, experience, levelling up, dying.

var config: CombatConfig = load("res://data/combat/default.tres")
var world: Node
var player: Player
var results: Array[String] = []


func run() -> void:
	_test_numbers()
	_test_level()
	_test_vitals()
	_test_progress()
	_test_camps()
	await _test_world()


func _test_numbers() -> void:
	check(config.xp_to_next(2) > config.xp_to_next(1) and config.xp_to_next(30) > config.xp_to_next(29), "each level needs more experience")
	check(config.xp_to_next(60) > config.xp_to_next(59) * 4, "levels past the soft cap (60) come slowly")
	check(config.player_max_health(10) > config.player_max_health(1), "health grows with level")
	check(config.gap_factor(1, 30) == config.level_gap_min and config.gap_factor(30, 1) == config.level_gap_max, "the level gap multiplier has limits")
	var gloop: EnemyType = load("res://data/enemies/gloop.tres")
	var golem: EnemyType = load("res://data/enemies/golem.tres")
	check(config.kill_xp(golem, 5, 5) > config.kill_xp(gloop, 5, 5), "stronger kinds give more experience")
	check(config.kill_xp(gloop, 1, 20) < config.kill_xp(gloop, 1, 1), "much weaker enemies give less experience")
	check(config.kill_xp(gloop, 8, 5) > config.kill_xp(gloop, 8, 8), "stronger enemies give a bonus")
	var kills := ceili(config.xp_to_next(1) / float(config.kill_xp(gloop, 1, 1)))
	check(kills >= 4 and kills <= 15, "level 2 takes a handful of fights (%d gloops)" % kills)
	var hits := ceili(config.enemy_max_health(gloop, 1) / config.player_hit(10.0, 1, 1, 1.0))
	check(hits >= 3 and hits <= 6, "a gloop takes a few sword hits (%d)" % hits)
	var taken := ceili(config.player_max_health(1) / config.enemy_hit(golem, 1, 1))
	check(taken >= 3 and taken <= 8, "a boulderkin's slam is dangerous but not deadly (%d hits)" % taken)
	for path in ["gloop", "tusker", "golem"]:
		var t: EnemyType = load("res://data/enemies/%s.tres" % path)
		check(t.id == path and TranslationServer.get_translation_object("pl").get_message(t.name_key) != "", "enemy %s has data and a name" % path)


func _test_level() -> void:
	var l := CharacterLevel.new(config)
	check(l.level == 1 and l.xp == 0, "a new character is level 1")
	check(l.add_xp(config.xp_to_next(1) - 1) == 0 and l.level == 1, "not quite enough experience")
	check(l.add_xp(1) == 1 and l.level == 2 and l.xp == 0, "levels up")
	var gained := l.add_xp(config.xp_to_next(2) + config.xp_to_next(3) + 5)
	check(gained == 2 and l.level == 4 and l.xp == 5, "several levels at once keep the rest (%d, %d)" % [l.level, l.xp])
	var lost := l.lose_on_death()
	check(lost == 5 and l.xp == 0 and l.level == 4, "dying never takes a level")
	l.add_xp(config.xp_to_next(4) / 2)
	var before := l.xp
	lost = l.lose_on_death()
	check(lost == floori(config.xp_to_next(4) * config.death_xp_loss) and l.xp == before - lost, "dying takes 10% of a level")
	var data := {"id": "x", "level": 1}
	l.write_to(data)
	var back := CharacterLevel.from_character(config, data)
	check(back.level == l.level and back.xp == l.xp, "level and experience go into the save")
	check(CharacterLevel.from_character(config, {}).level == 1, "old saves without experience still load")


func _test_vitals() -> void:
	var v := Vitals.new(100.0, 50.0)
	v.stamina_regen = 10.0
	v.stamina_delay = 0.5
	v.health_regen = 0.1
	v.health_delay = 2.0
	check(v.damage(30.0) == 30.0 and v.health == 70.0, "damage")
	check(not v.spend(60.0) and v.stamina == 50.0, "no move without stamina")
	check(v.spend(20.0) and v.stamina == 30.0, "moves spend stamina")
	v.tick(0.4)
	check(v.stamina == 30.0, "stamina waits a moment")
	v.tick(0.5)
	check(v.stamina > 30.0, "then comes back")
	check(v.health == 70.0, "health does not come back right after a hit")
	v.tick(2.0)
	check(v.health > 70.0, "out of the fight health comes back")
	v.drain(500.0)
	check(v.stamina == 0.0, "a block can empty the stamina")
	check(v.damage(1000.0) < 1000.0 and v.is_dead() and v.health == 0.0, "death at zero health")
	v.heal_full()
	check(v.health == 100.0 and v.stamina == 50.0 and not v.is_dead(), "back to full")


func _test_progress() -> void:
	var p := WorldProgress.new()
	check(p.last_shrine == "", "no shrine to come back to at first")
	p.discover_shrine("1_2_3")
	check(p.last_shrine == "1_2_3", "a discovered shrine is the one to come back to")
	p.mark_saved()
	check(p.set_last_shrine("4_5_6") and p.is_dirty(), "visiting a shrine changes it")
	check(WorldProgress.from_dict(p.to_dict()).last_shrine == "4_5_6", "it is saved")


func _test_camps() -> void:
	var gen := TerrainGenerator.new(42)
	var start := gen.find_spawn()
	var camps := EnemyCamps.new(gen, config, start)
	var near := camps.camps_near(start, 1500.0)
	check(near.size() > 30, "camps all around (%d within 750 m)" % near.size())
	var on_land := true
	var safe := true
	var kinds := true
	var levels := true
	var seen := {}
	for camp in near:
		on_land = on_land and gen.height_at(camp.column.x, camp.column.y) > gen.config.sea_level + 1
		var region := gen.regions.region(gen.regions.region_at(camp.column.x, camp.column.y))
		kinds = kinds and camp.type in region.biome.enemies
		levels = levels and camp.level >= region.level_min and camp.level <= region.level_max
		seen[camp.type.id] = true
		if Vector2(camp.column - start).length() < config.safe_from_start:
			safe = false
		if not gen.places.shrines_near(gen, camp.column, config.safe_from_shrines - 1.0).is_empty():
			safe = false
	var sizes := true
	for camp in near:
		sizes = sizes and camp.count >= camp.type.group.x and camp.count <= camp.type.group.y
	check(sizes, "camp sizes fit their kinds")
	check(on_land, "camps stand on land")
	check(safe, "no camps at the start or by shrines")
	check(kinds, "each camp's kind lives in its biome")
	check(levels, "camp levels fit their region")
	check(seen.size() >= 2, "different kinds in different biomes (%s)" % ", ".join(seen.keys()))
	var villages_clear := true
	for s in gen.places.sites_around(gen, start):
		if s.has_capital():
			for camp in camps.camps_near(s.capital, gen.places.config.village_radius + config.safe_from_villages - 1.0):
				villages_clear = false
	check(villages_clear, "no camps in villages")
	var again := EnemyCamps.new(gen, config, start).camps_near(start, 1500.0)
	var same := again.size() == near.size()
	for i in mini(again.size(), near.size()):
		same = same and again[i].column == near[i].column and again[i].type == near[i].type and again[i].level == near[i].level
	check(same, "the same seed gives the same camps")
	var low := 0
	for camp in camps.camps_near(start, 500.0):
		low = maxi(low, camp.level)
	check(low <= 3, "near the start enemies are weak (up to level %d)" % low)
	check(gen.regions.level_at(start.x + 3000, start.y) > gen.regions.level_at(start.x, start.y), "the land gets more dangerous further out")


func _test_world() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	var w: Dictionary = game.saves.create_world("Test", "42")
	var c: Dictionary = game.saves.create_character("Aria")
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
	var combat := player.combat
	var spawner: EnemySpawner = world.spawner
	combat.hit_taken.connect(func(_amount: float, result: String) -> void: results.append(result))
	check(combat.vitals.health == config.player_max_health(1) and combat.level == 1, "the player starts with full health at level 1")
	var hud: PlayerHud = world.get_node("%PlayerHud")
	check(hud.visible and hud.combat == combat, "health and stamina bars are shown")

	# camps come to life near the player, and go away far from it
	var start := _column()
	spawner.update()
	var camp := spawner.camps.camps_near(_column(), 400.0)[0]
	await _teleport(camp.column + Vector2i(60, 0))
	spawner.update()
	check(spawner.is_active_camp(camp.cell), "a camp near the player comes to life")
	var spawned := 0
	for e in spawner.enemies():
		if e.camp == camp.cell:
			spawned += 1
	check(spawned == camp.count, "with all its enemies (%d)" % spawned)
	await _teleport(camp.column + Vector2i(400, 0))
	spawner.update()
	await wait_frames(2)
	check(not spawner.is_active_camp(camp.cell), "and goes away when the player leaves")

	# from here the test brings its own enemies
	spawner.active = false
	spawner.clear_all()
	await wait_frames(2)
	await _teleport(start)
	var gloop: EnemyType = load("res://data/enemies/gloop.tres")
	var golem: EnemyType = load("res://data/enemies/golem.tres")

	# sword: hits and the three-step combo
	var dummy := _enemy_in_front(gloop, 1.6)
	dummy.process_mode = Node.PROCESS_MODE_DISABLED  # stands still
	dummy.vitals.max_health = 1000.0
	dummy.vitals.heal_full()
	var full := dummy.vitals.health
	player.input.attack = true
	await physics(25)
	check(dummy.vitals.health == full - config.player_hit(10.0, 1, 1, 1.0), "a sword hit (%d of %d)" % [full - dummy.vitals.health, full])
	check(combat.state == PlayerCombat.State.READY, "the swing ends")
	dummy.vitals.heal_full()
	await physics(30)
	for i in 3:
		player.input.attack = true
		await physics(12)
	await physics(30)
	check(combat.combo == 3, "pressing three times makes a combo")
	var combo_damage := 0.0
	for m in config.combo_multipliers:
		combo_damage += config.player_hit(10.0, 1, 1, m)
	check(is_equal_approx(full - dummy.vitals.health, combo_damage), "the combo's last hit is stronger (%d)" % (full - dummy.vitals.health))
	await physics(40)
	dummy.vitals.heal_full()
	var stamina := combat.vitals.stamina
	player.input.heavy = true
	await physics(3)
	check(combat.state == PlayerCombat.State.HEAVY and combat.vitals.stamina < stamina, "a heavy attack costs stamina")
	await physics(60)
	check(is_equal_approx(full - dummy.vitals.health, config.player_hit(10.0, 1, 1, config.heavy_multiplier)), "and hits hard (%d)" % (full - dummy.vitals.health))
	dummy.vitals.max_health = config.enemy_max_health(gloop, 1)
	dummy.vitals.heal_full()
	var xp_before: int = world.level.xp
	for i in 40:
		if dummy.is_dead():
			break
		player.input.attack = true
		await physics(25)
	check(world.level.xp > xp_before, "a defeated enemy gives experience (%d)" % (world.level.xp - xp_before))
	dummy.process_mode = Node.PROCESS_MODE_INHERIT
	await physics(70)
	check(not is_instance_valid(dummy), "and disappears")

	# enemy attacks: a warning first, then the hit
	var golem_enemy := _enemy_in_front(golem, 2.2)
	await _until_windup(golem_enemy)
	check(_telegraphs() == 1, "the attack is announced on the ground")
	var health := combat.vitals.health
	await physics(roundi(golem.windup * 60.0) - 20)
	check(combat.vitals.health == health and _telegraphs() == 1, "no damage while the warning fills")
	results.clear()
	await physics(30)
	check(results == ["hit"] and combat.vitals.health == health - config.enemy_hit(golem, 1, 1), "then the slam hits (%d)" % (health - combat.vitals.health))
	check(_telegraphs() == 0, "the warning goes away")

	# roll through the next one
	await _until_windup(golem_enemy)
	await physics(roundi(golem.windup * 60.0) - 10)
	results.clear()
	health = combat.vitals.health
	player.input.dodge = true
	await physics(20)
	check(results == ["dodged"] and combat.vitals.health == health, "a roll at the right time dodges the hit")
	await physics(40)
	_face(golem_enemy)

	# block: most of the damage stays out
	await _until_windup(golem_enemy)
	_face(golem_enemy)
	player.input.block = true
	await physics(roundi(golem.windup * 60.0) + 5)
	check(results.back() == "blocked", "a block holds")
	player.input.block = false
	await physics(10)

	# parry: the block raised just before the hit
	await _until_windup(golem_enemy)
	_face(golem_enemy)
	await physics(roundi(golem.windup * 60.0) - 8)
	player.input.block = true
	await physics(12)
	player.input.block = false
	check(results.back() == "parried", "a block just before the hit is a parry")
	check(golem_enemy.state == Enemy.State.STAGGER, "a parry knocks the enemy off balance")
	golem_enemy.queue_free()
	await physics(2)

	# levelling up
	var lvl: CharacterLevel = world.level
	lvl.xp = lvl.xp_to_next() - 1
	var max_before := combat.vitals.max_health
	var last := _enemy_in_front(gloop, 1.6)
	last.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 40:
		if last.is_dead():
			break
		player.input.attack = true
		await physics(25)
	check(lvl.level == 2 and combat.level == 2, "enough experience gives a new level")
	check(combat.vitals.max_health > max_before and combat.vitals.health == combat.vitals.max_health, "with more health, all of it")
	var banner: RegionBanner = world.get_node("%RegionBanner")
	check(banner.shown_text() == tr("LEVEL_UP"), "the new level is announced")
	check(int(game.saves.load_character(game.character_id).get("level", 0)) == 2, "and saved")

	# falling in a fight and coming back at the last shrine
	var shrine: RegionPlaces.Shrine = world.generator.places.shrines_near(world.generator, _column(), 3000.0)[0]
	world.discover_shrine(shrine)
	lvl.add_xp(lvl.xp_to_next() / 2)
	var xp_alive := lvl.xp
	combat.vitals.health = 1.0
	var killer := _enemy_in_front(golem, 2.2)
	for i in 400:
		await physics(1)
		if combat.is_dead():
			break
	check(combat.is_dead() and world.dead, "the player falls")
	check(lvl.xp == xp_alive - floori(lvl.xp_to_next() * config.death_xp_loss), "losing part of the experience")
	check(int(game.saves.load_character(game.character_id).get("xp", -1)) == lvl.xp, "the loss is saved")
	var panel: Control = world.get_node("%Death")
	await create_timer(world.DEATH_PANEL_DELAY + 0.3).timeout
	check(panel.visible, "a panel shows the way back")
	check(world.get_node("%DeathInfo").text == tr("DEATH_XP_LOST") % (xp_alive - lvl.xp), "and what was lost")
	check(world.get_node("%Respawn").text == tr("DEATH_RESPAWN_SHRINE"), "back to the shrine")
	check(not world.get_node("%TouchControls").visible, "no fighting while down")
	(world.get_node("%Respawn") as Button).pressed.emit()
	check(not panel.visible and not world.dead and world.loading, "coming back")
	check(not is_instance_valid(killer) or killer.is_queued_for_deletion(), "enemies are reset")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	var bs: float = world.generator.config.block_size
	var at := Vector2(player.global_position.x / bs, player.global_position.z / bs)
	check(at.distance_to(Vector2(shrine.column)) < 10.0, "standing by the shrine")
	check(combat.vitals.health == combat.vitals.max_health and combat.state == PlayerCombat.State.READY, "with full health")

	# touch: fight buttons, and touches (coming as mouse clicks too) do not attack by themselves
	var touch: TouchControls = world.get_node("%TouchControls")
	(touch.get_node("%Attack") as TouchScreenButton).pressed.emit()
	check(player.input.attack, "the sword button attacks")
	player.input.attack = false
	(touch.get_node("%Block") as TouchScreenButton).pressed.emit()
	check(player.input.block, "the shield button blocks while held")
	(touch.get_node("%Block") as TouchScreenButton).released.emit()
	check(not player.input.block, "and lets go")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	player.touch_mode = true
	combat._unhandled_input(click)
	check(not player.input.attack, "on phones a touch does not attack")
	player.touch_mode = false
	combat._unhandled_input(click)
	check(player.input.attack, "on PC the left mouse button attacks")
	player.input.attack = false
	var buttons_inside := true
	for b in touch.buttons():
		var r := Rect2(b.position, b.texture_normal.get_size() * b.scale)
		buttons_inside = buttons_inside and Rect2(Vector2.ZERO, touch.size).encloses(r) and r.position.x > touch.size.x * 0.5
	check(buttons_inside, "fight buttons fit in the right half of the screen")
	world.quit_to_menu()
	await wait_frames(3)


func _column() -> Vector2i:
	var bs: float = world.generator.config.block_size
	return Vector2i(floori(player.global_position.x / bs), floori(player.global_position.z / bs))


## An enemy some metres in front of the player (facing north), aware of it.
func _enemy_in_front(type: EnemyType, distance: float) -> Enemy:
	player.visual.rotation.y = 0.0
	var at := player.global_position + Vector3(0, 0, -distance - type.size * 0.5)
	return world.spawner.spawn_enemy(type, 1, at)


func _face(enemy: Enemy) -> void:
	var to := enemy.global_position - player.global_position
	player.visual.rotation.y = atan2(-to.x, -to.z)


func _until_windup(enemy: Enemy) -> void:
	for i in 600:
		await physics(1)
		if enemy.state == Enemy.State.WINDUP:
			return


func _telegraphs() -> int:
	var n := 0
	for child in world.spawner.get_children():
		if child is Telegraph and not child.is_queued_for_deletion():
			n += 1
	return n


func _teleport(column: Vector2i) -> void:
	var gen: TerrainGenerator = world.generator
	var bs := gen.config.block_size
	player.frozen = true
	player.global_position = Vector3((column.x + 0.5) * bs, gen.height_at(column.x, column.y) * bs + 0.1, (column.y + 0.5) * bs)
	var terrain: TerrainStreamer = world.get_node("%Terrain")
	for i in 1500:
		await process_frame
		if terrain.is_ready_at(player.global_position):
			break
	player.frozen = false
	await physics(5)


func physics(count: int) -> void:
	for i in count:
		await physics_frame
