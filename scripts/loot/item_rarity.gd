class_name ItemRarity
extends Resource
## How rare an item is (GDD 8): common, uncommon, rare, epic, legendary. Data files: data/loot/rarities/*.tres.

@export var id := ""
## Translation key of the rarity line on an item ("Common item").
@export var name_key := ""
@export var color := Color.WHITE
## Chance weight when an item drops (only the ratios matter).
@export var weight := 1.0
## Number of enchant slots on the item (a few items get one more, LootConfig.extra_slot_chance).
@export var slots := 0
## Multiplier of the item's base numbers (damage, armour, health): a little higher for rarer items.
@export var power := 1.0
## Extra materials when salvaged, and whether it gives an essence of its rarity.
@export var salvage_bonus := 0
@export var essence := false
