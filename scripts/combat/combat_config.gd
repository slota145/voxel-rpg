class_name CombatConfig
extends Resource
## Numbers of the fighting (GDD 6, 7): health, damage and experience by level, stamina, the death penalty.
## Data file: data/combat/default.tres. Pure functions, testable without a window.

@export_group("Growth")
## Health and damage grow this much per level (0.15 = +15% of the level 1 value per level).
@export var growth_per_level := 0.15
## Damage changes this much per level of difference between attacker and defender (0.08 = 8%) ...
@export var level_gap_step := 0.08
## ... but never below / above these multipliers.
@export var level_gap_min := 0.4
@export var level_gap_max := 2.0

@export_group("Player")
@export var player_health := 100.0
## Damage of one light sword hit at level 1.
@export var player_damage := 10.0
## Damage multipliers of the light combo hits and of the heavy attack.
@export var combo_multipliers: PackedFloat32Array = [1.0, 1.0, 1.6]
@export var heavy_multiplier := 2.6
## Health regained per second out of combat (part of the maximum), after this many seconds without being hit.
@export var regen_per_second := 0.04
@export var regen_delay := 6.0

@export_group("Stamina")
@export var stamina := 100.0
@export var stamina_regen := 32.0
## Seconds after spending stamina before it starts coming back.
@export var stamina_delay := 0.6
@export var dodge_cost := 25.0
@export var heavy_cost := 20.0
## Stamina lost per blocked hit, and the part of the damage that goes through a block.
@export var block_cost := 15.0
@export_range(0.0, 1.0) var block_damage := 0.2

@export_group("Experience")
## Experience needed for the next level: base * level ^ power + flat ...
@export var xp_base := 60.0
@export var xp_power := 1.4
@export var xp_flat := 40.0
## ... and from the soft cap on, this many times more (GDD 6: levels past 60 come slowly).
@export var soft_cap := 60
@export var after_cap_factor := 5.0
## Experience from an enemy: its type's factor * (kill_base + kill_per_level * enemy level).
@export var kill_base := 8.0
@export var kill_per_level := 4.0
## Enemies this many levels below the player give less, down to the minimum part.
@export var xp_gray_gap := 3
@export var xp_gray_min := 0.1
## Part of the experience needed for the next level lost on death (never a whole level).
@export_range(0.0, 1.0) var death_xp_loss := 0.1

@export_group("Camps")
## Enemies live in camps: the world is cut into cells this many columns wide, each may hold one camp.
@export var camp_cell := 48
@export_range(0.0, 1.0) var camp_chance := 0.3
## Chance that a cell holds a group of animals (hares...), counted apart from camps.
@export_range(0.0, 1.0) var animal_chance := 0.35
## No camps this close (columns) to shrines, villages (counted from their edge) and the start.
@export var safe_from_shrines := 50.0
@export var safe_from_villages := 40.0
@export var safe_from_start := 70.0
## Levels of a camp may differ from the land's level by up to this much.
@export var level_spread := 1


## How much a level-scaled number grows from level 1.
func level_scale(level: int) -> float:
	return 1.0 + growth_per_level * float(maxi(level, 1) - 1)


## Damage multiplier from the level difference: stronger attackers hit harder.
func gap_factor(attacker_level: int, defender_level: int) -> float:
	return clampf(1.0 + level_gap_step * float(attacker_level - defender_level), level_gap_min, level_gap_max)


func player_max_health(level: int) -> float:
	return roundf(player_health * level_scale(level))


## Damage of a player hit on an enemy: weapon damage (PlayerStats), multiplier: combo step or heavy attack.
func player_hit(weapon_damage: float, level: int, enemy_level: int, multiplier: float) -> float:
	return roundf(weapon_damage * multiplier * gap_factor(level, enemy_level))


func enemy_max_health(type: EnemyType, level: int) -> float:
	return roundf(type.health * level_scale(level))


func enemy_hit(type: EnemyType, level: int, player_level: int) -> float:
	return roundf(type.damage * level_scale(level) * gap_factor(level, player_level))


## Experience needed to go from a level to the next one.
func xp_to_next(level: int) -> int:
	var l := float(maxi(level, 1))
	var xp := xp_base * pow(l, xp_power) + xp_flat
	if level >= soft_cap:
		xp *= after_cap_factor
	return roundi(xp)


## Experience for defeating an enemy.
func kill_xp(type: EnemyType, enemy_level: int, player_level: int) -> int:
	var xp := type.xp_factor * (kill_base + kill_per_level * float(enemy_level))
	var gap := player_level - enemy_level
	if gap > xp_gray_gap:
		xp *= maxf(xp_gray_min, 1.0 - 0.2 * float(gap - xp_gray_gap))
	elif gap < 0:
		xp *= 1.0 + 0.1 * float(mini(-gap, 5))
	return maxi(1, roundi(xp))
