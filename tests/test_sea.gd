extends "res://tests/test_base.gd"
## The sea (GDD 11.1): harbours on the coasts, camps of sea enemies, how a ship sails and runs aground, the balls'
## arcs; and in the world going on board, sailing, broadsides, sinking a pirate, beasts biting, the kraken's fight,
## landing, mooring, the player's ship going down and coming back.

const STEP := 1.0 / 60.0

var combat: CombatConfig = load("res://data/combat/default.tres")
var config: ShipConfig = load("res://data/sea/ship.tres")
var world: Node
var player: Player
var sea: Sea


func run() -> void:
	_test_data()
	for seed_value in [1, 42, 1234]:
		_test_places(TerrainGenerator.new(seed_value), seed_value)
	_test_drive()
	_test_balls()
	await _test_world()


func _test_data() -> void:
	var kinds := {"pirate_ship": "PirateShip", "shark": "SeaBeast", "sea_serpent": "SeaBeast", "kraken": "Kraken"}
	for id: String in kinds:
		var type: EnemyType = load("res://data/sea/%s.tres" % id)
		var foe := SeaFoe.make(type)
		check((foe.get_script() as Script).get_global_name() == kinds[id], id + " gets its own node")
		foe.free()
		check(TranslationServer.translate(type.name_key) != type.name_key, "translated: " + type.name_key)
		for family: String in type.drops:
			check(family in load("res://data/loot/default.tres").families, "%s leaves known materials" % id)


func _test_places(gen: TerrainGenerator, seed_value: int) -> void:
	var harbors := Harbors.new(gen)
	var spawn := gen.find_spawn()
	var list := harbors.near(spawn, 1600.0)
	check(list.size() >= 8, "seed %d: harbours on the coasts (%d)" % [seed_value, list.size()])
	check(harbors.nearest(spawn, 800.0) != null, "seed %d: one within 400 m of the start" % seed_value)
	var good := true
	for h in list:
		good = good and ShipDrive.sea_depth(gen, h.start()) < 0.0 and ShipDrive.sea_depth(gen, h.berth()) > config.draft
		var drive := ShipDrive.new()
		drive.setup(gen, config)
		drive.piers = [h]
		good = good and drive.trouble(h.berth(), h.heading()) == 0.0
	var apart := true
	for a in list:
		for b in list:
			apart = apart and (a == b or Vector2(a.shore - b.shore).length() >= Harbors.SPACING)
	check(apart, "seed %d: harbours keep apart" % seed_value)
	check(good, "seed %d: piers start on land, their ships float free" % seed_value)
	var again := Harbors.new(TerrainGenerator.new(seed_value))
	check(again.nearest(spawn, 800.0).shore == list[0].shore, "seed %d: always the same places" % seed_value)
	var camps := SeaCamps.new(gen, harbors)
	var kinds := {}
	var in_sea := true
	for camp in camps.near(spawn, 2500.0):
		kinds[camp.type.id] = int(kinds.get(camp.type.id, 0)) + 1
		in_sea = in_sea and gen.height_at(camp.column.x, camp.column.y) <= gen.config.sea_level - 5 \
			and harbors.nearest(camp.column, SeaCamps.SAFE) == null
	check(kinds.size() == 4, "seed %d: every kind of sea enemy lives there %s" % [seed_value, kinds])
	check(in_sea, "seed %d: in deep water away from harbours" % seed_value)
	check(int(kinds["kraken"]) * 4 < int(kinds["pirate_ship"]), "seed %d: krakens are rare" % seed_value)


func _test_drive() -> void:
	var gen := TerrainGenerator.new(42)
	var harbor := Harbors.new(gen).nearest(gen.find_spawn(), 1600.0)
	var node := Node3D.new()
	node.position = harbor.berth()
	node.rotation.y = harbor.heading()
	var drive := ShipDrive.new()
	drive.setup(gen, config)
	drive.piers = [harbor]
	for i in 360:
		drive.step(node, STEP, 1.0, 0.0)
	check(is_equal_approx(drive.speed, config.speed) and node.position.distance_to(harbor.berth()) > 20.0, "full sail takes it out to sea")
	var yaw := node.rotation.y
	for i in 60:
		drive.step(node, STEP, 1.0, 1.0)
	check(wrapf(node.rotation.y - yaw, -PI, PI) < -0.2, "the rudder to the right turns it right")
	for i in 600:
		drive.step(node, STEP, 0.0, 0.0)
	check(absf(drive.speed) < 0.01, "with the sails down it stops")
	# straight at the shore
	node.position = harbor.start() + harbor.forward() * 40.0 - harbor.side() * 12.0
	node.rotation.y = harbor.heading() + PI
	var ran_aground := false
	for i in 1200:
		drive.step(node, STEP, 1.0, 0.0)
		ran_aground = ran_aground or drive.aground
	check(ran_aground and drive.trouble(node.position, node.rotation.y) < 0.6, "the shore stops it")
	var stuck := node.position
	for i in 400:
		drive.step(node, STEP, -1.0, 0.0)
	check(node.position.distance_to(stuck) > 4.0, "and it can back off")
	node.free()


func _test_balls() -> void:
	var from := Vector3(0, 2, 0)
	var to := Vector3(30, 0, -12)
	var time := Cannonball.flight_time(32.0, 32.0)
	var v := Cannonball.launch(from, to, time)
	var at := from + v * time - Vector3(0, 0.5 * Cannonball.GRAVITY * time * time, 0)
	check(at.distance_to(to) < 0.01, "a ball falls where it was aimed")
	check(ShipModel.hull_has(Vector3(1, 1, 5)) and not ShipModel.hull_has(Vector3(4, 1, 0)) and not ShipModel.hull_has(Vector3(0, 9, 0)),
		"the hull's shape")


# --- in the world ---

func _at_sea() -> Array[Node]:
	var list: Array[Node] = []
	for child in sea.get_children():
		if child.has_method("_physics_process") and not child is SeaSpawner:
			list.append(child)
	for child in sea.spawner.get_children():
		if child.has_method("_physics_process"):
			list.append(child)
	return list


## Lets the sea live for a while without waiting for real time; stops early when done() says so.
func _sail(seconds: float, done := Callable()) -> bool:
	for i in int(seconds / STEP):
		for node in _at_sea():
			if is_instance_valid(node) and not node.is_queued_for_deletion():
				node._physics_process(STEP)
		if i % 20 == 0:
			await process_frame
		if done.is_valid() and done.call():
			return true
	return false


func _open_water() -> Vector3:
	return sea.ship.harbor.berth() + sea.ship.harbor.forward() * 38.0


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
	sea = world.sea
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	world.spawner.active = false
	world.spawner.clear_all()
	world.animals.active = false
	world.animals.clear_all()
	sea.spawner.active = false
	sea.spawner.clear_all()
	var gen: TerrainGenerator = world.generator
	var harbor := sea.harbors.nearest(world.player_column(), 1600.0)
	player.global_position = harbor.gangway() + Vector3(0, 0.8, 0)
	world.update_shrines()
	var view: HarborView = sea.views.get(harbor.id)
	check(view != null and view.has_ship(), "the harbour stands there with its ship")
	if view == null:
		return
	player.global_position = view.landing()
	await wait_frames(2)
	for i in 20:
		await physics_frame
	check(player.is_on_floor() and player.global_position.y > 0.5, "the pier can be walked on")
	world.update_gathering(0.0)
	var prompt: GatherPrompt = world.get_node("%GatherPrompt")
	check(prompt.visible and prompt.action == "BOARD", "at the ship the button says Board")
	check((world.get_node("%Minimap") as Minimap).harbors.has(harbor.column()), "the minimap shows the harbour")
	var touch: TouchControls = world.get_node("%TouchControls")
	world.use_interaction()
	check(sea.sailing() and player.frozen and not view.has_ship(), "on board: the ship left its berth's place")
	check(touch.get_node("%Attack").visible and not touch.get_node("%Jump").visible, "touch: only the gun button stays")
	var ship := sea.ship
	check(ship.hull.max_health == ship.max_hull() and ship.global_position.distance_to(harbor.berth()) < 1.0, "a whole ship at the berth")
	# sailing by the stick
	player.input.move = Vector2(0, -1)
	await _sail(4.0)
	player.input.move = Vector2.ZERO
	check(is_equal_approx(ship.sail, 1.0) and ship.drive.speed > 5.0, "the stick up opens the sails, they stay open")
	check(player.global_position.distance_to(ship.global_position) < 7.0, "the player stands at the helm")
	# guns
	ship.position = _open_water()
	ship.rotation.y = 0.0
	ship.sail = 0.0
	ship.drive.speed = 0.0
	ship.update_aim(0.0, -0.3)
	check(ship.aim_side == 0 and not ship.fire(), "looking ahead aims no guns")
	ship.update_aim(-PI * 0.5, -0.3)
	check(ship.aim_side == 1 and ship.aim_at.x > ship.position.x + 10.0, "looking right aims the right side")
	var near := ship.aim_at.distance_to(ship.position)
	ship.update_aim(-PI * 0.5, 0.0)
	check(ship.aim_at.distance_to(ship.position) > near + 5.0, "looking higher shoots further")
	ship.update_aim(PI * 0.5, -0.3)
	check(ship.aim_side == -1 and ship.fire(), "looking left fires the left side")
	check(not ship.fire() and not ship.loaded(-1) and ship.loaded(1), "it loads again, the other side is ready")
	# a pirate
	var level_before: int = world.level.xp + world.level.level * 100000
	var pirate: PirateShip = sea.spawner.spawn(sea.spawner.camps.pirate, 1, ship.position + Vector3(20, 0, 0))
	pirate.set_physics_process(false)
	pirate.rotation.y = 0.0
	var hp := pirate.vitals.health
	ship.loading = [0.0, 0.0]
	player.camera_rig.yaw = -PI * 0.5
	ship.update_aim(-PI * 0.5, -0.5)
	check(ship.aim_at.distance_to(pirate.global_position) < 2.5, "the aim is drawn to the pirate")
	pirate.position = pirate.home
	ship.fire()
	for i in 150:  # only the ship and the balls move
		for node in _at_sea():
			if is_instance_valid(node) and not node is PirateShip and not node.is_queued_for_deletion():
				node._physics_process(STEP)
		if i % 20 == 0:
			await process_frame
	check(pirate.vitals.health <= hp - ship.ball_damage() * 2.0, "the broadside hits (%d of %d left)" % [pirate.vitals.health, hp])
	pirate.set_physics_process(true)
	player.combat.invulnerable = true
	var shot_at := [false]
	await _sail(25.0, func() -> bool:
		for node in _at_sea():
			if node is Cannonball and (node as Cannonball).hostile:
				shot_at[0] = true
		return shot_at[0])
	check(shot_at[0] and pirate.chasing, "the pirate circles and fires back")
	check(gen != null and pirate.drive.trouble(pirate.position, pirate.rotation.y) < 0.01, "without running aground")
	pirate.take_hit(99999.0, pirate.global_position)
	check(pirate.is_dead() and world.level.xp + world.level.level * 100000 > level_before, "sinking it gives experience")
	var bags: Array = world.loot_bags()
	check(not bags.is_empty(), "its cargo floats on the water")
	if not bags.is_empty():
		var bag: LootBag = bags[0]
		bag.global_position = Vector3(ship.global_position.x + 4.0, ship.water, ship.global_position.z)
		world.update_loot()
		await wait_frames(1)
		check(world.loot_bags().size() < bags.size(), "picked up from the deck")
	await _sail(ShipModel.SINK_TIME + 0.2)
	# beasts
	player.combat.invulnerable = false
	for type: EnemyType in [sea.spawner.camps.shark, sea.spawner.camps.serpent]:
		ship.position = _open_water()
		ship.drive.speed = 0.0
		ship.hull.heal_full()
		var beast: SeaBeast = sea.spawner.spawn(type, 1, ship.position + Vector3(12, 0, 4))
		var bitten := await _sail(30.0, func() -> bool: return ship.hull.health < ship.hull.max_health)
		check(bitten, "%s bites the hull" % type.id)
		check(beast.struck_by(Vector3(beast.global_position.x + 0.5, beast.water, beast.global_position.z)), "a ball right by it hits")
		beast.take_hit(99999.0, beast.global_position)
		await _sail(2.0)
	# the kraken
	ship.position = _open_water()
	ship.hull.heal_full()
	var kraken: Kraken = sea.spawner.spawn(sea.spawner.camps.kraken, 1, ship.position + ship.harbor.forward() * 20.0)
	await _sail(1.5)
	check(kraken.state == Kraken.State.ARMS and kraken.arms.size() == Kraken.ARMS, "the kraken wakes: four arms rise")
	var hud: PlayerHud = world.get_node("%PlayerHud")
	check(hud.sea_boss == kraken and hud.sea_boss_shown(), "its bar shows")
	check(not kraken.struck_by(kraken.global_position) and not kraken.exposed(), "the kraken itself can't be hit yet")
	var slammed := await _sail(14.0, func() -> bool: return ship.hull.health < ship.hull.max_health)
	check(slammed, "an arm slams a ship that stays under it")
	for arm in kraken.arms.duplicate():
		if is_instance_valid(arm):
			arm.take_hit(99999.0, arm.global_position)
	var up := await _sail(5.0, func() -> bool: return kraken.exposed())
	check(up and kraken.struck_by(kraken.aim_point()), "with its arms cut off the head comes up and can be hit")
	var kraken_hp := kraken.vitals.health
	kraken.take_hit(50.0, kraken.aim_point())
	check(kraken.vitals.health < kraken_hp, "it bleeds")
	var again := await _sail(Kraken.HEAD_TIME_CUT + 4.0, func() -> bool: return kraken.state == Kraken.State.ARMS)
	check(again, "it dives and the arms are back")
	ship.position += ship.harbor.forward() * (Kraken.LEASH + 40.0)
	await _sail(0.2)
	check(not kraken.awake() and kraken.vitals.health == kraken.vitals.max_health and not hud.sea_boss_shown(), "far away it gives up")
	ship.position = _open_water()
	await _sail(1.0)
	for arm in kraken.arms.duplicate():
		if is_instance_valid(arm):
			arm.take_hit(99999.0, arm.global_position)
	await _sail(5.0, func() -> bool: return kraken.exposed())
	var before: int = world.loot_bags().size()
	kraken.take_hit(99999.0, kraken.aim_point())
	check(kraken.is_dead() and world.loot_bags().size() == before + 1 and not hud.sea_boss_shown(), "defeated, it leaves a treasure")
	check((world.loot_bags()[before] as LootBag).items.size() == 3, "three items in it")
	sea.spawner.clear_all()
	await wait_frames(2)
	# landing by a shore and going on board again
	ship.hull.heal_full()
	ship.position = harbor.start() + harbor.forward() * 24.0 - harbor.side() * 30.0
	ship.rotation.y = harbor.heading() + PI
	player.input.move = Vector2(0, -1)
	await _sail(9.0)
	player.input.move = Vector2.ZERO
	ship.sail = 0.0
	ship.drive.speed = 0.0
	var spot := sea.landing_spot()
	check(spot != Vector3.INF, "by the shore one can go on land")
	if spot != Vector3.INF:
		sea.land(spot)
		check(not sea.sailing() and not player.frozen and sea.ship == ship, "on land, the ship at anchor")
		check(not touch.get_node("%Jump").visible == false, "touch buttons are back")
		check(sea.interaction().get("kind", "") == "anchored", "it can be boarded again from the shore")
		sea.use(sea.interaction())
		check(sea.sailing(), "back on board")
	# mooring
	ship.position = harbor.berth()
	ship.drive.speed = 0.0
	check(sea.interaction().get("kind", "") == "dock", "at a harbour the button moors the ship")
	sea.use(sea.interaction())
	await wait_frames(2)
	check(sea.ship == null and view.has_ship() and not player.frozen, "the ship is back at its berth")
	# going down
	sea.board(harbor)
	ship = sea.ship
	ship.position = _open_water()
	ship.take_hit(99999.0, ship.global_position + Vector3(1, 1, 0))
	await wait_frames(2)
	check(sea.ship == null and not player.frozen and not world.dead, "sunk: the player swims, alive")
	check(not view.has_ship() and not sea.ship_home(harbor), "its harbour is empty")
	player.global_position = view.landing()
	check(sea.interaction().get("kind", "") == "wait", "the pier says when it comes back")
	sea._physics_process(config.return_time + 1.0)
	check(view.has_ship() and sea.interaction().get("kind", "") == "board", "after a minute it waits there again")
	# travelling away leaves the ship at home
	sea.board(harbor)
	world.teleport(gen.find_spawn())
	check(sea.ship == null and world.loading, "travelling from the deck leaves the ship")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	check(not player.frozen, "and the player walks again")
	world.exploration.reveal(harbor.shore, 60.0)
	world.open_map()
	var map: WorldMap = world.get_node("%WorldMap")
	for i in 900:
		await process_frame
		if map.is_built():
			break
	check(map.harbor_markers().has(harbor.id), "the world map shows the discovered harbour")
