class_name LootConfig
extends Resource
## Everything about loot (GDD 8, 9): rarities, kinds of items, enchants, legends, drop chances, the bag,
## and the materials items are salvaged into. Data file: data/loot/default.tres.

@export var rarities: Array[ItemRarity] = []
@export var bases: Array[ItemBase] = []
@export var enchants: Array[Enchant] = []
@export var legends: Array[Legend] = []
## Enchant sets (three of a set's enchants on one item wake its bonus).
@export var sets: Array[EnchantSet] = []
## The kind a new character starts with in its hand.
@export var starter := "sword"

@export_group("Drops")
## Chance that a defeated enemy drops a bag (times its kind's xp_factor, at most max_drop_chance).
@export var drop_chance := 0.4
@export var max_drop_chance := 0.9
## Chance of a second item in the same bag.
@export var second_item_chance := 0.15
## Chance that an item gets one enchant slot more than its rarity gives.
@export var extra_slot_chance := 0.03
## Chance that a defeated enemy leaves an enchant (times its kind's xp_factor).
@export var enchant_drop_chance := 0.02

@export_group("Enchanter")
## Putting an enchant into an item costs the item's main material (of its tier): this many plus the enchant's
## level...
@export var place_material := 2
## ...and one essence; essence_of_level[level] is the rarity whose essence it takes (levels I..V).
@export var essence_of_level: PackedStringArray = ["", "uncommon", "uncommon", "rare", "rare", "epic"]
## Raising an enchant from level L costs upgrade_essences * L essences of the next level's rarity.
@export var upgrade_essences := 2

@export_group("Bag and materials")
@export var bag_size := 30
## Levels per material tier (1-10 copper, 10-20 iron... GDD 9) and the number of tiers.
@export var levels_per_tier := 10
@export var tiers := 6
## Material families and the colour of each tier (items made of it get that colour).
@export var families: PackedStringArray = ["ore", "leather", "wood", "cloth", "gem", "herb"]
@export var tier_colors := {}


func rarity(id: String) -> ItemRarity:
	for r in rarities:
		if r.id == id:
			return r
	return null


func base(id: String) -> ItemBase:
	for b in bases:
		if b.id == id:
			return b
	return null


func enchant_set(id: String) -> EnchantSet:
	for s in sets:
		if s.id == id:
			return s
	return null


func enchant(id: String) -> Enchant:
	for e in enchants:
		if e.id == id:
			return e
	return null


func legend(id: String) -> Legend:
	for l in legends:
		if l.id == id:
			return l
	return null


## Material tier (1..tiers) of an item level.
func tier_of(level: int) -> int:
	return clampi((maxi(level, 1) - 1) / levels_per_tier + 1, 1, tiers)


## Colour of a material family at a tier.
func tier_color(family: String, tier: int) -> Color:
	var colors: PackedColorArray = tier_colors.get(family, PackedColorArray())
	if colors.is_empty():
		return Color.GRAY
	return colors[clampi(tier - 1, 0, colors.size() - 1)]


## Id of a material: "ore_2" (family and tier) or "essence_rare".
static func material_id(family: String, tier: int) -> String:
	return "%s_%d" % [family, tier]


static func essence_id(rarity_id: String) -> String:
	return "essence_" + rarity_id


## Translation key of a material's name: MAT_ORE_2, MAT_ESSENCE_RARE.
static func material_key(id: String) -> String:
	return "MAT_" + id.to_upper()
