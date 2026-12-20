class_name EnemyStatus
extends RefCounted
## States enchants leave on an enemy (GDD 8): burning (stacks, each burns away its own damage over BURN_TIME)
## and charge (stacks of electricity that fade SHOCK_TIME after the last one; storm effects grow with them).
## Pure logic: Enemy calls tick() and takes the burn damage it returns; StatusView shows the states.

## Seconds a burn stack lasts, and how often it hurts.
const BURN_TIME := 4.0
const BURN_TICK := 0.5
const MAX_BURNS := 5
## Charge: most stacks, and seconds after the last one when all of it fades.
const MAX_SHOCK := 10
const SHOCK_TIME := 5.0

## Burn stacks: [damage left, seconds left].
var burns: Array[Vector2] = []
var shock := 0
var _shock_left := 0.0
var _tick := 0.0


func burning() -> bool:
	return not burns.is_empty()


## Damage still to burn away.
func burn_left() -> float:
	var total := 0.0
	for b in burns:
		total += b.x
	return total


## A new burn stack doing `damage` over BURN_TIME (the weakest one goes when there are too many).
func add_burn(damage: float) -> void:
	if damage <= 0.0:
		return
	if burns.size() >= MAX_BURNS:
		var weakest := 0
		for i in burns.size():
			if burns[i].x < burns[weakest].x:
				weakest = i
		burns.remove_at(weakest)
	burns.append(Vector2(damage, BURN_TIME))


func add_shock(stacks: int) -> void:
	shock = mini(MAX_SHOCK, shock + maxi(0, stacks))
	_shock_left = SHOCK_TIME


## Time passes; returns the burn damage done now (on BURN_TICK beats).
func tick(delta: float) -> float:
	if shock > 0:
		_shock_left -= delta
		if _shock_left <= 0.0:
			shock = 0
	if burns.is_empty():
		_tick = 0.0
		return 0.0
	_tick += delta
	if _tick < BURN_TICK:
		return 0.0
	var step := _tick
	_tick = 0.0
	var damage := 0.0
	for i in range(burns.size() - 1, -1, -1):
		var b := burns[i]
		var part := b.x * minf(1.0, step / maxf(b.y, 0.001))
		damage += part
		b.x -= part
		b.y -= step
		if b.y <= 0.001 or b.x <= 0.01:
			burns.remove_at(i)
		else:
			burns[i] = b
	return damage


func clear() -> void:
	burns.clear()
	shock = 0
