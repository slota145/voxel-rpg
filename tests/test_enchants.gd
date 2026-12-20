extends "res://tests/test_base.gd"
## Enchant sets (GDD 8): the states enchants leave on enemies (burning, charge, bleeding, chill and freezing)
## and, in the world scene, each storm, fire, blood and ice effect: whom it hurts, what state it leaves, and
## that it cleans up after itself.

var loot: LootConfig = load("res://data/loot/default.tres")
var world: Node
var player: Player
var _still: EnemyType


func run() -> void:
	_test_data()
	_test_status()
	await _test_world()


func _test_data() -> void:
	var sets := {}
	for e in loot.enchants:
		if e.set_id != "":
			sets[e.set_id] = sets.get(e.set_id, 0) + 1
	check(sets == {"storm": 3, "fire": 3, "blood": 3, "ice": 3}, "three enchants in each set (%s)" % sets)
	var ok := true
	for e in loot.enchants:
		if e.set_id != "":
			ok = ok and e.fits == Enchant.Fits.WEAPON and (e.status in ["shock", "burn", "bleed", "chill"] or e.heal > 0.0) \
				and tr("SET_" + e.set_id.to_upper()) != "SET_" + e.set_id.to_upper()
	check(ok, "set enchants fit weapons, leave a state (or heal) and their set has a name")


func _test_status() -> void:
	var s := EnemyStatus.new()
	s.add_burn(40.0)
	var dealt := 0.0
	for i in 100:
		dealt += s.tick(0.05).x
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
	# bleeding: like burning, but its own stacks and damage
	s.add_bleed(30.0)
	var bled := 0.0
	for i in 120:
		bled += s.tick(0.05).y
	check(absf(bled - 30.0) < 0.5 and not s.bleeding(), "a bleed stack does its damage over its time (%.1f)" % bled)
	# chill slows more with every stack, then freezes solid: it stands still and takes more damage
	s.add_chill(2)
	check(is_equal_approx(s.time_scale(), 1.0 - 2 * EnemyStatus.CHILL_SLOW), "chill slows (%.2f)" % s.time_scale())
	var froze := s.add_chill(EnemyStatus.FREEZE_AT)
	check(froze and s.is_frozen() and s.time_scale() == 0.0 and s.damage_taken() > 1.0,
		"enough chill freezes it: it stops and takes more damage")
	s.tick(EnemyStatus.FREEZE_TIME + 0.05)
	check(not s.is_frozen() and s.chill == 0 and s.time_scale() == 1.0, "the ice melts after a while")
	check(not s.add_chill(EnemyStatus.FREEZE_AT), "and it can't freeze again at once")
	s.tick(EnemyStatus.THAW_GUARD + 0.1)
	s.clear()
	s.add_chill(EnemyStatus.FREEZE_AT, false)
	check(s.is_frozen() and s.time_scale() > 0.0 and s.damage_taken() == 1.0, "a steady enemy is only slowed hard")
	s.clear()
	s.add_chill(EnemyStatus.FREEZE_AT - 1)
	s.tick(EnemyStatus.CHILL_TIME + 0.1)
	check(s.chill == 0, "chill fades a while after the last stack")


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

	# the tornadoes die down (they would burn the next enemies)
	for tornado in get_nodes_in_group(&"fire_tornado"):
		tornado.set("_t", 999.0)
	await physics(5)

	# Rozdarcie: the hit enemy bleeds, and bleeding hurts over time
	foes = _line(1)
	await _fire("rend", foes[0])
	check(foes[0].status.bleeding() and foes[0].vitals.health < foes[0].vitals.max_health, "Rozdarcie hurts and makes the enemy bleed")
	hp = foes[0].vitals.health
	await physics(70)
	check(foes[0].vitals.health < hp, "bleeding hurts over time")
	_clear()

	# Pijawka: heals the player, twice as much from a bleeding enemy
	var regen := player.combat.vitals.health_regen
	player.combat.vitals.health_regen = 0.0
	player.combat.vitals.health = 10.0
	foes = _line(1)
	await _fire("leech", foes[0])
	await physics(60)
	var healed := player.combat.vitals.health - 10.0
	check(healed > 0.0 and foes[0].vitals.health < foes[0].vitals.max_health, "Pijawka drains the enemy and heals the player (+%d)" % healed)
	player.combat.vitals.health = 10.0
	foes[0].add_bleed(1.0)
	await _fire("leech", foes[0])
	await physics(60)
	var healed_more := player.combat.vitals.health - 10.0
	check(healed_more > healed * 1.5, "more from a bleeding enemy (+%d)" % healed_more)
	player.combat.vitals.heal_full()
	player.combat.vitals.health_regen = regen
	_clear()
	await physics(40)

	# Krwawa Erupcja: needs a bleeding enemy; it bursts and the bleeding spreads around
	foes = _ring_of(3, 2.0)
	middle = _enemy(_spot(Vector3(0, 0, -6)))
	await _fire("blood_eruption", middle)
	await physics(10)
	check(_effects_left("blood_eruption") == 0 and middle.vitals.health == middle.vitals.max_health, "nothing bursts without bleeding")
	middle.add_bleed(400.0)
	hp = middle.vitals.health
	await _fire("blood_eruption", middle)
	await physics(10)
	check(middle.vitals.health < hp - 1.0, "the bleeding enemy bursts")
	check(foes.all(func(e: Enemy) -> bool: return e.status.bleeding() and e.status.bleed_left() > 20.0),
		"and its bleeding spreads to the enemies around")
	_clear()

	# Lodowe Kolce: hurt and chill the enemies around the player, not the far ones
	foes = [_enemy(_spot(Vector3(1.5, 0, -1.5))), _enemy(_spot(Vector3(-2.5, 0, 0.5))), _enemy(_spot(Vector3(0, 0, -3.2)))]
	var distant := _enemy(_spot(Vector3(0, 0, -9)))
	await _fire("ice_spikes", foes[0])
	await physics(20)
	check(foes.all(func(e: Enemy) -> bool: return e.status.chill > 0 and e.vitals.health < e.vitals.max_health),
		"ice spikes hurt and chill the enemies around the player")
	check(distant.status.chill == 0, "but not the far ones")
	_clear()

	# Kryształowa Fala: a cone away from the player, from the hit enemy
	foes = _line(3, 1.6)
	var behind := _enemy(_spot(Vector3(0, 0, 2.5)))
	var wide := _enemy(_spot(Vector3(4.0, 0, -4.6)))
	await _fire("crystal_wave", foes[0])
	await physics(90)
	check(foes.all(func(e: Enemy) -> bool: return e.status.chill > 0), "the crystal wave chills the enemies in its cone")
	check(behind.status.chill == 0 and wide.status.chill == 0, "but not the ones behind the player or far aside")
	_clear()

	# Zamieć: chills the enemies inside again and again until they freeze; frozen ones stand still in ice
	foes = _ring_of(2, 1.2)
	var outside := _enemy(_spot(Vector3(0, 0, -12)))
	await _fire("blizzard", foes[0])
	var frozen_seen := 0
	for i in 250:
		await physics_frame
		if foes.all(func(e: Enemy) -> bool: return e.status.is_frozen()):
			frozen_seen += 1
	check(frozen_seen > 0, "the blizzard chills the enemies inside until they freeze")
	check(outside.status.chill == 0, "not the ones outside")
	_clear()

	# freezing: a frozen enemy takes more damage
	var a := _enemy(_spot(Vector3(-1, 0, -3)))
	var b := _enemy(_spot(Vector3(1, 0, -3)))
	b.add_chill(EnemyStatus.FREEZE_AT)
	a.take_hit(100.0, false, player.global_position)
	b.take_hit(100.0, false, player.global_position)
	check(b.status.is_frozen() and a.vitals.health - b.vitals.health > 20.0, "a frozen enemy takes more damage")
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


## Effects still in the world (only of one script, e.g. "blood_eruption", if given).
func _effects_left(script_name := "") -> int:
	return current_scene.find_children("*", "EnchantFx", true, false).filter(func(n: Node) -> bool:
		return script_name == "" or (n.get_script() as Script).resource_path.get_file() == script_name + ".gd").size()


func physics(frames: int) -> void:
	for i in frames:
		await physics_frame

