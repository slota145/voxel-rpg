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
## Armour sets:
## - Pożerające Korzenie (nature): a rooted enemy's roots drain it and heal the player (RootFeast); the vines
##   leap to the nearest enemy within `size` m and entangle it (`count` stacks).
## - Stalowa Łuska (steel): a steel scale for every crack on enemies within `size` m (up to `count`), each taking
##   `guard` off the damage taken; at full scales an enemy's blow bounces back at it (SteelScales, `power`).
## - Skalny Pancerz (earth): a stone plate for every enemy stunned (up to `count`); a plate soaks up a whole blow
##   and shatters, its shards hurting (`power`) and dazing (`stacks`) the attacker within `size` m (RockMail).
## - Anielskie Skrzydła (light): `trigger` blindings within BLIND_MEMORY s of each other grow wings for
##   `duration` s (AngelWings): they heal `heal` of health a second, the player runs and rolls `speed` faster,
##   and every enemy miss sends a feather at it (`power`, `stacks` of glare).
## The strength (the enchants' levels) scales damage, healing and the scales' cut; counts and speed stay.

const STORM_EYE := preload("res://scripts/enchants/storm_eye.gd")
const BLOOD_VORTEX := preload("res://scripts/enchants/blood_vortex.gd")
const ICE_BURST := preload("res://scripts/enchants/ice_burst.gd")
const ROOT_FEAST := preload("res://scripts/enchants/root_feast.gd")
const STEEL_SCALES := preload("res://scripts/enchants/steel_scales.gd")
const ROCK_MAIL := preload("res://scripts/enchants/rock_mail.gd")
const ANGEL_WINGS := preload("res://scripts/enchants/angel_wings.gd")
## Blindings counted for Anielskie Skrzydła are forgotten this long after the last one (s).
const BLIND_MEMORY := 10.0
## How often the steel scales are counted (s).
const SCALE_CHECK := 0.2
## Charge counted for Oko Burzy is forgotten this long after the last stack (s).
const CHARGE_MEMORY := 8.0

var combat: PlayerCombat
## Charge gathered towards Oko Burzy.
var charge := 0
var _charge_left := 0.0
var _eye: EnchantFx
var _vortex: EnchantFx
## Stalowa Łuska's scales, Skalny Pancerz's plates, blindings towards Anielskie Skrzydła and the wings' time left.
var scales := 0
var plates := 0
var blindings := 0
var wings_left := 0.0
var _blind_left := 0.0
var _scale_check := 0.0
var _heal_store := 0.0
var _scales_fx: EnchantFx
var _mail: EnchantFx
var _wings: EnchantFx


func _physics_process(delta: float) -> void:
	if charge > 0:
		_charge_left -= delta
		if _charge_left <= 0.0:
			charge = 0
	if blindings > 0:
		_blind_left -= delta
		if _blind_left <= 0.0:
			blindings = 0
	_scale_check -= delta
	if _scale_check <= 0.0:
		_scale_check = SCALE_CHECK
		_count_scales()
		if plates > 0 and strength("earth") <= 0.0:
			plates = 0  # the set was taken off
	if wings_left > 0.0:
		wings_left = maxf(0.0, wings_left - delta)
		var s := strength("light")
		if s <= 0.0 or combat.is_dead():
			wings_left = 0.0
		else:
			_heal_store += combat.vitals.max_health * _bonus_set("light").heal * s * delta
			if _heal_store >= 1.0:
				combat.heal(floorf(_heal_store))
				_heal_store -= floorf(_heal_store)


## Forgets everything gathered (the player came back to life).
func reset() -> void:
	charge = 0
	scales = 0
	plates = 0
	blindings = 0
	wings_left = 0.0
	_heal_store = 0.0
	for fx in [_scales_fx, _mail, _wings]:
		if is_instance_valid(fx):
			fx.queue_free()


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


# --- armour sets ---

func _alive(fx: EnchantFx) -> bool:
	return is_instance_valid(fx) and not fx.is_queued_for_deletion()


## An enemy got rooted: Pożerające Korzenie drain it and leap on.
func enemy_rooted(enemy: Enemy) -> void:
	var s := strength("nature")
	if s <= 0.0:
		return
	var es := _bonus_set("nature")
	var fx := EnchantFx.start_bonus(ROOT_FEAST, combat.effects_parent(), combat, es, s, enemy.global_position, "entangle",
		float(es.count))
	fx.target = enemy


## Stalowa Łuska: one scale for every crack on enemies nearby.
func _count_scales() -> void:
	var s := strength("steel")
	if s <= 0.0 or combat == null or not combat.is_inside_tree():
		scales = 0
		return
	var es := _bonus_set("steel")
	var at := _player_spot()
	var cracks := 0
	for enemy in combat.enemies():
		var to := enemy.global_position - at
		if Vector2(to.x, to.z).length() - enemy.radius() <= es.size:
			cracks += enemy.status.cracks
	scales = mini(es.count, cracks)
	if scales > 0 and not _alive(_scales_fx):
		_scales_fx = EnchantFx.start_bonus(STEEL_SCALES, combat.effects_parent(), combat, es, s, at)


## Part of the damage taken that Stalowa Łuska takes off.
func scale_cut() -> float:
	if scales <= 0:
		return 0.0
	var s := strength("steel")
	return minf(0.9, scales * _bonus_set("steel").guard * s) if s > 0.0 else 0.0


## Whether the scales are full (blows bounce back).
func scales_full() -> bool:
	return scales > 0 and strength("steel") > 0.0 and scales >= _bonus_set("steel").count


## The player took a blow (hit or blocked) from an attacker: full scales send it back in sparks.
func struck(attacker: Enemy) -> void:
	if attacker == null or not is_instance_valid(attacker) or attacker.is_dead() or not scales_full():
		return
	if not _alive(_scales_fx):
		_scales_fx = EnchantFx.start_bonus(STEEL_SCALES, combat.effects_parent(), combat, _bonus_set("steel"),
			strength("steel"), _player_spot())
	_scales_fx.call("bounce", attacker)


## An enemy got stunned: Skalny Pancerz gives a stone plate.
func enemy_stunned(_enemy: Enemy) -> void:
	var s := strength("earth")
	if s <= 0.0:
		return
	var es := _bonus_set("earth")
	if plates >= es.count:
		return
	plates += 1
	if not _alive(_mail):
		_mail = EnchantFx.start_bonus(ROCK_MAIL, combat.effects_parent(), combat, es, s, _player_spot(), "daze",
			float(es.stacks))
	Sfx.play(combat.get_parent(), "stone_skin", null, -6.0, 0.1)


## A blow of `amount` reaches the player: a stone plate soaks it all up and shatters (true), or there is none.
func absorb(amount: float, attacker: Enemy) -> bool:
	if plates <= 0 or amount <= 0.0:
		return false
	if strength("earth") <= 0.0:
		plates = 0
		return false
	plates -= 1
	if _alive(_mail):
		_mail.call("shatter", attacker)
	return true


## An enemy got blinded: enough of them grow Anielskie Skrzydła.
func enemy_blinded(_enemy: Enemy) -> void:
	var s := strength("light")
	if s <= 0.0 or wings_left > 0.0:
		return
	var es := _bonus_set("light")
	blindings += 1
	_blind_left = BLIND_MEMORY
	if blindings < es.trigger:
		return
	blindings = 0
	wings_left = maxf(es.duration, 1.0)
	if _alive(_wings):
		_wings.queue_free()
	_wings = EnchantFx.start_bonus(ANGEL_WINGS, combat.effects_parent(), combat, es, s, _player_spot(), "glare",
		float(es.stacks))
	Sfx.play(combat.get_parent(), "wings", null, -3.0, 0.05)


## An enemy's attack missed the player: the wings send a feather at it.
func enemy_missed(enemy: Enemy) -> void:
	if wings_left > 0.0 and _alive(_wings) and is_instance_valid(enemy) and not enemy.is_dead():
		_wings.call("feather_at", enemy)


## How much faster the player runs and rolls now (Anielskie Skrzydła).
func speed_factor() -> float:
	if wings_left > 0.0:
		return 1.0 + _bonus_set("light").speed
	return 1.0
