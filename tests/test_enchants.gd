extends "res://tests/test_base.gd"
## Enchant sets (GDD 8): the states enchants leave on enemies (burning, charge) and, in the world scene, each
## storm and fire effect: whom it hurts, what state it leaves, and that it cleans up after itself.

var loot: LootConfig = load("res://data/loot/default.tres")
var world: Node
var player: Player
var _still: EnemyType


func run() -> void:
	_test_data()
	_test_status()
	await _test_world()


func _test_data() -> void:
	var storm: Array[String] = []
	var fire: Array[String] = []
	for e in loot.enchants:
		if e.set_id == "storm":
			storm.append(e.id)
		elif e.set_id == "fire":
			fire.append(e.id)
	check(storm.size() == 3 and fire.size() == 3, "three storm and three fire enchants (%s, %s)" % [storm, fire])
	var ok := true
	for e in loot.enchants:
		if e.set_id != "":
			ok = ok and e.fits == Enchant.Fits.WEAPON and e.status in ["shock", "burn"] and tr("SET_" + e.set_id.to_upper()) != "SET_" + e.set_id.to_upper()
	check(ok, "set enchants fit weapons, leave a state and their set has a name")


func _test_status() -> void:
	var s := EnemyStatus.new()
	s.add_burn(40.0)
	var dealt := 0.0
	for i in 100:
		dealt += s.tick(0.05)
	check(absf(dealt - 40.0) < 0.5 and not s.burning(), "a burn stack does its damage over its time (%.1f)" % dealt)
	for i in 8:
		s.add_burn(10.0 + i)
	check(s.burns.size() == EnemyStatus.MAX_BURNS and s.burns.all(func(b: Vector2) -> bool: return b.x >= 13.0),
		"at most %d burn stacks, the weakest go" % EnemyStatus.MAX_BURNS)
	s.clear()
	s.add_shock(3)
	s.add_shock(20)
	check(s.shock == EnemyStatus.MAX_SHOCK, "charge stacks up to %d" % EnemyStatus.MAX_SHOCK)
	s.tick(EnemyStatus.SHOCK_TIME + 0.1)
	check(s.shock == 0, "charge fades a while after the last stack")


# --- in the world ---

func _test_world() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	game.saves = SaveStore.new("user://test_saves")
	var w: Dictionary = game.saves.create_world("Test", "77")
	var c: Dictionary = game.saves.create_character("Iskra")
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
	world.animals.active = false
	world.spawner.clear_all()
	world.animals.clear_all()
	player.combat.invulnerable = true
	await physics(2)

	# Żar: the hit enemy burns, and the burning hurts it over time
	var foes := _line(1)
	await _fire("ember", foes[0])
	check(foes[0].status.burning(), "Żar sets the hit enemy on fire")
	var hp := foes[0].vitals.health
	await physics(70)
	check(foes[0].vitals.health < hp, "burning hurts over time (%d -> %d)" % [hp, foes[0].vitals.health])
	check(foes[0].find_children("*", "StatusView", false, false).size() == 1, "and it is seen")
	_clear()

	# Burzowy Szept: lightning leaps from enemy to enemy, charging them
	foes = _line(4, 2.2)
	await _fire("stormwhisper", foes[0])
	await physics(30)
	var struck := foes.filter(func(e: Enemy) -> bool: return e.vitals.health < e.vitals.max_health)
	check(struck.size() >= 3, "the chain strikes several enemies (%d of 4)" % struck.size())
	check(foes.all(func(e: Enemy) -> bool: return e.status.shock > 0 or e.vitals.health == e.vitals.max_health),
		"struck enemies are charged")
	_clear()

	# Pierścień Burzy: hurts enemies around the hit one, twice, and pulls them in
	foes = _ring_of(4, 2.6)
	var center := _spot(Vector3(0, 0, -6))
	var middle := _enemy(center)
	var far_before := _mean_distance(foes, center)
	await _fire("storm_ring", middle)
	await physics(70)
	var twice := foes.filter(func(e: Enemy) -> bool: return e.status.shock >= 4)
	check(twice.size() >= 3, "the ring hits enemies on its way out and back (%d of 4)" % twice.size())
	check(_mean_distance(foes, center) < far_before - 0.2, "and pulls them in (%.1f -> %.1f m)" % [far_before, _mean_distance(foes, center)])
	_clear()

	# Gniew Niebios: falls on the most charged enemy near the player, harder for its charge
	foes = _line(3, 3.0)
	foes[2].add_shock(8)
	await _fire("sky_wrath", foes[0])
	await physics(40)
	check(foes[2].vitals.health < foes[2].vitals.max_health and foes[0].vitals.health == foes[0].vitals.max_health,
		"the bolt falls on the charged enemy, not the hit one")
	_clear()

	# Feniks: flies ahead, burns the enemies on its way and the ground behind
	foes = _line(3, 2.5)
	var aside := _enemy(_spot(Vector3(5, 0, -4)))
	await _fire("phoenix", foes[0])
	await physics(30)
	check(foes.all(func(e: Enemy) -> bool: return e.status.burning()), "the phoenix sets every enemy on its way on fire")
	check(not aside.status.burning(), "but not the ones aside")
	check(get_nodes_in_group(BurningGround.GROUP).size() >= 5, "the ground behind it burns (%d patches)" % get_nodes_in_group(BurningGround.GROUP).size())
	var walker := _enemy(_spot(Vector3(0, 0, -6)))
	await physics(50)
	check(walker.status.burning(), "an enemy standing in the flames catches fire")
	_clear()

	# Ogniste Tornado: roams towards enemies, burning them; at most two at once
	foes = _ring_of(3, 3.0)
	var far := _enemy(_spot(Vector3(0, 0, -7)))
	await _fire("fire_tornado", far)
	await physics(160)
	var burned := foes.filter(func(e: Enemy) -> bool: return e.vitals.health < e.vitals.max_health).size() + (1 if far.vitals.health < far.vitals.max_health else 0)
	check(burned >= 1, "the tornado burns enemies it meets (%d)" % burned)
	for i in 3:
		await _fire("fire_tornado", far if not far.is_dead() else null)
	check(get_nodes_in_group(&"fire_tornado").filter(func(n: Node) -> bool: return float(n.get("_t")) < 100.0).size() <= 2,
		"at most two tornadoes at once")
	_clear()

	# burning can finish an enemy off: it falls and gives experience
	var xp_before: int = world.level.xp
	var victim := _enemy(_spot(Vector3(0, 0, -3)))
	victim.vitals.health = 2.0
	victim.add_burn(50.0)
	await physics(60)
	check(victim.is_dead() or not is_instance_valid(victim), "burning finishes a weak enemy off")
	check(world.level.xp > xp_before or world.level.level > 1, "and it gives experience")

	# every effect goes away by itself
	await physics(400)
	check(_effects_left() == 0, "effects clean up after themselves (%d left)" % _effects_left())


func _fire(id: String, target: Enemy) -> void:
	var e := loot.enchant(id)
	player.combat._enchant(e, {"enchant": e, "chance": 1.0, "power": e.power_at(5), "level": 5}, target)
	await physics(2)


## Enemies in a line ahead of the player (north), `gap` m apart, sturdy so they live through it.
func _line(count: int, gap := 2.0) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for i in count:
		result.append(_enemy(_spot(Vector3(0, 0, -3.0 - i * gap))))
	return result


## Enemies on a circle around a spot ahead.
func _ring_of(count: int, radius: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for i in count:
		var a := TAU * i / count + 0.3
		result.append(_enemy(_spot(Vector3(cos(a) * radius, 0, -6.0 + sin(a) * radius))))
	return result


func _spot(offset: Vector3) -> Vector3:
	return player.global_position + offset


func _enemy(at: Vector3) -> Enemy:
	if _still == null:
		# a gloop that stands still and never attacks (only pushes and pulls move it)
		_still = (load("res://data/enemies/gloop.tres") as EnemyType).duplicate()
		_still.speed = 0.0
		_still.attack_range = 0.0
	var enemy: Enemy = world.spawner.spawn_enemy(_still, 1, at)
	enemy.vitals.max_health = 5000.0
	enemy.vitals.heal_full()
	enemy.target = player  # (without a target it would go home and heal at once)
	return enemy


func _mean_distance(enemies: Array[Enemy], to: Vector3) -> float:
	var total := 0.0
	for e in enemies:
		total += Vector2(e.global_position.x - to.x, e.global_position.z - to.z).length()
	return total / maxf(1.0, enemies.size())


func _clear() -> void:
	world.spawner.clear_all()


func _effects_left() -> int:
	return current_scene.find_children("*", "EnchantFx", true, false).size()


func physics(frames: int) -> void:
	for i in frames:
		await physics_frame

