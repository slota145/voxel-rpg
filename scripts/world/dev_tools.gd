class_name DevTools
extends RefCounted
## Developer mode (switched on in Options): shortcuts for trying the game out, used by the DevMenu.
## Items, the character, enemies and animals, materials and the world. Works on a running World.

## Steps of the level buttons and the range of levels.
const MAX_LEVEL := 60
## How far (columns) "discover shrines" and "reveal the map" reach.
const DISCOVER_RADIUS := 2400.0
const REVEAL_RADIUS := 1200.0
## Where summoned enemies stand: metres in front of the player, spread sideways.
const SUMMON_DISTANCE := 6.0
const SUMMON_SPREAD := 1.6

var world: World
var rng := RandomNumberGenerator.new()


func _init(target: World) -> void:
	world = target
	rng.randomize()


# --- items ---

## Makes an item and puts it into the bag; returns it, or null when the bag is full.
func create_item(base: ItemBase, rarity: ItemRarity, level: int, legend: Legend = null) -> Item:
	var item := world.loot_roller.make_custom(base, rarity, clampi(level, 1, MAX_LEVEL), rng, legend)
	return item if _add(item) else null


## Random items of a level (rarity as in loot); returns how many fit into the bag.
func random_items(count: int, level: int) -> int:
	var added := 0
	for i in count:
		if _add(world.loot_roller.make(clampi(level, 1, MAX_LEVEL), rng)):
			added += 1
	return added


## One of every legend at a level; returns how many fit into the bag.
func all_legends(level: int) -> int:
	var added := 0
	for legend in world.loot_config.legends:
		if create_item(legend.base, null, level, legend):
			added += 1
	return added


## Every enchant into the collection, at a level (1..5); returns how many.
func all_enchants(level: int) -> int:
	var inv := world.inventory
	for e in world.loot_config.enchants:
		inv.enchants[e.id] = {"level": clampi(level, 1, Enchant.MAX_LEVEL), "copies": 0}
	inv.changed.emit()
	world.mark_character_changed()
	return world.loot_config.enchants.size()


## Empties the bag (worn items stay); returns how many items were taken away.
func empty_bag() -> int:
	var inv := world.inventory
	var count := inv.item_count()
	for i in inv.bag.size():
		inv.bag[i] = null
	inv.changed.emit()
	world.mark_character_changed()
	return count


func _add(item: Item) -> bool:
	if not world.inventory.add(item):
		return false
	world.mark_character_changed()
	return true


# --- character ---

func set_level(value: int) -> void:
	var lvl := world.level
	lvl.level = clampi(value, 1, MAX_LEVEL)
	lvl.xp = 0
	world.player().combat.set_level(lvl.level, world.inventory)
	world.mark_character_changed()


## Adds experience like a kill would (levels up when it is enough).
func add_xp(amount: int) -> void:
	if world.level.add_xp(amount) > 0:
		world.player().combat.set_level(world.level.level, world.inventory)
	world.mark_character_changed()


func heal() -> void:
	world.player().combat.vitals.heal_full()


func set_invulnerable(on: bool) -> void:
	world.player().combat.invulnerable = on


func set_endless_stamina(on: bool) -> void:
	world.player().combat.endless_stamina = on


# --- enemies and animals ---

## Every enemy and animal kind living in the biomes (without repeats), enemies first.
func enemy_types() -> Array[EnemyType]:
	var result: Array[EnemyType] = []
	var animals: Array[EnemyType] = []
	for biome in world.generator.regions.config.biomes:
		for type in biome.enemies:
			_collect(result, type)
		for type in biome.animals:
			_collect(animals, type)
	for type in animals:
		if not type in result:
			result.append(type)
	return result


func _collect(list: Array[EnemyType], type: EnemyType) -> void:
	if type and not type in list:
		list.append(type)
	if type:
		for other: Resource in type.camp_mix:
			var mixed := other as EnemyType
			if mixed and not mixed in list:
				list.append(mixed)


## Puts enemies (or animals, which go to the animal spawner) in front of the player; returns them.
func summon(type: EnemyType, level: int, count: int) -> Array[Enemy]:
	var result: Array[Enemy] = []
	var p := world.player()
	var forward := p.combat.facing_dir()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var spawner := world.animals if type.flees else world.spawner
	var spread := maxf(SUMMON_SPREAD, type.size * 1.4)  # big ones do not stand inside each other
	for i in count:
		var offset := (i - (count - 1) * 0.5) * spread
		var at := p.global_position + forward * (SUMMON_DISTANCE + type.size) + side * offset
		result.append(spawner.spawn_enemy(type, clampi(level, 1, MAX_LEVEL), at))
	return result


## Takes every enemy and animal away.
func remove_enemies() -> void:
	world.spawner.clear_all()
	world.animals.clear_all()
	world.sea.spawner.clear_all()


## Stops (or lets again) enemy camps and animals from appearing; switching off also clears them.
func set_enemies_off(on: bool) -> void:
	world.enemies_off = on
	if on:
		remove_enemies()
	if not world.loading:
		world.spawner.active = not on
		world.animals.active = not on
		world.sea.spawner.active = not on


# --- materials ---

## Every material id: families × tiers, then the essences.
func material_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	var config := world.loot_config
	for family in config.families:
		for tier in range(1, config.tiers + 1):
			ids.append(LootConfig.material_id(family, tier))
	for r in config.rarities:
		if r.essence:
			ids.append(LootConfig.essence_id(r.id))
	return ids


func add_material(id: String, amount: int) -> void:
	world.inventory.add_materials({id: amount})
	world.mark_character_changed()


func clear_materials() -> void:
	world.inventory.materials.clear()
	world.inventory.changed.emit()
	world.mark_character_changed()


## Lets every gathered spot grow back at once.
func regrow_spots() -> void:
	world.progress.gathered.clear()
	world.gathering.update()


# --- world ---

## Discovers the shrines in the player's region and the regions around it; returns how many were new.
func discover_shrines() -> int:
	var found := 0
	for shrine in world.generator.places.shrines_near(world.generator, world.player_column(), DISCOVER_RADIUS):
		if not world.progress.has_shrine(shrine.id):
			world.discover_shrine(shrine)
			found += 1
	return found


## Reveals the map far around the player.
func reveal_map() -> void:
	world.exploration.reveal(world.player_column(), REVEAL_RADIUS)
	world.refresh_map()


## Takes the player to the nearest land of a biome; false when none was found.
func teleport_to_biome(biome: String) -> bool:
	var spot := world.generator.find_biome(biome)
	if spot == Vector2i.MAX:
		return false
	world.teleport(spot)
	return true


## Takes the player in front of the enchanter of the nearest village; false when there is none around.
func teleport_to_enchanter() -> bool:
	var column := world.player_column()
	var best := Vector2i.MAX
	for s in world.generator.places.sites_around(world.generator, column):
		if s.enchanter != Vector2i.MAX and (best == Vector2i.MAX or Vector2(s.enchanter - column).length() < Vector2(best - column).length()):
			best = s.enchanter
	if best == Vector2i.MAX:
		return false
	var sites := world.generator.places.sites(world.generator, world.generator.regions.region_at(best.x, best.y))
	var towards := Vector2(sites.capital - best).normalized()
	world.teleport(best + Vector2i((towards * 5.0).round()))
	return true


## Takes the player onto the pier of the nearest harbour; false when there is none around.
func teleport_to_harbor() -> bool:
	var harbor := world.sea.harbors.nearest(world.player_column(), DISCOVER_RADIUS)
	if harbor == null:
		return false
	world.teleport(harbor.shore)
	return true


## Kinds of sea enemies.
func sea_types() -> Array[EnemyType]:
	var camps := world.sea.spawner.camps
	return [camps.pirate, camps.shark, camps.serpent, camps.kraken]


## Puts a sea enemy ahead of the player's ship; false when they are not sailing or there is no deep water.
func summon_at_sea(type: EnemyType, level: int) -> bool:
	if not world.sea.sailing():
		return false
	var ship := world.sea.ship
	for turn: float in [0.0, 0.7, -0.7, 1.5, -1.5, PI]:
		var at := ship.global_position + ShipDrive.bow(ship).rotated(Vector3.UP, turn) * 36.0
		if ShipDrive.sea_depth(world.generator, at) >= 2.0:
			world.sea.spawner.spawn(type, clampi(level, 1, MAX_LEVEL), at)
			return true
	return false


## Closes the menus and opens the enchanter's bag right where the player stands.
func open_enchanter() -> void:
	world.dev_open_enchanter()


## Takes the player back to where the world starts.
func teleport_to_start() -> void:
	world.teleport(world.generator.find_spawn())


## Ids of the biomes, for the teleport buttons.
func biome_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for biome in world.generator.regions.config.biomes:
		ids.append(biome.id)
	return ids

