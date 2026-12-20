class_name PlayerStats
extends RefCounted
## The player's fighting numbers from the level and the worn items (GDD 6, 8). Pure logic; PlayerCombat uses it.

## Damage of one light hit before the level gap (main weapon, plus a part of a second weapon).
var weapon_damage := 0.0
## Swing speed multiplier (weapon speed, fighting with two weapons, properties).
var attack_speed := 1.0
## Extra reach of the swings (m).
var reach := 0.0
var max_health := 100.0
var max_stamina := 100.0
var armor := 0.0
## Chance of a critical hit (0..1); critical hits deal CRIT_DAMAGE times more (no source yet: enchants later).
var crit := 0.0
## Multipliers of health and stamina regeneration (no source yet: enchants later).
var health_regen := 1.0
var stamina_regen := 1.0
## Part of a blocked hit that goes through, and the stamina multiplier of blocking.
var block_damage := 0.2
var block_cost := 1.0
## Active enchants of the worn items, each once: {"enchant": Enchant, "chance": summed chance (may go over 1:
## a second time in a row), "power": of its highest level, "level": highest level}.
var enchants: Array[Dictionary] = []
## Woken set bonuses (three enchants of a set on one item): {"set": EnchantSet, "strength": mean POWER_AT of
## the three enchants' levels}; each set once (the strongest).
var sets: Array[Dictionary] = []
## Look of the weapons: kinds ("" = none) and whether the main one is two-handed.
var main_kind := ""
var offhand_kind := ""
var two_handed := false

const CRIT_DAMAGE := 1.5
## Different enchants of one set on one item that wake its bonus.
const SET_SIZE := 3
## Weapon damage without a weapon (fists), as a part of the level 1 sword.
const FIST_DAMAGE := 0.4
## Part of a second weapon's damage added to every hit, and the speed bonus of two weapons.
const OFFHAND_SHARE := 0.35
const DUAL_SPEED := 1.15
const TWO_HANDED_BLOCK := 0.3
const DUAL_BLOCK := 0.3
## Armour needed to halve damage, at enemy level 1 (grows with the enemy's level).
const ARMOR_HALF := 60.0
const MAX_REDUCTION := 0.75


static func compute(level: int, inventory: Inventory, combat: CombatConfig) -> PlayerStats:
	var s := PlayerStats.new()
	s.max_health = combat.player_max_health(level)
	s.max_stamina = combat.stamina
	s.block_damage = combat.block_damage
	if inventory:
		for slot: int in inventory.equipped:
			var item: Item = inventory.equipped[slot]
			s.armor += item.armor(combat)
			s.max_health += item.health(combat)
			s.max_stamina += item.stamina()
			if item.legend and item.legend.enchant:
				s._add_enchant(item.legend.enchant, Enchant.MAX_LEVEL)
			var of_set := {}  # set id -> {enchant id: level part}
			for id in item.enchants:
				var e := inventory.config.enchant(id) if id != "" else null
				if e and e.fits_item(item.base) and inventory.enchant_level(id) > 0:
					s._add_enchant(e, inventory.enchant_level(id))
					if e.set_id != "":
						if not of_set.has(e.set_id):
							of_set[e.set_id] = {}
						of_set[e.set_id][e.id] = float(Enchant.POWER_AT[inventory.enchant_level(id)])
			for set_id: String in of_set:
				var parts: Dictionary = of_set[set_id]
				var es := inventory.config.enchant_set(set_id)
				if es and es.has_bonus() and parts.size() >= SET_SIZE:
					var total := 0.0
					for part: float in parts.values():
						total += part
					s._add_set(es, total / parts.size())
	var main: Item = inventory.worn(ItemBase.Slot.WEAPON) if inventory else null
	var off: Item = inventory.worn(ItemBase.Slot.OFFHAND) if inventory else null
	if main:
		s.weapon_damage = main.damage(combat)
		s.attack_speed = main.base.speed
		s.reach = main.base.reach
		s.main_kind = main.base.kind
		s.two_handed = main.is_two_handed()
		if s.two_handed:
			s.block_damage = TWO_HANDED_BLOCK
	else:
		s.weapon_damage = roundf(combat.player_damage * FIST_DAMAGE)
	if off:
		s.offhand_kind = off.base.kind
		if off.base.is_shield():
			s.block_damage = off.base.block
			s.block_cost = 0.6
		elif off.base.is_weapon():
			s.weapon_damage += roundf(off.damage(combat) * OFFHAND_SHARE)
			s.attack_speed *= DUAL_SPEED
			s.block_damage = DUAL_BLOCK
	return s


## A woken set bonus (the strongest one counts).
func _add_set(es: EnchantSet, strength: float) -> void:
	for entry in sets:
		if entry.set == es:
			entry.strength = maxf(float(entry.strength), strength)
			return
	sets.append({"set": es, "strength": strength})


## Strength of a woken set bonus (0 when not woken).
func set_strength(id: String) -> float:
	for entry in sets:
		if (entry.set as EnchantSet).id == id:
			return float(entry.strength)
	return 0.0


## One more of an enchant: chances add up, the power is the highest level's.
func _add_enchant(e: Enchant, level: int) -> void:
	for entry in enchants:
		if entry.enchant == e:
			entry.chance = float(entry.chance) + e.chance_at(level)
			if level > int(entry.level):
				entry.level = level
				entry.power = e.power_at(level)
			return
	enchants.append({"enchant": e, "chance": e.chance_at(level), "power": e.power_at(level), "level": level})


## The summed chance of an enchant (0 when not active).
func enchant_chance(id: String) -> float:
	for entry in enchants:
		if (entry.enchant as Enchant).id == id:
			return float(entry.chance)
	return 0.0


## Part of an enemy's hit that the armour stops.
func reduction(combat: CombatConfig, enemy_level: int) -> float:
	var half := ARMOR_HALF * combat.level_scale(enemy_level)
	return minf(MAX_REDUCTION, armor / (armor + half))
