class_name Inventory
extends RefCounted
## A character's things (GDD 8, 9): the bag (30 places), what it wears (one item per ItemBase.Slot) and the
## materials from salvaged items, and the collection of enchants found (with their levels I..V). Rules: a two-handed weapon leaves the other hand empty; the other hand
## takes a shield or a second one-handed weapon. Saved inside the character ("inventory"). Pure logic.

signal changed

var config: LootConfig
## Bag places: Item or null.
var bag: Array = []
## Worn items: ItemBase.Slot -> Item.
var equipped: Dictionary = {}
## Material id (LootConfig.material_id / essence_id) -> count.
var materials: Dictionary = {}
## The enchant collection: enchant id -> {"level": 1..5, "copies": copies found towards the next level}.
## Reaching level L + 1 takes L more copies (2: 1 copy, 3: 2 more...).
var enchants: Dictionary = {}
## Ids of the legends ever found (the legend book).
var legends_found: Array[String] = []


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
	note_legend(item)
	changed.emit()
	return true


## Writes a legendary item into the legend book (once).
func note_legend(item: Item) -> void:
	if item and item.legend and not legends_found.has(item.legend.id):
		legends_found.append(item.legend.id)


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


# --- enchants ---

## Level of an enchant in the collection (0: not found yet).
func enchant_level(id: String) -> int:
	return int((enchants.get(id, {}) as Dictionary).get("level", 0))


## Copies found towards the next level of an enchant, and how many it takes.
func enchant_copies(id: String) -> Vector2i:
	var level := enchant_level(id)
	return Vector2i(int((enchants.get(id, {}) as Dictionary).get("copies", 0)), level)


## A found enchant: new ones join the collection at level I, copies raise the level. Returns the level after
## (same as before when only a copy was added; at V copies are not counted).
func add_enchant(id: String) -> int:
	var level := enchant_level(id)
	if level == 0:
		enchants[id] = {"level": 1, "copies": 0}
	elif level < Enchant.MAX_LEVEL:
		var copies := int(enchants[id].get("copies", 0)) + 1
		if copies >= level:
			enchants[id] = {"level": level + 1, "copies": 0}
		else:
			enchants[id] = {"level": level, "copies": copies}
	changed.emit()
	return enchant_level(id)


## Why an enchant cannot go into a slot of an item ("" when it can).
func enchant_problem(item: Item, slot: int, id: String) -> String:
	if item == null or slot < 0 or slot >= item.slot_count():
		return "ENCHANT_NO_SLOT"
	var e := config.enchant(id)
	if e == null or enchant_level(id) == 0:
		return "ENCHANT_NOT_FOUND"
	if not e.fits_item(item.base):
		return "ENCHANT_DOES_NOT_FIT"
	return ""


## Puts an enchant from the collection into a slot of an item (what was there goes back to the collection).
func place_enchant(item: Item, slot: int, id: String) -> bool:
	if not enchant_problem(item, slot, id).is_empty():
		return false
	item.enchants[slot] = id
	changed.emit()
	return true


## Takes the enchant out of a slot (it stays in the collection).
func remove_enchant(item: Item, slot: int) -> void:
	if item and slot >= 0 and slot < item.slot_count():
		item.enchants[slot] = ""
		changed.emit()


# --- at the enchanter: costs ---

## What putting an enchant into an item costs: material id -> count (the item's main material of its tier,
## more for higher enchant levels, and an essence).
func place_cost(item: Item, id: String) -> Dictionary:
	var level := maxi(1, enchant_level(id))
	var cost := {}
	if not item.base.materials.is_empty():
		cost[LootConfig.material_id(item.base.materials[0], config.tier_of(item.level))] = config.place_material + level
	var essence := config.essence_of_level[clampi(level, 1, config.essence_of_level.size() - 1)]
	if essence != "":
		cost[LootConfig.essence_id(essence)] = 1
	return cost


## What raising an enchant one level costs ({} at level V or when not found).
func upgrade_cost(id: String) -> Dictionary:
	var level := enchant_level(id)
	if level == 0 or level >= Enchant.MAX_LEVEL:
		return {}
	var essence := config.essence_of_level[clampi(level + 1, 1, config.essence_of_level.size() - 1)]
	return {LootConfig.essence_id(essence): config.upgrade_essences * level}


func can_pay(cost: Dictionary) -> bool:
	for id: String in cost:
		if int(materials.get(id, 0)) < int(cost[id]):
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for id: String in cost:
		materials[id] = int(materials.get(id, 0)) - int(cost[id])
		if int(materials[id]) <= 0:
			materials.erase(id)


## At the enchanter: puts an enchant into a slot and pays for it. Returns "" or why not.
func enchant_item(item: Item, slot: int, id: String) -> String:
	var problem := enchant_problem(item, slot, id)
	if problem.is_empty() and not can_pay(place_cost(item, id)):
		problem = "ENCHANT_CANNOT_PAY"
	if not problem.is_empty():
		return problem
	_pay(place_cost(item, id))
	place_enchant(item, slot, id)
	return ""


## At the enchanter: raises an enchant one level for materials (copies found so far stay). "" or why not.
func upgrade_enchant(id: String) -> String:
	var cost := upgrade_cost(id)
	if cost.is_empty():
		return "ENCHANT_MAX"
	if not can_pay(cost):
		return "ENCHANT_CANNOT_PAY"
	_pay(cost)
	enchants[id] = {"level": enchant_level(id) + 1, "copies": int(enchants[id].get("copies", 0))}
	changed.emit()
	return ""


func to_dict() -> Dictionary:
	var places: Array = []
	for item: Item in bag:
		places.append(item.to_dict() if item else null)
	var worn_items := {}
	for slot: int in equipped:
		worn_items[str(slot)] = (equipped[slot] as Item).to_dict()
	return {"bag": places, "equipped": worn_items, "materials": materials.duplicate(), "enchants": enchants.duplicate(true),
		"legends": Array(legends_found)}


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
	var found: Variant = data.get("enchants", {})
	if found is Dictionary:
		for id: Variant in found:
			var entry: Variant = found[id]
			if loot_config.enchant(str(id)) and entry is Dictionary:
				inv.enchants[str(id)] = {"level": clampi(int(entry.get("level", 1)), 1, Enchant.MAX_LEVEL),
					"copies": maxi(0, int(entry.get("copies", 0)))}
	var legends: Variant = data.get("legends", [])
	if legends is Array:
		for id: Variant in legends:
			if loot_config.legend(str(id)) and not inv.legends_found.has(str(id)):
				inv.legends_found.append(str(id))
	# items owned from before the legend book
	for item: Variant in inv.bag + inv.equipped.values():
		inv.note_legend(item)
	return inv


## The things of a character: from its save, or a new character's starting sword.
static func for_character(loot_config: LootConfig, combat: CombatConfig, character: Dictionary) -> Inventory:
	if character.has("inventory"):
		return from_dict(loot_config, character.inventory)
	var inv := Inventory.new(loot_config)
	inv.equipped[ItemBase.Slot.WEAPON] = LootRoller.new(loot_config, combat).starter_weapon()
	return inv
