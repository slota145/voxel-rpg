class_name EnemyStatus
extends RefCounted
## States enchants leave on an enemy (GDD 8):
## - burning and bleeding: stacks, each doing its own damage over its time (BURN_TIME, BLEED_TIME);
## - charge: stacks of electricity that fade SHOCK_TIME after the last one (storm effects grow with them);
## - chill: stacks that slow the enemy (moving and attacking, CHILL_SLOW each); at FREEZE_AT it freezes in an
##   ice crystal for FREEZE_TIME – it stands still and takes more damage (FROZEN_DAMAGE). Steady enemies
##   (bosses, golems) don't freeze solid: they are only strongly slowed for that time. After a freeze the
##   enemy can't freeze again for THAW_GUARD seconds;
## - entanglement (nature): stacks of vines that slow walking (ENTANGLE_SLOW each); at ROOT_AT the enemy is
##   rooted for ROOT_TIME – it can still swing but not walk, charge or leap (steady ones only walk slowly,
##   STEADY_ROOTED); then ROOT_GUARD seconds without rooting;
## - cracked armour (steel): stacks, each CRACK_DAMAGE more damage taken, fading CRACK_TIME after the last;
## - daze (earth): stacks; at STUN_AT the enemy is stunned for STUN_TIME (it stands and can't attack; steady
##   ones only stagger), then STUN_GUARD seconds without stunning;
## - glare (light): stacks, each MISS_PER_STACK chance its attacks miss; at BLIND_AT it is blinded for
##   BLIND_TIME (it always misses and stumbles about; steady ones only miss more), then BLIND_GUARD seconds.
## Pure logic: Enemy calls tick() and takes the damage it returns, slows by time_scale() and walks by
## walk_scale(); StatusView
## shows the states.

## Seconds a burn stack lasts, and how often burning and bleeding hurt.
const BURN_TIME := 4.0
const BURN_TICK := 0.5
const MAX_BURNS := 5
const BLEED_TIME := 5.0
const MAX_BLEEDS := 8
## Charge: most stacks, and seconds after the last one when all of it fades.
const MAX_SHOCK := 10
const SHOCK_TIME := 5.0
## Chill: stacks to freeze, how much one stack slows, and seconds after the last stack when it fades.
const FREEZE_AT := 5
const CHILL_SLOW := 0.1
const CHILL_TIME := 4.0
const FREEZE_TIME := 2.5
const THAW_GUARD := 2.0
const FROZEN_DAMAGE := 1.3
## How fast a steady enemy still moves while "frozen".
const STEADY_FROZEN := 0.35
## Entanglement: stacks to root, how much one stack slows walking, seconds it fades after the last stack.
const ROOT_AT := 5
const ENTANGLE_SLOW := 0.08
const ENTANGLE_TIME := 4.0
const ROOT_TIME := 2.0
const ROOT_GUARD := 2.0
const STEADY_ROOTED := 0.4
## Cracked armour: most stacks, more damage taken per stack, seconds it fades after the last stack.
const MAX_CRACKS := 10
const CRACK_DAMAGE := 0.04
const CRACK_TIME := 6.0
## Daze (earth): stacks to stun, seconds of the stun, seconds it fades after the last stack, guard after.
const STUN_AT := 5
const STUN_TIME := 1.5
const DAZE_TIME := 4.0
const STUN_GUARD := 2.0
## Glare (light): stacks to blind, miss chance per stack, seconds blinded, fade after the last stack, guard.
const BLIND_AT := 5
const MISS_PER_STACK := 0.1
const BLIND_TIME := 2.0
const GLARE_TIME := 4.0
const BLIND_GUARD := 2.0

## Burn and bleed stacks: [damage left, seconds left].
var burns: Array[Vector2] = []
var bleeds: Array[Vector2] = []
var shock := 0
var chill := 0
## Seconds of freeze left (0 = not frozen), and whether it is a real freeze (not a steady enemy's slow).
var frozen := 0.0
var solid := false
var entangle := 0
## Seconds of rooting left (0 = free), and whether it really holds (not a steady enemy's slow).
var rooted := 0.0
var held := false
var cracks := 0
var _entangle_left := 0.0
var _root_guard := 0.0
var _crack_left := 0.0
var daze := 0
## Seconds of stun left (only real stuns: steady enemies stagger instead).
var stunned := 0.0
var glare := 0
## Seconds of blindness left (only real blindness: steady enemies only miss more).
var blinded := 0.0
var _daze_left := 0.0
var _stun_guard := 0.0
var _glare_left := 0.0
var _blind_guard := 0.0
var _shock_left := 0.0
var _chill_left := 0.0
var _guard := 0.0
var _tick := 0.0


func burning() -> bool:
	return not burns.is_empty()


func bleeding() -> bool:
	return not bleeds.is_empty()


func is_frozen() -> bool:
	return frozen > 0.0


## Whether any state is on (Enemy only ticks then).
func active() -> bool:
	return burning() or bleeding() or shock > 0 or chill > 0 or frozen > 0.0 or _guard > 0.0 \
		or entangle > 0 or rooted > 0.0 or _root_guard > 0.0 or cracks > 0 \
		or daze > 0 or stunned > 0.0 or _stun_guard > 0.0 or glare > 0 or blinded > 0.0 or _blind_guard > 0.0


func is_stunned() -> bool:
	return stunned > 0.0


func is_blinded() -> bool:
	return blinded > 0.0


## Daze stacks; returns true when they reach STUN_AT (a steady enemy then only staggers: no stun time).
func add_daze(stacks: int, can_stun := true) -> bool:
	if stacks <= 0 or stunned > 0.0:
		return false
	daze = mini(STUN_AT, daze + stacks)
	_daze_left = DAZE_TIME
	if daze >= STUN_AT and _stun_guard <= 0.0:
		daze = 0
		_stun_guard = STUN_GUARD + (STUN_TIME if can_stun else 0.0)
		if can_stun:
			stunned = STUN_TIME
		return true
	return false


## Glare stacks; returns true if the enemy got blinded now (never a steady one).
func add_glare(stacks: int, can_blind := true) -> bool:
	if stacks <= 0 or blinded > 0.0:
		return false
	glare = mini(BLIND_AT, glare + stacks)
	_glare_left = GLARE_TIME
	if glare >= BLIND_AT and _blind_guard <= 0.0 and can_blind:
		blinded = BLIND_TIME
		return true
	return false


## Chance that its attack misses (glare stacks; always while blinded).
func miss_chance() -> float:
	return 1.0 if blinded > 0.0 else MISS_PER_STACK * glare


func is_rooted() -> bool:
	return rooted > 0.0


## Damage still to burn or bleed away.
func burn_left() -> float:
	return _left(burns)


func bleed_left() -> float:
	return _left(bleeds)


## A new burn stack doing `damage` over `time` (BURN_TIME; the weakest one goes when there are too many).
func add_burn(damage: float, time := BURN_TIME) -> void:
	_add_stack(burns, damage, time, MAX_BURNS)


## A new bleed stack doing `damage` over BLEED_TIME.
func add_bleed(damage: float) -> void:
	_add_stack(bleeds, damage, BLEED_TIME, MAX_BLEEDS)


func add_shock(stacks: int) -> void:
	shock = mini(MAX_SHOCK, shock + maxi(0, stacks))
	_shock_left = SHOCK_TIME


## Chill stacks; returns true if the enemy froze now. `can_freeze_solid`: false for steady enemies.
func add_chill(stacks: int, can_freeze_solid := true) -> bool:
	if stacks <= 0 or frozen > 0.0:
		return false
	chill = mini(FREEZE_AT, chill + stacks)
	_chill_left = CHILL_TIME
	if chill >= FREEZE_AT and _guard <= 0.0:
		frozen = FREEZE_TIME
		solid = can_freeze_solid
		return true
	return false


## Entanglement stacks; returns true if the enemy got rooted now. `can_hold`: false for steady enemies.
func add_entangle(stacks: int, can_hold := true) -> bool:
	if stacks <= 0 or rooted > 0.0:
		return false
	entangle = mini(ROOT_AT, entangle + stacks)
	_entangle_left = ENTANGLE_TIME
	if entangle >= ROOT_AT and _root_guard <= 0.0:
		rooted = ROOT_TIME
		held = can_hold
		return true
	return false


func add_crack(stacks: int) -> void:
	if stacks <= 0:
		return
	cracks = mini(MAX_CRACKS, cracks + stacks)
	_crack_left = CRACK_TIME


## How fast it walks (on top of time_scale): slower when entangled, 0 rooted.
func walk_scale() -> float:
	if rooted > 0.0:
		return 0.0 if held else STEADY_ROOTED
	return 1.0 - ENTANGLE_SLOW * entangle


## How fast the enemy's own time runs (moving, attacking, animating): 1 normal, less when chilled, 0 frozen.
func time_scale() -> float:
	if frozen > 0.0:
		return 0.0 if solid else STEADY_FROZEN
	return 1.0 - CHILL_SLOW * chill


## Multiplier of the damage hits do to it (more while frozen in ice).
func damage_taken() -> float:
	return (FROZEN_DAMAGE if frozen > 0.0 and solid else 1.0) * (1.0 + CRACK_DAMAGE * cracks)


## Time passes; returns the damage done now (on BURN_TICK beats): x – burning, y – bleeding.
func tick(delta: float) -> Vector2:
	if shock > 0:
		_shock_left -= delta
		if _shock_left <= 0.0:
			shock = 0
	_guard = maxf(0.0, _guard - delta)
	if frozen > 0.0:
		frozen -= delta
		if frozen <= 0.0:
			frozen = 0.0
			chill = 0
			_guard = THAW_GUARD
	elif chill > 0:
		_chill_left -= delta
		if _chill_left <= 0.0:
			chill = 0
	_root_guard = maxf(0.0, _root_guard - delta)
	if rooted > 0.0:
		rooted -= delta
		if rooted <= 0.0:
			rooted = 0.0
			entangle = 0
			_root_guard = ROOT_GUARD
	elif entangle > 0:
		_entangle_left -= delta
		if _entangle_left <= 0.0:
			entangle = 0
	_stun_guard = maxf(0.0, _stun_guard - delta)
	if stunned > 0.0:
		stunned = maxf(0.0, stunned - delta)
	if daze > 0:
		_daze_left -= delta
		if _daze_left <= 0.0:
			daze = 0
	_blind_guard = maxf(0.0, _blind_guard - delta)
	if blinded > 0.0:
		blinded -= delta
		if blinded <= 0.0:
			blinded = 0.0
			glare = 0
			_blind_guard = BLIND_GUARD
	elif glare > 0:
		_glare_left -= delta
		if _glare_left <= 0.0:
			glare = 0
	if cracks > 0:
		_crack_left -= delta
		if _crack_left <= 0.0:
			cracks = 0
	if burns.is_empty() and bleeds.is_empty():
		_tick = 0.0
		return Vector2.ZERO
	_tick += delta
	if _tick < BURN_TICK:
		return Vector2.ZERO
	var step := _tick
	_tick = 0.0
	return Vector2(_drain(burns, step), _drain(bleeds, step))


func clear() -> void:
	burns.clear()
	bleeds.clear()
	shock = 0
	chill = 0
	frozen = 0.0
	_guard = 0.0
	entangle = 0
	rooted = 0.0
	_root_guard = 0.0
	cracks = 0
	daze = 0
	stunned = 0.0
	_stun_guard = 0.0
	glare = 0
	blinded = 0.0
	_blind_guard = 0.0


static func _left(stacks: Array[Vector2]) -> float:
	var total := 0.0
	for s in stacks:
		total += s.x
	return total


static func _add_stack(stacks: Array[Vector2], damage: float, time: float, most: int) -> void:
	if damage <= 0.0:
		return
	if stacks.size() >= most:
		var weakest := 0
		for i in stacks.size():
			if stacks[i].x < stacks[weakest].x:
				weakest = i
		stacks.remove_at(weakest)
	stacks.append(Vector2(damage, time))


## Each stack does its share of the damage for `step` seconds; spent stacks go.
static func _drain(stacks: Array[Vector2], step: float) -> float:
	var damage := 0.0
	for i in range(stacks.size() - 1, -1, -1):
		var s := stacks[i]
		var part := s.x * minf(1.0, step / maxf(s.y, 0.001))
		damage += part
		s.x -= part
		s.y -= step
		if s.y <= 0.001 or s.x <= 0.01:
			stacks.remove_at(i)
		else:
			stacks[i] = s
	return damage
