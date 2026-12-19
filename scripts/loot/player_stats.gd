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
## Chance of a critical hit (0..1); critical hits deal CRIT_DAMAGE times more.
var crit := 0.0
## Multipliers of health and stamina regeneration.
var health_regen := 1.0
var stamina_regen := 1.0
## Part of a blocked hit that goes through, and the stamina multiplier of blocking.
var block_damage := 0.2
var block_cost := 1.0
## Legend of the main weapon (or of the second one), or null.
var legends: Array[Legend] = []
## Look of the weapons: kinds ("" = none) and whether the main one is two-handed.
var main_kind := ""
var offhand_kind := ""
var two_handed := false

const CRIT_DAMAGE := 1.5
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
	var loot := inventory.config if inventory else null
	var health_bonus := 0
	var stamina_bonus := 0
	var damage_pct := 0
	var speed_pct := 0
	var crit_pct := 0
	var hregen_pct := 0
	var sregen_pct := 0
	s.max_health = combat.player_max_health(level)
	s.max_stamina = combat.stamina
	s.block_damage = combat.block_damage
	if inventory:
		for slot: int in inventory.equipped:
			var item: Item = inventory.equipped[slot]
			s.armor += item.armor(combat)
			health_bonus += item.stat(loot, &"health")
			stamina_bonus += item.stat(loot, &"stamina")
			s.armor += item.stat(loot, &"armor")
			damage_pct += item.stat(loot, &"damage")
			speed_pct += item.stat(loot, &"attack_speed")
			crit_pct += item.stat(loot, &"crit")
			hregen_pct += item.stat(loot, &"health_regen")
			sregen_pct += item.stat(loot, &"stamina_regen")
	var main: Item = inventory.worn(ItemBase.Slot.WEAPON) if inventory else null
	var off: Item = inventory.worn(ItemBase.Slot.OFFHAND) if inventory else null
	if main:
		s.weapon_damage = main.damage(combat)
		s.attack_speed = main.base.speed
		s.reach = main.base.reach
		s.main_kind = main.base.kind
		s.two_handed = main.is_two_handed()
		if main.legend:
			s.legends.append(main.legend)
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
			if off.legend:
				s.legends.append(off.legend)
	s.weapon_damage = roundf(s.weapon_damage * (1.0 + damage_pct / 100.0))
	s.attack_speed *= 1.0 + speed_pct / 100.0
	s.max_health += health_bonus
	s.max_stamina += stamina_bonus
	s.crit = clampf(crit_pct / 100.0, 0.0, 0.75)
	s.health_regen = 1.0 + hregen_pct / 100.0
	s.stamina_regen = 1.0 + sregen_pct / 100.0
	return s


## Part of an enemy's hit that the armour stops.
func reduction(combat: CombatConfig, enemy_level: int) -> float:
	var half := ARMOR_HALF * combat.level_scale(enemy_level)
	return minf(MAX_REDUCTION, armor / (armor + half))
