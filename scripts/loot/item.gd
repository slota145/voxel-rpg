class_name Item
extends RefCounted
## One item (GDD 8): a kind (ItemBase), rarity, level, enchant slots and maybe a legend.
## Its base numbers (damage, armour, health, stamina) come from the kind and grow with the item level like
## enemies do (CombatConfig.level_scale). Saved inside the character (to_dict). Pure data.

var base: ItemBase
var rarity: ItemRarity
var level := 1
## Enchant ids in the item's slots ("" = a free slot); the number of slots is enchants.size().
var enchants: Array[String] = []
var legend: Legend


func _init(item_base: ItemBase = null, item_rarity: ItemRarity = null, item_level := 1) -> void:
	base = item_base
	rarity = item_rarity
	level = maxi(1, item_level)
	if rarity:
		set_slot_count(rarity.slots)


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


func health(combat: CombatConfig) -> float:
	return roundf(base.health * combat.level_scale(level) * rarity.power)


## Stamina grows slowly with the level (stamina itself does not grow with the character's level).
func stamina() -> float:
	return roundf(base.stamina * (1.0 + 0.01 * float(level - 1)) * rarity.power)


func slot_count() -> int:
	return enchants.size()


## Changes the number of enchant slots (keeps what fits).
func set_slot_count(count: int) -> void:
	enchants.resize(maxi(0, count))
	for i in enchants.size():
		if enchants[i] == null:
			enchants[i] = ""


## Character level needed to wear it.
func required_level() -> int:
	return level


func is_two_handed() -> bool:
	return base.two_handed


func to_dict() -> Dictionary:
	return {"base": base.id, "rarity": rarity.id, "level": level, "enchants": Array(enchants),
		"legend": legend.id if legend else ""}


## An item from saved data, or null when its kind or rarity no longer exists. Enchants that no longer exist
## or do not fit leave their slot free; items saved before enchants get their rarity's slots.
static func from_dict(config: LootConfig, data: Variant) -> Item:
	if not data is Dictionary:
		return null
	var b := config.base(str(data.get("base", "")))
	var r := config.rarity(str(data.get("rarity", "")))
	if b == null or r == null:
		return null
	var item := Item.new(b, r, int(data.get("level", 1)))
	var list: Variant = data.get("enchants", null)
	if list is Array:
		item.set_slot_count(clampi(list.size(), r.slots, r.slots + 1))
		for i in mini(list.size(), item.slot_count()):
			var e := config.enchant(str(list[i]))
			item.enchants[i] = e.id if e and e.fits_item(b) else ""
	var legend_id := str(data.get("legend", ""))
	if not legend_id.is_empty():
		item.legend = config.legend(legend_id)
	return item
