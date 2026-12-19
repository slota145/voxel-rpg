class_name Inventory
extends RefCounted
## A character's things (GDD 8, 9): the bag (30 places), what it wears (one item per ItemBase.Slot) and the
## materials from salvaged items. Rules: a two-handed weapon leaves the other hand empty; the other hand
## takes a shield or a second one-handed weapon. Saved inside the character ("inventory"). Pure logic.

signal changed

var config: LootConfig
## Bag places: Item or null.
var bag: Array = []
## Worn items: ItemBase.Slot -> Item.
var equipped: Dictionary = {}
## Material id (LootConfig.material_id / essence_id) -> count.
var materials: Dictionary = {}


func _init(loot_config: LootConfig) -> void:
	config = loot_config
	bag.resize(config.bag_size)


func free_places() -> int:
	return bag.count(null)


func item_count() -> int:
	return bag.size() - free_places()


## Puts an item into the first free place; false when the bag is full.
func add(item: Item) -> bool:
	var i := bag.find(null)
	if i == -1:
		return false
	bag[i] = item
	changed.emit()
	return true


func worn(slot: ItemBase.Slot) -> Item:
	return equipped.get(slot)


## Why an item cannot be worn from a bag place ("" when it can): too high level, or no room for what
## comes off. to_offhand: a one-handed weapon into the other hand.
func equip_problem(index: int, character_level: int, to_offhand := false) -> String:
	var item: Item = bag[index] if index >= 0 and index < bag.size() else null
	if item == null:
		return "EQUIP_NOTHING"
	if item.required_level() > character_level:
		return "EQUIP_LEVEL"
	if to_offhand and (not item.base.is_weapon() or item.is_two_handed()):
		return "EQUIP_NOT_OFFHAND"
	var target := _target(item, to_offhand)
	var off: Array[Item] = []  # items that have to go back to the bag besides the swapped one
	if target == ItemBase.Slot.WEAPON and item.is_two_handed() and worn(ItemBase.Slot.OFFHAND):
		off.append(worn(ItemBase.Slot.OFFHAND))
	if target == ItemBase.Slot.OFFHAND:
		var main := worn(ItemBase.Slot.WEAPON)
		if main and main.is_two_handed():
			off.append(main)
	if off.size() > free_places():
		return "EQUIP_BAG_FULL"
	return ""


## Wears an item from a bag place; what was worn there goes into its place. Returns false when not allowed.
func equip(index: int, character_level: int, to_offhand := false) -> bool:
	if not equip_problem(index, character_level, to_offhand).is_empty():
		return false
	var item: Item = bag[index]
	var target := _target(item, to_offhand)
	bag[index] = equipped.get(target)
	equipped[target] = item
	if target == ItemBase.Slot.WEAPON and item.is_two_handed() and worn(ItemBase.Slot.OFFHAND):
		bag[bag.find(null)] = equipped[ItemBase.Slot.OFFHAND]
		equipped.erase(ItemBase.Slot.OFFHAND)
	if target == ItemBase.Slot.OFFHAND and worn(ItemBase.Slot.WEAPON) and worn(ItemBase.Slot.WEAPON).is_two_handed():
		bag[bag.find(null)] = equipped[ItemBase.Slot.WEAPON]
		equipped.erase(ItemBase.Slot.WEAPON)
	changed.emit()
	return true


## Takes off a worn item into the bag; false when the bag is full.
func unequip(slot: ItemBase.Slot) -> bool:
	if not equipped.has(slot) or free_places() == 0:
		return false
	bag[bag.find(null)] = equipped[slot]
	equipped.erase(slot)
	changed.emit()
	return true


func _target(item: Item, to_offhand: bool) -> ItemBase.Slot:
	return ItemBase.Slot.OFFHAND if to_offhand else item.base.slot


## Materials an item gives when salvaged: material id -> count.
func salvage_yield(item: Item) -> Dictionary:
	var result := {}
	var tier := config.tier_of(item.level)
	var fams := item.base.materials
	for i in fams.size():
		var count := (2 if i == 0 else 1) + item.rarity.salvage_bonus
		var id := LootConfig.material_id(fams[i], tier)
		result[id] = int(result.get(id, 0)) + count
	if item.rarity.essence:
		result[LootConfig.essence_id(item.rarity.id)] = 1 + item.rarity.salvage_bonus / 2
	return result


## Adds materials (from gathering or animals): material id -> count.
func add_materials(gained: Dictionary) -> void:
	for id: String in gained:
		materials[id] = int(materials.get(id, 0)) + int(gained[id])
	changed.emit()


## Salvages the item in a bag place into materials; returns what it gave ({} when the place is empty).
func salvage(index: int) -> Dictionary:
	var item: Item = bag[index]
	if item == null:
		return {}
	var gained := salvage_yield(item)
	for id: String in gained:
		materials[id] = int(materials.get(id, 0)) + int(gained[id])
	bag[index] = null
	changed.emit()
	return gained


## Salvages every common item in the bag; returns how many.
func salvage_common() -> int:
	var count := 0
	for i in bag.size():
		var item: Item = bag[i]
		if item and item.rarity == config.rarities[0]:
			salvage(i)
			count += 1
	return count


func to_dict() -> Dictionary:
	var places: Array = []
	for item: Item in bag:
		places.append(item.to_dict() if item else null)
	var worn_items := {}
	for slot: int in equipped:
		worn_items[str(slot)] = (equipped[slot] as Item).to_dict()
	return {"bag": places, "equipped": worn_items, "materials": materials.duplicate()}


static func from_dict(loot_config: LootConfig, data: Variant) -> Inventory:
	var inv := Inventory.new(loot_config)
	if not data is Dictionary:
		return inv
	var places: Variant = data.get("bag", [])
	if places is Array:
		for i in mini(places.size(), inv.bag.size()):
			inv.bag[i] = Item.from_dict(loot_config, places[i])
	var worn_items: Variant = data.get("equipped", {})
	if worn_items is Dictionary:
		for key: Variant in worn_items:
			var item := Item.from_dict(loot_config, worn_items[key])
			if item and str(key).is_valid_int():
				inv.equipped[int(str(key))] = item
	var mats: Variant = data.get("materials", {})
	if mats is Dictionary:
		for id: Variant in mats:
			inv.materials[str(id)] = int(mats[id])
	return inv


## The things of a character: from its save, or a new character's starting sword.
static func for_character(loot_config: LootConfig, combat: CombatConfig, character: Dictionary) -> Inventory:
	if character.has("inventory"):
		return from_dict(loot_config, character.inventory)
	var inv := Inventory.new(loot_config)
	inv.equipped[ItemBase.Slot.WEAPON] = LootRoller.new(loot_config, combat).starter_weapon()
	return inv
