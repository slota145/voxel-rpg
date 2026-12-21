class_name ShieldSkeleton
extends Enemy
## A skeleton with a shield (GDD 5.3). The shield stops ordinary blows from the front; a heavy blow from the front
## knocks it aside (the guard is down for a while and the skeleton staggers); parrying its own blow stuns it for
## longer, guard down. From the side and from behind it has no defence.

## Seconds the guard stays down after a heavy blow broke it; a parry stuns it this much longer.
const GUARD_BREAK := 2.5
const PARRY_STUN := 1.2

var _guard_down := 0.0


func guard() -> float:
	return 0.0 if _guard_down > 0.0 or state == State.STAGGER else 1.0


## True when a blow from this point would be stopped (heavy ones break the guard instead).
func blocks(from: Vector3) -> bool:
	return guard() > 0.5 and not is_dead() and _from_front(from)


func take_hit(amount: float, heavy: bool, from: Vector3, crit := false) -> void:
	if is_dead():
		return
	if blocks(from):
		var at := global_position + Vector3(0, type.size * 0.6, 0) - global_basis.z * radius()
		if not heavy:
			FxBits.sparks(get_parent(), at, Color(0.85, 0.85, 0.8), 10, 0.8)
			Sfx.play(self, "block", at, -4.0, 0.1)
			FloatingText.spawn(get_parent(), global_position + Vector3(0, type.size + 1.4, 0), tr("ENEMY_BLOCKED"), Color(0.75, 0.78, 0.85), 0.9)
			_recoil = 0.25
			_recoil_t = 0.0
			if state == State.IDLE or state == State.RETURN:
				_set_state(State.CHASE)
			return
		# a heavy blow knocks the shield aside
		_guard_down = GUARD_BREAK
		FxBits.sparks(get_parent(), at, Color(1.0, 0.85, 0.5), 18, 1.2)
		Sfx.play(self, "block", at, 0.0, 0.05)
		FloatingText.spawn(get_parent(), global_position + Vector3(0, type.size + 1.4, 0), tr("ENEMY_GUARD_BROKEN"), Color(1.0, 0.8, 0.4), 1.0)
		super.take_hit(amount * 0.6, heavy, from, crit)
		stagger()
		return
	super.take_hit(amount, heavy, from, crit)


func _hit_player() -> void:
	var before := state
	super._hit_player()
	if state == State.STAGGER and before != State.STAGGER:
		# parried: stunned, its guard down
		_t = -PARRY_STUN
		_guard_down = GUARD_BREAK + PARRY_STUN
		FloatingText.spawn(get_parent(), global_position + Vector3(0, type.size + 1.4, 0), tr("ENEMY_STUNNED"), Color(1.0, 0.9, 0.5), 1.0)


func _physics_process(delta: float) -> void:
	_guard_down = maxf(0.0, _guard_down - delta)
	super._physics_process(delta)
