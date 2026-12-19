class_name ItemRarity
extends Resource
## How rare an item is (GDD 8): common, uncommon, rare, epic, legendary. Data files: data/loot/rarities/*.tres.

@export var id := ""
## Translation key of the rarity line on an item ("Common item").
@export var name_key := ""
@export var color := Color.WHITE
## Chance weight when an item drops (only the ratios matter).
@export var weight := 1.0
## Number of random properties (ItemAffix) on the item.
@export var affixes := 0
## Multiplier of the item's main numbers (damage, armour) and property values.
@export var power := 1.0
## Extra materials when salvaged, and whether it gives an essence of its rarity.
@export var salvage_bonus := 0
@export var essence := false
