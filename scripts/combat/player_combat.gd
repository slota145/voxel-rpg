class_name PlayerCombat
extends Node
## The player's fighting (GDD 7): a three-hit sword combo, a heavy attack, a roll that dodges hits, a block
## (a parry when raised just before the hit), health and stamina (Vitals), dying.
## A child of Player; Player calls step() every physics frame and moves the character as told here.

signal died
## A hit landed on the player: result is "hit", "blocked", "parried" or "dodged".
signal hit_taken(amount: float, result: String)
## The player's swing hit enemies (for the feel of it: a short freeze, camera shake).
signal struck(count: int, heavy: bool, crit: bool)
## A blow landed (hit or not): the moment the weapon reaches its target.
signal blow_landed(heavy: bool)
## An enchant's effect happened (legendary ones too).
signal enchant_triggered(enchant: Enchant)

## The same enchant does not happen again sooner than this (s); a second time in a row comes this much later.
const ENCHANT_GAP := 0.3
const ENCHANT_REPEAT := 0.15
## Armour enchants: health part under which "low health" ones may happen, and how much stronger the block
## ones are after a parry.
const LOW_HEALTH := 0.35
const PARRY_BOOST := 1.5

enum State { READY, LIGHT, HEAVY, DODGE, BLOCK, DEAD }

## Light combo: length of each swing and when it hits (s).
const LIGHT_TIMES: Array[float] = [0.34, 0.34, 0.5]
const LIGHT_HITS: Array[float] = [0.12, 0.12, 0.22]
## After a swing ends, the next press within this time continues the combo.
const CHAIN_GRACE := 0.35
const LIGHT_RANGE := 2.4
const LIGHT_ARC := 0.3  # cosine of the half-angle hit in front (about 70 degrees)
const HEAVY_TIME := 0.85
const HEAVY_HIT := 0.55
const HEAVY_RANGE := 2.9
const HEAVY_ARC := -0.2  # about 100 degrees
const DODGE_TIME := 0.45
const DODGE_SPEED := 9.0
## Hits pass through the roll during this part of it (s).
const DODGE_SAFE := 0.36
## A block raised this shortly before a hit is a parry.
const PARRY_WINDOW := 0.25
## Attacks turn towards an enemy this close (m) roughly in front.
const AIM_RANGE := 5.0
const AIM_ARC := -0.2
const LUNGE_SPEED := 3.0

var config: CombatConfig
var level := 1
var vitals: Vitals
var state := State.READY
## Light combo step (1..3) of the current or last swing.
var combo := 0
## Seconds the last stamina-costing move failed for want of stamina (the HUD flashes the bar).
var stamina_short := 10.0
## Numbers from the level and the worn items (set_stats).
var stats: PlayerStats
var rng := RandomNumberGenerator.new()
## Tests: a fixed chance of enchant effects and critical hits (negative: the real ones).
var forced_enchant_chance := -1.0
var forced_crit_chance := -1.0
## Time (s) of each enchant's last effect, so the same one waits ENCHANT_GAP.
var _enchant_last := {}
## Developer mode: takes no damage; stamina never runs out.
var invulnerable := false
var endless_stamina := false
## Pose while gathering (gather_ore, gather_wood, gather_herb; "" = none), set by the world.
var gather_action := ""
## Bonuses of the worn enchant sets (a child node).
var set_bonuses := SetBonuses.new()
## Guards from armour enchants: Kamienna Skóra cuts the damage taken (stone_cut, for stone_time seconds);
## Bariera Światła soaks up `barrier` damage (for barrier_time seconds).
var stone_cut := 0.0
var stone_time := 0.0
var barrier := 0.0
var barrier_time := 0.0

var _player: Player
var _t := 0.0
var _since_swing := 10.0
var _queued := false
var _hit_done := false
var _dodge_dir := Vector3.FORWARD


func _ready() -> void:
	_player = get_parent()
	set_bonuses.combat = self
	set_bonuses.name = "SetBonuses"
	add_child(set_bonuses)
	if config == null:
		setup(load("res://data/combat/default.tres"), 1)


func setup(combat_config: CombatConfig, start_level: int, inventory: Inventory = null) -> void:
	config = combat_config
	level = start_level
	vitals = Vitals.new(config.player_max_health(level), config.stamina)
	vitals.stamina_delay = config.stamina_delay
	vitals.health_delay = config.regen_delay
	set_stats(PlayerStats.compute(level, inventory, config))
	vitals.heal_full()


## New numbers (other items worn, a new level); health keeps its share of the maximum.
func set_stats(value: PlayerStats) -> void:
	stats = value
	vitals.set_max_health(stats.max_health)
	vitals.max_stamina = stats.max_stamina
	vitals.stamina = minf(vitals.stamina, vitals.max_stamina)
	vitals.stamina_regen = config.stamina_regen * stats.stamina_regen
	vitals.health_regen = config.regen_per_second * stats.health_regen


## A new level: more health, and the bars fill up.
func set_level(value: int, inventory: Inventory = null) -> void:
	level = value
	set_stats(PlayerStats.compute(level, inventory, config))
	vitals.heal_full()


func is_dead() -> bool:
	return state == State.DEAD


## Back on the feet with full health (after dying).
func revive() -> void:
	vitals.heal_full()
	state = State.READY
	combo = 0
	stone_time = 0.0
	barrier = 0.0
	barrier_time = 0.0
	set_bonuses.reset()
	_t = 0.0
	_player.visual.set_action("", 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.frozen:
		return
	var input := _player.input
	# on phones a touch also comes as a mouse click; there the fight buttons are on the screen
	var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
	if mouse and _player.touch_mode:
		return
	if event.is_action_pressed("attack_light"):
		input.attack = true
	elif event.is_action_pressed("attack_heavy"):
		input.heavy = true
	elif event.is_action_pressed("dodge"):
		input.dodge = true
	elif event.is_action_pressed("block"):
		input.block = true
	elif event.is_action_released("block"):
		input.block = false


## One physics frame; move_dir: where the player steers (world, flat, length 0..1).
func step(delta: float, move_dir: Vector3) -> void:
	vitals.tick(delta, state != State.BLOCK)
	if endless_stamina:
		vitals.stamina = vitals.max_stamina
	stamina_short += delta
	_t += delta
	stone_time = maxf(0.0, stone_time - delta)
	barrier_time = maxf(0.0, barrier_time - delta)
	if barrier_time <= 0.0:
		barrier = 0.0
	var input := _player.input
	var light := input.attack
	var heavy := input.heavy
	var dodge := input.dodge
	input.attack = false
	input.heavy = false
	input.dodge = false
	if state == State.DEAD:
		_player.visual.set_action("dead", _t)
		return
	match state:
		State.READY:
			_since_swing += delta
			if dodge:
				_start_dodge(move_dir)
			elif heavy:
				_start_heavy(move_dir)
			elif light:
				_start_light(combo + 1 if _since_swing < CHAIN_GRACE and combo < 3 else 1, move_dir)
			elif input.block:
				_set_state(State.BLOCK)
		State.LIGHT:
			var length := LIGHT_TIMES[combo - 1] / stats.attack_speed
			if light:
				_queued = true
			if not _hit_done and _t >= LIGHT_HITS[combo - 1] / stats.attack_speed:
				_hit_done = true
				_strike(config.combo_multipliers[combo - 1], LIGHT_RANGE + stats.reach, LIGHT_ARC, false)
			if dodge and _hit_done:
				_start_dodge(move_dir)
			elif _t >= length:
				if _queued and combo < 3:
					_start_light(combo + 1, move_dir)
				else:
					_since_swing = 0.0
					_set_state(State.READY)
		State.HEAVY:
			if not _hit_done and _t >= HEAVY_HIT / stats.attack_speed:
				_hit_done = true
				_strike(config.heavy_multiplier, HEAVY_RANGE + stats.reach, HEAVY_ARC, true)
			if _t >= HEAVY_TIME / stats.attack_speed:
				combo = 0
				_set_state(State.READY)
		State.DODGE:
			if _t >= DODGE_TIME:
				combo = 0
				_set_state(State.READY)
		State.BLOCK:
			if dodge:
				_start_dodge(move_dir)
			elif not input.block:
				_set_state(State.READY)
	_player.visual.set_action(action_name(), action_progress())


## Name of the pose CharacterVisual shows.
func action_name() -> String:
	match state:
		State.LIGHT:
			return "light%d" % combo
		State.HEAVY:
			return "heavy"
		State.DODGE:
			return "dodge"
		State.BLOCK:
			return "block"
		State.DEAD:
			return "dead"
	return gather_action


## Part of a move (0..1) at which its blow lands (the animation brings the weapon to its target right then).
static func impact_of(move: String) -> float:
	match move:
		"light1", "light2", "light3":
			var i := int(move.substr(5)) - 1
			return LIGHT_HITS[i] / LIGHT_TIMES[i]
		"heavy":
			return HEAVY_HIT / HEAVY_TIME
	return 0.5


func action_progress() -> float:
	match state:
		State.LIGHT:
			return _t / LIGHT_TIMES[combo - 1] * stats.attack_speed
		State.HEAVY:
			return _t / HEAVY_TIME * stats.attack_speed
		State.DODGE:
			return _t / DODGE_TIME
		State.DEAD:
			return _t
	return 0.0


## Part of the normal speed the player may walk with now.
func move_factor() -> float:
	match state:
		State.READY:
			return 1.0
		State.BLOCK:
			return 0.4
	return 0.0


## Speed added by the fighting itself: the roll, small steps forward with the swings.
func extra_velocity() -> Vector3:
	match state:
		State.DODGE:
			return _dodge_dir * DODGE_SPEED * speed_factor() * (1.0 - 0.5 * _t / DODGE_TIME)
		State.LIGHT:
			return facing_dir() * LUNGE_SPEED if _t < 0.12 else Vector3.ZERO
		State.HEAVY:
			var hit := HEAVY_HIT / stats.attack_speed
			return facing_dir() * LUNGE_SPEED * 1.5 if _t > hit - 0.12 and _t < hit + 0.05 else Vector3.ZERO
	return Vector3.ZERO


## How much faster than usual the player runs and rolls (Anielskie Skrzydła).
func speed_factor() -> float:
	return set_bonuses.speed_factor()


func is_rolling() -> bool:
	return state == State.DODGE


## The player may turn towards the walking direction (not in the middle of a swing).
func can_turn() -> bool:
	return state == State.READY or state == State.BLOCK


func can_jump() -> bool:
	return state == State.READY


## Where the character faces (flat, unit length).
func facing_dir() -> Vector3:
	var yaw := _player.visual.rotation.y
	return Vector3(-sin(yaw), 0, -cos(yaw))


## An enemy attack reaches the player; from: where it comes from; armour softens it by the enemy's level.
## Returns what happened. attacker: who struck (armour enchants answer it); thrown: a spear, not a blow.
func receive_hit(amount: float, from: Vector3, enemy_level := 1, attacker: Enemy = null, thrown := false) -> String:
	if state == State.DEAD:
		return "none"
	var result := "hit"
	if state == State.DODGE and _t <= DODGE_SAFE:
		result = "dodged"
	elif state == State.BLOCK:
		var to := from - _player.global_position
		to.y = 0.0
		if to.length() < 0.01 or to.normalized().dot(facing_dir()) > 0.1:
			result = "parried" if _t <= PARRY_WINDOW else "blocked"
	var taken := 0.0
	amount = roundf(amount * (1.0 - stats.reduction(config, enemy_level)))
	if invulnerable:
		amount = 0.0
	match result:
		"hit":
			if not set_bonuses.absorb(amount, attacker):
				taken = vitals.damage(_guarded(amount))
		"blocked":
			var blow := roundf(amount * stats.block_damage)
			if not set_bonuses.absorb(blow, attacker):
				taken = vitals.damage(_guarded(blow))
			vitals.drain(config.block_cost * stats.block_cost)
	_show_hit(taken, result)
	hit_taken.emit(taken, result)
	if vitals.is_dead():
		_die()
		return result
	if result == "hit" or result == "blocked":
		set_bonuses.struck(attacker)
	var answer := {"attacker": attacker, "from": from, "thrown": thrown, "parry": result == "parried"}
	match result:
		"hit":
			_trigger_enchants(Enchant.Trigger.STRUCK, attacker, answer)
		"blocked", "parried":
			_trigger_enchants(Enchant.Trigger.BLOCK, attacker, answer)
	if result != "dodged" and vitals.health < vitals.max_health * LOW_HEALTH:
		_trigger_enchants(Enchant.Trigger.LOW_HEALTH, attacker, answer)
	return result


## Damage left after the steel scales, the stone skin and the light barrier (which loses what it soaks up).
func _guarded(amount: float) -> float:
	amount = roundf(amount * (1.0 - set_bonuses.scale_cut()))
	if stone_time > 0.0:
		amount = roundf(amount * (1.0 - stone_cut))
	if barrier > 0.0 and amount > 0.0:
		var soaked := minf(barrier, amount)
		barrier -= soaked
		amount -= soaked
	return amount


## Kamienna Skóra: blows hurt `cut` less for `time` seconds (the stronger one wins).
func add_stone_skin(cut: float, time: float) -> void:
	stone_cut = maxf(cut, stone_cut if stone_time > 0.0 else 0.0)
	stone_time = maxf(stone_time, time)


## Bariera Światła: soaks up `amount` damage for `time` seconds (the stronger one wins).
func add_barrier(amount: float, time: float) -> void:
	barrier = maxf(barrier, amount)
	barrier_time = maxf(barrier_time, time)


func _show_hit(taken: float, result: String) -> void:
	var at := _player.global_position + Vector3(0, 2.2, 0)
	match result:
		"dodged":
			FloatingText.spawn(_effects(), at, tr("COMBAT_DODGE"), Color(0.8, 0.9, 1.0), 0.8)
		"parried":
			FloatingText.spawn(_effects(), at, tr("COMBAT_PARRY"), Color(1.0, 0.85, 0.3), 1.2)
		_:
			FloatingText.spawn(_effects(), at, str(int(taken)), Color(1.0, 0.35, 0.3) if result == "hit" else Color(0.6, 0.75, 1.0))


func _die() -> void:
	_set_state(State.DEAD)
	died.emit()


func _set_state(value: State) -> void:
	state = value
	_t = 0.0


func _start_light(step_number: int, move_dir: Vector3) -> void:
	combo = step_number
	_queued = false
	_hit_done = false
	_aim(move_dir)
	_set_state(State.LIGHT)


func _start_heavy(move_dir: Vector3) -> void:
	if not vitals.spend(config.heavy_cost):
		stamina_short = 0.0
		return
	_hit_done = false
	_aim(move_dir)
	_set_state(State.HEAVY)


func _start_dodge(move_dir: Vector3) -> void:
	if not vitals.spend(config.dodge_cost):
		stamina_short = 0.0
		return
	_dodge_dir = move_dir.normalized() if move_dir.length() > 0.1 else facing_dir()
	_player.visual.rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	_set_state(State.DODGE)
	Sfx.play(_player, "dodge", null, -4.0)
	_trigger_enchants(Enchant.Trigger.ROLL)


## Turns towards the nearest enemy roughly where the player wants to hit.
func _aim(move_dir: Vector3) -> void:
	var want := move_dir.normalized() if move_dir.length() > 0.1 else facing_dir()
	var best: Enemy = null
	var best_d := AIM_RANGE
	for enemy in enemies():
		var to := enemy.global_position - _player.global_position
		to.y = 0.0
		var d := to.length() - enemy.radius()
		if d < best_d and (to.length() < 0.01 or to.normalized().dot(want) >= AIM_ARC):
			best = enemy
			best_d = d
	var dir := want
	if best:
		dir = best.global_position - _player.global_position
		dir.y = 0.0
	if dir.length() > 0.01:
		_player.visual.rotation.y = atan2(-dir.x, -dir.z)


## Hits every enemy in front within reach; enchants may add their effects.
func _strike(multiplier: float, reach: float, arc: float, heavy: bool) -> void:
	blow_landed.emit(heavy)
	var forward := facing_dir()
	var hit_any := false
	var count := 0
	var any_crit := false
	var first: Enemy = null
	var first_d := INF
	for enemy in enemies():
		var to := enemy.global_position - _player.global_position
		if absf(to.y) > 2.5:
			continue
		to.y = 0.0
		var d := to.length() - enemy.radius()
		if d > reach:
			continue
		if d > 0.3 and to.normalized().dot(forward) < arc:
			continue
		any_crit = _hit_enemy(enemy, multiplier, heavy, _player.global_position) or any_crit
		hit_any = true
		count += 1
		if d < first_d:
			first = enemy
			first_d = d
	if hit_any:
		struck.emit(count, heavy, any_crit)
		_trigger_enchants(Enchant.Trigger.HIT, first)


## Enchants of a trigger (a hit, a roll, a block...): each by its summed chance; over 100% it happens surely
## and the rest is the chance of a second time right after. The same effect waits ENCHANT_GAP (or its own
## cooldown) before happening again. answer: about the blow taken (armour: attacker, from, thrown, parry).
func _trigger_enchants(trigger: Enchant.Trigger, target: Enemy = null, answer := {}) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for entry in stats.enchants:
		var e: Enchant = entry.enchant
		if e.trigger != trigger or now - float(_enchant_last.get(e.id, -1000.0)) < maxf(ENCHANT_GAP, e.cooldown):
			continue
		var chance := forced_enchant_chance if forced_enchant_chance >= 0.0 else float(entry.chance)
		var times := floori(chance) + (1 if rng.randf() < chance - floorf(chance) else 0)
		if times <= 0:
			continue
		_enchant_last[e.id] = now
		_enchant(e, entry, target, answer)
		if e.cooldown > ENCHANT_GAP:
			continue  # a long wait: never twice
		_repeat(e, entry, target, answer, mini(times, 2) - 1)


func _repeat(e: Enchant, entry: Dictionary, target: Enemy, answer: Dictionary, times: int) -> void:
	for k in times:
		await get_tree().create_timer(ENCHANT_REPEAT, false).timeout
		if is_inside_tree() and not is_dead():
			_enchant(e, entry, target if is_instance_valid(target) and not target.is_dead() else null, answer)


func _hit_enemy(enemy: Enemy, multiplier: float, heavy: bool, from: Vector3) -> bool:
	var crit_chance := forced_crit_chance if forced_crit_chance >= 0.0 else stats.crit
	var crit := rng.randf() < crit_chance
	var amount := config.player_hit(stats.weapon_damage, level, enemy.level, multiplier * (PlayerStats.CRIT_DAMAGE if crit else 1.0))
	enemy.take_hit(amount, heavy, from, crit)
	return crit


## Scripts of the enchant effects that live on their own (EnchantFx), by effect.
const FX_SCRIPTS := {
	Enchant.Effect.LIGHTNING: preload("res://scripts/enchants/chain_lightning.gd"),
	Enchant.Effect.STORM_RING: preload("res://scripts/enchants/storm_ring.gd"),
	Enchant.Effect.SKY_BOLT: preload("res://scripts/enchants/sky_bolt.gd"),
	Enchant.Effect.IGNITE: preload("res://scripts/enchants/ignite.gd"),
	Enchant.Effect.PHOENIX: preload("res://scripts/enchants/phoenix.gd"),
	Enchant.Effect.FIRE_TORNADO: preload("res://scripts/enchants/fire_tornado.gd"),
	Enchant.Effect.REND: preload("res://scripts/enchants/rend.gd"),
	Enchant.Effect.LEECH: preload("res://scripts/enchants/leech.gd"),
	Enchant.Effect.BLOOD_ERUPTION: preload("res://scripts/enchants/blood_eruption.gd"),
	Enchant.Effect.ICE_SPIKES: preload("res://scripts/enchants/ice_spikes.gd"),
	Enchant.Effect.CRYSTAL_WAVE: preload("res://scripts/enchants/crystal_wave.gd"),
	Enchant.Effect.BLIZZARD: preload("res://scripts/enchants/blizzard.gd"),
	Enchant.Effect.THORNS: preload("res://scripts/enchants/thorns.gd"),
	Enchant.Effect.SECOND_WIND: preload("res://scripts/enchants/second_wind.gd"),
	Enchant.Effect.BLOOM: preload("res://scripts/enchants/bloom.gd"),
	Enchant.Effect.RIPOSTE: preload("res://scripts/enchants/riposte.gd"),
	Enchant.Effect.STEEL_WHIRL: preload("res://scripts/enchants/steel_whirl.gd"),
	Enchant.Effect.DEFLECT: preload("res://scripts/enchants/deflect.gd"),
	Enchant.Effect.QUAKE: preload("res://scripts/enchants/quake.gd"),
	Enchant.Effect.STONE_SKIN: preload("res://scripts/enchants/stone_skin.gd"),
	Enchant.Effect.STONE_CIRCLE: preload("res://scripts/enchants/stone_circle.gd"),
	Enchant.Effect.LIGHT_BARRIER: preload("res://scripts/enchants/light_barrier.gd"),
	Enchant.Effect.BLINDING_FLASH: preload("res://scripts/enchants/blinding_flash.gd"),
	Enchant.Effect.LIGHT_TRAIL: preload("res://scripts/enchants/light_trail.gd"),
}
## Sound of each effect (Sfx).
const FX_SOUNDS := {
	Enchant.Effect.LIGHTNING: "zap", Enchant.Effect.STORM_RING: "zap", Enchant.Effect.SKY_BOLT: "thunder",
	Enchant.Effect.IGNITE: "ignite", Enchant.Effect.PHOENIX: "fire_whoosh", Enchant.Effect.FIRE_TORNADO: "fire_whoosh",
	Enchant.Effect.REND: "rend", Enchant.Effect.LEECH: "leech", Enchant.Effect.BLOOD_ERUPTION: "blood_burst",
	Enchant.Effect.ICE_SPIKES: "ice_spikes", Enchant.Effect.CRYSTAL_WAVE: "crystal_wave", Enchant.Effect.BLIZZARD: "blizzard",
	Enchant.Effect.THORNS: "thorns", Enchant.Effect.SECOND_WIND: "second_wind", Enchant.Effect.BLOOM: "bloom",
	Enchant.Effect.RIPOSTE: "riposte", Enchant.Effect.STEEL_WHIRL: "steel_whirl", Enchant.Effect.DEFLECT: "deflect",
	Enchant.Effect.QUAKE: "", Enchant.Effect.STONE_SKIN: "stone_skin", Enchant.Effect.STONE_CIRCLE: "stone_circle",
	Enchant.Effect.LIGHT_BARRIER: "light_barrier", Enchant.Effect.BLINDING_FLASH: "blinding_flash",
	Enchant.Effect.LIGHT_TRAIL: "light_trail",
}  # QUAKE: its own sound, when the roll ends


## An enchant's effect (entry: PlayerStats.enchants entry; target: the enemy the blow hit or who struck the
## player, may be null; answer: about a blow taken, see _trigger_enchants).
func _enchant(e: Enchant, entry: Dictionary, target: Enemy = null, answer := {}) -> void:
	var power := float(entry.get("power", e.power))
	var part := float(Enchant.POWER_AT[clampi(int(entry.get("level", Enchant.MAX_LEVEL)), 1, Enchant.MAX_LEVEL)])
	if answer.get("parry", false):
		power *= PARRY_BOOST
	if target == null:
		target = _nearest_enemy(LIGHT_RANGE + 1.5)
	if e.effect == Enchant.Effect.RIPOSTE and (target == null or target.is_dead() or _distance_to(target) > e.size):
		return  # nobody to strike back at
	if e.effect == Enchant.Effect.BLOOD_ERUPTION:
		target = _bleeding_near(target, LIGHT_RANGE + 1.5)
		if target == null:
			return  # only a bleeding enemy can burst
	if FX_SCRIPTS.has(e.effect):
		EnchantFx.start(FX_SCRIPTS[e.effect], _effects(), self, e, power, part, target, _player.global_position, facing_dir(),
			answer)
		if FX_SOUNDS[e.effect] != "":
			Sfx.play(_player, FX_SOUNDS[e.effect], null, -3.0, 0.08)
		enchant_triggered.emit(e)
		return
	var forward := facing_dir()
	var origin := _player.global_position
	var center := origin + forward * 1.6 if e.effect == Enchant.Effect.SHOCKWAVE else origin
	for enemy in enemies():
		if absf(enemy.global_position.y - origin.y) > 3.0:
			continue
		var to := enemy.global_position - center
		to.y = 0.0
		if to.length() - enemy.radius() < e.size:
			enchant_hit(enemy, power, e, center, e.effect == Enchant.Effect.SHOCKWAVE, part)
	EnchantEffect.spawn(_effects(), e, center, forward)
	Sfx.play(_player, "legend", null, -2.0, 0.03)
	enchant_triggered.emit(e)


## An enchant's damage (a part of a weapon hit) on an enemy, and the state it leaves (level_part: part of the
## enchant's full strength at its level).
## more: stacks of the state are this many times more (after a parry).
func enchant_hit(enemy: Enemy, power: float, e: Enchant, from: Vector3, heavy := false, level_part := 1.0, more := 1.0) -> void:
	if enemy.is_dead():
		return
	if power > 0.0:
		_hit_enemy(enemy, power, heavy, from)
	apply_status(enemy, e, level_part, more)


## The state an enchant leaves on an enemy: stacks (charge, chill, vines, cracks; `more` times as many), or
## burning or bleeding worth a part of a weapon hit.
func apply_status(enemy: Enemy, e: Enchant, level_part := 1.0, more := 1.0) -> void:
	if enemy.is_dead():
		return
	match e.status:
		"shock":
			var stacks := maxi(1, roundi(e.status_power))
			enemy.add_shock(stacks)
			set_bonuses.charged(stacks)
		"burn":
			enemy.add_burn(config.player_hit(stats.weapon_damage, level, enemy.level, e.status_power * level_part),
				set_bonuses.burn_time())
		"bleed":
			enemy.add_bleed(config.player_hit(stats.weapon_damage, level, enemy.level, e.status_power * level_part))
		"chill":
			enemy.add_chill(maxi(1, roundi(e.status_power)))
		"entangle":
			enemy.add_entangle(maxi(1, roundi(e.status_power * more)))
		"crack":
			enemy.add_crack(maxi(1, roundi(e.status_power * more)))
		"daze":
			enemy.add_daze(maxi(1, roundi(e.status_power * more)))
		"glare":
			enemy.add_glare(maxi(1, roundi(e.status_power * more)))


## How much a part of a weapon hit does to an enemy (no critical hits): for effects that hurt without a blow.
func enchant_damage(enemy: Enemy, multiplier: float) -> float:
	return config.player_hit(stats.weapon_damage, level, enemy.level, multiplier)


## Heals the player (Pijawka): shows the health gained above them; returns it.
func heal(amount: float) -> float:
	if is_dead():
		return 0.0
	var gained := vitals.heal(amount)
	if gained >= 1.0:
		FloatingText.spawn(_effects(), _player.global_position + Vector3(0, 2.3, 0), "+%d" % roundi(gained),
			Color(0.5, 1.0, 0.45), 1.0)
	return gained


func _distance_to(enemy: Enemy) -> float:
	var to := enemy.global_position - _player.global_position
	return Vector2(to.x, to.z).length()


## The hit enemy if it bleeds, else the nearest bleeding enemy within a distance (m), or null.
func _bleeding_near(hit: Enemy, distance: float) -> Enemy:
	if hit and not hit.is_dead() and hit.status.bleeding():
		return hit
	var best: Enemy = null
	var best_d := distance
	for enemy in enemies():
		if not enemy.status.bleeding():
			continue
		var d := enemy.global_position.distance_to(_player.global_position) - enemy.radius()
		if d < best_d:
			best = enemy
			best_d = d
	return best


## The nearest living enemy within a distance (m), or null.
func _nearest_enemy(distance: float) -> Enemy:
	var best: Enemy = null
	var best_d := distance
	for enemy in enemies():
		var d := enemy.global_position.distance_to(_player.global_position) - enemy.radius()
		if d < best_d:
			best = enemy
			best_d = d
	return best


## Moves the player out of enemies' bodies (bumping into them, without climbing on top); not while rolling.
func push_out_of_enemies() -> void:
	if state == State.DODGE:
		return
	for enemy in enemies():
		var to := _player.global_position - enemy.global_position
		if absf(to.y) > 1.6:
			continue
		to.y = 0.0
		var overlap := enemy.radius() + 0.35 - to.length()
		if overlap > 0.0:
			var away := to.normalized() if to.length() > 0.01 else -facing_dir()
			_player.global_position += away * overlap


## Living enemies in the scene.
func enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	if not is_inside_tree():
		return result
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy := node as Enemy
		if enemy and not enemy.is_dead():
			result.append(enemy)
	return result


## An enemy fell (whoever finished it): for set bonuses.
func enemy_fell(enemy: Enemy) -> void:
	set_bonuses.enemy_fell(enemy)


## An enemy's ice crystal broke: for set bonuses.
func ice_broke(enemy: Enemy) -> void:
	set_bonuses.ice_broke(enemy)


## An enemy got rooted, stunned or blinded, or its attack missed: for set bonuses.
func enemy_rooted(enemy: Enemy) -> void:
	set_bonuses.enemy_rooted(enemy)


func enemy_stunned(enemy: Enemy) -> void:
	set_bonuses.enemy_stunned(enemy)


func enemy_blinded(enemy: Enemy) -> void:
	set_bonuses.enemy_blinded(enemy)


func enemy_missed(enemy: Enemy) -> void:
	set_bonuses.enemy_missed(enemy)


## Where effects go in the world.
func effects_parent() -> Node:
	return _effects()


func _effects() -> Node:
	return _player.get_parent() if _player.get_parent() else _player
