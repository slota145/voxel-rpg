class_name LootRoller
extends RefCounted
## Makes loot (GDD 8): whether a defeated enemy drops something, what kind, how rare, how many enchant slots;
## and whether it leaves an enchant.
## Pure logic with a random number generator passed in (tests seed it).

var config: LootConfig
var combat: CombatConfig


func _init(loot_config: LootConfig, combat_config: CombatConfig) -> void:
	config = loot_config
	combat = combat_config


## Items dropped by a defeated enemy (often none).
func drop(type: EnemyType, enemy_level: int, rng: RandomNumberGenerator) -> Array[Item]:
	var result: Array[Item] = []
	if not type.drops_items:
		return result
	var chance := minf(config.max_drop_chance, config.drop_chance * type.xp_factor)
	if rng.randf() >= chance:
		return result
	result.append(make(enemy_level, rng))
	if rng.randf() < config.second_item_chance:
		result.append(make(enemy_level, rng))
	return result


## Materials left by a defeated enemy or animal (EnemyType.drops): material id -> count; often {}.
func drop_materials(type: EnemyType, enemy_level: int, rng: RandomNumberGenerator) -> Dictionary:
	var result := {}
	if type.drops.is_empty() or rng.randf() >= type.drops_chance:
		return result
	var tier := config.tier_of(enemy_level)
	for family: String in type.drops:
		var range_: Vector2i = type.drops[family]
		result[LootConfig.material_id(family, tier)] = rng.randi_range(range_.x, range_.y)
	return result


## One random item of a level.
func make(level: int, rng: RandomNumberGenerator, forced_rarity: ItemRarity = null) -> Item:
	var rarity := forced_rarity if forced_rarity else _pick_rarity(rng)
	var legend: Legend = null
	var base: ItemBase
	if rarity.id == "legendary" and not config.legends.is_empty():
		legend = config.legends[rng.randi() % config.legends.size()]
		base = legend.base
	else:
		base = _pick_base(rng)
	var item := Item.new(base, rarity, level)
	item.legend = legend
	_roll_slots(item, rng)
	return item


## An item of a chosen kind, rarity and level (developer mode); a legend sets its
## own kind and makes it legendary.
func make_custom(base: ItemBase, rarity: ItemRarity, level: int, rng: RandomNumberGenerator, legend: Legend = null) -> Item:
	if legend:
		base = legend.base
		rarity = config.rarity("legendary")
	var item := Item.new(base, rarity, level)
	item.legend = legend
	_roll_slots(item, rng)
	return item


## What a chest gives (GDD 5.3): items of a level, the first one at least of a rarity (an index in the config's
## rarities, 0 = any), and maybe an enchant (any one, with a chance): {"items": Array[Item], "enchant": Enchant or null}.
func chest(level: int, count: int, min_rarity: int, enchant_chance: float, rng: RandomNumberGenerator,
		sets: Array[String] = [], set_share := 0.0) -> Dictionary:
	var items: Array[Item] = []
	for k in count:
		var rarity := _pick_rarity(rng)
		if k == 0 and min_rarity > 0:
			var at_least := clampi(min_rarity, 0, config.rarities.size() - 1)
			if config.rarities.find(rarity) < at_least:
				rarity = _pick_rarity_from(at_least, rng)
		items.append(make(level, rng, rarity))
	var found: Enchant = null
	if not config.enchants.is_empty() and rng.randf() < enchant_chance:
		found = pick_enchant(rng, sets, set_share)
	return {"items": items, "enchant": found}


## Any enchant; with favoured sets, that share of picks comes from them (as in a dungeon).
func pick_enchant(rng: RandomNumberGenerator, sets: Array[String] = [], set_share := 0.0) -> Enchant:
	if not sets.is_empty() and rng.randf() < set_share:
		var pool := config.enchants.filter(func(e: Enchant) -> bool: return e.set_id in sets)
		if not pool.is_empty():
			return pool[rng.randi() % pool.size()]
	return config.enchants[rng.randi() % config.enchants.size()]


## A rarity from an index up, by their weights.
func _pick_rarity_from(lowest: int, rng: RandomNumberGenerator) -> ItemRarity:
	var total := 0.0
	for i in range(lowest, config.rarities.size()):
		total += config.rarities[i].weight
	var x := rng.randf() * total
	for i in range(lowest, config.rarities.size()):
		x -= config.rarities[i].weight
		if x < 0.0:
			return config.rarities[i]
	return config.rarities[lowest]


## An enchant left by a defeated enemy (rarely; stronger kinds more often), or null.
func drop_enchant(type: EnemyType, rng: RandomNumberGenerator, sets: Array[String] = [], set_share := 0.0) -> Enchant:
	if not type.drops_items or config.enchants.is_empty() or rng.randf() >= config.enchant_drop_chance * type.xp_factor:
		return null
	return pick_enchant(rng, sets, set_share)


func _pick_rarity(rng: RandomNumberGenerator) -> ItemRarity:
	var total := 0.0
	for r in config.rarities:
		total += r.weight
	var x := rng.randf() * total
	for r in config.rarities:
		x -= r.weight
		if x < 0.0:
			return r
	return config.rarities[0]


func _pick_base(rng: RandomNumberGenerator) -> ItemBase:
	var total := 0.0
	for b in config.bases:
		total += b.weight
	var x := rng.randf() * total
	for b in config.bases:
		x -= b.weight
		if x < 0.0:
			return b
	return config.bases[0]


## A few items get one enchant slot more than their rarity gives.
func _roll_slots(item: Item, rng: RandomNumberGenerator) -> void:
	if rng.randf() < config.extra_slot_chance:
		item.set_slot_count(item.rarity.slots + 1)


## A new character's first weapon: a common one-handed sword.
func starter_weapon() -> Item:
	return Item.new(config.base(config.starter), config.rarities[0], 1)
