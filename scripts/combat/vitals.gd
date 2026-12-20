class_name Vitals
extends RefCounted
## Health and stamina of a fighter, with their regeneration. Pure data (the player and enemies use it).

var max_health := 100.0
var health := 100.0
var max_stamina := 0.0
var stamina := 0.0
## Stamina per second, and the pause after spending it.
var stamina_regen := 0.0
var stamina_delay := 0.0
## Part of the maximum health per second, starting this many seconds after the last hit.
var health_regen := 0.0
var health_delay := 0.0

var _since_hit := 1000.0
var _since_spend := 1000.0


func _init(health_value := 100.0, stamina_value := 0.0) -> void:
	max_health = health_value
	health = health_value
	max_stamina = stamina_value
	stamina = stamina_value


func is_dead() -> bool:
	return health <= 0.0


## Takes damage; returns the damage really taken.
func damage(amount: float) -> float:
	if is_dead():
		return 0.0
	var taken := minf(health, maxf(amount, 0.0))
	health -= taken
	_since_hit = 0.0
	return taken


func heal_full() -> void:
	health = max_health
	stamina = max_stamina
	_since_hit = 1000.0
	_since_spend = 1000.0


## Spends stamina if there is enough; returns false (and spends nothing) otherwise.
func spend(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	_since_spend = 0.0
	return true


## Spends stamina even below zero (a block always holds, but empties the bar).
func drain(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_since_spend = 0.0


## Seconds since the last hit taken.
func since_hit() -> float:
	return _since_hit


func tick(delta: float, regen_stamina := true) -> void:
	_since_hit += delta
	_since_spend += delta
	if is_dead():
		return
	if regen_stamina and _since_spend >= stamina_delay:
		stamina = minf(max_stamina, stamina + stamina_regen * delta)
	if health_regen > 0.0 and _since_hit >= health_delay:
		health = minf(max_health, health + max_health * health_regen * delta)


## A new maximum health keeping the same share of health (level up).
func set_max_health(value: float) -> void:
	var share := health / max_health if max_health > 0.0 else 1.0
	max_health = value
	health = value * share


## Heals up to the maximum; returns the health really gained.
func heal(amount: float) -> float:
	if is_dead():
		return 0.0
	var gained := clampf(amount, 0.0, max_health - health)
	health += gained
	return gained
