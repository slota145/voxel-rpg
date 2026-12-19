class_name LootRoller
extends RefCounted
## Makes loot (GDD 8): whether a defeated enemy drops something, what kind, how rare, which properties.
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
	_add_affixes(item, rng)
	return item


## An item of a chosen kind, rarity and level with random properties (developer mode); a legend sets its
## own kind and makes it legendary.
func make_custom(base: ItemBase, rarity: ItemRarity, level: int, rng: RandomNumberGenerator, legend: Legend = null) -> Item:
	if legend:
		base = legend.base
		rarity = config.rarity("legendary")
	var item := Item.new(base, rarity, level)
	item.legend = legend
	_add_affixes(item, rng)
	return item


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


func _add_affixes(item: Item, rng: RandomNumberGenerator) -> void:
	var pool: Array[ItemAffix] = []
	for a in config.affixes:
		if a.fits(item.base):
			pool.append(a)
	for i in mini(item.rarity.affixes, pool.size()):
		var affix: ItemAffix = pool.pop_at(rng.randi() % pool.size())
		item.affixes.append({"id": affix.id, "value": affix_value(affix, item.level, item.rarity, rng.randf())})


## Value of a property on an item; roll: 0..1 (worst..best).
func affix_value(affix: ItemAffix, level: int, rarity: ItemRarity, roll: float) -> int:
	var v := affix.value * rarity.power * lerpf(config.roll_low, 1.0, roll)
	if affix.percent:
		v *= 1.0 + 0.01 * float(level - 1)
	else:
		v *= combat.level_scale(level)
	return maxi(1, roundi(v))


## A new character's first weapon: a common one-handed sword.
func starter_weapon() -> Item:
	return Item.new(config.base(config.starter), config.rarities[0], 1)
