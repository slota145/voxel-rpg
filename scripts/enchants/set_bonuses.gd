class_name SetBonuses
extends Node
## The set bonuses of the player's worn items (GDD 8: three enchants of one set on one item), and what wakes
## them. A child of PlayerCombat, which tells it about the states the player leaves and about fallen enemies:
## - Oko Burzy (storm): every charge stack the player's effects leave counts; `trigger` of them within
##   CHARGE_MEMORY seconds of each other call a storm cloud over the player (StormEye) for `duration` s; charge
##   gathered meanwhile makes it last longer and strike faster.
## - Pożoga (fire): burning does all its damage in `duration` s (1 s), flaring up.
## - Krwawy Wir (blood): every enemy that falls gives a drop of blood to a vortex around the player
##   (BloodVortex); `count` drops burst in a wave of blood and heal the player.
## - Pękający Lód (ice): when an enemy's ice breaks (it melts or the enemy dies frozen) the crystal bursts
##   (IceBurst), hurting and chilling (`count` stacks) the enemies within `size` m – freezing spreads.

const STORM_EYE := preload("res://scripts/enchants/storm_eye.gd")
const BLOOD_VORTEX := preload("res://scripts/enchants/blood_vortex.gd")
const ICE_BURST := preload("res://scripts/enchants/ice_burst.gd")
## Charge counted for Oko Burzy is forgotten this long after the last stack (s).
const CHARGE_MEMORY := 8.0

var combat: PlayerCombat
## Charge gathered towards Oko Burzy.
var charge := 0
var _charge_left := 0.0
var _eye: EnchantFx
var _vortex: EnchantFx


func _physics_process(delta: float) -> void:
	if charge > 0:
		_charge_left -= delta
		if _charge_left <= 0.0:
			charge = 0


## Strength of a woken bonus (0: not woken).
func strength(id: String) -> float:
	if combat == null or combat.stats == null:
		return 0.0
	return combat.stats.set_strength(id)


func _bonus_set(id: String) -> EnchantSet:
	for entry in combat.stats.sets:
		if (entry.set as EnchantSet).id == id:
			return entry.set
	return null


## The player's effects left charge on an enemy.
func charged(stacks: int) -> void:
	var s := strength("storm")
	if s <= 0.0 or stacks <= 0:
		return
	if is_instance_valid(_eye) and not _eye.is_queued_for_deletion():
		_eye.call("feed", stacks)
		return
	charge += stacks
	_charge_left = CHARGE_MEMORY
	var es := _bonus_set("storm")
	if charge >= es.trigger:
		charge = 0
		_eye = EnchantFx.start_bonus(STORM_EYE, combat.effects_parent(), combat, es, s, _player_spot())
		Sfx.play(combat.get_parent(), "thunder", null, -4.0, 0.05)


## How long the player's burning lasts on enemies (s): Pożoga makes it short.
func burn_time() -> float:
	if strength("fire") > 0.0:
		return maxf(0.2, _bonus_set("fire").duration)
	return EnemyStatus.BURN_TIME


## An enemy fell: Krwawy Wir gets a drop of its blood.
func enemy_fell(enemy: Enemy) -> void:
	var s := strength("blood")
	if s <= 0.0:
		return
	if not is_instance_valid(_vortex) or _vortex.is_queued_for_deletion():
		_vortex = EnchantFx.start_bonus(BLOOD_VORTEX, combat.effects_parent(), combat, _bonus_set("blood"), s, _player_spot(),
			"bleed", 0.4)
	_vortex.call("add_drop", EnchantFx.chest(enemy))


## An enemy's ice broke: Pękający Lód bursts the crystal.
func ice_broke(enemy: Enemy) -> void:
	var s := strength("ice")
	if s <= 0.0:
		return
	var at := enemy.global_position
	var fx := EnchantFx.start_bonus(ICE_BURST, combat.effects_parent(), combat, _bonus_set("ice"), s, at, "chill",
		float(_bonus_set("ice").count))
	fx.target = enemy
	Sfx.play(combat.get_parent(), "ice_spikes", at + Vector3(0, 0.8, 0), -3.0, 0.1)


func _player_spot() -> Vector3:
	return (combat.get_parent() as Node3D).global_position
