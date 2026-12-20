class_name Legend
extends Resource
## A legendary item (GDD 8): a fixed name and kind of item with its own enchant, always at level V and never
## taken out (besides the item's usual enchant slots). Data files: data/loot/legends/*.tres.

@export var id := ""
@export var name_key := ""
@export var base: ItemBase
@export var enchant: Enchant

## The colour of its glow and trail: its enchant's.
var color: Color:
	get:
		return enchant.color if enchant else Color(1.0, 0.6, 0.15)
