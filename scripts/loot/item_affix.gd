class_name ItemAffix
extends Resource
## A random property of an item (GDD 8), like "+12 health" or "+5% attack speed".
## Data files: data/loot/affixes/*.tres.

## Stats a property can raise (PlayerStats adds them up):
## health, armor, stamina (flat); damage, attack_speed, crit, health_regen, stamina_regen (percent).
@export var id := ""
## Translation key with one %d for the value, e.g. "+%d health".
@export var name_key := ""
@export var stat := &""
## Value at item level 1 (flat stats grow with the item level, percents grow slowly).
@export var value := 1.0
@export var percent := false
## Slots it may appear on (ItemBase.Slot values); empty = any.
@export var slots: PackedInt32Array = []


func fits(base: ItemBase) -> bool:
	return slots.is_empty() or int(base.slot) in slots
