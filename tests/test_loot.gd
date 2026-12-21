extends "res://tests/test_base.gd"
## Loot (GDD 8, 9): rarities, kinds of items, properties and legends, drops, the bag and its rules,
## salvaging into materials, saving; and in the world scene: bags from enemies, picking them up, wearing items
## (numbers and look), legend effects and the bag screen.

var loot: LootConfig = load("res://data/loot/default.tres")
var combat: CombatConfig = load("res://data/combat/default.tres")
var roller := LootRoller.new(loot, combat)
var world: Node
var player: Player


func run() -> void:
	_test_data()
	_test_rolls()
	_test_inventory()
	_test_salvage()
	_test_stats()
	_test_save()
	await _test_world()


func _test_data() -> void:
	var pl := TranslationServer.get_translation_object("pl")
	var en := TranslationServer.get_translation_object("en")
	var named := func(key: String) -> bool: return pl.get_message(key) != "" and en.get_message(key) != ""
	check(loot.rarities.size() == 5, "five rarities")
	var falling := true
	for i in range(1, loot.rarities.size()):
		falling = falling and loot.rarities[i].weight < loot.rarities[i - 1].weight
		falling = falling and loot.rarities[i].power > loot.rarities[i - 1].power
	check(falling, "rarer items are less common and stronger")
	var ok := true
	for r in loot.rarities:
		ok = ok and named.call(r.name_key)
	for b in loot.bases:
		ok = ok and named.call(b.name_key) and b.materials.size() > 0
	for e in loot.enchants:
		ok = ok and named.call(e.name_key) and named.call(e.description_key)
	for l in loot.legends:
		ok = ok and named.call(l.name_key) and l.enchant != null
	check(ok, "every rarity, item, enchant and legend has a name in both languages")
	var slot_counts: Array = loot.rarities.map(func(r: ItemRarity) -> int: return r.slots)
	check(slot_counts == [0, 1, 2, 3, 3], "enchant slots by rarity: 0, 1, 2, 3, 3 (%s)" % str(slot_counts))
	var slots := {}
	for b in loot.bases:
		slots[b.slot] = true
	check(slots.size() == ItemBase.Slot.size(), "items for every place on the character (%d)" % slots.size())
	var weapons := {}
	for b in loot.bases:
		if b.is_weapon():
			weapons["%s%s" % [b.kind, "2" if b.two_handed else "1"]] = true
	check(weapons.size() == 6, "swords, axes and hammers, one- and two-handed")
	var hammer := loot.legend("earthshaker")
	var sword := loot.legend("stormwhisper")
	var axe := loot.legend("phantom_whirl")
	check(hammer and hammer.base.kind == "hammer" and hammer.base.two_handed and hammer.enchant.effect == Enchant.Effect.SHOCKWAVE,
		"legend: a two-handed hammer with a shockwave")
	check(sword and sword.base.kind == "sword" and not sword.base.two_handed and sword.enchant.effect == Enchant.Effect.LIGHTNING,
		"legend: a one-handed sword with lightning")
	check(axe and axe.base.kind == "axe" and not axe.base.two_handed and axe.enchant.effect == Enchant.Effect.PHANTOM_AXE,
		"legend: an axe with a phantom axe")
	var materials := true
	for family in loot.families:
		for tier in range(1, loot.tiers + 1):
			materials = materials and named.call(LootConfig.material_key(LootConfig.material_id(family, tier)))
	for r in loot.rarities:
		if r.essence:
			materials = materials and named.call(LootConfig.material_key(LootConfig.essence_id(r.id)))
	check(materials, "every material and essence has a name")
	check(loot.tier_of(1) == 1 and loot.tier_of(10) == 1 and loot.tier_of(11) == 2 and loot.tier_of(500) == loot.tiers,
		"materials go up a tier every 10 levels")


func _test_rolls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var counts := {}
	var slots_ok := true
	var extra := 0
	var legends_ok := true
	var levels_ok := true
	for i in 3000:
		var item := roller.make(12, rng)
		counts[item.rarity.id] = int(counts.get(item.rarity.id, 0)) + 1
		levels_ok = levels_ok and item.level == 12
		slots_ok = slots_ok and (item.slot_count() == item.rarity.slots or item.slot_count() == item.rarity.slots + 1)
		slots_ok = slots_ok and item.enchants.all(func(id: String) -> bool: return id == "")
		if item.slot_count() > item.rarity.slots:
			extra += 1
		legends_ok = legends_ok and ((item.legend != null) == (item.rarity.id == "legendary"))
		if item.legend:
			legends_ok = legends_ok and item.base == item.legend.base
	check(int(counts.get("common", 0)) > int(counts.get("uncommon", 0)) and int(counts.get("uncommon", 0)) > int(counts.get("rare", 0))
		and int(counts.get("rare", 0)) > int(counts.get("epic", 0)) and int(counts.get("legendary", 0)) > 0,
		"rarities by chance (%s)" % str(counts))
	check(slots_ok, "items come with their rarity's empty enchant slots")
	check(extra > 30 and extra < 180, "a few get one slot more (%d of 3000)" % extra)
	check(legends_ok, "legendary items are the legends")
	check(levels_ok, "items have the level they dropped at")
	var gloop: EnemyType = load("res://data/enemies/gloop.tres")
	var golem: EnemyType = load("res://data/enemies/golem.tres")
	var drops := [0, 0]
	for i in 2000:
		drops[0] += roller.drop(gloop, 3, rng).size()
		drops[1] += roller.drop(golem, 3, rng).size()
	check(drops[0] > 400 and drops[0] < 1400, "enemies often leave something (%d items from 2000 gloops)" % drops[0])
	check(drops[1] > drops[0], "stronger kinds leave more (%d)" % drops[1])
	var weak := Item.new(loot.base("sword"), loot.rarity("common"), 1)
	var strong := Item.new(loot.base("sword"), loot.rarity("common"), 20)
	var rare := Item.new(loot.base("sword"), loot.rarity("rare"), 1)
	check(strong.damage(combat) > weak.damage(combat) and rare.damage(combat) > weak.damage(combat),
		"higher level and rarity hit harder")
	var plate := Item.new(loot.base("plate"), loot.rarity("common"), 1)
	var robe := Item.new(loot.base("robe"), loot.rarity("common"), 1)
	check(plate.armor(combat) > robe.armor(combat), "plate protects more than a robe")
	var low := Item.new(loot.base("helmet"), loot.rarity("common"), 1)
	var high := Item.new(loot.base("helmet"), loot.rarity("common"), 30)
	check(high.health(combat) > low.health(combat) and low.health(combat) > 0.0 and high.stamina() >= low.stamina(),
		"armour gives health, growing with the item level (%d -> %d)" % [low.health(combat), high.health(combat)])
	var enchants := 0
	for i in 3000:
		enchants += 1 if roller.drop_enchant(golem, rng) else 0
	check(enchants > 20 and enchants < 300, "enemies rarely leave an enchant (%d of 3000 golems)" % enchants)
	var hare: EnemyType = load("res://data/enemies/hare.tres")
	var none := true
	for i in 500:
		none = none and roller.drop_enchant(hare, rng) == null
	check(none, "animals leave no enchants")
	var starter := roller.starter_weapon()
	check(starter.base.id == "sword" and starter.level == 1 and starter.rarity.id == "common", "the starting sword")


func _item(base: String, level := 1, rarity := "common") -> Item:
	return Item.new(loot.base(base), loot.rarity(rarity), level)


func _test_inventory() -> void:
	var inv := Inventory.for_character(loot, combat, {})
	check(inv.worn(ItemBase.Slot.WEAPON) and inv.worn(ItemBase.Slot.WEAPON).base.id == "sword", "a new character holds a sword")
	check(inv.bag.size() == 30 and inv.free_places() == 30, "and has an empty bag of 30 places")
	inv.add(_item("shield_wood"))
	inv.add(_item("greathammer"))
	inv.add(_item("axe"))
	inv.add(_item("helmet", 5))
	check(inv.equip_problem(3, 1) == "EQUIP_LEVEL", "items of a higher level need that level")
	check(inv.equip_problem(1, 1, true) == "EQUIP_NOT_OFFHAND", "a two-handed weapon does not go into the other hand")
	check(inv.equip(0, 1), "a shield goes on")
	check(inv.worn(ItemBase.Slot.OFFHAND) and inv.worn(ItemBase.Slot.OFFHAND).base.is_shield() and inv.bag[0] == null,
		"into the other hand")
	check(inv.equip(1, 1), "a two-handed hammer goes on")
	check(inv.worn(ItemBase.Slot.WEAPON).base.id == "greathammer" and inv.worn(ItemBase.Slot.OFFHAND) == null,
		"it needs both hands: the shield goes back to the bag")
	var bag_ids := inv.bag.filter(func(i: Variant) -> bool: return i != null).map(func(i: Item) -> String: return i.base.id)
	check("sword" in bag_ids and "shield_wood" in bag_ids, "with the sword it replaced")
	check(inv.equip(inv.bag.find(inv.bag.filter(func(i: Variant) -> bool: return i != null and i.base.id == "axe")[0]), 1, true),
		"a one-handed axe goes into the other hand")
	check(inv.worn(ItemBase.Slot.WEAPON) == null and inv.worn(ItemBase.Slot.OFFHAND).base.id == "axe",
		"and the two-handed hammer comes off")
	check(inv.unequip(ItemBase.Slot.OFFHAND) and inv.worn(ItemBase.Slot.OFFHAND) == null, "taking off")
	var full := Inventory.new(loot)
	full.equipped[ItemBase.Slot.WEAPON] = _item("greathammer")
	full.equipped[ItemBase.Slot.HEAD] = _item("helmet")
	var added := 0
	while full.add(_item("ring")):
		added += 1
	check(added == 30 and not full.add(_item("ring")), "the bag holds 30 items")
	check(not full.unequip(ItemBase.Slot.HEAD), "a full bag cannot take off more")
	check(full.equip_problem(0, 1, true) == "EQUIP_NOT_OFFHAND", "a ring is not for the hand")
	full.bag[1] = _item("shield_iron")
	check(full.equip_problem(1, 1) == "EQUIP_BAG_FULL", "no shield next to a two-handed weapon when the bag is full")
	check(full.equip(0, 1) and full.worn(ItemBase.Slot.RING) != null and full.bag[0] == null, "a swap needs no room")


func _test_salvage() -> void:
	var inv := Inventory.new(loot)
	var plate := _item("plate", 15)
	var got := inv.salvage_yield(plate)
	check(got.has("ore_2") and not got.has("ore_1"), "metal of level 15 gives iron (tier 2): %s" % str(got))
	var jerkin := inv.salvage_yield(_item("jerkin", 3))
	check(jerkin.has("leather_1"), "leather gives leather")
	var rare := inv.salvage_yield(_item("plate", 15, "rare"))
	check(int(rare.get("ore_2", 0)) > int(got.get("ore_2", 0)) and rare.has("essence_rare"), "rarer items give more, and an essence")
	check(inv.salvage_yield(_item("ring", 1)).has("gem_1"), "jewellery gives gems")
	inv.add(_item("sword"))
	inv.add(_item("boots", 1, "uncommon"))
	inv.add(_item("gloves"))
	check(inv.salvage_common() == 2 and inv.item_count() == 1, "salvaging all common items leaves the better ones")
	check(int(inv.materials.get("ore_1", 0)) > 0 and int(inv.materials.get("leather_1", 0)) > 0, "materials are kept")
	inv.salvage(inv.bag.find(inv.bag.filter(func(i: Variant) -> bool: return i != null)[0]))
	check(inv.item_count() == 0 and inv.materials.has("essence_uncommon"), "salvaging one item")


func _test_stats() -> void:
	var inv := Inventory.for_character(loot, combat, {})
	var base := PlayerStats.compute(1, inv, combat)
	check(base.weapon_damage == 10.0 and base.armor == 0.0, "with the starting sword: 10 damage, no armour")
	var bare := PlayerStats.compute(1, null, combat)
	check(bare.weapon_damage < base.weapon_damage, "bare hands hit weaker")
	inv.equipped[ItemBase.Slot.OFFHAND] = _item("shield_iron")
	var shield := PlayerStats.compute(1, inv, combat)
	check(shield.block_damage < base.block_damage and shield.armor > 0.0, "a shield blocks better and protects")
	inv.equipped[ItemBase.Slot.OFFHAND] = _item("axe")
	var dual := PlayerStats.compute(1, inv, combat)
	check(dual.weapon_damage > base.weapon_damage and dual.attack_speed > base.attack_speed, "two weapons: more damage, faster")
	inv.equipped.erase(ItemBase.Slot.OFFHAND)
	inv.equipped[ItemBase.Slot.WEAPON] = _item("greathammer")
	var big := PlayerStats.compute(1, inv, combat)
	check(big.weapon_damage > base.weapon_damage * 1.8 and big.attack_speed < base.attack_speed and big.two_handed,
		"a two-handed hammer hits much harder but slower")
	var ring := _item("ring")
	inv.equipped[ItemBase.Slot.RING] = ring
	var with_ring := PlayerStats.compute(1, inv, combat)
	check(with_ring.max_health == big.max_health + ring.health(combat) and with_ring.max_stamina > big.max_stamina,
		"jewellery adds health and stamina")
	_test_enchants()
	var armored := PlayerStats.new()
	armored.armor = 60.0
	check(is_equal_approx(armored.reduction(combat, 1), 0.5) and armored.reduction(combat, 20) < 0.5, "armour halves damage of equal foes")
	armored.armor = 100000.0
	check(armored.reduction(combat, 1) <= PlayerStats.MAX_REDUCTION, "but never stops all of it")


func _test_enchants() -> void:
	var inv := Inventory.for_character(loot, combat, {})
	var storm := loot.enchant("stormwhisper")
	var shock := loot.enchant("earthshaker")
	check(inv.enchant_level("stormwhisper") == 0, "a new character has no enchants")
	check(inv.add_enchant("stormwhisper") == 1, "a found enchant joins the collection at level I")
	check(inv.add_enchant("stormwhisper") == 2, "a copy raises it to II")
	inv.add_enchant("stormwhisper")
	check(inv.enchant_level("stormwhisper") == 2 and inv.enchant_copies("stormwhisper") == Vector2i(1, 2),
		"the next level takes more copies (1 of 2)")
	for i in 20:
		inv.add_enchant("stormwhisper")
	check(inv.enchant_level("stormwhisper") == Enchant.MAX_LEVEL, "up to level V")
	check(Enchant.roman(4) == "IV" and storm.chance_at(1) < storm.chance_at(5) and storm.power_at(1) < storm.power_at(5),
		"higher levels: bigger chance and power")
	var sword := _item("sword", 1, "epic")
	var helmet := _item("helmet", 1, "epic")
	var amulet := _item("amulet", 1, "rare")
	check(inv.enchant_problem(sword, 0, "earthshaker") == "ENCHANT_NOT_FOUND", "only found enchants go in")
	check(inv.enchant_problem(sword, 5, "stormwhisper") == "ENCHANT_NO_SLOT", "only into existing slots")
	check(inv.enchant_problem(helmet, 0, "stormwhisper") == "ENCHANT_DOES_NOT_FIT" and storm.fits_item(amulet.base),
		"weapon enchants fit weapons and jewellery, not armour")
	inv.equipped[ItemBase.Slot.WEAPON] = sword
	inv.equipped[ItemBase.Slot.AMULET] = amulet
	var plain := PlayerStats.compute(1, inv, combat)
	check(plain.enchants.is_empty(), "empty slots do nothing")
	for i in 3:
		check(inv.place_enchant(sword, i, "stormwhisper"), "an enchant goes into slot %d" % (i + 1))
	inv.place_enchant(amulet, 0, "stormwhisper")
	var stacked := PlayerStats.compute(1, inv, combat)
	check(stacked.enchants.size() == 1 and is_equal_approx(stacked.enchant_chance("stormwhisper"), storm.chance_at(5) * 4),
		"the same enchant in four slots: chances add up (%d%%)" % roundi(stacked.enchant_chance("stormwhisper") * 100))
	inv.remove_enchant(sword, 0)
	check(sword.enchants[0] == "" and inv.enchant_level("stormwhisper") == 5, "taking out keeps it in the collection")
	var hammer := Item.new(loot.legend("earthshaker").base, loot.rarity("legendary"), 1)
	hammer.legend = loot.legend("earthshaker")
	inv.equipped[ItemBase.Slot.WEAPON] = hammer
	var legend := PlayerStats.compute(1, inv, combat)
	check(is_equal_approx(legend.enchant_chance("earthshaker"), shock.chance_at(5)) and hammer.slot_count() == 3,
		"a legend: its own enchant at V (without finding it) and three free slots")
	# saving
	var back := Inventory.from_dict(loot, JSON.parse_string(JSON.stringify(inv.to_dict())))
	check(back.enchant_level("stormwhisper") == 5 and back.worn(ItemBase.Slot.AMULET).enchants[0] == "stormwhisper",
		"the collection and the enchants in items survive saving")
	var old := Item.from_dict(loot, {"base": "sword", "rarity": "rare", "level": 3, "affixes": [["crit", 4]], "legend": ""})
	check(old.slot_count() == 2 and old.enchants == ["", ""], "an item saved before enchants gets its rarity's slots")
	_test_enchanter()


## At the enchanter: putting enchants in costs materials and essence, levels can be bought, the legend book.
func _test_enchanter() -> void:
	var inv := Inventory.for_character(loot, combat, {})
	inv.add_enchant("stormwhisper")
	var sword := _item("sword", 15, "rare")
	var cost := inv.place_cost(sword, "stormwhisper")
	check(cost.get("ore_2", 0) == loot.place_material + 1 and cost.get("essence_uncommon", 0) == 1,
		"putting an enchant in costs the item's material of its tier and an essence (%s)" % str(cost))
	check(inv.enchant_item(sword, 0, "stormwhisper") == "ENCHANT_CANNOT_PAY" and sword.enchants[0] == "",
		"without the materials nothing happens")
	inv.materials = {"ore_2": 10, "essence_uncommon": 1}
	check(inv.enchant_item(sword, 0, "stormwhisper") == "" and sword.enchants[0] == "stormwhisper", "paid: it goes in")
	check(inv.materials.get("ore_2", 0) == 10 - cost["ore_2"] and not inv.materials.has("essence_uncommon"),
		"and the price is taken")
	check(inv.enchant_item(sword, 1, "earthshaker") == "ENCHANT_NOT_FOUND", "not found enchants still can't go in")
	var up := inv.upgrade_cost("stormwhisper")
	check(up.get("essence_uncommon", 0) == loot.upgrade_essences, "raising I to II costs essences (%s)" % str(up))
	check(inv.upgrade_enchant("stormwhisper") == "ENCHANT_CANNOT_PAY" and inv.enchant_level("stormwhisper") == 1,
		"without them nothing happens")
	inv.add_enchant("phantom_whirl")
	inv.materials["essence_uncommon"] = 5
	check(inv.upgrade_enchant("stormwhisper") == "" and inv.enchant_level("stormwhisper") == 2
		and inv.materials["essence_uncommon"] == 5 - loot.upgrade_essences, "paid: one level up")
	check(inv.place_cost(sword, "stormwhisper")["ore_2"] > cost["ore_2"], "higher levels cost more to put in")
	check(inv.upgrade_cost("stormwhisper").has("essence_rare"), "and higher levels take rarer essence")
	inv.enchants["stormwhisper"] = {"level": Enchant.MAX_LEVEL, "copies": 0}
	check(inv.upgrade_cost("stormwhisper").is_empty() and inv.upgrade_enchant("stormwhisper") == "ENCHANT_MAX",
		"level V can't be raised")
	# the legend book
	var hammer := Item.new(loot.legend("earthshaker").base, loot.rarity("legendary"), 1)
	hammer.legend = loot.legend("earthshaker")
	check(inv.legends_found.is_empty(), "the legend book starts empty")
	inv.add(hammer)
	check(inv.legends_found == ["earthshaker"], "a legendary item writes its legend into the book")
	inv.bag[inv.bag.find(hammer)] = null
	var back := Inventory.from_dict(loot, JSON.parse_string(JSON.stringify(inv.to_dict())))
	check(back.legends_found == ["earthshaker"], "the book survives saving, even when the item is gone")
	var older := inv.to_dict()
	older.erase("legends")
	(older.bag as Array)[0] = hammer.to_dict()
	check(Inventory.from_dict(loot, older).legends_found == ["earthshaker"], "legends owned before the book are written in")


func _test_save() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var inv := Inventory.for_character(loot, combat, {})
	for i in 12:
		inv.add(roller.make(9, rng, loot.rarities[i % 5]))
	inv.equip(4, 99)  # a legendary one
	inv.materials["ore_1"] = 7
	var text := JSON.stringify(inv.to_dict())
	var back := Inventory.from_dict(loot, JSON.parse_string(text))
	check(JSON.stringify(back.to_dict()) == text, "the bag, worn items and materials survive saving")
	check(Inventory.from_dict(loot, {"bag": [{"base": "gone"}, "junk"]}).item_count() == 0, "unknown items are skipped")


# --- in the world ---

func _test_world() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	var w: Dictionary = game.saves.create_world("Test", "42")
	var c: Dictionary = game.saves.create_character("Bram")
	game.world_id = w.id
	game.character_id = c.id
	change_scene_to_file(game.WORLD)
	await wait_frames(2)
	world = current_scene
	player = world.get_node("%Player")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	check(not world.loading, "world loaded")
	var inv: Inventory = world.inventory
	check(inv.worn(ItemBase.Slot.WEAPON) != null and player.combat.stats.weapon_damage == 10.0, "the character starts with a sword")
	check(player.visual._worn.size() == 1, "held in the hand")
	world.spawner.active = false
	world.spawner.clear_all()

	# a bag on the ground, picked up by walking to it
	var item := _item("helmet", 1, "rare")
	var bag: LootBag = world.drop_bag([item] as Array[Item], player.global_position + Vector3(4, 0, 0))
	await physics(5)
	check(is_instance_valid(bag) and world.loot_bags().size() == 1, "a bag lies on the ground")
	check(inv.item_count() == 0, "and waits")
	bag.global_position = player.global_position + Vector3(0.8, 0, 0)
	await physics(3)
	check(not is_instance_valid(bag) or bag.is_queued_for_deletion(), "walking up to it picks it up")
	check(item in inv.bag, "the item goes into the bag")
	check(_floating_texts().has(item.display_name()), "its name shows over the player")

	# enemies leave bags
	world.loot_config.drop_chance = 100.0
	world.loot_config.max_drop_chance = 1.0
	var gloop: EnemyType = load("res://data/enemies/gloop.tres")
	var enemy: Enemy = world.spawner.spawn_enemy(gloop, 2, player.global_position + Vector3(0, 0, -8))
	await physics(2)
	enemy.take_hit(100000.0, false, player.global_position)
	await physics(2)
	check(world.loot_bags().size() == 1, "a defeated enemy leaves a bag")
	var dropped: LootBag = world.loot_bags()[0]
	check(dropped.items.size() >= 1 and dropped.items[0].level == 2, "with items of its level")
	dropped.queue_free()

	# a full bag
	while inv.free_places() > 0:
		inv.add(_item("ring"))
	var left: LootBag = world.drop_bag([_item("boots")] as Array[Item], player.global_position + Vector3(0.5, 0, 0))
	await physics(3)
	check(is_instance_valid(left) and not left.is_queued_for_deletion(), "with a full bag the loot stays on the ground")
	check(_floating_texts().has(tr("LOOT_BAG_FULL")), "and the player is told")
	left.queue_free()
	for i in inv.bag.size():
		if inv.bag[i] != null and inv.bag[i].base.id == "ring":
			inv.bag[i] = null

	# wearing things changes numbers and look
	var hammer := Item.new(loot.legend("earthshaker").base, loot.rarity("legendary"), 1)
	hammer.legend = loot.legend("earthshaker")
	inv.add(hammer)
	var plate := _item("plate")
	inv.add(plate)
	var health := player.combat.vitals.max_health
	check(inv.equip(inv.bag.find(plate), 1), "putting on a breastplate")
	check(player.combat.stats.armor > 0.0 and player.combat.vitals.max_health > health, "gives armour and health")
	var worn_parts: int = player.visual._worn.size()
	check(worn_parts >= 3, "and shows on the character (%d parts)" % worn_parts)
	inv.equip(inv.bag.find(hammer), 1)
	check(player.combat.stats.two_handed and player.visual.two_handed, "a two-handed hammer is held with both hands")
	check(player.combat.stats.enchant_chance("earthshaker") > 0.0, "its legendary enchant is active")

	# the legend's effect
	var triggered: Array = []
	player.combat.enchant_triggered.connect(func(e: Enchant) -> void: triggered.append(e))
	player.combat.forced_enchant_chance = 1.0
	player.combat.forced_crit_chance = 0.0
	player.visual.rotation.y = 0.0
	var dummy: Enemy = world.spawner.spawn_enemy(gloop, 1, player.global_position + Vector3(0, 0, -1.9))
	var other: Enemy = world.spawner.spawn_enemy(gloop, 1, player.global_position + Vector3(2.2, 0, -2.8))
	for e: Enemy in [dummy, other]:
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.vitals.max_health = 10000.0
		e.vitals.heal_full()
	var effects: Array[Node] = []
	var watch := func(node: Node) -> void:
		if node is EnchantEffect:
			effects.append(node)
	node_added.connect(watch)
	player.input.attack = true
	await physics(40)
	node_added.disconnect(watch)
	player.input.attack = false
	check(triggered.size() >= 1, "a hit sets off the shockwave")
	check(other.vitals.health < other.vitals.max_health, "which hurts enemies around")
	check(effects.size() >= 1, "and is seen")
	# over 100%: a second time right after
	triggered.clear()
	player.combat.forced_enchant_chance = 1.99
	player.combat.rng.seed = 1
	player.combat.set("_enchant_last", {})
	player.combat._trigger_enchants(Enchant.Trigger.HIT)
	await physics(20)
	check(triggered.size() == 2, "over 100%% chance: the effect happens twice in a row (%d)" % triggered.size())
	player.combat.forced_enchant_chance = -1.0
	world.spawner.clear_all()

	# an enemy leaves an enchant: it joins the collection, a banner tells
	world.find_enchant(loot.enchant("phantom_whirl"))
	check(inv.enchant_level("phantom_whirl") == 1, "a found enchant joins the collection")
	check(world.get_node("%RegionBanner").shown_text() == tr("ENCHANT_FOUND"), "and a banner says so")

	# the bag screen
	var screen: InventoryScreen = world.get_node("%InventoryScreen")
	var press := InputEventAction.new()
	press.action = &"inventory"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_frames(3)
	check(screen.is_open() and paused, "I opens the bag and pauses the game")
	check(not world.get_node("%BagButton").visible and not world.get_node("%MenuButton").visible, "the HUD buttons hide")
	var sword_index := -1
	for i in inv.bag.size():
		if inv.bag[i] != null and inv.bag[i].base.id == "sword":
			sword_index = i
	screen.select_bag(sword_index)
	check(screen.selected_item() == inv.bag[sword_index], "an item is chosen")
	screen.bag_cell(sword_index).pressed.emit()  # a second tap wears it
	await wait_frames(1)
	check(inv.worn(ItemBase.Slot.WEAPON).base.id == "sword" and not player.combat.stats.two_handed, "tapping again wears it")
	check(screen.selected_slot == ItemBase.Slot.WEAPON, "and shows it on the character")
	inv.add(_item("gloves"))
	inv.add(_item("boots"))
	var before := inv.item_count()
	screen.salvage_common()
	check(inv.item_count() < before and inv.materials.size() > 0, "salvaging common items")
	screen.show_page(true)
	await wait_frames(1)
	check(screen._materials_list.get_child_count() == inv.materials.size(), "the materials page lists them")
	screen.show_enchants_page()
	await wait_frames(1)
	check(screen.enchants_text().contains(tr("ENCHANT_PHANTOM_WHIRL") + " I"), "the enchants page lists the collection")
	check(not screen._enchants_list.find_children("*", "EnchantTile", true, false).is_empty(), "as squares")
	screen.inspect_enchant("phantom_whirl")
	check(screen.collection_card().visible and not screen.collection_card().action.visible, "upgrading only at the enchanter")
	screen.show_legends_page()
	await wait_frames(1)
	check(screen._legends_list.get_parsed_text().contains(tr("LEGENDS_TITLE")), "the legend book has its own tab")
	# away from the enchanter the slots can't be changed
	screen.show_page(false)
	var axe := _item("axe", 1, "rare")
	inv.add(axe)
	screen.select_bag(inv.bag.find(axe))
	check(screen._slots_row.get_child_count() == 2 and screen._slots_row.get_child(0) is EnchantTile,
		"the chosen item shows its two slots as squares")
	(screen._slots_row.get_child(1) as Button).pressed.emit()
	await wait_frames(1)
	check(screen.picking == -1 and screen._message.text == tr("ENCHANT_AT_ENCHANTER"), "away from the enchanter: a hint")
	Input.parse_input_event(press)
	await wait_frames(3)
	check(not screen.is_open() and not paused, "I closes it again")
	world.open_inventory()
	await wait_frames(1)
	var esc := InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_frames(3)
	check(not screen.is_open() and not world.paused, "Esc closes the bag, not the game")

	# the enchanter on the capital's square: walking up shows Talk, which opens the bag in the enchanter's mode
	var sites: RegionPlaces.Sites = world.generator.places.sites(world.generator, world.generator.regions.region_at(
		world.player_column().x, world.player_column().y))
	check(sites.enchanter != Vector2i.MAX or not sites.has_capital(), "a capital has an enchanter")
	var tools: Object = world.get_node("%DevMenu").get("tools")
	check(tools.teleport_to_enchanter(), "there is a village with an enchanter nearby")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	world.update_shrines()
	var enchanter: EnchanterView = world.near_enchanter()
	var views := world.find_children("Enchanter_*", "EnchanterView", true, false)
	check(views.size() >= 1, "the enchanter stands in the world")
	if enchanter == null and not views.is_empty():
		player.global_position = (views[0] as EnchanterView).talk_spot() + Vector3(0, 0.3, 0)
		enchanter = world.near_enchanter()
	check(enchanter != null, "the player lands next to the enchanter")
	await wait_frames(2)
	var prompt: GatherPrompt = world.get_node("%GatherPrompt")
	check(prompt.visible and prompt.talking, "next to them: a Talk button")
	prompt.button.pressed.emit()
	await wait_frames(2)
	check(screen.is_open() and screen.at_enchanter and not world.paused and paused,
		"Talk opens the bag at the enchanter")
	screen.select_bag(inv.bag.find(axe))
	(screen._slots_row.get_child(1) as Button).pressed.emit()
	await wait_frames(1)
	check(screen.picking == 1 and screen._choices_row.get_child_count() >= 1, "a slot lists the enchants that fit, with prices")
	inv.materials.clear()
	var choice := screen._choices_row.get_child(0) as EnchantTile
	var chosen := choice.enchant
	choice.pressed.emit()
	await wait_frames(1)
	var card := screen.enchant_card()
	check(axe.enchants[1] == "" and card.visible and card.action.visible and card.action.disabled
		and card.text.get_parsed_text().contains(tr(chosen.name_key)),
		"choosing an enchant shows what it does and its price; nothing goes in yet")
	card.action.pressed.emit()
	await wait_frames(1)
	check(axe.enchants[1] == "" and screen._message.text == tr("ENCHANT_CANNOT_PAY"), "too poor: nothing goes in")
	inv.materials = {"ore_1": 20, "essence_uncommon": 20, "essence_rare": 20, "essence_epic": 20}
	(screen._choices_row.get_child(0) as Button).pressed.emit()
	await wait_frames(1)
	check(not card.action.disabled, "with enough materials Put in can be pressed")
	card.action.pressed.emit()
	await wait_frames(1)
	check(axe.enchants[1] != "" and screen.picking == -1 and inv.materials["ore_1"] < 20, "paid: it goes in")
	var put := axe.enchants[1]
	screen.show_enchants_page()
	await wait_frames(1)
	screen.inspect_enchant(put)
	check(screen.collection_card().action.visible, "the collection card has Upgrade at the enchanter")
	var lvl := inv.enchant_level(put)
	screen.collection_card().action.pressed.emit()
	check(inv.enchant_level(put) == lvl + 1, "Upgrade raises the level")
	screen.close()
	await wait_frames(2)
	world.open_inventory()
	check(not screen.at_enchanter, "the bag opened normally is not the enchanter's")
	screen.close()
	await wait_frames(2)

	# saved with the character
	world.save_progress()
	var saved: Dictionary = game.saves.load_character(game.character_id)
	var back := Inventory.for_character(loot, combat, saved)
	check(back.worn(ItemBase.Slot.CHEST) != null and back.worn(ItemBase.Slot.WEAPON).base.id == "sword"
		and back.materials.size() == inv.materials.size(), "the bag is saved with the character")
	remove_tree("user://test_saves")


func _floating_texts() -> Array[String]:
	var texts: Array[String] = []
	for node in world.find_children("*", "FloatingText", true, false):
		texts.append((node as Label3D).text)
	return texts


func physics(count: int) -> void:
	for i in count:
		await physics_frame
