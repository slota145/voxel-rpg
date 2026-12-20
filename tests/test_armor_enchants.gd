extends "res://tests/test_base.gd"
## Armour enchants (GDD 8): Natura and Stal – their states (entanglement and rooting, cracked armour), the
## triggers (a roll, a block or parry, a blow taken, low health) and, in the world scene, each effect: whom it
## hurts, what it leaves, and that it cleans up after itself.

const NATURE := ["thorns", "second_wind", "bloom"]
const STEEL := ["riposte", "steel_whirl", "deflect"]

var loot: LootConfig = load("res://data/loot/default.tres")
var combat_config: CombatConfig = load("res://data/combat/default.tres")
var world: Node
var player: Player
var _still: EnemyType


func run() -> void:
	_test_data()
	_test_status()
	_test_stats()
	await _test_world()


func _test_data() -> void:
	var ok := true
	for id in NATURE + STEEL:
		var e := loot.enchant(id)
		ok = ok and e != null and e.fits == Enchant.Fits.ARMOR and e.trigger != Enchant.Trigger.HIT \
			and e.status == ("entangle" if id in NATURE else "crack") \
			and e.set_id == ("nature" if id in NATURE else "steel") and tr(e.name_key) != e.name_key
	check(ok, "Natura and Stal enchants fit armour, have their triggers and states, and names")
	var triggers := {}
	for id in NATURE + STEEL:
		triggers[loot.enchant(id).trigger] = true
	check(triggers.size() == 4, "they use all four armour triggers")
	var nature := loot.enchant_set("nature")
	var steel := loot.enchant_set("steel")
	check(nature and steel and not nature.has_bonus() and not steel.has_bonus()
		and tr(nature.name_key) != nature.name_key, "both sets exist, their bonuses come later")


func _test_status() -> void:
	var s := EnemyStatus.new()
	s.add_entangle(2)
	check(is_equal_approx(s.walk_scale(), 1.0 - 2 * EnemyStatus.ENTANGLE_SLOW) and s.time_scale() == 1.0,
		"vines slow walking only (%.2f)" % s.walk_scale())
	var rooted := s.add_entangle(EnemyStatus.ROOT_AT)
	check(rooted and s.is_rooted() and s.walk_scale() == 0.0, "enough vines root it to the ground")
	s.tick(EnemyStatus.ROOT_TIME + 0.05)
	check(not s.is_rooted() and s.entangle == 0 and s.walk_scale() == 1.0, "the roots let go after a while")
	check(not s.add_entangle(EnemyStatus.ROOT_AT), "and it can't be rooted again at once")
	s.tick(EnemyStatus.ROOT_GUARD + 0.1)
	s.clear()
	s.add_entangle(EnemyStatus.ROOT_AT, false)
	check(s.is_rooted() and s.walk_scale() > 0.0, "a steady enemy only walks slowly")
	s.clear()
	s.add_entangle(2)
	s.tick(EnemyStatus.ENTANGLE_TIME + 0.1)
	check(s.entangle == 0, "vines fade a while after the last stack")
	s.add_crack(3)
	check(is_equal_approx(s.damage_taken(), 1.0 + 3 * EnemyStatus.CRACK_DAMAGE), "cracks make it take more damage")
	s.add_crack(30)
	check(s.cracks == EnemyStatus.MAX_CRACKS, "up to %d cracks" % EnemyStatus.MAX_CRACKS)
	s.tick(EnemyStatus.CRACK_TIME + 0.1)
	check(s.cracks == 0 and s.damage_taken() == 1.0, "cracks fade a while after the last one")


func _test_stats() -> void:
	var inv := Inventory.for_character(loot, combat_config, {})
	for id in NATURE + STEEL:
		inv.add_enchant(id)
	var chest := Item.new(loot.base("plate"), loot.rarity("epic"), 1)
	chest.set_slot_count(3)
	chest.enchants = ["thorns", "second_wind", "bloom"]
	inv.equipped[chest.base.slot] = chest
	var sword: Item = inv.worn(ItemBase.Slot.WEAPON)
	sword.set_slot_count(3)
	sword.enchants = ["riposte", "", ""]
	var stats := PlayerStats.compute(1, inv, combat_config)
	check(stats.enchant_chance("thorns") > 0.0 and stats.enchant_chance("bloom") > 0.0, "armour enchants work on armour")
	check(stats.enchant_chance("riposte") == 0.0, "but not on a weapon")
	check(stats.sets.is_empty(), "a full set without a bonus yet wakes nothing")


# --- in the world ---

func _test_world() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	game.saves = SaveStore.new("user://test_saves")
	var w: Dictionary = game.saves.create_world("Test", "78")
	var c: Dictionary = game.saves.create_character("Bluszcz")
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
	player.combat.forced_enchant_chance = 1.0
	player.combat.forced_crit_chance = 0.0
	player.visual.rotation.y = 0.0  # facing north (-z)
	await physics(2)
	var combat := player.combat

	# weapon hits never set off armour enchants
	_wear(NATURE + STEEL)
	combat._trigger_enchants(Enchant.Trigger.HIT, _enemy(_spot(Vector3(0, 0, -2))))
	await physics(2)
	check(_effects_left() == 0, "a weapon hit does not set off armour enchants")
	_clear()

	# Ciernie: a blow taken – thorns hurt and entangle the attacker, and the enemies right next to the player
	_wear(["thorns"])
	var attacker := _enemy(_spot(Vector3(0, 0, -2.0)))
	var side := _enemy(_spot(Vector3(2.0, 0, 0.5)))
	combat.receive_hit(10.0, attacker.global_position, 1, attacker)
	await physics(30)
	check(attacker.vitals.health < attacker.vitals.max_health
		and attacker.status.entangle > 0, "Ciernie hurt and entangle the attacker")
	check(side.vitals.health < side.vitals.max_health, "and the enemies right next to you")
	_clear()

	# Kwitnąca Tarcza, Riposta, Odbicie: a block; a parry makes them stronger
	_wear(["bloom"])
	var near := _enemy(_spot(Vector3(0, 0, -2.0)))
	var before := _flat_distance(near)
	await _block(near, false)
	await physics(30)
	check(near.vitals.health < near.vitals.max_health and near.status.entangle >= 2, "Kwitnąca Tarcza hurts and entangles")
	check(_flat_distance(near) > before + 0.3, "and pushes enemies away (%.1f -> %.1f m)" % [before, _flat_distance(near)])
	_clear()
	_wear(["riposte"])
	var foe := _enemy(_spot(Vector3(0, 0, -2.5)))
	await _block(foe, false)
	await physics(40)
	var blocked_damage := foe.vitals.max_health - foe.vitals.health
	check(blocked_damage > 0.0 and foe.status.cracks == 2, "Riposta cuts the attacker and cracks its armour")
	_clear()
	foe = _enemy(_spot(Vector3(0, 0, -2.5)))
	await _block(foe, true)
	await physics(40)
	check(foe.status.cracks == 3 and foe.vitals.max_health - foe.vitals.health > blocked_damage,
		"after a parry harder (%d vs %d) and with more cracks" % [foe.vitals.max_health - foe.vitals.health, blocked_damage])
	_clear()
	var far := _enemy(_spot(Vector3(0, 0, -14.0)))
	await _block(far, false)
	await physics(20)
	check(far.vitals.health == far.vitals.max_health, "Riposta reaches only so far")
	_clear()
	_wear(["deflect"])
	var ahead := _enemy(_spot(Vector3(0, 0, -4.0)))
	var behind := _enemy(_spot(Vector3(0, 0, 3.0)))
	await _block(ahead, false)
	await physics(40)
	check(ahead.vitals.health < ahead.vitals.max_health and ahead.status.cracks > 0, "Odbicie strikes enemies ahead")
	check(behind.vitals.health == behind.vitals.max_health, "but not behind")
	_clear()
	# a blocked spear flies back at the thrower
	var thrower := _enemy(_spot(Vector3(0, 0, -8.0)))
	combat._set_state(PlayerCombat.State.BLOCK)
	combat._t = 1.0
	combat.receive_hit(10.0, _spot(Vector3(0, 0, -1)), 1, thrower, true)
	await physics(60)
	check(thrower.vitals.health < thrower.vitals.max_health, "Odbicie sends a blocked spear back at its thrower")
	combat._set_state(PlayerCombat.State.READY)
	_clear()

	# Stalowy Wir: a roll – blades cut the enemies around the player
	_wear(["steel_whirl"])
	var around: Array[Enemy] = [_enemy(_spot(Vector3(1.6, 0, 0))), _enemy(_spot(Vector3(-1.6, 0, 0)))]
	combat._start_dodge(Vector3.ZERO)
	await physics(50)
	check(around.all(_cut), "Stalowy Wir cuts the enemies around and cracks their armour")
	check(_effects_left("steel_whirl") == 0, "and goes away after the roll")
	_clear()

	# Drugi Oddech: health falls low – it heals and roots the enemies around; then it waits
	_wear(["second_wind"])
	var close := _enemy(_spot(Vector3(0, 0, -2.5)))
	combat.vitals.health = combat.vitals.max_health * 0.2
	var low := combat.vitals.health
	combat.receive_hit(1.0, close.global_position, 1, close)
	await physics(30)
	check(combat.vitals.health > low + combat.vitals.max_health * 0.2, "Drugi Oddech heals (%d -> %d)" % [low, combat.vitals.health])
	check(close.status.entangle >= 3 or close.status.is_rooted(), "and entangles the enemies around")
	combat.vitals.health = combat.vitals.max_health * 0.2
	combat.receive_hit(1.0, close.global_position, 1, close)
	await physics(10)
	check(combat.vitals.health < combat.vitals.max_health * 0.25, "then it waits a long while")
	combat.vitals.heal_full()
	_clear()

	# a rooted enemy does not walk
	var goblin: Enemy = world.spawner.spawn_enemy(load("res://data/enemies/goblin.tres"), 1, _spot(Vector3(0, 0, -7.0)))
	goblin.target = player
	goblin.vitals.max_health = 5000.0
	goblin.vitals.heal_full()
	goblin.add_entangle(EnemyStatus.ROOT_AT)
	var held := goblin.global_position
	await physics(40)
	check(goblin.status.is_rooted() and _flat(goblin.global_position - held) < 0.05, "a rooted enemy stays in place")
	check(goblin.find_children("*", "StatusView", false, false).size() == 1, "and its vines are seen")
	_clear()

	player.combat.forced_enchant_chance = -1.0
	player.combat.forced_crit_chance = -1.0
	await physics(150)
	check(_effects_left() == 0, "effects clean up after themselves (%d left)" % _effects_left())
	remove_tree("user://test_saves")


## The player wears only these enchants (at level V).
func _wear(ids: Array) -> void:
	var stats := player.combat.stats
	stats.enchants.clear()
	for id: String in ids:
		var e := loot.enchant(id)
		stats.enchants.append({"enchant": e, "chance": 1.0, "power": e.power_at(5), "level": 5})
	player.combat._enchant_last.clear()


## The player blocks (or parries) a blow from an enemy in front.
func _block(enemy: Enemy, parry: bool) -> void:
	var combat := player.combat
	combat._set_state(PlayerCombat.State.BLOCK)
	combat._t = 0.0 if parry else 1.0
	combat._enchant_last.clear()
	var result := combat.receive_hit(10.0, enemy.global_position, 1, enemy)
	check(result == ("parried" if parry else "blocked"), "the blow is %s" % result)
	combat._set_state(PlayerCombat.State.READY)
	await physics(2)


func _cut(e: Enemy) -> bool:
	return e.vitals.health < e.vitals.max_health and e.status.cracks > 0


func _spot(offset: Vector3) -> Vector3:
	return player.global_position + offset


func _enemy(at: Vector3) -> Enemy:
	if _still == null:
		_still = (load("res://data/enemies/gloop.tres") as EnemyType).duplicate()
		_still.speed = 0.0
		_still.attack_range = 0.0
		_still.xp_factor = 0.0
	var enemy: Enemy = world.spawner.spawn_enemy(_still, 1, at)
	enemy.vitals.max_health = 5000.0
	enemy.vitals.heal_full()
	enemy.target = player
	return enemy


func _flat_distance(enemy: Enemy) -> float:
	return _flat(enemy.global_position - player.global_position)


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _clear() -> void:
	world.spawner.clear_all()


func _effects_left(script_name := "") -> int:
	return _effects_of(script_name).size()


func _effects_of(script_name := "") -> Array[Node]:
	var result: Array[Node] = []
	for n in current_scene.find_children("*", "EnchantFx", true, false):
		if script_name == "" or (n.get_script() as Script).resource_path.get_file() == script_name + ".gd":
			result.append(n)
	return result


func physics(frames: int) -> void:
	for i in frames:
		await physics_frame
