class_name Item
extends RefCounted
## One item (GDD 8): a kind (ItemBase), rarity, level, random properties and maybe a legend.
## Saved inside the character (to_dict). Pure data; numbers grow with the item level like enemies do
## (CombatConfig.level_scale).

var base: ItemBase
var rarity: ItemRarity
var level := 1
## Random properties: [{"id": affix id, "value": int}].
var affixes: Array[Dictionary] = []
var legend: Legend


func _init(item_base: ItemBase = null, item_rarity: ItemRarity = null, item_level := 1) -> void:
	base = item_base
	rarity = item_rarity
	level = maxi(1, item_level)


## The item's name, already translated (legends have their own names).
func display_name() -> String:
	if legend:
		return tr(legend.name_key)
	return tr(base.name_key)


## Damage of one light hit (weapons).
func damage(combat: CombatConfig) -> float:
	return roundf(base.damage * combat.level_scale(level) * rarity.power)


func armor(combat: CombatConfig) -> float:
	return roundf(base.armor * combat.level_scale(level) * rarity.power)


## Sum of the item's properties raising a stat.
func stat(config: LootConfig, stat_id: StringName) -> int:
	var total := 0
	for a in affixes:
		var affix := config.affix(str(a.id))
		if affix and affix.stat == stat_id:
			total += int(a.value)
	return total


## Character level needed to wear it.
func required_level() -> int:
	return level


func is_two_handed() -> bool:
	return base.two_handed


func to_dict() -> Dictionary:
	var list: Array = []
	for a in affixes:
		list.append([a.id, a.value])
	return {"base": base.id, "rarity": rarity.id, "level": level, "affixes": list,
		"legend": legend.id if legend else ""}


## An item from saved data, or null when its kind or rarity no longer exists.
static func from_dict(config: LootConfig, data: Variant) -> Item:
	if not data is Dictionary:
		return null
	var b := config.base(str(data.get("base", "")))
	var r := config.rarity(str(data.get("rarity", "")))
	if b == null or r == null:
		return null
	var item := Item.new(b, r, int(data.get("level", 1)))
	var list: Variant = data.get("affixes", [])
	if list is Array:
		for entry: Variant in list:
			if entry is Array and entry.size() == 2 and config.affix(str(entry[0])):
				item.affixes.append({"id": str(entry[0]), "value": int(entry[1])})
	var legend_id := str(data.get("legend", ""))
	if not legend_id.is_empty():
		item.legend = config.legend(legend_id)
	return item
