extends "res://tests/test_base.gd"
## Armour enchants (GDD 8): Natura, Stal, Ziemia and Światłość – their states (entanglement and rooting,
## cracked armour, daze and stun, glare and blindness), the guards (stone skin, light barrier), the
## triggers (a roll, a block or parry, a blow taken, low health) and, in the world scene, each effect: whom it
## hurts, what it leaves, and that it cleans up after itself; then the four armour set bonuses.

const NATURE := ["thorns", "second_wind", "bloom"]
const STEEL := ["riposte", "steel_whirl", "deflect"]
const EARTH := ["quake", "stone_skin", "stone_circle"]
const LIGHT := ["light_barrier", "blinding_flash", "light_trail"]
## Set -> [its enchants, the state they leave].
const SETS := {"nature": [NATURE, "entangle"], "steel": [STEEL, "crack"], "earth": [EARTH, "daze"], "light": [LIGHT, "glare"]}

var loot: LootConfig = load("res://data/loot/default.tres")
var combat_config: CombatConfig = load("res://data/combat/default.tres")
var world: Node
var player: Player
var _still: EnemyType
var _home := Vector3.ZERO


func run() -> void:
	_test_data()
	_test_status()
	_test_stats()
	await _test_world()


func _test_data() -> void:
	var ok := true
	var triggers := {}
	for set_id: String in SETS:
		for id: String in SETS[set_id][0]:
			var e := loot.enchant(id)
			ok = ok and e != null and e.fits == Enchant.Fits.ARMOR and e.trigger != Enchant.Trigger.HIT \
				and e.status == SETS[set_id][1] and e.set_id == set_id and tr(e.name_key) != e.name_key
			triggers[e.trigger] = true
		var es := loot.enchant_set(set_id)
		ok = ok and es != null and es.has_bonus() and tr(es.name_key) != es.name_key and tr(es.bonus_key) != es.bonus_key
	check(ok, "armour set enchants fit armour, have their triggers, states and names; the sets have bonuses")
	check(triggers.size() == 4, "they use all four armour triggers")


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
	# daze: at STUN_AT stunned for a while, then a guard; steady ones are never stunned
	s.clear()
	check(not s.add_daze(EnemyStatus.STUN_AT - 1) and not s.is_stunned(), "a little daze does not stun")
	check(s.add_daze(1) and s.is_stunned(), "enough daze stuns")
	s.tick(EnemyStatus.STUN_TIME + 0.05)
	check(not s.is_stunned() and not s.add_daze(EnemyStatus.STUN_AT), "the stun wears off and can't come back at once")
	s.clear()
	check(s.add_daze(EnemyStatus.STUN_AT, false) and not s.is_stunned(), "a steady enemy only staggers")
	# glare: each stack a chance to miss; at BLIND_AT blind (always misses); steady ones only miss more
	s.clear()
	s.add_glare(2)
	check(is_equal_approx(s.miss_chance(), 2 * EnemyStatus.MISS_PER_STACK), "glare makes attacks miss (%.2f)" % s.miss_chance())
	check(s.add_glare(EnemyStatus.BLIND_AT) and s.is_blinded() and s.miss_chance() == 1.0, "enough glare blinds")
	s.tick(EnemyStatus.BLIND_TIME + 0.05)
	check(not s.is_blinded() and s.glare == 0, "the blindness passes")
	s.clear()
	check(not s.add_glare(EnemyStatus.BLIND_AT, false) and s.miss_chance() > 0.4, "a steady enemy only misses more")
	s.tick(EnemyStatus.GLARE_TIME + 0.1)
	check(s.glare == 0, "glare fades a while after the last stack")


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
	check(stats.set_strength("nature") > 0.0 and stats.set_strength("steel") == 0.0, "a full armour set wakes its bonus")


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
	_home = player.global_position

	# weapon hits never set off armour enchants
	_wear(NATURE + STEEL + EARTH + LIGHT)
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

	# Wstrząs: when the roll ends, stones burst around and daze
	_wear(["quake"])
	var ring: Array[Enemy] = [_enemy(_spot(Vector3(0, 0, -4.5))), _enemy(_spot(Vector3(1.8, 0, -3.2)))]
	combat._start_dodge(Vector3.ZERO)  # rolls north, ends next to them
	await physics(10)
	check(_effects_left("quake") == 1 and ring.all(_untouched), "Wstrząs waits for the roll to end")
	await physics(35)
	check(ring.all(func(e: Enemy) -> bool: return e.vitals.health < e.vitals.max_health and e.status.daze > 0),
		"then stones hurt and daze the enemies around")
	_clear()

	# Kamienna Skóra: plates cut the damage taken for a while, chips daze the attacker
	player.combat.invulnerable = false
	_wear(["stone_skin"])
	var hitter := _enemy(_spot(Vector3(0, 0, -2.0)))
	combat.vitals.heal_full()
	combat.receive_hit(20.0, hitter.global_position, 1, hitter)
	await physics(5)
	check(combat.stone_time > 0.0 and combat.stone_cut > 0.25, "Kamienna Skóra covers you in stone")
	check(hitter.status.daze > 0 and hitter.vitals.health < hitter.vitals.max_health, "and its chips daze the attacker")
	_wear([])
	var hp := combat.vitals.health
	combat.receive_hit(20.0, hitter.global_position, 1, hitter)
	var cut := hp - combat.vitals.health
	combat.stone_time = 0.0
	hp = combat.vitals.health
	combat.receive_hit(20.0, hitter.global_position, 1, hitter)
	check(cut < hp - combat.vitals.health, "blows hurt less meanwhile (%d vs %d)" % [cut, hp - combat.vitals.health])
	await physics(40)
	check(_effects_left("stone_skin") == 0, "and the plates crumble when it ends")
	combat.vitals.heal_full()
	_clear()

	# Bariera Światła: soaks up damage, and when it breaks dazzles the enemies around
	_wear(["light_barrier"])
	hitter = _enemy(_spot(Vector3(0, 0, -2.0)))
	combat.receive_hit(1.0, hitter.global_position, 1, hitter)
	await physics(15)
	check(combat.barrier > 0.0, "Bariera Światła closes around you (%d)" % combat.barrier)
	_wear([])
	hp = combat.vitals.health
	combat.receive_hit(5.0, hitter.global_position, 1, hitter)
	check(combat.vitals.health == hp, "it soaks up blows")
	combat.receive_hit(1000.0, hitter.global_position, 1, hitter)
	combat.vitals.heal_full()
	await physics(10)
	check(combat.barrier == 0.0 and hitter.status.glare > 0, "a strong blow breaks it, and it dazzles the enemies around")
	player.combat.invulnerable = true
	await physics(30)
	_clear()

	# Oślepiający Błysk: a block dazzles the enemies ahead; after a parry they go blind
	_wear(["blinding_flash"])
	var front := _enemy(_spot(Vector3(0, 0, -3.0)))
	var back := _enemy(_spot(Vector3(0, 0, 3.0)))
	await _block(front, false)
	check(front.status.glare == 3 and back.status.glare == 0, "Oślepiający Błysk dazzles the enemies ahead, not behind")
	_clear()
	front = _enemy(_spot(Vector3(0, 0, -3.0)))
	await _block(front, true)
	check(front.status.is_blinded(), "after a parry it blinds them")
	_clear()

	# Świetlisty Ślad: a shining copy stays where the roll started and bursts
	_wear(["light_trail"])
	var start := player.global_position
	var waiting := _enemy(start + Vector3(-1.8, 0, 1.0))
	combat._start_dodge(Vector3.ZERO)
	await physics(10)
	check(waiting.status.glare == 0 and _effects_left("light_trail") == 1, "Świetlisty Ślad waits a moment")
	await physics(40)
	check(waiting.status.glare > 0 and waiting.vitals.health < waiting.vitals.max_health, "then bursts into light")
	_clear()

	# Kamienny Krąg: health falls low – enemies are thrown out of a ring of pillars and stunned
	_wear(["stone_circle"])
	player.global_position = _home  # (back on the open ground where the test began: no terrace in the way)
	await physics(5)
	var inside := _enemy(_spot(Vector3(0, 0, -1.6)))
	combat.vitals.health = combat.vitals.max_health * 0.2
	combat.receive_hit(1.0, inside.global_position, 1, inside)
	await physics(50)
	check(_flat_distance(inside) > 3.4, "Kamienny Krąg throws enemies out of the ring (%.1f m)" % _flat_distance(inside))
	check(inside.status.is_stunned(), "and stuns them")
	combat.vitals.heal_full()
	await physics(20)
	var walker: Enemy = world.spawner.spawn_enemy(load("res://data/enemies/goblin.tres"), 1, _spot(Vector3(0, 0, -6.0)))
	walker.target = player
	walker.vitals.max_health = 5000.0
	walker.vitals.heal_full()
	await physics(120)
	check(_flat_distance(walker) > 3.0, "and the pillars keep enemies out (%.1f m)" % _flat_distance(walker))
	_clear()

	# a stunned enemy doesn't attack; a blind one misses
	var stunned: Enemy = world.spawner.spawn_enemy(load("res://data/enemies/goblin.tres"), 1, _spot(Vector3(0, 0, -1.5)))
	stunned.target = player
	stunned.add_daze(EnemyStatus.STUN_AT)
	check(stunned.state == Enemy.State.STAGGER and stunned.status.is_stunned(), "a stunned enemy staggers")
	await physics(60)
	check(stunned.state == Enemy.State.STAGGER, "for the whole stun")
	_clear()
	player.combat.invulnerable = false
	combat.vitals.heal_full()
	var blind: Enemy = world.spawner.spawn_enemy(load("res://data/enemies/goblin.tres"), 1, _spot(Vector3(0, 0, -1.5)))
	blind.target = player
	blind.status.blinded = 100.0
	for i in 5:
		blind._hit_player()
	check(combat.vitals.health == combat.vitals.max_health, "a blind enemy always misses")
	player.combat.invulnerable = true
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

	await _test_bonuses()

	player.combat.forced_enchant_chance = -1.0
	player.combat.forced_crit_chance = -1.0
	await physics(150)
	check(_effects_left() == 0, "effects clean up after themselves (%d left)" % _effects_left())
	remove_tree("user://test_saves")


# --- set bonuses ---

func _test_bonuses() -> void:
	var combat := player.combat
	var bonuses := combat.set_bonuses
	_wear([])
	combat.stats.sets.clear()
	player.global_position = _home

	# without a set nothing wakes
	var a := _enemy(_spot(Vector3(0, 0, -3.0)))
	a.add_glare(EnemyStatus.BLIND_AT)
	a.add_daze(EnemyStatus.STUN_AT)
	a.add_entangle(EnemyStatus.ROOT_AT)
	await physics(2)
	check(bonuses.wings_left == 0.0 and bonuses.plates == 0 and _effects_left() == 0, "without a set no bonus wakes")
	_clear()

	# Pożerające Korzenie: a rooted enemy is drained and heals the player; the vines leap to the nearest enemy
	_wake("nature")
	combat.vitals.health = combat.vitals.max_health - 40.0
	var hurt_at := combat.vitals.health
	var rooted := _enemy(_spot(Vector3(0, 0, -3.0)))
	var next := _enemy(_spot(Vector3(2.5, 0, -3.0)))
	var far := _enemy(_spot(Vector3(-9.0, 0, -3.0)))
	rooted.add_entangle(EnemyStatus.ROOT_AT)
	check(_effects_left("root_feast") == 1, "rooting wakes the devouring roots")
	await physics(80)
	check(rooted.vitals.health < rooted.vitals.max_health, "they drain the rooted enemy")
	check(combat.vitals.health > hurt_at, "and heal the player (%d -> %d)" % [hurt_at, combat.vitals.health])
	check(next.status.entangle > 0 or next.status.is_rooted(), "the vines leap to the nearest enemy")
	check(far.status.entangle == 0, "but not to a far one")
	await physics(90)
	check(_effects_left("root_feast") == 0, "the roots let go with the enemy")
	_clear()
	_sleep()

	# Stalowa Łuska: cracks on enemies nearby give scales; full scales send blows back
	_wake("steel")
	var cracked := _enemy(_spot(Vector3(0, 0, -2.0)))
	var other := _enemy(_spot(Vector3(2.0, 0, -2.0)))
	cracked.add_crack(3)
	await physics(20)
	check(bonuses.scales == 3 and not bonuses.scales_full(), "a scale for every crack nearby (%d)" % bonuses.scales)
	other.add_crack(6)
	await physics(20)
	var es := loot.enchant_set("steel")
	check(bonuses.scales == es.count and bonuses.scales_full(), "up to %d scales" % es.count)
	check(is_equal_approx(bonuses.scale_cut(), es.count * es.guard), "each takes some damage off (%.2f)" % bonuses.scale_cut())
	check(_effects_left("steel_scales") == 1, "the scales are seen")
	combat.invulnerable = false
	combat.vitals.heal_full()
	var before := combat.vitals.health
	combat.receive_hit(30.0, cracked.global_position, 1, cracked)
	var taken := before - combat.vitals.health
	combat.invulnerable = true
	combat.vitals.heal_full()
	var hp := cracked.vitals.health
	await physics(20)
	check(taken > 0.0 and cracked.vitals.health < hp, "a blow bounces back at the attacker in sparks")
	_clear()
	await physics(60)
	check(bonuses.scales == 0 and _effects_left("steel_scales") == 0, "no cracks around: the scales fall off")
	_sleep()

	# Skalny Pancerz: a stone plate for every stun; a plate soaks up a whole blow, shards daze the attacker
	_wake("earth")
	var es_earth := loot.enchant_set("earth")
	for i in es_earth.count + 1:
		_enemy(_spot(Vector3(-2.0 + i, 0, -6.0))).add_daze(EnemyStatus.STUN_AT)
	check(bonuses.plates == es_earth.count, "a plate for every stun, up to %d" % es_earth.count)
	await physics(10)
	check(_effects_left("rock_mail") == 1, "the plates are seen")

	var striker := _enemy(_spot(Vector3(0, 0, -2.0)))
	combat.invulnerable = false
	combat.vitals.heal_full()
	combat.receive_hit(20.0, striker.global_position, 1, striker)
	check(combat.vitals.health == combat.vitals.max_health and bonuses.plates == es_earth.count - 1,
		"a plate soaks up a whole blow")
	await physics(25)
	check(striker.vitals.health < striker.vitals.max_health and striker.status.daze == es_earth.stacks,
		"its shards hurt and daze the attacker")
	for i in es_earth.count - 1:
		combat.receive_hit(20.0, striker.global_position, 1, striker)
	combat.receive_hit(20.0, striker.global_position, 1, striker)
	check(bonuses.plates == 0 and combat.vitals.health < combat.vitals.max_health, "with no plates left blows hurt again")
	combat.invulnerable = true
	combat.vitals.heal_full()
	_clear()  # (its shards would stun the striker at last – and a stun gives a new plate)
	await physics(60)
	check(_effects_left("rock_mail") == 0, "and the mail is gone")
	_sleep()

	# Anielskie Skrzydła: enough blindings grow wings – healing, speed, feathers at enemies that miss
	_wake("light")
	var es_light := loot.enchant_set("light")
	var blind: Enemy
	for i in es_light.trigger - 1:
		blind = _enemy(_spot(Vector3(-1.0 + i, 0, -3.0)))
		blind.add_glare(EnemyStatus.BLIND_AT)
	check(bonuses.wings_left == 0.0, "not before %d blindings" % es_light.trigger)
	blind = _enemy(_spot(Vector3(1.5, 0, -3.0)))
	blind.add_glare(EnemyStatus.BLIND_AT)
	check(bonuses.wings_left > 0.0 and is_equal_approx(combat.speed_factor(), 1.0 + es_light.speed),
		"then wings grow: the player runs faster (x%.1f)" % combat.speed_factor())
	await physics(5)
	check(_effects_left("angel_wings") == 1, "the wings are seen")
	combat.vitals.health = combat.vitals.max_health - 40.0
	hurt_at = combat.vitals.health
	await physics(70)
	check(combat.vitals.health > hurt_at, "they heal the player")
	blind.target = player
	hp = blind.vitals.health
	blind._hit_player()
	await physics(25)
	check(blind.vitals.health < hp, "an enemy that misses gets a feather of light")
	bonuses.wings_left = 0.02
	await physics(50)
	check(combat.speed_factor() == 1.0 and _effects_left("angel_wings") == 0, "the wings fade away")
	_clear()
	_sleep()


## Wakes a set's bonus at full strength (as if three of its enchants were worn).
func _wake(id: String) -> void:
	player.combat.stats._add_set(loot.enchant_set(id), 1.0)


## Puts all set bonuses back to sleep.
func _sleep() -> void:
	player.combat.stats.sets.clear()
	player.combat.set_bonuses.reset()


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


func _untouched(e: Enemy) -> bool:
	return e.vitals.health == e.vitals.max_health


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
